// Read-only. The submitted receipt is independent of the judge's local key.
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {Address, Networks, Transaction, scValToNative} from '@stellar/stellar-sdk';
import proof from './receipt.json' with {type:'json'};
import {address, read, server, testnet} from './stellar.mjs';

await testnet();
const {contract,issuer,player,hash,ledger,deployment,wasm} = proof;
assert.equal(await read(issuer,contract,'issuer'),issuer);
assert.equal(await read(issuer,contract,'earned',address(player)),ledger);
assert.equal(createHash('sha256').update(await server.getContractWasmByContractId(contract)).digest('hex'),wasm);
console.log('Verified public contract, code, issuer and earned(player) =',ledger);
for (const id of [deployment,hash]) {
  const result = await server.getTransaction(id);
  if (result.status === 'NOT_FOUND') {
    console.warn('Transaction unavailable in RPC history. Check explorer:',id);
    process.exitCode = 2;
    continue;
  }
  assert.equal(result.status,'SUCCESS');
  const tx = new Transaction(result.envelopeXdr,Networks.TESTNET);
  assert.equal(Buffer.from(tx.hash()).toString('hex'),id);
  assert.equal(tx.source,issuer);
  assert.equal(tx.operations.length,1);
  if (id === deployment) {
    assert.equal(scValToNative(result.returnValue),contract);
  } else {
    const invoke = tx.operations[0].func.invokeContract;
    assert.equal(Address.fromScAddress(invoke.contractAddress).toString(),contract);
    assert.equal(invoke.functionName.toString(),'award');
    assert.deepEqual(invoke.args.map(v=>scValToNative(v)),[player]);
    assert.equal(scValToNative(result.returnValue),ledger);
    assert.equal(result.ledger,ledger);
  }
  console.log(result.status,'https://stellar.expert/explorer/testnet/tx/'+id);
}
