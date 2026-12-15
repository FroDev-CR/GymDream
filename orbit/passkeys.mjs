import {generateRegistrationOptions, generateAuthenticationOptions,
  verifyRegistrationResponse, verifyAuthenticationResponse} from '@simplewebauthn/server';
import {createHmac} from 'node:crypto';
import {Keypair} from '@stellar/stellar-sdk';
import {Problem} from './sessions.mjs';

// A passkey authenticates this local profile. Stellar accounts are custodial
// demo accounts, deterministically derived by the isolated testnet issuer.
export function passkeys(store, cfg, origin) {
  const rpID = new URL(origin).hostname;
  const pending = new Map();
  return async function passkey(p, action, body) {
    const create = body.mode==='create';
    if (!['create','recover'].includes(body.mode)) throw new Problem(400,'mode');
    if (action==='options') {
      for (const [key,value] of pending) if (value.until<Date.now()) pending.delete(key);
      if (create && p.credential) throw new Problem(409,'linked');
      const options = create ? await generateRegistrationOptions({
        rpName:'GymDream League',rpID,userName:'Club '+p.id.slice(0,8),
        userID:Buffer.from(p.id,'hex'),supportedAlgorithmIDs:[-7,-257],
        authenticatorSelection:{residentKey:'required',userVerification:'required'}
      }) : await generateAuthenticationOptions({rpID,userVerification:'required'});
      pending.set(p.id,{challenge:options.challenge,mode:body.mode,until:Date.now()+90000});
      return options;
    }
    const ticket=pending.get(p.id);
    pending.delete(p.id);
    if (!ticket || ticket.mode!==body.mode || ticket.until<Date.now()) throw new Problem(403,'challenge');
    const request={expectedOrigin:origin,expectedRPID:rpID,expectedChallenge:ticket.challenge,
      requireUserVerification:true,response:body.response};
    try {
      if (create) {
        const result=await verifyRegistrationResponse(request);
        if (!result.verified) throw Error();
        const key=createHmac('sha256',cfg.signer.rawSecretKey()).update('league-v1:'+p.id).digest();
        return store.link(p,result.registrationInfo.credential,Keypair.fromRawEd25519Seed(key).publicKey());
      }
      const owner=store.credential(body.response.id);
      if (!owner) throw Error();
      const result=await verifyAuthenticationResponse({...request,credential:{
        id:owner.credential,publicKey:owner.pub,counter:owner.counter}});
      if (!result.verified) throw Error();
      return store.recover(p,owner,result.authenticationInfo.newCounter);
    } catch { throw new Problem(403,'passkey'); }
  };
}
