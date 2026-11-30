
import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

Deno.serve(async (req: Request) => {
  const json = (body: Record<string, unknown>, status = 200) =>
    new Response(JSON.stringify(body), {
      status,
      headers: {
        ...corsHeaders,
        "Content-Type": "application/json",
      },
    });

  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (req.method !== "POST") {
    return json({ error: "Metode tidak diizinkan." }, 405);
  }

  try {
    const authorization = req.headers.get("Authorization");

    if (!authorization) {
      return json({ error: "Sesi login diperlukan." }, 401);
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
    const serviceRoleKey =
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

    // Verifikasi identitas pemanggil menggunakan token sesi.
    const userClient = createClient(supabaseUrl, anonKey, {
      global: {
        headers: { Authorization: authorization },
      },
      auth: {
        persistSession: false,
        autoRefreshToken: false,
      },
    });

    const {
      data: { user },
      error: userError,
    } = await userClient.auth.getUser();

    if (userError || !user) {
      return json({ error: "Sesi login tidak valid." }, 401);
    }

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

    // Pastikan pemanggil adalah admin yang masih aktif.
    const { data: adminProfile, error: adminError } =
      await adminClient
        .from("profiles")
        .select("role, account_status")
        .eq("id", user.id)
        .maybeSingle();

    if (adminError) {
      console.error("Admin verification failed:", adminError.message);
      return json({ error: "Gagal memverifikasi hak akses." }, 500);
    }

    if (
      !adminProfile ||
      adminProfile.role !== "admin" ||
      adminProfile.account_status !== "active"
    ) {
      return json(
        { error: "Hanya admin aktif yang dapat mengubah status akun." },
        403,
      );
    }

    const body = await req.json();
    const nim = typeof body.nim === "string" ? body.nim.trim() : "";
    const accountStatus = body.accountStatus;

    if (!nim || !["active", "inactive"].includes(accountStatus)) {
      return json(
        { error: "NIM atau status akun tidak valid." },
        400,
      );
    }

    // Cari target. Fitur ini hanya boleh mengubah akun mahasiswa,
    // bukan akun admin.
    const { data: target, error: targetError } =
      await adminClient
        .from("profiles")
        .select("id, role, account_status")
        .eq("nim", nim)
        .maybeSingle();

    if (targetError) {
      console.error("Target lookup failed:", targetError.message);
      return json({ error: "Gagal memeriksa akun tujuan." }, 500);
    }

    if (!target) {
      return json({ error: "Mahasiswa tidak ditemukan." }, 404);
    }

    if (target.id === user.id || target.role === "admin") {
      return json(
        { error: "Status akun admin tidak dapat diubah melalui fitur ini." },
        403,
      );
    }

    if (target.account_status === accountStatus) {
      return json({
        message: "Status akun sudah sesuai.",
        nim,
        accountStatus,
      });
    }

    const { error: updateError } = await adminClient
      .from("profiles")
      .update({
        account_status: accountStatus,
        updated_at: new Date().toISOString(),
      })
      .eq("id", target.id);

    if (updateError) {
      console.error("Status update failed:", updateError.message);
      return json({ error: "Gagal memperbarui status akun." }, 500);
    }

    return json({
      message: "Status akun berhasil diperbarui.",
      nim,
      accountStatus,
    });
  } catch (error) {
    console.error("Unexpected error:", error);
    return json({ error: "Permintaan gagal diproses." }, 500);
  }
});
