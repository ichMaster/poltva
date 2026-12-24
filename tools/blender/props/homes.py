"""Cubicles on the three tiers: posts, curtains, plank walls, bunks and what people keep by the door.
The lowest tier is crowded and patched, the top one is roomier and tidier."""

import math
import random

import common

from . import cloth, furniture as fu
from .geo import Frame, box, grid, lashing, lerp, shade, spread, tint, tube

TIERS = common.LAYOUT["tiers"]
FRONT = TIERS["homes_x"][0]
DEPTH = TIERS["homes_x"][1] - FRONT - 0.08
END = 18.5
LADDER = 1.8
CHUNK = 11.0
LAMP_GAP = 0.38

LENGTHS = {1: (2.1, 2.8), 2: (2.6, 3.3), 3: (3.1, 3.5)}
ROPE_HEIGHT = {1: (1.80, 1.98), 2: (1.95, 2.10), 3: (2.05, 2.22)}
FACADES = {1: (("closed", 3), ("parted", 2), ("half", 3), ("coats", 3)),
           2: (("closed", 2), ("parted", 3), ("half", 2), ("coats", 2), ("planks", 1)),
           3: (("closed", 1), ("parted", 3), ("half", 1), ("planks", 4))}


def chunk_of(z):
    """The quarter of the hall, 0 to 3 from the wheel to the arrival bridge."""
    return max(0, min(3, int((z + 2 * CHUNK) // CHUNK)))


def lamps_near(side, y0, y1):
    return [p[2] for group in common.LAYOUT["lamps"].values() for p in group
            if p[0] * side > 0 and y0 < p[1] < y1]


def boundaries(rng, tier, side):
    """Where one home ends and the next begins. Posts keep away from the lamps."""
    deck = TIERS["deck_y"][tier - 1]
    lamps = lamps_near(side, deck, deck + 3.2)
    spans = [(-END, END)] if side > 0 else [(-END, -LADDER - 0.05), (LADDER + 0.05, END)]
    result = []
    for a, b in spans:
        for lamp in lamps:
            a = lamp + LAMP_GAP if abs(a - lamp) < LAMP_GAP else a
            b = lamp - LAMP_GAP if abs(b - lamp) < LAMP_GAP else b
        lengths, low, high = [], *LENGTHS[tier]
        while sum(lengths) < b - a:
            lengths.append(rng.uniform(low, high))
        if len(lengths) > 1 and sum(lengths) - (b - a) > lengths[-1] / 2:
            lengths.pop()
        k, z, edges = (b - a) / sum(lengths), a, [a]
        for length in lengths:
            z += length * k
            edges.append(z)
        for i in range(1, len(edges) - 1):
            for lamp in lamps:
                if abs(edges[i] - lamp) < LAMP_GAP:
                    edges[i] = lamp + math.copysign(LAMP_GAP, edges[i] - lamp)
        result.append(edges)
    return result


def build(batch):
    rng = random.Random(1201)
    for tier in (1, 2, 3):
        for side in (1, -1):
            for edges in boundaries(rng, tier, side):
                _row(batch, rng, tier, side, edges)


def _row(batch, rng, tier, side, edges):
    deck = TIERS["deck_y"][tier - 1]
    heights = [rng.uniform(*ROPE_HEIGHT[tier]) for _ in edges]
    for z, h in zip(edges, heights):
        inner = z not in (edges[0], edges[-1])
        near = z + (0.01 if z == edges[0] else -0.01 if z == edges[-1] else 0.0)
        kit = _kit(batch, tier, near)
        _posts(kit, rng, tier, Frame((side * FRONT, deck, z), -side * math.pi / 2), h, inner)
    for i in range(len(edges) - 1):
        middle = (edges[i] + edges[i + 1]) / 2
        frame = Frame((side * FRONT, deck, middle), -side * math.pi / 2)
        length = edges[i + 1] - edges[i]
        ends = (heights[i], heights[i + 1]) if side > 0 else (heights[i + 1], heights[i])
        _home(_kit(batch, tier, middle), rng, tier, frame, length, ends)


def _kit(batch, tier, z):
    return fu.Kit(batch, f"Homes_{tier}_{chunk_of(z)}", f"Curtains_{tier}_{chunk_of(z)}")


def _posts(kit, rng, tier, frame, h, inner):
    """Two posts, the pole between them and the partition that hangs on it."""
    part = kit("wood")
    top = 3.04 if tier < 3 else h + rng.uniform(0.2, 0.42)
    for z, k in ((-0.06, 1.0), (-DEPTH, 0.94)):
        c, lean = fu.wood(rng), rng.uniform(-0.02, 0.02)
        tube(part, [frame(lean, 0, z), frame(-lean, top * k if tier == 3 else top, z)], [0.042, 0.034], 7, shade(c, 0.85))
        lashing(kit("rope"), frame(0, h - 0.05, z), frame(0, h + 0.03, z), 0.05, fu.cord(rng), 0.07)
    a, b = frame(0, h, 0.0), frame(0, h, -DEPTH - 0.05)
    tube(part, [a, b], 0.021, 6, fu.wood(rng))
    if tier == 3 and rng.random() < 0.55:
        p, q = frame(0, 0, -0.14), frame(0, 0, -DEPTH + 0.06)
        fu.plank_wall(kit, (p[0], p[2]), (q[0], q[2]), h - 0.08, rng, frame.origin[1], ragged=0.02, skip=0.0)
        return
    _curtain(kit, rng, lambda t: frame(0, h, lerp(-0.13, -DEPTH + 0.05, t)), 0.0, 1.0, frame.x,
             h - rng.uniform(0.08, 0.2), 8, tier, per_ring=2, rows=4, tabs=False)


def _colours(rng, tier):
    """One to four strips of cloth, more of them and in worse shape at the bottom."""
    count = rng.choice({1: (2, 3, 3, 4), 2: (1, 2, 2, 3), 3: (1, 1, 1, 2)}[tier])
    result = []
    main = cloth.pick(rng, cloth.SAILCLOTH)
    for _ in range(count):
        if rng.random() < {1: 0.42, 2: 0.30, 3: 0.12}[tier]:
            result.append(("raincoat", cloth.pick(rng, cloth.RAINCOAT)))
        else:
            result.append(("sailcloth", tint(rng, main, 0.06) if rng.random() < 0.4 else cloth.pick(rng, cloth.SAILCLOTH)))
    return result


def _curtain(kit, rng, at, t0, t1, normal, drop, rings, tier, per_ring=3, rows=7, depth=0.045, tie=0.0,
             tabs=True, colours=None):
    colours = colours or _colours(rng, tier)
    hanging = cloth.Hanging(rng, at, t0, t1, normal, drop, rings, depth, [c for _, c in colours],
                            grime={1: 0.55, 2: 0.38, 3: 0.22}[tier], sag=0.015 if tie else rng.uniform(0.018, 0.045),
                            gap=0.035 if tabs else 0.0, tie=tie, hem={1: 0.045, 2: 0.03, 3: 0.012}[tier],
                            floor=TIERS["deck_y"][tier - 1])
    hanging.build([kit(m) for m, _ in colours], per_ring, rows)
    if not tabs:
        return hanging
    material, colour = colours[0]
    hanging.tabs(kit(material), shade(colour, 0.85), 0.04)
    if not tie:
        for _ in range({1: rng.randint(1, 3), 2: rng.randint(0, 2), 3: rng.randint(0, 1)}[tier]):
            hanging.patch(kit("sailcloth"), rng.uniform(0.5, rings - 1.5), rng.uniform(0.25, 0.75), rng.uniform(0.7, 1.4),
                          rng.uniform(0.08, 0.15), cloth.pick(rng, cloth.SAILCLOTH))
    return hanging


def _lamp_in(frame, length):
    lamps = lamps_near(1 if frame.origin[0] > 0 else -1, frame.origin[1] + 2.0, frame.origin[1] + 3.2)
    return any(abs(z - frame.origin[2]) < length / 2 + 0.3 for z in lamps)


def _facade(kit, rng, tier, frame, length, ends, z):
    """The side toward the walkway. Returns how far one can look inside, 0 to 1."""
    kinds, weights = zip(*FACADES[tier])
    kind = rng.choices(kinds, weights)[0]
    half = length / 2 - 0.05
    if tier < 3 and kind in ("closed", "parted") and rng.random() < 0.3 and not _lamp_in(frame, length):
        # Some hang the front curtain from the deck above instead of from the partition poles.
        top = rng.uniform(2.55, 2.8)
        ends = (top, top + rng.uniform(-0.08, 0.08))
        for x in (-1, 1):
            box(kit("wood"), frame, (x * length / 2, (ends[x > 0] + 2.9) / 2, z), (0.05, 3.08 - ends[x > 0], 0.05), fu.wood(rng))
    a, b = frame(-length / 2, ends[0], z), frame(length / 2, ends[1], z)
    floor = rng.uniform(0.04, 0.14)

    def drop():
        return min(ends) - floor - 0.05

    def share(x):
        return (x + length / 2) / length

    if kind == "planks":
        door = rng.uniform(0.7, 0.85)
        x0 = rng.choice((-1, 1)) * (half - door / 2 - 0.05)
        for p, q in ((-half, x0 - door / 2), (x0 + door / 2, half)):
            if q - p > 0.12:
                u, w = frame(p, 0, z), frame(q, 0, z)
                fu.plank_wall(kit, (u[0], u[2]), (w[0], w[2]), min(ends) - 0.06, rng, frame.origin[1], ragged=0.015, skip=0.0)
        at = fu.hanging_line(kit, a, b, rng, 0.02, 0.011)
        opened = rng.random() < 0.6
        width = door * (0.45 if opened else 1.0)
        _curtain(kit, rng, at, share(x0 - door / 2), share(x0 - door / 2 + width), frame.z, drop(), 6, tier,
                 depth=0.05 if opened else 0.03, colours=_colours(rng, 3))
        return 0.5 if opened else 0.0

    if kind == "closed":
        at = fu.hanging_line(kit, a, b, rng, rng.uniform(0.03, 0.08), 0.009)
        _curtain(kit, rng, at, share(-half), share(half), frame.z, drop(), round(length / 0.21), tier,
                 depth=rng.uniform(0.032, 0.05))
        return 0.0

    if kind == "coats":
        at = fu.hanging_line(kit, a, b, rng, rng.uniform(0.04, 0.09), 0.009)
        cover = rng.uniform(0.35, 0.55) * length
        _curtain(kit, rng, at, share(-half), share(-half + cover), frame.z, drop(), max(4, round(cover / 0.2)), tier)
        x = -half + cover + 0.27
        while x < half - 0.2:
            p, size = at(share(x)), rng.uniform(0.92, 1.12)
            hang = Frame((p[0], p[1] - 0.06, p[2]), frame.yaw + rng.uniform(-0.3, 0.3))
            tube(kit("wood"), [hang(-0.17, -0.05, 0), hang(0, 0.03, 0), hang(0.17, -0.05, 0)], 0.009, 4, fu.wood(rng))
            tube(kit("iron"), [hang(0, 0.03, 0), hang(0, 0.075, 0)], 0.004, 4, fu.iron(rng))
            cloth.coat(kit("raincoat"), hang.moved(0, -0.015, 0), rng, cloth.pick(rng, cloth.RAINCOAT), size)
            x += rng.uniform(0.42, 0.62)
        return 0.6

    tube(kit("wood"), [a, b], 0.017, 6, fu.wood(rng))

    def at(t):
        return (lerp(a[0], b[0], t), lerp(a[1], b[1], t), lerp(a[2], b[2], t))
    if kind == "half":
        cover, left = rng.uniform(0.42, 0.62) * length, rng.random() < 0.5
        s0, s1 = (-half, -half + cover) if left else (half - cover, half)
        _curtain(kit, rng, at, share(s0), share(s1), frame.z, drop(), max(5, round(cover / 0.15)), tier, depth=0.05)
        return 0.9
    gathered = rng.uniform(0.30, 0.42)
    wide = max(0.5, length - gathered - rng.uniform(0.6, 1.0) - 0.1)
    flip = rng.choice((-1, 1))
    for s0, s1, tie in ((-half, -half + gathered, 0.5), (half - wide, half, 0.0)):
        if flip < 0:
            s0, s1 = -s1, -s0
        rings = 7 if tie else max(4, round(wide / 0.17))
        hanging = _curtain(kit, rng, at, share(s0), share(s1), frame.z, drop(), rings, tier,
                           depth=0.075 if tie else 0.05, tie=tie, colours=_colours(rng, 3))
        if tie:
            y, x = hanging.point(rings / 2, 0.56)[1] - frame.origin[1], (s0 + s1) / 2
            w = (s1 - s0) * 0.30
            loop = [frame(x + w * math.cos(k), y + 0.01 * math.sin(2 * k), z + 0.055 * math.sin(k)) for k in spread(0, 2 * math.pi, 10)]
            tube(kit("rope"), loop, 0.009, 4, fu.cord(rng), False)
    return 1.0


def _home(kit, rng, tier, frame, length, ends):
    porch = rng.random() < {1: 0.60, 2: 0.60, 3: 0.65}[tier]
    z = -rng.uniform(0.48, 0.80) if porch else -rng.uniform(0.10, 0.18)
    openness = _facade(kit, rng, tier, frame, length, ends, z)
    if porch:
        _porch(kit, rng, tier, frame, length, z)
    _back(kit, rng, tier, frame, length, ends)
    _interior(kit, rng, tier, frame, length, z, openness, ends)
    if tier == 3 and rng.random() < 0.5:
        _canopy(kit, rng, frame, length, ends)


def _back(kit, rng, tier, frame, length, ends):
    half, z = length / 2 - 0.05, -DEPTH
    if tier == 3 and rng.random() < 0.5:
        a, b = frame(half, 0, z), frame(-half, 0, z)
        fu.plank_wall(kit, (a[0], a[2]), (b[0], b[2]), rng.choice((1.15, 1.9)), rng, frame.origin[1], ragged=0.02, skip=0.0)
        return
    at = fu.hanging_line(kit, frame(-length / 2, ends[0] - 0.03, z), frame(length / 2, ends[1] - 0.03, z), rng, 0.05, 0.008)
    lift = rng.choice((0.1, 0.15, 0.3, 0.6)) if tier < 3 else 0.12
    reach = rng.uniform(0.75, 1.0) if tier < 3 else 1.0
    _curtain(kit, rng, at, 0.02, 0.98 * reach, (-frame.z[0], 0.0, -frame.z[2]), min(ends) - lift - 0.1,
             max(6, round(length / 0.32)), tier, per_ring=2, rows=4, depth=0.045, tabs=False)


def _porch(kit, rng, tier, frame, length, z):
    """Things by the door, between the walkway and the curtain that is set back."""
    x, end = -length / 2 + 0.12, length / 2 - 0.12
    mid = z / 2 - 0.02
    choices = {1: ("crate", "sack", "bucket", "stool", "boots", "pots", "basket", "crate2", "gap"),
               2: ("crate", "stool", "boots", "pots", "bucket", "basket", "gap", "gap", "sack"),
               3: ("bench", "boots", "stool", "gap", "gap", "trunk", "basket")}[tier]
    last = None
    while x < end - 0.25:
        kind = rng.choice([c for c in choices if c != last])
        last = kind
        width = {"crate": 0.5, "crate2": 0.46, "sack": 0.44, "bucket": 0.34, "stool": 0.38, "boots": 0.3, "pots": 0.42,
                 "basket": 0.42, "gap": 0.45, "bench": 1.0, "trunk": 0.7}[kind]
        if x + width > end:
            break
        f = frame.moved(x + width / 2, 0, mid, rng.uniform(-0.12, 0.12))
        deep = min(0.36, -z - 0.14)
        if kind == "crate":
            top = fu.crate(kit, f, rng, 0.46, rng.uniform(0.26, 0.36), deep)
            if rng.random() < 0.6:
                fu.pot(kit, f.moved(rng.uniform(-0.08, 0.08), top, 0), rng, 0.11, rng.random() < 0.5)
        elif kind == "crate2":
            top = fu.crate(kit, f, rng, 0.42, 0.28, deep)
            fu.crate(kit, f.moved(0.02, top, 0, 0.15), rng, 0.36, 0.24, deep * 0.85)
        elif kind == "sack":
            fu.sack(kit, f, rng, min(0.19, deep / 2 + 0.02), rng.uniform(0.4, 0.52))
        elif kind == "bucket":
            fu.bucket(kit, f, rng, 0.14, 0.26, rng.choice(("iron", "wood")))
        elif kind == "stool":
            top = fu.stool(kit, f, rng, rng.uniform(0.38, 0.46))
            if rng.random() < 0.4:
                fu.kettle(kit, f.moved(0, top, 0, 1.0), rng)
        elif kind == "boots":
            fu.boots(kit, f, rng)
        elif kind == "pots":
            fu.pot(kit, f.moved(-0.1, 0, 0.02), rng, 0.13)
            fu.pot(kit, f.moved(0.14, 0, -0.04), rng, 0.09, True)
        elif kind == "basket":
            h = fu.basket(kit, f, rng, 0.18, 0.2)
            if rng.random() < 0.6:
                cloth.cushion(kit("laundry"), f.moved(0, h - 0.08, 0), 0.30, 0.13, 0.28, cloth.pick(rng, cloth.LINEN))
        elif kind == "bench":
            top = fu.bench(kit, f, rng, 0.95)
            if rng.random() < 0.5:
                fu.pot(kit, f.moved(0.25, top, 0), rng, 0.09, True)
        elif kind == "trunk":
            fu.trunk(kit, f, rng, 0.66, min(0.36, deep), 0.36)
        x += width + rng.uniform(0.04, 0.2)
    if rng.random() < 0.35:
        foot = frame(-length / 2 + 0.16, 0.0, z + 0.14)
        fu.broom(kit, foot, frame(-length / 2 + 0.05, 1.35, z + 0.06), rng)


def _interior(kit, rng, tier, frame, length, z, openness, ends):
    """Furniture behind the curtain. Behind a closed one only what shows from the side."""
    back = -DEPTH + 0.10
    seen = openness > 0.4
    bed = min(1.9, length - 0.24)
    shift = rng.choice((-1, 1)) * (length / 2 - bed / 2 - 0.1)
    decks = {1: (0.32, 1.12), 2: (0.36,) if rng.random() < 0.6 else (0.34, 1.16), 3: (0.42,)}[tier]
    fu.bunk(kit, frame.moved(shift, 0, back), rng, bed, decks, bedding=seen, depth=0.72 if tier < 3 else 0.86)
    if not seen:
        return
    front = back + 0.95
    room = z - 0.12 - front
    side = -1 if shift > 0 else 1
    spot = frame.moved(side * (length / 2 - 0.42), 0, front + room * 0.45, rng.uniform(-0.2, 0.2))
    if tier == 1:
        top = fu.crate(kit, spot, rng, 0.5, 0.34, 0.36)
        fu.pot(kit, spot.moved(-0.1, top, 0), rng, 0.1, True)
        if rng.random() < 0.5:
            fu.stool(kit, frame.moved(-side * (length / 2 - 0.45), 0, front + room * 0.5, rng.uniform(-0.5, 0.5)), rng)
        else:
            fu.sack(kit, frame.moved(-side * 0.1, 0, front + 0.12), rng, 0.18, 0.42)
    elif tier == 2:
        h = fu.table(kit, spot, rng, 0.6, 0.48, 0.70)
        fu.kettle(kit, spot.moved(-0.12, h, 0, rng.uniform(0, 3)), rng)
        fu.stool(kit, spot.moved(-side * 0.62, 0, 0.05, 0.4), rng)
    else:
        spot = frame.moved(side * (length / 2 - 0.62), 0, front + room * 0.42)
        h = fu.table(kit, spot, rng, 0.85, 0.52, 0.74)
        cloth.blanket(kit("laundry"), spot.moved(-0.44, h, -0.27), rng, 0.88, 0.52, 0.16, cloth.pick(rng, cloth.LINEN), 6, 0.08)
        fu.jars(kit, spot.moved(0.05, h + 0.014, -0.06), rng, 0.5, 3)
        fu.chair(kit, spot.moved(-side * 0.75, 0, 0.0, side * -math.pi / 2 + rng.uniform(-0.3, 0.3)), rng)
        fu.rug(kit, frame.moved(-side * 0.35, 0, front + room * 0.5), rng, 1.2, min(0.8, room))
        if rng.random() < 0.6:
            fu.trunk(kit, frame.moved(-shift * 0.6, 0, back + 0.95 + 0.2), rng, 0.7, 0.36, 0.36)
    if rng.random() < {1: 0.7, 2: 0.5, 3: 0.2}[tier]:
        y = min(ends) - 0.10
        at = fu.hanging_line(kit, frame(-length / 2, y, front + 0.05), frame(length / 2, y, front + 0.05), rng, 0.07)
        cloth.shirt(kit("laundry"), Frame(at(rng.choice((0.28, 0.72))), frame.yaw), rng, cloth.pick(rng, cloth.LINEN), rng.uniform(0.75, 1.0), rng.random() < 0.4)


def _canopy(kit, rng, frame, length, ends):
    """A sheet of sailcloth that keeps the drips of the vault off a home on the top tier."""
    y0, y1 = max(ends) + 0.16, max(ends) + 0.04
    base, half = cloth.pick(rng, cloth.SAILCLOTH), length / 2 + 0.05
    sag, ph = rng.uniform(0.09, 0.16), rng.uniform(0, 6)
    for x, h in ((-length / 2, ends[0]), (length / 2, ends[1])):
        for z, y in ((-0.06, y0), (-DEPTH, y1)):
            box(kit("wood"), frame, (x, (h + y) / 2, z), (0.03, y - h + 0.04, 0.03), fu.wood(rng))

    def surface(u, v):
        dip = sag * 4 * u * (1 - u) * (0.4 + 2.4 * v * (1 - v))
        ripple = 0.012 * math.sin(14 * u + ph) * math.sin(9 * v)
        z = lerp(0.03, -DEPTH - 0.06, v)
        pool = 1 - 0.45 * dip / sag
        return frame((u - 0.5) * 2 * half, lerp(y0, y1, v) + 0.02 - dip + ripple, z), shade(base, pool)
    grid(kit("sailcloth"), surface, spread(0, 1, 10), spread(0, 1, 6))
    for z, y in ((0.03, y0), (-DEPTH - 0.06, y1)):
        fu.hanging_line(kit, frame(-half, y + 0.02, z), frame(half, y + 0.02, z), rng, sag * 0.4, 0.009)
