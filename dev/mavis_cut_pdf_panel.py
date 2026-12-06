# Removes the unused pdfrx PDF panel and its dependency. The Documents editor is the
# surface that opens PDFs, so nothing reachable loses anything; the panel's build hook
# is what stops 'flutter test' from running on this machine.
import pathlib
import re

panel = pathlib.Path('lib/features/files/pdf_viewer.dart')
if panel.exists():
    panel.unlink()
    print('deleted', panel)
else:
    print('already gone:', panel)

spec = pathlib.Path('pubspec.yaml')
raw = spec.read_bytes()
new = re.sub(rb'[ \t]*pdfrx:[^\r\n]*\r?\n', b'', raw)
if new != raw:
    spec.write_bytes(new)
    print('removed pdfrx from pubspec.yaml')
else:
    print('pdfrx line not found in pubspec.yaml')
