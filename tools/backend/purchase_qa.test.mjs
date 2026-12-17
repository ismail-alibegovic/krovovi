import {test} from 'node:test';
import assert from 'node:assert/strict';
import {randomBytes} from 'node:crypto';
import {Pool} from 'pg';

const A='10000000-0000-4000-8000-000000000001';
const B='10000000-0000-4000-8000-000000000002';
test('sandbox-only purchase verification boundary, refund tombstones, ownership and restore', async () => {
 const pool=new Pool({max:10});
 const run=async(role,q,v=[])=>{
  const conn=await pool.connect();
  try {
   await conn.query('begin');
   if(role)await conn.query('set local role '+role);
   const result=await conn.query(q,v);
   await conn.query('commit');
   return result.rows[0]?.out;
  }catch(e){await conn.query('rollback');throw e;}finally{conn.release();}
 };
 const ref=randomBytes(16).toString('hex'), ref2=randomBytes(16).toString('hex');
 const receipt=(id,kind,owner=A,product='city_pack',role='service_role')=>
  run(role,'select public.k5_purchase_qa($1,$2,$3,$4,$5) as out',[owner,'apple_test',id,product,kind]);
 const restore=owner=>run('service_role','select public.k5_restore_qa($1) as out',[owner]);
 try {
  await run(null,'update k4.ad_qa_flags set enabled=false');
  assert.equal((await receipt(ref,'verified')).error,'disabled');
  await run(null,'delete from k4.ad_qa_flags');
  assert.equal((await receipt(ref,'verified')).error,'disabled');
  assert.equal((await restore(A)).error,'disabled');
  await run(null,'insert into k4.ad_qa_flags(enabled) values(true)');
  await assert.rejects(receipt(ref,'verified',A,'city_pack','authenticated'),{code:'42501'});
  await assert.rejects(run('anon','select * from k4.purchase_qa'),{code:'42501'});
  const batch=await Promise.all(Array.from({length:6},()=>receipt(ref,'verified')));
  assert.equal(batch.filter(x=>x.changed).length,1);
  assert(batch.every(x=>x.active && x.test_only));
  assert.equal((await receipt(ref,'verified',B)).error,'reference_conflict');
  assert.equal((await receipt(ref,'verified',A,'theme_pack')).error,'reference_conflict');
  assert.deepEqual((await restore(A)).entitlements,['city_pack']);
  assert.deepEqual((await restore(B)).entitlements,[]);
  assert.equal((await receipt(ref,'refunded')).changed,true);
  assert.equal((await receipt(ref,'verified')).active,false);
  assert.deepEqual((await restore(A)).entitlements,[]);
  assert.equal((await receipt(ref2,'refunded',A,'cosmetic_pack')).active,false);
  assert.equal((await receipt(ref2,'verified',A,'cosmetic_pack')).changed,false);
  assert.deepEqual((await restore(A)).entitlements,[]);
  assert.equal((await receipt('INVALID','verified')).error,'invalid');
 } finally {await pool.end();}
});
