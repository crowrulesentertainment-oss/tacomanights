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
      });
    };
    tab("honors", "Honors & leaderboard");
    tab("controls", "Member controls");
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