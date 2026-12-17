import {test,after} from "node:test";
import assert from "node:assert/strict";
import {generateKeyPairSync,sign,randomUUID} from "node:crypto";
import {Pool} from "pg";
import {makeAdSandbox} from "../../supabase/functions/krovovi/ad_sandbox.mjs";

const pool=new Pool();
const a="10000000-0000-4000-8000-000000000001",b="10000000-0000-4000-8000-000000000002";
const unit="5224354917", names={
 k5_reserve:["p_owner","p_request","p_slot","p_unit"],
 k5_accept:["p_nonce","p_receipt","p_unit","p_event_ms"],
};
const rpc=async(fn,args)=>{
 if(!Object.hasOwn(names,fn))throw Error("unexpected fn");
 const db=await pool.connect();
 try{
  await db.query("begin");await db.query("set local role service_role");
  const p=names[fn].map(k=>args[k]),params=p.map((_,i)=>"$"+(i+1)).join(",");
  const result=await db.query(`select public.${fn}(${params}) as result`,p);
  await db.query("commit");return result.rows[0].result;
 }catch(e){await db.query("rollback");throw e;}finally{db.release();}
};
after(()=>pool.end());
test("sandbox SSV is signed, default off, atomic and never credits the wallet",async()=>{
 const keys=generateKeyPairSync("ec",{namedCurve:"prime256v1"});
 const trustedKeys={5:keys.publicKey.export({format:"der",type:"spki"}).toString("base64")};
 const lab=makeAdSandbox({enabled:true,rpc,trustedKeys});
 const off=makeAdSandbox({rpc,trustedKeys});
 const req=randomUUID();
 assert.equal((await off.reserve(a,req,"revive",unit)).error,"disabled");
 assert.equal((await lab.reserve(a,req,"revive",unit)).error,"disabled");
 await pool.query("delete from k4.ad_qa_flags");
 assert.equal((await lab.reserve(a,req,"revive",unit)).error,"disabled");
 await pool.query("insert into k4.ad_qa_flags(enabled) values(true)");
 assert.equal((await rpc("k5_reserve",{p_owner:a,p_request:req,p_slot:null,p_unit:unit})).error,"invalid");
 const first=await lab.reserve(a,req,"revive",unit);
 assert.equal((await lab.reserve(a,req,"revive",unit)).nonce,first.nonce);
 assert.equal((await lab.reserve(a,req,"cosmetic",unit)).error,"idempotency_conflict");
 assert.equal((await lab.reserve(a,randomUUID(),"revive","99999")).error,"invalid");
 const second=await lab.reserve(b,randomUUID(),"revive",unit);
 const tx="0907ac9455a7a624fa992f9d58df17f4";
 const callback=(nonce,id=tx,at=Date.now())=>{
  const query=`ad_unit=${unit}&custom_data=${nonce}&reward_amount=1&reward_item=krovovi_test&timestamp=${at}&transaction_id=${id}`;
  return "https://local.invalid/test?"+query+"&signature="+sign("sha256",Buffer.from(query),keys.privateKey).toString("base64url")+"&key_id=5";
 };
 const url=callback(first.nonce);
 assert.equal((await off.accept(url)).error,"disabled");
 assert.equal((await lab.accept(url.replace("reward_item=krovovi_test","reward_item=coins"))).error,"unverified");
 const two=await Promise.all([lab.accept(url),lab.accept(url)]);
 assert(two.every(x=>x.accepted&&x.test_only));
 assert.equal(two.filter(x=>x.duplicate===false).length,1);
 assert.equal((await lab.accept(callback(second.nonce))).error,"receipt_reused");
 assert.equal((await lab.accept(callback(second.nonce,tx.toUpperCase()))).error,"receipt_reused");
 assert.equal((await rpc("k5_accept",{p_nonce:second.nonce,p_receipt:null,p_unit:unit,p_event_ms:Date.now()})).error,"invalid");
 assert.equal((await lab.accept(callback(first.nonce,"b".repeat(32)))).error,"already_consumed");
 assert.equal((await lab.accept(callback(second.nonce,"c".repeat(32),Date.now()-500000))).error,"unverified");
 assert.equal(Number((await pool.query("select count(*) from k4.commerce_events")).rows[0].count),1);
 assert.equal(Number((await pool.query("select count(*) from k4.ledger where delta=0 and namespace='rewarded_test'")).rows[0].count),1);
 assert.equal(Number((await pool.query("select count(*) from k4.wallets")).rows[0].count),0);
 const client=await pool.connect();
 try{
  await client.query("begin");
  await client.query("set local role authenticated");
  await assert.rejects(client.query("select public.k5_accept($1,$2,$3,$4)",[first.nonce,tx,unit,Date.now()]),{code:"42501"});
 }finally{await client.query("rollback");client.release();}
});
