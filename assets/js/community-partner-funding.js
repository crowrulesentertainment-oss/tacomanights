(()=>{"use strict";
const db=()=>window.__tnSupabaseClient,$=s=>document.querySelector(s);
const el=(tag,txt,cls)=>{const n=document.createElement(tag);if(txt!==undefined)n.textContent=txt;if(cls)n.className=cls;return n};
let user=null,orgs=[],opportunities=[];
const say=m=>{const n=$("[data-funding-status]");if(n)n.textContent=m};
const money=n=>n==null?"Amount not specified":new Intl.NumberFormat("en-US",{style:"currency",currency:"USD",maximumFractionDigits:0}).format(Number(n));
const activeOrg=()=>orgs.find(o=>o.id===$("#portal-org-select")?.value)||orgs[0]||null;
function fill(select,items,label){if(!select)return;select.replaceChildren(new Option("Choose "+label,""));items.forEach(x=>select.add(new Option(x.label,x.value)))}
async function load(){
 const client=db();if(!client)return;
 const {data}=await client.auth.getSession();user=data.session?.user;if(!user)return;
 const {data:members,error}=await client.from("tn_partner_members").select("organization_id,member_role,status").eq("user_id",user.id).eq("status","active");
 if(error){say(error.message);return}
 const ids=[...new Set((members||[]).map(m=>m.organization_id))];
 const {data:rows,error:oe}=ids.length?await client.from("tn_partner_organizations").select("id,name").in("id",ids):{data:[],error:null};
 if(oe){say(oe.message);return}
 orgs=(rows||[]).map(o=>({...o,member:members.find(m=>m.organization_id===o.id)})).filter(o=>["primary_contact","administrator"].includes(o.member?.member_role));
 await Promise.all([loadOpportunities(),loadMatches()]);
 await loadNeedsAndOffers();
 await loadInterests();
}
async function loadOpportunities(){
 const {data,error}=await db().from("tn_partner_funding_opportunities").select("id,funder_name,title,description,eligibility,funding_categories,service_regions,amount_min,amount_max,deadline,application_url,source_url").eq("status","published").order("deadline",{ascending:true}).limit(150);
 const box=$("[data-funding-opportunities]"),select=$("[data-funding-opportunity-select]");
 box.replaceChildren();
 if(error){box.append(el("p","Funding opportunities are temporarily unavailable.","portal-empty"));if(select)select.replaceChildren(new Option("Unavailable",""));return}
 opportunities=data||[];
 fill(select,opportunities.map(o=>({value:o.id,label:o.title+" · "+o.funder_name} )),"an opportunity");
 if(!opportunities.length){box.append(el("p","No current funding opportunities have been published yet.","portal-empty"));return}
 opportunities.forEach(o=>{const card=el("article",undefined,"funding-opportunity-card");card.append(el("span",o.funder_name.toUpperCase(),"funding-kicker"),el("h5",o.title),el("p",o.description));if(o.eligibility)card.append(el("p","Eligibility: "+o.eligibility));card.append(el("small",money(o.amount_min)+" – "+money(o.amount_max)+" · "+(o.deadline?"Deadline "+new Date(o.deadline+"T12:00:00").toLocaleDateString():"No deadline listed")));if(o.service_regions?.length)card.append(el("small","Regions: "+o.service_regions.join(", ")));if(o.application_url){const a=el("a","Official application ↗");a.href=o.application_url;a.target="_blank";a.rel="noopener noreferrer";a.className="text-link";card.append(a)}if(o.source_url){const a=el("a","Opportunity details ↗");a.href=o.source_url;a.target="_blank";a.rel="noopener noreferrer";a.className="text-link";card.append(a)}box.append(card)});
}
async function loadInterests(){
 const box=$("[data-funding-interests]"),orgSelect=$("[data-funding-org-select]");
 if(!orgSelect)return;
 fill(orgSelect,orgs.map(o=>({value:o.id,label:o.name})),"your organization");
 if(!orgs.length){box.textContent="An active partner organization membership is required.";return}
 const {data,error}=await db().from("tn_partner_funding_interests").select("id,opportunity_id,organization_id,requested_amount,message,status,staff_note,created_at").in("organization_id",orgs.map(o=>o.id)).order("created_at",{ascending:false}).limit(100);
 box.replaceChildren();if(error){box.textContent=error.message;return}
 if(!data?.length){box.append(el("p","No funding inquiries submitted yet.","portal-empty"));return}
 data.forEach(x=>{const o=opportunities.find(y=>y.id===x.opportunity_id),org=orgs.find(y=>y.id===x.organization_id),card=el("article",undefined,"funding-record");card.append(el("strong",o?.title||"Funding opportunity"),el("small",(org?.name||"Organization")+" · "+x.status.replaceAll("_"," ").toUpperCase()));if(x.requested_amount!=null)card.append(el("p","Potential request: "+money(x.requested_amount)));card.append(el("p",x.message));if(x.staff_note)card.append(el("p","Staff update: "+x.staff_note));box.append(card)});
}
async function loadNeedsAndOffers(){
 const needSelect=$("[data-match-need-select]"),listingSelect=$("[data-match-listing-select]"),orgSelect=$("[data-match-org-select]");
 const previousOrg=orgSelect?.value;fill(orgSelect,orgs.map(o=>({value:o.id,label:o.name})),"your organization");if(orgSelect){orgSelect.value=orgs.some(o=>o.id===previousOrg)?previousOrg:(activeOrg()?.id||"")}
 const org=orgs.find(o=>o.id===orgSelect?.value)||activeOrg();if(!org){fill(needSelect,[],"published need");fill(listingSelect,[],"resource offer");return}
 const [{data:needs,error:ne},{data:listings,error:le}]=await Promise.all([
 db().from("tn_partner_community_needs").select("id,title,need_category,region,organization_id").eq("status","published").neq("organization_id",org.id).order("created_at",{ascending:false}).limit(200),
 db().from("tn_partner_resource_listings").select("id,title,resource_category,organization_id").eq("organization_id",org.id).eq("listing_type","offer").eq("status","published").order("created_at",{ascending:false}).limit(100)
 ]);
 if(ne){say(ne.message);return}if(le){say(le.message);return}
 const compatible=(needs||[]).filter(n=>(listings||[]).some(l=>l.resource_category===({venue:"venue_space",food_and_supplies:"materials"}[n.need_category]||n.need_category)));
 fill(needSelect,compatible.map(n=>({value:n.id,label:n.title+" · "+n.need_category.replaceAll("_"," ")+" · "+n.region})),"a compatible community need");
 fill(listingSelect,(listings||[]).map(l=>({value:l.id,label:l.title+" · "+l.resource_category.replaceAll("_"," ")})),"your published resource offer");
}
async function loadMatches(){
 const box=$("[data-resource-matches]");if(!box||!orgs.length){if(box)box.textContent="Sign in with an approved partner organization to view matches.";return}
 const ids=orgs.map(o=>o.id);
 const {data,error}=await db().from("tn_partner_resource_matches").select("id,need_id,resource_listing_id,requesting_organization_id,offering_organization_id,proposed_by,message,status,response_note,created_at").or("requesting_organization_id.in.("+ids.join(",")+")"+",offering_organization_id.in.("+ids.join(",")+")").order("created_at",{ascending:false}).limit(100);
 box.replaceChildren();if(error){box.textContent=error.message;return}if(!data?.length){box.append(el("p","No resource matches yet. Published offers can be proposed against compatible community needs.","portal-empty"));return}
 const needIds=[...new Set(data.map(x=>x.need_id))],listingIds=[...new Set(data.map(x=>x.resource_listing_id))],orgIds=[...new Set(data.flatMap(x=>[x.requesting_organization_id,x.offering_organization_id]))];
 const [nr,lr,orr]=await Promise.all([
 db().from("tn_partner_community_needs").select("id,title").in("id",needIds),
 db().from("tn_partner_resource_listings").select("id,title").in("id",listingIds),
 db().from("tn_partner_organizations").select("id,name").in("id",orgIds)
 ]);
 const nm=new Map((nr.data||[]).map(x=>[x.id,x.title])),lm=new Map((lr.data||[]).map(x=>[x.id,x.title])),om=new Map((orr.data||[]).map(x=>[x.id,x.name]));
 data.forEach(x=>{const card=el("article",undefined,"funding-record");card.append(el("strong",nm.get(x.need_id)||"Community need"),el("small",x.status.toUpperCase()+" · "+(om.get(x.offering_organization_id)||"Offering partner")+" → "+(om.get(x.requesting_organization_id)||"Requesting partner")),el("p","Offered resource: "+(lm.get(x.resource_listing_id)||"Resource listing")),el("p",x.message));if(x.response_note)card.append(el("p","Partner response: "+x.response_note));
 const requesterOrg=orgs.find(o=>o.id===x.requesting_organization_id),providerOrg=orgs.find(o=>o.id===x.offering_organization_id);
 if(requesterOrg&&x.status==="proposed"){for(const [label,status] of [["ACCEPT MATCH","accepted"],["DECLINE","declined"]]){const b=el("button",label,"button outline");b.type="button";b.addEventListener("click",()=>updateMatch(x.id,{status,responded_by:user.id,responded_at:new Date().toISOString(),response_note:status==="accepted"?"Accepted by receiving organization.":"Declined by receiving organization."}));card.append(b)}}
 if(providerOrg&&x.status==="proposed"){const b=el("button","WITHDRAW PROPOSAL","button outline");b.type="button";b.addEventListener("click",()=>updateMatch(x.id,{status:"withdrawn"}));card.append(b)}
 if(providerOrg&&x.status==="accepted"){const b=el("button","MARK FULFILLED","button red");b.type="button";b.addEventListener("click",()=>updateMatch(x.id,{status:"fulfilled"}));card.append(b)}
 box.append(card)});
}
async function updateMatch(id,patch){const{error}=await db().from("tn_partner_resource_matches").update(patch).eq("id",id);say(error?error.message:"Resource match updated.");if(!error)await loadMatches()}
document.addEventListener("submit",async e=>{
 if(e.target.matches("[data-funding-interest-form]")){e.preventDefault();const f=e.target,fd=new FormData(f),organization_id=String(fd.get("organization_id")||""),opportunity_id=String(fd.get("opportunity_id")||""),org=orgs.find(o=>o.id===organization_id),amount=String(fd.get("requested_amount")||"").trim();if(!org||!["primary_contact","administrator"].includes(org.member?.member_role)){say("An organization primary contact or administrator must submit funding interest.");return}const{error}=await db().from("tn_partner_funding_interests").insert({opportunity_id,organization_id,submitted_by:user.id,requested_amount:amount?Number(amount):null,message:String(fd.get("message")||"").trim()});say(error?error.message:"Funding interest submitted. Tacoma Nights will review and route your inquiry.");if(!error){f.reset();await loadInterests()}}
 if(e.target.matches("[data-resource-match-form]")){e.preventDefault();const f=e.target,fd=new FormData(f),offering_organization_id=String(fd.get("offering_organization_id")||""),org=orgs.find(o=>o.id===offering_organization_id);if(!org||!["primary_contact","administrator"].includes(org.member?.member_role)){say("An organization primary contact or administrator must propose a match.");return}const needId=String(fd.get("need_id")||"");const{data:need,error:needError}=await db().from("tn_partner_community_needs").select("id,organization_id").eq("id",needId).maybeSingle();if(needError||!need){say(needError?.message||"That community need is no longer available.");return}const{error}=await db().from("tn_partner_resource_matches").insert({need_id:needId,resource_listing_id:String(fd.get("resource_listing_id")||""),requesting_organization_id:need.organization_id,offering_organization_id,proposed_by:user.id,message:String(fd.get("message")||"").trim()});if(error){say(error.message);return}f.reset();say("Resource match proposal sent to the requesting organization.");await loadMatches();await loadNeedsAndOffers()}
});
document.addEventListener("click",e=>{if(e.target.closest('[data-tab="funding"]'))load()});
$("#portal-org-select")?.addEventListener("change",()=>setTimeout(()=>{const matchOrg=$("[data-match-org-select]");if(matchOrg&&orgs.some(o=>o.id===$("#portal-org-select").value))matchOrg.value=$("#portal-org-select").value;loadNeedsAndOffers();loadMatches()},0));
$("[data-match-org-select]")?.addEventListener("change",loadNeedsAndOffers);
function activateRequestedTab(){if(new URLSearchParams(location.search).get("tab")!=="funding")return;document.querySelectorAll("[data-tab]").forEach(b=>b.classList.toggle("active",b.dataset.tab==="funding"));document.querySelectorAll("[data-panel]").forEach(p=>p.classList.toggle("active",p.dataset.panel==="funding"))}
async function init(){if(!db())return;const{data}=await db().auth.getSession();if(data.session){await load();activateRequestedTab()}db().auth.onAuthStateChange((event,session)=>{if(session?.user){user=session.user;setTimeout(async()=>{await load();activateRequestedTab()},0)}else{user=null;orgs=[]}})}
init();
})();