import fs from 'node:fs';
import path from 'node:path';
const root = 'C:/Users/D/Documents/collider_flutter_ARGON_8474/test';
const changed = [];
function walk(dir) {
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, e.name);
    if (e.isDirectory()) walk(p);
    else if (e.name.endsWith('.dart')) {
      const t = fs.readFileSync(p, 'utf8');
      if (t.includes('package:collider_flutter/')) {
        fs.writeFileSync(p, t.split('package:collider_flutter/').join('package:quorum_flutter/'), 'utf8');
        changed.push(path.relative(root, p));
      }
    }
  }
}
walk(root);
console.log('CHANGED', changed.length);
console.log(changed.join('\n'));
