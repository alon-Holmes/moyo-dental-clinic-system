-- ============================================================================
-- Migration 0008: Row Level Security (RLS) & Storage Policies
-- Enforces clinic-level isolation, doctor-specific patient records access,
-- receptionist restriction from medical records, and immutable audit logs.
-- ============================================================================

-- Helper functions (SECURITY DEFINER to prevent recursive RLS checks)
create or replace function public.is_clinic_member(p_clinic_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.clinic_members cm
    where cm.clinic_id = p_clinic_id
      and cm.user_id = auth.uid()
      and cm.is_active = true
  );
$$;

create or replace function public.has_clinic_role(p_clinic_id uuid, p_roles public.app_role[])
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.clinic_members cm
    where cm.clinic_id = p_clinic_id
      and cm.user_id = auth.uid()
      and cm.is_active = true
      and cm.role = any(p_roles)
  );
$$;

create or replace function public.is_assigned_doctor_for_patient(p_clinic_id uuid, p_patient_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.doctors d
    where d.clinic_id = p_clinic_id
      and d.user_id = auth.uid()
      and d.is_active = true
      and (
        exists (
          select 1 from public.appointments a
          where a.clinic_id = p_clinic_id
            and a.doctor_id = d.id
            and a.patient_id = p_patient_id
            and a.deleted_at is null
        )
        or exists (
          select 1 from public.treatments t
          where t.clinic_id = p_clinic_id
            and t.doctor_id = d.id
            and t.patient_id = p_patient_id
            and t.deleted_at is null
        )
      )
  );
$$;

-- Enable RLS on all 25 tables
do $$
declare
  tbl text;
begin
  foreach tbl in array array[
    'profiles','clinics','branches','clinic_members','patients','doctors','staff',
    'services','doctor_services','doctor_schedules','appointments','appointment_status_history',
    'medical_records','treatments','prescriptions','prescription_items','invoices','invoice_items',
    'payments','expenses','notifications','reviews','clinic_settings','document_storage','audit_logs'
  ]
  loop
    execute format('alter table public.%I enable row level security;', tbl);
  end loop;
end $$;

-- 1. profiles
create policy "profiles_select_self_or_staff" on public.profiles
for select using (
  id = auth.uid()
  or exists (
    select 1 from public.clinic_members me
    join public.clinic_members target on target.clinic_id = me.clinic_id
    where me.user_id = auth.uid()
      and me.is_active = true
      and me.role in ('super_admin','clinic_admin','doctor','receptionist')
      and target.user_id = profiles.id
  )
);
create policy "profiles_update_self" on public.profiles
for update using (id = auth.uid()) with check (id = auth.uid());

-- 2. clinics & branches (public read for active clinic metadata; admin write)
create policy "clinics_select_active" on public.clinics
for select using (deleted_at is null and is_active = true);
create policy "clinics_admin_all" on public.clinics
for all using (public.has_clinic_role(id, array['super_admin','clinic_admin']::public.app_role[]))
with check (public.has_clinic_role(id, array['super_admin','clinic_admin']::public.app_role[]));

create policy "branches_select_active" on public.branches
for select using (deleted_at is null and is_active = true);
create policy "branches_admin_all" on public.branches
for all using (public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[]))
with check (public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[]));

-- 3. clinic_members
create policy "clinic_members_select" on public.clinic_members
for select using (
  user_id = auth.uid()
  or public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[])
);
create policy "clinic_members_admin_write" on public.clinic_members
for all using (public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[]))
with check (public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[]));

-- 4. patients
create policy "patients_select_scoped" on public.patients
for select using (
  deleted_at is null and (
    user_id = auth.uid()
    or public.has_clinic_role(clinic_id, array['super_admin','clinic_admin','receptionist']::public.app_role[])
    or public.is_assigned_doctor_for_patient(clinic_id, id)
  )
);
create policy "patients_insert_staff_or_self" on public.patients
for insert with check (
  user_id = auth.uid()
  or public.has_clinic_role(clinic_id, array['super_admin','clinic_admin','receptionist']::public.app_role[])
);
create policy "patients_update_scoped" on public.patients
for update using (
  user_id = auth.uid()
  or public.has_clinic_role(clinic_id, array['super_admin','clinic_admin','receptionist']::public.app_role[])
) with check (
  user_id = auth.uid()
  or public.has_clinic_role(clinic_id, array['super_admin','clinic_admin','receptionist']::public.app_role[])
);
create policy "patients_delete_admin" on public.patients
for delete using (public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[]));

-- 5. doctors & staff
create policy "doctors_select_public_active" on public.doctors
for select using (deleted_at is null and (is_active = true or public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[])));
create policy "doctors_admin_write" on public.doctors
for all using (public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[]))
with check (public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[]));

create policy "staff_select_admin_or_self" on public.staff
for select using (
  deleted_at is null and (
    user_id = auth.uid()
    or public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[])
  )
);
create policy "staff_admin_write" on public.staff
for all using (public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[]))
with check (public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[]));

-- 6. services, doctor_services, doctor_schedules
create policy "services_select_active" on public.services
for select using (deleted_at is null and (is_active = true or public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[])));
create policy "services_admin_write" on public.services
for all using (public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[]))
with check (public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[]));

create policy "doctor_services_select" on public.doctor_services
for select using (true);
create policy "doctor_services_admin_write" on public.doctor_services
for all using (public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[]))
with check (public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[]));

create policy "doctor_schedules_select" on public.doctor_schedules
for select using (true);
create policy "doctor_schedules_write" on public.doctor_schedules
for all using (
  public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[])
  or exists (select 1 from public.doctors d where d.id = doctor_id and d.user_id = auth.uid())
) with check (
  public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[])
  or exists (select 1 from public.doctors d where d.id = doctor_id and d.user_id = auth.uid())
);

-- 7. appointments & appointment_status_history
create policy "appointments_select_scoped" on public.appointments
for select using (
  deleted_at is null and (
    public.has_clinic_role(clinic_id, array['super_admin','clinic_admin','receptionist']::public.app_role[])
    or exists (select 1 from public.patients p where p.id = patient_id and p.user_id = auth.uid())
    or exists (select 1 from public.doctors d where d.id = doctor_id and d.user_id = auth.uid())
  )
);
create policy "appointments_insert_scoped" on public.appointments
for insert with check (
  public.has_clinic_role(clinic_id, array['super_admin','clinic_admin','receptionist']::public.app_role[])
  or exists (select 1 from public.patients p where p.id = patient_id and p.user_id = auth.uid())
);
create policy "appointments_update_scoped" on public.appointments
for update using (
  public.has_clinic_role(clinic_id, array['super_admin','clinic_admin','receptionist']::public.app_role[])
  or exists (select 1 from public.doctors d where d.id = doctor_id and d.user_id = auth.uid())
  or exists (select 1 from public.patients p where p.id = patient_id and p.user_id = auth.uid())
);

create policy "appt_history_select_scoped" on public.appointment_status_history
for select using (
  public.has_clinic_role(clinic_id, array['super_admin','clinic_admin','receptionist']::public.app_role[])
  or exists (
    select 1 from public.appointments a
    left join public.patients p on p.id = a.patient_id
    left join public.doctors d on d.id = a.doctor_id
    where a.id = appointment_id and (p.user_id = auth.uid() or d.user_id = auth.uid())
  )
);

-- 8. CONFIDENTIAL CLINICAL TABLES: medical_records, treatments, prescriptions, prescription_items
-- Receptionist is STRICTLY EXCLUDED from reading or modifying confidential clinical records.
create policy "medical_records_select_clinical" on public.medical_records
for select using (
  deleted_at is null and (
    public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[])
    or exists (select 1 from public.patients p where p.id = patient_id and p.user_id = auth.uid())
    or public.is_assigned_doctor_for_patient(clinic_id, patient_id)
  )
);
create policy "medical_records_write_doctor_admin" on public.medical_records
for all using (
  public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[])
  or (
    exists (select 1 from public.doctors d where d.id = doctor_id and d.user_id = auth.uid())
    and public.is_assigned_doctor_for_patient(clinic_id, patient_id)
  )
) with check (
  public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[])
  or (
    exists (select 1 from public.doctors d where d.id = doctor_id and d.user_id = auth.uid())
    and public.is_assigned_doctor_for_patient(clinic_id, patient_id)
  )
);

create policy "treatments_select_clinical" on public.treatments
for select using (
  deleted_at is null and (
    public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[])
    or exists (select 1 from public.patients p where p.id = patient_id and p.user_id = auth.uid())
    or public.is_assigned_doctor_for_patient(clinic_id, patient_id)
  )
);
create policy "treatments_write_doctor_admin" on public.treatments
for all using (
  public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[])
  or exists (select 1 from public.doctors d where d.id = doctor_id and d.user_id = auth.uid())
) with check (
  public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[])
  or exists (select 1 from public.doctors d where d.id = doctor_id and d.user_id = auth.uid())
);

create policy "prescriptions_select_clinical" on public.prescriptions
for select using (
  deleted_at is null and (
    public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[])
    or exists (select 1 from public.patients p where p.id = patient_id and p.user_id = auth.uid())
    or public.is_assigned_doctor_for_patient(clinic_id, patient_id)
  )
);
create policy "prescriptions_write_doctor_admin" on public.prescriptions
for all using (
  public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[])
  or exists (select 1 from public.doctors d where d.id = doctor_id and d.user_id = auth.uid())
) with check (
  public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[])
  or exists (select 1 from public.doctors d where d.id = doctor_id and d.user_id = auth.uid())
);

create policy "prescription_items_scoped" on public.prescription_items
for all using (
  exists (
    select 1 from public.prescriptions rx
    where rx.id = prescription_id
      and rx.deleted_at is null
      and (
        public.has_clinic_role(rx.clinic_id, array['super_admin','clinic_admin']::public.app_role[])
        or exists (select 1 from public.patients p where p.id = rx.patient_id and p.user_id = auth.uid())
        or public.is_assigned_doctor_for_patient(rx.clinic_id, rx.patient_id)
      )
  )
) with check (
  exists (
    select 1 from public.prescriptions rx
    where rx.id = prescription_id
      and (
        public.has_clinic_role(rx.clinic_id, array['super_admin','clinic_admin']::public.app_role[])
        or exists (select 1 from public.doctors d where d.id = rx.doctor_id and d.user_id = auth.uid())
      )
  )
);

-- 9. BILLING, PAYMENTS, EXPENSES
create policy "invoices_select_scoped" on public.invoices
for select using (
  deleted_at is null and (
    public.has_clinic_role(clinic_id, array['super_admin','clinic_admin','receptionist']::public.app_role[])
    or exists (select 1 from public.patients p where p.id = patient_id and p.user_id = auth.uid())
  )
);
create policy "invoices_write_billing" on public.invoices
for all using (
  public.has_clinic_role(clinic_id, array['super_admin','clinic_admin','receptionist']::public.app_role[])
) with check (
  public.has_clinic_role(clinic_id, array['super_admin','clinic_admin','receptionist']::public.app_role[])
);

create policy "invoice_items_scoped" on public.invoice_items
for all using (
  exists (
    select 1 from public.invoices inv
    where inv.id = invoice_id and inv.deleted_at is null and (
      public.has_clinic_role(inv.clinic_id, array['super_admin','clinic_admin','receptionist']::public.app_role[])
      or exists (select 1 from public.patients p where p.id = inv.patient_id and p.user_id = auth.uid())
    )
  )
) with check (
  exists (
    select 1 from public.invoices inv
    where inv.id = invoice_id and public.has_clinic_role(inv.clinic_id, array['super_admin','clinic_admin','receptionist']::public.app_role[])
  )
);

create policy "payments_select_scoped" on public.payments
for select using (
  public.has_clinic_role(clinic_id, array['super_admin','clinic_admin','receptionist']::public.app_role[])
  or exists (select 1 from public.patients p where p.id = patient_id and p.user_id = auth.uid())
);
create policy "payments_insert_billing" on public.payments
for insert with check (
  public.has_clinic_role(clinic_id, array['super_admin','clinic_admin','receptionist']::public.app_role[])
);

create policy "expenses_admin_only" on public.expenses
for all using (
  deleted_at is null and public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[])
) with check (
  public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[])
);

-- 10. NOTIFICATIONS, REVIEWS, CLINIC_SETTINGS, DOCUMENT_STORAGE, AUDIT_LOGS
create policy "notifications_select_own" on public.notifications
for select using (user_id = auth.uid() or public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[]));
create policy "notifications_update_own" on public.notifications
for update using (user_id = auth.uid()) with check (user_id = auth.uid());

create policy "reviews_select_published" on public.reviews
for select using (is_published = true or public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[]));
create policy "reviews_insert_patient" on public.reviews
for insert with check (exists (select 1 from public.patients p where p.id = patient_id and p.user_id = auth.uid()));

create policy "clinic_settings_admin_only" on public.clinic_settings
for all using (public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[]))
with check (public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[]));

create policy "document_storage_select_scoped" on public.document_storage
for select using (
  deleted_at is null and (
    public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[])
    or exists (select 1 from public.patients p where p.id = patient_id and p.user_id = auth.uid())
    or (is_confidential = false and public.has_clinic_role(clinic_id, array['receptionist']::public.app_role[]))
    or public.is_assigned_doctor_for_patient(clinic_id, patient_id)
  )
);
create policy "document_storage_insert_scoped" on public.document_storage
for insert with check (
  public.has_clinic_role(clinic_id, array['super_admin','clinic_admin','doctor']::public.app_role[])
  or exists (select 1 from public.patients p where p.id = patient_id and p.user_id = auth.uid())
);

-- Immutable Audit Logs (Admin SELECT only, no UPDATE or DELETE)
create policy "audit_logs_admin_select_only" on public.audit_logs
for select using (public.has_clinic_role(clinic_id, array['super_admin','clinic_admin']::public.app_role[]));

-- 11. Storage Buckets and Policies
insert into storage.buckets (id, name, public)
values
  ('patient-documents', 'patient-documents', false),
  ('clinic-assets', 'clinic-assets', true),
  ('exports', 'exports', false)
on conflict (id) do nothing;

create policy "storage_patient_docs_read" on storage.objects
for select to authenticated
using (
  bucket_id = 'patient-documents'
  and exists (
    select 1 from public.document_storage ds
    where ds.bucket_id = 'patient-documents'
      and ds.storage_path = name
      and ds.deleted_at is null
      and (
        public.has_clinic_role(ds.clinic_id, array['super_admin','clinic_admin']::public.app_role[])
        or exists (select 1 from public.patients p where p.id = ds.patient_id and p.user_id = auth.uid())
        or public.is_assigned_doctor_for_patient(ds.clinic_id, ds.patient_id)
      )
  )
);

create policy "storage_patient_docs_insert" on storage.objects
for insert to authenticated
with check (bucket_id = 'patient-documents');

create policy "storage_clinic_assets_public_read" on storage.objects
for select using (bucket_id = 'clinic-assets');

create policy "storage_clinic_assets_admin_write" on storage.objects
for insert to authenticated
with check (bucket_id = 'clinic-assets');
