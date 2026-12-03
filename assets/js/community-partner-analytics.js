(()=>{"use strict";
const db=window.__tnSupabaseClient;
let memorySession=null;
function sessionId(){try{let id=sessionStorage.getItem("tn_partner_analytics_session");if(!id){id=crypto.randomUUID();sessionStorage.setItem("tn_partner_analytics_session",id)}return id}catch{return memorySession||(memorySession=crypto.randomUUID())}}
function referrerHost(){try{return document.referrer?new URL(document.referrer).hostname.slice(0,255):""}catch{return""}}
async function track(eventType,targetType,targetId,organizationId){
 if(!db||!targetId||!organizationId)return;
 const allowed={profile:["profile_view","spotlight_view"],event:["event_view","event_registration_click"],appearance:["appearance_view","appearance_click"],poll:["poll_view"]};
 if(!allowed[targetType]?.includes(eventType))return;
 try{const{error}=await db.from("tn_partner_analytics_events").insert({event_id:crypto.randomUUID(),organization_id:organizationId,target_type:targetType,target_id:targetId,event_type:eventType,session_id:sessionId(),referrer_host:referrerHost()});if(error&&error.code!=="23505")console.debug("Partner analytics event was not recorded.",error.message)}catch(e){console.debug("Partner analytics unavailable.",e)}
}
window.TNPartnerAnalytics=Object.freeze({track});
})();