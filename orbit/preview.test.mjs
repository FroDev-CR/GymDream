import assert from 'node:assert/strict';
import {DatabaseSync} from 'node:sqlite';
import test from 'node:test';
import {endpoint,previewLimits} from './preview.mjs';

test('local by default, single pinned TLS origin in a preview',()=>{
  assert.equal(endpoint(8787).bind,'127.0.0.1');
  assert.deepEqual(endpoint(8787,'https://demo.example.org').hosts,['demo.example.org']);
  assert.deepEqual(endpoint(8787,'https://demo.example.org:10000').hosts,['demo.example.org:10000']);
  for (const bad of ['http://demo.example.org','https://admin@demo.example.org',
    'https://demo.example.org/path','https://demo.example.org:8123/','https://demo.example.org?x'])
    assert.throws(()=>endpoint(8787,bad));
});

test('preview caps anonymous traffic and persists shared claim allowance',()=>{
  let time=0;
  const db=new DatabaseSync(':memory:');
  const limit=previewLimits(db,()=>time);
  for(let i=0;i<40;i++) limit('new-guest',String(i));
  assert.throws(()=>limit('api/session','new'),{status:429});
  for(let i=0;i<80;i++) limit('league/status','one');
  assert.throws(()=>limit('league/options','one'),{status:429});
  for(let m=0;m<20;m++){
    time+=60000;
    for(let i=0;i<6;i++) limit(i%2?'league-award':'workshop-award');
    assert.throws(()=>limit('workshop-award'),{status:429});
  }
  const restarted=previewLimits(db,()=>time);
  assert.throws(()=>restarted('league-award'),{status:429});
  time+=86400000;
  restarted('league-award');
  db.close();
});
