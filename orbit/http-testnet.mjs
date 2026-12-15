// Integration test of the HTTP protocol on a disposable local deployment.
// Sends a synthetic completion signal, never used as gameplay evidence.
import assert from 'node:assert/strict';
import {address, read, server} from './stellar.mjs';

const origin = 'http://127.0.0.1:'+Number(process.env.ORBIT_PORT || 8787);
async function post(route, body, expected = 200, from = origin) {
  const response = await fetch(origin+'/api/'+route,{
    method:'POST',headers:{Origin:from,'Content-Type':'application/json'},body:JSON.stringify(body)
  });
  assert.equal(response.status,expected,route);
  return response.json();
}
for (const file of ['.orbit/testnet.json','auth-config.js','gym-auth.js','orbit/server.mjs','../.env']) {
  assert.equal((await fetch(origin+'/'+file)).status,404);
}
await post('session',{},403,'https://example.org');
const session = await post('session',{});
await post('start',session);
await post('claim',session,409);
await post('complete',session);
await post('claim',{...session,player:(await post('session',{})).player},403);
const [a,b] = await Promise.all([post('claim',session),post('claim',session)]);
assert.deepEqual(a,b);
assert.deepEqual(await post('claim',session),a);
assert.equal(a.player,session.player);
assert.equal((await server.getTransaction(a.hash)).status,'SUCCESS');
assert.equal(await read(a.player,a.contract,'earned',address(a.player)),a.ledger);
console.log('PASS: isolated files, origin, early request, wrong account, concurrent claims and retry',a.hash);
