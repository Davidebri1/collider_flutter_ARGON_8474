import json, collections, re
lst = json.load(open('dev/themes_listing_live.json', encoding='utf-8'))
tagged = [o for o in lst if o.get('tags')]
print('tagged:', len(tagged), 'untagged:', len(lst) - len(tagged))
vals = collections.Counter()
for o in tagged:
    for t in o['tags']:
        vals[t] += 1
print('distinct tag values:', len(vals))
print('top tags:', vals.most_common(12))
print('sample tagged:', [o['name'] for o in tagged[:8]])
v2 = [o for o in tagged if '(v2)' in o['name']]
v1 = [o for o in tagged if '(v2)' not in o['name']]
print('tagged with (v2):', len(v2), ' tagged without (v2):', len(v1))
print('tagged non-wallpaper sample:', [(o['name'], o['tags']) for o in tagged if not re.match(r'^\d{3}\s+.*\.(mp4|jpg)$', o['name'])][:6])
print('tagged wallpaper sample:', [(o['name'], o['tags']) for o in tagged if re.match(r'^\d{3}\s+.*\.(mp4|jpg)$', o['name'])][:6])