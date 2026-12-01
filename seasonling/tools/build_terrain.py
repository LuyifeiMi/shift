# -*- coding: utf-8 -*-
"""Rebuild collision and the drawn terrain for every map from level.json + design.json.

    python tools/build_terrain.py

The artist's layered paintings are only a terrain reference: build_levels.py traces their
rock layer into level.json. This script then
  1. applies the hand edits in design.json "edits" (fill = add rock, tunnel = dig a passage, room = dig a round chamber),
  2. re-traces the collision outlines,
  3. writes terrain_N.png tiles that the game paints rock, moss and snow from
     (R = distance to open air, G = distance to open air straight above, both x4, capped at 255),
  4. picks spots on top surfaces for plants ("props").
The untouched trace is kept in level.json as "source_contours", so running this again is safe.
Afterwards run tools/seal_spans.py, then the explorer and tools/build_routes.py, then this
script once more so an edited map takes its "reachable" spots from the explorer's routes.
"""
import json
import os
import sys

import cv2
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from level_reach import standing_nodes  # noqa: E402

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "levels")
KEYS = ["spring", "summer", "autumn", "winter", "final"]
H = 720
TRACE = 2
TILE = 2048


def rasterize(contours, width, scale=1):
    mask = np.zeros((H * scale, width * scale), np.uint8)
    for c in contours:
        pts = (np.array(c, np.float32).reshape(-1, 2) * scale).round().astype(np.int32)
        layer = np.zeros_like(mask)
        cv2.fillPoly(layer, [pts], 1)
        mask ^= layer  # outer outlines and cave holes alternate
    return mask


def apply_edits(mask, edits, scale):
    for e in edits:
        if "fill" in e:
            x0, y0, x1, y1 = (int(round(v * scale)) for v in e["fill"])
            mask[y0:y1, x0:x1] = 1
        if "room" in e:
            x, y, r = (int(round(v * scale)) for v in e["room"])
            cv2.circle(mask, (x, y), r, 0, -1)
        if "tunnel" in e:
            pts = (np.array(e["tunnel"], np.float32) * scale).round().astype(np.int32)
            cv2.polylines(mask, [pts.reshape(-1, 1, 2)], False, 0, int(e.get("width", 46) * scale), cv2.LINE_8)
            for p in pts:
                cv2.circle(mask, tuple(int(v) for v in p), int(e.get("width", 46) * scale / 2), 0, -1, cv2.LINE_8)
    return mask


def trace(mask2):
    mask2 = cv2.morphologyEx(mask2, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
    found, _ = cv2.findContours(mask2, cv2.RETR_CCOMP, cv2.CHAIN_APPROX_SIMPLE)
    out = []
    for c in found:
        if cv2.contourArea(c) < 60 * TRACE * TRACE:
            continue
        c = cv2.approxPolyDP(c, 1.2 * TRACE, True)
        if len(c) >= 3:
            out.append([round(float(v) / TRACE, 1) for p in c for v in p[0]])
    return out


def terrain_tiles(solid, key):
    """solid: uint8 mask at world resolution, 1 = rock (collision + ramps)."""
    dist = cv2.distanceTransform(solid, cv2.DIST_L2, 5)
    up = np.zeros(solid.shape, np.float32)
    run = np.zeros(solid.shape[1], np.float32)
    for y in range(solid.shape[0]):
        run = np.where(solid[y] > 0, run + 1, 0)
        up[y] = run
    up[solid == 0] = 0
    r = np.clip(dist * 4, 0, 255).astype(np.uint8)
    g = np.clip(up * 4, 0, 255).astype(np.uint8)
    img = np.dstack([r, g, np.zeros_like(r)])  # R = dist, G = up
    tiles = []
    folder = os.path.join(ROOT, key)
    for f in os.listdir(folder):
        if f.startswith("terrain_") and f.endswith(".png"):
            os.remove(os.path.join(folder, f))
    for i, x in enumerate(range(0, solid.shape[1], TILE)):
        name = "terrain_%d.png" % i
        # PIL, not cv2.imwrite: OpenCV cannot write to non-ASCII paths on Windows.
        Image.fromarray(img[:, x:x + TILE]).save(os.path.join(folder, name), optimize=True)
        tiles.append({"file": name, "x": x})
    return tiles


def props(solid, avoid):
    """Plant spots on fairly flat ground, spread out; avoid seals, spawn and the seed site."""
    nodes = sorted(standing_nodes(solid.astype(bool)))
    by_x = {}
    for x, y in nodes:
        by_x.setdefault(x, []).append(y)
    out = []
    last = {}
    for i, (x, y) in enumerate(nodes):
        if any(abs(x - a) < 110 for a in avoid):
            continue
        # flat: ground 24 px either side within 6 px
        ok = all(any(abs(yy - y) <= 6 for yy in by_x.get(x + dx, [])) for dx in (-24, -16, 16, 24))
        if not ok:
            continue
        band = y // 120
        if x - last.get(band, -999) < 150 + (x * 37 % 90):
            continue
        last[band] = x
        variant = [0, 1, 3, 5, 1, 2, 4][(x // 8) % 7]
        out.append([x, y, variant, 56 + (x * 13 % 40)])
    return out


def reachable_from_routes(index):
    """Spots the explorer bot actually stood on (routes.json), a few per 32 px column.
    After editing a map: run the explorer and build_routes.py, then this script again."""
    path = os.path.join(ROOT, "routes.json")
    if not os.path.exists(path):
        return []
    routes = json.load(open(path, encoding="utf-8"))
    points = routes.get("%dc" % index, []) + routes.get("%do" % index, [])
    picked = {}
    for p in sorted(points, key=lambda p: (p[0], p[1])):
        ys = picked.setdefault(int(p[0]) // 32, [])
        if all(abs(p[1] - y) > 24 for _, y in ys):
            ys.append((int(p[0]), int(p[1])))
    return [[x, y] for column in sorted(picked) for x, y in picked[column]]


def main():
    design = json.load(open(os.path.join(ROOT, "design.json"), encoding="utf-8"))
    for index, key in enumerate(KEYS):
        path = os.path.join(ROOT, key, "level.json")
        data = json.load(open(path, encoding="utf-8"))
        data.setdefault("source_contours", data["contours"])
        width = int(data["width"])
        edits = [e for e in design.get("edits", []) if e.get("season") == index]
        hi = apply_edits(rasterize(data["source_contours"], width, TRACE), edits, TRACE)
        data["contours"] = trace(hi) if edits else data["source_contours"]
        solid = rasterize(data["contours"], width)
        # Ramps are collision added at run time; draw them as rock too.
        drawn = solid.copy()
        for r in design.get("ramps", []):
            if r.get("season") == index:
                cv2.fillPoly(drawn, [np.array(r["points"], np.float32).round().astype(np.int32)], 1)
        data["terrain"] = terrain_tiles(drawn, key)
        if edits:
            data["reachable"] = reachable_from_routes(index) or data.get("reachable", [])
        avoid = [data["spawn"][0]] + [s["x"] for s in design["seals"] if s["season"] == index]
        if index == 4:
            avoid.append(data["exit"][0])
        data["props"] = props(drawn, avoid)
        with open(path, "w", encoding="utf-8") as f:
            json.dump(data, f, separators=(",", ":"))
        print("%-7s contours %3d  edits %d  terrain tiles %d  props %d  reachable %d" % (
            key, len(data["contours"]), len(edits), len(data["terrain"]), len(data["props"]), len(data["reachable"])))


if __name__ == "__main__":
    main()
