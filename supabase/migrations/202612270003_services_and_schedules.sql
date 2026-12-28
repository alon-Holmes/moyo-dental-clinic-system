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
