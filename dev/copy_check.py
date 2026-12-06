import pathlib, shutil, tempfile
tmp = pathlib.Path(tempfile.gettempdir()) / "collider_catalog_check"
if tmp.exists(): shutil.rmtree(tmp)
tmp.mkdir(parents=True)
shutil.copyfile("lib/core/media/theme_catalog.dart", tmp / "theme_catalog.dart")
src = pathlib.Path("dev/check_dart_catalog.dart").read_text(encoding="utf-8")
src = src.replace("../lib/core/media/theme_catalog.dart", "theme_catalog.dart")
(tmp / "check.dart").write_text(src, encoding="utf-8")
shutil.copyfile("dev/themes_listing.json", tmp / "listing.json")
print(tmp)