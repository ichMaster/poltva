"""The dam of the Masons at the end of the channel: sandbags, clay, rubble, fresh brickwork and
planks, put up in a hurry before the mouth of the old canal. Every solid stone of level/dam.tscn has
its own piece, because the upper ones move when the dam cracks and show a hole in the wall behind.
The pieces keep to the solids; only timbers that lean on them stand out."""

import math

import zone_6
from props.geo import Frame, add, beam, box, lerp, mix, shade, sub, tint

from . import numbers
from .shapes import (CAST, OAK, X, Y, Z, LaidObject, in_water, lump, rough, sandbag, rivet, stone, timber)

HERE = Frame((0.0, 0.0, 0.0))
SACKING = [(0.62, 0.56, 0.46), (0.50, 0.44, 0.36), (0.74, 0.67, 0.54), (0.42, 0.40, 0.34), (0.55, 0.53, 0.46)]
EARTH = (0.52, 0.46, 0.38)
FRESH = (0.95, 0.91, 0.87)
BAG = (0.60, 0.20, 0.40)
# Where water comes through the brickwork: the stone, x, the height where it starts, how far it runs
# down, and half the width of the wet patch.
LEAKS = [("Stone4", -1.45, 1.75, 1.9, 0.34), ("Stone4", 0.05, 2.05, 2.1, 0.26), ("Stone4", -2.55, 1.2, 1.3, 0.2),
         ("Stone7", -0.75, 3.05, 1.3, 0.30), ("Stone7", 0.85, 2.85, 1.0, 0.42), ("Stone7", 1.75, 3.15, 1.3, 0.22),
         ("Stone6", -1.55, 3.05, 1.0, 0.28), ("Stone6", -2.3, 2.7, 0.8, 0.2)]
# The middle of the hole in the brickwork behind the dam, and half its size.
HOLE_AT, HOLE_HALF = (-0.05, 3.35), (2.45, 1.05)
# How far behind the face of the wall the fresh brickwork of zone_6.py lies, at most this near.
FILL_BACK = 0.115
# What lies on the bed before the wall is never seen from below or from behind.
BURIED = ("-y", "-z")
LAID, LOOSE, SEEP = "sluice_works_laid_brick", "sluice_works_loose_brick", "sluice_works_seep"


def build(batch, rng):
    stones = {name: block for name, block in numbers.DAM.blocks.items() if name.startswith("Stone")}
    for name, block in stones.items():
        batch.set_origin(name, tuple(block.center))
    _bags_and_clay(batch, rng, "Stone1", stones["Stone1"])
    _rubble(batch, rng, "Stone2", stones["Stone2"])
    _bags_and_clay(batch, rng, "Stone3", stones["Stone3"])
    _brickwork(batch, rng, "Stone4", stones["Stone4"], 0)
    _planks(batch, rng, "Stone5", stones["Stone5"], stones["Stone3"])
    _brickwork(batch, rng, "Stone6", stones["Stone6"], 3)
    _brickwork(batch, rng, "Stone7", stones["Stone7"], 4)
    _shores(batch, rng, stones)
    for number in (1, 2):
        _fragment(batch, rng, f"Fragment{number}", number)
    _hole(batch, rng, stones["Stone6"])


def _earth(p, n):
    return in_water(shade(EARTH, 0.85 + 0.35 * n), p[1], 0.0, 0.8)


def _bag_row(part, rng, x0, x1, y, z_front, depth, header=False, rings=(5, 7)):
    """A row of bags along x with its front at z_front. Headers lie with their ends to the viewer."""
    length, height, thick = BAG
    step = (thick if header else length) * 0.94
    n = max(1, round((x1 - x0) / step))
    shift = rng.uniform(-0.05, 0.05)
    for i in range(n):
        x = lerp(x0, x1, (i + 0.5) / n) + shift * (0 < i < n - 1)
        size = ((depth if header else (x1 - x0) / n * 1.08), height * rng.uniform(1.05, 1.22), (x1 - x0) / n * 1.12 if header else depth)
        yaw = (math.pi / 2 if header else 0.0) + rng.uniform(-0.07, 0.07)
        colour = tint(rng, rng.choice(SACKING), 0.12)
        sandbag(part, (x, y + height / 2, z_front - depth / 2 + rng.uniform(-0.015, 0.0)), size, yaw,
                in_water(colour, y, 0.0, 0.7), rng.uniform(0, 90), rng.uniform(-0.05, 0.05), rings)


def _bags_and_clay(batch, rng, name, block):
    """Courses of sandbags before a heap of clay. Nobody sees what lies deep below the drought."""
    low, high = tuple(block.low), tuple(block.high)
    lump(batch.part(name, "clay"), (low[0], low[1], low[2]), (high[0], high[1] - 0.05, high[2] - 0.13), _earth, 0.36, 0.05, 0.10, rng.uniform(0, 50), hide=BURIED)
    height = BAG[1] * 0.90
    rows = int((high[1] - numbers.LEVELS["Drought"] + 0.35) / height)
    y = high[1] - BAG[1] * 1.05
    for row in range(rows):
        _bag_row(batch.part(name, "sluice_works_sacking"), rng, low[0] + 0.02, high[0] - 0.02, y, high[2], BAG[2] * (0.95 if row else 1.05), row % 3 == 2, (4, 6))
        y -= height


def _rubble(batch, rng, name, block):
    """Field stones and broken bricks, pressed into clay."""
    low, high = tuple(block.low), tuple(block.high)
    lump(batch.part(name, "clay"), low, (high[0], high[1] - 0.06, high[2] - 0.05), _earth, 0.22, 0.06, 0.14, 21.0, hide=BURIED)
    part = batch.part(name, "sluice_works_rubble")
    bottom = numbers.LEVELS["Drought"] - 0.3
    y = bottom
    while y < high[1] - 0.05:
        size = rng.uniform(0.18, 0.30)
        x = low[0] + 0.1
        while x < high[0] - 0.05:
            w = rng.uniform(0.2, 0.36)
            stone(part, (x + w / 2, min(y + size / 2, high[1] - size * 0.45), high[2] - 0.11 + rng.uniform(-0.03, 0.02)),
                  (w, size * rng.uniform(0.85, 1.05), 0.24), in_water(tint(rng, (0.86, 0.82, 0.74), 0.16), y, 0.1, 0.8), rng.uniform(0, 60), BURIED)
            x += w * 1.02
        y += size * 0.96
    for i in range(16):
        w = rng.uniform(0.14, 0.3)
        stone(part, (rng.uniform(low[0] + 0.2, high[0] - 0.2), high[1] - 0.05, rng.uniform(low[2] + 0.5, high[2] - 0.2)),
              (w, w * 0.7, w * 0.9), in_water(tint(rng, (0.86, 0.82, 0.74), 0.16), high[1], 0.1, 0.8), rng.uniform(0, 60), BURIED)


def _brickwork(batch, rng, name, block, bag_rows):
    """Fresh brickwork, laid fast: it bulges, its top steps, mortar has run out of its joints. The
    upper pieces carry rows of sandbags."""
    low, high = tuple(block.low), tuple(block.high)
    origin = tuple(block.center)
    top = high[1] - bag_rows * BAG[1] * 0.88
    seed = rng.uniform(0, 50)
    laid = LaidObject(f"{name}Bricks", LAID)

    leaks = [leak[1:] for leak in LEAKS if leak[0] == name]

    def out(p):
        at = add(p, origin)
        edge = min(1.0, 4 * min(at[0] - low[0], high[0] - at[0], at[1] - low[1] + 0.15))
        return 0.045 * max(0.0, edge) * rough(at, 0.9, seed) - 0.02

    def tone(p):
        at = add(p, origin)
        # Darker below, where the water comes through.
        k = min(1.0, max(0.0, (at[1] - low[1]) / 0.9 + 0.25 + 0.5 * rough(at, 1.1, seed)))
        dry = mix((0.50, 0.48, 0.44), shade(FRESH, 0.92 + 0.22 * rough(at, 1.7, seed)), k)
        return mix(dry, (0.26, 0.27, 0.22), 0.92 * _wet(at, leaks, seed))

    # Steps along the top, so that no two bricklayers seem to have agreed.
    x, parts = low[0], []
    while x < high[0] - 0.01:
        w = min(rng.uniform(0.5, 1.1), high[0] - x)
        if high[0] - x - w < 0.35:
            w = high[0] - x
        parts.append((x, x + w, top - 0.075 * rng.choice((0, 0, 1, 1, 2))))
        x += w
    for a, b, y in parts:
        inner = 0.012 * rng.random()
        laid.slab(sub((a, low[1], low[2]), origin), sub((b, y, high[2] - inner), origin), tone,
                  (max(1, round((b - a) / 0.16)), max(2, round((y - low[1]) / 0.22))), out=out)
    laid.build()
    loose = batch.part(name, LOOSE)
    clay = batch.part(name, "clay")
    # Single bricks on the steps, and lumps of mortar and clay that were pressed on from outside.
    for a, b, y in parts:
        x = a + 0.14
        while x < b - 0.12:
            if rng.random() < 0.62:
                box(loose, HERE, (x, y + 0.037, high[2] - 0.09 + rng.uniform(-0.02, 0.02)), (0.25, 0.065, 0.12),
                    tint(rng, FRESH, 0.16), 0.0, rng.uniform(-0.12, 0.12))
            x += 0.265
    # Clay over the leaks, and in some other places.
    spots = [(x, y + 0.02, 1.5 * half + 0.35) for x, y, _, half in leaks]
    spots += [(rng.uniform(low[0] + 0.5, high[0] - 0.5), rng.uniform(low[1] + 0.2, top - 0.35), rng.uniform(0.5, 0.9)) for _ in range(2)]
    for x, y, w in spots:
        _daub(clay, rng, (x, y), (w, w * rng.uniform(0.4, 0.6)), lambda px, py: high[2] + out(sub((px, py, high[2]), origin)),
              (low[0] + 0.02, high[0] - 0.02, low[1] + 0.02, top - 0.12))
    # The piece at the side only has damp patches.
    for x, y, length, half in leaks if name != "Stone6" else []:
        _trickles(batch.part(name, SEEP), rng, x, y - 0.05, length, half, lambda px, py: high[2] + out(sub((px, py, high[2]), origin)), low[1] + 0.03)
    if not bag_rows:
        # Mortar and clay fill the wall behind the steps up to what lies on it.
        lump(clay, (low[0] + 0.02, top - 0.35, low[2] + 0.02), (high[0] - 0.02, top + 0.005, high[2] - 0.07), _earth, 0.4, 0.015, 0.05, seed)
        return
    sacks = batch.part(name, "sluice_works_sacking")
    lump(clay, (low[0] + 0.05, top - 0.2, low[2] + 0.02), (high[0] - 0.05, high[1] - 0.10, high[2] - 0.20), _earth, 0.45, 0.05, 0.1, seed)
    y = top - 0.03
    for row in range(bag_rows):
        last = row == bag_rows - 1
        header = row % 2 == 1
        _bag_row(sacks, rng, low[0] + 0.02 + 0.05 * row, high[0] - 0.02 - 0.03 * row, y, high[2] - 0.03 * row, BAG[2] * 1.1 if not header else BAG[0], header)
        if last:
            # The top is seen from the platform, so it is covered to the wall.
            back = high[2] - 0.03 * row - (BAG[2] * 1.05 if not header else BAG[0] * 0.95)
            while back - BAG[2] * 0.7 > low[2]:
                depth = min(BAG[2] * 1.05, back - low[2])
                _bag_row(sacks, rng, low[0] + 0.03, high[0] - 0.03, y - rng.uniform(0.0, 0.02), back, depth, rings=(4, 6))
                back -= depth * 0.93
        y += BAG[1] * 0.88


def _wet(at, leaks, seed):
    """How wet a place of the brickwork is, 0 to 1: patches that hang down from the leaks."""
    wet = 0.0
    for x, top, length, half in leaks:
        t = (top - at[1]) / length
        if t < -0.12 or t > 1.0:
            continue
        aside = abs(at[0] - x - 0.10 * rough((at[1] * 1.3, seed, x), 1.0)) / (half * (0.75 + 0.5 * t) * (1 + 0.45 * rough(at, 3.1, seed)))
        wet = max(wet, max(0.0, min(1.0, 1.6 - 1.6 * aside)) * min(1.0, (t + 0.12) * 5) * min(1.0, (1.0 - t) * 3))
    return wet


def _daub(part, rng, place, size, front, limits):
    """Clay smeared over a leak by hand: thin, uneven and ragged, close on the wall behind it."""
    n, m = 9, 6
    (x, y), (w, h) = place, size
    vertices, colours = [], []
    seed = rng.uniform(0, 50)
    for i in range(n + 1):
        for j in range(m + 1):
            u, v = -1 + 2 * i / n, -1 + 2 * j / m
            # A square made round, with a torn edge that runs down below.
            r = max(abs(u), abs(v))
            k = r / math.hypot(u, v) if r else 0.0
            u, v = u * k, v * k
            tear = 1 + r * (0.45 * rough((u, v, 0), 1.7, seed) + 0.30 * rough((u, v, 5), 4.5, seed))
            px = min(max(x + u * w / 2 * tear, limits[0]), limits[1])
            py = min(max(y + v * h / 2 * tear * (1.25 if v < 0 else 0.9), limits[2]), limits[3])
            thick = 0.022 * (1 - r ** 4) + 0.011 * rough((px, py, 0), 9.0, seed) * (1 - r ** 2) - 0.014 * (r > 0.99)
            vertices.append((px, py, front(px, py) + thick))
            colours.append(shade(EARTH, 0.85 + 0.35 * rough((px, py, 0), 6.0, seed)))
    s = m + 1
    part.add(vertices, [(i * s + j, (i + 1) * s + j, (i + 1) * s + j + 1, i * s + j + 1) for i in range(n) for j in range(m)], colours, True)


def _trickles(part, rng, x, top, length, half, front, lowest):
    """Thin threads of running water on the wet patch below a leak."""
    for _ in range(3):
        at, y = x + rng.uniform(-0.6, 0.6) * half, top - rng.uniform(0.0, 0.12)
        ends = max(lowest, y - length * rng.uniform(0.45, 0.9))
        n = max(4, round((y - ends) / 0.11))
        width, seed = rng.uniform(0.008, 0.016), rng.uniform(0, 60)
        vertices, colours = [], []
        for i in range(n + 1):
            py = y + (ends - y) * i / n
            px = at + 0.045 * rough((py * 2.6, seed, 0), 1.0) + 0.02 * rough((py * 9, seed, 4), 1.0)
            w = width * (1 + 0.6 * rough((py * 6, 0, seed), 1.0)) * (1.0 if 0 < i < n else 0.3)
            for side in (-1, 1):
                vertices.append((px + side * w, py, front(px + side * w, py) + 0.004))
                colours.append((0.95, 0.95, 0.9))
        part.add(vertices, [(2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1) for i in range(n)], colours, True)


def _planks(batch, rng, name, block, below):
    """A bulkhead of upright planks, no two alike, before a heap of clay, with two beams across it."""
    low, high = tuple(block.low), tuple(block.high)
    clay, wood, iron = batch.part(name, "clay"), batch.part(name, "wood"), batch.part(name, "rust")
    lump(clay, low, (high[0], high[1] - 0.03, high[2] - 0.05), _earth, 0.24, 0.05, 0.08, 33.0, hide=BURIED)
    # Broken bricks trodden into the clay. The piece above hides most of them until it falls.
    loose = batch.part(name, LOOSE)
    for _ in range(38):
        size = (rng.choice((0.25, 0.25, 0.17, 0.12)), 0.066, 0.12)
        box(loose, HERE, (rng.uniform(low[0] + 0.2, high[0] - 0.2), high[1] - rng.uniform(0.045, 0.02), rng.uniform(low[2] + 0.12, high[2] - 0.2)), size,
            shade(tint(rng, FRESH, 0.2), 0.8), 0.0, rng.uniform(-1.5, 1.5), rng.uniform(-0.16, 0.16), hide=("-y",))
    x = low[0] + 0.02
    while x < high[0] - 0.1:
        w = min(rng.uniform(0.15, 0.28), high[0] - 0.02 - x)
        top = high[1] + rng.choice((-0.16, -0.05, 0.02, 0.05, 0.12)) * rng.uniform(0.6, 1.0)
        lean = rng.uniform(-0.015, 0.015)
        colour = tint(rng, rng.choice([OAK, (1.0, 0.96, 0.9), (0.75, 0.7, 0.62)]), 0.12)
        timber(wood, (x + w / 2, low[1], high[2] - 0.03), (x + w / 2 + lean, top, high[2] - 0.02 + rng.uniform(-0.01, 0.01)), 0.04, w - 0.008,
               lambda p, c=colour: in_water(shade(c, 0.9 + 0.2 * rough(p, 1.8)), p[1], 0.0, 0.7), X, 0.006, 3)
        x += w
    for y in (low[1] + 0.75, high[1] - 0.42):
        tilt = rng.uniform(-0.05, 0.05)
        a, b = (low[0] + 0.05, y - tilt, high[2] + 0.07), (high[0] - 0.03, y + tilt, high[2] + 0.07)
        timber(wood, a, b, 0.14, 0.18, tint(rng, (0.8, 0.72, 0.62), 0.08), Y, 0.014, 4)
        for i in range(6):
            t = (i + 0.5) / 6
            rivet(iron, (lerp(a[0], b[0], t), lerp(a[1], b[1], t), high[2] + 0.14), Z, 0.022, tint(rng, CAST, 0.1))
    # Upright posts on the ledge of the piece below.
    for x in (low[0] + 1.15, high[0] - 0.45):
        foot = max(below.high[1], low[1]) - 0.02
        timber(wood, (x, foot, high[2] + 0.17), (x + 0.03, high[1] + 0.10, high[2] + 0.215), 0.15, 0.15, tint(rng, (0.78, 0.7, 0.6), 0.08), Z, 0.014, 3)


def _shores(batch, rng, stones):
    """Timbers that lean from the sandbags against a beam before the brickwork, with wedges."""
    block, base = stones["Stone4"], stones["Stone1"]
    low, high = tuple(block.low), tuple(block.high)
    wood, iron = batch.part("Stone4", "wood"), batch.part("Stone4", "rust")
    y = high[1] - 0.42
    a, b = (low[0] + 0.04, y + 0.05, high[2] + 0.085), (high[0] - 0.35, y - 0.03, high[2] + 0.085)
    timber(wood, a, b, 0.15, 0.20, tint(rng, (0.84, 0.76, 0.66), 0.06), Y, 0.015, 5)
    for x in (-2.55, -1.75, -0.95):
        foot = (x - 0.06, base.high[1] - 0.02, base.high[2] - 0.10)
        head = (x + 0.04, y - 0.10, high[2] + 0.19)
        timber(wood, foot, head, 0.13, 0.13, tint(rng, rng.choice([(0.86, 0.78, 0.66), (0.72, 0.64, 0.54)]), 0.08), X, 0.012, 4)
        # The wedge below, and a cleat with two spikes above.
        box(wood, HERE, (foot[0], foot[1] + 0.05, foot[2] + 0.04), (0.18, 0.07, 0.20), tint(rng, (0.9, 0.84, 0.72), 0.1), 0.01, rng.uniform(-0.2, 0.2))
        box(wood, HERE, (head[0], head[1] - 0.10, high[2] + 0.13), (0.2, 0.06, 0.12), tint(rng, (0.9, 0.84, 0.72), 0.1), 0.008)
        for dx in (-0.05, 0.05):
            rivet(iron, (head[0] + dx, head[1] + 0.10, high[2] + 0.16), Z, 0.016, tint(rng, CAST, 0.1))
    # Two planks nailed over a crack in the brickwork.
    for x, w, tilt in ((-0.55, 0.22, 0.06), (-0.28, 0.18, -0.04)):
        timber(wood, (x, low[1] + 0.05, high[2] + 0.03), (x + tilt, high[1] - 0.62, high[2] + 0.045), 0.03, w, tint(rng, (1.0, 0.95, 0.86), 0.1), X, 0.005, 3)


def _fragment(batch, rng, name, seed):
    """A piece of brickwork that breaks off in the crack: courses that still hold together."""
    loose, clay = batch.part(name, LOOSE), batch.part(name, "sluice_works_mortar")
    lump(clay, (-0.32, -0.22, -0.26), (0.32, 0.22, 0.26), (0.85, 0.83, 0.78), 0.2, 0.03, 0.1, seed * 7.0)
    for course in range(7):
        y = -0.228 + course * 0.076
        shift = 0.0 if course % 2 else 0.13
        for ix in range(-2, 3):
            for iz in range(-2, 3):
                x, z = ix * 0.262 + shift, iz * 0.13
                far = (x / 0.40) ** 2 + (z / 0.33) ** 2 + (y / 0.36) ** 2
                if far > rng.uniform(0.85, 1.15) or far < 0.30:
                    continue
                box(loose, HERE, (x, y, z), (0.25, 0.066, 0.12), tint(rng, FRESH, 0.16), 0.0, rng.uniform(-0.04, 0.04))


def _hole(batch, rng, lower):
    """The hole that the water has torn into the fresh brickwork behind the dam. The brickwork belongs
    to the building, so this lies just before it: the dark, broken bricks of the inner layer around
    it, and those of the outer layer that stand out loose. The whole dam hides all of it: where the
    piece at the side is lower than the others, the hole ends below its top."""
    dark, bricks = batch.part("Hole", "darkness"), batch.part("Hole", LOOSE)
    long, high = 0.262, 0.076
    front = zone_6.END_Z - FILL_BACK + 0.006
    count = round(2 * HOLE_HALF[1] / high)

    def half(j, side):
        """Half the width of a course of the hole, in steps of half a brick."""
        v = (j + 0.5) / count * 2 - 1
        round_ = max(0.0, 1 - abs(v) ** 2.6) ** 0.5 * HOLE_HALF[0]
        torn = round_ * (1 + 0.10 * rough((side * 3.0, v * 2.2, 0.0), 1.0, 7.0)) + 0.16 * rough((side * 3.0, v * 9.0, 0.0), 1.0, 3.0)
        return max(0.0, (round(torn / (long / 2)) - (0.5 if j % 2 else 0.0)) * long / 2)

    widths = [(half(j, -1), half(j, 1)) for j in range(count)]
    room = HOLE_AT[0] - lower.high[0] - long
    widths = [(left if HOLE_AT[1] - HOLE_HALF[1] + (j + 2) * high < lower.high[1] else min(left, room - room % (long / 2)), right)
              for j, (left, right) in enumerate(widths)]

    def brick(x, y, z, deep, tone, tilt):
        box(bricks, HERE, (x, y, z), (0.25, 0.066, deep), tone, 0.0, rng.uniform(-tilt, tilt), rng.uniform(-tilt, tilt))

    for j, (left, right) in enumerate(widths):
        y = HOLE_AT[1] - HOLE_HALF[1] + j * high
        if left + right < long:
            continue
        x0, x1 = HOLE_AT[0] - left, HOLE_AT[0] + right
        dark.add([(x0, y, front), (x1, y, front), (x1, y + high, front), (x0, y + high, front)], [(0, 1, 2, 3)])
        wet = shade(tint(rng, FRESH, 0.14), 0.62)
        for x, side in ((x0, 1), (x1, -1)):
            # The inner layer has broken off farther in, and no light reaches it.
            deep = rng.choice((0.4, 0.7, 1.0)) * long
            a, b = sorted((x, x + side * deep))
            bricks.add([(a, y + 0.005, front + 0.004), (b, y + 0.005, front + 0.004), (b, y + high - 0.005, front + 0.004), (a, y + high - 0.005, front + 0.004)],
                       [(0, 1, 2, 3)], shade(wet, 0.34))
            if rng.random() < 0.8:
                brick(x - side * long * rng.uniform(0.28, 0.5), y + high / 2, front + 0.012, 0.075 + rng.uniform(0.0, 0.05), wet, 0.09)
        # Bricks that hang along the upper edge where the next course is narrower.
        above = widths[j + 1] if j + 1 < count else (0.0, 0.0)
        for near, far, side in ((above[0], left, -1), (above[1], right, 1)):
            x = near + long / 2
            while x < far + 0.02 and 2 * j > count:
                brick(HOLE_AT[0] + side * x, y + high * 1.5, front + 0.012, 0.08 + rng.uniform(0.0, 0.05), wet, 0.07)
                x += long
