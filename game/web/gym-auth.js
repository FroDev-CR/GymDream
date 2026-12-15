// GymDream · puente de cuentas entre Godot (JavaScriptBridge) y
// Clerk (inicio de sesión) + Supabase (partida en la nube).
// Sin claves en GYM_AUTH_CONFIG queda en modo invitado y no carga nada.
// Godot lee el estado con GymAuth.stateJson() y la partida con
// GymAuth.cloudData(); escribe con GymAuth.stage(texto) y GymAuth.writeSave(texto).
(function () {
  'use strict';

  const config = window.GYM_AUTH_CONFIG || {};
  // ClerkJS se carga desde el Frontend API de la aplicación, como indica su
  // guía oficial; Supabase desde jsDelivr con la versión fijada.
  const CLERK_JS_PATH = '/npm/@clerk/clerk-js@6/dist/clerk.browser.js';
  const CLERK_UI_PATH = '/npm/@clerk/ui@1/dist/ui.browser.js';
  const SUPABASE_JS = 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.120.0/dist/umd/supabase.js';
  const SAVE_TABLE = 'saves';

  const configured = Boolean(config.clerkPublishableKey && config.supabaseUrl && config.supabaseAnonKey);

  /** Estado que Godot consulta; se reemplaza entero en cada cambio. */
  let state = {
    configured,
    status: configured ? 'loading' : 'guest', // guest | loading | signed_out | signed_in | error
    error: '',
    user: null, // { id, email, name, joined }
    cloud: { status: 'idle', updatedAt: '', error: '' }, // idle | loading | ok | empty | error
    sync: { status: 'idle', pending: false, savedAt: '', error: '' } // idle | saving | saved | offline | error
  };
  let cloudText = '';
  let avatarPng = ''; // foto redonda de la cuenta, PNG en base64
  let staged = '';
  let uploaded = '';
  let writing = null;
  let clerk = null;
  let db = null;

  function update(changes) {
    state = { ...state, ...changes };
  }

  function errorText(error) {
    if (error instanceof Error) return error.message;
    if (error && typeof error === 'object' && 'message' in error) return String(error.message);
    return String(error);
  }

  /** El Frontend API de Clerk va codificado en la clave pública (pk_test_… / pk_live_…). */
  function frontendApi(publishableKey) {
    const encoded = publishableKey.split('_').slice(2).join('_');
    const host = atob(encoded).replace(/\$$/, '');
    if (!/^[a-z0-9.-]+$/i.test(host)) throw new Error('Clave pública de Clerk no válida');
    return 'https://' + host;
  }

  function loadScript(src, attributes) {
    return new Promise((resolve, reject) => {
      const script = document.createElement('script');
      script.src = src;
      script.async = true;
      script.crossOrigin = 'anonymous';
      Object.entries(attributes || {}).forEach(([name, value]) => script.setAttribute(name, value));
      script.onload = resolve;
      script.onerror = () => reject(new Error('No se pudo cargar ' + src));
      document.head.appendChild(script);
    });
  }

  function describeUser(user) {
    if (!user) return null;
    return {
      id: user.id,
      email: (user.primaryEmailAddress && user.primaryEmailAddress.emailAddress) || '',
      name: user.fullName || user.username || '',
      joined: user.createdAt ? new Date(user.createdAt).toISOString() : ''
    };
  }

  const AVATAR_SIZE = 128;

  /** Baja la foto de la cuenta, la recorta en círculo y la deja lista para Godot. */
  function loadAvatar(user) {
    avatarPng = '';
    if (!user || !user.imageUrl || typeof Image === 'undefined') return;
    const image = new Image();
    image.crossOrigin = 'anonymous';
    image.onload = () => {
      if (!state.user || state.user.id !== user.id) return;
      try {
        const canvas = document.createElement('canvas');
        canvas.width = AVATAR_SIZE;
        canvas.height = AVATAR_SIZE;
        const pen = canvas.getContext('2d');
        const half = AVATAR_SIZE / 2;
        pen.beginPath();
        pen.arc(half, half, half, 0, Math.PI * 2);
        pen.clip();
        const side = Math.min(image.naturalWidth, image.naturalHeight);
        pen.drawImage(image, (image.naturalWidth - side) / 2, (image.naturalHeight - side) / 2, side, side, 0, 0, AVATAR_SIZE, AVATAR_SIZE);
        avatarPng = canvas.toDataURL('image/png').split(',')[1] || '';
      } catch (error) {
        console.warn('[GymAuth] No se pudo leer la foto de la cuenta', error);
      }
    };
    image.onerror = () => console.warn('[GymAuth] No se pudo cargar la foto de la cuenta');
    image.src = user.imageUrl;
  }

  function syncUser() {
    const before = state.user ? state.user.id : '';
    const user = describeUser(clerk && clerk.user);
    update({ user, status: user ? 'signed_in' : 'signed_out' });
    if ((user ? user.id : '') !== before) {
      loadAvatar(clerk && clerk.user);
      cloudText = '';
      staged = '';
      uploaded = '';
      update({ cloud: { status: 'idle', updatedAt: '', error: '' }, sync: { status: 'idle', pending: false, savedAt: '', error: '' } });
    }
  }

  async function start() {
    if (!configured) return;
    try {
      const host = frontendApi(config.clerkPublishableKey);
      await loadScript(host + CLERK_UI_PATH);
      await loadScript(host + CLERK_JS_PATH, { 'data-clerk-publishable-key': config.clerkPublishableKey });
      await loadScript(SUPABASE_JS);
      clerk = window.Clerk;
      await clerk.load({ ui: { ClerkUI: window.__internal_ClerkUICtor } });
      // Supabase acepta el token de sesión de Clerk (Third-party auth).
      db = window.supabase.createClient(config.supabaseUrl, config.supabaseAnonKey, {
        accessToken: async () => (clerk.session ? await clerk.session.getToken() : null)
      });
      syncUser();
      clerk.addListener(syncUser);
    } catch (error) {
      update({ status: 'error', error: errorText(error) });
      console.error('[GymAuth]', error);
    }
  }

  async function loadSave() {
    if (!db || !state.user) return;
    update({ cloud: { status: 'loading', updatedAt: '', error: '' } });
    try {
      const { data, error } = await db.from(SAVE_TABLE).select('data, updated_at').eq('user_id', state.user.id).maybeSingle();
      if (error) throw error;
      cloudText = data ? JSON.stringify(data.data) : '';
      update({ cloud: { status: data ? 'ok' : 'empty', updatedAt: data ? data.updated_at : '', error: '' } });
    } catch (error) {
      cloudText = '';
      update({ cloud: { status: 'error', updatedAt: '', error: errorText(error) } });
    }
  }

  async function upload() {
    if (!db || !state.user || !staged || staged === uploaded) return;
    if (writing) return writing;
    const text = staged;
    const userId = state.user.id;
    update({ sync: { ...state.sync, status: 'saving', pending: true } });
    writing = (async () => {
      try {
        const data = JSON.parse(text);
        const { error } = await db.from(SAVE_TABLE).upsert({
          user_id: userId,
          data,
          version: Number(data.version) || 0,
          updated_at: new Date().toISOString()
        });
        if (error) throw error;
        uploaded = text;
        update({ sync: { status: 'saved', pending: staged !== uploaded, savedAt: new Date().toISOString(), error: '' } });
      } catch (error) {
        const offline = navigator.onLine === false;
        update({ sync: { status: offline ? 'offline' : 'error', pending: true, savedAt: state.sync.savedAt, error: errorText(error) } });
      } finally {
        writing = null;
      }
    })();
    return writing;
  }

  function stage(text) {
    if (typeof text !== 'string' || !text) return;
    staged = text;
    update({ sync: { ...state.sync, pending: staged !== uploaded } });
  }

  // Lo último que dejó Godot se sube al recuperar la conexión o al cerrar.
  window.addEventListener('online', () => upload());
  window.addEventListener('pagehide', () => { upload(); });
  document.addEventListener('visibilitychange', () => {
    if (document.visibilityState === 'hidden') upload();
  });

  window.GymAuth = {
    configured,
    stateJson: () => JSON.stringify(state),
    user: () => JSON.stringify(state.user || {}),
    signIn: () => { if (clerk) clerk.openSignIn({}); },
    signUp: () => { if (clerk) clerk.openSignUp({}); },
    signOut: async () => {
      await upload();
      if (clerk) await clerk.signOut();
      syncUser();
    },
    loadSave,
    cloudData: () => cloudText,
    avatar: () => avatarPng,
    stage,
    writeSave: (text) => { stage(text); return upload(); }
  };

  start();
})();
