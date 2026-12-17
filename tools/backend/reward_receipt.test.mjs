import { generateKeyPairSync, sign } from 'node:crypto';
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { validateSsv } from '../../supabase/functions/krovovi/reward_receipt.mjs';

test('SSV fixture: genuine signed test callback passes, modified or stale callbacks do not',async()=>{
 const {privateKey,publicKey}=generateKeyPairSync('ec',{namedCurve:'prime256v1'});
 const now=Date.now(), key='173';
 const req='ad_unit=test123&custom_data=localReservation_123&reward_amount=3&reward_item=coins&timestamp='+now+'&transaction_id=831da2450dd719eae977abce89000110';
 const sig=sign('sha256',Buffer.from(req),privateKey).toString('base64url');
 const url='https://example.invalid/disabled?'+req+'&signature='+sig+'&key_id='+key;
 const options={trustedKeys:{[key]:publicKey.export({format:'der',type:'spki'}).toString('base64')},adUnit:'test123',rewardItem:'coins',amount:3,clock:()=>now};
 assert.equal((await validateSsv({...options,url})).nonce,'localReservation_123');
 assert.equal(await validateSsv({...options,url:url.replace('reward_amount=3','reward_amount=8')}),null);
 assert.equal(await validateSsv({...options,url:url.replace('key_id=173','key_id=118')}),null);
 assert.equal(await validateSsv({...options,url,clock:()=>now+900001}),null);
 assert.equal(await validateSsv({...options,url,adUnit:'unexpected'}),null);
});
