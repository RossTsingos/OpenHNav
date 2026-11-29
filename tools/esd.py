#!/usr/bin/env python3
"""Parser for MMI 3G `.esd` engineering-screen definitions.

`.esd` files are the plain-text definitions behind the green engineering menu.
`de.audi.parser.ScreenParser` in `lsd.jxe` reads them from the directory named
by the JVM property `de.audi.tghu.engineering.base_dir` (on our firmware,
`/HBpersistence/engdefs` — see docs/08 §4.1).

Grammar, as observed across the 155 screens in our `efs-system`:

    screen <Id> <Parent>
    <widget>                       # choice | keyValue | table | button
                                   # | slider | script | job | export
       value [int] per <domain> 0xADDRESS ["arg"]
       value       sys <n> 0xCMD  "/path/to/script.sh"
       label  "text"
       format <width> <hex|dec|...>
       poll   <n>
       maxrows/columns/content/scope/export/orientation ...

Two distinct binding kinds share the `value` keyword:

  `per <domain> 0xADDRESS`  — a *persistence item* reference. Domain 1
      dominates (application/unit items); domain 3 is the CAN/vehicle domain;
      0,2,4,5,7 are rarer on our build, and domain 8 appears only on HN+.
  `sys <n> 0xCMD ["arg"]`   — a *system command*. `0x0100` is "run this
      script", with the absolute path as its argument; `0x003` appears once
      with an empty argument. See docs/10 §4.

**A `.esd` is only a _view_** — it declares a widget bound to an address. It
does not implement the behaviour behind it, and its presence does not prove the
backing item exists in a given build. Persistence item IDs are **not stable
across builds**: "handsfree activity" is `per 1 0x000F0022` on our firmware and
`per 1 0x0006003B` on HN+. See docs/08 §2 and docs/10 §2.

Encoding: some files contain non-UTF-8 bytes (and trailing 0xff flash padding
when extracted by tools/f3s.py). Decoded latin-1, which cannot fail.

Usage:
  esd.py map     <dir> [--csv]      one row per widget: screen, type, per, addr, label
  esd.py tree    <dir>              screen -> parent hierarchy
  esd.py addrs   <dir> [--domain N] address map, sorted, with the screens using each
  esd.py diff    <dirA> <dirB>      compare two corpora (e.g. HNav vs HN+)
  esd.py grep    <dir> <regex>      screens whose text matches
"""
import argparse
import os
import re
import sys
from collections import defaultdict

WIDGETS = {"choice", "keyValue", "table", "button", "slider", "script", "job",
           "export"}

# An unquoted id is a real screen declaration. `screen "Version"` inside an
# `export` block is a *reference*, not a declaration, and must not be matched
# (it previously clobbered AAAVersion.esd's screen id with `"EepromFlags"`).
RE_SCREEN = re.compile(r"^\s*screen\s+([^\"\s]+)(?:\s+([^\"\s]+))?\s*$", re.I)
RE_VALUE = re.compile(
    r"^\s*value\s+(?:(int|string|bool)\s+)?per\s+(\d+)\s+(0x[0-9A-Fa-f]+)"
    r"(?:\s+\"([^\"]*)\")?", re.I)
RE_VALUE_SYS = re.compile(
    r"^\s*value\s+sys\s+(\d+)\s+(0x[0-9A-Fa-f]+)"
    r"(?:\s+\"([^\"]*)\")?", re.I)
# `table` widgets bind with `content per <d> 0x...`, not `value per ...`.
# Missing this hid every table binding, including `per 1 0x000F0023`
# ("BT HW SW info") — see docs/10 §2.
RE_CONTENT = re.compile(
    r"^\s*content\s+per\s+(\d+)\s+(0x[0-9A-Fa-f]+)"
    r"(?:\s+\"([^\"]*)\")?", re.I)
RE_LABEL = re.compile(r"^\s*label\s+\"([^\"]*)\"", re.I)
RE_SIMPLE = re.compile(r"^\s*([a-zA-Z][a-zA-Z0-9_]*)\s*(.*)$")


def read(path):
    with open(path, "rb") as f:
        raw = f.read()
    # tools/f3s.py extraction may leave trailing flash padding
    raw = raw.rstrip(b"\xff").rstrip(b"\x00")
    return raw.decode("latin-1")


def parse(path):
    """Return {'file','screen','parent','widgets':[...]} for one .esd file."""
    out = {"file": os.path.basename(path), "screen": None, "parent": None,
           "widgets": []}
    cur = None
    for line in read(path).splitlines():
        if not line.strip() or line.lstrip().startswith("#"):
            continue

        m = RE_SCREEN.match(line)
        if m and out["screen"] is None and line.lstrip().lower().startswith(
                "screen"):
            out["screen"], out["parent"] = m.group(1), m.group(2)
            continue

        kw = RE_SIMPLE.match(line)
        if kw and kw.group(1) in WIDGETS:
            cur = {"type": kw.group(1), "per": None, "addr": None,
                   "label": None, "arg": None, "attrs": {}}
            out["widgets"].append(cur)
            continue

        if cur is None:
            continue

        m = RE_VALUE.match(line)
        if m:
            cur["per"] = int(m.group(2))
            cur["addr"] = m.group(3).lower()
            if m.group(4):
                cur["arg"] = m.group(4)
            continue

        m = RE_VALUE_SYS.match(line)
        if m:
            cur["per"] = "sys" + m.group(1)
            cur["addr"] = m.group(2).lower()
            if m.group(3):
                cur["arg"] = m.group(3)
            continue

        m = RE_CONTENT.match(line)
        if m:
            cur["per"] = int(m.group(1))
            cur["addr"] = m.group(2).lower()
            if m.group(3):
                cur["arg"] = m.group(3)
            continue

        m = RE_LABEL.match(line)
        if m:
            cur["label"] = m.group(1)
            continue

        if kw:
            cur["attrs"][kw.group(1)] = kw.group(2).strip()
    return out


def load(d):
    files = sorted(f for f in os.listdir(d) if f.lower().endswith(".esd"))
    return [parse(os.path.join(d, f)) for f in files]


def main():
    ap = argparse.ArgumentParser(
        description=__doc__,
        formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("cmd", choices=["map", "tree", "addrs", "diff", "grep"])
    ap.add_argument("dir")
    ap.add_argument("arg2", nargs="?")
    ap.add_argument("--csv", action="store_true")
    ap.add_argument("--domain", type=int)
    a = ap.parse_args()

    if a.cmd == "diff":
        if not a.arg2:
            ap.error("diff needs two directories")
        A = {s["file"]: s for s in load(a.dir)}
        B = {s["file"]: s for s in load(a.arg2)}
        onlyA = sorted(set(A) - set(B))
        onlyB = sorted(set(B) - set(A))
        print(f"A = {a.dir}  ({len(A)} screens)")
        print(f"B = {a.arg2}  ({len(B)} screens)\n")
        print(f"--- only in A ({len(onlyA)}) ---")
        for f in onlyA:
            print(f"  {f}")
        print(f"\n--- only in B ({len(onlyB)}) ---")
        for f in onlyB:
            print(f"  {f}")
        # widget-level differences in shared files
        print("\n--- shared files whose widget bindings differ ---")
        for f in sorted(set(A) & set(B)):
            ka = {(w["type"], w["per"], w["addr"], w["label"])
                  for w in A[f]["widgets"]}
            kb = {(w["type"], w["per"], w["addr"], w["label"])
                  for w in B[f]["widgets"]}
            if ka != kb:
                print(f"  {f}")
                for w in sorted(kb - ka, key=str):
                    print(f"      B-only: {w[0]:<9} per {w[1]} {w[2]}  {w[3]!r}")
                for w in sorted(ka - kb, key=str):
                    print(f"      A-only: {w[0]:<9} per {w[1]} {w[2]}  {w[3]!r}")
        return 0

    screens = load(a.dir)

    if a.cmd == "map":
        rows = []
        for s in screens:
            for w in s["widgets"]:
                rows.append((s["screen"] or "?", s["parent"] or "", w["type"],
                             "" if w["per"] is None else str(w["per"]),
                             w["addr"] or "", w["label"] or w["arg"] or "",
                             s["file"]))
        if a.csv:
            print("screen,parent,widget,per,address,label,file")
            for r in rows:
                print(",".join('"' + c.replace('"', '""') + '"' for c in r))
        else:
            print(f"{'screen':<28} {'wid':<9} {'per':<4} {'address':<12} label")
            for r in sorted(rows):
                print(f"{r[0]:<28} {r[2]:<9} {r[3]:<4} {r[4]:<12} {r[5]}")
        print(f"\n{len(screens)} screens, {len(rows)} widgets", file=sys.stderr)
        return 0

    if a.cmd == "tree":
        kids = defaultdict(list)
        known = set()
        for s in screens:
            known.add(s["screen"])
        for s in screens:
            # `Main.esd` declares `screen Main Main` — the root is its own
            # parent. Treat a self-parent as a root rather than filing it as
            # its own child, which orphans it and every screen beneath it.
            kids[None if s["parent"] == s["screen"] else s["parent"]].append(s)

        roots = sorted({p for p in kids if p not in known},
                       key=lambda x: (x is not None, x or ""))
        seen = set()

        def walk(name, depth):
            for s in sorted(kids.get(name, []),
                            key=lambda x: x["screen"] or ""):
                n = len(s["widgets"])
                dup = "  (already shown)" if s["screen"] in seen else ""
                print(f"{'  ' * depth}{s['screen']}"
                      f"{f'  [{n}]' if n else ''}{dup}")
                if dup:
                    continue
                seen.add(s["screen"])
                walk(s["screen"], depth + 1)

        for r in roots:
            print(f"({r if r is not None else 'top level'})"
                  f"{'  <- parent not defined in this corpus' if r else ''}")
            walk(r, 1)

        # `None` lands in `known` for any file with no parseable screen
        # declaration (HN+'s `origin.esd` is one), so sort defensively.
        missing = sorted(known - seen, key=lambda x: (x is None, x or ""))
        if missing:
            print(f"\nUNREACHABLE from any root ({len(missing)}) — these name a"
                  f" parent that exists but is itself unreachable:")
            for m in missing:
                print(f"  {m}")
        print(f"\n{len(seen)}/{len(known)} distinct screen ids reachable",
              file=sys.stderr)
        return 0

    if a.cmd == "addrs":
        seen = defaultdict(lambda: {"labels": set(), "screens": set(),
                                    "types": set()})
        for s in screens:
            for w in s["widgets"]:
                if w["addr"] is None:
                    continue
                if a.domain is not None and w["per"] != a.domain:
                    continue
                e = seen[(w["per"], w["addr"])]
                if w["label"]:
                    e["labels"].add(w["label"])
                e["screens"].add(s["screen"] or s["file"])
                e["types"].add(w["type"])
        print(f"{'per':<4} {'address':<12} {'widget':<10} {'screen':<26} label")
        for (per, addr) in sorted(seen, key=lambda k: (str(k[0]), k[1])):
            e = seen[(per, addr)]
            print(f"{per:<4} {addr:<12} {'/'.join(sorted(e['types'])):<10} "
                  f"{'/'.join(sorted(e['screens']))[:26]:<26} "
                  f"{' | '.join(sorted(e['labels']))}")
        print(f"\n{len(seen)} distinct persistence items", file=sys.stderr)
        return 0

    if a.cmd == "grep":
        if not a.arg2:
            ap.error("grep needs a regex")
        rx = re.compile(a.arg2, re.I)
        for s in screens:
            hits = [w for w in s["widgets"]
                    if rx.search(w["label"] or "") or rx.search(w["addr"] or "")
                    or rx.search(w["arg"] or "")]
            if rx.search(s["screen"] or "") or hits:
                print(f"=== {s['file']}  screen {s['screen']} "
                      f"(parent {s['parent']}) ===")
                for w in hits:
                    print(f"    {w['type']:<9} per {w['per']} {w['addr']}  "
                          f"{w['label'] or w['arg']!r}")
        return 0


if __name__ == "__main__":
    sys.exit(main())
