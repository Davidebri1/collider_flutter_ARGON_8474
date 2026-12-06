import pathlib, re
p = pathlib.Path("docs/QA_mavis-wallpaper-media.md")
t = p.read_text(encoding="utf-8")
parts = re.split(r"(?m)^(?=## )", t)
head, secs = parts[0], parts[1:]
secs.sort(key=lambda s: int(re.match(r"## (\d+)\.", s).group(1)))
p.write_text(head + "".join(secs), encoding="utf-8")
print([re.match(r"## \d+\..*", s).group(0)[:40] for s in secs])