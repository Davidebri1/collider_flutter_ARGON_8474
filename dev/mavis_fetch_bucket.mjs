// Fetches the live bucket listing and accounts for every file. Made by mavis (2026-12-05).
import { writeFileSync } from 'node:fs';

const url = 'https://collider-themes.ebridavid.workers.dev/raw';
const res = await fetch(url, { headers: { accept: 'application/json' } });
if (!res.ok) { console.log('HTTP ' + res.status); process.exit(1); }
const list = await res.json();
writeFileSync('dev/bucket_listing_now.json', JSON.stringify(list, null, 1));

const byPrefix = {};
const byKind = {};
const byExt = {};
let bytes = 0;
for (const f of list) {
  const name = f.name || '';
  const prefix = name.includes('/') ? name.split('/')[0] + '/' : '(root)';
  const p = (byPrefix[prefix] = byPrefix[prefix] || { files: 0, bytes: 0, kinds: {} });
  p.files++;
  p.bytes += f.size || 0;
  p.kinds[f.kind] = (p.kinds[f.kind] || 0) + 1;
  byKind[f.kind] = (byKind[f.kind] || 0) + 1;
  const ext = name.includes('.') ? name.split('.').pop().toLowerCase() : '(none)';
  byExt[ext] = (byExt[ext] || 0) + 1;
  bytes += f.size || 0;
}
console.log('files: ' + list.length + '   size: ' + (bytes / 1048576).toFixed(1) + ' MB');
console.log('by folder:');
for (const [k, v] of Object.entries(byPrefix).sort((a, b) => b[1].files - a[1].files)) {
  console.log('  ' + k + '  files ' + v.files + '  ' + (v.bytes / 1048576).toFixed(1) + ' MB  ' + JSON.stringify(v.kinds));
}
console.log('by kind: ' + JSON.stringify(byKind));
console.log('by extension: ' + JSON.stringify(byExt));
console.log('three names from each folder:');
for (const k of Object.keys(byPrefix)) {
  const inFolder = list.filter((f) => (k === '(root)' ? !(f.name || '').includes('/') : (f.name || '').startsWith(k)));
  console.log('  ' + k + ': ' + inFolder.slice(0, 3).map((f) => f.name).join(' | '));
}
