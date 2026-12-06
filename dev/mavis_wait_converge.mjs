const seen = [];
let last = null;
let stable = 0;
for (let i = 0; i < 20; i++) {
  const r = await fetch('https://collider-8474.pages.dev/api/themes');
  const j = await r.json().catch(() => null);
  const n = Array.isArray(j) ? j.length : null;
  seen.push(n);
  if (n === last) stable++; else stable = 0;
  last = n;
  console.log(new Date().toISOString().slice(11, 19), 'entries', n, 'colo', (r.headers.get('cf-ray') || '').slice(-8));
  if (stable >= 4) { console.log('stable at', n, 'after', i + 1, 'polls'); break; }
  await new Promise((res) => setTimeout(res, 30000));
}
const counts = {};
for (const s of seen) counts[s] = (counts[s] || 0) + 1;
console.log('counts:', JSON.stringify(counts));