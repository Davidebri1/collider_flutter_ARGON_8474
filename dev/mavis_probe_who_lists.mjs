async function grab(url, headers) {
  const r = await fetch(url, { headers: headers || {} });
  const t = await r.text();
  let j = null; try { j = JSON.parse(t); } catch (e) {}
  return { url, status: r.status, cc: r.headers.get('cache-control'), age: r.headers.get('age'),
           cf: r.headers.get('cf-cache-status'), entries: Array.isArray(j) ? j.length : null, list: j };
}
const browserLike = { 'user-agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36', 'accept': 'application/json' };
for (const [label, url, headers] of [
  ['listing root', 'https://collider-themes.ebridavid.workers.dev/', null],
  ['listing root (browser UA)', 'https://collider-themes.ebridavid.workers.dev/', browserLike],
  ['pages api', 'https://collider-8474.pages.dev/api/themes', null],
  ['pages api (browser UA)', 'https://collider-8474.pages.dev/api/themes', browserLike],
]) {
  const r = await grab(url, headers);
  console.log(label, '-> status', r.status, 'entries', r.entries, 'cc', r.cc, 'cf-cache', r.cf);
  if (r.list) {
    const free = r.list.find((o) => o.name && o.name.startsWith('free/'));
    console.log('   free url:', free ? free.url : 'none');
    console.log('   sample:', r.list[0] ? r.list[0].url : 'none');
  }
}