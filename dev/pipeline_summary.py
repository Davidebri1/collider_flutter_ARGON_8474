import json, pathlib, collections
rep = json.load(open("dev/theme_pipeline_report.json", encoding="utf-8"))
ok = [r for r in rep if not r.get("error")]
skipped = [r for r in rep if r.get("skipped")]
failed = [r for r in rep if r.get("error")]
print("themes:", len(rep), "| published now:", len(ok)-len(skipped), "| already at the spec:", len(skipped), "| failed:", len(failed))
before_sizes = [r["before"]["size"] for r in ok if r.get("before", {}).get("size")]
after_sizes = [r["video_bytes"] for r in ok if r.get("video_bytes")]
print("total bytes before:", sum(before_sizes)//1024//1024, "MB -> after:", sum(after_sizes)//1024//1024, "MB")
land = [r for r in ok if r["before"]["width"] > r["before"]["height"]]
port = [r for r in ok if r["before"]["height"] >= r["before"]["width"]]
print("sources landscape:", len(land), "| portrait or square:", len(port))
multi = [r for r in ok if r["before"].get("video_streams", 1) > 1]
witaudio = [r for r in ok if r["before"].get("audio_streams", 0) > 0]
print("sources with a second picture stream:", len(multi), "| with a sound track:", len(witaudio))
rates_before = [r["before"]["bitrate_kbps"] for r in ok if r["before"].get("bitrate_kbps")]
rates_after = [r["after"]["bitrate_kbps"] for r in ok if r["after"].get("bitrate_kbps")]
if rates_before: print("average rate before:", round(sum(rates_before)/len(rates_before)), "kbps -> after:", round(sum(rates_after)/len(rates_after)), "kbps")
print("longest after:", max(r["after"]["duration"] for r in ok))
print("biggest after:", max(r["video_bytes"] for r in ok)//1024, "kB")
print("posters:", sum(1 for r in ok if r.get("poster_bytes")), "| average poster:", sum(r.get("poster_bytes",0) for r in ok)//max(1,len(ok))//1024, "kB")
if failed:
    for f in failed[:5]: print("  ! ", f["num"], f.get("title"), f.get("error","")[:160])