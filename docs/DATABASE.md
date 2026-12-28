# Moyo Dental Clinic — Database & Security Architecture

## 1. Multi-Tenant & Single-Clinic Design
All domain records carry `clinic_id` (and `branch_id` where relevant). By default, `seed.sql` creates **Moyo Dental Clinic** (`slug: moyo-dental-main`) and its primary branch (`MUM-BW-01`). Adding future clinics or branches requires inserting rows into `clinics` and `branches`—no schema changes needed.

## 2. All 25 Tables
1. `profiles` — User display profile linked 1:1 to `auth.users`.
2. `clinics` — Tenant clinic master data, GSTIN, currency (`INR ₹`), timezone (`Asia/Kolkata`).
3. `clinic_members` — Role binding per clinic (`super_admin`, `clinic_admin`, `doctor`, `receptionist`, `patient`).
4. `branches` — Clinic branch locations.
5. `patients` — Patient demographics, allergies, chronic conditions, WhatsApp opt-in.
6. `doctors` — Doctor qualifications, specializations, fees, rating cache.
7. `staff` — Receptionist & Clinic Admin metadata.
8. `services` — Admin-manageable catalog of all 12 dental services.
9. `doctor_services` — Doctor-to-service mapping & custom pricing/duration overrides.
10. `doctor_schedules` — Weekly clinic hours, break windows, slot duration.
11. `appointments` — Bookings with `tstzrange` concurrency guard.
12. `appointment_status_history` — Automatic audit trail of appointment lifecycle changes.
13. `medical_records` — Confidential diagnoses, findings, tooth numbers, treatment plans.
14. `treatments` — Completed/planned dental procedures.
15. `prescriptions` — Issued prescriptions (`MDC-RX-...`).
16. `prescription_items` — Individual medication lines (dosage, frequency, duration).
17. `invoices` — INR `₹` GST / Non-GST invoices (`CGST`, `SGST`, `IGST`, computed `balance_amount`).
18. `invoice_items` — Line items linked to services/treatments.
19. `payments` — Payment receipts (`cash`, `upi`, `card`, `bank_transfer`, `insurance`, `other`).
20. `expenses` — Clinic operational expenses.
21. `notifications` — In-app, push, WhatsApp, and email notifications.
22. `reviews` — Verified patient ratings (automatically recomputes `doctors.rating_avg`).
23. `clinic_settings` — Tax, numbering prefixes, WhatsApp Cloud API config, print paper size.
24. `document_storage` — Metadata for uploaded X-rays, lab reports, consent forms.
25. `audit_logs` — Immutable security & clinical audit trail (`SELECT` only for admins; no `UPDATE`/`DELETE`).

## 3. Double-Booking Prevention
- **Exclusion Constraint**: `excl_doctor_no_double_booking` using `btree_gist` over `(doctor_id WITH =, tstzrange(starts_at, ends_at, '[)') WITH &&)` excluding `cancelled`, `no_show`, and `rescheduled` appointments.
- **Advisory Lock RPC**: `book_appointment_atomic` acquires `pg_advisory_xact_lock(hashtext(doctor_id || ':' || appointment_date))` so simultaneous transactions serialize cleanly.

## 4. Row Level Security (RLS) Matrix
| Resource | Patient | Doctor | Receptionist | Clinic Admin |
|---|---|---|---|---|
| `patients` | Own only | Assigned patients | Read/Write clinic patients | Full clinic |
| `appointments` | Own only | Assigned doctor | Read/Write clinic | Full clinic |
| `medical_records` | Own only | Assigned patients ONLY | **DENIED** | Full clinic |
| `prescriptions` | Own only | Assigned patients | **DENIED** | Full clinic |
| `invoices` / `payments` | Own read | Denied | Read/Write clinic | Full clinic |
| `expenses` / `clinic_settings` / `audit_logs` | Denied | Denied | **DENIED** | Full clinic |
