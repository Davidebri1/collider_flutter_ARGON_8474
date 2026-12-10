"""Final numbers for the canvas: spec-row verification, verification rig, depth."""
import os, re

DOCS = r"C:\Users\D\Documents"
WTS = os.path.join(DOCS, "collider_source_builds")

TREES = {
    "gh main 9d86a02":      os.path.join(WTS, "gh_main_9d86"),
    "gh deploy/v920o1":     os.path.join(WTS, "gh_v920o1"),
    "gh deploy/v920n":      os.path.join(WTS, "gh_v920n"),
    "gh main-vs-live":      os.path.join(WTS, "gh_mvl"),
    "gh restore-live":      os.path.join(WTS, "restore_live"),
    "gh old main 9b76d0c":  os.path.join(WTS, "main_v920"),
    "gh live v9.1.6h":      os.path.join(WTS, "live_916h"),
    "gh release a9b13a2":   os.path.join(DOCS, "collider-source_v9_2_0"),
    "ARGON 8474":           os.path.join(DOCS, "collider_flutter_ARGON_8474"),
    "commandcode":          os.path.join(DOCS, "collider_commandcode"),
    "flash41923":           os.path.join(WTS, "flash41923"),
    "claude0927":           os.path.join(DOCS, "collider_flutter__CLAUDE_live-models-consensus_20260927"),
    "argon6420":            os.path.join(DOCS, "collider_flutter_ARGON_6420"),
    "flash5180":            os.path.join(DOCS, "collider_flutter_FLASH_5180"),
    "deepseek":             os.path.join(DOCS, "collider_flutter__DEEPSEEK-V4.1-FLASH_config-form-reorderable_20261023"),
}

# The 25 numbered requirements of SMART_GEN_REQUIREMENTS.md, each reduced to a
# code marker that must appear in that tree's smartgen sources.
ROWS = [
    ("R2",  "typed card kinds (enum SgType)",     r"enum\s+SgType"),
    ("R3",  "card kind: artifact",                r"\bartifact\b"),
    ("R4",  "card kind: task",                    r"\btask\b"),
    ("R5",  "card kind: reminder",                r"\breminder\b"),
    ("R6",  "card kind: project",                 r"\bproject\b"),
    ("R7",  "card kind: memory",                  r"\bmemory\b"),
    ("R8",  "board kinds (enum SgBoardKind)",     r"enum\s+SgBoardKind"),
    ("R9",  "embeds",                             r"\bembed"),
    ("R10", "triggers",                           r"\btrigger"),
    ("R11", "custom fields",                      r"customField|custom_field"),
    ("R12", "due dates",                          r"dueDate|due_date|\bdue\b"),
    ("R13", "parent / child links",               r"parentId|parent_id|linkedCard"),
    ("R14", "sortable columns",                   r"sortColumn|_sortKey|sortBy|onSort"),
    ("R15", "filterable columns",                 r"filterColumn|_activeFilter|onFilter|filterBy"),
    ("R16", "overdue marking",                    r"overdue"),
    ("R17", "multi-select",                       r"multiSelect|_selected\b|selectedIds"),
    ("R18", "statistics panel",                   r"_stats\b|statsPanel"),
    ("R19", "calendar surface",                   r"calendar"),
    ("R20", "notebook surface",                   r"notebook"),
    ("R21", "swimlane surface",                   r"swimlane|swimLane"),
    ("R22", "desk surface",                       r"\bdesk\b"),
    ("R23", "corkboard surface",                  r"corkboard|corkBoard"),
    ("R24", "clipboard / physical board surfaces",r"clipboard"),
    ("R25", "ledger / journal surface",           r"ledger"),
]


def sg_text(lib):
    chunks = []
    d = os.path.join(lib, "features", "smartgen")
    for dp, _, fns in os.walk(d):
        for fn in fns:
            if fn.endswith(".dart"):
                try:
                    with open(os.path.join(dp, fn), "r", encoding="utf-8", errors="replace") as f:
                        chunks.append(f.read())
                except Exception:
                    pass
    return "\n".join(chunks)


def counts(root):
    lib = os.path.join(root, "lib")
    dart = []
    for dp, _, fns in os.walk(lib):
        for fn in fns:
            if fn.endswith(".dart"):
                dart.append(os.path.join(dp, fn))
    b = sum(os.path.getsize(p) for p in dart)
    tests = []
    for dp, _, fns in os.walk(os.path.join(root, "test")):
        for fn in fns:
            if fn.endswith(".dart"):
                tests.append(os.path.join(dp, fn))
    tools = []
    for sub in ("tool", "tools"):
        td = os.path.join(root, sub)
        if os.path.isdir(td):
            for dp, _, fns in os.walk(td):
                for fn in fns:
                    if fn.endswith((".py", ".sh", ".js", ".dart")):
                        tools.append(os.path.join(dp, fn))
    docs = []
    for sub in ("docs",):
        dd = os.path.join(root, sub)
        if os.path.isdir(dd):
            for dp, _, fns in os.walk(dd):
                for fn in fns:
                    if fn.endswith(".md"):
                        docs.append(os.path.join(dp, fn))
    return len(dart), b, len(tests), len(tools), len(docs), len(sg_text(lib))


print("=== depth + verification rig ===")
print(f"{'tree':<22} {'libdart':>8} {'libbytes':>10} {'tests':>6} {'tool_scripts':>13} {'md_docs':>8} {'sg_bytes':>9}")
for k, r in TREES.items():
    if not os.path.isdir(os.path.join(r, "lib")):
        print(f"{k:<22} MISSING")
        continue
    n, b, t, to, d, sg = counts(r)
    print(f"{k:<22} {n:>8} {b:>10} {t:>6} {to:>13} {d:>8} {sg:>9}")

print("\n=== R1-R25 coverage (y = code marker found) ===")
names = list(TREES.keys())
print("row".ljust(44) + " | " + " | ".join(n[:8] for n in names))
for code, label, rx in ROWS:
    row = f"{code} {label}".ljust(44) + " | "
    cells = []
    for k in names:
        lib = os.path.join(TREES[k], "lib")
        if not os.path.isdir(lib):
            cells.append("-")
            continue
        cells.append("y" if re.search(rx, sg_text(lib), re.I) else ".")
    print(row + " | ".join(cells), flush=True)

print("\n=== coverage totals ===")
for k in names:
    lib = os.path.join(TREES[k], "lib")
    if not os.path.isdir(lib):
        continue
    t = sg_text(lib)
    hits = sum(1 for _, _, rx in ROWS if re.search(rx, t, re.I))
    print(f"{k:<22} {hits}/{len(ROWS)} rows have a code marker")
