// Capture a page at an exact viewport size.
//   node dev/shot.cjs <url> <out.png> [width] [height] [settleMs]
//
// Chrome's headless window cannot be narrower than ~505px, so a plain
// `--window-size=405,720 --screenshot` captures a crop of a wider page.
// This drives the DevTools protocol instead and pins the real viewport.
const { spawn } = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');

const CHROME = process.env.CHROME || 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe';
const PORT = Number(process.env.CDP_PORT || 9333);

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function getJson(url, tries = 60) {
  for (let i = 0; i < tries; i++) {
    try {
      const res = await fetch(url);
      if (res.ok) return await res.json();
    } catch (_) { /* chrome not up yet */ }
    await sleep(250);
  }
  throw new Error(`devtools endpoint never came up: ${url}`);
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
  const [url, out, w = '405', h = '720', settle = '22000', scroll = '0'] = process.argv.slice(2);
  if (!url || !out) {
    console.error('usage: node dev/shot.cjs <url> <out.png> [w] [h] [settleMs]');
    process.exit(1);
  }
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'collider-shot-'));
  const chrome = spawn(CHROME, [
    '--headless=new',
    '--disable-gpu',
    '--enable-unsafe-swiftshader',
    '--hide-scrollbars',
    '--no-first-run',
    `--remote-debugging-port=${PORT}`,
    `--user-data-dir=${profile}`,
    'about:blank',
  ], { stdio: 'ignore' });

  let client;
  try {
    const targets = await getJson(`http://127.0.0.1:${PORT}/json/list`);
    const page = targets.find((t) => t.type === 'page');
    client = await connect(page.webSocketDebuggerUrl);
    await client.send('Page.enable');
    await client.send('Emulation.setDeviceMetricsOverride', {
      width: Number(w),
      height: Number(h),
      deviceScaleFactor: 1,
      mobile: true,
      screenWidth: Number(w),
      screenHeight: Number(h),
    });
    await client.send('Page.navigate', { url });
    await sleep(Number(settle));
    if (Number(scroll) !== 0) {
      // Wheel over the middle of the screen, to reach the top of a conversation.
      await client.send('Input.dispatchMouseEvent', {
        type: 'mouseWheel', x: Number(w) / 2, y: Number(h) / 2,
        deltaX: 0, deltaY: Number(scroll),
      });
      await sleep(1200);
    }
    const shot = await client.send('Page.captureScreenshot', { format: 'png', captureBeyondViewport: false });
    fs.writeFileSync(out, Buffer.from(shot.data, 'base64'));
    const size = await client.send('Runtime.evaluate', {
      expression: 'JSON.stringify({w: innerWidth, h: innerHeight, dpr: devicePixelRatio})',
      returnByValue: true,
    });
    console.log(`saved ${out} viewport=${size.result.value}`);
  } finally {
    if (client) client.close();
    chrome.kill();
    await sleep(400);
    try {
      fs.rmSync(profile, { recursive: true, force: true, maxRetries: 3 });
    } catch (_) { /* chrome may still hold the profile open */ }
  }
}

main().catch((e) => { console.error(e); process.exit(1); });
