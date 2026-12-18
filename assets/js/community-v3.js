(() => {
  "use strict";
  const URL="https://cevylpnoexugwgygvtgu.supabase.co";
  const KEY="sb_publishable_AdfM5y6RqvF3tbvEVzDZSg_JuGTQLD-";
  const boot=()=>{
    const root=document.getElementById("community-app");
    if(!root||!window.supabase)return;
    const db=window.supabase.createClient(URL,KEY);
    const esc=s=>String(s??"").replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
    let user=null, muted=new Set(), blocked=new Set(), filtering=false;
    const status=t=>{const el=document.getElementById("auth-indicator");if(el)el.textContent=t;};
    const layout=root.querySelector(".community-layout > div");
    const tabs=root.querySelector(".community-tabs");
    if(!layout||!tabs||document.getElementById("v3-honors-tab"))return;
    const tab=(id,label)=>{const b=document.createElement("button");b.type="button";b.id="v3-"+id+"-tab";b.dataset.tab=id;b.setAttribute("role","tab");b.setAttribute("aria-selected","false");b.textContent=label;tabs.append(b);const p=document.createElement("section");p.className="community-panel community-hidden";p.dataset.panel=id;p.innerHTML='<p class="eyebrow">Tacoma Nights member network</p><h2>'+label.toUpperCase()+'.</h2><div id="v3-'+id+'-content" class="community-feed"></div>';layout.append(p);b.addEventListener("click",()=>{tabs.querySelectorAll("[data-tab]").forEach(x=>x.setAttribute("aria-selected",String(x===b)));root.querySelectorAll("[data-panel]").forEach(x=>x.classList.toggle("community-hidden",x!==p));if(id==="honors")loadHonors();if(id==="controls")loadControls();});};
    tab("honors","Honors & leaderboard");tab("controls","Member controls");
    const loadPrefs=async()=>{if(!user){muted.clear();blocked.clear();return;}const [m,b]=await Promise.all([db.from("community_member_mutes").select("muted_id").eq("muter_id",user.id),db.from("community_member_blocks").select("blocked_id").eq("blocker_id",user.id)]);muted=new Set((m.data||[]).map(x=>x.muted_id));blocked=new Set((b.data||[]).map(x=>x.blocked_id));};
    const applyFilters=async()=>{
      if(filtering||!user)return;filtering=true;
      try{
        await loadPrefs();
        const cards=[...document.querySelectorAll("#feed-list [data-comment]")];
        const ids=cards.map(b=>b.dataset.comment).filter(Boolean);
        if(ids.length){const {data}=await db.from("community_posts").select("id,author_id").in("id",ids);const owners=new Map((data||[]).map(p=>[p.id,p.author_id]));cards.forEach(btn=>{const card=btn.closest(".community-card"),owner=owners.get(btn.dataset.comment);if(card)card.hidden=!!owner&&(muted.has(owner)||blocked.has(owner));});}
        document.querySelectorAll("#conversation-list [data-open-thread]").forEach(btn=>{btn.hidden=muted.has(btn.dataset.openThread)||blocked.has(btn.dataset.openThread);});
      }finally{filtering=false;}
    };
    async function loadHonors(){
      const box=document.getElementById("v3-honors-content");if(!box)return;
      box.innerHTML='<p class="community-note">Loading community honors…</p>';
      const [leaders,awards]=await Promise.all([
        db.from("community_profiles").select("id,display_name,username,reputation").eq("is_public",true).order("reputation",{ascending:false,nullsFirst:false}).limit(20),
        user?db.from("community_member_achievements").select("awarded_at,community_achievements(title,description,icon)").eq("user_id",user.id).order("awarded_at",{ascending:false}):Promise.resolve({data:[]})
      ]);
      if(leaders.error){box.textContent="The leaderboard is temporarily unavailable.";return;}
      const rows=leaders.data||[];
      const tier=n=>n>=500?"Community Pillar":n>=200?"Trailblazer":n>=75?"Neighborhood Guide":n>=25?"Regular":n>=5?"Explorer":"New Neighbor";
      box.innerHTML='<article class="community-card featured"><div class="community-meta">COMMUNITY LEADERBOARD · TOP 20</div><p class="community-note">Rankings use the reputation scores currently stored on public member profiles.</p>'+ (rows.length?rows.map((p,i)=>'<div class="side-stat"><span><strong style="color:#fff">#'+(i+1)+' '+esc(p.display_name||"Community Member")+'</strong><br><span class="community-meta">@'+esc(p.username||"member")+'</span></span><strong>'+Number(p.reputation||0).toLocaleString()+'</strong></div>').join(""):'<p class="community-note">No public member scores are available yet.</p>')+'</article><article class="community-card"><div class="community-meta">MY ACHIEVEMENTS</div>'+(!user?'<p class="community-note">Sign in to view achievements awarded to your account.</p>':(awards.error?'<p class="community-note">Your achievements could not be loaded.</p>':(awards.data||[]).length?(awards.data||[]).map(a=>'<div class="side-stat"><span><strong>'+esc(a.community_achievements?.title||"Community achievement")+'</strong><br><span class="community-note">'+esc(a.community_achievements?.description||"")+'</span></span><span>'+esc(a.community_achievements?.icon||"★")+'</span></div>').join(""):'<p class="community-note">Your achievement shelf is ready. Keep participating to earn community recognition.</p>'))+'</article>';
    }
    async function loadControls(){
      const box=document.getElementById("v3-controls-content");if(!box)return;
      if(!user){box.innerHTML='<p class="community-note">Sign in to manage your muted and blocked members.</p>';return;}
      box.innerHTML='<p class="community-note">Loading your member preferences…</p>';
      const [m,b]=await Promise.all([db.from("community_member_mutes").select("muted_id,created_at").eq("muter_id",user.id),db.from("community_member_blocks").select("blocked_id,created_at").eq("blocker_id",user.id)]);
      const ids=[...new Set([...(m.data||[]).map(x=>x.muted_id),...(b.data||[]).map(x=>x.blocked_id)])];
      let people={};if(ids.length){const r=await db.from("community_profiles").select("id,display_name,username").in("id",ids);(r.data||[]).forEach(p=>people[p.id]=p);}
      const item=(id,type)=>'<article class="community-card"><strong>'+esc(people[id]?.display_name||"Community member")+'</strong><div class="community-meta">@'+esc(people[id]?.username||"member")+' · '+type+'</div><div class="community-actions"><button type="button" data-v3-remove="'+id+'" data-v3-kind="'+type+'">REMOVE '+(type==="MUTED"?"MUTE":"BLOCK")+'</button></div></article>';
      box.innerHTML='<p class="community-note">These settings affect what you see in discussions and inbox previews. Removing a block or mute does not notify the other member.</p><h3>MUTED MEMBERS</h3>'+((m.data||[]).map(x=>item(x.muted_id,"MUTED")).join("")||'<p class="community-empty">You have not muted anyone.</p>')+'<h3>BLOCKED MEMBERS</h3>'+((b.data||[]).map(x=>item(x.blocked_id,"BLOCKED")).join("")||'<p class="community-empty">You have not blocked anyone.</p>');
      box.querySelectorAll("[data-v3-remove]").forEach(btn=>btn.addEventListener("click",async()=>{const id=btn.dataset.v3Remove,kind=btn.dataset.v3Kind;const table=kind==="MUTED"?"community_member_mutes":"community_member_blocks",field=kind==="MUTED"?"muted_id":"blocked_id",owner=kind==="MUTED"?"muter_id":"blocker_id";const {error}=await db.from(table).delete().eq(owner,user.id).eq(field,id);if(error){status(error.message);return;}await loadPrefs();await applyFilters();loadControls();status(kind==="MUTED"?"Member unmuted.":"Member unblocked.");}));
    }
    const refresh=async()=>{const {data}=await db.auth.getUser();user=data.user||null;await loadPrefs();await applyFilters();};
    root.addEventListener("click",e=>{const b=e.target.closest("[data-tab]");if(b&&b.dataset.tab==="honors")loadHonors();if(b&&b.dataset.tab==="controls")loadControls();});
    const observer=new MutationObserver(()=>{if(user)applyFilters();});
    observer.observe(root,{childList:true,subtree:true});
    db.auth.onAuthStateChange(()=>{refresh().then(()=>{if(document.querySelector('[data-panel="honors"]:not(.community-hidden)'))loadHonors();if(document.querySelector('[data-panel="controls"]:not(.community-hidden)'))loadControls();});});
    refresh();
  };
  if(document.readyState==="loading")document.addEventListener("DOMContentLoaded",boot);else boot();
})();