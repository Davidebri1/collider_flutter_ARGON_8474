import json
rep = json.load(open("dev/theme_pipeline_report.json", encoding="utf-8"))
ok = [r for r in rep if not r.get("error")]
square = [r["num"] for r in ok if r["before"]["width"] == r["before"]["height"]]
low = [r["num"] for r in ok if max(r["before"]["width"], r["before"]["height"]) <= 720]
port720 = [r["num"] for r in ok if r["before"]["height"] > r["before"]["width"] and r["before"]["width"] <= 720]
wide = [r["num"] for r in ok if r["before"]["width"] > r["before"]["height"]]
print("square sources:", len(square), square)
print("sources with the long side <= 720:", len(low), low)
print("portrait but only 720 wide:", len(port720), port720)
print("landscape sources:", len(wide))
tot_before = sum(r["before"]["size"] for r in ok if r["before"].get("size"))
tot_after = sum(r["video_bytes"] for r in ok if r.get("video_bytes"))
print("bytes:", tot_before//1024//1024, "MB ->", tot_after//1024//1024, "MB", "|", round(100*(1-tot_after/tot_before)), "% smaller")
print("poster bytes:", sum(r.get("poster_bytes",0) for r in ok)//1024, "kB total")
print("themes with a sound track before:", sum(1 for r in ok if r["before"].get("audio_streams",0)>0))
print("themes with a second picture stream before:", sum(1 for r in ok if r["before"].get("video_streams",1)>1))
print("max rate after:", max(r["after"]["bitrate_kbps"] for r in ok), "kbps")
print("max duration after:", max(r["after"]["duration"] for r in ok))