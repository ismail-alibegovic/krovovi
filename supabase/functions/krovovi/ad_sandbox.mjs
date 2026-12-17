import {validateSsv} from "./reward_receipt.mjs";

const SAMPLE_UNITS = ["5224354917","1712485313"];
const SLOTS = ["revive","double","cosmetic"];
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

// Not routed by the public Edge entry point. Only for isolated integration or
// an explicitly configured sandbox after authenticated ownership checks.
export function makeAdSandbox({enabled=false,rpc,trustedKeys={},clock=Date.now}){
  return {
    async reserve(authenticatedOwner,request,slot,unit){
      if(!enabled)return {error:"disabled"};
      if(typeof authenticatedOwner!=="string"||typeof request!=="string"||
          !UUID.test(authenticatedOwner)||!UUID.test(request)||!SLOTS.includes(slot)||!SAMPLE_UNITS.includes(unit))return {error:"invalid"};
      return rpc("k5_reserve",{p_owner:authenticatedOwner,p_request:request,p_slot:slot,p_unit:unit});
    },
    async accept(url){
      if(!enabled)return {error:"disabled"};
      for(const unit of SAMPLE_UNITS){
        const proof=await validateSsv({url,trustedKeys,adUnit:unit,rewardItem:"krovovi_test",amount:1,clock,maxAge:180000});
        if(proof)return rpc("k5_accept",{p_nonce:proof.nonce,p_receipt:proof.receipt,p_unit:unit,p_event_ms:proof.timestamp});
      }
      return {error:"unverified"};
    }
  };
}
