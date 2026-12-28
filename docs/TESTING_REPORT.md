# Testing & Security Verification Report

## 1. Automated Verification Summary
| Check | Scope | Result | Notes |
|---|---|---|---|
| `flutter analyze` | All Dart sources under `lib/` & `test/` | **PASS (0 issues)** | Verified clean static analysis |
| `flutter test` (`unit_clinic_logic_test.dart`) | 8 unit tests: INR `₹` formatting, CGST/SGST/Non-GST math, double-booking concurrency guard, RBAC medical-record isolation, partial/full payments + overpayment guard, validators, Click-to-WhatsApp URI | **PASS (8/8)** | All assertions verified |
| `flutter test` (`export_print_test.dart`) | 2 tests: A4 PDF generation (`%PDF-`) for all 9 report types with `DejaVuSans` Unicode `₹` font + ESC/POS 80mm thermal byte generation | **PASS (2/2)** | Verified `%PDF-` headers & >800 bytes per document |
| `flutter test` (`widget_test.dart`) | 2 widget/E2E tests: Onboarding -> SignIn -> Patient Portal -> Logout -> Desktop Web Admin (`1280x800`) responsive rail; `DocumentExportSheet` PNG/PDF/Print/WhatsApp UI | **PASS (2/2)** | Verified on mobile `412x915` and desktop `1280x800` |
| Static Security & Schema Audit | Secret scan of `lib/`, presence of all 25 tables, `excl_doctor_no_double_booking`, `pg_advisory_xact_lock` | **PASS** | 0 secret leaks, 25/25 tables present |
| `flutter build web --release` | Responsive Web Admin & Portal bundle | **PASS** | Output in `flutter_app/build/web` |
| `flutter build apk --release` | Android Release APK | **PASS (66.0 MB)** | Output in `build/app/outputs/flutter-apk/app-release.apk` |
| `flutter build appbundle --release` | Android Release AAB | **PASS (64.2 MB)** | Output in `build/app/outputs/bundle/release/app-release.aab` |

## 2. Features Requiring Live Credentials / Physical Hardware (Documented Untested Live)
Because live external credentials and physical hardware are not connected in this offline sandbox VM, the following integrations are implemented, statically verified, and gracefully guarded, **but not live-executed**:
- **Live Supabase Auth, Google OAuth & Live PostgreSQL RLS Execution**: Requires `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `GOOGLE_WEB_CLIENT_ID`, and running `supabase db push` + `supabase/tests/verify_schema_and_rls.sql` against a live Supabase project.
- **Live WhatsApp Business Cloud API Delivery**: `supabase/functions/whatsapp-send/index.ts` and `WhatsAppService` are implemented; live Meta Graph API delivery requires `WHATSAPP_CLOUD_API_TOKEN` and `WHATSAPP_PHONE_NUMBER_ID` in Supabase Secrets (Click-to-WhatsApp `wa.me` fallback is tested via unit tests).
- **Physical Bluetooth ESC/POS Thermal Printer & Android Share Sheet Hardware**: ESC/POS byte generation is verified (`export_print_test.dart`); physical Bluetooth pairing requires an Android device paired with a 58mm/80mm thermal printer.
