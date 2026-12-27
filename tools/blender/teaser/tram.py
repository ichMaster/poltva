"""A small old tram with two axles, rusted in, in which people live. It stands along z around the origin, on
rails 1 m apart whose top is at y = 0."""

import math

import numpy as np

import kit
from kit import WHITE, frame, tint, unit, vec
import things

CREAM, TEAL, DARK = (0.5, 0.42, 0.28), (0.075, 0.15, 0.15), (0.2, 0.17, 0.14)
SIDE, HALF, END = 1.06, 2.95, 4.3
FLOOR = 0.78


def outline(n=26):
    """Half the plan from the middle of the left side over the front end to the middle of the right side."""
    z = [0.0, -HALF * 0.5, -HALF]
    pts = [vec(-SIDE, 0, q) for q in z]
    a = np.linspace(0, math.pi, n)
    # The platform narrows a little and ends in a flat curve.
    for q in a:
        x = -math.cos(q)
        pts.append(vec(np.sign(x) * abs(x) ** 0.55 * (SIDE - 0.1), 0, -HALF - (END - HALF) * math.sin(q) ** 0.62))
    pts += [vec(SIDE, 0, q) for q in reversed(z)]
    return np.array(pts)


def skirt(b, obj, mat, pts, y0, y1, colour, inset=0.0, rows=3, bulge=0.0, out=True):
    y = np.linspace(y0, y1, rows)
    p = pts[:, None, :] + kit.UP * y[None, :, None]
    c = vec(0, 0, float(np.clip(pts[:, 2].mean(), -HALF, HALF)))
    away = pts * vec(1, 0, 0.4) - c * vec(1, 0, 0.4)
    away = unit(away * vec(1, 0, 1))
    shape = -inset + bulge * np.sin(np.linspace(0, math.pi, rows))
    p = p + away[:, None, :] * shape[None, :, None]
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
    b.grid(obj, mat, p, np.stack(np.broadcast_arrays(s[:, None], y[None]), -1), toward=p + away[:, None, :] * (5 if out else -5), colour=colour)


def build(b, obj="Tram"):
    front = outline()
    back = front * vec(-1, 1, -1)
    for pts in (front, back):
        skirt(b, obj, "coach", pts, 0.6, 1.52, TEAL, rows=5, bulge=0.012)
        skirt(b, obj, "coach", pts, 1.52, 1.58, CREAM, -0.02, 2)
        skirt(b, obj, "coach", pts, 1.0, 1.03, CREAM, -0.016, 2)
        skirt(b, obj, "coach", pts, 2.42, 2.74, CREAM, rows=4)
        skirt(b, obj, "wood_dark", pts, 0.62, 2.74, DARK, 0.05, 2, out=False) if False else None
        skirt(b, obj, "wood_dark", pts, 0.72, 1.5, (0.8, 0.7, 0.6), 0.045, 2, out=False)
        skirt(b, obj, "wood_dark", pts, 2.44, 2.74, (0.8, 0.7, 0.6), 0.045, 2, out=False)
        # Posts between the windows.
        for x in (-1, 1):
            zs = np.linspace(-HALF, HALF, 7)
            for z in zs:
                b.box(obj, "coach", (x * (SIDE - 0.02), 2.0, z), (0.07, 0.9, 0.11), None, 0.006, CREAM)
                b.box(obj, "wood", (x * (SIDE - 0.06), 2.0, z), (0.05, 0.9, 0.15), None, 0.004, (0.75, 0.5, 0.35))
        n = len(pts)
        for k in (5, 10, 18, 23):
            p = pts[k]
            b.beam(obj, "coach", p + vec(0, 1.55, 0), p + vec(0, 2.45, 0), 0.07, 0.07, colour=CREAM)
    # Side windows: glass in wooden frames, some with curtains, one boarded up, one propped open.
    zs = np.linspace(-HALF, HALF, 7)
    for x in (-1, 1):
        for k, (z0, z1) in enumerate(zip(zs[:-1], zs[1:])):
            m, w = (z0 + z1) / 2, z1 - z0 - 0.13
            px = x * (SIDE - 0.045)
            boarded = x < 0 and k == 4
            if boarded:
                for y in (1.68, 1.88, 2.1, 2.3):
                    b.beam(obj, "wood", (px + x * 0.03, y + b.rng.normal(0, 0.02), z0 - 0.02), (px + x * 0.03, y + b.rng.normal(0, 0.02), z1 + 0.02), 0.025, 0.17)
                continue
            for y, h in ((1.61, 0.06), (2.4, 0.05), (2.13, 0.03)):
                b.box(obj, "wood", (px, y, m), (0.035, h, w), None, 0.003, (0.7, 0.45, 0.3))
            for q in (-1, 1):
                b.box(obj, "wood", (px, 2.0, m + q * (w / 2 - 0.02)), (0.035, 0.8, 0.045), None, 0.003, (0.7, 0.45, 0.3))
            p = np.array([[(px, y, z) for y in (1.6, 2.4)] for z in (m - w / 2, m + w / 2)])
            b.grid(obj + "Glass", "glass", p, np.array([[(z + k, y) for y in (0, 0.8)] for z in (0, w)]), toward=(x * 9, 2, m))
            inside = x * (SIDE - 0.12)
            kind = (k * 5 + (3 if x > 0 else 0)) % 4
            rod = [(inside, 2.38, m - w / 2), (inside, 2.38, m + w / 2)]
            b.tube(obj, "brass", rod, 0.006, 6)
            tone = [(0.95, 0.75, 0.45), (0.85, 0.35, 0.25), (0.95, 0.9, 0.75), (0.5, 0.6, 0.55)][(k + (2 if x > 0 else 0)) % 4]
            if kind in (0, 2):
                for q in (-1, 1):
                    e = m + q * w / 2
                    things.cloth_piece(b, obj, [(inside, 2.38, e), (inside, 2.38, e - q * w * 0.2), (inside, 2.38, e - q * w * 0.36)], 0.78, tone, folds=2.4, n=(12, 6))
            elif kind == 1:
                things.cloth_piece(b, obj, [(inside, 2.38, m - w / 2), (inside, 2.38, m), (inside, 2.38, m + w / 2)], 0.42, tone, folds=3.0, n=(16, 5))
    # Panes at the ends.
    for pts in (front, back):
        for k0, k1 in ((5, 10), (10, 18), (18, 23)):
            q = pts[k0:k1 + 1]
            p = q[:, None, :] * vec(0.985, 1, 0.99) + kit.UP * np.array([1.6, 2.42])[None, :, None]
            s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))])
            b.grid(obj + "Glass", "glass", p, np.stack(np.broadcast_arrays(s[:, None], np.array([0, 0.8])[None]), -1), toward=p + unit(q)[:, None, :] * 4)

    # Roof: a flat arc, over it the raised part with its small windows.
    pts = np.vstack([front, back])
    z = np.linspace(-END - 0.12, END + 0.12, 41)
    half = np.interp(np.abs(z), [0, HALF, HALF + 0.5, END - 0.25, END, END + 0.12], [SIDE + 0.06, SIDE + 0.06, SIDE + 0.02, 0.86, 0.6, 0.35])
    u = np.linspace(-1, 1, 15)
    p = np.stack(np.broadcast_arrays(half[:, None] * u[None], 2.74 + 0.26 * (1 - np.abs(u[None]) ** 2.4) * np.interp(np.abs(z), [0, HALF, END + 0.12], [1, 1, 0.35])[:, None], z[:, None]), -1)
    b.grid(obj, "canvas_roof", p, np.stack(np.broadcast_arrays(z[:, None], u[None] * SIDE), -1), toward=p + kit.UP)
    b.grid(obj, "wood_dark", p - vec(0, 0.03, 0), np.stack(np.broadcast_arrays(z[:, None], u[None] * SIDE), -1), toward=p - kit.UP, colour=(1.2, 1.0, 0.8))
    lz = 2.5
    for x in (-1, 1):
        b.box(obj, "coach", (x * 0.5, 3.1, 0), (0.03, 0.26, lz * 2), None, 0.004, CREAM)
        for k in range(8):
            zz = -lz + 0.32 + k * (2 * lz - 0.64) / 7
            b.box(obj, "pane", (x * 0.518, 3.11, zz), (0.006, 0.13, 0.46), None, 0.0, (0.55, 0.45, 0.32) if (k + x) % 3 else (0.1, 0.08, 0.06))
    for q in (-1, 1):
        b.box(obj, "coach", (0, 3.1, q * lz), (1.03, 0.26, 0.03), None, 0.004, CREAM)
    p = np.stack(np.broadcast_arrays(np.linspace(-0.62, 0.62, 9)[None], 3.23 + 0.09 * (1 - np.linspace(-1, 1, 9)[None] ** 2), np.linspace(-lz - 0.1, lz + 0.1, 12)[:, None]), -1)
    b.grid(obj, "canvas_roof", p, np.stack([p[..., 2], p[..., 0]], -1), toward=p + kit.UP)
    b.grid(obj, "canvas_roof", p - vec(0, 0.02, 0), np.stack([p[..., 2], p[..., 0]], -1), toward=p - kit.UP)
    # The bow that once touched the wire, bent down.
    for x in (-1, 1):
        b.tube(obj, "rust", [(x * 0.3, 3.3, 0.5), (x * 0.36, 3.7, -0.25), (x * 0.62, 3.95, -1.0), (x * 0.55, 3.99, -1.12)], 0.018, 7)
    b.tube(obj, "rust", [(-0.55, 3.99, -1.12), (0, 4.02, -1.16), (0.55, 3.99, -1.12)], 0.022, 8)
    b.box(obj, "rust", (0, 3.34, 0.5), (0.8, 0.06, 0.5), None, 0.01)

    # Floor, steps, and the parts below it.
    b.box(obj, "wood", (0, FLOOR - 0.03, 0), (2 * SIDE - 0.1, 0.05, 2 * END - 0.5), None, 0.0, (0.8, 0.7, 0.6), grain=2)
    for q in (-1, 1):
        b.box(obj, "iron", (0, 0.62, q * (END - 0.02)), (1.5, 0.12, 0.08), None, 0.01)
        b.tube(obj, "rust", [(-0.75, 0.62, q * (END + 0.1)), (0, 0.62, q * (END + 0.17)), (0.75, 0.62, q * (END + 0.1))], 0.035, 8)
        b.tube(obj, "rust", [(0, 0.55, q * END), (0, 0.55, q * (END + 0.42))], 0.03, 8)
        # A round lamp that has gone out.
        c = vec(0, 1.32, q * (END + 0.02))
        b.lathe(obj, "brass", c, [(0, -0.02), (0.11, -0.02), (0.13, 0.08), (0.13, 0.08), (0.115, 0.085), (0.105, 0.05)], 22, kit.turn_x(90 * q))
        b.lathe(obj, "matter", c, [(0.106, 0.05), (0.06, 0.066), (0, 0.072)], 22, kit.turn_x(90 * q), (0.75, 0.72, 0.6))
    b.box(obj, "iron", (0, 0.6, 0), (1.7, 0.14, 2 * HALF + 0.6), None, 0.01, (0.6, 0.55, 0.5))
    for z0 in (-1.25, 1.25):
        for x in (-1, 1):
            wheel = vec(x * 0.5, 0.37, z0)
            turn = kit.turn_z(-90 * x)
            b.lathe(obj, "rust", wheel, [(0, 0.05), (0.09, 0.05), (0.1, 0.02), (0.29, 0.015), (0.3, 0.05), (0.3, 0.05), (0.37, 0.05), (0.37, 0.05), (0.37, -0.03), (0.4, -0.04), (0.4, -0.06), (0, -0.06)], 30, turn)
            b.box(obj, "rust", (x * 0.72, 0.38, z0), (0.14, 0.24, 0.26), None, 0.02)
            for k in range(5):
                b.box(obj, "rust", (x * 0.72, 0.62 - k * 0.018 - 0.05, z0), (0.07, 0.014, 1.0 - k * 0.17), None, 0.0)
        b.tube(obj, "iron", [(-0.6, 0.37, z0), (0.6, 0.37, z0)], 0.05, 10)
    for x in (-1, 1):
        b.beam(obj, "rust", (x * 0.72, 0.5, -1.9), (x * 0.72, 0.5, 1.9), 0.05, 0.12)
        for z0 in (-0.5, 0.2, 0.7):
            b.box(obj, "rust", (x * 0.8, 0.45, z0), (0.3, 0.22, 0.4), None, 0.01)

    # The room inside.
    b.box(obj, "wood", (SIDE - 0.42, FLOOR + 0.42, 1.5), (0.7, 0.05, 1.9), None, 0.006, grain=2)
    b.box(obj, "cloth", (SIDE - 0.42, FLOOR + 0.52, 1.5), (0.66, 0.14, 1.8), None, 0.05, (0.55, 0.22, 0.18))
    b.box(obj, "cloth", (SIDE - 0.42, FLOOR + 0.62, 0.82), (0.55, 0.13, 0.36), None, 0.06, (0.9, 0.86, 0.78))
    things.table(b, obj, (SIDE - 0.45, FLOOR, -1.0), (0.6, 0.72, 1.0))
    things.stool(b, obj, (0.1, FLOOR, -1.0))
    things.jug(b, obj, (SIDE - 0.5, FLOOR + 0.72, -1.2), 0.26)
    things.pot(b, obj, (SIDE - 0.35, FLOOR + 0.72, -0.75), 0.1, 0.13)
    stove = vec(-SIDE + 0.45, FLOOR, 2.35)
    b.box(obj, "iron", stove + vec(0, 0.4, 0), (0.5, 0.6, 0.5), None, 0.015)
    b.box(obj, "ember", stove + vec(0.255, 0.33, 0), (0.01, 0.1, 0.2), None, 0.0)
    things.pot(b, obj, stove + vec(0, 0.7, 0), 0.14, 0.2)
    b.tube(obj, "rust", [stove + vec(0, 0.7, 0.15), stove + vec(0, 2.6, 0.15)], 0.06, 12)
    for k, y in enumerate((1.55, 2.0)):
        b.box(obj, "wood", (0.0, FLOOR + y - 0.4, HALF - 0.12), (1.5, 0.03, 0.24), None, 0.004)
        for x in np.arange(-0.6, 0.7, 0.24):
            if b.rng.random() < 0.8:
                (things.jug if b.rng.random() < 0.5 else things.pot)(b, obj, (x, FLOOR + y - 0.385, HALF - 0.12), **({"h": 0.22} if False else {}))
    for z0 in (-1.8, -0.3, 0.4):
        things.pot(b, obj, (0.1 + b.rng.normal(0, 0.2), 2.28, z0), 0.1, 0.12)
        b.tube(obj, "rope", [(0.1, 2.95, z0), (0.1, 2.5, z0)], 0.004, 5)
