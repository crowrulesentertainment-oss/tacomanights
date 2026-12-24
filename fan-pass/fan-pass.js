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
function renderSegments(){
 const count=followed.size;
 const label=$("segmentProgressLabel"),bar=$("segmentProgressBar"),fill=$("segmentProgressFill");
 if(label)label.textContent=count+" OF "+segments.length+" FOLLOWED";
 if(bar)bar.setAttribute("aria-valuenow",String(count));
 if(fill)fill.style.width=(count/segments.length*100)+"%";
 $("segments").innerHTML=segments.map(s=>{const active=followed.has(s.key);return '<article class="segment"><div><strong>'+s.name+'</strong><small>'+s.desc+'</small></div><button type="button" data-segment="'+s.key+'" class="'+(active?"following":"")+'" aria-pressed="'+String(active)+'">'+(active?"✓ FOLLOWING":"＋ FOLLOW")+'</button></article>';}).join("");
}
function fitCardFields(){
 const fields=[
  ["cardFanId",String(pass?.fan_id||""),30,8],
  ["cardName",String(pass?.display_name||"Tacoma Fan"),32,8],
  ["cardDate",pass?fmtDate(currentUser?.created_at||pass.created_at):"—",28,8]
 ];
 const canvas=document.createElement("canvas"),ctx=canvas.getContext("2d");
 for(const [id,value,max,min] of fields){
  const el=$(id);if(!el)continue;
  el.textContent=value;
  const box=el.parentElement;
  const available=Math.max(8,box.clientWidth-14);
  const family='"Barlow Condensed",sans-serif';
  let size=max;
  const measure=()=>{ctx.font="800 "+size+"px "+family;return ctx.measureText(value).width;};
  while(size>min&&measure()>available)size=Math.max(min,size-.5);
  el.style.fontSize=size+"px";
  el.style.width="100%";
  el.style.maxWidth="100%";
  el.style.display="block";
  el.style.textAlign="center";
  el.style.whiteSpace="nowrap";
  el.title=value;
  el.setAttribute("aria-label",value);
 }
}
let cardResizeObserver;
function observeCardSize(){
 const card=$("fanCard");
 if(!card||typeof ResizeObserver==="undefined")return;
 if(cardResizeObserver)cardResizeObserver.disconnect();
 cardResizeObserver=new ResizeObserver(()=>{if(pass)fitCardFields();});
 cardResizeObserver.observe(card);
}
window.addEventListener("resize",()=>{if(pass)fitCardFields();},{passive:true});
function fitCardFields(){
 const fields=[["cardFanId",String(pass?.fan_id||""),30,8],["cardName",String(pass?.display_name||"Tacoma Fan"),32,8],["cardDate",pass?fmtDate(currentUser?.created_at||pass.created_at):"—",28,8]];
 const canvas=document.createElement("canvas"),ctx=canvas.getContext("2d");
 for(const [id,value,max,min] of fields){
  const el=$(id);if(!el)continue;el.textContent=value;
  const available=Math.max(8,el.parentElement.clientWidth-14);let size=max;
  while(size>min){ctx.font="800 "+size+'px "Barlow Condensed"';if(ctx.measureText(value).width<=available)break;size=Math.max(min,size-.5);}
  el.style.fontSize=size+"px";el.title=value;el.setAttribute("aria-label",value);
 }
}
let qrLibraryPromise=null;
function loadQrLibrary(){
 if(window.QRCode)return Promise.resolve(window.QRCode);
 if(qrLibraryPromise)return qrLibraryPromise;
 const sources=[
  "https://cdnjs.cloudflare.com/ajax/libs/qrcodejs/1.0.0/qrcode.min.js",
  "https://cdn.jsdelivr.net/npm/qrcodejs@1.0.0/qrcode.min.js"
 ];
 qrLibraryPromise=(async()=>{
  for(const src of sources){
   try{
    await new Promise((resolve,reject)=>{
     const script=document.createElement("script");
     script.src=src;script.async=true;
     script.onload=()=>window.QRCode?resolve():reject(new Error("QR library did not initialize"));
     script.onerror=()=>reject(new Error("QR library failed to load"));
     document.head.appendChild(script);
    });
    if(window.QRCode)return window.QRCode;
   }catch(error){console.warn("Fan Pass QR loader:",error);}
  }
  throw new Error("QR generator could not be loaded");
 })();
 return qrLibraryPromise;
}
async function renderProfileQr(target,url){
 target.replaceChildren();
 target.setAttribute("aria-label","Scannable QR code linking to the member profile");
 try{
  const QR=await loadQrLibrary();
  if(!target.isConnected)return;
  target.replaceChildren();
  new QR(target,{text:url,width:420,height:420,colorDark:"#080a10",colorLight:"#ffffff",correctLevel:QR.CorrectLevel.H});
  const visual=target.querySelector("canvas,img,table");
  if(!visual)throw new Error("QR code image was not generated");
  target.querySelectorAll("img,canvas").forEach(el=>{
   el.style.display="block";el.style.width="100%";el.style.height="100%";
   el.style.imageRendering="pixelated";
  });
  target.dataset.qrReady="true";
 }catch(error){
  console.error("Fan Pass QR:",error);
  target.dataset.qrReady="false";
  target.textContent="QR CODE UNAVAILABLE";
  target.style.cssText="display:grid;place-items:center;width:100%;height:100%;padding:8px;color:#111722;background:#fff;font:900 11px sans-serif;text-align:center";
 }
}
function renderPass(){
 $("cardFanId").textContent=pass.fan_id;
 $("cardName").textContent=pass.display_name;
 $("cardDate").textContent=fmtDate(currentUser?.created_at||pass.created_at);
 $("backFanId").textContent=pass.fan_id;
 $("backName").textContent=pass.display_name;
 $("backDate").textContent=fmtDate(currentUser?.created_at||pass.created_at);
 const profileUrl=new URL("../member.html?id="+encodeURIComponent(currentUser.id),window.location.href).href;
 const qrLink=$("profileQrLink"),qrTarget=$("profileQr");
 if(qrLink){qrLink.href=profileUrl;qrLink.setAttribute("aria-label","Open the profile for "+pass.display_name);}
 if(qrTarget){
  qrTarget.replaceChildren();
  renderProfileQr(qrTarget,profileUrl);
 }
 $("displayName").value=pass.display_name;
 const d=new Date(currentUser?.created_at||pass.created_at);
 const founder=d>=new Date("2027-01-01T00:00:00Z")&&d<new Date("2028-01-01T00:00:00Z");
 $("founderBadge").classList.toggle("hidden",!founder);
 requestAnimationFrame(()=>{fitCardFields();observeCardSize();});
}
async function loadPass(){
 const {data:existing,error:readError}=await db.from("tn_fan_passes").select("user_id,fan_id,display_name,created_at,enabled_at").eq("user_id",currentUser.id).maybeSingle();
 if(readError)throw readError;
 pass=existing||null;
 $("authPanel").classList.add("hidden");
 $("app").classList.remove("hidden");
 $("signout").classList.remove("hidden");
 if(!pass||!pass.enabled_at){
  $("memberArea").classList.add("hidden");
  $("enablePanel").classList.remove("hidden");
  return;
 }
 const {data:rows,error:followError}=await db.from("tn_segment_fans").select("segment_key").eq("user_id",currentUser.id);
 if(followError)throw followError;
 followed=new Set((rows||[]).map(x=>x.segment_key));
 $("enablePanel").classList.add("hidden");
 $("memberArea").classList.remove("hidden");
 renderPass();renderSegments();
}
async function useSession(session){
 if(!session?.user){currentUser=null;pass=null;loadingUserId=null;$("app").classList.add("hidden");$("signout").classList.add("hidden");$("authPanel").classList.remove("hidden");return;}
 if(currentUser?.id===session.user.id&&pass)return;
 if(loadingUserId===session.user.id)return;
 currentUser=session.user;loadingUserId=session.user.id;
 try{await loadPass();}catch(error){console.error("Fan Pass:",error);say("authMessage",error.message||"Unable to load your Fan Pass. Check that the Fan Pass database migration has been applied.");}
 finally{if(loadingUserId===session.user.id)loadingUserId=null;}
}
$("enableFanPass").addEventListener("click",async()=>{
 const button=$("enableFanPass");button.disabled=true;say("enableMessage","Enabling your personal Fan Pass…");
 try{
  if(!currentUser)throw new Error("Please sign in again to enable your Fan Pass.");
  let row=pass;
  if(!row){
   const preferred=String(currentUser.user_metadata?.display_name||"Tacoma Fan").trim().slice(0,60);
   const {data,error}=await db.from("tn_fan_passes").insert({display_name:preferred.length>=2?preferred:"Tacoma Fan"}).select("user_id,fan_id,display_name,created_at,enabled_at").single();
   if(error)throw error;row=data;
  }
  if(!row.enabled_at){
   const {data,error}=await db.from("tn_fan_passes").update({enabled_at:new Date().toISOString()}).eq("user_id",currentUser.id).select("user_id,fan_id,display_name,created_at,enabled_at").single();
   if(error)throw error;row=data;
  }
  pass=row;
  await loadPass();
  say("cardActionMessage","Your Digital Fan Pass is now enabled.");
 }catch(error){say("enableMessage",error.message||"Unable to enable your Fan Pass.");}
 finally{button.disabled=false;}
});
$("loginTab").addEventListener("click",()=>setMode("login"));
$("signupTab").addEventListener("click",()=>setMode("signup"));
$("loginForm").addEventListener("submit",async e=>{e.preventDefault();const b=e.currentTarget.querySelector("button[type=submit]");b.disabled=true;say("authMessage","Signing in…");try{const {data,error}=await db.auth.signInWithPassword({email:$("loginEmail").value.trim(),password:$("loginPassword").value});if(error)throw error;await useSession(data.session);}catch(error){say("authMessage",error.message||"Unable to sign in.");}finally{b.disabled=false;}});
$("signupForm").addEventListener("submit",async e=>{e.preventDefault();const b=e.currentTarget.querySelector("button[type=submit]");b.disabled=true;say("authMessage","Creating your free account…");try{const {data,error}=await db.auth.signUp({email:$("signupEmail").value.trim(),password:$("signupPassword").value,options:{data:{display_name:$("signupName").value.trim()},emailRedirectTo:location.href.split("#")[0]}});if(error)throw error;if(data.session){await useSession(data.session);}else{say("authMessage","Your account is created. Check your email to confirm your address, then sign in. You will be asked whether you want to enable a Digital Fan Pass.");}}catch(error){say("authMessage",error.message||"Unable to create your account.");}finally{b.disabled=false;}});
$("forgot").addEventListener("click",async()=>{const email=$("loginEmail").value.trim();if(!email){say("authMessage","Enter your email address first.");return;}try{const {error}=await db.auth.resetPasswordForEmail(email,{redirectTo:location.href.split("#")[0]});if(error)throw error;say("authMessage","If an account exists for that email, a password reset message has been sent.");}catch(error){say("authMessage",error.message||"Unable to request a password reset.");}});
$("signout").addEventListener("click",async()=>{const {error}=await db.auth.signOut();if(error){say("profileMessage",error.message);return;}followed.clear();await useSession(null);});
$("saveName").addEventListener("click",async()=>{const button=$("saveName");button.disabled=true;say("profileMessage","Saving…");try{const name=$("displayName").value.trim();const {data,error}=await db.from("tn_fan_passes").update({display_name:name}).eq("user_id",currentUser.id).select("display_name").single();if(error)throw error;pass.display_name=data.display_name;renderPass();say("profileMessage","Your Fan Pass name has been updated.");}catch(error){say("profileMessage",error.message||"Unable to update your name.");}finally{button.disabled=false;}});
$("segments").addEventListener("click",async e=>{const button=e.target.closest("[data-segment]");if(!button||busy)return;const key=button.dataset.segment;if(!segments.some(s=>s.key===key))return;busy=true;button.disabled=true;const wasFollowing=followed.has(key);say("segmentMessage",wasFollowing?"Updating your affiliation…":"Adding your affiliation…");try{if(wasFollowing){const {error}=await db.from("tn_segment_fans").delete().eq("segment_key",key).eq("user_id",currentUser.id);if(error)throw error;followed.delete(key);}else{const {error}=await db.from("tn_segment_fans").insert({segment_key:key,user_id:currentUser.id});if(error&&error.code!=="23505")throw error;followed.add(key);}renderSegments();say("segmentMessage",wasFollowing?"You unfollowed this perspective.":"You're now following this perspective.");}catch(error){say("segmentMessage",error.message||"Unable to update this affiliation.");}finally{busy=false;}});

let html2canvasPromise=null;
function loadHtml2Canvas(){
 if(window.html2canvas)return Promise.resolve(window.html2canvas);
 if(html2canvasPromise)return html2canvasPromise;
 const sources=[
  "https://cdn.jsdelivr.net/npm/html2canvas@1.4.1/dist/html2canvas.min.js",
  "https://cdnjs.cloudflare.com/ajax/libs/html2canvas/1.4.1/html2canvas.min.js"
 ];
 html2canvasPromise=(async()=>{
  for(const src of sources){
   try{
    await new Promise((resolve,reject)=>{
     const script=document.createElement("script");script.src=src;script.async=true;
     script.onload=()=>window.html2canvas?resolve():reject(new Error("Card renderer did not initialize"));
     script.onerror=()=>reject(new Error("Card renderer failed to load"));document.head.appendChild(script);
    });
    if(window.html2canvas)return window.html2canvas;
   }catch(error){console.warn("Fan Pass export:",error);}
  }
  throw new Error("The card image renderer could not be loaded. Check your connection and try again.");
 })();
 return html2canvasPromise;
}
async function exportCardFace(faceSelector,buttonId,sideName){
 const button=$(buttonId),card=$( "fanCard"),flipper=$( "cardFlipper");
 const target=card?.querySelector(faceSelector);
 const other=card?.querySelector(faceSelector===".card-front"?".card-back":".card-front");
 if(!target||!other)throw new Error("The "+sideName.toLowerCase()+" of your Fan Pass could not be found.");
 button.disabled=true;
 const oldFlip=flipper.getAttribute("style"),oldTarget=target.getAttribute("style"),oldOther=other.getAttribute("style");
 try{
  say("cardActionMessage","Preparing the exact "+sideName.toLowerCase()+" shown on your Fan Pass…");
  const render=await loadHtml2Canvas();
  await document.fonts.ready;
  const width=card.getBoundingClientRect().width;
  const height=width*941/1672;
  flipper.style.setProperty("transform","none","important");
  target.style.setProperty("position","relative","important");
  target.style.setProperty("inset","auto","important");
  target.style.setProperty("display","flex","important");
  target.style.setProperty("transform","none","important");
  target.style.setProperty("backface-visibility","visible","important");
  target.style.setProperty("-webkit-backface-visibility","visible","important");
  target.style.setProperty("width",width+"px","important");
  target.style.setProperty("height",height+"px","important");
  target.style.setProperty("min-height",height+"px","important");
  target.style.setProperty("border-radius","17px","important");
  other.style.setProperty("display","none","important");
  await new Promise(resolve=>requestAnimationFrame(()=>requestAnimationFrame(resolve)));
  const canvas=await render(target,{
   backgroundColor:null,scale:2,useCORS:true,allowTaint:false,
   logging:false,width:Math.round(width),height:Math.round(height),
   windowWidth:Math.max(document.documentElement.clientWidth,Math.round(width)),
   imageTimeout:20000
  });
  const blob=await new Promise(resolve=>canvas.toBlob(resolve,"image/png"));
  if(!blob)throw new Error("PNG creation failed. Please try again.");
  const url=URL.createObjectURL(blob),link=document.createElement("a");
  link.href=url;link.download=String(pass?.fan_id||"tacoma-nights").toLowerCase()+"-fan-pass-"+sideName.toLowerCase()+".png";
  document.body.appendChild(link);link.click();link.remove();
  setTimeout(()=>URL.revokeObjectURL(url),1500);
  say("cardActionMessage","Your exact Fan Pass "+sideName.toLowerCase()+" has been downloaded as a PNG.");
 }finally{
  if(oldFlip===null)flipper.removeAttribute("style");else flipper.setAttribute("style",oldFlip);
  if(oldTarget===null)target.removeAttribute("style");else target.setAttribute("style",oldTarget);
  if(oldOther===null)other.removeAttribute("style");else other.setAttribute("style",oldOther);
  button.disabled=false;
 }
}
$("download").addEventListener("click",async()=>{
 try{await exportCardFace(".card-front","download","Front");}
 catch(error){console.error(error);say("cardActionMessage",error.message||"Unable to download the front of your Fan Pass.");}
});
$("downloadBack").addEventListener("click",async()=>{
 try{await exportCardFace(".card-back","downloadBack","Back");}
 catch(error){console.error(error);say("cardActionMessage",error.message||"Unable to download the back of your Fan Pass.");}
});

$("copyProfileLink").addEventListener("click",async()=>{
 const button=$("copyProfileLink");button.disabled=true;
 try{
  if(!currentUser?.id)throw new Error("Sign in to access your member profile link.");
  const url=new URL("../member.html?id="+encodeURIComponent(currentUser.id),window.location.href).href;
  if(navigator.clipboard&&window.isSecureContext){await navigator.clipboard.writeText(url);}
  else{
   const helper=document.createElement("textarea");helper.value=url;helper.setAttribute("readonly","");helper.style.position="fixed";helper.style.opacity="0";document.body.appendChild(helper);helper.select();
   const copied=document.execCommand("copy");helper.remove();if(!copied)throw new Error("Clipboard access is unavailable in this browser.");
  }
  say("cardActionMessage","Your member profile link has been copied. Share it only with people you choose.");
 }catch(error){say("cardActionMessage",error.message||"Unable to copy your profile link.");}
 finally{button.disabled=false;}
});
$("shareFanPass").addEventListener("click",async()=>{
 const button=$("shareFanPass");button.disabled=true;
 try{
  if(!currentUser?.id||!pass?.enabled_at)throw new Error("Enable your Fan Pass and sign in before sharing it.");
  const url=new URL("../member.html?id="+encodeURIComponent(currentUser.id),window.location.href).href;
  const shareData={
   title:"My Tacoma Nights Fan Pass",
   text:"I'm part of the Tacoma Nights community. Here's my Digital Fan Pass and member profile:",
   url
  };
  if(typeof navigator.share==="function"){
   await navigator.share(shareData);
   say("cardActionMessage","Your Fan Pass share sheet was opened. Choose where you'd like to share it.");
  }else{
   if(navigator.clipboard&&window.isSecureContext){await navigator.clipboard.writeText(url);}
   else{
    const helper=document.createElement("textarea");helper.value=url;helper.setAttribute("readonly","");helper.style.position="fixed";helper.style.opacity="0";document.body.appendChild(helper);helper.select();
    const copied=document.execCommand("copy");helper.remove();if(!copied)throw new Error("Sharing and clipboard access are unavailable in this browser.");
   }
   say("cardActionMessage","Your Fan Pass profile link was copied. Paste it into a message or social post to share.");
  }
 }catch(error){
  if(error.name==="AbortError"){say("cardActionMessage","Sharing cancelled. Your Fan Pass is unchanged.");}
  else{say("cardActionMessage",error.message||"Unable to share your Fan Pass. Try Copy Profile Link.");}
 }finally{button.disabled=false;}
});
$("copyFanId").addEventListener("click",async()=>{
 const button=$("copyFanId");button.disabled=true;
 try{
  const value=String(pass?.fan_id||"");
  if(!value)throw new Error("Your Fan ID is not available yet.");
  if(navigator.clipboard&&window.isSecureContext){await navigator.clipboard.writeText(value);}
  else{
   const helper=document.createElement("textarea");helper.value=value;helper.setAttribute("readonly","");helper.style.position="fixed";helper.style.opacity="0";document.body.appendChild(helper);helper.select();
   const copied=document.execCommand("copy");helper.remove();if(!copied)throw new Error("Clipboard access is unavailable in this browser.");
  }
  say("cardActionMessage","Fan ID "+value+" copied to your clipboard.");
 }catch(error){say("cardActionMessage",error.message||"Unable to copy your Fan ID.");}
 finally{button.disabled=false;}
});
$("flipCard").addEventListener("click",()=>{
 const card=$("fanCard"),button=$("flipCard"),flipped=card.classList.toggle("is-flipped");
 button.setAttribute("aria-pressed",String(flipped));
 button.textContent=flipped?"Flip Card · View Front":"Flip Card · View Back";
});
$("fanCard").addEventListener("click",event=>{
 if(event.target.closest("button,a,input"))return;
 const card=$("fanCard"),button=$("flipCard"),flipped=card.classList.toggle("is-flipped");
 button.setAttribute("aria-pressed",String(flipped));
 button.textContent=flipped?"Flip Card · View Front":"Flip Card · View Back";
});
$("print").addEventListener("click",async()=>{
 const button=$("print");button.disabled=true;
 try{
  const qr=$("profileQr"),link=$("profileQrLink");
  if(qr&&link&&qr.dataset.qrReady!=="true"){
   say("cardActionMessage","Preparing your member-profile QR code for the two-sided print…");
   await renderProfileQr(qr,link.href);
  }
  window.print();
 }finally{button.disabled=false;}
});
if(!db){say("authMessage","Tacoma Nights account services could not initialize. Please refresh and try again.");$("loginForm").querySelector("button").disabled=true;$("signupForm").querySelector("button").disabled=true;return;}
db.auth.onAuthStateChange((_event,session)=>{if(session)useSession(session);else useSession(null);});
db.auth.getSession().then(({data,error})=>{if(error)throw error;return useSession(data.session);}).catch(error=>say("authMessage",error.message||"Unable to check your sign-in."));
})();