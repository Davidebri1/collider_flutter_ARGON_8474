import { readFileSync } from "node:fs";

const captured = JSON.parse(readFileSync("dev/themes_listing_live.json", "utf8"));
const capturedByUrl = new Map(captured.map((o) => [o.url, o]));

async function grab(url) {
  const r = await fetch(url);
  const t = await r.text();
  let j = null; try { j = JSON.parse(t); } catch (e) {}
  return { status: r.status, cc: r.headers.get('cache-control'), list: Array.isArray(j) ? j : null };
}

const cat = await grab('https://collider-themes.ebridavid.workers.dev/');
console.log('catalogue status', cat.status, 'cc', cat.cc, 'entries', cat.list ? cat.list.length : 'n/a');
const raw = await grab('https://collider-themes.ebridavid.workers.dev/raw');
console.log('raw status', raw.status, 'entries', raw.list ? raw.list.length : 'n/a');
if (raw.list) {
  let drift = 0;
  for (const o of raw.list) {
    const c = capturedByUrl.get(o.url);
    if (!c) { drift++; continue; }
    if (c.name !== o.name || c.kind !== o.kind || c.size !== o.size || JSON.stringify(c.tags || []) !== JSON.stringify(o.tags || [])) drift++;
  }
  console.log('raw vs captured: entries', raw.list.length, 'vs', captured.length, 'drift', drift);
}
if (cat.list) {
  const wall = cat.list.filter((o) => /^\d{3}\s+.*\.(mp4|jpg)$/.test(o.name));
  const nums = new Set(wall.map((o) => o.name.slice(0, 3)));
  console.log('catalogue themes:', nums.size, 'wallpaper entries:', wall.length, 'versioned names:', cat.list.filter((o) => /\(v\d+\)/.test(o.name)).length);
  console.log('sample:', JSON.stringify(cat.list[0]));
  console.log('songs:', cat.list.filter((o) => o.name.endsWith('.m4a')).length, 'free:', cat.list.filter((o) => o.name.startsWith('free/')).length, 'tagged wallpapers:', wall.filter((o) => o.tags.length).length);
}
const pages = await grab('https://collider-8474.pages.dev/api/themes');
console.log('live app source status', pages.status, 'entries', pages.list ? pages.list.length : 'n/a');
if (pages.list) {
  const wall = pages.list.filter((o) => /^\d{3}\s+.*\.(mp4|jpg)$/.test(o.name));
  const nums = new Set(wall.map((o) => o.name.slice(0, 3)));
  console.log('live app sees themes:', nums.size, 'entries', pages.list.length, 'versioned names:', pages.list.filter((o) => /\(v\d+\)/.test(o.name)).length);
  console.log('live sample:', JSON.stringify(pages.list[0]));
}