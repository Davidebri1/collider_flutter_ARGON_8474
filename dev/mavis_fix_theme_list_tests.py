# The free/paid lists are gone: the catalog is one market-driven list. Re-point the three
# test files that still named the old getters, and drop the one assertion about a tier label
# that no longer exists in the app.
import pathlib

files = [
    'test/challenger_m5_media_playback_test.dart',
    'test/e2e/tier1_feature_test.dart',
    'test/e2e/tier2_boundary_test.dart',
]

for name in files:
    p = pathlib.Path(name)
    text = p.read_text(encoding='utf-8')
    before = text
    text = text.replace('WallpaperCatalog.freeThemes', 'WallpaperCatalog.themes')
    text = text.replace('const freeThemes = WallpaperCatalog.themes;', 'final freeThemes = WallpaperCatalog.themes;')
    text = text.replace(
        "expect(WallpaperCatalog.themes.first.tier, equals('Free Spatial Canvas'));",
        'expect(WallpaperCatalog.themes.every((t) => t.priceLabel == null || t.productId != null), isTrue);',
    )
    if text != before:
        p.write_text(text, encoding='utf-8')
        print('updated', name)
    else:
        print('unchanged', name)
