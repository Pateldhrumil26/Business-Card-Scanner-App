import { serve } from 'https://deno.land/std@0.168.0/http/server.ts';
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
};

function jsonResponse(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });
}

serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
    const supabaseAnonKey = Deno.env.get('SUPABASE_ANON_KEY') ?? '';
    const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';

    if (!supabaseUrl || !serviceRoleKey) {
      return jsonResponse({ success: false, message: 'Server configuration error.' }, 500);
    }

    const authHeader = req.headers.get('Authorization');
    if (!authHeader) {
      return jsonResponse({ success: false, message: 'Missing authorization header.' }, 401);
    }

    // 1. Verify caller identity using their JWT
    const userClient = createClient(supabaseUrl, supabaseAnonKey, {
      global: { headers: { Authorization: authHeader } },
    });

    const { data: { user: caller }, error: authError } = await userClient.auth.getUser();
    if (authError || !caller) {
      return jsonResponse({ success: false, message: 'Invalid or expired token.' }, 401);
    }

    // 2. Create Service Role admin client & verify caller is an active Admin in DB
    const adminClient = createClient(supabaseUrl, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    const { data: callerProfile, error: profileError } = await adminClient
      .from('profiles')
      .select('id, role, is_active')
      .eq('id', caller.id)
      .single();

    if (profileError || !callerProfile || callerProfile.role !== 'admin' || !callerProfile.is_active) {
      return jsonResponse({ success: false, message: 'Forbidden: Admin privileges required.' }, 403);
    }

    const body = await req.json();
    const action = body.action;

    // ------------------------------------------------------------------------
    // ACTION: CREATE USER
    // ------------------------------------------------------------------------
    if (action === 'create_user') {
      const name = String(body.name ?? '').trim();
      const email = String(body.email ?? '').trim().toLowerCase();
      const mobile = String(body.mobile ?? '').trim();
      const password = String(body.password ?? '');

      if (!name || !email || password.length < 6) {
        return jsonResponse(
          { success: false, message: 'Name, valid email, and password (min 6 chars) are required.' },
          400,
        );
      }

      const { data: createdAuth, error: createErr } = await adminClient.auth.admin.createUser({
        email,
        password,
        email_confirm: true,
        user_metadata: { name, mobile },
      });

      if (createErr || !createdAuth.user) {
        return jsonResponse(
          { success: false, message: createErr?.message ?? 'Failed to create user.' },
          400,
        );
      }

      // Ensure profile row exists with strict role = 'user'
      const { data: profile, error: upsertErr } = await adminClient
        .from('profiles')
        .upsert({
          id: createdAuth.user.id,
          name,
          email,
          mobile,
          role: 'user',
          is_active: true,
        })
        .select()
        .single();

      if (upsertErr) {
        return jsonResponse({ success: false, message: upsertErr.message }, 400);
      }

      return jsonResponse({ success: true, user: profile }, 201);
    }

    // ------------------------------------------------------------------------
    // ACTION: UPDATE USER PROFILE
    // ------------------------------------------------------------------------
    if (action === 'update_user') {
      const userId = String(body.userId ?? '').trim();
      const name = String(body.name ?? '').trim();
      const mobile = String(body.mobile ?? '').trim();
      const isActive = typeof body.isActive === 'boolean' ? body.isActive : undefined;

      if (!userId || !name) {
        return jsonResponse({ success: false, message: 'userId and name are required.' }, 400);
      }

      if (userId === caller.id && isActive === false) {
        return jsonResponse({ success: false, message: 'You cannot deactivate your own admin account.' }, 400);
      }

      const authUpdate: Record<string, unknown> = {
        user_metadata: { name, mobile },
      };
      if (isActive !== undefined) {
        authUpdate.ban_duration = isActive ? 'none' : '876000h';
      }

      const { error: authUpdErr } = await adminClient.auth.admin.updateUserById(userId, authUpdate);
      if (authUpdErr) {
        return jsonResponse({ success: false, message: authUpdErr.message }, 400);
      }

      const profileUpdate: Record<string, unknown> = { name, mobile };
      if (isActive !== undefined) {
        profileUpdate.is_active = isActive;
      }

      const { data: updatedProfile, error: profUpdErr } = await adminClient
        .from('profiles')
        .update(profileUpdate)
        .eq('id', userId)
        .select()
        .single();

      if (profUpdErr) {
        return jsonResponse({ success: false, message: profUpdErr.message }, 400);
      }

      return jsonResponse({ success: true, user: updatedProfile }, 200);
    }

    // ------------------------------------------------------------------------
    // ACTION: TOGGLE USER STATUS (ACTIVATE / DEACTIVATE)
    // ------------------------------------------------------------------------
    if (action === 'toggle_status') {
      const userId = String(body.userId ?? '').trim();
      const isActive = Boolean(body.isActive);

      if (!userId) {
        return jsonResponse({ success: false, message: 'userId is required.' }, 400);
      }
      if (userId === caller.id && !isActive) {
        return jsonResponse({ success: false, message: 'You cannot deactivate your own admin account.' }, 400);
      }

      const { error: authUpdErr } = await adminClient.auth.admin.updateUserById(userId, {
        ban_duration: isActive ? 'none' : '876000h',
      });
      if (authUpdErr) {
        return jsonResponse({ success: false, message: authUpdErr.message }, 400);
      }

      const { data: updatedProfile, error: profUpdErr } = await adminClient
        .from('profiles')
        .update({ is_active: isActive })
        .eq('id', userId)
        .select()
        .single();

      if (profUpdErr) {
        return jsonResponse({ success: false, message: profUpdErr.message }, 400);
      }

      return jsonResponse({ success: true, user: updatedProfile }, 200);
    }

    return jsonResponse({ success: false, message: 'Unsupported action.' }, 400);
  } catch (error) {
    return jsonResponse(
      { success: false, message: error instanceof Error ? error.message : 'Unexpected server error.' },
      500,
    );
  }
});
