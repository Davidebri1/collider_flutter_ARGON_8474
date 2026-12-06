import pathlib
rows = pathlib.Path("dev/changes_rows.md").read_text(encoding="utf-8")
p = pathlib.Path("docs/CHANGES.md")
s = p.read_text(encoding="utf-8")
if "| D75 |" in s:
    print("already there")
else:
    p.write_text(s.rstrip("\n") + "\n" + rows, encoding="utf-8")
    print("added")