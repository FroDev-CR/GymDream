import {TransactionBuilder, Networks, Operation, Asset, Contract} from '@stellar/stellar-sdk';
import {setTimeout as sleep} from 'node:timers/promises';
import {server, address, read} from './stellar.mjs';
import {Problem} from './sessions.mjs';

export function serial() {
  let tail=Promise.resolve();
  return job=>{
    const work=tail.then(job);
    tail=work.catch(()=>{});
    return work;
  };
}

export function rewards(store, cfg, queue, chain=server, reserve=()=>{}) {
  const {signer,contract}=cfg;
  const source=signer.publicKey();
  const {db}=store;
  return (p,key)=>queue(async()=>{
    if (!p.credential) throw new Problem(403,'link');
    const badge=key==='badge';
    const amount=badge && p.repaired ? 0 : store.awards(p).find(a=>a.key===key)?.amount;
    if (amount===undefined) throw new Problem(409,'ineligible');
    const args=[p.id,key];
    let row=db.prepare('SELECT * FROM rewards WHERE player=? AND reward=?').get(...args);
    if (row?.done) return {hash:row.hash};
    const markDone=async(hash)=>{
      if (badge && !(await read(source,contract,'earned',address(p.address)))) throw Error('Unreadable award');
      db.prepare('UPDATE rewards SET done=1,envelope=NULL WHERE player=? AND reward=?').run(...args);
      return {hash};
    };
    // Persist the signed envelope *before* submitting. Retry that same envelope
    // on ambiguity, including after restart. Never replace an uncertain payout.
    let tx;
    if (row) {
      const seen=await chain.getTransaction(row.hash);
      if (seen.status==='SUCCESS') return markDone(row.hash);
      if (seen.status==='FAILED') {
        db.prepare('DELETE FROM rewards WHERE player=? AND reward=?').run(...args);
        row=null;
      } else {
        tx=TransactionBuilder.fromXdr(row.envelope,Networks.TESTNET);
        if (Number(tx.timeBounds.maxTime)<Date.now()/1000) throw new Problem(409,'review');
      }
    }
    if (!row) {
      reserve();
      const builder=new TransactionBuilder(await chain.getAccount(source),
        {fee:'10000',networkPassphrase:Networks.TESTNET});
      if (badge) {
        builder.addOperation(new Contract(contract).call('award',address(p.address)));
        tx=await chain.prepareTransaction(builder.setTimeout(90).build());
      } else {
        try { await chain.getAccount(p.address); } catch (err) {
          if (!/not found|does not exist|404/i.test(err.message)) throw err;
          // Keep the base balance distinct from the competition payment.
          builder.addOperation(Operation.createAccount({destination:p.address,startingBalance:'2'}));
        }
        builder.addOperation(Operation.payment({destination:p.address,asset:Asset.native(),amount:String(amount)}));
        tx=builder.setTimeout(90).build();
      }
      tx.sign(signer);
      const hash=Buffer.from(tx.hash()).toString('hex');
      db.prepare('INSERT INTO rewards(player,reward,amount,hash,envelope) VALUES(?,?,?,?,?)')
        .run(...args,amount,hash,tx.toXdr('base64'));
      row={hash};
    }
    const sent=await chain.sendTransaction(tx);
    if (!['PENDING','DUPLICATE'].includes(sent.status)) {
      if (sent.status==='ERROR' && (await chain.getTransaction(row.hash)).status==='SUCCESS')
        return markDone(row.hash);
      throw Error('Check pending transaction');
    }
    for (let i=0;i<28;i++) {
      await sleep(1000);
      const seen=await chain.getTransaction(row.hash);
      if (seen.status==='SUCCESS') return markDone(row.hash);
      if (seen.status==='FAILED') break;
    }
    throw Error('Check pending transaction');
  });
}
