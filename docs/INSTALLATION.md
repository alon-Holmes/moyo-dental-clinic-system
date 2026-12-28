# Installation & Local Development Guide

## Prerequisites
- Flutter SDK `3.50.0+` (Dart `3.14.0+`)
- Android SDK (API 34–36, Java 17/21)
- Supabase CLI (optional for local Postgres/Edge Functions)

## 1. Clone & Configure Environment
```bash
cd dental_clinic_system
cp .env.example flutter_app/.env
```
Edit `flutter_app/.env` with your public Supabase & Google OAuth client identifiers (`SUPABASE_URL`, `SUPABASE_ANON_KEY`, `GOOGLE_WEB_CLIENT_ID`). **Never put `SUPABASE_SERVICE_ROLE_KEY` or `WHATSAPP_CLOUD_API_TOKEN` in `flutter_app/.env`.**

## 2. Install Flutter Dependencies & Run Tests
```bash
cd flutter_app
flutter pub get
flutter analyze
flutter test
```

## 3. Run Mobile or Responsive Web App
- **Android**: `flutter run`
- **Web Admin / Patient Portal**: `flutter run -d chrome`
- **Offline Sandbox Mode**: If `SUPABASE_URL` / `SUPABASE_ANON_KEY` are left as placeholders, the app runs in full-featured Sandbox Demo Mode with instant access to Patient, Doctor, Receptionist, and Admin portals.

## 4. Build Release Artifacts
```bash
flutter build apk --release
flutter build appbundle --release
flutter build web --release
```
