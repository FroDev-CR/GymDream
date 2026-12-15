// Pruebas del puente de cuentas sin red: Clerk y Supabase simulados.
// Ejecutar: node --test game/tests/web
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';

const source = fs.readFileSync(new URL('../../web/gym-auth.js', import.meta.url), 'utf8');
const KEY = 'pk_test_' + Buffer.from('demo.clerk.accounts.dev$').toString('base64');

function fakeClerk(signedIn) {
  const listeners = [];
  return {
    user: signedIn ? { id: 'user_1', primaryEmailAddress: { emailAddress: 'ana@example.com' }, fullName: 'Ana' } : null,
    session: signedIn ? { getToken: async () => 'token-1' } : null,
    load: async () => {},
    addListener: (fn) => listeners.push(fn),
    openSignIn: () => {},
    openSignUp: () => {},
    signOut: async function () { this.user = null; this.session = null; listeners.forEach((fn) => fn()); }
  };
}

function fakeSupabase(rows, calls) {
  return {
    createClient: (url, key, options) => {
      calls.options = options;
      return {
        from: (table) => ({
          select: () => ({
            eq: (column, value) => ({
              maybeSingle: async () => ({ data: rows[value] || null, error: null })
            })
          }),
          upsert: async (row) => {
            calls.upserts.push({ table, row });
            if (calls.fail) return { error: { message: 'red caída' } };
            rows[row.user_id] = { data: row.data, updated_at: row.updated_at };
            return { error: null };
          }
        })
      };
    }
  };
}

function load(config, { signedIn = true, rows = {}, calls = { upserts: [] } } = {}) {
  const listeners = {};
  const window = { GYM_AUTH_CONFIG: config, addEventListener: (name, fn) => { listeners[name] = fn; } };
  const loaded = [];
  const document = {
    head: {
      appendChild: (script) => {
        loaded.push(script.src);
        if (script.src.includes('clerk-js')) window.Clerk = fakeClerk(signedIn);
        if (script.src.includes('supabase-js')) window.supabase = fakeSupabase(rows, calls);
        queueMicrotask(() => script.onload());
      }
    },
    createElement: () => ({ setAttribute() {} }),
    addEventListener: () => {},
    visibilityState: 'visible'
  };
  const context = { window, document, navigator: { onLine: true }, console, atob: (s) => Buffer.from(s, 'base64').toString('binary'), queueMicrotask };
  vm.runInNewContext(source, context);
  return { auth: window.GymAuth, loaded, calls, rows, listeners };
}

const settle = () => new Promise((resolve) => setTimeout(resolve, 10));

test('sin claves queda en invitado y no carga scripts externos', async () => {
  const { auth, loaded } = load({ clerkPublishableKey: '', supabaseUrl: '', supabaseAnonKey: '' });
  await settle();
  const state = JSON.parse(auth.stateJson());
  assert.equal(state.configured, false);
  assert.equal(state.status, 'guest');
  assert.deepEqual(loaded, []);
  await auth.writeSave('{"version":9}');
  assert.equal(JSON.parse(auth.stateJson()).sync.status, 'idle');
});

test('con claves carga Clerk desde su Frontend API y Supabase fijado', async () => {
  const { auth, loaded } = load({ clerkPublishableKey: KEY, supabaseUrl: 'https://x.supabase.co', supabaseAnonKey: 'anon' });
  await settle();
  assert.ok(loaded.some((src) => src.startsWith('https://demo.clerk.accounts.dev/npm/@clerk/clerk-js@6/')));
  assert.ok(loaded.some((src) => src.includes('@supabase/supabase-js@2.120.0')));
  const state = JSON.parse(auth.stateJson());
  assert.equal(state.status, 'signed_in');
  assert.equal(state.user.email, 'ana@example.com');
});

test('Supabase recibe el token de sesión de Clerk', async () => {
  const { calls } = load({ clerkPublishableKey: KEY, supabaseUrl: 'https://x.supabase.co', supabaseAnonKey: 'anon' });
  await settle();
  assert.equal(await calls.options.accessToken(), 'token-1');
});

test('sin partida en la nube informa vacía; al guardar la sube una sola vez', async () => {
  const { auth, calls } = load({ clerkPublishableKey: KEY, supabaseUrl: 'https://x.supabase.co', supabaseAnonKey: 'anon' });
  await settle();
  await auth.loadSave();
  assert.equal(JSON.parse(auth.stateJson()).cloud.status, 'empty');
  await auth.writeSave('{"version":9,"coins":300}');
  await auth.writeSave('{"version":9,"coins":300}');
  assert.equal(calls.upserts.length, 1);
  assert.equal(calls.upserts[0].row.user_id, 'user_1');
  assert.equal(calls.upserts[0].row.version, 9);
  await auth.loadSave();
  assert.equal(JSON.parse(auth.cloudData()).coins, 300);
  assert.equal(JSON.parse(auth.stateJson()).sync.status, 'saved');
});

test('si falla queda pendiente y se reintenta al volver la conexión', async () => {
  const calls = { upserts: [], fail: true };
  const { auth, listeners } = load({ clerkPublishableKey: KEY, supabaseUrl: 'https://x.supabase.co', supabaseAnonKey: 'anon' }, { calls });
  await settle();
  await auth.writeSave('{"version":9,"coins":10}');
  let state = JSON.parse(auth.stateJson());
  assert.equal(state.sync.status, 'error');
  assert.equal(state.sync.pending, true);
  calls.fail = false;
  await listeners.online();
  state = JSON.parse(auth.stateJson());
  assert.equal(state.sync.status, 'saved');
  assert.equal(state.sync.pending, false);
});

test('cerrar sesión sube lo pendiente y vuelve a signed_out', async () => {
  const { auth, calls } = load({ clerkPublishableKey: KEY, supabaseUrl: 'https://x.supabase.co', supabaseAnonKey: 'anon' });
  await settle();
  auth.stage('{"version":9,"coins":42}');
  await auth.signOut();
  assert.equal(calls.upserts.length, 1);
  assert.equal(JSON.parse(auth.stateJson()).status, 'signed_out');
});
