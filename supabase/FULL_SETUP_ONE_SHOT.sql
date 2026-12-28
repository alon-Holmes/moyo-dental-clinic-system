-- >>> 202612270001_core_extensions_and_enums.sql
-- ============================================================================
-- Migration 0001: Extensions and Domain Enums
-- ============================================================================

create extension if not exists "pgcrypto";
create extension if not exists "btree_gist";
create extension if not exists "citext";

do $$
begin
  if not exists (select 1 from pg_type where typname = 'app_role') then
    create type public.app_role as enum (
      'super_admin',
      'clinic_admin',
      'doctor',
      'receptionist',
      'patient'
    );
  end if;

  if not exists (select 1 from pg_type where typname = 'appointment_status') then
    create type public.appointment_status as enum (
      'pending',
      'confirmed',
      'checked_in',
      'in_progress',
      'completed',
      'cancelled',
      'no_show',
      'rescheduled'
    );
  end if;

  if not exists (select 1 from pg_type where typname = 'invoice_status') then
    create type public.invoice_status as enum (
      'draft',
      'issued',
      'partially_paid',
      'paid',
      'overdue',
      'cancelled',
      'refunded'
    );
  end if;

  if not exists (select 1 from pg_type where typname = 'payment_method') then
    create type public.payment_method as enum (
      'cash',
      'upi',
      'card',
      'bank_transfer',
      'insurance',
      'other'
    );
  end if;

  if not exists (select 1 from pg_type where typname = 'notification_channel') then
    create type public.notification_channel as enum (
      'in_app',
      'push',
      'whatsapp',
      'email'
    );
  end if;
end $$;

-- >>> 202612270002_tenants_and_users.sql
-- ============================================================================
-- Migration 0002: Multi-Clinic Tenants, Branches, Profiles, Members, Patients, Doctors, Staff
-- Tables: profiles, clinics, branches, clinic_members, patients, doctors, staff
-- ============================================================================

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email citext unique,
  full_name text not null check (char_length(trim(full_name)) >= 2),
  phone text,
  avatar_url text,
  date_of_birth date,
  gender text check (gender in ('male', 'female', 'other', 'prefer_not_to_say')),
  address text,
  city text,
  state text,
  postal_code text,
  preferred_theme text not null default 'system' check (preferred_theme in ('light', 'dark', 'system')),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.clinics (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(trim(name)) >= 2),
  slug text not null unique check (slug ~ '^[a-z0-9-]+$'),
  tagline text,
  logo_url text,
  phone text,
  email citext,
  website text,
  gstin text,
  registration_number text,
  address text,
  city text,
  state text,
  country text not null default 'India',
  currency_code text not null default 'INR',
  currency_symbol text not null default '₹',
  timezone text not null default 'Asia/Kolkata',
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create table if not exists public.branches (
  id uuid primary key default gen_random_uuid(),
  clinic_id uuid not null references public.clinics(id) on delete cascade,
  name text not null,
  code text not null,
  phone text,
  email citext,
  address text not null,
  city text,
  state text,
  postal_code text,
  is_primary boolean not null default false,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (clinic_id, code)
);

create table if not exists public.clinic_members (
  id uuid primary key default gen_random_uuid(),
  clinic_id uuid not null references public.clinics(id) on delete cascade,
  branch_id uuid references public.branches(id) on delete set null,
  user_id uuid not null references public.profiles(id) on delete cascade,
  role public.app_role not null,
  is_active boolean not null default true,
  invited_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (clinic_id, user_id)
);

create table if not exists public.patients (
  id uuid primary key default gen_random_uuid(),
  clinic_id uuid not null references public.clinics(id) on delete cascade,
  branch_id uuid references public.branches(id) on delete set null,
  user_id uuid references public.profiles(id) on delete set null,
  patient_code text not null,
  full_name text not null check (char_length(trim(full_name)) >= 2),
  phone text not null,
  email citext,
  date_of_birth date,
  gender text check (gender in ('male', 'female', 'other', 'prefer_not_to_say')),
  blood_group text check (blood_group in ('A+','A-','B+','B-','AB+','AB-','O+','O-')),
  address text,
  emergency_contact_name text,
  emergency_contact_phone text,
  allergies text[] not null default '{}',
  chronic_conditions text[] not null default '{}',
  medical_notes text,
  whatsapp_opt_in boolean not null default true,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (clinic_id, patient_code),
  unique (clinic_id, user_id)
);

create table if not exists public.doctors (
  id uuid primary key default gen_random_uuid(),
  clinic_id uuid not null references public.clinics(id) on delete cascade,
  branch_id uuid references public.branches(id) on delete set null,
  user_id uuid not null references public.profiles(id) on delete cascade,
  doctor_code text not null,
  full_name text not null,
  qualification text not null,
  specialization text not null,
  license_number text,
  experience_years int not null default 0 check (experience_years >= 0 and experience_years <= 80),
  consultation_fee numeric(10, 2) not null default 500.00 check (consultation_fee >= 0),
  bio text,
  photo_url text,
  rating_avg numeric(3, 2) not null default 5.00 check (rating_avg >= 0 and rating_avg <= 5),
  review_count int not null default 0 check (review_count >= 0),
  patients_treated_count int not null default 0 check (patients_treated_count >= 0),
  is_available boolean not null default true,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (clinic_id, doctor_code),
  unique (clinic_id, user_id)
);

create table if not exists public.staff (
  id uuid primary key default gen_random_uuid(),
  clinic_id uuid not null references public.clinics(id) on delete cascade,
  branch_id uuid references public.branches(id) on delete set null,
  user_id uuid not null references public.profiles(id) on delete cascade,
  staff_code text not null,
  full_name text not null,
  role public.app_role not null check (role in ('clinic_admin', 'receptionist')),
  designation text not null,
  phone text,
  email citext,
  joined_on date not null default current_date,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (clinic_id, staff_code),
  unique (clinic_id, user_id)
);

create index if not exists idx_branches_clinic on public.branches(clinic_id) where deleted_at is null;
create index if not exists idx_clinic_members_user on public.clinic_members(user_id) where is_active = true;
create index if not exists idx_clinic_members_clinic_role on public.clinic_members(clinic_id, role) where is_active = true;
create index if not exists idx_patients_clinic_name on public.patients(clinic_id, full_name) where deleted_at is null;
create index if not exists idx_patients_phone on public.patients(clinic_id, phone) where deleted_at is null;
create index if not exists idx_doctors_clinic on public.doctors(clinic_id) where deleted_at is null and is_active = true;
create index if not exists idx_staff_clinic on public.staff(clinic_id) where deleted_at is null;

-- >>> 202612270003_services_and_schedules.sql
-- ============================================================================
-- Migration 0003: Dental Services, Doctor-Service Mapping, Doctor Schedules
-- Tables: services, doctor_services, doctor_schedules
-- ============================================================================

create table if not exists public.services (
  id uuid primary key default gen_random_uuid(),
  clinic_id uuid not null references public.clinics(id) on delete cascade,
  name text not null,
  slug text not null,
  category text not null default 'general',
  description text not null default '',
  image_url text,
  price numeric(10, 2) not null check (price >= 0),
  duration_minutes int not null default 30 check (duration_minutes >= 5 and duration_minutes <= 480),
  tax_rate numeric(5, 2) not null default 0.00 check (tax_rate >= 0 and tax_rate <= 28),
  is_active boolean not null default true,
  sort_order int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (clinic_id, slug)
);

create table if not exists public.doctor_services (
  id uuid primary key default gen_random_uuid(),
  clinic_id uuid not null references public.clinics(id) on delete cascade,
  doctor_id uuid not null references public.doctors(id) on delete cascade,
  service_id uuid not null references public.services(id) on delete cascade,
  custom_price numeric(10, 2) check (custom_price is null or custom_price >= 0),
  custom_duration_minutes int check (custom_duration_minutes is null or (custom_duration_minutes >= 5 and custom_duration_minutes <= 480)),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  unique (doctor_id, service_id)
);

create table if not exists public.doctor_schedules (
  id uuid primary key default gen_random_uuid(),
  clinic_id uuid not null references public.clinics(id) on delete cascade,
  branch_id uuid references public.branches(id) on delete set null,
  doctor_id uuid not null references public.doctors(id) on delete cascade,
  day_of_week int not null check (day_of_week between 0 and 6), -- 0 = Sun .. 6 = Sat
  start_time time not null,
  end_time time not null,
  slot_duration_minutes int not null default 30 check (slot_duration_minutes in (15, 20, 30, 45, 60)),
  break_start_time time,
  break_end_time time,
  is_available boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (end_time > start_time),
  check (
    (break_start_time is null and break_end_time is null)
    or (break_start_time is not null and break_end_time is not null and break_end_time > break_start_time and break_start_time >= start_time and break_end_time <= end_time)
  ),
  unique (doctor_id, branch_id, day_of_week, start_time)
);

create index if not exists idx_services_clinic_active on public.services(clinic_id, sort_order) where deleted_at is null and is_active = true;
create index if not exists idx_doctor_services_doctor on public.doctor_services(doctor_id) where is_active = true;
create index if not exists idx_doctor_services_service on public.doctor_services(service_id) where is_active = true;
create index if not exists idx_doctor_schedules_doctor_day on public.doctor_schedules(doctor_id, day_of_week) where is_available = true;

-- >>> 202612270004_appointments_and_clinical.sql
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

-- >>> 202612270005_billing_payments_expenses.sql
-- ============================================================================
-- Migration 0005: Billing, Invoices, Payments, and Expenses (INR ₹ & GST)
-- Tables: invoices, invoice_items, payments, expenses
-- ============================================================================

create table if not exists public.invoices (
  id uuid primary key default gen_random_uuid(),
  clinic_id uuid not null references public.clinics(id) on delete cascade,
  branch_id uuid references public.branches(id) on delete set null,
  invoice_number text not null,
  patient_id uuid not null references public.patients(id) on delete restrict,
  appointment_id uuid references public.appointments(id) on delete set null,
  doctor_id uuid references public.doctors(id) on delete set null,
  is_gst_invoice boolean not null default true,
  gstin_customer text,
  place_of_supply text default 'Local',
  currency_code text not null default 'INR',
  subtotal numeric(12, 2) not null default 0 check (subtotal >= 0),
  discount_amount numeric(12, 2) not null default 0 check (discount_amount >= 0),
  taxable_amount numeric(12, 2) not null default 0 check (taxable_amount >= 0),
  cgst_amount numeric(12, 2) not null default 0 check (cgst_amount >= 0),
  sgst_amount numeric(12, 2) not null default 0 check (sgst_amount >= 0),
  igst_amount numeric(12, 2) not null default 0 check (igst_amount >= 0),
  tax_amount numeric(12, 2) not null default 0 check (tax_amount >= 0),
  total_amount numeric(12, 2) not null default 0 check (total_amount >= 0),
  paid_amount numeric(12, 2) not null default 0 check (paid_amount >= 0),
  balance_amount numeric(12, 2) generated always as (greatest(total_amount - paid_amount, 0)) stored,
  status public.invoice_status not null default 'issued',
  issued_at timestamptz not null default now(),
  due_date date,
  notes text,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  check (paid_amount <= total_amount),
  unique (clinic_id, invoice_number)
);

create table if not exists public.invoice_items (
  id uuid primary key default gen_random_uuid(),
  invoice_id uuid not null references public.invoices(id) on delete cascade,
  service_id uuid references public.services(id) on delete set null,
  treatment_id uuid references public.treatments(id) on delete set null,
  description text not null,
  hsn_sac_code text default '999312',
  quantity int not null default 1 check (quantity > 0),
  unit_price numeric(12, 2) not null check (unit_price >= 0),
  discount_amount numeric(12, 2) not null default 0 check (discount_amount >= 0),
  tax_rate numeric(5, 2) not null default 0 check (tax_rate >= 0 and tax_rate <= 28),
  tax_amount numeric(12, 2) not null default 0 check (tax_amount >= 0),
  line_total numeric(12, 2) not null check (line_total >= 0),
  sort_order int not null default 0
);

create table if not exists public.payments (
  id uuid primary key default gen_random_uuid(),
  clinic_id uuid not null references public.clinics(id) on delete cascade,
  branch_id uuid references public.branches(id) on delete set null,
  receipt_number text not null,
  invoice_id uuid not null references public.invoices(id) on delete restrict,
  patient_id uuid not null references public.patients(id) on delete restrict,
  amount numeric(12, 2) not null check (amount > 0),
  method public.payment_method not null,
  reference_number text,
  notes text,
  paid_at timestamptz not null default now(),
  received_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  unique (clinic_id, receipt_number)
);

create table if not exists public.expenses (
  id uuid primary key default gen_random_uuid(),
  clinic_id uuid not null references public.clinics(id) on delete cascade,
  branch_id uuid references public.branches(id) on delete set null,
  title text not null,
  category text not null check (category in ('supplies', 'equipment', 'salary', 'rent', 'utilities', 'marketing', 'lab_fees', 'other')),
  vendor_name text,
  amount numeric(12, 2) not null check (amount > 0),
  payment_method public.payment_method not null default 'bank_transfer',
  expense_date date not null default current_date,
  receipt_url text,
  notes text,
  recorded_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create index if not exists idx_invoices_clinic_date on public.invoices(clinic_id, issued_at desc) where deleted_at is null;
create index if not exists idx_invoices_patient on public.invoices(patient_id, issued_at desc) where deleted_at is null;
create index if not exists idx_payments_clinic_date on public.payments(clinic_id, paid_at desc);
create index if not exists idx_payments_invoice on public.payments(invoice_id);
create index if not exists idx_expenses_clinic_date on public.expenses(clinic_id, expense_date desc) where deleted_at is null;

-- >>> 202612270006_notifications_reviews_settings_audit.sql
-- ============================================================================
-- Migration 0006: Notifications, Reviews, Clinic Settings, Document Storage, Audit Logs
-- Tables: notifications, reviews, clinic_settings, document_storage, audit_logs
-- ============================================================================

create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  clinic_id uuid not null references public.clinics(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  channel public.notification_channel not null default 'in_app',
  title text not null,
  body text not null,
  category text not null default 'general',
  reference_type text,
  reference_id uuid,
  is_read boolean not null default false,
  read_at timestamptz,
  sent_at timestamptz not null default now(),
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create table if not exists public.reviews (
  id uuid primary key default gen_random_uuid(),
  clinic_id uuid not null references public.clinics(id) on delete cascade,
  patient_id uuid not null references public.patients(id) on delete cascade,
  doctor_id uuid not null references public.doctors(id) on delete cascade,
  appointment_id uuid references public.appointments(id) on delete set null,
  rating int not null check (rating between 1 and 5),
  comment text,
  is_published boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (appointment_id)
);

create table if not exists public.clinic_settings (
  id uuid primary key default gen_random_uuid(),
  clinic_id uuid not null unique references public.clinics(id) on delete cascade,
  gst_enabled boolean not null default true,
  default_gst_rate numeric(5, 2) not null default 0.00 check (default_gst_rate >= 0 and default_gst_rate <= 28),
  invoice_prefix text not null default 'INV',
  receipt_prefix text not null default 'RCPT',
  prescription_prefix text not null default 'RX',
  appointment_prefix text not null default 'APT',
  default_slot_duration_minutes int not null default 30 check (default_slot_duration_minutes in (15, 20, 30, 45, 60)),
  booking_advance_days int not null default 30 check (booking_advance_days between 1 and 180),
  allow_patient_reschedule boolean not null default true,
  whatsapp_enabled boolean not null default false,
  whatsapp_phone_number_id text,
  whatsapp_business_account_id text,
  whatsapp_send_confirmations boolean not null default true,
  whatsapp_send_reminders boolean not null default true,
  whatsapp_reminder_hours_before int not null default 24,
  print_paper_size text not null default 'A4' check (print_paper_size in ('A4', 'thermal_80mm', 'thermal_58mm')),
  invoice_footer_note text default 'Thank you for choosing Moyo Dental Clinic. Get well soon!',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.document_storage (
  id uuid primary key default gen_random_uuid(),
  clinic_id uuid not null references public.clinics(id) on delete cascade,
  patient_id uuid references public.patients(id) on delete cascade,
  appointment_id uuid references public.appointments(id) on delete set null,
  uploaded_by uuid references public.profiles(id) on delete set null,
  bucket_id text not null default 'patient-documents',
  storage_path text not null,
  file_name text not null,
  mime_type text not null,
  size_bytes bigint not null check (size_bytes >= 0),
  document_type text not null default 'report' check (document_type in ('xray', 'lab_report', 'prescription', 'invoice', 'consent_form', 'profile_photo', 'other')),
  is_confidential boolean not null default true,
  created_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (bucket_id, storage_path)
);

create table if not exists public.audit_logs (
  id uuid primary key default gen_random_uuid(),
  clinic_id uuid references public.clinics(id) on delete set null,
  actor_user_id uuid references public.profiles(id) on delete set null,
  actor_role public.app_role,
  action text not null,
  table_name text not null,
  record_id uuid,
  old_data jsonb,
  new_data jsonb,
  ip_address text,
  user_agent text,
  created_at timestamptz not null default now()
);

create index if not exists idx_notifications_user_unread on public.notifications(user_id, is_read, created_at desc);
create index if not exists idx_reviews_doctor on public.reviews(doctor_id) where is_published = true;
create index if not exists idx_document_storage_patient on public.document_storage(patient_id, created_at desc) where deleted_at is null;
create index if not exists idx_audit_logs_clinic_created on public.audit_logs(clinic_id, created_at desc);
create index if not exists idx_audit_logs_table_record on public.audit_logs(table_name, record_id);

-- >>> 202612270007_functions_triggers_concurrency.sql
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

-- >>> 202612270008_rls_and_storage_policies.sql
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

-- >>> seed.sql
-- ============================================================================
-- Seed Data: Moyo Dental Clinic (Single-Clinic Ready, Multi-Branch Enabled)
-- Seeds default clinic, primary branch, clinic settings, and all 12 services.
-- ============================================================================

with upserted_clinic as (
  insert into public.clinics (
    id, name, slug, tagline, phone, email, gstin, registration_number,
    address, city, state, country, currency_code, currency_symbol, timezone
  )
  values (
    '11111111-1111-4111-8111-111111111111',
    'Moyo Dental Clinic',
    'moyo-dental-main',
    'Precision Smile & Comprehensive Dental Care',
    '+91 98765 43210',
    'care@moyodental.in',
    '27AABCM1234F1Z5',
    'DCI-MH-2026-0842',
    '204 Azure Medical Arcade, Bandra West',
    'Mumbai',
    'Maharashtra',
    'India',
    'INR',
    '₹',
    'Asia/Kolkata'
  )
  on conflict (slug) do update set name = excluded.name
  returning id
),
upserted_branch as (
  insert into public.branches (
    id, clinic_id, name, code, phone, email, address, city, state, postal_code, is_primary
  )
  values (
    '22222222-2222-4222-8222-222222222222',
    '11111111-1111-4111-8111-111111111111',
    'Bandra West Main Branch',
    'MUM-BW-01',
    '+91 98765 43210',
    'bandra@moyodental.in',
    '204 Azure Medical Arcade, Linking Road, Bandra West',
    'Mumbai',
    'Maharashtra',
    '400050',
    true
  )
  on conflict (clinic_id, code) do update set name = excluded.name
  returning id
)
insert into public.clinic_settings (
  clinic_id, gst_enabled, default_gst_rate, invoice_prefix, receipt_prefix,
  prescription_prefix, appointment_prefix, default_slot_duration_minutes
)
values (
  '11111111-1111-4111-8111-111111111111', true, 18.00, 'MDC-INV', 'MDC-RCPT', 'MDC-RX', 'MDC-APT', 30
)
on conflict (clinic_id) do nothing;

-- Seed all 12 Dental Services required by the catalog
insert into public.services (clinic_id, name, slug, category, description, price, duration_minutes, tax_rate, sort_order)
values
  ('11111111-1111-4111-8111-111111111111', 'Teeth Cleaning', 'teeth-cleaning', 'preventive', 'Ultrasonic scaling, plaque & tartar removal, and enamel polishing.', 1200.00, 30, 0.00, 1),
  ('11111111-1111-4111-8111-111111111111', 'Teeth Whitening', 'teeth-whitening', 'cosmetic', 'In-office LED laser whitening for up to 6 shades brighter smile.', 6500.00, 45, 18.00, 2),
  ('11111111-1111-4111-8111-111111111111', 'Tooth Filling', 'tooth-filling', 'restorative', 'Tooth-colored composite resin restoration for cavities and decay.', 1800.00, 30, 0.00, 3),
  ('11111111-1111-4111-8111-111111111111', 'Root Canal Treatment', 'root-canal-treatment', 'endodontics', 'Painless rotary endodontic therapy to save infected natural teeth.', 5500.00, 60, 0.00, 4),
  ('11111111-1111-4111-8111-111111111111', 'Dental Implants', 'dental-implants', 'implantology', 'Biocompatible titanium implant placement with ceramic crown.', 28000.00, 90, 0.00, 5),
  ('11111111-1111-4111-8111-111111111111', 'Braces', 'braces', 'orthodontics', 'Precision metal, ceramic, or clear aligner orthodontic correction.', 35000.00, 45, 0.00, 6),
  ('11111111-1111-4111-8111-111111111111', 'Tooth Extraction', 'tooth-extraction', 'oral_surgery', 'Gentle atraumatic and wisdom tooth surgical extraction.', 2000.00, 30, 0.00, 7),
  ('11111111-1111-4111-8111-111111111111', 'Crowns and Bridges', 'crowns-and-bridges', 'prosthodontics', 'Custom Zirconia and E-max porcelain crowns and multi-unit bridges.', 8500.00, 45, 0.00, 8),
  ('11111111-1111-4111-8111-111111111111', 'Pediatric Dentistry', 'pediatric-dentistry', 'pediatric', 'Child-friendly dental checkups, fluoride varnish, and pit sealants.', 1000.00, 30, 0.00, 9),
  ('11111111-1111-4111-8111-111111111111', 'Gum Treatment', 'gum-treatment', 'periodontics', 'Deep curettage, laser gum contouring, and periodontal care.', 4200.00, 45, 0.00, 10),
  ('11111111-1111-4111-8111-111111111111', 'Dentures', 'dentures', 'prosthodontics', 'BPS flexible partial and full arch dentures crafted for comfort.', 18000.00, 60, 0.00, 11),
  ('11111111-1111-4111-8111-111111111111', 'Cosmetic Dentistry', 'cosmetic-dentistry', 'cosmetic', 'Digital smile design, porcelain veneers, and diastema closure.', 14000.00, 60, 18.00, 12)
on conflict (clinic_id, slug) do nothing;

-- >>> verify_schema_and_rls.sql
-- ============================================================================
-- Schema & RLS Verification Queries (Run against local Supabase / PostgreSQL)
-- ============================================================================

-- 1. Verify all 25 required tables exist in public schema
select expected_table,
       (to_regclass('public.' || expected_table) is not null) as exists_ok
from unnest(array[
  'profiles','clinics','clinic_members','branches','patients','doctors','staff',
  'services','doctor_services','doctor_schedules','appointments','appointment_status_history',
  'medical_records','treatments','prescriptions','prescription_items','invoices','invoice_items',
  'payments','expenses','notifications','reviews','clinic_settings','document_storage','audit_logs'
]) as expected_table;

-- 2. Verify RLS is enabled on every single table
select tablename, rowsecurity
from pg_tables
where schemaname = 'public'
order by tablename;

-- 3. Verify GIST double-booking exclusion constraint exists
select conname, contype
from pg_constraint
where conrelid = 'public.appointments'::regclass
  and conname = 'excl_doctor_no_double_booking';
