(() => {
  "use strict";
  const boot = () => {
    const root = document.getElementById("community-app");
    const db = window.TACOMA_SUPABASE;
    if (!root || !db) return;
    const esc = value => String(value ?? "").replace(/[&<>"']/g, c => ({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
    const status = message => { const el = document.getElementById("auth-indicator"); if (el) el.textContent = message; };
    const layout = root.querySelector(".community-layout > div");
    const tabs = root.querySelector(".community-tabs");
    if (!layout || !tabs || document.getElementById("v3-honors-tab")) return;
    let user = null;
    const tab = (id, label) => {
      const button = document.createElement("button");
      button.type = "button"; button.id = "v3-" + id + "-tab"; button.dataset.tab = id;
      button.setAttribute("role", "tab"); button.setAttribute("aria-selected", "false"); button.textContent = label; tabs.append(button);
      const panel = document.createElement("section");
      panel.className = "community-panel community-hidden"; panel.dataset.panel = id;
      panel.innerHTML = '<p class="eyebrow">Tacoma Nights member network</p><h2>' + esc(label.toUpperCase()) + '.</h2><div id="v3-' + id + '-content" class="community-feed"></div>';
      layout.append(panel);
      button.addEventListener("click", () => {
        tabs.querySelectorAll("[data-tab]").forEach(item => item.setAttribute("aria-selected", String(item === button)));
        root.querySelectorAll("[data-panel]").forEach(item => item.classList.toggle("community-hidden", item !== panel));
        if (id === "honors") loadHonors();
        if (id === "controls") loadControls();
        if (id === "groups") loadGroups();
        if (id === "challenges") loadChallenges();
        if (id === "golden-crow") loadGoldenCrow();
      });
    };
    tab("honors", "Honors & leaderboard");
    tab("controls", "Member controls");
    tab("groups", "Groups & clubs");
    tab("challenges", "Teams & challenges");
    tab("golden-crow", "Golden Crow Awards");
    async function loadChallenges() {
      const box = document.getElementById("v3-challenges-content");
      if (!box) return;
      if (!user) { box.innerHTML = '<p class="community-note">Sign in to join challenges and collaborate with teams.</p>'; return; }
      box.innerHTML = '<p class="community-note">Loading active challenges and your teams…</p>';
      const [challengesResult, participationResult, groupsResult, membershipsResult] = await Promise.all([
        db.from("community_challenges").select("id,title,description,metric,target_count,points,starts_at,ends_at,status").eq("status","active").order("starts_at",{ascending:true}).limit(100),
        db.from("challenge_participation").select("challenge_id,progress,completed_at,points_awarded,updated_at").eq("user_id",user.id),
        db.from("member_groups").select("id,name,description,visibility,owner_id").eq("status","active").order("name").limit(100),
        db.from("group_members").select("group_id,status,role").eq("user_id",user.id)
      ]);
      const moderatorResult=await db.rpc("is_moderator");
      const isModerator=moderatorResult.data===true&&!moderatorResult.error;
      const challenges=challengesResult.data||[];
      const participation=new Map((participationResult.data||[]).map(x=>[x.challenge_id,x]));
      const memberships=new Map((membershipsResult.data||[]).filter(x=>x.status==="active").map(x=>[x.group_id,x]));
      const groups=(groupsResult.data||[]).filter(g=>g.owner_id===user.id||memberships.has(g.id));
      box.innerHTML =
        (isModerator?'<article class="community-card featured"><div class="community-meta">MODERATOR · PUBLISH A COMMUNITY CHALLENGE</div><form id="v3-challenge-create" class="community-form"><label>Challenge title<input name="title" minlength="3" maxlength="120" required></label><label>Description<textarea name="description" maxlength="2000"></textarea></label><label>Measurement<select name="metric"><option value="group_posts">Group posts</option><option value="event_attendance">Event attendance</option><option value="poll_participation">Poll participation</option><option value="community_posts">Community posts</option><option value="manual">Moderator verified</option></select></label><label>Target<input name="target_count" type="number" min="1" max="10000" value="5" required></label><label>Points<input name="points" type="number" min="0" max="1000" value="10" required></label><label>Starts<input name="starts_at" type="datetime-local" required></label><label>Ends<input name="ends_at" type="datetime-local" required></label><button type="submit">Publish challenge</button><p id="v3-challenge-create-status" class="community-note" aria-live="polite"></p></form></article>':"")+
        '<article class="community-card featured"><div class="community-meta">YOUR TEAMS & GROUPS · '+groups.length+'</div>' +
        '<p class="community-note">Teams use the secure group workspace for membership, invitations and shared discussions.</p>' +
        (groups.length?groups.map(g=>'<div class="side-stat"><span><strong>'+esc(g.name)+'</strong><br><span class="community-note">'+esc(g.description||"Community collaboration group")+'</span></span><button data-team-open="'+esc(g.id)+'">Open team</button></div>').join(""):'<p class="community-note">Join or create a group in Groups & Clubs to start collaborating.</p>') +
        '</article><article class="community-card"><div class="community-meta">ACTIVE COMMUNITY CHALLENGES · '+challenges.length+'</div>' +
        (challengesResult.error?'<p class="community-note">Challenges unavailable: '+esc(challengesResult.error.message)+'</p>':
          (challenges.length?challenges.map(ch=>{
            const joined=participation.get(ch.id),starts=new Date(ch.starts_at),ends=new Date(ch.ends_at),open=Date.now()>=starts.getTime()&&Date.now()<=ends.getTime();
            return '<div class="community-card"><div class="community-meta">'+esc(String(ch.metric||"").replace(/_/g," "))+' · '+Number(ch.points||0)+' POINTS</div><h3>'+esc(ch.title)+'</h3><p>'+esc(ch.description||"")+'</p><div class="side-stat"><span>'+Number(ch.target_count||1)+' target · '+starts.toLocaleDateString()+' – '+ends.toLocaleDateString()+'</span><strong>'+(joined?(joined.completed_at?"Completed":'Joined · '+Number(joined.progress||0)+' / '+Number(ch.target_count||1)):(open?"Open":"Not currently open"))+'</strong></div>'+(joined?'<p class="community-note">You are participating. Verified activity or moderator review updates progress.</p>':(open?'<button data-challenge-join="'+esc(ch.id)+'">Join challenge</button>':'<button disabled>Outside participation window</button>'))+'</div>';
          }).join(""):'<p class="community-note">No active challenges have been published yet.</p>')) +
        '</article><p id="v3-challenge-status" class="community-note" aria-live="polite"></p>';
      box.querySelector("#v3-challenge-create")?.addEventListener("submit",async event=>{
        event.preventDefault();
        const form=event.currentTarget,data=new FormData(form),starts=new Date(String(data.get("starts_at"))),ends=new Date(String(data.get("ends_at")));
        const status=document.getElementById("v3-challenge-create-status");
        if(!Number.isFinite(starts.getTime())||!Number.isFinite(ends.getTime())||ends<=starts){status.textContent="Choose a valid end time after the start time.";return;}
        status.textContent="Publishing…";
        const result=await db.from("community_challenges").insert({title:String(data.get("title")).trim(),description:String(data.get("description")||"").trim(),metric:String(data.get("metric")),target_count:Number(data.get("target_count")),points:Number(data.get("points")),starts_at:starts.toISOString(),ends_at:ends.toISOString(),status:"active",created_by:user.id});
        if(result.error){status.textContent=result.error.message;return;}
        await loadChallenges();
      });
      box.onclick=async event=>{
        const team=event.target.closest("[data-team-open]");
        const join=event.target.closest("[data-challenge-join]");
        if(team){document.getElementById("v3-groups-tab")?.click();await openGroup(team.dataset.teamOpen);}
        if(join){
          join.disabled=true;
          const result=await db.from("challenge_participation").insert({challenge_id:join.dataset.challengeJoin,user_id:user.id,progress:0,points_awarded:0});
          if(result.error){join.disabled=false;document.getElementById("v3-challenge-status").textContent=result.error.code==="23505"?"You have already joined this challenge.":result.error.message;return;}
          document.getElementById("v3-challenge-status").textContent="You joined the challenge. Verified activity or moderator review will update progress.";
          await loadChallenges();
        }
      };
    }

    async function loadGoldenCrow() {
      const box=document.getElementById("v3-golden-crow-content");
      if(!box)return;
      const modCheck=user?await db.rpc("is_moderator"):{data:false};
      const moderator=modCheck.data===true&&!modCheck.error;
      const seasonsRes=await db.from("community_golden_crow_seasons").select("award_year,title,description,phase,nominations_open_at,nominations_close_at,voting_open_at,voting_close_at").order("award_year",{ascending:false});
      if(seasonsRes.error){box.textContent="Awards unavailable: "+seasonsRes.error.message;return;}
      const seasons=seasonsRes.data||[];
      if(!seasons.length){
        box.innerHTML='<article class="community-card featured"><h3>The Golden Crow Awards</h3><p>Recognizing leadership, thoughtful conversations, helpful neighbors, local impact, and rising voices across Tacoma and the South Sound.</p><p class="community-note">No award season has been published yet.</p></article>'+(moderator?'<article class="community-card"><h3>Moderator · Create season</h3><form id="gc-create" class="community-form"><label>Award year<input name="year" type="number" min="2026" max="2100" value="2027" required></label><label>Season title<input name="title" value="Golden Crow Awards 2027" maxlength="120" required></label><label>Description<textarea name="description" maxlength="2000"></textarea></label><label>Nominations open<input name="nom_open" type="datetime-local"></label><label>Nominations close<input name="nom_close" type="datetime-local"></label><label>Voting opens<input name="vote_open" type="datetime-local"></label><label>Voting closes<input name="vote_close" type="datetime-local"></label><button>Create draft season</button><p id="gc-status" class="community-note"></p></form></article>':'');
        box.querySelector("#gc-create")?.addEventListener("submit",async e=>{e.preventDefault();const d=new FormData(e.currentTarget),iso=k=>d.get(k)?new Date(String(d.get(k))).toISOString():null;const r=await db.rpc("community_golden_crow_create_season",{p_year:Number(d.get("year")),p_title:String(d.get("title")),p_description:String(d.get("description")||""),p_nominations_open:iso("nom_open"),p_nominations_close:iso("nom_close"),p_voting_open:iso("vote_open"),p_voting_close:iso("vote_close")});document.getElementById("gc-status").textContent=r.error?r.error.message:"Draft season created with five award categories.";if(!r.error)loadGoldenCrow();});
        return;
      }
      let year=seasons[0].award_year;
      box.innerHTML='<article class="community-card featured"><div class="community-meta">TACOMA NIGHTS · COMMUNITY HONORS</div><h3>The Golden Crow Awards</h3><p>Celebrating the people who make our community soar.</p><label>Season<select id="gc-season">'+seasons.map(s=>'<option value="'+s.award_year+'">'+esc(s.title)+' · '+esc(s.phase)+'</option>').join("")+'</select></label><div id="gc-season-panel"></div></article>';
      const panel=box.querySelector("#gc-season-panel");
      async function render(){
        year=Number(box.querySelector("#gc-season").value);
        const season=seasons.find(s=>s.award_year===year);
        const [catR,approvedR,myR,queueR,resR,judgeR]=await Promise.all([
          db.from("community_golden_crow_categories").select("id,category_key,title,description").eq("award_year",year).order("title"),
          db.from("community_golden_crow_public_nominations").select("id,award_category,nominee_name,statement,created_at,is_own_nominee").eq("award_year",year).order("created_at",{ascending:false}),
          user?db.from("community_golden_crow_my_nominations").select("id,award_category,nominee_name,statement,status,created_at").eq("award_year",year).order("created_at",{ascending:false}):Promise.resolve({data:[]}),
          moderator?db.from("community_golden_crow_moderation_queue").select("id,award_category,nominee_name,statement,created_at").eq("award_year",year).order("created_at",{ascending:false}):Promise.resolve({data:[]}),
          db.from("community_golden_crow_public_results").select("final_rank,vote_count,category_title,nominee_name").eq("award_year",year).order("category_title").order("final_rank"),
          user?db.from("community_golden_crow_judges").select("user_id").eq("award_year",year).eq("user_id",user.id).maybeSingle():Promise.resolve({data:null})
        ]);
        if(catR.error||approvedR.error||myR.error||queueR.error){panel.textContent=(catR.error||approvedR.error||myR.error||queueR.error).message;return;}
        const cats=catR.data||[],approved=approvedR.data||[],myNoms=myR.data||[],pending=moderator?(queueR.data||[]):myNoms.filter(n=>n.status==="pending"),results=resR.data||[];
        const totals=await db.from("community_golden_crow_vote_totals").select("nomination_id,vote_count");
        const votes=new Map((totals.data||[]).map(x=>[x.nomination_id,x.vote_count]));
        const judge=!!judgeR.data||moderator;
        let h='<div class="side-stat"><span><strong>'+esc(season.phase)+'</strong><br>Season phase</span><span><strong>'+approved.length+'</strong><br>Approved</span><span><strong>'+pending.length+'</strong><br>Pending</span></div><p class="community-note">'+esc(season.description||"Community recognition across Tacoma and the South Sound.")+'</p>';
        h+='<article class="community-card"><div class="community-meta">AWARD CATEGORIES</div>'+cats.map(x=>'<div class="side-stat"><strong>'+esc(x.title)+'</strong><span>'+approved.filter(n=>n.award_category===x.category_key).length+' nominees</span></div>').join("")+'</article>';
        if(season.phase==="nominations"&&user)h+='<article class="community-card"><h3>Nominate a member</h3><form id="gc-nominate" class="community-form"><label>Find public member<input name="q" required minlength="2" maxlength="60"></label><button type="button" id="gc-find">Search</button><div id="gc-members"></div><input type="hidden" name="nominee"><label>Category<select name="category">'+cats.map(x=>'<option value="'+esc(x.category_key)+'">'+esc(x.title)+'</option>').join("")+'</select></label><label>Why do they deserve recognition?<textarea name="statement" required minlength="30" maxlength="1200"></textarea></label><button>Submit nomination</button><p id="gc-nom-status" class="community-note"></p></form></article>';
        if(approved.length)h+='<article class="community-card"><div class="community-meta">APPROVED NOMINEES</div>'+approved.map(n=>'<div class="community-card"><h3>'+esc(n.nominee_name||"Community Member")+'</h3><p>'+esc(cats.find(x=>x.category_key===n.award_category)?.title||n.award_category)+'</p><p>'+esc(n.statement)+'</p><p class="community-note">'+Number(votes.get(n.id)||0)+' votes</p>'+(user&&season.phase==="voting"&&!n.is_own_nominee?'<button data-gc-vote="'+esc(n.id)+'">Vote</button>':"")+(user&&judge&&["judging","voting"].includes(season.phase)?'<form class="community-form" data-gc-score="'+esc(n.id)+'"><label>Score 1–10<input name="score" type="number" min="1" max="10" required></label><label>Rationale<textarea name="rationale" minlength="20" maxlength="1000" required></textarea></label><button>Save judging score</button></form>':"")+'</div>').join("")+'</article>';
        if(user){const mine=myNoms;if(mine.length)h+='<article class="community-card"><div class="community-meta">MY NOMINATIONS</div>'+mine.map(n=>'<div class="side-stat"><span>'+esc(n.nominee_name||"Member")+'</span><strong>'+esc(n.status)+'</strong></div>').join("")+'</article>';}
        if(results.length)h+='<article class="community-card featured"><div class="community-meta">OFFICIAL GOLDEN CROW RESULTS</div>'+results.map(r=>'<div class="side-stat"><span><strong>#'+r.final_rank+' · '+esc(r.nominee_name)+'</strong><br>'+esc(r.category_title)+'</span><strong>'+Number(r.vote_count)+' votes</strong></div>').join("")+'</article>';
        if(moderator){
          h+='<article class="community-card"><div class="community-meta">MODERATOR · SEASON MANAGEMENT</div><p>Advance the season one phase at a time. Finalization archives the season.</p><div class="community-note">Current phase: '+esc(season.phase)+'</div><div class="row"><button data-gc-phase="nominations">Open nominations</button><button data-gc-phase="judging">Begin judging</button><button data-gc-phase="voting">Open voting</button><button data-gc-phase="closed">Close voting</button><button data-gc-finalize>Finalize & archive</button></div><p id="gc-admin-status" class="community-note"></p></article>';
          if(pending.length)h+='<article class="community-card"><div class="community-meta">PENDING NOMINATIONS</div>'+pending.map(n=>'<div class="community-card"><h3>'+esc(labels[n.nominee_user_id]||"Member")+' · '+esc(n.award_category)+'</h3><p>'+esc(n.statement)+'</p><button data-gc-review="approved" data-gc-id="'+esc(n.id)+'">Approve</button> <button data-gc-review="rejected" data-gc-id="'+esc(n.id)+'">Reject</button></div>').join("")+'</article>';
          h+='<article class="community-card"><h3>Assign a judge</h3><form id="gc-judge-search" class="community-form"><label>Member name or username<input name="q" minlength="2" required></label><button>Search</button></form><div id="gc-judge-results"></div></article>';
          h+='<article class="community-card"><h3>Create another award season</h3><form id="gc-create-next" class="community-form"><label>Year<input name="year" type="number" min="2026" max="2100" value="'+(year+1)+'" required></label><label>Season title<input name="title" maxlength="120" value="Golden Crow Awards '+(year+1)+'" required></label><label>Description<textarea name="description" maxlength="2000"></textarea></label><button>Create draft season</button></form></article>';
        }
        panel.innerHTML=h;
        panel.querySelector("#gc-create-next")?.addEventListener("submit",async e=>{e.preventDefault();const form=e.currentTarget,d=new FormData(form);const r=await db.rpc("community_golden_crow_create_season",{p_year:Number(d.get("year")),p_title:String(d.get("title")),p_description:String(d.get("description")||""),p_nominations_open:null,p_nominations_close:null,p_voting_open:null,p_voting_close:null});const p=document.createElement("p");p.className="community-note";p.textContent=r.error?r.error.message:"Draft season created.";form.append(p);if(!r.error)await loadGoldenCrow();});
        panel.querySelector("#gc-find")?.addEventListener("click",async()=>{const d=new FormData(panel.querySelector("#gc-nominate")),q=String(d.get("q")).trim().replace(/[,%()]/g,"");const out=panel.querySelector("#gc-members");const r=await db.from("member_profiles").select("user_id,display_name,username").eq("is_private",false).eq("profile_visibility","public").neq("user_id",user.id).or("display_name.ilike.%"+q+"%,username.ilike.%"+q+"%").limit(15);out.innerHTML=(r.data||[]).map(p=>'<button type="button" data-gc-member="'+esc(p.user_id)+'">'+esc(p.display_name||p.username||"Member")+'</button>').join("")||'<p class="community-note">No public profiles found.</p>';out.querySelectorAll("[data-gc-member]").forEach(b=>b.onclick=()=>{panel.querySelector('[name="nominee"]').value=b.dataset.gcMember;out.textContent="Selected: "+b.textContent;});});
        panel.querySelector("#gc-nominate")?.addEventListener("submit",async e=>{e.preventDefault();const d=new FormData(e.currentTarget),nominee=String(d.get("nominee")||"");const out=panel.querySelector("#gc-nom-status");if(!nominee){out.textContent="Search and select a public member first.";return;}const r=await db.from("community_golden_crow_nominations").insert({award_year:year,award_category:String(d.get("category")),nominee_user_id:nominee,nominator_user_id:user.id,statement:String(d.get("statement")).trim(),status:"pending"});out.textContent=r.error?r.error.message:"Nomination submitted for review.";if(!r.error)await render();});
        panel.querySelectorAll("[data-gc-vote]").forEach(b=>b.onclick=async()=>{b.disabled=true;const r=await db.from("community_golden_crow_votes").insert({nomination_id:b.dataset.gcVote,voter_user_id:user.id});if(r.error){b.disabled=false;b.textContent=r.error.code==="23505"?"Already voted":"Vote failed";b.title=r.error.message;return;}await render();});
        panel.querySelectorAll("[data-gc-score]").forEach(form=>form.onsubmit=async e=>{e.preventDefault();const d=new FormData(form),r=await db.rpc("community_golden_crow_submit_judging_score",{p_nomination_id:form.dataset.gcScore,p_score:Number(d.get("score")),p_rationale:String(d.get("rationale")).trim()});const p=document.createElement("p");p.className="community-note";p.textContent=r.error?r.error.message:"Judging score saved.";form.append(p);});
        panel.querySelectorAll("[data-gc-review]").forEach(b=>b.onclick=async()=>{b.disabled=true;const r=await db.rpc("community_golden_crow_review_nomination",{p_nomination_id:b.dataset.gcId,p_status:b.dataset.gcReview,p_note:null});if(r.error){b.disabled=false;b.title=r.error.message;return;}await render();});
        panel.querySelectorAll("[data-gc-phase]").forEach(b=>b.onclick=async()=>{const r=await db.rpc("community_golden_crow_set_phase",{p_year:year,p_phase:b.dataset.gcPhase});const p=panel.querySelector("#gc-admin-status");if(r.error){p.textContent=r.error.message;return;}await render();});
        panel.querySelector("[data-gc-finalize]")?.addEventListener("click",async()=>{const r=await db.rpc("community_golden_crow_finalize_season",{p_year:year});const p=panel.querySelector("#gc-admin-status");if(r.error){p.textContent=r.error.message;return;}p.textContent="Archived. "+Number(r.data||0)+" results created.";await render();});
        panel.querySelector("#gc-judge-search")?.addEventListener("submit",async e=>{e.preventDefault();const q=String(new FormData(e.currentTarget).get("q")).trim().replace(/[,%()]/g,"");const out=panel.querySelector("#gc-judge-results");const r=await db.from("member_profiles").select("user_id,display_name,username").eq("is_private",false).neq("user_id",user.id).or("display_name.ilike.%"+q+"%,username.ilike.%"+q+"%").limit(15);out.innerHTML=(r.data||[]).map(p=>'<div class="side-stat"><span>'+esc(p.display_name||"Member")+'</span><button data-gc-assign="'+esc(p.user_id)+'">Assign</button></div>').join("")||'<p class="community-note">No visible profiles found.</p>';out.querySelectorAll("[data-gc-assign]").forEach(b=>b.onclick=async()=>{const a=await db.rpc("community_golden_crow_assign_judge",{p_year:year,p_user_id:b.dataset.gcAssign});b.textContent=a.error?"Failed":"Assigned";b.disabled=!a.error;if(a.error)b.title=a.error.message;});});
      }
      box.querySelector("#gc-season").addEventListener("change",render);
      await render();
    }

    async function loadGroups() {
      const box = document.getElementById("v3-groups-content");
      if (!box) return;
      if (!user) {
        box.innerHTML = '<p class="community-note">Sign in to discover groups, join local communities, or create a group.</p>';
        return;
      }
      box.innerHTML = '<p class="community-note">Loading groups and clubs…</p>';
      const [groupsResult, mineResult] = await Promise.all([
        db.from("member_groups").select("id,name,slug,description,visibility,owner_id,created_at").eq("status","active").eq("visibility","public").order("name").limit(100),
        db.from("group_members").select("group_id,status,role").eq("user_id",user.id)
      ]);
      if (groupsResult.error) {
        box.innerHTML = '<p class="community-note">Groups could not be loaded: ' + esc(groupsResult.error.message) + '</p>';
        return;
      }
      const memberships = new Map((mineResult.data || []).map(row => [row.group_id,row]));
      const groups = groupsResult.data || [];
      box.innerHTML =
        '<article class="community-card featured"><div class="community-meta">CREATE A COMMUNITY GROUP</div>' +
        '<form id="v3-create-group-form" class="community-form">' +
        '<label>Group name<input name="name" maxlength="80" minlength="3" required placeholder="e.g. Tacoma Creators Network"></label>' +
        '<label>Description<textarea name="description" maxlength="2000" placeholder="What brings this group together?"></textarea></label>' +
        '<label>Visibility<select name="visibility"><option value="public">Public — discoverable by members</option><option value="private">Private — owner and invited members only</option></select></label>' +
        '<button type="submit">Create group</button><p id="v3-group-create-status" class="community-note" aria-live="polite"></p></form></article>' +
        '<div class="community-meta">DISCOVER GROUPS · ' + groups.length + ' ACTIVE</div>' +
        (groups.length ? groups.map(group => {
          const membership = memberships.get(group.id);
          const action = membership?.status === "active"
            ? '<button class="primary" data-group-open="' + esc(group.id) + '">Open group</button>'
            : membership?.status === "pending"
              ? '<button disabled>Join request pending</button>'
              : '<button class="primary" data-group-join="' + esc(group.id) + '">Join group</button>';
          return '<article class="community-card"><div class="community-meta">PUBLIC GROUP</div><h3>' + esc(group.name) + '</h3><p>' + esc(group.description || "A Tacoma Nights member group.") + '</p><div class="community-actions">' + action + '</div></article>';
        }).join("") : '<div class="community-empty">No public groups have been created yet. Start the first Tacoma Nights group.</div>') +
        '<section id="v3-group-detail" class="community-card" hidden></section>';

      box.querySelector("#v3-create-group-form")?.addEventListener("submit", async event => {
        event.preventDefault();
        const form = event.currentTarget;
        const data = new FormData(form);
        const name = String(data.get("name") || "").trim();
        const slugBase = name.toLowerCase().replace(/[^a-z0-9]+/g,"-").replace(/^-|-$/g,"").slice(0,60);
        const slug = slugBase + "-" + (window.crypto?.randomUUID ? window.crypto.randomUUID().slice(0,8) : String(Date.now()).slice(-8));
        const status = document.getElementById("v3-group-create-status");
        status.textContent = "Creating group…";
        const result = await db.from("member_groups").insert({
          name, slug, description: String(data.get("description") || "").trim(),
          visibility: String(data.get("visibility") || "public"), owner_id: user.id, status: "active"
        }).select("id").single();
        if (result.error) { status.textContent = result.error.message; return; }
        const ownerMembership = await db.from("group_members").insert({group_id:result.data.id,user_id:user.id,role:"member",status:"active"});
        if (ownerMembership.error) { status.textContent = "Group created, but owner membership could not be initialized: " + ownerMembership.error.message; return; }
        await db.from("member_activity").insert({actor_id:user.id,activity_type:"group_created",group_id:result.data.id,summary:"Created a community group",visibility:"public"});
        await loadGroups();
      });

      box.onclick = async event => {
        const join = event.target.closest("[data-group-join]");
        const open = event.target.closest("[data-group-open]");
        if (join) {
          join.disabled = true;
          const result = await db.from("group_members").insert({group_id:join.dataset.groupJoin,user_id:user.id,role:"member",status:"active"});
          if (result.error) { join.disabled = false; join.textContent = result.error.code === "23505" ? "Already joined" : "Try again"; join.title = result.error.message; return; }
          await db.from("member_activity").insert({actor_id:user.id,activity_type:"group_joined",group_id:join.dataset.groupJoin,summary:"Joined a community group",visibility:"public"});
          await loadGroups();
        } else if (open) {
          await openGroup(open.dataset.groupOpen);
        }
      };
    }

    async function openGroup(groupId) {
      const detail = document.getElementById("v3-group-detail");
      if (!detail) return;
      detail.hidden = false;
      detail.innerHTML = '<p class="community-note">Loading group discussion…</p>';
      const [groupResult, membershipResult, postsResult] = await Promise.all([
        db.from("member_groups").select("id,name,description,visibility,owner_id").eq("id",groupId).maybeSingle(),
        db.from("group_members").select("status,role").eq("group_id",groupId).eq("user_id",user.id).maybeSingle(),
        db.from("group_posts").select("id,author_id,body,created_at").eq("group_id",groupId).eq("status","published").order("created_at",{ascending:false}).limit(40)
      ]);
      if (groupResult.error || !groupResult.data) { detail.textContent = groupResult.error?.message || "This group is unavailable."; return; }
      const group = groupResult.data;
      const isMember = membershipResult.data?.status === "active";
      const posts = postsResult.data || [];
      let names = {};
      if (posts.length) {
        const ids = [...new Set(posts.map(post => post.author_id))];
        const profiles = await db.from("member_profiles").select("user_id,display_name").in("user_id",ids);
        names = Object.fromEntries((profiles.data || []).map(profile => [profile.user_id,profile.display_name || "Member"]));
      }
      detail.innerHTML =
        '<div class="community-meta">GROUP DISCUSSION · ' + esc(group.visibility) + '</div><h3>' + esc(group.name) + '</h3><p>' + esc(group.description || "") + '</p>' +
        (postsResult.error ? '<p class="community-note">Posts could not be loaded: ' + esc(postsResult.error.message) + '</p>' :
          (posts.length ? posts.map(post => '<article class="community-card"><div class="community-meta">' + esc(names[post.author_id] || "Community member") + ' · ' + new Date(post.created_at).toLocaleString() + '</div><p>' + esc(post.body) + '</p></article>').join("") : '<p class="community-note">No posts yet. Start the conversation when you are a member.</p>')) +
        (isMember ? '<form id="v3-group-post-form" class="community-form"><label>Share with this group<textarea name="body" maxlength="5000" required placeholder="Write a group update…"></textarea></label><button type="submit">Publish group post</button><p id="v3-group-post-status" class="community-note" aria-live="polite"></p></form>' :
          '<p class="community-note">Join this public group to publish posts and participate in its discussion.</p>') +
        '<div class="community-actions"><button type="button" data-group-close>Close group</button></div>';
      detail.querySelector("[data-group-close]")?.addEventListener("click", () => { detail.hidden = true; });
      detail.querySelector("#v3-group-post-form")?.addEventListener("submit", async event => {
        event.preventDefault();
        const form = event.currentTarget;
        const body = String(new FormData(form).get("body") || "").trim();
        const status = document.getElementById("v3-group-post-status");
        status.textContent = "Publishing…";
        const result = await db.from("group_posts").insert({group_id:groupId,author_id:user.id,body,status:"published"});
        if (result.error) { status.textContent = result.error.message; return; }
        await db.from("member_activity").insert({actor_id:user.id,activity_type:"group_post",group_id:groupId,summary:"Shared a group post",visibility:"members"});
        await openGroup(groupId);
      });
    }

    async function loadHonors() {
      const box = document.getElementById("v3-honors-content");
      if (!box) return;
      box.innerHTML = '<p class="community-note">Loading community honors…</p>';
      const [leaders, awards, badgesResult, badgeAwardsResult] = await Promise.all([
        db.from("member_leaderboard").select("user_id,display_name,total_points,achievements_earned,challenges_completed").order("total_points", {ascending:false}).limit(20),
        user ? db.from("member_achievement_awards").select("achievement_id,awarded_at").eq("user_id", user.id).order("awarded_at", {ascending:false}).limit(50) : Promise.resolve({data:[]}),
        db.from("member_badges").select("id,name,description,icon,slug").order("name").limit(100),
        user ? db.from("member_badge_awards").select("badge_id,awarded_at,note").eq("user_id",user.id).order("awarded_at",{ascending:false}).limit(100) : Promise.resolve({data:[]})
      ]);
      if (leaders.error) { box.textContent = "The leaderboard is temporarily unavailable: " + leaders.error.message; return; }
      const awardRows = awards.data || [];
      let achievements = [];
      if (awardRows.length) {
        const ids = [...new Set(awardRows.map(row => row.achievement_id))];
        const result = await db.from("member_achievements").select("id,name,description,icon").in("id", ids);
        achievements = result.data || [];
      }
      const achievementMap = new Map(achievements.map(item => [item.id, item]));
      const leaderboard = leaders.data || [];
      box.innerHTML =
        '<article class="community-card featured"><div class="community-meta">COMMUNITY LEADERBOARD · TOP 20</div>' +
        '<p class="community-note">Rankings use verified points and achievement totals from the membership platform.</p>' +
        (leaderboard.length ? leaderboard.map((person, index) =>
          '<div class="side-stat"><span><strong style="color:#fff">#' + (index + 1) + ' ' + esc(person.display_name || "Community Member") +
          '</strong><br><span class="community-meta">' + Number(person.achievements_earned || 0) + ' achievements · ' +
          Number(person.challenges_completed || 0) + ' challenges</span></span><strong>' +
          Number(person.total_points || 0).toLocaleString() + ' pts</strong></div>').join("") :
          '<p class="community-note">No leaderboard activity is available yet.</p>') + '</article>' +
        '<article class="community-card"><div class="community-meta">MY ACHIEVEMENTS</div>' +
        (!user ? '<p class="community-note">Sign in to view achievements awarded to your account.</p>' :
          (awards.error ? '<p class="community-note">Your achievements could not be loaded: ' + esc(awards.error.message) + '</p>' :
            (awardRows.length ? awardRows.map(row => {
              const item = achievementMap.get(row.achievement_id) || {};
              return '<div class="side-stat"><span><strong>' + esc(item.name || "Community achievement") +
                '</strong><br><span class="community-note">' + esc(item.description || "") + '</span></span><span>' +
                esc(item.icon || "★") + '</span></div>';
            }).join("") : '<p class="community-note">Your achievement shelf is ready. Keep participating to earn community recognition.</p>'))) +
        '</article>' +
        '<article class="community-card"><div class="community-meta">BADGE LIBRARY & RECOGNITION</div>' +
        (badgesResult.error?'<p class="community-note">Badge catalogue unavailable: '+esc(badgesResult.error.message)+'</p>':
          ((badgesResult.data||[]).length?(badgesResult.data||[]).map(b=>{
            const earned=(badgeAwardsResult.data||[]).find(a=>a.badge_id===b.id);
            return '<div class="side-stat"><span><strong>'+esc(b.icon||"✦")+' '+esc(b.name)+'</strong><br><span class="community-note">'+esc(b.description||"")+'</span></span><strong>'+(earned?"Earned":"Available")+'</strong></div>';
          }).join(""):'<p class="community-note">The badge library is being prepared.</p>'))+
        (badgeAwardsResult.error?'<p class="community-note">Your badge awards could not be loaded: '+esc(badgeAwardsResult.error.message)+'</p>':"")+
        '</article>';
    }
    async function loadControls() {
      const box = document.getElementById("v3-controls-content");
      if (!box) return;
      if (!user) {
        box.innerHTML = '<p class="community-note">Sign in to manage profile privacy and connection requests.</p>';
        return;
      }
      box.innerHTML = '<p class="community-note">Loading member privacy and connections…</p>';
      const [profileResult,incomingResult,outgoingResult] = await Promise.all([
        db.from("member_profiles").select("user_id,display_name,username,is_private,profile_visibility").eq("user_id",user.id).maybeSingle(),
        db.from("member_follows").select("follower_id,created_at").eq("followed_id",user.id).eq("status","pending").order("created_at",{ascending:false}).limit(50),
        db.from("member_follows").select("followed_id,status,created_at").eq("follower_id",user.id).order("created_at",{ascending:false}).limit(100)
      ]);
      const profile = profileResult.data || {};
      const incoming = incomingResult.data || [];
      const outgoing = outgoingResult.data || [];
      const profileIds = [...new Set([...incoming.map(x=>x.follower_id),...outgoing.map(x=>x.followed_id)])];
      let profileNames = {};
      if (profileIds.length) {
        const names = await db.from("member_profiles").select("user_id,display_name,username").in("user_id",profileIds);
        profileNames = Object.fromEntries((names.data || []).map(x=>[x.user_id,x]));
      }
      box.innerHTML =
        '<article class="community-card featured"><div class="community-meta">PROFILE PRIVACY</div>' +
        '<form id="v3-privacy-form" class="community-form">' +
        '<label>Profile visibility<select name="profile_visibility"><option value="public" '+(profile.profile_visibility==="public"?"selected":"")+'>Public</option><option value="members" '+(profile.profile_visibility==="members"||!profile.profile_visibility?"selected":"")+'>Signed-in members</option><option value="private" '+(profile.profile_visibility==="private"?"selected":"")+'>Private</option></select></label>' +
        '<label><span><input type="checkbox" name="is_private" style="width:auto" '+(profile.is_private?"checked":"")+'> Hide my profile from member discovery</span></label>' +
        '<button type="submit">Save privacy settings</button><p id="v3-privacy-status" class="community-note" aria-live="polite"></p></form>' +
        '<p class="community-note">Private profiles are excluded from member discovery. Profile privacy is enforced by the database access policies.</p></article>' +
        '<article class="community-card"><div class="community-meta">FOLLOW REQUESTS · '+incoming.length+' PENDING</div>' +
        (incomingResult.error?'<p class="community-note">Requests unavailable: '+esc(incomingResult.error.message)+'</p>':
          (incoming.length?incoming.map(x=>'<div class="side-stat"><span><strong>'+esc(profileNames[x.follower_id]?.display_name||profileNames[x.follower_id]?.username||"Member")+'</strong><br><span class="community-note">Requested '+new Date(x.created_at).toLocaleDateString()+'</span></span><span><button data-follow-response="accepted" data-follow-user="'+esc(x.follower_id)+'">Accept</button> <button data-follow-response="blocked" data-follow-user="'+esc(x.follower_id)+'">Block</button></span></div>').join(""):'<p class="community-note">No pending follow requests.</p>')) +
        '</article>' +
        '<article class="community-card"><div class="community-meta">FIND MEMBERS</div>' +
        '<form id="v3-member-search" class="community-form"><label>Search by display name or username<input name="query" maxlength="60" required placeholder="Search members"></label><button type="submit">Search members</button></form><div id="v3-member-search-results"></div></article>' +
        '<article class="community-card"><div class="community-meta">MY CONNECTIONS · '+outgoing.length+'</div>' +
        (outgoingResult.error?'<p class="community-note">Connections unavailable: '+esc(outgoingResult.error.message)+'</p>':
          (outgoing.length?outgoing.map(x=>'<div class="side-stat"><span><strong>'+esc(profileNames[x.followed_id]?.display_name||profileNames[x.followed_id]?.username||"Member")+'</strong><br><span class="community-note">'+esc(x.status)+'</span></span><button data-follow-remove="'+esc(x.followed_id)+'">Remove</button></div>').join(""):'<p class="community-note">You have not followed any members yet.</p>')) +
        '</article>';

      box.querySelector("#v3-privacy-form")?.addEventListener("submit",async event=>{
        event.preventDefault();
        const form=event.currentTarget,data=new FormData(form),visibility=String(data.get("profile_visibility")||"members"),isPrivate=data.get("is_private")==="on"||visibility==="private";
        const result=await db.from("member_profiles").upsert({user_id:user.id,profile_visibility:visibility,is_private:isPrivate},{onConflict:"user_id"});
        document.getElementById("v3-privacy-status").textContent=result.error?result.error.message:"Privacy settings saved.";
      });
      box.querySelector("#v3-member-search")?.addEventListener("submit",async event=>{
        event.preventDefault();
        const query=String(new FormData(event.currentTarget).get("query")||"").trim().replace(/[,%()]/g,"");
        const results=document.getElementById("v3-member-search-results");
        if(query.length<2){results.textContent="Enter at least two characters.";return;}
        results.innerHTML='<p class="community-note">Searching…</p>';
        const found=await db.from("member_profiles").select("user_id,display_name,username,bio").eq("is_private",false).neq("user_id",user.id).or("display_name.ilike.%"+query+"%,username.ilike.%"+query+"%").limit(15);
        if(found.error){results.textContent="Search unavailable: "+found.error.message;return;}
        const existing=new Set(outgoing.map(x=>x.followed_id));
        results.innerHTML=(found.data||[]).map(x=>'<div class="side-stat"><span><strong>'+esc(x.display_name||"Member")+'</strong><br><span class="community-note">'+esc(x.username?"@"+x.username:"")+'</span></span>'+(existing.has(x.user_id)?'<span class="community-note">Following / requested</span>':'<button data-follow-add="'+esc(x.user_id)+'">Follow</button>')+'</div>').join("")||'<p class="community-note">No public member profiles matched that search.</p>';
      });
      box.onclick=async event=>{
        const response=event.target.closest("[data-follow-response]");
        const remove=event.target.closest("[data-follow-remove]");
        const add=event.target.closest("[data-follow-add]");
        if(response){
          const result=await db.from("member_follows").update({status:response.dataset.followResponse,updated_at:new Date().toISOString()}).eq("follower_id",response.dataset.followUser).eq("followed_id",user.id).eq("status","pending");
          if(result.error){response.textContent="Retry";response.title=result.error.message;return;}
          await loadControls();
        }else if(remove){
          const result=await db.from("member_follows").delete().eq("follower_id",user.id).eq("followed_id",remove.dataset.followRemove);
          if(result.error){remove.title=result.error.message;return;}
          await loadControls();
        }else if(add){
          const result=await db.from("member_follows").insert({follower_id:user.id,followed_id:add.dataset.followAdd,status:"pending"});
          if(result.error){add.textContent=result.error.code==="23505"?"Requested":"Retry";add.title=result.error.message;return;}
          add.textContent="Requested";add.disabled=true;
        }
      };
    }
    const refresh = async () => {
      const {data, error} = await db.auth.getUser();
      if (error) { status(error.message); return; }
      user = data.user || null;
    };
    db.auth.onAuthStateChange(() => refresh().then(() => {
      if (document.querySelector('[data-panel="honors"]:not(.community-hidden)')) loadHonors();
      if (document.querySelector('[data-panel="controls"]:not(.community-hidden)')) loadControls();
      if (document.querySelector('[data-panel="groups"]:not(.community-hidden)')) loadGroups();
      if (document.querySelector('[data-panel="challenges"]:not(.community-hidden)')) loadChallenges();
    }));
    refresh();
  };
  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", boot);
  else boot();
})();