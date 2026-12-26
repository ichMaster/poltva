"""The three gates: piers with iron guides, the girder with its gears, the grate, and the shaft from the
hand wheel that drives all three. Everything that stands still, in the coordinates of the level."""

import math

from props.geo import Frame, add, beam, box, mul, shade, tint, tube

from . import numbers
from .shapes import (CAST, RUSTY, WET, X, Y, Z, bolt, corner_stone, in_water, mitre, rivet, rough, timber, turned)

HERE = Frame((0.0, 0.0, 0.0))
QUOIN = (0.95, 0.93, 0.88)
PAINT = (0.92, 0.92, 0.88)
STEEL = (0.98, 0.96, 0.92)
# The shaft from the hand wheel runs along the edge of the platform, so far out of it and below its top,
# rises beside the front of the pier, and goes over the pier to the axle, clear of the guides.
OUT, BELOW = 0.10, 0.06
BEFORE_PIER = 0.075
OVER_X = 3.17
SHAFT_R = 0.036


def build(batch, rng):
    for name in ("PierLeft", "PierRight", "PierPlatform"):
        _pier(batch, rng, numbers.works(f"Gates/{name}"))
    _guides(batch, rng)
    _girder(batch, rng)
    _grate(batch, rng)
    _drive(batch, rng)


def _pier(batch, rng, block):
    """Brick between corners of dressed stone, as old as the canal, with a slab on top."""
    (x0, y0, z0), (x1, y1, z1) = block.low, block.high
    brick, stones = batch.part("Piers", "brick_wall"), batch.part("Piers", "stone")
    cap = 0.16
    body = y1 - cap

    def damp(p):
        return in_water((0.95, 0.92, 0.9), p[1], 0.1, 0.8)

    # The core is cut in height for the tint.
    rows = [y0]
    while rows[-1] < body - 0.4:
        rows.append(rows[-1] + 0.4)
    rows.append(body)
    inset = 0.012
    for low, high in zip(rows, rows[1:]):
        corners = [(x0 + inset, z1 - inset), (x1 - inset, z1 - inset), (x1 - inset, z0 + inset), (x0 + inset, z0 + inset)]
        for (ax, az), (bx, bz) in zip(corners, corners[1:] + corners[:1]):
            v = [(ax, low, az), (bx, low, bz), (bx, high, bz), (ax, high, az)]
            brick.add(v, [(0, 1, 2, 3)], [damp(p) for p in v])
    # Long and short stones at the corners.
    y, long = y0, rng.random() < 0.5
    while y < body - 0.05:
        height = min(rng.uniform(0.27, 0.36), body - y)
        if body - y - height < 0.12:
            height = body - y
        for sx in (-1, 1):
            for sz in (-1, 1):
                w, d = (0.21, 0.36) if long != (sx * sz > 0) else (0.13, 0.22)
                proud = rng.uniform(0.0, 0.008)
                cx = (x1 - w / 2 + proud) if sx > 0 else (x0 + w / 2 - proud)
                cz = (z1 - d / 2 + proud) if sz > 0 else (z0 + d / 2 - proud)
                if rng.random() < 0.04 and y > 0.5:
                    continue
                corner_stone(stones, (cx - w / 2, y, cz - d / 2), (cx + w / 2, y + height, cz + d / 2), tint(rng, damp((cx, y, cz)), 0.14), (sx, sz))
        y += height
        long = not long
    box(stones, HERE, ((x0 + x1) / 2, y1 - cap / 2, (z0 + z1) / 2), (x1 - x0 + 0.04, cap, z1 - z0 + 0.04),
        tint(rng, QUOIN, 0.05), 0.02)
    # What the floods left: moss on the ledge of the lowest courses.
    if y0 < 0:
        moss = batch.part("Piers", "moss")
        for i in range(7):
            side = rng.choice((-1, 1))
            z = rng.uniform(z0 + 0.1, z1 - 0.1)
            top = rng.uniform(-0.15, 0.25)
            x = x1 + 0.004 if side > 0 else x0 - 0.004
            n = 8
            ring = [(x, top + 0.13 * rng.uniform(0.6, 1.2) * math.sin(k * math.tau / n),
                     z + side * -0.17 * rng.uniform(0.6, 1.2) * math.cos(k * math.tau / n)) for k in range(n)]
            moss.add(ring, [tuple(range(n))], (0.9, 1.0, 0.8))


def _guides(batch, rng):
    """Iron channels at both sides of every leaf, from the bed to above the girder. The raised leaf
    stands between their upper ends."""
    part = rust = batch.part("Frame", "iron")
    lift = numbers.LIFT_M
    girder = numbers.works("Gates/Beam")
    for gate in numbers.GATES:
        leaf = numbers.works(f"Gates/Leaf{gate}")
        (x0, y0, z0), (x1, y1, z1) = leaf.low, leaf.high
        inner = 0.05    # the leaf runs this deep in the piers
        top = y1 + lift + 0.12
        for x, side in ((x0 + inner, 1), (x1 - inner, -1)):
            for z, w in ((z1 + 0.035, 0.05), (z0 - 0.032, 0.045)):
                heights = [y0, y0 + 0.9, 0.2, 1.4, 2.8, girder.low[1]]
                for a, b in zip(heights, heights[1:]):
                    beam(part, (x + side * 0.011, a, z), (x + side * 0.011, b, z), w, 0.022,
                         in_water(tint(rng, RUSTY, 0.1), (a + b) / 2), 0.0, X, ends=False)
                y = y0 + 0.3
                while y < 3.9:
                    rivet(part, (x + side * 0.022, y, z), (side, 0, 0), 0.014, tint(rng, CAST, 0.12))
                    y += 0.55
            # Above the piers a post of its own, held by a stay on the girder.
            out = x - side * 0.045
            beam(rust, (out, girder.low[1] - 0.02, z1 + 0.045), (out, top, z1 + 0.045), 0.022, 0.07, tint(rng, RUSTY, 0.1))
            beam(rust, (out - side * 0.028, girder.low[1] - 0.02, z1 + 0.005), (out - side * 0.028, top, z1 + 0.005), 0.06, 0.016,
                 tint(rng, RUSTY, 0.1), 0.0, X)
            foot = (out - side * 0.028, girder.high[1] + 0.01, girder.low[2] + 0.07)
            tube(rust, [(out - side * 0.028, top - 0.55, z1 - 0.01), foot], 0.013, 6, tint(rng, CAST, 0.1))
            box(rust, HERE, add(foot, (0, 0.005, 0)), (0.07, 0.03, 0.09), tint(rng, CAST, 0.1))
        # The two posts are joined at the top.
        beam(rust, (x0 - 0.02, top - 0.03, z1 + 0.045), (x1 + 0.02, top - 0.03, z1 + 0.045), 0.024, 0.07, tint(rng, RUSTY, 0.1))


def _girder(batch, rng):
    """A riveted girder over the piers: a web with two flanges and stiffeners on both faces."""
    block = numbers.works("Gates/Beam")
    (x0, y0, z0), (x1, y1, z1) = block.low, block.high
    part, bolts = batch.part("Frame", "sluice_works_cast"), batch.part("Frame", "iron")
    paint = (0.95, 0.95, 0.9)
    middle = (z0 + z1) / 2
    n = 12

    def tone(x):
        return shade(paint, 0.86 + 0.3 * rough((x, 0, 0), 1.7, 4))
    for i in range(n):
        a, b = x0 + (x1 - x0) * i / n, x0 + (x1 - x0) * (i + 1) / n
        c = tone(a)
        for y in (y0 + 0.02, y1 - 0.02):
            beam(part, (a, y, middle), (b, y, middle), z1 - z0, 0.04, c, 0.0, Y, ends=i in (0, n - 1))
        for z in (z1 - 0.06, z0 + 0.06):
            beam(part, (a, (y0 + y1) / 2, z), (b, (y0 + y1) / 2, z), 0.03, y1 - y0 - 0.08, shade(c, 0.8), 0.0, Y, ends=i in (0, n - 1))
    for face, z in ((1, z1), (-1, z0)):
        for y in (y0 + 0.075, y1 - 0.075):
            beam(part, (x0, y, z - face * 0.026), (x1, y, z - face * 0.026), 0.036, 0.07, shade(paint, 0.92), 0.0)
            for i in range(34):
                x = x0 + 0.08 + i * (x1 - x0 - 0.16) / 33
                rivet(bolts, (x, y, z - face * 0.008), (0, 0, face), 0.013, tint(rng, RUSTY, 0.14))
        count = 9
        for i in range(count):
            x = x0 + 0.1 + i * (x1 - x0 - 0.2) / (count - 1)
            beam(part, (x, y0 + 0.11, z - face * 0.03), (x, y1 - 0.11, z - face * 0.03), 0.06, 0.028, shade(paint, 0.88), 0.0, X, ends=False)
            for y in (y0 + 0.17, (y0 + y1) / 2, y1 - 0.17):
                rivet(bolts, (x, y, z - face * 0.016), (0, 0, face), 0.013, tint(rng, RUSTY, 0.14))
    _bearings(batch, rng, y1)


def spur_place():
    """Where the big wheel sits from the axle of the small one: up and back, so that their pitch
    circles touch."""
    reach = numbers.GATE["PINION_RADIUS_M"] * (1 + numbers.GATE["SPUR_TEETH"] / numbers.GATE["PINION_TEETH"])
    return 0.0, reach * math.sin(math.radians(40)), -reach * math.cos(math.radians(40))


def _bearings(batch, rng, foot_y):
    """Cast frames beside every gear and at the end over the platform, with the two axles in them. The
    upper axle holds the three big wheels, and the shaft from the hand wheel turns it."""
    part, axles = batch.part("Frame", "sluice_works_cast"), batch.part("Frame", "iron")
    axle = numbers.works("Gates/GearShaft")
    y, z = axle.center[1], axle.center[2]
    _, up, back = spur_place()
    girder = numbers.works("Gates/Beam")
    places = [(numbers.works(f"Gates/Gear{gate}").center[0] + side * 0.21, side) for gate in numbers.GATES for side in (-1, 1)]
    end = OVER_X + 0.14
    for x, side in places + [(end, 1)]:
        c = tint(rng, (0.9, 0.9, 0.86), 0.08)
        # An upright frame like a letter A, with an arm to the back for the upper axle.
        for dz in (-0.16, 0.16):
            beam(part, (x, foot_y, z + dz), (x, y + 0.02, z + dz * 0.2), 0.045, 0.05, c, 0.0, X)
        beam(part, (x, foot_y, z - 0.16), (x, y + up, z + back), 0.045, 0.055, c, 0.0, X)
        beam(part, (x, y, z), (x, y + up, z + back), 0.04, 0.045, c, 0.0, X)
        box(part, HERE, (x, foot_y + 0.012, z), (0.10, 0.024, girder.size[2] - 0.02), c, 0.004)
        for dz in (-0.15, 0.15):
            bolt(axles, (x + side * 0.032, foot_y + 0.024, z + dz), Y, 0.015, 0.014, tint(rng, CAST, 0.1))
        for py, pz, r in ((y, z, 0.062), (y + up, z + back, 0.058)):
            turned(part, (x - 0.035, py, pz), X, [(0.0, 0.0), (r, 0.0), (r, 0.07), (0.0, 0.07)], 10, shade(c, 1.05))
            # The grease cup.
            turned(axles, (x, py + r - 0.004, pz), Y, [(0.012, 0.0), (0.012, 0.03), (0.017, 0.03), (0.017, 0.05), (0.0, 0.055)], 5,
                   tint(rng, CAST, 0.08))
    for py, pz, a, b in ((y, z, axle.low[0] + 0.02, axle.high[0] - 0.05), (y + up, z + back, -2.55, end + 0.04)):
        turned(axles, (a, py, pz), X, [(0.0, 0.0), (0.03, 0.0), (0.03, b - a), (0.0, b - a)], 10, tint(rng, STEEL, 0.05))
        for gate_x in (-1.1, 1.1):
            _coupling(axles, rng, (gate_x, py, pz), X)


def _coupling(part, rng, middle, axis, long=0.18):
    """A sleeve that joins two pieces of a shaft, with its screws."""
    turned(part, add(middle, mul(axis, -long / 2)), axis, [(0.0, 0.0), (0.052, 0.0), (0.052, long), (0.0, long)], 10, tint(rng, CAST, 0.08))
    side = Y if axis != Y else Z
    other = X if axis != X else Z
    for turn in (0.7, 2.8, 4.9):
        out = add(mul(side, math.sin(turn)), mul(other, math.cos(turn)))
        bolt(part, add(middle, mul(out, 0.052)), out, 0.012, 0.014)


def _grate(batch, rng):
    """Heavy square bars before the gates, eaten by rust, with thin uprights and what has caught on them."""
    part = batch.part("Grate", "rust")
    bars = [numbers.works(f"Gates/GrateBar{i}") for i in (1, 2, 3)]
    x0, x1, z = bars[0].low[0], bars[0].high[0], bars[0].center[2]
    for bar in bars:
        y = bar.center[1]

        def sag(t, seed=y):
            return 0.0, 0.012 * rough((t * 9, seed, 0), 0.6), 0.010 * rough((t * 7, seed, 3), 0.7)
        timber(part, (x0, y, z), (x1, y, z), bar.size[2] - 0.012, bar.size[1] - 0.012,
               lambda p: in_water(shade(RUSTY, 0.95 + 0.25 * rough(p, 3.0)), p[1], -0.2, 1.2), Y, 0.012, 10, sag)
    bed = numbers.works("Gates/PierLeft").low[1]
    top = bars[-1].high[1] + 0.12
    piers = [numbers.works(f"Gates/{n}") for n in ("PierLeft", "PierRight")]
    spans = [(x0, piers[0].low[0]), (piers[0].high[0], piers[1].low[0]), (piers[1].high[0], x1)]
    for a, b in spans:
        count = 6
        for i in range(count):
            x = a + (b - a) * (i + 1) / (count + 1) + rng.uniform(-0.012, 0.012)
            if rng.random() < 0.1:
                continue
            lean, length = rng.uniform(-0.02, 0.02), top + rng.uniform(-0.05, 0.05)
            tube(part, [(x, bed, z + 0.055), (x + lean, (bed + length) / 2, z + 0.06), (x + lean, length, z + 0.055)],
                 [0.017, 0.015, 0.013], 5, in_water(tint(rng, RUSTY, 0.12), -0.5))
    # Driftwood, reeds and a rag against the bars.
    wood = batch.part("Grate", "wood_dark")
    for i in range(9):
        a, b = spans[i % 3]
        x = rng.uniform(a + 0.2, b - 0.2)
        y = bed + rng.uniform(0.02, 0.5) * (0.4 if i % 2 else 1.0)
        length, slope = rng.uniform(0.3, 0.8), rng.uniform(-0.35, 0.35)
        p = (max(a + 0.02, x - length / 2), y + 0.03, z + 0.09)
        q = (min(b - 0.02, x + length / 2), y + 0.03 + slope * length, z + 0.085)
        tube(wood, [p, tuple((k + l) / 2 + 0.02 * rng.uniform(-1, 1) for k, l in zip(p, q)), q], [0.016, 0.02, 0.009], 5, tint(rng, WET, 0.2))
    for i in range(26):
        a, b = spans[rng.randrange(3)]
        x, y = rng.uniform(a + 0.1, b - 0.1), bars[rng.randrange(3)].center[1] + 0.03
        points = [(x, y, z + 0.055), (x + rng.uniform(-0.04, 0.04), y - 0.1, z + 0.075), (x + rng.uniform(-0.08, 0.08), y - rng.uniform(0.18, 0.36), z + 0.065)]
        tube(wood, points, [0.007, 0.006, 0.003], 3, tint(rng, (0.85, 1.0, 0.6), 0.2), False)


def _corner(part, apex, first, second, radius, teeth, colour):
    """Two cone wheels that lead the turn of one shaft into another. first and second point from the
    place where the middle lines of the shafts meet along each of them."""
    mitre(part, apex, first, second, radius, teeth, colour)
    mitre(part, apex, second, first, radius, teeth, colour, True)


def _drive(batch, rng):
    """The one shaft for all three gates. Under a cover it goes from the foot of the stand to the edge of
    the platform, along the edge to the pier, up beside the pier, and over it to the upper axle of the
    gears. Cone wheels lead it round every corner."""
    iron, cast = batch.part("Frame", "iron"), batch.part("Frame", "sluice_works_cast")
    pier = numbers.works("Gates/PierPlatform")
    edge, floor = numbers.ZONE.blocks["Floor/Platform"].low[0], numbers.STAND[1]
    axle = numbers.works("Gates/GearShaft").center
    girder = numbers.works("Gates/Beam")
    _, up, back = spur_place()
    x, y = edge - OUT, floor - BELOW
    near, far = numbers.STAND[2], pier.high[2] + BEFORE_PIER
    top, last = axle[1] + up, axle[2] + back
    steel = tint(rng, STEEL, 0.05)
    left = (0.0, 0.0, -1.0)     # along the edge to the gates
    down = (0.0, -1.0, 0.0)

    def cast_tint():
        return tint(rng, PAINT, 0.07)

    # From the stand to the edge, under a cover on the floor that nobody stumbles over.
    c = cast_tint()
    box(cast, HERE, ((numbers.STAND[0] - 0.09 + edge) / 2, floor + 0.007, near), (numbers.STAND[0] - 0.09 - edge + 0.02, 0.016, 0.21), shade(c, 0.85), 0.004)
    timber(cast, (numbers.STAND[0] - 0.05, floor + 0.022, near), (edge - 0.015, floor + 0.022, near), 0.11, 0.04, c, Y, 0.018)
    for dx in (0.05, 0.22, 0.39):
        for side in (-1, 1):
            rivet(iron, (edge + dx, floor + 0.015, near + side * 0.082), Y, 0.013, tint(rng, CAST, 0.1), 0.012)
    # Where the shaft comes out of the edge, and where it goes in again before the pier.
    for z in (near, far):
        box(cast, HERE, (edge - 0.010, floor - 0.075, z), (0.024, 0.19, 0.19), cast_tint(), 0.006)
        for dy, dz in ((-0.145, -0.07), (-0.145, 0.07), (-0.01, -0.07), (-0.01, 0.07)):
            bolt(iron, (edge - 0.022, floor + dy, z + dz), (-1.0, 0.0, 0.0), 0.012, 0.012, tint(rng, CAST, 0.1))
        turned(iron, (x + 0.065, y, z), X, [(0.022, 0.0), (0.022, 0.05)], 8, steel)
    _corner(iron, (x, y, near), X, left, 0.062, 10, tint(rng, STEEL, 0.06))
    _corner(iron, (x, y, far), Z, X, 0.062, 10, tint(rng, STEEL, 0.06))
    tube(iron, [(x, y, near - 0.05), (x, y, far + 0.05)], SHAFT_R, 10, steel, False)
    _coupling(iron, rng, (x, y, (near + far) / 2), Z, 0.15)
    for z in (near - 0.24, far + 0.24):
        c = cast_tint()
        box(cast, HERE, (edge - 0.010, floor - 0.12, z), (0.024, 0.22, 0.09), c, 0.005)
        beam(cast, (edge - 0.01, floor - 0.2, z), (x, y - 0.03, z), 0.03, 0.045, c, 0.0, Y)
        beam(cast, (edge - 0.01, y, z), (x, y, z), 0.05, 0.04, c, 0.0, Y)
        turned(cast, (x, y, z - 0.03), Z, [(0.0, 0.0), (0.05, 0.0), (0.05, 0.06), (0.0, 0.06)], 10, shade(c, 1.05))
    # The case at the foot of the pier, out of which the upright comes.
    c = cast_tint()
    low, high = edge - 0.02, OVER_X + 0.10
    box(cast, HERE, ((low + high) / 2, floor + 0.05, far), (high - low, 0.10, 0.145), c, 0.02)
    box(cast, HERE, ((low + high) / 2, floor + 0.008, far), (high - low + 0.03, 0.016, 0.148), shade(c, 0.85), 0.004)
    turned(cast, (OVER_X, floor + 0.09, far), Y, [(0.062, 0.0), (0.058, 0.03), (0.044, 0.04), (0.044, 0.07), (0.0, 0.07)], 12, shade(c, 1.05))
    tube(iron, [(OVER_X, floor + 0.1, far), (OVER_X, top - 0.07, far)], SHAFT_R, 10, steel, False)
    _coupling(iron, rng, (OVER_X, pier.high[1] + 0.28, far), Y)
    # A bearing on the front of the pier.
    c, y0 = cast_tint(), floor + 0.60
    box(cast, HERE, (OVER_X, y0, pier.high[2] + 0.01), (0.16, 0.20, 0.03), c, 0.005)
    box(cast, HERE, (OVER_X, y0, (far + pier.high[2]) / 2), (0.075, 0.07, BEFORE_PIER), c, 0.006)
    turned(cast, (OVER_X, y0 - 0.045, far), Y, [(0.0, 0.0), (0.054, 0.0), (0.054, 0.09), (0.0, 0.09)], 10, shade(c, 1.05))
    for dx in (-0.058, 0.058):
        for dy in (-0.075, 0.075):
            bolt(iron, (OVER_X + dx, y0 + dy, pier.high[2] + 0.025), Z, 0.013, 0.012, tint(rng, CAST, 0.1))
    # The standard on the pier that holds the corner above it.
    c, z = cast_tint(), far - 0.27
    foot = pier.high[1]
    box(cast, HERE, (OVER_X, foot + 0.012, z), (0.20, 0.03, 0.26), c, 0.006)
    for dz in (-0.10, 0.10):
        beam(cast, (OVER_X, foot + 0.02, z + dz), (OVER_X, top - 0.02, z + 0.1 * dz), 0.05, 0.045, c, 0.0, X)
        for dx in (-0.07, 0.07):
            bolt(iron, (OVER_X + dx, foot + 0.027, z + dz), Y, 0.014, 0.013, tint(rng, CAST, 0.1))
    for k in (0.33, 0.62):
        reach = 0.10 * (1 - 0.9 * k)
        beam(cast, (OVER_X, foot + (top - foot) * k, z - reach), (OVER_X, foot + (top - foot) * k, z + reach), 0.04, 0.04, c, 0.0, Y)
    arm = top - 0.30
    beam(cast, (OVER_X, arm, z), (OVER_X, arm, far), 0.045, 0.05, c, 0.0, Y)
    beam(cast, (OVER_X, arm - 0.22, z + 0.03), (OVER_X, arm - 0.02, far - 0.03), 0.035, 0.035, c, 0.0, Y)
    turned(cast, (OVER_X, arm - 0.045, far), Y, [(0.0, 0.0), (0.054, 0.0), (0.054, 0.09), (0.0, 0.09)], 10, shade(c, 1.05))
    turned(cast, (OVER_X, top, z - 0.045), Z, [(0.0, 0.0), (0.056, 0.0), (0.056, 0.09), (0.0, 0.09)], 10, shade(c, 1.05))
    # Over the pier to the axle.
    _corner(iron, (OVER_X, top, far), down, left, 0.095, 13, tint(rng, STEEL, 0.06))
    tube(iron, [(OVER_X, top, far - 0.07), (OVER_X, top, last + 0.07)], SHAFT_R, 10, steel, False)
    _corner(iron, (OVER_X, top, last), Z, (-1.0, 0.0, 0.0), 0.095, 13, tint(rng, STEEL, 0.06))
    c, z = cast_tint(), girder.low[2] + 0.06
    beam(cast, (OVER_X, girder.high[1], z), (OVER_X, top - 0.02, z), 0.06, 0.05, c, 0.0, X)
    beam(cast, (OVER_X, girder.high[1], z + 0.22), (OVER_X, top - 0.16, z + 0.02), 0.045, 0.04, c, 0.0, X)
    box(cast, HERE, (OVER_X, girder.high[1] + 0.012, z + 0.1), (0.12, 0.024, 0.30), c, 0.004)
    turned(cast, (OVER_X, top, z - 0.045), Z, [(0.0, 0.0), (0.056, 0.0), (0.056, 0.09), (0.0, 0.09)], 10, shade(c, 1.05))
