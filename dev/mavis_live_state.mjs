const list = [
  ['pages-api', 'https://collider-8474.pages.dev/api/themes'],
  ['listing', 'https://collider-themes.ebridavid.workers.dev/']
];
const res = {};
for (const [tag, url] of list) {
  try {
    const r = await fetch(url);
    const t = await r.text();
    let j = null; try { j = JSON.parse(t); } catch (e) {}
    const arr = Array.isArray(j) ? j : (j && Array.isArray(j.themes) ? j.themes : (j && Array.isArray(j.objects) ? j.objects : null));
    const info = { status: r.status, ct: r.headers.get('content-type'), cc: r.headers.get('cache-control'), bytes: t.length };
    if (arr) {
      info.count = arr.length;
      info.firstKeys = Object.keys(arr[0] || {});
      info.sample = arr[0];
      info.withVideo = arr.filter(function (o) { return o && o.video; }).length;
      info.versionedNames = arr.filter(function (o) { return o && typeof o.name === 'string' && /\(v\d+\)/.test(o.name); }).length;
      info.versionedUrls = arr.filter(function (o) { return o && typeof o.url === 'string' && /\(v\d+\)/.test(o.url); }).length;
    } else {
      info.head = t.slice(0, 400);
      info.topKeys = j ? Object.keys(j).slice(0, 20) : null;
    }
    res[tag] = info;
  } catch (e) { res[tag] = { error: String(e) }; }
}
try {
  const root = await fetch('https://collider-8474.pages.dev/');
  const html = await root.text();
  res.root = { status: root.status, bytes: html.length, hasWasm: /wasm/i.test(html), wasmRef: (html.match(/[A-Za-z0-9._-]*wasm[A-Za-z0-9._-]*/g) || []).slice(0, 6) };
} catch (e) { res.root = { error: String(e) }; }
console.log(JSON.stringify(res, null, 1));