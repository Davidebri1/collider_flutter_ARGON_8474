import pathlib
for n in ["mavis-wallpaper-drawer-desktop.png", "mavis-wallpaper-drawer-phone.png"]:
    p = pathlib.Path("docs/shots") / n
    if p.exists():
        p.unlink(); print("removed", n)