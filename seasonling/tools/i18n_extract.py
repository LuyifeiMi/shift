"""List every Chinese string literal in scripts/*.gd and design.json seal names.

    python tools/i18n_extract.py            # report strings missing from assets/i18n/en.json
    python tools/i18n_extract.py --dump     # print all of them as a JSON skeleton

The game looks up English text by the exact Chinese string (WorldState.t), so the
Chinese source stays readable and nothing needs a separate key.
"""
import glob
import json
import os
import re
import sys

sys.stdout.reconfigure(encoding="utf-8")

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
CJK = re.compile(r"[　-〿一-鿿＀-￯]")
LITERAL = re.compile(r'"((?:[^"\\\n]|\\.)*)"')


def unescape(s):
    # GDScript string escapes used in this project are a subset of JSON's.
    return json.loads('"' + s + '"')


def strings():
    found = []
    for path in sorted(glob.glob(os.path.join(ROOT, "scripts", "*.gd"))):
        for line in open(path, encoding="utf-8"):
            if line.lstrip().startswith("#"):
                continue
            for m in LITERAL.finditer(line):
                s = unescape(m.group(1))
                if CJK.search(s) and s not in found:
                    found.append(s)
    design = json.load(open(os.path.join(ROOT, "assets", "levels", "design.json"), encoding="utf-8"))
    for seal in design.get("seals", []):
        for key in ("name",):
            if seal.get(key) and seal[key] not in found:
                found.append(seal[key])
    return found


def main():
    found = strings()
    table_path = os.path.join(ROOT, "assets", "i18n", "en.json")
    table = json.load(open(table_path, encoding="utf-8")) if os.path.exists(table_path) else {}
    if "--dump" in sys.argv:
        print(json.dumps({s: table.get(s, "") for s in found}, ensure_ascii=False, indent=1))
        return
    missing = [s for s in found if s not in table]
    print(f"{len(found)} strings, {len(missing)} without English")
    for s in missing:
        print("  ", s)
    sys.exit(1 if missing else 0)


if __name__ == "__main__":
    main()
