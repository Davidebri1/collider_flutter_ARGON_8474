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

### Live link (Cloudflare, this account)

```
https://collider-crouton-alpha.ebridavid.workers.dev/
```

The app is gated: append `?k=` with the value of the `APP_KEY` secret once, and a
one-year `ck` cookie carries it after that. The key itself is kept out of this repo.

One Worker serves everything: the Flutter build as static assets, plus the whole API on the
same origin. No tunnel, no second host, no local process needed.

```powershell
npx -y wrangler@4 deploy
```

| Piece | Where |
| --- | --- |
| Worker source | `worker/src/index.js` |
| Theme catalog | `worker/themes.json`, served by `/api/themes` |
| Static app | `build/web` via `[assets]` in `wrangler.toml` |
| State | KV `STATE` (`ef855140e2154c7b91fd21bfc34f78f0`) |
| Provider keys | secret `PROVIDERS_JSON` |
| Access key | secret `APP_KEY` |
| Pictures | service binding `IMAGINE` → `collider-imagine` |

Routes ported from `tools/collider_server.py`: `/api/models`, `/api/themes`, `/api/history`,
`/api/store`, `/api/ask`, `/api/stream/<id>`, `/api/job/<id>`, `/api/reply`,
`/api/reply/start`, `/api/stream/r/<id>`, `/api/smartgen`, `/api/page`, `/api/transcribe`.
Every request needs `?k=<key>` or the `ck` cookie, otherwise 403.

### How a job runs on Workers

- The job runs **inside** the SSE request that streams it. Cloudflare cancels `waitUntil()`
  work right after an invocation ends, so a job started there is killed mid-answer.
- The stream is built with `new ReadableStream({ start })`. Passing a bare function leaves
  `start` uncalled, which the runtime reports as "the Worker's code had hung".
- Progress is written to KV on every update. A reconnect re-enters the stream, skips models
  that already have an answer, and skips consensus that already ran.
- A timed-out model call is not retried: one deadline, then the model is marked `error` so the
  rest of the job and the consensus are not held hostage.

### Roster

The roster is built from models this NVIDIA key actually answers. Every id was called and
replied before being listed; `worker/roster_probe.json` is that probe. Ten models qualify
(Bolt, 3.5 Lightning, 3 Ultra, 3.5 Super, 3 Nano, Muse Glimmer 30B, Llama 3.2 90B Vision,
MiniMax M3.1 Flash, Mistral Large 4, Step 5 Preview). The consensus judge is
`nvidia/nemotron-3.5-bolt-e4b`, with Ultra and Mistral Large 4 as fallbacks.

### Files, pictures, Smart Gen

- **Files** live in KV, one key per file (`file:<source>/<name>`), with size, mtime, kind and
  model in KV metadata. Listing is a prefix scan, Range requests work, and `thumb` returns the
  original bytes for images and 404 for everything else (the app draws its own coloured tile).
  Sources are `uploaded`, `generated` and `downloaded`. KV's listing is eventually consistent
  (a new key can take up to a minute to appear), so the app remembers what it just wrote and
  shows it at once; the server's own entry replaces it as soon as the listing agrees.
- **Pictures** (`/api/imagine`) go Cloudflare Workers AI first, then NVIDIA, then fal (queued and
  polled). Cloudflare is reached through the `IMAGINE` service binding: Worker-to-Worker fetch on
  the same `workers.dev` zone is refused with error 1042, so `wrangler.toml` binds
  `collider-imagine` instead of calling it by hostname.
- **Smart Gen** extraction runs inside the `/api/smartgen` GET. The client calls that route after
  each job; a Worker cannot work once the response is sent, so one queued conversation is
  processed per call and the cards are returned in the same response.
- **Research and deep jobs** save every answer as `Generated/<Kind> - <words> - <label>.md`.
- **Attachments** are resolved to their uploaded text (6000 characters each) and appended to the
  prompt before the job runs.
- **Transcription** is wired to the speech provider and returns the spoken text.

Still absent: `pdf` export (`/api/files/pdf` answers 500) and `openwith` (404 — a Worker has no
desktop). The current client calls neither.

### Data

- `data/collider_config.json` holds the live provider keys and the port. It is git-ignored and
  never leaves this machine; the Worker gets the same rows through the `PROVIDERS_JSON` secret.
- History and job snapshots live in KV (`history`, `job:<id>`, `reply:<id>`), behind the same
  origin. One history value is capped at 12 MiB of exact UTF-8 bytes, newest first; a single
  session larger than that keeps its answers and drops `messages`.

## Notes for a reviewer

- The app is one Flutter codebase with iOS, Android and web targets. Web is what was built and
  verified here; device targets were not exercised in this environment.
- Replies, generation and files need the companion server on the same origin. A static host
  alone shows those surfaces empty.
- `docs/PRD_EVALUATION.md` scores all 98 requirements against what this build actually does.
