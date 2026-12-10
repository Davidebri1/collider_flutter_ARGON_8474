#!/usr/bin/env node
// mavis_device_tester.mjs
// Serves any Flutter web build inside a phone-sized test view with a live
// console / error feed and direct access to any screen.
//
//   node mavis_device_tester.mjs <flutter-project-or-web-dir> [options]
//
// The app under test is served from this machine only. Nothing is published,
// no tunnel is opened, and no credential file is read or written.
//
// Options:
//   --port <n>        port for the tester page            (default 8123)
//   --device <w>x<h>  first device size                    (default 405x874)
//   --screen <path>   open the app at this route on start  (e.g. ?drawer=market)
//   --slot <n>=<dir>  add another build as a slot (repeatable)
//   --sweep <dir>     add every build found under <dir>
//   --build           build the target for the web if it has no build/web
//   --no-open         do not open a browser window
//   --shots <dir>     where saved screenshots go   (default F:\mavis-device-tester\shots)
//   --stop            stop a tester left running on this port

import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import url from 'node:url';
import { spawn, execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const WORK = 'F:\\mavis-device-tester';

const MIME = {
  '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8', '.json': 'application/json; charset=utf-8',
  '.map': 'application/json; charset=utf-8', '.css': 'text/css; charset=utf-8',
  '.wasm': 'application/wasm', '.png': 'image/png', '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg', '.gif': 'image/gif', '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon', '.webp': 'image/webp', '.ttf': 'font/ttf',
  '.otf': 'font/otf', '.woff': 'font/woff', '.woff2': 'font/woff2',
  '.mp4': 'video/mp4', '.webm': 'video/webm', '.mp3': 'audio/mpeg',
  '.wav': 'audio/wav', '.txt': 'text/plain; charset=utf-8', '.csv': 'text/csv',
  '.symbols': 'text/plain', '.bin': 'application/octet-stream', '.cur': 'image/x-icon',
};

const DEVICES = [
  { id: '360x800', label: '360 x 800', name: 'small Android' },
  { id: '375x667', label: '375 x 667', name: 'iPhone SE' },
  { id: '390x844', label: '390 x 844', name: 'iPhone 14' },
  { id: '405x874', label: '405 x 874', name: 'Pixel 8' },
  { id: '414x896', label: '414 x 896', name: 'iPhone Plus' },
  { id: '430x932', label: '430 x 932', name: 'iPhone Pro Max' },
];

const args = process.argv.slice(2);
function opt(name, def = null) {
  const i = args.indexOf(name);
  return i >= 0 && i + 1 < args.length ? args[i + 1] : def;
}
const has = (name) => args.includes(name);

function say(...m) { console.log('[device-tester]', ...m); }
function fail(msg, code = 1) { console.error('[device-tester] ERROR ' + msg); process.exit(code); }

// ---------------------------------------------------------------- arguments
const port = parseInt(opt('--port', '8123'), 10);
const shotsDir = opt('--shots', path.join(WORK, 'shots'));
const deviceArg = opt('--device', '405x874');
const startScreen = opt('--screen', '');
const positional = args.filter((a, i) => !a.startsWith('--') && !(i > 0 && args[i - 1].startsWith('--')));
const target = positional[0];

if (has('--stop')) {
  const pidFile = path.join(WORK, 'tester-' + port + '.pid');
  if (fs.existsSync(pidFile)) {
    const pid = parseInt(fs.readFileSync(pidFile, 'utf8').trim(), 10);
    try { process.kill(pid); say('stopped pid ' + pid); } catch { say('pid ' + pid + ' was not running'); }
    fs.unlinkSync(pidFile);
  } else say('no tester recorded on port ' + port);
  process.exit(0);
}
if (!target) fail('give a Flutter project path or a built web folder.\n  node mavis_device_tester.mjs <path> [--port 8123] [--device 405x874] [--screen ?drawer=market]');

// ---------------------------------------------------------------- target
function isWebDir(d) {
  try {
    return fs.existsSync(path.join(d, 'index.html')) &&
      (fs.existsSync(path.join(d, 'flutter_bootstrap.js')) || fs.existsSync(path.join(d, 'main.dart.js')));
  } catch { return false; }
}
function resolveTarget(t) {
  const abs = path.resolve(t);
  if (!fs.existsSync(abs)) return { error: 'path not found: ' + abs };
  const built = path.join(abs, 'build', 'web');
  if (isWebDir(built)) return { root: built, kind: 'flutter web build', from: abs };
  if (isWebDir(abs)) return { root: abs, kind: 'web output', from: abs };
  return { error: 'no web build under ' + abs + ' (expected build/web/index.html)' };
}

let main = resolveTarget(target);
if (main.error && has('--build')) main = buildForWeb(target);
if (main.error) fail(main.error + '\n  Add --build to build it on F: first (needs about 2 GB there).');

// Build on F: so the C: drive is never filled.
function buildForWeb(srcPath) {
  const abs = path.resolve(srcPath);
  const name = path.basename(abs).replace(/[^A-Za-z0-9._-]/g, '_');
  const dest = path.join(WORK, 'build-src', name);
  const drive = path.parse(dest).root.replace(/[:\\]$/, '');
  const free = freeGB(drive);
  if (free < 3) fail('only ' + free.toFixed(1) + ' GB free on ' + drive + '; a web build needs about 2 GB. Stopping as asked.');
  say('building ' + abs + ' for the web on ' + dest + ' (about 3 minutes)');
  fs.mkdirSync(dest, { recursive: true });
  const excluded = ['.git', 'build', '.dart_tool', 'node_modules', 'artifacts', 'captures', 'android', 'ios', '.gradle'];
  const argsR = [abs, dest, '/E', '/NFL', '/NDL', '/NJH', '/NJS', '/NP'];
  for (const e of excluded) argsR.push('/XD', e);
  try { execFileSync('robocopy', argsR, { stdio: 'ignore' }); } catch { /* robocopy exit codes are not failures */ }
  const env = { ...process.env, TEMP: path.join(WORK, 'tmp'), TMP: path.join(WORK, 'tmp') };
  fs.mkdirSync(env.TEMP, { recursive: true });
  for (const step of [['pub', 'get'], ['build', 'web', '--release']]) {
    say('flutter ' + step.join(' '));
    try {
      execFileSync('flutter', step, { cwd: dest, stdio: 'inherit', env });
    } catch (e) { fail('flutter ' + step.join(' ') + ' failed; nothing was served.'); }
  }
  const out = path.join(dest, 'build', 'web');
  if (!isWebDir(out)) fail('the build produced no web output at ' + out);
  return { root: out, kind: 'fresh web build', from: abs };
}
function freeGB(drive) {
  try {
    const out = execFileSync('wmic', ['logicaldisk', 'get', 'caption,freespace'], { encoding: 'utf8' });
    for (const line of out.split(/\r?\n/)) {
      const p = line.trim().split(/\s+/);
      if (p.length === 2 && p[0].toUpperCase().startsWith(drive.toUpperCase())) return parseInt(p[1], 10) / 1073741824;
    }
  } catch {}
  return 99;
}

// ---------------------------------------------------------------- slots
const apps = [];
let activeAppId = null;
apps.push({ id: 'main', label: path.basename(main.from), root: main.root, note: main.kind });
activeAppId = 'main';
function addSlot(label, dir) {
  const r = resolveTarget(dir);
  if (r.error) { say('slot skipped (' + r.error + ')'); return; }
  const id = 's' + apps.length;
  apps.push({ id, label, root: r.root, note: r.kind });
}
for (const s of args) { /* placeholder, replaced below */ }
const slotArgs = [];
for (let i = 0; i < args.length; i++) if (args[i] === '--slot' && args[i + 1]) slotArgs.push(args[i + 1]);
for (const s of slotArgs) {
  const eq = s.indexOf('=');
  if (eq > 0) addSlot(s.slice(0, eq), s.slice(eq + 1));
  else addSlot(path.basename(path.resolve(s)), s);
}
const sweep = opt('--sweep');
if (sweep && fs.existsSync(sweep)) {
  for (const child of fs.readdirSync(sweep, { withFileTypes: true })) {
    if (!child.isDirectory() || child.name.startsWith('.')) continue;
    addSlot(child.name, path.join(sweep, child.name));
  }
}
const slotsFile = path.join(HERE, 'mavis_device_slots.json');
if (fs.existsSync(slotsFile)) {
  try {
    const list = JSON.parse(fs.readFileSync(slotsFile, 'utf8'));
    for (const s of list) if (s && s.path) addSlot(s.name || path.basename(s.path), s.path);
  } catch (e) { say('slots file unreadable: ' + e.message); }
}

// ---------------------------------------------------------------- log bus
const clients = new Set();
const history = [];
let lastLine = { key: '', at: 0 };
function pushLog(level, text, source) {
  const clean = String(text == null ? '' : text).replace(/\u0000/g, '').slice(0, 4000);
  if (!clean.trim()) return;
  const key = level + '|' + clean;
  const now = Date.now();
  if (key === lastLine.key && now - lastLine.at < 1500) return;  // same line seen from two sources
  lastLine = { key, at: now };
  const entry = { t: new Date().toISOString().slice(11, 19), level, text: clean, source: source || 'app' };
  history.push(entry);
  if (history.length > 500) history.shift();
  const data = 'data: ' + JSON.stringify(entry) + '\n\n';
  for (const c of clients) { try { c.write(data); } catch {} }
}

// ---------------------------------------------------------------- app files
function rewriteHtml(text, basePath) {
  let out = text;
  const baseTag = '<base href="' + basePath + '">';
  if (/<base[^>]*>/i.test(out)) out = out.replace(/<base[^>]*>/i, baseTag);
  else out = out.replace(/<head[^>]*>/i, (m) => m + baseTag);
  const hook = '<script src="/__hook.js"></script>';
  if (!out.includes('/__hook.js')) {
    const at = out.toLowerCase().lastIndexOf('</body>');
    if (at >= 0) out = out.slice(0, at) + hook + out.slice(at);
    else out += hook;
  }
  return out;
}
function serveApp(req, res, app, rel) {
  const clean = decodeURIComponent(rel).replace(/^\/+/, '');
  const file = path.join(app.root, clean);
  if (!path.resolve(file).startsWith(path.resolve(app.root))) return send(res, 403, 'forbidden');
  let target2 = file;
  try {
    if (fs.existsSync(target2) && fs.statSync(target2).isDirectory()) target2 = path.join(target2, 'index.html');
    if (!fs.existsSync(target2)) {
      // single page app: unknown routes fall back to the app shell
      const shell = path.join(app.root, 'index.html');
      if (!fs.existsSync(shell)) return send(res, 404, 'not found: /' + clean);
      target2 = shell;
    }
    const ext = path.extname(target2).toLowerCase();
    if (ext === '.html') {
      const body = rewriteHtml(fs.readFileSync(target2, 'utf8'), '/app/' + app.id + '/');
      res.writeHead(200, { 'Content-Type': MIME['.html'], 'Cache-Control': 'no-store' });
      return res.end(body);
    }
    res.writeHead(200, { 'Content-Type': MIME[ext] || 'application/octet-stream', 'Cache-Control': 'no-store' });
    fs.createReadStream(target2).pipe(res);
  } catch (e) { send(res, 500, 'error: ' + e.message); }
}
function send(res, code, body, type) {
  res.writeHead(code, { 'Content-Type': type || 'text/plain; charset=utf-8', 'Cache-Control': 'no-store' });
  res.end(body);
}

// ---------------------------------------------------------------- server
const harnessHtml = fs.readFileSync(path.join(HERE, 'mavis_device_harness.html'), 'utf8');

const server = http.createServer((req, res) => {
  let p = url.parse(req.url).pathname;
  if (req.method === 'OPTIONS') return send(res, 204, '');

  if (p === '/' || p === '/index.html') {
    res.writeHead(200, { 'Content-Type': MIME['.html'], 'Cache-Control': 'no-store' });
    return res.end(harnessHtml.replace(/__APPS__/g, JSON.stringify(apps)).replace(/__START_SCREEN__/g, JSON.stringify(startScreen)).replace(/__DEVICES__/g, JSON.stringify(DEVICES)).replace(/__DEVICE__/g, JSON.stringify(deviceArg)));
  }
  if (p === '/__hook.js') {
    res.writeHead(200, { 'Content-Type': MIME['.js'], 'Cache-Control': 'no-store' });
    return res.end(HOOK);
  }
  if (p === '/__events') {
    res.writeHead(200, { 'Content-Type': 'text/event-stream', 'Cache-Control': 'no-cache', 'Connection': 'keep-alive' });
    res.write('retry: 1500\n\n');
    for (const e of history) res.write('data: ' + JSON.stringify(e) + '\n\n');
    clients.add(res);
    req.on('close', () => clients.delete(res));
    return;
  }
  if (p === '/__log' && req.method === 'POST') {
    let body = '';
    req.on('data', (c) => { body += c; });
    req.on('end', () => {
      try {
        const j = JSON.parse(body || '{}');
        pushLog(j.level || 'log', j.text || '', j.source || 'app');
      } catch {}
      send(res, 200, 'ok');
    });
    return;
  }
  if (p === '/__shot' && req.method === 'POST') {
    let body = '';
    req.on('data', (c) => { body += c; });
    req.on('end', async () => {
      try {
        const j = JSON.parse(body || '{}');
        const out = await captureShot(j.target || 'app', j.label || 'shot', j.size || null);
        send(res, 200, JSON.stringify(out), MIME['.json']);
      } catch (e) { send(res, 500, JSON.stringify({ error: String(e.message) }), MIME['.json']); }
    });
    return;
  }
  if (p.startsWith('/__shots/')) {
    const f = path.join(shotsDir, path.basename(p));
    if (!fs.existsSync(f)) return send(res, 404, 'no such shot');
    res.writeHead(200, { 'Content-Type': MIME[path.extname(f).toLowerCase()] || 'image/png' });
    return fs.createReadStream(f).pipe(res);
  }
  if (p === '/__active' && req.method === 'POST') {
    let body = '';
    req.on('data', (c) => { body += c; });
    req.on('end', () => {
      try { const id = JSON.parse(body || '{}').id; if (apps.find((a) => a.id === id)) activeAppId = id; } catch {}
      send(res, 200, 'ok');
    });
    return;
  }
  if (p === '/favicon.ico' || p === '/favicon.png') {
    const app = apps.find((a) => a.id === activeAppId) || apps[0];
    const fav = path.join(app.root, 'favicon.png');
    if (fs.existsSync(fav)) {
      res.writeHead(200, { 'Content-Type': 'image/png' });
      return fs.createReadStream(fav).pipe(res);
    }
    return send(res, 404, 'no favicon');
  }
  if (p.startsWith('/api/')) {
    const app = apps.find((a) => a.id === activeAppId) || apps[0];
    return serveApp(req, res, app, p);
  }
  if (p.startsWith('/app/')) {
    const rest = p.slice('/app/'.length);
    const slash = rest.indexOf('/');
    const id = slash < 0 ? rest : rest.slice(0, slash);
    const rel = slash < 0 ? '' : rest.slice(slash + 1);
    const app = apps.find((a) => a.id === id);
    if (!app) return send(res, 404, 'unknown app: ' + id);
    return serveApp(req, res, app, rel);
  }
  return send(res, 404, 'not found: ' + p);
});

const HOOK = `(function () {
  var send = function (level, text) {
    try {
      fetch('/__log', { method: 'POST', headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ level: level, text: String(text), source: 'app' }) });
    } catch (e) {}
  };
  var show = function (v) {
    try { if (v instanceof Error) return v.message || String(v);
      if (typeof v === 'object') { try { return JSON.stringify(v); } catch (e) { return String(v); } }
      return String(v); } catch (e) { return String(v); }
  };
  ['log', 'info', 'warn', 'error', 'debug'].forEach(function (k) {
    var orig = console[k];
    console[k] = function () {
      var parts = [];
      for (var i = 0; i < arguments.length; i++) parts.push(show(arguments[i]));
      send(k === 'debug' ? 'log' : k, parts.join(' '));
      return orig.apply(console, arguments);
    };
  });
  window.addEventListener('error', function (e) {
    if (e && e.target && e.target !== window && e.target.src) { send('warn', 'failed to load ' + e.target.src); return; }
    send('error', (e && e.message ? e.message : 'Error') + (e && e.filename ? '  @ ' + e.filename + ':' + e.lineno : ''));
  }, true);
  window.addEventListener('unhandledrejection', function (e) {
    var r = e && e.reason;
    send('error', 'Unhandled rejection: ' + (r && r.message ? r.message : show(r)));
  });
  send('log', 'app loaded, console hook attached');
})();`;

fs.mkdirSync(shotsDir, { recursive: true });
server.listen(port, '127.0.0.1', () => {
  say('tester page  http://127.0.0.1:' + port + '/');
  say('serving ' + apps.length + ' app(s): ' + apps.map((a) => a.id + '=' + a.label).join(', '));
  fs.writeFileSync(path.join(WORK, 'tester-' + port + '.pid'), String(process.pid));
});

// ---------------------------------------------------------------- browser + CDP
function findChrome() {
  const candidates = [
    'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe',
    'C:\\Program Files (x86)\\Google\\Chrome\\Application\\chrome.exe',
    'C:\\Program Files\\Microsoft\\Edge\\Application\\msedge.exe',
    'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe',
  ];
  for (const c of candidates) if (fs.existsSync(c)) return c;
  return null;
}

let cdp = null;   // { send, close }

async function connectCdp(cdpPort, pageUrl) {
  let info = null;
  for (let i = 0; i < 60; i++) {
    try {
      info = await (await fetch('http://127.0.0.1:' + cdpPort + '/json/version')).json();
      if (info.webSocketDebuggerUrl) break;
    } catch {}
    await new Promise((r) => setTimeout(r, 500));
  }
  if (!info || !info.webSocketDebuggerUrl) throw new Error('no debugger endpoint on port ' + cdpPort);
  const ws = new WebSocket(info.webSocketDebuggerUrl);
  await new Promise((res, rej) => { ws.onopen = res; ws.onerror = rej; });
  let id = 0;
  const pending = new Map();
  const handlers = [];
  ws.onmessage = (ev) => {
    const m = JSON.parse(ev.data);
    if (m.id && pending.has(m.id)) {
      const { res, rej } = pending.get(m.id); pending.delete(m.id);
      if (m.error) rej(new Error(JSON.stringify(m.error))); else res(m.result);
    } else if (m.method) {
      for (const h of handlers) h(m);
    }
  };
  const send = (method, params = {}, sessionId) => new Promise((res, rej) => {
    const mid = ++id;
    pending.set(mid, { res, rej });
    ws.send(JSON.stringify({ id: mid, method, params, ...(sessionId ? { sessionId } : {}) }));
    setTimeout(() => { if (pending.has(mid)) { pending.delete(mid); rej(new Error('timeout ' + method)); } }, 30000);
  });
  const onEvent = (fn) => handlers.push(fn);
  onEvent((m) => {
    if (m.method === 'Runtime.consoleAPICalled') {
      const text = (m.params.args || []).map((a) => a.value ?? a.description ?? a.type).join(' ');
      pushLog(m.params.type === 'warning' ? 'warn' : m.params.type, text, 'cdp');
    } else if (m.method === 'Runtime.exceptionThrown') {
      const d = m.params.exceptionDetails || {};
      pushLog('error', (d.exception && (d.exception.description || d.exception.value)) || d.text || 'Error', 'cdp');
    } else if (m.method === 'Log.entryAdded') {
      const e = m.params.entry || {};
      if (e.source === 'network' || e.level === 'error') pushLog(e.level === 'error' ? 'error' : 'warn', (e.source || '') + ': ' + (e.text || '') + (e.url ? '  ' + e.url : ''), 'cdp');
    } else if (m.method === 'Network.loadingFailed') {
      pushLog('warn', 'request failed: ' + (m.params.errorText || '') + (m.params.type ? ' (' + m.params.type + ')' : ''), 'cdp');
    }
  });
  await send('Target.setAutoAttach', { autoAttach: true, waitForDebuggerOnStart: false, flatten: true });
  const targets = await send('Target.getTargets');
  let pageTarget = (targets.targetInfos || []).find((t) => t.type === 'page' && t.url.indexOf('127.0.0.1:' + port) >= 0)
    || (targets.targetInfos || []).find((t) => t.type === 'page');
  if (!pageTarget) throw new Error('no page target to attach to');
  const attached = await send('Target.attachToTarget', { targetId: pageTarget.targetId, flatten: true });
  const sessionId = attached.sessionId;
  await send('Runtime.enable', {}, sessionId);
  await send('Log.enable', {}, sessionId);
  await send('Network.enable', {}, sessionId);
  await send('Page.enable', {}, sessionId);
  return { send, onEvent, sessionId, close: () => { try { ws.close(); } catch {} } };
}

async function captureShot(kind, label, size) {
  if (!cdp) throw new Error('no debugger connection');
  if (kind !== 'app') {
    const shot = await cdp.send('Page.captureScreenshot', { format: 'png' }, cdp.sessionId);
    const safeH = String(label).replace(/[^A-Za-z0-9._-]/g, '_');
    const fileH = path.join(shotsDir, safeH + '-' + new Date().toISOString().replace(/[:.]/g, '-') + '.png');
    fs.writeFileSync(fileH, Buffer.from(shot.data, 'base64'));
    return { file: fileH, name: path.basename(fileH) };
  }
  const w = (size && size.width) || 405;
  const h = (size && size.height) || 874;
  const url = 'http://127.0.0.1:' + port + '/app/' + (size && size.app ? size.app : 'main') + '/' + ((size && size.path) || '');
  const made = await cdp.send('Target.createTarget', { url: 'about:blank' });
  const at = await cdp.send('Target.attachToTarget', { targetId: made.targetId, flatten: true });
  const sid = at.sessionId;
  await cdp.send('Page.enable', {}, sid);
  await cdp.send('Runtime.enable', {}, sid);
  await cdp.send('Emulation.setDeviceMetricsOverride', { width: w, height: h, deviceScaleFactor: 2, mobile: true }, sid);
  await cdp.send('Page.navigate', { url }, sid);
  await new Promise((r) => setTimeout(r, 9000));
  const shot = await cdp.send('Page.captureScreenshot', { format: 'png', fromSurface: true, captureBeyondViewport: false }, sid);
  try { await cdp.send('Target.closeTarget', { targetId: made.targetId }); } catch {}
  const safe = String(label).replace(/[^A-Za-z0-9._-]/g, '_');
  const file = path.join(shotsDir, safe + '-' + w + 'x' + h + '-' + new Date().toISOString().replace(/[:.]/g, '-') + '.png');
  fs.writeFileSync(file, Buffer.from(shot.data, 'base64'));
  return { file, name: path.basename(file), width: w, height: h };
}

if (!has('--no-open')) {
  const chrome = findChrome();
  if (!chrome) {
    say('no Chrome or Edge found; open http://127.0.0.1:' + port + '/ yourself');
  } else {
    const cdpPort = 9330 + Math.floor(Math.random() * 300);
    const profile = path.join(WORK, 'profile-' + Date.now());
    fs.mkdirSync(profile, { recursive: true });
    const child = spawn(chrome, [
      '--remote-debugging-port=' + cdpPort,
      '--user-data-dir=' + profile,
      '--no-first-run', '--no-default-browser-check', '--disable-session-crashed-bubble',
      '--window-size=1280,940', '--force-device-scale-factor=1',
      '--disable-features=Translate,MediaRouter', '--hide-scrollbars', '--mute-audio',
      'http://127.0.0.1:' + port + '/',
    ], { stdio: 'ignore', detached: false });
    say('browser launched (debugger port ' + cdpPort + ')');
    connectCdp(cdpPort, 'http://127.0.0.1:' + port + '/')
      .then((c) => { cdp = c; say('debugger attached, console feed is live'); })
      .catch((e) => say('debugger not attached (' + e.message + '); the in-page hook still reports the console'));
    const stop = () => { try { child.kill(); } catch {} try { if (cdp) cdp.close(); } catch {} try { fs.unlinkSync(path.join(WORK, 'tester-' + port + '.pid')); } catch {} process.exit(0); };
    process.on('SIGINT', stop);
    process.on('SIGTERM', stop);
  }
}
