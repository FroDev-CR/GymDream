// Only loaded by the isolated demo server. No Clerk, wallets, or credentials.
(() => {
  document.documentElement.lang = 'es';
  document.title = 'Primera reparación · GymDream';
  const dock = document.createElement('section');
  dock.id = 'orbit';
  dock.setAttribute('aria-label','Primera reparación');
  dock.innerHTML = `
    <div id="ticket">
      <div class="overline"><span>GYMDREAM</span><span class="net">Stellar Testnet</span></div>
      <div class="steps"><i></i><i></i><i></i></div>
      <h1>Primera reparación</h1>
      <p role="status"></p>
      <details hidden><summary>Cuenta de prueba</summary><code></code></details>
      <button disabled>Preparando el taller…</button>
      <a id="tx" target="_blank" rel="noopener noreferrer" hidden>Ver transacción ↗</a>
      <a id="skip" href="#" hidden>Omitir y volver a practicar</a>
      <nav><a href="/">Inicio</a><a href="/jugar">Juego completo</a><a href="/liga">Liga</a></nav>
      <small>Sesión de práctica · Sin dinero real</small>
    </div>`;
  document.body.append(dock);
  const el = selector => dock.querySelector(selector);
  const action = el('button');
  let session, finished = false;
  const message = text => el('p').textContent = text;
  const step = n => dock.dataset.step = n;
  function button(label, handler) {
    action.textContent = label;
    action.disabled = false;
    action.onclick = async () => {
      action.disabled = true;
      try { await handler(); } catch (err) {
        if (err.status === 403) {
          message('La sesión venció. Volvé a empezar con otra cuenta de prueba.');
          button('Nueva sesión', () => location.reload());
        } else {
          message(err.status === 429 ? 'La demo alcanzó su límite de solicitudes. Probá más tarde.' :
            'La conexión se interrumpió. Reintentá en esta pestaña para conservar tu progreso.');
          button('Reintentar', handler);
        }
      }
    };
  }
  async function api(path) {
    const response = await fetch('/api/'+path,{
      method:'POST', headers:{'Content-Type':'application/json'},
      body:JSON.stringify(session || {}), signal:AbortSignal.timeout(60000)
    });
    if (!response.ok) throw Object.assign(Error('request'),{status:response.status});
    return response.json();
  }
  function intro(text) {
    step(1);
    message(text);
    button('Abrir taller', async () => {
      session ||= await api('session');
      await api('start');
      dock.hidden = true;
      document.getElementById('canvas').focus();
      window.GymOrbit.startRequested = true;
    });
  }
  async function offer() {
    step(2);
    dock.hidden = false;
    action.disabled = true;
    action.textContent = 'Preparando el logro…';
    message('¡Cinta centrada! La caminadora volvió al 100 %.');
    await api('complete');
    el('details').hidden = false;
    el('summary').textContent = 'Cuenta de prueba · '+session.player.slice(0,5)+'…'+session.player.slice(-5);
    el('code').textContent = session.player;
    message('¡Caminadora reparada! Si reclamás el logro, tu cuenta desechable y el registro serán públicos en testnet.');
    el('#skip').hidden = false;
    button('Reclamar en Stellar', claim);
  }
  async function claim() {
    el('#skip').hidden = true;
    action.textContent = 'Confirmando en testnet…';
    message('Esperando la confirmación de Stellar. Mantené abierta esta pestaña.');
    const receipt = await api('claim');
    step(3);
    el('h1').textContent = '¡Logro registrado!';
    message('Primera reparación · Confirmada en el bloque '+receipt.ledger+'.');
    el('code').textContent = 'Cuenta\n'+receipt.player+'\n\nContrato\n'+receipt.contract+'\n\nTransacción\n'+receipt.hash;
    action.hidden = true;
    el('#tx').href = 'https://stellar.expert/explorer/testnet/tx/'+receipt.hash;
    el('#tx').hidden = false;
    el('#skip').textContent = 'Practicar otra vez';
    el('#skip').hidden = false;
  }
  el('#skip').onclick = event => { event.preventDefault(); location.reload(); };
  message('Cargando el gimnasio…');
  window.GymOrbit = {
    startRequested:false,
    ready() { intro('La caminadora está averiada. Elegí Reparar manualmente y seguí las guías verdes durante tres rondas.'); },
    completed() { finished = true; },
    closed() {
      if (!finished) {
        dock.hidden = false;
        intro('Solo cuenta la reparación manual. Podés volver a intentarlo sin gastar monedas de tu partida.');
      } else {
        offer().catch(() => {
          message('Reparación completada. Reintentá la conexión para habilitar el reclamo.');
          button('Reintentar',offer);
        });
      }
    }
  };
})();
