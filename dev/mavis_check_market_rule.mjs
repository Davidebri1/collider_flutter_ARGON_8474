// Runs the premium theme market's catalogue rule over a captured bucket listing, offline.
//   node dev/mavis_check_market_rule.mjs [listing.json]
import { readFileSync, writeFileSync } from 'node:fs';
import { buildListing } from './cf_themes/src/index.js';

const src = process.argv[2] || 'dev/bucket_listing_now.json';
const raw = JSON.parse(readFileSync(src, 'utf8'));
const catalogue = buildListing(raw);
writeFileSync('dev/market_listing_offline.json', JSON.stringify(catalogue, null, 1));

const byPrefix = {};
for (const item of catalogue) {
  const p = item.name.includes('/') ? item.name.split('/')[0] : '<root>';
  byPrefix[p] = (byPrefix[p] || 0) + 1;
}
const kinds = {};
for (const item of catalogue) kinds[item.kind] = (kinds[item.kind] || 0) + 1;

console.log('bucket files: ' + raw.length);
console.log('in the market: ' + catalogue.length);
console.log('folders: ' + JSON.stringify(byPrefix));
console.log('kinds: ' + JSON.stringify(kinds));
console.log('priced: ' + catalogue.filter((i) => i.price).length);
console.log('root files in the market: ' + catalogue.filter((i) => !i.name.includes('/')).length);
console.log('sample: ' + JSON.stringify(catalogue.slice(0, 2)));
