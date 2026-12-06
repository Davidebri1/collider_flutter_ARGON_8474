import json
lst = json.load(open('dev/themes_listing_live.json', encoding='utf-8'))
m4a = [o for o in lst if o['name'].lower().endswith('.m4a')]
print('m4a total:', len(m4a))
for o in sorted(m4a, key=lambda x: x['name']):
    print(f"{o['size']:>9}  {o['name']}")