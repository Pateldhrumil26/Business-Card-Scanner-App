import { serve } from 'https://deno.land/std@0.168.0/http/server.ts';
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

function jsonResponse(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });
}

function toBase64Utf8(str: string): string {
  const bytes = new TextEncoder().encode(str);
  let binary = '';
  for (let i = 0; i < bytes.length; i++) {
    binary += String.fromCharCode(bytes[i]);
  }
  return btoa(binary);
}

async function readSmtpResponse(conn: Deno.Conn): Promise<{ code: number; text: string }> {
  const decoder = new TextDecoder();
  let full = '';
  const buf = new Uint8Array(4096);
  while (true) {
    const n = await conn.read(buf);
    if (n === null) break;
    full += decoder.decode(buf.subarray(0, n));
    const lines = full.split(/\r?\n/).filter((l) => l.length > 0);
    if (lines.length > 0) {
      const last = lines[lines.length - 1];
      if (/^\d{3} /.test(last)) {
        const code = Number(last.slice(0, 3));
        return { code, text: full };
      }
    }
  }
  return { code: 0, text: full };
}

async function smtpCommand(conn: Deno.Conn, cmd: string, expectedCode: number): Promise<void> {
  await conn.write(new TextEncoder().encode(`${cmd}\r\n`));
  const res = await readSmtpResponse(conn);
  if (res.code !== expectedCode) {
    throw new Error(`SMTP error on "${cmd.split(' ')[0]}": ${res.text.trim()}`);
  }
}

async function sendSmtpMail(opts: {
  host: string;
  port: number;
  secure: boolean;
  user: string;
  pass: string;
  from: string;
  to: string;
  subject: string;
  text: string;
  html: string;
}): Promise<void> {
  let conn: Deno.Conn = opts.secure
    ? await Deno.connectTls({ hostname: opts.host, port: opts.port })
    : await Deno.connect({ hostname: opts.host, port: opts.port });

  try {
    const greet = await readSmtpResponse(conn);
    if (greet.code !== 220) {
      throw new Error(`SMTP greeting failed: ${greet.text.trim()}`);
    }

    await smtpCommand(conn, 'EHLO localhost', 250);

    if (!opts.secure) {
      await smtpCommand(conn, 'STARTTLS', 220);
      conn = await Deno.startTls(conn as Deno.TcpConn, { hostname: opts.host });
      await smtpCommand(conn, 'EHLO localhost', 250);
    }

    await smtpCommand(conn, 'AUTH LOGIN', 334);
    await smtpCommand(conn, toBase64Utf8(opts.user), 334);
    await smtpCommand(conn, toBase64Utf8(opts.pass), 235);

    const fromMatch = opts.from.match(/<([^>]+)>/);
    const fromAddr = fromMatch ? fromMatch[1] : opts.user;

    await smtpCommand(conn, `MAIL FROM:<${fromAddr}>`, 250);
    await smtpCommand(conn, `RCPT TO:<${opts.to}>`, 250);
    await smtpCommand(conn, 'DATA', 354);

    const boundary = `----=_ScanX_${Date.now()}`;
    const message = [
      `From: ${opts.from}`,
      `To: <${opts.to}>`,
      `Subject: ${opts.subject}`,
      'MIME-Version: 1.0',
      `Content-Type: multipart/alternative; boundary="${boundary}"`,
      '',
      `--${boundary}`,
      'Content-Type: text/plain; charset="UTF-8"',
      'Content-Transfer-Encoding: base64',
      '',
      toBase64Utf8(opts.text),
      '',
      `--${boundary}`,
      'Content-Type: text/html; charset="UTF-8"',
      'Content-Transfer-Encoding: base64',
      '',
      toBase64Utf8(opts.html),
      '',
      `--${boundary}--`,
      '.',
    ].join('\r\n');

    await smtpCommand(conn, message, 250);
    try {
      await smtpCommand(conn, 'QUIT', 221);
    } catch (_) {}
  } finally {
    try {
      conn.close();
    } catch (_) {}
  }
}

async function sendWelcomeEmail(params: {
  name: string;
  email: string;
  password: string;
}): Promise<{ sent: boolean; error?: string }> {
  const host = Deno.env.get('SMTP_HOST') ?? '';
  const port = Number(Deno.env.get('SMTP_PORT') ?? '587');
  const secure = (Deno.env.get('SMTP_SECURE') ?? 'false').toLowerCase() === 'true';
  const user = Deno.env.get('SMTP_USER') ?? '';
  const pass = Deno.env.get('SMTP_PASS') ?? '';
  const from = Deno.env.get('SMTP_FROM') ?? (user ? `"ScanX" <${user}>` : '');

  if (!host || !user || !pass || !from) {
    return { sent: false, error: 'SMTP secrets are not configured.' };
  }

  try {
    const subject = 'Your ScanX Account Login Credentials';
    const text = [
      `Hello ${params.name},`,
      '',
      'Your ScanX account has been updated/created.',
      '',
      `Login Email ID: ${params.email}`,
      `Temporary Password: ${params.password}`,
      '',
      'Please sign in to the ScanX app using the credentials above and set your new password.',
      '',
      'Regards,',
      'ScanX — By CodnestX Business Systems',
    ].join('\n');

    const html = `
      <div style="font-family: Arial, sans-serif; max-width: 520px; margin: 0 auto; color: #0F172A; border: 1px solid #E2E8F0; border-radius: 12px; padding: 24px; background: #FFFFFF;">
        <h2 style="margin: 0 0 8px; color: #0F172A;">Welcome to ScanX</h2>
        <p style="margin: 0 0 16px; color: #64748B; font-size: 14px;">By CodnestX Business Systems</p>
        <p style="font-size: 14px; line-height: 1.5;">Hello <strong>${params.name}</strong>,</p>
        <p style="font-size: 14px; line-height: 1.5;">Use the login credentials below to access your ScanX account:</p>
        <div style="background: #F8FAFC; border: 1px solid #E2E8F0; border-radius: 8px; padding: 14px; margin: 16px 0;">
          <p style="margin: 4px 0; font-size: 14px;"><strong>Login Email ID:</strong> ${params.email}</p>
          <p style="margin: 4px 0; font-size: 14px;"><strong>Temporary Password:</strong> <code style="background: #E2E8F0; padding: 2px 6px; border-radius: 4px; font-weight: bold;">${params.password}</code></p>
        </div>
        <p style="font-size: 13px; color: #64748B; line-height: 1.5;">
          For security, you will be prompted to set a new password after signing in.
        </p>
      </div>
    `;

    await sendSmtpMail({
      host,
      port,
      secure,
      user,
      pass,
      from,
      to: params.email,
      subject,
      text,
      html,
    });

    return { sent: true };
  } catch (err) {
    return { sent: false, error: err instanceof Error ? err.message : String(err) };
  }
}

function generateTempPassword(length = 6): string {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghjkmnpqrstuvwxyz23456789';
  let result = '';
  const bytes = new Uint8Array(length);
  crypto.getRandomValues(bytes);
  for (let i = 0; i < length; i++) {
    result += chars[bytes[i] % chars.length];
  }
  return result;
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

    const body = await req.json();
    const action = body.action;

    // ------------------------------------------------------------------------
    // PUBLIC ACTION: FORGOT PASSWORD (SENDS NEW 6-CHAR TEMP PASSWORD TO EMAIL)
    // ------------------------------------------------------------------------
    if (action === 'forgot_password') {
      const rawIdentifier = String(body.identifier ?? body.email ?? '').trim().toLowerCase();
      if (!rawIdentifier) {
        return jsonResponse({ success: false, message: 'Email or Login ID is required.' }, 400);
      }
      const resolvedEmail = rawIdentifier.includes('@') ? rawIdentifier : `${rawIdentifier}@gmail.com`;

      const adminClient = createClient(supabaseUrl, serviceRoleKey, {
        auth: { autoRefreshToken: false, persistSession: false },
      });

      // Find user by email via Auth Admin listUsers
      let matchedUser: { id: string; email?: string; user_metadata?: Record<string, unknown> } | null = null;
      let page = 1;
      while (!matchedUser && page <= 10) {
        const { data: listData, error: listErr } = await adminClient.auth.admin.listUsers({
          page,
          perPage: 200,
        });
        if (listErr || !listData?.users?.length) break;
        matchedUser = listData.users.find(
          (u) => (u.email ?? '').trim().toLowerCase() === resolvedEmail,
        ) ?? null;
        if (listData.users.length < 200) break;
        page++;
      }

      if (!matchedUser) {
        return jsonResponse(
          { success: false, message: 'No account found with this email.' },
          404,
        );
      }

      const tempPassword = generateTempPassword(6);
      const existingMeta = matchedUser.user_metadata ?? {};
      const { error: updErr } = await adminClient.auth.admin.updateUserById(matchedUser.id, {
        password: tempPassword,
        email_confirm: true,
        user_metadata: { ...existingMeta, must_change_password: true },
      });

      if (updErr) {
        return jsonResponse({ success: false, message: updErr.message }, 400);
      }

      const targetName = String(existingMeta.name ?? resolvedEmail.split('@')[0]).trim();
      const emailResult = await sendWelcomeEmail({
        name: targetName,
        email: resolvedEmail,
        password: tempPassword,
      });

      if (!emailResult.sent) {
        return jsonResponse(
          { success: false, message: emailResult.error ?? 'Failed to send password email.' },
          500,
        );
      }

      return jsonResponse(
        {
          success: true,
          emailSent: true,
          message: `A new temporary password has been sent to ${resolvedEmail}.`,
        },
        200,
      );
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

    let { data: callerProfile, error: profileError } = await adminClient
      .from('profiles')
      .select('id, role, is_active')
      .eq('id', caller.id)
      .maybeSingle();

    if (profileError || !callerProfile) {
      const fallbackRes = await userClient
        .from('profiles')
        .select('id, role, is_active')
        .eq('id', caller.id)
        .maybeSingle();
      if (fallbackRes.data) {
        callerProfile = fallbackRes.data;
        profileError = null;
      }
    }

    if (profileError || !callerProfile || callerProfile.role !== 'admin' || !callerProfile.is_active) {
      const reason = profileError?.message ??
        (callerProfile
          ? `role=${callerProfile.role}, is_active=${callerProfile.is_active}`
          : `no profile for ${caller.id}`);
      return jsonResponse(
        { success: false, message: `Forbidden: Admin privileges required. (${reason})` },
        403,
      );
    }

    // ------------------------------------------------------------------------
    // ACTION: CREATE USER
    // ------------------------------------------------------------------------
    if (action === 'create_user') {
      const name = String(body.name ?? '').trim();
      const email = String(body.email ?? '').trim().toLowerCase();
      const mobile = String(body.mobile ?? '').trim();
      const password = String(body.password ?? '').trim();
      const geminiApiKey = String(body.geminiApiKey ?? '').trim();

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
        user_metadata: { name, mobile, gemini_api_key: geminiApiKey, must_change_password: true },
      });

      if (createErr || !createdAuth.user) {
        return jsonResponse(
          { success: false, message: createErr?.message ?? 'Failed to create user.' },
          400,
        );
      }

      // Ensure profile row exists with strict role = 'user'
      let { data: profile, error: upsertErr } = await adminClient
        .from('profiles')
        .upsert({
          id: createdAuth.user.id,
          name,
          email,
          mobile,
          gemini_api_key: geminiApiKey,
          role: 'user',
          is_active: true,
        })
        .select()
        .single();

      if (upsertErr) {
        // Trigger `handle_new_user` already inserts the profile row; fallback to reading/updating via admin JWT
        const fallbackProfile = await userClient
          .from('profiles')
          .select()
          .eq('id', createdAuth.user.id)
          .maybeSingle();

        if (fallbackProfile.data) {
          profile = fallbackProfile.data;
          upsertErr = null;
        } else {
          return jsonResponse({ success: false, message: upsertErr.message }, 400);
        }
      }

      const emailResult = await sendWelcomeEmail({ name, email, password });

      return jsonResponse(
        {
          success: true,
          user: profile,
          emailSent: emailResult.sent,
          emailError: emailResult.error,
        },
        201,
      );
    }

    // ------------------------------------------------------------------------
    // ACTION: UPDATE USER PROFILE
    // ------------------------------------------------------------------------
    if (action === 'update_user') {
      const userId = String(body.userId ?? '').trim();
      const name = String(body.name ?? '').trim();
      const mobile = String(body.mobile ?? '').trim();
      const hasGeminiKey = typeof body.geminiApiKey === 'string';
      const geminiApiKey = hasGeminiKey ? body.geminiApiKey.trim() : undefined;
      const isActive = typeof body.isActive === 'boolean' ? body.isActive : undefined;

      if (!userId || !name) {
        return jsonResponse({ success: false, message: 'userId and name are required.' }, 400);
      }

      if (userId === caller.id && isActive === false) {
        return jsonResponse({ success: false, message: 'You cannot deactivate your own admin account.' }, 400);
      }

      const userMetaUpdate: Record<string, unknown> = { name, mobile };
      if (hasGeminiKey) {
        userMetaUpdate.gemini_api_key = geminiApiKey;
      }

      const authUpdate: Record<string, unknown> = {
        user_metadata: userMetaUpdate,
      };
      if (isActive !== undefined) {
        authUpdate.ban_duration = isActive ? 'none' : '876000h';
      }

      const { error: authUpdErr } = await adminClient.auth.admin.updateUserById(userId, authUpdate);
      if (authUpdErr) {
        return jsonResponse({ success: false, message: authUpdErr.message }, 400);
      }

      const profileUpdate: Record<string, unknown> = { name, mobile };
      if (hasGeminiKey) {
        profileUpdate.gemini_api_key = geminiApiKey;
      }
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

    // ------------------------------------------------------------------------
    // ACTION: RESEND CREDENTIALS (RESET TEMP PASSWORD & EMAIL USER)
    // ------------------------------------------------------------------------
    if (action === 'resend_credentials') {
      const userId = String(body.userId ?? '').trim();
      const password = String(body.password ?? '').trim();

      if (!userId || password.length < 6) {
        return jsonResponse(
          { success: false, message: 'userId and password (min 6 chars) are required.' },
          400,
        );
      }

      const { data: userRes, error: getUserErr } = await adminClient.auth.admin.getUserById(userId);
      if (getUserErr || !userRes?.user) {
        return jsonResponse(
          { success: false, message: getUserErr?.message ?? 'User not found.' },
          404,
        );
      }

      const targetEmail = String(userRes.user.email ?? '').trim().toLowerCase();
      if (!targetEmail) {
        return jsonResponse({ success: false, message: 'User does not have an email address.' }, 400);
      }

      const existingMeta = userRes.user.user_metadata ?? {};
      const { error: updErr } = await adminClient.auth.admin.updateUserById(userId, {
        password,
        email_confirm: true,
        user_metadata: { ...existingMeta, must_change_password: true },
      });
      if (updErr) {
        return jsonResponse({ success: false, message: updErr.message }, 400);
      }

      const targetName = String(
        userRes.user.user_metadata?.name ?? body.name ?? targetEmail.split('@')[0],
      ).trim();

      const emailResult = await sendWelcomeEmail({
        name: targetName,
        email: targetEmail,
        password,
      });

      return jsonResponse(
        {
          success: true,
          emailSent: emailResult.sent,
          emailError: emailResult.error,
        },
        200,
      );
    }

    return jsonResponse({ success: false, message: 'Unsupported action.' }, 400);
  } catch (error) {
    return jsonResponse(
      { success: false, message: error instanceof Error ? error.message : 'Unexpected server error.' },
      500,
    );
  }
});
