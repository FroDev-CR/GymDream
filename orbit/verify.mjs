// Read-only. The submitted receipt is independent of the judge's local key.
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {Address, Networks, Transaction, scValToNative, StrKey, xdr, hash as sha256} from '@stellar/stellar-sdk';
import proof from './receipt.json' with {type:'json'};
import {address, read, server, testnet} from './stellar.mjs';

await testnet();
const {contract,issuer,player,hash,ledger,deployment,wasm} = proof;
assert.equal(await read(issuer,contract,'issuer'),issuer);
assert.equal(await read(issuer,contract,'earned',address(player)),ledger);
assert.equal(createHash('sha256').update(await server.getContractWasmByContractId(contract)).digest('hex'),wasm);
console.log('Verified public contract, code, issuer and earned(player) =',ledger);
// RPC history is short. Horizon also provides signed envelopes for older ledgers.
async function historical(id) {
  const response = await fetch('https://horizon-testnet.stellar.org/transactions/'+id,
    {signal:AbortSignal.timeout(30000)});
  if (response.status === 404) return null;
  if (!response.ok) throw Error('Horizon '+response.status);
  const data = await response.json();
  assert.equal(data.successful,true);
  return {status:'SUCCESS', envelopeXdr:data.envelope_xdr, ledger:data.ledger};
}
for (const id of [deployment,hash]) {
  let result = process.argv.includes('--horizon') ? null : await server.getTransaction(id);
  if (!result || result.status === 'NOT_FOUND') result = await historical(id);
  if (!result) {
    console.warn('Transaction unavailable in testnet history. Check explorer:',id);
    process.exitCode = 2;
    continue;
  }
  assert.equal(result.status,'SUCCESS');
  const tx = new Transaction(result.envelopeXdr,Networks.TESTNET);
  assert.equal(Buffer.from(tx.hash()).toString('hex'),id);
  assert.equal(tx.source,issuer);
  assert.equal(tx.operations.length,1);
  if (id === deployment) {
    const data = tx.operations[0].func.createContractV2;
    assert.equal(Buffer.from(data.executable.wasmHash.value).toString('hex'),wasm);
    assert.deepEqual(data.constructorArgs.map(v=>scValToNative(v)),[issuer]);
    const preimage = xdr.HashIdPreimage.envelopeTypeContractId(new xdr.HashIdPreimageContractId({
      networkId:sha256(Buffer.from(Networks.TESTNET)), contractIdPreimage:data.contractIdPreimage
    }));
    assert.equal(StrKey.encodeContract(sha256(preimage.toXdr())),contract);
    if (result.returnValue) assert.equal(scValToNative(result.returnValue),contract);
  } else {
    const invoke = tx.operations[0].func.invokeContract;
    assert.equal(Address.fromScAddress(invoke.contractAddress).toString(),contract);
    assert.equal(invoke.functionName.toString(),'award');
    assert.deepEqual(invoke.args.map(v=>scValToNative(v)),[player]);
    if (result.returnValue) assert.equal(scValToNative(result.returnValue),ledger);
    assert.equal(result.ledger,ledger);
  }
  console.log(result.status,'https://stellar.expert/explorer/testnet/tx/'+id);
}
