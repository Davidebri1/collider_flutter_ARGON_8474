# Closeout security hold - files deliberately left uncommitted

**mavis - 2026-12-06 - branch `closeout/base-8474`**

While securing the tree (WP1), five files were found to carry live provider
credentials. They were **not committed**. They are listed here so that the key
rotation (WP2) can pick them up precisely.

## What is in each file

| File | Tracked in HEAD | Credentials | Lines |
|---|---|---|---|
| `tools/cloudflare_worker.js` | yes | NVIDIA x3, Tavily x1, Groq x1 | 45, 50, 55, 61, 73 |
| `tools/collider_config.py` | yes | NVIDIA x4, OpenAI-compatible x13, OpenRouter x2, xAI x1, HuggingFace x1, Vercel x1, Tavily x1, Groq x4 | 106, 107, 147-149, 163, 164, 183, 193, 220, 226, 230, 255-257, 270, 276, 280, 290, 323, 333, 334, 378, 379, 431 |
| `web/configurator.html` | yes | the whole key catalogue as one JSON blob: NVIDIA x12, OpenAI-compatible x39, Cohere x9, Groq x8, OpenRouter x6, Tavily x4, xAI x3, HuggingFace x3, Vercel x3 | 596 |
| `dev/old_worker.js` | no | NVIDIA x3, Tavily x1, Groq x1 | 45, 50, 55, 61, 73 |
| `dev/old_worker_utf8.js` | no | NVIDIA x3, Tavily x1, Groq x1 | 89, 99, 109, 121, 145 |

`dev/old_worker.js` and `dev/old_worker_utf8.js` are scratch copies of the worker
kept for reference. They are now in `.gitignore`, so a blind `git add -A` cannot
commit a credential.

## These credentials are already published

The three tracked files carry their credentials in the **committed HEAD**, not only
in the working tree: `git grep -E "nvapi-|sk-or-v1-|gsk_|tvly-|AQ\.Ab8|cohere_|vck_|hf_|xai-" HEAD`
matches 5 lines in `tools/cloudflare_worker.js`, 15 in `tools/collider_config.py`
and 1 in `web/configurator.html`. The public repository
`Davidebri1/collider_flutter_ARGON_8474` has been carrying them since November.

**Holding these files out of this commit does not reduce that exposure.** It only
keeps the closeout branch from adding another copy. The exposure is closed by the
rotation and the history purge in WP2, and by making the repository private.

## What is therefore not in the closeout branch

The working-tree changes to the three tracked files are real work and are **not**
committed either, because the files as a whole carry credentials:

- `tools/cloudflare_worker.js` - the theme store now reads its list fresh on every
  request and answers 502 with a named error instead of serving a stale cached copy.
- `tools/collider_config.py` - two provider labels renamed Quorum -> Convene.
- `web/configurator.html` - the configurator page update (3 lines).

All three changes are still on disk in the working tree, uncommitted, and are
unchanged by this branch.

## How to re-add them after the rotation

1. Rotate every credential at its provider.
2. Replace the literals with reads from Worker secrets (`wrangler secret put`) or
   from the environment.
3. `git add` the sanitised files and commit them here.
4. Purge the history (WP2) and make the repository private.
