"""Scan every remote branch of collider-source for provider secrets committed
in source, as `String.fromEnvironment(..., defaultValue: '<secret>')`.

Reports BRANCH, FILE, LINE and the kind of secret. NEVER prints the value:
it prints only a length and a SHA-256 prefix so two branches can be compared
without exposing anything.
"""
import hashlib, re, subprocess

REPO = r"C:\Users\D\Documents\collider-source-Mimo"

# name -> (pattern that matches the define line, kind)
PATTERNS = [
    ("CRAZYROUTER_KEY", "crazyrouter"),
    ("NVIDIA_KEY", "nvidia"),
    ("COMMANDCODE_KEY", "commandcode"),
    ("OPENCODE_KEY", "opencode"),
    ("MINIMAX_KEY", "minimax"),
    ("VERCEL_KEY", "vercel"),
]

DEF_RE = re.compile(
    r"String\.fromEnvironment\(\s*'([A-Z_]*(?:KEY|TOKEN|SECRET)[A-Z_]*)'\s*,\s*defaultValue:\s*'([^']+)'",
)

branches = subprocess.run(
    ["git", "-C", REPO, "for-each-ref", "--format=%(refname:short)", "refs/remotes/origin"],
    capture_output=True, text=True).stdout.split()

seen = {}
for br in branches:
    if br.endswith("/HEAD"):
        continue
    files = subprocess.run(
        ["git", "-C", REPO, "ls-tree", "-r", "--name-only", br],
        capture_output=True, text=True).stdout.splitlines()
    hits = []
    for f in files:
        if not f.endswith(".dart"):
            continue
        blob = subprocess.run(["git", "-C", REPO, "show", f"{br}:{f}"],
                              capture_output=True, text=True, errors="replace").stdout
        for i, line in enumerate(blob.splitlines(), 1):
            m = DEF_RE.search(line)
            if m:
                name, val = m.group(1), m.group(2)
                fp = hashlib.sha256(val.encode()).hexdigest()[:8]
                hits.append((f, i, name, len(val), fp))
    if hits:
        seen[br] = hits

if not seen:
    print("no hardcoded provider secrets found in any remote branch")
else:
    print("BRANCHES WITH SECRETS COMMITTED IN SOURCE")
    print("-" * 92)
    for br, hits in sorted(seen.items()):
        print(f"\n{br}")
        for f, i, name, ln, fp in hits:
            print(f"   {f}:{i}  {name}  len={ln}  sha256[:8]={fp}")
    print("\n(secret values are NOT printed; sha256 prefixes let you compare across branches)")

# Which branches are clean of the pattern?
clean = [b for b in branches if not b.endswith("/HEAD") and b not in seen]
print("\nbranches with NO hardcoded defaultValue secret:", ", ".join(sorted(clean)))
