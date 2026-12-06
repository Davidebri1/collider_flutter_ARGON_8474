import json
data = json.load(open("dev/themes_listing.json", encoding="utf-8"))
free = [o for o in data if o["name"].startswith("free/")]
print("free objects:", len(free))
for o in free:
    print("  ", o["name"], o["size"], o.get("tags"))
post = [o for o in data if o["name"].startswith("posters/")]
print("posters:", len(post))
print("  sample:", [o["name"] for o in post[:5]])