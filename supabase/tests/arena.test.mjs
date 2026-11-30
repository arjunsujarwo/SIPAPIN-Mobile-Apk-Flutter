import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { test, before, after } from 'node:test';
import { PGlite } from '@electric-sql/pglite';

// Run the actual PostgreSQL migration, RPCs, privileges and RLS without Docker.
const db = new PGlite();
const student = '10000000-0000-4000-8000-000000000001';
const other = '10000000-0000-4000-8000-000000000002';
const admin = '10000000-0000-4000-8000-000000000003';
const blocked = '10000000-0000-4000-8000-000000000004';
const mission1 = 'a2500000-0000-4000-8000-000000000001';
const mission2 = 'a2500000-0000-4000-8000-000000000002';
const draft = 'a2500000-0000-4000-8000-000000000010';
const quiz1 = 'a2501000-0000-4000-8000-000000000001';
const quizDraft = 'a2501000-0000-4000-8000-000000000020';

async function asUser(id, sql, params = []) {
  // Each operation has its own transaction so failures cannot leak identity.
  return db.transaction(async (tx) => {
    await tx.exec('set local role authenticated');
    await tx.query("select set_config('request.jwt.claim.sub', $1, true)", [id]);
    return tx.query(sql, params);
  });
}
const submit = async (id, blocks, mission = mission1) =>
  (await asUser(id, 'select public.arena_submit_mission($1, $2::text[]) as result', [mission, blocks])).rows[0].result;

before(async () => {
  await db.exec(`
    create role anon; create role authenticated; create role service_role;
    create schema auth;
    create function auth.uid() returns uuid language sql stable as
      $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
    grant usage on schema auth, public to authenticated, anon;
    grant execute on function auth.uid() to authenticated;
    create table public.profiles(id uuid primary key, role text, account_status text, full_name text);
    alter table public.profiles enable row level security;
    insert into public.profiles values
      ('${student}', 'user', 'active', 'Siswa Pertama'),
      ('${other}', 'user', 'active', 'Siswa Kedua'),
      ('${admin}', 'admin', 'active', 'Admin'),
      ('${blocked}', 'user', 'inactive', 'Nonaktif');
  `);
  const migration = await readFile(new URL('../migrations/20261025000000_standalone_game_arena.sql', import.meta.url), 'utf8');
  await db.exec(migration);
  // Migration can be reapplied safely and does not duplicate seed missions.
  await db.exec(migration);
  const quizMigration = await readFile(new URL('../migrations/20261025010000_topic_game_arena.sql', import.meta.url), 'utf8');
  await db.exec(quizMigration);
  await db.exec(quizMigration);
  await asUser(admin, `insert into public.arena_missions
    (id, title, level_number, start_x, start_y, goal_x, goal_y, is_published)
    values ($1, 'Misi Draft', 10, 0, 4, 0, 2, false)`, [draft]);
  await asUser(admin, `insert into public.arena_quiz_questions
    (id, category, title, prompt, options, correct_index, level_number)
    values ($1, 'database', 'Soal draf', 'Pilih yang benar.', '["Benar", "Salah"]', 0, 10)`, [quizDraft]);
});

after(async () => { await db.close(); });

test('seed missions are playable, drafts visible only to active admin', async () => {
  assert.equal((await asUser(student, 'select id from public.arena_missions')).rows.length, 6);
  assert.equal((await asUser(admin, 'select id from public.arena_missions')).rows.length, 7);
  assert.equal((await asUser(blocked, 'select id from public.arena_missions')).rows.length, 0);
  const anonymous = await db.transaction(async (tx) => {
    await tx.exec('set local role anon');
    return tx.query('select * from public.arena_missions');
  }).catch((error) => error);
  assert.match(anonymous.message, /permission denied/);
});

test('wrong destination and collision never award completion or XP', async () => {
  for (const program of [['forward'], ['forward', 'forward', 'forward', 'forward']]) {
    const result = await submit(student, program);
    assert.equal(result.correct, false);
    assert.equal(result.total_xp, 0);
    assert.equal(result.xp_awarded, 0);
  }
  assert.equal((await asUser(student, 'select * from public.arena_progress')).rows.length, 0);
});

test('server rejects invalid length, nulls and disallowed commands', async () => {
  for (const program of [[], null, ['forward', null], ['teleport'], ['right'], Array(101).fill('hello')]) {
    await assert.rejects(submit(student, program), /blok|Program/);
  }
  await assert.rejects(asUser(student,
    "select public.arena_submit_mission($1, array[['forward','forward'],['forward','forward']])",
    [mission1]));
});

test('first successful solution awards once, replay improves best without extra XP', async () => {
  const first = await submit(student, ['hello', 'forward', 'forward']);
  assert.deepEqual(first, { correct: true, first_completion: true, xp_awarded: 20, total_xp: 20, best_block_count: 3 });
  const before = (await asUser(student, 'select completed_at from public.arena_progress')).rows[0].completed_at;
  const replay = await submit(student, ['forward', 'forward']);
  assert.deepEqual(replay, { correct: true, first_completion: false, xp_awarded: 0, total_xp: 20, best_block_count: 2 });
  assert.deepEqual((await asUser(student, 'select completed_at from public.arena_progress')).rows[0].completed_at, before);
  await asUser(admin, 'update public.arena_missions set xp_reward = 999 where id = $1', [mission1]);
  assert.equal((await submit(student, ['forward', 'forward'])).total_xp, 20);
  await asUser(admin, 'update public.arena_missions set xp_reward = 20 where id = $1', [mission1]);
});

test('entire program must end at the finish, and turns follow simulator orientation', async () => {
  assert.equal((await submit(other, ['forward', 'forward', 'forward'])).correct, false);
  const route = ['forward', 'forward', 'right', 'forward', 'forward'];
  const result = await submit(student, route, mission2);
  assert.equal(result.correct, true);
  assert.equal(result.total_xp, 50);
  assert.equal(result.best_block_count, 5);
});

test('users cannot forge progress, change missions or read another player progress', async () => {
  await assert.rejects(asUser(other, `insert into public.arena_progress
    (user_id, mission_id, best_block_count, xp_awarded) values ($1, $2, 1, 1000)`, [other, mission1]), /permission denied/);
  await assert.rejects(asUser(other, `insert into public.arena_missions
    (title, level_number, start_x, start_y, goal_x, goal_y) values ('Palsu', 30, 0, 4, 0, 1)`), /row-level security/);
  assert.equal((await asUser(other, 'update public.arena_missions set xp_reward = 1000 returning id')).rows.length, 0);
  assert.equal((await asUser(other, 'select * from public.arena_progress')).rows.length, 0);
  assert.equal((await asUser(admin, 'select * from public.arena_progress')).rows.length, 2);
  await assert.rejects(asUser(student, 'select * from public.arena_admin_progress()'), /admin/);
});

test('inactive users, anonymous and admins cannot submit, nor can students play drafts', async () => {
  for (const user of [blocked, admin, '']) {
    await assert.rejects(submit(user, ['forward', 'forward']), /mahasiswa aktif/);
  }
  await assert.rejects(submit(student, ['forward', 'forward'], draft), /belum dipublikasikan/);
});

test('character choices persist for their owner with allowed values only', async () => {
  await asUser(student, `insert into public.arena_player_preferences(user_id, character_id)
    values ($1, 'owl') on conflict(user_id) do update set character_id = excluded.character_id`, [student]);
  assert.equal((await asUser(student, 'select character_id from public.arena_player_preferences')).rows[0].character_id, 'owl');
  assert.equal((await asUser(other, 'select * from public.arena_player_preferences')).rows.length, 0);
  await assert.rejects(asUser(other, `insert into public.arena_player_preferences(user_id, character_id)
    values ($1, 'cat')`, [student]), /row-level security/);
  await assert.rejects(asUser(student, "update public.arena_player_preferences set character_id = 'dragon'"), /check constraint/);
  await assert.rejects(asUser(blocked, `insert into public.arena_player_preferences(user_id, character_id)
    values ($1, 'cat')`, [blocked]), /row-level security/);
});

test('mission validation enforces coordinates, commands and reachable destination', async () => {
  const insert = `insert into public.arena_missions
    (title, level_number, start_x, start_y, goal_x, goal_y, allowed_blocks)
    values ('Uji validasi', 20, 0, 4, $1, $2, $3)`;
  await assert.rejects(asUser(admin, insert, [1, 1, ['forward']]), /tidak dapat dicapai/);
  await assert.rejects(asUser(admin, insert, [0, 1, ['hello']]), /blok maju/);
  await assert.rejects(asUser(admin, insert, [0, 1, ['forward', 'forward']]), /duplikat/);
  await assert.rejects(asUser(admin, insert, [0, 1, ['forward', 'teleport']]), /check constraint/);
  await assert.rejects(asUser(admin, insert, [5, 1, ['forward', 'left']]), /check constraint/);
  await assert.rejects(asUser(admin, insert, [0, 4, ['forward']]), /tidak dapat dicapai|check constraint/);
});

test('admin report joins names with bounded pagination and supports mission deletion', async () => {
  const rows = (await asUser(admin, 'select * from public.arena_admin_progress(0, 1)')).rows;
  assert.equal(rows.length, 1);
  assert.equal(rows[0].player_name, 'Siswa Pertama');
  assert.ok(rows[0].mission_title.length > 0);
  assert.equal((await asUser(admin, 'select * from public.arena_admin_progress(1, 1)')).rows.length, 1);
  assert.equal((await asUser(admin, 'select * from public.arena_admin_progress(2, 1)')).rows.length, 0);
  await asUser(admin, 'delete from public.arena_missions where id = $1', [mission2]);
  assert.equal((await asUser(student, 'select * from public.arena_progress')).rows.length, 1);
});

test('all five topics provide three seeded questions without leaking answer keys', async () => {
  for (const category of ['database', 'uiux', 'analyst', 'security', 'analytics']) {
    const rows = (await asUser(student, 'select * from public.arena_list_quiz_questions($1)', [category])).rows;
    assert.equal(rows.length, 3);
    assert.ok(rows.every((row) => row.options.length >= 2 && row.category === category));
    assert.ok(rows.every((row) => !Object.hasOwn(row, 'correct_index') && !Object.hasOwn(row, 'explanation')));
  }
  assert.equal((await asUser(student, 'select correct_index from public.arena_quiz_questions')).rows.length, 0);
  assert.equal((await asUser(admin, 'select id from public.arena_quiz_questions')).rows.length, 16);
  await assert.rejects(asUser(blocked, "select * from public.arena_list_quiz_questions('database')"), /aktif/);
});

test('quiz grading reveals explanation only after submission and awards only correct answers', async () => {
  const wrong = (await asUser(student, 'select public.arena_submit_quiz($1, 0) as result', [quiz1])).rows[0].result;
  assert.equal(wrong.correct, false);
  assert.equal(wrong.correct_index, 1);
  assert.match(wrong.explanation, /WHERE/);
  assert.equal(wrong.xp_awarded, 0);
  assert.equal(wrong.total_xp, 0);
  const right = (await asUser(student, 'select public.arena_submit_quiz($1, 1) as result', [quiz1])).rows[0].result;
  assert.equal(right.correct, true);
  assert.equal(right.first_completion, true);
  assert.equal(right.xp_awarded, 20);
  assert.equal(right.total_xp, 20);
});

test('quiz replay is idempotent and historical XP survives reward edits and hiding', async () => {
  await asUser(admin, 'update public.arena_quiz_questions set xp_reward = 999 where id = $1', [quiz1]);
  const replay = (await asUser(student, 'select public.arena_submit_quiz($1, 1) as result', [quiz1])).rows[0].result;
  assert.equal(replay.first_completion, false);
  assert.equal(replay.xp_awarded, 0);
  assert.equal(replay.total_xp, 20);
  await asUser(admin, 'update public.arena_quiz_questions set is_published = false where id = $1', [quiz1]);
  await assert.rejects(asUser(student, 'select public.arena_submit_quiz($1, 1)', [quiz1]), /dipublikasikan/);
  const progress = (await asUser(student, "select * from public.arena_quiz_progress('database')")).rows;
  assert.equal(progress[0].xp_awarded, 20);
  await asUser(admin, 'update public.arena_quiz_questions set xp_reward = 20, is_published = true where id = $1', [quiz1]);
});

test('invalid quiz choices, inactive users, admins and draft submissions are rejected', async () => {
  for (const choice of [-1, 3, null]) {
    await assert.rejects(asUser(student, 'select public.arena_submit_quiz($1, $2)', [quiz1, choice]), /jawaban/);
  }
  for (const user of [blocked, admin, '']) {
    await assert.rejects(asUser(user, 'select public.arena_submit_quiz($1, 1)', [quiz1]), /mahasiswa aktif/);
  }
  await assert.rejects(asUser(student, 'select public.arena_submit_quiz($1, 0)', [quizDraft]), /dipublikasikan/);
});

test('quiz completion cannot be forged and student progress remains private', async () => {
  await assert.rejects(asUser(other, `insert into public.arena_quiz_completions
    (user_id, question_id, category, xp_awarded) values ($1, $2, 'database', 1000)`, [other, quiz1]), /permission denied/);
  assert.equal((await asUser(other, "select * from public.arena_quiz_progress('database')")).rows.length, 0);
  assert.equal((await asUser(other, 'select * from public.arena_quiz_completions')).rows.length, 0);
  await assert.rejects(asUser(other, "select * from public.arena_quiz_progress('database', true)"), /admin/);
  await assert.rejects(asUser(blocked, "select * from public.arena_quiz_progress('database')"), /aktif/);
  await assert.rejects(asUser(student, "select * from public.arena_quiz_progress('database', null)"), /valid/);
  const report = (await asUser(admin, "select * from public.arena_quiz_progress('database', true)")).rows;
  assert.equal(report.length, 1);
  assert.equal(report[0].player_name, 'Siswa Pertama');
  assert.equal(report[0].question_title, 'Detektif mahasiswa aktif');
});

test('quiz authoring validates option types, uniqueness, answer range and category immutability', async () => {
  const query = `insert into public.arena_quiz_questions
    (category, title, prompt, options, correct_index, level_number)
    values ('database', 'Validasi pilihan', 'Manakah jawaban yang benar?', $1::jsonb, $2, 20)`;
  await assert.rejects(asUser(admin, query, [JSON.stringify(['Sama', ' Sama ']), 0]), /duplikat/);
  await assert.rejects(asUser(admin, query, [JSON.stringify(['Valid', ' ']), 0]), /1–500/);
  await assert.rejects(asUser(admin, query, [JSON.stringify(['\t', '\n']), 0]), /1–500/);
  await assert.rejects(asUser(admin, query, [JSON.stringify(['Valid', 4]), 0]), /teks/);
  await assert.rejects(asUser(admin, query, [JSON.stringify(['Hanya satu']), 0]), /check constraint/);
  await assert.rejects(asUser(admin, query, [JSON.stringify(['Ya', 'Tidak']), 2]), /check constraint/);
  await assert.rejects(asUser(admin, "update public.arena_quiz_questions set category = 'security' where id = $1", [quiz1]), /tidak dapat diubah/);
  assert.equal((await asUser(student, "update public.arena_quiz_questions set correct_index = 0 returning id")).rows.length, 0);
});

test('quiz pagination and deletion preserve report contracts', async () => {
  assert.equal((await asUser(student, "select * from public.arena_list_quiz_questions('database', 0, 1)")).rows.length, 1);
  assert.equal((await asUser(student, "select * from public.arena_list_quiz_questions('database', 3, 1)")).rows.length, 0);
  await asUser(admin, 'delete from public.arena_quiz_questions where id = $1', [quiz1]);
  assert.equal((await asUser(student, "select * from public.arena_quiz_progress('database')")).rows.length, 0);
});
