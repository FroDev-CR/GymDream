import {JSDOM} from 'jsdom';
import {readFileSync} from 'node:fs';
import {setImmediate as tick} from 'node:timers/promises';
import test from 'node:test';
import assert from 'node:assert/strict';
import {league} from './league.mjs';

// DOM-level unit test. No browser or authenticator is involved.
test('league UI uses real scoring, swaps tabs, launches practice and returns to game',async()=>{
  const dom=new JSDOM('<body><canvas id="canvas"></canvas></body>',{runScripts:'outside-only'});
  const {window}=dom;
  const {document}=window;
  window.HTMLDialogElement.prototype.showModal=function(){this.open=true;};
  window.HTMLDialogElement.prototype.close=function(){this.open=false;};
  const store=league(':memory:');
  const token=store.guest();
  const player=()=>store.player(token);
  window.fetch=async(url,{body})=>{
    const payload=JSON.parse(body);
    let trial;
    if(url==='/league/enter') trial=store.enter(player(),payload.week,payload.plan);
    if(url==='/league/repair') store.repair(player());
    return {ok:true,json:async()=>({...store.status(player()),trial})};
  };
  window.eval(readFileSync(new URL('league-ui.js',import.meta.url),'utf8'));
  const click=async selector=>{document.querySelector(selector).click();await tick();};
  const bridge=window.GymLeague;
  assert.equal(bridge.trial,false);
  bridge.ready();
  bridge.open();
  await tick();
  assert.equal(document.querySelectorAll('#league tbody td').length,21);
  await click('[data-item="0"][data-d="1"]');
  await click('#enter');
  assert.equal(store.status(player()).mine.plan[0],2);
  await click('[data-tab="ranking"]');
  assert.equal(document.querySelectorAll('#league .rank').length,5);
  assert.match(document.querySelector('.mine').textContent,/Tu gimnasio/);
  await click('[data-tab="rewards"]');
  await click('#practice');
  assert.equal(bridge.practiceRequested,true);
  bridge.repaired();
  bridge.open();
  await tick();
  assert.equal(store.status(player()).repaired,true);
  assert.match(document.querySelector('#league main').textContent,/Reparación lista/);
  await click('#close');
  assert.equal(bridge.closeRequested,true);
  store.db.close();
  window.close();
});

test('direct challenge selects the isolated game setup',()=>{
  const dom=new JSDOM('<body></body>',{runScripts:'outside-only',url:'http://localhost:8787/liga'});
  dom.window.eval(readFileSync(new URL('league-ui.js',import.meta.url),'utf8'));
  assert.equal(dom.window.GymLeague.trial,true);
  assert.equal(dom.window.document.querySelector('#close').getAttribute('aria-label'),'Volver al inicio');
  dom.window.close();
});
