(()=>{'use strict';
const scenes=[...document.querySelectorAll('.scene')];
const labels=['01 / THE SETTING','02 / THE RAVEN','03 / THE GATHERING','04 / THE CONVERSATIONS','05 / THE NEXT CHAPTER','06 / SEASON TWO'];
const durations=[8,8,11,15,10,8], total=durations.reduce((a,b)=>a+b,0);
const $=id=>document.getElementById(id);
const playButton=$('playButton'),playText=$('playText'),progress=$('progressFill'),track=$('progressTrack'),timeLabel=$('timeLabel'),sceneLabel=$('sceneLabel'),hint=$('controlHint');
let elapsed=0,playing=false,raf=0,last=0,audioContext=null,noiseSource=null,filter=null,gain=null,soundOn=false;
function formatTime(s){return '00:'+String(Math.floor(s)).padStart(2,'0')}
function sceneAt(t){let sum=0;for(let i=0;i<durations.length;i++){sum+=durations[i];if(t<sum)return i}return durations.length-1}
function render(t){elapsed=Math.min(total,Math.max(0,t));const idx=sceneAt(elapsed);scenes.forEach((s,i)=>{const active=i===idx;s.classList.toggle('is-active',active);s.setAttribute('aria-hidden',String(!active))});sceneLabel.textContent=labels[idx];timeLabel.textContent=formatTime(elapsed)+' / 01:00';progress.style.width=(elapsed/total*100)+'%';track.setAttribute('aria-valuenow',String(Math.floor(elapsed)));if(idx===5&&elapsed>=total)finish()}
function finish(){playing=false;cancelAnimationFrame(raf);playText.textContent='PLAY AGAIN';playButton.querySelector('span').textContent='▶';hint.textContent='Season Two. The conversations continue. Replay whenever you like.'}
function tick(now){if(!playing)return;if(!last)last=now;const delta=Math.min((now-last)/1000,.25);last=now;render(elapsed+delta);if(elapsed>=total){finish();return}raf=requestAnimationFrame(tick)}
function start(){if(elapsed>=total)elapsed=0;playing=true;last=0;playText.textContent='PAUSE';playButton.querySelector('span').textContent='Ⅱ';hint.textContent='Enjoy the view. You can pause, replay or skip to the reveal at any time.';raf=requestAnimationFrame(tick)}
function pause(){playing=false;cancelAnimationFrame(raf);playText.textContent='RESUME';playButton.querySelector('span').textContent='▶';hint.textContent='Trailer paused.'}
playButton.addEventListener('click',()=>playing?pause():start());
$('replayButton').addEventListener('click',()=>{cancelAnimationFrame(raf);playing=false;elapsed=0;render(0);start()});
$('skipButton').addEventListener('click',()=>{cancelAnimationFrame(raf);playing=false;elapsed=52;render(elapsed);playText.textContent='PLAY AGAIN';playButton.querySelector('span').textContent='▶';hint.textContent='Season Two. The conversations continue.'});
$('fullscreenButton').addEventListener('click',async()=>{const el=$('premiere');try{if(!document.fullscreenElement)await el.requestFullscreen();else await document.exitFullscreen()}catch(e){hint.textContent='Full screen is not available in this browser.'}});
function createWind(){const AudioCtx=window.AudioContext||window.webkitAudioContext;if(!AudioCtx){hint.textContent='Ambient audio is not supported by this browser.';return false}audioContext=audioContext||new AudioCtx();if(audioContext.state==='suspended')audioContext.resume();if(!noiseSource){const buffer=audioContext.createBuffer(1,audioContext.sampleRate*3,audioContext.sampleRate);const data=buffer.getChannelData(0);for(let i=0;i<data.length;i++)data[i]=Math.random()*2-1;noiseSource=audioContext.createBufferSource();noiseSource.buffer=buffer;noiseSource.loop=true;filter=audioContext.createBiquadFilter();filter.type='lowpass';filter.frequency.value=360;gain=audioContext.createGain();gain.gain.value=0;noiseSource.connect(filter);filter.connect(gain);gain.connect(audioContext.destination);noiseSource.start()}gain.gain.cancelScheduledValues(audioContext.currentTime);gain.gain.setTargetAtTime(.035,audioContext.currentTime,.35);return true}
$('soundButton').addEventListener('click',()=>{soundOn=!soundOn;if(soundOn){if(!createWind()){soundOn=false;return}}else if(gain&&audioContext){gain.gain.setTargetAtTime(0,audioContext.currentTime,.2)}$('soundButton').setAttribute('aria-pressed',String(soundOn));$('soundButton').setAttribute('aria-label',soundOn?'Turn off gentle wind ambience':'Turn on gentle wind ambience');$('soundText').textContent=soundOn?'SOUND ON':'SOUND OFF'});
document.addEventListener('keydown',e=>{if(e.target.matches('button,a,input,textarea,select'))return;if(e.code==='Space'){e.preventDefault();playing?pause():start()}if(e.key.toLowerCase()==='r')$('replayButton').click()});
render(0);
const premiere=new Date('2027-01-16T15:00:00-08:00').getTime();
const countdownIds=['days','hours','minutes','seconds'];
function countdown(){let left=Math.max(0,premiere-Date.now());const values=[Math.floor(left/86400000),Math.floor(left%86400000/3600000),Math.floor(left%3600000/60000),Math.floor(left%60000/1000)];countdownIds.forEach((id,i)=>$(id).textContent=String(values[i]).padStart(2,'0'))}
countdown();setInterval(countdown,1000);
})();