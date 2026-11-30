begin;

create table if not exists public.arena_quiz_questions (
  id uuid primary key default gen_random_uuid(),
  category text not null check (category in ('database', 'uiux', 'analyst', 'security', 'analytics')),
  title text not null check (char_length(btrim(title)) between 3 and 120),
  prompt text not null check (char_length(btrim(prompt)) between 3 and 4000),
  options jsonb not null,
  correct_index integer not null,
  explanation text not null default '' check (char_length(explanation) <= 2000),
  level_number integer not null check (level_number between 1 and 9999),
  xp_reward integer not null default 20 check (xp_reward between 0 and 1000),
  is_published boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (jsonb_typeof(options) = 'array'),
  check (jsonb_array_length(options) between 2 and 6),
  check (correct_index >= 0 and correct_index < jsonb_array_length(options))
);
create index if not exists arena_quiz_questions_category_level_idx
  on public.arena_quiz_questions(category, level_number, id);

create table if not exists public.arena_quiz_completions (
  user_id uuid not null references public.profiles(id) on delete cascade,
  question_id uuid not null references public.arena_quiz_questions(id) on delete cascade,
  category text not null check (category in ('database', 'uiux', 'analyst', 'security', 'analytics')),
  completed_at timestamptz not null default now(),
  xp_awarded integer not null check (xp_awarded between 0 and 1000),
  primary key (user_id, question_id)
);
create index if not exists arena_quiz_completions_question_idx
  on public.arena_quiz_completions(question_id);
create index if not exists arena_quiz_completions_user_category_idx
  on public.arena_quiz_completions(user_id, category);

create or replace function public.arena_validate_quiz()
returns trigger language plpgsql set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' and new.category is distinct from old.category then
    raise exception 'Kategori soal tidak dapat diubah. Buat soal baru pada kategori tujuan.';
  end if;
  if jsonb_typeof(new.options) is distinct from 'array' then
    raise exception 'Pilihan jawaban harus berupa daftar.';
  end if;
  if exists (select 1 from jsonb_array_elements(new.options) as option
    where jsonb_typeof(option) <> 'string') then
    raise exception 'Setiap pilihan harus berupa teks.';
  end if;
  select coalesce(jsonb_agg(regexp_replace(option,
    '^[[:space:]]+|[[:space:]]+$', '', 'g')), '[]'::jsonb)
    into new.options from jsonb_array_elements_text(new.options) as option;
  if exists (select 1 from jsonb_array_elements_text(new.options) as option
    where char_length(btrim(option)) not between 1 and 500) then
    raise exception 'Setiap pilihan harus berisi 1–500 karakter.';
  end if;
  if jsonb_array_length(new.options) <> (
    select count(distinct btrim(option)) from jsonb_array_elements_text(new.options) as option
  ) then
    raise exception 'Pilihan jawaban tidak boleh duplikat.';
  end if;
  new.title := btrim(new.title);
  new.prompt := btrim(new.prompt);
  new.updated_at := now();
  return new;
end;
$$;
drop trigger if exists arena_validate_quiz on public.arena_quiz_questions;
create trigger arena_validate_quiz before insert or update on public.arena_quiz_questions
  for each row execute function public.arena_validate_quiz();

alter table public.arena_quiz_questions enable row level security;
alter table public.arena_quiz_completions enable row level security;
drop policy if exists arena_quiz_admin on public.arena_quiz_questions;
create policy arena_quiz_admin on public.arena_quiz_questions for all to authenticated
  using (public.arena_is_admin()) with check (public.arena_is_admin());
drop policy if exists arena_quiz_completions_read on public.arena_quiz_completions;
create policy arena_quiz_completions_read on public.arena_quiz_completions for select to authenticated
  using (public.arena_is_admin() or (user_id = auth.uid() and public.arena_is_student()));

-- A student receives no answer key or explanation before submitting an answer.
create or replace function public.arena_list_quiz_questions(
  p_category text, p_offset integer default 0, p_limit integer default 500
)
returns table(id uuid, category text, title text, prompt text, options jsonb,
  level_number integer, xp_reward integer, is_published boolean)
language plpgsql security definer set search_path = ''
as $$
begin
  if not (public.arena_is_student() or public.arena_is_admin()) then
    raise exception 'Akun aktif diperlukan.' using errcode = '42501';
  end if;
  return query select question.id, question.category, question.title, question.prompt,
    question.options, question.level_number, question.xp_reward, question.is_published
    from public.arena_quiz_questions as question
    where question.category = p_category and question.is_published
    order by question.level_number, question.id
    limit greatest(1, least(coalesce(p_limit, 500), 500))
    offset greatest(0, coalesce(p_offset, 0));
end;
$$;

create or replace function public.arena_submit_quiz(p_question_id uuid, p_choice integer)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  player_id uuid := auth.uid();
  question public.arena_quiz_questions%rowtype;
  player_role text;
  player_status text;
  correct boolean;
  first_completion boolean := false;
  awarded integer := 0;
  total_xp bigint;
begin
  select role, account_status into player_role, player_status from public.profiles
    where id = player_id for update;
  if player_id is null or player_role is distinct from 'user'
    or player_status is distinct from 'active' then
    raise exception 'Hanya mahasiswa aktif yang dapat mengirim jawaban.' using errcode = '42501';
  end if;
  select * into question from public.arena_quiz_questions
    where id = p_question_id and is_published for share;
  if not found then raise exception 'Soal tidak tersedia atau belum dipublikasikan.'; end if;
  if p_choice is null or p_choice < 0 or p_choice >= jsonb_array_length(question.options) then
    raise exception 'Pilih salah satu jawaban yang tersedia.';
  end if;
  correct := p_choice = question.correct_index;
  if correct then
    insert into public.arena_quiz_completions(user_id, question_id, category, xp_awarded)
      values (player_id, question.id, question.category, question.xp_reward)
      on conflict (user_id, question_id) do nothing;
    first_completion := found;
    if first_completion then awarded := question.xp_reward; end if;
  end if;
  select coalesce(sum(completion.xp_awarded), 0) into total_xp
    from public.arena_quiz_completions as completion
    where completion.user_id = player_id and completion.category = question.category;
  return jsonb_build_object('correct', correct, 'correct_index', question.correct_index,
    'explanation', question.explanation, 'first_completion', first_completion,
    'xp_awarded', awarded, 'total_xp', total_xp);
end;
$$;

create or replace function public.arena_quiz_progress(
  p_category text, p_admin boolean default false,
  p_offset integer default 0, p_limit integer default 500
)
returns table(user_id uuid, question_id uuid, category text, completed_at timestamptz,
  xp_awarded integer, player_name text, question_title text)
language plpgsql security definer set search_path = ''
as $$
begin
  if p_admin is null then raise exception 'Mode laporan tidak valid.'; end if;
  if p_admin and not public.arena_is_admin() then
    raise exception 'Akses admin diperlukan.' using errcode = '42501';
  elsif not p_admin and not (public.arena_is_student() or public.arena_is_admin()) then
    raise exception 'Akun aktif diperlukan.' using errcode = '42501';
  end if;
  return query select completion.user_id, completion.question_id, completion.category,
    completion.completed_at, completion.xp_awarded,
    case when p_admin then profile.full_name::text else '' end, question.title
    from public.arena_quiz_completions as completion
    join public.arena_quiz_questions as question on question.id = completion.question_id
    join public.profiles as profile on profile.id = completion.user_id
    where completion.category = p_category and (p_admin or completion.user_id = auth.uid())
    order by completion.completed_at desc, completion.user_id, completion.question_id
    limit greatest(1, least(coalesce(p_limit, 500), 500))
    offset greatest(0, coalesce(p_offset, 0));
end;
$$;

revoke all on public.arena_quiz_questions, public.arena_quiz_completions from anon, authenticated;
grant select, insert, update, delete on public.arena_quiz_questions to authenticated;
grant select on public.arena_quiz_completions to authenticated;
grant all on public.arena_quiz_questions, public.arena_quiz_completions to service_role;
revoke all on function public.arena_validate_quiz(),
  public.arena_list_quiz_questions(text, integer, integer),
  public.arena_submit_quiz(uuid, integer), public.arena_quiz_progress(text, boolean, integer, integer)
  from public, anon, authenticated;
grant execute on function public.arena_list_quiz_questions(text, integer, integer),
  public.arena_submit_quiz(uuid, integer), public.arena_quiz_progress(text, boolean, integer, integer)
  to authenticated;

insert into public.arena_quiz_questions(id, category, title, prompt, options,
  correct_index, explanation, level_number, xp_reward, is_published)
values
  ('a2501000-0000-4000-8000-000000000001', 'database', 'Detektif mahasiswa aktif',
    'Tabel mahasiswa memiliki kolom nim, nama, dan status. Pilih query untuk menampilkan nama mahasiswa dengan status aktif saja.',
    jsonb_build_array('SELECT nama FROM mahasiswa;', 'SELECT nama FROM mahasiswa WHERE status = ''aktif'';', 'DELETE FROM mahasiswa WHERE status = ''aktif'';'),
    1, 'WHERE menyaring baris yang sesuai kondisi. SELECT tanpa WHERE mengambil semua mahasiswa, sedangkan DELETE menghapus data.', 1, 20, true),
  ('a2501000-0000-4000-8000-000000000002', 'database', 'Misteri relasi KRS',
    'Tabel krs menyimpan mahasiswa_id yang merujuk mahasiswa.id. Aturan apa yang memastikan KRS tidak merujuk mahasiswa yang tidak ada?',
    jsonb_build_array('FOREIGN KEY pada krs.mahasiswa_id', 'ORDER BY mahasiswa_id', 'Mengganti nama tabel'),
    0, 'FOREIGN KEY menjaga integritas referensial sehingga ID yang dirujuk harus ada pada tabel mahasiswa.', 2, 30, true),
  ('a2501000-0000-4000-8000-000000000003', 'database', 'Rekap jumlah pendaftar',
    'Data enrollment: Basis Data = 3 pendaftar, Pemrograman = 5 pendaftar. Pilih query untuk menghitung jumlah pendaftar setiap course_id.',
    jsonb_build_array('SELECT COUNT(*) FROM enrollment;', 'SELECT course_id FROM enrollment ORDER BY course_id;', 'SELECT course_id, COUNT(*) FROM enrollment GROUP BY course_id;'),
    2, 'GROUP BY membagi baris berdasarkan kursus; COUNT(*) menghitung setiap kelompok. Tanpa GROUP BY, hasilnya hanya jumlah keseluruhan.', 3, 40, true),
  ('a2501000-0000-4000-8000-000000000004', 'uiux', 'Formulir yang membantu',
    'Pengguna gagal mengirim formulir pendaftaran karena alamat email salah. Respons antarmuka mana yang paling membantu?',
    jsonb_build_array('Kosongkan seluruh formulir tanpa pesan', 'Pertahankan isian dan tampilkan pesan spesifik di kolom email', 'Tampilkan hanya kode Error 400'),
    1, 'Pesan spesifik di dekat kolom bermasalah membantu pemulihan. Mempertahankan isian mengurangi pekerjaan berulang.', 1, 20, true),
  ('a2501000-0000-4000-8000-000000000005', 'uiux', 'Navigasi yang mudah dikenali',
    'Aplikasi kampus memakai ikon tanpa label untuk menu utama. Mahasiswa baru sulit menemukan KRS. Perbaikan mana yang paling tepat?',
    jsonb_build_array('Tambahkan label KRS pada ikon dan gunakan posisi navigasi yang konsisten', 'Ganti semua ikon setiap minggu', 'Sembunyikan menu di halaman tanpa petunjuk'),
    0, 'Label dan posisi yang konsisten mendukung pengenalan, mengurangi kebutuhan mengingat arti ikon.', 2, 30, true),
  ('a2501000-0000-4000-8000-000000000006', 'uiux', 'Desain untuk semua',
    'Status lulus dan gagal dibedakan hanya dengan warna hijau dan merah. Apa yang perlu ditambahkan agar informasi lebih mudah diakses?',
    jsonb_build_array('Gunakan warna dengan saturasi lebih tinggi saja', 'Hilangkan semua status', 'Tambahkan teks atau ikon bermakna serta kontras yang cukup'),
    2, 'Warna tidak boleh menjadi satu-satunya penyampai informasi. Teks atau ikon membantu pengguna dengan keterbatasan persepsi warna.', 3, 40, true),
  ('a2501000-0000-4000-8000-000000000007', 'analyst', 'Temukan kebutuhan pengguna',
    'Tim akan membangun sistem peminjaman laboratorium. Petugas dan mahasiswa memiliki alur yang berbeda. Langkah awal terbaik adalah?',
    jsonb_build_array('Langsung memilih warna halaman', 'Wawancarai kedua peran dan petakan proses peminjaman saat ini', 'Menulis kode tanpa validasi kebutuhan'),
    1, 'Elicitation kebutuhan dari seluruh peran membantu memahami masalah nyata dan batas proses sebelum merancang solusi.', 1, 20, true),
  ('a2501000-0000-4000-8000-000000000008', 'analyst', 'Atasi antrean persetujuan',
    'Semua permohonan KRS menunggu satu dosen walau sebagian besar memenuhi syarat otomatis. Usulan proses mana yang perlu diuji lebih dahulu?',
    jsonb_build_array('Validasi prasyarat otomatis dan arahkan hanya kasus pengecualian ke dosen', 'Tambah kolom formulir tanpa tujuan', 'Minta mahasiswa mengirim permohonan yang sama berulang'),
    0, 'Otomasi aturan yang jelas mengurangi beban rutin. Kasus pengecualian tetap ditinjau dosen dan usulan perlu divalidasi dengan pemangku kepentingan.', 2, 30, true),
  ('a2501000-0000-4000-8000-000000000009', 'analyst', 'Kriteria penerimaan yang terukur',
    'Kebutuhan berbunyi: sistem harus cepat. Pilih kriteria penerimaan yang dapat diuji secara objektif.',
    jsonb_build_array('Sistem terasa keren', 'Semua pengguna pasti puas', '95% pencarian katalog selesai dalam 2 detik pada beban 100 pengguna bersamaan'),
    2, 'Kriteria yang terukur menyebut metrik, ambang, dan kondisi beban. Tim dapat menguji hasil terhadap ukuran yang sama.', 3, 40, true),
  ('a2501000-0000-4000-8000-000000000010', 'security', 'Pesan login mencurigakan',
    'Email mendesak Anda memasukkan password kampus lewat domain yang berbeda. Apa tindakan paling aman?',
    jsonb_build_array('Buka portal kampus melalui alamat resmi dan laporkan email mencurigakan', 'Masukkan password agar akun tidak diblokir', 'Teruskan email dan password ke teman'),
    0, 'Verifikasi melalui kanal resmi membantu menghindari phishing. Jangan memasukkan password lewat tautan yang tidak terverifikasi.', 1, 20, true),
  ('a2501000-0000-4000-8000-000000000011', 'security', 'Akses sesuai kebutuhan',
    'Akun mahasiswa dapat mengubah nilai semua mahasiswa melalui endpoint yang tidak memeriksa peran. Perbaikan utamanya adalah?',
    jsonb_build_array('Sembunyikan tombol ubah nilai saja', 'Periksa autentikasi, peran, dan hak akses objek di server pada setiap operasi', 'Ganti nama endpoint tanpa pemeriksaan akses'),
    1, 'Antarmuka dapat dilewati. Otorisasi server harus memeriksa peran dan objek yang boleh diakses sesuai prinsip hak akses minimum.', 2, 30, true),
  ('a2501000-0000-4000-8000-000000000012', 'security', 'Input pencarian yang aman',
    'Aplikasi membangun SQL dengan menggabungkan teks input pengguna langsung ke query. Bagaimana mencegah SQL injection?',
    jsonb_build_array('Batasi panjang nama pengguna saja', 'Sembunyikan pesan error saja', 'Gunakan query berparameter dan validasi input sesuai kebutuhan'),
    2, 'Parameter memisahkan data input dari struktur SQL. Validasi membantu kualitas input, tetapi bukan pengganti parameterisasi.', 3, 40, true),
  ('a2501000-0000-4000-8000-000000000013', 'analytics', 'Baca tren penjualan',
    'Penjualan Januari = 100 unit dan Februari = 125 unit. Berapa persentase pertumbuhan dari Januari ke Februari?',
    jsonb_build_array('20%', '25%', '125%'),
    1, 'Pertumbuhan dihitung (125 - 100) / 100 × 100% = 25%. Pembagi adalah nilai pada periode awal.', 1, 20, true),
  ('a2501000-0000-4000-8000-000000000014', 'analytics', 'Angka yang mewakili',
    'Durasi layanan dalam menit: 4, 5, 5, 6, 80. Nilai apa yang lebih mewakili layanan biasa ketika ada pencilan ekstrem?',
    jsonb_build_array('Median = 5 menit', 'Maksimum = 80 menit', 'Jumlah = 100 menit'),
    0, 'Median adalah nilai tengah data terurut dan lebih tahan terhadap pencilan. Rata-rata pada data ini adalah 20 menit.', 2, 30, true),
  ('a2501000-0000-4000-8000-000000000015', 'analytics', 'Hubungan bukan sebab',
    'Data menunjukkan jumlah pengunjung dan penjualan meningkat bersamaan. Kesimpulan paling tepat dari pengamatan ini adalah?',
    jsonb_build_array('Setiap pengunjung pasti membeli', 'Pengunjung selalu menjadi satu-satunya penyebab penjualan', 'Ada hubungan pada data, tetapi hubungan sebab-akibat memerlukan analisis lebih lanjut'),
    2, 'Korelasi menunjukkan hubungan, bukan bukti penyebab tunggal. Faktor seperti promosi, musim, dan harga juga perlu dipertimbangkan.', 3, 40, true)
on conflict (id) do nothing;

commit;
