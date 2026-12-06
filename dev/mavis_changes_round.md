## Wallpaper store, 26 Nov (mavis)

| # | Before | Now | Reason |
|---|---|---|---|
| D75 | A wallpaper was a bundle: a numbered clip, a poster of the same name and five songs, and the list was built by pairing them | One file is one wallpaper. The store is three folders: `wallpapers/` and `premium/` for sale, `free/` free. A poster is used when a picture of the same name sits beside a clip, and is never required | David: "idk why there was a parse layer for the wallpapers and live wallpapers. i was assured that i can just drag and drop my images and videos. thats what i want." |
| D76 | A store that could not be read was hidden: the app built a list itself, kept a copy on the device, and the market could never be empty | A read that fails says so, with the reason and a retry; `/api/themes` answers 502; nothing is bundled, built or remembered | David: "why would it ever come up empty? and why would you not want to know something was seriously wrong?" |
| D77 | 117 stills were bundled in the app for the wallpapers | None. `assets/themes/stills/` and its line in `pubspec.yaml` are deleted; a clip is drawn from its own first frame | David: "the thumbnail came from the video, so how can it be needed in addition to the video?" |
| D78 | The reader ignored the poster the store sends, so every clip read as having none | The reader keeps the poster the store sends, and still pairs a picture beside a clip in a raw list | Found by `dev/check_dart_catalog.dart`: 4 clips with no poster, 0 with |

These supersede D54, D56, D57 and D59 in part; the rows above are kept as history.
