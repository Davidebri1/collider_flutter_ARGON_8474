import pathlib

root = pathlib.Path(__file__).resolve().parents[1]
for rel in (
    'lib/core/media/video_poster.dart',
    'lib/core/media/video_poster_stub.dart',
    'lib/core/media/video_poster_web.dart',
):
    p = root / rel
    if p.exists():
        p.unlink()
        print('removed', rel)
    else:
        print('absent ', rel)
