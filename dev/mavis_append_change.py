import io
row = '| D81 | The live market offered every wallpaper twice (234, the second time with "(v2)" in its name) and offered the app\'s own background loops as wallpapers to unlock for $4.99 | The list the app reads is built by the theme store\'s worker (dev/cf_themes): one entry per theme, the newest generation of its files, the version out of the name, the theme\'s description carried over to the file that replaced it, and nothing but the themes and their songs. The bucket as it is stays at /raw for the tooling | Found while shipping the wallpapers: the live site reads the list at runtime, so this reaches customers without a new build (Signed: Claude) |'
path = 'docs/CHANGES.md'
text = io.open(path, encoding='utf-8').read()
if 'D81' in text:
    print('already there')
else:
    if not text.endswith('\n'):
        text += '\n'
    text += row + '\n'
    io.open(path, 'w', encoding='utf-8', newline='').write(text)
    print('appended D81')