for (const p of ['/main.dart.wasm', '/version.json', '/canvaskit/canvaskit.wasm', '/assets/AssetManifest.bin.json', '/assets/assets/data/themes_cache.json']) {
  const r = await fetch('https://collider-8474.pages.dev' + p);
  const ct = r.headers.get('content-type');
  let size = 0;
  try { size = (await r.arrayBuffer()).byteLength; } catch (e) {}
  console.log(p, '->', r.status, ct, size, 'bytes');
}
const b = await (await fetch('https://collider-8474.pages.dev/flutter_bootstrap.js')).text();
console.log('bootstrap wasm mentions:', (b.match(/[A-Za-z0-9._-]*wasm[A-Za-z0-9._-]*/g) || []).slice(0, 8));
console.log('bootstrap build variants:', (b.match(/[A-Za-z0-9._-]*(main\.dart[^"']*)/g) || []).slice(0, 8));