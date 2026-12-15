import test from 'node:test';
import assert from 'node:assert/strict';
import {sessions} from './sessions.mjs';

async function fixture(issue,now) {
  const handle = sessions(issue,now);
  const {token,player} = await handle('session');
  const send = op => handle(op,token,player);
  return {handle,send,token,player};
}
test('cannot complete before start or claim without a repair',async()=>{
  const {send} = await fixture(assert.fail);
  await assert.rejects(send('complete'),/not_started/);
  await assert.rejects(send('claim'),/not_repaired/);
  await send('start');
  await assert.rejects(send('claim'),/not_repaired/);
});
test('bound account, token and expiry',async()=>{
  let time = 0;
  const {handle,send,token,player} = await fixture(assert.fail,()=>time);
  const other = await handle('session');
  await send('start');
  await send('complete');
  await assert.rejects(handle('claim',other.token,player),/session/);
  await assert.rejects(handle('claim',token,other.player),/session/);
  time = 1800000;
  await assert.rejects(send('claim'),/session/);
});
test('parallel and repeated claims reuse a single receipt',async()=>{
  let count = 0;
  const {send} = await fixture(async s=>({serial:++count,player:s.player}));
  await send('start');
  await send('complete');
  const a = await Promise.all(Array.from({length:10},()=>send('claim')));
  await send('complete');
  assert.deepEqual(await send('claim'),a[0]);
  assert.equal(count,1);
});
test('lost network response retains the pending hash for retry',async()=>{
  let submitted = 0;
  const {send} = await fixture(async s=>{
    if (!s.hash) {
      s.hash = 'pending-'+(++submitted);
      throw Error('network');
    }
    return {hash:s.hash};
  });
  await send('start');
  await send('complete');
  await assert.rejects(send('claim'),/network/);
  assert.deepEqual(await send('claim'),{hash:'pending-1'});
  assert.equal(submitted,1);
});
