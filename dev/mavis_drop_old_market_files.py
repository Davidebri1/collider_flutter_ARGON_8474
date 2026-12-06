import pathlib

root = pathlib.Path(__file__).resolve().parents[1]
for rel in (
    'lib/core/media/theme_cloud.dart',
    'lib/core/media/theme_catalog.dart',
    'test/theme_catalog_test.dart',
    'dev/store_catalogue_offline.json',
):
    p = root / rel
    if p.exists():
        p.unlink()
        print('removed', rel)
    else:
        print('absent ', rel)
