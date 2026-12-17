(() => {
  const URL = "https://cevylpnoexugwgygvtgu.supabase.co";
  const KEY = "sb_publishable_AdfM5y6RqvF3tbvEVzDZSg_JuGTQLD-";
  const start = () => {
    if (!window.supabase || !document.getElementById("feed-list")) return;
    const db = window.supabase.createClient(URL, KEY);
    let uid = null, busy = false;
    const esc = s => String(s ?? "").replace(/[&<>"']/g, c => ({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
    const msg = t => { const el=document.getElementById("auth-indicator"); if(el) el.textContent=t; };
    const getUser = async () => { const {data}=await db.auth.getUser(); uid=data.user?.id||null; };
    const savedPanel = () => {
      const tabs=document.querySelector(".community-tabs"), panels=document.querySelector(".community-layout > div");
      if(!tabs||!panels||document.querySelector('[data-tab="saved"]')) return;
      const b=document.createElement("button"); b.type="button"; b.dataset.tab="saved"; b.setAttribute("role","tab"); b.setAttribute("aria-selected","false"); b.textContent="Saved";
      tabs.appendChild(b);
      const s=document.createElement("section"); s.className="community-panel community-hidden"; s.dataset.panel="saved";
      s.innerHTML='<p class="eyebrow">Your reading list</p><h2>SAVED DISCUSSIONS.</h2><div id="saved-list" class="community-feed"></div>';
      panels.appendChild(s);
      b.addEventListener("click",()=>{ document.querySelectorAll("[data-tab]").forEach(x=>x.setAttribute("aria-selected",String(x===b))); document.querySelectorAll("[data-panel]").forEach(x=>x.classList.toggle("community-hidden",x!==s)); loadSaved(); });
    };
    const loadSaved = async () => {
      const box=document.getElementById("saved-list"); if(!box)return;
      if(!uid){box.textContent="Sign in to see your saved discussions.";return;}
      const {data,error}=await db.from("community_saves").select("item_id,created_at").eq("user_id",uid).eq("item_type","posts").order("created_at",{ascending:false}).limit(100);
      if(error){box.textContent=error.message;return;}
      const ids=(data||[]).map(x=>x.item_id); if(!ids.length){box.textContent="No saved discussions yet.";return;}
      const {data:posts}=await db.from("community_posts").select("id,title,body,category").in("id",ids).eq("status","published").eq("is_published",true);
      box.innerHTML=(posts||[]).map(p=>'<article class="community-card"><div class="community-meta">'+esc(p.category)+'</div><h3>'+esc(p.title)+'</h3><p>'+esc(p.body)+'</p><button data-v2-unsave="'+p.id+'">REMOVE FROM SAVED</button></article>').join("")||"No saved posts are currently public.";
      box.querySelectorAll("[data-v2-unsave]").forEach(b=>b.onclick=async()=>{await db.from("community_saves").delete().eq("user_id",uid).eq("item_type","posts").eq("item_id",b.dataset.v2Unsave);loadSaved();});
    };
    const enhanceFeed = async () => {
      if(busy)return; busy=true;
      try {
        await getUser();
        const box=document.getElementById("feed-list"); if(!box)return;
        const cards=[...box.querySelectorAll(".community-card")];
        const postIds=cards.map(card=>card.querySelector("[data-comment]")?.dataset.comment).filter(Boolean);
        if(!postIds.length)return;
        const [rx,sv]=await Promise.all([
          db.from("community_reactions").select("post_id,user_id").in("post_id",postIds),
          uid?db.from("community_saves").select("item_id").eq("user_id",uid).eq("item_type","posts").in("item_id",postIds):Promise.resolve({data:[]})
        ]);
        const saved=new Set((sv.data||[]).map(x=>x.item_id));
        cards.forEach(card=>{
          const comment=card.querySelector("[data-comment]"); if(!comment)return;
          const id=comment.dataset.comment; if(card.querySelector("[data-v2-react]"))return;
          const rows=(rx.data||[]).filter(x=>x.post_id===id), mine=rows.some(x=>x.user_id===uid);
          const bar=document.createElement("div");bar.className="community-actions";
          const react=document.createElement("button");react.type="button";react.dataset.v2React=id;react.textContent=(mine?"♥ SUPPORTED":"♡ SUPPORT")+" ("+rows.length+")";
          react.onclick=async()=>{if(!uid){msg("Sign in to react to discussions.");return;}const exists=rows.some(x=>x.user_id===uid);const r=exists?await db.from("community_reactions").delete().eq("post_id",id).eq("user_id",uid):await db.from("community_reactions").insert({post_id:id,user_id:uid,reaction:"like"});if(r.error)msg(r.error.message);else enhanceFeed();};
          const save=document.createElement("button");save.type="button";save.dataset.v2Save=id;save.textContent=saved.has(id)?"SAVED ✓":"SAVE ☆";
          save.onclick=async()=>{if(!uid){msg("Sign in to save discussions.");return;}const r=saved.has(id)?await db.from("community_saves").delete().eq("user_id",uid).eq("item_type","posts").eq("item_id",id):await db.from("community_saves").insert({user_id:uid,item_type:"posts",item_id:id});if(r.error)msg(r.error.message);else{savedPanel();loadSaved();enhanceFeed();}};
          bar.append(react,save);comment.parentElement?.after(bar);
        });
      } finally {busy=false;}
    };
    const loadAnnouncements = async () => {
      const feed=document.getElementById("feed-list");if(!feed||document.getElementById("v2-announcements"))return;
      const {data}=await db.from("community_announcements").select("id,title,organization_name,category,city,summary,body,link_url").eq("status","published").order("created_at",{ascending:false}).limit(5);
      if(!data?.length)return;
      const wrap=document.createElement("div");wrap.id="v2-announcements";wrap.className="community-feed";
      wrap.innerHTML=data.map(a=>'<article class="community-card featured"><div class="community-meta">COMMUNITY ANNOUNCEMENT · '+esc(a.city)+' · '+esc(a.category)+'</div><h3>'+esc(a.title)+'</h3><p>'+esc(a.summary)+'</p><p>'+esc(a.body)+'</p><div class="community-meta">'+esc(a.organization_name)+'</div></article>').join("");
      feed.before(wrap);
    };
    const enhanceMembers = async () => {
      await getUser();
      document.querySelectorAll("[data-message-member]").forEach(btn=>{
        const card=btn.closest(".community-card");if(!card||card.querySelector("[data-v2-follow]"))return;
        const peer=btn.dataset.messageMember;if(!uid||peer===uid)return;
        const follow=document.createElement("button");follow.type="button";follow.dataset.v2Follow=peer;follow.textContent="FOLLOW";
        follow.onclick=async()=>{const r=await db.from("community_follows").insert({follower_id:uid,followed_id:peer});if(r.error&&r.error.code!=="23505")msg(r.error.message);else{follow.textContent="FOLLOWING";follow.disabled=true;}};
        const block=document.createElement("button");block.type="button";block.textContent="BLOCK";block.onclick=async()=>{if(!confirm("Block this member?"))return;const r=await db.from("community_member_blocks").insert({blocker_id:uid,blocked_id:peer});if(r.error&&r.error.code!=="23505")msg(r.error.message);else{card.remove();msg("Member blocked.");}};
        const mute=document.createElement("button");mute.type="button";mute.textContent="MUTE";mute.onclick=async()=>{const r=await db.from("community_member_mutes").insert({muter_id:uid,muted_id:peer});if(r.error&&r.error.code!=="23505")msg(r.error.message);else{mute.textContent="MUTED";mute.disabled=true;}};btn.after(follow,block,mute);
      });
    };
    const observer=new MutationObserver(()=>{enhanceFeed();enhanceMembers();});
    observer.observe(document.getElementById("community-app"),{childList:true,subtree:true});
    savedPanel();enhanceFeed();enhanceMembers();loadAnnouncements();
    document.querySelectorAll('[data-tab="moderation"]').forEach(b=>b.addEventListener("click",async()=>{await getUser();if(!uid)return;const panel=document.querySelector('[data-panel="moderation"]');if(!panel||panel.querySelector("#v2-audit"))return;const {data,error}=await db.from("community_moderation_actions").select("action,target_type,reason,created_at").order("created_at",{ascending:false}).limit(50);const section=document.createElement("div");section.id="v2-audit";section.innerHTML="<h3>MODERATOR ACTIVITY LOG</h3>"+(error?'<p class="community-note">Audit log unavailable.</p>':(data||[]).map(a=>'<article class="community-card"><div class="community-meta">'+esc(a.action)+' · '+esc(a.target_type)+' · '+esc(a.created_at)+'</div><p>'+esc(a.reason)+'</p></article>').join("")||'<p class="community-note">No moderation actions recorded yet.</p>');panel.append(section);}));
  };
  if(document.readyState==="loading")document.addEventListener("DOMContentLoaded",start);else start();
})();