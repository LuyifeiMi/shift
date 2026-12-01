# -*- coding: utf-8 -*-
"""Standing spots and a rough jump-reachability search over a solid mask (True = rock)."""
import numpy as np

# 角色能力（与 player.gd 一致，略保守）
HALF_W, BODY_H = 8, 31          # 角色碰撞：0.6 倍
JUMP_RISE, JUMP_REACH = 112, 200  # 游戏里跳高 120，这里留余量；REACH 必须是 8 的倍数


def standing_nodes(solid):
    """每 8 像素一列，找出能站人的位置 (x, 脚底 y)。"""
    h, w = solid.shape
    nodes = []
    for x in range(HALF_W + 2, w - HALF_W - 2, 8):
        col = solid[:, x]
        edges = np.flatnonzero(~col[:-1] & col[1:])  # 空 -> 实 的交界：地面
        for y in edges:
            top = y - BODY_H
            if top < 0:
                continue
            if not solid[top:y - 9, x - HALF_W + 3:x + HALF_W - 2].any():
                nodes.append((x, int(y)))
    return nodes


def clear_path(solid, a, b):
    """粗略判断 a 到 b 的跳跃路线有没有被墙挡住（走直线，或先起跳再平移）。"""
    h, w = solid.shape
    def seg(p, q):
        n = int(max(abs(q[0] - p[0]), abs(q[1] - p[1])) // 6) + 2
        xs = np.linspace(p[0], q[0], n).astype(int).clip(0, w - 1)
        ys = np.linspace(p[1], q[1], n).astype(int).clip(0, h - 1)
        return not solid[ys, xs].any()
    pa, pb = (a[0], a[1] - 26), (b[0], b[1] - 26)
    if seg(pa, pb):
        return True
    if pb[1] > pa[1] and seg(pa, (pb[0], pa[1])) and seg((pb[0], pa[1]), pb):
        return True  # 走出边缘再落下
    apex = (min(pa[1], pb[1]) - 40)
    if apex < 0:
        return False
    return seg(pa, (pa[0], apex)) and seg((pa[0], apex), (pb[0], apex)) and seg((pb[0], apex), pb)


def reach(solid, nodes, start):
    """从 start 出发，乐观估计能到达哪些站立点。"""
    by_col = {}
    for n in nodes:
        by_col.setdefault(n[0], []).append(n)
    seen = {start}
    stack = [start]
    while stack:
        a = stack.pop()
        for dx in range(-JUMP_REACH, JUMP_REACH + 1, 8):
            for b in by_col.get(a[0] + dx, ()):
                if b in seen:
                    continue
                rise = a[1] - b[1]
                if rise > JUMP_RISE:
                    continue
                if rise < 0 and abs(dx) > JUMP_REACH + min(120, -rise // 2):
                    continue
                if clear_path(solid, a, b):
                    seen.add(b)
                    stack.append(b)
    return seen
