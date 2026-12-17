/** M5 readiness: isolated signature verifier, not routed or called in M4.
 * Caller MUST supply a trusted Google key, plus a live server reservation
 * matching custom_data before crediting a global receipt exactly once.
 */
function bytes64(s) {
  if (!/^[A-Za-z0-9_+/=-]{1,4096}$/.test(s)) throw new Error('base64');
  return Uint8Array.from(atob(s.replace(/-/g,'+').replace(/_/g,'/')),c=>c.charCodeAt(0));
}
function asIEEE(signature) {
  const a=bytes64(signature);
  if (a.length<8 || a[0]!==0x30 || a[1]!==a.length-2) throw new Error('der');
  const raw=new Uint8Array(64);
  let p=2;
  for(let i=0;i<2;i++){
    if(a[p++]!==2)throw Error('integer');
    let n=a[p++];
    if(!n||n>33||p+n>a.length||a[p]&0x80)throw Error('integer_length');
    if(n>1&&a[p]===0){
      if(!(a[p+1]&0x80))throw Error('integer_padding');
      p++;n--;
    }
    if(n>32)throw Error('integer_overflow');
    raw.set(a.slice(p,p+n),i*32+32-n);
    p+=n;
  }
  if(p!==a.length)throw Error('trailing');
  return raw;
}
export async function validateSsv({url, trustedKeys, adUnit, rewardItem, amount, clock=Date.now, maxAge=900000}) {
  try {
    const query=url.split('?')[1];
    if(!query||query.length>8192||query.includes('#'))return null;
    const match=query.match(/^(.+)&signature=([A-Za-z0-9_%=-]+)&key_id=(\d{1,12})$/);
    if(!match||!Object.hasOwn(trustedKeys,match[3]))return null;
    const [ , content, signature, id ]=match;
    const key=await crypto.subtle.importKey('spki',bytes64(trustedKeys[id]),{name:'ECDSA',namedCurve:'P-256'},false,['verify']);
    if(!await crypto.subtle.verify({name:'ECDSA',hash:'SHA-256'},key,asIEEE(decodeURIComponent(signature)),new TextEncoder().encode(content)))return null;
    const queryParams=new URLSearchParams(content);
    for(const name of queryParams.keys())if(queryParams.getAll(name).length!==1||name==='signature'||name==='key_id')return null;
    const nonce=queryParams.get('custom_data'), receipt=queryParams.get('transaction_id'), timestamp=Number(queryParams.get('timestamp'));
    if(!nonce||!/^[a-zA-Z0-9_-]{16,128}$/.test(nonce)||!receipt||!/^[0-9a-f]{16,80}$/i.test(receipt))return null;
    if(!Number.isSafeInteger(timestamp)||clock()-timestamp>maxAge||timestamp>clock()+60000)return null;
    if(queryParams.get('ad_unit')!==adUnit||queryParams.get('reward_item')!==rewardItem||queryParams.get('reward_amount')!==String(amount))return null;
    return {nonce,receipt,timestamp};
  } catch {return null;}
}
