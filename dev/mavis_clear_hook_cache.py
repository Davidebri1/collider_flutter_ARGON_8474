import pathlib, shutil

root = pathlib.Path(__file__).resolve().parents[1]
target = root / '.dart_tool' / 'hooks_runner'
if target.exists():
    shutil.rmtree(target)
    print('removed', target)
else:
    print('absent', target)
