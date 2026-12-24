(()=>{"use strict";
const $=id=>document.getElementById(id), esc=v=>String(v??"").replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
const page=document.body.dataset.page||"index", root=$("page-content");
const status=(message,error=false)=>{let el=$("gca-live-status");if(!el){el=document.createElement("div");el.id="gca-live-status";el.className="notice";root?.prepend(el)}el.textContent=message||"";el.style.borderLeftColor=error?"#d65b70":"var(--gold)"};
const link=(url,label)=>'<a class="btn outline" href="'+url+'">'+label+'</a>';
const profileName=p=>p?.display_name||p?.username||"Community member";
const loginLink=()=>'<p class="muted">Sign in to your Tacoma Nights account to participate. <a class="gold" href="/tacomanights/membership.html?next='+encodeURIComponent(location.pathname)+'">Sign in / create an account ↗</a></p>';
async function boot(){
 const db=window.TACOMA_SUPABASE;if(!db){status("Awards database connection is unavailable. Please refresh in a moment.",true);return}
 const [auth,seasonsResult]=await Promise.all([db.auth.getUser(),db.from("community_golden_crow_seasons").select("*").order("award_year",{ascending:false})]);
 if(seasonsResult.error)throw seasonsResult.error;
 const user=auth.data?.user||null,seasons=seasonsResult.data||[];
 const active=seasons.find(x=>x.phase!=="draft")||seasons[0]||null;
 const season=page==="archives"||page==="winners"?active:active;
 if(!active){status("The awards team has not created a public awards season yet.");return}
 const year=Number(active.award_year);
 const [catRes,nomRes]=await Promise.all([
  db.from("community_golden_crow_categories").select("id,award_year,category_key,title,description,max_finalists").eq("award_year",year).order("title"),
  db.from("community_golden_crow_nominations").select("id,award_year,award_category,nominee_user_id,nominator_user_id,statement,status,created_at").eq("award_year",year).order("created_at",{ascending:false})
 ]);
 if(catRes.error)throw catRes.error;if(nomRes.error)throw nomRes.error;
 const categories=catRes.data||[],nominations=nomRes.data||[],approved=nominations.filter(n=>n.status==="approved");
 const userIds=[...new Set(nominations.map(n=>n.nominee_user_id).filter(Boolean))];
 let profiles={};
 if(userIds.length){const pr=await db.from("member_profiles").select("user_id,username,display_name").in("user_id",userIds);if(!pr.error)(pr.data||[]).forEach(p=>profiles[p.user_id]=p)}
 let voteCounts={};const totals=await db.from("community_golden_crow_vote_totals").select("nomination_id,vote_count");if(!totals.error)(totals.data||[]).forEach(v=>voteCounts[v.nomination_id]=v.vote_count);
 let myVotes={};
 if(user){const own=await db.from("community_golden_crow_votes").select("nomination_id,award_category").eq("voter_user_id",user.id).eq("award_year",year);if(!own.error)(own.data||[]).forEach(v=>myVotes[v.award_category]=v.nomination_id)}
 const catByKey=Object.fromEntries(categories.map(c=>[c.category_key,c]));
 const nomineeCard=n=>{const p=profiles[n.nominee_user_id]||{};return '<article class="tile"><small>'+esc(catByKey[n.award_category]?.title||n.award_category.replaceAll("_"," "))+'</small><h3>'+esc(profileName(p))+'</h3><p>'+esc(n.statement)+'</p><p class="muted">'+Number(voteCounts[n.id]||0)+' community votes</p></article>'};
 const statusText=active.title+" · "+String(active.phase||"draft").toUpperCase()+(active.description?" · "+active.description:"");
 const statusBar='<div class="notice"><b>'+esc(statusText)+'</b><br>Live information is shared with Tacoma Nights Mission Control.</div>';
 const publicVote=n=>'<button class="btn" type="button" data-gca-live-vote="'+esc(n.id)+'" data-category="'+esc(n.award_category)+'" '+(!user||active.phase!=="voting"||myVotes[n.award_category]?"disabled":"")+'>'+(myVotes[n.award_category]?(myVotes[n.award_category]===n.id?"VOTE RECORDED":"VOTE ALREADY CAST IN THIS CATEGORY"):!user?"SIGN IN TO VOTE":active.phase!=="voting"?"VOTING NOT OPEN":"VOTE FOR THIS NOMINEE")+'</button>';
 const nomineeList=approved.length?approved.map(n=>{const p=profiles[n.nominee_user_id]||{};return '<article class="tile"><small>'+esc(catByKey[n.award_category]?.title||n.award_category.replaceAll("_"," "))+'</small><h3>'+esc(profileName(p))+'</h3><p>'+esc(n.statement)+'</p><p class="muted">'+Number(voteCounts[n.id]||0)+' community votes</p>'+(active.phase==="voting"?publicVote(n):"")+'</article>'}).join(""):'<div class="panel"><h2>Nominees will be announced here.</h2><p>Approved nominations will appear after the awards team completes its review.</p></div>';
 if(page==="index"){
  const section=document.createElement("section");section.className="section";section.innerHTML=statusBar+'<div class="eyebrow">LIVE AWARDS SEASON</div><h2>'+esc(active.title)+'</h2><p class="lead">'+esc(active.description||"Follow the current Golden Crow Awards season.")+'</p><div class="actions">'+link("nominations.html","SUBMIT A NOMINATION ↗")+link("nominees.html","MEET THE NOMINEES ↗")+link("archives.html","VIEW THE ARCHIVES ↗")+'</div>';
  root.append(section);
 }else if(page==="categories"){
  root.innerHTML='<section class="section">'+statusBar+'<div class="grid three">'+(categories.map(c=>'<article class="tile"><small>'+esc(c.category_key.replaceAll("_"," ").toUpperCase())+'</small><h3>'+esc(c.title)+'</h3><p>'+esc(c.description||"")+'</p><p class="muted">Finalist limit: '+Number(c.max_finalists||3)+'</p></article>').join("")||'<div class="panel">No categories have been configured yet.</div>')+'</div></section>';
 }else if(page==="nominations"){
  const f=document.createElement("section");f.className="section";
  f.innerHTML=statusBar+'<div class="panel"><small>LIVE NOMINATION SUBMISSION</small><h2>Nominate someone for recognition.</h2><p>Nominees must have a public Tacoma Nights community profile. CrowRules membership is not required for nominees, but the person submitting a nomination must sign in.</p>'+(active.phase==="nominations"?(user?'':'<div id="gca-live-login">'+loginLink()+'</div>'):'<div class="notice">Nominations are currently '+esc(active.phase)+'. The nomination window is not open.</div>')+'<form id="gca-live-nomination" class="formgrid">'+
  '<label>Nominee username *<input name="username" required maxlength="60" placeholder="@username"></label><label>Award category *<select name="category" required><option value="">Choose a category</option>'+categories.map(c=>'<option value="'+esc(c.category_key)+'">'+esc(c.title)+'</option>').join("")+'</select></label>'+
  '<label class="full">Why should this nominee be recognized? *<textarea name="statement" required minlength="30" maxlength="1800"></textarea></label><div class="full"><button class="btn" type="submit" '+(!user||active.phase!=="nominations"?"disabled":"")+'>'+(user?"SUBMIT NOMINATION":"SIGN IN TO SUBMIT")+'</button><div id="gca-live-nomination-status" class="status" role="status"></div></div></form></div>';
  root.replaceChildren(f);
  const old=$("gca-live-nomination");old?.addEventListener("submit",async e=>{e.preventDefault();const form=e.currentTarget,box=$("gca-live-nomination-status");if(!user){box.textContent="Sign in before submitting a nomination.";return}if(active.phase!=="nominations"){box.textContent="Nominations are not open.";return}const username=form.elements.username.value.trim().replace(/^@/,"");const person=await db.from("community_profiles").select("id,user_id,username,is_public").eq("username",username).eq("is_public",true).maybeSingle();if(person.error||!person.data){box.textContent="No public community member was found with that username.";return}const result=await db.from("community_golden_crow_nominations").insert({award_year:year,award_category:form.elements.category.value,nominee_user_id:person.data.user_id||person.data.id,nominator_user_id:user.id,statement:form.elements.statement.value.trim(),status:"pending"});if(result.error){box.textContent=result.error.message;return}form.reset();box.textContent="Nomination submitted for administrator review. Thank you.";});
 }else if(page==="nominees"||page==="voting"){
  root.innerHTML='<section class="section">'+statusBar+'<div class="grid three">'+nomineeList+'</div>'+(!user&&active.phase==="voting"?loginLink():"")+'</section>';
 }else if(page==="judges"){
  const jr=await db.from("community_golden_crow_judges").select("award_year,user_id").eq("award_year",year);
  if(jr.error)throw jr.error;
  const ids=jr.data.map(x=>x.user_id),map={};if(ids.length){const pr=await db.from("member_profiles").select("user_id,username,display_name").in("user_id",ids);if(!pr.error)(pr.data||[]).forEach(p=>map[p.user_id]=p)}
  root.innerHTML='<section class="section">'+statusBar+'<div class="panel"><h2>Independent review</h2><p>Judges are assigned by the awards administrator. Assignments are shown here after they are confirmed.</p><div class="grid three">'+(jr.data.length?jr.data.map(j=>'<article class="tile"><small>OFFICIAL JUDGE</small><h3>'+esc(profileName(map[j.user_id]))+'</h3></article>').join(""):'<p>Judge appointments have not been announced.</p>')+'</div></div></section>';
 }else if(page==="archives"||page==="winners"||page==="hall-of-fame"){
  const years=seasons.filter(s=>s.phase==="archived").map(s=>Number(s.award_year));
  const yearList=years.length?years:[year];
  const results=await db.from("community_golden_crow_results").select("id,award_year,category_id,nomination_id,final_rank,vote_count,judge_average,final_score,announced_at").in("award_year",yearList).eq("is_published",true).order("award_year",{ascending:false}).order("final_rank");
  if(results.error)throw results.error;
  const rows=results.data||[],nids=[...new Set(rows.map(x=>x.nomination_id))],cids=[...new Set(rows.map(x=>x.category_id))];
  const [nr,cr]=await Promise.all([nids.length?db.from("community_golden_crow_nominations").select("id,nominee_user_id,statement").in("id",nids):Promise.resolve({data:[]}),cids.length?db.from("community_golden_crow_categories").select("id,title").in("id",cids):Promise.resolve({data:[]})]);
  if(nr.error)throw nr.error;if(cr.error)throw cr.error;
  const ns=Object.fromEntries((nr.data||[]).map(n=>[n.id,n])),cs=Object.fromEntries((cr.data||[]).map(c=>[c.id,c.title]));
  const honoreeIds=[...new Set((nr.data||[]).map(n=>n.nominee_user_id).filter(Boolean))];if(honoreeIds.length){const pr=await db.from("member_profiles").select("user_id,username,display_name").in("user_id",honoreeIds);if(!pr.error)(pr.data||[]).forEach(p=>profiles[p.user_id]=p)}
  root.innerHTML='<section class="section">'+statusBar+'<div class="grid three">'+(rows.length?rows.map(r=>{const n=ns[r.nomination_id]||{},p=profiles[n.nominee_user_id]||{};return '<article class="tile"><small>'+(r.final_rank===1?"GOLDEN CROW WINNER":"FINALIST · #"+r.final_rank)+' · '+r.award_year+'</small><h3>'+esc(cs[r.category_id]||"Award category")+'</h3><p><b>'+esc(profileName(p))+'</b></p><p>'+esc(n.statement||"")+'</p><p class="muted">Community votes: '+Number(r.vote_count||0)+' · Judges’ average: '+Number(r.judge_average||0)+'/10</p></article>'}).join(""):'<div class="panel"><h2>No published winners yet.</h2><p>Official results will appear here after Mission Control finalizes and publishes a season.</p></div>')+'</div></section>';
 }else{
  const section=document.createElement("section");section.className="section";section.innerHTML=statusBar+'<div class="panel"><h2>'+esc(active.title)+'</h2><p>'+esc(active.description||"Follow the Golden Crow Awards season.")+'</p><p>Current phase: <b>'+esc(active.phase)+'</b></p></div>';root.append(section);
 }
 const admin=await db.rpc("tn_is_admin");
 if(admin.data===true){
  const nav=document.getElementById("desktop-nav"),mobile=document.getElementById("mobile-nav");
  const html='<a href="/tacomanights/production/mission-control/?view=awards" class="gca-admin-link">MISSION CONTROL ↗</a>';
  if(nav&&!nav.querySelector(".gca-admin-link"))nav.insertAdjacentHTML("beforeend",html);
  if(mobile&&!mobile.querySelector(".gca-admin-link"))mobile.insertAdjacentHTML("beforeend",html);
  const footer=document.querySelector(".footer-inner");if(footer&&!footer.querySelector(".gca-admin-link"))footer.insertAdjacentHTML("beforeend",'<div><h4>ADMINISTRATION</h4><a class="gca-admin-link" href="/tacomanights/production/mission-control/?view=awards">Golden Crow Awards Management ↗</a></div>');
 }
 document.addEventListener("click",async e=>{const b=e.target.closest("[data-gca-live-vote]");if(!b)return;if(!user){location.href="/tacomanights/membership.html?next="+encodeURIComponent(location.pathname);return}if(active.phase!=="voting"||myVotes[b.dataset.category])return;b.disabled=true;const r=await db.from("community_golden_crow_votes").insert({nomination_id:b.dataset.gcaLiveVote,voter_user_id:user.id});if(r.error){status(r.error.message,true);b.disabled=false;return}status("Your vote has been recorded. One vote per category.");await boot()});
 status("Connected to the live Golden Crow Awards database · "+esc(active.title)+".");
}
boot().catch(e=>status("Golden Crow Awards could not load live data: "+(e?.message||String(e)),true));
})();