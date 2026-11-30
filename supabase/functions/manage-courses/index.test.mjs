import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import test from 'node:test';
import vm from 'node:vm';

// Exercise the actual request handler without Deno, network, or dependencies.
const source = readFileSync(new URL('./index.ts', import.meta.url), 'utf8')
  .replace(/^import \{ createClient \} from "[^"]+";\r?\n/m, '');
const handlerSource = stripTypeScriptTypes(source);
const lesson = {
  action: 'create_lesson', course_id: 'course-1', title: 'Analisis sistem',
  description: '', content_text: 'Petakan kebutuhan pengguna.',
  video_url: '', resource_url: '', sort_order: 0, is_published: true,
  reflection_prompts: [],
};
const reflection = {
  role: 'Analis', prompt: 'Siapa pengguna?', inspiration: 'Petakan para aktor.',
};
const challenge = {
  action: 'create_challenge', course_id: 'course-1', lesson_id: '',
  title: 'Langkah pertama', description: '', available_blocks: ['move_forward'],
  solution_blocks: ['move_forward'], sort_order: 0, is_published: true,
};

class Query {
  constructor(database, table) {
    this.database = database;
    this.table = table;
    this.filters = [];
    this.operation = 'select';
    this.singleRow = false;
  }
  select(columns = '*', options = {}) { this.columns = columns; this.options = options; return this; }
  eq(field, value) { this.filters.push([field, value]); return this; }
  in(field, values) { this.filters.push([field, values, true]); return this; }
  order() { return this; }
  limit() { return this; }
  maybeSingle() { this.singleRow = true; return this; }
  single() { this.singleRow = true; return this; }
  insert(payload) { this.operation = 'insert'; this.payload = payload; return this; }
  update(payload) { this.operation = 'update'; this.payload = payload; return this; }
  upsert(payload) { this.operation = 'upsert'; this.payload = payload; return this; }
  delete() { this.operation = 'delete'; return this; }
  then(resolve, reject) { return Promise.resolve(this.database.execute(this)).then(resolve, reject); }
}

function setup({ role = 'admin', lessons = [], challenges = [], progress = [] } = {}) {
  const records = {
    profiles: [{ id: 'student-1', role, account_status: 'active' }],
    courses: [{ id: 'course-1', title: 'Sistem Informasi', status: 'published', focus_duration_minutes: 10 }],
    course_lessons: structuredClone(lessons),
    learning_challenges: structuredClone(challenges),
    course_enrollments: [{ user_id: 'student-1', course_id: 'course-1', completed_lessons: 0, progress_percent: 0 }],
    student_lesson_progress: structuredClone(progress),
    student_challenge_attempts: [], student_activities: [],
  };
  const writes = [];
  const rpcCalls = [];
  const database = {
    from: (table) => new Query(database, table),
    execute(query) {
      const rows = records[query.table] ?? [];
      let matches = rows.filter((row) => query.filters.every(
        ([field, value, isIn]) => isIn ? value.includes(row[field]) : row[field] === value,
      ));
      if (query.operation !== 'select') {
        writes.push({ table: query.table, operation: query.operation, payload: query.payload });
        if (query.operation === 'insert') {
          const row = { id: `created-${writes.length}`, ...query.payload };
          rows.push(row);
          matches = [row];
        } else if (query.operation === 'update') {
          for (const row of matches) Object.assign(row, query.payload);
        } else if (query.operation === 'upsert') {
          const present = rows.find((row) => row.user_id === query.payload.user_id && row.lesson_id === query.payload.lesson_id);
          if (!present) rows.push({ ...query.payload });
          matches = [query.payload];
        } else if (query.operation === 'delete') {
          records[query.table] = rows.filter((row) => !matches.includes(row));
        }
      }
      return {
        data: query.options?.head ? null : query.singleRow ? matches[0] ?? null : matches,
        count: matches.length, error: null,
      };
    },
    async rpc(name, args) {
      rpcCalls.push({ name, args });
      const published = records.course_lessons.filter(
        (row) => row.course_id === args.target_course_id && row.is_published,
      );
      const completed = published.filter((row) => records.student_lesson_progress.some(
        (item) => item.lesson_id === row.id && item.user_id === args.target_user_id,
      )).length;
      Object.assign(records.course_enrollments[0], {
        completed_lessons: completed,
        progress_percent: published.length === 0 ? 0 : Math.round(completed * 100 / published.length),
      });
      return { data: null, error: null };
    },
  };
  let handler;
  vm.runInNewContext(handlerSource, {
    URL, Response,
    console: { error() {} },
    Deno: {
      env: { get: (name) => ({ SUPABASE_URL: 'https://example.supabase.co', SUPABASE_ANON_KEY: 'anon', SUPABASE_SERVICE_ROLE_KEY: 'service' })[name] },
      serve: (callback) => { handler = callback; },
    },
    createClient: (_url, key) => key === 'service'
      ? database
      : { auth: { getUser: async () => ({ data: { user: { id: 'student-1' } }, error: null }) } },
  });
  return {
    records, writes, rpcCalls,
    async request(payload) {
      const response = await handler(new Request('https://example.test', {
        method: 'POST', headers: { Authorization: 'Bearer test', 'Content-Type': 'application/json' },
        body: JSON.stringify(payload),
      }));
      return { status: response.status, body: await response.json() };
    },
  };
}

test('students cannot mutate learning content or settings', async () => {
  for (const action of ['create_lesson', 'update_lesson', 'delete_lesson', 'update_learning_settings', 'create_challenge']) {
    const app = setup({ role: 'user' });
    assert.equal((await app.request({ ...lesson, action })).status, 403);
    assert.equal(app.writes.length, 0);
  }
});

test('an empty draft and authored reflections save without publishing', async () => {
  const app = setup();
  const result = await app.request({ ...lesson, content_text: '', is_published: false, reflection_prompts: [reflection] });
  assert.equal(result.status, 200);
  assert.equal(result.body.data.is_published, false);
  assert.deepEqual(result.body.data.reflection_prompts, [reflection]);
  assert.equal((await app.request({ ...lesson, content_text: '' })).status, 400);
});

test('lesson fields enforce title, body, description, order and URL bounds', async () => {
  const invalid = [
    { title: 'x' }, { title: 'x'.repeat(161) }, { title: 25 },
    { description: 'x'.repeat(5001) }, { description: {} },
    { content_text: 'x'.repeat(100001) }, { content_text: 12 },
    { sort_order: -1 }, { sort_order: 10000 }, { sort_order: 1.5 }, { sort_order: '1' },
    { video_url: 'https://' }, { video_url: 'http://example.com/video' },
    { resource_url: '/module.pdf' }, { resource_url: 10 },
    { resource_url: `https://example.com/${'x'.repeat(2048)}` },
    { is_published: 'false' },
  ];
  for (const fields of invalid) {
    const app = setup();
    assert.equal((await app.request({ ...lesson, ...fields })).status, 400, JSON.stringify(fields).slice(0, 100));
    assert.equal(app.writes.length, 0);
  }
});

test('reflection validation rejects duplicate roles, malformed fields and excess rows', async () => {
  for (const reflections of [
    {}, null, [reflection, { ...reflection, role: ' ANALIS ' }],
    [{ ...reflection, role: 'a' }], [{ ...reflection, role: 'a'.repeat(41) }],
    [{ ...reflection, prompt: '' }], [{ ...reflection, prompt: 'x'.repeat(2001) }],
    [{ ...reflection, inspiration: 12 }], [{ ...reflection, inspiration: 'x'.repeat(4001) }],
    Array.from({ length: 7 }, (_, i) => ({ ...reflection, role: `Peran ${i}` })),
  ]) {
    const app = setup();
    assert.equal((await app.request({ ...lesson, reflection_prompts: reflections })).status, 400);
    assert.equal(app.writes.length, 0);
  }
});

test('older lesson updates preserve omitted publication and reflections', async () => {
  const app = setup({ lessons: [{ id: 'lesson-1', course_id: 'course-1', is_published: false, reflection_prompts: [reflection] }] });
  const { is_published: _publication, reflection_prompts: _reflections, ...legacy } = lesson;
  const result = await app.request({ ...legacy, action: 'update_lesson', id: 'lesson-1', content_text: '' });
  assert.equal(result.status, 200);
  assert.equal(result.body.data.is_published, false);
  assert.deepEqual(result.body.data.reflection_prompts, [reflection]);
});

test('explicit false updates a published lesson to a draft', async () => {
  const app = setup({ lessons: [{ id: 'lesson-1', course_id: 'course-1', is_published: true }] });
  const result = await app.request({ ...lesson, action: 'update_lesson', id: 'lesson-1', is_published: false, content_text: '' });
  assert.equal(result.status, 200);
  assert.equal(result.body.data.is_published, false);
});

test('settings accept only 5–60 integer minutes without changing course metadata', async () => {
  for (const duration of [4, 61, 5.5, '10', null]) {
    const app = setup();
    assert.equal((await app.request({ action: 'update_learning_settings', course_id: 'course-1', focus_duration_minutes: duration })).status, 400);
  }
  const app = setup();
  const result = await app.request({ action: 'update_learning_settings', course_id: 'course-1', focus_duration_minutes: 25, title: 'Overwrite' });
  assert.equal(result.status, 200);
  assert.equal(app.records.courses[0].focus_duration_minutes, 25);
  assert.equal(app.records.courses[0].title, 'Sistem Informasi');
  assert.deepEqual(Object.keys(app.writes[0].payload).sort(), ['focus_duration_minutes', 'updated_at']);
});

test('admin content includes drafts and learning settings', async () => {
  const app = setup({ lessons: [{ id: 'draft', course_id: 'course-1', is_published: false }] });
  const result = await app.request({ action: 'list_course_content_admin', course_id: 'course-1' });
  assert.equal(result.status, 200);
  assert.equal(result.body.data.lessons[0].id, 'draft');
  assert.equal(result.body.data.settings.focus_duration_minutes, 10);
});

test('student learning includes authored reflections and only published content', async () => {
  const app = setup({ role: 'user', lessons: [
    { id: 'visible', course_id: 'course-1', is_published: true, reflection_prompts: [reflection] },
    { id: 'draft', course_id: 'course-1', is_published: false },
  ], challenges: [{ id: 'game', course_id: 'course-1', is_published: true, available_blocks: ['move_forward'], solution_blocks: ['move_forward'] }] });
  const result = await app.request({ action: 'get_course_learning', course_id: 'course-1' });
  assert.equal(result.status, 200);
  assert.deepEqual(result.body.data.lessons.map((item) => item.id), ['visible']);
  assert.deepEqual(result.body.data.lessons[0].reflection_prompts, [reflection]);
  assert.equal(result.body.data.course.focus_duration_minutes, 10);
  assert.equal('solution_blocks' in result.body.data.challenges[0], false);
});

test('lesson completion uses published-only enrollment recalculation RPC', async () => {
  const app = setup({ role: 'user', lessons: [
    { id: 'visible', course_id: 'course-1', title: 'Materi', is_published: true },
    { id: 'draft', course_id: 'course-1', is_published: false },
  ], progress: [{ user_id: 'student-1', lesson_id: 'draft' }] });
  const result = await app.request({ action: 'complete_lesson', lesson_id: 'visible' });
  assert.equal(result.status, 200);
  assert.deepEqual(result.body.data, { completed_lessons: 1, progress_percent: 100 });
  assert.equal(app.rpcCalls[0].name, 'refresh_course_learning_progress');
  assert.equal(app.rpcCalls[0].args.target_course_id, 'course-1');
  assert.equal(app.rpcCalls[0].args.target_user_id, 'student-1');
});

test('challenge authoring resolves actual blocks and preserves draft updates', async () => {
  const app = setup();
  const created = await app.request({ ...challenge, is_published: false });
  assert.equal(created.status, 200);
  assert.equal(created.body.data.is_published, false);
  const { is_published: _publication, ...legacy } = challenge;
  const updated = await app.request({ ...legacy, action: 'update_challenge', id: created.body.data.id });
  assert.equal(updated.status, 200);
  assert.equal(updated.body.data.is_published, false);
  for (const fields of [{ solution_blocks: Array(8).fill('move_forward') }, { sort_order: -1 }, { description: 'x'.repeat(5001) }]) {
    assert.equal((await app.request({ ...challenge, ...fields })).status, 400);
  }
});

test('malformed request containers return a client error', async () => {
  for (const body of [null, [], 'request']) {
    assert.equal((await setup().request(body)).status, 400);
  }
});
