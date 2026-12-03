(()=>{"use strict";
const db=()=>window.__tnSupabaseClient, $=s=>document.querySelector(s);
const el=(tag,text,cls)=>{const n=document.createElement(tag);if(text!==undefined)n.textContent=text;if(cls)n.className=cls;return n};
let user=null,org=null,role=null,orgs=[];
const say=(s,t)=>{const n=$(s);if(n)n.textContent=t};
const staff=()=>false;
async function loadOrg(){
 const {data:u}=await db().auth.getUser();user=u?.user;if(!user)return;
 const {data:members,error}=await db().from("tn_partner_members").select("organization_id,member_role,status").eq("user_id",user.id).eq("status","active");
 if(error||!members?.length)return;
 const ids=members.map(m=>m.organization_id);
 const {data:organizations}=await db().from("tn_partner_organizations").select("id,name,slug,category,status,is_published").in("id",ids);
 orgs=(organizations||[]).map(o=>({...o,member:members.find(m=>m.organization_id===o.id)}));
 const selected=$("#portal-org-select")?.value;
 org=orgs.find(o=>o.id===selected)||orgs[0];role=org?.member?.member_role;
 await Promise.all([loadOrganizations(),loadRequests(),loadListings()]);
}
async function loadOrganizations(){
 const host=$("[data-marketplace-partner-options]");if(!host)return;
 const {data,error}=await db().from("tn_partner_organizations").select("id,name,category,short_description,service_areas").eq("status","approved").eq("is_published",true).order("name").limit(250);
 host.replaceChildren();if(error){host.append(el("p",error.message,"portal-empty"));return}
 const available=(data||[]).filter(x=>x.id!==org?.id);
 if(!available.length){host.append(el("p","More approved organizations will appear as partners join the network.","portal-empty"));return}
 const select=$("[name=collab_target_org]");if(select){select.replaceChildren(new Option("Choose an organization",""));available.forEach(x=>select.add(new Option(x.name+" · "+(x.category||"Community partner"),x.id)))}
 available.forEach(x=>{const card=el("article",undefined,"marketplace-org-card");card.append(el("strong",x.name),el("small",x.category||"Community partner"),el("p",x.short_description||"Approved Tacoma Nights community partner"),el("small",Array.isArray(x.service_areas)?x.service_areas.join(" · "):(x.service_areas||"Tacoma / Pierce County")));host.append(card)});
}
async function loadRequests(){
 const host=$("[data-marketplace-requests]");if(!host||!org)return;
 const {data,error}=await db().from("tn_partner_collaboration_requests").select("id,from_organization_id,to_organization_id,created_by,title,collaboration_type,proposal,desired_outcome,preferred_timing,status,response_note,created_at").or("from_organization_id.eq."+org.id+",to_organization_id.eq."+org.id).order("created_at",{ascending:false}).limit(100);
 host.replaceChildren();if(error){host.append(el("p",error.message,"portal-empty"));return}
 if(!data?.length){host.append(el("p","No collaboration invitations yet. Find an approved organization and send a proposal.","portal-empty"));return}
 const otherIds=[...new Set(data.map(x=>x.from_organization_id===org.id?x.to_organization_id:x.from_organization_id))];
 const {data:names}=await db().from("tn_partner_organizations").select("id,name").in("id",otherIds);const map=new Map((names||[]).map(x=>[x.id,x.name]));
 data.forEach(x=>{const inbound=x.to_organization_id===org.id,card=el("article",undefined,"marketplace-record");card.append(el("div",(inbound?"FROM ":"TO ")+(map.get(inbound?x.from_organization_id:x.to_organization_id)||"Partner"),"marketplace-kicker"),el("strong",x.title),el("small",x.collaboration_type.replace(/_/g," ").toUpperCase()+" · "+x.status.toUpperCase()),el("p",x.proposal));if(x.desired_outcome)card.append(el("p","Desired outcome: "+x.desired_outcome));if(x.preferred_timing)card.append(el("small","Timing: "+x.preferred_timing));if(x.response_note)card.append(el("p","Response: "+x.response_note));
 const actions=el("div",undefined,"marketplace-actions");
 if(inbound&&x.status==="pending"&&["primary_contact","administrator"].includes(role)){for(const [label,status] of [["ACCEPT","accepted"],["DECLINE","declined"]]){const b=el("button",label,"button red");b.type="button";b.addEventListener("click",async()=>{b.disabled=true;const {error}=await db().from("tn_partner_collaboration_requests").update({status,responded_by:user.id,responded_at:new Date().toISOString()}).eq("id",x.id);if(error){say("[data-marketplace-status]",error.message);b.disabled=false;return}say("[data-marketplace-status]","Collaboration response saved.");await loadRequests()});actions.append(b)}}
 if(!inbound&&x.status==="pending"&&x.created_by===user.id){const b=el("button","WITHDRAW","portal-text-button");b.type="button";b.addEventListener("click",async()=>{const {error}=await db().from("tn_partner_collaboration_requests").update({status:"withdrawn"}).eq("id",x.id);say("[data-marketplace-status]",error?error.message:"Proposal withdrawn.");await loadRequests()});actions.append(b)}
 if(actions.childElementCount)card.append(actions);host.append(card)});
}
async function loadListings(){
 const host=$("[data-marketplace-own-listings]");if(!host||!org)return;
 const {data,error}=await db().from("tn_partner_resource_listings").select("id,listing_type,resource_category,title,description,status,service_area,availability,staff_note,created_at").eq("organization_id",org.id).order("created_at",{ascending:false}).limit(100);
 host.replaceChildren();if(error){host.append(el("p",error.message,"portal-empty"));return}if(!data?.length){host.append(el("p","Your resource offers and requests will appear here.","portal-empty"));return}
 data.forEach(x=>{const card=el("article",undefined,"marketplace-record");card.append(el("strong",x.title),el("small",x.listing_type.toUpperCase()+" · "+x.resource_category.replace(/_/g," ").toUpperCase()+" · "+x.status.toUpperCase()),el("p",x.description));if(x.service_area)card.append(el("small","Service area: "+x.service_area));if(x.staff_note)card.append(el("p","Staff note: "+x.staff_note));host.append(card)});
}
document.addEventListener("submit",async e=>{
 if(e.target.matches("[data-marketplace-collab-form]")){e.preventDefault();if(!org||!user||!["primary_contact","administrator"].includes(role))return;const f=e.target,fd=new FormData(f),target=String(fd.get("collab_target_org")||"");if(!target||target===org.id){say("[data-marketplace-status]","Choose another approved organization.");return}const payload={from_organization_id:org.id,to_organization_id:target,created_by:user.id,title:String(fd.get("title")||"").trim(),collaboration_type:fd.get("collaboration_type"),proposal:String(fd.get("proposal")||"").trim(),desired_outcome:String(fd.get("desired_outcome")||"").trim()||null,preferred_timing:String(fd.get("preferred_timing")||"").trim()||null};const {error}=await db().from("tn_partner_collaboration_requests").insert(payload);if(error){say("[data-marketplace-status]",error.message);return}f.reset();say("[data-marketplace-status]","Collaboration proposal sent privately to the organization.");await loadRequests()}
 if(e.target.matches("[data-marketplace-resource-form]")){e.preventDefault();if(!org||!user||!["primary_contact","administrator"].includes(role))return;const f=e.target,fd=new FormData(f);const payload={organization_id:org.id,created_by:user.id,listing_type:fd.get("listing_type"),resource_category:fd.get("resource_category"),title:String(fd.get("title")||"").trim(),description:String(fd.get("description")||"").trim(),service_area:String(fd.get("service_area")||"").trim()||null,availability:String(fd.get("availability")||"").trim()||null,website_url:String(fd.get("website_url")||"").trim()||null,status:"pending_review"};const {error}=await db().from("tn_partner_resource_listings").insert(payload);if(error){say("[data-marketplace-resource-status]",error.message);return}f.reset();say("[data-marketplace-resource-status]","Resource listing submitted for staff review.");await loadListings()}
});
document.addEventListener("click",e=>{const tab=e.target.closest('[data-tab="marketplace"]');if(tab)setTimeout(loadOrg,0)});
async function init(){if(!db())return;const {data}=await db().auth.getSession();if(data.session)await loadOrg();db().auth.onAuthStateChange((event,session)=>{if(session?.user)setTimeout(loadOrg,0);else{user=null;org=null}});$("#portal-org-select")?.addEventListener("change",()=>setTimeout(loadOrg,0))}
init();
})();