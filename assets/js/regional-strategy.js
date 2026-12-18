(()=>{"use strict";
const db=window.TACOMA_SUPABASE;
const $=id=>document.getElementById(id);
const esc=s=>String(s??"").replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
let user=null,managed=[],orgs=[],proposals=[],priorities=[];
const say=(id,s)=>{if($(id))$(id).textContent=s;};
const options=(items,empty)=>((empty||"")+(items||[]).map(x=>'<option value="'+esc(x.id)+'">'+esc(x.name||x.title)+'</option>').join(""));
const card=(title,body,meta)=>'<article class="item"><b>'+esc(title)+'</b><p>'+body+'</p>'+(meta?'<small>'+meta+'</small>':"")+'</article>';
const run=async(promise)=>{const r=await promise;if(r.error)throw r.error;return r.data;};
async function init(){
 if(!db)throw new Error("The shared Tacoma Nights database client is unavailable. Reload the page.");
 const {data,error}=await db.auth.getUser();if(error)throw error;user=data.user;
 if(!user){$("login").hidden=false;return;}
 const [members,organizations]=await Promise.all([
  run(db.from("organization_members").select("organization_id,role,status").eq("user_id",user.id).eq("status","active")),
  run(db.from("community_organizations").select("id,name,verification_status").eq("verification_status","verified").order("name"))
 ]);
 orgs=organizations||[];
 managed=orgs.filter(o=>(members||[]).some(m=>m.organization_id===o.id&&["owner","admin","coordinator"].includes(m.role)));
 $("app").hidden=false;
 ["leadOrg","priorityOrg","roadmapOrg","fundLead"].forEach(id=>$(id).innerHTML=options(managed,'<option value="">Select a managed organization</option>'));
 $("partnerOrg").innerHTML=options(orgs,'<option value="">No partner invitation</option>');
 $("teamPartner").innerHTML=options(orgs,'<option value="">No partner invitation</option>');
 await Promise.all([loadMatches(),loadProposals(),loadFundingTeams(),loadPriorities(),loadRoadmap()]);
 bindForms();
}
async function loadMatches(){
 const {data,error}=await db.from("regional_smart_partner_matches")
  .select("need_id,need_title,category,service_area,urgency,need_organization_name,capacity_offer_id,capacity_organization_name,capacity_type,quantity,unit,capacity_description,match_score,match_reason")
  .order("match_score",{ascending:false}).limit(100);
 if(error){$("matches").innerHTML='<p class="muted">Partner match recommendations are unavailable: '+esc(error.message)+'</p>';return;}
 $("matches").innerHTML=(data||[]).map(x=>card(x.need_title,
  '<b>'+Number(x.match_score||0)+'% match</b> · '+esc(x.match_reason||"No match rationale recorded")+
  '<br>Need: '+esc(x.need_organization_name||"Partner")+' · '+esc(x.category||"Need")+' · '+esc(x.service_area||"")+' · '+esc(x.urgency||"")+
  '<br>Capacity: '+esc(x.capacity_organization_name||"Partner")+' · '+esc(x.capacity_type||"")+' · '+esc(x.quantity??"Flexible")+' '+esc(x.unit||"")+
  '<br>'+esc(x.capacity_description||"")
 )).join("")||'<p class="muted">No cross-organization matches are available yet. Verified needs and active capacity offers are required.</p>';
}
async function loadProposals(){
 const {data,error}=await db.from("regional_project_proposals")
  .select("id,title,summary,service_area,status,strategic_priority,requested_funding,lead_organization_id,regional_proposal_partners(id,organization_id,status,role,commitment_description)")
  .order("created_at",{ascending:false}).limit(100);
 if(error){$("proposals").innerHTML='<p class="muted">Proposal workspace unavailable: '+esc(error.message)+'</p>';return;}
 proposals=data||[];
 $("teamProposal").innerHTML=options(proposals,'<option value="">No proposal linked</option>');
 $("proposals").innerHTML=proposals.map(p=>card(p.title,
  esc(p.service_area||"Service area not set")+' · '+esc(p.status)+' · Lead: '+esc(orgs.find(o=>o.id===p.lead_organization_id)?.name||"Partner")+
  '<br>'+esc(p.summary||"")+'<br><small>'+((p.regional_proposal_partners||[]).length)+' partner invitations · '+(p.requested_funding==null?"Funding TBD":"$"+Number(p.requested_funding).toLocaleString())+'</small>'+
  ((p.regional_proposal_partners||[]).length?'<br><small>'+p.regional_proposal_partners.map(x=>esc(orgs.find(o=>o.id===x.organization_id)?.name||"Partner")+" — "+esc(x.status)).join(" · ")+'</small>':"")
 )).join("")||'<p class="muted">No shared proposals yet.</p>';
}
async function loadFundingTeams(){
 const {data,error}=await db.from("regional_funding_teams")
  .select("id,title,status,lead_organization_id,funding_opportunity_id,proposal_id,regional_funding_team_members(organization_id,status,contribution)")
  .order("created_at",{ascending:false}).limit(80);
 $("teams").innerHTML=error?'<p class="muted">Funding teams unavailable: '+esc(error.message)+'</p>':(data||[]).map(t=>card(t.title,
  esc(t.status)+' · '+esc(orgs.find(o=>o.id===t.lead_organization_id)?.name||"Lead organization")+
  '<br>'+(t.regional_funding_team_members||[]).length+' partner organizations'+
  ((t.regional_funding_team_members||[]).length?'<br><small>'+t.regional_funding_team_members.map(m=>esc(orgs.find(o=>o.id===m.organization_id)?.name||"Partner")+" — "+esc(m.status)+" ("+esc(m.contribution||"Contribution not stated")+")").join(" · ")+'</small>':""),
  "Funding opportunity reference: "+esc(t.funding_opportunity_id)
 )).join("")||'<p class="muted">No funding teams formed yet.</p>';
}
async function loadPriorities(){
 const {data,error}=await db.from("regional_strategic_priorities")
  .select("id,title,description,service_area,priority_level,target_outcome,status,visibility,owner_organization_id")
  .order("created_at",{ascending:false}).limit(100);
 if(error){$("priorities").innerHTML='<p class="muted">Strategic priorities unavailable: '+esc(error.message)+'</p>';return;}
 priorities=data||[];
 $("prioritySelect").innerHTML=options(priorities,'<option value="">No linked priority</option>');
 $("priorities").innerHTML=priorities.map(p=>card(p.title,
  esc(p.service_area||"Regional")+' · '+esc(p.priority_level)+' · '+esc(p.status)+' · '+esc(p.visibility)+
  '<br>'+esc(p.description||"")+'<br><small>Target: '+esc(p.target_outcome||"Not specified")+' · Owner: '+esc(orgs.find(o=>o.id===p.owner_organization_id)?.name||"Regional / shared")+'</small>'
 )).join("")||'<p class="muted">No strategic priorities have been proposed.</p>';
}
async function loadRoadmap(){
 const {data,error}=await db.from("regional_public_roadmap")
  .select("id,title,description,service_area,phase,target_quarter,status,priority_title,lead_organization")
  .order("phase",{ascending:true}).limit(100);
 $("roadmap").innerHTML=error?'<p class="muted">Roadmap unavailable: '+esc(error.message)+'</p>':(data||[]).map(r=>card(r.title,
  esc(r.phase)+' · '+esc(r.service_area||"Regional")+' · '+esc(r.status)+'<br>'+esc(r.description||"")+
  '<br><small>'+esc(r.target_quarter||"Timeline TBD")+' · '+esc(r.lead_organization||"Regional initiative")+
  (r.priority_title?' · Priority: '+esc(r.priority_title):"")+'</small>'
 )).join("")||'<p class="muted">No public roadmap initiatives have been published yet.</p>';
}
function bindForms(){
 $("proposalForm").onsubmit=async e=>{
  e.preventDefault();say("proposalMsg","Saving proposal…");
  try{
   const p=await run(db.from("regional_project_proposals").insert({
    title:$("proposalTitle").value.trim(),summary:$("proposalSummary").value.trim(),
    problem_statement:$("proposalProblem").value.trim(),proposed_solution:$("proposalSolution").value.trim(),
    service_area:$("proposalArea").value,strategic_priority:$("proposalPriority").value.trim()||"community-led",
    lead_organization_id:$("leadOrg").value,created_by:user.id,
    requested_funding:$("proposalFunding").value?Number($("proposalFunding").value):null,
    target_start:$("proposalStart").value||null,target_end:$("proposalEnd").value||null,
    status:"seeking_partners"
   }).select("id").single());
   const partner=$("partnerOrg").value;
   if(partner&&partner!==$("leadOrg").value){
    const r=await db.from("regional_proposal_partners").insert({proposal_id:p.id,organization_id:partner,role:"partner",commitment_description:$("partnerAsk").value.trim(),status:"invited"});
    if(r.error){say("proposalMsg","Proposal saved, but the partner invitation failed: "+r.error.message);await loadProposals();return;}
   }
   say("proposalMsg","Proposal saved. Any partner invitation is pending acceptance.");
   e.target.reset();await loadProposals();
  }catch(err){say("proposalMsg",err.message||"Could not save proposal.");}
 };
 $("teamForm").onsubmit=async e=>{
  e.preventDefault();say("teamMsg","Creating funding team…");
  try{
   const team=await run(db.from("regional_funding_teams").insert({
    title:$("teamTitle").value.trim(),funding_opportunity_id:$("fundingId").value.trim(),
    lead_organization_id:$("fundLead").value,proposal_id:$("teamProposal").value||null,
    coordination_notes:$("teamNotes").value.trim(),created_by:user.id,status:"forming"
   }).select("id").single());
   const partner=$("teamPartner").value;
   if(partner&&partner!==$("fundLead").value){
    const r=await db.from("regional_funding_team_members").insert({team_id:team.id,organization_id:partner,contribution:$("teamContribution").value.trim(),status:"invited"});
    if(r.error){say("teamMsg","Team created, but partner invitation failed: "+r.error.message);await loadFundingTeams();return;}
   }
   say("teamMsg","Funding team created. Partner participation remains pending acceptance.");
   e.target.reset();await loadFundingTeams();
  }catch(err){say("teamMsg",err.message||"Could not create funding team.");}
 };
 $("priorityForm").onsubmit=async e=>{
  e.preventDefault();say("priorityMsg","Saving strategic priority…");
  const {error}=await db.from("regional_strategic_priorities").insert({
   title:$("priorityTitle").value.trim(),description:$("priorityDesc").value.trim(),
   service_area:$("priorityArea").value,priority_level:$("priorityLevel").value,
   evidence_summary:$("priorityEvidence").value.trim(),target_outcome:$("priorityOutcome").value.trim(),
   owner_organization_id:$("priorityOrg").value||null,visibility:$("priorityVisibility").value,
   created_by:user.id,status:"proposed"
  });
  say("priorityMsg",error?error.message:"Strategic priority created.");
  if(!error){e.target.reset();await loadPriorities();}
 };
 $("roadmapForm").onsubmit=async e=>{
  e.preventDefault();say("roadmapMsg","Saving roadmap initiative…");
  const {error}=await db.from("regional_roadmap_items").insert({
   priority_id:$("prioritySelect").value||null,title:$("roadmapTitle").value.trim(),
   description:$("roadmapDesc").value.trim(),service_area:$("roadmapArea").value,
   phase:$("roadmapPhase").value,target_quarter:$("roadmapQuarter").value.trim()||null,
   lead_organization_id:$("roadmapOrg").value||null,public_visible:$("roadmapPublic").checked,
   created_by:user.id,status:"proposed"
  });
  say("roadmapMsg",error?error.message:"Roadmap initiative saved.");
  if(!error){e.target.reset();await loadRoadmap();}
 };
}
init().catch(err=>{console.error(err);$("login").hidden=false;say("loginMsg","Workspace could not initialize: "+(err.message||"Please reload and try again."));});
})();