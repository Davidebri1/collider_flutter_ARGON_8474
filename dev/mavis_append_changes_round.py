import pathlib

p = pathlib.Path('docs/CHANGES.md')
data = p.read_bytes()
eol = b'\r\n' if b'\r\n' in data else b'\n'
section = pathlib.Path('dev/mavis_changes_round.md').read_text(encoding='utf-8')
section = section.replace('\r\n', '\n').replace('\n', eol.decode('ascii'))
if not data.endswith(eol):
    data += eol
p.write_bytes(data + section.encode('utf-8'))
print('appended', len(section), 'chars; line ending', eol)
