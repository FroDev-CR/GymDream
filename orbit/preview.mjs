import {Problem} from './sessions.mjs';

// One isolated instance behind a dedicated HTTPS tunnel. Never infer the
// WebAuthn relying party or a redirect from client-supplied forwarding headers.
export function endpoint(port, origin) {
  if (!origin) {
    const domain='localhost:'+port;
    return {domain,local:'http://'+domain,hosts:[domain,'127.0.0.1:'+port],bind:'127.0.0.1'};
  }
  const url=new URL(origin);
  if (url.protocol!=='https:' || origin!==url.origin ||
      !/^[a-z0-9.-]+\.[a-z]{2,}$/.test(url.hostname)) throw Error('Invalid ORBIT_PUBLIC_ORIGIN');
  return {domain:url.host,local:origin,hosts:[url.host],bind:'0.0.0.0'};
}

// Anonymous global limits also apply if the tunnel drops client address headers.
// Only aggregate claim counts persist. No IPs or account ids in this table.
export function previewLimits(db, now=Date.now) {
  let minute=-1, posts=0, guests=0, claims=0;
  const clients=new Map();
  db.exec('CREATE TABLE IF NOT EXISTS preview_quota(day INTEGER PRIMARY KEY, attempts INTEGER)');
  const reserve=db.prepare(`INSERT INTO preview_quota VALUES(?,1)
    ON CONFLICT(day) DO UPDATE SET attempts=attempts+1 WHERE attempts<120`);
  return (path,client)=>{
    const time=now(), bucket=Math.floor(time/60000);
    if (minute!==bucket) {
      minute=bucket;
      posts=guests=claims=0;
      clients.clear();
    }
    if (path==='workshop-award'||path==='league-award') {
      if (++claims>6 || !reserve.run(Math.floor(time/86400000)).changes)
        throw new Problem(429,'busy');
      return;
    }
    if (++posts>360) throw new Problem(429,'busy');
    const count=1+(clients.get(client)||0);
    clients.set(client,count);
    if (count>80) throw new Problem(429,'busy');
    if ((path==='api/session'||path==='new-guest') && ++guests>40)
      throw new Problem(429,'busy');
  };
}
