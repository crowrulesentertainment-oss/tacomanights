/* Privacy-minimal analytics for the Tacoma Nights invitation page. */
(() => {
  "use strict";
  const REFERRAL_KEY = "tn_invite_referral";
  const VISITOR_KEY = "tn_invite_visitor_id";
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
  const client = window.TACOMA_SUPABASE;
  if (id && client) {
    client.rpc("tn_track_invite_visit",{p_visitor_id:id})
      .then(({error})=>{if(error)console.warn("Invite analytics could not record this visit:",error.message);})
      .catch(error=>console.warn("Invite analytics unavailable:",error));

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
