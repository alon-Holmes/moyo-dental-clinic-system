#!/usr/bin/env bash
set -euo pipefail

PROJECT_REF="${1:-rjgqkoilgkwochghxlps}"

echo "==> Linking Supabase project: $PROJECT_REF"
npx supabase login
npx supabase link --project-ref "$PROJECT_REF"

echo "==> Pushing all 8 PostgreSQL migrations + RLS..."
npx supabase db push

echo "==> Seeding Moyo Dental Clinic + 12 Dental Services..."
npx supabase db query --linked -f supabase/seed.sql || echo "Run supabase/seed.sql in Supabase SQL Editor if db query needs DB password."

echo "==> Generating CRON_SECRET and deploying Edge Functions..."
CRON_VAL="$(openssl rand -hex 24)"
npx supabase secrets set CRON_SECRET="$CRON_VAL"
npx supabase functions deploy admin-create-staff --no-verify-jwt=false
npx supabase functions deploy whatsapp-send --no-verify-jwt=false
npx supabase functions deploy appointment-reminders --no-verify-jwt=false

echo "==> Done! All migrations and Edge Functions deployed to $PROJECT_REF."
