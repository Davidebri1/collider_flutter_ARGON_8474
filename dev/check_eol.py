import pathlib
files = ["dev/build.py","docs/RECOVERY_PLAN.md","lib/core/media/theme_cloud.dart",
         "lib/features/drawers/wallpaper_drawer.dart","lib/features/theme/premium_theme_market_view.dart",
         "lib/features/wallpaper/widgets/windowless_theme_scroller.dart","tools/cloudflare_worker.js",
         "tools/collider_server.py","tools/mavis_theme_pipeline.py","tools/mavis_check_theme_assets.py",
         "docs/mavis-theme-assets.md"]
for f in files:
    b = pathlib.Path(f).read_bytes()
    crlf = b.count(b"\r\n")
    lf = b.count(b"\n") - crlf
    print(f"{f:<55} crlf={crlf:<5} lf_only={lf}")