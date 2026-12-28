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
