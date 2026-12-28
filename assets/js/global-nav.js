(()=> {
  if (window.__TN_SITE_NAV_V2) return;
  window.__TN_SITE_NAV_V2 = true;

  const script = document.currentScript;
  const root = new URL('../../', script.src);
  const url = (path) => {
    if (/^(mailto:|https?:|tel:)/i.test(path)) return path;
    return new URL(String(path).replace(/^\/+/, ''), root).href;
  };
  const normalizePath = (value) => (value.replace(/\/+$/, '') || root.pathname.replace(/\/+$/, '')).toLowerCase();
  const currentPath = normalizePath(location.pathname);
  const isCurrentPage = (path) => {
    if (/^(mailto:|https?:|tel:)/i.test(path)) return false;
    const targetPath = normalizePath(new URL(url(path)).pathname);
    const homeAliases = [normalizePath(root.pathname), normalizePath(url('index.html')), normalizePath(url('index.html'))];
    return targetPath === currentPath || (homeAliases.includes(targetPath) && homeAliases.includes(currentPath));
  };

  const defaultGroups = [
    ['Watch', [['Episode Archive','episodes.html'],['Live Center','live.html'],['Newsroom','newsroom.html']]],
    ['Programming', [['Weekly Schedule','schedule.html'],['All Segments','segments.html'],['People’s Perspective','segments/peoples-perspective.html'],['Teenager Perspective','segments/teenager-perspective.html'],['Cool Perspective','segments/cool-perspective.html'],['Weekly Lineup','segments/weekly-lineup.html']]],
    ['Community', [['Community Hub','community.html'],['Events Around the 253','events.html'],['Crew & Admins','crew.html'],['Community Impact','community-impact.html'],['Community Partners','partners.html'],['Community Resources','governance-resource-exchange.html'],['Joint Projects','governance-joint-projects.html'],['Public Accountability','governance-transparency.html'],['Community Participation','governance-participation.html']]],
    ['Get Involved', [['Share Your Story','community.html'],['Become a Remote Host','production/remote-host/application.html'],['Volunteer Center','volunteer-center.html'],['Volunteer Training','volunteer-training.html'],['Leadership Pathways','volunteer-pathways.html'],['Volunteer Network','volunteer-network.html'],['Service Marketplace','service-marketplace.html'],['Partner Portal','partner-portal.html'],['Partner Invitation','partner-invite.html']]],
    ['About', [['About Tacoma Nights','about.html'],['Contact Us','contact.html'],['Email CrowRules','mailto:crowrulesentertainment@gmail.com']]]
  ];
  let groups = defaultGroups;

  const header = document.createElement('header');
  header.className = 'site-header tn-site-header';
  header.innerHTML = `
    <div class="tn-header-inner">
      <a class="tn-brand" href="${url('index.html')}" aria-label="Tacoma Nights home">
        <span class="tn-brand-mark" aria-hidden="true">✦</span>
        <span class="tn-brand-copy">TACOMA NIGHTS<small>YOUR CITY · YOUR STORIES · YOUR WORLD</small></span>
      </a>
      <button class="tn-menu-toggle" type="button" aria-expanded="false" aria-controls="tn-primary-nav">
        <span class="tn-menu-label">MENU</span><span aria-hidden="true">☰</span>
      </button>
      <nav class="tn-nav-links" id="tn-primary-nav" aria-label="Primary navigation"></nav>
    </div>`;

  const nav = header.querySelector('#tn-primary-nav');
  const memberNav = document.createElement('div');
  memberNav.className = 'tn-member-nav';
  memberNav.innerHTML = `
    <a class="tn-signin" href="${url('membership.html?mode=login')}">Sign in</a>
    <a class="tn-join" href="${url('membership.html?mode=signup')}">Join free</a>
    <a class="tn-member-hub" href="${url('members.html')}" hidden>Member hub</a>
    <a class="tn-member-referrals" href="${url('member-referrals.html')}" hidden>Invite friends</a>
    <button class="tn-signout" type="button" hidden>Sign out</button>`;

  function renderNavigation() {
    const home = `<a class="tn-home-link" href="${url('index.html')}" ${isCurrentPage('home.html') || isCurrentPage('index.html') ? 'aria-current="page"' : ''}>Home</a>`;
    const orderedGroups = [...groups].sort(([a],[b]) => (String(a).trim().toLowerCase() === 'shop' ? 1 : 0) - (String(b).trim().toLowerCase() === 'shop' ? 1 : 0));
    const menus = orderedGroups.map(([name, items]) => {
      if (String(name).toLowerCase() === 'shop' && items.length === 1) {
        const [label, href] = items[0];
        return `<a class="tn-shop-link tn-get-involved" href="${url(href)}" ${isCurrentPage(href) ? 'aria-current="page"' : ''}>${label}</a>`;
      }
      return `<details class="tn-nav-group">
        <summary>${name}</summary>
        <div class="tn-nav-dropdown">${items.map(([label, href]) => `<a href="${url(href)}" ${isCurrentPage(href) ? 'aria-current="page"' : ''}>${label}</a>`).join('')}</div>
      </details>`;
    }).join('');
    nav.innerHTML = home + menus +
      `<a class="tn-get-involved" href="${url('community.html')}">Get involved <span aria-hidden="true">↗</span></a>`;
    nav.append(memberNav);
    nav.querySelectorAll('.tn-nav-group').forEach(group => {
      const summary = group.querySelector('summary');
      summary.setAttribute('aria-haspopup','true');
      summary.setAttribute('aria-expanded','false');
      group.addEventListener('toggle', () => {
        summary.setAttribute('aria-expanded', String(group.open));
        if (group.open) nav.querySelectorAll('.tn-nav-group').forEach(other => { if (other !== group) other.open = false; });
      });
    });
  }

  function mountHeader() {
    const missionShell = location.pathname.includes('/production/mission-control') ? document.querySelector('.shell') : null;
    if (missionShell) {
      const main = missionShell.querySelector('.main');
      const top = main?.querySelector('.top');
      if (top) { main.insertBefore(header, top); return; }
    }
    const specialized = document.querySelector('body > header.topbar, body > header.top, body > header.app-header');
    if (specialized) { specialized.parentNode.insertBefore(header, specialized); return; }
    const generic = document.querySelector('body > header.site-header, body > header:not(.topbar):not(.top):not(.app-header)');
    if (generic) { generic.replaceWith(header); return; }
    const host = document.querySelector('body > .page, body > main, body > .app, body > .shell') || document.body;
    host.insertBefore(header, host.firstChild);
  }

  const style = document.createElement('style');
  style.textContent = `
    .tn-site-header{--tn-red:#a51f39;--tn-hot:#e04d68;--tn-gold:#d3b276;position:sticky!important;top:0!important;z-index:1800!important;width:100%;height:68px!important;min-height:68px!important;background:rgba(8,10,15,.97)!important;border-bottom:1px solid #ffffff22!important;box-shadow:0 8px 30px #0005!important;backdrop-filter:blur(18px);color:#f7f6f3;font-family:"DM Sans",Arial,sans-serif}
    .tn-header-inner{width:100%;max-width:none;height:68px;min-height:68px;margin:0;padding:0 20px 0 8px;display:flex;align-items:center;gap:16px}
    .tn-brand{display:flex;align-items:center;gap:10px;flex:0 0 auto;color:#f7f6f3;text-decoration:none;font:900 1.3rem "Barlow Condensed",Impact,sans-serif;letter-spacing:.045em;line-height:.95;white-space:nowrap}
    .tn-brand-mark{width:40px;height:40px;display:grid;place-items:center;border:1px solid #d3b276aa;border-radius:50%;color:#d3b276;font-size:1.2rem}
    .tn-brand-copy small{display:block;margin-top:6px;color:#d3b276;font:800 .48rem "DM Sans",Arial,sans-serif;letter-spacing:.15em}
    .tn-menu-toggle{display:none;margin-left:auto;min-height:42px;padding:9px 13px;border:1px solid #d3b27688;border-radius:6px;background:#111720;color:#fff;font:900 .68rem "DM Sans",Arial,sans-serif;letter-spacing:.08em;cursor:pointer}
    .tn-nav-links{display:flex;align-items:center;justify-content:center;gap:clamp(3px,.35vw,7px);flex:1 1 auto;min-width:0}
    .tn-nav-links>a,.tn-nav-group>summary{display:inline-flex;align-items:center;justify-content:center;gap:6px;min-height:42px;padding:9px clamp(7px,.65vw,11px);border:1px solid transparent;border-radius:6px;color:#e0e2e7;text-decoration:none;font:900 .61rem "DM Sans",Arial,sans-serif;letter-spacing:.045em;text-transform:uppercase;white-space:nowrap;cursor:pointer;list-style:none}
    .tn-nav-group{position:relative;flex:0 0 auto}.tn-nav-group>summary::-webkit-details-marker{display:none}.tn-nav-group>summary:after{content:"";width:6px;height:6px;margin-left:2px;border-right:1.5px solid #d3b276;border-bottom:1.5px solid #d3b276;transform:rotate(45deg) translateY(-2px);transition:transform .18s}.tn-nav-group[open]>summary:after{transform:rotate(225deg) translate(-1px,-1px)}
    .tn-nav-group[open]>summary,.tn-nav-group>summary:hover,.tn-nav-links>a:hover{background:#ffffff0c;border-color:#ffffff30;color:#e4c68e}
    .tn-nav-links>a[aria-current=page]{color:#f0d49a!important;border-color:#d3b27690!important;background:#d3b27618!important;box-shadow:inset 0 -2px 0 #d3b276}
    .tn-nav-dropdown{position:absolute;top:calc(100% + 8px);left:0;z-index:1900;display:grid;gap:3px;min-width:245px;max-width:310px;max-height:min(68vh,560px);overflow:auto;padding:8px;background:#0d1119;border:1px solid #ffffff28;border-top:2px solid #a51f39;box-shadow:0 20px 50px #000b}
    .tn-nav-dropdown a{display:flex;align-items:center;min-height:39px;padding:9px 12px;border-radius:5px;color:#dce0e7;text-decoration:none;font-size:.76rem;font-weight:700;line-height:1.35}
    .tn-nav-dropdown a:hover{background:#ffffff12;color:#fff}.tn-nav-dropdown a[aria-current=page]{background:#d3b27618;color:#f0d49a;border-left:2px solid #d3b276;padding-left:10px}
    .tn-nav-links>.tn-get-involved{border-color:#d3b27688;color:#e4c68e;margin-left:2px}
    .tn-member-nav{display:inline-flex;align-items:center;gap:7px;margin-left:auto;padding-left:clamp(14px,1.5vw,26px);flex:0 0 auto}
    .tn-member-nav a,.tn-member-nav button{display:inline-flex;align-items:center;justify-content:center;min-height:40px;padding:8px 12px;border:1px solid #d3b27680;border-radius:6px;background:transparent;color:#f4f1eb;text-decoration:none;font:900 .58rem "DM Sans",Arial,sans-serif;letter-spacing:.045em;text-transform:uppercase;white-space:nowrap;cursor:pointer}
    .tn-member-nav .tn-join{background:#a51f39;border-color:#df526a;color:white}.tn-member-nav .tn-member-hub{color:#e4c68e}.tn-member-nav [hidden]{display:none!important}
    .tn-site-header a:focus-visible,.tn-site-header button:focus-visible,.tn-site-header summary:focus-visible{outline:2px solid #e4c68e;outline-offset:3px}
    @media(max-width:1320px){.tn-header-inner{width:100%;height:68px;min-height:68px;max-width:none;flex-wrap:nowrap;padding:0 14px 0 8px}.tn-menu-toggle{display:inline-flex;align-items:center;gap:10px}.tn-nav-links{display:none;position:fixed;top:var(--tn-header-height,72px);left:0;right:0;bottom:0;z-index:1900;overflow:auto;overscroll-behavior:contain;flex-direction:column;align-items:stretch;justify-content:flex-start;gap:5px;padding:18px max(18px,calc((100% - 760px)/2)) 32px;background:rgba(7,10,16,.99);border-top:1px solid #ffffff25}.tn-nav-links.open{display:flex}.tn-nav-links>a,.tn-nav-group,.tn-nav-group>summary{width:100%;justify-content:space-between;min-height:46px;padding:12px 14px;font-size:.76rem}.tn-nav-dropdown{position:static;min-width:0;max-width:none;max-height:none;overflow:visible;width:100%;padding:5px 8px 10px 15px;background:#111923;border:0;border-left:2px solid #a51f39;box-shadow:none}.tn-nav-dropdown a{min-height:42px;font-size:.8rem}.tn-nav-links>.tn-get-involved{justify-content:center;margin-top:5px}.tn-member-nav{display:grid;grid-template-columns:1fr 1fr;width:100%;margin:12px 0 0;padding-top:14px;border-top:1px solid #ffffff25}.tn-member-nav a,.tn-member-nav button{width:100%;min-height:44px;font-size:.7rem}.tn-member-nav .tn-member-hub,.tn-member-nav .tn-signout{grid-column:1/-1}}
    @media(max-width:560px){.tn-site-header{height:64px!important;min-height:64px!important}.tn-header-inner{width:100%;height:64px;min-height:64px;padding:0 12px 0 8px}.tn-brand{font-size:1.12rem;gap:8px}.tn-brand-mark{width:35px;height:35px}.tn-brand-copy small{font-size:.44rem}.tn-menu-toggle{padding:9px 10px;font-size:.62rem}}
    @media(prefers-reduced-motion:reduce){.tn-site-header *{scroll-behavior:auto!important;transition:none!important;animation:none!important}}
  `;
  document.head.append(style);
  mountHeader();
  renderNavigation();

  const toggle = header.querySelector('.tn-menu-toggle');
  toggle.addEventListener('click', () => {
    const open = !nav.classList.contains('open');
    nav.classList.toggle('open', open);
    toggle.setAttribute('aria-expanded', String(open));
    toggle.querySelector('.tn-menu-label').textContent = open ? 'CLOSE' : 'MENU';
    document.body.style.overflow = open ? 'hidden' : '';
  });
  const closeMenus = () => nav.querySelectorAll('.tn-nav-group[open]').forEach(item => item.open = false);
  document.addEventListener('pointerdown', event => { if (!nav.contains(event.target)) closeMenus(); });
  document.addEventListener('keydown', event => {
    if (event.key !== 'Escape') return;
    closeMenus();
    if (nav.classList.contains('open')) { nav.classList.remove('open'); toggle.setAttribute('aria-expanded','false'); toggle.querySelector('.tn-menu-label').textContent='MENU'; document.body.style.overflow=''; toggle.focus(); }
  });
  nav.addEventListener('click', event => {
    if (event.target.closest('a')) { nav.classList.remove('open'); toggle.setAttribute('aria-expanded','false'); toggle.querySelector('.tn-menu-label').textContent='MENU'; document.body.style.overflow=''; }
  });
  window.addEventListener('resize', () => { setHeaderHeight(); if (innerWidth > 1320 && nav.classList.contains('open')) { nav.classList.remove('open'); toggle.setAttribute('aria-expanded','false'); toggle.querySelector('.tn-menu-label').textContent='MENU'; document.body.style.overflow=''; } }, {passive:true});

  const setHeaderHeight = () => document.documentElement.style.setProperty('--tn-header-height', Math.ceil(header.getBoundingClientRect().height || 72)+'px');
  setHeaderHeight(); window.addEventListener('resize',setHeaderHeight,{passive:true});

  function showMember(user) {
    const signedIn = !!user;
    memberNav.querySelector('.tn-signin').hidden = signedIn;
    memberNav.querySelector('.tn-join').hidden = signedIn;
    memberNav.querySelector('.tn-member-hub').hidden = !signedIn;
    memberNav.querySelector('.tn-member-referrals').hidden = !signedIn;
    memberNav.querySelector('.tn-signout').hidden = !signedIn;
  }
  let supabasePromise = null;
  function loadSupabase() {
    if (window.TACOMA_SUPABASE) return Promise.resolve(window.TACOMA_SUPABASE);
    if (supabasePromise) return supabasePromise;
    supabasePromise = (async () => {
    const load = src => new Promise((resolve,reject) => {
      const existing = [...document.scripts].find(item => item.src === src);
      if (existing) { if (window.supabase || window.TACOMA_SUPABASE) resolve(); else { existing.addEventListener('load',resolve,{once:true}); existing.addEventListener('error',reject,{once:true}); } return; }
      const item=document.createElement('script'); item.src=src; item.onload=resolve; item.onerror=reject; document.head.append(item);
    });
    if (!window.supabase) await load('https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2');
    if (!window.TACOMA_SUPABASE) await load(url('assets/js/supabase-client.js'));
    return window.TACOMA_SUPABASE || null;
    })();
    return supabasePromise;
  }
  memberNav.querySelector('.tn-signout').addEventListener('click',async event=>{
    const button=event.currentTarget; button.disabled=true;
    try { const db=await loadSupabase(); if(!db) throw new Error('Sign-out is temporarily unavailable.'); const {error}=await db.auth.signOut(); if(error) throw error; showMember(null); }
    catch(error){ alert(error.message); } finally { button.disabled=false; }
  });
  loadSupabase().then(async db=>{
    if(!db) throw new Error('Supabase client unavailable');
    const {data,error}=await db.auth.getSession(); if(error) throw error;
    showMember(data?.session?.user || null);
    db.auth.onAuthStateChange((_event,session)=>showMember(session?.user || null));
  }).catch(error=>console.warn('Tacoma Nights member navigation:',error));

  async function loadPublicNavigation() {
    try {
      const db = window.TACOMA_SUPABASE || await loadSupabase();
      if (!db) return;
      const {data,error}=await db.from('tn_public_navigation_items').select('group_name,label,url,sort_order,is_enabled').eq('is_enabled',true).order('sort_order',{ascending:true});
      if(error || !data) return;
      const grouped=new Map();
      data.forEach(item=>{ let groupName=String(item.group_name||'').trim(); const label=String(item.label||'').trim(); if(!groupName||!label||!item.url) return; if(String(item.url).split('?')[0].endsWith('service-marketplace.html')) groupName='Get Involved'; if(!grouped.has(groupName)) grouped.set(groupName,[]); grouped.get(groupName).push([label,item.url]); });
      groups=[...grouped.entries()];
      const community=groups.find(([name])=>name.toLowerCase()==='community');
      if(community && !community[1].some(([,href])=>href==='events.html')) community[1].splice(1,0,['Events Around the 253','events.html']);
      renderNavigation();
    } catch(error) { console.warn('Tacoma Nights navigation fallback active:',error); }
  }
  loadPublicNavigation();

  // Privacy-minimal live visitor heartbeat: random browser ID, page path and timestamp only.
  // No IP address, name, email or full browsing history is collected.
  (async function startVisitorHeartbeat(){
    try {
      const db = window.TACOMA_SUPABASE || await loadSupabase();
      if (!db) return;
      // Resolve the persisted auth session before recording this page view so the RPC can safely attribute auth.uid().
      const {data:sessionData,error:sessionError}=await db.auth.getSession();
      if(sessionError) throw sessionError;
      const signedInUser=sessionData?.session?.user||null;
      // Never count Mission Control/site administrators as public audience traffic.
      // This also prevents admin visits to invite.html from inflating its live count
      // or the site's page-performance totals through this shared heartbeat.
      if(signedInUser){
        // The site-admin allowlist is the canonical exclusion source.
        // Fail closed if it cannot be verified: never turn an admin-check outage
        // into a page view or live visitor heartbeat.
        const check=await db.rpc('tn_is_site_admin');
        if(check.error){
          console.warn('Tacoma Nights admin analytics exclusion could not be verified; visitor tracking was skipped.');
          return;
        }
        if(check.data===true) return;
      }
      const storageKey = 'tn_live_visitor_id_v1';
      let visitorId = localStorage.getItem(storageKey);
      if (!/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(visitorId || '')) {
        visitorId = (crypto.randomUUID ? crypto.randomUUID() : 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g,c=>{const r=Math.random()*16|0;return (c==='x'?r:(r&3|8)).toString(16);}));
        localStorage.setItem(storageKey, visitorId);
      }
      const heartbeat = () => db.rpc('tn_track_site_visit', {
        p_visitor_id: visitorId,
        p_page_path: location.pathname.slice(0,240)
      }).then(({error})=>{if(error)console.warn('Tacoma Nights visitor heartbeat:',error.message);})
        .catch(error=>console.warn('Tacoma Nights visitor heartbeat:',error));
      await heartbeat();
      // Record one page view per full page load; heartbeat calls do not inflate view totals.
      db.rpc('tn_record_site_page_view', {
        p_visitor_id: visitorId,
        p_page_path: location.pathname.slice(0,240)
      }).then(({error})=>{if(error)console.warn('Tacoma Nights page analytics:',error.message);})
        .catch(error=>console.warn('Tacoma Nights page analytics:',error));
      window.setInterval(heartbeat,60000);
      document.addEventListener('visibilitychange',()=>{if(!document.hidden)heartbeat();});
    } catch(error) {
      console.warn('Tacoma Nights visitor tracking unavailable:',error);
    }
  })();
})();