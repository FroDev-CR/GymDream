import {randomBytes,generateKeyPairSync,createHash,sign} from 'node:crypto';
import {isoCBOR} from '@simplewebauthn/server/helpers';

// Software authenticator for testing only. Generates actual ES256 signatures.
const hash=b=>createHash('sha256').update(b).digest();
export function authenticator() {
  const pair=generateKeyPairSync('ec',{namedCurve:'prime256v1'});
  const {x,y}=pair.publicKey.export({format:'jwk'});
  const cose=isoCBOR.encode(new Map([[1,2],[3,-7],[-1,1],[-2,Buffer.from(x,'base64url')],[-3,Buffer.from(y,'base64url')]]));
  const id=randomBytes(32);
  const encode=b=>Buffer.from(b).toString('base64url');
  return (options,create,site="http://localhost:8787")=>{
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
