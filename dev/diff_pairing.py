import json, urllib.parse
py_list = json.load(open("data/themes_cache.json", encoding="utf-8"))
js_list = json.load(open("dev/themes_paired_edge.json", encoding="utf-8"))
def base(u):
    return urllib.parse.unquote(u.rsplit("/", 1)[-1])
pj = {t["id"]: t for t in py_list}
jj = {t["id"]: t for t in js_list}
print("python themes", len(pj), "edge themes", len(jj))
print("ids only in python:", sorted(set(pj) - set(jj))[:20])
print("ids only in edge:", sorted(set(jj) - set(pj))[:20])
diff_name = [i for i in sorted(set(pj) & set(jj)) if pj[i]["name"] != jj[i]["name"]]
diff_video = [i for i in sorted(set(pj) & set(jj)) if base(pj[i]["video"]) != base(jj[i]["video"])]
diff_tracks = [i for i in sorted(set(pj) & set(jj)) if len(pj[i].get("tracks") or []) != len(jj[i].get("tracks") or [])]
print("name diffs", len(diff_name), diff_name[:8])
print("video diffs", len(diff_video), diff_video[:8])
print("track-count diffs", len(diff_tracks), diff_tracks[:8])
for i in diff_name[:3]:
    print("  ", i, "py:", pj[i]["name"], "| edge:", jj[i]["name"])
# same track titles?
same_t = sum(1 for i in set(pj) & set(jj) if [s.get("title") for s in pj[i].get("tracks") or []] == [s.get("title") for s in jj[i].get("tracks") or []])
print("themes with identical track titles:", same_t, "of", len(set(pj) & set(jj)))
print("python sample:", json.dumps(pj["002"], indent=1)[:600])