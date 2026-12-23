(() => {
  "use strict";
  const db = window.TACOMA_SUPABASE;
  const $ = id => document.getElementById(id);
  const esc = value => String(value ?? "").replace(/[&<>"']/g, c => ({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
  const split = value => String(value || "").split(",").map(x => x.trim()).filter(Boolean).slice(0,30);
  const safeUrl = value => { try { const u = new URL(value); return /^https?:$/.test(u.protocol) ? u.href : ""; } catch (_) { return ""; } };
  const login = () => { location.href = "membership.html?mode=login&next=" + encodeURIComponent(location.pathname + location.search); };
  let user = null, isAdmin = false, orgs = [], volunteerOpps = [], regionalOpps = [], needs = [], impacts = [];
  let bookmarks = new Set(), profile = null, savedSearches = [], alerts = [], managedOrgIds = [], marketThreads = [], activeMarketThread = null, directoryProfiles = [];

  if (!db) { $("market-auth").textContent = "Marketplace connection is unavailable. Please refresh the page."; return; }
  const say = (id, message, state) => { const el=$(id); if(!el)return; el.textContent=message; if(state)el.dataset.state=state; };
  const empty = (id, message) => { const el=$(id); if(el)el.innerHTML='<div class="market-empty">'+esc(message)+'</div>'; };
  const signInPrompt = () => { if(!user){ login(); return false; } return true; };
  const categoryLabel = value => ({food:"Food access",housing:"Housing",health:"Health",education:"Education",youth:"Youth",employment:"Employment",transportation:"Transportation",environment:"Environment",arts_culture:"Arts & culture",other:"Other",volunteer:"Volunteer",donation:"Donations",event:"Events",partnership:"Partnerships",resource:"Resources"}[value] || String(value || "Community"));
  const orgName = id => orgs.find(x=>x.id===id)?.name || "Verified community partner";
  const regionOf = item => item.service_area || item.location || "";
  const typeOf = item => item._type || "opportunity";
  const searchText = item => [item.title,item.description,item.location,item.service_area,item.category,item.opportunity_type,item.organization,(item.skills||[]).join(" "),orgName(item.organization_id)].join(" ").toLowerCase();
  const matchesFilters = item => {
    const q=$("search").value.trim().toLowerCase(), region=$("region").value.toLowerCase(), category=$("category").value;
    return (!q || searchText(item).includes(q))
      && (!region || regionOf(item).toLowerCase().includes(region))
      && (!category || item._category===category || item.category===category || item.opportunity_type===category);
  };
  function card(title, sub, desc, meta, actions, kind) {
    return '<article class="market-card '+(kind||"")+'"><span class="market-chip">'+esc(meta||"Community listing")+'</span><h3>'+esc(title)+'</h3><p><b>'+esc(sub||"")+'</b></p><p class="market-detail">'+esc(desc||"")+'</p>'+(actions||"")+'</article>';
  }
  let partnerAnalyticsVisitorId=null;
  function trackPartnerAnalytics(organizationId,eventType){
    if(!organizationId||!db)return;
    if(!partnerAnalyticsVisitorId){
      const key="tn_live_visitor_id_v1";
      try{let id=localStorage.getItem(key);if(!/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(id||"")){id=crypto.randomUUID();localStorage.setItem(key,id);}partnerAnalyticsVisitorId=id;}
      catch(_){partnerAnalyticsVisitorId=crypto.randomUUID();}
    }
    db.rpc("tn_record_partner_analytics_event",{p_organization_id:organizationId,p_event_type:eventType,p_visitor_id:partnerAnalyticsVisitorId,p_page_path:location.pathname.slice(0,240)})
      .then(({error})=>{if(error)console.warn("Partner marketplace analytics:",error.message);})
      .catch(error=>console.warn("Partner marketplace analytics:",error));
  }
  const seenMarketplacePartnerViews=new Set();
  function observeMarketplacePartnerCards(){
    const host=$("partners-list");if(!host)return;
    const cards=[...host.querySelectorAll("[data-partner-id]")].filter(card=>!seenMarketplacePartnerViews.has(card.dataset.partnerId));
    const record=card=>{const id=card.dataset.partnerId;if(!id||seenMarketplacePartnerViews.has(id))return;seenMarketplacePartnerViews.add(id);trackPartnerAnalytics(id,"directory_view");};
    if(!("IntersectionObserver" in window)){cards.forEach(record);return;}
    const observer=new IntersectionObserver(entries=>entries.forEach(entry=>{if(entry.isIntersecting){record(entry.target);observer.unobserve(entry.target);}}),{threshold:.35});
    cards.forEach(card=>observer.observe(card));
  }
  function bookmarkButton(type,id) {
    if(!user)return "";
    const key=type+":"+id, saved=bookmarks.has(key);
    return '<button class="market-save" type="button" data-save-type="'+esc(type)+'" data-save-id="'+esc(id)+'" aria-pressed="'+saved+'">'+(saved?"★ SAVED":"☆ SAVE FOR LATER")+'</button>';
  }
  function bindBookmarks(root=document) {
    root.querySelectorAll("[data-save-type]").forEach(button=>button.addEventListener("click",()=>toggleBookmark(button.dataset.saveType,button.dataset.saveId)));
  }
  async function toggleBookmark(type,id) {
    if(!signInPrompt())return;
    const key=type+":"+id;
    if(bookmarks.has(key)) {
      const {error}=await db.from("marketplace_bookmarks").delete().eq("user_id",user.id).eq("item_type",type).eq("item_id",id);
      if(error){alert(error.message);return;} bookmarks.delete(key);
    } else {
      const {error}=await db.from("marketplace_bookmarks").insert({user_id:user.id,item_type:type,item_id:id});
      if(error && error.code!=="23505"){alert(error.message);return;} bookmarks.add(key);
    }
    render();
  }
  function render() {
    const discovery=[];
    volunteerOpps.forEach(x=>discovery.push({...x,_type:"volunteer",_category:"volunteer"}));
    regionalOpps.forEach(x=>discovery.push({...x,_type:"regional",_category:x.opportunity_type||"other"}));
    needs.forEach(x=>discovery.push({...x,_type:"need",_category:x.category}));
    impacts.forEach(x=>discovery.push({...x,_type:"impact",_category:"impact"}));
    orgs.forEach(x=>discovery.push({...x,_type:"organization",_category:x.organization_type}));
    const filtered=discovery.filter(matchesFilters);
    const urgencyRank={urgent:0,high:1,normal:2,low:3};
    const sortMode=$("sort-listings")?.value||"recent";
    filtered.sort((a,b)=>{
      if(sortMode==="az") return String(a.title||a.name||"").localeCompare(String(b.title||b.name||""));
      if(sortMode==="urgency") return (urgencyRank[a.urgency]??4)-(urgencyRank[b.urgency]??4) || new Date(b.created_at||0)-new Date(a.created_at||0);
      if(sortMode==="deadline") {
        const da=new Date(a.needed_by||a.starts_at||"9999-12-31").getTime(), dbb=new Date(b.needed_by||b.starts_at||"9999-12-31").getTime();
        return da-dbb || new Date(b.created_at||0)-new Date(a.created_at||0);
      }
      return new Date(b.created_at||0)-new Date(a.created_at||0);
    });
    const count=$("discover-count");
    if(count) count.textContent=filtered.length+" matching listings · "+discovery.length+" total across the marketplace";
    $("discover-list").innerHTML=filtered.map(x=>{
      const actions=x._type==="volunteer"
        ? (user?'<button class="market-btn primary" data-apply="'+esc(x.id)+'">APPLY TO HELP</button>':'<button class="market-btn" data-login> SIGN IN TO APPLY </button>')
        : x._type==="regional"
          ? (safeUrl(x.application_url)?'<a class="market-btn primary" data-partner-opportunity-org="'+esc(x.organization_id||"")+'" href="'+esc(safeUrl(x.application_url))+'" target="_blank" rel="noopener">VIEW OPPORTUNITY ↗</a>':'<span class="market-chip">CONTACT THE LISTING ORGANIZATION</span>')
          : x._type==="need"
            ? (user?'<button class="market-btn primary" data-respond="'+esc(x.id)+'">OFFER TO HELP</button>':'<button class="market-btn" data-login>SIGN IN TO RESPOND</button>')
            : x._type==="impact" ? '<a class="market-btn" href="community-impact.html">EXPLORE IMPACT</a>'
            : (safeUrl(x.website_url)?'<a class="market-btn" data-partner-website="'+esc(x.id)+'" href="'+esc(safeUrl(x.website_url))+'" target="_blank" rel="noopener">ORGANIZATION WEBSITE ↗</a>':"");
      const sub=x._type==="volunteer"||x._type==="regional"?orgName(x.organization_id):x._type==="need"?regionOf(x):x._type==="organization"?x.service_area:x.service_area;
      const meta=x._type==="volunteer"?"Volunteer opportunity":x._type==="regional"?categoryLabel(x.opportunity_type):x._type==="need"?"Community need":x._type==="impact"?"Published impact report":categoryLabel(x.organization_type);
      const desc=x._type==="impact"?x.summary:x.description;
      const type=x._type==="need"?"need":x._type==="organization"?"organization":x._type==="impact"?"project":"opportunity";
      const contact=x.organization_id&&user&&["volunteer","regional","organization"].includes(x._type)?'<button class="market-btn" data-message-org="'+esc(x.organization_id)+'">MESSAGE ORGANIZATION</button>':""; return card(x.title||x.name,sub,desc,meta,actions+contact+bookmarkButton(type,x.id),x._type);
    }).join("")||'<div class="market-empty">No listings match these filters. Try another region or clear your search.</div>';
    $("needs-list").innerHTML=needs.filter(matchesFilters).map(x=>card(x.title,regionOf(x),x.description,categoryLabel(x.category)+" · "+String(x.urgency||"normal").toUpperCase(),(user?'<button class="market-btn primary" data-respond="'+esc(x.id)+'">I CAN HELP</button>':'<button class="market-btn" data-login>SIGN IN TO RESPOND</button>')+bookmarkButton("need",x.id))).join("")||'<div class="market-empty">No verified community needs match these filters yet.</div>';
    $("projects-list").innerHTML=impacts.filter(matchesFilters).map(x=>card(x.title,x.service_area,x.summary,"Published impact · "+x.reporting_year,'<a class="market-btn" href="community-impact.html">VIEW IMPACT REPORT</a>'+bookmarkButton("project",x.id))).join("")||'<div class="market-empty">No public impact reports have been published yet.</div>';
    const filteredPartnerAccounts=orgs.filter(matchesFilters);
    $("partners-list").innerHTML=filteredPartnerAccounts.map(x=>card(x.name,x.service_area,x.description,categoryLabel(x.organization_type),safeUrl(x.website_url)?'<a class="market-btn" data-partner-website="'+esc(x.id)+'" href="'+esc(safeUrl(x.website_url))+'" target="_blank" rel="noopener">VISIT WEBSITE ↗</a>':" "+bookmarkButton("organization",x.id))).join("")||'<div class="market-empty">No verified organizations match these filters.</div>';
    $("partners-list").querySelectorAll(".market-card").forEach((el,i)=>{el.dataset.partnerId=filteredPartnerAccounts[i]?.id||"";});
    observeMarketplacePartnerCards();
    $("k-orgs").textContent=orgs.length; $("k-opps").textContent=volunteerOpps.length+regionalOpps.length; $("k-needs").textContent=needs.length; $("k-projects").textContent=impacts.length;
    $("discover-list").querySelectorAll("[data-apply]").forEach(b=>b.addEventListener("click",()=>{const item=volunteerOpps.find(x=>x.id===b.dataset.apply);if(item?.organization_id)trackPartnerAnalytics(item.organization_id,"marketplace_listing_click");applyOpportunity(b.dataset.apply);}));
    $("needs-list").querySelectorAll("[data-respond]").forEach(b=>b.addEventListener("click",()=>respondNeed(b.dataset.respond)));
    $("discover-list").querySelectorAll("[data-respond]").forEach(b=>b.addEventListener("click",()=>respondNeed(b.dataset.respond)));
    document.querySelectorAll("[data-login]").forEach(b=>b.addEventListener("click",login));
    bindBookmarks();
    $("discover-list").querySelectorAll("[data-message-org]").forEach(b=>b.addEventListener("click",()=>{trackPartnerAnalytics(b.dataset.messageOrg,"marketplace_listing_click");tab("messages");$("message-org").value=b.dataset.messageOrg;startMarketConversation(user.id);}));
    renderSaved(); renderMatches();
  }
  async function applyOpportunity(id) {
    if(!signInPrompt())return;
    const message=prompt("Introduce yourself to the organizer and tell them how you would like to help (at least 10 characters):");
    if(!message||message.trim().length<10)return;
    const existing=await db.from("volunteer_signups").select("id").eq("opportunity_id",id).eq("user_id",user.id).maybeSingle();
    if(existing.error){alert(existing.error.message);return;}
    if(existing.data){alert("You have already applied. Open My Activity to review your application.");return;}
    const {data,error}=await db.from("volunteer_signups").insert({opportunity_id:id,user_id:user.id,status:"applied"}).select("id").single();
    if(error){alert(error.message);return;}
    const note=await db.from("volunteer_opportunity_messages").insert({signup_id:data.id,sender_id:user.id,body:message.trim()});
    alert(note.error?"Your application was submitted, but your message could not be sent. You can follow up through the Volunteer Center.":"Your application and private message were sent to the opportunity organizer.");
    await loadMine();
  }
  async function respondNeed(id) {
    if(!signInPrompt())return;
    const message=prompt("Tell the coordinator how you can help (at least 10 characters):");
    if(!message||message.trim().length<10)return;
    const need=needs.find(x=>x.id===id);
    const table=need? (need._source==="member"?"marketplace_need_submission_responses":"regional_need_responses") : "regional_need_responses";
    const payload=need&&need._source==="member"
      ? {submission_id:id,responder_id:user.id,message:message.trim(),status:"submitted"}
      : {need_id:id,responder_id:user.id,message:message.trim(),status:"submitted"};
    const {error}=await db.from(table).insert(payload);
    if(error){alert(error.code==="23505"?"You have already offered to help with this need.":error.message);return;}
    alert("Your private offer to help was sent to the need coordinator.");
    await loadMine();
  }
  function tab(name) {
    document.querySelectorAll("[data-tab]").forEach(b=>b.setAttribute("aria-selected",String(b.dataset.tab===name)));
    document.querySelectorAll("[data-panel]").forEach(p=>p.classList.toggle("market-hidden",p.dataset.panel!==name));
  }
  document.querySelectorAll("[data-tab]").forEach(b=>b.addEventListener("click",()=>tab(b.dataset.tab)));
  document.querySelectorAll("[data-jump]").forEach(a=>a.addEventListener("click",e=>{e.preventDefault();tab(a.dataset.jump);document.querySelector('[data-panel="'+a.dataset.jump+'"]')?.scrollIntoView({behavior:"smooth",block:"start"});}));
  ["search","region","category"].forEach(id=>$(id).addEventListener("input",render));
  $("clear-filters").addEventListener("click",()=>{$("search").value="";$("region").value="";$("category").value="";render();});
  $("sort-listings")?.addEventListener("change",render);
  ["search","region","category"].forEach(id=>$(id)?.addEventListener(id==="search"?"input":"change",render));
  $("search").insertAdjacentHTML("afterend",'<button class="market-btn market-save-search" id="save-current-search" type="button">SAVE THIS SEARCH + ALERT</button>');
  $("save-current-search").addEventListener("click",saveCurrentSearch);

  $("partners-list")?.addEventListener("click",e=>{const a=e.target.closest("[data-partner-website]");if(a)trackPartnerAnalytics(a.dataset.partnerWebsite,"website_click");});
  $("discover-list")?.addEventListener("click",e=>{const a=e.target.closest("[data-partner-opportunity-org]");if(a)trackPartnerAnalytics(a.dataset.partnerOpportunityOrg,"marketplace_listing_click");});
  async function loadData() {
    $("market-auth").textContent=user?"Signed in · You can apply, offer help, save listings and manage your profile.":"Browsing publicly · Sign in to apply, offer help, save listings or build a volunteer profile.";
    const [o,v,r,n,s,i]=await Promise.all([
      db.from("community_organizations").select("id,name,slug,organization_type,description,service_area,website_url,logo_url").eq("verification_status","verified").order("name").limit(250),
      db.from("volunteer_opportunities").select("id,title,description,organization,location,starts_at,ends_at,skills,slots,status,organization_id,created_at").eq("status","open").eq("is_published",true).order("created_at",{ascending:false}).limit(250),
      db.from("regional_opportunities").select("id,organization_id,title,description,opportunity_type,location,starts_at,ends_at,application_url,status,created_at").eq("status","published").order("created_at",{ascending:false}).limit(250),
      db.from("regional_needs").select("id,organization_id,title,category,service_area,description,urgency,estimated_people_affected,skills,needed_by,status,created_at").eq("status","verified").order("created_at",{ascending:false}).limit(250),
      db.from("marketplace_need_submissions").select("id,organization_id,title,category,service_area,description,urgency,estimated_people_affected,skills,needed_by,status,created_at").eq("status","published").order("created_at",{ascending:false}).limit(250),
      db.from("public_regional_impact_reports").select("id,title,reporting_year,service_area,summary,projects_completed,tasks_completed,verified_service_hours,verified_outcomes,participating_organizations,status,published_at").eq("status","published").order("published_at",{ascending:false}).limit(100)
    ]);
    orgs=o.data||[]; volunteerOpps=v.data||[]; regionalOpps=r.data||[]; needs=[...(n.data||[]).map(x=>({...x,_source:"regional"})),...(s.data||[]).map(x=>({...x,_source:"member"}))]; impacts=i.data||[];
    [[o,"organizations"],[v,"volunteer opportunities"],[r,"regional opportunities"],[n,"regional needs"],[s,"community-submitted needs"],[i,"impact reports"]].forEach(([res,label])=>{if(res.error)console.warn("Marketplace "+label+":",res.error.message);});
    const verifiedIds=new Set(orgs.map(x=>x.id));
    volunteerOpps=volunteerOpps.filter(x=>verifiedIds.has(x.organization_id));
    regionalOpps=regionalOpps.filter(x=>verifiedIds.has(x.organization_id));
    needs=needs.filter(x=>!x.organization_id||verifiedIds.has(x.organization_id));
    render();
  }
  async function loadAccess() {
    isAdmin=false;
    if(!user){managedOrgIds=[];$("need-form").hidden=true;say("need-status","Sign in to submit a community need for review or to offer help on a published listing.");return;}
    const [m,a]=await Promise.all([
      db.from("organization_members").select("organization_id,role,status").eq("user_id",user.id).eq("status","active"),
      db.rpc("tn_is_admin")
    ]);
    managedOrgIds=(m.data||[]).filter(x=>["owner","admin","coordinator"].includes(x.role)).map(x=>x.organization_id);
    isAdmin=a.data===true;
    if(isAdmin)$("moderation-tab").classList.remove("market-hidden");
    const choices=orgs.filter(x=>managedOrgIds.includes(x.id));
    $("need-org").innerHTML='<option value="">Personal / community submission</option>'+choices.map(x=>'<option value="'+esc(x.id)+'">'+esc(x.name)+'</option>').join("");
    $("need-org").required=false;
    $("need-form").hidden=false;
    say("need-status",choices.length?"Submit a community need for staff review, either personally or on behalf of a verified organization you manage.":"Submit a community need for staff review. Organization submissions are available to verified organization managers.");
  }
  $("need-form").addEventListener("submit",async e=>{
    e.preventDefault();if(!signInPrompt())return;
    const f=e.currentTarget, orgId=f.elements.organization_id.value||null;
    if(orgId&&!managedOrgIds.includes(orgId)){say("need-status","Choose an organization you are authorized to manage, or submit as a community member.","error");return;}
    const count=f.elements.quantity.value?Number(f.elements.quantity.value):null;
    const common={title:f.elements.title.value.trim(),category:f.elements.category.value,service_area:f.elements.region.value,description:f.elements.description.value.trim(),urgency:f.elements.urgency.value,estimated_people_affected:count,skills:split(f.elements.skills.value),needed_by:f.elements.needed_by.value||null};
    const result=orgId
      ? await db.from("regional_needs").insert({...common,organization_id:orgId,submitted_by:user.id,status:"submitted"})
      : await db.from("marketplace_need_submissions").insert({...common,organization_id:null,submitted_by:user.id,status:"pending"});
    const error=result.error;
    say("need-status",error?error.message:"Your need was submitted for staff review. It will appear publicly after approval.",error?"error":"success");
    if(!error){f.reset();await loadMine();}
  });

  async function loadProfile() {
    if(!user){empty("profile-status","Sign in to create a private volunteer profile.");return;}
    const {data,error}=await db.from("marketplace_volunteer_profiles").select("*").eq("user_id",user.id).maybeSingle();
    if(error){say("profile-status",error.message,"error");return;}
    profile=data||{skills:[],interests:[],preferred_regions:[]};
    const f=$("volunteer-profile-form");
    ["display_name","bio","availability","profile_visibility"].forEach(k=>{if(f.elements[k])f.elements[k].value=profile[k]||(k==="profile_visibility"?"private":"");});
    f.elements.skills.value=(profile.skills||[]).join(", ");
    f.elements.interests.value=(profile.interests||[]).join(", ");
    f.elements.regions.value=(profile.preferred_regions||[]).join(", ");
  }
  $("volunteer-profile-form").addEventListener("submit",async e=>{
    e.preventDefault();if(!signInPrompt())return;
    const f=e.currentTarget,payload={user_id:user.id,display_name:f.elements.display_name.value.trim()||null,bio:f.elements.bio.value.trim(),skills:split(f.elements.skills.value),interests:split(f.elements.interests.value),preferred_regions:split(f.elements.regions.value),availability:f.elements.availability.value.trim(),profile_visibility:f.elements.profile_visibility.value,updated_at:new Date().toISOString()};
    const {error}=await db.from("marketplace_volunteer_profiles").upsert(payload,{onConflict:"user_id"});
    say("profile-status",error?error.message:"Your private volunteer profile has been saved.",error?"error":"success");
    if(!error){profile=payload;renderMatches();await loadVolunteerDirectory();say("profile-status",payload.profile_visibility==="public"?"Your profile is public and now eligible to appear in the Volunteer Directory.":"Your profile is private and hidden from the Volunteer Directory.","success");}
  });
  function score(item) {
    if(!profile)return 0;
    const words=[...(profile.skills||[]),...(profile.interests||[])].map(x=>x.toLowerCase());
    const hay=searchText(item);
    let n=words.filter(w=>w&&hay.includes(w)).length*3;
    const region=regionOf(item).toLowerCase();
    n+=(profile.preferred_regions||[]).filter(x=>region.includes(x.toLowerCase())).length*2;
    return n;
  }
  function renderMatches() {
    if(!user){empty("match-list","Sign in and create a volunteer profile to receive recommendations.");return;}
    if(!profile||(!(profile.skills||[]).length&&!(profile.interests||[]).length&&!(profile.preferred_regions||[]).length)){empty("match-list","Add skills, causes or preferred regions to your private profile to unlock recommendations.");return;}
    const items=[...volunteerOpps.map(x=>({...x,_type:"volunteer"})),...regionalOpps.map(x=>({...x,_type:"regional"})),...needs.map(x=>({...x,_type:"need"}))]
      .map(x=>({...x,_score:score(x)})).filter(x=>x._score>0).sort((a,b)=>b._score-a._score).slice(0,12);
    $("match-list").innerHTML=items.map(x=>card(x.title,x._type==="need"?regionOf(x):orgName(x.organization_id),x.description,"MATCH SCORE "+x._score,(x._type==="need"?'<button class="market-btn primary" data-respond="'+esc(x.id)+'">OFFER TO HELP</button>':x._type==="volunteer"?'<button class="market-btn primary" data-apply="'+esc(x.id)+'">APPLY TO HELP</button>':"")+bookmarkButton(x._type==="need"?"need":"opportunity",x.id))).join("")||'<div class="market-empty">No strong matches yet. Broaden your profile or check back when new listings are posted.</div>';
    $("match-list").querySelectorAll("[data-apply]").forEach(b=>b.addEventListener("click",()=>applyOpportunity(b.dataset.apply)));
    $("match-list").querySelectorAll("[data-respond]").forEach(b=>b.addEventListener("click",()=>respondNeed(b.dataset.respond)));
    bindBookmarks($("match-list"));
  }
  async function loadBookmarks() {
    if(!user){bookmarks.clear();renderSaved();return;}
    const {data,error}=await db.from("marketplace_bookmarks").select("item_type,item_id").eq("user_id",user.id);
    if(error){console.warn(error.message);return;}
    bookmarks=new Set((data||[]).map(x=>x.item_type+":"+x.item_id));
  }
  function renderSaved() {
    if(!user){empty("saved-list","Sign in to keep a private list of opportunities, needs, organizations and impact reports.");return;}
    const items=[];
    for(const [type,id] of bookmarks){
      const x=type==="need"?needs.find(v=>v.id===id):type==="organization"?orgs.find(v=>v.id===id):type==="project"?impacts.find(v=>v.id===id):[...volunteerOpps,...regionalOpps].find(v=>v.id===id);
      if(x)items.push({type,id,x});
    }
    $("saved-list").innerHTML=items.map(({type,id,x})=>card(x.title||x.name,type==="need"?regionOf(x):type==="organization"?x.service_area:orgName(x.organization_id),x.description||x.summary,type==="need"?"Community need":type==="organization"?"Organization":type==="project"?"Impact report":"Opportunity",'<button class="market-btn" data-unsave="'+type+'" data-unsave-id="'+esc(id)+'">REMOVE FROM SAVED</button>')).join("")||'<div class="market-empty">Nothing saved yet. Use ☆ SAVE FOR LATER on a listing.</div>';
    $("saved-list").querySelectorAll("[data-unsave]").forEach(b=>b.addEventListener("click",()=>toggleBookmark(b.dataset.unsave,b.dataset.unsaveId)));
  }
  async function loadMine() {
    if(!user){empty("my-needs","Sign in to view your organization submissions.");empty("my-apps","Sign in to view your volunteer applications.");empty("my-responses","Sign in to view your offers to help.");return;}
    const [n,s,a,r,mr]=await Promise.all([
      db.from("regional_needs").select("id,title,status,created_at").eq("submitted_by",user.id).order("created_at",{ascending:false}),
      db.from("marketplace_need_submissions").select("id,title,status,created_at").eq("status","pending").order("created_at",{ascending:false}),
      db.from("volunteer_signups").select("id,opportunity_id,status,created_at").eq("user_id",user.id).order("created_at",{ascending:false}),
      db.from("regional_need_responses").select("id,need_id,message,status,created_at").eq("responder_id",user.id).order("created_at",{ascending:false}),
      db.from("marketplace_need_submission_responses").select("id,submission_id,message,status,created_at").eq("responder_id",user.id).order("created_at",{ascending:false})
    ]);
    const ownNeeds=[...(n.data||[]),...(s.data||[])], apps=a.data||[], responses=[...(r.data||[]).map(x=>({...x,_responseType:"regional",_needId:x.need_id})),...(mr.data||[]).map(x=>({...x,_responseType:"member",_needId:x.submission_id}))];
    $("my-needs").innerHTML=ownNeeds.map(x=>'<div class="market-row"><span>'+esc(x.title)+'</span><b>'+esc(x.status)+'</b></div>').join("")||"No organization needs submitted.";
    const titles=new Map([...volunteerOpps,...regionalOpps].map(x=>[x.id,x.title]));
    $("my-apps").innerHTML=apps.map(x=>'<div class="market-row"><span>'+esc(titles.get(x.opportunity_id)||"Volunteer opportunity")+'</span><b>'+esc(x.status)+'</b></div>').join("")||"No volunteer applications yet.";
    const needTitles=new Map(needs.map(x=>[x.id,x.title])); 
    let html=responses.map(x=>'<div class="market-row"><span>'+esc(needTitles.get(x._needId)||"Community need")+' · '+esc(x.message)+'</span><b>'+esc(x.status)+'</b></div>').join("");
    const regionalIds=(n.data||[]).map(x=>x.id);
    const memberIds=[...new Set([...(s.data||[]).map(x=>x.id),...needs.filter(x=>x._source==="member").map(x=>x.id)])];
    if(regionalIds.length||memberIds.length){
      const [rr,mr2]=await Promise.all([
        regionalIds.length?db.from("regional_need_responses").select("id,need_id,responder_id,message,status,created_at").in("need_id",regionalIds):Promise.resolve({data:[],error:null}),
        memberIds.length?db.from("marketplace_need_submission_responses").select("id,submission_id,responder_id,message,status,created_at").in("submission_id",memberIds):Promise.resolve({data:[],error:null})
      ]);
      const received=[...(rr.data||[]).map(x=>({...x,_responseType:"regional",_needId:x.need_id})),...(mr2.data||[]).filter(x=>x.responder_id!==user.id).map(x=>({...x,_responseType:"member",_needId:x.submission_id}))];
      if(!rr.error&&!mr2.error)html+=received.map(x=>'<div class="market-row"><span>Offer on '+esc(ownNeeds.find(n=>n.id===x._needId)?.title||needs.find(n=>n.id===x._needId)?.title||"your need")+' · '+esc(x.message)+'</span><b>'+esc(x.status)+'</b>'+(x.status==="submitted"?' <button class="market-btn primary" data-decision="accepted" data-response-type="'+x._responseType+'" data-response="'+esc(x.id)+'">ACCEPT</button> <button class="market-btn" data-decision="declined" data-response-type="'+x._responseType+'" data-response="'+esc(x.id)+'">DECLINE</button>':"")+'</div>').join("");
    }
    $("my-responses").innerHTML=html||"No offers or responses yet.";
    $("my-responses").querySelectorAll("[data-response]").forEach(b=>b.addEventListener("click",async()=>{const table=b.dataset.responseType==="member"?"marketplace_need_submission_responses":"regional_need_responses";const {error}=await db.from(table).update({status:b.dataset.decision}).eq("id",b.dataset.response);if(error)alert(error.message);else loadMine();}));
  }
  function matchesSearch(item,search) {
    const hay=searchText(item);
    return (!search.query||hay.includes(search.query.toLowerCase()))
      && (!(search.regions||[]).length||(search.regions||[]).some(r=>regionOf(item).toLowerCase().includes(r.toLowerCase())))
      && (!(search.categories||[]).length||(search.categories||[]).some(c=>[item.category,item.opportunity_type,item._category,item._type].includes(c)))
      && (!(search.skills||[]).length||(search.skills||[]).some(s=>(item.skills||[]).some(x=>x.toLowerCase().includes(s.toLowerCase()))));
  }
  async function saveCurrentSearch() {
    if(!signInPrompt())return;
    const query=$("search").value.trim(),region=$("region").value,category=$("category").value;
    const label=[query,region,categoryLabel(category)].filter(Boolean).join(" · ").slice(0,100)||"My marketplace search";
    const {error}=await db.from("marketplace_saved_searches").insert({user_id:user.id,label,query,regions:region?[region]:[],categories:category?[category]:[],skills:profile?.skills||[],alert_enabled:true,last_checked_at:new Date().toISOString()});
    if(error){alert(error.message);return;} await loadVolunteerTools();tab("searches");
  }
  async function loadVolunteerTools() {
    if(!user){savedSearches=[];alerts=[];renderSearches();renderAlerts();return;}
    const [s,a]=await Promise.all([
      db.from("marketplace_saved_searches").select("*").eq("user_id",user.id).order("created_at",{ascending:false}),
      db.from("marketplace_match_alerts").select("*").eq("user_id",user.id).order("created_at",{ascending:false}).limit(100)
    ]);
    savedSearches=s.data||[];alerts=a.data||[];
    await checkSavedSearchAlerts();
    const fresh=await db.from("marketplace_match_alerts").select("*").eq("user_id",user.id).order("created_at",{ascending:false}).limit(100);
    alerts=fresh.data||alerts;
    renderSearches();renderAlerts();
  }
  async function checkSavedSearchAlerts() {
    const current=[...volunteerOpps.map(x=>({...x,_type:"opportunity",_category:"volunteer"})),...regionalOpps.map(x=>({...x,_type:"opportunity",_category:x.opportunity_type})),...needs.map(x=>({...x,_type:"need",_category:x.category}))];
    for(const s of savedSearches.filter(x=>x.alert_enabled)){
      const since=new Date(s.last_checked_at).getTime();
      const fresh=current.filter(x=>new Date(x.created_at||0).getTime()>since&&matchesSearch(x,s));
      if(fresh.length){
        const rows=fresh.map(x=>({user_id:user.id,search_id:s.id,item_type:x._type,item_id:x.id,item_title:x.title,item_region:regionOf(x)}));
        const {error}=await db.from("marketplace_match_alerts").upsert(rows,{onConflict:"user_id,search_id,item_type,item_id",ignoreDuplicates:true});
        if(error)console.warn("Marketplace alert:",error.message);
      }
      await db.from("marketplace_saved_searches").update({last_checked_at:new Date().toISOString()}).eq("id",s.id).eq("user_id",user.id);
    }
  }
  function renderSearches() {
    if(!user){empty("saved-search-list","Sign in to save searches and enable in-app alerts.");return;}
    $("saved-search-list").innerHTML=savedSearches.map(s=>'<article class="market-alert-card"><strong>'+esc(s.label)+'</strong><p class="market-muted">'+esc([s.query,...(s.regions||[]),...(s.categories||[]).map(categoryLabel)].filter(Boolean).join(" · ")||"All listings")+'</p><div class="market-row"><label><input type="checkbox" data-search-toggle="'+esc(s.id)+'" '+(s.alert_enabled?"checked":"")+'> In-app alerts enabled</label><button class="market-btn" data-search-delete="'+esc(s.id)+'">DELETE</button></div></article>').join("")||'<div class="market-empty">No saved searches yet. Apply filters and select “Save this search + alert”.</div>';
    $("saved-search-list").querySelectorAll("[data-search-toggle]").forEach(b=>b.addEventListener("change",async()=>{const {error}=await db.from("marketplace_saved_searches").update({alert_enabled:b.checked}).eq("id",b.dataset.searchToggle).eq("user_id",user.id);if(error)alert(error.message);}));
    $("saved-search-list").querySelectorAll("[data-search-delete]").forEach(b=>b.addEventListener("click",async()=>{const {error}=await db.from("marketplace_saved_searches").delete().eq("id",b.dataset.searchDelete).eq("user_id",user.id);if(error)alert(error.message);else await loadVolunteerTools();}));
  }
  function renderAlerts() {
    if(!user){empty("match-alert-list","Sign in to view your private match alerts.");$("alert-count").textContent="";return;}
    $("alert-count").textContent=alerts.length?"("+alerts.length+")":"";
    $("match-alert-list").innerHTML=alerts.map(a=>'<article class="market-alert-card"><strong>'+esc(a.item_title)+'</strong><p class="market-muted">'+esc(a.item_type==="need"?"Community need":"Opportunity")+' · '+esc(a.item_region)+' · Saved search: '+esc(savedSearches.find(s=>s.id===a.search_id)?.label||"Saved search")+'</p></article>').join("")||'<div class="market-empty">No new match alerts yet. Save a search and check back when new listings are published.</div>';
  }

  async function loadVolunteerDirectory(){
    const box=$("volunteer-directory-list"); if(!box)return;
    const {data,error}=await db.from("marketplace_volunteer_profiles").select("user_id,display_name,bio,skills,interests,preferred_regions,availability,updated_at").eq("profile_visibility","public").order("updated_at",{ascending:false}).limit(200);
    if(error){empty("volunteer-directory-list","The volunteer directory could not be loaded: "+error.message);return;}
    directoryProfiles=data||[]; renderVolunteerDirectory();
    const orgSelect=$("message-org");
    if(orgSelect){const choices=orgs.filter(o=>managedOrgIds.includes(o.id));orgSelect.innerHTML='<option value="">Choose an organization</option>'+orgs.map(o=>'<option value="'+esc(o.id)+'">'+esc(o.name)+(managedOrgIds.includes(o.id)?" · MANAGED":"")+'</option>').join("");$("message-org-help").textContent=choices.length?"You manage "+choices.length+" verified organization(s). Choose one to contact a volunteer as its representative.":"Choose a verified organization to contact as a volunteer. Organization managers can message public volunteers on behalf of an organization.";}
  }
  function renderVolunteerDirectory(){
    const q=($("volunteer-directory-search")?.value||"").trim().toLowerCase(),region=($("volunteer-directory-region")?.value||"").toLowerCase();
    const list=directoryProfiles.filter(p=>(!q||[p.display_name,p.bio,...(p.skills||[]),...(p.interests||[])].join(" ").toLowerCase().includes(q))&&(!region||(p.preferred_regions||[]).some(x=>x.toLowerCase().includes(region))));
    $("volunteer-directory-list").innerHTML=list.map(p=>'<article class="market-card market-directory-card"><span class="market-chip">PUBLIC VOLUNTEER PROFILE</span><h3>'+esc(p.display_name||"Community Volunteer")+'</h3><p class="market-detail">'+esc(p.bio||"A community member interested in contributing locally.")+'</p><p><b>Skills</b><br>'+esc((p.skills||[]).join(" · ")||"Not listed")+'</p><p><b>Causes & interests</b><br>'+esc((p.interests||[]).join(" · ")||"Not listed")+'</p><p><b>Service areas</b><br>'+esc((p.preferred_regions||[]).join(" · ")||"Flexible")+'</p><p><b>Availability</b><br>'+esc(p.availability||"Discuss availability privately")+'</p><button class="market-btn primary" data-contact-volunteer="'+esc(p.user_id)+'">CONTACT PRIVATELY</button></article>').join("")||'<div class="market-empty">No public volunteer profiles match your search. Members can appear here by switching their profile visibility to Public.</div>';
    $("volunteer-directory-list").querySelectorAll("[data-contact-volunteer]").forEach(b=>b.addEventListener("click",()=>startMarketConversation(b.dataset.contactVolunteer)));
  }
  async function startMarketConversation(targetId){
    if(!signInPrompt())return;
    const orgId=$("message-org")?.value;if(!orgId){say("message-target","Choose an organization first, then contact a volunteer.","error");tab("messages");return;}
    const managed=managedOrgIds.includes(orgId), volunteerId=managed?targetId:user.id;
    if(!managed&&targetId!==user.id){say("message-target","To contact a volunteer as an organization, sign in with an active organization manager account.","error");return;}
    if(!managed&&targetId===user.id&&!profile){say("message-target","Save your volunteer profile before starting a conversation.","error");return;}
    const existing=await db.from("marketplace_message_threads").select("id").eq("organization_id",orgId).eq("volunteer_user_id",volunteerId).eq("status","open").maybeSingle();
    if(existing.error){say("message-target",existing.error.message,"error");return;}
    let threadId=existing.data?.id;
    if(!threadId){const p={organization_id:orgId,volunteer_user_id:volunteerId,initiated_by:user.id,context_type:"general",context_title:"Volunteer profile connection"};const {data,error}=await db.from("marketplace_message_threads").insert(p).select("id").single();if(error){say("message-target",error.message,"error");return;}threadId=data.id;}
    tab("messages");await loadMarketThreads();await openMarketThread(threadId);
  }
  async function loadMarketThreads(){
    if(!user){empty("market-thread-list","Sign in to use private marketplace messages.");return;}
    const {data,error}=await db.from("marketplace_message_threads").select("id,organization_id,volunteer_user_id,context_title,status,updated_at,community_organizations(name)").order("updated_at",{ascending:false}).limit(100);
    if(error){empty("market-thread-list","Unable to load conversations: "+error.message);return;}
    marketThreads=data||[];
    $("market-thread-list").innerHTML=marketThreads.map(t=>{const org=t.community_organizations?.name||"Verified organization";const label=t.volunteer_user_id===user.id?"Volunteer conversation · "+org:org+" · Volunteer";return '<button type="button" class="market-card market-thread" data-open-thread="'+esc(t.id)+'"><span class="market-chip">'+esc(t.status.toUpperCase())+'</span><h3>'+esc(label)+'</h3><p class="market-muted">'+esc(t.context_title||"Private conversation")+'</p><small>'+esc(new Date(t.updated_at).toLocaleString())+'</small></button>';}).join("")||'<div class="market-empty">No private conversations yet. Open a public volunteer profile and select Contact Privately to begin.</div>';
    $("market-thread-list").querySelectorAll("[data-open-thread]").forEach(b=>b.addEventListener("click",()=>openMarketThread(b.dataset.openThread)));
  }
  async function openMarketThread(id){
    const thread=marketThreads.find(t=>t.id===id);if(!thread)return;
    activeMarketThread=thread;$("market-thread-view").classList.remove("market-hidden");$("market-thread-title").textContent=(thread.community_organizations?.name||"Organization")+" · Private conversation";
    await loadMarketMessages();
  }
  async function loadMarketMessages(){
    if(!activeMarketThread)return;
    const {data,error}=await db.from("marketplace_messages").select("id,sender_id,body,created_at,read_at").eq("thread_id",activeMarketThread.id).order("created_at",{ascending:true});
    if(error){say("market-message-status",error.message,"error");return;}
    $("market-thread-messages").innerHTML='<div class="market-message-list">'+(data||[]).map(m=>'<div class="market-message '+(m.sender_id===user.id?"mine":"")+'"><p>'+esc(m.body)+'</p><small>'+(m.sender_id===user.id?"You":"Conversation participant")+' · '+esc(new Date(m.created_at).toLocaleString())+'</small></div>').join("")+'</div>'||'<div class="market-empty">No messages yet. Start the conversation.</div>';
    const unread=(data||[]).filter(m=>m.sender_id!==user.id&&!m.read_at).map(m=>m.id);
    if(unread.length)await db.from("marketplace_messages").update({read_at:new Date().toISOString()}).in("id",unread);
  }
  $("market-message-form")?.addEventListener("submit",async e=>{e.preventDefault();if(!activeMarketThread||!signInPrompt())return;const f=e.currentTarget,body=f.elements.body.value.trim();if(!body)return;const {error}=await db.from("marketplace_messages").insert({thread_id:activeMarketThread.id,sender_id:user.id,body});if(error){say("market-message-status",error.message,"error");return;}f.reset();say("market-message-status","Message sent.","success");await db.from("marketplace_message_threads").update({updated_at:new Date().toISOString()}).eq("id",activeMarketThread.id);await loadMarketMessages();await loadMarketThreads();});
  $("close-market-thread")?.addEventListener("click",()=>{$("market-thread-view").classList.add("market-hidden");activeMarketThread=null;});
  $("refresh-market-messages")?.addEventListener("click",async()=>{await loadMarketThreads();if(activeMarketThread)await loadMarketMessages();});
  $("volunteer-directory-search")?.addEventListener("input",renderVolunteerDirectory);
  $("volunteer-directory-region")?.addEventListener("change",renderVolunteerDirectory);
  \n  async function loadQueue() {
    if(!isAdmin){empty("review-queue","Staff review is available to authorized administrators.");return;}
    const [regional,community]=await Promise.all([
      db.from("regional_needs").select("id,title,category,service_area,description,urgency,created_at").in("status",["submitted","needs_review"]).order("created_at",{ascending:true}),
      db.from("marketplace_need_submissions").select("id,title,category,service_area,description,urgency,created_at").eq("status","pending").order("created_at",{ascending:true})
    ]);
    if(regional.error||community.error){empty("review-queue",regional.error?.message||community.error?.message);return;}
    const rows=[...(regional.data||[]).map(x=>({...x,_source:"regional"})),...(community.data||[]).map(x=>({...x,_source:"member"}))];
    $("review-queue").innerHTML=rows.map(x=>'<article class="market-card"><h3>'+esc(x.title)+'</h3><p>'+esc(regionOf(x))+' · '+esc(categoryLabel(x.category))+' · '+esc(x.urgency)+'</p><p>'+esc(x.description)+'</p><div class="market-row"><button class="market-btn primary" data-review="'+(x._source==="member"?"published":"verified")+'" data-source="'+x._source+'" data-id="'+esc(x.id)+'">VERIFY & PUBLISH</button><button class="market-btn" data-review="rejected" data-source="'+x._source+'" data-id="'+esc(x.id)+'">REJECT</button></div></article>').join("")||'<div class="market-empty">No community needs are waiting for review.</div>';
    $("review-queue").querySelectorAll("[data-review]").forEach(b=>b.addEventListener("click",async()=>{
      const now=new Date().toISOString();
      const table=b.dataset.source==="member"?"marketplace_need_submissions":"regional_needs";
      const payload=b.dataset.source==="member"?{status:b.dataset.review,reviewed_by:user.id,reviewed_at:now,updated_at:now}:{status:b.dataset.review,reviewed_by:user.id,reviewed_at:now,updated_at:now};
      const {error}=await db.from(table).update(payload).eq("id",b.dataset.id);
      if(error)alert(error.message);else{await loadData();await loadQueue();}
    }));
  }
  let marketplaceLoadRunning = false;
  let marketplaceLoadWatchdog = null;
  function showMarketplaceRetry(message) {
    const host=$("market-auth");
    if(!host)return;
    host.dataset.state="error";
    host.innerHTML="";
    const label=document.createElement("span");
    label.textContent=message+" ";
    const retry=document.createElement("button");
    retry.type="button";
    retry.className="market-btn";
    retry.textContent="RETRY MARKETPLACE";
    retry.addEventListener("click",()=>load(true),{once:true});
    host.append(label,retry);
  }
  async function load(force=false) {
    if(marketplaceLoadRunning&&!force)return;
    marketplaceLoadRunning=true;
    clearTimeout(marketplaceLoadWatchdog);
    say("market-auth","Connecting to the community marketplace…");
    marketplaceLoadWatchdog=setTimeout(()=>{
      showMarketplaceRetry("The marketplace is taking longer than expected to connect. Your page is still safe to use; retry the data connection.");
    },12000);
    try {
      const authResult=await Promise.race([
        db.auth.getUser(),
        new Promise((_,reject)=>setTimeout(()=>reject(new Error("The sign-in service did not respond in time.")),18000))
      ]);
      const {data,error}=authResult;if(error)throw error;user=data.user||null;
      await loadData();
      await loadAccess();
      if(user){await loadBookmarks();await loadProfile();await loadMine();await loadVolunteerTools();}
      else{profile=null;await loadBookmarks();await loadProfile();await loadMine();await loadVolunteerTools();}
      await loadVolunteerDirectory();
      await loadMarketThreads();
      if(isAdmin)await loadQueue();else empty("review-queue","Staff review is available to authorized administrators.");
      render();
      say("market-auth",user
        ?"Marketplace ready · Signed in. You can apply, offer help, save listings and manage your profile."
        :"Marketplace ready · Browsing publicly. Sign in to apply, offer help, save listings or build your volunteer profile.","success");
    } catch(error) {
      console.error("Service Marketplace:",error);
      showMarketplaceRetry("The marketplace could not finish loading: "+(error?.message||"Connection error")+".");
    } finally {
      clearTimeout(marketplaceLoadWatchdog);
      marketplaceLoadRunning=false;
    }
  }
  db.auth.onAuthStateChange((_event,session)=>{user=session?.user||null;setTimeout(()=>load(true),0);});
  load();
})();