# Moyo Dental Clinic — Premium Dental Clinic Management & Appointment Booking System

A production-oriented multi-role Dental Clinic Management & Appointment Booking System built with **Flutter (Android & Responsive Web)** and **Supabase (PostgreSQL, Auth, Storage, Edge Functions, Realtime)**.

## Core Modules
1. **Patient Application (Android & Web)**: Sky-Blue/Cyan clinical UI with 3D dental onboarding, upcoming appointment stacked card, 12 dental services, doctor directory, slot booking with double-booking prevention, profile, medical history, allergies, prescriptions, documents, invoices, and Light/Dark themes.
2. **Doctor Dashboard**: Today's & upcoming queue, authorized assigned-patient medical records, clinical diagnosis, follow-up scheduling, prescription creator, and schedule/availability management.
3. **Receptionist Dashboard**: Walk-in patient registration, search, check-in, rescheduling, doctor availability board, GST/Non-GST INR `₹` billing, payment receipts, thermal printing, and WhatsApp sharing. (Strictly excluded from confidential clinical records & admin settings.)
4. **Clinic Admin & Responsive Web Admin Panel**: 8 real-time KPI cards, `fl_chart` revenue vs expenses bar analytics, paginated/filterable appointments, doctors/staff provisioning, 12-service catalog CRUD, expenses, WhatsApp & billing settings, and immutable audit logs.
5. **Supabase Backend**: 8 SQL migrations covering all 25 tables, `btree_gist` exclusion constraint + `pg_advisory_xact_lock` booking RPC, strict RLS policies, storage bucket policies, and 3 Deno Edge Functions (`admin-create-staff`, `whatsapp-send`, `appointment-reminders`).
6. **PDF, PNG, Printing & WhatsApp**: Branded A4 PDFs for all 9 report types, high-res PNG capture export, A4 print preview, 58mm/80mm ESC/POS Bluetooth thermal receipt printing, Android Share Sheet, and WhatsApp Cloud API + Click-to-WhatsApp fallback.

## Quick Start
See [docs/INSTALLATION.md](docs/INSTALLATION.md), [docs/DATABASE.md](docs/DATABASE.md), [docs/WHATSAPP_SETUP.md](docs/WHATSAPP_SETUP.md), [docs/DEPLOYMENT.md](docs/DEPLOYMENT.md), and [docs/TESTING_REPORT.md](docs/TESTING_REPORT.md).
