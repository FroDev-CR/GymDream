import test from 'node:test';
import assert from 'node:assert/strict';
import {randomBytes,generateKeyPairSync,createHash,sign} from 'node:crypto';
import {isoCBOR} from '@simplewebauthn/server/helpers';
import {Keypair,Account,Networks,TransactionBuilder} from '@stellar/stellar-sdk';
import {league,evaluate,season} from './league.mjs';
import {passkeys} from './passkeys.mjs';
import {rewards,serial} from './rewards.mjs';

const origin='http://localhost:8787';
const start=Date.parse('2026-12-21T05:59:59Z');
const plan=[2,2,2,0,0];
const fixture=()=>{
  let time=start;
  const store=league(':memory:',()=>time);
  const p=store.player(store.guest());
  const link=player=>store.player(store.link(player,{id:randomBytes(20).toString('hex'),counter:0,publicKey:randomBytes(32)},Keypair.random().publicKey()));
  return {store,p,link,end:()=>time+=1000};
};

test('server budget, fixed agenda, best score and Monday cutoff in Costa Rica',()=>{
  const {store,p,end}=fixture();
  const id=season(start).id;
  assert.equal(id,'2026-12-14');
  assert.throws(()=>store.enter(p,id,[3,3,3,3,3]),/budget/);
  for(const invalid of [[1,1,1,-1,0],[1,2,0.3,0,0],[1,2],{score:999}]){
    assert.throws(()=>store.enter(p,id,invalid),/plan/);
  }
  const score=store.enter(p,id,plan).score;
  assert.equal(evaluate(id,plan).score,score);
  store.enter(p,id,[1,0,0,0,0]);
  assert.equal(store.status(p).mine.score,score);
  assert.equal(store.status(p).top.length,1);
  end();
  assert.throws(()=>store.enter(p,id,plan),/season/);
  assert.equal(store.status(p).mine,null);
});

test('exactly five eligible clubs after closing, no early or guest payouts',()=>{
  const {store,p,link,end}=fixture();
  const clubs=Array.from({length:7},()=>link(store.player(store.guest())));
  for(const club of clubs) {
    store.enter(club,season(start).id,plan);
    assert.deepEqual(store.awards(club),[]);
  }
  end();
  assert.deepEqual(clubs.flatMap(c=>store.awards(c)).map(a=>a.amount).sort((a,b)=>b-a),[10,6,4,3,2]);
  assert.deepEqual(store.awards(p),[]);
});

test('bonus needs both a completed repair and a qualifying league plan',()=>{
  const {store,p,link}=fixture();
  const a=link(p);
  store.enter(a,season(start).id,plan);
  assert.deepEqual(store.awards(a),[]);
  store.repair(a);
  assert.deepEqual(store.awards(store.credential(a.credential)),[{key:'first',amount:1,hash:undefined}]);
});

// Software authenticator for testing only. Generates actual ES256 signatures.
const hash=b=>createHash('sha256').update(b).digest();
function authenticator() {
  const pair=generateKeyPairSync('ec',{namedCurve:'prime256v1'});
  const {x,y}=pair.publicKey.export({format:'jwk'});
  const cose=isoCBOR.encode(new Map([[1,2],[3,-7],[-1,1],[-2,Buffer.from(x,'base64url')],[-3,Buffer.from(y,'base64url')]]));
  const id=randomBytes(32);
  const encode=b=>Buffer.from(b).toString('base64url');
  return (options,create,site=origin)=>{
    const client=Buffer.from(JSON.stringify({challenge:options.challenge,origin:site,
      type:create?'webauthn.create':'webauthn.get'}));
    const data=Buffer.concat([hash('localhost'),Buffer.from([create?69:5,0,0,0,create?0:1])]);
    const response={clientDataJSON:encode(client)};
    if(create){
      const auth=Buffer.concat([data,Buffer.alloc(16),Buffer.from([0,id.length]),id,cose]);
      response.attestationObject=encode(isoCBOR.encode(new Map([['fmt','none'],['attStmt',new Map()],['authData',auth]])));
    } else {
      response.authenticatorData=encode(data);
      response.signature=encode(sign('sha256',Buffer.concat([data,hash(client)]),pair.privateKey));
    }
    return {response,id:encode(id),rawId:encode(id),type:'public-key',clientExtensionResults:{}};
  };
}
test('WebAuthn registration, single-use challenge, invalid origin and signed recovery',async()=>{
  const {store,p}=fixture();
  const verify=passkeys(store,{signer:Keypair.random()},origin);
  const device=authenticator();
  const options=await verify(p,'options',{mode:'create'});
  const signup={mode:'create',response:device(options,true)};
  const account=store.player(await verify(p,'link',signup));
  assert.match(account.address,/^G[A-Z2-7]{55}$/);
  await assert.rejects(verify(p,'link',signup),/challenge/);
  const visitor=store.player(store.guest());
  const mode='recover';
  const bad=device(await verify(visitor,'options',{mode}),false,'https://example.com');
  await assert.rejects(verify(visitor,'link',{mode,response:bad}),/passkey/);
  const response=device(await verify(visitor,'options',{mode}),false);
  const restored=store.player(await verify(visitor,'link',{mode,response}));
  assert.equal(restored.address,account.address);
  assert.equal(restored.counter,1);
});

test('testnet bonus retries the same signed envelope after a lost acknowledgment',async()=>{
  const {store,p,link}=fixture();
  const club=link(p);
  store.repair(club);
  store.enter(club,season(start).id,plan);
  const account=store.credential(club.credential);
  let calls=0;
  const chain={
    getAccount:async id=>new Account(id,'10'),
    sendTransaction:async tx=>{
      calls++;
      assert.equal(tx.operations.at(-1).destination,club.address);
      assert.equal(tx.operations.at(-1).amount,'1.0000000');
      throw Error('network');
    },
    getTransaction:async()=>({status:'SUCCESS'})
  };
  const pay=rewards(store,{signer:Keypair.random()},serial(),chain);
  await assert.rejects(pay(club,'first'),/ineligible/);
  await assert.rejects(pay(account,'first'),/network/);
  const saved=store.db.prepare('SELECT envelope FROM rewards').get();
  assert.equal(TransactionBuilder.fromXdr(saved.envelope,Networks.TESTNET).operations.length,1);
  const [a,b]=await Promise.all([pay(account,'first'),pay(account,'first')]);
  assert.equal(a.hash,b.hash);
  assert.equal(calls,1);
});
