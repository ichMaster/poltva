"""Small things for the sets: lanterns, barrels, crates, furniture, laundry, boats."""

import math

import numpy as np

import kit
from kit import WHITE, frame, tint, unit, vec

LINEN = [(1.0, 0.98, 0.93), (0.95, 0.92, 0.84), (0.86, 0.8, 0.7), (0.62, 0.66, 0.68), (0.72, 0.42, 0.33), (0.85, 0.68, 0.42),
         (0.5, 0.55, 0.45), (0.95, 0.93, 0.88)]


def lantern(b, obj="Lantern", at=(0, 0, 0)):
    """An oil lantern below its hook: ring, cap, four bars, glass with a flame, tank. 0.42 m."""
    at = np.asarray(at, dtype=float)
    a = np.linspace(0, 2 * math.pi, 17)
    b.tube(obj, "iron", at + np.stack([np.cos(a) * 0.028, np.sin(a) * 0.028 - 0.03, 0 * a], 1), 0.004, 6, caps=False)
    b.lathe(obj, "iron", at, [(0.075, -0.155), (0.082, -0.15), (0.05, -0.105), (0.05, -0.105), (0.03, -0.09), (0.024, -0.065), (0.0, -0.058)], 14)
    b.lathe(obj, "iron", at, [(0.0, -0.4), (0.07, -0.4), (0.075, -0.39), (0.075, -0.345), (0.062, -0.335), (0.03, -0.33), (0.0, -0.33)], 14)
    b.lathe(obj, "brass", at, [(0.0, -0.332), (0.03, -0.332), (0.026, -0.3), (0.012, -0.295), (0.0, -0.295)], 10)
    for k in range(4):
        c = math.pi / 4 + k * math.pi / 2
        p = vec(math.cos(c) * 0.07, 0, math.sin(c) * 0.07)
        b.tube(obj, "iron", [at + p + vec(0, -0.345, 0), at + p * 1.03 + vec(0, -0.15, 0)], 0.0045, 6, caps=False)
    for y in (-0.21, -0.28):
        b.tube(obj, "iron", at + np.stack([np.cos(a) * 0.071, 0 * a + y, np.sin(a) * 0.071], 1), 0.003, 5, caps=False)
    b.lathe(obj + "Glass", "lantern_glass", at, [(0.045, -0.335), (0.058, -0.29), (0.058, -0.21), (0.045, -0.155)], 14)
    b.lathe(obj + "Glass", "flame", at, [(0.0, -0.298), (0.011, -0.285), (0.014, -0.268), (0.008, -0.24), (0.0, -0.215)], 8)


def wall_lamp(b, obj="WallLamp"):
    """A bracket on a wall at the origin that points towards +z, with a hook 0.42 m in front of it."""
    b.box(obj, "rust", (0, 0, 0.01), (0.06, 0.22, 0.02), None, 0.004)
    b.tube(obj, "rust", [(0, 0.07, 0.01), (0, 0.075, 0.25), (0, 0.06, 0.4), (0, 0.03, 0.43)], 0.008, 7)
    b.tube(obj, "rust", [(0, -0.09, 0.01), (0, -0.02, 0.14), (0, 0.065, 0.3)], 0.006, 6)


def barrel(b, obj, at, r=0.29, h=0.86, basis=None, mat="wood", bulge=0.05, lid=True):
    at = np.asarray(at, dtype=float)
    basis = np.eye(3) if basis is None else basis
    y = np.linspace(0, h, 9)
    prof = np.stack([r + bulge * np.sin(y / h * math.pi), y], 1)
    n = 16
    for k in range(n):
        # Staves with a groove between them.
        a0, a1 = 2 * math.pi * k / n + 0.012, 2 * math.pi * (k + 1) / n - 0.012
        rr = prof[:, 0] + b.rng.normal(0, 0.002)
        ang = np.linspace(a0, a1, 3)
        p = np.stack([rr[:, None] * np.cos(ang), np.broadcast_to(prof[:, 1, None], (9, 3)), rr[:, None] * np.sin(ang)], -1)
        c = np.stack([0 * rr, prof[:, 1], 0 * rr], -1)[:, None, :]
        out = p + (p - c)
        sh = b.rng.uniform(0, 30, 2)
        uv = np.stack(np.broadcast_arrays(prof[:, 1, None] + sh[0], ang[None, :] * r + sh[1]), -1)
        b.grid(obj, mat, at + p @ basis.T, uv, toward=at + out @ basis.T, colour=tint(b.rng, WHITE, 0.14))
    for t in (0.07, 0.24, 0.76, 0.93):
        rr = r + bulge * math.sin(t * math.pi) + 0.004
        b.lathe(obj, "rust", at, [(rr, t * h - 0.02), (rr + 0.004, t * h - 0.02), (rr + 0.004, t * h + 0.02), (rr, t * h + 0.02)], 20, basis)
    if lid:
        for y0 in (0.05, h - 0.04):
            for k in range(5):
                x = (k - 2) * r * 0.4
                w = 2 * math.sqrt(max(r * r * 0.94 - x * x, 0.002))
                b.box(obj, mat, at + basis @ vec(x, y0, 0), (w, r * 0.39, 0.02), basis @ frame((0, 0, 1)), 0.003, tint(b.rng))
    else:
        b.lathe(obj, mat, at, [(r - 0.02, h), (r - 0.03, 0.1), (0.0, 0.1)], 16, basis)


def crate(b, obj, at, size=(0.7, 0.5, 0.5), turn=0.0, mat="wood", full=True):
    at = np.asarray(at, dtype=float)
    q = kit.turn_y(turn)
    w, h, d = size
    n = max(2, int(h / 0.13))
    for k in range(n):
        y = (k + 0.5) * h / n
        for z in (-d / 2, d / 2):
            b.box(obj, mat, at + q @ vec(0, y, z), (w, h / n - 0.012, 0.018), q, 0.003, tint(b.rng))
        for x in (-w / 2, w / 2):
            b.box(obj, mat, at + q @ vec(x, y, 0), (d - 0.02, h / n - 0.012, 0.018), q @ kit.turn_y(90), 0.003, tint(b.rng))
    for x in (-1, 1):
        for z in (-1, 1):
            b.box(obj, mat, at + q @ vec(x * (w / 2 - 0.02), h / 2, z * (d / 2 + 0.018)), (h, 0.07, 0.018), q @ frame((0, 1, 0), (0, 0, 1)), 0.003, tint(b.rng))
    if full:
        m = max(2, int(d / 0.14))
        for k in range(m):
            b.box(obj, mat, at + q @ vec(0, h + 0.01, (k + 0.5) * d / m - d / 2), (w + 0.04, 0.02, d / m - 0.01), q, 0.003, tint(b.rng))


def table(b, obj, at, size=(1.3, 0.76, 0.75), turn=0.0, mat="wood"):
    at, q = np.asarray(at, dtype=float), kit.turn_y(turn)
    w, h, d = size
    n = max(2, int(d / 0.16))
    for k in range(n):
        b.box(obj, mat, at + q @ vec(0, h - 0.018, (k + 0.5) * d / n - d / 2), (w, 0.034, d / n - 0.006), q, 0.004, tint(b.rng))
    for x in (-1, 1):
        for z in (-1, 1):
            b.box(obj, mat, at + q @ vec(x * (w / 2 - 0.08), h / 2 - 0.02, z * (d / 2 - 0.07)), (h - 0.04, 0.06, 0.06), q @ frame((0, 1, 0)), 0.005, tint(b.rng))
        b.box(obj, mat, at + q @ vec(x * (w / 2 - 0.08), h - 0.09, 0), (d - 0.1, 0.08, 0.025), q @ kit.turn_y(90), 0.003, tint(b.rng))


def stool(b, obj, at, turn=0.0, h=0.45, mat="wood"):
    at, q = np.asarray(at, dtype=float), kit.turn_y(turn)
    b.box(obj, mat, at + vec(0, h, 0), (0.36, 0.035, 0.3), q, 0.006, tint(b.rng))
    for x in (-1, 1):
        for z in (-1, 1):
            b.beam(obj, mat, at + q @ vec(x * 0.17, 0, z * 0.14), at + q @ vec(x * 0.12, h, z * 0.1), 0.035, 0.035)


def bench(b, obj, at, length=1.4, turn=0.0, h=0.44, mat="wood"):
    at, q = np.asarray(at, dtype=float), kit.turn_y(turn)
    for k in (-1, 1):
        b.box(obj, mat, at + q @ vec(0, h, k * 0.085), (length, 0.04, 0.155), q, 0.005, tint(b.rng))
        b.box(obj, mat, at + q @ vec(k * (length / 2 - 0.2), h / 2, 0), (h, 0.28, 0.04), q @ frame((0, 1, 0), (1, 0, 0)), 0.004, tint(b.rng))


def pot(b, obj, at, r=0.12, h=0.16, mat="iron", handle=True):
    b.lathe(obj, mat, at, [(0, 0), (r * 0.85, 0), (r, 0.03), (r, h), (r * 1.06, h), (r * 1.06, h + 0.008), (r * 0.95, h), (r * 0.9, h * 0.5)], 16)
    if handle:
        a = np.linspace(0, math.pi, 10)
        b.tube(obj, "iron", np.asarray(at) + np.stack([np.cos(a) * r, h + np.sin(a) * r * 0.9, 0 * a], 1), 0.004, 5)


def jug(b, obj, at, h=0.3, mat="clay", colour=WHITE):
    b.lathe(obj, mat, at, [(0, 0), (h * 0.22, 0), (h * 0.36, h * 0.25), (h * 0.36, h * 0.5), (h * 0.16, h * 0.8), (h * 0.18, h), (h * 0.14, h)], 14, colour=colour)


def sack(b, obj, at, r=0.28, h=0.55, colour=(0.8, 0.72, 0.58)):
    at = np.asarray(at, dtype=float)
    a, y = np.meshgrid(np.linspace(0, 2 * math.pi, 19), np.linspace(0, 1, 10), indexing="ij")
    k = b.rng.uniform(0, 9)
    rr = r * np.interp(y, [0, 0.08, 0.35, 0.7, 0.88, 1.0], [0.75, 1.0, 1.05, 0.8, 0.28, 0.42]) * (1 + 0.07 * np.sin(a * 3 + k) + 0.05 * np.sin(a * 5 + y * 7 + k))
    p = at + np.stack([rr * np.cos(a), y * h, rr * np.sin(a)], -1)
    b.grid(obj, "canvas", p, np.stack([a * r, y * h], -1), toward=2 * p - (at + vec(0, h / 2, 0)), colour=tint(b.rng, colour), closed=True)


def rope(b, obj, a, c, sag=0.3, r=0.011, n=16, mat="rope", colour=WHITE):
    """A rope that hangs between two points."""
    t = np.linspace(0, 1, n)[:, None]
    p = np.asarray(a, dtype=float) * (1 - t) + np.asarray(c, dtype=float) * t - vec(0, 1, 0) * (4 * sag * t * (1 - t))
    b.tube(obj, mat, p, r, 7, colour)
    return p


def cloth_piece(b, obj, top, down, colour, mat="cloth", folds=2.0, n=(12, 12), narrow=0.0, ragged=0.02):
    """A piece of cloth that hangs from a line of points (m, 3). down is its length in metres."""
    top = np.asarray(top, dtype=float)
    m = n[0]
    t = np.linspace(0, len(top) - 1, m)
    line = np.stack([np.interp(t, np.arange(len(top)), top[:, k]) for k in range(3)], 1)
    side = unit(np.cross(line[-1] - line[0], kit.UP))
    v = np.linspace(0, 1, n[1])
    u = np.linspace(0, 1, m)
    k = b.rng.uniform(0, 9)
    width = float(np.linalg.norm(line[-1] - line[0]))
    amp = 0.035 + 0.02 * b.rng.random()
    wave = (np.sin(u[:, None] * math.pi * 2 * folds + k) + 0.5 * np.sin(u[:, None] * math.pi * 2 * folds * 2.3 + k * 2 + v[None] * 2)) * amp * v[None] ** 0.6
    middle = line.mean(0)
    p = line[:, None, :] + (middle - line)[:, None, :] * (narrow * v[None, :, None] ** 0.8) - kit.UP * (v[None, :, None] * down)
    p[:, -1, 1] += b.rng.normal(0, ragged, m)
    p = p + side * wave[..., None]
    b.grid(obj, mat, p, np.stack(np.broadcast_arrays(u[:, None] * width + k, v[None] * down), -1), colour=colour, alpha=1.0)
    # The lower part hangs freely: the alpha tells the material.
    v_, n_, uv_, f_, rgba = b.parts[obj][mat][-1]
    rgba[:, 3] = 1.0 - np.broadcast_to(v[None] ** 1.5, (m, n[1])).ravel() * 0.95


def shirt(b, obj, line, colour):
    """A shirt pegged to the line by its hem, sleeves hanging."""
    line = np.asarray(line, dtype=float)
    cloth_piece(b, obj, line, 0.62, colour, folds=1.3, n=(10, 9), narrow=0.05)
    a, c = line[0], line[-1]
    out = unit(c - a)
    for p, d in ((a, -1), (c, 1)):
        low = p - vec(0, 0.42, 0)
        cloth_piece(b, obj, [low, low + out * d * 0.17 - vec(0, 0.05, 0)], 0.42, colour, folds=0.7, n=(5, 7), narrow=0.25)


def washing(b, obj, a, c, sag=0.25, fill=0.8, big=0.4, palette=LINEN):
    """A line with laundry between two points."""
    p = rope(b, obj, a, c, sag, 0.007, 30)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])

    def on(x):
        return np.array([np.interp(x, s, p[:, k]) for k in range(3)])

    x = 0.3 + b.rng.uniform(0, 0.4)
    while x < s[-1] - 0.7:
        if b.rng.random() > fill:
            x += b.rng.uniform(0.3, 0.8)
            continue
        colour = tint(b.rng, palette[b.rng.integers(len(palette))], 0.1)
        if b.rng.random() < big:
            w = min(b.rng.uniform(0.9, 1.7), s[-1] - 0.25 - x)
            cloth_piece(b, obj, [on(x + w * k / 4) for k in range(5)], b.rng.uniform(0.9, 1.5), colour, folds=b.rng.uniform(1.5, 3), n=(16, 12), narrow=0.04)
        elif b.rng.random() < 0.55:
            w = 0.5
            shirt(b, obj, [on(x + w * k / 3) for k in range(4)], colour)
        else:
            w = b.rng.uniform(0.25, 0.5)
            cloth_piece(b, obj, [on(x + w * k / 3) for k in range(4)], b.rng.uniform(0.35, 0.7), colour, folds=1.0, n=(7, 7))
        for e in (0.02, w - 0.02):
            b.box(obj, "wood", on(x + e) + vec(0, 0.005, 0), (0.07, 0.012, 0.012), frame((0, 1, 0)), 0.0)
        x += w + b.rng.uniform(0.06, 0.35)


def boat(b, obj, length=4.6, width=1.35, depth=0.5, mat="wood_dark"):
    """A flat boat around the origin, its water line at y = 0, the bow towards -z."""
    t = np.linspace(-1, 1, 17)
    half = width / 2 * np.where(t < 0, (1 - np.abs(t) ** 2.6 * 0.92), 1 - np.abs(t) ** 3 * 0.35)
    rise = np.where(t < 0, 0.24 * np.abs(t) ** 2.4, 0.08 * np.abs(t) ** 2)
    z = t * length / 2
    low = -0.12
    for side in (-1, 1):
        for k in range(4):
            y0, y1 = low + depth * k / 4, low + depth * (k + 1) / 4 - 0.006
            f0, f1 = 0.72 + 0.28 * (k / 4), 0.72 + 0.28 * ((k + 1) / 4)
            c = tint(b.rng)
            sh = b.rng.uniform(0, 20, 2)
            for inner in (0, 1):
                off = -0.022 * inner
                p = np.stack([np.stack([side * (half * f0 + off), y0 + rise * (0.5 + 0.5 * k / 4), z], -1),
                              np.stack([side * (half * f1 + off), y1 + rise * (0.5 + 0.5 * (k + 1) / 4), z], -1)], 1)
                b.grid(obj, mat, p, np.stack([np.stack([z, 0 * z], -1), np.stack([z, 0 * z + depth / 4], -1)], 1) + sh,
                       toward=p + vec(side * (1 if not inner else -1) * 5, 0, 0), colour=c)
        rail = np.stack([side * (half - 0.008), low + depth + rise, z], -1)
        b.tube(obj, mat, rail, 0.026, 6)
    p = np.stack([np.stack([-half * 0.72, low + 0.03 + rise * 0.5, z], -1), np.stack([half * 0.72, low + 0.03 + rise * 0.5, z], -1)], 1)
    b.grid(obj, mat, p, np.stack([np.stack([z, 0 * z], -1), np.stack([z, 0 * z + width], -1)], 1), toward=p + kit.UP)
    p = np.stack([np.stack([-half[-1:].repeat(2) * np.array([0.72, 1]), [low, low + depth + rise[-1]], [length / 2] * 2], -1),
                  np.stack([half[-1:].repeat(2) * np.array([0.72, 1]), [low, low + depth + rise[-1]], [length / 2] * 2], -1)])
    for d in (1, -1):
        b.grid(obj, mat, p - vec(0, 0, 0.02 if d < 0 else 0), np.array([[(0, 0), (0, .5)], [(1, 0), (1, .5)]]), toward=p + vec(0, 0, d))
    for zz in (-length * 0.2, length * 0.22):
        w = float(np.interp(zz, z, half)) * 0.95
        b.box(obj, mat, (0, low + depth * 0.68, zz), (2 * w, 0.035, 0.24), None, 0.005, tint(b.rng))


def ladder(b, obj, a, c, width=0.42, mat="wood", rung=0.3):
    a, c = np.asarray(a, dtype=float), np.asarray(c, dtype=float)
    d = c - a
    side = unit(np.cross(d, kit.UP)) if abs(unit(d)[1]) < 0.999 else vec(1, 0, 0)
    for k in (-1, 1):
        b.beam(obj, mat, a + side * k * width / 2, c + side * k * width / 2, 0.045, 0.06)
    for t in np.arange(rung / 2, np.linalg.norm(d), rung) / np.linalg.norm(d):
        b.tube(obj, mat, [a + d * t - side * width / 2, a + d * t + side * width / 2], 0.016, 7)


def railing(b, obj, points, h=1.0, mat="wood", post=1.3, thick=0.05, middle=True, rope_rail=False):
    """Posts and rails along a line of points on the floor."""
    p = np.asarray(points, dtype=float)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    n = max(1, int(round(s[-1] / post)))
    at = [np.array([np.interp(x, s, p[:, k]) for k in range(3)]) for x in np.linspace(0, s[-1], n + 1)]
    for q in at:
        lean = vec(b.rng.normal(0, 0.012), 0, b.rng.normal(0, 0.012))
        b.beam(obj, mat, q - vec(0, 0.1, 0), q + vec(0, h + 0.05, 0) + lean, thick * 1.2, thick * 1.2)
    for q, r in zip(at[:-1], at[1:]):
        for y in ([h, h * 0.52] if middle else [h]):
            if rope_rail:
                rope(b, obj, q + vec(0, y, 0), r + vec(0, y, 0), 0.05, 0.013, 8)
            else:
                b.beam(obj, mat, q + vec(0, y + b.rng.normal(0, 0.012), 0), r + vec(0, y + b.rng.normal(0, 0.012), 0), thick * 0.7, thick * 1.5)


def waterfall(b, obj, a, across, speed, height, width, spread=0.25):
    """A sheet of water that leaves an edge at a with a speed along a level direction."""
    a, across, speed = np.asarray(a, dtype=float), unit(across), np.asarray(speed, dtype=float)
    t = np.sqrt(np.linspace(0, 1, 22)) * math.sqrt(2 * height / 9.8)
    x = np.linspace(-0.5, 0.5, 7)
    line = a + speed * t[:, None] - kit.UP * (4.9 * t ** 2)[:, None]
    w = width * (1 + spread * t / t[-1])
    p = line[:, None, :] + across * (w[:, None] * x)[..., None]
    bow = np.cross(across, kit.UP) * ((0.25 - x ** 2) * width * 0.5)[None, :, None]
    down = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    b.grid(obj, "fall", p + bow, np.stack(np.broadcast_arrays(x[None] * width + b.rng.uniform(0, 5), down[:, None]), -1), toward=p + unit(speed) * 3)
    rgba = b.parts[obj]["fall"][-1][4]
    rgba[:, 3] = np.broadcast_to(x[None] + 0.5, (22, 7)).ravel()


def stairs(b, obj, a, c, width=1.1, mat="wood", rise=0.19, stringer=True, rail=True, thick=0.045, both=False):
    """An open wooden stair from a up to c."""
    a, c = np.asarray(a, dtype=float), np.asarray(c, dtype=float)
    n = max(2, int(round((c[1] - a[1]) / rise)))
    level = vec(c[0] - a[0], 0, c[2] - a[2])
    d = unit(level)
    side = np.cross(d, kit.UP)
    run = np.linalg.norm(level) / n
    for k in range(n):
        p = a + d * (k + 0.5) * run + kit.UP * ((k + 1) * (c[1] - a[1]) / n - thick / 2)
        b.beam(obj, mat, p - side * width / 2, p + side * width / 2, run + 0.03, thick)
    if stringer:
        for h in (-1, 1):
            o = side * h * (width / 2 - 0.02) - kit.UP * 0.1
            b.beam(obj, mat, a + o - d * 0.05, c + o, 0.05, 0.24)
    if rail:
        for h in ((-1, 1) if both else (1,)):
            o = side * h * width / 2
            m = max(1, int(round(np.linalg.norm(c - a) / 1.3)))
            for k in range(m + 1):
                q = a + (c - a) * k / m + o
                b.beam(obj, mat, q, q + vec(0, 1.0, 0), 0.06, 0.06)
            b.beam(obj, mat, a + o + vec(0, 1.0, 0), c + o + vec(0, 1.0, 0), 0.045, 0.08)
            b.beam(obj, mat, a + o + vec(0, 0.55, 0), c + o + vec(0, 0.55, 0), 0.03, 0.07)

