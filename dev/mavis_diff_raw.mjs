import { readFileSync } from "node:fs";
const captured = JSON.parse(readFileSync("dev/themes_listing_live.json", "utf8"));
const byUrl = new Map(captured.map((o) => [o.url, o]));
const live = await (await fetch('https://collider-themes.ebridavid.workers.dev/raw')).json();
const kinds = {};
const samples = [];
let missing = 0;
for (const o of live) {
  const c = byUrl.get(o.url);
  if (!c) { missing++; if (samples.length < 6) samples.push({ case: 'missing in captured', live: o }); continue; }
  const diff = [];
  if (c.name !== o.name) diff.push('name');
  if (c.kind !== o.kind) diff.push('kind');
  if (c.size !== o.size) diff.push('size');
  if (JSON.stringify(c.tags || []) !== JSON.stringify(o.tags || [])) diff.push('tags');
  if (diff.length) {
    const key = diff.join('+');
    kinds[key] = (kinds[key] || 0) + 1;
    if (samples.length < 6) samples.push({ case: key, captured: c, live: o });
  }
}
console.log('live entries', live.length, 'captured', captured.length, 'missing', missing);
console.log('drift by field:', kinds);
for (const s of samples) console.log(JSON.stringify(s));