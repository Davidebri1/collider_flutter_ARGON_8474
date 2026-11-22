import fs from 'node:fs';
import path from 'node:path';
const root = 'C:/Users/D/Documents/collider_flutter_ARGON_8474';
const out = [];
function scanFile(p) {
  const rel = path.relative(root, p).replace(/\\/g, '/');
  let lines;
  try { lines = fs.readFileSync(p, 'utf8').split(/\r?\n/); } catch { return; }
  lines.forEach((ln, i) => {
    if (/Collider/.test(ln)) out.push(rel + ':' + (i + 1) + '  ' + ln.trim().slice(0, 140));
  });
}
function walk(dir) {
  let es; try { es = fs.readdirSync(dir, { withFileTypes: true }); } catch { return; }
  for (const e of es) {
    if (['build', '.dart_tool', '.git', 'node_modules'].includes(e.name)) continue;
    const p = path.join(dir, e.name);
    if (e.isDirectory()) walk(p); else if (/\.(dart|html|json|yaml|yml|py|md|toml|js|mjs)$/.test(e.name)) scanFile(p);
  }
}
walk(root);
// classify
const display = out.filter(l => /['""][^'""]*Collider[^'""]*['"]|title|set_title|create_window|<h1>|content="/.test(l) && !/^(lib\/core\/api|tools\/collider_(server|files|thumbs|imagine|tunnel)\.py)/.test(l) || /ColliderApi|ColliderFile|ColliderConsensus/.test(l) === false && /['""]Collider['"]/.test(l));
console.log('=== ALL (' + out.length + ') ===');
console.log(out.join('\n'));
