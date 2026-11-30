import { createClient } from "npm:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

Deno.serve(async (req: Request) => {
  const json = (body: Record<string, unknown>, status = 200) =>
    new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "Metode tidak diizinkan." }, 405);
  try {
    const authorization = req.headers.get("Authorization");
    if (!authorization) return json({ error: "Sesi login diperlukan." }, 401);
    const url = Deno.env.get("SUPABASE_URL")!;
    const caller = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, {
      global: { headers: { Authorization: authorization } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: { user }, error: authError } = await caller.auth.getUser();
    if (authError || !user) return json({ error: "Sesi login tidak valid." }, 401);
    const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: actor, error: actorError } = await admin.from("profiles")
      .select("role, account_status").eq("id", user.id).maybeSingle();
    if (actorError) return json({ error: "Gagal memverifikasi hak akses." }, 500);
    if (!actor || actor.role !== "admin" || actor.account_status !== "active") {
      return json({ error: "Hanya admin aktif yang dapat mengelola mahasiswa." }, 403);
    }
    const body = await req.json();
    const id = typeof body.id === "string" ? body.id.trim() : "";
    if (!id || !["edit", "delete"].includes(body.action)) {
      return json({ error: "Permintaan tidak valid." }, 400);
    }
    const { data: target, error: targetError } = await admin.from("profiles")
      .select("id, role").eq("id", id).maybeSingle();
    if (targetError) return json({ error: "Gagal memeriksa akun tujuan." }, 500);
    if (!target) return json({ error: "Mahasiswa tidak ditemukan." }, 404);
    if (target.id === user.id || target.role !== "user") {
      return json({ error: "Akun ini tidak dapat diubah melalui fitur mahasiswa." }, 403);
    }
    if (body.action === "edit") {
      const name = typeof body.fullName === "string" ? body.fullName.trim() : "";
      if (name.length < 2 || name.length > 100) return json({ error: "Nama harus berisi 2–100 karakter." }, 400);
      const { error } = await admin.from("profiles").update({ full_name: name, updated_at: new Date().toISOString() })
        .eq("id", id).eq("role", "user");
      if (error) return json({ error: "Nama belum berhasil diperbarui." }, 500);
      return json({ message: "Nama berhasil diperbarui." });
    }
    const { error } = await admin.auth.admin.deleteUser(id);
    if (error) return json({ error: "Akun belum berhasil dihapus. Periksa keterkaitan data atau coba lagi." }, 500);
    // Some installations do not cascade auth deletion into the profile.
    const { error: profileError } = await admin.from("profiles").delete().eq("id", id).eq("role", "user");
    if (profileError) {
      console.error("Auth account deleted but profile cleanup failed", profileError.message);
      return json({ error: "Login telah dihapus, tetapi data profil belum bersih. Hubungi pengelola sistem." }, 500);
    }
    return json({ message: "Akun berhasil dihapus." });
  } catch (error) {
    console.error("Manage student failed", error);
    return json({ error: "Permintaan gagal diproses." }, 500);
  }
});
