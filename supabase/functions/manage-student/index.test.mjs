import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import vm from 'node:vm';

const source = stripTypeScriptTypes(readFileSync(new URL('./index.ts', import.meta.url), 'utf8')
  .replace(/^import .*?;\r?\n/m, ''));

function setup({ actorRole = 'admin', actorStatus = 'active', targetRole = 'user' } = {}) {
  const changes = [];
  let handler;
  const admin = {
    from() {
      let operation = 'select', payload, id;
      const query = {
        select() { return this; },
        update(value) { operation = 'update'; payload = value; return this; },
        delete() { operation = 'delete'; return this; },
        eq(key, value) { if (key === 'id') id = value; return this; },
        maybeSingle() { return Promise.resolve({ data: id === 'actor'
          ? { role: actorRole, account_status: actorStatus }
          : { id, role: targetRole }, error: null }); },
        then(resolve) { changes.push({ operation, id, payload }); return Promise.resolve({ error: null }).then(resolve); },
      };
      return query;
    },
    auth: { admin: { deleteUser: async (id) => { changes.push({ operation: 'deleteAuth', id }); return { error: null }; } } },
  };
  vm.runInNewContext(source, {
    Response, console, Date,
    Deno: { env: { get: (key) => key === 'SUPABASE_SERVICE_ROLE_KEY' ? 'service' : 'test' }, serve: (fn) => { handler = fn; } },
    createClient: (_url, key) => key === 'service' ? admin : { auth: { getUser: async () => ({ data: { user: { id: 'actor' } }, error: null }) } },
  });
  return { changes, request: async (body) => {
    const response = await handler(new Request('https://example.com', { method: 'POST', headers: { Authorization: 'Bearer test', 'Content-Type': 'application/json' }, body: JSON.stringify(body) }));
    return response.status;
  } };
}

test('only active admins can modify a student', async () => {
  for (const options of [{ actorRole: 'user' }, { actorStatus: 'inactive' }]) {
    const app = setup(options);
    assert.equal(await app.request({ action: 'delete', id: 'student' }), 403);
    assert.equal(app.changes.length, 0);
  }
});
test('admin accounts are protected', async () => {
  const app = setup({ targetRole: 'admin' });
  assert.equal(await app.request({ action: 'delete', id: 'target' }), 403);
  assert.equal(app.changes.length, 0);
});
test('editing only updates a valid name', async () => {
  const app = setup();
  assert.equal(await app.request({ action: 'edit', id: 'student', fullName: 'A' }), 400);
  assert.equal(await app.request({ action: 'edit', id: 'student', fullName: '  Nama Baru  ' }), 200);
  assert.equal(app.changes[0].payload.full_name, 'Nama Baru');
});
test('deleting removes auth user and any remaining profile', async () => {
  const app = setup();
  assert.equal(await app.request({ action: 'delete', id: 'student' }), 200);
  assert.deepEqual(app.changes.map((change) => change.operation), ['deleteAuth', 'delete']);
});
