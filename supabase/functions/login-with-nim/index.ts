
import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  const json = (body: Record<string, unknown>, status = 200) =>
    new Response(JSON.stringify(body), {
      status,
      headers: {
        ...corsHeaders,
        "Content-Type": "application/json",
      },
    });

  if (req.method !== "POST") {
    return json({ error: "Metode tidak diizinkan." }, 405);
  }

  try {
    const { nim, password } = await req.json();

    if (
      typeof nim !== "string" ||
      typeof password !== "string" ||
      !nim.trim() ||
      !password
    ) {
      return json({ error: "NIM dan password wajib diisi." }, 400);
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;

    // Client backend tepercaya untuk mencari profil.
    const adminClient = createClient(
      supabaseUrl,
      serviceRoleKey,
      {
        auth: {
          persistSession: false,
          autoRefreshToken: false,
        },
      },
    );

    const { data: profile, error: profileError } = await adminClient
      .from("profiles")
      .select("id, email, account_status")
      .eq("nim", nim.trim())
      .maybeSingle();

    if (profileError || !profile?.id) {
      return json({ error: "NIM atau password tidak valid." }, 401);
    }

    if (profile.account_status !== "active") {
      return json({ error: "Akun tidak aktif. Hubungi administrator." }, 403);
    }

    // Older accounts may have a profile without an email. Look up the exact
    // Auth user by its profile ID; do not guess or overwrite account data.
    let email = typeof profile.email === "string" ? profile.email.trim() : "";
    if (!email) {
      const { data, error } = await adminClient.auth.admin.getUserById(profile.id);
      if (error || !data.user?.email) {
        return json({ error: "NIM atau password tidak valid." }, 401);
      }
      email = data.user.email;
    }

    // Password diverifikasi oleh Supabase Auth.
    // Service role tidak digunakan untuk memeriksa password.
    const authClient = createClient(supabaseUrl, anonKey, {
      auth: {
        persistSession: false,
        autoRefreshToken: false,
      },
    });

    const { data: authData, error: authError } =
      await authClient.auth.signInWithPassword({
        email,
        password,
      });

    if (authError || !authData.session || !authData.user) {
      return json({ error: "NIM atau password tidak valid." }, 401);
    }

    if (authData.user.id !== profile.id) {
      return json({ error: "Data akun tidak sesuai." }, 401);
    }

    return json({
      access_token: authData.session.access_token,
      refresh_token: authData.session.refresh_token,
    });
  } catch {
    return json({ error: "Permintaan login gagal diproses." }, 400);
  }
});
