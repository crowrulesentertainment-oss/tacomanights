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
      });
    };
    tab("honors", "Honors & leaderboard");
    tab("controls", "Member controls");
    tab("groups", "Groups & clubs");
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
      const [leaders, awards] = await Promise.all([
        db.from("member_leaderboard").select("user_id,display_name,total_points,achievements_earned,challenges_completed").order("total_points", {ascending:false}).limit(20),
        user ? db.from("member_achievement_awards").select("achievement_id,awarded_at").eq("user_id", user.id).order("awarded_at", {ascending:false}).limit(50) : Promise.resolve({data:[]})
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
            }).join("") : '<p class="community-note">Your achievement shelf is ready. Keep participating to earn community recognition.</p>')) +
        '</article>';
    }
    async function loadControls() {
      const box = document.getElementById("v3-controls-content");
      if (!box) return;
      box.innerHTML = user
        ? '<p class="community-note">Member privacy controls are being connected to the new membership database. Your existing account and profile remain available; mute and block controls are temporarily paused during this transition.</p>'
        : '<p class="community-note">Sign in to view member privacy settings.</p>';
    }
    const refresh = async () => {
      const {data, error} = await db.auth.getUser();
      if (error) { status(error.message); return; }
      user = data.user || null;
    };
    root.addEventListener("click", event => {
      const button = event.target.closest("[data-tab]");
      if (button?.dataset.tab === "honors") loadHonors();
      if (button?.dataset.tab === "controls") loadControls();
      if (button?.dataset.tab === "groups") loadGroups();
    });
    db.auth.onAuthStateChange(() => refresh().then(() => {
      if (document.querySelector('[data-panel="honors"]:not(.community-hidden)')) loadHonors();
      if (document.querySelector('[data-panel="controls"]:not(.community-hidden)')) loadControls();
    }));
    refresh();
  };
  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", boot);
  else boot();
})();