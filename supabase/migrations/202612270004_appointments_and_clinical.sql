-- ============================================================================
-- Migration 0004: Appointments & Clinical Records
-- Tables: appointments, appointment_status_history, medical_records,
--         treatments, prescriptions, prescription_items
-- ============================================================================

create table if not exists public.appointments (
  id uuid primary key default gen_random_uuid(),
  clinic_id uuid not null references public.clinics(id) on delete cascade,
  branch_id uuid references public.branches(id) on delete set null,
  appointment_number text not null,
  patient_id uuid not null references public.patients(id) on delete restrict,
  doctor_id uuid not null references public.doctors(id) on delete restrict,
  service_id uuid references public.services(id) on delete set null,
  appointment_date date not null,
  start_time time not null,
  end_time time not null,
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  status public.appointment_status not null default 'confirmed',
  booking_source text not null default 'patient_app' check (booking_source in ('patient_app', 'receptionist', 'doctor', 'admin', 'web')),
  reason text,
  patient_notes text,
  receptionist_notes text,
  cancellation_reason text,
  checked_in_at timestamptz,
  started_at timestamptz,
  completed_at timestamptz,
  cancelled_at timestamptz,
  rescheduled_from_id uuid references public.appointments(id) on delete set null,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  check (end_time > start_time),
  check (ends_at > starts_at),
  unique (clinic_id, appointment_number)
);

-- Hard database-level concurrency protection against double-booking a doctor's overlapping time range
alter table public.appointments
  drop constraint if exists excl_doctor_no_double_booking;

alter table public.appointments
  add constraint excl_doctor_no_double_booking
  exclude using gist (
    doctor_id with =,
    tstzrange(starts_at, ends_at, '[)') with &&
  )
  where (
    deleted_at is null
    and status not in ('cancelled', 'no_show', 'rescheduled')
  );

create table if not exists public.appointment_status_history (
  id uuid primary key default gen_random_uuid(),
  clinic_id uuid not null references public.clinics(id) on delete cascade,
  appointment_id uuid not null references public.appointments(id) on delete cascade,
  old_status public.appointment_status,
  new_status public.appointment_status not null,
  changed_by uuid references public.profiles(id) on delete set null,
  reason text,
  changed_at timestamptz not null default now()
);

create table if not exists public.medical_records (
  id uuid primary key default gen_random_uuid(),
  clinic_id uuid not null references public.clinics(id) on delete cascade,
  branch_id uuid references public.branches(id) on delete set null,
  patient_id uuid not null references public.patients(id) on delete cascade,
  doctor_id uuid not null references public.doctors(id) on delete restrict,
  appointment_id uuid references public.appointments(id) on delete set null,
  chief_complaint text not null,
  clinical_findings text,
  diagnosis text not null,
  tooth_numbers text[] not null default '{}',
  vital_signs jsonb not null default '{}'::jsonb,
  allergies_noted text[] not null default '{}',
  treatment_plan text,
  follow_up_date date,
  is_confidential boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create table if not exists public.treatments (
  id uuid primary key default gen_random_uuid(),
  clinic_id uuid not null references public.clinics(id) on delete cascade,
  branch_id uuid references public.branches(id) on delete set null,
  patient_id uuid not null references public.patients(id) on delete cascade,
  doctor_id uuid not null references public.doctors(id) on delete restrict,
  appointment_id uuid references public.appointments(id) on delete set null,
  medical_record_id uuid references public.medical_records(id) on delete set null,
  service_id uuid references public.services(id) on delete set null,
  procedure_name text not null,
  tooth_number text,
  status text not null default 'completed' check (status in ('planned', 'in_progress', 'completed', 'cancelled')),
  notes text,
  cost numeric(10, 2) not null default 0 check (cost >= 0),
  performed_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create table if not exists public.prescriptions (
  id uuid primary key default gen_random_uuid(),
  clinic_id uuid not null references public.clinics(id) on delete cascade,
  branch_id uuid references public.branches(id) on delete set null,
  prescription_number text not null,
  patient_id uuid not null references public.patients(id) on delete cascade,
  doctor_id uuid not null references public.doctors(id) on delete restrict,
  appointment_id uuid references public.appointments(id) on delete set null,
  medical_record_id uuid references public.medical_records(id) on delete set null,
  diagnosis text,
  instructions text,
  valid_until date,
  issued_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (clinic_id, prescription_number)
);

create table if not exists public.prescription_items (
  id uuid primary key default gen_random_uuid(),
  prescription_id uuid not null references public.prescriptions(id) on delete cascade,
  medication_name text not null,
  dosage text not null,
  frequency text not null,
  duration_days int not null default 5 check (duration_days > 0 and duration_days <= 365),
  timing_instruction text not null default 'After food',
  quantity int not null default 1 check (quantity > 0),
  notes text,
  sort_order int not null default 0
);

create index if not exists idx_appointments_clinic_date on public.appointments(clinic_id, appointment_date, start_time) where deleted_at is null;
create index if not exists idx_appointments_doctor_date on public.appointments(doctor_id, appointment_date) where deleted_at is null;
create index if not exists idx_appointments_patient on public.appointments(patient_id, starts_at desc) where deleted_at is null;
create index if not exists idx_appt_history_appt on public.appointment_status_history(appointment_id, changed_at desc);
create index if not exists idx_medical_records_patient on public.medical_records(patient_id, created_at desc) where deleted_at is null;
create index if not exists idx_treatments_patient on public.treatments(patient_id, performed_at desc) where deleted_at is null;
create index if not exists idx_prescriptions_patient on public.prescriptions(patient_id, issued_at desc) where deleted_at is null;
