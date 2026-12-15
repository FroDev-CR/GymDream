// Only injected by the isolated league server, never by the regular export.
(() => {
  const trial=location.pathname==='/liga';
  const layer=document.createElement('dialog');
  layer.id='league';
  layer.setAttribute('aria-label','Liga semanal');
  layer.innerHTML=`<header><div><small>GYMDREAM · STELLAR TESTNET</small><h1>Liga semanal</h1></div>
    <button id="close" aria-label="Volver al gimnasio">×</button></header>
    <nav><button data-tab="plan">Mi estrategia</button><button data-tab="ranking">Top 5</button><button data-tab="rewards">Mis premios</button></nav>
    <div id="note" role="status"></div><main></main>
    <footer>Participación gratis · XLM de prueba sin valor real</footer>`;
  document.body.append(layer);
  const find=s=>layer.querySelector(s);
  if (trial) find('#close').setAttribute('aria-label','Volver al inicio');
  const main=find('main');
  const labels=['Caminadoras','Bicicletas','Pesas','Limpieza','Atención'];
  let state,plan,tab='plan',locked=false,practice=false;
  const notify=text=>find('#note').textContent=text;
  const post=async(path,body={})=>{
    const response=await fetch('/league/'+path,{method:'POST',headers:{'Content-Type':'application/json'},
      body:JSON.stringify(body),signal:AbortSignal.timeout(70000)});
    const data=await response.json();
    if (!response.ok) throw Error(data.error);
    return data;
  };
  const link=(hash,title)=>`<a target="_blank" rel="noopener noreferrer" href="https://stellar.expert/explorer/testnet/tx/${hash}">${title} ↗</a>`;
  const date=id=>new Date(id+'T12:00Z').toLocaleDateString('es-CR',{day:'numeric',month:'short',timeZone:'UTC'});
  async function run(job) {
    if(locked)return;
    locked=true;
    main.inert=true;
    try { await job(); }
    catch(err) {
      const msg={busy:'La demo alcanzó su límite de solicitudes. Probá más tarde.',
        expired:'Sesión vencida. Cerrá y abrí la liga.',season:'Terminó la semana. Volvé a abrir la liga.',
        ineligible:'Todavía no cumpliste los requisitos.',passkey:'No pudimos verificar esa llave. Probá otra vez.',
        review:'Pago pendiente de revisión. Conservamos el recibo para evitar un segundo envío.',
        unsupported:'Tu navegador no admite llaves de acceso. Podés competir como invitado.'};
      notify(err.name==='NotAllowedError'?'La verificación se canceló. Podés volver a intentarlo.':
        msg[err.message] || 'No se pudo confirmar. Reintentá para consultar el mismo registro.');
    } finally {locked=false;main.inert=false;}
  }
  function render(){
    if (!state) return;
    layer.querySelectorAll('nav button').forEach(b=>b.setAttribute('aria-pressed',String(tab===b.dataset.tab)));
    const {mine,week,rows,prizes}=state;
    const best=mine?`#${mine.rank} · ${mine.score} pts`:'Sin participar';
    const summary=`<div class="summary"><div>Semana del ${date(week.id)}<small>Cierra el lunes a las 00:00 · Costa Rica</small></div><strong>${best}</strong></div>`;
    if(tab==='plan'){
      const left=20-plan.reduce((sum,n,i)=>sum+n*state.costs[i],0);
      main.innerHTML=summary+`<p>Repartí 20 créditos de liga. Cada máquina recibe dos visitas por día. Limpieza y atención suben la satisfacción.</p>
        <table><caption>Demanda diaria · Igual para todos</caption><thead><tr><th>Equipo</th>${['L','M','X','J','V','S','D'].map(d=>'<th>'+d+'</th>').join('')}</tr></thead>
        <tbody>${labels.slice(0,3).map((label,i)=>'<tr><th>'+label+'</th>'+rows.map(r=>'<td>'+r[i]+'</td>').join('')+'</tr>').join('')}</tbody></table>
        <div class="row"><b>Inversión</b><strong>${left} disponibles</strong></div>
        ${labels.map((name,i)=>`<div class="row"><span>${name} <small>· ${state.costs[i]} cr.</small></span>
          <button data-item="${i}" data-d="-1" aria-label="Quitar ${name}" ${!plan[i]?'disabled':''}>−</button>
          <b>${plan[i]}</b><button data-item="${i}" data-d="1" aria-label="Sumar ${name}" ${plan[i]>=3||state.costs[i]>left?'disabled':''}>+</button></div>`).join('')}
        <button id="enter" class="primary" ${plan.slice(0,3).some(Boolean)?'':'disabled'}>Competir · Guardar mi mejor puntaje</button>
        <p>Probá distintos planes. No se gastan monedas ni se modifica tu gimnasio.</p>`;
    } else if(tab==='ranking'){
      main.innerHTML=summary+`<p>Los primeros cinco al cierre pueden reclamar sus premios. En caso de empate gana quien llegó antes al puntaje.</p>
        ${prizes.map((amount,i)=>{
          const row=state.top[i];
          return `<div class="rank ${row?.mine?'mine':''}"><b>${i+1}</b><span>${row?.mine?'Tu gimnasio':row?.club||'Puesto libre'}</span><em>${row?row.score+' pts':'—'}</em><strong>${amount} XLM</strong></div>`;
        }).join('')}
        <p>La liga reúne a quienes usan este servidor de prueba. La puntuación combina la demanda cubierta y la satisfacción, hasta 1.000 puntos.</p>`;
    } else {
      const bonus=state.awards.some(a=>a.key==='first');
      main.innerHTML=`<div class="summary"><div>Pasaporte de liga<small>${state.linked?'Llave de acceso vinculada':'Invitado · Podés competir sin registrarte'}</small></div></div>
        ${state.linked?`<details><summary>Cuenta de prueba</summary><code>${state.address}</code></details>`:
          `<p>Vinculá tu perfil con la huella o el PIN del dispositivo para reclamar. El servidor administra una cuenta de prueba. Tu dirección y los premios reclamados serán públicos.</p>
          <button class="primary" data-mode="create">Crear llave de acceso</button>
          <button class="secondary" data-mode="recover">Recuperar mi perfil</button>`}
        <h2>Primera reparación</h2>
        ${state.badge?link(state.badge,'Ver logro en Stellar'):!state.repaired?
          '<button class="secondary" id="practice">Practicar en el taller</button>':
          state.linked?'<button class="primary" data-award="badge">Registrar logro en Stellar</button>':'<p>¡Reparación lista! Vinculá tu perfil para registrar el logro.</p>'}
        <h2>Bono de bienvenida · 1 XLM</h2>
        <p>${state.linked?'✓':'○'} Vinculá una llave<br>${state.repaired?'✓':'○'} Completá una reparación manual<br>${bonus||mine?.score>=500?'✓':'○'} Alcanzá 500 puntos en la liga</p>
        ${state.awards.map(a=>`<div class="award"><b>${a.key==='first'?'Bienvenida':'#'+a.rank+' · Semana del '+date(a.key)}</b>
          ${a.hash?link(a.hash,'Ver pago · '+a.amount+' XLM'):`<button data-award="${a.key}">Reclamar ${a.amount} XLM</button>`}</div>`).join('')}
        <p>Una vez por perfil. La cuenta solo funciona en este servidor. Si recargás, podés volver a consultar los recibos.</p>`;
    }
  }
  async function identify(mode){
    if(!window.PublicKeyCredential?.parseCreationOptionsFromJSON || !window.PublicKeyCredential?.parseRequestOptionsFromJSON) throw Error('unsupported');
    notify('Confirmá la llave con tu dispositivo.');
    const options=await post('options',{mode});
    const credential=mode==='create'
      ?await navigator.credentials.create({publicKey:PublicKeyCredential.parseCreationOptionsFromJSON(options)})
      :await navigator.credentials.get({publicKey:PublicKeyCredential.parseRequestOptionsFromJSON(options)});
    state=await post('link',{mode,response:credential.toJSON()});
    plan=state.mine?.plan.slice()||plan;
    render(); notify('Perfil vinculado.');
  }
  function close(){
    if (trial) {location.assign('/');return;}
    layer.close();
    window.GymLeague.closeRequested=true;
    document.getElementById('canvas').focus();
  }
  layer.oncancel=e=>{e.preventDefault(); close();};
  find('#close').onclick=close;
  layer.onclick=e=>{
    const b=e.target.closest('button');
    if (!b || locked || !state) return;
    if(b.dataset.tab){tab=b.dataset.tab;notify('');render();}
    if(b.dataset.item!==undefined){plan[Number(b.dataset.item)]+=Number(b.dataset.d);notify('');render();}
    if(b.id==='enter') run(async()=>{
      state=await post('enter',{week:state.week.id,plan});
      render();
      notify(`${state.trial.score} pts · ${state.trial.served} de ${state.trial.demand} visitas atendidas. Mejor resultado guardado.`);
    });
    if(b.id==='practice'){
      layer.close();practice=true;
      window.GymLeague.practiceRequested=true;
      document.getElementById('canvas').focus();
    }
    if(b.dataset.mode) run(()=>identify(b.dataset.mode));
    if(b.dataset.award) run(async()=>{
      notify('Esperando confirmación de Stellar Testnet…');
      state=await post('claim',{key:b.dataset.award});
      render();notify('¡Confirmado! Ya podés abrir el recibo.');
    });
  };
  let repairPending=false;
  async function refresh(){
    state=await post('status');
    if(repairPending){state=await post('repair');repairPending=false;}
    plan=state.mine?.plan.slice()||[1,1,1,1,1];
    render();notify('');
  }
  window.GymLeague={
    trial,closeRequested:false,practiceRequested:false,
    ready(){},
    repaired(){repairPending=true;if(!practice)run(refresh);},
    open(){
      if(practice)tab='rewards';
      practice=false;
      if(!layer.open)layer.showModal();
      if(locked)return;
      notify('Consultando tu liga…');
      run(refresh);
    }
  };
})();
