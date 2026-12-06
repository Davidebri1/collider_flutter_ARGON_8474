import io, re
raw = io.open('dev/old_worker.js', 'rb').read()
text = raw.decode('utf-16', errors='ignore') if raw[:2] in (b'\xff\xfe',) else raw.decode('utf-8', errors='ignore')
io.open('dev/old_worker_utf8.js', 'w', encoding='utf-8').write(text)
lines = text.split('\n')
for i, line in enumerate(lines):
    if re.search(r'CACHE_THEMES|MAX_THEMES|cache\.put|cache\.match|expirationTtl|cacheTtl|CACHE_TTL', line):
        print(str(i + 1) + ': ' + line.strip()[:150])
print('---- theme load ----')
for i, line in enumerate(lines):
    if 'loadThemes' in line or 'THEME' in line.upper() and 'const' in line:
        lo = max(0, i - 2)
        hi = min(len(lines), i + 22)
        print('... around line', i + 1)
        for j in range(lo, hi):
            print('  ' + str(j + 1) + ': ' + lines[j].rstrip()[:150])
        print('=====')
        break