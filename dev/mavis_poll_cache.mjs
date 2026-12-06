const rows = [];
for (let i = 0; i < 6; i++) {
  const r = await fetch('https://collider-8474.pages.dev/api/themes', { headers: { 'cache-control': 'no-cache' } });
  const t = await r.text();
  let j = null; try { j = JSON.parse(t); } catch (e) {}
  rows.push({
    at: new Date().toISOString().slice(11, 19),
    n: Array.isArray(j) ? j.length : null,
    cf: r.headers.get('cf-cache-status'),
    age: r.headers.get('age'),
    colo: (r.headers.get('cf-ray') || '').slice(-8),
    cc: r.headers.get('cache-control'),
  });
  if (i < 5) await new Promise((res) => setTimeout(res, 20000));
}
console.log(JSON.stringify(rows, null, 1));