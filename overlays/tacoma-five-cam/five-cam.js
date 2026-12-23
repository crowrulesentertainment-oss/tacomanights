(() => {
const CHANNEL='tn253-five-cam-control',KEY='tn253-five-cam-state-v1';
const defaults={names:{host:'JONATHAN',guest1:'GUEST ONE',guest2:'GUEST TWO',guest3:'GUEST THREE',guest4:'GUEST FOUR'},topic:'REAL PEOPLE. REAL STORIES. REAL TACOMA.',ticker:'YOUR VOICE. YOUR COMMUNITY. YOUR TACOMA.',live:true,visible:{host:true,guest1:true,guest2:true,guest3:true,guest4:true},spotlight:'',lower:{show:false,eyebrow:'TACOMA NIGHTS',title:'WELCOME TO THE CONVERSATION',subtitle:'Five voices. One community.'},breaking:{show:false,text:'COMMUNITY UPDATE'}};
const copy=o=>JSON.parse(JSON.stringify(o));let state=read();
function read(){try{return Object.assign(copy(defaults),JSON.parse(localStorage.getItem(KEY)||'{}'));}catch(e){return copy(defaults);}}
const bus=('BroadcastChannel'in window)?new BroadcastChannel(CHANNEL):null;
function send(){localStorage.setItem(KEY,JSON.stringify(state));if(bus)bus.postMessage({state:state});render();}
function render(){
if(document.body.classList.contains('control-mode'))return;
Object.keys(state.names).forEach(k=>{const e=document.getElementById('name-'+k);if(e)e.textContent=state.names[k]||k.toUpperCase();});
const topic=document.getElementById('topic-text'),ticker=document.getElementById('ticker-text'),live=document.getElementById('live-label');
if(topic)topic.textContent=state.topic||'';if(ticker)ticker.textContent=state.ticker||'';if(live)live.textContent=state.live?'LIVE':'RECORDING';
document.querySelectorAll('.camera-slot').forEach(s=>{const k=s.dataset.slot;s.classList.toggle('is-hidden',state.visible[k]===false);s.classList.toggle('is-spotlight',state.spotlight===k);});
const lt=document.getElementById('lower-third');if(lt){lt.classList.toggle('visible',!!state.lower.show);document.getElementById('lt-eyebrow').textContent=state.lower.eyebrow||'TACOMA NIGHTS';document.getElementById('lt-title').textContent=state.lower.title||'';document.getElementById('lt-subtitle').textContent=state.lower.subtitle||'';}
const bb=document.getElementById('breaking-banner');if(bb){bb.classList.toggle('visible',!!state.breaking.show);document.getElementById('breaking-text').textContent=state.breaking.text||'';}
const dot=document.querySelector('.live-dot');if(dot)dot.style.background=state.live?'#ed3145':'#d8b66b';
}
function clock(){const el=document.getElementById('clock');if(el)el.textContent=new Intl.DateTimeFormat('en-US',{timeZone:'America/Los_Angeles',hour:'2-digit',minute:'2-digit',second:'2-digit',hour12:true}).format(new Date())+' PT';}
if(bus)bus.onmessage=e=>{if(e.data&&e.data.state){state=e.data.state;render();}};
window.addEventListener('storage',e=>{if(e.key===KEY){state=read();render();}});
if(document.body.classList.contains('overlay-mode')){render();clock();setInterval(clock,1000);return;}
document.body.classList.add('control-mode');
const slots=['host','guest1','guest2','guest3','guest4'];
function esc(v){return String(v||'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));}
const nameFields=slots.map((k,i)=>'<div class="field"><label>'+(k==='host'?'HOST':'GUEST 0'+i)+'</label><input id="field-'+k+'" maxlength="28" value="'+esc(state.names[k])+'"></div>').join('');
const cameraButtons=slots.map((k,i)=>'<div class="slot-control"><strong>'+(k==='host'?'HOST':'GUEST 0'+i)+'</strong><span><button data-toggle="'+k+'">'+(state.visible[k]?'HIDE':'SHOW')+'</button> <button data-spot="'+k+'">FOCUS</button></span></div>').join('');
document.body.innerHTML='<main class="control-shell"><header class="control-head"><div><h1>THE 253 BROADCAST <span style="color:#d8b66b">/</span> MISSION CONTROL</h1><p>TACOMA NIGHTS • FIVE-CAMERA LIVE INTERVIEW SYSTEM</p></div><div style="text-align:right;font-size:11px;color:#d8b66b;font-weight:800;letter-spacing:1px">STREAMLABS<br>CONTROL ROOM</div></header><div class="control-grid"><section class="panel"><h2>Participant nameplates</h2><div class="field-grid">'+nameFields+'</div><div class="actions"><button class="control-btn gold" id="apply-names">UPDATE NAMEPLATES</button></div></section><section class="panel"><h2>On-air graphics</h2><div class="field"><label>TONIGHT’S TOPIC</label><input id="field-topic" maxlength="100" value="'+esc(state.topic)+'"></div><div class="field" style="margin-top:12px"><label>COMMUNITY TICKER</label><input id="field-ticker" maxlength="180" value="'+esc(state.ticker)+'"></div><div class="actions"><button class="control-btn gold" id="apply-copy">UPDATE GRAPHICS</button><button class="control-btn" id="toggle-live">'+(state.live?'SET RECORDING':'SET LIVE')+'</button></div></section><section class="panel"><h2>Camera visibility & spotlight</h2><div class="slot-controls">'+cameraButtons+'</div><div class="actions"><button class="control-btn" id="clear-focus">CLEAR SPOTLIGHT</button><button class="control-btn" id="show-all">SHOW ALL CAMERAS</button></div><p class="status-note">These controls style the overlay frames only. Hide or show the actual camera sources separately in Streamlabs Desktop.</p></section><section class="panel"><h2>Lower third</h2><div class="field"><label>EYEBROW</label><input id="lt-eyebrow-input" maxlength="40" value="'+esc(state.lower.eyebrow)+'"></div><div class="field" style="margin-top:10px"><label>HEADLINE</label><input id="lt-title-input" maxlength="80" value="'+esc(state.lower.title)+'"></div><div class="field" style="margin-top:10px"><label>SUBTITLE</label><input id="lt-subtitle-input" maxlength="100" value="'+esc(state.lower.subtitle)+'"></div><div class="actions"><button class="control-btn primary" id="show-lower">SHOW LOWER THIRD</button><button class="control-btn" id="hide-lower">HIDE</button></div></section><section class="panel wide"><h2>Breaking / community update</h2><div class="field"><label>BANNER MESSAGE</label><input id="breaking-input" maxlength="110" value="'+esc(state.breaking.text)+'"></div><div class="actions"><button class="control-btn primary" id="show-breaking">SHOW 253 UPDATE</button><button class="control-btn" id="hide-breaking">HIDE BANNER</button><button class="control-btn" id="reset">RESET DEFAULT GRAPHICS</button></div></section></div><p class="control-footer">KEEP THIS CONTROL PAGE OPEN IN YOUR NORMAL BROWSER • ADD overlay.html AS A SEPARATE STREAMLABS BROWSER SOURCE</p></main>';
const $=id=>document.getElementById(id);
$('apply-names').onclick=()=>{slots.forEach(k=>state.names[k]=$('field-'+k).value.trim().toUpperCase());send();};
$('apply-copy').onclick=()=>{state.topic=$('field-topic').value.trim();state.ticker=$('field-ticker').value.trim();send();};
$('toggle-live').onclick=()=>{state.live=!state.live;send();$('toggle-live').textContent=state.live?'SET RECORDING':'SET LIVE';};
document.querySelectorAll('[data-toggle]').forEach(b=>b.onclick=()=>{const k=b.dataset.toggle;state.visible[k]=!state.visible[k];send();b.textContent=state.visible[k]?'HIDE':'SHOW';});
document.querySelectorAll('[data-spot]').forEach(b=>b.onclick=()=>{state.spotlight=state.spotlight===b.dataset.spot?'':b.dataset.spot;send();});
$('clear-focus').onclick=()=>{state.spotlight='';send();};
$('show-all').onclick=()=>{slots.forEach(k=>state.visible[k]=true);send();document.querySelectorAll('[data-toggle]').forEach(b=>b.textContent='HIDE');};
$('show-lower').onclick=()=>{state.lower={show:true,eyebrow:$('lt-eyebrow-input').value,title:$('lt-title-input').value,subtitle:$('lt-subtitle-input').value};send();};
$('hide-lower').onclick=()=>{state.lower.show=false;send();};
$('show-breaking').onclick=()=>{state.breaking={show:true,text:$('breaking-input').value};send();};
$('hide-breaking').onclick=()=>{state.breaking.show=false;send();};
$('reset').onclick=()=>{state=copy(defaults);send();location.reload();};
})();