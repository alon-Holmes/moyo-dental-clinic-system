# Premium Dental Clinic Management System — Architecture & Implementation Plan

## 1. System Overview

A multi-role, multi-tenant-ready (single clinic by default, multi-clinic & branch schema built-in) **Dental Clinic Management and Appointment Booking System** built with **Flutter (Android + Responsive Web)** and **Supabase (PostgreSQL + Auth + Storage + Edge Functions + Realtime)**.

### Visual Identity (Matched to Reference Design)
- **Primary**: Sky Blue (`#269CD1` / `#29A5DB`)
- **Secondary**: Cyan (`#38C6E8` / `#1B7DA0`)
- **Surfaces (Light)**: Ice White (`#F5FAFD` background, `#FFFFFF` cards, `#EBF6FB` soft cyan containers)
- **Surfaces (Dark)**: Deep Clinical Navy (`#0B1622` background, `#122334` cards, `#1A3147` elevated surfaces)
- **Typography**: `Plus Jakarta Sans` / `Inter` via `google_fonts`
- **Signature Components**: Layered upcoming-appointment cards, pill service chips with circular thumbnails, rounded-square doctor avatar cards, rotated-diamond (`+`) center bottom-navigation FAB, weekly horizontal date-pill schedule strip, 3-column slot grid, and `>>>` pill CTA buttons.

## 2. Monorepo Structure

```
dental_clinic_system/
├── .env.example
├── README.md
├── docs/
│   ├── ARCHITECTURE.md
│   ├── DATABASE.md
│   ├── WHATSAPP_SETUP.md
│   ├── INSTALLATION.md
│   ├── DEPLOYMENT.md
│   └── TESTING_REPORT.md
├── supabase/
│   ├── config.toml
│   ├── seed.sql
│   ├── migrations/
│   │   ├── 202612270001_core_extensions_and_enums.sql
│   │   ├── 202612270002_tenants_and_users.sql
│   │   ├── 202612270003_services_and_schedules.sql
│   │   ├── 202612270004_appointments_and_clinical.sql
│   │   ├── 202612270005_billing_payments_expenses.sql
│   │   ├── 202612270006_notifications_reviews_settings_audit.sql
│   │   ├── 202612270007_functions_triggers_concurrency.sql
│   │   └── 202612270008_rls_and_storage_policies.sql
│   ├── functions/
│   │   ├── _shared/cors.ts
│   │   ├── _shared/supabase_admin.ts
│   │   ├── admin-create-staff/index.ts
│   │   ├── whatsapp-send/index.ts
│   │   └── appointment-reminders/index.ts
│   └── tests/
│       └── verify_schema_and_rls.sql
└── flutter_app/
    ├── lib/
    │   ├── core/
    │   │   ├── config/        # EnvConfig, SupabaseConfig
    │   │   ├── constants/     # AppConstants, DentalServicesCatalog
    │   │   ├── routing/       # GoRouter + role-based guards
    │   │   ├── services/      # SupabaseService, AuthService, WhatsAppService, PrintService, PdfExportService, PngExportService, NotificationService
    │   │   ├── theme/         # AppColors, AppTheme (Light + Dark), AppGradients
    │   │   └── utils/         # Currency (INR ₹), GST calculator, Date/Slot helpers, Validators
    │   ├── shared/
    │   │   ├── models/        # Immutable domain models (Clinic, Profile, Patient, Doctor, Service, Appointment, MedicalRecord, Treatment, Prescription, Invoice, Payment, Expense, Notification, Review, AuditLog)
    │   │   ├── providers/     # AuthProvider, ThemeProvider, ClinicContextProvider, DemoFallbackRepository
    │   │   ├── repositories/  # ClinicRepository (Supabase-backed with deterministic local state fallback when unconfigured)
    │   │   └── widgets/       # Premium cards, DiamondNavBar, StatusChip, EmptyState, ErrorBanner, ResponsiveScaffold
    │   └── features/
    │       ├── authentication/ # Onboarding, SignIn, SignUp, ForgotPassword, Google OAuth
    │       ├── patient/        # Patient Home, Doctor Directory, Booking Flow, Patient Profile & Medical Vault, Invoices/Payments
    │       ├── doctor/         # Doctor Dashboard, Queue, Consultation/Diagnosis/Prescription Editor, Availability Manager
    │       ├── receptionist/   # Front-desk Check-In, Patient Registration, Walk-in Booking, Billing & Thermal Receipt
    │       ├── admin/          # Responsive Web/Tablet/Mobile Admin Panel (KPIs, Charts, CRUD for Staff/Doctors/Services/Expenses/Reports/Settings)
    │       ├── billing/        # INR ₹ GST/Non-GST Invoice Builder, Payment Entry
    │       ├── export_print/   # Document Preview, PDF A4 Export, High-Res PNG Export, A4 & Bluetooth ESC/POS Thermal Print, Share Sheet & WhatsApp
    │       └── notifications/  # Realtime Notification Feed & Preferences
    └── test/                   # Comprehensive unit, widget, security & export tests
```

## 3. Architecture Decisions & Safe Defaults
- **Offline / Unconfigured Demo Mode + Live Supabase Mode**: Because live Supabase credentials (`SUPABASE_URL`, `SUPABASE_ANON_KEY`) are environment-injected and may not exist during offline evaluation or automated widget tests, `ClinicRepository` seamlessly operates against live Supabase when configured (`EnvConfig.isSupabaseConfigured`) and provides an in-memory transactional repository (including real concurrency lock checks, GST calculations, role isolation, and PDF/PNG generation) in Demo/Sandbox mode, clearly indicating mode in Settings.
- **Double-Booking Prevention**: Enforced in PostgreSQL via a partial unique index (`uq_appointments_doctor_slot_active`) + `EXCLUDE USING gist` time-range constraint on `(doctor_id, tstzrange(starts_at, ends_at))` where `status NOT IN ('cancelled', 'no_show')` AND a `SECURITY DEFINER` RPC `book_appointment_atomic(...)` that acquires `pg_advisory_xact_lock` on `(doctor_id, appointment_date)`.
- **Role-Based Access Control**: Never relies solely on UI routing. Every table has strict RLS helper functions (`is_clinic_member`, `has_clinic_role`, `is_assigned_doctor_for_patient`). Receptionists cannot read `medical_records`, `prescriptions`, or `clinic_settings` financial secrets.
- **Currency & Tax**: INR (`₹`) formatting (`en_IN` grouping, e.g. `₹1,25,000.00`), configurable GST (`0%`, `5%`, `12%`, `18%` split into CGST/SGST or IGST) and Non-GST billing modes.
