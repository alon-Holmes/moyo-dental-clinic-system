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
