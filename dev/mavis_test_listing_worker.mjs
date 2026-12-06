import { readFileSync } from "node:fs";
import { buildListing, stripVersion, splitName } from "./cf_themes/src/index.js";

const raw = JSON.parse(readFileSync("dev/themes_listing_live.json", "utf8"));
const out = buildListing(raw);
console.log("bucket objects:", raw.length, "-> catalogue entries:", out.length);

const byUrl = new Map(raw.map((o) => [o.url, o]));
let bad = 0;
for (const k of out) {
  const src = byUrl.get(k.url);
  if (!src) { console.log("NO SOURCE", k.name); bad++; continue; }
  if (src.kind !== k.kind || src.size !== k.size) { console.log("FIELD DRIFT", k.name); bad++; }
  if (stripVersion(src.name) !== k.name) { console.log("NAME DRIFT", k.name, stripVersion(src.name)); bad++; }
}
console.log("field/name drift:", bad);

const parts = out.map((o) => splitName(o.name));
const nums = new Set(parts.map((p) => p.num));
console.log("themes:", nums.size);
console.log("entries per theme:", JSON.stringify([...nums].map((n) => out.filter((o) => splitName(o.name).num === n).length).reduce((a, c) => { a[c] = (a[c] || 0) + 1; return a; }, {})));
console.log("mp4:", out.filter((o) => o.name.endsWith('.mp4')).length, "jpg:", out.filter((o) => o.name.endsWith('.jpg')).length, "m4a:", out.filter((o) => o.name.endsWith('.m4a')).length);
console.log("names carrying a version:", out.filter((o) => /\(v\d+\)/.test(o.name)).length);
console.log("unnumbered entries:", out.filter((o) => !splitName(o.name)).length);
const wall = out.filter((o) => o.name.endsWith('.mp4'));
console.log("one video per theme:", new Set(wall.map((o) => splitName(o.name).num)).size === nums.size);
console.log("stale resolution tags:", out.filter((o) => o.tags.some((t) => /720p|1080p|4k/i.test(t))).length);
console.log("wallpapers with tags:", out.filter((o) => /\.(mp4|jpg)$/.test(o.name) && o.tags.length).length, "of", out.filter((o) => /\.(mp4|jpg)$/.test(o.name)).length);
console.log("sample:", JSON.stringify(out[0]));