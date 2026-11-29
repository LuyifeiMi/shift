# -*- coding: utf-8 -*-
"""根据 assets/levels/design.json 里每道季障的 x 坐标，重新计算它要填满的空腔高度。

关卡图重建（build_levels.py）之后运行一次：
    python tools/seal_spans.py
依赖： numpy, opencv-python-headless
"""
import json, os
import numpy as np
import cv2

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "levels")
KEYS = ["spring", "summer", "autumn", "winter", "final"]


def solid_mask(key):
    data = json.load(open(os.path.join(ROOT, key, "level.json"), encoding="utf-8"))
    mask = np.zeros((720, data["width"]), np.uint8)
    for contour in data["contours"]:
        points = np.array(contour, np.float32).reshape(-1, 2).round().astype(np.int32)
        layer = np.zeros_like(mask)
        cv2.fillPoly(layer, [points], 1)
        mask ^= layer  # 外轮廓与洞穴轮廓交替填充
    return mask


def spans_at(mask, x, half=14):
    # 季障画面有一定宽度，取这段宽度内所有空腔的并集。
    air = (mask[:, x - half:x + half + 1] == 0).any(axis=1)
    ys = np.flatnonzero(air)
    spans, start, prev = [], None, None
    for y in ys:
        if start is None:
            start = prev = y
        elif y != prev + 1:
            spans.append([int(start), int(prev)])
            start = y
        prev = y
    if start is not None:
        spans.append([int(start), int(prev)])
    return [s for s in spans if s[1] - s[0] >= 20]


path = os.path.join(ROOT, "design.json")
design = json.load(open(path, encoding="utf-8"))
for seal in design["seals"]:
    seal["spans"] = spans_at(solid_mask(KEYS[seal["season"]]), int(seal["x"]))
    print(KEYS[seal["season"]], seal["x"], seal["spans"])
with open(path, "w", encoding="utf-8") as f:
    json.dump(design, f, ensure_ascii=False, indent=1)
