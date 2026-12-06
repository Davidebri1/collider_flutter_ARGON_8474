import io, os

# The catalogue (the root) lists one entry per theme. The raw listing (/raw) is the bucket as it is,
# every generation of every file. Tooling that counts, compares or replaces files needs the bucket.
targets = [
  'tools/mavis_theme_pipeline.py',
  'tools/mavis_check_theme_assets.py',
  'dev/bucket_breakdown.py',
  'dev/measure_assets.py',
  'dev/pairing_analysis.py',
  'dev/count_v2.py',
  'dev/mavis_listing_shape.py',
]
old = 'https://collider-themes.ebridavid.workers.dev/'
new = 'https://collider-themes.ebridavid.workers.dev/raw'
for path in targets:
    if not os.path.exists(path):
        print('missing', path)
        continue
    text = io.open(path, encoding='utf-8').read()
    if new in text:
        print('already raw:', path)
        continue
    if old in text:
        io.open(path, 'w', encoding='utf-8', newline='').write(text.replace(old, new))
        print('now raw:', path)
    else:
        print('no listing url in', path)