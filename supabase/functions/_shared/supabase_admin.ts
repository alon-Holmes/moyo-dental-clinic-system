import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.49.1';

export function getSupabaseClients(authHeader: string | null) {
  const url = Deno.env.get('SUPABASE_URL') ?? '';
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY') ?? '';
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';

  if (!url || !anonKey || !serviceKey) {
    throw new Error('Missing server Supabase environment variables');
  }

  const userClient = createClient(url, anonKey, {
    global: { headers: authHeader ? { Authorization: authHeader } : {} },
  });

  const adminClient = createClient(url, serviceKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });

  return { userClient, adminClient };
}
