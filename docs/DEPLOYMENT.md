# Deployment Guide (Supabase + Android Play Store + Web Admin)

## 1. Supabase Backend Deployment
1. Link your Supabase project:
   ```bash
   supabase link --project-ref YOUR_PROJECT_REF
   ```
2. Push all 8 SQL migrations (25 tables, GIST concurrency constraint, triggers, RLS, storage policies):
   ```bash
   supabase db push
   ```
3. Seed initial clinic, branch, settings, and 12 dental services:
   ```bash
   psql "$SUPABASE_DB_URL" -f supabase/seed.sql
   ```
4. Set Edge Function secrets and deploy functions:
   ```bash
   supabase secrets set CRON_SECRET="$(openssl rand -hex 24)"
   supabase functions deploy admin-create-staff
   supabase functions deploy whatsapp-send
   supabase functions deploy appointment-reminders
   ```
5. Enable Google OAuth in **Supabase Dashboard -> Authentication -> Providers -> Google**, adding `com.premiumdental.app://login-callback` and your Web Admin URL to Redirect URLs.

## 2. Android Release Signing
Configure `android/key.properties` with your Play App Signing upload keystore before publishing `build/app/outputs/bundle/release/app-release.aab` to Google Play Console.

## 3. Responsive Web Admin Panel Deployment
Build with compile-time environment defines:
```bash
flutter build web --release \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY
```
Deploy `flutter_app/build/web/` to Cloudflare Pages, Vercel, Netlify, or Firebase Hosting.
