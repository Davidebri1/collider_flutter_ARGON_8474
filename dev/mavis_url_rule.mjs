import { readFileSync } from "node:fs";
const captured = JSON.parse(readFileSync("dev/themes_listing_live.json", "utf8"));
const capturedByName = new Map(captured.map((o) => [o.name, o]));
const live = await (await fetch('https://collider-themes.ebridavid.workers.dev/raw')).json();
const liveByUrl = new Map(live.map((o) => [o.url, o]));
const missing = captured.filter((o) => !liveByUrl.has(o.url));
console.log('captured entries whose url the new worker does not produce:', missing.length);
const hosts = {};
for (const o of missing) { const h = o.url.split('/')[2]; hosts[h] = (hosts[h] || 0) + 1; }
console.log('hosts of those urls:', hosts);
for (const o of missing.slice(0, 5)) {
  const same = live.find((l) => l.name === o.name);
  console.log('captured url:', o.url);
  console.log('live url    :', same ? same.url : '(no entry with that name)');
}
const prefixed = missing.filter((o) => o.name.startsWith('free/'));
console.log('of them under free/:', prefixed.length);
const other = missing.filter((o) => !o.name.startsWith('free/'));
console.log('others:', other.length, other.slice(0, 8).map((o) => o.name));
console.log('sample other captured urls:', other.slice(0, 4).map((o) => o.url));
console.log('live has free entries:', live.filter((o) => o.name.startsWith('free/')).length);