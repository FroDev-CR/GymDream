// Live RPC checks. Enforce auth during simulation rather than recording
// missing signers. These probes do not submit an extra achievement.
import assert from 'node:assert/strict';
import {Contract, Keypair, Networks, TransactionBuilder} from '@stellar/stellar-sdk';
import {address, read, server, testnet} from './stellar.mjs';
import proof from './receipt.json' with {type:'json'};
import {issuer} from './issuer.mjs';

await testnet();
const {contract,player,issuer:source,hash,ledger} = proof;
const unused = Keypair.random().publicKey();
assert.equal(await read(source,contract,'earned',address(unused)),0);
const bad = new TransactionBuilder(await server.getAccount(player),
  {fee:'10000',networkPassphrase:Networks.TESTNET})
  .addOperation(new Contract(contract).call('award',address(unused))).setTimeout(60).build();
const sim = await server.simulateTransaction(bad,undefined,'enforce');
assert.match(sim.error,/Error\(Auth, InvalidAction\)/);
console.log('PASS: non-issuer rejected (enforce)');
await assert.rejects(read(source,contract,'award',address(player)),/Error\(Contract, #1\)/);
console.log('PASS: duplicate refused by contract');
const retry = issuer({contract,signer:{publicKey:()=>source}});
assert.deepEqual(await retry({hash,player}),{hash,player,contract,ledger});
console.log('PASS: recover existing on-chain receipt after lost response');
