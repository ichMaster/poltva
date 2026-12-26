"""What is in the settling chamber: the slope into the water, the mouths of three drains, two islands, the
rungs at the far end, and what the feelers that live here have left."""

import math

from props.geo import Frame, lerp, shade, sub, tint, tube
from sluice.shapes import turned as cast
from sluice_hall.masonry import Wall, flat, mottled, noise, patch, ramp, rubble, segment, steps, turned
from . import things as t
from .lower import lime, silt_along
from .place import BLOCKS, WORKING_Y, high, low, marker, room_at, streak
from .shell import RIB_SPRING, RIBS_Z
from .things import X, Y, Z, Rusting, beam, box, stone

GROUND, LANDING = -2.0, 0.3
WEST, EAST = Wall("z", -26.4, 1), Wall("z", -21.4, -1)
NORTH, SOUTH = Wall("x", -77.6, -1), Wall("x", -101.0, 1)
RUNGS_Z = marker("Connections/RungsSettling")[2]
MOUTH_R, MOUTH_DEEP = 0.45, 0.4
MOUTHS = [(WEST if marker(f"Props/{name}")[0] < -24 else EAST, marker(f"Props/{name}")[2], marker(f"Props/{name}")[1]) for name in ("DrainWestNear", "DrainWestFar", "DrainEast")]
SLIMY = (0.5, 0.53, 0.42)


def mouth_boxes():
    """The holes of the drains in the wall, for the skin."""
    return [((min(p[0], q[0]), y - MOUTH_R, z - MOUTH_R), (max(p[0], q[0]), y + MOUTH_R, z + MOUTH_R))
            for wall, z, y in MOUTHS for p, q in [((wall.place, 0), (wall.place - wall.facing * MOUTH_DEEP, 0))]]


def streaks():
    for z in RIBS_Z:
        streak((-26.4, RIB_SPRING - 0.3, z + 0.1), 0.25, 1.2)
        streak((-21.4, RIB_SPRING - 0.3, z - 0.1), 0.25, 1.0)
    for x, z in ((-21.4, -99.56), (-21.4, -100.24)):
        streak((x, 1.6, z), 0.2, 1.8)


def build_slope(model, rng):
    """Bars of stone across the slope, on which a foot finds a hold."""
    block = BLOCKS["Floor/SettlingSlope"]
    half = block.size / 2
    long = math.hypot(2 * half[1], 2 * half[2])

    def at(x, along, up):
        """along runs from the upper edge down to the ground."""
        down = along / long
        normal = (2 * half[2] / long, 2 * half[1] / long)
        y, z = lerp(half[1], -half[1], down), lerp(-half[2], half[2], down)
        return tuple(float(c) for c in block.center + block.basis @ (x, y + up * normal[0], z + up * normal[1]))
    part = model.of("Settling_1")
    for along in steps(0.05, long - 0.35, 0.44):
        cuts = [-half[0], rng.uniform(-1.4, -0.4), rng.uniform(0.5, 1.5), half[0]]
        wet = at(0, along, 0)[1] < WORKING_Y
        for a, b in zip(cuts, cuts[1:]):
            if rng.random() < 0.08:
                continue
            tone = mottled(rng, 0.72, 0.16)
            stone(part("zone_6_slab"), lambda p, q, c: at(p, q, c), (a + 0.006, b - 0.006), (along, along + 0.17), (-0.05, 0.034 + rng.uniform(-0.008, 0.008)),
                  tuple(c * s for c, s in zip(tone, SLIMY)) if wet else tone, 0.02)
    # The edge of the landing: pale stones, worn hollow.
    cuts = steps(-26.4, -21.4, 0.9)
    for a, b in zip(cuts, cuts[1:]):
        stone(part("zone_6_slab"), lambda p, q, c: (p, LANDING + c, q), (a + 0.005, b - 0.005), (-81.41, -81.08), (-0.1, 0.016 + rng.uniform(-0.006, 0.004)), mottled(rng, 1.1, 0.1), 0.02)


def build_mouths(model, rng):
    """Round drains in the walls, close above the mud. Their iron bars are bent outward or gone."""
    for n, (wall, z, y) in enumerate(MOUTHS):
        part = model.of(room_at(wall(z, y, 0.05)))
        count = 14
        ring = [(math.cos(k * math.tau / count), math.sin(k * math.tau / count)) for k in range(count + 1)]

        def fading(p, w=wall):
            k = 0.7 * (1 - abs(p[0] - w.place) / (MOUTH_DEEP + 0.05))
            return k * 0.8, k * 0.85, k * 0.6
        middle = wall(z, y, -MOUTH_DEEP / 2)
        patch(part("brick_wall"), [[wall(z + MOUTH_R * c, y + MOUTH_R * s, -d) for c, s in ring] for d in (0.0, 0.14, MOUTH_DEEP)], lambda p, m=middle: (0, m[1] - p[1], m[2] - p[2]), fading)
        flat(part("darkness"), [wall(z + MOUTH_R * 1.02 * c, y + MOUTH_R * 1.02 * s, -MOUTH_DEEP + 0.03) for c, s in ring[:-1]], wall.normal)
        # The wall between the round hole and its square.
        outer = [(c / max(abs(c), abs(s)), s / max(abs(c), abs(s))) for c, s in ring]
        rows = [[wall(z + MOUTH_R * c, y + MOUTH_R * s, 0.002) for c, s in ring], [wall(z + MOUTH_R * c * 1.01, y + MOUTH_R * s * 1.01, 0.002) for c, s in outer]]
        patch(part("brick_wall"), rows, wall.normal, SLIMY)
        for k in range(13):
            a0, a1 = math.radians(-25 + 230 * k / 13), math.radians(-25 + 230 * (k + 1) / 13)
            tone = mottled(rng, 0.95, 0.15)
            stone(part("zone_6_slab"), lambda a, r, c, w=wall, zz=z, yy=y: w(zz + r * math.cos(a), yy + r * math.sin(a), c), (a0 + 0.008, a1 - 0.008), (MOUTH_R - 0.012, MOUTH_R + 0.2 + rng.uniform(-0.015, 0.015)),
                  (-0.12, 0.05), tuple(c * s for c, s in zip(tone, SLIMY)), 0.014)
        with Rusting(part("rust"), 1.0, n) as here:
            for off in (-0.27, -0.09, 0.1, 0.28):
                top = math.sqrt(MOUTH_R ** 2 - off ** 2)
                stump = rng.uniform(0.1, 0.26)
                bend = rng.uniform(-0.06, 0.06)
                tube(here, [wall(z + off, y + top, -0.05), wall(z + off + bend * 0.4, y + top - stump * 0.6, -0.04), wall(z + off + bend, y + top - stump, 0.035)], 0.014, 4, (0.95, 0.88, 0.8), False)
                if rng.random() < 0.6:
                    tube(here, [wall(z + off, y - top, -0.05), wall(z + off - bend, y - top + stump * 0.8, 0.03)], 0.014, 4, (0.95, 0.88, 0.8), False)
        for _ in range(5):
            off = rng.uniform(-0.36, 0.36)
            t.thread(part("moss"), wall(z + off, y + math.sqrt(MOUTH_R ** 2 - off ** 2) + 0.01, 0.02), rng.uniform(0.1, 0.38), rng, 0.008)
        # The wall beside it is scraped where they squeeze in and out.
        for side in (-1, 1):
            for up in (0.0, 0.55):
                t.scratches(part("zone_6_slab"), wall, z + side * rng.uniform(0.75, 1.0), y + 0.75 + up, rng, 4, 0.5, 0.05)
        t.scratches(part("zone_6_slab"), wall, z + rng.uniform(-0.2, 0.2), y + 1.35, rng, 5, 0.45, 0.05)


def on_ramp(path):
    """A place on a ramp from its own x, the share of the way up and the height over it, and its normal."""
    block = BLOCKS[path]
    half = block.size / 2
    long = math.hypot(2 * half[1], 2 * half[2])

    def at(x, share, up=0.0):
        y, z = lerp(-half[1], half[1], share), lerp(half[2], -half[2], share)
        return tuple(float(c) for c in block.center + block.basis @ (x, y + up * 2 * half[2] / long, z + up * 2 * half[1] / long))
    return at, float(half[0]), long


def build_rim(model, rng):
    """The rim of a round basin that has sunk into the mud, with the lid over its shaft. Rubble lies on three
    sides, and boards over it."""
    part = model.of("Settling_2")
    (x0, _, z0), (x1, top, z1) = low("Props/Islands/RimTop"), high("Props/Islands/RimTop")
    bricks, slab, silt, wood = part("brick_wall"), part("zone_6_slab"), part("silt"), part("wood_dark")
    for a, b, wall in (((z0, z1), (GROUND, top), Wall("z", x1, 1)), ((x0, x1), (GROUND, top), Wall("x", z1, 1)), ((x0, x1), (GROUND, top), Wall("x", z0, -1))):
        patch(bricks, [[wall(p, q) for p in steps(*a, 0.5)] for q in steps(*b, 0.5)], wall.normal, SLIMY)
    # The rim: dressed stones, worn.
    middle_z, across = (z0 + z1) / 2, 0.27
    for lo, hi, cut in ((z0, z0 + across, "x"), (z1 - across, z1, "x"), (x1 - across, x1, "z")):
        span = (x0, x1 - across) if cut == "x" else (z0, z1)
        cuts = steps(*span, 0.5)
        for a, b in zip(cuts, cuts[1:]):
            place = (lambda p, q, c: (p, top + c, q)) if cut == "x" else (lambda p, q, c: (q, top + c, p))
            stone(slab, place, (a + 0.006, b - 0.006), (lo, hi), (-0.2, 0.022 + rng.uniform(-0.012, 0.004)), mottled(rng, 1.12, 0.12), 0.026)
    # The lid: planks on an iron ring. One is gone, and below it is black.
    flat(part("darkness"), [(x0, top - 0.06, z0), (x1, top - 0.06, z0), (x1, top - 0.06, z1), (x0, top - 0.06, z1)], Y)
    planks = steps(x0 + 0.02, x1 - across - 0.01, 0.19)
    for k, (a, b) in enumerate(zip(planks, planks[1:])):
        if k == 4:
            continue
        box(wood, Frame(((a + b) / 2, top - 0.02, middle_z)), (0, 0, 0), (b - a - 0.01, 0.045, z1 - z0 - 2 * across - 0.015), tuple(c * s for c, s in zip(tint(rng, (0.8, 0.72, 0.6), 0.16), (0.9, 1.0, 0.8))), 0.004)
    for off in (-0.28, 0.28):
        beam(part("rust"), (x0 + 0.03, top + 0.008, middle_z + off), (x1 - across - 0.02, top + 0.008, middle_z + off), 0.05, 0.012, (0.9, 0.8, 0.72))
    ring = [(-25.7 + 0.075 * math.cos(a), top + 0.02, middle_z + 0.075 * math.sin(a)) for a in steps(0, math.tau, math.tau / 9)]
    tube(part("rust"), ring, 0.01, 4, (0.9, 0.8, 0.7), False)
    muddy = (lambda p: (1.1 + 0.3 * noise(*p, 1.5),) * 3)
    broken = (lambda p: tuple(c * k for c, k in zip(SLIMY, (1.25, 1.2, 1.2))))
    for path, planks_at in (("Props/Islands/RimSlopeNear", (-0.36, -0.12, 0.13)), ("Props/Islands/RimSlopeSide", (0.02, 0.27)), ("Props/Islands/RimSlopeFar", (0.3,))):
        ramp(silt, BLOCKS[path], muddy, 0.45, sides=False)
        at, half, long = on_ramp(path)
        flanks(bricks, path, broken)
        rubble_on(part, at, half, long, rng, 14, planks_at)
        ragged_edges(part, at, half, long, rng)
        for k, off in enumerate(planks_at):
            reach = rng.uniform(0.94, 1.0)
            lift = 0.03 + 0.012 * (k % 2)
            t.plank(wood, at(off, 0.02, lift), at(off + rng.uniform(-0.05, 0.05), reach, lift), 0.215, 0.032, rng, tint(rng, (0.86, 0.77, 0.63), 0.14))
        for share in (0.3, 0.62):
            if len(planks_at) > 1:
                beam(wood, at(planks_at[0] - 0.12, share, 0.062), at(planks_at[-1] + 0.12, share, 0.062), 0.05, 0.022, tint(rng, (0.7, 0.62, 0.52), 0.1))


def flanks(part, path, colour):
    """The two upright sides of a ramp, as of broken masonry."""
    at, half, _ = on_ramp(path)
    for x in (-half, half):
        out = sub(at(x, 0.5), at(0, 0.5))
        shares = [0.0, 0.33, 0.66, 1.0]
        upper = [at(x, s) for s in shares]
        foot = [(p[0], GROUND, p[2]) for p in upper]
        middle = [tuple((a + b) / 2 for a, b in zip(p, q)) for p, q in zip(upper, foot)]
        patch(part, [upper, middle, foot], out, colour)


def ragged_edges(part, at, half, long, rng):
    """Big broken pieces of masonry along both edges of a slope, sunk into it."""
    for side in (-1, 1):
        share = rng.uniform(0.02, 0.12)
        while share < 0.93:
            size = rng.uniform(0.09, 0.17)
            turn, tilt = rng.uniform(-0.5, 0.5), rng.uniform(-0.12, 0.12)

            def place(a, b, c, s=share, k=side, u=turn, w=tilt):
                x, along = a * math.cos(u) - b * math.sin(u), a * math.sin(u) + b * math.cos(u)
                return at(k * (half - 0.14) + x, s + along / long, c + a * w)
            stone(part("brick_wall" if rng.random() < 0.65 else "zone_6_slab"), place, (-size * 0.75, size * 0.75), (-size, size), (-0.12, rng.uniform(0.022, 0.045)),
                  tuple(c * s for c, s in zip(mottled(rng, 1.15, 0.2), SLIMY)), 0.018)
            share += (size * 2 + rng.uniform(0.03, 0.3)) / long


def rubble_on(part, at, half, long, rng, count, free=()):
    """Broken bricks that lie on a slope, beside the boards."""
    for _ in range(count):
        x, share = rng.uniform(-half + 0.08, half - 0.08), rng.uniform(0.04, 0.95)
        if any(abs(x - off) < 0.17 for off in free):
            continue
        size, turn, roll = rng.uniform(0.8, 1.7), rng.uniform(0, math.tau), rng.uniform(-0.15, 0.15)
        reach, wide = 0.07 * size * rng.uniform(0.8, 1.2), 0.05 * size

        def place(a, b, c, x=x, s=share, u=turn, r=roll):
            return at(x + a * math.cos(u) - b * math.sin(u), s + (a * math.sin(u) + b * math.cos(u)) / long, c + a * r)
        stone(part("brick_wall" if rng.random() < 0.7 else "zone_6_slab"), place, (-reach, reach), (-wide, wide), (-0.03, 0.036 * min(size, 1.3)),
              tuple(c * s for c, s in zip(mottled(rng, 0.8, 0.2), SLIMY)), 0.01)


def build_sunk_pump(model, rng):
    """A pump that has fallen on its side: one sees the flat side of its casing with the round cover, and iron
    plates that lean on it."""
    part = model.of("Settling_3_Pump")
    rust, iron, silt = part("rust"), part("iron"), part("silt")
    (x0, _, z0), (x1, top, z1) = low("Props/Islands/PumpTop"), high("Props/Islands/PumpTop")
    with Rusting(rust, 0.95, 11.0) as here:
        middle = Frame(((x0 + x1) / 2, 0, (z0 + z1) / 2))
        rows = [[(x, top - 0.004, z) for x in steps(x0, x1, 0.27)] for z in steps(z0, z1, 0.28)]
        patch(here, rows, Y, lambda p: (0.9, 0.86, 0.8))
        for a, b, wall in (((z0, z1), (GROUND, top), Wall("z", x0, -1)), ((x0, x1), (GROUND, top), Wall("x", z1, 1)), ((x0, x1), (GROUND, top), Wall("x", z0, -1))):
            patch(here, [[wall(p, q) for p in steps(*a, 0.4)] for q in steps(*b, 0.35)], wall.normal, lambda p: (0.75, 0.72, 0.62))
            for q in (top - 0.1,):
                for p in steps(a[0] + 0.12, a[1] - 0.12, 0.2):
                    t.rivet(here, wall(p, q, 0.0), wall.normal, 0.024)
        # The casing is a spiral that opens into a neck with a flange.
        cx, cz = (x0 + x1) / 2 + 0.05, (z0 + z1) / 2 + 0.02
        spiral = [(cx + r * math.cos(a), cz + r * math.sin(a)) for a, r in ((k * math.tau / 22, 0.42 + 0.2 * k / 22) for k in range(23))]
        spiral += [(cx + 0.62, z0 + 0.1)]
        for h0, h1, grow in ((-0.02, 0.048, 0.0),):
            inner = [(cx + (p - cx) * 0.9, cz + (q - cz) * 0.9) for p, q in spiral]
            rows = [[(p, top + h0, q) for p, q in spiral], [(p, top + h1, q) for p, q in spiral], [(p, top + h1, q) for p, q in inner], [(p, top + h0, q) for p, q in inner]]
            patch(here, rows[:2], lambda p: (p[0] - cx, 0, p[2] - cz), lambda p: (0.8, 0.75, 0.7))
            patch(here, rows[1:3], Y, lambda p: (1.0, 0.94, 0.86))
            patch(here, rows[2:], lambda p: (cx - p[0], 0, cz - p[2]), lambda p: (0.7, 0.66, 0.6))
        cast(here, (cx, top - 0.01, cz), Y, [(0.33, 0.0), (0.33, 0.035), (0.25, 0.04), (0.25, 0.052), (0.11, 0.056), (0.11, 0.03), (0.0, 0.03)], 18, (0.95, 0.9, 0.82))
        for k in range(9):
            a = math.tau * k / 9
            t.rivet(here, (cx + 0.29 * math.cos(a), top + 0.026, cz + 0.29 * math.sin(a)), Y, 0.026)
    cast(iron, (cx, top + 0.015, cz), Y, [(0.055, 0.0), (0.055, 0.03), (0.0, 0.032)], 9, (0.9, 0.85, 0.78))
    # Two plates and a grating that lean on it. Ribs on them hold a foot.
    for path, seed in (("Props/Islands/PumpSlopeNear", 1), ("Props/Islands/PumpSlopeSide", 2), ("Props/Islands/PumpSlopeFar", 3)):
        at, half, long = on_ramp(path)
        ramp(silt, BLOCKS[path], lambda p: (1.05 + 0.3 * noise(*p, 1.5),) * 3, 0.45, sides=False)
        flanks(part("brick_wall"), path, lambda p: tuple(c * 1.1 for c in SLIMY))
        a0, a1 = (-half + 0.03, half - 0.05) if seed != 2 else (-half + 0.06, half - 0.03)
        with Rusting(rust, 1.05, seed) as here:
            stone(here, lambda a, b, c, w=at: w(a, b, c), (a0, a1), (0.03, 0.985), (-0.02, 0.026), (0.95, 0.9, 0.84), 0.006)
            for share in steps(0.1, 0.93, 0.115):
                beam(here, at(a0 + 0.06, share, 0.03), at(a1 - 0.06, share, 0.03), 0.03, 0.016, (0.98, 0.93, 0.86), ends=False)
            for x in (a0 + 0.035, a1 - 0.035):
                for share in steps(0.08, 0.93, 0.17):
                    p, q = at(x, share, 0.026), at(x, share, 1.026)
                    t.rivet(here, p, sub(q, p), 0.017)
        rubble_on(part, at, half, long, rng, 9, ((a0 + a1) / 2,))


def build_rungs(model, rng):
    """The way out: pale stones up beside the rungs, and two bars that hands have kept bright."""
    part = model.of("Settling_3")
    slab, metal = part("zone_6_slab"), part("paint")
    y = GROUND
    long = True
    while y < 2.86:
        tall = min(rng.uniform(0.34, 0.46), 2.98 - y)
        for side in (-1, 1):
            wide = 0.52 if long == (side > 0) else 0.36
            level = 1.3 if y > 0.1 else 0.95
            tone = mottled(rng, level, 0.07)
            stone(slab, EAST, tuple(sorted((RUNGS_Z + side * 0.005, RUNGS_Z + side * (0.3 + wide * 0.6)))), (y + 0.004, y + tall - 0.004), (-0.05, 0.026 + rng.uniform(-0.005, 0.005)),
                  tone if y > 0.1 else tuple(c * s for c, s in zip(tone, SLIMY)), 0.012)
        y, long = y + tall, not long
    # The sill, hollow from the knees of three generations.
    for a, b in ((-100.86, -99.9), (-99.9, -98.95)):
        stone(slab, EAST, (a + 0.004, b - 0.004), (2.84, 3.006), (-0.5, 0.055), mottled(rng, 1.35, 0.04), 0.03)
    for side in (-1, 1):
        z = RUNGS_Z + side * 0.36
        tube(metal, [EAST(z, 0.25, -0.02), EAST(z, 0.3, 0.048), EAST(z, 1.5, 0.05), EAST(z, 2.68, 0.048), EAST(z, 2.74, -0.02)], 0.014, 5, (0.64, 0.68, 0.72), False)
        t.clip(part("rust"), EAST, z, 1.5, 0.014)
    # The corner beside it is built of the same pale stones. From the other end of the chamber one sees them
    # first, in the light of the lamp above.
    y, long = -0.35, True
    while y < 5.2:
        tall = min(rng.uniform(0.36, 0.48), 5.32 - y)
        stone(slab, SOUTH, (-21.4 - (0.86 if long else 0.52), -21.402), (y + 0.004, y + tall - 0.004), (-0.05, 0.03 + rng.uniform(-0.006, 0.006)),
              tuple(c * (1.0 if y > 0.1 else k) for c, k in zip(mottled(rng, 1.25, 0.08), SLIMY)), 0.012)
        y, long = y + tall, not long
    # Lime has run down the wall where the light of the lamp above comes through the opening. This pale
    # place is what one sees of the end from the other side of the chamber.
    for x, b, wide, tall, out in ((-22.95, 4.35, 0.8, 2.1, 0.012), (-22.55, 3.5, 0.5, 2.3, 0.018), (-23.35, 4.75, 0.6, 1.3, 0.016), (-22.75, 2.55, 0.36, 1.7, 0.014), (-23.2, 3.4, 0.3, 1.6, 0.02)):
        t.crust(slab, SOUTH, x, b, wide, tall, rng, (1.0, 0.97, 0.86), out, 15, 0.4)


def build_far_wall(model, rng):
    """The arch at the end through which the water once ran on to the great sluice. Boards shut it."""
    part = model.of("Settling_3")
    middle, half, spring, rise = -24.35, 1.25, -0.25, 1.05
    curve = segment(half, rise, 12)
    radius = (half ** 2 + rise ** 2) / (2 * rise)
    centre = spring + rise - radius
    reach = math.acos((spring - centre) / radius) if spring >= centre else math.pi - math.acos((centre - spring) / radius)
    for k in range(15):
        a0, a1 = -reach + 2 * reach * k / 15, -reach + 2 * reach * (k + 1) / 15
        stone(part("zone_6_slab"), lambda a, r, c: SOUTH(middle + r * math.sin(a), centre + r * math.cos(a), c), (a0 + 0.004, a1 - 0.004), (radius, radius + 0.36 + (0.1 if k == 7 else 0)), (-0.05, 0.05),
              mottled(rng, 1.0, 0.14), 0.018)
    for side in (-1, 1):
        for n, b in enumerate(steps(GROUND, spring, 0.44)[:-1]):
            wide = 0.5 if n % 2 else 0.34
            stone(part("zone_6_slab"), SOUTH, tuple(sorted((middle + side * half, middle + side * (half + wide)))), (b + 0.004, b + 0.434), (-0.05, 0.045), tuple(c * s for c, s in zip(mottled(rng, 0.95), SLIMY)), 0.018)
    # Boards in the grooves, one on the other, and two irons that hold them.
    top = GROUND
    while top < spring + rise - 0.05:
        tall = rng.uniform(0.21, 0.27)
        reach_at = half if top + tall / 2 < spring else math.sqrt(max(0.05, radius ** 2 - (top + tall * 0.8 - centre) ** 2))
        stone(part("wood_dark"), SOUTH, (middle - reach_at - 0.03, middle + reach_at + 0.03), (top + 0.005, top + tall - 0.005), (-0.01, 0.022 + rng.uniform(-0.008, 0.008)), tint(rng, (0.5, 0.48, 0.38), 0.14), 0.0)
        top += tall
    with Rusting(part("rust"), 0.85, 21.0) as here:
        for a in (middle - 0.55, middle + 0.55):
            stone(here, SOUTH, (a - 0.045, a + 0.045), (GROUND, spring + 0.7), (0.0, 0.045), (0.75, 0.68, 0.62), 0.004)
            for b in steps(GROUND + 0.2, spring + 0.6, 0.3):
                t.rivet(here, SOUTH(a, b, 0.045), Z, 0.02)
    t.fringe(part("moss"), SOUTH, middle - half, middle - 0.2, -0.08, rng, 0.5, 0.07, tone=0.5)


def gauge(model, rng):
    """The staff on which they read the depth of the water: a pale strip with marks and numbers."""
    part = model.of("Settling_1")
    z, white, black = -84.55, part("paint"), part("darkness")
    for b0, b1 in zip(steps(-1.95, 2.65, 1.15), steps(-1.95, 2.65, 1.15)[1:]):
        stone(white, WEST, (z - 0.09, z + 0.09), (b0 + 0.006, b1 - 0.006), (-0.01, 0.018), shade((0.62, 0.58, 0.48), 0.6 if b0 < 0 else 1.0), 0.004)
    for k, b in enumerate(steps(-1.9, 2.6, 0.1)):
        big = k % 5 == 0
        a0, a1 = z + 0.085 - (0.075 if big else 0.04), z + 0.085
        flat(black, [WEST(a0, b, 0.0205), WEST(a1, b, 0.0205), WEST(a1, b + 0.022, 0.0205), WEST(a0, b + 0.022, 0.0205)], X)
        if big and k % 10 == 0:
            t.text(black, WEST, str(k // 10), z - 0.0, b - 0.02, 0.085, (0, 0, 0), rng, 0.015, out=0.0215)


def gnawed(part, x, z, floor, yaw, long, wide, rng):
    """A board whose ends have been bitten off."""
    f = Frame((x, floor, z), yaw)
    outline = [(-long / 2 + rng.uniform(0, 0.09), wide * s) for s in (-0.5, -0.2, 0.1, 0.35, 0.5)] + [(long / 2 - rng.uniform(0, 0.12), wide * s) for s in (0.5, 0.3, 0.05, -0.25, -0.5)]
    top = [f(a, 0.032, b) for a, b in outline]
    foot = [f(a, -0.004, b) for a, b in outline]
    n = len(outline)
    faces = [(k, (k + 1) % n, n) for k in range(n)]
    tone = tint(rng, (0.78, 0.7, 0.58), 0.14)
    middle = top + [f(0, 0.032, 0)]
    part.add(middle, turned(middle, faces, Y), tone)
    points = foot + top
    centre = f(0, 0.015, 0)
    part.add(points, turned(points, [(k, (k + 1) % n, n + (k + 1) % n, n + k) for k in range(n)], lambda p: sub(p, centre)), shade(tone, 1.25))


def build_traces(model, rng):
    """Slime, bones, gnawed boards and scraped stones."""
    for wall, z0, z1, y in ((WEST, -83.9, -82.5, 0.02), (WEST, -90.4, -88.6, 0.06), (WEST, -97.6, -95.9, 0.0), (EAST, -86.6, -85.6, 0.04), (EAST, -91.6, -89.9, 0.0), (EAST, -97.4, -96.0, 0.05)):
        part = model.of(room_at(wall((z0 + z1) / 2, 0.0, 0.05)))
        t.fringe(part("moss"), wall, z0, z1, y, rng, 0.42, 0.07, tone=0.5)
    # What hangs from the ribs.
    for z in RIBS_Z:
        part = model.of(room_at((-24, 0, z)))
        for _ in range(5):
            a = rng.uniform(-2.2, 2.2)
            radius = (2.5 ** 2 + 1.88 ** 2) / (2 * 1.88)
            y = 5.3 - radius + math.sqrt(radius ** 2 - a ** 2)
            t.thread(part("moss"), (-23.9 + a, y + 0.01, z + rng.uniform(-0.24, 0.24)), rng.uniform(0.15, 0.6), rng, 0.009)
        for _ in range(3):
            lime(part("paint"), (-23.9 + rng.uniform(-1.4, 1.4), 5.3, z + rng.uniform(-0.2, 0.2)), rng, rng.uniform(0.1, 0.3))
    one, two, three = (model.of(f"Settling_{k}") for k in (1, 2, 3))
    for x, z, yaw, long in ((-22.4, -78.7, 0.5, 0.26), (-23.9, -80.5, 2.2, 0.3), (-25.8, -78.9, 1.0, 0.24), (-25.6, -78.3, 2.9, 0.3), (-22.0, -79.3, 4.0, 0.2), (-25.9, -80.6, 0.2, 0.22)):
        t.fish_bones(one("paint"), Frame((x, LANDING, z), yaw), long, rng)
    t.fish_bones(two("paint"), Frame((-25.05, -0.99, -89.0), 0.7), 0.28, rng)
    t.fish_bones(three("paint"), Frame((-22.6, -0.99, -94.55), 2.0), 0.26, rng)
    for x, z, yaw, long, wide in ((-25.7, -79.0, 0.4, 0.8, 0.16), (-26.0, -78.2, 1.4, 0.6, 0.14), (-22.7, -78.05, 0.15, 1.1, 0.18), (-24.6, -80.2, 2.5, 0.7, 0.15), (-22.1, -80.95 + 1.7, 1.2, 0.5, 0.17)):
        gnawed(one("wood_dark"), x, z, LANDING, yaw, long, wide, rng)
    for wall, z, y in ((EAST, -79.1, 1.35), (EAST, -78.4, 1.0), (WEST, -80.6, 1.3), (WEST, -82.2, 0.9), (EAST, -82.3, 1.1)):
        t.scratches(one("zone_6_slab"), wall, z, y, rng, 5, 0.6, 0.055)
    for x, y in ((-23.4, 1.3), (-22.2, 1.7)):
        t.scratches(one("zone_6_slab"), NORTH, x, y, rng, 5, 0.7, 0.055)
    for wall, z, y in ((EAST, -87.4, -0.4), (EAST, -90.2, -0.2), (WEST, -91.8, -0.3)):
        t.scratches(two("zone_6_slab"), wall, z, y, rng, 5, 0.6, 0.055)
    # Mud on the landing, swept by bellies into a furrow from the slope to the drain.
    silt_along(one("silt"), (-26.3, -21.4), -77.6, -1, rng, wide=0.5)
    silt_along(one("silt"), (-81.3, -79.8), -26.4, 1, rng, axis="z", wide=0.5)
    for x, z, r in ((-22.0, -78.1, 0.45), (-26.0, -78.0, 0.4), (-26.1, -81.0, 0.35)):
        t.heap(one("silt"), x, z, LANDING, r, 0.05, rng, inside=lambda a, b: (min(-21.4, max(-26.4, a)), min(-77.6, b)))
    # On the ground, under the water.
    for part, z0, z1 in ((one, -85.3, -84.9), (two, -93.0, -85.6), (three, -100.7, -93.4)):
        for _ in range(int((z1 - z0) * 1.0) + 1):
            rubble(part("brick_wall"), rng.uniform(-26.1, -21.7), GROUND - 0.01, rng.uniform(z0, z1), rng, 1.1)
    # The ledge at the entrance: its slab, and the iron below it.
    (lx0, ly0, lz0), (lx1, ly1, lz1) = low("Floor/SettlingLedge"), high("Floor/SettlingLedge")
    for a, b in zip(steps(lz0, lz1, 0.74), steps(lz0, lz1, 0.74)[1:]):
        stone(one("zone_6_slab"), Wall("z", lx1, 1), (a + 0.004, b - 0.004), (ly0 + 0.02, ly1 + 0.004), (-0.4, 0.05), mottled(rng, 1.1, 0.1), 0.022)
    # Pale stones beside its rungs too: whoever flees from the water has to find them.
    face, rungs = Wall("z", lx1, 1), marker("Connections/RungsSettlingLedge")[2]
    cuts = steps(LANDING, ly0, 0.4)
    for n, (b0, b1) in enumerate(zip(cuts, cuts[1:])):
        for side in (-1, 1):
            stone(one("zone_6_slab"), face, tuple(sorted((rungs + side * 0.01, rungs + side * (0.56 if (n % 2 == 0) == (side > 0) else 0.42)))), (b0 + 0.004, b1 - 0.004), (-0.05, 0.026 + rng.uniform(-0.005, 0.005)),
                  mottled(rng, 1.15, 0.1), 0.0)


def build(model, rng_of):
    for number, make in enumerate((build_slope, build_mouths, build_rim, build_sunk_pump, build_rungs, build_far_wall, gauge, build_traces)):
        make(model, rng_of(40 + number))
