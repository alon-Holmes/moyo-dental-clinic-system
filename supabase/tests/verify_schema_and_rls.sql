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
