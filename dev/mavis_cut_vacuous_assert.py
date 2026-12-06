# Removes one assertion that can never fail: in a test run the market has not answered, so the
# theme list is empty and 'every theme is priced only with a product' is true of nothing.
import pathlib

p = pathlib.Path('test/e2e/tier1_feature_test.dart')
text = p.read_text(encoding='utf-8')
line = '      expect(WallpaperCatalog.themes.every((t) => t.priceLabel == null || t.productId != null), isTrue);'
if line in text:
    text = text.replace(line + '\n', '', 1)
    text = text.replace(line + '\r\n', '', 1)
    p.write_text(text, encoding='utf-8')
    print('removed the vacuous assertion')
else:
    print('assertion not found')
