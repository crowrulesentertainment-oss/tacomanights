(()=>{if(window.__TN_SITE_NAV_INIT)return;window.__TN_SITE_NAV_INIT=true;const path=location.pathname.split('/').pop()||'index.html';const appRoot=new URL('../../',document.currentScript.src);let header=document.querySelector('body header');if(!header){header=document.createElement('header');const host=document.querySelector('body > .page, body > main, body > *')||document.body;host.insertBefore(header,host.firstChild);}header.className='site-header tn-generated-header';header.innerHTML='<div class="wrap nav"><a class="brand" href="'+new URL('home.html',appRoot).href+'" aria-label="Tacoma Nights home"><span class="brand-mark" aria-hidden="true">✦</span><span>TACOMA NIGHTS<small>YOUR CITY · YOUR STORIES</small></span></a><button class="menu-toggle" id="tnGlobalMenuToggle" type="button" aria-expanded="false" aria-controls="primaryNav" aria-label="Open navigation menu">MENU <span aria-hidden="true">☰</span></button><nav class="nav-links" id="primaryNav" aria-label="Primary navigation"></nav></div>';const n=header.querySelector('#primaryNav');const defaultGroups=[['Watch',[['Tacoma Nights','home.html#shows'],['Back Deck Live','shows.html'],['Episode Archive','episodes.html'],['Live Center','live.html'],['Newsroom','newsroom.html']]],['Programming',[['Weekly Schedule','schedule.html'],['All Segments','segments.html'],['People’s Perspective','segments/peoples-perspective.html'],['Teenager Perspective','segments/teenager-perspective.html'],['Cool Perspective','segments/cool-perspective.html'],['Weekly Lineup','segments/weekly-lineup.html']]],['Community',[['Community Hub','community.html'],['Crew & Admins','crew.html'],['Community Impact','community-impact.html'],['Community Partners','partners.html'],['Local Marketplace','service-marketplace.html'],['Community Resources','governance-resource-exchange.html'],['Joint Projects','governance-joint-projects.html'],['Public Accountability','governance-transparency.html'],['Community Participation','governance-participation.html']]],['Get Involved',[['Share Your Story','community.html'],['Become a Remote Host','production/remote-host/application.html'],['Volunteer Center','volunteer-center.html'],['Volunteer Training','volunteer-training.html'],['Leadership Pathways','volunteer-pathways.html'],['Volunteer Network','volunteer-network.html'],['Partner Portal','partner-portal.html'],['Partner Invitation','partner-invite.html']]],['About',[['About Tacoma Nights','about.html'],['Contact Us','contact.html'],['Email CrowRules','mailto:crowrulesentertainment@gmail.com']]]];
let groups=defaultGroups;
async function loadPublicNavigation(){try{const db=window.TACOMA_SUPABASE;if(!db)return;const {data,error}=await db.from('tn_public_navigation_items').select('group_name,label,url,sort_order,is_enabled').eq('is_enabled',true).order('sort_order',{ascending:true});if(error||!data?.length)return;const map=new Map();data.forEach(x=>{if(!map.has(x.group_name))map.set(x.group_name,[]);map.get(x.group_name).push([x.label,x.url]);});groups=[...map.entries()];renderPublicNavigation();}catch(e){console.warn('Public navigation fallback active',e);}}
function renderPublicNavigation(){const current=n.innerHTML;const main=link(['Home','home.html'])+groups.map(g=>'<details class="tn-nav-group"><summary>'+g[0]+'</summary><div class="tn-nav-drop">'+g[1].map(link).join('')+'</div></details>').join('')+'<a class="tn-live" href="'+new URL('live.html',appRoot).href+'"'+(path==='live.html'?' aria-current="page"':'')+'>● LIVE</a><a class="tn-cta" href="'+new URL('community.html',appRoot).href+'">Get involved ↗</a>';n.innerHTML=main+(memberNav?memberNav.outerHTML:'');}const link=([t,h])=>'<a href="'+(h.startsWith('mailto:')?h:new URL(h,appRoot).href)+'"'+(path===h.split('/').pop()?' aria-current="page"':'')+'>'+t+'</a>';n.innerHTML=link(['Home','home.html'])+groups.map(g=>'<details class="tn-nav-group"><summary>'+g[0]+'</summary><div class="tn-nav-drop">'+g[1].map(link).join('')+'</div></details>').join('')+'<a class="tn-live" href="'+new URL('live.html',appRoot).href+'"'+(path==='live.html'?' aria-current="page"':'')+'>● LIVE</a><a class="tn-cta" href="'+new URL('community.html',appRoot).href+'">Get involved ↗</a>';
loadPublicNavigation();groups.forEach(g=>{if(g[1].some(x=>x[1].split('/').pop()===path)){const d=[...n.querySelectorAll('details')].find(x=>x.querySelector('summary').textContent===g[0]);if(d)d.classList.add('tn-current')}});n.querySelectorAll('details').forEach(d=>d.addEventListener('toggle',()=>{if(d.open)n.querySelectorAll('details').forEach(x=>{if(x!==d)x.open=false})}));document.addEventListener('keydown',e=>{if(e.key==='Escape')n.querySelectorAll('details[open]').forEach(d=>d.open=false)});n.addEventListener('click',e=>{if(e.target.closest('a')){n.classList.remove('open');const b=document.querySelector('#menuToggle,#menu-toggle,#tnGlobalMenuToggle');if(b)b.setAttribute('aria-expanded','false');document.body.style.overflow=''}});const style=document.createElement('style');style.textContent='.skip-nav{position:absolute;top:-60px;left:12px;z-index:3000;background:#fff;color:#08090d;padding:12px;font-weight:900}.skip-nav:focus{top:12px}.nav-links{gap:5px!important}.nav-links>a,.tn-nav-group>summary{display:inline-flex;align-items:center;gap:7px;padding:11px 9px;border:1px solid transparent;border-radius:7px;color:#e0e2e7;font-size:.65rem;font-weight:900;letter-spacing:.08em;text-transform:uppercase;white-space:nowrap;cursor:pointer;list-style:none}.tn-nav-group{position:relative}.tn-nav-group>summary::-webkit-details-marker{display:none}.tn-nav-group>summary:after{content:"▾";color:#d3b276}.tn-nav-group[open]>summary,.tn-nav-group>summary:hover,.nav-links>a:hover{background:#ffffff0b;border-color:#ffffff25;color:#d3b276}.tn-nav-drop{position:absolute;top:calc(100% + 8px);left:0;min-width:225px;max-width:300px;padding:9px;background:#0c0e14;border:1px solid #ffffff25;border-top:2px solid #a51f39;box-shadow:0 18px 45px #0009;z-index:1900;display:grid;gap:3px}.tn-nav-drop a{padding:10px 12px;border-radius:5px;color:#d7dbe2;font-size:.75rem;font-weight:700}.tn-nav-drop a:hover,.tn-nav-drop a[aria-current=page]{background:#a51f3928;color:#fff}.nav-links>a[aria-current=page]{color:#d3b276;border-color:#d3b27670}.nav-links .tn-live{background:#a51f39;border-color:#df526a;color:white;padding-inline:14px}.nav-links .tn-cta{border-color:#d3b27680;color:#d3b276}@media(max-width:780px){.nav-links.open{display:flex;flex-direction:column;align-items:stretch;overflow:auto}.nav-links .tn-nav-group,.nav-links .tn-nav-group>summary,.nav-links>a{width:100%;justify-content:space-between;padding:14px;font-size:.78rem}.tn-nav-drop{position:static;min-width:0;max-width:none;width:100%;background:#11141b;border:0;border-left:2px solid #a51f39;box-shadow:none;padding:5px 8px 10px 15px}.tn-nav-drop a{padding:12px;font-size:.8rem}.nav-links .tn-live,.nav-links .tn-cta{justify-content:center;margin-top:7px}}.tn-current>summary{color:#d3b276;border-color:#d3b27670}.nav-links a:focus-visible,.tn-nav-group>summary:focus-visible{outline:2px solid #d3b276;outline-offset:3px}';document.head.append(style);/* Sitewide member access: one shared Supabase session across public pages. */
const memberNav=document.createElement('span');
memberNav.className='tn-member-nav';
memberNav.innerHTML='<a class="tn-member-signin" href="'+new URL('membership.html?mode=login',appRoot).href+'" aria-label="Sign in to Tacoma Nights">Sign in</a><a class="tn-member-join" href="'+new URL('membership.html?mode=signup',appRoot).href+'">Join free</a><a class="tn-member-hub" href="'+new URL('members.html',appRoot).href+'" hidden>Member hub</a><button class="tn-member-signout" type="button" hidden>Sign out</button>';
n.append(memberNav);
const memberStyle=document.createElement('style');
memberStyle.textContent='.tn-member-nav{display:inline-flex;align-items:center;gap:7px;margin-left:5px}.tn-member-nav a,.tn-member-nav button{display:inline-flex;align-items:center;justify-content:center;padding:10px 12px;border:1px solid #d3b27680;border-radius:6px;background:transparent;color:#f4f1eb;font:900 .62rem "DM Sans",sans-serif;letter-spacing:.08em;text-transform:uppercase;white-space:nowrap;cursor:pointer}.tn-member-nav .tn-member-join{background:#a51f39;border-color:#df526a;color:#fff}.tn-member-nav .tn-member-hub{color:#d3b276}.tn-member-nav button:hover,.tn-member-nav a:hover{filter:brightness(1.2);border-color:#d3b276}.tn-member-nav [hidden]{display:none!important}.tn-member-signin[aria-disabled=true]{pointer-events:none;opacity:.7}@media(max-width:780px){.tn-member-nav{display:grid;grid-template-columns:1fr 1fr;margin:14px 0 25px;padding-top:14px;border-top:1px solid #ffffff24}.tn-member-nav a,.tn-member-nav button{width:100%;min-height:44px;font-size:.72rem}.tn-member-nav .tn-member-hub{grid-column:1/-1}.tn-member-nav .tn-member-signout{grid-column:1/-1}}';
document.head.append(memberStyle);
const signIn=memberNav.querySelector('.tn-member-signin'),join=memberNav.querySelector('.tn-member-join'),hub=memberNav.querySelector('.tn-member-hub'),signOut=memberNav.querySelector('.tn-member-signout');
function showMemberState(user){const signedIn=!!user;signIn.hidden=signedIn;join.hidden=signedIn;hub.hidden=!signedIn;signOut.hidden=!signedIn;memberNav.dataset.authState=signedIn?'signed-in':'signed-out';if(user){hub.textContent='Member hub';hub.setAttribute('aria-label','Open your Tacoma Nights member hub');signOut.title='Sign out of your Tacoma Nights account';}else{hub.removeAttribute('aria-label');}}
async function loadMemberClient(){
 if(window.TACOMA_SUPABASE)return window.TACOMA_SUPABASE;
 const load=src=>new Promise((resolve,reject)=>{const existing=[...document.scripts].find(x=>x.src===src);if(existing){if(window.supabase||window.TACOMA_SUPABASE){resolve();return}existing.addEventListener('load',resolve,{once:true});existing.addEventListener('error',reject,{once:true});return}const s=document.createElement('script');s.src=src;s.onload=resolve;s.onerror=reject;document.head.append(s)});
 if(!window.supabase)await load('https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2');
 if(!window.TACOMA_SUPABASE)await load(new URL('assets/js/supabase-client.js',appRoot).href);
 return window.TACOMA_SUPABASE||null;
}
memberNav.dataset.authState='checking';signIn.textContent='Checking…';signIn.setAttribute('aria-disabled','true');join.hidden=true;hub.hidden=true;signOut.hidden=true;
signOut.addEventListener('click',async()=>{signOut.disabled=true;try{const db=await loadMemberClient();if(!db)throw new Error('Member sign-in is temporarily unavailable.');const {error}=await db.auth.signOut();if(error)throw error;showMemberState(null);}catch(e){signOut.title=e.message;alert(e.message);}finally{signOut.disabled=false;}});
loadMemberClient().then(async db=>{if(!db)throw new Error('Supabase client is unavailable');const {data,error}=await db.auth.getSession();if(error)throw error;showMemberState(data?.session?.user||null);db.auth.onAuthStateChange((_event,next)=>{showMemberState(next?.user||null);});}).catch(e=>{console.warn('Tacoma Nights member navigation:',e);memberNav.dataset.authState='unavailable';showMemberState(null);signIn.textContent='Sign in';signIn.removeAttribute('aria-disabled');join.hidden=false;});
/* Global responsive header and menu behavior. */
const activeHeader=n.closest('.site-header')||n.parentElement;
const toggle=activeHeader?.querySelector('#menuToggle,#menu-toggle,#tnGlobalMenuToggle');
if(toggle){toggle.addEventListener('click',()=>{const open=!n.classList.contains('open');n.classList.toggle('open',open);toggle.setAttribute('aria-expanded',String(open));toggle.setAttribute('aria-label',open?'Close navigation menu':'Open navigation menu');document.body.style.overflow=open?'hidden':'';});}
const globalHeaderStyle=document.createElement('style');
globalHeaderStyle.textContent=`
.skip-nav{display:none!important}
.site-header{height:auto!important;min-height:76px;position:sticky;top:0;z-index:1500;background:rgba(8,9,13,.96);border-bottom:1px solid #ffffff20;backdrop-filter:blur(18px);box-shadow:0 8px 28px #0003}
.site-header>.nav,.site-header>.wrap.nav{width:min(100% - 44px,1380px);min-height:76px;height:auto;display:flex;align-items:center;justify-content:space-between;flex-wrap:nowrap;gap:10px 20px;padding:9px 0}
.site-header .brand{flex:0 0 auto;min-width:max-content;transition:opacity .2s ease}
.site-header .brand:hover{opacity:.82}
.site-header .brand-mark{box-shadow:0 0 0 4px #d3b2760b}
.site-header .menu-toggle{display:none}
.site-header .nav-links{order:0;flex:1 1 auto;display:flex;align-items:center;justify-content:flex-end;flex-wrap:nowrap;gap:2px!important;min-width:0;margin:0}
.site-header .nav-links>a,.site-header .tn-nav-group>summary{display:inline-flex;align-items:center;justify-content:center;gap:6px;min-height:38px;padding:8px 9px;border:1px solid transparent;border-radius:6px;font-size:.61rem;line-height:1.2;letter-spacing:.045em;white-space:nowrap;transition:color .18s ease,background .18s ease,border-color .18s ease}
.site-header .tn-nav-group{position:relative;flex:0 0 auto}
.site-header .tn-nav-group>summary:after{font-size:.68rem;transition:transform .18s ease}
.site-header .tn-nav-group[open]>summary:after{transform:rotate(180deg)}
.site-header .tn-nav-drop{position:absolute;top:calc(100% + 9px);left:0;min-width:238px;max-width:310px;max-height:min(68vh,560px);overflow:auto;padding:8px;background:#0d1119;border:1px solid #ffffff25;border-top:2px solid #a51f39;border-radius:0 0 9px 9px;box-shadow:0 22px 55px #000b;animation:tn-nav-in .16s ease-out}
.site-header .tn-nav-group:nth-of-type(n+5) .tn-nav-drop{left:auto;right:0}
.site-header .tn-nav-drop a{display:flex;align-items:center;min-height:38px;padding:9px 12px;border-radius:5px;line-height:1.35;transition:background .18s ease,color .18s ease}
.site-header .tn-nav-drop a:hover,.site-header .tn-nav-drop a[aria-current=page]{background:#a51f3928;color:#fff}
.site-header .nav-links>a[aria-current=page],.site-header .tn-current>summary{color:#e4c68e;border-color:#d3b27670;background:#d3b2760b}
.site-header .nav-links>.tn-live{background:#a51f39;border-color:#df526a;color:white;padding-inline:12px;font-weight:900;letter-spacing:.06em}
.site-header .nav-links>.tn-live:hover{background:#c02b49;color:white}
.site-header .nav-links>.tn-cta{margin-left:2px;border-color:#d3b27680;color:#e4c68e;padding-inline:11px}
.site-header .nav-links>.tn-cta:hover{background:#d3b27616;border-color:#d3b276;color:#fff}
.site-header .tn-member-nav{display:inline-flex;align-items:center;justify-content:center;flex-wrap:nowrap;gap:6px;margin:0 0 0 3px}
.site-header .tn-member-nav a,.site-header .tn-member-nav button{display:inline-flex;align-items:center;justify-content:center;min-height:36px;padding:7px 10px;border:1px solid #d3b27670;border-radius:6px;background:transparent;color:#f4f1eb;font:900 .58rem "DM Sans",sans-serif;letter-spacing:.045em;text-transform:uppercase;white-space:nowrap;cursor:pointer;transition:background .18s ease,border-color .18s ease,transform .18s ease}
.site-header .tn-member-nav .tn-member-join{background:#a51f39;border-color:#df526a;color:#fff}
.site-header .tn-member-nav .tn-member-hub{color:#e4c68e}
.site-header .tn-member-nav a:hover,.site-header .tn-member-nav button:hover{border-color:#d3b276;background:#d3b27612}
.site-header .tn-member-nav .tn-member-join:hover{background:#c02b49}
.site-header .tn-member-nav [hidden]{display:none!important}
.site-header a:focus-visible,.site-header button:focus-visible,.site-header summary:focus-visible{outline:2px solid #e4c68e;outline-offset:3px}
@keyframes tn-nav-in{from{opacity:0;transform:translateY(-5px)}to{opacity:1;transform:translateY(0)}}
@media(max-width:1280px) and (min-width:1121px){
 .site-header>.nav,.site-header>.wrap.nav{width:calc(100% - 32px);gap:8px 12px}
 .site-header .brand{font-size:1.22rem}
 .site-header .brand-mark{width:35px;height:35px}
 .site-header .nav-links>a,.site-header .tn-nav-group>summary{padding-inline:7px;font-size:.57rem}
 .site-header .tn-member-nav a,.site-header .tn-member-nav button{padding-inline:8px;font-size:.55rem}
}
@media(max-width:1280px){
 .site-header>.nav,.site-header>.wrap.nav{width:min(100% - 36px,900px);min-height:72px;flex-wrap:wrap;gap:8px 14px}
 .site-header .menu-toggle{display:inline-flex;align-items:center;justify-content:center;min-height:42px;margin-left:auto;padding:10px 14px;border:1px solid #d3b27680;border-radius:6px;background:#111923;color:#f5f1e9;font:900 .68rem "DM Sans";letter-spacing:.08em;cursor:pointer;transition:background .18s ease,border-color .18s ease}
 .site-header .menu-toggle:hover{background:#a51f3928;border-color:#d3b276}
 .site-header .nav-links{display:none;position:fixed;top:var(--tn-header-height,72px);left:0;right:0;bottom:0;z-index:1600;background:rgba(7,11,17,.985);padding:18px max(20px,calc((100% - 720px)/2)) 34px;flex-direction:column;align-items:stretch;justify-content:flex-start;flex-wrap:nowrap;overflow-y:auto;overscroll-behavior:contain;border-top:1px solid #ffffff20}
 .site-header .nav-links.open{display:flex}
 .site-header .nav-links .tn-nav-group,.site-header .nav-links .tn-nav-group>summary,.site-header .nav-links>a{width:100%;justify-content:space-between;padding:13px 14px;font-size:.76rem;min-height:46px}
 .site-header .tn-nav-drop,.site-header .tn-nav-group:nth-of-type(n+5) .tn-nav-drop{position:static;width:100%;max-width:none;min-width:0;max-height:none;overflow:visible;background:#111923;border:0;border-left:2px solid #a51f39;border-radius:0;box-shadow:none;padding:5px 8px 10px 15px;animation:none}
 .site-header .tn-nav-drop a{padding:11px 12px;font-size:.78rem}
 .site-header .nav-links .tn-live,.site-header .nav-links .tn-cta{justify-content:center;margin-top:6px}
 .site-header .nav-links>.tn-live,.site-header .nav-links>.tn-member-nav{margin-left:0}
 .site-header .tn-member-nav{display:grid;grid-template-columns:1fr 1fr;width:100%;margin:10px 0 0;padding-top:14px;border-top:1px solid #ffffff24}
 .site-header .tn-member-nav a,.site-header .tn-member-nav button{width:100%;min-height:44px;font-size:.7rem}
 .site-header .tn-member-nav .tn-member-hub,.site-header .tn-member-nav .tn-member-signout{grid-column:1/-1}
}
@media(max-width:560px){
 .site-header>.nav,.site-header>.wrap.nav{width:calc(100% - 28px);min-height:68px;padding:9px 0}
 .site-header .brand{font-size:1.12rem;gap:8px}
 .site-header .brand-mark{width:34px;height:34px}
 .site-header .brand small{font-size:.46rem;letter-spacing:.11em}
 .site-header .menu-toggle{font-size:.62rem;padding:9px 10px}
 .site-header .nav-links{top:var(--tn-header-height,68px)}
}
@media(prefers-reduced-motion:reduce){.site-header *{animation:none!important;transition:none!important}}
/* Header alignment refinement: keep account actions aligned. */
.site-header>.nav,.site-header>.wrap.nav{justify-content:flex-start;gap:10px 16px}
.site-header .nav-links{flex:0 1 auto;margin-left:auto;justify-content:flex-end}
.site-header .tn-member-nav{flex:0 0 auto;margin-left:auto!important}
.site-header .nav-links>.tn-cta{margin-right:0}
@media(min-width:1281px) and (max-width:1450px){.site-header>.nav,.site-header>.wrap.nav{gap:7px 10px}.site-header .brand{font-size:1.16rem}.site-header .nav-links>a,.site-header .tn-nav-group>summary{padding-inline:6px;font-size:.55rem}.site-header .tn-member-nav{gap:4px}.site-header .tn-member-nav a,.site-header .tn-member-nav button{padding-inline:6px;font-size:.51rem}}

`;

document.head.append(globalHeaderStyle);
if(header?.classList.contains('tn-generated-header')){const brandStyle=document.createElement('style');brandStyle.textContent='.tn-generated-header .nav{width:min(100% - 40px,1380px);margin:auto;display:flex;align-items:center;gap:18px;min-height:76px}.tn-generated-header .brand{display:flex;align-items:center;gap:10px;font:900 1.35rem Barlow Condensed,sans-serif;letter-spacing:.05em}.tn-generated-header .brand small{display:block;font:700 .52rem DM Sans,sans-serif;letter-spacing:.16em;color:#d3b276}.tn-generated-header .brand-mark{display:grid;place-items:center;width:40px;height:40px;border:1px solid #d3b276;border-radius:50%;color:#d3b276}.tn-generated-header .menu-toggle{display:none}@media(max-width:1280px){.tn-generated-header .menu-toggle{display:inline-flex;margin-left:auto;padding:10px 14px;border:1px solid #d3b27680;border-radius:6px;background:#111923;color:#fff}.tn-generated-header .nav-links{display:none;position:fixed;top:var(--tn-header-height,72px);left:0;right:0;bottom:0;overflow:auto;background:#080b11;padding:18px 22px 32px;flex-direction:column;align-items:stretch}.tn-generated-header .nav-links.open{display:flex}}';document.head.append(brandStyle);}
if(!document.querySelector('link[rel="icon"]')){const icon=document.createElement('link');icon.rel='icon';icon.type='image/svg+xml';icon.href=new URL('assets/favicon.svg',appRoot).href;document.head.append(icon);}
const setHeaderOffset=()=>{const h=header?.getBoundingClientRect().height||72;document.documentElement.style.setProperty('--tn-header-height',Math.round(h)+'px')};
setHeaderOffset();window.addEventListener('resize',setHeaderOffset,{passive:true});
/* Accessibility, resilient menu dismissal, and viewport-aware layout. */
n.setAttribute('aria-label','Primary navigation');
n.querySelectorAll('.tn-nav-group').forEach(group=>{
  const summary=group.querySelector('summary');
  if(summary){
    summary.setAttribute('role','button');
    summary.setAttribute('aria-haspopup','true');
    const sync=()=>summary.setAttribute('aria-expanded',String(group.open));
    sync();group.addEventListener('toggle',sync);
  }
});
if(!document.querySelector('.tn-skip-nav')){
  const skip=document.createElement('a');
  skip.className='tn-skip-nav';skip.href='#main-content';skip.textContent='Skip to main content';
  document.body.insertBefore(skip,document.body.firstChild);
}
const a11yStyle=document.createElement('style');
a11yStyle.textContent='.tn-skip-nav{position:fixed;top:10px;left:10px;z-index:4000;transform:translateY(-160%);padding:12px 16px;background:#fff;color:#090b10;border-radius:5px;font-weight:900}.tn-skip-nav:focus{transform:translateY(0)}.site-header .tn-nav-drop{overscroll-behavior:contain}.site-header .tn-nav-group>summary:focus-visible,.site-header a:focus-visible,.site-header button:focus-visible{outline:2px solid #e4c68e;outline-offset:3px}.site-header .tn-member-nav [aria-disabled=true]{opacity:.7}@media(prefers-reduced-motion:reduce){.site-header *{animation:none!important;transition:none!important}}';
document.head.append(a11yStyle);
const dismissMenus=()=>n.querySelectorAll('.tn-nav-group[open]').forEach(group=>group.open=false);
document.addEventListener('pointerdown',event=>{if(!n.contains(event.target))dismissMenus();});
document.addEventListener('keydown',event=>{
  if(event.key==='Escape'){
    dismissMenus();
    const button=document.querySelector('#menuToggle,#menu-toggle,#tnGlobalMenuToggle');
    if(n.classList.contains('open')){n.classList.remove('open');button?.setAttribute('aria-expanded','false');button?.setAttribute('aria-label','Open navigation menu');document.body.style.overflow='';button?.focus();}
  }
});
window.addEventListener('resize',()=>{
  if(window.innerWidth>1280&&n.classList.contains('open')){
    n.classList.remove('open');document.body.style.overflow='';
    const button=document.querySelector('#menuToggle,#menu-toggle,#tnGlobalMenuToggle');button?.setAttribute('aria-expanded','false');button?.setAttribute('aria-label','Open navigation menu');
  }
},{passive:true});

/* HOME + SHARED SHELL REFINEMENTS */
const menuButton=document.querySelector('#menuToggle,#menu-toggle,#tnGlobalMenuToggle');
if(menuButton){
  menuButton.setAttribute('aria-controls',n.id||'primaryNav');
  menuButton.setAttribute('aria-label','Open navigation menu');
}
if(!document.querySelector('#tn-nav-status')){
  const status=document.createElement('span');
  status.id='tn-nav-status';status.className='tn-visually-hidden';status.setAttribute('aria-live','polite');
  memberNav.append(status);
}
const statusNode=document.querySelector('#tn-nav-status');
const authObserver=new MutationObserver(()=>{
  if(!statusNode)return;
  const state=memberNav.dataset.authState;
  statusNode.textContent=state==='signed-in'?'You are signed in. Member hub and sign out are available.':state==='checking'?'Checking your Tacoma Nights sign-in status.':state==='unavailable'?'Sign-in status could not be checked.':'You are signed out.';
});
authObserver.observe(memberNav,{attributes:true,attributeFilter:['data-auth-state']});
const navEnhancementStyle=document.createElement('style');
navEnhancementStyle.textContent=`
.tn-visually-hidden{position:absolute!important;width:1px!important;height:1px!important;padding:0!important;margin:-1px!important;overflow:hidden!important;clip:rect(0,0,0,0)!important;white-space:nowrap!important;border:0!important}
.site-header .menu-toggle[aria-expanded="true"]{background:#a51f3930;border-color:#e04d68;color:#fff}
.site-header .tn-nav-group>summary{user-select:none}
.site-header .tn-nav-drop a{min-height:40px}
.site-header .tn-member-nav [hidden]{display:none!important}
.site-header .tn-member-nav button:disabled{opacity:.55;cursor:wait}
@media(max-width:1280px){
 .site-header .nav-links.open{visibility:visible;opacity:1}
 .site-header .nav-links:not(.open){visibility:hidden;pointer-events:none}
 .site-header .nav-links.open .tn-member-nav{padding-bottom:12px}
}
@media(min-width:1281px){.site-header .nav-links{visibility:visible!important;opacity:1!important}}
`;
document.head.append(navEnhancementStyle);

})()