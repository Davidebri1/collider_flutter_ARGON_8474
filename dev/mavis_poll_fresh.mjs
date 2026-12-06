const rows = [];
for (let i = 0; i < 10; i++) {
  const [pages, cat] = await Promise.all([
    fetch('https://collider-8474.pages.dev/api/themes'),
    fetch('https://collider-themes.ebridavid.workers.dev/'),
  ]);
  const pj = await pages.json().catch(() => null);
  const cj = await cat.json().catch(() => null);
  rows.push({
    at: new Date().toISOString().slice(11, 19),
    pages: Array.isArray(pj) ? pj.length : null,
    pagesColo: (pages.headers.get('cf-ray') || '').slice(-8),
    pagesCc: pages.headers.get('cache-control'),
    catalogue: Array.isArray(cj) ? cj.length : null,
    catColo: (cat.headers.get('cf-ray') || '').slice(-8),
  });
  if (i < 9) await new Promise((res) => setTimeout(res, 15000));
}
const counts = {};
for (const r of rows) counts[r.pages] = (counts[r.pages] || 0) + 1;
console.log(JSON.stringify(rows, null, 1));
console.log('pages entry counts:', JSON.stringify(counts));