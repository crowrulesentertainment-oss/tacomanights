'use strict';

// Match package.json engines even when the companion is launched outside the Windows batch file.
const NODE_MAJOR_VERSION = Number(process.versions.node.split('.')[0]);
if (!Number.isInteger(NODE_MAJOR_VERSION) || NODE_MAJOR_VERSION < 20) {
  console.error('This companion requires Node.js 20 or newer. Installed: ' + process.version);
  process.exit(1);
}

const http = require('http');
const os = require('os');
const { WebSocketServer, WebSocket } = require('ws');
const SockJS = require('sockjs-client');

const HOST = '127.0.0.1';
const PORT = Number(process.env.COMPANION_PORT || 8765);
if (!Number.isInteger(PORT) || PORT < 1 || PORT > 65535) {
  console.error('Invalid COMPANION_PORT. Set it to a whole number between 1 and 65535.');
  process.exit(1);
}
const DEFAULT_STREAMLABS_PORT = 59650;
const PERFORMANCE_MODE = String(process.env.COMPANION_PERFORMANCE_MODE || 'balanced').toLowerCase() === 'gaming' ? 'gaming' : 'balanced';
const CLIENT_HEARTBEAT_MS = PERFORMANCE_MODE === 'gaming' ? 45000 : 20000;
const STATUS_HEARTBEAT_MS = PERFORMANCE_MODE === 'gaming' ? 15000 : 5000;
const STREAM_PROBE_MS = PERFORMANCE_MODE === 'gaming' ? 45000 : 15000;
// Require repeated failed probes before treating a temporary RPC timeout as a lost connection.
const STREAM_PROBE_FAILURE_THRESHOLD = 3;
let priorityMode = 'unchanged';
if (PERFORMANCE_MODE === 'gaming' && process.platform === 'win32') {
  try {
    os.setPriority(process.pid, os.constants.priority.PRIORITY_BELOW_NORMAL);
    priorityMode = 'below-normal';
  } catch (error) {
    priorityMode = 'unchanged (' + error.message + ')';
  }
}
const ALLOWED_ORIGINS = new Set([
  'https://crowrulesentertainment-oss.github.io',
  'http://localhost:8765',
  'http://127.0.0.1:8765',
  'null'
]);

let slSocket = null;
let slConnected = false;
let scenes = [];
let currentScene = '';
let token = '';
let slPort = DEFAULT_STREAMLABS_PORT;
let rpcId = 1;
let streamStatus = 'unknown';
let reconnectEnabled = false;
let reconnectTimer = null;
let reconnectAttempt = 0;
let intentionalClose = false;
let streamProbeBusy = false;
let connectInProgress = false;
let shuttingDown = false;
let lastConnectAt = 0;
const CONNECT_COOLDOWN_MS = 5000;
const MAX_CLIENTS = 4;
const MAX_MESSAGE_BYTES = 8192;
const MAX_CLIENT_BUFFERED_BYTES = 1024 * 1024;
const COMMAND_WINDOW_MS = 60000;
const MAX_COMMANDS_PER_WINDOW = 30;
let lastSceneSyncAt = null;
let streamlabsConnectedAt = null;
let lastSuccessfulProbeAt = null;
let consecutiveProbeFailures = 0;
let lastStreamlabsError = '';
let sceneChangeInProgress = false;
let lastManualSceneCommandAt = 0;
const MANUAL_SCENE_COOLDOWN_MS = 1500;

const pending = new Map();
const MAX_PENDING_RPC_REQUESTS = 16;
// Lifetime RPC diagnostics for this companion process; these counters never control the broadcast.
const rpcMetrics = { sent: 0, succeeded: 0, remoteErrors: 0, timedOut: 0, sendErrors: 0, interrupted: 0, rejected: 0 };
const clients = new Set();
const log = [];
const MAX_LOG = 150;

function safeSend(client, packet) {
  if (!client || client.readyState !== WebSocket.OPEN) return false;
  if (client.bufferedAmount > MAX_CLIENT_BUFFERED_BYTES) {
    record('warning', 'Closing a slow dashboard connection to protect companion memory.');
    clients.delete(client);
    try { client.close(1013, 'Dashboard is not keeping up'); } catch {}
    return false;
  }
  try {
    client.send(packet, error => {
      if (error) {
        clients.delete(client);
        try { client.terminate(); } catch {}
      }
    });
    return true;
  } catch {
    clients.delete(client);
    try { client.terminate(); } catch {}
    return false;
  }
}

function emit(type, data = {}) {
  const packet = JSON.stringify({ type, ...data, at: new Date().toISOString() });
  for (const client of clients) safeSend(client, packet);
}

function record(level, message) {
  const entry = { level, message, time: new Date().toLocaleTimeString(), at: new Date().toISOString() };
  log.unshift(entry);
  if (log.length > MAX_LOG) log.length = MAX_LOG;
  emit('log', { entry });
  console.log('[' + entry.time + '] ' + level.toUpperCase() + ': ' + message);
}

function state() {
  const lastProbeTime = lastSuccessfulProbeAt ? Date.parse(lastSuccessfulProbeAt) : 0;
  const lastProbeAgeMs = lastProbeTime ? Math.max(0, Date.now() - lastProbeTime) : null;
  const probeHealth = !slConnected
    ? 'disconnected'
    : (lastProbeAgeMs === null
      ? 'awaiting-first-probe'
      : (lastProbeAgeMs <= (STREAM_PROBE_MS * 2 + 10000) ? 'healthy' : 'delayed'));
  return {
    connected: slConnected,
    pendingStreamlabsRequests: pending.size,
    maxPendingStreamlabsRequests: MAX_PENDING_RPC_REQUESTS,
    streamlabsRpcMetrics: { ...rpcMetrics },
    streamProbeHealth: probeHealth,
    lastSuccessfulProbeAgeSeconds: lastProbeAgeMs === null ? null : Math.floor(lastProbeAgeMs / 1000),
    companionUptimeSeconds: Math.floor(process.uptime()),
    connectedDashboardClients: clients.size,
    performanceMode: PERFORMANCE_MODE,
    companionProcessPriority: priorityMode,
    backgroundIntervalsMs: { clientHeartbeat: CLIENT_HEARTBEAT_MS, statusHeartbeat: STATUS_HEARTBEAT_MS, streamProbe: STREAM_PROBE_MS },
    runtime: {
      nodeVersion: process.version,
      platform: process.platform,
      memoryUsedMb: Math.round(process.memoryUsage().heapUsed / 1024 / 1024),
      memoryTotalMb: Math.round(process.memoryUsage().heapTotal / 1024 / 1024),
      processRssMb: Math.round(process.memoryUsage().rss / 1024 / 1024),
      systemFreeMemoryMb: Math.round(os.freemem() / 1024 / 1024),
      systemTotalMemoryMb: Math.round(os.totalmem() / 1024 / 1024),
      processUptimeSeconds: Math.floor(process.uptime())
    },
    reconnectAttempt,
    reconnectEnabled,
    lastSceneSyncAt: lastSceneSyncAt || null,
    streamlabsConnectedAt: streamlabsConnectedAt || null,
    lastSuccessfulProbeAt: lastSuccessfulProbeAt || null,
    consecutiveProbeFailures,
    streamProbeFailureThreshold: STREAM_PROBE_FAILURE_THRESHOLD,
    lastStreamlabsError,
    sceneChangeInProgress,
    lastManualSceneChangeAt: lastManualSceneCommandAt ? new Date(lastManualSceneCommandAt).toISOString() : null,
    manualSceneCooldownMs: MANUAL_SCENE_COOLDOWN_MS,
    manualOnly: true,
    automationEnabled: false,
    virtualCameraRequired: false,
    streamStatus,
    scenes: scenes.map(scene => scene.name),
    currentScene,
    sceneCount: scenes.length,
    streamlabsPort: slPort,
    log: log.slice(0, 40)
  };
}

function sendState() {
  emit('state', state());
}

function rpc(resource, method, ...args) {
  return new Promise((resolve, reject) => {
    if (!slSocket || (!slConnected && method !== 'auth')) {
      rpcMetrics.rejected += 1;
      reject(new Error('Streamlabs Desktop is not connected.'));
      return;
    }
    if (pending.size >= MAX_PENDING_RPC_REQUESTS) {
      rpcMetrics.rejected += 1;
      reject(new Error('Streamlabs request limit reached. Wait for existing requests to finish before trying again.'));
      return;
    }
    const id = rpcId++;
    const timeout = setTimeout(() => {
      pending.delete(id);
      rpcMetrics.timedOut += 1;
      reject(new Error('Streamlabs request timed out: ' + method));
    }, 8000);
    pending.set(id, { resolve, reject, timeout });
    rpcMetrics.sent += 1;
    try {
      slSocket.send(JSON.stringify({
        jsonrpc: '2.0',
        id,
        method,
        params: { resource, args }
      }));
    } catch (error) {
      clearTimeout(timeout);
      pending.delete(id);
      rpcMetrics.sendErrors += 1;
      reject(error);
    }
  });
}

function rejectPendingRequests(reason = 'Streamlabs connection closed.') {
  for (const [id, request] of pending) {
    clearTimeout(request.timeout);
    pending.delete(id);
    rpcMetrics.interrupted += 1;
    request.reject(new Error(reason));
  }
}

function closeStreamlabsConnection() {
  slConnected = false;
  streamlabsConnectedAt = null;
  lastSuccessfulProbeAt = null;
  lastSceneSyncAt = null;
  consecutiveProbeFailures = 0;
  lastStreamlabsError = '';
  streamStatus = 'unknown';
  scenes = [];
  currentScene = '';
  rejectPendingRequests();
  const socket = slSocket;
  slSocket = null;
  try { socket?.close(); } catch {}
  sendState();
}

function scheduleReconnect() {
  if (!reconnectEnabled || !token || reconnectTimer) return;
  const delay = Math.min(30000, 2000 * Math.pow(2, Math.min(reconnectAttempt, 4)));
  reconnectAttempt += 1;
  record('warning', 'Streamlabs reconnect retry in ' + Math.round(delay / 1000) +
    ' seconds. No scenes or broadcast actions will be triggered automatically.');
  reconnectTimer = setTimeout(async () => {
    reconnectTimer = null;
    if (!reconnectEnabled || !token) return;
    try {
      await connectStreamlabs(token, slPort, true);
      reconnectAttempt = 0;
      record('success', 'Streamlabs connection restored. Verify the active scene and platform streams manually.');
    } catch (error) {
      record('error', 'Streamlabs reconnect failed: ' + error.message);
      scheduleReconnect();
    }
  }, delay);
}

async function subscribeToEvents() {
  try {
    await rpc('ScenesService', 'sceneSwitched');
    record('success', 'Subscribed to Streamlabs scene-change events.');
  } catch (error) {
    record('warning', 'Scene event subscription unavailable: ' + error.message);
  }
  try {
    await rpc('StreamingService', 'streamingStatusChange');
    record('success', 'Subscribed to Streamlabs broadcast status events.');
  } catch (error) {
    record('warning', 'Broadcast status events unavailable: ' + error.message);
  }
}

async function connectStreamlabs(nextToken, nextPort = DEFAULT_STREAMLABS_PORT, isRetry = false) {
  if (connectInProgress) throw new Error('A Streamlabs connection attempt is already in progress.');
  if (shuttingDown) throw new Error('The companion is shutting down.');
  connectInProgress = true;
  try {
  const now = Date.now();
  if (now - lastConnectAt < CONNECT_COOLDOWN_MS) {
    throw new Error('Please wait a few seconds before trying another Streamlabs connection.');
  }
  lastConnectAt = now;
  if (typeof nextToken !== 'string' || nextToken.trim().length < 8) {
    throw new Error('Enter the Remote Control API token from Streamlabs Desktop.');
  }
  const parsedPort = Number(nextPort);
  if (!Number.isInteger(parsedPort) || parsedPort < 1 || parsedPort > 65535) {
    throw new Error('Enter a valid Streamlabs Remote Control port.');
  }

  if (reconnectTimer) {
    clearTimeout(reconnectTimer);
    reconnectTimer = null;
  }

  intentionalClose = true;
  closeStreamlabsConnection();
  intentionalClose = false;

  token = nextToken.trim();
  slPort = parsedPort;
  reconnectEnabled = true;
  record('info', (isRetry ? 'Retrying' : 'Connecting') + ' to Streamlabs Desktop at 127.0.0.1:' + slPort + '/api.');

  await new Promise((resolve, reject) => {
    const socket = new SockJS('http://' + HOST + ':' + slPort + '/api');
    slSocket = socket;
    let settled = false;
    let authTimer = null;

    const fail = error => {
      if (settled) return;
      settled = true;
      if (authTimer) clearTimeout(authTimer);
      closeStreamlabsConnection();
      reject(error instanceof Error ? error : new Error(String(error || 'Connection failed.')));
    };

    authTimer = setTimeout(() => {
      fail(new Error('Streamlabs connection timed out. Check Remote Control and port ' + slPort + '.'));
    }, 12000);

    socket.onopen = async () => {
      try {
        await rpc('TcpServerService', 'auth', token);
        slConnected = true;
        const sceneList = await rpc('ScenesService', 'getScenes');
        scenes = Array.isArray(sceneList) ? sceneList : [];
        slConnected = true;
        streamlabsConnectedAt = new Date().toISOString();
        lastSuccessfulProbeAt = streamlabsConnectedAt;
        consecutiveProbeFailures = 0;
        lastStreamlabsError = '';
        try {
          const activeId = await rpc('ScenesService', 'activeSceneId');
          currentScene = scenes.find(scene => scene.id === activeId)?.name || '';
      lastSceneSyncAt = new Date().toISOString();
        } catch (error) {
          record('warning', 'Connected, but the active scene could not be read: ' + error.message);
        }
        clearTimeout(authTimer);
        settled = true;
        await subscribeToEvents();
        record('success', 'Authenticated with Streamlabs. ' + scenes.length + ' scenes available for manual selection.');
        sendState();
        resolve();
      } catch (error) {
        clearTimeout(authTimer);
        fail(error);
      }
    };

    socket.onmessage = event => {
      let message;
      try { message = JSON.parse(event.data); } catch { return; }

      if (message.id && pending.has(message.id)) {
        const request = pending.get(message.id);
        pending.delete(message.id);
        clearTimeout(request.timeout);
        if (message.error) {
          rpcMetrics.remoteErrors += 1;
          request.reject(new Error(message.error.message || JSON.stringify(message.error)));
        } else {
          rpcMetrics.succeeded += 1;
          request.resolve(message.result);
        }
      }

      const result = message.result;
      if (result?._type !== 'EVENT') return;

      if (result.resourceId === 'ScenesService.sceneSwitched') {
        currentScene = result.data?.name || '';
        lastSceneSyncAt = new Date().toISOString();
        record('info', 'Active Streamlabs scene: ' + (currentScene || 'not reported') + '.');
        sendState();
      }

      if (result.resourceId === 'StreamingService.streamingStatusChange') {
        const raw = typeof result.data === 'string'
          ? result.data
          : (result.data?.status || result.data?.streamingStatus || result.data?.state || '');
        const value = String(raw).toLowerCase();
        streamStatus = /live|streaming|started/.test(value)
          ? 'live'
          : (/offline|stopped|ended/.test(value) ? 'offline' : 'unknown');
        record(streamStatus === 'live' ? 'success' : 'info',
          'Streamlabs broadcast status: ' + streamStatus.toUpperCase() + '.');
        sendState();
      }
    };

    socket.onerror = () => {
      if (!settled) fail(new Error('Could not connect. Confirm Streamlabs Desktop Remote Control is enabled.'));
    };

    socket.onclose = () => {
      // A late close event from a replaced socket must not clear a newer connection.
      if (slSocket !== socket) return;
      const wasConnected = slConnected;
      rejectPendingRequests('Streamlabs socket closed before the request completed.');
      if (slSocket === socket) slSocket = null;
      slConnected = false;
      streamlabsConnectedAt = null;
      lastSuccessfulProbeAt = null;
      lastSceneSyncAt = null;
      consecutiveProbeFailures = 0;
      lastStreamlabsError = '';
      streamStatus = 'unknown';
      scenes = [];
      currentScene = '';
      sendState();
      if (wasConnected) {
        record('warning', 'Streamlabs connection lost. The companion will reconnect, but will not change scenes or start/stop streams.');
        scheduleReconnect();
      } else if (!settled && !intentionalClose) {
        fail(new Error('Streamlabs connection closed before authentication completed.'));
      }
    };
  });

  return state();
  } finally {
    connectInProgress = false;
  }
}

async function switchScene(sceneName) {
  if (!slConnected) throw new Error('Connect to Streamlabs Desktop first.');
  if (sceneChangeInProgress) throw new Error('A manual scene change is already being processed. Wait for it to finish.');
  if (typeof sceneName !== 'string' || !sceneName.trim()) throw new Error('Choose a scene from the Streamlabs scene list.');
  const scene = scenes.find(item => item.name === sceneName.trim());
  if (!scene) throw new Error('Scene not found in Streamlabs: ' + sceneName);
  const now = Date.now();
  const remaining = MANUAL_SCENE_COOLDOWN_MS - (now - lastManualSceneCommandAt);
  if (remaining > 0) throw new Error('Please wait ' + (remaining / 1000).toFixed(1) + ' seconds before another scene change.');
  lastManualSceneCommandAt = now;
  sceneChangeInProgress = true;
  sendState();
  try {
    await rpc('ScenesService', 'makeSceneActive', scene.id);
    currentScene = scene.name;
    lastSceneSyncAt = new Date().toISOString();
    record('success', 'MANUAL SCENE CHANGE: ' + scene.name);
    return scene.name;
  } finally {
    sceneChangeInProgress = false;
    sendState();
  }
}

async function handle(client, message) {
  const reply = (type, data = {}) => {
    safeSend(client, JSON.stringify({ type, ...data, at: new Date().toISOString() }));
  };

  try {
    if (!message || typeof message !== 'object' || typeof message.type !== 'string') {
      throw new Error('Invalid companion command.');
    }

    switch (message.type) {
      case 'hello':
      case 'status':
        reply('state', state());
        return;

      case 'connect':
        await connectStreamlabs(message.token, message.port || DEFAULT_STREAMLABS_PORT);
        reply('connected', state());
        return;

      case 'disconnect':
        reconnectEnabled = false;
        if (reconnectTimer) clearTimeout(reconnectTimer);
        reconnectTimer = null;
        reconnectAttempt = 0;
        intentionalClose = true;
        closeStreamlabsConnection();
        intentionalClose = false;
        token = '';
        record('warning', 'Streamlabs disconnected manually. Automatic reconnect is disabled until the operator connects again.');
        reply('state', state());
        return;

      case 'switch': {
        const scene = await switchScene(String(message.scene || ''));
        reply('switched', { scene });
        return;
      }

      case 'restore': {
        const scene = await switchScene(String(message.scene || message.mainScene || 'Main Program'));
        record('success', 'Main program scene restored manually.');
        reply('restored', { scene });
        return;
      }

      case 'schedule':
      case 'arm':
      case 'disarm':
      case 'emergency':
      case 'cue':
      case 'startStream':
      case 'stopStream':
      case 'startRecording':
      case 'stopRecording':
        throw new Error('This companion is manual-only. Scheduled cues, automatic scene changes, and stream/recording start-stop commands are not supported.');

      default:
        throw new Error('Unsupported companion command: ' + message.type);
    }
  } catch (error) {
    reply('error', { message: error.message || 'Companion command failed.' });
    record('error', error.message || 'Companion command failed.');
  }
}

const server = http.createServer((request, response) => {
  const origin = request.headers.origin || '';
  const allowed = !origin || ALLOWED_ORIGINS.has(origin);
  response.setHeader('x-content-type-options', 'nosniff');
  response.setHeader('referrer-policy', 'no-referrer');
  response.setHeader('x-frame-options', 'DENY');

  if (request.url === '/health') {
    if (!allowed) {
      response.writeHead(403, { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' });
      response.end(JSON.stringify({ ok: false, error: 'Origin not allowed' }));
      return;
    }

    const cors = {
      'access-control-allow-origin': origin || '*',
      'access-control-allow-methods': 'GET, OPTIONS',
      'access-control-allow-headers': 'content-type',
      'access-control-allow-private-network': 'true',
      'vary': 'Origin',
      'content-type': 'application/json; charset=utf-8',
      'cache-control': 'no-store'
    };

    if (request.method === 'OPTIONS') {
      response.writeHead(204, cors);
      response.end();
      return;
    }
    if (request.method !== 'GET') {
      response.writeHead(405, cors);
      response.end(JSON.stringify({ ok: false, error: 'Method not allowed' }));
      return;
    }

    response.writeHead(200, cors);
    response.end(JSON.stringify({
      ok: true,
      app: 'Tacoma Nights Streamlabs Companion',
      host: HOST,
      port: PORT,
      websocket: 'ws://' + HOST + ':' + PORT,
      ...state()
    }));
    return;
  }

  response.writeHead(404, { 'content-type': 'text/plain; charset=utf-8', 'cache-control': 'no-store' });
  response.end('Not found. Use GET /health for companion status.');
});


// Bound idle/request handling so abandoned local connections cannot accumulate indefinitely.
server.headersTimeout = 5000;
server.requestTimeout = 10000;
server.keepAliveTimeout = 5000;
server.maxConnections = 16;

const webSocketServer = new WebSocketServer({
  server,
  maxPayload: MAX_MESSAGE_BYTES,
  perMessageDeflate: false,
  verifyClient: (info, done) => {
    const origin = info?.origin || '';
    if (!origin || ALLOWED_ORIGINS.has(origin)) return done(true);
    record('warning', 'Rejected local WebSocket connection from origin: ' + origin);
    return done(false, 403, 'Origin not allowed');
  }
});

webSocketServer.on('connection', client => {
  if (clients.size >= MAX_CLIENTS) {
    client.close(1013, 'Dashboard client limit reached');
    return;
  }
  client.isAlive = true;
  client.commandTimes = [];
  clients.add(client);
  client.on('pong', () => { client.isAlive = true; });
  client.on('message', raw => {
    const now = Date.now();
    client.commandTimes = client.commandTimes.filter(time => now - time < COMMAND_WINDOW_MS);
    if (client.commandTimes.length >= MAX_COMMANDS_PER_WINDOW) {
      safeSend(client, JSON.stringify({ type: 'error', message: 'Command rate limit reached. Wait one minute and try again.' }));
      return;
    }
    client.commandTimes.push(now);
    if (client.commandBusy) {
      safeSend(client, JSON.stringify({ type: 'error', message: 'A previous command is still processing. Wait for its response before sending another.' }));
      return;
    }
    let message;
    try {
      message = JSON.parse(raw.toString());
    } catch {
      safeSend(client, JSON.stringify({ type: 'error', message: 'Invalid JSON message.' }));
      return;
    }
    client.commandBusy = true;
    void handle(client, message).finally(() => { client.commandBusy = false; });
  });
  client.on('close', () => clients.delete(client));
  client.on('error', error => {
    clients.delete(client);
    record('warning', 'Dashboard WebSocket client error: ' + (error?.message || 'Unknown socket error') + '. The affected dashboard connection was removed.');
    try { client.terminate(); } catch {}
  });
  safeSend(client, JSON.stringify({ type: 'state', ...state() }));
});

webSocketServer.on('error', error => {
  record('error', 'Dashboard WebSocket server error: ' + (error?.message || 'Unknown server error'));
});

server.on('error', error => {
  const detail = error.code === 'EADDRINUSE'
    ? 'Port ' + PORT + ' is already in use. Close the other companion instance or choose a different COMPANION_PORT.'
    : error.message;
  console.error('TACOMA NIGHTS COMPANION STARTUP ERROR: ' + detail);
  process.exit(1);
});

server.listen(PORT, HOST, () => {
  console.log(
    '\nTACOMA NIGHTS · STREAMLABS COMPANION\n' +
    'Manual-only local control: ws://' + HOST + ':' + PORT + '\n' +
    'Health check: http://' + HOST + ':' + PORT + '/health\n' +
    'Performance mode: ' + PERFORMANCE_MODE.toUpperCase() + '. Companion priority: ' + priorityMode + '.\n' +
    'No cue scheduler, virtual camera, or automatic scene changes.\n' +
    'Keep this window open during the broadcast. Press Ctrl+C to stop.\n'
  );
});

// Keep dashboard clients alive and detect stale browser connections.
const clientHeartbeat = setInterval(() => {
  for (const client of clients) {
    if (client.isAlive === false) {
      clients.delete(client);
      try { client.terminate(); } catch {}
      continue;
    }
    client.isAlive = false;
    try {
      client.ping();
    } catch {
      clients.delete(client);
      try { client.terminate(); } catch {}
    }
  }
}, CLIENT_HEARTBEAT_MS);

// Keep the dashboard informed while connected; this does not control the broadcast.
const statusHeartbeat = setInterval(() => {
  if (slConnected) sendState();
}, STATUS_HEARTBEAT_MS);

// Check the active scene periodically to detect a half-open Streamlabs connection.
const streamProbe = setInterval(async () => {
  if (!slConnected || streamProbeBusy) return;
  streamProbeBusy = true;
  try {
    const activeId = await rpc('ScenesService', 'activeSceneId');
    lastSuccessfulProbeAt = new Date().toISOString();
    consecutiveProbeFailures = 0;
    lastStreamlabsError = '';
    const activeScene = scenes.find(scene => scene.id === activeId);
    if (activeScene) currentScene = activeScene.name;
    sendState();
  } catch (error) {
    consecutiveProbeFailures += 1;
    lastStreamlabsError = error.message || 'Unknown Streamlabs connection error';
    if (consecutiveProbeFailures < STREAM_PROBE_FAILURE_THRESHOLD) {
      record('warning', 'Streamlabs probe ' + consecutiveProbeFailures + '/' +
        STREAM_PROBE_FAILURE_THRESHOLD + ' failed; keeping the current connection while checking for recovery.');
      sendState();
      return;
    }
    record('error', 'Streamlabs probe failure threshold reached (' +
      STREAM_PROBE_FAILURE_THRESHOLD + '). Reconnecting without changing scenes or broadcast state.');
    const oldSocket = slSocket;
    closeStreamlabsConnection();
    try { oldSocket?.close(); } catch {}
    scheduleReconnect();
  } finally {
    streamProbeBusy = false;
  }
}, STREAM_PROBE_MS);

function shutdown() {
  if (shuttingDown) return;
  shuttingDown = true;
  reconnectEnabled = false;
  if (reconnectTimer) clearTimeout(reconnectTimer);
  reconnectTimer = null;
  clearInterval(statusHeartbeat);
  clearInterval(streamProbe);
  clearInterval(clientHeartbeat);
  intentionalClose = true;
  closeStreamlabsConnection();
  for (const client of clients) {
    try { client.close(1001, 'Companion shutting down'); } catch {}
  }
  webSocketServer.close();
  server.close(() => process.exit(0));
  setTimeout(() => process.exit(0), 1500).unref();
}

process.on('SIGINT', shutdown);
process.on('SIGTERM', shutdown);
if (process.platform === 'win32') {
  process.on('SIGBREAK', shutdown);
}
