"""The quays: stalls, soap boiling, the stove, cress under the lamps, fish racks and stores.
A strip along the walls and the view of the wall of marks stay free."""

import math
import random

import common

from . import cloth, furniture as fu
from .geo import Batch, Frame, beam, box, disc, grid, lathe, lerp, mix, rope, shade, spread, tint, tube
from .homes import chunk_of

HALL = common.LAYOUT["hall"]
QUAY = HALL["quay_y"]
WALL = HALL["width"] / 2
SOAP = [(0.90, 0.84, 0.66), (0.82, 0.74, 0.56), (0.76, 0.80, 0.68), (0.92, 0.88, 0.80)]
SMOKED = [(0.62, 0.44, 0.26), (0.70, 0.54, 0.34), (0.50, 0.38, 0.26)]
SILVER = [(0.66, 0.70, 0.70), (0.56, 0.62, 0.60)]


def build(batch):
    rng = random.Random(512)

    def spot(side, x, z, turn=0.0):
        """A frame on the quay. Its z axis points at the wall, where people walk past the stalls."""
        return fu.Kit(batch, f"Market_{chunk_of(z)}"), Frame((side * x, QUAY, z), side * math.pi / 2 + turn)

    # Right side, from the arrival bridge toward the wheel.
    _stall(*spot(1, 7.2, 16.2), rng, 2.3, "food")
    _stall(*spot(1, 7.2, 12.4, 0.04), rng, 2.1, "fish")
    _cress(*spot(1, 7.15, 8.0), rng, 2.6)
    _stove(batch, rng)
    _lamp_table(*spot(1, 7.0, -0.9), rng)
    _soap(batch, rng)
    # Left side.
    _cress(*spot(-1, 7.15, 15.0), rng, 2.8)
    _fish_rack(*spot(-1, 6.9, 11.0), rng, 2.2)
    _stall(*spot(-1, 7.2, 6.6, -0.03), rng, 2.4, "cloth")
    _stall(*spot(-1, 7.24, 3.2), rng, 1.9, "matches")
    _cress(*spot(-1, 7.15, -5.9), rng, 2.6)
    _fish_rack(*spot(-1, 6.9, -9.6), rng, 1.9)
    _stall(*spot(-1, 7.2, -13.4, 0.03), rng, 2.2, "pots")
    _stores(batch, rng)


def _stall(kit, f, rng, length, goods):
    """A counter of boards on trestles under an awning on four poles."""
    timber, c = kit("wood"), fu.wood(rng)
    h, depth, half = 0.86, 0.78, length / 2
    n = 5
    for i in range(n):
        box(timber, f, (rng.uniform(-0.02, 0.02), h - 0.016, (i + 0.5) * depth / n - depth / 2), (length, 0.032, depth / n - 0.007), tint(rng, c, 0.1), 0.006)
    for x in (-half + 0.3, half - 0.3):
        for z in (-1, 1):
            beam(timber, f(x, 0, z * 0.36), f(x, h - 0.09, z * 0.10), 0.05, 0.05, shade(c, 0.8))
        beam(timber, f(x, h - 0.065, -0.34), f(x, h - 0.065, 0.34), 0.06, 0.06, shade(c, 0.85))
        beam(timber, f(x, 0.3, -0.27), f(x, 0.3, 0.27), 0.03, 0.07, shade(c, 0.75))
    # A skirt of sacking closes the front below the counter.
    skirt = cloth.Hanging(rng, lambda t: f(lerp(-half + 0.03, half - 0.03, t), h - 0.02, depth / 2 - 0.02), 0, 1, f.z, h - 0.14, round(length / 0.24), 0.028,
                          [cloth.pick(rng, cloth.SAILCLOTH) for _ in range(2)], grime=0.6, sag=0.01, gap=0.012, floor=QUAY)
    skirt.build([kit("sailcloth")] * 2, 3, 6)
    front, back = 2.0, 2.28
    for x in (-half + 0.04, half - 0.04):
        for z, y in ((depth / 2 + 0.05, front), (-depth / 2 - 0.05, back)):
            tube(timber, [f(x, 0, z), f(x, y + 0.03, z)], 0.027, 6, fu.wood(rng))
        beam(timber, f(x, back - 0.02, -depth / 2 - 0.08), f(x, front - 0.02, depth / 2 + 0.08), 0.03, 0.03, shade(c, 0.9))
    for z, y in ((depth / 2 + 0.05, front), (-depth / 2 - 0.05, back)):
        tube(timber, [f(-half, y, z), f(half, y, z)], 0.02, 6, fu.wood(rng))
    base, stripe, ph = cloth.pick(rng, cloth.SAILCLOTH), rng.random() < 0.6, rng.uniform(0, 6)
    other = shade(base, 0.62)

    def awning(u, v):
        x = (u - 0.5) * (length + 0.24)
        if v <= 1:
            dip = 0.055 * math.sin(math.pi * v) * (1 + 0.5 * math.sin(math.pi * 3 * u + ph))
            p = f(x, lerp(back, front, v) + 0.024 - dip, lerp(-depth / 2 - 0.12, depth / 2 + 0.06, v))
        else:
            d = v - 1
            p = f(x, front + 0.02 - d * (1 + 0.12 * math.cos(u * length * 10)), depth / 2 + 0.085 + 0.02 * math.sin(u * 25 + ph))
        band = other if stripe and int(u * 11.99) % 2 else base
        return p, shade(band, 1 - 0.12 * math.sin(math.pi * min(v, 1)))
    grid(kit("sailcloth"), awning, spread(0, 1, 24), [0, 0.2, 0.45, 0.72, 0.94, 1.04, 1.2])
    _goods(kit, f.moved(0, h, 0), rng, length, depth, goods)
    fu.crate(kit, f.moved(-half + 0.35, 0, -0.62, 0.1), rng, 0.55, 0.34, 0.38)
    fu.sack(kit, f.moved(half - 0.3, 0, -0.65), rng, 0.2, 0.5)
    fu.stool(kit, f.moved(0.1, 0, -0.78, 0.3), rng)


def _goods(kit, f, rng, length, depth, goods):
    half = length / 2
    if goods == "food":
        x, scratch = -half + 0.3, fu.Kit(Batch(), "Unused")
        for colours, size in ((((0.86, 0.74, 0.62), (0.76, 0.52, 0.58)), 0.085), (((0.78, 0.58, 0.36),), 0.10), (((0.60, 0.50, 0.36),), 0.07),
                              (((0.82, 0.78, 0.66), (0.72, 0.70, 0.52)), 0.08)):
            fu.basket(kit, f.moved(x, 0, 0.12), rng, 0.22, 0.13)
            # The third basket holds rolled rags. What lay there before still takes its random numbers,
            # so that everything after it stays where its solid form is.
            fu.lumps(scratch if size == 0.07 else kit, "paint", f.moved(x, 0.05, 0.12), rng, 0.17, 13, size, colours, sides=8)
            if size == 0.07:
                _oiled_rags(kit, f, x, half)
            x += (length - 0.6) / 3
        fu.jars(kit, f.moved(0, 0, -0.25), rng, length - 0.5, 9, 0.02)
        _scales(kit, f.moved(half - 0.55, 0, -0.18), rng)
    elif goods == "fish":
        for i in range(2):
            x = lerp(-half * 0.52, half * 0.52, i)
            box(kit("wood"), f, (x, 0.02, 0.08), (length * 0.42, 0.03, 0.44), fu.wood(rng), 0.006)
            for k in range(6):
                _fish(kit, f.moved(x - length * 0.17 + k * length * 0.068, 0.036, 0.08, math.pi / 2 + rng.uniform(-0.12, 0.12)), rng, 0.34, SILVER, True)
        fu.bucket(kit, f.moved(half - 0.2, 0, -0.24), rng, 0.12, 0.2)
        at = fu.hanging_line(kit, f(-half + 0.04, 1.06, 0.36), f(half - 0.04, 1.06, 0.36), rng, 0.03)
        for i in range(8):
            p = at((i + 1) / 9.2)
            _fish(kit, Frame(p, f.yaw), rng, 0.27, SMOKED, False)
    elif goods == "cloth":
        x = -half + 0.26
        while x < half - 0.2:
            c, tall = cloth.pick(rng, cloth.LINEN + cloth.BLANKET), rng.randint(2, 4)
            for k in range(tall):
                cloth.cushion(kit("laundry"), f.moved(x, k * 0.075, 0.1, rng.uniform(-0.06, 0.06)), 0.34, 0.09, 0.42, cloth.pick(rng, cloth.LINEN + cloth.BLANKET), 8)
            x += rng.uniform(0.38, 0.46)
        for i, x in enumerate((-half + 0.42, -0.1, half - 0.45)):
            cloth.coat(kit("raincoat"), f.moved(x, 1.28, -0.42, rng.uniform(-0.2, 0.2)), rng, cloth.pick(rng, cloth.RAINCOAT), 0.95)
        coil(kit, f.moved(half - 0.35, 0, -0.2), rng)
    elif goods == "matches":
        # Dry matches in sealed tubes are the money of the station.
        for i in range(2):
            tray = f.moved(-half + 0.45 + i * 0.62, 0, 0.14)
            box(kit("wood"), tray, (0, 0.012, 0), (0.5, 0.024, 0.34), fu.wood(rng), 0.004)
            for a in range(9):
                p = tray.moved(-0.2 + a * 0.05, 0.035, 0, rng.uniform(-0.1, 0.1))
                tube(kit("lamp_metal"), [p(0, 0, -0.13), p(0, 0, 0.10)], 0.013, 6, tint(rng, (0.86, 0.80, 0.68), 0.12), smooth=False)
                tube(kit("paint"), [p(0, 0, 0.10), p(0, 0, 0.13)], 0.0145, 6, (0.55, 0.13, 0.08), smooth=False)
        _scales(kit, f.moved(half - 0.35, 0, 0.05), rng)
        for i in range(7):
            c = tint(rng, (0.86, 0.80, 0.64), 0.08)
            box(kit("paint"), f, (-half + 0.4 + i * 0.17, 0.014 + 0.002 * i, -0.22 + rng.uniform(-0.03, 0.03)), (0.24, 0.003, 0.30), c, yaw=rng.uniform(-0.5, 0.5))
        fu.jars(kit, f.moved(half - 0.4, 0, -0.27), rng, 0.5, 4)
    else:
        for i in range(5):
            fu.pot(kit, f.moved(-half + 0.28 + i * (length - 0.5) / 4.4, 0, 0.12), rng, rng.uniform(0.09, 0.15), rng.random() < 0.5)
        fu.jars(kit, f.moved(0, 0, -0.24), rng, length - 0.6, 8, 0.02)
        for i in range(4):
            p = f(-half + 0.5 + i * 0.42, 1.12, 0.41)
            tube(kit("iron"), [(p[0], p[1] + 0.02, p[2]), (p[0], p[1] - 0.08, p[2])], 0.004, 4, fu.iron(rng))
            fu.pot(kit, Frame((p[0], p[1] - 0.28, p[2]), f.yaw), rng, 0.085)


def _oiled_rags(kit, f, x, half):
    """What the rag seller lives on: rags soaked in oil, rolled in a basket, folded on the counter
    and hung up to drip, with the oil in a can beside them. They keep a gun dry."""
    rng, part = random.Random(901), kit("sailcloth")
    amber = [(0.27, 0.20, 0.12), (0.22, 0.16, 0.10), (0.33, 0.26, 0.17), (0.20, 0.18, 0.14)]
    for k in range(9):
        a, d = 2.4 * k, 0.15 * math.sqrt((k + 0.4) / 9)
        g = f.moved(x + d * math.cos(a), 0.075 + 0.045 * (1 - d / 0.15), 0.12 + d * math.sin(a), rng.uniform(0, 6))
        c = tint(rng, rng.choice(amber), 0.12)
        tube(part, [g(-0.055, 0, 0), g(0.0, 0.006, 0), g(0.055, 0, 0)], [0.021, 0.025, 0.021], 7, [shade(c, 0.6 + 0.4 * (j % 2)) for j in range(21)])
        tube(kit("rope"), [g(-0.004, 0.006, 0), g(0.004, 0.006, 0)], 0.0265, 7, fu.cord(rng), caps=False)
    # Folded ones and the can stand at the edge of the counter, between the baskets.
    for k in range(6):
        g = f.moved(x - 0.283 + rng.uniform(-0.006, 0.006), 0.019 * k, 0.305, rng.uniform(-0.08, 0.08))
        cloth.cushion(part, g, 0.150, 0.027, 0.165, tint(rng, rng.choice(amber), 0.16))
    can, metal = f.moved(x + 0.283, 0, 0.305, 0.9), kit("lamp_metal")
    tin = (0.62, 0.56, 0.44)
    lathe(metal, can, [(0.050, 0.0), (0.052, 0.006), (0.052, 0.110), (0.048, 0.118), (0.014, 0.150), (0.012, 0.172), (0.0, 0.172)], 12, lambda i, j: shade(tin, 0.6 if i == 3 else 1.0))
    tube(metal, [can(0.036, 0.122, 0), can(0.090, 0.165, 0), can(0.125, 0.205, 0)], [0.009, 0.006, 0.004], 6, shade(tin, 1.1))
    tube(metal, [can(-0.050, 0.095, 0), can(-0.088, 0.085, 0), can(-0.086, 0.035, 0), can(-0.051, 0.025, 0)], 0.005, 5, shade(tin, 0.9), caps=False)
    at = fu.hanging_line(kit, f(0.06, 1.04, 0.37), f(half - 0.05, 1.04, 0.37), rng, 0.03)
    for k in range(5):
        t, wide, long, ph = (k + 0.7) / 5.4, rng.uniform(0.062, 0.080), rng.uniform(0.17, 0.25), rng.uniform(0, 6)
        c, middle = tint(rng, rng.choice(amber), 0.12), at(t)
        # x along the line, from the lower edge behind it, over it, to the lower edge in front.
        g = Frame(middle, f.yaw)

        def rag(u, v, g=g, wide=wide, long=long, ph=ph, c=c):
            s, back = abs(v), v < 0
            w = (u - 0.5) * 2 * wide * (1 - 0.22 * s)
            y = 0.008 - (0.6 if back else 1.0) * long * s - (0.018 * math.sin(3 * u + ph) * s if s == 1 else 0.0)
            z = (-1 if back else 1) * 0.009 + 0.010 * s * math.sin(6.5 * u + ph)
            return g(w, y, z if s else 0.0), shade(c, 0.72 + 0.28 * math.sin(6.5 * u + ph) - 0.12 * s)
        grid(part, rag, spread(0, 1, 5), [-1.0, -0.35, 0.0, 0.25, 0.6, 1.0])


def coil(kit, f, rng, r=0.15, turns=4):
    n = turns * 9
    path = [f((r - 0.006 * (i // 9)) * math.cos(i * math.tau / 9), 0.014 + 0.024 * i / 9, (r - 0.006 * (i // 9)) * math.sin(i * math.tau / 9)) for i in range(n)]
    tube(kit("rope"), path, 0.013, 5, fu.cord(rng))


def _scales(kit, f, rng):
    c = (0.80, 0.70, 0.50)
    part = kit("lamp_metal")
    lathe(part, f, [(0.07, 0), (0.07, 0.015), (0.012, 0.03), (0.01, 0.3), (0, 0.31)], 8, c)
    beam(part, f(-0.17, 0.29, 0), f(0.17, 0.30, 0), 0.008, 0.016, c)
    for x in (-0.17, 0.17):
        for a in (0, 2.1, 4.2):
            tube(part, [f(x, 0.295, 0), f(x + 0.06 * math.cos(a), 0.12, 0.06 * math.sin(a))], 0.002, 3, shade(c, 0.7), False)
        lathe(part, f.moved(x, 0.10, 0), [(0.02, 0.0), (0.07, 0.022), (0.066, 0.022), (0, 0.006)], 9, c)


def _fish(kit, f, rng, size, colours, lying):
    """A fish, lying on its side along x or hanging by its tail."""
    part, c, s = kit("skin"), tint(rng, rng.choice(colours), 0.12), size * rng.uniform(0.85, 1.1)
    stations = [(0.0, 0.012, 0.010), (0.12, 0.045, 0.028), (0.35, 0.085, 0.045), (0.62, 0.062, 0.034), (0.88, 0.022, 0.012), (1.0, 0.08, 0.004)]
    vertices, faces, n = [], [], 4
    for t, w, d in stations:
        for j in range(n):
            a = math.tau * j / n
            u, v = w * s * math.cos(a), d * s * math.sin(a)
            vertices.append(f((t - 0.5) * s, 0.045 * s + v, u) if lying else f(u, -s + t * s, v))
    for i in range(len(stations) - 1):
        for j in range(n):
            k = (j + 1) % n
            faces.append((i * n + j, i * n + k, (i + 1) * n + k, (i + 1) * n + j))
    faces += [tuple(reversed(range(n))), tuple(range((len(stations) - 1) * n, len(stations) * n))]
    if not lying:
        faces = [tuple(reversed(q)) for q in faces]
    part.add(vertices, faces, c, True)


def _fish_rack(kit, f, rng, length):
    """Poles on trestles with split fish drying in rows, and a table for cleaning them."""
    timber, half = kit("wood"), length / 2
    for x in (-half, half):
        for z in (-1, 1):
            beam(timber, f(x, 0, z * 0.45), f(x, 1.86, z * 0.02), 0.045, 0.045, fu.wood(rng))
        for y, w in ((0.85, 0.27), (1.35, 0.15)):
            beam(timber, f(x, y, -w), f(x, y, w), 0.03, 0.045, fu.wood(rng))
    for y, z in ((1.83, 0.0), (1.38, 0.13), (1.38, -0.13), (0.88, 0.24), (0.88, -0.24)):
        tube(timber, [f(-half - 0.08, y, z), f(half + 0.08, y, z)], 0.014, 5, fu.wood(rng))
        x = -half + rng.uniform(0.1, 0.25)
        while x < half - 0.08:
            if rng.random() < 0.82:
                _fish(kit, f.moved(x, y - 0.008, z, rng.uniform(-0.4, 0.4) + math.pi / 2), rng, rng.uniform(0.24, 0.34), SMOKED, False)
            x += rng.uniform(0.11, 0.17)
    fu.barrel(kit, f.moved(half + 0.5, 0, -0.1), rng, 0.27, 0.74)
    fu.bucket(kit, f.moved(half + 0.42, 0, 0.42), rng)


def _cress(kit, f, rng, length):
    """Shelves of watercress under a wall lamp."""
    timber, half, depth = kit("wood_dark"), length / 2, 0.62
    levels = (0.30, 0.86, 1.42)
    for x in (-half, 0.0, half):
        for z in (-1, 1):
            box(timber, f, (x, 0.80, z * depth / 2), (0.05, 1.60, 0.05), fu.wood(rng))
        for y in levels:
            box(timber, f, (x, y - 0.045, 0), (0.04, 0.05, depth), fu.wood(rng))
    for y in levels:
        for i in (-1, 1):
            tray = f.moved(i * half / 2, y, 0)
            sx, sz = half - 0.07, depth - 0.03
            c = fu.wood(rng)
            box(timber, tray, (0, -0.005, 0), (sx, 0.03, sz), shade(c, 0.7))
            for z in (-1, 1):
                box(timber, tray, (0, 0.05, z * (sz / 2 - 0.01)), (sx, 0.10, 0.02), tint(rng, c, 0.08))
            for x in (-1, 1):
                box(timber, tray, (x * (sx / 2 - 0.01), 0.05, 0), (0.02, 0.10, sz - 0.042), tint(rng, c, 0.08))
            _greens(kit("cress"), tray.moved(0, 0.075, 0), rng, sx - 0.05, sz - 0.05, y == levels[1])
    fu.bucket(kit, f.moved(-half - 0.28, 0, 0.05), rng)
    fu.bucket(kit, f.moved(half + 0.3, 0, -0.1, 1.0), rng, 0.14, 0.25, "wood")


def _greens(part, f, rng, sx, sz, round_leaves):
    """A bed of cress: an uneven mat with sprigs standing out of it and over the edge. On the shelf
    that people look down on the leaves are round and folded along the middle. The lowest shelf is far
    from the eyes and the highest is seen from its edge, so there they have four corners."""
    ph = [rng.uniform(0, 6) for _ in range(4)]

    def mat(u, v):
        bump = 0.018 * math.sin(17 * u + ph[0]) * math.sin(9 * v + ph[1]) + 0.014 * math.sin(31 * u + ph[2] + 7 * v)
        edge = min(1.0, 6 * min(u, 1 - u, v, 1 - v) + 0.2)
        return f((u - 0.5) * sx, 0.02 + (0.035 + bump) * edge, (v - 0.5) * sz), shade((0.86, 0.95, 0.72), 0.62 + 12 * bump * 0.6)
    grid(part, mat, spread(0, 1, 12), spread(0, 1, 5))
    vertices, faces, colours = [], [], []
    for _ in range(int(120 * sx * sz / 0.6)):
        x, z = rng.uniform(-0.5, 0.5) * sx, rng.uniform(-0.5, 0.52) * sz
        a, size, lean = rng.uniform(0, math.tau), rng.uniform(0.022, 0.042), rng.uniform(0.3, 1.0)
        y = 0.055 + rng.uniform(0.0, 0.05)
        c, s = math.cos(a), math.sin(a)
        base = len(vertices)
        # The stem, one side, the tip, the other side.
        tones = [tint(rng, (0.88, 1.0, 0.70), 0.15) for _ in range(4)]
        if round_leaves:
            outline = [(-1, 0, 0), (-0.35, -0.72, 1), (0.62, -0.66, 1), (1.05, 0, 2), (0.62, 0.66, 3), (-0.35, 0.72, 3)]
            corners = [(0, 3, 2, 1), (0, 5, 4, 3)]
        else:
            outline, corners = [(-1, 0, 0), (0, -0.8, 1), (1.1, 0, 2), (0, 0.8, 3)], [(0, 3, 2, 1)]
        for u, w, k in outline:
            px, pz = u * size, w * size
            fold = 0.30 * abs(pz) if round_leaves else 0.0
            vertices.append(f(x + px * c - pz * s, y + px * lean * 0.6 + fold, z + px * s + pz * c))
            colours.append(shade(tones[k], 0.72 if round_leaves and w == 0 else 1.0))
        faces += [tuple(base + k for k in corner) for corner in corners]
    part.add(vertices, faces, colours)


def _stove(batch, rng):
    """The hall's stove: an iron drum on a brick hearth, its pipe, firewood and seats around it."""
    x, z = 7.15, 4.1
    kit, f = fu.Kit(batch, "Market_2"), Frame((x, QUAY, z), math.pi / 2)
    box(kit("brick"), f, (0, 0.07, 0.05), (1.15, 0.14, 1.05), (0.95, 0.9, 0.86), 0.012)
    iron, c = kit("iron"), (0.52, 0.48, 0.45)
    for a in (0.8, 2.36, 3.93, 5.5):
        beam(iron, f(0.26 * math.cos(a), 0.13, 0.26 * math.sin(a)), f(0.22 * math.cos(a), 0.36, 0.22 * math.sin(a)), 0.045, 0.045, c)
    _stove_drum(kit, f, c)
    box(kit("darkness"), f, (0, 0.475, 0.322), (0.22, 0.07, 0.03))
    for k in range(5):
        box(iron, f, (-0.08 + 0.04 * k, 0.475, 0.342), (0.012, 0.075, 0.012), c)
    top, bend = 3.55, 3.95
    path = [f(0, 1.16, 0), f(0, 2.2, 0), f(0, top, 0), (x + 0.16, QUAY + bend - 0.1, z), (x + 0.42, QUAY + bend + 0.02, z), (WALL + 0.05, QUAY + bend + 0.16, z)]
    tube(iron, path, 0.085, 12, shade(c, 0.9))
    for y in (1.3, 2.2, 3.2):
        tube(iron, [f(0, y - 0.025, 0), f(0, y + 0.025, 0)], 0.096, 12, shade(c, 1.2), False, False)
    tube(iron, [(WALL - 0.05, QUAY + bend + 0.145, z), (WALL + 0.02, QUAY + bend + 0.16, z)], 0.15, 14, shade(c, 1.1))
    fu.kettle(kit, f.moved(0.16, 1.145, 0.14, 0.7), rng)
    fu.pot(kit, f.moved(-0.19, 1.14, 0.10), rng, 0.1, True)
    for a, r in ((1.0, 0.0), (-1.0, 0.0)):
        fu.bench(kit, f.moved(a * 1.05, 0, 0.12, math.pi / 2 + r), rng, 1.05)
    fu.stool(kit, f.moved(0.1, 0, -0.95, 0.4), rng)
    # Firewood under the edge of the deck.
    for row in range(5):
        for k in range(9 - row):
            y, w = 0.055 + row * 0.092, -0.95 + 0.105 * k + 0.05 * row
            p = f.moved(w - 0.1, y, -1.75 + rng.uniform(-0.05, 0.05), rng.uniform(-0.05, 0.05))
            tube(kit("wood"), [p(0, 0, -0.25), p(0, 0, 0.25)], 0.05 * rng.uniform(0.85, 1.1), 6, tint(rng, (0.80, 0.70, 0.56), 0.18), smooth=False)


def _stove_drum(kit, f, c):
    """The drum with its open fire door, which faces the people sitting by the wall side. The fire
    itself is in small_things.py: the opening is as wide as two of the twenty sides."""
    iron, sides = kit("iron"), 20
    r, low, high = 0.33, 0.60, 0.86
    lathe(iron, f, [(0.0, 0.33), (0.30, 0.33), (r, 0.36), (r, low)], sides, lambda i, j: shade(c, 0.85 if i < 2 else 1.0), False)
    lathe(iron, f, [(r, high), (r, 1.08), (0.36, 1.09), (0.36, 1.13), (0.13, 1.17), (0.12, 1.20)], sides, lambda i, j: shade(c, 1.15 if i in (2, 3) else 1.0), False)
    # Around the opening the sheet is burnt: darker toward its upper edge.
    grid(iron, lambda u, v: (f(r * math.cos(u), v, r * math.sin(u)), shade(c, 1.0 if v == low else 0.8)),
         [math.tau * k / sides for k in range(6, 25)], [low, high], False)
    for y in (0.572, 0.888):
        lathe(iron, f, [(r, y - 0.014), (0.343, y - 0.009), (0.343, y + 0.009), (r, y + 0.014)], sides, shade(c, 1.2), False)
    # The firebox is seen from inside, black with soot.
    x, back, front, soot = 0.156, -0.07, 0.30, (0.13, 0.12, 0.115)
    y0, y1 = low - 0.026, high + 0.036
    inside = [f(a, y, b) for y in (y0, y1) for a, b in ((-x, front), (x, front), (x, back), (-x, back))]
    iron.add(inside, [(0, 1, 2, 3), (7, 6, 5, 4), (3, 2, 6, 7), (0, 3, 7, 4), (2, 1, 5, 6)], soot)
    # The frame of the opening, and the door on its hinges, thrown wide open.
    for side in (-1, 1):
        box(iron, f, (side * 0.113, (low + high) / 2, 0.318), (0.030, high - low + 0.05, 0.036), shade(c, 1.25), 0.005)
    for y in (low - 0.010, high + 0.010):
        box(iron, f, (0, y, 0.322), (0.250, 0.030, 0.040), shade(c, 1.25), 0.005)
    g = f.moved(-0.132, 0, 0.345, -math.radians(140))
    middle = (low + high) / 2
    box(iron, g, (0.118, middle, 0), (0.212, 0.270, 0.010), shade(c, 0.8), 0.003)
    # Its inner side is toward us: a raised rim and the plate that keeps the heat off.
    for y in (middle - 0.128, middle + 0.128):
        box(iron, g, (0.118, y, -0.009), (0.212, 0.014, 0.012), shade(c, 1.15), 0.003)
    for a in (0.019, 0.217):
        box(iron, g, (a, middle, -0.009), (0.014, 0.242, 0.012), shade(c, 1.15), 0.003)
    box(iron, g, (0.118, middle, -0.010), (0.142, 0.186, 0.005), (0.30, 0.26, 0.24), 0.002)
    for a, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        tube(iron, [g(0.118 + a * 0.058, middle + y * 0.080, -0.011), g(0.118 + a * 0.058, middle + y * 0.080, -0.017)], [0.007, 0.004], 6, shade(c, 1.3), smooth=False)
    for y in (middle - 0.080, middle + 0.080):
        tube(iron, [f(-0.132, y - 0.022, 0.345), f(-0.132, y + 0.022, 0.345)], 0.010, 7, shade(c, 1.35))
    # The latch: a hook on the door, and the catch it falls into.
    tube(iron, [g(0.196, middle, 0.004), g(0.196, middle, 0.030), g(0.200, middle - 0.055, 0.038)], [0.006, 0.006, 0.008], 6, (0.70, 0.62, 0.50))
    box(iron, f, (0.128, middle, 0.342), (0.014, 0.040, 0.018), (0.70, 0.62, 0.50), 0.003)
    # A rail to dry things on, with a cloth over it.
    for a in (-0.20, 0.20):
        tube(iron, [f(a, 0.985, 0.26), f(a, 0.990, 0.405)], 0.006, 5, shade(c, 1.1))
    tube(iron, [f(-0.225, 0.992, 0.402), f(0.225, 0.992, 0.402)], 0.0065, 6, (0.66, 0.60, 0.52))

    def drying(u, v):
        # From the lower edge at the back, over the rail, to the lower edge in front.
        t = (v - 0.42) / (0.42 if v < 0.42 else 0.58)
        way, down = (-1, 0.080) if t < 0 else (1, 0.105)
        t = abs(t)
        fold = 0.008 * math.sin(2.6 * math.tau * u) * t
        return f(lerp(0.035, 0.175, u) + 0.008 * t * math.sin(5 * u), 1.001 - down * t ** 1.15, 0.402 + way * (0.0085 + 0.004 * t) + fold), \
            shade((0.66, 0.52, 0.40), 0.78 + 0.22 * math.sin(2.6 * math.tau * u + 1.0) - 0.16 * t)
    grid(kit("sailcloth"), drying, spread(0, 1, 8), [0.0, 0.2, 0.36, 0.42, 0.48, 0.65, 0.82, 1.0])


def _lamp_table(kit, f, rng):
    """Where the lamps are mended: housings, shades, wire, spare rods and tools."""
    h = fu.table(kit, f, rng, 1.9, 0.72, 0.80, "wood_dark", 0.006)
    metal = kit("lamp_metal")
    for i, x in enumerate((-0.72, -0.42, 0.55)):
        g = f.moved(x, h, rng.uniform(-0.08, 0.12), rng.uniform(0, 6))
        c = tint(rng, (0.82, 0.78, 0.70), 0.12)
        if i == 1:
            lathe(metal, g, [(0.15, 0.0), (0.145, 0.012), (0.05, 0.10), (0.035, 0.15), (0.0, 0.155)], 14, c)
        else:
            lathe(metal, g, [(0.075, 0), (0.08, 0.02), (0.08, 0.05), (0.066, 0.055)], 12, c)
            for a in range(6):
                k = a * math.tau / 6
                tube(metal, [g(0.07 * math.cos(k), 0.05, 0.07 * math.sin(k)), g(0.075 * math.cos(k), 0.2, 0.075 * math.sin(k)), g(0.03 * math.cos(k), 0.26, 0.03 * math.sin(k))], 0.004, 4, shade(c, 0.8), False)
            lathe(metal, g, [(0.045, 0.255), (0.04, 0.28), (0.0, 0.29)], 10, c)
    for x, z, r in ((-0.1, 0.12, 0.09), (0.12, -0.12, 0.07)):
        coil(kit, f.moved(x, h, z), rng, r, 3)
    for x, a in ((0.2, 0.4), (0.3, -0.3), (0.82, 1.1)):
        g = f.moved(x, h + 0.012, 0.2, a)
        tube(kit("iron"), [g(-0.11, 0, 0), g(0.03, 0, 0)], 0.007, 5, fu.iron(rng))
        tube(kit("wood"), [g(0.03, 0.002, 0), g(0.13, 0.002, 0)], 0.013, 6, fu.wood(rng))
    # A board behind the table with shades hanging on nails.
    p, q = f(0.9, 0, -0.44), f(-0.9, 0, -0.44)
    fu.plank_wall(kit, (p[0], p[2]), (q[0], q[2]), 1.65, rng, QUAY, "wood", 0.2, skip=0.0, ragged=0.01)
    for x, y in ((-0.6, 1.42), (-0.2, 1.36), (0.25, 1.44), (0.62, 1.34)):
        g = f(x, y, -0.36)
        c = tint(rng, (0.80, 0.76, 0.68), 0.15)
        r = rng.uniform(0.10, 0.14)
        front = [g[i] - 0.06 * f.z[i] for i in range(3)], [g[i] + 0.0 * f.z[i] for i in range(3)], [g[i] + 0.05 * f.z[i] for i in range(3)]
        tube(metal, [tuple(k) for k in front], [r, r * 0.45, 0.02], 12, c)
    fu.stool(kit, f.moved(0.1, 0, 0.62, 0.3), rng)
    fu.crate(kit, f.moved(-1.3, 0, -0.1, 0.1), rng, 0.55, 0.36, 0.42, False)
    fu.crate(kit, f.moved(1.32, 0, -0.05, -0.1), rng, 0.5, 0.3, 0.42)
    coil(kit, f.moved(1.32, 0.32, -0.05), rng, 0.16, 5)


def _soap(batch, rng):
    """The soap boiler's yard: a cauldron over a hearth, barrels of ash and fat, bars drying on racks."""
    kit = fu.Kit(batch, "Market_1")
    f = Frame((7.05, QUAY, -4.6), math.pi / 2)
    ring = 11
    for row in range(3):
        for k in range(ring):
            a = (k + 0.5 * (row % 2)) * math.tau / ring
            if row < 2 and abs((a + math.pi) % math.tau - math.pi - math.pi / 2) < 0.42:
                continue
            box(kit("brick"), f.moved(0.52 * math.cos(a), 0.075 + row * 0.128, 0.52 * math.sin(a), -a + math.pi / 2), (0, 0, 0),
                (0.27, 0.12, 0.13), tint(rng, (0.95, 0.9, 0.85), 0.12), 0.008)
    disc(kit("darkness"), f, 0.44, 0.012, 14)
    for k in range(5):
        a = 0.9 + k * 0.33
        tube(kit("wood_dark"), [f(0.12 * math.cos(a), 0.06, 0.12 * math.sin(a)), f(0.72 * math.cos(a), 0.05, 0.72 * math.sin(a))], 0.034, 6, (0.4, 0.35, 0.3))
    pot, c = kit("iron"), (0.50, 0.47, 0.45)
    lathe(pot, f, [(0.0, 0.20), (0.24, 0.24), (0.42, 0.40), (0.50, 0.66), (0.50, 0.88), (0.55, 0.92), (0.54, 0.945), (0.47, 0.92), (0.46, 0.84)], 20,
          lambda i, j: c if i < 7 else shade(c, 0.6))
    ph = rng.uniform(0, 6)

    # Thick soap that boils: lumps of foam at the rim, darker lye where it wells up.
    own = random.Random(733)

    def boil(u, v):
        r, a = 0.462 * v, math.tau * u
        x, z = r * math.cos(a), r * math.sin(a)
        swell = math.sin(13 * x + ph) * math.sin(11 * z + 1.7) + 0.6 * math.sin(23 * x - 17 * z + ph)
        crust = min(1.0, max(0.0, 0.35 + 0.45 * swell + 0.5 * v * v))
        return f(x, 0.852 + 0.010 * swell * (1 - v ** 6), z), mix((0.44, 0.34, 0.20), (0.92, 0.86, 0.70), crust)
    grid(kit("paint"), boil, spread(0, 1, 18), [1.0, 0.86, 0.66, 0.44, 0.22, 0.0])
    for k in range(14):
        a, d, s = 2.4 * k + ph + own.uniform(-0.5, 0.5), 0.43 * math.sqrt((k + 1.5) / 15.5), own.uniform(0.010, 0.036)
        lathe(kit("paint"), f.moved(d * math.cos(a), 0.853, d * math.sin(a), k), [(s, 0.0), (0.72 * s, 0.55 * s), (0.0, 0.80 * s)], 7, tint(own, (0.80, 0.72, 0.54), 0.08))
    for x in (-1, 1):
        tube(pot, [f(x * 0.52, 0.80, -0.07), f(x * 0.60, 0.80, -0.06), f(x * 0.60, 0.80, 0.06), f(x * 0.52, 0.80, 0.07)], 0.014, 5, c, False)
    tube(kit("wood"), [f(0.12, 0.62, 0.05), f(-0.42, 1.55, -0.30)], 0.021, 6, fu.wood(rng))
    fu.barrel(kit, f.moved(0.95, 0, -0.55), rng, 0.29, 0.82, water=("paint", (0.62, 0.58, 0.46)))
    fu.barrel(kit, f.moved(1.05, 0, 0.12), rng, 0.24, 0.62)
    fu.bucket(kit, f.moved(-0.85, 0, -0.35), rng, 0.16, 0.28, "wood")
    fu.sack(kit, f.moved(-0.9, 0, -0.85), rng, 0.22, 0.5)
    # Bars on racks of slats, a few places still empty.
    g = Frame((7.05, QUAY, -7.35), math.pi / 2)
    length, depth = 2.0, 0.56
    timber = kit("wood")
    for x in (-1, 1):
        for z in (-1, 1):
            box(timber, g, (x * length / 2, 0.78, z * depth / 2), (0.045, 1.56, 0.045), fu.wood(rng))
    for y in (0.32, 0.68, 1.04, 1.40):
        for z in spread(-depth / 2, depth / 2, 4):
            box(timber, g, (0, y, z), (length + 0.04, 0.018, 0.05), fu.wood(rng))
        batch_colour = rng.choice(SOAP)
        for i in range(12):
            for k in range(4):
                if rng.random() < 0.88:
                    s = g.moved(-length / 2 + 0.13 + i * 0.158, y + 0.009, -depth / 2 + 0.08 + k * 0.133, rng.uniform(-0.12, 0.12))
                    chamfer, hide = (0.007, ()) if y > 1.3 else (0.0, ("-y",))
                    box(kit("paint"), s, (0, 0.027, 0), (0.115, 0.054, 0.07), tint(rng, batch_colour, 0.08), chamfer, hide=hide)
    fu.crate(kit, g.moved(-1.35, 0, 0.0, 0.1), rng, 0.55, 0.34, 0.4)
    # Cloth for straining, over a rail.
    a, b = g(-length / 2, 1.53, depth / 2), g(length / 2, 1.53, depth / 2)
    tube(timber, [a, b], 0.015, 5, fu.wood(rng))
    cloth.sheet(kit("sailcloth"), rng, lambda t: tuple(lerp(p, q, t) for p, q in zip(a, b)), 0.62, 0.95, g.z, 0.5, 0.3, cloth.pick(rng, cloth.SAILCLOTH), 8, 3)


def _stores(batch, rng):
    """Barrels, crates and sacks in the shade under the lowest deck."""
    groups = [(1, 4.8, 14.3), (1, 4.7, 9.6), (1, 4.9, 1.0), (1, 4.6, -8.6), (1, 4.75, -15.6),
              (-1, 4.8, 13.0), (-1, 4.8, 6.2), (-1, 4.8, -4.4), (-1, 4.7, -11.2)]
    for n, (side, x, z) in enumerate(groups):
        kit = fu.Kit(batch, f"Market_{chunk_of(z)}")
        f = Frame((side * x, QUAY, z), side * math.pi / 2 + rng.uniform(-0.15, 0.15))
        fu.barrel(kit, f.moved(-0.75, 0, 0.05), rng, rng.uniform(0.25, 0.3), rng.uniform(0.7, 0.85))
        if n % 2:
            fu.barrel(kit, f.moved(-0.72, 0, -0.62), rng, 0.27, 0.78)
        top = fu.crate(kit, f.moved(0, 0, 0, 0.08), rng, 0.62, 0.42, 0.5)
        if n % 3 != 1:
            fu.crate(kit, f.moved(0.03, top, 0.02, -0.2), rng, 0.5, 0.34, 0.4)
        else:
            fu.sack(kit, f.moved(0, top, 0, 0.4), rng, 0.2, 0.42)
        for k in range(rng.randint(2, 4)):
            fu.sack(kit, f.moved(0.62 + 0.28 * (k % 2), 0, -0.45 + 0.42 * k, rng.uniform(0, 6)), rng, rng.uniform(0.18, 0.23), rng.uniform(0.45, 0.6))
        if n % 2 == 0:
            fu.basket(kit, f.moved(0.0, 0, 0.55), rng, 0.2, 0.24)
    # Nets drying on the left quay, over a rail between two posts.
    kit = fu.Kit(batch, "Market_0")
    a, b = (-6.95, QUAY + 1.75, -17.6), (-6.95, QUAY + 1.72, -15.6)
    for p in (a, b):
        tube(kit("wood"), [(p[0], QUAY, p[2]), (p[0], p[1] + 0.12, p[2])], 0.035, 7, fu.wood(rng))
    tube(kit("wood"), [a, b], 0.02, 6, fu.wood(rng))
    c = mix(fu.cord(rng), (0.3, 0.42, 0.36), 0.4)
    for k in range(17):
        z = lerp(a[2] + 0.08, b[2] - 0.08, k / 16)
        for s in (-1, 1):
            tube(kit("rope"), [(a[0], a[1] + 0.022, z), (a[0] + s * 0.05, 1.3, z + 0.03 * math.sin(k)), (a[0] + s * (0.10 + 0.03 * math.sin(k * 1.7)), 0.62 + 0.09 * math.sin(k * 0.8), z)], 0.004, 3, c, False)
    for row in range(8):
        for s in (-1, 1):
            y = 1.92 - row * 0.155
            rope(kit("rope"), (a[0] + s * (0.012 + 0.011 * row), y, a[2] + 0.08), (a[0] + s * (0.012 + 0.011 * row), y, b[2] - 0.08), 0.05, 0.004, 6, 3, c)
