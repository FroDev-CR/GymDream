import { Address, Contract, Keypair, Networks, Operation, rpc, scValToNative, TransactionBuilder } from '@stellar/stellar-sdk';
import { setTimeout as sleep } from 'node:timers/promises';
import { createHash } from 'node:crypto';
import receipt from './receipt.json' with {type:'json'};
import { readFileSync } from 'node:fs';

export const server = new rpc.Server('https://soroban-testnet.stellar.org', {timeout: 18000});
export const configPath = new URL('../.orbit/testnet.json', import.meta.url);
export const wasmPath = new URL('../contract/first_repair.wasm', import.meta.url);
export const address = id => new Address(id).toScVal();
export function localConfig() {
  const { seed, contract } = JSON.parse(readFileSync(configPath));
  return { signer: Keypair.fromSecret(seed), contract };
}
export async function testnet() {
  if ((await server.getNetwork()).passphrase !== Networks.TESTNET) throw Error('Expected testnet');
}
export async function fund(id) {
  try { await server.getAccount(id); return; } catch (err) {
    if (!/not found|does not exist|404/i.test(err.message)) throw err;
  }
  const response = await fetch('https://friendbot.stellar.org/?addr=' + id, {signal: AbortSignal.timeout(25000)});
  if (!response.ok) throw Error('Friendbot ' + response.status);
  for (let i = 0; i < 12; i++) {
    try { await server.getAccount(id); return; } catch { await sleep(1000); }
  }
  throw Error('Funding pending');
}

async function build(source, op) {
  const account = await server.getAccount(source);
  return new TransactionBuilder(account, { fee: '10000', networkPassphrase: Networks.TESTNET })
    .addOperation(op).setTimeout(90).build();
}
export async function read(source, contract, method, ...args) {
  const tx = await build(source, new Contract(contract).call(method, ...args));
  const sim = await server.simulateTransaction(tx);
  if (rpc.Api.isSimulationError(sim)) throw Error(sim.error);
  return scValToNative(sim.result.retval);
}

export async function waitFor(hash) {
  for (let i = 0; i < 25; i++) {
    const result = await server.getTransaction(hash);
    if (result.status === 'SUCCESS') return {hash, ledger:result.ledger, value:scValToNative(result.returnValue)};
    if (result.status === 'FAILED') throw Error('Failed: ' + hash);
    await sleep(1200);
  }
  throw Error('Pending: ' + hash);
}

export async function submit(signer, op, remember = () => {}) {
  const tx = await server.prepareTransaction(await build(signer.publicKey(), op));
  tx.sign(signer);
  const hash = Buffer.from(tx.hash()).toString('hex');
  remember(hash);
  const sent = await server.sendTransaction(tx);
  if (!['PENDING','DUPLICATE'].includes(sent.status)) throw Error(sent.status + ' ' + hash);
  return waitFor(hash);
}

export async function deploy(signer) {
  const wasm = readFileSync(wasmPath);
  if (createHash('sha256').update(wasm).digest('hex') !== receipt.wasm) throw Error('Unexpected contract build');
  const upload = await submit(signer, Operation.uploadContractWasm({wasm}));
  const owner = new Address(signer.publicKey());
  const created = await submit(signer, Operation.createCustomContract({
    address:owner, wasmHash:upload.value, constructorArgs:[owner.toScVal()]
  }));
  return { upload:upload.hash, deployment:created.hash, contract:created.value };
}
export function award(signer, contract, recipient, remember) {
  return submit(signer, new Contract(contract).call('award', address(recipient)), remember);
}
