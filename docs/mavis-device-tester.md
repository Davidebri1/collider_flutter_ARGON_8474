# mavis device tester

One command. Point it at any Flutter project or any built web output. It serves the app
inside a phone-sized view you can actually use, shows the console and runtime errors as
they happen, and lets you jump straight to a screen.

Nothing is published. The tester binds to 127.0.0.1 only, opens no tunnel, and reads or
writes no credential file.

## Use

```powershell
tools\mavis_device_tester.cmd <flutter project or build\web folder> [options]
tools\mavis_device_tester.cmd C:\Users\D\Documents\collider_flutter_ARGON_6420
tools\mavis_device_tester.cmd C:\Users\D\Documents\collider_flutter_ARGON_6420\build\web --device 375x667 --screen ?drawer=market
```

The tester page opens in Chrome at <http://127.0.0.1:8123/>.

| Option | What it does |
|---|---|
| `--port <n>` | port for the tester page (default 8123) |
| `--device <w>x<h>` | first device size (default 405x874) |
| `--screen <route>` | open the app at this route on start |
| `--slot <name>=<path>` | add another build to the target list (repeatable) |
| `--sweep <dir>` | add every build found under that folder |
| `--build` | build the target for the web first (on F:, never on C:) |
| `--no-open` | do not open a browser window |
| `--shots <dir>` | where saved screenshots go (default F:\mavis-device-tester\shots) |
| `--stop` | stop a tester left running on that port |

## What you get

- **The live view** in a phone frame. The app sees the real device viewport
  (405 x 874 by default), so its own responsive layout decides what to show.
- **Device sizes a mobile app has to survive**: 360x800, 375x667, 390x844, 405x874,
  414x896, 430x932. Rotate swaps width and height.
- **Console and runtime errors, live.** Everything the app prints (debugPrint, console.log,
  warnings) and every uncaught error or failed request arrives in the right-hand rail as
  it happens, with the source (app page or browser) marked.
- **Straight to a screen.** Type a route, a query, or a full URL in the bar under the
  console and the app goes there. For Collider that is `?drawer=market`, `?drawer=premium`,
  `?drawer=smartgen` and so on.
- **Save shot** writes a PNG of the app view (not the whole page) to
  `F:\mavis-device-tester\shots` and shows the path.
- **Targets.** The app under test is the first entry; the builds in
  `tools/mavis_device_slots.json` are added as extra targets, and `--sweep` adds more.

## How it works

`tools/mavis_device_tester.mjs` (node) serves the build from a local HTTP server, with the
app under `/app/<id>/` and the tester page at `/`. The app's `index.html` is rewritten so
its `<base href>` matches, and a small console hook is injected into the page. The browser is
launched with a debugger port, and the DevTools protocol feeds the same rail, so the feed
also carries network failures that the page itself cannot see.

Screenshots land on F: because C: has almost no free space. `--build` copies the project to
`F:\mavis-device-tester\build-src\` and builds it there; it refuses to start if F: has less
than 3 GB free.

## Stopping

`tools\mavis_device_tester.cmd --stop --port 8123`, or close the window and press Ctrl+C.
