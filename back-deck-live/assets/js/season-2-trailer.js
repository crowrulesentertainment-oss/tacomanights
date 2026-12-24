(()=>{'use strict';
const $=id=>document.getElementById(id);
const scenes=[...document.querySelectorAll('.scene')];
const chapters=[...document.querySelectorAll('.chapter-dot')];
const labels=['01 / THE SETTING','02 / THE RAVEN','03 / THE GATHERING','04 / THE CONVERSATIONS','05 / THE NEXT CHAPTER','06 / SEASON TWO'];
const baseDurations=[8,8,11,15,10,8];let durations=[...baseDurations],total=60;
const playButton=$('playButton'),playText=$('playText'),progress=$('progressFill'),track=$('progressTrack');
const timeLabel=$('timeLabel'),sceneLabel=$('sceneLabel'),hint=$('controlHint');
const music=$('trailerMusic');
let elapsed=0,playing=false,raf=0,last=0,musicOn=false,controlsTimer=0;
const premiereEl=$('premiere');
function showControls(){premiereEl.classList.remove('controls-hidden');clearTimeout(controlsTimer);if(playing)controlsTimer=setTimeout(()=>premiereEl.classList.add('controls-hidden'),2400)}
function hideControls(){clearTimeout(controlsTimer);premiereEl.classList.remove('controls-hidden')}
premiereEl.addEventListener('pointermove',()=>{if(playing)showControls()});
premiereEl.addEventListener('pointerdown',()=>{if(playing)showControls()});
premiereEl.addEventListener('focusin',hideControls);
premiereEl.addEventListener('focusout',()=>{if(playing)showControls()});
const reducedMotion=window.matchMedia('(prefers-reduced-motion: reduce)').matches;
function fmt(n){const s=Math.floor(n);return String(Math.floor(s/60)).padStart(2,'0')+':'+String(s%60).padStart(2,'0')}
function setSongLength(){if(!music||!Number.isFinite(music.duration)||music.duration<=0)return;total=music.duration;const scale=total/60;durations=baseDurations.map(v=>v*scale);track.setAttribute('aria-valuemax',String(Math.ceil(total)));render(elapsed);}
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
function finish(){playing=false;hideControls();cancelAnimationFrame(raf);music.pause();music.currentTime=Math.min(total,music.duration||total);elapsed=total;progress.style.width='100%';track.setAttribute('aria-valuenow','60');playText.textContent='PLAY AGAIN';playButton.querySelector('[aria-hidden="true"]').textContent='▶';hint.textContent='Season Two. The conversations continue. Replay whenever you like.';last=0}
function tick(now){if(!playing)return;if(!last)last=now;const delta=Math.min((now-last)/1000,.25);last=now;const audioClock=music&&musicOn&&!music.paused&&!music.ended&&Number.isFinite(music.currentTime);render(audioClock?music.currentTime:elapsed+delta);if(playing)raf=requestAnimationFrame(tick)}
function syncMusic(){if(!music||!musicOn)return;try{music.currentTime=Math.min(elapsed,music.duration||elapsed)}catch(e){}music.play().catch(()=>{hint.textContent='Press start again if your browser blocked trailer music.'})}
function start(){if(music&&Number.isFinite(music.duration)&&music.duration>0)setSongLength();if(elapsed>=total){elapsed=0;render(0)}playing=true;showControls();last=0;playText.textContent='PAUSE';playButton.querySelector('[aria-hidden="true"]').textContent='Ⅱ';hint.textContent=musicOn?'The season announcement and trailer music are playing together.':'The season announcement is playing. Turn music on whenever you like.';syncMusic();raf=requestAnimationFrame(tick)}
function pause(){playing=false;hideControls();cancelAnimationFrame(raf);if(music)music.pause();playText.textContent='RESUME';playButton.querySelector('[aria-hidden="true"]').textContent='▶';hint.textContent='Trailer paused. Pick up right where you left off.';last=0}
function jump(seconds,autoplay=playing){cancelAnimationFrame(raf);playing=false;hideControls();if(music)music.pause();elapsed=seconds;render(elapsed);if(autoplay)start();else{if(music&&musicOn){try{music.currentTime=Math.min(elapsed,music.duration||elapsed)}catch(e){}}playText.textContent=elapsed>=total?'PLAY AGAIN':'RESUME';playButton.querySelector('[aria-hidden="true"]').textContent='▶';hint.textContent='Chapter selected. Press play when you are ready.'}}
playButton.addEventListener('click',()=>playing?pause():start());
$('replayButton').addEventListener('click',()=>jump(0,true));
$('skipButton').addEventListener('click',()=>jump(total*(52/60),false));
chapters.forEach(button=>button.addEventListener('click',()=>jump(Number(button.dataset.jump)*(total/60),true)));
track.addEventListener('click',event=>{const rect=track.getBoundingClientRect();jump(Math.round(Math.max(0,Math.min(1,(event.clientX-rect.left)/rect.width))*total),true)});
track.addEventListener('keydown',event=>{if(event.key==='ArrowRight'||event.key==='ArrowLeft'){event.preventDefault();jump(Math.max(0,Math.min(total,elapsed+(event.key==='ArrowRight'?5:-5))),true)}});
track.setAttribute('tabindex','0');track.setAttribute('role','slider');track.setAttribute('aria-valuetext','Trailer position');track.setAttribute('aria-valuemax',String(total));
$('fullscreenButton').addEventListener('click',async()=>{const el=$('premiere');try{if(!document.fullscreenElement)await el.requestFullscreen();else await document.exitFullscreen()}catch(error){hint.textContent='Full screen is not available in this browser.'}});
document.addEventListener('fullscreenchange',()=>{const active=!!document.fullscreenElement;$('fullscreenButton').setAttribute('aria-label',active?'Exit full screen':'Enter full screen');$('fullscreenButton').querySelector('span').textContent=active?'EXIT FULL SCREEN':'FULL SCREEN'});
$('soundButton').addEventListener('click',()=>{musicOn=!musicOn;
 if(!musicOn&&music)music.pause();
 else if(music&&playing)syncMusic();
 $('soundButton').setAttribute('aria-pressed',String(musicOn));
 $('soundButton').setAttribute('aria-label',musicOn?'Turn off trailer music':'Turn on trailer music');
 $('soundText').textContent=musicOn?'MUSIC ON':'MUSIC OFF';
 if(!musicOn)hint.textContent='Trailer music is muted. The trailer visuals will continue.';
 else if(playing)hint.textContent='Trailer music is back on and synchronized.';
});
if(music){music.volume=.88;music.addEventListener('loadedmetadata',setSongLength);music.addEventListener('durationchange',setSongLength);music.addEventListener('ended',()=>{if(playing)finish()});music.addEventListener('error',()=>{hint.textContent='Trailer music could not be loaded. Check the MP3 file path.'});}
document.addEventListener('visibilitychange',()=>{if(document.hidden&&playing)pause()});
document.addEventListener('keydown',event=>{if(event.target.closest('button,a,input,textarea,select,[role="slider"]'))return;if(event.code==='Space'){event.preventDefault();playing?pause():start()}if(event.key.toLowerCase()==='r')jump(0,true)});
render(0);
// Wait for the visitor to start playback. This avoids unexpected audio and
// prevents the browser from hiding a blocked autoplay behind an inaccessible player.
hint.textContent='Press START TRAILER to begin. Music is optional and starts only when you turn it on.';
render(0);
// CrowRules TV resilient embed: the standalone channel is primary, while
// the public Back Deck Live playlist remains available as an independent fallback.
const crtvChannelUrl='https://crowrulesentertainment-oss.github.io/crowrulestv/channel.html?id=back-deck-live&embed=1';
const crtvPlaylistUrl='https://www.youtube-nocookie.com/embed/videoseries?list=PLKfh6Jm08P-c&rel=0';
const crtvFrame=$('crtvChannelFrame'),crtvPlaylist=$('crtvPlaylistFrame');
const crtvFallback=$('crtvFallback'),crtvStatus=$('crtvEmbedStatus');
let crtvWatchdog=0;
function crtvShowFallback(message){
 if(crtvFallback)crtvFallback.hidden=false;
 if($('crtvFallbackMessage'))$('crtvFallbackMessage').textContent=message||'The CrowRules TV channel did not finish loading. You can still watch the Back Deck Live episode playlist here.';
 if(crtvStatus)crtvStatus.textContent='CrowRules TV is taking longer than expected. The direct episode playlist is ready below.';
}
function crtvUsePlaylist(){
 if(!crtvPlaylist||!crtvFrame)return;
 clearTimeout(crtvWatchdog);
 crtvFrame.hidden=true;
 crtvFallback.hidden=true;
 crtvPlaylist.hidden=false;
 if(!crtvPlaylist.src||crtvPlaylist.src==='about:blank')crtvPlaylist.src=crtvPlaylistUrl;
 if(crtvStatus)crtvStatus.textContent='Playing the Back Deck Live episode playlist directly from YouTube.';
}
function crtvRetry(){
 if(!crtvFrame)return;
 clearTimeout(crtvWatchdog);
 if(crtvPlaylist){crtvPlaylist.hidden=true;crtvPlaylist.src='about:blank';}
 crtvFrame.hidden=false;
 if(crtvFallback)crtvFallback.hidden=true;
 if(crtvStatus)crtvStatus.textContent='Reconnecting to CrowRules TV…';
 crtvFrame.src=crtvChannelUrl+'&refresh='+Date.now();
 crtvWatchdog=setTimeout(()=>crtvShowFallback(),18000);
}
if(crtvFrame){
 crtvFrame.addEventListener('load',()=>{
   clearTimeout(crtvWatchdog);
   if(crtvStatus)crtvStatus.textContent='CrowRules TV channel page loaded. If the player is blank, use the direct episode playlist below.';
 });
 crtvFrame.addEventListener('error',()=>crtvShowFallback('CrowRules TV could not be reached from this page. The direct Back Deck Live episode playlist is available instead.'));
 crtvWatchdog=setTimeout(()=>crtvShowFallback(),18000);
}
['crtvUsePlaylist','crtvQuickPlaylist'].forEach(id=>$(id)?.addEventListener('click',crtvUsePlaylist));
['crtvRetry','crtvQuickRetry'].forEach(id=>$(id)?.addEventListener('click',crtvRetry));
const premiere=new Date('2027-01-16T15:00:00-08:00').getTime();
const liveUrl='https://www.youtube.com/playlist?list=PLKfh6Jm08P-c';
function countdown(){
 let left=premiere-Date.now();
 const live=left<=0;
 left=Math.max(0,left);
 const vals=[Math.floor(left/86400000),Math.floor(left%86400000/3600000),Math.floor(left%3600000/60000),Math.floor(left%60000/1000)];
 ['days','hours','minutes','seconds'].forEach((id,i)=>$(id).textContent=String(vals[i]).padStart(2,'0'));
 const status=$('premiereStatus'),note=$('countdownNote'),link=$('premiereLiveLink'),heading=document.querySelector('.countdown-copy h2'),copy=document.querySelector('.countdown-copy>p:not(.eyebrow)');
 if(live){
   status.textContent='THE PLANNED PREMIERE WINDOW HAS ARRIVED';
   heading.innerHTML='BACK DECK LIVE<br><span>SEASON TWO IS HERE.</span>';
   copy.textContent='The scheduled Season 2 premiere date and time have arrived. Join the Back Deck Live channel and check its live player for broadcast availability.';
   note.textContent='The countdown has ended. If the live broadcast is not active yet, visit the channel for the latest programming updates.';
   link.hidden=false;
   document.querySelector('.countdown').setAttribute('aria-label','The planned Season 2 premiere time has arrived.');
 }else{
   status.textContent='SEASON TWO RETURNS · JANUARY 16, 2027';
 }
}
countdown();setInterval(countdown,1000);
})();