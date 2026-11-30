
import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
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

  if (req.method !== "GET" && req.method !== "POST") {
    return json({ error: "Metode tidak diizinkan." }, 405);
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
    const serviceRoleKey =
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

    // Validasi sesi pengguna yang memanggil fungsi.
    const authorization = req.headers.get("Authorization");

    if (!authorization) {
      return json({ error: "Sesi login diperlukan." }, 401);
    }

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

    // Client khusus server untuk pemeriksaan hak admin dan data.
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
        { error: "Hanya admin aktif yang dapat melihat daftar pengguna." },
        403,
      );
    }

    const body = req.method === "POST"
      ? await req.json().catch(() => ({}))
      : {};

    const url = new URL(req.url);
    const searchValue = String(
      body.search ?? url.searchParams.get("search") ?? "",
    ).trim();

    const requestedPage = Number(
      body.page ?? url.searchParams.get("page") ?? 1,
    );

    const requestedPageSize = Number(
      body.pageSize ?? url.searchParams.get("pageSize") ?? 20,
    );

    const page = Number.isInteger(requestedPage) && requestedPage > 0
      ? requestedPage
      : 1;

    const pageSize =
      Number.isInteger(requestedPageSize) &&
        requestedPageSize > 0
        ? Math.min(requestedPageSize, 100)
        : 20;

    const from = (page - 1) * pageSize;
    const to = from + pageSize - 1;

    let query = adminClient
      .from("profiles")
      .select(
        "id, nim, full_name, role, account_status, created_at",
        { count: "exact" },
      )
      .order("created_at", { ascending: false })
      .range(from, to);

    if (searchValue) {
      const escaped = searchValue.replace(/[,%()]/g, "");
      if (escaped) {
        query = query.or(
          `nim.ilike.%${escaped}%,full_name.ilike.%${escaped}%`,
        );
      }
    }

    const { data: students, count, error } = await query;

    if (error) {
      console.error("Student listing failed:", error.message);
      return json({ error: "Gagal mengambil daftar pengguna." }, 500);
    }

    return json({
      students: students ?? [],
      total: count ?? 0,
      page,
      pageSize,
    });
  } catch (error) {
    console.error("Unexpected error:", error);
    return json({ error: "Permintaan gagal diproses." }, 500);
  }
});
