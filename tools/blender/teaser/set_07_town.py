"""Shots 07, 08 and 10: a town around a round reservoir, 43 m across, under a brick dome.

Angles are in degrees: 0 lies at -z, where the large tunnel opens, 90 to the right at +x, 180 at the camera.
The water is at the height 0. Five terraces stand one above and behind the other."""

import math

import numpy as np

import houses
import kit
from kit import Arch, WHITE, place_matrix, tint, vec
from stage import Stage
from tunnels import Spine, Tunnel, pipe_run, planks, rubble, stalactites
import things

WALL = 30.6
SPRING, RISE = 16.6, 13.5
# Front edge and height of the terraces, from the quay up.
EDGE = [21.5, 24.0, 25.5, 26.9, 28.1]
FLOOR = [0.7, 4.1, 7.4, 10.6, 13.6]
# How far behind the edge the houses begin.
WALK = [2.1, 1.9, 1.9, 1.8, 1.6]
MOUTH_HALF, MOUTH_SPRING = 4.0, 3.4
GAP = 11.5


def at(r, degrees, y=0.0):
    a = math.radians(degrees)
    return vec(math.sin(a) * r, y, -math.cos(a) * r)


def inwards(degrees):
    """A basis whose +z looks to the middle of the reservoir."""
    return kit.turn_y(-degrees)


def arc(r, a0, a1, y, step=1.2):
    n = max(2, int(abs(a1 - a0) * math.pi / 180 * r / step) + 1)
    return np.array([at(r, a, y) for a in np.linspace(a0, a1, n)])


# Bridges: terrace, from and to which angle, how far they hang through, their width.
BRIDGES = [(1, -66.0, 58.0, 0.7, 1.5), (2, -112.0, 34.0, 0.9, 1.4), (3, 102.0, -24.0, 0.9, 1.3), (1, 118.0, 205.0, 0.5, 1.4)]
# Stairs: from which terrace, angle at the foot, angle at the top.
STAIRS = [(0, 38.0, 48.0), (1, 60.0, 50.0), (2, 66.0, 76.0), (3, 88.0, 79.0), (0, -34.0, -44.0), (1, -58.0, -48.0), (2, -70.0, -80.0),
          (3, -96.0, -87.0), (0, 128.0, 137.5), (1, 150.0, 140.5), (0, -140.0, -149.0), (1, -152.0, -143.0), (2, 140.0, 149.0), (2, -160.0, -151.0)]


def bridge_line(k, n=40):
    level, a0, a1, drop, _ = BRIDGES[k]
    p0, p1 = at(EDGE[level] - 0.05, a0, FLOOR[level]), at(EDGE[level] - 0.05, a1, FLOOR[level])
    t = np.linspace(0, 1, n)[:, None]
    return p0 * (1 - t) + p1 * t - kit.UP * (4 * drop * t * (1 - t))


def in_gap(degrees, level, more=0.0):
    a = (degrees + 180) % 360 - 180
    return level < 2 and abs(a) < GAP + more


def shell(b):
    def wall(s, v):
        a = s / WALL
        p = np.stack([np.sin(a) * WALL, v, -np.cos(a) * WALL], -1)
        return p * (1 + kit.fbm(p * 0.3, 3, 7)[..., None] * vec(1, 0, 1) * 0.004)
    half = math.pi * WALL
    mouth = Arch(0.0, -0.05, MOUTH_HALF, MOUTH_SPRING)
    mouth.front = (0, 3, 0)
    exits = [Arch(math.radians(a) * WALL, FLOOR[level], 1.05, FLOOR[level] + 1.6) for level, a in ((2, 57.0), (3, -72.0), (4, 30.0), (4, -118.0), (1, -30.0), (2, 122.0))]
    b.surface("Wall", "brick_render", wall, (-half, half), (-0.05, SPRING), 0.55, vec(0, 8, 0), [mouth, *exits])
    b.ring("Mouth", "stone", wall, mouth, 0.7, 0.35, depth=0.6, stone=True)
    for e in exits:
        e.front = (0, e.spring, 0)
        b.ring("Mouth", "brick", wall, e, 0.3, 0.08)
        a = math.degrees(e.s / WALL)
        out, along = at(1, a), vec(math.cos(math.radians(a)), 0, math.sin(math.radians(a)))
        d = np.linspace(-0.1, 7, 12)
        for h in (-1, 1):
            v = np.linspace(0, 1.6 + 1.05 * math.pi / 2, 14)
            q = np.clip((v - 1.6) / 1.05, 0, math.pi / 2)
            x, y = np.where(v > 1.6, 1.05 * np.cos(q), 1.05) * h, e.base + np.where(v > 1.6, 1.6 + 1.05 * np.sin(q), v)
            p = out * (WALL + d[:, None, None]) + along * x[None, :, None] + kit.UP * y[None, :, None]
            b.grid("Mouth", "brick_dark", p, np.stack(np.broadcast_arrays(d[:, None], v[None]), -1), toward=out * (WALL + d[:, None, None]) + kit.UP * (e.base + 1.4))
        p = np.array([[out * (WALL + q) + along * x + kit.UP * (e.base + 0.02) for x in (-1.05, 1.05)] for q in (-0.2, 7)])
        b.grid("Mouth", "paving", p, np.array([[(q, x) for x in (0, 2.1)] for q in (0, 7)]), toward=p + kit.UP)
        p = np.array([[out * (WALL + 7) + along * x + kit.UP * (e.base + y) for x in (-1.2, 1.2)] for y in (-0.1, 3)])
        b.grid("Mouth", "brick_dark", p, np.array([[(x, y) for x in (0, 2.4)] for y in (0, 3)]), toward=vec(0, e.base, 0))
    # The large tunnel from which the flood will come.
    s = Spine([(0, 0, -WALL + 0.3), (0, 0, -WALL - 12), (2.5, 0, -WALL - 26), (9, 0, -WALL - 42)])
    t = Tunnel(s, MOUTH_HALF, MOUTH_SPRING, rough=0.05)
    t.shell(b, "Mouth", "brick_dark", 0, s.length, 0.55)
    t.rib(b, "MouthRib", "brick", 0.7, 0.3)
    for k, q in enumerate(np.arange(5, s.length, 6.0)):
        b.instance(f"MouthRib{k + 2}", "MouthRib", place_matrix(s.point(np.array([q]))[0], s.basis(float(q))))

    # The dome with its ribs, up to a dark round opening.
    top = math.acos(3.0 / WALL)

    def dome(s, v):
        a = s / WALL
        q = v / 22.0 * top
        r = np.cos(q) * WALL
        p = np.stack([np.sin(a) * r, SPRING + np.sin(q) * RISE, -np.cos(a) * r], -1)
        return p + kit.fbm(p * 0.3, 2, 8)[..., None] * 0.08
    b.surface("Dome", "brick_dark", dome, (-half, half), (0, 22.0), (0.9, 0.8), vec(0, 2, 0))
    q = np.linspace(0, top, 24)
    for side in (-1, 1):
        for z0, z1, r0, r1 in ((-0.45, 0.45, 0.55, 0.55), (side * 0.45, side * 0.45, 0.0, 0.55)):
            if side > 0 and z0 != z1:
                continue
            line = [np.stack([0 * q + z, SPRING + np.sin(q) * (RISE - r * 0.9), -np.cos(q) * (WALL - r)], -1) for z, r in ((z0, r0), (z1, r1))]
            b.grid("DomeRib", "brick", np.stack(line), np.stack([np.stack([0 * q + w, q * 20], -1) for w in (0, 0.9 if z0 != z1 else 0.55)]), toward=vec(side * 9 if z0 == z1 else 0, 6, 0 if z0 != z1 else -12))
    b.box("DomeRib", "stone", (0, SPRING - 0.5, -WALL + 0.35), (1.3, 1.2, 0.9), None, 0.05)
    b.box("DomeRib", "stone", (0, SPRING - 1.35, -WALL + 0.25), (1.0, 0.6, 0.6), None, 0.05)
    for k in range(20):
        b.instance(f"DomeRib{k + 2}", "DomeRib", place_matrix((0, 0, 0), kit.turn_y(18 * k + 9)))
    b.lathe("Ring", "stone", (0, SPRING + RISE * math.sin(top), 0), [(3.0, 5), (3.0, 0.0), (3.0, 0.0), (3.0, -0.5), (3.0, -0.5), (3.7, -0.45), (3.7, -0.45), (3.75, 0.3)], 48)
    b.lathe("Ring", "stone", (0, SPRING - 0.25, 0), [(WALL + 0.1, -0.3), (WALL - 0.3, -0.25), (WALL - 0.4, 0.1), (WALL - 0.4, 0.1), (WALL + 0.1, 0.3)][::1], 120)


def terraces(b):
    # The quay: stone in front, paved, with steps to the water.
    for a in np.arange(-180, 180, 3.0):
        if in_gap(a, 0, 1.0):
            continue
        q = inwards(a)
        b.box("Quay", "stone", at(EDGE[0] + 0.3, a, FLOOR[0] / 2 - 0.1), (1.12, FLOOR[0] + 0.2, 0.62), q, 0.03, tint(b.rng, WHITE, 0.14), uv0=(a % 7 * 0.31, 0.05))
        b.box("Quay", "stone", at(EDGE[0] + 0.32, a, FLOOR[0] - 0.02), (1.13, 0.16, 0.8), q, 0.035, tint(b.rng, WHITE, 0.14), uv0=(a % 5 * 0.4, 0.02))
    g = np.linspace(GAP, 360 - GAP, 220)
    r = np.linspace(EDGE[0] + 0.5, WALL, 16)
    p = np.array([[at(x, a, FLOOR[0] - 0.02) for x in r] for a in g])
    p[..., 1] += kit.fbm(p * 0.8, 2, 3) * 0.02
    b.grid("Quay", "paving", p, np.stack(np.broadcast_arrays(np.radians(g)[:, None] * 25, r[None]), -1), toward=p + kit.UP)
    for side in (-1, 1):
        a = side * GAP
        p = np.array([[at(x, a, y) for y in (-0.05, FLOOR[0])] for x in (EDGE[0], WALL)])
        b.grid("Quay", "stone", p, np.array([[(x, y) for y in (0, 0.75)] for x in (0, 9.1)]), toward=(0, 0.3, -26))
    for a in (152.0, -158.0, 96.0, -84.0, 24.0):
        for k in range(4):
            b.box("Quay", "stone", at(EDGE[0] - 0.15 - k * 0.32, a, FLOOR[0] - 0.22 - k * 0.19), (2.4, 0.3, 0.42), inwards(a), 0.025, tint(b.rng, WHITE, 0.1))
    # Wooden terraces on posts and struts.
    for level in range(1, 5):
        e, y, wood = EDGE[level], FLOOR[level], f"Terrace{level}"
        turn = 360.0 / round(2 * math.pi * e / 2.35)
        for a in np.arange(-180 + turn / 2, 180, turn):
            if in_gap(a, level, 3.0):
                continue
            mid0, mid1 = a - turn / 2, a + turn / 2
            # Boards along the edge, five wide in front, broad ones behind.
            for w, x in ((0.21, e + 0.1), (0.21, e + 0.32), (0.21, e + 0.54), (0.21, e + 0.76), (0.28, e + 1.02), (0.28, e + 1.31), (0.28, e + 1.6)):
                over = b.rng.uniform(-0.25, 0.25)
                b.beam(wood, "wood", at(x, mid0 + over, y - 0.025), at(x, mid1 + over, y - 0.025 + b.rng.normal(0, 0.004)), w - 0.012, 0.045)
            if a % (2 * turn) < turn:
                p = np.array([[at(x, q, y - 0.05) for q in (mid0, mid1 + turn)] for x in (e + 1.6, WALL)])
                b.grid(wood, "wood", p, np.array([[(q, x) for q in (0, 4.7)] for x in (e, WALL)]), toward=p + kit.UP)
            b.grid(wood, "wood_dark", np.array([[at(x, q, y - 0.09) for q in (mid0, mid1)] for x in (e + 0.05, WALL)]), np.array([[(q, x) for q in (0, 2.35)] for x in (e, WALL)]), toward=(0, -40, 0))
            # The beam at the edge, joists, a post down to the terrace below, struts.
            b.beam(wood, "wood_dark", at(e + 0.08, mid0 - 0.1, y - 0.19), at(e + 0.08, mid1 + 0.1, y - 0.19), 0.13, 0.22)
            b.beam(wood, "wood_dark", at(e - 0.12, mid0, y - 0.18), at(e + 2.6, mid0, y - 0.18), 0.13, 0.17)
            foot = FLOOR[level - 1]
            if EDGE[level - 1] < e:
                b.beam(wood, "wood_dark", at(e + 0.12, mid0, foot - 0.05), at(e + 0.12, mid0, y - 0.28), 0.17, 0.17)
            for d in (-1, 1):
                b.beam(wood, "wood_dark", at(e + 0.12, mid0, y - 1.05), at(e + 0.12, mid0 + d * turn * 0.3, y - 0.28), 0.09, 0.1)
            # A railing, open where stairs and bridges arrive.
            opened = any(l == level - 1 and min(q0, q1) - 1.5 < a < max(q0, q1) + 1.5 for l, q0, q1 in STAIRS) and False
            ends = [q for l, a0, a1, _, _ in BRIDGES if l == level for q in (a0, a1)] + [q1 for l, _, q1 in STAIRS if l == level - 1]
            opened = any(abs((a - q + 180) % 360 - 180) < turn * 0.75 for q in ends)
            b.beam(wood, "wood", at(e + 0.06, mid0, y - 0.1), at(e + 0.06, mid0, y + 1.08) + vec(b.rng.normal(0, 0.02), 0, b.rng.normal(0, 0.02)), 0.09, 0.09)
            if not opened:
                for h, s in ((1.02, 0.09), (0.55, 0.07)):
                    b.beam(wood, "wood", at(e + 0.06, mid0 - 0.3, y + h + b.rng.normal(0, 0.012)), at(e + 0.06, mid1 + 0.3, y + h + b.rng.normal(0, 0.012)), 0.035, s)
                if b.rng.random() < 0.5:
                    for q in np.linspace(mid0, mid1, 9)[1:-1]:
                        b.beam(wood, "wood", at(e + 0.06, q, y), at(e + 0.06, q, y + 1.0), 0.02, 0.07)


def fill_houses(b):
    """Puts one of the fronts into every bay of every terrace. Returns the bays with their front line."""
    bays = []
    for level in range(5):
        r = EDGE[level] + WALK[level]
        n = round(2 * math.pi * r / houses.WIDE)
        for k in range(n):
            a = -180 + (k + 0.5) * 360 / n
            if in_gap(a, level, 3.5):
                continue
            blocked = any(l == level and min(q0, q1) - 2.2 < a < max(q0, q1) + 2.2 for l, q0, q1 in STAIRS)
            way_out = any(l == level and abs(a - q) < 4.5 for l, q in ((2, 57.0), (3, -72.0), (4, 30.0), (4, -118.0), (1, -30.0), (2, 122.0)))
            if way_out:
                continue
            kind = int(b.rng.choice(len(houses.KINDS), p=houses.SHARE))
            if blocked:
                kind = houses.KINDS.index("wall")
            name = f"House{kind}_{b.rng.integers(houses.VARIANTS)}" if kind != houses.KINDS.index("wall") else f"House{kind}_0"
            wide = 2 * math.pi * r / n / houses.WIDE
            high = ((FLOOR[level + 1] if level < 4 else SPRING - 0.2) - FLOOR[level] - 0.12) / houses.HIGH
            basis = inwards(a) @ np.diag([wide, high, 1.0])
            b.instance(f"Bay{level}_{k}", name, place_matrix(at(r, a, FLOOR[level]), basis))
            bays.append((level, a, r, houses.KINDS[kind]))
    return bays


def bridges(b):
    for k, (level, a0, a1, drop, width) in enumerate(BRIDGES):
        name = f"Bridge{k + 1}"
        p = bridge_line(k, 90)
        s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])

        def on(x):
            return np.array([np.interp(x, s, p[:, i]) for i in range(3)])
        side = kit.unit(np.cross(p[-1] - p[0], kit.UP))
        for x in np.arange(0.12, s[-1], 0.25):
            c = on(x)
            w = width * b.rng.uniform(0.94, 1.05) / 2
            up = kit.UP * b.rng.normal(0, 0.006)
            b.beam(name, "wood", c - side * w - up, c + side * w + up, 0.225, 0.045)
        for h in (-1, 1):
            for off, y, r in ((0.42, -0.07, 0.05), (0.5, 1.05, 0.022), (0.5, 0.55, 0.016)):
                q = np.array([on(x) for x in np.linspace(0, s[-1], 60)]) + side * h * width * off + kit.UP * y
                b.tube(name, "rope" if r < 0.04 else "wood_dark", q, r, 7)
            for x in np.arange(0.4, s[-1], 1.55):
                c = on(x) + side * h * width * 0.5
                b.beam(name, "wood_dark", c - kit.UP * 0.12, c + kit.UP * 1.1, 0.055, 0.055)
            # Long ropes up to the dome carry it, all but the short one.
            for x in [] if k == 3 else np.linspace(s[-1] * 0.16, s[-1] * 0.84, 5):
                c = on(x) + side * h * width * 0.52
                r = math.hypot(c[0], c[2])
                roof = SPRING + RISE * math.sin(math.acos(min(r / WALL, 0.999))) - 0.3
                b.tube(name, "rope", [c - kit.UP * 0.1, vec(c[0], roof, c[2])], 0.017, 6)


def build():
    b = kit.Batch(7)
    shell(b)
    terraces(b)
    sources = houses.fronts(b)
    bays = fill_houses(b)
    bridges(b)
    for level, a0, a1 in STAIRS:
        r = EDGE[level + 1] + 0.62 if level > 0 else EDGE[1] - 0.75
        foot = at(EDGE[level] + (0.75 if level > 0 else 1.6), a0, FLOOR[level])
        head = at(EDGE[level + 1] + (0.0 if level == 0 else 0.0) - 0.1, a1, FLOOR[level + 1])
        things.stairs(b, "Stairs", foot, head, 1.15, both=True)
    # Rafts in the middle: planks on barrels, a market of a few stalls, boats that lie beside them.
    rafts = [((-3.4, -3.0), 5.2, 3.4, 12), ((3.0, -5.6), 4.2, 3.0, -20), ((1.4, 1.0), 4.6, 3.0, 30)]
    for i, ((x, z), w, d, turn) in enumerate(rafts):
        q = kit.turn_y(turn)
        c = vec(x, 0.42, z)
        for k in range(int(w / 0.22)):
            o = (k + 0.5) * 0.22 - w / 2
            b.box("Rafts", "wood", c + q @ vec(o, b.rng.normal(0, 0.005), 0), (d * b.rng.uniform(0.96, 1.04), 0.045, 0.205), q @ kit.turn_y(90), 0.006, tint(b.rng))
        for k in range(int(w / 0.75)):
            for h in (-1, 1):
                things.barrel(b, "Rafts", c + q @ vec((k + 0.5) * 0.75 - w / 2 + 0.1, -0.33, h * d * 0.33 - 0.42), 0.27, 0.84, q @ kit.turn_x(90))
        for h in (-1, 1):
            for m in (-1, 1):
                b.beam("Rafts", "wood_dark", c + q @ vec(h * w * 0.42, 0, m * d * 0.42), c + q @ vec(h * w * 0.42, 2.3 + 0.3 * (m > 0), m * d * 0.42), 0.09, 0.09)
        top = [c + q @ vec(h * w * 0.44, 2.6 if m > 0 else 2.3, m * d * 0.46) for m in (-1, 1) for h in np.linspace(-1, 1, 9)]
        roof = np.array(top).reshape(2, 9, 3)
        roof = np.stack([roof[0] * (1 - t) + roof[1] * t - kit.UP * (0.16 * math.sin(math.pi * t) + 0.05 * np.abs(np.sin(np.linspace(0, 4 * math.pi, 9))))[:, None] for t in np.linspace(0, 1, 7)])
        b.grid("Rafts", "canvas", roof, np.stack([roof[..., 0], roof[..., 2]], -1), toward=roof + kit.UP * 5, colour=[(0.75, 0.45, 0.35), (0.9, 0.8, 0.6), (0.55, 0.62, 0.55)][i])
        things.table(b, "Rafts", c + q @ vec(-0.4, 0.02, 0.5), (1.9, 0.8, 0.7), turn)
        for k in range(5):
            at_ = c + q @ vec(-1.1 + k * 0.36, 0.82, 0.5 + b.rng.normal(0, 0.08))
            (things.jug if k % 2 else things.pot)(b, "Rafts", at_)
        things.crate(b, "Rafts", c + q @ vec(w * 0.36, 0.02, -0.6), (0.7, 0.5, 0.5), turn + 10)
        things.sack(b, "Rafts", c + q @ vec(w * 0.3, 0.02, 0.35))
    planks(b, "Rafts", (-1.2, 0.46, -2.7), (0.0, 0.46, 0.4), 0.9)
    planks(b, "Rafts", (-0.9, 0.46, -4.3), (1.2, 0.46, -5.3), 0.8)
    # A gangway from the rafts to the quay on the left.
    k0, k1 = vec(-5.7, 0.44, -2.5), at(EDGE[0] + 0.2, -84, FLOOR[0] + 0.03)
    n = 6
    for k in range(n):
        p, q = k0 + (k1 - k0) * k / n, k0 + (k1 - k0) * (k + 1) / n
        p[1] = q[1] = 0.44 + 0.03 * (k % 2)
        if k == n - 1:
            q = k1
        planks(b, "Rafts", p, q, 1.0, "wood", 0.25, 0.045, lengthwise=True)
        if k:
            things.barrel(b, "Rafts", p + vec(0.0, -0.36, -0.42), 0.27, 0.84, kit.turn_x(90))
    # What stands on the quay.
    for _ in range(46):
        a = b.rng.uniform(16, 344)
        if any(l == 0 and min(q0, q1) - 2 < (a + 180) % 360 - 180 < max(q0, q1) + 2 for l, q0, q1 in STAIRS) or 150 < a < 175:
            continue
        p = at(EDGE[0] + b.rng.uniform(1.5, 1.95), a, FLOOR[0])
        pick = b.rng.integers(5)
        if pick < 2:
            things.barrel(b, "Goods", p, lid=pick == 0)
        elif pick == 2:
            things.crate(b, "Goods", p, (0.8, 0.5, 0.5), -a + b.rng.normal(0, 8))
        elif pick == 3:
            things.sack(b, "Goods", p)
        else:
            things.bench(b, "Goods", p, 1.4, -a)
    for a in np.arange(20, 341, 14.0):
        p = at(EDGE[0] + 0.45, a, FLOOR[0])
        b.lathe("Goods", "iron", p, [(0.11, 0), (0.1, 0.3), (0.15, 0.34), (0.15, 0.4), (0.0, 0.44)], 12)
    # Laundry between posts, over the walks and over the water.
    for a0, a1, level, y in ((70, 84, 2, 2.4), (100, 114, 1, 2.3), (-60, -72, 3, 2.3), (-100, -116, 1, 2.35), (-118, -134, 2, 2.4), (126, 138, 3, 2.3), (20, 32, 3, 2.3), (-20, -34, 2, 2.4), (150, 163, 2, 2.35)):
        things.washing(b, "Laundry", at(EDGE[level] - 0.1, a0, FLOOR[level] + y), at(EDGE[level] - 0.1, a1, FLOOR[level] + y), 0.35, 0.9, 0.45)
    # In the foreground of shot 07.
    things.washing(b, "Laundry", at(EDGE[4] - 0.1, 199, FLOOR[4] - 0.35), at(EDGE[4] - 0.1, 184, FLOOR[4] - 0.35), 0.3, 0.95, 0.4)
    for (a0, l0), (a1, l1) in (((132, 3), (96, 3)), ((-128, 3), (-92, 3)), ((-150, 2), (-112, 2))):
        things.washing(b, "Laundry", at(EDGE[l0], a0, FLOOR[l0] + 1.9), at(EDGE[l1], a1, FLOOR[l1] + 1.9), 1.3, 0.75, 0.4)
    stalactites(b, "Ring", [at(b.rng.uniform(4, 16), b.rng.uniform(0, 360), 0) + vec(0, 28.2, 0) for _ in range(8)], 1.5)
    b.build(only_sources=sources + ["MouthRib"])
    kit.export("town.glb")
    scene(b, bays)


def scene(b, bays):
    rng = np.random.default_rng(70)
    st = Stage("07_town", "Town")
    st.environment(ambient=(0.45, 0.5, 0.46), ambient_energy=0.06, fog_density=0.0045, fog_length=90.0, anisotropy=0.25, exposure=1.3)
    st.model("Model", "town.glb")
    st.water((0, 0, 0), (2 * WALL - 8, 2 * WALL - 8), is_round=False, ripples=0.012, ripple_size_m=1.9, blur=0.014, drops=0.004, mirror_scale=0.8,
             body_color="Color(0.045, 0.05, 0.035, 1)", mirror_least=0.16)
    warm = [(1.0, 0.62, 0.28), (1.0, 0.68, 0.36), (1.0, 0.56, 0.22), (1.0, 0.72, 0.42)]
    # A lantern hangs in front of most houses, from the beam of the terrace above.
    count = 0
    for level, a, r, kind in bays:
        if rng.random() > (0.62 if kind != "wall" else 0.25):
            continue
        top = (FLOOR[level + 1] - 0.3) if level < 4 else FLOOR[4] + 2.5
        hook = at(r - rng.uniform(0.5, 1.2), a + rng.uniform(-2.5, 2.5), top)
        count += 1
        st.lantern(f"Lantern{count}", hook, float(rng.uniform(2.6, 4.6)) * (0.5 if level < 4 else 0.24), 7.5, drop=float(rng.uniform(0.05, 0.4)), tone=warm[rng.integers(4)], fog=0.9,
                   shadow=level < 4 and abs((a + 180) % 360 - 180) < 75 and count % 2 == 0)
    # Lanterns on the bridges.
    for k in range(len(BRIDGES)):
        p = bridge_line(k, 100)
        width = BRIDGES[k][4]
        side = kit.unit(np.cross(p[-1] - p[0], kit.UP))
        for i, j in enumerate((14, 34, 56, 78)):
            h = -1 if i % 2 else 1
            st.lantern(f"Bridge{k + 1}Lantern{i + 1}", p[j] + side * h * (width * 0.5 + 0.12) + kit.UP * 1.2, 2.4, 9.0, tone=warm[(k + i) % 4], fog=0.9, shadow=True)
    # Long chains of lanterns from the dome over the water.
    for k, (x, z, y) in enumerate(((-9.5, -7.0, 8.5), (7.5, 3.5, 7.5), (-6.0, 6.5, 10.5), (11.0, -8.5, 10.0), (0.8, -11.5, 9.5), (-13.5, 1.5, 6.8))):
        roof = SPRING + RISE * math.sin(math.acos(min(math.hypot(x, z) / WALL, 0.999))) - 0.2
        st.lantern(f"Hanging{k + 1}", (x, roof, z), 3.2, 13.0, drop=roof - y, tone=warm[k % 4], fog=1.0, model="lantern")
    # Close to the camera of shot 07: a lantern on each side.
    st.lantern("NearLeft", at(26.3, 187.5, 14.6), 3.4, 9.0, drop=1.2, tone=warm[0], shadow=True, fog=1.4)
    st.lantern("NearRight", at(26.6, 167.0, 14.6), 3.0, 9.0, drop=0.5, tone=warm[1], shadow=True, fog=1.4)
    # The market on the rafts and the boats.
    for k, (x, z, y) in enumerate(((-3.4, -2.6, 2.75), (3.0, -5.3, 2.75), (1.4, 1.3, 2.75))):
        st.lantern(f"Market{k + 1}", (x, y, z), 3.4, 8.0, tone=warm[k], shadow=True, fog=1.4)
    boats = [(-9.0, 5.5, 35), (8.5, -1.5, -60), (11.5, 6.0, 160), (-12.0, -8.0, 100), (5.0, 8.5, 80), (-3.0, 11.0, -100), (-6.6, -6.4, 15), (14.5, -11.0, 30)]
    for k, (x, z, turn) in enumerate(boats):
        path = st.node(f"Boat{k + 1}", "Node3D", st.group_node("Boats"), transform=stage_transform((x, 0.02, z), kit.turn_y(turn)))
        st.model("Model", "boat.glb", path)
        if k != 6:
            st.lantern("Lantern", (0, 1.35, -1.75), 2.2, 6.5, tone=warm[k % 4], parent=path, fog=1.4)
            pole = st.sub("CylinderMesh", top_radius=0.018, bottom_radius=0.025, height=1.4, radial_segments=6, rings=1, material=st.external("Material", "res://teaser/materials/wood_dark.tres"))
            st.node("Pole", "MeshInstance3D", path, mesh=pole, transform=stage_transform((0.12, 0.75, -1.8)))
        st.place(f"InBoat{k + 1}", vec(x, 0.05, z) + kit.turn_y(turn) @ vec(0, 0, 0.95), vec(x, 0, z) + kit.turn_y(turn) @ vec(0, 0, -5))
    # Light in the large tunnel and in the ways out.
    st.omni("MouthGlow", (2.0, 4.5, -WALL - 17), (1.0, 0.6, 0.3), 12.0, 20.0, fog=2.5)
    for k, (level, a) in enumerate(((2, 57.0), (3, -72.0), (4, 30.0), (4, -118.0), (1, -30.0), (2, 122.0))):
        st.omni(f"Out{k + 1}", at(WALL + 3.5, a, FLOOR[level] + 1.9), (1.0, 0.64, 0.32), 3.0, 7.0, fog=1.5)
    # What all the small lights together give to the dome, the water and the far side.
    st.omni("LiftMiddle", (0, 7.0, -2), (1.0, 0.7, 0.42), 1.6, 34.0, fog=0.25, specular=0.0, attenuation=0.7)
    st.omni("LiftDome", (0, 15.0, 0), (0.62, 0.74, 0.74), 1.6, 34.0, fog=0.1, specular=0.0, attenuation=0.7)
    st.omni("Opening", (0, 34.0, 0), (0.6, 0.66, 0.66), 0.5, 26.0, fog=0.2, specular=0.0)
    smoke = st.sub("QuadMesh", size="Vector2(1, 1)")
    k = 0
    for level, a, r, kind in bays:
        if kind in houses.WITH_PIPE and rng.random() < 0.8 and k < 16:
            k += 1
            h = float(rng.uniform(4.0, 7.0))
            p = at(r - 1.3, a, FLOOR[level] + 2.2 + h / 2)
            st.group_node("Smoke")
            st.node(f"Smoke{k}", "MeshInstance3D", "Smoke", mesh=smoke, transform=f"Transform3D({h * 0.45:.3f}, 0, 0, 0, {h:.3f}, 0, 0, 0, 1, {p[0]:.3f}, {p[1]:.3f}, {p[2]:.3f})",
                    material_override=st.external("Material", "res://teaser/materials/smoke.tres"), cast_shadow=0,
                    **{"instance_shader_parameters/thickness": 0.35, "instance_shader_parameters/rise": 0.07, "instance_shader_parameters/foot": 0.05,
                       "instance_shader_parameters/shift": 0.13 * k, "instance_shader_parameters/lean": float(rng.uniform(-0.15, 0.15))})

    # Cameras: the wide view, the edge of the water for shot 08, the flight for shot 10.
    st.camera("From", at(27.9, 176, 12.45), (0.3, 5.6, -14))
    st.camera("To", at(24.6, 178, 11.7), (0.1, 5.0, -14))
    st.camera("RingsFrom", at(23.0, 160, 1.95), at(9, 20, 1.6))
    st.camera("RingsTo", at(22.6, 161, 1.85), at(9, 20, 1.6))
    st.camera("FlightFrom", (6.4, 4.9, 3.4), (0.4, 3.3, -22.0))
    st.camera("FlightTo", (6.1, 5.0, 2.2), (0.4, 3.3, -22.0))

    # People. The old woman and the child sit and stand at the steps in the picture of the camera "Rings".
    st.place("OldWoman", at(EDGE[0] + 0.4, 151.5, FLOOR[0]), at(0, 0))
    st.place("Child", at(EDGE[0] + 0.15, 148.2, FLOOR[0]), at(0, 0))
    n = 0
    for level, a, r, kind in bays:
        near = abs(((a + 360) % 360) - 180)
        if rng.random() < (0.42 if level < 4 else 0.25) and n < 52 and near > 12:
            n += 1
            work = kind in ("workshop", "stall")
            p = at(r - (0.35 if work else rng.uniform(0.5, 1.5)), a + rng.uniform(-3, 3), FLOOR[level])
            target = at(r + 3, a) if work and rng.random() < 0.6 else at(0, rng.uniform(0, 360))
            st.place(f"{'Work' if work else 'Stand'}{n}", p, target)
    for k, (x, z, tx, tz) in enumerate(((-3.6, -3.3, -3.4, 0), (-2.4, -1.6, -3, -4), (3.4, -6.2, 3, 0), (2.2, -4.6, 3, -8), (1.0, 0.2, 1, 4), (2.6, 1.6, 0, 1))):
        st.place(f"Market{k + 1}", (x, 0.46, z), (tx, 0, tz))
    # Ways along the terraces and over the bridges, and those of the flight, up and out.
    for k, (level, a0, a1) in enumerate(((0, 20, 34), (0, 60, 122), (0, -100, -50), (1, 70, 112), (1, -100, -66), (2, -30, 24), (2, 90, 118), (3, -60, -30), (3, 20, 70))):
        st.way(f"Walk{k + 1}", arc(EDGE[level] + (1.15 if level else 1.0), a0, a1, FLOOR[level] + 0.01, 3.0))
    for k in range(len(BRIDGES)):
        level, a0, a1, _, _ = BRIDGES[k]
        p = bridge_line(k, 12) + vec(0, 0.03, 0)
        st.way(f"Bridge{k + 1}", [at(EDGE[level] + 1.0, a0, FLOOR[level] + 0.01), *p, at(EDGE[level] + 1.0, a1, FLOOR[level] + 0.01)])

    def flight(*stops):
        points = []
        for level, a0, a1 in stops:
            points += list(arc(EDGE[level] + 0.95, a0, a1, FLOOR[level] + 0.01, 4.0))
        return points
    st.way("Flee1", flight((0, 15, 38), (1, 48, 60), (2, 50, 57)) + [at(WALL + 4, 57, FLOOR[2] + 0.02)])
    st.way("Flee2", flight((0, -16, -34), (1, -44, -58), (2, -48, -70), (3, -80, -72.0)) + [at(WALL + 4, -72, FLOOR[3] + 0.02)])
    st.way("Flee3", flight((0, 100, 128), (1, 137.5, 150), (2, 140.5, 122)) + [at(WALL + 4, 122, FLOOR[2] + 0.02)])
    st.way("Flee4", [*(bridge_line(0, 12) + vec(0, 0.03, 0)), *flight((1, 58, 60), (2, 50, 57)), at(WALL + 4, 57, FLOOR[2] + 0.02)])
    st.way("Flee5", [*(bridge_line(1, 12) + vec(0, 0.03, 0)), *flight((2, 36, 57)), at(WALL + 4, 57, FLOOR[2] + 0.02)])
    st.way("Flee6", [*(bridge_line(2, 12) + vec(0, 0.03, 0)), *flight((3, -26, -72)), at(WALL + 4, -72, FLOOR[3] + 0.02)])
    st.way("Flood", [(9, 0, -WALL - 42), (2.5, 0, -WALL - 26), (0, 0, -WALL - 12), (0, 0, -WALL), (0, 0, -15), (0, 0, 0)])
    st.write()
    print(f"[teaser] {count} lanterns at the houses, {n} places on the terraces")


def stage_transform(position, basis=None):
    from stage import transform
    return transform(position, basis)
