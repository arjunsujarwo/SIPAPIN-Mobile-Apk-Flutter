import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { test } from 'node:test';
import { PGlite } from '@electric-sql/pglite';

test('upgrading the deployed legacy arena preserves completions, XP and characters', async () => {
  const db = new PGlite();
  const student = '20000000-0000-4000-8000-000000000001';
  const admin = '20000000-0000-4000-8000-000000000002';
  const inactive = '20000000-0000-4000-8000-000000000003';
  const mission = '20000000-0000-4000-8000-000000000010';
  const asUser = (id, sql, params = []) => db.transaction(async (tx) => {
    await tx.exec('set local role authenticated');
    await tx.query("select set_config('request.jwt.claim.sub', $1, true)", [id]);
    return tx.query(sql, params);
  });
  try {
    // Match the deployed shape: unique levels, auth.users FKs, old policy names,
    // and no program length/reward columns on arena_progress.
    await db.exec(`
      create role authenticated; create role anon; create role service_role;
      create schema auth;
      create function auth.uid() returns uuid language sql stable as
        $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
      grant usage on schema auth, public to authenticated, anon;
      grant execute on function auth.uid() to authenticated;
      create table auth.users(id uuid primary key);
      insert into auth.users values ('${student}'), ('${admin}'), ('${inactive}');
      create table public.profiles(id uuid primary key references auth.users(id), role text, account_status text, full_name text);
      insert into public.profiles values
        ('${student}', 'user', 'active', 'Siswa Lama'),
        ('${admin}', 'admin', 'active', 'Admin'),
        ('${inactive}', 'admin', 'inactive', 'Admin Nonaktif');
      create table public.arena_missions(
        id uuid primary key default gen_random_uuid(), title text not null,
        description text not null default '', level_number integer not null unique,
        board_size integer not null default 5, start_x integer not null default 0,
        start_y integer not null default 0, start_direction integer not null default 0,
        goal_x integer not null default 2, goal_y integer not null default 2,
        allowed_blocks text[] not null default array['forward','left','right','hello'],
        xp_reward integer not null default 20, is_published boolean not null default false,
        created_at timestamptz not null default now(), updated_at timestamptz not null default now()
      );
      create table public.arena_progress(
        user_id uuid references auth.users(id) on delete cascade,
        mission_id uuid references public.arena_missions(id) on delete cascade,
        completed_at timestamptz not null default now(), primary key(user_id, mission_id)
      );
      create table public.arena_player_preferences(
        user_id uuid primary key references auth.users(id) on delete cascade,
        character_id text not null default 'robot', updated_at timestamptz not null default now()
      );
      create function public.is_arena_admin() returns boolean language sql security definer as
        $$ select exists(select 1 from public.profiles where id=auth.uid() and role='admin') $$;
      create function public.arena_submit_mission(p_mission_id uuid, p_blocks text[])
        returns jsonb language sql as $$ select jsonb_build_object('correct', false) $$;
      alter table public.arena_missions enable row level security;
      alter table public.arena_progress enable row level security;
      alter table public.arena_player_preferences enable row level security;
      create policy "Arena: published missions readable" on public.arena_missions for select using(is_published or public.is_arena_admin());
      create policy "Arena: admin update" on public.arena_missions for update using(public.is_arena_admin());
      create policy "Arena: own progress readable" on public.arena_progress for select using(user_id=auth.uid());
      create policy "Arena: own preferences select" on public.arena_player_preferences for select using(user_id=auth.uid());
      grant all on public.arena_missions, public.arena_progress, public.arena_player_preferences to authenticated;
      grant select on public.arena_missions to anon;
      insert into public.arena_missions(id,title,level_number,start_x,start_y,goal_x,goal_y,is_published)
        values('${mission}', 'Misi lama', 1, 1, 3, 1, 1, true);
      insert into public.arena_progress values('${student}', '${mission}', '2026-10-20T10:00:00Z');
      insert into public.arena_player_preferences(user_id,character_id) values('${student}','owl'),('${inactive}','cat');
    `);
    const migration = await readFile(new URL('../migrations/20261025000000_standalone_game_arena.sql', import.meta.url), 'utf8');
    await db.exec(migration);
    await db.exec(migration);
    const stored = (await asUser(student, 'select * from public.arena_progress')).rows[0];
    assert.equal(stored.xp_awarded, 20);
    assert.equal(stored.best_block_count, null);
    assert.equal(new Date(stored.completed_at).toISOString(), '2026-10-20T10:00:00.000Z');
    assert.equal((await asUser(student, 'select character_id from public.arena_player_preferences')).rows[0].character_id, 'owl');
    const missions = (await asUser(student, 'select id, level_number from public.arena_missions order by level_number')).rows;
    assert.equal(missions.length, 7);
    assert.equal(missions[0].id, mission);
    assert.deepEqual(missions.map((row) => row.level_number), [1, 2, 3, 4, 5, 6, 7]);
    assert.equal((await asUser(inactive, 'select * from public.arena_missions')).rows.length, 0);
    assert.equal((await asUser(inactive, 'select * from public.arena_player_preferences')).rows.length, 0);
    assert.equal((await asUser(inactive, "update public.arena_missions set title='Tidak boleh' returning id")).rows.length, 0);
    await assert.rejects(asUser(student, 'delete from public.arena_progress'), /permission denied/);
    await asUser(admin, 'update public.arena_missions set xp_reward=999 where id=$1', [mission]);
    const replay = (await asUser(student,
      "select public.arena_submit_mission($1, array['forward','forward']) as result", [mission])).rows[0].result;
    assert.equal(replay.correct, true);
    assert.equal(replay.first_completion, false);
    assert.equal(replay.total_xp, 20);
    assert.equal(replay.xp_awarded, 0);
    assert.equal(replay.best_block_count, 2);
  } finally {
    await db.close();
  }
});
