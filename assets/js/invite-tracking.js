/* Privacy-minimal analytics for the Tacoma Nights invitation page. */
(async () => {
  "use strict";
  const REFERRAL_KEY = "tn_invite_referral";
  const VISITOR_KEY = "tn_invite_visitor_id";
  const EXCLUDE_KEY = "tn_invite_analytics_excluded";
  const client = window.TACOMA_SUPABASE;

  // Honor a verified exclusion already established in this browser.
  try {
    if (localStorage.getItem(EXCLUDE_KEY) === "1") return;
  } catch (_) {}

  // Mission Control and invite.html share the same GitHub Pages origin.
  // Verify the signed-in account against both Tacoma Nights admin RPCs:
  // tn_is_admin() (active administrator membership) and
  // tn_is_site_admin() (the site-admin allowlist).
  if (client?.auth?.getSession && client?.rpc) {
    try {
      let { data, error } = await client.auth.getSession();
      let user = !error ? data?.session?.user : null;
      if (!user && client.auth.getUser) {
        const current = await client.auth.getUser();
        if (!current.error) user = current.data?.user || null;
      }
      if (user) {
        const checks = await Promise.all([
          client.rpc("tn_is_admin"),
          client.rpc("tn_is_site_admin")
        ]);
        const isAdmin = checks.some(result => !result.error && result.data === true);
        if (isAdmin) {
          try { localStorage.setItem(EXCLUDE_KEY, "1"); } catch (_) {}
          return;
        }
        // A failed RPC must not be treated as proof that the visitor is non-admin.
        if (checks.every(result => result.error)) {
          console.warn("Tacoma Nights admin analytics exclusion could not be verified; tracking was skipped for safety.");
          return;
        }
      }
    } catch (error) {
      console.warn("Could not verify invitation analytics exclusion; tracking was skipped for safety:", error);
      return;
    }
  }

  try { localStorage.setItem(REFERRAL_KEY, "invite.html"); } catch (_) {}
  function visitorId() {
    try {
      let id = localStorage.getItem(VISITOR_KEY);
      if (id) return id;
      if (window.crypto && typeof crypto.randomUUID === "function") id = crypto.randomUUID();
      else {
        const bytes = new Uint8Array(16);
        crypto.getRandomValues(bytes);
        bytes[6] = (bytes[6] & 15) | 64;
        bytes[8] = (bytes[8] & 63) | 128;
        id = [...bytes].map((b,i)=>((i===4||i===6||i===8||i===10)?"-":"")+b.toString(16).padStart(2,"0")).join("");
      }
      localStorage.setItem(VISITOR_KEY,id);
      return id;
    } catch (_) { return null; }
  }
  const id = visitorId();
  if (id && client) {
    const params = new URLSearchParams(location.search);
    const clean = (value, max=120) => String(value||"").replace(/[<>\\u0000-\\u001f]/g,"").trim().slice(0,max) || null;
    let referrerDomain = null;
    try { if (document.referrer) referrerDomain = new URL(document.referrer).hostname.replace(/^www\\./i,"").toLowerCase(); } catch (_) {}
    const socialHosts = ["facebook.com","instagram.com","tiktok.com","youtube.com","youtu.be","x.com","twitter.com","linkedin.com","reddit.com","threads.net","pinterest.com"];
    const isSocial = referrerDomain && socialHosts.some(host => referrerDomain === host || referrerDomain.endsWith("."+host));
    const source = clean(params.get("utm_source"),80) || referrerDomain || "direct";
    const medium = clean(params.get("utm_medium"),80) || (source === "direct" ? "direct" : isSocial ? "organic_social" : "referral");
    const campaign = clean(params.get("utm_campaign"),120);
    const attribution = {
      p_visitor_id:id,
      p_source_label:source.toLowerCase(),
      p_channel:medium.toLowerCase(),
      p_medium:medium.toLowerCase(),
      p_campaign:campaign,
      p_referrer_domain:referrerDomain
    };
    client.rpc("tn_track_invite_attribution",attribution)
      .then(({error})=>{if(error)console.warn("Invite source attribution could not be recorded:",error.message);})
      .catch(error=>console.warn("Invite source attribution unavailable:",error));

    // Live presence heartbeat: count this browser as active on invite.html for five minutes.
    const heartbeat = () => client.rpc("tn_track_site_visit",{
      p_visitor_id:id,
      p_page_path:location.pathname.slice(0,240)
    }).then(({error})=>{
      if(error)console.warn("Invite live visitor heartbeat failed:",error.message);
    }).catch(error=>console.warn("Invite live visitor heartbeat unavailable:",error));
    heartbeat();
    window.setInterval(heartbeat,60000);
    document.addEventListener("visibilitychange",()=>{if(!document.hidden)heartbeat();});
  }
})();