import fs from "node:fs";
import { toAppShape, pairThemes, themeCategory, edgeUrl } from "../tools/cloudflare_worker.js";

const listing = JSON.parse(fs.readFileSync("dev/themes_listing.json", "utf8"));
const paired = toAppShape(listing);
fs.writeFileSync("dev/themes_paired_edge.json", JSON.stringify(paired, null, 1));
console.log("themes:", paired.length);
console.log("with poster:", paired.filter(t => t.poster).length);
console.log("with 5 tracks:", paired.filter(t => (t.tracks||[]).length === 5).length);
console.log("track counts:", JSON.stringify(paired.reduce((a,t)=>{const n=(t.tracks||[]).length; a[n]=(a[n]||0)+1; return a;},{})));
console.log("ids numeric:", paired.every(t => /^\d{3}$/.test(t.id)));
console.log("video on media edge:", paired.every(t => String(t.video).startsWith("https://collider-media.ebridavid.workers.dev/")));
console.log("sample:", JSON.stringify(paired[0], null, 1));
console.log("sample2:", JSON.stringify(paired.find(t=>t.id==="062"), null, 1));