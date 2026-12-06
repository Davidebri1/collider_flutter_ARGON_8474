const hosts = ['https://collider-themes.ebridavid.workers.dev', 'https://collider-media.ebridavid.workers.dev'];
const paths = ['/', '/health', '/api/themes', '/index.json', '/raw'];
for (const h of hosts) {
  for (const p of paths) {
    try {
      const r = await fetch(h + p);
      const t = await r.text();
      console.log(h + p + ' -> ' + r.status + ' ' + (r.headers.get('content-type') || '') + ' :: ' + t.slice(0, 160).replace(/\s+/g, ' '));
    } catch (e) { console.log(h + p + ' -> ERR ' + String(e)); }
  }
}