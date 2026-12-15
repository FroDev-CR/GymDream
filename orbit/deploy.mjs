import { Keypair } from '@stellar/stellar-sdk';
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { configPath, deploy, fund, read, testnet } from './stellar.mjs';

await testnet();
mkdirSync(new URL('.',configPath), {recursive:true, mode:0o700});
if (!existsSync(configPath)) {
  writeFileSync(configPath, JSON.stringify({seed: Keypair.random().secret()}), {flag:'wx',mode:0o600});
}
const config = JSON.parse(readFileSync(configPath));
const signer = Keypair.fromSecret(config.seed);
const issuer = signer.publicKey();
if (!config.contract) {
  await fund(issuer);
  const deployment = await deploy(signer);
  Object.assign(config, deployment);
  writeFileSync(configPath, JSON.stringify(config), {mode:0o600});
}
if (await read(issuer,config.contract,'issuer') !== issuer) throw Error('Unexpected issuer');
console.log({issuer,contract:config.contract,upload:config.upload,deployment:config.deployment});
