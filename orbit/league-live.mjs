// Synthetic league close and completion in a disposable database. Real testnet
// payments from a local test issuer. Never use this as a gameplay receipt.
import assert from 'node:assert/strict';
import {Keypair,Networks,Transaction} from '@stellar/stellar-sdk';
import {league,season} from './league.mjs';
import {localConfig,testnet,server,read,address} from './stellar.mjs';
import {rewards,serial} from './rewards.mjs';
await testnet();
const cfg=localConfig();
let now=Date.now();
const store=league(':memory:',()=>now);
const guest=store.player(store.guest());
const account=Keypair.random().publicKey();
const token=store.link(guest,{id:'fixture',publicKey:Buffer.alloc(32),counter:0},account);
const player=()=>store.player(token);
const pay=rewards(store,cfg,serial());
const week=season(now);
store.enter(player(),week.id,[2,2,2,0,0]);
store.repair(player());
await assert.rejects(pay(player(),week.id),/ineligible/);
const badge=await pay(player(),'badge');
assert.ok(await read(cfg.signer.publicKey(),cfg.contract,'earned',address(account)));
console.log('Soroban',badge.hash);
for (const [key,amount] of [['first',1],[week.id,10]]) {
  if (key===week.id) now=week.end;
  const [a,b]=await Promise.all([pay(player(),key),pay(player(),key)]);
  assert.equal(a.hash,b.hash);
  const result=await server.getTransaction(a.hash);
  assert.equal(result.status,'SUCCESS');
  const tx=new Transaction(result.envelopeXdr,Networks.TESTNET);
  const op=tx.operations.at(-1);
  assert.equal(op.destination,account);
  assert.equal(op.type,'payment');
  assert.equal(op.asset.isNative(),true);
  assert.equal(Number(op.amount),amount);
  console.log('Verified testnet payment',key,amount,a.hash);
}
store.db.close();
