import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { test, before, after } from 'node:test';
import { PGlite } from '@electric-sql/pglite';

// Exercise the actual migration, PostgreSQL permissions and RPC without Docker.
const db = new PGlite();
const student = 'd1000000-0000-4000-8000-000000000001';
const other = 'd1000000-0000-4000-8000-000000000002';
const admin = 'd1000000-0000-4000-8000-000000000003';
const inactive = 'd1000000-0000-4000-8000-000000000004';
const inactiveAdmin = 'd1000000-0000-4000-8000-000000000005';
const missions = [1, 2, 3].map((number) => `d2700000-0000-4000-8000-00000000000${number}`);
const draft = 'd1000000-0000-4000-8000-000000000010';
const custom = 'd1000000-0000-4000-8000-000000000011';
const configuration = {
  tables: [{ name: 'contoh', columns: ['nama', 'nilai'], rows: [{ nama: 'Ayu', nilai: 85 }] }],
  expected_result: { columns: ['nama'], rows: [{ nama: 'Ayu' }], order_matters: false },
  allowed_concepts: ['SELECT'], hints: ['Pilih nama.'],
};

async function asUser(id, sql, params = []) {
  return db.transaction(async (tx) => {
    await tx.exec('set local role authenticated');
    await tx.query("select set_config('request.jwt.claim.sub', $1, true)", [id]);
    await tx.query("select set_config('request.jwt.claims', $1, true)",
      [JSON.stringify({ sub: id, app_metadata: { role: [admin, inactiveAdmin].includes(id) ? 'admin' : 'user' } })]);
    return tx.query(sql, params);
  });
}
async function submit(id, query, mission = missions[0], claims = {}) {
  return (await asUser(id,
    'select * from public.submit_database_progress($1, $2, $3, $4, $5, $6::jsonb)',
    [mission, claims.completed ?? true, claims.score ?? 100, claims.stars ?? 3,
      claims.xp ?? 1000, JSON.stringify({ query, ...(claims.result ?? {}) })])).rows[0];
}
async function evaluate(query, config = configuration) {
  return (await db.query('select public.database_query_result($1::jsonb, $2) as result',
    [JSON.stringify(config), query])).rows[0].result;
}
async function author(config, published = true, order = 100) {
  return asUser(admin, `insert into public.arena_game_missions
    (title, objective, curriculum_order, configuration, is_published)
    values ('Uji konfigurasi', 'Pilih hasil yang sesuai.', $1, $2::jsonb, $3) returning id`,
  [order, JSON.stringify(config), published]);
}

before(async () => {
  await db.exec(`
    create role anon; create role authenticated; create role service_role;
    create schema auth;
    create function auth.uid() returns uuid language sql stable as
      $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
    create function auth.jwt() returns jsonb language sql stable as
      $$ select nullif(current_setting('request.jwt.claims', true), '')::jsonb $$;
    grant usage on schema auth, public to authenticated, anon;
    grant execute on function auth.uid() to authenticated;
    grant execute on function auth.jwt() to authenticated;
    create table public.profiles(id uuid primary key, role text, account_status text, full_name text);
    alter table public.profiles enable row level security;
    insert into public.profiles values
      ('${student}', 'user', 'active', 'Siswa Pertama'),
      ('${other}', 'user', 'active', 'Siswa Kedua'),
      ('${admin}', 'admin', 'active', 'Admin'),
      ('${inactive}', 'user', 'inactive', 'Nonaktif'),
      ('${inactiveAdmin}', 'admin', 'inactive', 'Admin Nonaktif');
  `);
  await db.exec(await readFile(new URL('../migrations/20261025000000_standalone_game_arena.sql', import.meta.url), 'utf8'));
  const migration = await readFile(new URL('../migrations/20261027000000_database_detective.sql', import.meta.url), 'utf8');
  await db.exec(migration);
  await db.exec(migration);
  await asUser(admin, `insert into public.arena_game_missions
    (id, title, objective, curriculum_order, configuration, is_published)
    values ($1, 'Misi Draft', 'Pilih nama dari contoh.', 10, $2::jsonb, false)`,
  [draft, JSON.stringify(configuration)]);
});
after(async () => { await db.close(); });

test('three ordered starter missions remain unique after migration reapplication; drafts require active admin', async () => {
  const published = (await asUser(student,
    'select id, curriculum_order, category, game_type from public.arena_game_missions order by curriculum_order')).rows;
  assert.deepEqual(published.map((row) => row.id), missions);
  assert.deepEqual(published.map((row) => row.curriculum_order), [1, 2, 3]);
  assert.ok(published.every((row) => row.category === 'database' && row.game_type === 'sql_query'));
  assert.equal((await asUser(admin, 'select id from public.arena_game_missions')).rows.length, 4);
  for (const user of [inactive, inactiveAdmin, '']) {
    assert.equal((await asUser(user, 'select id from public.arena_game_missions')).rows.length, 0);
  }
  await assert.rejects(db.transaction(async (tx) => {
    await tx.exec('set local role anon');
    return tx.query('select * from public.arena_game_missions');
  }), /permission denied/);
});

test('forged completion, output, score and XP cannot turn a wrong query into success', async () => {
  const result = await submit(student, 'SELECT nilai FROM mahasiswa', missions[0], {
    result: { columns: ['nama'], rows: [{ nama: 'Ayu' }, { nama: 'Bima' }, { nama: 'Citra' }], correct: true },
  });
  assert.equal(result.completed, false);
  assert.equal(result.score, 0);
  assert.equal(result.stars, 0);
  assert.equal(result.xp_awarded, 0);
  assert.equal(result.last_result.correct, false);
  assert.deepEqual(result.last_result.columns, ['nilai']);
  assert.deepEqual(result.last_result.rows, [{ nilai: 85 }, { nilai: 70 }, { nilai: 95 }]);
  const partial = await submit(student, 'SELECT nama FROM mahasiswa WHERE nilai > 100');
  assert.equal(partial.score, 30);
  assert.equal(partial.completed, false);
  assert.equal(partial.attempts, 2);
});

test('all starter missions grade SELECT, WHERE and ORDER BY on server dataset', async () => {
  for (const [index, query, reward] of [
    [0, '  select nama\n FROM MAHASISWA; ', 20],
    [1, 'SELECT nama FROM mahasiswa WHERE nilai >= 80', 30],
    [2, 'SELECT nama, nilai FROM mahasiswa ORDER BY nilai DESC', 40],
  ]) {
    const result = await submit(student, query, missions[index], { completed: false, score: -100, stars: 0, xp: -100 });
    assert.equal(result.completed, true);
    assert.equal(result.score, 100);
    assert.equal(result.stars, 3);
    assert.equal(result.xp_awarded, reward);
    assert.equal(result.last_result.correct, true);
    assert.equal(result.last_result.score, 100);
  }
});

test('historical best and one-time XP survive replay, later failure, reward changes and hiding', async () => {
  const before = (await asUser(student, 'select * from public.arena_game_progress where mission_id=$1', [missions[0]])).rows[0];
  await asUser(admin, 'update public.arena_game_missions set xp_reward=999 where id=$1', [missions[0]]);
  const replay = await submit(student, 'SELECT nama FROM mahasiswa');
  assert.equal(replay.xp_awarded, 20);
  assert.equal(replay.attempts, before.attempts + 1);
  const failed = await submit(student, 'SELECT nama FROM mahasiswa WHERE nilai > 100');
  assert.equal(failed.completed, true);
  assert.equal(failed.score, 100);
  assert.equal(failed.stars, 3);
  assert.equal(failed.xp_awarded, 20);
  assert.deepEqual(failed.best_result, before.best_result);
  assert.deepEqual(failed.completed_at, before.completed_at);
  assert.equal(failed.last_result.correct, false);
  assert.equal(failed.last_result.score, 30);
  assert.deepEqual(failed.last_result.rows, []);
  await asUser(admin, 'update public.arena_game_missions set is_published=false where id=$1', [missions[0]]);
  assert.equal((await asUser(student, 'select xp_awarded from public.arena_game_progress where mission_id=$1', [missions[0]])).rows[0].xp_awarded, 20);
  await assert.rejects(submit(student, 'SELECT nama FROM mahasiswa'), /dipublikasikan/);
  await asUser(admin, 'update public.arena_game_missions set xp_reward=20,is_published=true where id=$1', [missions[0]]);
});

test('students own private progress and cannot forge it or author missions', async () => {
  assert.equal((await asUser(other, 'select * from public.arena_game_progress')).rows.length, 0);
  assert.equal((await asUser(admin, 'select * from public.arena_game_progress')).rows.length, 3);
  for (const user of [inactive, inactiveAdmin, '']) {
    assert.equal((await asUser(user, 'select * from public.arena_game_progress')).rows.length, 0);
  }
  await assert.rejects(asUser(other, `insert into public.arena_game_progress
    (user_id, mission_id, completed, score, stars, xp_awarded) values ($1,$2,true,100,3,1000)`, [other, missions[0]]), /permission denied/);
  await assert.rejects(asUser(student, 'update public.arena_game_progress set xp_awarded=1000'), /permission denied/);
  await assert.rejects(asUser(student, 'delete from public.arena_game_progress'), /permission denied/);
  await assert.rejects(asUser(student, `insert into public.arena_game_missions
    (title,objective,curriculum_order,configuration) values ('Misi palsu','Pilih nama.',90,$1::jsonb)`, [JSON.stringify(configuration)]), /row-level security/);
  for (const user of [student, inactiveAdmin]) {
    assert.equal((await asUser(user, "update public.arena_game_missions set title='Tidak boleh' returning id")).rows.length, 0);
    assert.equal((await asUser(user, 'delete from public.arena_game_missions returning id')).rows.length, 0);
  }
});

test('inactive users, admins, missing identities and drafts cannot submit', async () => {
  for (const user of [inactive, inactiveAdmin, admin, '', 'd1000000-0000-4000-8000-000000000099']) {
    await assert.rejects(submit(user, 'SELECT nama FROM mahasiswa'), /mahasiswa aktif/);
  }
  await assert.rejects(submit(student, 'SELECT nama FROM contoh', draft), /dipublikasikan/);
  await assert.rejects(submit(student, 'SELECT nama FROM mahasiswa', 'd1000000-0000-4000-8000-000000000099'), /dipublikasikan/);
  await assert.rejects(db.transaction(async (tx) => {
    await tx.exec('set local role anon');
    return tx.query('select * from public.submit_database_progress($1,true,100,3,1000,$2::jsonb)', [missions[0], '{"query":"SELECT nama FROM mahasiswa"}']);
  }), /permission denied/);
});

test('unsupported or malicious SQL never reads app data, executes SQL, or changes progress', async () => {
  const count = (await asUser(student, 'select attempts from public.arena_game_progress where mission_id=$1', [missions[0]])).rows[0].attempts;
  for (const query of [
    '', ' '.repeat(4001), 'SELECT nama FROM profiles', 'SELECT * FROM public.profiles',
    'SELECT nama FROM mahasiswa; DROP TABLE public.profiles',
    'SELECT nama FROM mahasiswa -- comment', 'SELECT nama FROM mahasiswa /* comment */',
    'DELETE FROM mahasiswa', 'SELECT pg_sleep(10) FROM mahasiswa',
    'SELECT nama FROM mahasiswa JOIN profiles ON true',
    'SELECT nama FROM mahasiswa UNION SELECT full_name FROM profiles',
    'SELECT nama FROM mahasiswa WHERE nilai >= 80 AND nilai < 100',
    'SELECT nama FROM mahasiswa ORDER BY nilai, nama',
    'SELECT nama FROM mahasiswa WHERE nama = (SELECT full_name FROM profiles)',
  ]) {
    await assert.rejects(submit(student, query));
  }
  assert.equal((await db.query('select count(*)::integer as count from public.profiles')).rows[0].count, 5);
  assert.equal((await asUser(student, 'select attempts from public.arena_game_progress where mission_id=$1', [missions[0]])).rows[0].attempts, count);
  await assert.rejects(asUser(student, 'select public.database_query_result($1::jsonb,$2)', [JSON.stringify(configuration), 'SELECT * FROM contoh']), /permission denied/);
  for (const payload of [null, [], {}, { query: null }, { query: 4 }]) {
    await assert.rejects(asUser(student, 'select * from public.submit_database_progress($1,true,100,3,1000,$2::jsonb)',
      [missions[0], JSON.stringify(payload)]), /query asli/);
  }
});

test('query grammar supports combined filtering and sorting, typed equality, null and numeric comparisons', async () => {
  const config = {
    ...configuration,
    tables: [{ name: 'Campuran', columns: ['nama', 'nilai'], rows: [
      { nama: 'beta', nilai: 2 }, { nama: 'Alpha', nilai: null }, { nama: 'alpha', nilai: 10 },
      { nama: 'gamma', nilai: '2' }, { nama: 'delta', nilai: 2 },
    ] }],
  };
  assert.deepEqual((await evaluate('SELECT nama FROM campuran WHERE nilai >= 2 ORDER BY nama DESC', config)).rows,
    [{ nama: 'gamma' }, { nama: 'delta' }, { nama: 'beta' }, { nama: 'alpha' }]);
  assert.deepEqual((await evaluate('SELECT nama FROM campuran WHERE nilai = 2', config)).rows,
    [{ nama: 'beta' }, { nama: 'delta' }]);
  assert.deepEqual((await evaluate("SELECT nama FROM campuran WHERE nilai = '2'", config)).rows, [{ nama: 'gamma' }]);
  assert.deepEqual((await evaluate('SELECT nama FROM campuran WHERE nilai = NULL', config)).rows, [{ nama: 'Alpha' }]);
  assert.equal((await evaluate('SELECT nama FROM campuran WHERE nilai != NULL', config)).rows.length, 4);
  assert.deepEqual((await evaluate('SELECT * FROM campuran ORDER BY nilai ASC', config)).rows.map((row) => row.nama),
    ['Alpha', 'beta', 'alpha', 'gamma', 'delta']);
  assert.deepEqual((await evaluate('SELECT nama FROM campuran WHERE nilai <> 2', config)).rows,
    [{ nama: 'Alpha' }, { nama: 'alpha' }, { nama: 'gamma' }]);
  assert.deepEqual((await evaluate('SELECT nama FROM campuran WHERE nilai = +2e0', config)).rows,
    [{ nama: 'beta' }, { nama: 'delta' }]);
  assert.deepEqual((await evaluate('SELECT nama FROM campuran WHERE nama = "beta"', config)).rows, [{ nama: 'beta' }]);
  for (const query of ['SELECT missing FROM campuran', 'SELECT nama FROM campuran WHERE missing = 1', 'SELECT nama FROM campuran ORDER BY missing']) {
    await assert.rejects(evaluate(query, config));
  }
});

test('row matching respects ordered output, duplicate multiplicity and expected column order', async () => {
  const right = await submit(other, 'SELECT nama, nilai FROM mahasiswa ORDER BY nilai DESC', missions[2]);
  assert.equal(right.last_result.correct, true);
  const reversed = await submit(other, 'SELECT nama, nilai FROM mahasiswa ORDER BY nilai ASC', missions[2]);
  assert.equal(reversed.last_result.correct, false);
  assert.equal(reversed.last_result.score, 30);
  const columnsReversed = await submit(other, 'SELECT nilai, nama FROM mahasiswa ORDER BY nilai DESC', missions[2]);
  assert.equal(columnsReversed.last_result.score, 50);
  assert.equal(columnsReversed.last_result.correct, false);
  const first = [{ nama: 'Ayu' }, { nama: 'Ayu' }, { nama: 'Bima' }];
  const second = [{ nama: 'Bima' }, { nama: 'Ayu' }, { nama: 'Ayu' }];
  const match = async (actual, expected, ordered) => (await db.query(
    'select public.database_rows_match($1::jsonb,$2::jsonb,\'["nama"]\'::jsonb,$3) as matches',
    [JSON.stringify(actual), JSON.stringify(expected), ordered])).rows[0].matches;
  assert.equal(await match(first, second, false), true);
  assert.equal(await match(first, second, true), false);
  assert.equal(await match(first, [{ nama: 'Ayu' }, { nama: 'Bima' }, { nama: 'Bima' }], false), false);
  assert.equal(await match([], [], true), true);
  assert.equal(await match([], first, false), false);
});

test('authoring validates bounded table shapes, scalar rows, concepts, expected result and hints', async () => {
  const mutate = (fn) => { const copy = structuredClone(configuration); fn(copy); return copy; };
  const invalid = [
    null, {}, mutate((c) => { c.tables = []; }),
    mutate((c) => { c.tables.push(structuredClone(c.tables[0])); }),
    mutate((c) => { c.tables[0].name = 'public.profiles'; }),
    mutate((c) => { c.tables[0].columns = ['nama', 'nama']; }),
    mutate((c) => { c.tables[0].rows = [{ nama: 'Ayu' }]; }),
    mutate((c) => { c.tables[0].rows[0].extra = 'x'; }),
    mutate((c) => { c.tables[0].rows[0].nama = ['array']; }),
    mutate((c) => { c.tables[0].rows[0].nama = 'x'.repeat(501); }),
    mutate((c) => { c.tables[0].rows[0].nilai = 1e13; }),
    mutate((c) => { c.tables[0].rows = Array(201).fill(c.tables[0].rows[0]); }),
    mutate((c) => { c.allowed_concepts = ['WHERE']; }),
    mutate((c) => { c.allowed_concepts = ['SELECT', 'SELECT']; }),
    mutate((c) => { c.allowed_concepts = ['SELECT', 'DROP']; }),
    mutate((c) => { c.hints = ['x'.repeat(501)]; }),
    mutate((c) => { c.hints = [4]; }),
    mutate((c) => { c.expected_result.columns = ['missing']; c.expected_result.rows = [{ missing: 'Ayu' }]; }),
    mutate((c) => { c.expected_result.rows = [{ nama: { nested: true } }]; }),
    mutate((c) => { c.expected_result.order_matters = 'true'; }),
  ];
  for (const config of invalid) await assert.rejects(author(config));
  // Drafts can be prepared before a table has been added, but cannot be published.
  const empty = { tables: [], expected_result: { columns: [], rows: [], order_matters: false }, allowed_concepts: ['SELECT'], hints: [] };
  const row = (await author(empty, false)).rows[0];
  await assert.rejects(asUser(admin, 'update public.arena_game_missions set is_published=true where id=$1', [row.id]));
  await asUser(admin, 'delete from public.arena_game_missions where id=$1', [row.id]);
});

test('active admin creates, edits, publishes and deletes missions with cascade progress cleanup', async () => {
  await asUser(admin, `insert into public.arena_game_missions
    (id,title,objective,curriculum_order,configuration) values ($1,'Misi khusus','Pilih nama.',50,$2::jsonb)`, [custom, JSON.stringify(configuration)]);
  assert.equal((await asUser(student, 'select id from public.arena_game_missions where id=$1', [custom])).rows.length, 0);
  await asUser(admin, "update public.arena_game_missions set title='Misi diperbarui',is_published=true,xp_reward=17 where id=$1", [custom]);
  assert.equal((await submit(other, 'SELECT nama FROM contoh', custom)).xp_awarded, 17);
  assert.equal((await asUser(admin, 'select * from public.arena_game_progress where mission_id=$1', [custom])).rows.length, 1);
  await asUser(admin, 'delete from public.arena_game_missions where id=$1', [custom]);
  assert.equal((await asUser(other, 'select * from public.arena_game_progress where mission_id=$1', [custom])).rows.length, 0);
});

test('upgrade removes six permissive legacy policies while retaining unrelated policies and denying inactive accounts', async () => {
  const migration = await readFile(new URL('../migrations/20261027000000_database_detective.sql', import.meta.url), 'utf8');
  const legacyNames = ['arena_game_missions_admin_delete', 'arena_game_missions_admin_insert',
    'arena_game_missions_admin_select', 'arena_game_missions_admin_update',
    'arena_game_missions_read_published', 'arena_game_progress_read_own'];
  await db.exec(`
    create policy arena_game_missions_admin_delete on public.arena_game_missions
      for delete to authenticated using (auth.jwt()->'app_metadata'->>'role'='admin');
    create policy arena_game_missions_admin_insert on public.arena_game_missions
      for insert to authenticated with check (auth.jwt()->'app_metadata'->>'role'='admin');
    create policy arena_game_missions_admin_select on public.arena_game_missions
      for select to authenticated using (auth.jwt()->'app_metadata'->>'role'='admin');
    create policy arena_game_missions_admin_update on public.arena_game_missions
      for update to authenticated using (auth.jwt()->'app_metadata'->>'role'='admin')
      with check (auth.jwt()->'app_metadata'->>'role'='admin');
    create policy arena_game_missions_read_published on public.arena_game_missions
      for select to authenticated using (is_published=true);
    create policy arena_game_progress_read_own on public.arena_game_progress
      for select to authenticated using (auth.uid()=user_id);
    create policy unrelated_database_policy on public.arena_game_missions
      for select to authenticated using (false);
    update public.profiles set account_status='inactive' where id='${student}';
  `);
  try {
    // Demonstrate the deployed OR-policy bypass before applying the upgrade.
    assert.equal((await asUser(inactive, 'select id from public.arena_game_missions')).rows.length, 3);
    assert.equal((await asUser(inactiveAdmin, 'select id from public.arena_game_missions')).rows.length, 4);
    assert.equal((await asUser(student, 'select * from public.arena_game_progress')).rows.length, 3);
    await db.exec(migration);
    await db.exec(migration);
    assert.deepEqual((await db.query(`select policyname from pg_policies
      where schemaname='public' and policyname=any($1::text[])`, [legacyNames])).rows, []);
    assert.equal((await db.query("select policyname from pg_policies where schemaname='public' and policyname='unrelated_database_policy'")).rows.length, 1);
    for (const user of [student, inactive, inactiveAdmin]) {
      assert.equal((await asUser(user, 'select id from public.arena_game_missions')).rows.length, 0);
      assert.equal((await asUser(user, 'select * from public.arena_game_progress')).rows.length, 0);
      assert.equal((await asUser(user, "update public.arena_game_missions set title='Tidak boleh' returning id")).rows.length, 0);
      assert.equal((await asUser(user, 'delete from public.arena_game_missions returning id')).rows.length, 0);
    }
    await assert.rejects(asUser(inactiveAdmin, `insert into public.arena_game_missions
      (title,objective,curriculum_order,configuration) values ('Misi dilarang','Pilih nama.',90,$1::jsonb)`,
    [JSON.stringify(configuration)]), /row-level security/);
    assert.equal((await asUser(admin, 'select id from public.arena_game_missions')).rows.length, 4);
  } finally {
    await db.exec(`update public.profiles set account_status='active' where id='${student}';
      drop policy unrelated_database_policy on public.arena_game_missions;`);
  }
});

test('RPC rejects other categories and game types on an existing generic mission table', async () => {
  // CREATE TABLE IF NOT EXISTS does not add fresh-table CHECK constraints to a
  // deployed generic table. Model that shape to verify the RPC's own scope.
  await db.exec(`alter table public.arena_game_missions drop constraint arena_game_missions_category_check;
    alter table public.arena_game_missions drop constraint arena_game_missions_game_type_check;`);
  const foreignMissions = ['d1000000-0000-4000-8000-000000000012', 'd1000000-0000-4000-8000-000000000013'];
  try {
    for (const [index, category, gameType] of [[0, 'security', 'sql_query'], [1, 'database', 'other_game']]) {
      await asUser(admin, `insert into public.arena_game_missions
        (id,category,game_type,title,objective,curriculum_order,configuration,is_published)
        values ($1,$2,$3,'Misi jenis lain','Pilih nama.',60,$4::jsonb,true)`,
      [foreignMissions[index], category, gameType, JSON.stringify(configuration)]);
      await assert.rejects(submit(student, 'SELECT nama FROM contoh', foreignMissions[index]), /dipublikasikan/);
      assert.equal((await asUser(admin, 'select * from public.arena_game_progress where mission_id=$1', [foreignMissions[index]])).rows.length, 0);
    }
  } finally {
    await db.query('delete from public.arena_game_missions where id=any($1::uuid[])', [foreignMissions]);
    await db.exec(`alter table public.arena_game_missions add constraint arena_game_missions_category_check check (category='database');
      alter table public.arena_game_missions add constraint arena_game_missions_game_type_check check (game_type='sql_query');`);
  }
});

test('upgrade seeds explicitly typed missions on legacy NOT NULL columns without defaults', async () => {
  const migration = await readFile(new URL('../migrations/20261027000000_database_detective.sql', import.meta.url), 'utf8');
  const legacyMission = 'd1000000-0000-4000-8000-000000000015';
  // These changes affect this in-memory PGlite fixture only. The deployed table
  // is generic and requires both fields explicitly, with unique category/order.
  await db.exec(`alter table public.arena_game_missions alter column category drop default;
    alter table public.arena_game_missions alter column game_type drop default;
    alter table public.arena_game_missions add constraint legacy_category_order_unique unique(category,curriculum_order);`);
  try {
    await db.query(`insert into public.arena_game_missions
      (id,category,game_type,title,objective,curriculum_order,configuration,is_published)
      values ($1,'database','sql_query','Misi manual lama','Pilih nama.',20,$2::jsonb,true)`,
    [legacyMission, JSON.stringify(configuration)]);
    await db.query('delete from public.arena_game_missions where id=any($1::uuid[])', [missions]);
    await db.exec(migration);
    await db.exec(migration);
    const seeded = (await db.query(`select id,category,game_type,curriculum_order from public.arena_game_missions
      where id=any($1::uuid[]) order by curriculum_order`, [missions])).rows;
    assert.deepEqual(seeded.map((row) => row.id), missions);
    assert.deepEqual(seeded.map((row) => row.curriculum_order), [21, 22, 23]);
    assert.ok(seeded.every((row) => row.category === 'database' && row.game_type === 'sql_query'));
    assert.deepEqual((await db.query('select configuration from public.arena_game_missions where id=$1', [legacyMission])).rows[0].configuration, configuration);
    assert.equal((await db.query('select id from public.arena_game_missions where id=$1', [draft])).rows.length, 1);
    const defaults = (await db.query(`select column_default from information_schema.columns
      where table_schema='public' and table_name='arena_game_missions' and column_name in ('category','game_type')`)).rows;
    assert.deepEqual(defaults.map((row) => row.column_default), [null, null]);
  } finally {
    await db.query('delete from public.arena_game_missions where id=$1', [legacyMission]);
    await db.exec(`alter table public.arena_game_missions drop constraint legacy_category_order_unique;
      alter table public.arena_game_missions alter column category set default 'database';
      alter table public.arena_game_missions alter column game_type set default 'sql_query';`);
  }
});

test('upgrade replaces a legacy RPC with parameter defaults without dropping its identity or progress', async () => {
  const migration = await readFile(new URL('../migrations/20261027000000_database_detective.sql', import.meta.url), 'utf8');
  await db.exec(`create or replace function public.submit_database_progress(
      p_mission_id uuid,p_completed boolean,p_score integer,
      p_stars integer,p_xp_awarded integer,p_best_result jsonb default '{}'::jsonb
    ) returns setof public.arena_game_progress language sql security definer set search_path='' as
    $$ select * from public.arena_game_progress where user_id=auth.uid() and mission_id=p_mission_id $$;`);
  await db.query(`insert into public.arena_game_progress
    (user_id,mission_id,completed,score,stars,attempts,xp_awarded,best_result,completed_at)
    values ($1,$2,true,100,3,2,19,'{"query":"SELECT nama FROM mahasiswa","legacy":true}'::jsonb,'2026-10-20T10:00:00Z')`,
  [other, missions[0]]);
  const functionMetadata = async () => (await db.query(`select oid,pronargdefaults,
    pg_get_expr(proargdefaults,0) as defaults from pg_proc
    where oid='public.submit_database_progress(uuid,boolean,integer,integer,integer,jsonb)'::regprocedure`)).rows[0];
  const beforeFunction = await functionMetadata();
  assert.equal(beforeFunction.pronargdefaults, 1);
  const beforeRow = (await asUser(other, 'select * from public.submit_database_progress($1,false,0,0,0)', [missions[0]])).rows[0];
  assert.equal(beforeRow.xp_awarded, 19);
  await db.exec(migration);
  await db.exec(migration);
  assert.deepEqual(await functionMetadata(), beforeFunction);
  assert.deepEqual((await asUser(other, 'select * from public.arena_game_progress where mission_id=$1', [missions[0]])).rows[0], beforeRow);
  // The deployed default remains compatible; grading requires the original query.
  await assert.rejects(asUser(other, 'select * from public.submit_database_progress($1,false,0,0,0)', [missions[0]]), /query asli/);
  const replay = (await asUser(other, `select * from public.submit_database_progress(
    p_mission_id=>$1,p_completed=>false,p_score=>0,p_stars=>0,p_xp_awarded=>0,p_best_result=>$2::jsonb)`,
  [missions[0], '{"query":"SELECT nama FROM mahasiswa"}'])).rows[0];
  assert.equal(replay.last_result.correct, true);
  assert.equal(replay.attempts, 3);
  assert.equal(replay.xp_awarded, 19);
  assert.deepEqual(replay.completed_at, beforeRow.completed_at);
});
