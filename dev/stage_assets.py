"""Stage the new evidence into the review's assets folder."""
import os, shutil

DOCS = r"C:\Users\D\Documents"
DEV = os.path.join(DOCS, "collider_flutter_ARGON_8474", "dev")
ROOT = os.path.join(DOCS, "Collider_Review_2026-10-30")
ASSETS = os.path.join(ROOT, "assets")
os.makedirs(ASSETS, exist_ok=True)

# (source file, destination name)
jobs = []

# The blank-screen proof: keyless vs one dummy define, same commit.
jobs.append((os.path.join(DEV, "coldstart", "gh_main_keyless.png"), "ghmain_keyless_BLANK.png"))
jobs.append((os.path.join(DEV, "diag_ghmain_key", "02_semantics.png"), "ghmain_dummykey_RENDERS.png"))
jobs.append((os.path.join(DEV, "coldstart", "gh_main_9d86.png"), "ghmain_dummykey_cold.png"))

# Every newly captured state.
SHOTS = {
    "shots_gh_main_9d86": "ghmain",
    "shots_gh_v920o1": "gh920o1",
    "shots_gh_v920n": "gh920n",
    "shots_gh_mvl": "ghmvl",
    "shots_commandcode": "cmd",
    "shots_claude0927": "cl0927",
    "shots_argon6420": "ar6420",
    "shots_flash5180": "fl5180",
    "shots_deepseek": "deepsk",
    "shots_flash41923": "fl41923",
}
for folder, prefix in SHOTS.items():
    d = os.path.join(DEV, folder)
    if not os.path.isdir(d):
        print("missing folder:", folder)
        continue
    for fn in sorted(os.listdir(d)):
        if fn.lower().endswith(".png"):
            jobs.append((os.path.join(d, fn), f"{prefix}_{fn}"))

n = 0
for src, name in jobs:
    if not os.path.exists(src):
        print("  skip (absent):", name)
        continue
    dst = os.path.join(ASSETS, name)
    shutil.copy2(src, dst)
    n += 1

print(f"staged {n} files into {ASSETS}")
print("total assets now:", len(os.listdir(ASSETS)))
