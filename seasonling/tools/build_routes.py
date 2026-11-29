"""Collect the explorer bot's output into assets/levels/routes.json and print a softlock report.

    godot --headless --path . --fixed-fps 60 -- --explore OUT.json [season]
    python tools/build_routes.py OUT0.json OUT1.json ...

Each route entry is [x, y, moves_to_goal, next_x, next_y]. Keys are "<season>c" (seal closed,
goal = standing at the seal) and "<season>o" (seal open, goal = the map exit / seed site).
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "levels" / "routes.json"


def clusters(points):
    groups = []
    for p in points:
        for g in groups:
            if any(abs(p[0] - q[0]) < 40 and abs(p[1] - q[1]) < 40 for q in g):
                g.append(p)
                break
        else:
            groups.append([p])
    return groups


def main():
    routes = json.loads(OUT.read_text(encoding="utf-8")) if OUT.exists() else {}
    problems = 0
    for name in sys.argv[1:]:
        for r in json.loads(Path(name).read_text(encoding="utf-8")):
            key = "%d%s" % (r["season"], "o" if r["open"] else "c")
            routes[key] = sorted(r["route"])
            status = "ok" if r["goal_reached"] and not r["traps"] and not r["drop_bad"] else "PROBLEM"
            print(f"{key}: {r['nodes']} spots, goal {'reached' if r['goal_reached'] else 'NOT REACHED'}, "
                  f"{len(r['traps'])} trapped spots, {len(set(map(tuple, r['wedges'])))} wedge spots -> {status}")
            for g in clusters(r["traps"]):
                xs = [p[0] for p in g]
                ys = [p[1] for p in g]
                print(f"    pit x {min(xs)}-{max(xs)}  y {min(ys)}-{max(ys)}  ({len(g)} spots)")
            for w in sorted(set(map(tuple, r["wedges"]))):
                print(f"    wedge at {w}")
            problems += status != "ok"
    OUT.write_text(json.dumps(routes, separators=(",", ":")), encoding="utf-8")
    print(f"wrote {OUT} ({OUT.stat().st_size // 1024} KB), {problems} map(s) with problems")


if __name__ == "__main__":
    main()
