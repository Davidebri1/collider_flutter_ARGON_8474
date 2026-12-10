"""Precise check of the spec rows the regex census could not settle.

Searches the WHOLE lib (not just features/smartgen) for each row and prints
the actual lines, so the canvas states verified facts rather than regex hits.
"""
import os, re

DOCS = r"C:\Users\D\Documents"
WTS = os.path.join(DOCS, "collider_source_builds")

REFS = [
    ("NEW main 9d86a02", os.path.join(WTS, "gh_main_9d86", "lib")),
    ("restore-live 7c7b940", os.path.join(WTS, "restore_live", "lib")),
    ("live v9.1.6h", os.path.join(WTS, "live_916h", "lib")),
    ("ARGON 8474", os.path.join(DOCS, "collider_flutter_ARGON_8474", "lib")),
    ("commandcode", os.path.join(DOCS, "collider_commandcode", "lib")),
]

CHECKS = [
    ("R11 custom fields", r"customField|custom_field|CustomField"),
    ("R13 parent/child link", r"parentId|parent_id|parentCard|linkedCard|linkTo"),
    ("R14 sortable column", r"sortColumn|_sortKey|sortBy|sortField|onSort"),
    ("R15 filterable column", r"filterColumn|filterField|_activeFilter|onFilter|filterBy"),
    ("R17 multi-select", r"_selected|multiSelect|selectedIds|selected_count|selectionCount"),
    ("-- type conversion", r"convertTo|convertType|typeConversion|asType|changeType"),
    ("-- column headers", r"columnHeader|tableHeader|datatable|DataTable|DataColumn"),
    ("-- table/grid view", r"\bTable\b|GridView|DataTableView|tableView"),
]


def lines_with(root, rx, limit=6):
    out = []
    rx = re.compile(rx)
    for dp, _, fns in os.walk(root):
        for fn in fns:
            if not fn.endswith(".dart"):
                continue
            p = os.path.join(dp, fn)
            try:
                with open(p, "r", encoding="utf-8", errors="replace") as f:
                    for i, ln in enumerate(f, 1):
                        if rx.search(ln):
                            out.append(f"{fn}:{i}: {ln.strip()[:100]}")
                            if len(out) >= limit:
                                return out
            except Exception:
                pass
    return out


for label, rx in CHECKS:
    print(f"\n### {label}")
    for name, root in REFS:
        if not os.path.isdir(root):
            print(f"  {name}: MISSING")
            continue
        hits = lines_with(root, rx)
        if hits:
            print(f"  {name}: {len(hits)} hit(s)")
            for h in hits[:4]:
                print(f"      {h}")
        else:
            print(f"  {name}: -- none --")
