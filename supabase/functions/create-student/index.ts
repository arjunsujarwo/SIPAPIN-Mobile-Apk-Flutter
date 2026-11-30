
import { createClient } from "npm:@supabase/supabase-js@2";

// CORS dibutuhkan agar request dari aplikasi yang berjalan di browser
// dapat melewati pemeriksaan origin. Flutter desktop/mobile tetap
// harus mengirim token autentikasi yang valid.
const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function jsonResponse(
  body: Record<string, unknown>,
  status = 200,
): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      ...corsHeaders,
      "Content-Type": "application/json",
    },
  });
}

// Harus sama dengan pemetaan NIM pada AuthRepository Flutter.
function emailFromNim(nim: string): string {
  return `nim.${nim}@auth.si-learning.example.com`;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (req.method !== "POST") {
    return jsonResponse({ error: "Method tidak diizinkan." }, 405);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");

  if (!supabaseUrl || !anonKey || !serviceRoleKey) {
    console.error("Konfigurasi Supabase Function belum lengkap.");
    return jsonResponse({ error: "Konfigurasi server belum lengkap." }, 500);
  }

  // Token admin harus berasal dari sesi Supabase Auth yang valid.
  const authorization = req.headers.get("Authorization");

  if (!authorization?.startsWith("Bearer ")) {
    return jsonResponse({ error: "Sesi admin diperlukan." }, 401);
  }

  const token = authorization.substring("Bearer ".length).trim();

  if (!token) {
    return jsonResponse({ error: "Token tidak valid." }, 401);
  }

  // Client pertama hanya digunakan untuk memverifikasi identitas pemanggil.
  const userClient = createClient(supabaseUrl, anonKey, {
    auth: {
      autoRefreshToken: false,
      persistSession: false,
    },
    global: {
      headers: { Authorization: `Bearer ${token}` },
    },
  });

  // Client administratif hanya berada di backend.
  const adminClient = createClient(supabaseUrl, serviceRoleKey, {
    auth: {
      autoRefreshToken: false,
      persistSession: false,
    },
  });

  const { data: authData, error: authError } =
    await userClient.auth.getUser(token);

  if (authError || !authData.user) {
    return jsonResponse({ error: "Sesi tidak valid atau kedaluwarsa." }, 401);
  }

  const adminId = authData.user.id;

  // Jangan percaya role yang dikirim dari Flutter.
  // Role admin diperiksa langsung melalui database.
  const { data: adminProfile, error: profileError } = await adminClient
    .from("profiles")
    .select("id, role, account_status")
    .eq("id", adminId)
    .maybeSingle();

  if (
    profileError ||
    !adminProfile ||
    adminProfile.role !== "admin" ||
    adminProfile.account_status !== "active"
  ) {
    return jsonResponse(
      { error: "Akses ditolak. Hanya admin aktif yang dapat membuat akun." },
      403,
    );
  }

  let body: Record<string, unknown>;

  try {
    body = await req.json();
  } catch {
    return jsonResponse({ error: "Format JSON tidak valid." }, 400);
  }

  const nim = typeof body.nim === "string" ? body.nim.trim() : "";
  const fullName =
    typeof body.fullName === "string" ? body.fullName.trim() : "";
  const password =
    typeof body.password === "string" ? body.password : "";

  if (!/^[A-Za-z0-9._-]{3,30}$/.test(nim)) {
    return jsonResponse({ error: "Format NIM tidak valid." }, 400);
  }

  if (fullName.length < 2 || fullName.length > 100) {
    return jsonResponse({ error: "Nama lengkap tidak valid." }, 400);
  }

  if (password.length < 8 || password.length > 128) {
    return jsonResponse(
      { error: "Password awal harus memiliki 8–128 karakter." },
      400,
    );
  }

  // Periksa duplikasi NIM sebelum membuat akun Auth.
  const { data: existingProfile, error: lookupError } = await adminClient
    .from("profiles")
    .select("id")
    .eq("nim", nim)
    .maybeSingle();

  if (lookupError) {
    console.error("Gagal memeriksa NIM:", lookupError.message);
    return jsonResponse({ error: "Gagal memeriksa data pengguna." }, 500);
  }

  if (existingProfile) {
    return jsonResponse({ error: "NIM sudah terdaftar." }, 409);
  }

  // Email internal tidak perlu dikirim atau ditampilkan kepada pengguna.
  const email = emailFromNim(nim);

  const { data: created, error: createError } =
    await adminClient.auth.admin.createUser({
      email,
      password,
      email_confirm: true,
      user_metadata: {
        nim,
        full_name: fullName,
      },
    });

  if (createError || !created.user) {
    console.error("Gagal membuat akun Auth:", createError?.message);
    return jsonResponse(
      { error: "Akun gagal dibuat. Periksa konfigurasi Auth." },
      400,
    );
  }

  const newUserId = created.user.id;

  // Profil dibuat oleh backend dengan role user yang ditetapkan server.
  const { error: insertError } = await adminClient
    .from("profiles")
    .insert({
      id: newUserId,
      nim,
      email,
      full_name: fullName,
      role: "user",
      account_status: "active",
    });

  if (insertError) {
    console.error("Gagal membuat profil:", insertError.message);

    // Kompensasi: hapus akun Auth jika pembuatan profil gagal.
    const { error: deleteError } =
      await adminClient.auth.admin.deleteUser(newUserId);

    if (deleteError) {
      console.error(
        "Perlu rekonsiliasi akun Auth yang belum memiliki profil:",
        newUserId,
      );
    }

    return jsonResponse({ error: "Gagal menyimpan profil pengguna." }, 500);
  }

  // Audit tindakan administratif.
  const { error: logError } = await adminClient
    .from("activity_logs")
    .insert({
      actor_id: adminId,
      action: "create_student",
      entity_type: "profile",
      entity_id: newUserId,
      metadata: { nim },
    });

  if (logError) {
    // Akun sudah dibuat; kegagalan audit tidak membatalkan akun.
    console.error("Gagal mencatat activity log:", logError.message);
  }

  return jsonResponse({
    message: "Akun pengguna berhasil dibuat.",
    user: {
      id: newUserId,
      nim,
      fullName,
      role: "user",
    },
  }, 201);
});
