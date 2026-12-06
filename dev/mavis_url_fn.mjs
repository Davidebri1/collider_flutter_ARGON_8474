import { readFileSync } from "node:fs";
const captured = JSON.parse(readFileSync("dev/themes_listing_live.json", "utf8"));
const BASE = 'https://pub-6263d41408f145baa5b058378744d787.r2.dev/';
const cands = {
  'encodeURI': (k) => encodeURI(k),
  'encodeURIComponent': (k) => encodeURIComponent(k),
  'ec+parens': (k) => encodeURIComponent(k).replace(/%28/g, '(').replace(/%29/g, ')'),
  'encodeURI+slash': (k) => encodeURI(k).replace(/\//g, '%2F'),
  'encodeURI+slash+unreserved': (k) => encodeURI(k).replace(/\//g, '%2F').replace(/[!'()*]/g, (c) => c),
};
for (const [label, fn] of Object.entries(cands)) {
  let ok = 0;
  for (const o of captured) {
    if (BASE + fn(o.name) === o.url) ok++;
  }
  console.log(label.padEnd(28), ok + '/' + captured.length);
}
const odd = captured.filter((o) => /[^A-Za-z0-9 .()_-]/.test(o.name));
console.log('names with unusual characters:', odd.length, odd.slice(0, 6).map((o) => o.name));