import {endpoint,previewLimits} from './preview.mjs';
import {league} from './league.mjs';
import {passkeys} from './passkeys.mjs';
import {rewards,serial} from './rewards.mjs';
import receipt from './receipt.json' with {type:'json'};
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
const queue = serial();
const issue = issuer(cfg);
const handle = sessions(s=>{
  limit('workshop-award');
  return queue(()=>issue(s));
});
const store = league(process.argv.includes('--ephemeral') ? ':memory:' : new URL('../.orbit/league-'+source+'.sqlite',import.meta.url));
const pay = rewards(store,cfg,queue,undefined,()=>limit('league-award'));
const web = new URL('../build/web/',import.meta.url);
const port = Number(process.env.ORBIT_PORT || 8787);
const preview=process.env.ORBIT_PUBLIC_ORIGIN;
const {domain,local,hosts,bind}=endpoint(port,preview);
const limit=preview ? previewLimits(store.db) : ()=>{};
const identify = passkeys(store,cfg,local);
const cookie = (preview?'__Secure-':'')+'gd_league_'+port;
const html = readFileSync(new URL('index.html',web),'utf8');
if (!html.includes('<script src="auth-config.js"></script><script src="gym-auth.js"></script>')) throw Error('Unexpected export');
const jury = html.replace('lang="en"', 'lang="es"').replace('<script src="auth-config.js"></script><script src="gym-auth.js"></script>',
  '<link rel="stylesheet" href="orbit.css"><script defer src="bridge.js"></script>');
const game = jury.replace('orbit.css','league.css').replace('bridge.js','league-ui.js');
const home=readFileSync(new URL('home.html',import.meta.url),'utf8')
  .replace('{{HASH}}',receipt.hash).replace('{{LEDGER}}',String(receipt.ledger));
const assets = new Map([
  ['demo.mp4','video/mp4'],['home.css','text/css'],['gym.png','image/png'],
  ['league.css','text/css'],['league-ui.js','text/javascript'],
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
    if (!hosts.includes(req.headers.host)) throw new Problem(403,'host');
    const path = new URL(req.url, local).pathname.slice(1);
    const client=req.headers['cf-connecting-ip'] || req.socket.remoteAddress;
    if (req.method==='POST') {
      if (req.headers.origin!==(preview || 'http://'+req.headers.host) ||
          req.headers['content-type']!=='application/json') throw new Problem(403,'origin');
      limit(path==='api/session'?'api/session':'request',client);
    }
    if (req.method === 'POST' && path.startsWith('league/')) {
      if (req.headers.host!==domain)
        throw new Problem(403,'origin');
      const size=Number(req.headers['content-length']);
      if (!size || size>32768) throw new Problem(400,'size');
      let raw='';
      for await (const chunk of req) raw+=chunk;
      let body;
      try {body=JSON.parse(raw);} catch {throw new Problem(400,'body');}
      if (!body || typeof body!=='object') throw new Problem(400,'body');
      const action=path.slice(7);
      const setToken=token=> {
        res.setHeader('Set-Cookie',cookie+'='+token+'; HttpOnly; SameSite=Strict; Path=/league; Max-Age=2592000'+(preview?'; Secure':''));
        return store.player(token);
      };
      const token=req.headers.cookie?.split('; ').find(c=>c.startsWith(cookie+'='))?.slice(cookie.length+1);
      let p=store.player(token);
      if (!p && action==='status') {
        limit('new-guest',client);
        p=setToken(store.guest());
      }
      if (!p) throw new Problem(403,'expired');
      if (action==='options') return json(200,await identify(p,action,body));
      if (action==='link') p=setToken(await identify(p,action,body));
      else if (action==='enter') {
        const trial=store.enter(p,body.week,body.plan);
        return json(200,{...store.status(p),trial});
      } else if (action==='repair') {
        store.repair(p);
        p=store.player(token);
      } else if (action==='claim') {
        await pay(p,body.key);
      } else if (action!=='status') throw new Problem(404,'unknown');
      return json(200,store.status(p));
    }
    if (req.method === 'POST' && path.startsWith('api/')) {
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
    if (['','index.html','jugar','liga','taller'].includes(path)) {
      if (req.headers.host!==domain && path!=='taller') {
        res.writeHead(302,{Location:local+'/'+path});
        return res.end();
      }
      res.writeHead(200,{'Content-Type':'text/html; charset=utf-8'});
      return res.end(path==='taller'?jury:['jugar','liga'].includes(path)?game:home);
    }
    if (!assets.has(path)) throw new Problem(404,'unknown');
    const file = path === 'demo.mp4' ? new URL('../docs/demo/GymDream-Full-Orbit.mp4',import.meta.url)
      : path === 'gym.png' ? new URL('../docs/screens/guided-gym.png',import.meta.url)
      : path === 'outfit.ttf' ? new URL('../game/assets/fonts/Outfit.ttf',import.meta.url)
      : new URL(path,['bridge.js','orbit.css','league.css','league-ui.js','home.css'].includes(path) ? import.meta.url : web);
    res.setHeader('Content-Type',assets.get(path));
    createReadStream(fileURLToPath(file)).on('error',()=>res.destroy()).pipe(res);
  } catch (err) {
    if (err instanceof Problem) return json(err.status,{error:err.message});
    console.warn('Testnet request failed. Retry in the same session.',err.name);
    json(503,{error:'retry'});
  }
}).listen(port,bind,()=>console.log('GymDream · Stellar testnet · '+local));
