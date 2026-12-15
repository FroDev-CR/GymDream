import {createHash, randomBytes} from 'node:crypto';
import {DatabaseSync} from 'node:sqlite';
import {Problem} from './sessions.mjs';

export const prizes = [10,6,4,3,2];
export const costs = [4,3,3,2,2];
const day = 86400000;
export function season(now) {
  const local = new Date(now-6*3600000);
  local.setUTCHours(0,0,0,0);
  const monday = local.getTime()-((local.getUTCDay()+6)%7)*day;
  return {id:new Date(monday).toISOString().slice(0,10),end:monday+7*day+6*3600000};
}
export function schedule(id) {
  const bytes = createHash('sha256').update('gymdream-v1:'+id).digest();
  return Array.from({length:7},(_,i)=>[0,1,2].map(j=>1+bytes[i*3+j]%5));
}

// The weekly challenge has its own budget. Only the investment choices cross
// the network. Neither career money, client totals nor an alleged score do.
export function evaluate(id,plan) {
  if (!Array.isArray(plan) || plan.length!==costs.length ||
      plan.some(n=>!Number.isInteger(n)||n<0||n>3)) throw new Problem(400,'plan');
  const spent = plan.reduce((sum,n,i)=>sum+n*costs[i],0);
  if (spent>20) throw new Problem(400,'budget');
  const rows = schedule(id);
  let served=0, demand=0, joy=0;
  for (const row of rows) {
    const visits = row.reduce((a,b)=>a+b);
    const completed = row.reduce((s,n,i)=>s+Math.min(n,plan[i]*2),0);
    const satisfaction = Math.min(100,70+plan[3]*6+plan[4]*5-Math.max(0,visits-7)*3);
    served += completed;
    demand += visits;
    joy += completed*satisfaction;
  }
  return {score:Math.round(10*joy/demand),served,demand,spent};
}
const rand = () => randomBytes(32).toString('hex');
const digest = token => createHash('sha256').update(token).digest('hex');
export function league(file, now=Date.now) {
  const db = new DatabaseSync(file);
  db.exec(`
    CREATE TABLE IF NOT EXISTS players (
      id TEXT PRIMARY KEY, credential TEXT UNIQUE, pub BLOB, counter INTEGER,
      repaired INTEGER DEFAULT 0, address TEXT UNIQUE);
    CREATE TABLE IF NOT EXISTS sessions (hash TEXT PRIMARY KEY, player TEXT, expiry INTEGER);
    CREATE TABLE IF NOT EXISTS results (
      season TEXT, player TEXT, score INTEGER, plan TEXT, achieved INTEGER,
      PRIMARY KEY(season,player));
    CREATE TABLE IF NOT EXISTS rewards (
      player TEXT, reward TEXT, amount INTEGER, hash TEXT, envelope TEXT, done INTEGER DEFAULT 0,
      PRIMARY KEY(player,reward));
  `);
  const get = (sql,...params)=>db.prepare(sql).get(...params);
  const run = (sql,...params)=>db.prepare(sql).run(...params);
  function session(id) {
    const token = rand();
    run('DELETE FROM sessions WHERE expiry<=?',now());
    run('INSERT INTO sessions VALUES(?,?,?)',digest(token),id,now()+30*day);
    return token;
  }
  function guest() {
    const id=rand();
    run('INSERT INTO players(id) VALUES(?)',id);
    return session(id);
  }
  function player(token) {
    if (!token || !/^[a-f0-9]{64}$/.test(token)) return;
    return get('SELECT p.* FROM players p JOIN sessions s ON s.player=p.id WHERE s.hash=? AND s.expiry>?',digest(token),now());
  }
  function board(id) {
    return db.prepare('SELECT * FROM results WHERE season=? ORDER BY score DESC, achieved, player').all(id);
  }
  function enter(p,id,plan) {
    if (id!==season(now()).id) throw new Problem(409,'season');
    const result = evaluate(id,plan);
    if (result.served===0) throw new Problem(400,'empty');
    run(`INSERT INTO results VALUES(?,?,?,?,?) ON CONFLICT(season,player) DO UPDATE
         SET score=excluded.score,plan=excluded.plan,achieved=excluded.achieved
         WHERE excluded.score>results.score`,id,p.id,result.score,JSON.stringify(plan),now());
    return result;
  }
  function link(p,credential,address) {
    if (p.credential || get('SELECT id FROM players WHERE credential=?',credential.id))
      throw new Problem(409,'linked');
    const changed=run('UPDATE players SET credential=?,pub=?,counter=?,address=? WHERE id=? AND credential IS NULL',
      credential.id,credential.publicKey,credential.counter,address,p.id);
    if (!changed.changes) throw new Problem(409,'linked');
    run('DELETE FROM sessions WHERE player=?',p.id);
    return session(p.id);
  }
  function recover(p,target,counter) {
    run('UPDATE players SET counter=? WHERE id=?',counter,target.id);
    if (!p.credential && p.id!==target.id) {
      const id=season(now()).id;
      const current=get('SELECT plan FROM results WHERE player=? AND season=?',p.id,id);
      if (current) enter(target,id,JSON.parse(current.plan));
      if (p.repaired) repair(target);
      run('DELETE FROM results WHERE player=? AND season=?',p.id,id);
      run('DELETE FROM sessions WHERE player=?',p.id);
    }
    return session(target.id);
  }
  function repair(p) { run('UPDATE players SET repaired=1 WHERE id=?',p.id); }
  function awards(p) {
    if (!p.credential) return [];
    const list=[];
    if (p.repaired && get('SELECT 1 FROM results WHERE player=? AND score>=500',p.id))
      list.push({key:'first',amount:1});
    const past=db.prepare('SELECT season FROM results WHERE player=? AND season<? ORDER BY season DESC')
      .all(p.id,season(now()).id);
    for (const {season:id} of past) {
      const rank=board(id).findIndex(r=>r.player===p.id);
      if (rank>=0 && rank<5) list.push({key:id,amount:prizes[rank],rank:rank+1});
    }
    return list.map(item=>({...item,hash:get('SELECT hash FROM rewards WHERE player=? AND reward=? AND done=1',p.id,item.key)?.hash}));
  }
  function status(p) {
    const week=season(now());
    const results=board(week.id);
    const index=results.findIndex(r=>r.player===p.id);
    const own=results[index];
    const entry=(r,i)=>({rank:i+1,score:r.score,mine:r.player===p.id,
      club:'Club '+digest(r.player).slice(0,5).toUpperCase()});
    return {week,rows:schedule(week.id),costs,prizes,top:results.slice(0,5).map(entry),
      mine:own?{...entry(own,index),plan:JSON.parse(own.plan)}:null,linked:!!p.credential,
      repaired:!!p.repaired,address:p.address,awards:awards(p),
      badge:get("SELECT hash FROM rewards WHERE player=? AND reward='badge' AND done=1",p.id)?.hash};
  }
  return {db,guest,session,player,enter,repair,link,recover,status,awards,
    credential:id=>get('SELECT * FROM players WHERE credential=?',id)};
}
