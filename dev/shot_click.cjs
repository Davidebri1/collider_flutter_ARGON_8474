// Capture a page, then press one point on it, then capture again.
//   node dev/shot_click.cjs <url> <out.png> <x> <y> [w] [h] [settleMs] [afterMs]
//
// The app draws to a canvas, so a press is a real mouse event at those coordinates.
const { spawn } = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');

const CHROME = process.env.CHROME || 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe';
const PORT = Number(process.env.CDP_PORT || 9345);

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function getJson(url, tries = 60) {
  for (let i = 0; i < tries; i++) {
    try {
      const res = await fetch(url);
      if (res.ok) return await res.json();
    } catch (_) { /* chrome not up yet */ }
    await sleep(250);
  }
  throw new Error('devtools endpoint never came up: ' + url);
}

function connect(wsUrl) {
  return new Promise((resolve, reject) => {
    const ws = new WebSocket(wsUrl);
    let id = 0;
    const pending = new Map();
    ws.onmessage = (ev) => {
      const msg = JSON.parse(ev.data);
      if (msg.id && pending.has(msg.id)) {
        const { resolve: ok, reject: no } = pending.get(msg.id);
        pending.delete(msg.id);
        msg.error ? no(new Error(JSON.stringify(msg.error))) : ok(msg.result);
      }
    };
    ws.onerror = (e) => reject(new Error('websocket error: ' + e.message));
    ws.onopen = () => resolve({
      send(method, params = {}) {
        const mid = ++id;
        return new Promise((ok, no) => {
          pending.set(mid, { resolve: ok, reject: no });
          ws.send(JSON.stringify({ id: mid, method, params }));
        });
      },
      close() { ws.close(); },
    });
  });
}

async function main() {
  const [url, out, x = '0', y = '0', w = '405', h = '720', settle = '22000', after = '6000'] = process.argv.slice(2);
  if (!url || !out) {
    console.error('usage: node dev/shot_click.cjs <url> <out.png> <x> <y> [w] [h] [settleMs] [afterMs]');
    process.exit(1);
  }
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'collider-click-'));
  const chrome = spawn(CHROME, [
    '--headless=new', '--disable-gpu', '--enable-unsafe-swiftshader', '--hide-scrollbars',
    '--no-first-run', '--remote-debugging-port=' + PORT, '--user-data-dir=' + profile, 'about:blank',
  ], { stdio: 'ignore' });

  let client;
  const shoot = async (file) => {
    const shot = await client.send('Page.captureScreenshot', { format: 'png', captureBeyondViewport: false });
    fs.writeFileSync(file, Buffer.from(shot.data, 'base64'));
  };
  try {
    const targets = await getJson('http://127.0.0.1:' + PORT + '/json/list');
    const page = targets.find((t) => t.type === 'page');
    client = await connect(page.webSocketDebuggerUrl);
    await client.send('Page.enable');
    await client.send('Emulation.setDeviceMetricsOverride', {
      width: Number(w), height: Number(h), deviceScaleFactor: 1, mobile: true,
      screenWidth: Number(w), screenHeight: Number(h),
    });
    await client.send('Page.navigate', { url });
    await sleep(Number(settle));
    await shoot(out);
    console.log('saved ' + out);

    const px = Number(x), py = Number(y);
    await client.send('Input.dispatchMouseEvent', { type: 'mouseMoved', x: px, y: py });
    await client.send('Input.dispatchMouseEvent', { type: 'mousePressed', x: px, y: py, button: 'left', clickCount: 1 });
    await sleep(80);
    await client.send('Input.dispatchMouseEvent', { type: 'mouseReleased', x: px, y: py, button: 'left', clickCount: 1 });
    console.log('pressed ' + px + ',' + py);
    await sleep(Number(after));
    const after2 = out.replace(/\.png$/, '_after.png');
    await shoot(after2);
    console.log('saved ' + after2);

    const console2 = await client.send('Runtime.evaluate', {
      expression: 'JSON.stringify({w: innerWidth, h: innerHeight, href: location.href})',
      returnByValue: true,
    });
    console.log('page ' + console2.result.value);
  } finally {
    if (client) client.close();
    chrome.kill();
    await sleep(400);
    try { fs.rmSync(profile, { recursive: true, force: true, maxRetries: 3 }); } catch (_) { /* chrome may hold it */ }
  }
}

main().catch((e) => { console.error(e); process.exit(1); });
