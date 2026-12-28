import { corsHeaders, jsonResponse } from '../_shared/cors.ts';
import { getSupabaseClients } from '../_shared/supabase_admin.ts';

type MessageType =
  | 'appointment_confirmation'
  | 'appointment_reminder'
  | 'appointment_cancellation'
  | 'invoice_share'
  | 'payment_receipt'
  | 'prescription_share'
  | 'treatment_report';

interface WhatsAppRequest {
  clinicId: string;
  recipientPhone: string;
  messageType: MessageType;
  templateName?: string;
  textBody: string;
  documentUrl?: string;
  documentFilename?: string;
  referenceId?: string;
}

function normalizePhone(phone: string): string {
  const digits = phone.replace(/[^0-9]/g, '');
  if (digits.length === 10) return `91${digits}`; // Default India country code if 10 digits
  return digits;
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }
  if (req.method !== 'POST') {
    return jsonResponse({ error: 'Method not allowed' }, 405);
  }

  try {
    const authHeader = req.headers.get('Authorization');
    if (!authHeader) return jsonResponse({ error: 'Missing Authorization header' }, 401);

    const { userClient, adminClient } = getSupabaseClients(authHeader);
    const { data: userData, error: userErr } = await userClient.auth.getUser();
    if (userErr || !userData.user) {
      return jsonResponse({ error: 'Unauthorized' }, 401);
    }

    const body = (await req.json()) as WhatsAppRequest;
    if (!body.clinicId || !body.recipientPhone || !body.textBody || !body.messageType) {
      return jsonResponse({ error: 'Missing required fields' }, 400);
    }

    // Verify caller belongs to the clinic with staff/doctor/admin privileges
    const { data: member } = await adminClient
      .from('clinic_members')
      .select('role, is_active')
      .eq('clinic_id', body.clinicId)
      .eq('user_id', userData.user.id)
      .single();

    if (!member || !member.is_active || !['super_admin', 'clinic_admin', 'doctor', 'receptionist'].includes(member.role)) {
      return jsonResponse({ error: 'Forbidden: clinic staff role required' }, 403);
    }

    const normalizedPhone = normalizePhone(body.recipientPhone);
    if (normalizedPhone.length < 10) {
      return jsonResponse({ error: 'Invalid recipient phone number' }, 400);
    }

    const fallbackUrl = `https://wa.me/${normalizedPhone}?text=${encodeURIComponent(body.textBody)}`;

    const waToken = Deno.env.get('WHATSAPP_CLOUD_API_TOKEN');
    const waPhoneIdFromEnv = Deno.env.get('WHATSAPP_PHONE_NUMBER_ID');

    const { data: settings } = await adminClient
      .from('clinic_settings')
      .select('whatsapp_enabled, whatsapp_phone_number_id')
      .eq('clinic_id', body.clinicId)
      .maybeSingle();

    const phoneNumberId = settings?.whatsapp_phone_number_id || waPhoneIdFromEnv;

    if (!waToken || !phoneNumberId || settings?.whatsapp_enabled === false) {
      return jsonResponse({
        sent: false,
        configured: false,
        mode: 'click_to_whatsapp_fallback',
        fallbackUrl,
        message: 'WhatsApp Business Cloud API credentials are not configured on the server; use click-to-WhatsApp link.',
      }, 200);
    }

    const graphPayload = body.documentUrl
      ? {
          messaging_product: 'whatsapp',
          to: normalizedPhone,
          type: 'document',
          document: {
            link: body.documentUrl,
            caption: body.textBody,
            filename: body.documentFilename ?? 'MoyoDentalDocument.pdf',
          },
        }
      : {
          messaging_product: 'whatsapp',
          to: normalizedPhone,
          type: 'text',
          text: { preview_url: false, body: body.textBody },
        };

    const waRes = await fetch(`https://graph.facebook.com/v21.0/${phoneNumberId}/messages`, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${waToken}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(graphPayload),
    });

    const waJson = await waRes.json();

    await adminClient.from('audit_logs').insert({
      clinic_id: body.clinicId,
      actor_user_id: userData.user.id,
      actor_role: member.role,
      action: 'WHATSAPP_SEND',
      table_name: 'notifications',
      record_id: body.referenceId ?? null,
      new_data: {
        messageType: body.messageType,
        recipientLast4: normalizedPhone.slice(-4),
        ok: waRes.ok,
      },
    });

    if (!waRes.ok) {
      return jsonResponse({
        sent: false,
        configured: true,
        error: waJson?.error?.message ?? 'WhatsApp API delivery failed',
        fallbackUrl,
      }, 502);
    }

    return jsonResponse({
      sent: true,
      configured: true,
      messageId: waJson?.messages?.[0]?.id ?? null,
      fallbackUrl,
    }, 200);
  } catch (err) {
    return jsonResponse({ error: err instanceof Error ? err.message : 'Internal error' }, 500);
  }
});
