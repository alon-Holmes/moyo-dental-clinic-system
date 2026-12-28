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
