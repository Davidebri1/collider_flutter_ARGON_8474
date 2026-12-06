const url = 'https://collider-themes.ebridavid.workers.dev/';
for (const method of ['GET', 'HEAD', 'POST', 'OPTIONS']) {
  try {
    const r = await fetch(url, { method, headers: method === 'POST' ? { 'content-type': 'application/json' } : {} });
    const t = method === 'HEAD' ? '' : await r.text();
    console.log(method, '->', r.status, 'len', t.length, 'allow:', r.headers.get('allow') || '-', '::', t.slice(0, 90).replace(/\s+/g, ' '));
  } catch (e) { console.log(method, '-> ERR', String(e)); }
}
const q = await fetch(url + '?limit=5');
const qt = await q.text();
console.log('?limit=5 ->', q.status, 'len', qt.length);