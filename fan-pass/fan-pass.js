(()=>{"use strict";
const db=window.TACOMA_SUPABASE;
const $=id=>document.getElementById(id);
const segments=[
 {key:"peoples-perspective",name:"People's Perspective",desc:"Community voices and local stories."},
 {key:"teenager-perspective",name:"Teenager Perspective",desc:"Youth voices and next-generation ideas."},
 {key:"cool-perspective",name:"Cool Perspective",desc:"Distinctive perspectives beyond Tacoma."},
 {key:"weekly-lineup",name:"Weekly Lineup",desc:"Sports, competition and fan opinions."},
 {key:"forecast-of-the-week",name:"Forecast of the Week",desc:"Regional weather and what's ahead."}
];
let currentUser=null,pass=null,followed=new Set(),busy=false,loadingUserId=null;
const say=(id,message)=>$(id).textContent=message;
const fmtDate=value=>new Intl.DateTimeFormat("en-US",{month:"short",day:"numeric",year:"numeric",timeZone:"UTC"}).format(new Date(value));
function setMode(mode){const signup=mode==="signup";$("loginForm").classList.toggle("hidden",signup);$("signupForm").classList.toggle("hidden",!signup);$("loginTab").setAttribute("aria-selected",String(!signup));$("signupTab").setAttribute("aria-selected",String(signup));say("authMessage","");}
function renderSegments(){ $("segments").innerHTML=segments.map(s=>{const active=followed.has(s.key);return '<article class="segment"><div><strong>'+s.name+'</strong><small>'+s.desc+'</small></div><button type="button" data-segment="'+s.key+'" class="'+(active?"following":"")+'">'+(active?"✓ FOLLOWING":"＋ FOLLOW")+'</button></article>';}).join("");}
function fitCardFields(){
 const fields=[["cardFanId",String(pass?.fan_id||""),28,11],["cardName",String(pass?.display_name||"Tacoma Fan"),30,11],["cardDate",pass?fmtDate(pass.created_at):"—",28,11]];
 for(const [id,value,max,min] of fields){
  const el=$(id);if(!el)continue;el.textContent=value;
  const available=Math.max(12,el.parentElement.clientWidth-3);
  const ctx=document.createElement("canvas").getContext("2d");
  const family=getComputedStyle(el).fontFamily||"Barlow Condensed";let size=max;
  while(size>min){ctx.font="800 "+size+"px "+family;if(ctx.measureText(value).width<=available)break;size--;}
  el.style.fontSize=size+"px";el.title=value;
 }
}
window.addEventListener("resize",()=>{if(pass)fitCardFields();},{passive:true});
function renderPass(){
 $("cardFanId").textContent=pass.fan_id;
 $("cardName").textContent=pass.display_name;
 $("cardDate").textContent=fmtDate(pass.created_at);
 requestAnimationFrame(fitCardFields);
 $("displayName").value=pass.display_name;
 const d=new Date(pass.created_at);
 const founder=d>=new Date("2027-01-01T00:00:00Z")&&d<new Date("2028-01-01T00:00:00Z");
 $("founderBadge").classList.toggle("hidden",!founder);
}
async function loadPass(){
 const {data:existing,error:readError}=await db.from("tn_fan_passes").select("user_id,fan_id,display_name,created_at").eq("user_id",currentUser.id).maybeSingle();
 if(readError)throw readError;
 if(existing){pass=existing;}else{
  const preferred=String(currentUser.user_metadata?.display_name||"Tacoma Fan").trim().slice(0,60);
  const {data:created,error:createError}=await db.from("tn_fan_passes").insert({display_name:preferred.length>=2?preferred:"Tacoma Fan"}).select("user_id,fan_id,display_name,created_at").single();
  if(createError)throw createError;
  pass=created;
 }
 const {data:rows,error:followError}=await db.from("tn_segment_fans").select("segment_key").eq("user_id",currentUser.id);
 if(followError)throw followError;
 followed=new Set((rows||[]).map(x=>x.segment_key));
 renderPass();renderSegments();
 $("authPanel").classList.add("hidden");$("app").classList.remove("hidden");$("signout").classList.remove("hidden");
}
async function useSession(session){
 if(!session?.user){currentUser=null;pass=null;loadingUserId=null;$("app").classList.add("hidden");$("signout").classList.add("hidden");$("authPanel").classList.remove("hidden");return;}
 if(currentUser?.id===session.user.id&&pass)return;
 if(loadingUserId===session.user.id)return;
 currentUser=session.user;loadingUserId=session.user.id;
 try{await loadPass();}catch(error){console.error("Fan Pass:",error);say("authMessage",error.message||"Unable to load your Fan Pass. Check that the Fan Pass database migration has been applied.");}
 finally{if(loadingUserId===session.user.id)loadingUserId=null;}
}
$("loginTab").addEventListener("click",()=>setMode("login"));
$("signupTab").addEventListener("click",()=>setMode("signup"));
$("loginForm").addEventListener("submit",async e=>{e.preventDefault();const b=e.currentTarget.querySelector("button[type=submit]");b.disabled=true;say("authMessage","Signing in…");try{const {data,error}=await db.auth.signInWithPassword({email:$("loginEmail").value.trim(),password:$("loginPassword").value});if(error)throw error;await useSession(data.session);}catch(error){say("authMessage",error.message||"Unable to sign in.");}finally{b.disabled=false;}});
$("signupForm").addEventListener("submit",async e=>{e.preventDefault();const b=e.currentTarget.querySelector("button[type=submit]");b.disabled=true;say("authMessage","Creating your free account…");try{const {data,error}=await db.auth.signUp({email:$("signupEmail").value.trim(),password:$("signupPassword").value,options:{data:{display_name:$("signupName").value.trim()},emailRedirectTo:location.href.split("#")[0]}});if(error)throw error;if(data.session){await useSession(data.session);}else{say("authMessage","Your account request was accepted. Check your email and confirm your address, then return here and sign in. Your Fan Pass will be created after your first successful sign-in.");}}catch(error){say("authMessage",error.message||"Unable to create your account.");}finally{b.disabled=false;}});
$("forgot").addEventListener("click",async()=>{const email=$("loginEmail").value.trim();if(!email){say("authMessage","Enter your email address first.");return;}try{const {error}=await db.auth.resetPasswordForEmail(email,{redirectTo:location.href.split("#")[0]});if(error)throw error;say("authMessage","If an account exists for that email, a password reset message has been sent.");}catch(error){say("authMessage",error.message||"Unable to request a password reset.");}});
$("signout").addEventListener("click",async()=>{const {error}=await db.auth.signOut();if(error){say("profileMessage",error.message);return;}followed.clear();await useSession(null);});
$("saveName").addEventListener("click",async()=>{const button=$("saveName");button.disabled=true;say("profileMessage","Saving…");try{const name=$("displayName").value.trim();const {data,error}=await db.from("tn_fan_passes").update({display_name:name}).eq("user_id",currentUser.id).select("display_name").single();if(error)throw error;pass.display_name=data.display_name;renderPass();say("profileMessage","Your Fan Pass name has been updated.");}catch(error){say("profileMessage",error.message||"Unable to update your name.");}finally{button.disabled=false;}});
$("segments").addEventListener("click",async e=>{const button=e.target.closest("[data-segment]");if(!button||busy)return;const key=button.dataset.segment;if(!segments.some(s=>s.key===key))return;busy=true;button.disabled=true;const wasFollowing=followed.has(key);say("segmentMessage",wasFollowing?"Updating your affiliation…":"Adding your affiliation…");try{if(wasFollowing){const {error}=await db.from("tn_segment_fans").delete().eq("segment_key",key).eq("user_id",currentUser.id);if(error)throw error;followed.delete(key);}else{const {error}=await db.from("tn_segment_fans").insert({segment_key:key,user_id:currentUser.id});if(error&&error.code!=="23505")throw error;followed.add(key);}renderSegments();say("segmentMessage",wasFollowing?"You unfollowed this perspective.":"You're now following this perspective.");}catch(error){say("segmentMessage",error.message||"Unable to update this affiliation.");}finally{busy=false;}});
$("download").addEventListener("click",async()=>{
 const button=$("download");button.disabled=true;
 try{
  const canvas=document.createElement("canvas");canvas.width=1600;canvas.height=900;const ctx=canvas.getContext("2d");
  const img=new Image();img.src="pass.png";await new Promise((resolve,reject)=>{img.onload=resolve;img.onerror=reject;});
  ctx.drawImage(img,0,0,1600,900);
  const glow=ctx.createLinearGradient(0,0,0,430);glow.addColorStop(0,"rgba(0,0,0,.10)");glow.addColorStop(1,"rgba(0,0,0,.42)");ctx.fillStyle=glow;ctx.fillRect(40,40,1520,475);
  ctx.textAlign="left";ctx.shadowBlur=3;ctx.fillStyle="#d9dce2";ctx.font="800 24px 'DM Sans',sans-serif";ctx.fillText("FAN ID",90,610);ctx.fillText("FAN NAME",620,610);ctx.fillText("MEMBER SINCE",1120,610);
  ctx.fillStyle="#fff";ctx.font="800 46px 'Barlow Condensed',sans-serif";ctx.fillText(pass.fan_id,90,670);const fit=(value,maxWidth,startSize,minSize)=>{let size=startSize;ctx.font='800 '+size+'px Barlow Condensed';while(ctx.measureText(value).width>maxWidth&&size>minSize){size-=2;ctx.font='800 '+size+'px Barlow Condensed';}return size;};const fanName=String(pass.display_name||'Tacoma Fan');ctx.font='800 '+fit(fanName,450,46,28)+'px Barlow Condensed';ctx.fillText(fanName,620,670);const memberDate=fmtDate(pass.created_at);ctx.font='800 '+fit(memberDate,390,46,25)+'px Barlow Condensed';ctx.fillText(memberDate,1120,670);
  const d=new Date(pass.created_at);if(d>=new Date("2027-01-01T00:00:00Z")&&d<new Date("2028-01-01T00:00:00Z")){ctx.textAlign="center";ctx.fillStyle="#fff";ctx.font="900 42px 'Barlow Condensed',sans-serif";ctx.fillText("★ FOUNDING FAN 2027 ★",800,800);}
  ctx.textAlign="left";ctx.font="800 20px 'DM Sans',sans-serif";ctx.fillStyle="#e5e5e8";ctx.fillText("COMMUNITY MEMBER",90,850);ctx.textAlign="right";ctx.fillText("THE 253",1510,850);
  const blob=await new Promise(resolve=>canvas.toBlob(resolve,"image/png"));if(!blob)throw new Error("PNG export is not available in this browser.");const url=URL.createObjectURL(blob);const a=document.createElement("a");a.href=url;a.download=pass.fan_id.toLowerCase()+"-digital-fan-pass.png";a.click();URL.revokeObjectURL(url);
 }catch(error){console.error(error);say("profileMessage","Unable to download the card. Please try Print / Save PDF.");}finally{button.disabled=false;}
});
$("print").addEventListener("click",()=>window.print());
if(!db){say("authMessage","Tacoma Nights account services could not initialize. Please refresh and try again.");$("loginForm").querySelector("button").disabled=true;$("signupForm").querySelector("button").disabled=true;return;}
db.auth.onAuthStateChange((_event,session)=>{if(session)useSession(session);else useSession(null);});
db.auth.getSession().then(({data,error})=>{if(error)throw error;return useSession(data.session);}).catch(error=>say("authMessage",error.message||"Unable to check your sign-in."));
})();