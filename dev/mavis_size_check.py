import json
lst = json.load(open('dev/themes_listing_live.json', encoding='utf-8'))
for o in lst:
    if o['name'].startswith('002 Corner Store at Night'):
        print(o['name'], '->', o['size'], 'bytes', o['tags'])