
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const jsonResponse = (data: unknown, status = 200) =>
  new Response(JSON.stringify(data), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

const readText = (value: unknown, maxLength: number): string | null => {
  if (value === undefined || value === null) return "";
  if (typeof value !== "string") return null;
  const text = value.trim();
  return text.length <= maxLength ? text : null;
};

const isHttpsUrl = (value: string): boolean => {
  if (/\s/.test(value)) return false;
  try {
    const url = new URL(value);
    return url.protocol === "https:" && url.hostname.length > 0;
  } catch {
    return false;
  }
};

type LessonReflection = { role: string; prompt: string; inspiration: string };

const readReflections = (value: unknown): LessonReflection[] | null => {
  if (!Array.isArray(value) || value.length > 6) return null;
  const roles = new Set<string>();
  const result: LessonReflection[] = [];
  for (const item of value) {
    if (!item || typeof item !== "object" || Array.isArray(item)) return null;
    const role = readText(item.role, 40);
    const prompt = readText(item.prompt, 2000);
    const inspiration = readText(item.inspiration, 4000);
    if (!role || role.length < 2 || !prompt || !inspiration) return null;
    const roleKey = role.toLowerCase();
    if (roles.has(roleKey)) return null;
    roles.add(roleKey);
    result.push({ role, prompt, inspiration });
  }
  return result;
};

const validSortOrder = (value: unknown): value is number =>
  typeof value === "number" && Number.isInteger(value) &&
  value >= 0 && value <= 9999;

const GAME_BOARD_SIZE = 7;
const GAME_START = { x: 0, y: GAME_BOARD_SIZE - 1, direction: 0 };
const KNOWN_BLOCKS = [
  "move_forward",
  "turn_left",
  "turn_right",
  "say_hello",
];

type GamePosition = {
  x: number;
  y: number;
  direction: number;
  valid: boolean;
};

const runBlockProgram = (blocks: string[]): GamePosition => {
  const position: GamePosition = { ...GAME_START, valid: true };
  for (const block of blocks) {
    if (block === "turn_left") {
      position.direction = (position.direction + 3) % 4;
    } else if (block === "turn_right") {
      position.direction = (position.direction + 1) % 4;
    } else if (block === "move_forward") {
      const offsets = [
        { x: 0, y: -1 },
        { x: 1, y: 0 },
        { x: 0, y: 1 },
        { x: -1, y: 0 },
      ];
      const offset = offsets[position.direction];
      const nextX = position.x + offset.x;
      const nextY = position.y + offset.y;
      if (
        nextX < 0 ||
        nextY < 0 ||
        nextX >= GAME_BOARD_SIZE ||
        nextY >= GAME_BOARD_SIZE
      ) {
        position.valid = false;
        break;
      }
      position.x = nextX;
      position.y = nextY;
    }
  }
  return position;
};

const resolveChallengeBlocks = (
  availableBlocks: unknown,
  solutionBlocks: unknown,
): { available: string[]; solution: string[] } | null => {
  if (!Array.isArray(availableBlocks) || !Array.isArray(solutionBlocks)) {
    return null;
  }
  const available = availableBlocks.length > 0
    ? availableBlocks
    : KNOWN_BLOCKS;
  const solution = solutionBlocks.length > 0
    ? solutionBlocks
    : ["move_forward"];
  if (
    solution.length > 20 ||
    [...available, ...solution].some(
      (block) =>
        typeof block !== "string" ||
        !KNOWN_BLOCKS.includes(block) ||
        !available.includes(block),
    )
  ) {
    return null;
  }
  return { available, solution };
};

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (req.method !== "POST") {
    return jsonResponse({ error: "Method tidak diizinkan." }, 405);
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");

    if (!supabaseUrl || !anonKey || !serviceRoleKey) {
      return jsonResponse({ error: "Konfigurasi server belum lengkap." }, 500);
    }

    const authorization = req.headers.get("Authorization");
    if (!authorization?.startsWith("Bearer ")) {
      return jsonResponse({ error: "Silakan login terlebih dahulu." }, 401);
    }

    // Client pengguna untuk memverifikasi sesi login.
    const userClient = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authorization } },
      auth: { persistSession: false, autoRefreshToken: false },
    });

    const {
      data: { user },
      error: authError,
    } = await userClient.auth.getUser();

    if (authError || !user) {
      return jsonResponse({ error: "Sesi login tidak valid." }, 401);
    }

    // Client administratif hanya digunakan di sisi server.
    const adminClient = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    const { data: profile, error: profileError } = await adminClient
      .from("profiles")
      .select("role, account_status")
      .eq("id", user.id)
      .maybeSingle();

    if (profileError) {
      console.error("Profile verification failed:", profileError.message);
      return jsonResponse({ error: "Gagal memverifikasi hak akses." }, 500);
    }

    if (!profile || profile.account_status !== "active") {
      return jsonResponse({ error: "Akses hanya untuk admin aktif." }, 403);
    }

    const body = await req.json();
    if (!body || typeof body !== "object" || Array.isArray(body)) {
      return jsonResponse({ error: "Format permintaan tidak valid." }, 400);
    }
    const action = body.action as string;

    const studentActions = [
      "list_courses",
      "list_categories",
      "get_student_dashboard",
      "enroll_course",
      "get_course_learning",
      "complete_lesson",
      "submit_challenge",
    ];

    if (profile.role !== "admin" && !studentActions.includes(action)) {
      return jsonResponse({ error: "Akses hanya untuk admin aktif." }, 403);
    }

    if (
      profile.role !== "user" &&
      [
        "get_student_dashboard",
        "enroll_course",
        "get_course_learning",
        "complete_lesson",
        "submit_challenge",
      ].includes(action)
    ) {
      return jsonResponse(
        { error: "Fitur belajar hanya tersedia untuk mahasiswa." },
        403,
      );
    }

    if (action === "get_student_dashboard") {
      const [enrollmentsResult, activitiesResult] = await Promise.all([
        adminClient
          .from("course_enrollments")
          .select(
            "course_id, progress_percent, enrolled_at, " +
              "courses!inner(id, title, thumbnail_url, categories(name))",
          )
          .eq("user_id", user.id)
          .order("enrolled_at", { ascending: false }),
        adminClient
          .from("student_activities")
          .select("id, activity_type, title, created_at, courses(title)")
          .eq("user_id", user.id)
          .order("created_at", { ascending: false })
          .limit(10),
      ]);

      if (enrollmentsResult.error || activitiesResult.error) {
        console.error(
          "Student dashboard query failed:",
          enrollmentsResult.error?.message ??
            activitiesResult.error?.message,
        );
        return jsonResponse(
          { error: "Gagal memuat data belajar mahasiswa." },
          500,
        );
      }

      return jsonResponse({
        data: {
          enrollments: enrollmentsResult.data ?? [],
          activities: activitiesResult.data ?? [],
        },
      });
    }

    if (action === "enroll_course") {
      const courseId = String(body.course_id ?? "").trim();
      if (!courseId) {
        return jsonResponse({ error: "ID kursus wajib diisi." }, 400);
      }

      const { data: course, error: courseError } = await adminClient
        .from("courses")
        .select("id")
        .eq("id", courseId)
        .eq("status", "published")
        .maybeSingle();

      if (courseError) {
        console.error("Course lookup failed:", courseError.message);
        return jsonResponse({ error: "Gagal memeriksa kursus." }, 500);
      }
      if (!course) {
        return jsonResponse(
          { error: "Kursus tidak tersedia untuk diikuti." },
          404,
        );
      }

      const { error: enrollmentError } = await adminClient
        .from("course_enrollments")
        .upsert(
          { user_id: user.id, course_id: courseId },
          { onConflict: "user_id,course_id", ignoreDuplicates: true },
        );

      if (enrollmentError) {
        console.error("Course enrollment failed:", enrollmentError.message);
        return jsonResponse(
          { error: "Gagal menambahkan kursus ke daftar belajar." },
          500,
        );
      }

      return jsonResponse({ message: "Kursus berhasil diikuti." });
    }

    if (action === "get_course_learning") {
      const courseId = String(body.course_id ?? "").trim();
      if (!courseId) {
        return jsonResponse({ error: "ID kursus wajib diisi." }, 400);
      }

      const { data: enrollment, error: enrollmentError } = await adminClient
        .from("course_enrollments")
        .select("course_id")
        .eq("user_id", user.id)
        .eq("course_id", courseId)
        .maybeSingle();

      if (enrollmentError) {
        console.error("Enrollment lookup failed:", enrollmentError.message);
        return jsonResponse({ error: "Gagal memeriksa pendaftaran kursus." }, 500);
      }
      if (!enrollment) {
        return jsonResponse(
          { error: "Ikuti kursus terlebih dahulu untuk membuka materi." },
          403,
        );
      }

      const [courseResult, lessonsResult, challengesResult] = await Promise.all([
        adminClient
          .from("courses")
          .select("id, title, description, thumbnail_url, focus_duration_minutes, categories(name)")
          .eq("id", courseId)
          .maybeSingle(),
        adminClient
          .from("course_lessons")
          .select(
            "id, title, description, content_text, video_url, resource_url, sort_order, is_published, reflection_prompts",
          )
          .eq("course_id", courseId)
          .eq("is_published", true)
          .order("sort_order")
          .order("created_at"),
        adminClient
          .from("learning_challenges")
          .select(
            "id, lesson_id, title, description, available_blocks, solution_blocks, sort_order",
          )
          .eq("course_id", courseId)
          .eq("is_published", true)
          .order("sort_order")
          .order("created_at"),
      ]);

      if (courseResult.error || lessonsResult.error || challengesResult.error) {
        console.error(
          "Course learning query failed:",
          courseResult.error?.message ??
            lessonsResult.error?.message ??
            challengesResult.error?.message,
        );
        return jsonResponse({ error: "Gagal memuat ruang belajar." }, 500);
      }
      if (!courseResult.data) {
        return jsonResponse({ error: "Kursus tidak ditemukan." }, 404);
      }

      const lessonIds = (lessonsResult.data ?? []).map((lesson) => lesson.id);
      const challengeIds = (challengesResult.data ?? []).map(
        (challenge) => challenge.id,
      );
      const [progressResult, attemptsResult] = await Promise.all([
        lessonIds.length > 0
          ? adminClient
              .from("student_lesson_progress")
              .select("lesson_id, completed_at")
              .eq("user_id", user.id)
              .in("lesson_id", lessonIds)
          : Promise.resolve({ data: [], error: null }),
        challengeIds.length > 0
          ? adminClient
              .from("student_challenge_attempts")
              .select("challenge_id, is_correct, created_at")
              .eq("user_id", user.id)
              .in("challenge_id", challengeIds)
          : Promise.resolve({ data: [], error: null }),
      ]);

      if (progressResult.error || attemptsResult.error) {
        console.error(
          "Student progress query failed:",
          progressResult.error?.message ?? attemptsResult.error?.message,
        );
        return jsonResponse({ error: "Gagal memuat progres belajar." }, 500);
      }

      const challenges = (challengesResult.data ?? []).map((challenge) => {
        const resolvedBlocks = resolveChallengeBlocks(
          challenge.available_blocks,
          challenge.solution_blocks,
        );
        const goal = resolvedBlocks
          ? runBlockProgram(resolvedBlocks.solution)
          : null;
        if (!goal?.valid) {
          console.error("Invalid challenge game configuration:", challenge.id);
        }
        const {
          solution_blocks: _solutionBlocks,
          available_blocks: _availableBlocks,
          ...publicChallenge
        } =
          challenge;
        return {
          ...publicChallenge,
          available_blocks: resolvedBlocks?.available ?? [],
          game_board: {
            size: GAME_BOARD_SIZE,
            start: GAME_START,
            goal: goal?.valid
              ? { x: goal.x, y: goal.y }
              : { x: GAME_BOARD_SIZE - 1, y: 0 },
            is_valid: goal?.valid == true,
          },
        };
      });

      return jsonResponse({
        data: {
          course: courseResult.data,
          lessons: lessonsResult.data ?? [],
          challenges,
          completed_lessons: progressResult.data ?? [],
          challenge_attempts: attemptsResult.data ?? [],
        },
      });
    }

    if (action === "complete_lesson") {
      const lessonId = String(body.lesson_id ?? "").trim();
      if (!lessonId) {
        return jsonResponse({ error: "ID materi wajib diisi." }, 400);
      }

      const { data: lesson, error: lessonError } = await adminClient
        .from("course_lessons")
        .select("id, course_id, title")
        .eq("id", lessonId)
        .eq("is_published", true)
        .maybeSingle();

      if (lessonError) {
        console.error("Lesson lookup failed:", lessonError.message);
        return jsonResponse({ error: "Gagal memeriksa materi." }, 500);
      }
      if (!lesson) {
        return jsonResponse({ error: "Materi tidak ditemukan." }, 404);
      }

      const { data: enrollment, error: enrollmentError } = await adminClient
        .from("course_enrollments")
        .select("course_id")
        .eq("user_id", user.id)
        .eq("course_id", lesson.course_id)
        .maybeSingle();

      if (enrollmentError) {
        console.error("Lesson enrollment lookup failed:", enrollmentError.message);
        return jsonResponse({ error: "Gagal memeriksa pendaftaran kursus." }, 500);
      }
      if (!enrollment) {
        return jsonResponse({ error: "Kamu belum mengikuti kursus ini." }, 403);
      }

      const { data: previousProgress, error: previousError } = await adminClient
        .from("student_lesson_progress")
        .select("lesson_id")
        .eq("user_id", user.id)
        .eq("lesson_id", lessonId)
        .maybeSingle();

      if (previousError) {
        console.error("Lesson progress lookup failed:", previousError.message);
        return jsonResponse({ error: "Gagal memeriksa progres materi." }, 500);
      }

      const { error: progressError } = await adminClient
        .from("student_lesson_progress")
        .upsert(
          { user_id: user.id, lesson_id: lessonId },
          { onConflict: "user_id,lesson_id", ignoreDuplicates: true },
        );

      if (progressError) {
        console.error("Lesson completion failed:", progressError.message);
        return jsonResponse({ error: "Gagal menyimpan progres materi." }, 500);
      }

      // The database also runs this calculation when lessons are published,
      // unpublished, added, or removed, keeping dashboard progress consistent.
      const { error: refreshError } = await adminClient.rpc(
        "refresh_course_learning_progress",
        { target_course_id: lesson.course_id, target_user_id: user.id },
      );
      if (refreshError) {
        console.error("Course progress update failed:", refreshError.message);
        return jsonResponse({ error: "Gagal memperbarui progres kursus." }, 500);
      }

      const { data: refreshedEnrollment, error: refreshReadError } =
        await adminClient.from("course_enrollments")
          .select("completed_lessons, progress_percent")
          .eq("user_id", user.id)
          .eq("course_id", lesson.course_id)
          .maybeSingle();
      if (refreshReadError || !refreshedEnrollment) {
        return jsonResponse({ error: "Gagal membaca progres kursus terbaru." }, 500);
      }
      const completedLessons = refreshedEnrollment.completed_lessons;
      const progressPercent = refreshedEnrollment.progress_percent;

      if (!previousProgress) {
        const { error: activityError } = await adminClient
          .from("student_activities")
          .insert({
            user_id: user.id,
            course_id: lesson.course_id,
            activity_type: "course_progress",
            title: `Menyelesaikan materi ${lesson.title}`,
          });

        if (activityError) {
          console.error("Lesson activity insert failed:", activityError.message);
          return jsonResponse({ error: "Gagal mencatat aktivitas belajar." }, 500);
        }
      }

      return jsonResponse({
        data: { completed_lessons: completedLessons, progress_percent: progressPercent },
      });
    }

    if (action === "submit_challenge") {
      const challengeId = String(body.challenge_id ?? "").trim();
      const submittedBlocks = body.blocks;
      if (
        !challengeId ||
        !Array.isArray(submittedBlocks) ||
        submittedBlocks.length > 30 ||
        submittedBlocks.some((block) => typeof block !== "string")
      ) {
        return jsonResponse({ error: "Jawaban tantangan tidak valid." }, 400);
      }

      const { data: challenge, error: challengeError } = await adminClient
        .from("learning_challenges")
        .select(
          "id, course_id, title, available_blocks, solution_blocks",
        )
        .eq("id", challengeId)
        .eq("is_published", true)
        .maybeSingle();

      if (challengeError) {
        console.error("Challenge lookup failed:", challengeError.message);
        return jsonResponse({ error: "Gagal memeriksa tantangan." }, 500);
      }
      if (!challenge) {
        return jsonResponse({ error: "Tantangan tidak ditemukan." }, 404);
      }

      const { data: enrollment, error: enrollmentError } = await adminClient
        .from("course_enrollments")
        .select("course_id")
        .eq("user_id", user.id)
        .eq("course_id", challenge.course_id)
        .maybeSingle();

      if (enrollmentError) {
        console.error("Challenge enrollment lookup failed:", enrollmentError.message);
        return jsonResponse({ error: "Gagal memeriksa pendaftaran kursus." }, 500);
      }
      if (!enrollment) {
        return jsonResponse({ error: "Kamu belum mengikuti kursus ini." }, 403);
      }

      const resolvedBlocks = resolveChallengeBlocks(
        challenge.available_blocks,
        challenge.solution_blocks,
      );
      if (!resolvedBlocks) {
        console.error("Challenge has invalid block configuration:", challenge.id);
        return jsonResponse({ error: "Konfigurasi tantangan tidak valid." }, 500);
      }

      const availableSet = new Set(resolvedBlocks.available);
      if (
        submittedBlocks.some((block: string) => !availableSet.has(block))
      ) {
        return jsonResponse(
          { error: "Jawaban berisi blok yang tidak tersedia." },
          400,
        );
      }

      const solution = resolvedBlocks.solution;
      const goal = runBlockProgram(solution);
      if (!goal.valid) {
        console.error("Challenge solution leaves game board:", challenge.id);
        return jsonResponse({ error: "Solusi tantangan keluar dari papan." }, 500);
      }
      const result = runBlockProgram(submittedBlocks as string[]);
      const isCorrect = submittedBlocks.length > 0 &&
        result.valid &&
        result.x === goal.x &&
        result.y === goal.y;

      const { error: attemptError } = await adminClient
        .from("student_challenge_attempts")
        .insert({
          user_id: user.id,
          challenge_id: challenge.id,
          submitted_blocks: submittedBlocks,
          is_correct: isCorrect,
        });

      if (attemptError) {
        console.error("Challenge attempt insert failed:", attemptError.message);
        return jsonResponse({ error: "Gagal menyimpan jawaban tantangan." }, 500);
      }

      if (isCorrect) {
        const { error: activityError } = await adminClient
          .from("student_activities")
          .insert({
            user_id: user.id,
            course_id: challenge.course_id,
            activity_type: "course_progress",
            title: `Menyelesaikan tantangan ${challenge.title}`,
          });

        if (activityError) {
          console.error("Challenge activity insert failed:", activityError.message);
          return jsonResponse({ error: "Gagal mencatat aktivitas belajar." }, 500);
        }
      }

      const pythonCode: Record<string, string> = {
        move_forward: "move_forward()",
        turn_left: "turn_left()",
        turn_right: "turn_right()",
        say_hello: 'print("Halo!")',
      };

      return jsonResponse({
        data: {
          is_correct: isCorrect,
          python_code: isCorrect
            ? (submittedBlocks as string[]).map((block) => pythonCode[block]).join("\n")
            : null,
        },
      });
    }

    if (action === "list_course_content_admin") {
      if (profile.role !== "admin") {
        return jsonResponse({ error: "Akses hanya untuk admin." }, 403);
      }

      const courseId = String(body.course_id ?? "").trim();
      if (!courseId) {
        return jsonResponse({ error: "ID kursus wajib diisi." }, 400);
      }

      const [lessonsResult, challengesResult, settingsResult] = await Promise.all([
        adminClient
          .from("course_lessons")
          .select("*")
          .eq("course_id", courseId)
          .order("sort_order")
          .order("created_at"),
        adminClient
          .from("learning_challenges")
          .select("*")
          .eq("course_id", courseId)
          .order("sort_order")
          .order("created_at"),
        adminClient
          .from("courses")
          .select("focus_duration_minutes")
          .eq("id", courseId)
          .maybeSingle(),
      ]);

      if (lessonsResult.error || challengesResult.error || settingsResult.error) {
        console.error(
          "Admin course content query failed:",
          lessonsResult.error?.message ?? challengesResult.error?.message ??
            settingsResult.error?.message,
        );
        return jsonResponse({ error: "Gagal memuat konten kursus." }, 500);
      }
      if (!settingsResult.data) {
        return jsonResponse({ error: "Kursus tidak ditemukan." }, 404);
      }

      return jsonResponse({
        data: {
          lessons: lessonsResult.data ?? [],
          challenges: challengesResult.data ?? [],
          settings: {
            focus_duration_minutes: settingsResult.data.focus_duration_minutes ?? 10,
          },
        },
      });
    }

    if (action === "update_learning_settings") {
      if (profile.role !== "admin") {
        return jsonResponse({ error: "Akses hanya untuk admin." }, 403);
      }
      const courseId = readText(body.course_id, 100);
      const focusDuration = body.focus_duration_minutes;
      if (!courseId || !Number.isInteger(focusDuration) ||
          focusDuration < 5 || focusDuration > 60) {
        return jsonResponse({ error: "Durasi fokus harus berupa angka 5–60 menit." }, 400);
      }
      const { data, error } = await adminClient.from("courses")
        .update({
          focus_duration_minutes: focusDuration,
          updated_at: new Date().toISOString(),
        })
        .eq("id", courseId)
        .select("focus_duration_minutes")
        .maybeSingle();
      if (error) {
        console.error("Learning settings update failed:", error.message);
        return jsonResponse({ error: "Gagal menyimpan pengaturan belajar." }, 400);
      }
      if (!data) return jsonResponse({ error: "Kursus tidak ditemukan." }, 404);
      return jsonResponse({ data });
    }

    if (action === "create_lesson" || action === "update_lesson") {
      if (profile.role !== "admin") {
        return jsonResponse({ error: "Akses hanya untuk admin." }, 403);
      }

      const courseId = readText(body.course_id, 100);
      const title = readText(body.title, 160);
      const description = readText(body.description, 5000);
      const contentText = readText(body.content_text, 100000);
      const videoUrl = readText(body.video_url, 2048);
      const resourceUrl = readText(body.resource_url, 2048);
      const sortOrder = body.sort_order === undefined ? 0 : body.sort_order;
      const lessonId = readText(body.id, 100);
      const isCreate = action === "create_lesson";

      if (!courseId || !title || title.length < 2 || description === null ||
          contentText === null || videoUrl === null || resourceUrl === null ||
          !validSortOrder(sortOrder) || (!isCreate && !lessonId)) {
        return jsonResponse(
          { error: "Data materi tidak valid. Periksa judul, panjang isi, dan urutan 0–9999." },
          400,
        );
      }
      for (const value of [videoUrl, resourceUrl]) {
        if (value && !isHttpsUrl(value)) {
          return jsonResponse(
            { error: "Tautan video dan unduhan harus menggunakan HTTPS." },
            400,
          );
        }
      }

      if (body.is_published !== undefined && typeof body.is_published !== "boolean") {
        return jsonResponse({ error: "Status publikasi materi tidak valid." }, 400);
      }
      const reflections = body.reflection_prompts === undefined
        ? []
        : readReflections(body.reflection_prompts);
      if (reflections === null) {
        return jsonResponse({
          error: "Refleksi harus berisi maksimal 6 peran unik (2–40 karakter), pertanyaan (1–2000), dan inspirasi (1–4000).",
        }, 400);
      }
      let isPublished = body.is_published ?? true;
      if (!isCreate && body.is_published === undefined) {
        const { data: existing, error } = await adminClient.from("course_lessons")
          .select("is_published")
          .eq("id", lessonId)
          .eq("course_id", courseId)
          .maybeSingle();
        if (error || !existing) {
          return jsonResponse({ error: "Materi tidak ditemukan." }, 404);
        }
        isPublished = existing.is_published;
      }
      if (isPublished && !contentText && !videoUrl && !resourceUrl) {
        return jsonResponse({ error: "Materi terbit harus memiliki isi, video, atau bahan belajar." }, 400);
      }

      const lessonData = {
        course_id: courseId,
        title,
        description,
        content_text: contentText,
        video_url: videoUrl || null,
        resource_url: resourceUrl || null,
        sort_order: sortOrder,
        is_published: isPublished,
        // Older clients omit reflections; keep the stored value on updates.
        ...(isCreate || body.reflection_prompts !== undefined
          ? { reflection_prompts: reflections }
          : {}),
        updated_at: new Date().toISOString(),
      };

      if (action === "create_lesson") {
        const { data, error } = await adminClient
          .from("course_lessons")
          .insert(lessonData)
          .select()
          .single();
        if (error) {
          console.error("Lesson creation failed:", error.message);
          return jsonResponse({ error: "Gagal menyimpan materi." }, 400);
        }
        return jsonResponse({ data });
      }

      const { data, error } = await adminClient
        .from("course_lessons")
        .update(lessonData)
        .eq("id", lessonId)
        .eq("course_id", courseId)
        .select()
        .maybeSingle();
      if (error || !data) {
        console.error("Lesson update failed:", error?.message);
        return jsonResponse({ error: "Materi tidak ditemukan atau gagal diperbarui." }, 404);
      }
      return jsonResponse({ data });
    }

    if (action === "delete_lesson" || action === "delete_challenge") {
      if (profile.role !== "admin") {
        return jsonResponse({ error: "Akses hanya untuk admin." }, 403);
      }

      const id = String(body.id ?? "").trim();
      if (!id) {
        return jsonResponse({ error: "ID konten wajib diisi." }, 400);
      }
      const table = action === "delete_lesson"
        ? "course_lessons"
        : "learning_challenges";
      const { data, error } = await adminClient
        .from(table)
        .delete()
        .eq("id", id)
        .select("id")
        .maybeSingle();
      if (error || !data) {
        console.error("Course content deletion failed:", error?.message);
        return jsonResponse({ error: "Konten tidak ditemukan atau gagal dihapus." }, 404);
      }
      return jsonResponse({ message: "Konten berhasil dihapus." });
    }

    if (
      action === "create_challenge" ||
      action === "update_challenge"
    ) {
      if (profile.role !== "admin") {
        return jsonResponse({ error: "Akses hanya untuk admin." }, 403);
      }

      const courseId = readText(body.course_id, 100);
      const lessonId = readText(body.lesson_id, 100);
      const title = readText(body.title, 160);
      const description = readText(body.description, 5000);
      const challengeId = readText(body.id, 100);
      const isCreate = action === "create_challenge";
      const availableBlocks = body.available_blocks;
      const solutionBlocks = body.solution_blocks;
      const sortOrder = body.sort_order === undefined ? 0 : body.sort_order;
      const allowedBlockIds = new Set([
        "move_forward",
        "turn_left",
        "turn_right",
        "say_hello",
      ]);

      if (
        !courseId ||
        !title ||
        title.length < 2 ||
        lessonId === null ||
        description === null ||
        !validSortOrder(sortOrder) ||
        (!isCreate && !challengeId) ||
        (body.is_published !== undefined && typeof body.is_published !== "boolean") ||
        !Array.isArray(availableBlocks) ||
        !Array.isArray(solutionBlocks) ||
        availableBlocks.length === 0 ||
        availableBlocks.length > 10 ||
        solutionBlocks.length === 0 ||
        solutionBlocks.length > 20 ||
        [...availableBlocks, ...solutionBlocks].some(
          (block) => typeof block !== "string" || !allowedBlockIds.has(block),
        ) ||
        solutionBlocks.some(
          (block: string) => !availableBlocks.includes(block),
        )
      ) {
        return jsonResponse(
          { error: "Konfigurasi tantangan atau blok tidak valid." },
          400,
        );
      }

      const resolvedBlocks = resolveChallengeBlocks(availableBlocks, solutionBlocks);
      if (!resolvedBlocks || !runBlockProgram(resolvedBlocks.solution).valid) {
        return jsonResponse(
          { error: "Urutan solusi harus tetap berada di dalam papan 7×7." },
          400,
        );
      }

      let isPublished = body.is_published ?? true;
      if (!isCreate && body.is_published === undefined) {
        const { data: existing, error } = await adminClient.from("learning_challenges")
          .select("is_published")
          .eq("id", challengeId)
          .eq("course_id", courseId)
          .maybeSingle();
        if (error || !existing) {
          return jsonResponse({ error: "Tantangan tidak ditemukan." }, 404);
        }
        isPublished = existing.is_published;
      }

      if (lessonId) {
        const { data: lesson, error: lessonError } = await adminClient
          .from("course_lessons")
          .select("id")
          .eq("id", lessonId)
          .eq("course_id", courseId)
          .maybeSingle();
        if (lessonError || !lesson) {
          return jsonResponse(
            { error: "Materi tantangan tidak sesuai dengan kursus." },
            400,
          );
        }
      }

      const challengeData = {
        course_id: courseId,
        lesson_id: lessonId || null,
        title,
        description,
        available_blocks: resolvedBlocks.available,
        solution_blocks: resolvedBlocks.solution,
        sort_order: sortOrder,
        is_published: isPublished,
        updated_at: new Date().toISOString(),
      };

      if (action === "create_challenge") {
        const { data, error } = await adminClient
          .from("learning_challenges")
          .insert(challengeData)
          .select()
          .single();
        if (error) {
          console.error("Challenge creation failed:", error.message);
          return jsonResponse({ error: "Gagal menyimpan tantangan." }, 400);
        }
        return jsonResponse({ data });
      }

      const { data, error } = await adminClient
        .from("learning_challenges")
        .update(challengeData)
        .eq("id", challengeId)
        .eq("course_id", courseId)
        .select()
        .maybeSingle();
      if (error || !data) {
        console.error("Challenge update failed:", error?.message);
        return jsonResponse({ error: "Tantangan tidak ditemukan atau gagal diperbarui." }, 404);
      }
      return jsonResponse({ data });
    }

    // Membuat atau memperbarui kategori.
    if (action === "create_category" || action === "update_category") {
      const name = String(body.name ?? "").trim();
      const description = String(body.description ?? "").trim();

      if (!name) {
        return jsonResponse({ error: "Nama kategori wajib diisi." }, 400);
      }

      if (action === "create_category") {
        const { data, error } = await adminClient
          .from("categories")
          .insert({ name, description: description || null })
          .select()
          .single();

        if (error) {
          return jsonResponse({ error: error.message }, 400);
        }

        return jsonResponse({ data });
      }

      const id = String(body.id ?? "");
      if (!id) {
        return jsonResponse({ error: "ID kategori wajib diisi." }, 400);
      }

      const { data, error } = await adminClient
        .from("categories")
        .update({
          name,
          description: description || null,
          updated_at: new Date().toISOString(),
        })
        .eq("id", id)
        .select()
        .maybeSingle();

      if (error) {
        return jsonResponse({ error: error.message }, 400);
      }
      if (!data) {
        return jsonResponse({ error: "Kategori tidak ditemukan." }, 404);
      }

      return jsonResponse({ data });
    }

    // Menghapus kategori.
    if (action === "delete_category") {
      const id = String(body.id ?? "");
      if (!id) {
        return jsonResponse({ error: "ID kategori wajib diisi." }, 400);
      }

      const { error } = await adminClient
        .from("categories")
        .delete()
        .eq("id", id);

      if (error) {
        return jsonResponse({ error: error.message }, 400);
      }

      return jsonResponse({ message: "Kategori berhasil dihapus." });
    }

    // Membuat atau memperbarui kursus.
    if (action === "create_course" || action === "update_course") {
      const title = String(body.title ?? "").trim();
      const slug = String(body.slug ?? "").trim().toLowerCase();
      const description = String(body.description ?? "").trim();
      const categoryId = body.category_id
        ? String(body.category_id)
        : null;
      const thumbnailUrl = body.thumbnail_url
        ? String(body.thumbnail_url).trim()
        : null;
      const status = String(body.status ?? "draft");

      if (!title || !slug) {
        return jsonResponse(
          { error: "Judul dan slug kursus wajib diisi." },
          400,
        );
      }

      if (!/^[a-z0-9]+(?:-[a-z0-9]+)*$/.test(slug)) {
        return jsonResponse(
          { error: "Slug hanya boleh berisi huruf kecil, angka, dan tanda hubung." },
          400,
        );
      }

      if (!["draft", "published"].includes(status)) {
        return jsonResponse({ error: "Status kursus tidak valid." }, 400);
      }

      const courseData = {
        title,
        slug,
        description: description || null,
        category_id: categoryId,
        thumbnail_url: thumbnailUrl,
        status,
        updated_at: new Date().toISOString(),
      };

      if (action === "create_course") {
        const { data, error } = await adminClient
          .from("courses")
          .insert({ ...courseData, created_by: user.id })
          .select()
          .single();

        if (error) {
          return jsonResponse({ error: error.message }, 400);
        }

        return jsonResponse({ data });
      }

      const id = String(body.id ?? "");
      if (!id) {
        return jsonResponse({ error: "ID kursus wajib diisi." }, 400);
      }

      const { data, error } = await adminClient
        .from("courses")
        .update(courseData)
        .eq("id", id)
        .select()
        .maybeSingle();

      if (error) {
        return jsonResponse({ error: error.message }, 400);
      }
      if (!data) {
        return jsonResponse({ error: "Kursus tidak ditemukan." }, 404);
      }

      return jsonResponse({ data });
    }

    // Menghapus kursus.
    if (action === "delete_course") {
      const id = String(body.id ?? "");
      if (!id) {
        return jsonResponse({ error: "ID kursus wajib diisi." }, 400);
      }

      const { error } = await adminClient
        .from("courses")
        .delete()
        .eq("id", id);

      if (error) {
        return jsonResponse({ error: error.message }, 400);
      }

      return jsonResponse({ message: "Kursus berhasil dihapus." });
    }

    // Mengambil daftar kategori.
    if (action === "list_categories") {
      const { data, error } = await adminClient
        .from("categories")
        .select("*")
        .order("name");

      if (error) {
        return jsonResponse({ error: error.message }, 400);
      }

      return jsonResponse({ data });
    }

    // Mengambil daftar kursus dengan pencarian dan pagination.
    if (action === "list_courses") {
      const search = String(body.search ?? "").trim();
      const categoryId = String(body.category_id ?? "").trim();
      const page = Math.max(1, Number(body.page) || 1);
      const pageSize = Math.min(50, Math.max(1, Number(body.pageSize) || 10));
      const status = profile.role === "admin"
        ? String(body.status ?? "").trim()
        : "published";

      let query = adminClient
        .from("courses")
        .select("*, categories(id, name)", { count: "exact" });

      if (search) {
        query = query.ilike("title", `%${search}%`);
      }

      if (["draft", "published"].includes(status)) {
        query = query.eq("status", status);
      }

      if (categoryId) {
        query = query.eq("category_id", categoryId);
      }

      const from = (page - 1) * pageSize;
      const to = from + pageSize - 1;

      const { data, error, count } = await query
        .order("created_at", { ascending: false })
        .range(from, to);

      if (error) {
        return jsonResponse({ error: error.message }, 400);
      }

      return jsonResponse({
        data,
        page,
        pageSize,
        total: count ?? 0,
        totalPages: Math.ceil((count ?? 0) / pageSize),
      });
    }

    return jsonResponse({ error: "Action tidak dikenal." }, 400);
  } catch (error) {
    console.error("manage-courses error:", error);
    return jsonResponse({ error: "Terjadi kesalahan pada server." }, 500);
  }
});
