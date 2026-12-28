(()=>{"use strict";
const $=id=>document.getElementById(id),db=window.TACOMA_SUPABASE,params=new URLSearchParams(location.search),year=Number(params.get("year")||2028);
let state={show_status:"standby"},segment=null,featured=null,channel=null,tick=null,lastFeatured=null;
const esc=v=>String(v??"").replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
function status(text,cls){const el=$("show-status");el.className="status "+(cls||"");el.querySelector("span").textContent=text}
function render(){
 const mode=state.show_status||"standby";
 status(mode==="live"?"LIVE NOW":mode==="paused"?"PAUSED":mode==="complete"?"CEREMONY COMPLETE":"STANDBY",mode==="live"?"live":mode==="paused"?"paused":mode==="complete"?"complete":"");
 $("year-label").textContent="GOLDEN CROW AWARDS "+year;
 const root=$("stage"),clock=$("stage-clock"),progress=$("stage-progress");
 if(mode==="complete"){
  root.innerHTML='<div class="kicker">THE FIRST ANNUAL GOLDEN CROW AWARDS</div><div class="emblem">✦</div><h1 class="headline">A LEGACY<br><em>TAKES FLIGHT</em></h1><p class="description">Thank you for celebrating the people and stories that make our communities stronger.</p><div class="winner-laurel">✦ ✦ ✦</div>';
  clock.textContent="WHERE EXCELLENCE TAKES FLIGHT";progress.style.width="100%";return;
 }
 if(mode==="paused"){
  root.innerHTML='<div class="kicker">THE CEREMONY WILL RETURN MOMENTARILY</div><div class="emblem">Ⅱ</div><h1 class="headline">PLEASE<br><em>STAND BY</em></h1><p class="description">Our live presentation is temporarily paused. Thank you for being here with us.</p><div class="paused-note">GOLDEN CROW AWARDS · TACOMA, WASHINGTON</div>';
  clock.textContent="";progress.style.width="0%";return;
 }
 if(featured){
  root.innerHTML='<div class="kicker">THE GOLDEN CROW AWARDS · OFFICIAL REVEAL</div><div class="emblem">✦</div><div class="winner-intro">'+(Number(featured.final_rank)===1?"AND THE GOLDEN CROW GOES TO":"RECOGNIZING AN OUTSTANDING FINALIST")+'</div><h1 class="winner-name">'+esc(featured.nominee_name)+'</h1><div class="winner-category">'+esc(featured.category_title)+'</div><div class="winner-laurel">✦ &nbsp; ✦ &nbsp; ✦</div><p class="description">A moment of recognition. A story worth remembering. Congratulations.</p>';
  if(lastFeatured!==featured.id){document.body.classList.remove("is-revealing");void document.body.offsetWidth;document.body.classList.add("is-revealing");lastFeatured=featured.id}
  clock.textContent="GOLDEN CROW WINNER · "+year;progress.style.width="100%";return;
 }
 if(segment){
  const start=new Date(segment.starts_at).getTime(),duration=Number(segment.duration_minutes||15)*60000,elapsed=Math.max(0,Date.now()-start),left=Math.max(0,duration-elapsed);
  root.innerHTML='<div class="kicker">'+esc(String(segment.segment_type||"PROGRAM").replaceAll("_"," ").toUpperCase())+' · '+(mode==="live"?"LIVE FROM THE STAGE":"UP NEXT")+'</div><div class="emblem">✦</div><h1 class="headline">'+esc(segment.title)+'</h1><p class="description">'+esc(segment.description||"The Golden Crow Awards celebrate excellence across Tacoma and the South Sound.")+'</p>'+(segment.presenter?'<div class="presenter">WITH '+esc(segment.presenter)+'</div>':"")+'<div class="clock" id="stage-clock-live">'+(mode==="live"?Math.ceil(left/60000)+" MIN REMAINING":"COMING UP")+'</div><div class="progress"><span id="stage-progress-live" style="width:'+(mode==="live"?Math.min(100,elapsed/duration*100):0)+'%"></span></div>';
  const c=$("stage-clock-live"),p=$("stage-progress-live");if(c&&mode==="live"){const secs=Math.max(0,Math.ceil(left/1000));c.textContent=String(Math.floor(secs/60)).padStart(2,"0")+":"+String(secs%60).padStart(2,"0")+" REMAINING"}if(p&&mode==="live")p.style.width=Math.min(100,elapsed/duration*100)+"%";
  clock.textContent="";progress.style.width="0%";return;
 }
 root.innerHTML='<div class="kicker">CROWRULES ENTERTAINMENT · TACOMA, WASHINGTON</div><div class="emblem">✦</div><h1 class="headline">THE GOLDEN<br><em>CROW AWARDS</em></h1><p class="description">One night. Extraordinary stories. A legacy worth celebrating.</p><div class="clock">2028 · WHERE EXCELLENCE TAKES FLIGHT</div><div class="progress"><span></span></div>';
 clock.textContent="";progress.style.width="0%";
}
async function refresh(){
 if(!db){$("connection").textContent="Awards database unavailable. Please refresh this screen.";return}
 const ctl=await db.from("community_golden_crow_broadcast_control").select("*").eq("award_year",year).maybeSingle();
 if(ctl.error)throw ctl.error;
 state=ctl.data||{show_status:"standby",current_segment_id:null,featured_result_id:null};
 const [seg,res]=await Promise.all([
  state.current_segment_id?db.from("community_golden_crow_ceremony_schedule").select("id,starts_at,title,segment_type,presenter,description,duration_minutes,media_url,status").eq("id",state.current_segment_id).maybeSingle():Promise.resolve({data:null,error:null}),
  state.featured_result_id?db.from("community_golden_crow_public_results").select("id,award_year,final_rank,category_title,nominee_name,announced_at").eq("id",state.featured_result_id).maybeSingle():Promise.resolve({data:null,error:null})
 ]);
 if(seg.error)throw seg.error;if(res.error)throw res.error;
 segment=seg.data;featured=res.data;
 if(!segment&&!featured&&state.show_status==="standby"){
  const upcoming=await db.from("community_golden_crow_ceremony_schedule").select("id,starts_at,title,segment_type,presenter,description,duration_minutes,media_url,status").eq("award_year",year).in("status",["confirmed","completed"]).gte("starts_at",new Date().toISOString()).order("starts_at").limit(1).maybeSingle();
  if(!upcoming.error)segment=upcoming.data;
 }
 render();$("connection").textContent="CONNECTED · LIVE CONTROL SYNCHRONIZED · "+new Date().toLocaleTimeString();
}
async function connect(){
 if(!db){$("connection").textContent="Awards database unavailable.";return}
 if(channel){await db.removeChannel(channel);channel=null}
 channel=db.channel("gca-broadcast-screen-"+year)
 .on("postgres_changes",{event:"*",schema:"public",table:"community_golden_crow_broadcast_control",filter:"award_year=eq."+year},()=>refresh().catch(e=>$("connection").textContent=e.message))
 .on("postgres_changes",{event:"*",schema:"public",table:"community_golden_crow_ceremony_schedule",filter:"award_year=eq."+year},()=>refresh().catch(e=>$("connection").textContent=e.message))
 .on("postgres_changes",{event:"*",schema:"public",table:"community_golden_crow_results",filter:"award_year=eq."+year},()=>refresh().catch(e=>$("connection").textContent=e.message))
 .subscribe((status)=>{if(status==="SUBSCRIBED")$("connection").textContent="CONNECTED · LISTENING FOR LIVE CUES"});
 await refresh();
}
$("fullscreen").addEventListener("click",()=>{if(!document.fullscreenElement)document.documentElement.requestFullscreen?.();else document.exitFullscreen?.()});
$("reconnect").addEventListener("click",()=>connect().catch(e=>$("connection").textContent=e.message));
connect().catch(e=>{$("connection").textContent="CONNECTION ERROR · "+e.message;status("OFFLINE","")});
tick=window.setInterval(()=>{if(state.show_status!=="live"||!segment||featured)return;const start=new Date(segment.starts_at).getTime(),duration=Number(segment.duration_minutes||15)*60000,left=Math.max(0,duration-(Date.now()-start)),secs=Math.ceil(left/1000),c=$("stage-clock-live"),p=$("stage-progress-live");if(c)c.textContent=String(Math.floor(secs/60)).padStart(2,"0")+":"+String(secs%60).padStart(2,"0")+" REMAINING";if(p)p.style.width=Math.min(100,Math.max(0,(Date.now()-start)/duration*100))+"%"},1000);
window.addEventListener("beforeunload",()=>{if(channel)db.removeChannel(channel);if(tick)clearInterval(tick)});
})();