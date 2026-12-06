const seen = [];
for (let i = 0; i < 24; i++) {
  const r = await fetch('https://collider-8474.pages.dev/api/themes');
  const j = await r.json().catch(() => null);
  seen.push(Array.isArray(j) ? j.length : null);
  await new Promise((res) => setTimeout(res, 25000));
}
const counts = {};
for (const s of seen) counts[s] = (counts[s] || 0) + 1;
console.log('counts over', seen.length, 'polls (25s apart):', JSON.stringify(counts));
console.log('sequence:', seen.join(','));