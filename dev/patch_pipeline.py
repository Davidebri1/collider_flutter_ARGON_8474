import re, pathlib
p = pathlib.Path("tools/mavis_theme_pipeline.py")
s = p.read_text(encoding="utf-8")
s = s.replace("""    video = None
    audio = []
    for s in data.get("streams", []):
        if s.get("codec_type") == "video" and video is None:
            video = s
        elif s.get("codec_type") == "audio":
            audio.append(s)""", """    videos = []
    audio = []
    for s in data.get("streams", []):
        if s.get("codec_type") == "video":
            videos.append(s)
        elif s.get("codec_type") == "audio":
            audio.append(s)
    # A clip can carry a second picture stream (mjpeg) next to the real one: the H.264 stream is the one to keep.
    video = next((s for s in videos if s.get("codec_name") == "h264"), videos[0] if videos else None)""")
s = s.replace("""        "video_streams": sum(1 for s in data.get("streams", []) if s.get("codec_type") == "video"),""", """        "video_streams": len(videos),""")
s = s.replace("""        "stream_index": next((i for i, s in enumerate(data.get("streams", [])) if s.get("codec_type") == "video"), 0),""", """        "stream_index": next((i for i, s in enumerate(data.get("streams", [])) if s is video), 0),""")
s = s.replace("""        "-movflags", "+faststart",
        "-an",
        str(dst),""", """        "-movflags", "+faststart",
        str(dst),""")
s = s.replace("""        futures = {pool.submit(run_theme, num, parts[num], not args.dry_run): num for num in wanted}
        for fut in futures:
            pass
        for fut, num in futures.items():""", """        futures = {pool.submit(run_theme, num, parts[num], not args.dry_run): num for num in wanted}
        for fut, num in futures.items():""")
p.write_text(s, encoding="utf-8")
print("patched", len(s))