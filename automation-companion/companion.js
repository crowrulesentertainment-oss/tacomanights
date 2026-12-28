'use strict';
const http = require('http');
const { WebSocketServer, WebSocket } = require('ws');
const SockJS = require('sockjs-client');
const HOST = '127.0.0.1', PORT = Number(process.env.COMPANION_PORT || 8765);
const ALLOWED_ORIGINS = new Set(['https://crowrulesentertainment-oss.github.io','http://localhost:8765','http://127.0.0.1:8765','null']);
let slSocket=null, slConnected=false, scenes=[], currentScene='', token='', slPort=59650, rpcId=1, streamStatus='unknown';
let reconnectEnabled=false, reconnectTimer=null, reconnectAttempt=0, intentionalClose=false;
function scheduleSLReconnect(){if(!reconnectEnabled||!token||reconnectTimer)return;const delay=Math.min(30000,2000*Math.pow(2,Math.min(reconnectAttempt,4)));reconnectAttempt++;record('warning','Streamlabs reconnect scheduled in '+Math.round(delay/1000)+' seconds. Automation remains disarmed until you verify and re-arm.');reconnectTimer=setTimeout(async()=>{reconnectTimer=null;if(!reconnectEnabled)return;try{record('info','Attempting automatic Streamlabs reconnection…');await connectSL(token,slPort);reconnectAttempt=0;record('success','Streamlabs reconnected. Review the schedule and re-arm automation manually.')}catch(e){record('error','Automatic reconnect failed: '+e.message);scheduleSLReconnect()}},delay)}
const pending=new Map(), clients=new Set(), log=[];
let schedule=[], armed=false, stopped=false, mainScene='Main Program', standbyScene='Standby / Technical Hold', breakRestoreAt=0;
function emit(type,data={}){const packet=JSON.stringify({type,...data,at:new Date().toISOString()});for(const c of clients)if(c.readyState===WebSocket.OPEN)c.send(packet)}
function record(level,message){const entry={level,message,time:new Date().toLocaleTimeString()};log.unshift(entry);log.splice(100);emit('log',{entry});console.log('['+entry.time+'] '+level.toUpperCase()+': '+message)}
function state(){return{connected:slConnected,armed,stopped,streamStatus,scenes:scenes.map(s=>s.name),currentScene,scheduleCount:schedule.length,mainScene,standbyScene,breakRestoreAt,log:log.slice(0,30)}}
function sendState(){emit('state',state())}
function rpc(resource,method,...args){return new Promise((resolve,reject)=>{if(!slSocket||!slConnected&&method!=='auth')return reject(new Error('Streamlabs Desktop is not connected.'));const id=rpcId++,timeout=setTimeout(()=>{pending.delete(id);reject(new Error('Streamlabs request timed out: '+method))},7000);pending.set(id,{resolve,reject,timeout});slSocket.send(JSON.stringify({jsonrpc:'2.0',id,method,params:{resource,args}}))})}
function closeSL(){slConnected=false;armed=false;streamStatus='unknown';breakRestoreAt=0;scenes=[];currentScene='';for(const[id,p]of pending){clearTimeout(p.timeout);p.reject(new Error('Streamlabs connection closed.'));pending.delete(id)}try{slSocket?.close()}catch{}slSocket=null;sendState()}
async function connectSL(nextToken,nextPort=59650){if(!nextToken||typeof nextToken!=='string'||nextToken.length<8)throw new Error('Enter the Remote Control API token from Streamlabs Desktop.');if(reconnectTimer){clearTimeout(reconnectTimer);reconnectTimer=null}intentionalClose=true;closeSL();intentionalClose=false;token=nextToken;slPort=Number(nextPort)||59650;reconnectEnabled=true;record('info','Connecting to Streamlabs Desktop at 127.0.0.1:'+slPort+'/api');await new Promise((resolve,reject)=>{const sock=new SockJS('http://'+HOST+':'+slPort+'/api');slSocket=sock;let settled=false;const fail=err=>{if(!settled){settled=true;closeSL();reject(err instanceof Error?err:new Error(String(err||'Connection failed.')))}};const authTimer=setTimeout(()=>fail(new Error('Streamlabs connection timed out. Check Remote Control and port 59650.')),10000);sock.onopen=async()=>{try{await rpc('TcpServerService','auth',token);slConnected=true;const list=await rpc('ScenesService','getScenes');scenes=Array.isArray(list)?list:[];try{const id=await rpc('ScenesService','activeSceneId');currentScene=scenes.find(s=>s.id===id)?.name||''}catch{}clearTimeout(authTimer);settled=true;record('success','Authenticated. Found '+scenes.length+' Streamlabs scenes.');sendState();resolve()}catch(err){clearTimeout(authTimer);fail(err)}};sock.onmessage=e=>{let msg;try{msg=JSON.parse(e.data)}catch{return}if(msg.id&&pending.has(msg.id)){const p=pending.get(msg.id);pending.delete(msg.id);clearTimeout(p.timeout);if(msg.error)p.reject(new Error(msg.error.message||JSON.stringify(msg.error)));else p.resolve(msg.result)}const r=msg.result;if(r?._type==='EVENT'&&r.resourceId==='ScenesService.sceneSwitched'){currentScene=r.data?.name||'';record('info','Scene changed: '+currentScene);sendState()}if(r?._type==='EVENT'&&r.resourceId==='StreamingService.streamingStatusChange'){const raw=typeof r.data==='string'?r.data:(r.data?.status||r.data?.streamingStatus||r.data?.state||'');const v=String(raw).toLowerCase();streamStatus=/live|streaming|started/.test(v)?'live':/offline|stopped|ended/.test(v)?'offline':'unknown';record(streamStatus==='live'?'success':'info','Streamlabs broadcast status: '+(streamStatus==='live'?'LIVE':streamStatus==='offline'?'OFFLINE':'UNKNOWN')+'.');sendState()}};sock.onerror=()=>{if(!settled)fail(new Error('Could not connect. Confirm Streamlabs Desktop Remote Control is enabled.'))};sock.onclose=()=>{const was=slConnected;slConnected=false;streamStatus='unknown';if(was){record('warning','Streamlabs connection lost. Automation disarmed for safety.');armed=false;breakRestoreAt=0;sendState();scheduleSLReconnect()}else if(!settled&&!intentionalClose){fail(new Error('Streamlabs connection closed before authentication completed.'))}}});try{await rpc('ScenesService','sceneSwitched')}catch{}try{await rpc('StreamingService','streamingStatusChange');record('success','Subscribed to Streamlabs live/offline status events.')}catch(e){record('warning','Could not subscribe to streaming status events: '+e.message)}return state()}
async function switchScene(name){if(!slConnected)throw new Error('Connect to Streamlabs Desktop first.');const scene=scenes.find(s=>s.name===name);if(!scene)throw new Error('Scene not found in Streamlabs: '+name);await rpc('ScenesService','makeSceneActive',scene.id);currentScene=name;record('success','Switched to scene: '+name);sendState();return name}
function durationMs(v){const m=String(v||'').match(/(\d+(?:\.\d+)?)\s*(h|hr|hrs|hour|hours|m|min|mins|minute|minutes|s|sec|secs|second|seconds)?/i);if(!m)return 300000;const u=(m[2]||'min').toLowerCase();return Number(m[1])*(u.startsWith('h')?3600000:u.startsWith('s')?1000:60000)}
function validate(cues,main,standby){if(!Array.isArray(cues)||!cues.length)throw new Error('Send a cue plan before arming automation.');const names=new Set(scenes.map(s=>s.name));if(!names.has(main))throw new Error('Main program scene "'+main+'" was not found. Choose an exact Streamlabs scene name.');if(standby&&!names.has(standby))throw new Error('Standby scene "'+standby+'" was not found. Choose an exact name or clear the field.');for(const c of cues){if(!c.scene||!names.has(c.scene))throw new Error('Cue "'+(c.title||'Untitled')+'" uses missing scene "'+(c.scene||'')+'".');if(!Number.isFinite(Number(c.at)))throw new Error('Cue "'+(c.title||'Untitled')+'" has an invalid scheduled time.');}}
async function runCue(c){if(!armed||stopped||!slConnected)return;try{await switchScene(c.scene);record('cue','CUE: '+c.title+' → '+c.scene);if(/break/i.test((c.title||'')+' '+(c.scene||''))){const ms=Math.max(60000,Math.min(7200000,durationMs(c.duration)));breakRestoreAt=Date.now()+ms;record('info','Break return scheduled in '+Math.round(ms/60000)+' minute(s).');sendState()}}catch(err){record('error','Cue failed: '+err.message);if(standbyScene&&scenes.some(s=>s.name===standbyScene)){try{await switchScene(standbyScene);record('warning','Moved to standby after cue failure.')}catch(e){record('error','Standby fallback failed: '+e.message)}}armed=false;record('warning','Automation disarmed after a failed cue. Check Streamlabs before re-arming.');sendState()}}
async function tick(){if(!armed||stopped||!slConnected)return;const now=Date.now();if(breakRestoreAt&&now>=breakRestoreAt){breakRestoreAt=0;try{await switchScene(mainScene);record('success','Break finished. Main program restored automatically.')}catch(e){record('error','Could not restore main program: '+e.message);armed=false}sendState()}for(const c of schedule.filter(x=>!x.done&&Number(x.at)<=now)){c.done=true;if(now-Number(c.at)>600000){record('warning','Skipped overdue cue (more than 10 minutes late): '+c.title);continue}await runCue(c);if(!armed)break}sendState()}
function handle(client,msg){const reply=(type,data={})=>client.send(JSON.stringify({type,...data}));(async()=>{try{switch(msg.type){case'hello':reply('state',state());break;case'connect':await connectSL(msg.token,msg.port||59650);reply('connected',state());break;case'disconnect':reconnectEnabled=false;if(reconnectTimer){clearTimeout(reconnectTimer);reconnectTimer=null}armed=false;intentionalClose=true;closeSL();intentionalClose=false;token='';record('warning','Disconnected by operator. Automatic reconnect disabled.');reply('state',state());break;case'schedule':if(armed)throw new Error('Disarm automation before replacing the cue plan.');if(!Array.isArray(msg.cues))throw new Error('Invalid cue list.');schedule=msg.cues.map(c=>({...c,at:Number(c.at),done:false})).sort((a,b)=>a.at-b.at);mainScene=String(msg.mainScene||'Main Program');standbyScene=String(msg.standbyScene||'');if(slConnected)validate(schedule,mainScene,standbyScene);record('success','Received '+schedule.length+' scheduled cues from Tacoma Nights.');reply('scheduleAccepted',{count:schedule.length});sendState();break;case'arm':if(!slConnected)throw new Error('Connect to Streamlabs Desktop first.');validate(schedule,mainScene,standbyScene);if(schedule.every(c=>c.done||c.at<Date.now()-60000))throw new Error('No upcoming cues remain in this schedule.');stopped=false;armed=true;record('success','AUTOMATION ARMED. Scheduled cues can now switch scenes.');reply('armed',state());sendState();break;case'disarm':armed=false;breakRestoreAt=0;record('warning','Automation disarmed by operator.');reply('state',state());sendState();break;case'emergency':armed=false;stopped=true;breakRestoreAt=0;record('error','EMERGENCY STOP: all scheduled automation halted.');reply('state',state());sendState();break;case'switch':if(armed)throw new Error('Disarm automation before using manual scene controls.');await switchScene(String(msg.scene||''));reply('switched',{scene:msg.scene});break;case'restore':armed=false;breakRestoreAt=0;await switchScene(mainScene);record('success','Main program scene restored manually.');reply('restored',{scene:mainScene});sendState();break;default:throw new Error('Unknown companion command.')}}catch(e){reply('error',{message:e.message});record('error',e.message)}})()}
const server=http.createServer((req,res)=>{
  const origin=req.headers.origin||'';
  const allowed=!origin||ALLOWED_ORIGINS.has(origin);
  if(req.url==='/health'){
    if(!allowed){res.writeHead(403,{'content-type':'application/json'});return res.end(JSON.stringify({ok:false,error:'Origin not allowed'}))}
    const cors={
      'access-control-allow-origin':origin||'*',
      'access-control-allow-methods':'GET, OPTIONS',
      'access-control-allow-headers':'content-type',
      'access-control-allow-private-network':'true',
      'vary':'Origin',
      'content-type':'application/json; charset=utf-8',
      'cache-control':'no-store'
    };
    if(req.method==='OPTIONS'){res.writeHead(204,cors);return res.end()}
    if(req.method!=='GET'){res.writeHead(405,cors);return res.end(JSON.stringify({ok:false,error:'Method not allowed'}))}
    res.writeHead(200,cors);
    return res.end(JSON.stringify({ok:true,app:'Tacoma Nights Streamlabs Companion',host:HOST,port:PORT,websocket:'ws://'+HOST+':'+PORT, ...state()}));
  }
  res.writeHead(200,{'content-type':'text/plain; charset=utf-8'});
  res.end('Tacoma Nights Streamlabs Companion is running on localhost.');
});
const wss=new WebSocketServer({server,verifyClient:(info,done)=>{
  const origin=info?.origin||'';
  const allowed=!origin||ALLOWED_ORIGINS.has(origin);
  // ws expects (accepted, statusCode, message). Passing null as the first
  // argument causes abortHandshake() to receive an undefined message and crash.
  if(allowed) return done(true);
  record('warning','Rejected local WebSocket connection from origin: '+origin);
  return done(false,403,'Origin not allowed');
}});
wss.on('connection',c=>{clients.add(c);c.on('message',raw=>{try{handle(c,JSON.parse(raw.toString()))}catch{c.send(JSON.stringify({type:'error',message:'Invalid message.'}))}});c.on('close',()=>clients.delete(c));c.send(JSON.stringify({type:'state',...state()}))});
server.listen(PORT,HOST,()=>{console.log('\nTACOMA NIGHTS · STREAMLABS COMPANION\nLocal control socket: ws://'+HOST+':'+PORT+'\nHealth check: http://'+HOST+':'+PORT+'/health\nKeep this window open during the event. Press Ctrl+C to stop.\n')});
const scheduler=setInterval(tick,500);
const statusHeartbeat=setInterval(()=>{if(slConnected)sendState()},2000);
// Probe Streamlabs itself to detect half-open connections.
let streamProbeBusy=false;
const streamProbe=setInterval(async()=>{
  if(!slConnected||streamProbeBusy)return;
  streamProbeBusy=true;
  try{
    const activeId=await rpc('ScenesService','activeSceneId');
    const found=scenes.find(s=>s.id===activeId);
    if(found)currentScene=found.name;
    sendState();
  }catch(err){
    record('warning','Streamlabs heartbeat probe failed: '+err.message);
    const oldSocket=slSocket;
    closeSL();
    try{oldSocket?.close()}catch{}
    scheduleSLReconnect();
  }finally{streamProbeBusy=false}
},15000);
function shutdown(){armed=false;clearInterval(scheduler);clearInterval(statusHeartbeat);clearInterval(streamProbe);reconnectEnabled=false;if(reconnectTimer)clearTimeout(reconnectTimer);closeSL();server.close(()=>process.exit(0))}
process.on('SIGINT',shutdown);process.on('SIGTERM',shutdown);
