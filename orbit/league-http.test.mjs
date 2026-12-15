import assert from 'node:assert/strict';
import {spawn} from 'node:child_process';
import test from 'node:test';
import {once} from 'node:events';
import {authenticator} from './authenticator.fixture.mjs';

// Separate process, in-memory database, no payout requests for eligible users.
test('league HTTP routes, cookies and passkey recovery', {timeout:45000}, async t=>{
  const port=18787;
  const origin='http://localhost:'+port;
  const child=spawn(process.execPath,['server.mjs','--ephemeral'],{
    cwd:import.meta.dirname,env:{...process.env,ORBIT_PORT:String(port)},windowsHide:true
  });
  t.after(()=>child.kill());
  await Promise.race([once(child.stdout,'data'),once(child,'exit').then(()=>{throw Error('Local server unavailable');})]);
  const home=await (await fetch(origin)).text();
  for(const path of ['/taller','/jugar','/liga']) assert.ok(home.includes('href="'+path+'"'));
  assert.doesNotMatch(home,/index.js|auth-config.js|{{HASH}}/);
  assert.equal((await fetch(origin+'/gym.png')).status,200);
  assert.equal((await fetch(origin+'/demo.mp4')).headers.get('content-type'),'video/mp4');
  assert.match(await (await fetch(origin+'/liga')).text(),/league-ui.js/);
  const page=await (await fetch(origin+'/jugar')).text();
  assert.match(page,/league-ui.js/);
  assert.doesNotMatch(page,/auth-config.js/);
  assert.match(await (await fetch(origin+'/taller')).text(),/bridge.js/);
  let cookie='';
  async function api(method,data={},status=200){
    const result=await fetch(origin+'/league/'+method,{method:'POST',body:JSON.stringify(data),
      headers:{Origin:origin,'Content-Type':'application/json',Cookie:cookie}});
    assert.equal(result.status,status,method);
    if(result.headers.has('set-cookie'))cookie=result.headers.get('set-cookie').split(';')[0];
    return result.json();
  }
  const guest=await api('status');
  await api('claim',{key:'first'},403);
  const submission=await api('enter',{week:guest.week.id,plan:[2,2,2,0,0],score:99999});
  assert.ok(submission.mine.score>0 && submission.mine.score<=1000);
  await api('repair');
  const device=authenticator();
  async function sign(mode){
    const options=await api('options',{mode});
    return api('link',{mode,response:device(options,mode==='create',origin)});
  }
  const profile=await sign('create');
  assert.equal(profile.linked,true);
  assert.equal(profile.repaired,true);
  await api('claim',{key:guest.week.id},409);
  cookie='';
  assert.equal((await api('status')).linked,false);
  const restored=await sign('recover');
  assert.equal(restored.address,profile.address);
  assert.equal(restored.mine.score,submission.mine.score);
  assert.equal(restored.repaired,true);
});
