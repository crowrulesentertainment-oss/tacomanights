(()=>{"use strict";
const cfg=window.TACOMA_NIGHTS_CONFIG||{},db=window.__tnSupabaseClient||(window.supabase?.createClient&&cfg.supabaseUrl&&cfg.supabaseAnonKey?window.supabase.createClient(cfg.supabaseUrl,cfg.supabaseAnonKey,{auth:{persistSession:true,autoRefreshToken:true,detectSessionInUrl:true}}):null);
const $=s=>document.querySelector(s),all=s=>[...document.querySelectorAll(s)],node=(tag,txt,cls)=>{const n=document.createElement(tag);if(txt!==undefined)n.textContent=txt;if(cls)n.className=cls;return n;};
const say=(el,msg)=>{if(el)el.textContent=msg;};
const accessMessage=msg=>{const el=$("[data-control-status] .access-card p");if(el)el.textContent=msg;};
async function init(){
 const root=$(".cr2");if(!root)return;
 if(!db){accessMessage("Supabase is unavailable. Check the public configuration and reload.");return}
 try{
  const {data:sessionData,error:sessionError}=await db.auth.getSession();if(sessionError)throw sessionError;
  const user=sessionData.session?.user;if(!user){accessMessage("Sign in with an authorized Tacoma Nights account to access this workspace.");return}
  const {data:membership,error:membershipError}=await db.from("tn_memberships").select("display_name,role,status").eq("user_id",user.id).maybeSingle();
  if(membershipError)throw membershipError;
  if(!membership||membership.status!=="active"||!["administrator","producer","editor","moderator"].includes(membership.role)){accessMessage("This account does not have active Tacoma Nights management permissions.");return}
  say($("[data-cr2-global-status]"),"SIGNED IN · "+(membership.display_name||user.email)+" · "+membership.role.toUpperCase()+" · database security active");
  root.hidden=false;const access=$("[data-control-status]");if(access)access.hidden=true;
  wireFilters();wireNavigation();
  await Promise.allSettled([loadContent(),loadSettings(),loadVideo("tn_homepage_featured_video"),loadVideo("tn_homepage_hero_video"),loadHomepageModules(),loadAnnouncements()]);
  wireContent(user);wireSettings();wireVideo(user);wirePageEditor();wireHomepageModules(user);wireHeroStudio(user);wireAnnouncements(user);
 }catch(e){accessMessage("Access check failed: "+(e.message||"Please reload and try again."));}
}
async function loadContent(){
 const list=$("[data-cr2-content-list]"),count=$("[data-cr2-content-count]");if(!list)return;
 list.textContent="Loading content…";
 const {data,error}=await db.from("tn_content").select("id,content_type,slug,title,excerpt,body,image_url,video_url,status").order("created_at",{ascending:false}).limit(100);
 if(error){list.textContent="Content library unavailable: "+error.message;return}
 say(count,String(data?.length||0));list.replaceChildren();
 if(!data?.length){list.append(node("p","No content records yet.","cr2-muted"));return}
 for(const item of data){
  const card=node("article",undefined,"cr2-item"),top=node("div"),tag=node("span",item.content_type||"content","cr2-pill"),title=node("h3",item.title||"Untitled"),meta=node("p",(item.slug||"no-slug")+" · "+(item.status||"draft"));
  top.append(tag);card.append(top,title,meta);
  if(item.excerpt)card.append(node("p",item.excerpt));
  const actions=node("div",undefined,"cr2-actions"),edit=node("button","Edit"),toggle=node("button",item.status==="published"?"Unpublish":"Publish"),archive=node("button","Archive");
  edit.type=toggle.type=archive.type="button";
  edit.addEventListener("click",()=>fillContent(item));
  toggle.addEventListener("click",async()=>{toggle.disabled=true;const next=item.status==="published"?"draft":"published";const patch={status:next,published_at:next==="published"?new Date().toISOString():null};const r=await db.from("tn_content").update(patch).eq("id",item.id);toggle.disabled=false;if(r.error){say($("[data-cr2-content-status]"),r.error.message);return}say($("[data-cr2-content-status]"),"Publication status updated.");await loadContent()});
  archive.addEventListener("click",async()=>{if(!confirm("Archive “"+(item.title||"this content")+"”?"))return;archive.disabled=true;const r=await db.from("tn_content").update({status:"archived",published_at:null}).eq("id",item.id);archive.disabled=false;if(r.error){say($("[data-cr2-content-status]"),r.error.message);return}say($("[data-cr2-content-status]"),"Content archived.");await loadContent()});
  actions.append(edit,toggle,archive);card.append(actions);list.append(card);
 }
}
function fillContent(item){
 const f=$("[data-cr2-content-form]");if(!f)return;
 for(const key of ["id","content_type","slug","title","excerpt","body","image_url","video_url","status"])if(f.elements[key])f.elements[key].value=item[key]??"";
 say($("[data-cr2-content-status]"),"Editing: "+item.title);f.scrollIntoView({behavior:"smooth",block:"start"});
}
function wireContent(user){
 const f=$("[data-cr2-content-form]");if(!f)return;
 f.addEventListener("submit",async e=>{
  e.preventDefault();const b=f.querySelector('button[type="submit"]'),status=$("[data-cr2-content-status]");b.disabled=true;say(status,"Saving…");
  const d=Object.fromEntries(new FormData(f));const id=d.id;const publish=d.status==="published";
  const record={content_type:d.content_type,slug:d.slug,title:d.title,excerpt:d.excerpt||"",body:d.body||"",image_url:d.image_url||null,video_url:d.video_url||null,status:d.status,created_by:user.id,published_at:publish?new Date().toISOString():null,updated_at:new Date().toISOString()};
  const r=id?await db.from("tn_content").update(record).eq("id",id):await db.from("tn_content").insert(record);
  b.disabled=false;if(r.error){say(status,"Save failed: "+r.error.message);return}
  f.reset();f.elements.id.value="";say(status,id?"Changes saved.":"New content created.");await loadContent();
 });
 const reset=$("[data-cr2-reset]");reset?.addEventListener("click",()=>{f.reset();f.elements.id.value="";say($("[data-cr2-content-status]"),"Form cleared.")});
}
async function loadSettings(){
 const list=$("[data-cr2-settings-list]");if(!list)return;list.textContent="Loading settings…";
 const {data,error}=await db.from("tacoma_nights_site_settings").select("setting_key,setting_value,updated_at").order("setting_key").limit(150);
 if(error){list.textContent="Site settings unavailable: "+error.message;return}
 list.replaceChildren();if(!data?.length){list.append(node("p","No site settings have been saved yet.","cr2-muted"));return}
 for(const item of data){const card=node("article",undefined,"cr2-item"),key=node("h3",item.setting_key),value=node("p",item.setting_value),actions=node("div",undefined,"cr2-actions"),edit=node("button","Edit");edit.type="button";edit.addEventListener("click",()=>{const f=$("[data-cr2-setting-form]");f.elements.setting_key.value=item.setting_key;f.elements.setting_value.value=item.setting_value;f.scrollIntoView({behavior:"smooth",block:"center"})});actions.append(edit);card.append(key,value,actions);list.append(card)}
}
function wireSettings(){
 const f=$("[data-cr2-setting-form]");if(!f)return;
 f.addEventListener("submit",async e=>{e.preventDefault();const b=f.querySelector('button[type="submit"]'),status=f.querySelector('[role="status"]');b.disabled=true;say(status,"Saving site setting…");
 const d=Object.fromEntries(new FormData(f));const r=await db.from("tacoma_nights_site_settings").upsert({setting_key:d.setting_key.trim(),setting_value:d.setting_value,updated_at:new Date().toISOString()},{onConflict:"setting_key"});
 b.disabled=false;if(r.error){say(status,"Save blocked: "+r.error.message);return}say(status,"Setting saved. Pages that read this key will use the new value.");await loadSettings();
 });
}
async function loadVideo(table){
 const f=$('[data-cr2-video-form="'+table+'"]');if(!f)return;
 const {data,error}=await db.from(table).select("id,youtube_video_id,title,description,is_active").eq("id",1).maybeSingle();
 if(error){say(f.querySelector('[role="status"]'),"Read unavailable: "+error.message);return}
 if(data){f.elements.youtube_video_id.value=data.youtube_video_id||"";f.elements.title.value=data.title||"";f.elements.description.value=data.description||"";f.elements.is_active.checked=!!data.is_active}renderVideoPreview(f);
}
function wirePageEditor(){
 const f=$("[data-cr2-page-form]");if(!f)return;
 f.addEventListener("submit",async e=>{
  e.preventDefault();const b=f.querySelector('button[type="submit"]'),status=f.querySelector('[role="status"]');b.disabled=true;say(status,"Saving page text…");
  const d=Object.fromEntries(new FormData(f));let path=d.page_path.trim();
  if(!path.startsWith("/"))path="/"+path;
  if(!path.endsWith("/"))path+="/";
  if(path.includes("..")||path.includes("?")||path.includes("#")){b.disabled=false;say(status,"Enter a site-relative page path without query strings.");return}
  const selector=d.selector.trim();try{document.querySelector(selector)}catch{b.disabled=false;say(status,"That CSS selector is not valid.");return}
  const key="page:"+path+":"+selector;
  const r=await db.from("tacoma_nights_site_settings").upsert({setting_key:key,setting_value:d.setting_value,updated_at:new Date().toISOString()},{onConflict:"setting_key"});
  b.disabled=false;if(r.error){say(status,"Save blocked: "+r.error.message);return}
  say(status,"Page text saved. Visitors will see it after the page refreshes.");
  const current=location.pathname.replace(/index\.html$/,"").replace(/\/{2,}/g,"/");
  if(current===path){try{document.querySelectorAll(selector).forEach(el=>{if(!/^(SCRIPT|STYLE|INPUT|TEXTAREA|SELECT)$/i.test(el.tagName))el.textContent=d.setting_value})}catch{}}
  await loadSettings();
 });
}
function wireVideo(user){
 all("[data-cr2-video-form]").forEach(f=>{f.elements.youtube_video_id?.addEventListener("input",()=>renderVideoPreview(f));f.addEventListener("submit",async e=>{
  e.preventDefault();const table=f.dataset.cr2VideoForm,b=f.querySelector('button[type="submit"]'),status=f.querySelector('[role="status"]');b.disabled=true;say(status,"Saving…");
  const d=Object.fromEntries(new FormData(f));const videoId=(d.youtube_video_id||"").trim().replace(/^.*(?:youtu\.be\/|v=|embed\/|shorts\/)/,"").split(/[?&/]/)[0];
  if(!/^[A-Za-z0-9_-]{6,20}$/.test(videoId)){b.disabled=false;say(status,"Enter a valid YouTube video ID or YouTube URL.");return}
  const record={id:1,youtube_video_id:videoId,title:d.title,description:d.description||"",is_active:f.elements.is_active.checked,updated_by:user.id,updated_at:new Date().toISOString()};
  const r=await db.from(table).upsert(record,{onConflict:"id"});b.disabled=false;
  if(r.error){say(status,"Save blocked by database permissions: "+r.error.message);return}
  say(status,"Video setting saved.");await loadVideo(table);
 });});
}
function renderVideoPreview(form){const host=form.querySelector("[data-cr2-video-preview]");if(!host)return;const raw=form.elements.youtube_video_id?.value||"",id=heroYoutubeId(raw);host.replaceChildren();if(!id){host.append(node("p","Enter a valid YouTube video ID or URL to preview the video."));return}const frame=node("iframe");frame.src="https://www.youtube-nocookie.com/embed/"+encodeURIComponent(id)+"?rel=0&playsinline=1";frame.title=form.elements.title?.value||"YouTube video preview";frame.loading="lazy";frame.allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share";frame.allowFullscreen=true;host.append(frame)}
async function loadHeroSlides(){
 const host=$("[data-cr2-hero-list]"),count=$("[data-cr2-hero-count]");if(!host)return;
 host.textContent="Loading hero slides…";
 const {data,error}=await db.from("tn_homepage_modules").select("id,module_type,slug,title,eyebrow,body,cta_label,cta_url,media_url,background_image_url,sort_order,metadata,status,is_active,publish_at,expire_at,created_by,updated_by").eq("module_type","hero_slide").order("sort_order").order("created_at");
 if(error){host.textContent="Hero slides unavailable: "+error.message; say(count,"Could not load slides");return}
 const items=data||[];say(count,items.length+" HERO SLIDE"+(items.length===1?"":"S")+" · "+items.filter(x=>x.status==="published"&&x.is_active).length+" LIVE");
 host.replaceChildren();
 if(!items.length){host.append(node("p","No hero slides yet. Create a Hero slide in the editor below.","cr2-muted"));return}
 items.forEach((item,index)=>{
  const card=node("article",undefined,"hero-slide-card"),media=node("div",undefined,"hero-slide-media");
  const imgUrl=item.background_image_url||"";
  if(imgUrl){const img=node("img");img.src=imgUrl;img.alt="";img.loading="lazy";img.onerror=()=>{img.remove();media.append(node("span","IMAGE PREVIEW UNAVAILABLE","hero-no-image"))};media.append(img)}
  else media.append(node("span","NO BACKGROUND IMAGE","hero-no-image"));
  const videoId=heroYoutubeId(item.media_url);
  if(videoId){const badge=node("span","VIDEO · "+videoId,"hero-video-badge");media.append(badge)}
  const info=node("div",undefined,"hero-slide-info"),top=node("div",undefined,"hero-slide-top");
  top.append(node("span","SLIDE "+String(index+1).padStart(2,"0"),"cr2-pill"),node("span",item.status==="published"&&item.is_active?"LIVE":item.status==="draft"?"DRAFT":item.is_active?"ACTIVE":"HIDDEN","hero-state "+(item.status==="published"&&item.is_active?"is-live":"")));
  info.append(top,node("h4",item.title||item.slug),node("p",(item.eyebrow||"No eyebrow")+" · Order "+item.sort_order));
  const details=node("p",((item.cta_label&&item.cta_url)?("CTA: "+item.cta_label):"No primary CTA")+(Array.isArray(item.metadata?.links)?" · "+item.metadata.links.length+" extra links":"")+(item.media_url?" · Video attached":""),"hero-slide-details");info.append(details);
  const actions=node("div",undefined,"hero-slide-actions");
  const edit=node("button","EDIT SLIDE"),up=node("button","↑"),down=node("button","↓"),duplicate=node("button","DUPLICATE"),toggle=node("button",item.is_active?"HIDE":"ACTIVATE"),del=node("button","DELETE");
  [edit,up,down,duplicate,toggle,del].forEach(b=>b.type="button");
  edit.className="primary";edit.addEventListener("click",()=>{const f=$("[data-cr2-home-module-form]");for(const k of ["id","module_type","slug","title","eyebrow","body","cta_label","cta_url","media_url","background_image_url","sort_order","status"])if(f.elements[k])f.elements[k].value=item[k]??"";f.elements.is_active.checked=!!item.is_active;f.elements.metadata.value=JSON.stringify(item.metadata||{},null,2);renderLinkRows(f,item.metadata?.links||[]);f.elements.publish_at.value=item.publish_at?new Date(item.publish_at).toISOString().slice(0,16):"";f.elements.expire_at.value=item.expire_at?new Date(item.expire_at).toISOString().slice(0,16):"";say($("[data-cr2-home-status]"),"Editing hero slide: "+item.title);f.scrollIntoView({behavior:"smooth",block:"start"})});
  const move=async delta=>{const nextIndex=index+delta;if(nextIndex<0||nextIndex>=items.length)return;up.disabled=down.disabled=true;const reordered=[...items];[reordered[index],reordered[nextIndex]]=[reordered[nextIndex],reordered[index]];for(let n=0;n<reordered.length;n++){const result=await db.from("tn_homepage_modules").update({sort_order:(n+1)*10,updated_at:new Date().toISOString()}).eq("id",reordered[n].id);if(result.error){say($("[data-cr2-home-status]"),"Order update stopped: "+result.error.message);await loadHeroSlides();return}}say($("[data-cr2-home-status]"),"Hero slide order updated.");await loadHeroSlides();await loadHomepageModules()};
  up.disabled=index===0;down.disabled=index===items.length-1;up.addEventListener("click",()=>move(-1));down.addEventListener("click",()=>move(1));
  duplicate.addEventListener("click",async()=>{const copy={module_type:"hero_slide",slug:(item.slug||"hero-slide")+"-copy-"+Date.now().toString().slice(-5),title:(item.title||"Hero slide")+" (Copy)",eyebrow:item.eyebrow||"",body:item.body||"",cta_label:item.cta_label||null,cta_url:item.cta_url||null,media_url:item.media_url||null,background_image_url:item.background_image_url||null,sort_order:(Number(item.sort_order)||0)+1,metadata:item.metadata||{},status:"draft",is_active:false,publish_at:null,expire_at:null,created_by:user.id,updated_by:user.id,updated_at:new Date().toISOString()};duplicate.disabled=true;const r=await db.from("tn_homepage_modules").insert(copy);duplicate.disabled=false;if(r.error){say($("[data-cr2-home-status]"),"Duplicate failed: "+r.error.message);return}say($("[data-cr2-home-status]"),"Slide duplicated as an inactive draft. Edit it before publishing.");await loadHeroSlides();await loadHomepageModules()});
  toggle.addEventListener("click",async()=>{toggle.disabled=true;const r=await db.from("tn_homepage_modules").update({is_active:!item.is_active,updated_at:new Date().toISOString()}).eq("id",item.id);toggle.disabled=false;if(r.error){say($("[data-cr2-home-status]"),r.error.message);return}say($("[data-cr2-home-status]"),item.is_active?"Slide hidden from the homepage.":"Slide activated.");await loadHeroSlides();await loadHomepageModules()});
  del.addEventListener("click",async()=>{if(!confirm("Permanently delete hero slide “"+item.title+"”?"))return;del.disabled=true;const r=await db.from("tn_homepage_modules").delete().eq("id",item.id);del.disabled=false;if(r.error){say($("[data-cr2-home-status]"),r.error.message);return}say($("[data-cr2-home-status]"),"Hero slide deleted.");await loadHeroSlides();await loadHomepageModules()});
  actions.append(edit,up,down,duplicate,toggle,del);card.append(media,info,actions);host.append(card);
 });
}
function heroYoutubeId(value){if(!value)return"";const m=String(value).match(/(?:youtu\.be\/|youtube\.com\/(?:watch\?.*v=|embed\/|shorts\/))([A-Za-z0-9_-]{6,20})/);return m?m[1]:/^[A-Za-z0-9_-]{6,20}$/.test(value)?value:""}
function wireHeroStudio(user){$("[data-cr2-hero-refresh]")?.addEventListener("click",()=>loadHeroSlides())}
async function loadHomepageModules(){
 const list=$("[data-cr2-home-list]"),count=$("[data-cr2-home-module-count]");if(!list)return;list.textContent="Loading homepage content…";
 const {data,error}=await db.from("tn_homepage_modules").select("id,module_type,slug,title,eyebrow,body,cta_label,cta_url,media_url,background_image_url,sort_order,metadata,status,is_active,publish_at,expire_at").order("module_type").order("sort_order").limit(200);
 if(error){list.textContent="Homepage CMS unavailable: "+error.message;return}
 list.replaceChildren();say(count,String(data?.length||0));loadHeroSlides();if(!data?.length){list.append(node("p","No homepage CMS records yet. Create your first slide, program or announcement above.","cr2-muted"));return}
 for(const item of data){const card=node("article",undefined,"cr2-item"),head=node("div"),pill=node("span",item.module_type.replaceAll("_"," "),"cr2-pill"),title=node("h3",item.title||item.slug),meta=node("p",item.slug+" · "+item.status+" · "+(item.is_active?"active":"inactive")+" · order "+item.sort_order),body=node("p",item.body||"");head.append(pill);card.append(head,title,meta);if(item.body)card.append(body);if(item.publish_at||item.expire_at)card.append(node("p","Schedule: "+(item.publish_at||"immediate")+" → "+(item.expire_at||"no expiry")));
 const actions=node("div",undefined,"cr2-actions"),edit=node("button","Edit"),toggle=node("button",item.is_active?"Deactivate":"Activate"),del=node("button","Delete");edit.type=toggle.type=del.type="button";
 edit.addEventListener("click",()=>{const f=$("[data-cr2-home-module-form]");for(const k of ["id","module_type","slug","title","eyebrow","body","cta_label","cta_url","media_url","background_image_url","sort_order","status"])if(f.elements[k])f.elements[k].value=item[k]??"";f.elements.is_active.checked=!!item.is_active;f.elements.metadata.value=JSON.stringify(item.metadata||{},null,2);renderLinkRows(f,item.metadata?.links||[]);f.elements.publish_at.value=item.publish_at?new Date(item.publish_at).toISOString().slice(0,16):"";f.elements.expire_at.value=item.expire_at?new Date(item.expire_at).toISOString().slice(0,16):"";say($("[data-cr2-home-status]"),"Editing "+item.title);f.scrollIntoView({behavior:"smooth",block:"start"})});
 toggle.addEventListener("click",async()=>{toggle.disabled=true;const r=await db.from("tn_homepage_modules").update({is_active:!item.is_active,updated_at:new Date().toISOString()}).eq("id",item.id);toggle.disabled=false;if(r.error){say($("[data-cr2-home-status]"),r.error.message);return}say($("[data-cr2-home-status]"),"Homepage module updated.");await loadHomepageModules()});
 del.addEventListener("click",async()=>{if(!confirm("Delete homepage content “"+item.title+"”?"))return;del.disabled=true;const r=await db.from("tn_homepage_modules").delete().eq("id",item.id);del.disabled=false;if(r.error){say($("[data-cr2-home-status]"),r.error.message);return}say($("[data-cr2-home-status]"),"Homepage content deleted.");await loadHomepageModules()});actions.append(edit,toggle,del);card.append(actions);list.append(card);
 }
}
async function loadAnnouncements(){
 const list=$("[data-cr-announcement-list]"),count=$("[data-cr-announcement-count]");if(!list)return;
 list.textContent="Loading announcements…";
 const {data,error}=await db.from("tn_homepage_modules").select("id,slug,title,eyebrow,body,cta_label,cta_url,sort_order,status,is_active").eq("module_type","announcement").order("sort_order").limit(100);
 if(error){list.textContent="Announcements unavailable: "+error.message;return}
 say(count,String(data?.length||0)+" announcement records");list.replaceChildren();
 if(!data?.length){list.append(node("p","No announcements yet. Create the first one above.","cr2-muted"));return}
 for(const item of data){
  const card=node("article",undefined,"cr2-item"),pill=node("span",item.status+" · "+(item.is_active?"active":"inactive"),"cr2-pill"),title=node("h3",item.title||"Untitled"),meta=node("p",(item.eyebrow||"No category")+" · display order "+item.sort_order);
  card.append(pill,title,meta);if(item.body)card.append(node("p",item.body));
  const actions=node("div",undefined,"cr2-actions"),edit=node("button","Edit"),toggle=node("button",item.is_active?"Deactivate":"Activate"),del=node("button","Delete");
  edit.type=toggle.type=del.type="button";
  edit.addEventListener("click",()=>{const f=$("[data-cr-announcement-form]");for(const k of ["id","slug","title","eyebrow","body","cta_label","cta_url","sort_order","status"])if(f.elements[k])f.elements[k].value=item[k]??"";f.elements.is_active.checked=!!item.is_active;say($("[data-cr-announcement-status]"),"Editing: "+item.title);f.scrollIntoView({behavior:"smooth",block:"start"})});
  toggle.addEventListener("click",async()=>{toggle.disabled=true;const r=await db.from("tn_homepage_modules").update({is_active:!item.is_active,updated_at:new Date().toISOString()}).eq("id",item.id);toggle.disabled=false;if(r.error){say($("[data-cr-announcement-status]"),"Update failed: "+r.error.message);return}say($("[data-cr-announcement-status]"),"Announcement visibility updated.");await loadAnnouncements()});
  del.addEventListener("click",async()=>{if(!confirm("Delete announcement “"+item.title+"”?"))return;del.disabled=true;const r=await db.from("tn_homepage_modules").delete().eq("id",item.id);del.disabled=false;if(r.error){say($("[data-cr-announcement-status]"),"Delete failed: "+r.error.message);return}say($("[data-cr-announcement-status]"),"Announcement deleted.");await loadAnnouncements();await loadHomepageModules()});
  actions.append(edit,toggle,del);card.append(actions);list.append(card);
 }
}
function wireAnnouncements(user){
 const f=$("[data-cr-announcement-form]");if(!f)return;
 f.addEventListener("submit",async e=>{
  e.preventDefault();const b=f.querySelector('button[type="submit"]'),status=$("[data-cr-announcement-status]");b.disabled=true;say(status,"Saving announcement…");
  const d=Object.fromEntries(new FormData(f)),record={module_type:"announcement",slug:d.slug.trim(),title:d.title.trim(),eyebrow:d.eyebrow||"",body:d.body||"",cta_label:d.cta_label||null,cta_url:d.cta_url||null,sort_order:Number(d.sort_order)||100,status:d.status,is_active:f.elements.is_active.checked,metadata:{},updated_by:user.id,updated_at:new Date().toISOString()};
  let r;if(d.id)r=await db.from("tn_homepage_modules").update(record).eq("id",d.id);else{record.created_by=user.id;r=await db.from("tn_homepage_modules").insert(record)}
  b.disabled=false;if(r.error){say(status,"Save failed: "+r.error.message);return}
  f.reset();f.elements.id.value="";f.elements.sort_order.value="100";f.elements.is_active.checked=true;say(status,d.id?"Announcement updated.":"Announcement created.");await loadAnnouncements();await loadHomepageModules();
 });
 $("[data-cr-announcement-reset]")?.addEventListener("click",()=>{f.reset();f.elements.id.value="";f.elements.sort_order.value="100";f.elements.is_active.checked=true;say($("[data-cr-announcement-status]"),"Form cleared.")});
}
function renderLinkRows(form,links){
 const host=form.querySelector("[data-cr2-link-list]");if(!host)return;host.replaceChildren();
 (Array.isArray(links)?links:[]).forEach(item=>addLinkRow(host,item));
}
function addLinkRow(host,item={}){
 const row=node("div",undefined,"cr2-link-row"),makeField=(caption,control)=>{const wrap=node("div",undefined,"cr2-link-field"),label=node("label",caption);wrap.append(label,control);return wrap};
 const labelInput=node("input"),urlInput=node("input"),targetSelect=node("select");
 labelInput.type="text";labelInput.maxLength=80;labelInput.placeholder="e.g. Watch Now";labelInput.value=item.label||"";
 urlInput.type="text";urlInput.maxLength=1000;urlInput.placeholder="./episodes/ or https://…";urlInput.value=item.url||"";
 targetSelect.append(new Option("Same tab","_self"),new Option("New tab","_blank"));targetSelect.value=item.target==="_self"?"_self":"_blank";
 const remove=node("button","REMOVE","cr2-link-remove");remove.type="button";remove.addEventListener("click",()=>row.remove());
 row.append(makeField("Button label",labelInput),makeField("Destination URL",urlInput),makeField("Open link",targetSelect),remove);host.append(row);
}
function readLinkRows(form){
 const rows=[...form.querySelectorAll("[data-cr2-link-list] .cr2-link-row")],items=[];
 for(const row of rows){const inputs=row.querySelectorAll("input,select"),label=inputs[0].value.trim(),url=inputs[1].value.trim(),target=inputs[2].value;
  if(!label&&!url)continue;if(!label||!url)return{error:"Each additional link needs both a button label and a destination URL."};
  if(/^\\s*(javascript|data):/i.test(url))return{error:"Slide links must use a web address or a site-relative URL."};
  items.push({label,url,target:target==="_self"?"_self":"_blank"});
 }return{items};
}
function wireHomepageModules(user){
 const f=$("[data-cr2-home-module-form]");if(!f)return;
 f.querySelector("[data-cr2-add-link]")?.addEventListener("click",()=>addLinkRow(f.querySelector("[data-cr2-link-list]")));
 f.addEventListener("submit",async e=>{e.preventDefault();const b=f.querySelector('button[type="submit"]'),status=$("[data-cr2-home-status]");b.disabled=true;say(status,"Saving homepage content…");
 const d=Object.fromEntries(new FormData(f));let metadata={};try{metadata=JSON.parse(d.metadata||"{}");if(!metadata||Array.isArray(metadata)||typeof metadata!=="object")throw Error("Metadata must be a JSON object.")}catch(err){b.disabled=false;say(status,"Invalid metadata JSON: "+err.message);return}
 const links=readLinkRows(f);if(links.error){b.disabled=false;say(status,links.error);return}metadata.links=links.items;const toIso=v=>v?new Date(v).toISOString():null;const record={module_type:d.module_type,slug:d.slug.trim(),title:d.title.trim(),eyebrow:d.eyebrow||"",body:d.body||"",cta_label:d.cta_label||null,cta_url:d.cta_url||null,media_url:d.media_url||null,background_image_url:d.background_image_url||null,sort_order:Number(d.sort_order)||100,metadata,status:d.status,is_active:f.elements.is_active.checked,publish_at:toIso(d.publish_at),expire_at:toIso(d.expire_at),updated_by:user.id,updated_at:new Date().toISOString()};
 if(d.id){const r=await db.from("tn_homepage_modules").update(record).eq("id",d.id);if(r.error){b.disabled=false;say(status,"Save failed: "+r.error.message);return}}else{record.created_by=user.id;const r=await db.from("tn_homepage_modules").insert(record);if(r.error){b.disabled=false;say(status,"Save failed: "+r.error.message);return}}
 b.disabled=false;f.reset();f.elements.id.value="";f.elements.sort_order.value="100";f.elements.is_active.checked=true;f.elements.metadata.value="{}";renderLinkRows(f,[]);say(status,"Homepage content saved. Published records will appear on the public homepage.");await loadHomepageModules();await loadHeroSlides();
 });
 $("[data-cr2-home-reset]")?.addEventListener("click",()=>{f.reset();f.elements.id.value="";f.elements.sort_order.value="100";f.elements.is_active.checked=true;f.elements.metadata.value="{}";renderLinkRows(f,[]);say($("[data-cr2-home-status]"),"Form cleared.")});
}


function wireFilters(){
 all("[data-cr-filter]").forEach(input=>input.addEventListener("input",()=>{
  const list=$(input.dataset.crFilter);if(!list)return;const q=input.value.trim().toLowerCase();let visible=0;
  list.querySelectorAll(".cr2-item").forEach(card=>{const ok=!q||card.textContent.toLowerCase().includes(q);card.hidden=!ok;if(ok)visible++});
  let empty=list.querySelector("[data-filter-empty]");if(!empty){empty=node("p","No matching records. Try a different search.","cr2-muted");empty.dataset.filterEmpty="";list.append(empty)}
  empty.hidden=!q||visible>0;
 }));
}
function wireNavigation(){
 const links=all("[data-cr-nav]"),sections=links.map(a=>$(a.getAttribute("href"))).filter(Boolean);
 links.forEach(a=>a.addEventListener("click",()=>{links.forEach(x=>x.classList.toggle("active",x===a));if(innerWidth<900)document.body.classList.remove("nav-open")}));
 if("IntersectionObserver"in window){const io=new IntersectionObserver(entries=>{const active=entries.filter(e=>e.isIntersecting).sort((a,b)=>b.intersectionRatio-a.intersectionRatio)[0];if(active)links.forEach(a=>a.classList.toggle("active",a.hash==="#"+active.target.id))},{rootMargin:"-20% 0px -68% 0px",threshold:[0,.1,.3]});sections.forEach(s=>io.observe(s))}
 const toggle=$("[data-nav-toggle]");toggle?.addEventListener("click",()=>document.body.classList.toggle("nav-open"));
}
init();
})();