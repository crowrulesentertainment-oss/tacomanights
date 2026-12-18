(() => {
"use strict";
const URL="https://cevylpnoexugwgygvtgu.supabase.co";
const KEY="sb_publishable_AdfM5y6RqvF3tbvEVzDZSg_JuGTQLD-";
function boot(){
 const root=document.getElementById("community-app");
 if(!root||!window.supabase||document.getElementById("v6-teams-tab"))return;
 const db=window.supabase.createClient(URL,KEY),tabs=root.querySelector(".community-tabs"),layout=root.querySelector(".community-layout > div");
 if(!tabs||!layout)return;
 const esc=s=>String(s??"").replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
 let user=null,admin=false;
 const panel=(id,label,sub)=>{
  const b=document.createElement("button");b.type="button";b.id="v6-"+id+"-tab";b.dataset.tab="v6-"+id;b.setAttribute("role","tab");b.setAttribute("aria-selected","false");b.textContent=label;tabs.append(b);
  const p=document.createElement("section");p.className="community-panel community-hidden";p.dataset.panel="v6-"+id;p.innerHTML='<p class="eyebrow">'+sub+'</p><h2>'+label.toUpperCase()+'.</h2><div id="v6-'+id+'-content" class="community-feed"></div>';layout.append(p);
  b.addEventListener("click",()=>{tabs.querySelectorAll("[data-tab]").forEach(x=>x.setAttribute("aria-selected",String(x===b)));root.querySelectorAll("[data-panel]").forEach(x=>x.classList.toggle("community-hidden",x!==p));load(id);});
 };
 panel("teams","Community teams","Build something together");
 panel("team-challenges","Team challenges","The whole team contributes");
 panel("streaks","Contribution streaks","Keep showing up");
 panel("golden-crow","Golden Crow honors","Annual community recognition");
 const box=id=>document.getElementById("v6-"+id+"-content");
 const say=(id,msg)=>{box(id).innerHTML='<div class="community-empty">'+esc(msg)+'</div>';};
 const card=(meta,title,desc,extra="")=>'<article class="community-card"><div class="community-meta">'+esc(meta)+'</div><h3>'+esc(title)+'</h3><p>'+esc(desc)+'</p>'+extra+'</article>';
 async function teams(){
  const el=box("teams");if(!user){say("teams","Sign in to create or join a community team.");return;}
  el.innerHTML='<p class="community-note">Loading community teams…</p>';
  const [ts,ms]=await Promise.all([db.from("community_team_leaderboard").select("*").order("points",{ascending:false}),db.from("community_team_members").select("team_id,member_role").eq("user_id",user.id)]);
  if(ts.error){say("teams","Team directory unavailable: "+ts.error.message);return;}
  const mine=new Map((ms.data||[]).map(x=>[x.team_id,x.member_role]));
  let html='<article class="community-card featured"><h3>CREATE A TEAM</h3><form id="v6-team-form" class="community-form"><label>Team name<input name="name" maxlength="48" minlength="3" required placeholder="e.g. South Sound Explorers"></label><label>Team description<textarea name="description" maxlength="500" placeholder="What brings your team together?"></textarea></label><button type="submit">CREATE TEAM</button><div id="v6-team-status" class="community-status" role="status"></div></form></article>';
  html+='<article class="community-card"><div class="community-meta">TEAM LEADERBOARD</div>';
  html+=(ts.data||[]).map(t=>{const role=mine.get(t.team_id);const action=role?'<button class="community-button secondary" data-leave="'+t.team_id+'">'+(role==="owner"?"LEAVE TEAM":"LEAVE TEAM")+'</button>':'<button class="community-button" data-join="'+t.team_id+'">JOIN TEAM</button>';return '<div class="side-stat"><span><strong style="color:#fff">'+esc(t.name)+'</strong><br><span class="community-note">'+esc(t.description||"")+' · '+t.member_count+' members · '+Number(t.points||0)+' pts</span></span>'+action+'</div>';}).join("")||'<p class="community-note">No teams yet. Create the first one!</p>';
  html+='</article>';el.innerHTML=html;
  document.getElementById("v6-team-form").addEventListener("submit",async e=>{e.preventDefault();const f=e.currentTarget,d=new FormData(f);const {error}=await db.from("community_teams").insert({name:String(d.get("name")).trim(),description:String(d.get("description")).trim(),owner_id:user.id});document.getElementById("v6-team-status").textContent=error?error.message:"Team created. You are its owner.";if(!error)teams();});
  el.querySelectorAll("[data-join]").forEach(b=>b.addEventListener("click",async()=>{b.disabled=true;const {error}=await db.from("community_team_members").insert({team_id:b.dataset.join,user_id:user.id});if(error)alert(error.message);teams();}));
  el.querySelectorAll("[data-leave]").forEach(b=>b.addEventListener("click",async()=>{if(!confirm("Leave this team?"))return;b.disabled=true;const {error}=await db.from("community_team_members").delete().eq("team_id",b.dataset.leave).eq("user_id",user.id);if(error)alert(error.message);teams();}));
 }
 async function teamChallenges(){
  const el=box("team-challenges");el.innerHTML='<p class="community-note">Loading team challenges…</p>';
  const {data,error}=await db.from("community_team_challenge_progress").select("*").order("progress",{ascending:false});
  if(error){say("team-challenges","Team challenges unavailable: "+error.message);return;}
  let html=(data||[]).map(c=>{const pct=Math.min(100,Math.round(c.progress/Math.max(1,c.target_points)*100));return card("TEAM CHALLENGE · ENDS "+new Date(c.ends_at).toLocaleDateString(),c.team_name+" — "+c.title,c.description,'<div class="community-meta">'+c.progress+' / '+c.target_points+' points · '+pct+'%</div><div style="height:8px;background:#242833;margin-top:8px"><div style="height:100%;width:'+pct+'%;background:var(--red)"></div></div>');}).join("");
  if(admin)html+='<article class="community-card featured"><h3>CREATE TEAM CHALLENGE</h3><form id="v6-team-challenge-form" class="community-form"><label>Title<input name="title" required maxlength="100"></label><label>Description<textarea name="description"></textarea></label><label>Team target points<input type="number" name="target" min="1" max="100000" value="500" required></label><div class="community-form row2"><label>Starts<input type="datetime-local" name="starts" required></label><label>Ends<input type="datetime-local" name="ends" required></label></div><button type="submit">PUBLISH TEAM CHALLENGE</button><div id="v6-team-challenge-status" class="community-status" role="status"></div></form></article>';
  el.innerHTML=html||'<div class="community-empty">Team challenges will appear here when scheduled.</div>';
  const f=document.getElementById("v6-team-challenge-form");if(f)f.addEventListener("submit",async e=>{e.preventDefault();const d=new FormData(f),a=new Date(d.get("starts")),z=new Date(d.get("ends"));if(z<=a){document.getElementById("v6-team-challenge-status").textContent="End date must be after start date.";return;}const {error}=await db.from("community_team_challenges").insert({title:String(d.get("title")).trim(),description:String(d.get("description")).trim(),target_points:Number(d.get("target")),starts_at:a.toISOString(),ends_at:z.toISOString(),status:"active"});document.getElementById("v6-team-challenge-status").textContent=error?error.message:"Team challenge published.";if(!error)teamChallenges();});
 }
 async function streaks(){
  const el=box("streaks");if(!user){say("streaks","Sign in to track your contribution streak.");return;}
  const {data,error}=await db.from("community_my_contribution_streak").select("*").maybeSingle();
  if(error){say("streaks","Streak data unavailable: "+error.message);return;}
  const d=data||{};el.innerHTML='<div class="profile-grid">'+card("CURRENT STREAK",Number(d.current_streak||0)+" DAYS","Consecutive calendar days with a positive community contribution.")+card("PERSONAL BEST",Number(d.best_streak||0)+" DAYS","Your longest recorded contribution streak.")+card("LAST CONTRIBUTION",d.last_active?new Date(d.last_active+"T12:00:00").toLocaleDateString():"Not yet recorded","A streak continues if you contribute today or yesterday.")+'</div><p class="community-note">Streaks are based on credited community contributions, not logins. A day without a credited contribution ends the active streak.</p>';
 }
 async function goldenCrow(){
  const el=box("golden-crow");el.innerHTML='<p class="community-note">Loading Golden Crow honors…</p>';
  const {data,error}=await db.from("community_golden_crow_awards").select("award_year,user_id,award_category,points,awarded_at").order("award_year",{ascending:false}).order("award_category");
  if(error){say("golden-crow","Golden Crow honors unavailable: "+error.message);return;}
  const ids=[...new Set((data||[]).map(a=>a.user_id))];let profiles=[];
  if(ids.length){const p=await db.from("community_profiles").select("id,display_name,username").in("id",ids);profiles=p.data||[];}
  const people=new Map(profiles.map(p=>[p.id,p]));
  const labels={community_leader:"Community Leader",conversation_starter:"Conversation Starter",helpful_neighbor:"Helpful Neighbor"};
  let html=(data||[]).map(a=>{const p=people.get(a.user_id)||{};return card("GOLDEN CROW · "+a.award_year,labels[a.award_category]||a.award_category,p.display_name||p.username||"Community Member","<p class='community-meta'>"+Number(a.points||0).toLocaleString()+(a.award_category==="community_leader"?" reputation points":" qualifying contributions")+"</p>");}).join("");
  if(admin){const year=new Date().getFullYear()-1;html+='<article class="community-card featured"><div class="community-meta">ADMIN AWARDS CONSOLE</div><p>Finalize the completed year’s Golden Crow awards across three categories. Re-running updates the award winners for that year.</p><button id="v6-finalize-golden" data-year="'+year+'">FINALIZE '+year+' GOLDEN CROW AWARDS</button><div id="v6-golden-status" class="community-status" role="status"></div></article>';}
  el.innerHTML=html||'<div class="community-empty">The Golden Crow award archive is waiting for its first annual honors.</div>';
  const b=document.getElementById("v6-finalize-golden");if(b)b.addEventListener("click",async()=>{if(!confirm("Finalize the "+b.dataset.year+" Golden Crow awards?"))return;b.disabled=true;const {data,error}=await db.rpc("community_finalize_golden_crow_awards",{p_year:Number(b.dataset.year)});document.getElementById("v6-golden-status").textContent=error?error.message:"Golden Crow awards finalized. "+data+" categories awarded.";b.disabled=false;if(!error)goldenCrow();});
 }
 async function load(id){if(id==="teams")return teams();if(id==="team-challenges")return teamChallenges();if(id==="streaks")return streaks();if(id==="golden-crow")return goldenCrow();}
 async function refresh(){const {data}=await db.auth.getUser();user=data.user||null;const {data:a}=await db.rpc("crowrules_is_admin");admin=a===true;const active=root.querySelector('[data-panel^="v6-"]:not(.community-hidden)');if(active)load(active.dataset.panel.replace("v6-",""));}
 db.auth.onAuthStateChange(()=>refresh());refresh();
 const requested=new URLSearchParams(location.search).get("tab");if(["teams","team-challenges","streaks","golden-crow"].includes(requested))document.getElementById("v6-"+requested+"-tab").click();
}
if(document.readyState==="loading")document.addEventListener("DOMContentLoaded",boot);else boot();
})();