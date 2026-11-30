begin;

-- Arena mandiri, terpisah dari enrollment dan tantangan milik kursus.
create table if not exists public.arena_missions (
  id uuid primary key default gen_random_uuid(),
  title text not null check (char_length(btrim(title)) between 3 and 120),
  description text not null default '' check (char_length(description) <= 2000),
  level_number integer not null unique check (level_number between 1 and 9999),
  board_size integer not null default 5 check (board_size between 3 and 12),
  start_x integer not null,
  start_y integer not null,
  start_direction integer not null default 0 check (start_direction between 0 and 3),
  goal_x integer not null,
  goal_y integer not null,
  allowed_blocks text[] not null default array['forward', 'left', 'right', 'hello'],
  xp_reward integer not null default 20 check (xp_reward between 0 and 1000),
  is_published boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (start_x >= 0 and start_x < board_size and start_y >= 0 and start_y < board_size),
  check (goal_x >= 0 and goal_x < board_size and goal_y >= 0 and goal_y < board_size),
  check (start_x <> goal_x or start_y <> goal_y),
  check (cardinality(allowed_blocks) between 1 and 4),
  check (allowed_blocks <@ array['forward', 'left', 'right', 'hello']::text[]),
  check (array_position(allowed_blocks, null) is null)
);

create index if not exists arena_missions_level_idx
  on public.arena_missions(level_number, id);

create table if not exists public.arena_progress (
  user_id uuid not null references public.profiles(id) on delete cascade,
  mission_id uuid not null references public.arena_missions(id) on delete cascade,
  completed_at timestamptz not null default now(),
  best_block_count integer check (best_block_count between 1 and 100),
  xp_awarded integer not null check (xp_awarded between 0 and 1000),
  primary key (user_id, mission_id)
);
create index if not exists arena_progress_mission_idx on public.arena_progress(mission_id);

-- Upgrade installations that created the original three arena tables manually.
-- Old completions have no recorded program length; NULL means unknown until replay.
alter table public.arena_progress add column if not exists best_block_count integer;
alter table public.arena_progress add column if not exists xp_awarded integer;
update public.arena_progress as progress set xp_awarded = mission.xp_reward
  from public.arena_missions as mission
  where mission.id = progress.mission_id and progress.xp_awarded is null;
alter table public.arena_progress alter column xp_awarded set not null;
alter table public.arena_progress drop constraint if exists arena_progress_record_valid;
alter table public.arena_progress add constraint arena_progress_record_valid
  check ((best_block_count is null or best_block_count between 1 and 100)
    and xp_awarded between 0 and 1000);

alter table public.arena_missions drop constraint if exists arena_missions_configuration_valid;
alter table public.arena_missions add constraint arena_missions_configuration_valid check (
  char_length(btrim(title)) between 3 and 120 and char_length(description) <= 2000
  and level_number between 1 and 9999 and board_size between 3 and 12
  and start_direction between 0 and 3 and xp_reward between 0 and 1000
  and start_x >= 0 and start_x < board_size and start_y >= 0 and start_y < board_size
  and goal_x >= 0 and goal_x < board_size and goal_y >= 0 and goal_y < board_size
  and (start_x <> goal_x or start_y <> goal_y)
  and cardinality(allowed_blocks) between 1 and 4
  and allowed_blocks <@ array['forward', 'left', 'right', 'hello']::text[]
  and array_position(allowed_blocks, null) is null
);

create table if not exists public.arena_player_preferences (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  character_id text not null default 'robot' check (character_id in ('robot', 'fox', 'owl', 'cat')),
  updated_at timestamptz not null default now()
);

create or replace function public.arena_is_admin()
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (select 1 from public.profiles
    where id = auth.uid() and role = 'admin' and account_status = 'active');
$$;

create or replace function public.arena_is_student()
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (select 1 from public.profiles
    where id = auth.uid() and role = 'user' and account_status = 'active');
$$;

-- Tanpa hambatan, semua titik dapat dicapai jika ada maju dan salah satu belokan.
-- Jika hanya maju, tujuan harus berada di depan arah awal pada garis yang sama.
create or replace function public.arena_validate_mission()
returns trigger language plpgsql set search_path = ''
as $$
begin
  if not ('forward' = any(new.allowed_blocks)) then
    raise exception 'Misi harus menyediakan blok maju agar tujuan dapat dicapai.';
  end if;
  if cardinality(new.allowed_blocks) <> (
    select count(distinct block) from unnest(new.allowed_blocks) as block
  ) then
    raise exception 'Blok yang diizinkan tidak boleh duplikat.';
  end if;
  if not (new.allowed_blocks && array['left', 'right']::text[]) and not (
    (new.start_direction = 0 and new.goal_x = new.start_x and new.goal_y < new.start_y) or
    (new.start_direction = 1 and new.goal_y = new.start_y and new.goal_x > new.start_x) or
    (new.start_direction = 2 and new.goal_x = new.start_x and new.goal_y > new.start_y) or
    (new.start_direction = 3 and new.goal_y = new.start_y and new.goal_x < new.start_x)
  ) then
    raise exception 'Tujuan tidak dapat dicapai dengan blok yang dipilih.';
  end if;
  new.title := btrim(new.title);
  new.updated_at := now();
  return new;
end;
$$;
drop trigger if exists arena_validate_mission on public.arena_missions;
create trigger arena_validate_mission before insert or update on public.arena_missions
  for each row execute function public.arena_validate_mission();

alter table public.arena_missions enable row level security;
alter table public.arena_progress enable row level security;
alter table public.arena_player_preferences enable row level security;

-- Replace the legacy policies too: their role checks did not require active accounts.
drop policy if exists "Arena: admin delete" on public.arena_missions;
drop policy if exists "Arena: admin insert" on public.arena_missions;
drop policy if exists "Arena: admin update" on public.arena_missions;
drop policy if exists "Arena: published missions readable" on public.arena_missions;
drop policy if exists "Arena: own preferences insert" on public.arena_player_preferences;
drop policy if exists "Arena: own preferences select" on public.arena_player_preferences;
drop policy if exists "Arena: own preferences update" on public.arena_player_preferences;
drop policy if exists "Arena: own progress readable" on public.arena_progress;

drop policy if exists arena_missions_read on public.arena_missions;
create policy arena_missions_read on public.arena_missions for select to authenticated
  using (public.arena_is_admin() or (is_published and public.arena_is_student()));
drop policy if exists arena_missions_admin on public.arena_missions;
create policy arena_missions_admin on public.arena_missions for all to authenticated
  using (public.arena_is_admin()) with check (public.arena_is_admin());

drop policy if exists arena_progress_read on public.arena_progress;
create policy arena_progress_read on public.arena_progress for select to authenticated
  using (public.arena_is_admin() or (user_id = auth.uid() and public.arena_is_student()));

drop policy if exists arena_preferences_own on public.arena_player_preferences;
create policy arena_preferences_own on public.arena_player_preferences for all to authenticated
  using (user_id = auth.uid() and public.arena_is_student())
  with check (user_id = auth.uid() and public.arena_is_student());

-- Pemeriksaan di server; koordinat, hadiah dan ID siswa tidak diterima dari client.
create or replace function public.arena_submit_mission(p_mission_id uuid, p_blocks text[])
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  player_id uuid := auth.uid();
  mission public.arena_missions%rowtype;
  player_role text;
  player_status text;
  pos_x integer;
  pos_y integer;
  facing integer;
  command text;
  correct boolean := true;
  first_completion boolean := false;
  awarded integer := 0;
  best integer;
  total_xp bigint;
begin
  -- Serialize submissions by this player, including different missions.
  select role, account_status into player_role, player_status
    from public.profiles where id = player_id for update;
  if player_id is null or player_role is distinct from 'user'
    or player_status is distinct from 'active' then
    raise exception 'Hanya mahasiswa aktif yang dapat mengirim program.' using errcode = '42501';
  end if;

  select * into mission from public.arena_missions
    where id = p_mission_id and is_published for share;
  if not found then
    raise exception 'Misi tidak tersedia atau belum dipublikasikan.';
  end if;
  if p_blocks is null or cardinality(p_blocks) not between 1 and 100
    or array_ndims(p_blocks) <> 1 or array_position(p_blocks, null) is not null then
    raise exception 'Program harus berisi 1–100 blok.';
  end if;
  if not (p_blocks <@ mission.allowed_blocks) then
    raise exception 'Program menggunakan blok yang tidak diizinkan.';
  end if;

  pos_x := mission.start_x;
  pos_y := mission.start_y;
  facing := mission.start_direction;
  foreach command in array p_blocks loop
    case command
      when 'left' then facing := (facing + 3) % 4;
      when 'right' then facing := (facing + 1) % 4;
      when 'forward' then
        pos_x := pos_x + (array[0, 1, 0, -1])[facing + 1];
        pos_y := pos_y + (array[-1, 0, 1, 0])[facing + 1];
        if pos_x < 0 or pos_y < 0 or pos_x >= mission.board_size or pos_y >= mission.board_size then
          correct := false;
          exit;
        end if;
      when 'hello' then null;
      else raise exception 'Perintah tidak dikenal.';
    end case;
  end loop;
  correct := correct and pos_x = mission.goal_x and pos_y = mission.goal_y;

  if correct then
    insert into public.arena_progress(user_id, mission_id, best_block_count, xp_awarded)
      values (player_id, mission.id, cardinality(p_blocks), mission.xp_reward)
      on conflict (user_id, mission_id) do nothing;
    first_completion := found;
    if first_completion then awarded := mission.xp_reward; end if;
    update public.arena_progress set best_block_count = least(best_block_count, cardinality(p_blocks))
      where user_id = player_id and mission_id = mission.id
      returning best_block_count into best;
  end if;
  select coalesce(sum(xp_awarded), 0) into total_xp
    from public.arena_progress where user_id = player_id;
  return jsonb_build_object('correct', correct, 'first_completion', first_completion,
    'xp_awarded', awarded, 'total_xp', total_xp, 'best_block_count', best);
end;
$$;

-- Join nama hanya di endpoint admin agar tidak membuka profil siswa lain.
create or replace function public.arena_admin_progress(p_offset integer default 0, p_limit integer default 500)
returns table (user_id uuid, mission_id uuid, completed_at timestamptz,
  best_block_count integer, xp_awarded integer, player_name text, mission_title text)
language plpgsql security definer set search_path = ''
as $$
begin
  if not public.arena_is_admin() then
    raise exception 'Akses admin diperlukan.' using errcode = '42501';
  end if;
  return query select progress.user_id, progress.mission_id, progress.completed_at,
    progress.best_block_count, progress.xp_awarded, profile.full_name::text, mission.title
    from public.arena_progress as progress
    join public.profiles as profile on profile.id = progress.user_id
    join public.arena_missions as mission on mission.id = progress.mission_id
    order by progress.completed_at desc, progress.user_id, progress.mission_id
    limit greatest(1, least(coalesce(p_limit, 500), 500))
    offset greatest(0, coalesce(p_offset, 0));
end;
$$;

revoke all on public.arena_missions, public.arena_progress, public.arena_player_preferences from anon, authenticated;
grant select, insert, update, delete on public.arena_missions to authenticated;
grant select on public.arena_progress to authenticated;
grant select, insert, update on public.arena_player_preferences to authenticated;
grant all on public.arena_missions, public.arena_progress, public.arena_player_preferences to service_role;
revoke all on function public.arena_is_admin(), public.arena_is_student(),
  public.arena_validate_mission(), public.arena_submit_mission(uuid, text[]),
  public.arena_admin_progress(integer, integer) from public, anon, authenticated;
grant execute on function public.arena_is_admin(), public.arena_is_student(),
  public.arena_submit_mission(uuid, text[]), public.arena_admin_progress(integer, integer) to authenticated;

with seeds(id, title, description, level_number, board_size, start_x, start_y,
  start_direction, goal_x, goal_y, allowed_blocks, xp_reward, is_published) as (values
  ('a2500000-0000-4000-8000-000000000001', 'Langkah pertama', 'Gunakan dua blok Maju untuk mencapai bendera. Arah awal: atas.', 1, 5, 1, 3, 0, 1, 1, array['forward', 'hello'], 20, true),
  ('a2500000-0000-4000-8000-000000000002', 'Belok ke tujuan', 'Maju, belok kanan, lalu lanjutkan perjalanan menuju bendera.', 2, 5, 0, 4, 0, 2, 2, array['forward', 'right', 'hello'], 30, true),
  ('a2500000-0000-4000-8000-000000000003', 'Jelajah sudut', 'Susun rute dari kanan bawah ke kiri atas. Cermati arah karakter.', 3, 5, 4, 4, 0, 0, 0, array['forward', 'left', 'right'], 40, true),
  ('a2500000-0000-4000-8000-000000000004', 'Arah yang berbeda', 'Karakter menghadap ke kanan. Temukan rute menuju pojok kiri bawah.', 4, 6, 2, 1, 1, 0, 5, array['forward', 'left', 'right', 'hello'], 50, true),
  ('a2500000-0000-4000-8000-000000000005', 'Tantangan belok kiri', 'Hanya tersedia belok kiri. Gunakan perubahan arah dengan cermat.', 5, 7, 0, 6, 0, 6, 0, array['forward', 'left'], 60, true),
  ('a2500000-0000-4000-8000-000000000006', 'Ekspedisi terakhir', 'Jelajahi papan besar dan selesaikan program seefisien mungkin.', 6, 8, 7, 0, 2, 0, 7, array['forward', 'left', 'right', 'hello'], 80, true)
), level_offset as (
  select coalesce(max(level_number), 0) as number from public.arena_missions
)
insert into public.arena_missions(id, title, description, level_number, board_size,
  start_x, start_y, start_direction, goal_x, goal_y, allowed_blocks, xp_reward, is_published)
select seeds.id::uuid, seeds.title, seeds.description, seeds.level_number + level_offset.number,
  seeds.board_size, seeds.start_x, seeds.start_y, seeds.start_direction,
  seeds.goal_x, seeds.goal_y, seeds.allowed_blocks, seeds.xp_reward, seeds.is_published
  from seeds cross join level_offset
  where not exists (select 1 from public.arena_missions as existing where existing.id = seeds.id::uuid)
on conflict (id) do nothing;

commit;
