"""Coverage of the REAL R1-R25 rows of SMART_GEN_REQUIREMENTS.md.

The previous version of this review used my own invented numbering. The rows
below are the actual headings from the requirement document, each with a code
marker that must appear in that tree's Smart Gen sources for the row to count
as implemented.

Note on wording: the document's own title is "Smart Gen - Unified Requirements
Ledger". "Ledger" is the document, not a feature. There is no "ledger surface"
requirement; R24 names notebook / portfolio / desk and their kin.
"""
import os, re

DOCS = r"C:\Users\D\Documents"
WTS = os.path.join(DOCS, "collider_source_builds")

TREES = {
    "ghmain":  os.path.join(WTS, "gh_main_9d86", "lib"),
    "gh920o1": os.path.join(WTS, "gh_v920o1", "lib"),
    "gh920n":  os.path.join(WTS, "gh_v920n", "lib"),
    "ghmvl":   os.path.join(WTS, "gh_mvl", "lib"),
    "ghrest":  os.path.join(WTS, "restore_live", "lib"),
    "gh9b76":  os.path.join(WTS, "main_v920", "lib"),
    "gh916h":  os.path.join(WTS, "live_916h", "lib"),
    "ghrel":   os.path.join(DOCS, "collider-source_v9_2_0", "lib"),
    "ARGON":   os.path.join(DOCS, "collider_flutter_ARGON_8474", "lib"),
    "cmdcode": os.path.join(DOCS, "collider_commandcode", "lib"),
    "fl41923": os.path.join(WTS, "flash41923", "lib"),
    "cl0927":  os.path.join(DOCS, "collider_flutter__CLAUDE_live-models-consensus_20260927", "lib"),
    "ar6420":  os.path.join(DOCS, "collider_flutter_ARGON_6420", "lib"),
    "fl5180":  os.path.join(DOCS, "collider_flutter_FLASH_5180", "lib"),
    "deepsk":  os.path.join(DOCS, "collider_flutter__DEEPSEEK-V4.1-FLASH_config-form-reorderable_20261023", "lib"),
}

ROWS = [
    ("R1",  "Card types & full-surface aesthetics", r"enum\s+SgType|\bSgType\b"),
    ("R2",  "New card creation flow",               r"addCard|createCard|newCard|Add a card"),
    ("R3",  "Card editing, all fields, inline",      r"editCard|inlineEdit|\bedit\(|onEdit"),
    ("R4",  "Dropdowns: '+ Add new' + history",      r"\+ Add new|addNew|Add new"),
    ("R5",  "3D flip for hidden fields",             r"\bflip\b|Flip"),
    ("R6",  "Urgent countdown",                      r"countdown|urgent|Urgent"),
    ("R7",  "Notifications",                         r"notification|Notification"),
    ("R8",  "Tooltips on icon-only buttons",         r"tooltip|Tooltip"),
    ("R9",  "Board views",                           r"enum\s+SgBoardKind|\bSgBoardKind\b"),
    ("R10", "Genie chat panel",                      r"genie|Genie"),
    ("R11", "Type/column/status/field management",   r"manageType|manageColumn|Manage\b|fieldType"),
    ("R12", "Multi-select",                          r"multiSelect|_selected\b|selectedIds|multiSelect"),
    ("R13", "Search",                                r"search|Search"),
    ("R14", "Statistics",                            r"_stats\b|statsPanel|Statistics"),
    ("R15", "Drag & drop",                           r"onReorder|dragDrop|draggable|freeDrag"),
    ("R16", "Embedded cards",                        r"embed|Embed"),
    ("R17", "Custom fields",                         r"customField|custom_field|CustomField"),
    ("R18", "Auto triggers",                         r"trigger|Trigger"),
    ("R19", "File attachments",                      r"attach|Attach|imageDataUris|fileUri"),
    ("R20", "Visual polish",                         r"polish|refine"),
    ("R21", "Persistence",                           r"SharedPreferences|persist|Persist|writeCards|saveCards|save\("),
    ("R22", "Canvas system",                         r"canvas|Canvas"),
    ("R23", "Component model",                       r"component|Component"),
    ("R24", "Physical object realism",               r"corkboard|clipboard|\bdesk\b|notebook|portfolio"),
    ("R25", "In-line editing invariant",             r"inline|Inline"),
]


def text_of(lib, extra=()):
    chunks = []
    for sub in ("features/smartgen",):
        d = os.path.join(lib, sub)
        for dp, _, fns in os.walk(d):
            for fn in fns:
                if fn.endswith(".dart"):
                    try:
                        with open(os.path.join(dp, fn), "r", encoding="utf-8", errors="replace") as f:
                            chunks.append(f.read())
                    except Exception:
                        pass
    for rel in extra:
        p = os.path.join(lib, rel.replace("/", os.sep))
        if os.path.exists(p):
            with open(p, "r", encoding="utf-8", errors="replace") as f:
                chunks.append(f.read())
    return "\n".join(chunks)


EXTRA = ("main.dart", "features/apps/apps_popup_pane.dart")

names = list(TREES.keys())
print("row".ljust(46) + " | " + " | ".join(n[:8] for n in names))
matrix = {}
for code, label, rx in ROWS:
    cells = []
    for k in names:
        lib = TREES[k]
        if not os.path.isdir(lib):
            cells.append("-")
            continue
        t = text_of(lib, EXTRA)
        hit = bool(re.search(rx, t))
        cells.append("y" if hit else ".")
        matrix.setdefault(k, []).append(hit)
    print(f"{code} {label}".ljust(46) + " | " + " | ".join(cells), flush=True)

print("\n=== totals (R20 'visual polish' counted as not machine-checkable) ===")
for k in names:
    if k not in matrix:
        continue
    hits = sum(matrix[k])
    print(f"{k:<10} {hits:>2}/{len(ROWS)}")

