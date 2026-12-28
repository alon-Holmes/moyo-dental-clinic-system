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
