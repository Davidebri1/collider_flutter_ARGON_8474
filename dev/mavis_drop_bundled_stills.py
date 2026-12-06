import pathlib

root = pathlib.Path(__file__).resolve().parents[1]
d = root / 'assets' / 'themes' / 'stills'
files = sorted(p for p in d.rglob('*') if p.is_file()) if d.exists() else []
for p in files:
    p.unlink()
dirs = sorted((x for x in d.rglob('*') if x.is_dir()), key=lambda x: len(x.parts), reverse=True) if d.exists() else []
for p in dirs:
    try:
        p.rmdir()
    except OSError:
        pass
if d.exists():
    try:
        d.rmdir()
    except OSError as e:
        print('DIR LEFT:', e)
print('unlinked', len(files))
print('still exists:', d.exists())
