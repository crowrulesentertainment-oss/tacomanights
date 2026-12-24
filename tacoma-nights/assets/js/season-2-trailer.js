(()=>{'use strict';
const $=id=>document.getElementById(id);
const scenes=[...document.querySelectorAll('.scene')];
const chapters=[...document.querySelectorAll('.chapter-dot')];
const labels=['01 / THE CITY','02 / THE MOUNTAIN','03 / THE PEOPLE','04 / THE STORIES','05 / THE FUTURE','06 / SEASON TWO'];
const weights=[11,11,15,21,14,13];
let durations=weights.slice(),total=85,elapsed=0,playing=false,raf=0,last=0;
const music=$('trailerMusic'),playButton=$('playButton'),playText=$('playText'),progress=$('progressFill'),track=$('progressTrack');
const timeLabel=$('timeLabel'),sceneLabel=$('sceneLabel'),hint=$('controlHint');
function fmt(n){n=Math.max(0,Math.floor(n));return String(Math.floor(n/60)).padStart(2,'0')+':'+String(n%60).padStart(2,'0')}
function setDuration(seconds){
 if(!Number.isFinite(seconds)||seconds<=0)return;
 total=seconds;
 const sum=weights.reduce((a,b)=>a+b,0);
 durations=weights.map(w=>seconds*w/sum);
 track.setAttribute('aria-valuemax',String(Math.ceil(total)));
 render(Math.min(elapsed,total));
 hint.textContent='Ready · '+fmt(total)+' runtime. Press start to play the full trailer and soundtrack together.';
}
function sceneAt(t){let edge=0;for(let i=0;i<durations.length;i++){edge+=durations[i];if(t<edge)return i}return durations.length-1}
function render(t){
 elapsed=Math.min(total,Math.max(0,t));
 const idx=sceneAt(elapsed);
 scenes.forEach((scene,i)=>{const active=i===idx;scene.classList.toggle('is-active',active);scene.setAttribute('aria-hidden',String(!active))});
 chapters.forEach((button,i)=>{const active=i===idx;button.classList.toggle('is-current',active);button.setAttribute('aria-pressed',String(active))});
 sceneLabel.textContent=labels[idx];timeLabel.textContent=fmt(elapsed)+' / '+fmt(total);
 progress.style.width=(elapsed/total*100)+'%';track.setAttribute('aria-valuenow',String(Math.floor(elapsed)));
 if(elapsed>=total&&playing)finish();
}
function finish(){
 playing=false;cancelAnimationFrame(raf);music.pause();elapsed=total;
 render(total);playText.textContent='PLAY AGAIN';
 playButton.querySelector('[aria-hidden="true"]').textContent='▶';
 hint.textContent='Season Two. Your city. Your stories. Replay whenever you like.';last=0;
}
function tick(now){
 if(!playing)return;
 if(!last)last=now;
 const delta=Math.min((now-last)/1000,.25);last=now;
 const audioIsRunning=music&&!music.paused&&!music.ended&&Number.isFinite(music.currentTime);
 render(audioIsRunning?music.currentTime:elapsed+delta);
 if(playing)raf=requestAnimationFrame(tick);
}
function start(){
 if(!music||!music.src){hint.textContent='The trailer soundtrack could not be loaded.';return}
 if(elapsed>=total-.1){music.currentTime=0;elapsed=0;render(0)}
 playing=true;playText.textContent='PAUSE';
 playButton.querySelector('[aria-hidden="true"]').textContent='Ⅱ';
 hint.textContent='Tacoma Nights Season 2 trailer and nights.mp3 are playing together.';
 last=0;
 const p=music.play();
 if(p&&p.catch)p.catch(()=>{hint.textContent='The trailer visuals are playing. Your browser requires a visitor interaction before it will allow soundtrack audio.'});
 cancelAnimationFrame(raf);raf=requestAnimationFrame(tick);
}
function pause(){
 playing=false;last=0;cancelAnimationFrame(raf);music.pause();playText.textContent='RESUME';
 playButton.querySelector('[aria-hidden="true"]').textContent='▶';
 hint.textContent='Trailer paused. Pick up right where you left off.';last=0;
}
function jump(seconds,autoplay=playing){
 const wasPlaying=autoplay;playing=false;cancelAnimationFrame(raf);
 const target=Math.max(0,Math.min(total,seconds));music.currentTime=target;render(target);
 if(wasPlaying)start();
 else{music.pause();playText.textContent=elapsed>=total?'PLAY AGAIN':'RESUME';playButton.querySelector('[aria-hidden="true"]').textContent='▶';hint.textContent='Chapter selected. Press play when you are ready.'}
}
music.addEventListener('loadedmetadata',()=>setDuration(music.duration));
music.addEventListener('durationchange',()=>{if(Number.isFinite(music.duration))setDuration(music.duration)});
music.addEventListener('timeupdate',()=>{if(!playing)render(music.currentTime)});
music.addEventListener('ended',finish);
music.addEventListener('error',()=>{hint.textContent='Could not load nights.mp3. Check that the soundtrack file is available.'});
playButton.addEventListener('click',()=>playing?pause():start());
$('replayButton').addEventListener('click',()=>jump(0,true));
$('skipButton').addEventListener('click',()=>jump(total*72/85,false));
chapters.forEach(button=>button.addEventListener('click',()=>jump(Number(button.dataset.jump)*total/85,true)));
track.addEventListener('click',event=>{const rect=track.getBoundingClientRect();jump(Math.max(0,Math.min(1,(event.clientX-rect.left)/rect.width))*total,true)});
track.addEventListener('keydown',event=>{if(event.key==='ArrowRight'||event.key==='ArrowLeft'){event.preventDefault();jump(Math.max(0,Math.min(total,elapsed+(event.key==='ArrowRight'?5:-5))),true)}});
track.setAttribute('tabindex','0');track.setAttribute('role','slider');track.setAttribute('aria-valuetext','Trailer position');
$('fullscreenButton').addEventListener('click',async()=>{const el=$('premiere');try{if(!document.fullscreenElement)await el.requestFullscreen();else await document.exitFullscreen()}catch(error){hint.textContent='Full screen is not available in this browser.'}});
document.addEventListener('fullscreenchange',()=>{const active=!!document.fullscreenElement;$('fullscreenButton').setAttribute('aria-label',active?'Exit full screen':'Enter full screen');$('fullscreenButton').querySelector('span').textContent=active?'EXIT FULL SCREEN':'FULL SCREEN'});
document.addEventListener('visibilitychange',()=>{if(document.hidden&&playing)pause()});
document.addEventListener('keydown',event=>{if(event.target.closest('button,a,input,textarea,select,[role="slider"]'))return;if(event.code==='Space'){event.preventDefault();playing?pause():start()}if(event.key.toLowerCase()==='r')jump(0,true)});
render(0);if(music.readyState>=1&&Number.isFinite(music.duration))setDuration(music.duration);
// Wait for an intentional visitor action before starting audio or motion.
// CrowRules TV resilient embed: Tacoma Nights channel first, its Season 2 playlist as fallback.
const crtvChannelUrl='https://crowrulesentertainment-oss.github.io/crowrulestv/channel.html?id=tacoma-nights&playlist=PLah6Md5LwAp8&embed=1';
const crtvPlaylistUrl='https://www.youtube-nocookie.com/embed/videoseries?list=PLah6Md5LwAp8&rel=0';
const crtvFrame=$('crtvChannelFrame'),crtvPlaylist=$('crtvPlaylistFrame');
const crtvFallback=$('crtvFallback'),crtvStatus=$('crtvEmbedStatus');
let crtvWatchdog=0;
function crtvShowFallback(message){
 if(crtvFallback)crtvFallback.hidden=false;
 if($('crtvFallbackMessage'))$('crtvFallbackMessage').textContent=message||'The Tacoma Nights channel did not finish loading. You can still watch the Season 2 playlist directly.';
 if(crtvStatus)crtvStatus.textContent='The Tacoma Nights channel is taking longer than expected. Its direct episode playlist is ready as an alternative.';
}
function crtvUsePlaylist(){
 if(!crtvPlaylist||!crtvFrame)return;
 clearTimeout(crtvWatchdog);crtvFrame.hidden=true;crtvFallback.hidden=true;crtvPlaylist.hidden=false;
 if(!crtvPlaylist.src||crtvPlaylist.src==='about:blank')crtvPlaylist.src=crtvPlaylistUrl;
 if(crtvStatus)crtvStatus.textContent='Playing the Tacoma Nights Season 2 playlist directly from YouTube.';
}
function crtvRetry(){
 if(!crtvFrame)return;
 clearTimeout(crtvWatchdog);if(crtvPlaylist){crtvPlaylist.hidden=true;crtvPlaylist.src='about:blank';}
 crtvFrame.hidden=false;if(crtvFallback)crtvFallback.hidden=true;
 if(crtvStatus)crtvStatus.textContent='Reconnecting to the Tacoma Nights channel on CrowRules TV…';
 crtvFrame.src=crtvChannelUrl+'&refresh='+Date.now();crtvWatchdog=setTimeout(()=>crtvShowFallback(),18000);
}
if(crtvFrame){
 crtvFrame.addEventListener('load',()=>{clearTimeout(crtvWatchdog);if(crtvStatus)crtvStatus.textContent='Tacoma Nights channel page loaded. If the player is blank, use the direct Season 2 playlist below.';});
 crtvFrame.addEventListener('error',()=>crtvShowFallback('The Tacoma Nights channel could not be reached from this page. The direct Season 2 playlist is available instead.'));
 crtvWatchdog=setTimeout(()=>crtvShowFallback(),18000);
}
['crtvUsePlaylist','crtvQuickPlaylist'].forEach(id=>$(id)?.addEventListener('click',crtvUsePlaylist));
['crtvRetry','crtvQuickRetry'].forEach(id=>$(id)?.addEventListener('click',crtvRetry));
const premiere=new Date('2027-01-15T19:00:00-08:00').getTime();
function countdown(){
 let left=premiere-Date.now();
 const units=['days','hours','minutes','seconds'];
 if(left<=0){
  units.forEach(id=>$(id).textContent='00');
  const section=document.querySelector('.countdown-section');
  section.classList.add('premiere-open');
  section.querySelector('.countdown-copy h2').innerHTML='THE PREMIERE <span>WINDOW IS OPEN.</span>';
  section.querySelector('.countdown-copy>p:not(.eyebrow)').textContent='Tacoma Nights Season 2 is scheduled to premiere now. Join the Season 2 playlist and watch the premiere on CrowRules TV.';
  $('premiereCountdownStatus').textContent='IT IS PREMIERE TIME · FRIDAY NIGHT · 7:00 PM PACIFIC';
  $('premiereWatchLink').hidden=false;
  document.querySelector('.countdown').setAttribute('aria-label','The Tacoma Nights Season 2 premiere window is open.');
  return;
 }
 const vals=[Math.floor(left/86400000),Math.floor(left%86400000/3600000),Math.floor(left%3600000/60000),Math.floor(left%60000/1000)];
 units.forEach((id,i)=>$(id).textContent=String(vals[i]).padStart(2,'0'));
}
countdown();setInterval(countdown,1000);
})();