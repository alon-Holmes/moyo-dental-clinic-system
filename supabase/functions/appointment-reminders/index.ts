import { corsHeaders, jsonResponse } from '../_shared/cors.ts';
import { getSupabaseClients } from '../_shared/supabase_admin.ts';

// Scheduled Edge Function (invoked via pg_cron or Supabase Cron)
// Sends 24-hour upcoming appointment notifications & optional WhatsApp reminders.
Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const cronSecret = Deno.env.get('CRON_SECRET');
    const providedSecret = req.headers.get('x-cron-secret');
    if (cronSecret && providedSecret !== cronSecret) {
      return jsonResponse({ error: 'Unauthorized cron invocation' }, 401);
    }

    const { adminClient } = getSupabaseClients(null);
    const now = new Date();
    const in24Hours = new Date(now.getTime() + 24 * 60 * 60 * 1000);

    const { data: appointments, error } = await adminClient
      .from('appointments')
      .select(`
        id, clinic_id, appointment_number, appointment_date, start_time,
        patients(id, user_id, full_name, phone, whatsapp_opt_in),
        doctors(full_name)
      `)
      .in('status', ['confirmed', 'pending'])
      .gte('starts_at', now.toISOString())
      .lte('starts_at', in24Hours.toISOString())
      .is('deleted_at', null);

    if (error) {
      return jsonResponse({ error: error.message }, 500);
    }

    let queued = 0;
    for (const appt of appointments ?? []) {
      const patient = Array.isArray(appt.patients) ? appt.patients[0] : appt.patients;
      const doctor = Array.isArray(appt.doctors) ? appt.doctors[0] : appt.doctors;
      if (!patient?.user_id) continue;

      await adminClient.from('notifications').insert({
        clinic_id: appt.clinic_id,
        user_id: patient.user_id,
        channel: 'in_app',
        title: 'Upcoming Dental Appointment Reminder',
        body: `Reminder: Your appointment (${appt.appointment_number}) with ${doctor?.full_name ?? 'your dentist'} is scheduled for ${appt.appointment_date} at ${appt.start_time}.`,
        category: 'reminder',
        reference_type: 'appointment',
        reference_id: appt.id,
      });
      queued++;
    }

    return jsonResponse({ success: true, remindersQueued: queued }, 200);
  } catch (err) {
    return jsonResponse({ error: err instanceof Error ? err.message : 'Internal error' }, 500);
  }
});
