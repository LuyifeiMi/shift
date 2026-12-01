# -*- coding: utf-8 -*-
"""把画师的分层关卡图转换成游戏可用的素材。

用法： python build_levels.py <SCENElevel 文件夹> <seasonling/assets/levels> [调试图输出文件夹]

每个场景输出：
  bg_0.png, bg_1.png ...  合成后的整张画面，高 1080，按 4096 宽切块
  level.json              碰撞轮廓（世界坐标，高 720）、出生点、终点
依赖： pillow, numpy, opencv-python-headless
"""
import sys, os, glob, json, heapq
import numpy as np
import cv2
from PIL import Image

Image.MAX_IMAGE_PIXELS = None
SRC, OUT = sys.argv[1], sys.argv[2]
DEBUG = sys.argv[3] if len(sys.argv) > 3 else None

WORLD_H = 720      # 游戏里一屏的高度
ART_H = 1080       # 贴图保存的高度
TILE_W = 4096
TRACE = 2          # 轮廓在 2 倍世界分辨率上描，再缩回去

# 场景文件夹 -> 用途。solid 是「按文件名排序后」哪几层算地形（从 0 数）。
# 规则：每张图颜色最深的那层是地形，其余是背景；黑白场景（冬）最深的两层都是地形。
# 同色的碎片层（如种子地的细横线平台）一并算地形。
SCENES = {
    "spring": {"dir": "scene5", "solid": [4]},
    "summer": {"dir": "scene1 sea", "solid": [5]},
    # 秋季中段的岩壁从顶到底封死；穿过它的地下通道在 design.json 的 edits 里，
    # 由 build_terrain.py 加到碰撞和地形图上。
    "autumn": {"dir": "scene2", "solid": [4, 5]},
    "winter": {"dir": "scene3", "solid": [3, 4, 5]},
    "final": {"dir": "scene4", "solid": [4, 5]},
}


def load_layers(folder):
    files = sorted(glob.glob(os.path.join(SRC, folder, "**", "*.png"), recursive=True))
    return [Image.open(f).convert("RGBA") for f in files]


from level_reach import standing_nodes, clear_path, reach  # noqa: E402


def build(name, cfg):
    layers = load_layers(cfg["dir"])
    w0, h0 = layers[0].size
    # 画面右侧如果有整条空白，裁掉
    union = np.zeros((h0, w0), bool)
    comp = Image.new("RGBA", (w0, h0), (0, 0, 0, 255))
    for im in layers:
        comp.alpha_composite(im)
    alpha_any = np.array(layers[0].getchannel("A")) > 8
    cols = np.flatnonzero(alpha_any.any(axis=0))
    w_used = int(cols.max()) + 1
    comp = comp.crop((0, 0, w_used, h0)).convert("RGB")
    for i in cfg["solid"]:
        union |= np.array(layers[i].getchannel("A")) > 127
    union = union[:, :w_used]
    f = h0 / WORLD_H
    for x0, y0, x1, y1 in cfg.get("carve", []):
        union[round(y0 * f):round(y1 * f), round(x0 * f):round(x1 * f)] = False

    world_w = round(w_used * WORLD_H / h0)
    out_dir = os.path.join(OUT, name)
    os.makedirs(out_dir, exist_ok=True)
    for f in glob.glob(os.path.join(out_dir, "bg_*.png")):
        os.remove(f)
    art_w = round(w_used * ART_H / h0)
    art = comp.resize((art_w, ART_H), Image.LANCZOS)
    tiles = []
    for i, x in enumerate(range(0, art_w, TILE_W)):
        tile = art.crop((x, 0, min(art_w, x + TILE_W), ART_H))
        fn = "bg_%d.png" % i
        tile.save(os.path.join(out_dir, fn), optimize=True)
        tiles.append({"file": fn, "x": round(x * WORLD_H / ART_H, 3), "w": round(tile.width * WORLD_H / ART_H, 3)})

    mask_img = Image.fromarray((union * 255).astype(np.uint8))
    trace = np.array(mask_img.resize((world_w * TRACE, WORLD_H * TRACE), Image.BILINEAR)) > 127
    trace = cv2.morphologyEx(trace.astype(np.uint8), cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
    found, _ = cv2.findContours(trace, cv2.RETR_CCOMP, cv2.CHAIN_APPROX_SIMPLE)
    contours = []
    for c in found:
        if cv2.contourArea(c) < 60 * TRACE * TRACE:
            continue
        c = cv2.approxPolyDP(c, 1.2 * TRACE, True)
        if len(c) >= 3:
            contours.append([round(float(v) / TRACE, 1) for p in c for v in p[0]])

    solid = np.array(mask_img.resize((world_w, WORLD_H), Image.BILINEAR)) > 127
    nodes = standing_nodes(solid)
    # 出生点：最左侧 60~260 之间的每个站立点都试一次，选能走得最远的
    best = None
    for s in [n for n in nodes if 60 <= n[0] <= 260]:
        if best and s in best[2]:
            continue
        seen = reach(solid, nodes, s)
        far = max(seen, key=lambda n: n[0])
        if best is None or far[0] > best[1][0]:
            best = (s, far, seen)
    if best is None:
        s = min(nodes, key=lambda n: n[0])
        seen = reach(solid, nodes, s)
        best = (s, max(seen, key=lambda n: n[0]), seen)
    spawn, far, seen = best
    start_col = [n for n in seen if abs(n[0] - spawn[0]) <= 8]
    # 终点：能到达的最右侧站立点，往里收一点
    right = [n for n in seen if n[0] >= far[0] - 60]
    exit_pt = min(right, key=lambda n: (abs(n[0] - (far[0] - 40)), n[1]))

    data = {
        "width": world_w, "height": WORLD_H, "tiles": tiles, "contours": contours,
        "spawn": [spawn[0], spawn[1] - 17], "exit": [exit_pt[0], exit_pt[1] - 27],
        "reach_right": far[0],
        "walk_through": far[0] >= world_w - 120,
        # 从出生点走得到的站立点（每 32 像素取一个），用于放置掉落的季核
        "reachable": [[n[0], n[1] - 17] for n in sorted(seen) if n[0] % 32 < 8],
    }
    with open(os.path.join(out_dir, "level.json"), "w", encoding="utf-8") as f:
        json.dump(data, f, separators=(",", ":"))
    pts = sum(len(c) // 2 for c in contours)
    print("%-7s %-11s world %5dx%d  tiles %d  contours %3d (%5d pts)  spawn %s  exit %s  reach %d/%d (%d%%)" % (
        name, cfg["dir"], world_w, WORLD_H, len(tiles), len(contours), pts, data["spawn"], data["exit"],
        far[0], world_w, 100 * far[0] // world_w))

    if DEBUG:
        os.makedirs(DEBUG, exist_ok=True)
        cv2.imwrite(os.path.join(DEBUG, name + "_mask.png"), solid.astype(np.uint8) * 255)
        cv2.imwrite(os.path.join(DEBUG, name + "_art.jpg"), np.array(comp.resize((world_w, WORLD_H), Image.LANCZOS))[:, :, ::-1])
        dbg = np.array(comp.resize((world_w, WORLD_H), Image.LANCZOS))[:, :, ::-1].copy()
        for c in contours:
            p = np.array(c, np.float32).reshape(-1, 1, 2).astype(np.int32)
            cv2.polylines(dbg, [p], True, (0, 0, 255), 1)
        for n in nodes:
            col = (0, 220, 0) if n in seen else (255, 0, 255)
            cv2.circle(dbg, n, 2, col, -1)
        cv2.circle(dbg, (spawn[0], spawn[1] - 27), 14, (255, 255, 0), 3)
        cv2.circle(dbg, (exit_pt[0], exit_pt[1] - 27), 14, (0, 255, 255), 3)
        for i, x in enumerate(range(0, world_w, 1300)):
            cv2.imwrite(os.path.join(DEBUG, "%s_%d.jpg" % (name, i)), dbg[:, x:x + 1300], [cv2.IMWRITE_JPEG_QUALITY, 85])


only = sys.argv[4].split(",") if len(sys.argv) > 4 else list(SCENES)
for key in only:
    build(key, SCENES[key])
