(() => {
  "use strict";
  const URL="https://cevylpnoexugwgygvtgu.supabase.co";
  const KEY="sb_publishable_AdfM5y6RqvF3tbvEVzDZSg_JuGTQLD-";
  const boot=()=>{
    const root=document.getElementById("community-app");
    if(!root||!window.supabase||document.getElementById("v5-challenges-tab"))return;
    const db=window.supabase.createClient(URL,KEY);
    const esc=s=>String(s??"").replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
    const tabs=root.querySelector(".community-tabs"),layout=root.querySelector(".community-layout > div");
    if(!tabs||!layout)return;
    let user=null,isAdmin=false;
    const panel=(id,label,eyebrow)=>{
      const b=document.createElement("button");b.type="button";b.id="v5-"+id+"-tab";b.dataset.tab="v5-"+id;b.setAttribute("role","tab");b.setAttribute("aria-selected","false");b.textContent=label;tabs.append(b);
      const p=document.createElement("section");p.className="community-panel community-hidden";p.dataset.panel="v5-"+id;
      p.innerHTML='<p class="eyebrow">'+eyebrow+'</p><h2>'+label.toUpperCase()+'.</h2><div id="v5-'+id+'-content" class="community-feed"></div>';layout.append(p);
      b.addEventListener("click",()=>{tabs.querySelectorAll("[data-tab]").forEach(x=>x.setAttribute("aria-selected",String(x===b)));root.querySelectorAll("[data-panel]").forEach(x=>x.classList.toggle("community-hidden",x!==p));load(id);});
    };
    panel("challenges","Community challenges","Participate together");
    panel("monthly","Monthly honors","This month's momentum");
    panel("seasons","Seasonal leaderboard","Quarterly community standings");
    panel("milestones","Member milestones","Your community journey");
    const box=id=>document.getElementById("v5-"+id+"-content");
    const message=(id,msg)=>{const el=box(id);if(el)el.innerHTML='<div class="community-empty">'+esc(msg)+'</div>';};
    const card=(meta,title,desc,extra="")=>'<article class="community-card"><div class="community-meta">'+esc(meta)+'</div><h3>'+esc(title)+'</h3><p>'+esc(desc)+'</p>'+extra+'</article>';
    const rankRows=rows=>rows.length?rows.map((r,i)=>'<div class="side-stat"><span><strong style="color:#fff">#'+(i+1)+' '+esc(r.display_name||"Community Member")+'</strong><br><span class="community-meta">@'+esc(r.username||"member")+'</span></span><strong>'+Number(r.points||0).toLocaleString()+' pts</strong></div>').join(""):'<p class="community-note">No qualifying activity yet. Start the conversation and claim the first spot.</p>';
    async function loadChallenges(){
      const el=box("challenges");if(!user){message("challenges","Sign in to track your challenge progress.");return;}
      el.innerHTML='<p class="community-note">Loading active challenges…</p>';
      const {data,error}=await db.from("community_challenge_progress").select("*").order("ends_at");
      if(error){message("challenges","Challenges are temporarily unavailable: "+error.message);return;}
      const cards=(data||[]).map(c=>{
        const pct=Math.min(100,Math.round((Number(c.progress||0)/Number(c.target_count||1))*100));
        return card("ENDS "+new Date(c.ends_at).toLocaleDateString()+" · REWARD "+c.points_reward+" PTS",c.title,c.description,
          '<div class="community-meta">'+Number(c.progress||0)+' / '+c.target_count+' '+esc(c.metric.replaceAll("_"," "))+'</div><div style="height:9px;background:#242833;margin-top:9px;overflow:hidden"><div style="height:100%;width:'+pct+'%;background:var(--red)"></div></div><p class="community-note">'+pct+'% complete</p>');
      }).join("");
      let adminForm="";
      if(isAdmin)adminForm='<article class="community-card featured"><h3>CREATE A CHALLENGE</h3><form id="v5-challenge-form" class="community-form"><label>Challenge title<input name="title" required maxlength="100"></label><label>Description<textarea name="description" maxlength="1000"></textarea></label><label>Activity metric<select name="metric"><option value="published_posts">Published discussions</option><option value="published_comments">Published replies</option><option value="reputation_points">Reputation points</option></select></label><div class="community-form row2"><label>Target<input name="target" type="number" min="1" max="10000" value="5" required></label><label>Reward points<input name="reward" type="number" min="0" max="100" value="10"></label></div><div class="community-form row2"><label>Starts<input name="starts" type="datetime-local" required></label><label>Ends<input name="ends" type="datetime-local" required></label></div><button type="submit">PUBLISH CHALLENGE</button><div id="v5-challenge-status" class="community-status" role="status"></div></form></article>';
      el.innerHTML=adminForm+(cards||'<div class="community-empty">No active challenges right now. Check back soon for the next community challenge.</div>');
      const f=document.getElementById("v5-challenge-form");if(f)f.addEventListener("submit",async e=>{e.preventDefault();const d=new FormData(f);const start=new Date(d.get("starts")),end=new Date(d.get("ends"));if(end<=start){document.getElementById("v5-challenge-status").textContent="The end must be after the start.";return;}const {error}=await db.from("community_challenges").insert({title:String(d.get("title")).trim(),description:String(d.get("description")).trim(),metric:d.get("metric"),target_count:Number(d.get("target")),points_reward:Number(d.get("reward")),starts_at:start.toISOString(),ends_at:end.toISOString(),status:"active",created_by:user.id});document.getElementById("v5-challenge-status").textContent=error?error.message:"Challenge published.";if(!error)loadChallenges();});
    }
    async function loadMonthly(){
      const el=box("monthly");el.innerHTML='<p class="community-note">Loading monthly leaderboard…</p>';
      const [leaders,awards]=await Promise.all([db.from("community_monthly_leaderboard").select("*").order("points",{ascending:false}).limit(20),db.from("community_monthly_awards").select("month_start,user_id,award_rank,points").order("month_start",{ascending:false}).order("award_rank").limit(15)]);
      if(leaders.error){message("monthly","Monthly leaderboard unavailable: "+leaders.error.message);return;}
      let html='<article class="community-card featured"><div class="community-meta">MONTHLY LEADERBOARD · '+new Date().toLocaleDateString(undefined,{month:"long",year:"numeric"}).toUpperCase()+'</div>'+rankRows(leaders.data||[])+'</article>';
      if(awards.error)html+=card("PAST AWARDS","Award archive unavailable",awards.error.message);
      else if((awards.data||[]).length){const ids=[...new Set(awards.data.map(a=>a.user_id))];const people=await db.from("community_profiles").select("id,display_name,username").in("id",ids);const map=new Map((people.data||[]).map(p=>[p.id,p]));html+='<article class="community-card"><div class="community-meta">MONTHLY AWARD ARCHIVE</div>'+(awards.data||[]).map(a=>'<div class="side-stat"><span><strong style="color:#fff">'+esc(map.get(a.user_id)?.display_name||"Community Member")+'</strong><br><span class="community-note">'+new Date(a.month_start+"T12:00:00").toLocaleDateString(undefined,{month:"long",year:"numeric"})+' · '+(["","🥇 First","🥈 Second","🥉 Third"][a.award_rank])+'</span></span><strong>'+a.points+' pts</strong></div>').join("")+'</article>';}
      if(isAdmin){const prev=new Date();prev.setDate(1);prev.setMonth(prev.getMonth()-1);const month=prev.toISOString().slice(0,7)+"-01";html+='<article class="community-card"><div class="community-meta">ADMIN · MONTHLY AWARDS</div><p class="community-note">Finalize the top three public members for the completed month. Re-running safely refreshes the same month’s award records.</p><button class="community-button" id="v5-finalize-awards" data-month="'+month+'">FINALIZE '+month.slice(0,7)+' AWARDS</button><div id="v5-award-status" class="community-status" role="status"></div></article>';}
      el.innerHTML=html;
      const btn=document.getElementById("v5-finalize-awards");if(btn)btn.addEventListener("click",async()=>{btn.disabled=true;const {data,error}=await db.rpc("community_finalize_monthly_awards",{p_month_start:btn.dataset.month});document.getElementById("v5-award-status").textContent=error?error.message:"Monthly awards finalized. "+data+" award records processed.";btn.disabled=false;if(!error)loadMonthly();});
    }
    async function loadSeasons(){
      const el=box("seasons");el.innerHTML='<p class="community-note">Loading seasonal standings…</p>';
      const {data,error}=await db.from("community_seasonal_leaderboard").select("*").order("season_start",{ascending:false}).order("points",{ascending:false}).limit(200);
      if(error){message("seasons","Seasonal leaderboard unavailable: "+error.message);return;}
      const rows=data||[];const seasons=[...new Set(rows.map(r=>r.season_start))];const current=seasons[0];if(!current){message("seasons","Seasonal standings will appear as community members earn reputation.");return;}
      const active=rows.filter(r=>r.season_start===current).slice(0,20);
      let html='<article class="community-card featured"><div class="community-meta">'+esc(active[0]?.season_label||"CURRENT SEASON")+' · TOP 20</div>'+rankRows(active)+'</article>';
      for(const season of seasons.slice(1,5)){const s=rows.filter(r=>r.season_start===season).slice(0,10);html+= '<article class="community-card"><div class="community-meta">'+esc(s[0]?.season_label||season)+' · FINAL STANDINGS</div>'+rankRows(s)+'</article>';}
      el.innerHTML=html;
    }
    async function loadMilestones(){
      const el=box("milestones");if(!user){message("milestones","Sign in to view your earned milestones.");return;}
      const [profile,earned,all]=await Promise.all([db.from("community_profiles").select("reputation").eq("id",user.id).maybeSingle(),db.from("community_member_achievements").select("awarded_at,community_achievements(code,title,description,icon)").eq("user_id",user.id).order("awarded_at",{ascending:false}),db.from("community_achievements").select("code,title,description,icon").in("code",["milestone-25","milestone-75","milestone-200","milestone-500","monthly-gold","monthly-silver","monthly-bronze"])]);
      const reputation=Number(profile.data?.reputation||0),earnedCodes=new Set((earned.data||[]).map(a=>a.community_achievements?.code));
      const milestoneRows=(all.data||[]).map(a=>{const threshold=Number((a.code.match(/milestone-(\d+)/)||[])[1]||0),pct=threshold?Math.min(100,Math.round(reputation/threshold*100)):0;return '<article class="community-card"><div class="community-meta">'+(earnedCodes.has(a.code)?"EARNED":"IN PROGRESS")+'</div><h3>'+esc(a.icon||"✦")+' '+esc(a.title)+'</h3><p>'+esc(a.description||"")+'</p>'+(threshold?'<div class="community-meta">'+reputation+' / '+threshold+' reputation points</div><div style="height:8px;background:#242833;margin-top:8px"><div style="height:100%;width:'+pct+'%;background:var(--gold)"></div></div>':'')+'</article>';}).join("");
      const awardRows=(earned.data||[]).filter(a=>!String(a.community_achievements?.code||"").startsWith("milestone-")).map(a=>card("AWARDED "+new Date(a.awarded_at).toLocaleDateString(),a.community_achievements?.title||"Community award",a.community_achievements?.description||"")).join("");
      el.innerHTML='<article class="community-card featured"><div class="community-meta">YOUR REPUTATION</div><h3>'+reputation.toLocaleString()+' POINTS</h3><p>Earn recognition by contributing positively to discussions and replies. Milestones are awarded automatically.</p></article><div class="profile-grid">'+(milestoneRows||'<p class="community-note">Milestones are being prepared.</p>')+'</div>'+awardRows;
    }
    async function load(id){if(id==="challenges")return loadChallenges();if(id==="monthly")return loadMonthly();if(id==="seasons")return loadSeasons();if(id==="milestones")return loadMilestones();}
    const refresh=async()=>{const {data}=await db.auth.getUser();user=data.user||null;const {data:admin}=await db.rpc("crowrules_is_admin");isAdmin=admin===true;const active=root.querySelector('[data-panel^="v5-"]:not(.community-hidden)');if(active)load(active.dataset.panel.replace("v5-",""));};
    db.auth.onAuthStateChange(()=>refresh());refresh();
    const requested=new URLSearchParams(location.search).get("tab");if(["challenges","monthly","seasons","milestones"].includes(requested)){const b=document.getElementById("v5-"+requested+"-tab");if(b)b.click();}
  };
  if(document.readyState==="loading")document.addEventListener("DOMContentLoaded",boot);else boot();
})();