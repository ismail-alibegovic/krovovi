import { Pool } from 'pg';
import { performance } from 'node:perf_hooks';
const pool=new Pool({max:16});
const n=Number(process.env.K4_LOAD||1500);
const user='10000000-0000-4000-8000-000000000001';
const samples=[];
const start=performance.now();
await Promise.all(Array.from({length:16},(_,i)=>(async()=>{
  for(let j=i;j<n;j+=16){
    const t=performance.now();
    const out=await pool.query("select public.k4_board($1,'endless_all',0,'all',20,null,null) as r",[user]);
    if(out.rows.length!==1||!Array.isArray(out.rows[0].r.items)) throw Error('unexpected result');
    samples.push(performance.now()-t);
  }
})()));
samples.sort((a,b)=>a-b);
const wall=performance.now()-start;
console.log(JSON.stringify({requests:samples.length,concurrency:16,throughput_per_second:Math.round(n*1000/wall),
 p50_ms:+samples[Math.floor(n*.5)].toFixed(2),p95_ms:+samples[Math.floor(n*.95)].toFixed(2),wall_ms:Math.round(wall)}));
await pool.end();
