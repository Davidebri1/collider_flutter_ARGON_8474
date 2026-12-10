"""Rank every Collider candidate by real code weight + recency."""
import os, re, datetime

DOCS = r"C:\Users\D\Documents"
SKIP_DIRS = {".git", "node_modules", "build", ".dart_tool", ".venv-build", "__pycache__"}

cands = [
    "collider_flutter_ARGON_8474",
    "collider_flutter_CLAUDE_20261020",
    "collider_flutter_FLASH_5180",
    "collider_flutter_ARGON_6420",
    "collider_flutter_GEMINI_8922",
    "collider_flutter__DEEPSEEK-V4.1-FLASH_config-form-reorderable_20261023",
    "collider_flutter__CLAUDE_live-models-consensus_20260927",
    "collider_flutter__COS_release_20260929",
    "collider_commandcode",
    "collider_flutter_premium_theme_market",
    "collider_flutter 091826 GROK",
    "collider_flutter",
    "Collider_source_v8.4",
    "collider-source-Mimo",
    "collider_source_builds\\restore_live",
    "collider_source_builds\\main_v920",
    "collider_source_builds\\live_916h",
]

print(f"{'candidate':<58} {'lang':<7} {'src files':>9} {'src lines':>9} {'newest src':>12}")
print("-" * 100)
for c in cands:
    root = os.path.join(DOCS, c)
    if not os.path.isdir(root):
        print(f"{c:<58} MISSING")
        continue
    counts = {".dart": [0, 0], ".ts": [0, 0], ".tsx": [0, 0], ".py": [0, 0]}
    newest = 0
    for dp, dns, fns in os.walk(root):
        dns[:] = [d for d in dns if d not in SKIP_DIRS and not d.startswith(".")]
        for fn in fns:
            ext = os.path.splitext(fn)[1]
            if ext not in counts:
                continue
            fp = os.path.join(dp, fn)
            try:
                st = os.stat(fp)
            except OSError:
                continue
            counts[ext][0] += 1
            newest = max(newest, st.st_mtime)
            if st.st_size < 2_000_000:
                try:
                    with open(fp, "r", encoding="utf-8", errors="ignore") as f:
                        counts[ext][1] += sum(1 for _ in f)
                except OSError:
                    pass
    tot_f = sum(v[0] for v in counts.values())
    tot_l = sum(v[1] for v in counts.values())
    if counts[".dart"][0]:
        lang = "flutter"
    elif counts[".ts"][0] or counts[".tsx"][0]:
        lang = "expo"
    else:
        lang = "py/other"
    nd = datetime.datetime.fromtimestamp(newest).strftime("%Y-%m-%d") if newest else "-"
    print(f"{c:<58} {lang:<7} {tot_f:>9} {tot_l:>9} {nd:>12}")
