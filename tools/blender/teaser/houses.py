"""The fronts of the houses of the town. Each fills a bay 4.3 m wide and 3.2 m high around the origin: its
front line lies at z = 0, the house behind it, the walk in front of it at +z."""

import math

import numpy as np

import kit
from kit import WHITE, tint, vec
import things

WIDE, HIGH, DEEP = 4.3, 3.2, 3.2
KINDS = ["shack", "niche", "workshop", "curtain", "stall", "store", "wall"]
SHARE = [0.32, 0.17, 0.15, 0.15, 0.1, 0.07, 0.04]
WITH_PIPE = ("shack", "workshop")
VARIANTS = 3


def boards(b, obj, x0, x1, y0, y1, z=0.0, mat="wood", hole=None, tone=WHITE, board=0.2):
    """Upright boards from x0 to x1, with a rectangular hole (x0, x1, y0, y1)."""
    n = max(1, int(round((x1 - x0) / board)))
    w = (x1 - x0) / n
    for k in range(n):
        a = x0 + k * w
        dz = b.rng.normal(0, 0.006)
        spans = [(y0, y1 + b.rng.uniform(-0.03, 0.02))]
        if hole and a + w * 0.5 > hole[0] and a + w * 0.5 < hole[1]:
            spans = [(y0, hole[2]), (hole[3], y1)]
        for lo, hi in spans:
            if hi - lo > 0.04:
                b.box(obj, mat, (a + w / 2, (lo + hi) / 2, z + dz), (hi - lo, w - 0.008, 0.028), kit.frame((0, 1, 0), (0, 0, 1)), 0.0, tint(b.rng, tone, 0.16))


def window(b, obj, x, y, w, h, z=0.0, lit=(0.9, 0.62, 0.32), shutters=False, curtain=None):
    b.box(obj, "pane", (x, y, z - 0.05), (w, h, 0.01), None, 0.0, lit)
    for q in (-1, 1):
        b.box(obj, "wood_dark", (x + q * w / 2, y, z + 0.02), (0.07, h + 0.14, 0.07), None, 0.004)
        b.box(obj, "wood_dark", (x, y + q * h / 2, z + 0.02), (w + 0.14, 0.07, 0.07), None, 0.004)
    b.box(obj, "wood_dark", (x, y, z), (0.03, h, 0.03), None)
    b.box(obj, "wood_dark", (x, y + h * 0.12, z), (w, 0.03, 0.03), None)
    b.box(obj, "wood", (x, y - h / 2 - 0.05, z + 0.08), (w + 0.2, 0.04, 0.2), None, 0.005)
    if curtain:
        for q in (-1, 1):
            b.box(obj, "pane", (x + q * w * 0.36, y, z - 0.035), (w * 0.28, h, 0.005), None, 0.0, curtain)
    if shutters:
        for q in (-1, 1):
            c = vec(x + q * (w / 2 + 0.24), y, z + 0.05)
            for k in range(3):
                b.box(obj, "wood", c + vec((k - 1) * 0.13, 0, 0), (0.12, h + 0.05, 0.022), None, 0.0, tint(b.rng, (0.6, 0.7, 0.65)), grain=1)
            for d in (-1, 1):
                b.box(obj, "wood_dark", c + vec(0, d * h * 0.32, 0.02), (0.4, 0.06, 0.02), None)


def door(b, obj, x, z=0.0, w=0.86, h=1.98, tone=WHITE, open_=False):
    for q in (-1, 1):
        b.box(obj, "wood_dark", (x + q * (w / 2 + 0.05), h / 2, z + 0.02), (0.1, h + 0.05, 0.1), None, 0.006, grain=1)
    b.box(obj, "wood_dark", (x, h + 0.05, z + 0.02), (w + 0.26, 0.12, 0.12), None, 0.006)
    if open_:
        b.box(obj, "pane", (x, h / 2, z - 0.7), (w + 0.6, h, 0.01), None, 0.0, (0.5, 0.33, 0.17))
        q = kit.turn_y(-100)
        for k in range(4):
            b.box(obj, "wood", vec(x - w / 2, h / 2, z + 0.03) + q @ vec((k + 0.5) * w / 4, 0, 0), (w / 4 - 0.008, h, 0.035), q, 0.0, tint(b.rng, tone), grain=1)
    else:
        for k in range(4):
            b.box(obj, "wood", (x - w / 2 + (k + 0.5) * w / 4, h / 2, z - 0.02), (w / 4 - 0.008, h, 0.035), None, 0.0, tint(b.rng, tone), grain=1)
        for y in (0.35, 1.0, 1.65):
            b.box(obj, "wood_dark", (x, y, z + 0.01), (w - 0.06, 0.1, 0.025), None)
        b.tube(obj, "iron", [(x + w * 0.36, 1.0, z + 0.03), (x + w * 0.36, 1.03, z + 0.08), (x + w * 0.36, 1.15, z + 0.08), (x + w * 0.36, 1.18, z + 0.03)], 0.01, 5)


def room(b, obj, x0, x1, y1=3.1, tone=(0.55, 0.38, 0.22), back=1.9):
    """Walls and floor of an open room, dimly lit from inside so that one sees into it."""
    for p, uv, t in (
            (np.array([[(x0, 0, -back), (x0, y1, -back)], [(x1, 0, -back), (x1, y1, -back)]]), (x1 - x0, y1), (0, 1, 0)),
            (np.array([[(x0, 0, 0), (x0, y1, 0)], [(x0, 0, -back), (x0, y1, -back)]]), (back, y1), (9, 1, -1)),
            (np.array([[(x1, 0, 0), (x1, y1, 0)], [(x1, 0, -back), (x1, y1, -back)]]), (back, y1), (-9, 1, -1))):
        b.grid(obj, "brick", p, np.array([[(0, 0), (0, uv[1])], [(uv[0], 0), (uv[0], uv[1])]]), toward=t)
    del tone


def stove_pipe(b, obj, x, y=2.2, up=1.0):
    b.tube(obj, "rust", [(x, y, -0.1), (x, y, 0.35), (x, y + 0.08, 0.42), (x, y + up, 0.42)], 0.055, 9)
    b.lathe(obj, "rust", (x, y + up + 0.05, 0.42), [(0.0, 0.09), (0.13, 0.0)][::-1], 9)


def shack(b, obj, v):
    tone = [(1, 1, 1), (0.75, 0.9, 0.88), (1.0, 0.8, 0.68)][v]
    dx, wx = [(-1.25, 0.65), (1.3, -0.75), (-0.2, 1.35)][v]
    ww = [1.3, 1.1, 0.8][v]
    hole = (wx - ww / 2, wx + ww / 2, 0.98, 1.98)
    left, right = -WIDE / 2, WIDE / 2
    boards(b, obj, left, dx - 0.5, 0, HIGH, hole=hole, tone=tone)
    boards(b, obj, dx - 0.5, dx + 0.5, 2.1, HIGH, tone=tone)
    boards(b, obj, dx + 0.5, right, 0, HIGH, hole=hole, tone=tone)
    window(b, obj, wx, 1.48, ww, 1.0, lit=[(1.0, 0.72, 0.38), (0.95, 0.6, 0.28), (1.0, 0.8, 0.5)][v], shutters=v != 1, curtain=(0.7, 0.25, 0.12) if v == 1 else (0.75, 0.6, 0.36))
    if v == 2:
        window(b, obj, -1.45, 1.55, 0.7, 0.8, lit=(0.55, 0.36, 0.17))
    door(b, obj, dx, tone=(0.8, 0.65, 0.5) if v else (0.55, 0.75, 0.7), open_=v == 1)
    for x in (left + 0.06, right - 0.06):
        b.box(obj, "wood_dark", (x, HIGH / 2, 0.03), (0.16, HIGH, 0.16), None, 0.008, grain=1)
    b.box(obj, "wood_dark", (0, 2.62, 0.04), (WIDE, 0.12, 0.08), None, 0.006)
    # An awning over the door, a bench, things that stand about.
    if v != 2:
        n = np.linspace(-0.8, 0.8, 9)
        p = np.stack([np.stack([n + dx, 0 * n + 2.55 - 0.42 * q - 0.05 * np.sin(q * 3) + 0.02 * np.cos(n * 9), 0 * n + 0.05 + 0.95 * q], -1) for q in np.linspace(0, 1, 5)])
        b.grid(obj, "canvas", p, np.stack([p[..., 0], p[..., 2]], -1), toward=p + kit.UP * 4, colour=[(0.8, 0.5, 0.4), (0.7, 0.75, 0.7)][v])
        for q in (-0.78, 0.78):
            b.tube(obj, "wood", [(dx + q, 2.12, 0.98), (dx + q, 1.75, 0.02)], 0.018, 5)
    stove_pipe(b, obj, [1.75, -1.75, 0.55][v], 2.3, 0.75)
    things.bench(b, obj, (wx, 0, 0.32), min(1.2, ww), 0)
    if v == 0:
        things.jug(b, obj, (wx - 0.4, 1.0, 0.1), 0.2)
        things.pot(b, obj, (1.95, 0, 0.35), 0.17, 0.25)


def niche(b, obj, v):
    """A brick arch in the wall with a curtain or a door of boards."""
    half = 1.35
    arch = kit.Arch(0.0, 0.0, half, 1.35)
    arch.front = (0, 1, 9)

    def place(s, y):
        return np.stack([s, y, 0 * s], -1)
    b.surface(obj, ["brick", "brick_render", "brick"][v], place, (-WIDE / 2, WIDE / 2), (0, HIGH), 0.2, vec(0, 1, 9), [arch], uv_shift=(v * 3.1, 0))
    b.ring(obj, "brick", place, arch, 0.26, 0.05, jambs=False)
    room(b, obj, -half - 0.1, half + 0.1, 2.9)
    b.box(obj, "stone", (0, 0.05, 0.05), (half * 2 + 0.3, 0.14, 0.5), None, 0.02)
    if v == 0:
        for q in (-1, 1):
            things.cloth_piece(b, obj, [(q * 1.3, 2.35, -0.12), (q * 0.9, 2.38, -0.12), (q * 0.5, 2.36, -0.12)], 2.2, (0.75, 0.3, 0.22), folds=3, n=(14, 8), narrow=0.2)
        b.tube(obj, "wood_dark", [(-1.4, 2.37, -0.12), (1.4, 2.37, -0.12)], 0.02, 6)
        b.box(obj, "wood", (0.7, 0.45, -1.3), (1.2, 0.08, 0.8), None, 0.01)
        b.box(obj, "cloth", (0.7, 0.56, -1.3), (1.15, 0.16, 0.75), None, 0.06, (0.6, 0.5, 0.3))
    elif v == 1:
        boards(b, obj, -half, half, 0, 1.5, -0.2)
        b.box(obj, "wood_dark", (0, 1.5, -0.17), (2 * half, 0.1, 0.1), None, 0.005)
        b.box(obj, "pane", (0, 2.1, -0.3), (2 * half, 1.25, 0.01), None, 0.0, (0.85, 0.52, 0.24))
        for x in (-0.68, 0, 0.68):
            b.box(obj, "wood_dark", (x, 2.05, -0.2), (0.06, 1.2, 0.06), None)
    else:
        things.table(b, obj, (0, 0, -0.9), (1.4, 0.76, 0.7))
        things.stool(b, obj, (0.95, 0, -0.6))
        for y in (1.3, 1.75):
            b.box(obj, "wood", (0, y, -1.72), (2.3, 0.035, 0.26), None, 0.004)
            for x in np.arange(-1.0, 1.05, 0.26):
                (things.jug if b.rng.random() < 0.6 else things.pot)(b, obj, (x, y + 0.02, -1.72))


def frame_posts(b, obj):
    for x in (-WIDE / 2 + 0.08, WIDE / 2 - 0.08):
        b.box(obj, "wood_dark", (x, HIGH / 2, 0), (0.18, HIGH, 0.18), None, 0.01, grain=1)
    b.box(obj, "wood_dark", (0, HIGH - 0.45, 0), (WIDE, 0.18, 0.16), None, 0.01)


def workshop(b, obj, v):
    frame_posts(b, obj)
    boards(b, obj, -WIDE / 2, WIDE / 2, HIGH - 0.4, HIGH, 0.0)
    room(b, obj, -WIDE / 2 + 0.05, WIDE / 2 - 0.05, 2.9, back=2.4)
    boards(b, obj, -WIDE / 2, [-1.2, -1.5, 0.9][v] if v != 2 else -1.7, 0, HIGH - 0.4)
    things.table(b, obj, (0.4, 0, -0.75), (2.0, 0.86, 0.75))
    for k in range(5):
        x = -0.4 + k * 0.42
        pick = (k + v) % 3
        if pick == 0:
            b.box(obj, "wood", (x, 0.93, -0.7), (0.3, 0.12, 0.16), kit.turn_y(k * 20), 0.005)
        elif pick == 1:
            things.jug(b, obj, (x, 0.86, -0.75), 0.24)
        else:
            b.tube(obj, "iron", [(x - 0.12, 0.88, -0.6), (x + 0.15, 0.88, -0.8)], 0.012, 5)
    b.box(obj, "wood_dark", (0.5, 1.75, -2.3), (2.4, 1.1, 0.04), None, 0.0)
    for k in range(9):
        x = -0.5 + k * 0.26
        length = b.rng.uniform(0.25, 0.7)
        b.beam(obj, "wood", (x, 2.2, -2.25), (x, 2.2 - length, -2.25), 0.03, 0.02)
        b.box(obj, "iron", (x, 2.2 - length, -2.24), (0.09, 0.14, 0.02), None, 0.004)
    if v == 1:
        a = np.linspace(0, 2 * math.pi, 25)
        b.tube(obj, "wood_dark", np.stack([np.cos(a) * 0.55 - 1.0, np.sin(a) * 0.55 + 0.62, 0 * a - 0.5], 1), 0.035, 7, caps=False)
        for k in range(8):
            q = k * math.pi / 4
            b.tube(obj, "wood", [(-1.0, 0.62, -0.5), (-1.0 + 0.55 * math.cos(q), 0.62 + 0.55 * math.sin(q), -0.5)], 0.014, 5)
        b.box(obj, "wood_dark", (-1.0, 0.3, -0.5), (0.1, 0.62, 0.5), None, 0.01, grain=1)
    if v == 2:
        for k in range(3):
            things.barrel(b, obj, (1.55 - (k % 2) * 0.1, 0, -0.6 - k * 0.62), 0.27, 0.8)
    stove_pipe(b, obj, 1.75, 2.45, 0.6)


def curtain(b, obj, v):
    """A room behind sailcloth, with light that shines through it."""
    frame_posts(b, obj)
    boards(b, obj, -WIDE / 2, WIDE / 2, HIGH - 0.4, HIGH, 0.0)
    room(b, obj, -WIDE / 2 + 0.05, WIDE / 2 - 0.05, 2.8)
    tones = [[(0.85, 0.75, 0.55), (0.75, 0.35, 0.25)], [(0.5, 0.58, 0.55), (0.88, 0.8, 0.62)], [(0.85, 0.6, 0.3), (0.8, 0.72, 0.6)]][v]
    b.tube(obj, "rope", [(-WIDE / 2, 2.62, 0.02), (0, 2.57, 0.02), (WIDE / 2, 2.62, 0.02)], 0.012, 6)
    gap = [0.35, 0.9, 0.15][v]
    for q, tone, end in ((-1, tones[0], -gap), (1, tones[1], gap * 0.6)):
        a = q * (WIDE / 2 - 0.1)
        things.cloth_piece(b, obj, [(a, 2.6, 0.02), ((a + end) / 2, 2.58, 0.02), (end, 2.58, 0.02)], 2.5, tone, "canvas", 4, (22, 9), narrow=0.06)
    b.box(obj, "pane", (0, 1.5, -1.8), (3.4, 1.6, 0.01), None, 0.0, (0.55, 0.36, 0.18))
    things.crate(b, obj, (1.4, 0, 0.38), (0.6, 0.42, 0.42), 6)
    things.stool(b, obj, (-1.3, 0, 0.4), 15)


def stall(b, obj, v):
    """A counter with goods under an awning."""
    frame_posts(b, obj)
    boards(b, obj, -WIDE / 2, WIDE / 2, HIGH - 0.4, HIGH, 0.0)
    room(b, obj, -WIDE / 2 + 0.05, WIDE / 2 - 0.05, 2.9)
    boards(b, obj, -1.7, 1.7, 0, 0.88, 0.12, board=0.16)
    b.box(obj, "wood", (0, 0.92, 0.18), (3.6, 0.05, 0.62), None, 0.008)
    n = np.linspace(-1.95, 1.95, 15)
    p = np.stack([np.stack([n, 0 * n + 2.68 - 0.5 * q - 0.06 * np.sin(q * 3) + 0.025 * np.cos(n * 7), 0 * n + 0.1 + 1.15 * q], -1) for q in np.linspace(0, 1, 6)])
    b.grid(obj, "canvas", p, np.stack([p[..., 0], p[..., 2]], -1), toward=p + kit.UP * 4, colour=[(0.8, 0.4, 0.3), (0.85, 0.75, 0.5), (0.5, 0.62, 0.6)][v])
    for q in (-1.9, 1.9):
        b.tube(obj, "wood", [(q, 2.17, 1.2), (q, 1.75, 0.05)], 0.02, 5)
    for x in np.arange(-1.6, 1.65, 0.34):
        pick = b.rng.integers(4)
        at = (x, 0.945, 0.2 + b.rng.normal(0, 0.08))
        if pick == 0:
            things.jug(b, obj, at, b.rng.uniform(0.2, 0.32))
        elif pick == 1:
            things.pot(b, obj, at)
        elif pick == 2:
            b.lathe(obj, "wood", at, [(0, 0), (0.1, 0), (0.17, 0.09), (0.15, 0.09), (0.09, 0.03)], 12)
            for _ in range(7):
                b.ball(obj, "clay", vec(at[0], 0, at[2]) + vec(b.rng.normal(0, 0.05), 1.03 + b.rng.uniform(0, 0.04), b.rng.normal(0, 0.05)), 0.038, 6, (1.3, 0.9, 0.5))
        else:
            b.box(obj, "cloth", (at[0], 1.0, at[2]), (0.28, 0.12, 0.2), None, 0.03, tint(b.rng, things.LINEN[b.rng.integers(8)]))
    for y in (1.45, 1.95):
        b.box(obj, "wood", (0, y, -1.75), (3.8, 0.035, 0.28), None, 0.004)
        for x in np.arange(-1.8, 1.85, 0.28):
            if b.rng.random() < 0.8:
                (things.jug if b.rng.random() < 0.5 else things.pot)(b, obj, (x, y + 0.02, -1.75))
    b.box(obj, "pane", (0, 2.35, -1.86), (3.8, 0.4, 0.01), None, 0.0, (0.5, 0.33, 0.16))


def store(b, obj, v):
    frame_posts(b, obj)
    boards(b, obj, -WIDE / 2, WIDE / 2, HIGH - 0.4, HIGH, 0.0)
    room(b, obj, -WIDE / 2 + 0.05, WIDE / 2 - 0.05, 2.9)
    for k in range(6):
        things.barrel(b, obj, (-1.6 + (k % 3) * 0.68, 0.0 if k < 3 else 0.0, -0.45 - (k // 3) * 0.7), lid=k % 2 == 0)
    for k in range(4):
        things.crate(b, obj, (1.2 + (k % 2) * 0.05, (k // 2) * 0.62, -0.5 - (k % 2) * 0.75), (1.0, 0.6, 0.6), b.rng.normal(0, 5))
    things.sack(b, obj, (0.4, 0, -0.4 + v * 0.1))
    things.sack(b, obj, (0.45, 0, -1.0), 0.26, 0.5, (0.6, 0.5, 0.4))
    if v == 1:
        things.ladder(b, obj, (-0.2, 0, 0.35), (-0.1, 2.9, 0.02), 0.4)
    b.box(obj, "wood", (0, 1.9, -1.4), (3.9, 0.05, 0.9), None, 0.005)
    for x in np.arange(-1.6, 1.7, 0.5):
        things.sack(b, obj, (x, 1.92, -1.3), 0.2, 0.36, tint(b.rng, (0.75, 0.66, 0.52)))


def wall(b, obj, v):
    p = np.array([[(-WIDE / 2, 0, 0), (-WIDE / 2, HIGH, 0)], [(WIDE / 2, 0, 0), (WIDE / 2, HIGH, 0)]], dtype=float)
    b.grid(obj, "brick", p, np.array([[(0, 0), (0, HIGH)], [(WIDE, 0), (WIDE, HIGH)]]), toward=(0, 1, 9))
    b.box(obj, "wood_dark", (-1.0, HIGH / 2, 0.06), (0.16, HIGH, 0.12), None, 0.008, grain=1)
    b.box(obj, "wood_dark", (1.4, HIGH / 2, 0.06), (0.16, HIGH, 0.12), None, 0.008, grain=1)


def fronts(b):
    """Builds all variants around the origin and returns the names of the objects."""
    names = []
    for k, kind in enumerate(KINDS):
        for v in range(VARIANTS if kind != "wall" else 1):
            name = f"House{k}_{v}"
            globals()[kind](b, name, v)
            names.append(name)
    return names
