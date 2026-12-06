import pathlib, re

p = pathlib.Path(r'C:\Users\D\Documents\collider_flutter_ARGON_8474\tools\collider_server.py')
s = p.read_text(encoding='utf-8')
before = (s.count('PACK_PRICE'), s.count('TRACKS_PER_PACK'))
s = s.replace('    global AGENT_PROMPT, CHAIN_PROMPT, PACK_PRICE, TRACKS_PER_PACK, _BUILT_IN, SOURCE_CHARS',
              '    global AGENT_PROMPT, CHAIN_PROMPT, _BUILT_IN, SOURCE_CHARS')
s = re.sub(r'\n[ \t]*PACK_PRICE = str\(lts\["premium_theme_pack_display_price"\]\)', '', s)
s = re.sub(r'\n[ \t]*TRACKS_PER_PACK = int\(lts\["music_tracks_per_theme_pack_count"\]\)', '', s)
s = s.replace('"""Preload themes_cache.json, history.json (sanitizing any legacy reasoning leaks), and smartgen_cards.json into RAM."""',
              '"""Preload history.json (sanitizing any legacy reasoning leaks) and smartgen_cards.json into RAM."""')
p.write_text(s, encoding='utf-8')
print('before', before, 'after', (s.count('PACK_PRICE'), s.count('TRACKS_PER_PACK')))