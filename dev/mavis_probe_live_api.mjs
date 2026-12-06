const urls = [
  'https://collider-8474.pages.dev/api/themes',
  'https://collider-8474.pages.dev/api/themes?bust=' + Date.now(),
  'https://collider-themes.ebridavid.workers.dev/?bust=' + Date.now(),
  'https://collider-themes.ebridavid.workers.dev/'
];
for (const u of urls) {
  const r = await fetch(u, { headers: { 'cache-control': 'no-cache' } });
  const t = await r.text();
  let j = null; try { j = JSON.parse(t); } catch (e) {}
  const arr = Array.isArray(j) ? j : null;
  console.log(u.slice(0, 70));
  console.log('   status', r.status, 'entries', arr ? arr.length : 'n/a', 'cf-cache-status:', r.headers.get('cf-cache-status'), 'age:', r.headers.get('age'), 'cc:', r.headers.get('cache-control'));
  if (arr && arr[0]) console.log('   first url:', arr[0].url);
}