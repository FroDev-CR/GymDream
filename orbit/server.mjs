import http from 'node:http';
import {readFileSync,createReadStream} from 'node:fs';
import {fileURLToPath} from 'node:url';
import {sessions, Problem} from './sessions.mjs';
import {issuer} from './issuer.mjs';
import {localConfig,read,testnet} from './stellar.mjs';

const cfg = localConfig();
await testnet();
const source = cfg.signer.publicKey();
if (await read(source,cfg.contract,'issuer') !== source) throw Error('Issuer mismatch');
const handle = sessions(issuer(cfg));
const web = new URL('../build/web/',import.meta.url);
const port = Number(process.env.ORBIT_PORT || 8787);
const host = '127.0.0.1:' + port;
const origin = 'http://' + host;
const html = readFileSync(new URL('index.html',web),'utf8');
if (!html.includes('<script src="auth-config.js"></script><script src="gym-auth.js"></script>')) throw Error('Unexpected export');
const jury = html.replace('lang="en"', 'lang="es"').replace('<script src="auth-config.js"></script><script src="gym-auth.js"></script>',
  '<link rel="stylesheet" href="orbit.css"><script defer src="bridge.js"></script>');
const assets = new Map([
  ['bridge.js','text/javascript'], ['orbit.css','text/css'], ['index.js','text/javascript'],
  ['index.wasm','application/wasm'], ['index.png','image/png'], ['index.pck','application/octet-stream'],
  ['index.audio.position.worklet.js','text/javascript'],['index.audio.worklet.js','text/javascript'],
  ['outfit.ttf','font/ttf']
]);
http.createServer(async (req,res) => {
  res.setHeader('Cache-Control','no-store');
  res.setHeader('X-Frame-Options','DENY');
  res.setHeader('X-Content-Type-Options','nosniff');
  res.setHeader('Referrer-Policy','no-referrer');
  const json = (status, value) => {
    res.writeHead(status,{'Content-Type':'application/json'});
    res.end(JSON.stringify(value));
  };
  try {
    if (req.headers.host !== host) throw new Problem(403,'host');
    const path = new URL(req.url, origin).pathname.slice(1);
    if (req.method === 'POST' && path.startsWith('api/')) {
      if (req.headers.origin !== origin || req.headers['content-type'] !== 'application/json')
        throw new Problem(403,'origin');
      const size = Number(req.headers['content-length']);
      if (!size || size>512) throw new Problem(400,'size');
      let raw = '';
      for await (const data of req) raw += data;
      let body;
      try { body = JSON.parse(raw); } catch { throw new Problem(400,'json'); }
      const result = await handle(path.slice(4),body?.token,body?.player);
      return json(200,result);
    }
    if (req.method !== 'GET') throw new Problem(405,'method');
    if (path === '' || path === 'index.html') {
      res.writeHead(200,{'Content-Type':'text/html; charset=utf-8'});
      return res.end(jury);
    }
    if (!assets.has(path)) throw new Problem(404,'unknown');
    const file = path === 'outfit.ttf' ? new URL('../game/assets/fonts/Outfit.ttf',import.meta.url)
      : new URL(path,['bridge.js','orbit.css'].includes(path) ? import.meta.url : web);
    res.setHeader('Content-Type',assets.get(path));
    createReadStream(fileURLToPath(file)).on('error',()=>res.destroy()).pipe(res);
  } catch (err) {
    if (err instanceof Problem) return json(err.status,{error:err.message});
    console.warn('Testnet request failed. Retry in the same session.',err.name);
    json(503,{error:'retry'});
  }
}).listen(port,'127.0.0.1',()=>console.log('GymDream · Stellar testnet · '+origin));
