# Crouton Alpha — build, run, host

Project folder: `collider_crouton_alpha`
Branch: `crouton-alpha`
Base: `collider_flutter_ARGON_8474` @ `8c745ac` (`feature/ambient-chat-card`)
Premium Theme Market ported from flash `41923` (`795dcf2`).

## Build and run

Windows PowerShell, from the project folder.

```powershell
flutter pub get
dart analyze lib                 # expect 0 errors
flutter build web --release
```

Then the one command that serves the app **and** its API:

```powershell
python tools/collider_server.py --no-open
```

It binds the `localhost_port` saved in `data/collider_config.json` (37418 here) and serves:

| Route | What |
| --- | --- |
| `/` | `build/web` — the app |
| `/api/themes` | the premium theme catalog (~115 KB of JSON) |
| `/api/models` | the model roster and provider status |
| `/api/history` | job snapshots: per-model essences and consensus results |
| `/api/phone` | the outside link (local requests only) |

Use `collider_server.py` rather than `python -m http.server`: a plain static server
has no API, and the theme catalog, history and models all come from it.

## Hosting

### Live link

Working now, serving this build:

```
https://herbs-lanes-intervention-brand.trycloudflare.com/?k=fF6fWTmdXwsu-iZGuNXTRL2A
```

The stable alias is:

```
https://collider-phone.ebridavid.workers.dev/fF6fWTmdXwsu-iZGuNXTRL2A
```

This is a Cloudflare Worker that answers `/<key>` with a 302 to whichever host is current,
appending `?k=<key>`. The key sets an `HttpOnly`, `SameSite=Lax` cookie and the server only
answers requests that carry it. Nothing on this machine is reachable without it.

Two hosts can sit behind that alias:

- **Render** (`collider-66cj.onrender.com`) — always on, built from `render.yaml`
  (`dev/space/Dockerfile`), pulling the web build and data from R2 at start. This is what the
  alias resolves to by default, and it serves the last *pushed* build.
- **A quick tunnel on this machine** — same address, but serving this working copy and a live
  API. The Worker deliberately refuses to displace an online host with a tunnel
  (`index.js`: `if (!hosted && ONLINE.test(now)) return kept:online`), so the alias keeps
  pointing at Render while a tunnel is running.

To put *this* build online behind Cloudflare:

```powershell
bin\cloudflared.exe tunnel --no-autoupdate --url http://127.0.0.1:37418
```

It prints `https://<name>.trycloudflare.com`. That address serves this build as soon as the
browser lands on `/?k=fF6fWTmdXwsu-iZGuNXTRL2A`. The URL changes on every restart and the
tunnel lives only as long as the process — that is Cloudflare's no-account quick tunnel, not
a named one.

### Why not Workers static assets or Pages

- **Workers static assets** cap a single asset at 5 MiB (`assets` `_headers`/`_redirects` and
  per-file limit). Two files here break it: `assets/html/claude_documents.html` at 5,296,536 B
  and `canvaskit.wasm` at 7,284,602 B. Nesting them under an R2 binding works but changes the
  origin model the same-origin API depends on.
- **Pages** needs `wrangler login`, which never completed in this environment, so no account
  credential exists to deploy with.

The tunnel avoids both without weakening the same-origin API.

### Making it permanent

The tunnel dies with its process, so a permanent link needs an always-on host that already
has credentials for this project:

- **Render** — point the service at `Davidebri1/collider-crouton-alpha`, branch `crouton-alpha`
  (it already builds from `dev/space/Dockerfile` and pulls the web build at start). The alias
  above then serves it without any tunnel.
- **Cloudflare Pages/Workers** — needs `wrangler login` or `CLOUDFLARE_API_TOKEN` plus a tunnel
  named under the account; neither exists on this machine.

### Data

- `data/collider_config.json` holds the live provider keys and the port. It is git-ignored and
  never leaves this machine. No key is compiled into `build/web`.
- The premium catalog is 114,925 B of JSON served from `/api/themes`; it is the only app data a
  browser fetches wholesale, and it is cached per build.
- History and job snapshots live in `data/history.json` behind the same origin.
- An R2 copy of the catalog exists at `collider-themes.ebridavid.workers.dev`, but it answers
  with a raw bucket listing rather than the `/api/themes` shape, so it is not a drop-in
  fallback for a deployed build.

## Notes for a reviewer

- The app is one Flutter codebase with iOS, Android and web targets. Web is what was built and
  verified here; device targets were not exercised in this environment.
- Replies, generation and files need the companion server on the same origin. A static host
  alone shows those surfaces empty.
- `docs/PRD_EVALUATION.md` scores all 98 requirements against what this build actually does.
