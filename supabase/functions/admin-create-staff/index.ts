import { corsHeaders, jsonResponse } from '../_shared/cors.ts';
import { getSupabaseClients } from '../_shared/supabase_admin.ts';

interface CreateStaffPayload {
  clinicId: string;
  branchId?: string;
  email: string;
  password: string;
  fullName: string;
  phone?: string;
  role: 'doctor' | 'receptionist' | 'clinic_admin';
  designation?: string;
  qualification?: string;
  specialization?: string;
  experienceYears?: number;
  consultationFee?: number;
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
      return jsonResponse({ error: 'Unauthorized caller' }, 401);
    }

    const payload = (await req.json()) as CreateStaffPayload;
    if (!payload.clinicId || !payload.email || !payload.password || !payload.fullName || !payload.role) {
      return jsonResponse({ error: 'Missing required fields' }, 400);
    }
    if (!['doctor', 'receptionist', 'clinic_admin'].includes(payload.role)) {
      return jsonResponse({ error: 'Invalid staff role' }, 400);
    }
    if (payload.password.length < 8) {
      return jsonResponse({ error: 'Password must be at least 8 characters' }, 400);
    }

    // Verify caller is an active clinic_admin or super_admin in this clinic
    const { data: membership, error: memberErr } = await adminClient
      .from('clinic_members')
      .select('role, is_active')
      .eq('clinic_id', payload.clinicId)
      .eq('user_id', userData.user.id)
      .single();

    if (memberErr || !membership || !membership.is_active || !['super_admin', 'clinic_admin'].includes(membership.role)) {
      return jsonResponse({ error: 'Forbidden: admin role required' }, 403);
    }

    const { data: createdAuth, error: createErr } = await adminClient.auth.admin.createUser({
      email: payload.email.trim().toLowerCase(),
      password: payload.password,
      email_confirm: true,
      user_metadata: { full_name: payload.fullName.trim(), phone: payload.phone ?? '' },
      app_metadata: { provisioned_by_admin: true, role: payload.role },
    });

    if (createErr || !createdAuth.user) {
      return jsonResponse({ error: createErr?.message ?? 'Failed to create auth user' }, 400);
    }

    const newUserId = createdAuth.user.id;

    await adminClient.from('clinic_members').insert({
      clinic_id: payload.clinicId,
      branch_id: payload.branchId ?? null,
      user_id: newUserId,
      role: payload.role,
      invited_by: userData.user.id,
    });

    if (payload.role === 'doctor') {
      const code = `DOC-${crypto.randomUUID().slice(0, 6).toUpperCase()}`;
      await adminClient.from('doctors').insert({
        clinic_id: payload.clinicId,
        branch_id: payload.branchId ?? null,
        user_id: newUserId,
        doctor_code: code,
        full_name: payload.fullName.trim(),
        qualification: payload.qualification ?? 'BDS, MDS',
        specialization: payload.specialization ?? 'General Dentistry',
        experience_years: payload.experienceYears ?? 3,
        consultation_fee: payload.consultationFee ?? 500,
      });
    } else {
      const code = `STF-${crypto.randomUUID().slice(0, 6).toUpperCase()}`;
      await adminClient.from('staff').insert({
        clinic_id: payload.clinicId,
        branch_id: payload.branchId ?? null,
        user_id: newUserId,
        staff_code: code,
        full_name: payload.fullName.trim(),
        role: payload.role,
        designation: payload.designation ?? (payload.role === 'clinic_admin' ? 'Clinic Administrator' : 'Front Desk Receptionist'),
        phone: payload.phone ?? null,
        email: payload.email.trim().toLowerCase(),
      });
    }

    await adminClient.from('audit_logs').insert({
      clinic_id: payload.clinicId,
      actor_user_id: userData.user.id,
      actor_role: membership.role,
      action: 'ADMIN_CREATE_STAFF',
      table_name: 'clinic_members',
      record_id: newUserId,
      new_data: { email: payload.email, role: payload.role, full_name: payload.fullName },
    });

    return jsonResponse({ success: true, userId: newUserId, role: payload.role }, 201);
  } catch (err) {
    return jsonResponse({ error: err instanceof Error ? err.message : 'Internal server error' }, 500);
  }
});
