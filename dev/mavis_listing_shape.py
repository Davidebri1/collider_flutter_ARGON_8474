import json, urllib.request, collections, re, os
UA = {'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)'}
req = urllib.request.Request('https://collider-themes.ebridavid.workers.dev/raw', headers=UA)
raw = urllib.request.urlopen(req, timeout=60).read()
open('dev/themes_listing_live.json', 'wb').write(raw)
lst = json.loads(raw.decode('utf-8'))
print('count', len(lst))
print('key order of first:', list(lst[0].keys()))
ext_kind = collections.Counter()
tags_nonempty = 0
hosts = collections.Counter()
for o in lst:
    n = o['name']
    ext = n.rsplit('.', 1)[-1].lower()
    ext_kind[(ext, o.get('kind'))] += 1
    if o.get('tags'):
        tags_nonempty += 1
    hosts[o['url'].split('/')[2]] += 1
print('ext->kind:', dict(ext_kind))
print('objects with non-empty tags:', tags_nonempty)
print('url hosts:', dict(hosts))
num = re.compile(r'^(\d{3})\s+(.*)$')
wall = [o for o in lst if num.match(o['name']) and o['name'].lower().endswith(('.mp4', '.jpg'))]
vers = [o for o in wall if re.search(r'\(v\d+\)', o['name'])]
print('numbered wallpaper objects:', len(wall), 'versioned:', len(vers))
nums = collections.defaultdict(list)
for o in wall:
    m = num.match(o['name'])
    v = re.search(r'\(v(\d+)\)', o['name'])
    nums[m.group(1)].append((o['name'], int(v.group(1)) if v else 1))
multi = {k: v for k, v in nums.items() if len(set(x[1] for x in v)) > 1}
print('numbers with more than one version:', len(multi))
print('sample multi:', list(multi.items())[:3])
print('example wall names:', [o['name'] for o in wall[:4]])
others = [o['name'] for o in lst if o not in wall]
print('non-wallpaper sample:', others[:12])
print('non-wallpaper count:', len(others))