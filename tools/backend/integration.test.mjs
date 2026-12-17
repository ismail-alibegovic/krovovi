import { test, after } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { Pool } from 'pg';
import { createHandler } from '../../supabase/functions/krovovi/service.mjs';

const pool = new Pool({max:12});
const A = '10000000-0000-4000-8000-000000000001';
const B = '10000000-0000-4000-8000-000000000002';
const token = id => `local-QA-mock-session-${id}`;
const sig = {
  k4_config:[],
  k4_rate:['p_user','p_action'],
  k4_ticket:['p_user','p_request','p_mode','p_city'],
  k4_read_ticket:['p_user','p_ticket'],
  k4_commit:['p_user','p_ticket','p_digest','p_points','p_roofs','p_perfects','p_complete','p_last_ms'],
  k4_board:['p_user','p_board','p_period','p_city','p_limit','p_after_points','p_after_owner'],
  k4_backup:['p_user','p_revision','p_payload','p_digest'],
  k4_profile:['p_user','p_alias'],
  k4_inventory:['p_user','p_item'],
};
export async function rpc(name,args) {
  assert(Object.hasOwn(sig,name));
  const values=sig[name].map(k=>k==='p_payload' && args[k]!==null?JSON.stringify(args[k]):args[k]);
  const c=await pool.connect();
  try {
    await c.query('begin');
    await c.query('set local role service_role');
    const r=await c.query(`select public.${name}(${values.map((_,i)=>'$'+(i+1)).join(',')}) as v`,values);
    await c.query('commit');
    return r.rows[0].v;
  } catch(e) { await c.query('rollback'); throw e; }
  finally { c.release(); }
}
const handler=createHandler({
  origins:['http://localhost:8080'], rpc,
  authenticate: v => [A,B].find(id=>v===token(id)) || null,
  verify: async payload => {
    const r=await fetch((process.env.K4_VERIFIER_URL||'http://127.0.0.1:8784')+'/v1/verify',{method:'POST',headers:{
      'content-type':'application/json',authorization:'Bearer '+process.env.KROVOVI_VERIFIER_SECRET,
    },body:JSON.stringify(payload)});
    if(!r.ok)throw Error('verifier');
    return r.json();
  },
});
const hit=async(action,body={},id=A,origin='http://localhost:8080')=>{
  const r=await handler(new Request('http://localhost/krovovi/'+action,{method:'POST',
    headers:{'content-type':'application/json',Authorization:'Bearer '+token(id),Origin:origin},body:JSON.stringify(body)}));
  return {status:r.status,body:await r.json()};
};
const ticket=async(mode='endless',id=A,request_id=randomUUID(),city='sarajevo')=>hit('ticket',{mode,city,request_id},id);
const sql=(s,p)=>pool.query(s,p);
after(()=>pool.end());

test('real PostgreSQL migration, auth boundary, verified replays and transactional balance',async()=>{
  await sql('update k4.flags set ranked=false,cloud=false');
  assert.equal((await ticket()).status,403);
  assert.equal((await hit('backup')).status,403);
  await sql('update k4.flags set ranked=true,cloud=true');

  assert.equal((await hit('config',{},'unknown')).status,401);
  assert.equal((await hit('config',{},A,'https://example.invalid')).status,403);
  const config=await hit('config');
  assert.equal(config.status,200);
  assert.equal(config.body.flags.ads,false);
  assert.equal(config.body.flags.purchases,false);
  assert.equal(config.body.daily.target,12);
  assert.equal(config.body.weekly.target,10);
  assert.notEqual(config.body.daily.seed,config.body.weekly.seed);

  for(const [role,query] of [
    ['anon','select * from k4.backups'],
    ['authenticated',`select public.k4_read_ticket('${A}',gen_random_uuid())`],
    ['authenticated','update k4.wallets set coins=500'],
    ['authenticated','select * from k4.bests'],
  ]){
    const c=await pool.connect();
    try {
      await c.query('begin');await c.query('set local role '+role);
      await assert.rejects(c.query(query),{code:'42501'});
    } finally {await c.query('rollback');c.release();}
  }

  const req=randomUUID(), issued=await ticket('endless',A,req);
  assert.equal(issued.status,200);
  assert.equal((await ticket('endless',A,req)).body.id,issued.body.id);
  assert.equal((await hit('ticket',{mode:'daily',city:'sarajevo',request_id:randomUUID(),device_time:123})).status,400);
  assert.equal((await ticket('daily',A,req)).status,409);
  assert.equal((await ticket('endless',A,randomUUID(),'istanbul')).status,403);
  assert.equal((await hit('submit',{ticket:issued.body.id,ruleset:1,inputs:[[0,0]],score:999},A)).status,400);
  assert.equal((await hit('submit',{ticket:issued.body.id,ruleset:1,inputs:[[0,0]],seed:17},A)).status,400);
  assert.equal((await hit('submit',{ticket:issued.body.id,ruleset:1,inputs:[[0,0]]},B)).status,404);
  assert.equal((await hit('submit',{ticket:issued.body.id,ruleset:2,inputs:[[0,0]]})).status,400);
  assert.equal((await hit('submit',{ticket:issued.body.id,ruleset:1,inputs:[[30,0]]})).status,422);
  assert.equal((await hit('submit',{ticket:issued.body.id,ruleset:1,inputs:[[0,1200000]]})).status,422);
  assert.equal((await hit('submit',{ticket:issued.body.id,ruleset:1,inputs:[[0,0],[3000,3001]]})).status,422);
  // One real Godot outcome; concurrent HTTP submissions settle one row.
  const same={ticket:issued.body.id,ruleset:1,inputs:[[0,0]]};
  const down=createHandler({rpc,authenticate:()=>A,verify:()=>{throw new Error('offline fixture');}});
  const interrupted=await down(new Request('http://test/krovovi/submit',{method:'POST',headers:{
    'content-type':'application/json',authorization:'Bearer '+token(A)},body:JSON.stringify(same)}));
  assert.equal(interrupted.status,503);
  assert.equal(Number((await sql('select count(*) from k4.results where ticket=$1',[issued.body.id])).rows[0].count),0);
  const dupe=await Promise.all([hit('submit',same),hit('submit',same)]);
  assert(dupe.every(r=>r.status===200&&r.body.points===0&&r.body.assisted===false));
  assert.equal(Number((await sql('select count(*) from k4.results where ticket=$1',[issued.body.id])).rows[0].count),1);
  assert.equal((await hit('submit',{...same,inputs:[[0,1]]})).status,409);

  // Simulate a fully verified worker's compact proof to stress DB atomic settlement.
  const one=(await ticket('daily')).body, two=(await ticket('daily')).body;
  const legit=async (id,serial)=>rpc('k4_commit',{p_user:A,p_ticket:id,p_digest:serial.repeat(64),p_points:36,p_roofs:12,p_perfects:12,p_complete:true,p_last_ms:0});
  const scored=await Promise.all([legit(one.id,'a'),legit(two.id,'b')]);
  assert(scored.every(r=>r.points===36));
  assert.equal((await hit('inventory')).body.coins,20);
  const purchases=await Promise.all([hit('inventory',{item:'cat:orange'}),hit('inventory',{item:'cat:orange'})]);
  assert(purchases.every(r=>r.body.coins===2&&r.body.owned.length===1));
  const board=await hit('board',{board:'daily',period:config.body.daily.period,city:'all',limit:1});
  assert.equal(board.body.my_rank,1);
  assert.equal(board.body.items.length,1);
  assert.equal(board.body.items[0].you,true);
  assert.notEqual(board.body.next[1],A);
  assert.equal((await hit('board',{board:'daily',period:config.body.daily.period,city:'all',cursor:board.body.next})).body.items.length,0);
  assert.equal((await hit('board',{board:'daily',period:config.body.daily.period,city:'all'},B)).body.my_rank,null);

  // Cloud snapshot is private and does not issue currency/inventory or scores.
  const snap={format:1,collection:{coins:9999999,owned:['all']},scores:{best_score:999}};
  const concurrent=await Promise.all([hit('backup',{revision:0,payload:snap}),hit('backup',{revision:0,payload:{...snap,scores:{best_score:100}}})]);
  assert.deepEqual(concurrent.map(v=>v.status).sort(),[200,409]);
  const saved=(await hit('backup')).body;
  assert.equal(saved.revision,1);
  assert.equal((await hit('backup',{},B)).body.revision,0);
  assert.equal((await hit('inventory')).body.coins,2);
  assert.equal((await hit('backup',{revision:0,payload:saved.payload})).body.duplicate,true);

  const actual=(await ticket('daily',B)).body;
  await sql("update k4.tickets set issued_at=now()-interval '32 seconds' where id=$1",[actual.id]);
  const fixture=execFileSync('godot',['--headless','--path',fileURLToPath(new URL('../../',import.meta.url)),'--script','res://tools/backend/replay_fixture.gd','--',String(actual.seed)],{encoding:'utf8'});
  const inputs=JSON.parse(fixture.split('\n').find(l=>l.startsWith('K4_FIXTURE:')).slice(11));
  const complete=await hit('submit',{ticket:actual.id,ruleset:1,inputs},B);
  assert.equal(complete.status,200,JSON.stringify(complete.body));
  assert.equal(complete.body.points,36);
  assert.equal(complete.body.roofs,12);
  assert.equal((await hit('inventory',{},B)).body.coins,20);

  const expired=(await ticket('daily',B)).body;
  await sql("update k4.tickets set issued_at=now()-interval '90 seconds', expires_at=now()-interval '1 second' where id=$1",[expired.id]);
  assert.equal((await hit('submit',{ticket:expired.id,ruleset:1,inputs:[[0,0]]},B)).status,410);
  const tries=await Promise.all(Array.from({length:10},()=>hit('profile',{alias:'QA Roofer'},B)));
  assert.equal(tries.filter(r=>r.status===429).length,4);
});
