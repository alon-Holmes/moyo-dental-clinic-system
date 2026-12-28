-- ============================================================================
-- Migration 0007: Database Functions, Triggers, and Concurrency-Safe Booking
-- ============================================================================

-- 1. Automatic updated_at timestamp trigger
create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

do $$
declare
  tbl text;
begin
  foreach tbl in array array[
    'profiles','clinics','branches','clinic_members','patients','doctors','staff',
    'services','doctor_schedules','appointments','medical_records','treatments',
    'prescriptions','invoices','expenses','reviews','clinic_settings'
  ]
  loop
    execute format('drop trigger if exists trg_%I_updated_at on public.%I;', tbl, tbl);
    execute format(
      'create trigger trg_%I_updated_at before update on public.%I for each row execute function public.set_updated_at();',
      tbl, tbl
    );
  end loop;
end $$;

-- 2. Sequential code generator helper
create or replace function public.generate_clinic_sequence_code(
  p_clinic_id uuid,
  p_prefix text
)
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  v_suffix text;
begin
  v_suffix := to_char(now(), 'YYMMDD') || '-' || upper(substring(replace(gen_random_uuid()::text, '-', ''), 1, 6));
  return upper(p_prefix) || '-' || v_suffix;
end;
$$;

-- 3. Secure Auth User Bootstrapper (always assigns lowest-privilege 'patient' role on self-signup)
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_full_name text;
  v_phone text;
  v_clinic_id uuid;
  v_branch_id uuid;
  v_patient_code text;
begin
  v_full_name := coalesce(
    nullif(trim(new.raw_user_meta_data ->> 'full_name'), ''),
    nullif(trim(new.raw_user_meta_data ->> 'name'), ''),
    split_part(coalesce(new.email, 'Patient'), '@', 1)
  );
  v_phone := coalesce(nullif(trim(new.raw_user_meta_data ->> 'phone'), ''), '');

  insert into public.profiles (id, email, full_name, phone, avatar_url)
  values (
    new.id,
    new.email,
    v_full_name,
    nullif(v_phone, ''),
    new.raw_user_meta_data ->> 'avatar_url'
  )
  on conflict (id) do update
    set email = excluded.email,
        full_name = coalesce(nullif(excluded.full_name, ''), public.profiles.full_name),
        avatar_url = coalesce(excluded.avatar_url, public.profiles.avatar_url);

  -- Attach self-registered users to default active clinic as 'patient'
  -- Privileged roles (doctor, receptionist, clinic_admin) are provisioned ONLY via Admin Edge Function.
  if coalesce((new.raw_app_meta_data ->> 'provisioned_by_admin')::boolean, false) = false then
    select id into v_clinic_id
    from public.clinics
    where is_active = true and deleted_at is null
    order by (slug = 'moyo-dental-main') desc, created_at asc
    limit 1;

    if v_clinic_id is not null then
      select id into v_branch_id
      from public.branches
      where clinic_id = v_clinic_id and is_active = true and deleted_at is null
      order by is_primary desc, created_at asc
      limit 1;

      insert into public.clinic_members (clinic_id, branch_id, user_id, role)
      values (v_clinic_id, v_branch_id, new.id, 'patient')
      on conflict (clinic_id, user_id) do nothing;

      v_patient_code := public.generate_clinic_sequence_code(v_clinic_id, 'PT');

      insert into public.patients (
        clinic_id, branch_id, user_id, patient_code, full_name, phone, email
      )
      values (
        v_clinic_id, v_branch_id, new.id, v_patient_code, v_full_name, coalesce(nullif(v_phone, ''), 'Not provided'), new.email
      )
      on conflict (clinic_id, user_id) do nothing;
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- 4. Appointment Status History Trigger
create or replace function public.track_appointment_status_change()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if tg_op = 'INSERT' then
    insert into public.appointment_status_history (
      clinic_id, appointment_id, old_status, new_status, changed_by, reason
    ) values (
      new.clinic_id, new.id, null, new.status, coalesce(auth.uid(), new.created_by), 'Appointment created'
    );
  elsif tg_op = 'UPDATE' and old.status is distinct from new.status then
    insert into public.appointment_status_history (
      clinic_id, appointment_id, old_status, new_status, changed_by, reason
    ) values (
      new.clinic_id, new.id, old.status, new.status, auth.uid(), new.cancellation_reason
    );
  end if;
  return new;
end;
$$;

drop trigger if exists trg_appointment_status_history on public.appointments;
create trigger trg_appointment_status_history
  after insert or update of status on public.appointments
  for each row execute function public.track_appointment_status_change();

-- 5. Recompute Doctor Average Rating on Review Changes
create or replace function public.recompute_doctor_rating()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_doc_id uuid;
begin
  v_doc_id := coalesce(new.doctor_id, old.doctor_id);
  update public.doctors d
  set
    rating_avg = coalesce((
      select round(avg(r.rating)::numeric, 2)
      from public.reviews r
      where r.doctor_id = v_doc_id and r.is_published = true
    ), 5.00),
    review_count = (
      select count(*)
      from public.reviews r
      where r.doctor_id = v_doc_id and r.is_published = true
    )
  where d.id = v_doc_id;
  return coalesce(new, old);
end;
$$;

drop trigger if exists trg_reviews_recompute_doctor on public.reviews;
create trigger trg_reviews_recompute_doctor
  after insert or update or delete on public.reviews
  for each row execute function public.recompute_doctor_rating();

-- 6. Audit Logging Trigger
create or replace function public.audit_trigger_fn()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_clinic_id uuid;
  v_record_id uuid;
  v_role public.app_role;
begin
  v_clinic_id := coalesce(
    case when tg_op <> 'DELETE' then (to_jsonb(new) ->> 'clinic_id')::uuid else null end,
    case when tg_op <> 'INSERT' then (to_jsonb(old) ->> 'clinic_id')::uuid else null end
  );
  v_record_id := coalesce(
    case when tg_op <> 'DELETE' then (to_jsonb(new) ->> 'id')::uuid else null end,
    case when tg_op <> 'INSERT' then (to_jsonb(old) ->> 'id')::uuid else null end
  );

  select cm.role into v_role
  from public.clinic_members cm
  where cm.clinic_id = v_clinic_id and cm.user_id = auth.uid()
  limit 1;

  insert into public.audit_logs (
    clinic_id, actor_user_id, actor_role, action, table_name, record_id, old_data, new_data
  )
  values (
    v_clinic_id,
    auth.uid(),
    v_role,
    tg_op,
    tg_table_name,
    v_record_id,
    case when tg_op in ('UPDATE', 'DELETE') then to_jsonb(old) else null end,
    case when tg_op in ('INSERT', 'UPDATE') then to_jsonb(new) else null end
  );

  return coalesce(new, old);
end;
$$;

do $$
declare
  tbl text;
begin
  foreach tbl in array array[
    'clinic_members','appointments','medical_records','prescriptions','invoices','payments','clinic_settings'
  ]
  loop
    execute format('drop trigger if exists trg_%I_audit on public.%I;', tbl, tbl);
    execute format(
      'create trigger trg_%I_audit after insert or update or delete on public.%I for each row execute function public.audit_trigger_fn();',
      tbl, tbl
    );
  end loop;
end $$;

-- 7. Concurrency-Safe Atomic Appointment Booking RPC
create or replace function public.book_appointment_atomic(
  p_clinic_id uuid,
  p_branch_id uuid,
  p_patient_id uuid,
  p_doctor_id uuid,
  p_service_id uuid,
  p_appointment_date date,
  p_start_time time,
  p_notes text default null,
  p_booking_source text default 'patient_app'
)
returns public.appointments
language plpgsql
security definer
set search_path = public
as $$
declare
  v_duration int := 30;
  v_end_time time;
  v_starts_at timestamptz;
  v_ends_at timestamptz;
  v_tz text := 'Asia/Kolkata';
  v_appt_number text;
  v_patient_user_id uuid;
  v_doctor_name text;
  v_result public.appointments;
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;

  -- Authorization check: caller must be clinic staff/admin/doctor OR the patient themselves
  if not exists (
    select 1 from public.clinic_members cm
    where cm.clinic_id = p_clinic_id
      and cm.user_id = auth.uid()
      and cm.is_active = true
      and (
        cm.role in ('super_admin', 'clinic_admin', 'receptionist', 'doctor')
        or (cm.role = 'patient' and exists (
          select 1 from public.patients p where p.id = p_patient_id and p.user_id = auth.uid() and p.clinic_id = p_clinic_id
        ))
      )
  ) then
    raise exception 'Forbidden: not authorized to book for this patient';
  end if;

  -- Serialize concurrent booking attempts for the same doctor and date
  perform pg_advisory_xact_lock(hashtext(p_doctor_id::text || ':' || p_appointment_date::text));

  select timezone into v_tz from public.clinics where id = p_clinic_id;
  v_tz := coalesce(v_tz, 'Asia/Kolkata');

  -- Determine service duration (doctor override -> service default -> 30 mins)
  if p_service_id is not null then
    select coalesce(ds.custom_duration_minutes, s.duration_minutes, 30)
    into v_duration
    from public.services s
    left join public.doctor_services ds on ds.service_id = s.id and ds.doctor_id = p_doctor_id
    where s.id = p_service_id and s.clinic_id = p_clinic_id and s.deleted_at is null;
  end if;

  v_end_time := (p_start_time + make_interval(mins => v_duration));
  v_starts_at := ((p_appointment_date::text || ' ' || p_start_time::text)::timestamp at time zone v_tz);
  v_ends_at := ((p_appointment_date::text || ' ' || v_end_time::text)::timestamp at time zone v_tz);

  if v_starts_at < now() - interval '5 minutes' then
    raise exception 'Cannot book an appointment in the past';
  end if;

  -- Verify doctor is active and available on that weekday
  if not exists (
    select 1 from public.doctors d
    where d.id = p_doctor_id and d.clinic_id = p_clinic_id and d.is_active = true and d.is_available = true and d.deleted_at is null
  ) then
    raise exception 'Doctor is currently unavailable';
  end if;

  -- Check schedule window if schedules are configured for that doctor
  if exists (select 1 from public.doctor_schedules ds where ds.doctor_id = p_doctor_id) then
    if not exists (
      select 1 from public.doctor_schedules ds
      where ds.doctor_id = p_doctor_id
        and ds.day_of_week = extract(dow from p_appointment_date)::int
        and ds.is_available = true
        and p_start_time >= ds.start_time
        and v_end_time <= ds.end_time
        and not (
          ds.break_start_time is not null
          and p_start_time < ds.break_end_time
          and v_end_time > ds.break_start_time
        )
    ) then
      raise exception 'Selected time slot is outside the doctor schedule';
    end if;
  end if;

  -- Explicit overlap check (backed by GIST exclusion constraint excl_doctor_no_double_booking)
  if exists (
    select 1 from public.appointments a
    where a.doctor_id = p_doctor_id
      and a.deleted_at is null
      and a.status not in ('cancelled', 'no_show', 'rescheduled')
      and tstzrange(a.starts_at, a.ends_at, '[)') && tstzrange(v_starts_at, v_ends_at, '[)')
  ) then
    raise exception 'DOUBLE_BOOKING_CONFLICT: This slot has already been booked';
  end if;

  v_appt_number := public.generate_clinic_sequence_code(p_clinic_id, 'APT');

  insert into public.appointments (
    clinic_id, branch_id, appointment_number, patient_id, doctor_id, service_id,
    appointment_date, start_time, end_time, starts_at, ends_at,
    status, booking_source, patient_notes, created_by
  )
  values (
    p_clinic_id, p_branch_id, v_appt_number, p_patient_id, p_doctor_id, p_service_id,
    p_appointment_date, p_start_time, v_end_time, v_starts_at, v_ends_at,
    'confirmed', p_booking_source, p_notes, auth.uid()
  )
  returning * into v_result;

  select p.user_id into v_patient_user_id from public.patients p where p.id = p_patient_id;
  select d.full_name into v_doctor_name from public.doctors d where d.id = p_doctor_id;

  if v_patient_user_id is not null then
    insert into public.notifications (
      clinic_id, user_id, channel, title, body, category, reference_type, reference_id
    ) values (
      p_clinic_id,
      v_patient_user_id,
      'in_app',
      'Appointment Confirmed',
      format('Your appointment %s with %s on %s at %s is confirmed.', v_appt_number, v_doctor_name, p_appointment_date, to_char(p_start_time, 'HH12:MI AM')),
      'appointment',
      'appointment',
      v_result.id
    );
  end if;

  return v_result;
end;
$$;

-- 8. Concurrency-Safe Atomic Reschedule RPC
create or replace function public.reschedule_appointment_atomic(
  p_appointment_id uuid,
  p_new_date date,
  p_new_start_time time,
  p_reason text default null
)
returns public.appointments
language plpgsql
security definer
set search_path = public
as $$
declare
  v_old public.appointments;
  v_new public.appointments;
begin
  select * into v_old from public.appointments where id = p_appointment_id and deleted_at is null;
  if not found then
    raise exception 'Appointment not found';
  end if;

  if v_old.status in ('completed', 'cancelled') then
    raise exception 'Cannot reschedule a % appointment', v_old.status;
  end if;

  update public.appointments
  set status = 'rescheduled',
      cancellation_reason = coalesce(p_reason, 'Rescheduled to new slot')
  where id = p_appointment_id;

  v_new := public.book_appointment_atomic(
    v_old.clinic_id,
    v_old.branch_id,
    v_old.patient_id,
    v_old.doctor_id,
    v_old.service_id,
    p_new_date,
    p_new_start_time,
    v_old.patient_notes,
    v_old.booking_source
  );

  update public.appointments
  set rescheduled_from_id = p_appointment_id
  where id = v_new.id
  returning * into v_new;

  return v_new;
end;
$$;

-- 9. Atomic Payment Recording RPC
create or replace function public.record_payment_atomic(
  p_invoice_id uuid,
  p_amount numeric,
  p_method public.payment_method,
  p_reference_number text default null,
  p_notes text default null
)
returns public.payments
language plpgsql
security definer
set search_path = public
as $$
declare
  v_inv public.invoices;
  v_new_paid numeric(12, 2);
  v_new_status public.invoice_status;
  v_receipt_no text;
  v_payment public.payments;
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;

  select * into v_inv from public.invoices where id = p_invoice_id and deleted_at is null for update;
  if not found then
    raise exception 'Invoice not found';
  end if;

  if not exists (
    select 1 from public.clinic_members cm
    where cm.clinic_id = v_inv.clinic_id
      and cm.user_id = auth.uid()
      and cm.is_active = true
      and cm.role in ('super_admin', 'clinic_admin', 'receptionist')
  ) then
    raise exception 'Forbidden: only billing staff or admins can record payments';
  end if;

  if p_amount <= 0 then
    raise exception 'Payment amount must be positive';
  end if;

  v_new_paid := v_inv.paid_amount + p_amount;
  if v_new_paid > v_inv.total_amount then
    raise exception 'Payment exceeds outstanding invoice balance';
  end if;

  v_new_status := case
    when v_new_paid >= v_inv.total_amount then 'paid'::public.invoice_status
    else 'partially_paid'::public.invoice_status
  end;

  v_receipt_no := public.generate_clinic_sequence_code(v_inv.clinic_id, 'RCPT');

  insert into public.payments (
    clinic_id, branch_id, receipt_number, invoice_id, patient_id, amount, method, reference_number, notes, received_by
  ) values (
    v_inv.clinic_id, v_inv.branch_id, v_receipt_no, v_inv.id, v_inv.patient_id, p_amount, p_method, p_reference_number, p_notes, auth.uid()
  )
  returning * into v_payment;

  update public.invoices
  set paid_amount = v_new_paid,
      status = v_new_status
  where id = v_inv.id;

  return v_payment;
end;
$$;
