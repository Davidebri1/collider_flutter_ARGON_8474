// Accounts for every file in a bucket listing: what it is and what it is for.
//   node dev/mavis_account_bucket.mjs <listing.json>
import { readFileSync } from 'node:fs';

const path = process.argv[2] || 'dev/bucket_listing_now.json';
const list = JSON.parse(readFileSync(path, 'utf8'));

const groups = new Map();
for (const f of list) {
  const name = f.name || '';
  const slash = name.indexOf('/');
  const folder = slash < 0 ? '(root)' : name.slice(0, slash) + '/';
  const file = slash < 0 ? name : name.slice(slash + 1);
  let shape = 'other';
  if (/^\d{1,4}\s/.test(file)) shape = 'numbered title';
  else if (/\(v\d+\)/.test(file)) shape = 'versioned title';
  else if (/^bg[_-]/i.test(file) || /background/i.test(file)) shape = 'background loop';
  else if (/\s/.test(file)) shape = 'titled';
  const key = folder + ' | ' + f.kind + ' | ' + shape;
  const g = groups.get(key) || { files: 0, bytes: 0, sample: [] };
  g.files++;
  g.bytes += f.size || 0;
  if (g.sample.length < 2) g.sample.push(name);
  groups.set(key, g);
}

console.log('listing: ' + path + '   files: ' + list.length);
for (const [k, g] of [...groups.entries()].sort((a, b) => b[1].files - a[1].files)) {
  console.log(
    '  ' + k.padEnd(46) + ' files ' + String(g.files).padStart(4) + '   ' +
      (g.bytes / 1048576).toFixed(1).padStart(8) + ' MB   e.g. ' + g.sample.join(', '),
  );
}
