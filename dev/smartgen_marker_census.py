"""Feature-marker census for Smart Gen across every Collider state.

Each marker is a literal that must appear in the state's smartgen sources.
The output is the evidence table behind the R1-R25 comparison on the canvas.
"""
import os, re, sys

DOCS = r"C:\Users\D\Documents"
WTS = os.path.join(DOCS, "collider_source_builds")

REFS = {
    "gh_main_9d86 (main 31 Oct, tag v9.2.0-smartgen)": os.path.join(WTS, "gh_main_9d86", "lib"),
    "gh_v920n (deploy/v920n)": os.path.join(WTS, "gh_v920n", "lib"),
    "gh_v920o1 (deploy/v920o1)": os.path.join(WTS, "gh_v920o1", "lib"),
    "restore_live (cursor/restore-live-screens-78be)": os.path.join(WTS, "restore_live", "lib"),
    "main_v920 (old main 9b76d0c)": os.path.join(WTS, "main_v920", "lib"),
    "live_916h (collider-9.1.6h-live)": os.path.join(WTS, "live_916h", "lib"),
    "release_v920 (release/v9.2.0-smartgen a9b13a2)": os.path.join(DOCS, "collider-source_v9_2_0", "lib"),
    "ARGON 8474": os.path.join(DOCS, "collider_flutter_ARGON_8474", "lib"),
    "commandcode": os.path.join(DOCS, "collider_commandcode", "lib"),
    "flash41923": os.path.join(WTS, "flash41923", "lib"),
    "claude0927": os.path.join(DOCS, "collider_flutter__CLAUDE_live-models-consensus_20260927", "lib"),
    "argon6420": os.path.join(DOCS, "collider_flutter_ARGON_6420", "lib"),
    "flash5180": os.path.join(DOCS, "collider_flutter_FLASH_5180", "lib"),
    "deepseek": os.path.join(DOCS, "collider_flutter__DEEPSEEK-V4.1-FLASH_config-form-reorderable_20261023", "lib"),
}

# (label, regex over the whole lib, requirement it evidences)
MARKERS = [
    ("R2  typed cards (enum SgType)",        r"enum\s+SgType"),
    ("R3  card type: artifact",              r"artifact"),
    ("R4  card type: task",                  r"task"),
    ("R5  card type: reminder",              r"reminder"),
    ("R6  card type: project",               r"project"),
    ("R7  card type: memory",                r"memory"),
    ("R8  board kinds (enum SgBoardKind)",   r"enum\s+SgBoardKind"),
    ("R9  embeds",                           r"\bembeds?\b"),
    ("R10 triggers",                         r"\btriggers?\b"),
    ("R11 custom fields",                    r"customField|custom_field"),
    ("R12 due dates",                        r"dueDate|due_date"),
    ("R13 parent/child links",               r"parentId|parent_id"),
    ("R14 sortable columns",                 r"sortColumn|sortable|sortBy"),
    ("R15 filterable columns",               r"filterColumn|filterable|filters"),
    ("R16 overdue marking",                  r"overdue"),
    ("R17 multi-select",                     r"multiSelect|selectedIds|selected_count"),
    ("R18 statistics panel",                 r"stats|_stats"),
    ("R19 calendar view",                    r"calendar"),
    ("R20 notebook surface",                 r"notebook"),
    ("R21 swimlane surface",                 r"swimlane|swimLane"),
    ("R22 desk surface",                     r"\bdesk\b"),
    ("R23 corkboard surface",                r"corkboard|corkBoard"),
    ("R24 clipboard surface",                r"clipboard"),
    ("R25 ledger surface",                   r"ledger"),
    ("--   binder surface",                  r"binder"),
    ("--   slate surface",                   r"slate"),
    ("--   free-drag",                       r"freeDrag|free_drag|dragToReorder"),
    ("--   type conversion",                 r"convertTo|convert_type|typeConversion"),
    ("--   calendar strip (week row)",       r"calendarStrip|calendar_strip"),
    ("--   generic card only (no types)",    r"class\s+SgCard\b"),
]


def smartgen_text(libroot):
    chunks = []
    for base in ("features/smartgen", "features/smartgen/screens"):
        d = os.path.join(libroot, base.replace("/", os.sep))
        if not os.path.isdir(d):
            continue
        for dp, _, fns in os.walk(d):
            for fn in fns:
                if fn.endswith(".dart"):
                    p = os.path.join(dp, fn)
                    try:
                        with open(p, "r", encoding="utf-8", errors="replace") as f:
                            chunks.append(f.read())
                    except Exception:
                        pass
    return "\n".join(chunks)


def lib_size(libroot):
    n = 0
    b = 0
    for dp, _, fns in os.walk(libroot):
        for fn in fns:
            if fn.endswith(".dart"):
                n += 1
                try:
                    b += os.path.getsize(os.path.join(dp, fn))
                except OSError:
                    pass
    return n, b


def main():
    names = list(REFS.keys())
    print("state | smartgen_files | smartgen_bytes | lib_dart_files | lib_bytes")
    for nm in names:
        root = REFS[nm]
        if not os.path.isdir(root):
            print(f"{nm} | MISSING", flush=True)
            continue
        sg = os.path.join(root, "features", "smartgen")
        fn = bn = 0
        if os.path.isdir(sg):
            for dp, _, fs in os.walk(sg):
                for f in fs:
                    if f.endswith(".dart"):
                        fn += 1
                        bn += os.path.getsize(os.path.join(dp, f))
        ln, lb = lib_size(root)
        print(f"{nm} | {fn} | {bn} | {ln} | {lb}", flush=True)

    print("\n=== MARKERS (y/n) ===")
    header = "marker".ljust(38) + " | " + " | ".join(n.split(" ")[0][:9] for n in names)
    print(header, flush=True)
    for label, rx in MARKERS:
        row = label.ljust(38) + " | "
        cells = []
        for nm in names:
            root = REFS[nm]
            if not os.path.isdir(root):
                cells.append("-")
                continue
            txt = smartgen_text(root)
            cells.append("y" if re.search(rx, txt, re.I) else ".")
        print(row + " | ".join(cells), flush=True)


main()
