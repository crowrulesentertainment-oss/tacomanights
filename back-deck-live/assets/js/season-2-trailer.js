(()=>{'use strict';
const $=id=>document.getElementById(id);
const scenes=[...document.querySelectorAll('.scene')];
const chapters=[...document.querySelectorAll('.chapter-dot')];
const labels=['01 / THE SETTING','02 / THE RAVEN','03 / THE GATHERING','04 / THE CONVERSATIONS','05 / THE NEXT CHAPTER','06 / SEASON TWO'];
const durations=[8,8,11,15,10,8],total=durations.reduce((a,b)=>a+b,0);
const playButton=$('playButton'),playText=$('playText'),progress=$('progressFill'),track=$('progressTrack');
const timeLabel=$('timeLabel'),sceneLabel=$('sceneLabel'),hint=$('controlHint');
let elapsed=0,playing=false,raf=0,last=0,audioContext=null,noiseSource=null,gain=null,soundOn=false;
const reducedMotion=window.matchMedia('(prefers-reduced-motion: reduce)').matches;
function fmt(n){return '00:'+String(Math.floor(n)).padStart(2,'0')}
function sceneAt(t){let edge=0;for(let i=0;i<durations.length;i++){edge+=durations[i];if(t<edge)return i}return durations.length-1}
function render(t){
 elapsed=Math.min(total,Math.max(0,t));
 const idx=sceneAt(elapsed);
 scenes.forEach((scene,i)=>{const active=i===idx;scene.classList.toggle('is-active',active);scene.setAttribute('aria-hidden',String(!active))});
 chapters.forEach((button,i)=>{const active=i===idx;button.classList.toggle('is-current',active);button.setAttribute('aria-pressed',String(active))});
 sceneLabel.textContent=labels[idx];timeLabel.textContent=fmt(elapsed)+' / 01:00';
 progress.style.width=(elapsed/total*100)+'%';track.setAttribute('aria-valuenow',String(Math.floor(elapsed)));
 if(elapsed>=total&&playing)finish();
}
function finish(){playing=false;cancelAnimationFrame(raf);elapsed=total;progress.style.width='100%';track.setAttribute('aria-valuenow','60');playText.textContent='PLAY AGAIN';playButton.querySelector('[aria-hidden="true"]').textContent='▶';hint.textContent='Season Two. The conversations continue. Replay whenever you like.';last=0}
function tick(now){if(!playing)return;if(!last)last=now;const delta=Math.min((now-last)/1000,.25);last=now;render(elapsed+delta);if(playing)raf=requestAnimationFrame(tick)}
function start(){if(elapsed>=total){elapsed=0;render(0)}playing=true;last=0;playText.textContent='PAUSE';playButton.querySelector('[aria-hidden="true"]').textContent='Ⅱ';hint.textContent='The season announcement is playing. Pause or choose any chapter below.';raf=requestAnimationFrame(tick)}
function pause(){playing=false;cancelAnimationFrame(raf);playText.textContent='RESUME';playButton.querySelector('[aria-hidden="true"]').textContent='▶';hint.textContent='Trailer paused. Pick up right where you left off.';last=0}
function jump(seconds,autoplay=playing){cancelAnimationFrame(raf);playing=false;elapsed=seconds;render(elapsed);if(autoplay)start();else{playText.textContent=elapsed>=total?'PLAY AGAIN':'RESUME';playButton.querySelector('[aria-hidden="true"]').textContent='▶';hint.textContent='Chapter selected. Press play when you are ready.'}}
playButton.addEventListener('click',()=>playing?pause():start());
$('replayButton').addEventListener('click',()=>jump(0,true));
$('skipButton').addEventListener('click',()=>jump(52,false));
chapters.forEach(button=>button.addEventListener('click',()=>jump(Number(button.dataset.jump),true)));
track.addEventListener('click',event=>{const rect=track.getBoundingClientRect();jump(Math.round(Math.max(0,Math.min(1,(event.clientX-rect.left)/rect.width))*total),true)});
track.addEventListener('keydown',event=>{if(event.key==='ArrowRight'||event.key==='ArrowLeft'){event.preventDefault();jump(Math.max(0,Math.min(total,elapsed+(event.key==='ArrowRight'?5:-5))),true)}});
track.setAttribute('tabindex','0');track.setAttribute('role','slider');track.setAttribute('aria-valuetext','Trailer position');
$('fullscreenButton').addEventListener('click',async()=>{const el=$('premiere');try{if(!document.fullscreenElement)await el.requestFullscreen();else await document.exitFullscreen()}catch(error){hint.textContent='Full screen is not available in this browser.'}});
document.addEventListener('fullscreenchange',()=>{const active=!!document.fullscreenElement;$('fullscreenButton').setAttribute('aria-label',active?'Exit full screen':'Enter full screen');$('fullscreenButton').querySelector('span').textContent=active?'EXIT FULL SCREEN':'FULL SCREEN'});
function createWind(){
 const AudioCtx=window.AudioContext||window.webkitAudioContext;if(!AudioCtx){hint.textContent='Ambient audio is not supported by this browser.';return false}
 audioContext=audioContext||new AudioCtx();if(audioContext.state==='suspended')audioContext.resume();
 if(!noiseSource){const buffer=audioContext.createBuffer(1,audioContext.sampleRate*4,audioContext.sampleRate),data=buffer.getChannelData(0);for(let i=0;i<data.length;i++)data[i]=Math.random()*2-1;
 noiseSource=audioContext.createBufferSource();noiseSource.buffer=buffer;noiseSource.loop=true;
 const filter=audioContext.createBiquadFilter();filter.type='lowpass';filter.frequency.value=300;
 const slow=audioContext.createBiquadFilter();slow.type='lowshelf';slow.frequency.value=180;slow.gain.value=3;
 gain=audioContext.createGain();gain.gain.value=0;noiseSource.connect(filter);filter.connect(slow);slow.connect(gain);gain.connect(audioContext.destination);noiseSource.start()}
 gain.gain.cancelScheduledValues(audioContext.currentTime);gain.gain.setTargetAtTime(.025,audioContext.currentTime,.6);return true;
}
$('soundButton').addEventListener('click',()=>{if(!soundOn){if(!createWind())return;soundOn=true}else{soundOn=false;if(gain&&audioContext)gain.gain.setTargetAtTime(0,audioContext.currentTime,.3)}
 $('soundButton').setAttribute('aria-pressed',String(soundOn));$('soundButton').setAttribute('aria-label',soundOn?'Turn off gentle wind ambience':'Turn on gentle wind ambience');$('soundText').textContent=soundOn?'SOUND ON':'SOUND OFF'});
document.addEventListener('visibilitychange',()=>{if(document.hidden&&playing)pause()});
document.addEventListener('keydown',event=>{if(event.target.closest('button,a,input,textarea,select,[role="slider"]'))return;if(event.code==='Space'){event.preventDefault();playing?pause():start()}if(event.key.toLowerCase()==='r')jump(0,true)});
render(0);
const premiere=new Date('2027-01-16T15:00:00-08:00').getTime();
function countdown(){let left=Math.max(0,premiere-Date.now());const vals=[Math.floor(left/86400000),Math.floor(left%86400000/3600000),Math.floor(left%3600000/60000),Math.floor(left%60000/1000)];['days','hours','minutes','seconds'].forEach((id,i)=>$(id).textContent=String(vals[i]).padStart(2,'0'));if(left===0){document.querySelector('.countdown').setAttribute('aria-label','The planned Season 2 return date has arrived. Check the schedule for updates.');}}
countdown();setInterval(countdown,1000);
})();