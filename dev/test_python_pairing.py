import importlib.util, json, pathlib, tempfile, shutil, urllib.request, urllib.parse
spec = importlib.util.spec_from_file_location("cs", "tools/collider_server.py")
cs = importlib.util.module_from_spec(spec)
spec.loader.exec_module(cs)

tmp = pathlib.Path(tempfile.gettempdir()) / "collider_cs_test"
if tmp.exists(): shutil.rmtree(tmp)
tmp.mkdir(parents=True)
cs.DATA = str(tmp)
listing = json.load(open("dev/themes_listing.json", encoding="utf-8"))
cs._get_json = lambda url, timeout=25: listing
cs.PACK_PRICE = "$4.99"
cs.TRACKS_PER_PACK = 5
cs._refresh_themes_bg()
py_out = cs._themes_cache["data"]
print("python themes:", len(py_out))
js_out = json.load(open("dev/themes_paired_edge.json", encoding="utf-8"))
def base(u): return urllib.parse.unquote(u.rsplit("/",1)[-1])
pj = {t["id"]: t for t in py_out}
jj = {t["id"]: t for t in js_out}
print("ids only in python:", sorted(set(pj)-set(jj))[:10])
print("ids only in edge:", sorted(set(jj)-set(pj))[:10])
print("name diffs:", [i for i in sorted(set(pj)&set(jj)) if pj[i]["name"] != jj[i]["name"]][:10])
print("video diffs:", [i for i in sorted(set(pj)&set(jj)) if base(pj[i]["video"]) != base(jj[i]["video"])][:10])
print("poster diffs:", [i for i in sorted(set(pj)&set(jj)) if base(pj[i].get("poster") or "") != base(jj[i].get("poster") or "")][:10])
print("track title diffs:", [i for i in sorted(set(pj)&set(jj)) if [s.get("title") for s in pj[i].get("tracks") or []] != [s.get("title") for s in jj[i].get("tracks") or []]][:10])
print("product id diffs:", [i for i in sorted(set(pj)&set(jj)) if pj[i].get("productId") != jj[i].get("productId")][:10])
sample = py_out[0]
print("sample:", json.dumps(sample)[:260])