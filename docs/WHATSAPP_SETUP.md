# WhatsApp Business Cloud API Setup Guide

## Architecture
- **Security rule**: Never place Meta WhatsApp Cloud API access tokens (`WHATSAPP_CLOUD_API_TOKEN`) inside Flutter client code or `.env` bundled into the APK/Web app.
- All automated messages flow through the protected Supabase Edge Function: `supabase/functions/whatsapp-send/index.ts`.
- When WhatsApp Cloud API credentials are not yet configured, `WhatsAppService` seamlessly falls back to an instant **Click-to-WhatsApp (`https://wa.me/...`)** link so receptionists and patients can still share confirmations, invoices, receipts, and prescriptions immediately.

## Setup Steps (Meta Cloud API + Supabase Secrets)
1. Create a Meta App in the [Meta Developer Portal](https://developers.facebook.com/) and add the **WhatsApp** product.
2. Note your **Phone Number ID** and **WhatsApp Business Account ID**.
3. Generate a permanent **System User Access Token** with `whatsapp_business_messaging` permission.
4. Set server-only secrets in Supabase:
   ```bash
   supabase secrets set \
     WHATSAPP_CLOUD_API_TOKEN="EAAG..." \
     WHATSAPP_PHONE_NUMBER_ID="123456789012345" \
     WHATSAPP_BUSINESS_ACCOUNT_ID="987654321098765"
   ```
5. Deploy Edge Functions:
   ```bash
   supabase functions deploy whatsapp-send
   supabase functions deploy appointment-reminders
   ```
6. Open **Admin Dashboard -> Settings & Audit** and toggle **WhatsApp Cloud API Enabled**.

## Supported Message Types
- `appointment_confirmation`
- `appointment_reminder`
- `appointment_cancellation`
- `invoice_share`
- `payment_receipt`
- `prescription_share` (requires confirmation dialog in UI due to PHI/confidentiality)
- `treatment_report`
