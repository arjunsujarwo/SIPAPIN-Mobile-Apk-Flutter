import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { after, before, test } from 'node:test';
import { PGlite } from '@electric-sql/pglite';

// Test the actual PostgreSQL interpreter, RPC permissions and row policies.
// This database is isolated from the linked Supabase project.
const db = new PGlite();
const student = '30000000-0000-4000-8000-000000000001';
const other = '30000000-0000-4000-8000-000000000002';
const admin = '30000000-0000-4000-8000-000000000003';
const blocked = '30000000-0000-4000-8000-000000000004';
const legacy = '30000000-0000-4000-8000-000000000005';
const legacyMission = 'a2500000-0000-4000-8000-000000000001';
const missionIds = [1, 2, 3, 4, 5].map(
  (number) => `a2510000-0000-4000-8000-${String(number).padStart(12, '0')}`,
);
const allBlocks = ['forward', 'left', 'right', 'hello', 'repeat', 'if', 'if_else', 'while'];
const primitive = (type) => ({ type });
const forward = () => primitive('forward');
let cases;
let customNumber = 100;

async function asUser(id, sql, params = []) {
  return db.transaction(async (tx) => {
    await tx.exec('set local role authenticated');
    await tx.query("select set_config('request.jwt.claim.sub', $1, true)", [id]);
    return tx.query(sql, params);
  });
}

async function asAnonymous(sql, params = []) {
  return db.transaction(async (tx) => {
    await tx.exec('set local role anon');
    return tx.query(sql, params);
  });
}

async function submit(user, missionId, program) {
  return (await asUser(user,
    'select public.arena_submit_program($1, $2::jsonb) as result',
    [missionId, JSON.stringify(program)],
  )).rows[0].result;
}

async function run(board, program) {
  return (await db.query(
    'select public.arena_run_program($1::jsonb, $2::jsonb) as result',
    [JSON.stringify(board), JSON.stringify(program)],
  )).rows[0].result;
}

const baseConfig = () => ({
  schema_version: 1,
  height: 5,
  obstacles: [],
  collectibles: [],
  max_blocks: 100,
  max_instructions: 1000,
  max_loop_iterations: 100,
  max_nesting_depth: 6,
  step_delay_ms: 360,
  required_blocks: [],
});

async function createMission(config = {}, { allowed = allBlocks, published = true } = {}) {
  const number = customNumber++;
  const id = `b2510000-0000-4000-8000-${String(number).padStart(12, '0')}`;
  await asUser(admin, `insert into public.arena_missions
    (id, title, description, level_number, board_size, start_x, start_y,
      start_direction, goal_x, goal_y, allowed_blocks, xp_reward,
      is_published, programming_config)
    values ($1, 'Misi uji Programming Lab', 'Uji aturan program.', $2,
      5, 0, 4, 0, 0, 1, $3::text[], 25, $4, $5::jsonb)`,
  [id, number, allowed, published, JSON.stringify({ ...baseConfig(), ...config })]);
  return id;
}

async function progressFor(user) {
  return (await asUser(user,
    'select mission_id, best_block_count, xp_awarded, solution_program, best_instruction_count from public.arena_progress order by mission_id',
  )).rows;
}

async function rejectsWithoutReward(user, missionId, program) {
  const before = await progressFor(user);
  let failure;
  let result;
  try {
    result = await submit(user, missionId, program);
  } catch (error) {
    failure = error;
  }
  if (failure == null) {
    assert.equal(result.correct, false);
    assert.equal(result.xp_awarded, 0);
    assert.equal(typeof result.error, 'string');
    assert.ok(result.error.length > 0);
  }
  assert.deepEqual(await progressFor(user), before);
}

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
      ('${student}', 'user', 'active', 'Siswa Programming'),
      ('${other}', 'user', 'active', 'Siswa Lain'),
      ('${admin}', 'admin', 'active', 'Admin Programming'),
      ('${blocked}', 'user', 'inactive', 'Siswa Nonaktif'),
      ('${legacy}', 'user', 'active', 'Siswa Sebelumnya');
  `);
  await db.exec(await readFile(new URL(
    '../migrations/20261025000000_standalone_game_arena.sql', import.meta.url,
  ), 'utf8'));
  await db.query(`insert into public.arena_progress
    (user_id, mission_id, completed_at, best_block_count, xp_awarded)
    values ($1, $2, '2026-10-20T10:00:00Z', 2, 20)`, [legacy, legacyMission]);
  const migration = await readFile(new URL(
    '../migrations/20261025020000_programming_lab_interpreter.sql', import.meta.url,
  ), 'utf8');
  await db.exec(migration);
  await db.exec(migration);
  cases = JSON.parse(await readFile(new URL(
    '../../test/fixtures/programming_cases.json', import.meta.url,
  ), 'utf8')).cases;
});

after(async () => { await db.close(); });

test('upgrade appends five curriculum missions and preserves legacy records', async () => {
  const missions = (await asUser(student,
    'select id, level_number, programming_config from public.arena_missions order by level_number',
  )).rows;
  assert.equal(missions.length, 11);
  assert.deepEqual(missions.filter((mission) => missionIds.includes(mission.id))
    .map((mission) => mission.level_number), [7, 8, 9, 10, 11]);
  assert.deepEqual(missions.filter((mission) => missionIds.includes(mission.id))
    .map((mission) => mission.programming_config.curriculum_order), [1, 2, 3, 4, 5]);
  assert.equal(missions.filter((mission) => missionIds.includes(mission.id)).length, 5);
  const record = (await asUser(legacy,
    'select completed_at, xp_awarded, best_block_count from public.arena_progress',
  )).rows[0];
  assert.equal(record.xp_awarded, 20);
  assert.equal(record.best_block_count, 2);
  assert.equal(new Date(record.completed_at).toISOString(), '2026-10-20T10:00:00.000Z');
});

test('PostgreSQL interpreter matches all shared Dart gameplay fixtures', async (t) => {
  for (const fixture of cases) {
    await t.test(fixture.name, async () => {
      const result = await run(fixture.board, fixture.program);
      for (const [key, value] of Object.entries(fixture.expected)) {
        assert.deepEqual(result[key], value, `${fixture.name}: ${key}`);
      }
      if (!result.correct) {
        assert.equal(typeof result.error, 'string');
        assert.ok(result.error.length > 0);
      }
    });
  }
});

test('all five seeded missions validate real ASTs and persist their solutions', async () => {
  const seeds = (await asUser(student,
    'select id, xp_reward from public.arena_missions where id = any($1::uuid[]) order by level_number',
    [missionIds],
  )).rows;
  let total = 0;
  for (let index = 0; index < missionIds.length; index++) {
    const fixture = cases[index];
    const result = await submit(student, missionIds[index], fixture.program);
    total += seeds.find((mission) => mission.id === missionIds[index]).xp_reward;
    assert.equal(result.correct, true, fixture.name);
    assert.equal(result.first_completion, true);
    assert.equal(result.total_xp, total);
    assert.equal(result.instruction_count, fixture.expected.instruction_count);
    assert.equal(result.collected_count, fixture.expected.collected_count);
    const stored = (await progressFor(student)).find((row) => row.mission_id === missionIds[index]);
    assert.deepEqual(stored.solution_program, fixture.program);
    assert.equal(stored.best_block_count, result.best_block_count);
    assert.equal(stored.best_instruction_count, result.instruction_count);
  }
});

test('replay improves the stored AST without duplicate XP or completion timestamps', async () => {
  const longer = [primitive('hello'), ...cases[0].program];
  const first = await submit(other, missionIds[0], longer);
  const timestamp = (await asUser(other,
    'select completed_at from public.arena_progress where mission_id=$1', [missionIds[0]],
  )).rows[0].completed_at;
  const shorter = await submit(other, missionIds[0], cases[0].program);
  assert.equal(first.correct, true);
  assert.equal(first.best_block_count, 4);
  assert.equal(shorter.correct, true);
  assert.equal(shorter.first_completion, false);
  assert.equal(shorter.xp_awarded, 0);
  assert.equal(shorter.total_xp, first.total_xp);
  assert.equal(shorter.best_block_count, 3);
  const stored = (await progressFor(other))[0];
  assert.deepEqual(stored.solution_program, cases[0].program);
  assert.equal(stored.best_instruction_count, 3);
  assert.deepEqual((await asUser(other,
    'select completed_at from public.arena_progress where mission_id=$1', [missionIds[0]],
  )).rows[0].completed_at, timestamp);
  await asUser(admin, 'update public.arena_missions set xp_reward=999 where id=$1', [missionIds[0]]);
  const replay = await submit(other, missionIds[0], cases[0].program);
  assert.equal(replay.total_xp, first.total_xp);
  assert.equal(replay.xp_awarded, 0);
});

test('reaching the goal without all collectibles or executed required controls gives no XP', async () => {
  const missingItemsRoute = ['right', 'forward', 'forward', 'forward', 'left', 'forward', 'forward', 'forward']
    .map(primitive);
  const missingItems = await submit(other, missionIds[2], missingItemsRoute);
  assert.equal(missingItems.correct, false);
  assert.equal(missingItems.xp_awarded, 0);
  assert.equal(missingItems.collected_count, 1);
  assert.ok(!(await progressFor(other)).some((row) => row.mission_id === missionIds[2]));
  const required = await createMission({ required_blocks: ['repeat'] });
  await rejectsWithoutReward(other, required, [
    { type: 'if', condition: 'goal_reached', body: [
      { type: 'repeat', count: 1, body: [primitive('hello')] },
    ] },
    forward(), forward(), forward(),
  ]);
});

test('invalid, disallowed and malformed ASTs cannot bypass validation through dead branches', async () => {
  const missionId = await createMission({}, { allowed: ['forward', 'if', 'repeat', 'hello'] });
  for (const program of [
    null,
    [],
    [null],
    [{ type: 'teleport' }],
    [{ type: 'repeat', count: 1.5, body: [forward()] }],
    [{ type: 'repeat', count: 0, body: [forward()] }],
    [{ type: 'if', condition: 'unknown_sensor', body: [forward()] }],
    [{ type: 'forward', body: [forward()] }],
    [{ type: 'if', condition: 'goal_reached', body: [primitive('right')] }, forward(), forward(), forward()],
    [{ type: 'if', condition: 'goal_reached', body: [{ type: 'teleport' }] }, forward(), forward(), forward()],
    [{ type: 'if', condition: 'path_ahead', body: 'forward' }],
    // IDs are optional UI metadata, but a non-string ID would corrupt reloads.
    [{ type: 'forward', id: 42 }, forward(), forward()],
  ]) {
    await rejectsWithoutReward(other, missionId, program);
  }
});

test('node, nesting, instruction and loop budgets are enforced before progress writes', async () => {
  const nodeLimit = await createMission({ max_blocks: 2 });
  await rejectsWithoutReward(other, nodeLimit, [forward(), forward(), forward()]);
  const depthLimit = await createMission({ max_nesting_depth: 2 });
  await rejectsWithoutReward(other, depthLimit, [{
    type: 'if', condition: 'path_ahead', body: [{
      type: 'repeat', count: 1, body: [forward()],
    }],
  }]);
  const instructionLimit = await createMission({ max_instructions: 5 });
  await rejectsWithoutReward(other, instructionLimit, [{
    type: 'repeat', count: 10, body: [primitive('hello')],
  }]);
  const loopLimit = await createMission({ max_loop_iterations: 2 });
  await rejectsWithoutReward(other, loopLimit, [{
    type: 'while', condition: 'path_ahead', body: [],
  }]);
});

test('mission authoring rejects overlap, sealed goals and malformed integer configuration', async () => {
  const missionId = await createMission();
  const update = (patch) => asUser(admin,
    'update public.arena_missions set programming_config=$2::jsonb where id=$1',
    [missionId, JSON.stringify({ ...baseConfig(), ...patch })],
  );
  for (const patch of [
    { obstacles: [{ x: 0, y: 4 }] },
    { obstacles: [{ x: 0, y: 1 }] },
    { obstacles: [{ x: 1, y: 2 }], collectibles: [{ x: 1, y: 2 }] },
    { obstacles: [{ x: 5, y: 1 }] },
    { obstacles: [{ x: 1, y: 1 }, { x: 1, y: 1 }] },
    { collectibles: [{ x: 1, y: 1 }, { x: 1, y: 1 }] },
    { collectibles: [
      { x: 0, y: 3, label: 'first' },
      { x: 0, y: 3, label: 'second' },
    ] },
    { obstacles: [{ x: 0, y: 0 }, { x: 1, y: 1 }, { x: 0, y: 2 }] },
    { height: 2.5 },
    { max_blocks: 2.5 },
    { max_instructions: '1000' },
    { max_loop_iterations: null },
    { max_nesting_depth: 9 },
    { step_delay_ms: 0 },
    { schema_version: 2 },
    { obstacles: [{ x: 0.5, y: 2 }] },
    { required_blocks: ['unknown'] },
  ]) {
    await assert.rejects(update(patch), undefined, JSON.stringify(patch));
  }
  // A collectible on the goal is a valid mission condition.
  await update({ collectibles: [{ x: 0, y: 1 }] });
  assert.equal((await submit(other, missionId, [forward(), forward(), forward()])).correct, true);
});

test('authoring checks permitted turns and the route instruction budget', async () => {
  // An open detour exists geometrically, but a forward-only robot cannot use it.
  await assert.rejects(createMission({ obstacles: [{ x: 0, y: 3 }] }, {
    allowed: ['forward'],
  }));
  // The goal is three moves away, so a one-instruction mission is unsatisfiable.
  await assert.rejects(createMission({ max_instructions: 1 }));
});

test('a worse first AST after migration preserves the known legacy block record', async () => {
  const before = (await asUser(legacy,
    'select completed_at, best_block_count, xp_awarded, solution_program from public.arena_progress where mission_id=$1',
    [legacyMission],
  )).rows[0];
  assert.equal(before.best_block_count, 2);
  assert.deepEqual(before.solution_program, []);
  const result = await submit(legacy, legacyMission, [
    primitive('hello'), primitive('hello'), primitive('hello'), forward(), forward(),
  ]);
  assert.equal(result.correct, true);
  assert.equal(result.first_completion, false);
  assert.equal(result.xp_awarded, 0);
  assert.equal(result.total_xp, 20);
  assert.equal(result.best_block_count, 2);
  const after = (await asUser(legacy,
    'select completed_at, best_block_count, xp_awarded from public.arena_progress where mission_id=$1',
    [legacyMission],
  )).rows[0];
  assert.equal(after.best_block_count, 2);
  assert.equal(after.xp_awarded, before.xp_awarded);
  assert.deepEqual(after.completed_at, before.completed_at);
});

test('only active students can submit published missions and helpers remain private', async () => {
  const draft = await createMission({}, { published: false });
  for (const user of [blocked, admin, '']) {
    await assert.rejects(submit(user, missionIds[0], cases[0].program), /mahasiswa aktif/);
  }
  await assert.rejects(submit(student, draft, cases[0].program), /dipublikasikan|tersedia/);
  await assert.rejects(asAnonymous(
    'select public.arena_submit_program($1, $2::jsonb)',
    [missionIds[0], JSON.stringify(cases[0].program)],
  ), /permission denied/);
  await assert.rejects(asUser(student,
    'select public.arena_run_program($1::jsonb, $2::jsonb)',
    [JSON.stringify(cases[0].board), JSON.stringify(cases[0].program)],
  ), /permission denied/);
  await assert.rejects(asAnonymous(
    'select public.arena_run_program($1::jsonb, $2::jsonb)',
    [JSON.stringify(cases[0].board), JSON.stringify(cases[0].program)],
  ), /permission denied/);
});

test('students cannot forge stored ASTs, change missions or read another student progress', async () => {
  await assert.rejects(asUser(other,
    'update public.arena_progress set solution_program=$1::jsonb, xp_awarded=1000 where user_id=$2',
    [JSON.stringify(cases[0].program), student],
  ), /permission denied/);
  await assert.rejects(asUser(other, `insert into public.arena_progress
    (user_id, mission_id, best_block_count, xp_awarded, solution_program)
    values ($1, $2, 1, 1000, $3::jsonb)`,
  [other, missionIds[4], JSON.stringify(cases[4].program)]), /permission denied/);
  assert.equal((await asUser(other,
    'select * from public.arena_progress where user_id=$1', [student],
  )).rows.length, 0);
  assert.equal((await asUser(other,
    'update public.arena_missions set programming_config=$1::jsonb returning id',
    [JSON.stringify(baseConfig())],
  )).rows.length, 0);
  assert.equal((await asUser(blocked, 'select id from public.arena_missions')).rows.length, 0);
});

test('legacy submission RPC cannot skip the advanced mission control requirements', async () => {
  const before = await progressFor(other);
  let result;
  try {
    result = (await asUser(other,
      'select public.arena_submit_mission($1, $2::text[]) as result',
      [missionIds[3], Array.from({ length: 4 }, () => ['forward', 'right', 'forward', 'left']).flat()],
    )).rows[0].result;
  } catch {
    // Explicitly refusing the legacy request is also a valid compatibility rule.
  }
  if (result != null) {
    assert.equal(result.correct, false);
    assert.equal(result.xp_awarded, 0);
  }
  assert.deepEqual(await progressFor(other), before);
});
