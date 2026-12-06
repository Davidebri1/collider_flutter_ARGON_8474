import pathlib, re, sys

ROOT = pathlib.Path(r'C:\Users\D\Documents\collider_flutter_ARGON_8474')
p = ROOT / 'tools' / 'collider_server.py'
s = p.read_text(encoding='utf-8')

# Nothing outside the block being replaced may still name what is going away.
for name in ('_themes_cache', '_themes_lock', '_NUMBERED', 'PACK_PRICE', 'TRACKS_PER_PACK', '_refresh_themes_bg', '_dedupe_theme_list', '_themes('):
    hits = s.count(name)
    print('before: %-22s %d' % (name, hits))

start = s.index('_themes_cache = {"at": 0, "data": []}')
end = s.index('R2_PUBLIC = ')
new_block = '''# ---------------- Themes ----------------
# The store is a container: the files in the store's folders, exactly as the catalogue worker
# lists them. Nothing is paired, numbered, or required to arrive with anything else.
# Made by mavis (2026-12-03).
THEMES_URL = ccfg.THEMES
STORE_BYPASS = False


def _get_json(url, timeout=25):
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 Collider"})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return json.load(r)


'''
s = s[:start] + new_block + s[end:]

start = s.index('def themes():')
end = s.index('# ---------------- Descriptive Settings Structure')
new_themes = '''def themes():
    """The store's files, as the app reads them. Raises when the store cannot be read: the app
    shows that, instead of a list built from something else."""
    listing = _get_json(THEMES_URL or ccfg.THEMES)
    if not isinstance(listing, list):
        raise ValueError("the store sent something that is not a list of files")
    out = []
    for o in listing:
        item = dict(o)
        item["url"] = _edge(item.get("url"))
        if item.get("poster"):
            item["poster"] = _edge(item["poster"])
        out.append(item)
    return out


'''
s = s[:start] + new_themes + s[end:]

start = s.index('def _dedupe_theme_list(items):')
end = s.index('def _init_caches():')
s = s[:start] + s[end:]

old_init = s[s.index('    cache_path = os.path.join(DATA, "themes_cache.json")'):s.index('    threading.Thread(target=_refresh_themes_bg, daemon=True).start()') + len('    threading.Thread(target=_refresh_themes_bg, daemon=True).start()')]
s = s.replace(old_init, '', 1)

old_handler = '        if p == "/api/themes":\n            return self._json(themes())'
new_handler = '''        if p == "/api/themes":
            try:
                return self._json(themes())
            except Exception as e:
                # The store could not be read. Say so; do not answer with something else.
                return self._json({"error": str(e)}, 502)'''
if old_handler not in s:
    print('HANDLER NOT FOUND')
    sys.exit(1)
s = s.replace(old_handler, new_handler, 1)

p.write_text(s, encoding='utf-8')
print('patched', p)

for name in ('_themes_cache', '_themes_lock', '_NUMBERED', 'PACK_PRICE', 'TRACKS_PER_PACK', '_refresh_themes_bg', '_dedupe_theme_list'):
    print('after: %-22s %d' % (name, s.count(name)))

# The two lists that were baked into the app go with the rules that read them.
for rel in ('lib/core/media/theme_stills_manifest.dart', 'assets/data/themes_cache.json', 'tools/ingest_theme_stills.py'):
    f = ROOT / rel
    if f.exists():
        f.unlink()
        print('deleted', rel)
    else:
        print('absent ', rel)