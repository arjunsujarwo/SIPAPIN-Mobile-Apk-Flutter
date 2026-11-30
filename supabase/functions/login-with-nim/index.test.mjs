import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import vm from 'node:vm';

const source = stripTypeScriptTypes(readFileSync(new URL('./index.ts', import.meta.url), 'utf8')
  .replace(/^import .*?;\r?\n/m, ''));

function setup({ email = null, status = 'active', authEmail = 'student@example.com', userId = 'student', passwordValid = true, missingProfile = false } = {}) {
  let handler;
  const calls = [];
  const admin = {
    from: () => ({ select() { return this; }, eq() { return this; }, async maybeSingle() {
      return { data: missingProfile ? null : { id: 'student', email, account_status: status }, error: null };
    } }),
    auth: { admin: { getUserById: async (id) => { calls.push(['lookup', id]); return { data: { user: authEmail ? { email: authEmail } : null }, error: null }; } } },
  };
  const auth = { auth: { signInWithPassword: async (input) => {
    calls.push(['signin', input.email]);
    return passwordValid ? { data: { session: { access_token: 'access', refresh_token: 'refresh' }, user: { id: userId } }, error: null }
      : { data: { session: null, user: null }, error: new Error('invalid') };
  } } };
  vm.runInNewContext(source, {
    Response, console,
    Deno: { env: { get: (key) => key === 'SUPABASE_SERVICE_ROLE_KEY' ? 'service' : 'anon' }, serve: (fn) => { handler = fn; } },
    createClient: (_url, key) => key === 'service' ? admin : auth,
  });
  return { calls, request: async () => {
    const response = await handler(new Request('https://example.com', { method: 'POST', body: JSON.stringify({ nim: '12345', password: 'secret' }) }));
    return { status: response.status, body: await response.json() };
  } };
}

test('old profiles without email use the matching auth user', async () => {
  const app = setup();
  assert.equal((await app.request()).status, 200);
  assert.deepEqual(app.calls, [['lookup', 'student'], ['signin', 'student@example.com']]);
});
test('profiles with email sign in normally', async () => {
  const app = setup({ email: 'known@example.com' });
  assert.equal((await app.request()).status, 200);
  assert.deepEqual(app.calls, [['signin', 'known@example.com']]);
});
test('inactive or missing accounts never authenticate', async () => {
  for (const options of [{ status: 'inactive' }, { missingProfile: true }, { authEmail: null }]) {
    const app = setup(options);
    assert.notEqual((await app.request()).status, 200);
    assert.ok(!app.calls.some(([action]) => action === 'signin'));
  }
});
test('wrong passwords and mismatched auth IDs do not produce tokens', async () => {
  for (const options of [{ passwordValid: false }, { userId: 'other' }]) {
    const response = await setup(options).request();
    assert.equal(response.status, 401);
    assert.equal(response.body.access_token, undefined);
  }
});
