(()=>{"use strict";
const mount=document.querySelector("#studio-app"),cfg=window.TN_CONFIG||{};if(!mount)return;
const db=cfg.supabaseUrl&&cfg.supabaseAnonKey&&window.supabase?.createClient?window.supabase.createClient(cfg.supabaseUrl,cfg.supabaseAnonKey):null;
const allowed=["network_admin","executive_director","managing_producer","show_producer","broadcast_operator"],canManage=["network_admin","executive_director","managing_producer"];
const esc=v=>String(v??"").replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
const fmt=v=>v?new Date(v).toLocaleString([],{dateStyle:"medium",timeStyle:"short"}):"Not scheduled";
let data={templates:[],exercises:[],facilitators:[]},member=null,notice="Loading continuity exercise workspace…",busy=false;
function render(){
 const counts={planned:data.exercises.filter(x=>["planned","scheduled"].includes(x.status)).length,active:data.exercises.filter(x=>x.status==="in_progress").length,done:data.exercises.filter(x=>x.status==="completed").length};
 const options=data.templates.map(t=>'<option value="'+esc(t.template_key)+'">'+esc(t.title)+' · '+esc(t.criticality)+'</option>').join("");
 const facilitators='<option value="">Unassigned</option>'+data.facilitators.map(x=>'<option value="'+x.id+'">'+esc(x.display_name)+' · '+esc(x.role)+'</option>').join("");
 const create=canManage.includes(member?.role)?'<section class="dx-panel"><div class="dx-head"><h2>Schedule a continuity exercise</h2><span class="dx-meta">Manager authorization required</span></div><form id="dx-create" class="dx-form"><label>Exercise template<select id="dx-template" required>'+options+'</select></label><label>Exercise title<input id="dx-title" maxlength="180" required placeholder="Scenario or exercise name"></label><label>Exercise format<select id="dx-type"><option value="tabletop">Tabletop discussion</option><option value="functional">Functional workflow test</option><option value="technical">Technical validation</option></select></label><label>Planned date & time<input id="dx-date" type="datetime-local"></label><label>Facilitator<select id="dx-facilitator">'+facilitators+'</select></label><label>Scope<textarea id="dx-scope" maxlength="4000" placeholder="Systems, teams and boundaries included"></textarea></label><label class="dx-wide">Success criteria<textarea id="dx-criteria" maxlength="4000" placeholder="What must the team demonstrate to pass?"></textarea></label><button class="dx-btn primary" type="submit">Create exercise plan</button></form></section>':'';
 const cards=data.exercises.map(exerciseCard).join("")||'<div class="dx-empty">No exercises scheduled. A manager can create the first exercise from the template library.</div>';
 const root='<div class="dx-wrap"><section class="dx-hero"><p class="eyebrow">MISSION CONTROL / RESILIENCE</p><h1>Disaster Recovery <em>Drills.</em></h1><p>Plan and facilitate tabletop, functional and technical continuity exercises. Record evidence, step outcomes, lessons and corrective actions. A drill record is not proof that a production backup, restore or failover was tested unless the activity was actually performed and evidence is documented.</p><div class="dx-note" role="status">'+esc(notice)+'</div></section><div class="dx-grid"><article class="dx-stat"><small>Planned / scheduled</small><b>'+counts.planned+'</b></article><article class="dx-stat"><small>In progress</small><b>'+counts.active+'</b></article><article class="dx-stat"><small>Completed exercises</small><b>'+counts.done+'</b></article></div>'+create+'<section class="dx-panel"><div class="dx-head"><h2>Exercise register</h2><button class="dx-btn" id="dx-refresh" '+(busy?'disabled':'')+'>Refresh</button></div>'+cards+'</section><section class="dx-panel"><div class="dx-head"><h2>Exercise library</h2><span class="dx-meta">'+data.templates.length+' scenario templates</span></div><div class="dx-grid">'+data.templates.map(t=>'<article class="dx-card"><span class="dx-pill">'+esc(t.exercise_type)+'</span><span class="dx-pill">'+esc(t.criticality)+' criticality</span><h3>'+esc(t.title)+'</h3><p>'+esc(t.scenario)+'</p><p><b>Objective:</b> '+esc(t.objectives)+'</p><span class="dx-meta">'+t.steps.length+' guided steps</span></article>').join("")+'</div></section><p class="dx-muted">Exercises are human-led. This workspace does not probe, interrupt, restore, fail over or modify live production services. Technical exercises require separate authorization, maintenance planning and a safe test environment.</p><p><a class="nc-link" href="reliability-command.html">← Reliability & Continuity</a> · <a class="nc-link" href="automation-incidents.html">Incident & Recovery Center</a></p></div>';
 const content=mount.querySelector(".studio-content");if(content)content.innerHTML=root;else mount.insertAdjacentHTML("beforeend",root);
 const form=mount.querySelector("#dx-create");if(form)form.onsubmit=createExercise;
 mount.querySelector("#dx-refresh").onclick=load;
 mount.querySelectorAll("[data-start]").forEach(b=>b.onclick=()=>setStatus(Number(b.dataset.start),"in_progress"));
 mount.querySelectorAll("[data-schedule]").forEach(b=>b.onclick=()=>setStatus(Number(b.dataset.schedule),"scheduled"));
 mount.querySelectorAll("[data-step-save]").forEach(b=>b.onclick=()=>recordStep(Number(b.dataset.exercise),b.dataset.step));
 mount.querySelectorAll("[data-complete]").forEach(b=>b.onclick=()=>completeExercise(Number(b.dataset.complete)));
}
function exerciseCard(e){
 const results=e.results||[],latest=key=>results.find(r=>r.step_key===key),steps=e.steps||[];
 const stepUI=e.status==="in_progress"?'<div class="dx-steps">'+steps.map(s=>{const r=latest(s.key);return '<div class="dx-step"><b>'+esc(s.title)+'</b><small>'+esc(s.guidance)+'</small><label>Outcome<select id="dx-result-'+e.id+'-'+esc(s.key)+'"><option value="not_tested">Not tested</option><option value="pass">Pass</option><option value="fail">Fail</option><option value="blocked">Blocked</option></select></label><label>Evidence / note<textarea id="dx-note-'+e.id+'-'+esc(s.key)+'" maxlength="4000" placeholder="Observed result, evidence reference, issue…"></textarea></label><button class="dx-btn" data-step-save="'+esc(s.key)+'" data-exercise="'+e.id+'">Record outcome</button>'+(r?'<p class="dx-meta">Latest: '+esc(r.result)+' · '+esc(fmt(r.created_at))+'</p>':'')+'</div>'}).join("")+'</div>':'';
 const controls=canManage.includes(member?.role)&&!["completed","cancelled"].includes(e.status)?'<div class="dx-actions">'+(e.status!=="in_progress"?'<button class="dx-btn primary" data-start="'+e.id+'">Start exercise</button>':'<button class="dx-btn" disabled>Exercise in progress</button>')+(e.status==="planned"?'<button class="dx-btn" data-schedule="'+e.id+'">Mark scheduled</button>':'')+'</div>':'';
 const report=e.status==="in_progress"&&canManage.includes(member?.role)?'<div class="dx-results"><h3>After-action report</h3><div class="dx-report"><label>Summary<textarea id="dx-summary-'+e.id+'" placeholder="What happened and what was demonstrated?"></textarea></label><label>Lessons learned<textarea id="dx-lessons-'+e.id+'" placeholder="What worked, failed or needs improvement?"></textarea></label><label>Corrective actions<textarea id="dx-actions-'+e.id+'" placeholder="Owner, action, due date and verification"></textarea></label></div><button class="dx-btn primary" data-complete="'+e.id+'">Complete & save after-action report</button></div>':'';
 const events=(e.events||[]).slice(0,8).map(v=>'<p class="dx-meta">'+esc(v.event_type.replace(/_/g," "))+' · '+esc(fmt(v.created_at))+'</p>').join("");
 return '<article class="dx-card"><div class="dx-head"><div><span class="dx-pill">'+esc(e.status)+'</span><span class="dx-pill">'+esc(e.exercise_type)+'</span><h3>'+esc(e.title)+'</h3><span class="dx-meta">'+esc(e.template_title)+' · Facilitator: '+esc(e.facilitator_name||"Unassigned")+'</span></div><span class="dx-meta">'+esc(fmt(e.planned_at))+'</span></div><p>'+esc(e.scenario)+'</p><p><b>Scope:</b> '+esc(e.scope||"Not specified")+'</p><p><b>Success criteria:</b> '+esc(e.success_criteria||"Not specified")+'</p>'+controls+stepUI+report+(e.after_action_summary?'<div class="dx-results"><h3>After-action report</h3><p>'+esc(e.after_action_summary)+'</p><p><b>Lessons:</b> '+esc(e.lessons_learned)+'</p><p><b>Corrective actions:</b> '+esc(e.corrective_actions)+'</p></div>':'')+'<div class="dx-results"><span class="dx-meta">AUDIT HISTORY</span>'+events+'</div></article>';
}
async function load(){
 if(busy)return;busy=true;notice="Loading exercise plans and history…";render();
 if(!db){busy=false;notice="Preview only — configure Supabase and apply reviewed migrations 001–012.";render();return}
 const {data:s}=await db.auth.getSession();if(!s?.session){location.replace("login.html");return}
 const {data:m,error:me}=await db.from("tn_team_members").select("id,role,status").eq("user_id",s.session.user.id).maybeSingle();
 if(me||!m||m.status!=="active"||!allowed.includes(m.role)){location.replace("login.html?reason=unauthorized");return}member=m;
 const {data:result,error}=await db.rpc("tn_list_continuity_exercises");
 if(error){notice="Exercise workspace unavailable. Confirm migrations 001–012 and role permissions. "+error.message;data={templates:[],exercises:[],facilitators:[]}}
 else{data=result||data;notice="Exercise register refreshed. No production systems were tested by this page."}
 busy=false;render();
}
async function createExercise(ev){
 ev.preventDefault();const key=mount.querySelector("#dx-template").value,t=data.templates.find(x=>x.template_key===key);
 const {data:id,error}=await db.rpc("tn_create_continuity_exercise",{p_template_key:key,p_title:mount.querySelector("#dx-title").value.trim()||t.title,p_exercise_type:mount.querySelector("#dx-type").value,p_planned_at:mount.querySelector("#dx-date").value?new Date(mount.querySelector("#dx-date").value).toISOString():null,p_facilitator_member_id:mount.querySelector("#dx-facilitator").value||null,p_scope:mount.querySelector("#dx-scope").value,p_success_criteria:mount.querySelector("#dx-criteria").value});
 notice=error?"Could not create exercise: "+error.message:"Exercise plan created (#"+id+").";await load();
}
async function setStatus(id,status){
 const current=data.exercises.find(x=>x.id===id);const {error}=await db.rpc("tn_update_continuity_exercise",{p_exercise_id:id,p_status:status,p_facilitator_member_id:current?.facilitator_member_id||null,p_note:status==="in_progress"?"Exercise started by facilitator.":"Exercise scheduled."});
 notice=error?"Status update failed: "+error.message:"Exercise status updated.";await load();
}
async function recordStep(id,key){
 const result=mount.querySelector("#dx-result-"+id+"-"+key).value,note=mount.querySelector("#dx-note-"+id+"-"+key).value;
 const {error}=await db.rpc("tn_record_exercise_step",{p_exercise_id:id,p_step_key:key,p_result:result,p_notes:note});
 notice=error?"Step result was not saved: "+error.message:"Step outcome recorded in append-only history.";await load();
}
async function completeExercise(id){
 const summary=mount.querySelector("#dx-summary-"+id).value,lessons=mount.querySelector("#dx-lessons-"+id).value,actions=mount.querySelector("#dx-actions-"+id).value;
 const {error}=await db.rpc("tn_complete_continuity_exercise",{p_exercise_id:id,p_summary:summary,p_lessons:lessons,p_actions:actions});
 notice=error?"Exercise could not be completed: "+error.message:"Exercise completed and after-action report recorded.";await load();
}
load();
})();