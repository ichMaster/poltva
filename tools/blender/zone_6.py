"""The sluice hall, zone 6, as a building: the channel with its pool, the bank, the platform, the outer walls,
the ceiling and the stairs up to zone 7. What divides the hall is in sluice_hall/shell.py, the hut of its
keeper Ostap in keeper_hut.py, and the rooms behind the wall of the bank in zone_6_tunnels.py.

All sizes come from the solid blocks of the scene, and what is seen lies on their faces. Only out of
reach something stands out from them: above people's heads. The gates, their controls, the rails, the dam,
the gangway and the cable at the handle of the bell are other models.
"""

import math
import pathlib
import random
import sys

import numpy as np

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402
import zone_blocks  # noqa: E402
from hall_structure import arch_outline, circle_outline, inside, pieces, triangulate  # noqa: E402
from props import furniture as fu  # noqa: E402
from props.geo import (Batch, Frame, add, beam, box, disc, grid, lathe, lerp, mul, rope, shade, smoothstep, sub, tint, tube)  # noqa: E402
from sluice_hall import closet, shell  # noqa: E402
from sluice_hall.masonry import (Vaults, Wall, arc, band, brickwork, chain, coping, dyed, flat, heights, mottled, noise, patch, paving, quoins,  # noqa: E402
                                 rubble, silt_drift, solid, steps, stone, trodden, turned, weather)
from sluice_hall.place import (BANK_X, BANK_Y, BAY, BAYS, BED_Y, CEILING_Y, CROSS_FAR, CROSS_NEAR, DEEP_Y, DOOR, EDGE_X, END_Z, FLOOD_Y,  # noqa: E402
                               GATES_Z, KEEPER_HIGH, KEEPER_LOW, LEFT_X, NEAR_Z, OVERFLOW, OVERFLOW_HALF, OVERHEAD, PART_RIGHT, PASSAGE, PIPE_X, PIPE_Z,
                               PLATFORM_Y, POOL_FAR, POOL_NEAR, POOL_X, RIGHT_X, SLOPE_M, START_Z, STREAKS, THIRDS, UNDER, VAULT_HIGH, VAULT_LOW, ZONE,
                               cuts_at_thirds, high, low, marker, streak, third, use_weather)
from sluice_hall.shell import GALLERY_DOORS, IRON, SERVICE, rivet  # noqa: E402

# The iron ladder out of the channel onto the platform: the only way up for whoever comes out of the passage.
WAY_UP_Z = marker("Connections/RungsPlatformNear")[2]
SERVICE_Z = (SERVICE[0] + SERVICE[1]) / 2

# The blind arches in the walls: once openings of the old waterworks, most of them long since closed.
ARCH_R, SPRING_Y, RING = OVERFLOW_HALF, 5.5, 0.24
SILL_BANK, SILL_PLATFORM = 2.86, 4.0
# Behind the wall that parts the platform, from the entrance to the end wall. A pier has been set before the third.
PLATFORM_ARCHES = ("patched", "blind", "patched", "blind", "boards", "grate")
ARCH_DEPTH = {"blind": 0.2, "patched": 0.11, "boards": 0.32, "grate": 0.62}
LIP_Y = OVERFLOW[1]
# The lip is as deep as the wall. Behind it a drain leads down, and after so much of it nothing is seen.
LIP_DEPTH, DRAIN_DEPTH, DRAIN_FALL = 0.5, 1.9, 0.8
# The opening in the wall behind the gates, which leads the water to the overflow.
SPILLWAY_Z, SPILLWAY_HALF, SPILLWAY_TOP_Y = marker("Props/Spillway")[2], 1.25, 3.72
SHAFT_FOOT_Y, SHAFT_OUT, SHAFT_HALF = PLATFORM_Y + OVERHEAD + 0.03, 0.28, 0.35

# The mouth through which the water used to come. The dam of the Masons stands in it.
MOUTH_R, MOUTH_SPRING_Y, MOUTH_RING = 2.9, 3.3, 0.55

# The ceiling: brick between iron girders. Nothing hangs lower than 0.4 m below the solid ceiling.
GIRDER_Y = CEILING_Y - 0.4
VAULT_SPRING_Y, VAULT_CROWN_Y = CEILING_Y - 0.31, CEILING_Y - 0.005
MAIN_HALF, SMALL_HALF = 0.18, 0.11


def build_channel(batch, rng):
    """The bed, the pool before the gates with the dry way beside it, and the deep part behind them.
    The rim of pale stones shows where the pool begins, and moss where the water always stands."""
    def on(z, material):
        return batch.part(f"Channel_{third(z)}", material)

    under_left, under_right = BANK_X - UNDER, EDGE_X + UNDER
    dry = trodden([("x", BANK_X, 0.5), ("x", EDGE_X, 0.7)], lambda z: -1.0, 0.86)
    for z0, z1 in ((START_Z + 0.02, POOL_NEAR + 0.2), (POOL_FAR, GATES_Z)):
        paving(on((z0 + z1) / 2, "stone"), under_left, under_right, z0, z1, BED_Y, dry, 0.42)
    way = trodden([("x", BANK_X, 0.25)], lambda z: (BANK_X + POOL_X) / 2, 1.12)
    paving(on(POOL_NEAR - 1, "stone"), under_left, POOL_X - 0.36, POOL_NEAR + 0.2, POOL_FAR, BED_Y, way, 0.3)

    def pool_y(z):
        share = min((POOL_NEAR - z) / SLOPE_M, (z - POOL_FAR) / SLOPE_M, 1.0)
        return lerp(BED_Y, DEEP_Y, max(share, 0.0))

    def slimy(p):
        k = 0.75 + 0.2 * noise(*p, 0.8)
        return k * lerp(1.0, 0.62, smoothstep(BED_Y - 0.03, BED_Y - 0.4, p[1])), k, k * 0.62
    slope_rows = [z for z in steps(POOL_NEAR - 0.02, POOL_FAR + 0.02, 0.3)]
    patch(on(POOL_NEAR - 1, "stone"), [[(x, pool_y(z) + 0.012 * noise(x, 2, z, 0.9), z) for x in steps(POOL_X, under_right, 0.45)]
                                       for z in slope_rows], (0, 1, 0), slimy)
    patch(on(POOL_NEAR - 1, "stone"), [[(POOL_X + 0.004, lerp(pool_y(z) - 0.05, BED_Y - 0.02, t), z) for z in slope_rows]
                                       for t in (0, 0.5, 1)], (1, 0, 0), slimy)
    silt_drift(on(POOL_NEAR - 1, "silt"), POOL_X, under_right, POOL_NEAR - SLOPE_M * 0.55, POOL_FAR + SLOPE_M * 0.55,
               lambda x, z: DEEP_Y + 0.02 + 0.03 * noise(x, 3, z, 0.8) + 0.03 * smoothstep(1.2, 0.0, min(x - POOL_X, EDGE_X - x)))

    # The rim: kerb stones on three sides, pale on top, green toward the water.
    def rim(z, along, across, length, wide, facing, top=BED_Y):
        """facing is the side of the water: +x along the dry way, and along z at the slopes. The foremost
        row stands up out of the paving, so that a foot in the dark finds it before the water."""
        part = on(z, "zone_6_slab")
        level = mottled(rng, 1.14, 0.08)
        out = rng.uniform(-0.004, 0.012)
        lift = rng.uniform(-0.002, 0.012)

        def place(a, b, c):
            return (across + facing * (b + out), c, z - a) if along == "z" else (across + a, c, z + facing * (b + out))
        stone(part, place, (0.004, length - 0.004), (-wide, 0.0), (BED_Y - 0.2, top + lift), level, 0.022)
        # Moss hangs over the edge in an uneven fringe. Where it is thin it lies inside the stone.
        seed = rng.uniform(0, 50)

        def fringe(u, v):
            a = u * (length - 0.03) + 0.015
            thick = smoothstep(-0.35, 0.4, noise(a, seed, 0.0, 1.6) + 0.5 * noise(a, seed, 3.0, 5.0))
            out, down = ((-0.02 - 0.07 * thick, 0.012 * (1 - thick) - 0.002), (-0.004, 0.012 * (1 - thick) - 0.007), (0.012 * thick - 0.004, 0.01),
                         (0.022 * thick - 0.012, 0.03 + 0.05 * thick), (0.014 * thick - 0.01, 0.04 + 0.17 * thick * (0.8 + 0.5 * noise(a, seed, 7.0, 9.0))))[v]
            k = (0.8 + 0.35 * noise(a, seed, v, 2.5)) * (1.0 if v < 3 else 0.8)
            return place(a, out, top + lift - down), (k, k, k * 0.9)
        columns, moss = steps(0, 1, 0.055 / length), []
        for v in range(5):
            moss.append([fringe(u, v) for u in columns])
        shades = [colour for row in moss for _, colour in row]
        points = [q for row in moss for q, _ in row]
        wide_n = len(columns)
        faces = [(r * wide_n + c, r * wide_n + c + 1, (r + 1) * wide_n + c + 1, (r + 1) * wide_n + c) for r in range(4) for c in range(wide_n - 1)]
        away = (facing, 1.0, 0.0) if along == "z" else (0.0, 1.0, facing)
        on(z, "moss").add(points, turned(points, faces, away), shades, True)
    for start, stop in zip(*(lambda c: (c, c[1:]))(pieces(-POOL_NEAR - 0.38, -POOL_FAR + 0.38, 0.75, 1.15, rng))):
        rim(-start, "z", POOL_X, stop - start, 0.4, 1)
    kerb_z, kerb_y = high("Props/PoolKerb")[2], high("Props/PoolKerb")[1]
    for z, facing, wide, top in ((POOL_NEAR, -1, kerb_z - POOL_NEAR, kerb_y - 0.006), (POOL_FAR, 1, 0.38, BED_Y)):
        for start, stop in zip(*(lambda c: (c, c[1:]))(pieces(POOL_X + 0.01, EDGE_X, 0.7, 1.2, rng))):
            rim(z, "x", start, stop - start, wide, facing, top)

    # Behind the gates.
    patch(on(GATES_Z - 1, "stone"), [[(x, y, GATES_Z) for x in steps(under_left, under_right, 0.6)]
                                     for y in (DEEP_Y - 0.05, -2.0, BED_Y)], (0, 0, -1), 0.6)
    silt_drift(on(GATES_Z - 1, "silt"), under_left, under_right, GATES_Z + 0.02, END_Z - 0.2,
               lambda x, z: DEEP_Y + 0.012 * noise(x, 3, z, 0.8) + 0.05 * smoothstep(0.5, 0.0, 3 - abs(x)), 0.5)

    # Mud in the corners and in the middle of the bed, never over the stones that she steps on.
    def mud(x, z):
        edge = smoothstep(0.55, 0.0, 3.0 - abs(x))
        clear = smoothstep(0.0, 0.7, z - POOL_NEAR if z > (POOL_NEAR + POOL_FAR) / 2 else POOL_FAR - z)
        return BED_Y - 0.03 + (0.026 * noise(x, 7, z, 0.75) + 0.055 * edge * (0.7 + 0.6 * noise(x, 8, z, 0.6))) * clear
    silt_drift(on(START_Z - 1, "silt"), under_left, under_right, START_Z, POOL_NEAR + 0.27, mud, 0.24)
    silt_drift(on(POOL_FAR - 1, "silt"), under_left, under_right, POOL_FAR - 0.4, GATES_Z, mud, 0.24)
    for _ in range(26):
        z = rng.choice((rng.uniform(POOL_NEAR + 0.6, START_Z), rng.uniform(GATES_Z + 0.2, POOL_FAR - 0.5)))
        x = rng.choice((-1, 1)) * rng.uniform(2.72, 2.94)
        rubble(on(z, "brick_wall"), x, BED_Y + 0.01, z, rng)
    bones(on(POOL_NEAR, "paint"), rng)


def bones(part, rng):
    """What the feeler of the pool leaves on the rim: the bones of fish."""
    for x, z, yaw, size in ((0.95, POOL_NEAR + 0.46, 0.4, 1.0), (1.45, POOL_NEAR + 0.5, 2.2, 0.7), (-0.6, POOL_NEAR + 0.44, 1.2, 0.8),
                            (2.2, POOL_FAR - 0.22, -0.5, 1.0), (0.2, POOL_FAR - 0.27, 0.9, 0.75)):
        f = Frame((x, BED_Y + 0.018, z), yaw)
        spine = [f(size * (t - 0.5) * 0.34, 0.008 + 0.006 * math.sin(3 * t), size * 0.03 * math.sin(4 * t)) for t in (0, 0.25, 0.5, 0.75, 1)]
        tube(part, spine, [0.005, 0.006, 0.006, 0.005, 0.003], 4, (0.9, 0.86, 0.74), False)
        for i in range(9):
            t = 0.08 + 0.09 * i
            long = size * 0.06 * math.sin(math.pi * (0.15 + 0.75 * t))
            for side in (-1, 1):
                foot = f(size * (t - 0.5) * 0.34, 0.01, size * 0.03 * math.sin(4 * t))
                beam(part, foot, f(size * (t - 0.42) * 0.34, 0.004, size * 0.03 * math.sin(4 * t) + side * long), 0.003, 0.003,
                     (0.85, 0.8, 0.68), ends=False)
        lathe(part, f.moved(-size * 0.2, 0.0, 0.0), [(0.022 * size, 0.0), (0.028 * size, 0.012), (0.012 * size, 0.026), (0, 0.028)], 6,
              (0.9, 0.86, 0.74), squash=(1.5, 0.9))


def drain(part_of, wall, a, b, radius, rng, reach=1.4):
    """The round mouth of a side drain with a grate, and the rust below it."""
    ring = circle_outline(a, b, radius, 16)
    part = part_of("brick_wall")
    loop = ring + ring[:1]
    patch(part, [[wall(p, q, out) for p, q in loop] for out in (0.0, -0.25, -0.5)],
          lambda p, c=wall(a, b, -0.25): sub(c, p), 0.6)
    flat(part_of("darkness"), [wall(p, q, -0.45) for p, q in ring], wall.normal)
    count = int(math.tau * (radius + 0.1) / 0.13)
    for i in range(count):
        t0, t1 = math.tau * i / count + 0.012, math.tau * (i + 1) / count - 0.012
        stone(part, lambda t, r, out: wall(a + r * math.cos(t), b + r * math.sin(t), out), (t0, t1), (radius - 0.01, radius + 0.2),
              (-0.1, 0.018), mottled(rng, 0.92, 0.16), 0.007)
    for k in range(1, 5):
        x = a - radius + 2 * radius * k / 5
        tall = math.sqrt(radius ** 2 - (x - a) ** 2)
        beam(part_of("rust"), wall(x, b - tall, -0.09), wall(x, b + tall, -0.09), 0.026, 0.026, (0.8, 0.7, 0.62), ends=False)
    beam(part_of("rust"), wall(a - radius, b, -0.075), wall(a + radius, b, -0.075), 0.03, 0.045, (0.8, 0.7, 0.62), ends=False)


def mooring_ring(part, wall, a, b, tone=(0.75, 0.66, 0.6)):
    """An iron ring that lies flat against the wall below its eye."""
    tube(part, [wall(a, b, -0.03), wall(a, b, 0.03)], 0.03, 8, tone)
    centre = b - 0.115
    loop = [wall(a + 0.115 * math.cos(t), centre + 0.115 * math.sin(t), 0.022) for t in steps(0, math.tau, math.tau / 14)]
    tube(part, loop, 0.012, 5, tone, False)


def build_channel_walls(batch, rng):
    """The brick wall below the far bank, without a step or a rung, the ashlar below the platform, and the
    walls behind the gates that stand on the far bank."""
    left, right = Wall("z", BANK_X, 1), Wall("z", EDGE_X, -1)
    drains_left, drains_right = [(-83.4, -0.6, 0.3)], [(-83.2, -0.5, 0.36), (-90.6, -0.62, 0.3)]
    rings_left = [(-79.6, -0.12), (-86.9, -0.1), (-90.6, -0.12)]
    rings_right = [(-79.2, 1.35), (-84.3, 1.35), (-89.6, 1.35), (-79.2, -0.3)]
    for a, b in rings_left:
        streak(left(a, b), 0.16, 0.9)
    for a, b in rings_right:
        streak(right(a, b), 0.16, 1.3)
    streak(right(-86.2, 1.95), 0.34, 2.6)
    stretches = [(ends, left) for ends in zip(*(lambda c: (c, c[1:]))(cuts_at_thirds(START_Z + 0.02, END_Z - UNDER)))]
    stretches += [(ends, right) for ends in zip(*(lambda c: (c, c[1:]))(cuts_at_thirds(START_Z + 0.02, END_Z - UNDER)))]
    for (z0, z1), this in stretches:
        middle = (z0 + z1) / 2

        def within(places, z0=z0, z1=z1):
            return [q for q in places if z1 < q[0] < z0]
        for wall, foot, top, drains, rings, material, owner in (
                (left, DEEP_Y - UNDER, BANK_Y - 0.2, drains_left, rings_left, "brick_wall", "Bank"),
                (right, DEEP_Y - UNDER, PLATFORM_Y - 0.26, drains_right, rings_right, "stone", "Platform")):
            if wall is not this:
                continue
            near = [(a, b - 1.2, b - 0.05) for a, b in within(rings)]
            if wall is right and z1 < -86.2 < z0:
                near.append((-86.2, -1.4, 1.75))
            holes = [circle_outline(a, b, r, 16) for a, b, r in within(drains)]
            brickwork(batch.part(f"{owner}_{third(middle)}", material), wall, [(z0, foot), (z0, top), (z1, top), (z1, foot)],
                      holes, 0.95, 0.6, [n for n in near if not any(abs(n[0] - a) < r + 0.6 and n[1] < b + r for a, b, r in within(drains))])
            for a, b, r in within(drains):
                drain(lambda m, o=owner, z=middle: batch.part(f"{o}_{third(z)}", m), wall, a, b, r, rng)
            for a, b in within(rings):
                mooring_ring(batch.part(f"{owner}_{third(middle)}", "rust"), wall, a, b)
    # The mouth of a pipe high in the wall of the platform, out of reach over the pool.
    part = batch.part("Platform_2", "rust")
    a, b = -86.2, 1.95
    tube(part, [right(a, b, -0.05), right(a, b, 0.035)], 0.25, 16, (0.62, 0.52, 0.46), smooth=False)
    for i in range(8):
        t = math.tau * (i + 0.5) / 8
        tube(part, [right(a + 0.215 * math.cos(t), b + 0.215 * math.sin(t), 0.02), right(a + 0.215 * math.cos(t), b + 0.215 * math.sin(t), 0.05)],
             0.016, 6, (0.7, 0.6, 0.52), smooth=False)
    flat(batch.part("Platform_2", "darkness"), [right(a + 0.16 * math.cos(t), b + 0.16 * math.sin(t), 0.038)
                                                for t in steps(0, math.tau, math.tau / 14)[:-1]], right.normal)

    for start, stop in ((START_Z + 0.02, CROSS_NEAR), (CROSS_FAR, high("Walls/WallBehindGatesNear")[2] - 0.03)):
        coping(lambda z: batch.part(f"Bank_{third(z)}", "zone_6_slab"), BANK_X, 1, BANK_Y, 0.62, 0.23, start, stop, rng, 1.9, 0.6)
    coping(lambda z: batch.part(f"Platform_{third(z)}", "zone_6_slab"), EDGE_X, -1, PLATFORM_Y, 0.95, 0.3,
           START_Z + 0.02, END_Z - 0.02, rng)

    for name in ("WallBehindGatesNear", "WallBehindGates", "WallBelowGangway"):
        start, stop = low("Walls/" + name), high("Walls/" + name)
        part, cap = batch.part("BehindGates", "brick_wall"), batch.part("BehindGates", "zone_6_slab")
        is_low = name == "WallBelowGangway"
        top = stop[1] - (0.0 if is_low else 0.1)
        far = END_Z - UNDER if name == "WallBehindGates" else start[2]
        sides = ["-x", "+x"] + ([] if is_low else ["+z", "-z"])
        foot = start[1] - (0.5 if not is_low else 0.4)
        if name == "WallBehindGates":
            spillway(lambda m: batch.part("BehindGates", m), (start[0], foot, far), (stop[0], top, stop[2]), random.Random(720))
        else:
            solid(part, (start[0], foot, far), (stop[0], top, stop[2]), sides, 0.95)
        if is_low:
            # The planks of the gangway lie on it.
            solid(part, start, (stop[0], top, stop[2]), ["+y"], 0.7)
            continue
        cuts = pieces(-stop[2] - 0.02, -far + 0.02, 0.8, 1.3, rng)
        for z0, z1 in zip(cuts, cuts[1:]):
            lift = rng.uniform(-0.006, 0.004)
            stone(cap, lambda a, b, c: (b, c, -a), (z0 + 0.004, z1 - 0.004), (start[0] - 0.03, stop[0] + 0.03), (top - 0.01, stop[1] + lift),
                  mottled(rng, 1.0, 0.12), 0.016, True)


def spillway(part_of, start, stop, rng):
    """The wall behind the gates with its barred opening at the height of the overflows: what stands
    behind closed gates runs through it to the far one."""
    bricks, slab = part_of("brick_wall"), part_of("zone_6_slab")
    z0, z1, lintel = SPILLWAY_Z - SPILLWAY_HALF, SPILLWAY_Z + SPILLWAY_HALF, 0.2
    solid(bricks, start, (stop[0], LIP_Y - 0.03, stop[2]), ["-x", "+x"], 0.95)
    solid(bricks, (start[0], LIP_Y - 0.03, start[2]), (stop[0], stop[1], z0), ["-x", "+x", "+z"], 0.95)
    solid(bricks, (start[0], LIP_Y - 0.03, z1), (stop[0], stop[1], stop[2]), ["-x", "+x", "-z", "+z"], 0.95)
    solid(bricks, (start[0], start[1], stop[2] - 0.001), (stop[0], LIP_Y, stop[2]), ["+z"], 0.95)
    if stop[1] - SPILLWAY_TOP_Y - lintel > 0.01:
        solid(bricks, (start[0], SPILLWAY_TOP_Y + lintel - 0.02, z0 - 0.02), (stop[0], stop[1], z1 + 0.02), ["-x", "+x"], 0.95)
    # One long stone carries the wall over the opening.
    stone(slab, lambda a, b, c: (a, b, c), (start[0] - 0.02, stop[0] + 0.02), (SPILLWAY_TOP_Y, min(SPILLWAY_TOP_Y + lintel, stop[1] + 0.02)),
          (z0 - 0.22, z1 + 0.22), mottled(rng, 0.96), 0.014, True)
    wall = Wall("z", stop[0], 1)
    lip(part_of, wall, SPILLWAY_Z, SPILLWAY_HALF, LIP_Y, stop[0] - start[0], rng, False)
    alongs = [z0 + 2 * SPILLWAY_HALF * k / 10 for k in range(1, 10)]
    bars(part_of("rust"), wall, alongs, LIP_Y - 0.02, [SPILLWAY_TOP_Y + 0.02] * 9, [(z0, z1, LIP_Y + 0.85)], rng, -0.2)


def build_far_bank(batch, rng):
    inner = BANK_X - 0.6
    walked = trodden([("x", LEFT_X, 1.3), ("z", START_Z, 0.7), ("z", END_Z, 1.6)], lambda z: -4.7)
    for z0, z1 in zip(*(lambda c: (c, c[1:]))(cuts_at_thirds(START_Z + 0.04, END_Z - UNDER))):
        name = f"Bank_{third((z0 + z1) / 2)}"
        paving(batch.part(name, "stone"), LEFT_X - UNDER, inner, z0, z1, BANK_Y, walked)

        def mud(x, z):
            away = min(x - LEFT_X, (START_Z - z) * 1.2, (z - END_Z) * 0.45)
            # Trodden down before the service door and on the way to it.
            path = smoothstep(0.9, 0.3, abs(z - SERVICE_Z))
            return BANK_Y - 0.035 + (0.032 * noise(x, 7, z, 0.6) + 0.06 * smoothstep(0.75, 0.0, away) * (0.75 + 0.5 * noise(x, 8, z, 0.7))) * (1 - 0.9 * path)
        silt_drift(batch.part(name, "silt"), LEFT_X - UNDER, inner, z0, z1, mud, 0.3)
    # Behind the walls at the gates the edge has no slabs.
    start = high("Walls/WallBehindGatesNear")[2] - 0.02
    paving(batch.part("Bank_3", "stone"), inner - 0.01, BANK_X + 0.01, start, END_Z - UNDER, BANK_Y, walked)
    doors = [((-80.3, -84.5)), (SERVICE_Z + 0.8, SERVICE_Z - 0.8), (KEEPER_HIGH[2] + 0.1, KEEPER_LOW[2] - 0.1)]
    for _ in range(26):
        z = rng.uniform(END_Z + 0.2, START_Z - 0.2)
        if not any(far < z < near for near, far in doors):
            rubble(batch.part(f"Bank_{third(z)}", "brick_wall"), LEFT_X + abs(rng.gauss(0.08, 0.14)), BANK_Y + 0.008, z, rng, rng.uniform(0.6, 1.1))


def build_way_up(batch, rng):
    """The iron ladder from the bed to the platform. Whoever comes out of the passage has to find it with her
    lamp: its rungs are worn bright, its rails rise above the edge and bend back to the platform, and before
    it lies a pale stone that boots have hollowed."""
    wall, half = Wall("z", EDGE_X, -1), (high("Props/WayUp/RailNear")[2] - low("Props/WayUp/RailFar")[2]) / 2 - 0.025
    back, top = high("Props/WayUp/RailNear")[0] - 0.025, high("Props/WayUp/RailNear")[1] - 0.025
    rust, bright, slab = (batch.part("Platform_1", m) for m in ("rust", "small_things_steel", "zone_6_slab"))
    out, bend = 0.1, (back - EDGE_X + 0.1) / 2
    for side in (-1, 1):
        z = WAY_UP_Z + side * half
        arc_ = [(EDGE_X - out + bend * (1 - math.cos(t)), top - bend + bend * math.sin(t), z) for t in steps(0, math.pi, math.pi / 8)]
        line = [(EDGE_X - out, y, z) for y in steps(BED_Y - 0.05, top - bend, 0.5)] + arc_[1:] + [(back, PLATFORM_Y - 0.02, z)]
        # The hands of many years have kept the bow bright.
        tones = [lerp(0.66, 0.95, smoothstep(PLATFORM_Y - 0.6, PLATFORM_Y + 0.5, y)) * rng.uniform(0.95, 1.05) for _, y, _ in line]
        tube(rust, line, 0.024, 8, [(k, k * 0.96, k * 0.9) for k in tones for _ in range(8)])
        lathe(rust, Frame((back, PLATFORM_Y, z)), [(0.055, 0.0), (0.053, 0.012), (0.03, 0.016), (0.028, 0.04)], 10, (0.7, 0.6, 0.54), False)
        # Clamps hold it to the wall.
        for y in steps(BED_Y + 0.45, PLATFORM_Y - 0.55, 1.2):
            beam(rust, (EDGE_X + 0.02, y, z), (EDGE_X - out, y, z), 0.05, 0.014, (0.66, 0.56, 0.5), up=(0, 0, 1.0))
            stone(rust, wall, (z - 0.055, z + 0.055), (y - 0.06, y + 0.06), (-0.02, 0.014), 0.62, 0.004)
    count = int((PLATFORM_Y - BED_Y) / 0.3)
    for i in range(count):
        y = BED_Y + 0.15 + 0.3 * i
        # Trodden thin in the middle.
        spots = [(-1.0, 0.016, 0.45), (-0.66, 0.0155, 0.65), (-0.4, 0.0145, 1.0), (0.4, 0.0145, 1.0), (0.66, 0.0155, 0.65), (1.0, 0.016, 0.45)]
        points = [(EDGE_X - out, y - 0.005 * (1 - abs(a)) + rng.uniform(-0.002, 0.002), WAY_UP_Z + a * half) for a, _, _ in spots]
        tube(bright, points, [r for _, r, _ in spots], 7, [(k, k * 0.97, k * 0.92) for _, _, k in spots for _ in range(7)])
    # The stone before the foot, 5 cm above the bed and hollow where one steps on it.
    z0, z1, x0, x1 = WAY_UP_Z - 0.62, WAY_UP_Z + 0.66, EDGE_X - 1.15, EDGE_X - 0.02
    middle = (EDGE_X - 0.42, WAY_UP_Z)
    rows = []
    for x in steps(x0, x1, 0.12):
        rows.append([])
        for z in steps(z0, z1, 0.12):
            hollow = smoothstep(0.55, 0.05, math.hypot(x - middle[0], (z - middle[1]) * 0.8))
            rows[-1].append((x, BED_Y + 0.05 - 0.03 * hollow + 0.004 * noise(x, 0, z, 2.0), z))

    def worn(p):
        k = 0.86 + 0.14 * smoothstep(0.75, 0.1, math.hypot(p[0] - middle[0], p[2] - middle[1])) + 0.1 * noise(p[0], 1, p[2], 1.7)
        return tuple(min(1.0, k * f) for f in (1.0, 0.99, 0.95))
    # Not through patch(), which darkens what the floods cover.
    points, width = [p for row in rows for p in row], len(rows[0])
    faces = [(r * width + c, r * width + c + 1, (r + 1) * width + c + 1, (r + 1) * width + c) for r in range(len(rows) - 1) for c in range(width - 1)]
    slab.add(points, turned(points, faces, (0, 1, 0)), [worn(p) for p in points], True)
    for a, b in (((x0, z0), (x1, z0)), ((x0, z1), (x1, z1)), ((x0, z0), (x0, z1))):
        line = [(lerp(a[0], b[0], t), lerp(a[1], b[1], t)) for t in steps(0, 1, 0.12)]
        middle_of = (sub((a[0] + b[0], 0, a[1] + b[1]), (x0 + x1, 0, z0 + z1)))
        patch(slab, [[(x, BED_Y + 0.05 + 0.004 * noise(x, 0, z, 2.0), z) for x, z in line], [(x, BED_Y - 0.05, z) for x, z in line]], middle_of, 1.0)


def build_platform(batch, rng):
    inner = EDGE_X + 0.94
    walked = trodden([("x", RIGHT_X, 1.1), ("z", START_Z, 0.8), ("z", END_Z, 1.2)],
                     lambda z: lerp(4.4, 5.6, smoothstep(-79.0, -84.0, z)), 1.0)
    for z0, z1 in zip(*(lambda c: (c, c[1:]))(cuts_at_thirds(START_Z + 0.04, END_Z - UNDER))):
        paving(batch.part(f"Platform_{third((z0 + z1) / 2)}", "stone"), inner, RIGHT_X + UNDER, z0, z1, PLATFORM_Y, walked)
    # Iron cramps hold the big slabs of the edge to those behind them.
    for z in steps(START_Z - 1.4, END_Z + 1.3, 3.2):
        f = Frame((inner - 0.02, PLATFORM_Y + 0.001, z + rng.uniform(-0.2, 0.2)), rng.uniform(-0.05, 0.05))
        part = batch.part(f"Platform_{third(z)}", "rust")
        box(part, f, (0, 0.002, 0), (0.2, 0.01, 0.026), (0.5, 0.43, 0.38), hide=("-y",))
        for x in (-0.1, 0.1):
            box(part, f, (x, 0.002, 0), (0.026, 0.011, 0.055), (0.5, 0.43, 0.38), hide=("-y",))
    # A lid of ribbed iron over a shaft, in a frame of stone level with the paving, and gutter grates
    # along the wall.
    part, f = batch.part("Platform_2", "rust"), Frame((8.3, PLATFORM_Y, -88.1), 0.0)
    kerb = batch.part("Platform_2", "zone_6_slab")
    for (a0, a1), (c0, c1) in (((-0.72, 0.72), (-0.6, -0.42)), ((-0.72, 0.72), (0.42, 0.6)), ((-0.72, -0.53), (-0.42, 0.42)), ((0.53, 0.72), (-0.42, 0.42))):
        stone(kerb, lambda a, b, c: f(a, c, b), (a0 + 0.003, a1 - 0.003), (c0 + 0.003, c1 - 0.003),
              (-0.02, 0.014 + rng.uniform(-0.002, 0.003)), mottled(rng, 1.05, 0.06), 0.01)
    flat(batch.part("Platform_2", "darkness"), [f(sx * 0.54, 0.006, sz * 0.43) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))], (0, 1, 0))
    for side in (-1, 1):
        # Two leaves with a rib every hand's breadth, and a ring sunk into each.
        box(part, f, (side * 0.26, 0.008, 0), (0.5, 0.01, 0.8), (0.42, 0.36, 0.32), 0.002, hide=("-y",))
        for i in range(8):
            box(part, f, (side * 0.26, 0.014, (i - 3.5) * 0.096), (0.44, 0.007, 0.03), (0.86, 0.8, 0.74), 0.003, hide=("-y",))
        ring = [f(side * 0.42 + 0.035 * math.cos(t), 0.02, 0.035 * math.sin(t)) for t in steps(0, math.tau, math.tau / 10)]
        tube(part, ring, 0.006, 4, (0.8, 0.72, 0.65), False)
    for z in (-79.4, -83.6, -93.4, -98.2):
        part, f = batch.part(f"Platform_{third(z)}", "rust"), Frame((9.55, PLATFORM_Y + 0.004, z), 0.0)
        flat(batch.part(f"Platform_{third(z)}", "darkness"), [f(sx * 0.16, 0.006, sz * 0.24) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))], (0, 1, 0))
        for k in range(8):
            box(part, f, (0, 0.012, (k - 3.5) * 0.066), (0.34, 0.012, 0.026), (0.66, 0.56, 0.5), hide=("-y",))
        for x in (-0.17, 0.17):
            box(part, f, (x, 0.012, 0), (0.03, 0.014, 0.52), (0.6, 0.5, 0.44), hide=("-y",))


def niche(part_of, wall, a, sill, filling, rng):
    """A blind arch: its hole is cut by the wall, this adds the sides, the ring, the sill and what
    closes it."""
    bricks = part_of("brick_wall")
    depth = ARCH_DEPTH[filling]
    path = arch_outline(a, sill, SPRING_Y, ARCH_R)
    middle = wall(a, (sill + SPRING_Y) / 2 + 0.6, -depth / 2)
    patch(bricks, [[wall(p, q, out) for p, q in path] for out in (0.0, -depth / 2, -depth)], lambda p: sub(middle, p), 0.72)
    ring_of_bricks(bricks, wall, a, rng)
    slab = part_of("zone_6_slab")
    stone(slab, wall, (a - ARCH_R - 0.12, a + 0.02 + rng.uniform(-0.3, 0.3)), (sill - 0.15, sill), (-depth - 0.02, 0.045), mottled(rng, 1.0), 0.014)
    stone(slab, wall, (a - 0.35, a + ARCH_R + 0.12), (sill - 0.148, sill - 0.003), (-depth - 0.02, 0.041), mottled(rng, 0.95), 0.014)

    if filling in ("blind", "patched", "alcove"):
        def old(p):
            k = 0.70 + 0.16 * noise(*p, 0.5) + 0.12 * noise(*p, 1.7)
            hue = (1.0, 1.0, 1.0) if filling != "patched" else (0.92, 1.0, 1.04)
            return tuple(c * k * h for c, h in zip(weather(p), hue))
        rows = [[wall(x, y, -depth + 0.012 * noise(x, y, wall.place, 1.3)) for x in steps(a - ARCH_R - 0.02, a + ARCH_R + 0.02, 0.38)]
                for y in heights(sill - 0.02, SPRING_Y, 0.45)]
        patch(bricks, rows, wall.normal, old)
        fan = [[wall(a + r * (ARCH_R + 0.02) * math.cos(t), SPRING_Y + r * (ARCH_R + 0.02) * math.sin(t), -depth) for t in steps(0, math.pi, 0.3)]
               for r in (1.0, 0.55, 0.0)]
        patch(bricks, fan, wall.normal, old)
        if filling == "patched":
            # The masons of long ago ran out of bricks and went on with whatever they had.
            for _ in range(16):
                x, y = a + rng.uniform(-1.1, 1.1), sill + rng.uniform(0.2, 2.2)
                wide, tall = rng.uniform(0.12, 0.3), rng.uniform(0.07, 0.17)
                stone(slab, wall, (x - wide / 2, x + wide / 2), (y, y + tall), (-depth - 0.05, -depth + rng.uniform(0.01, 0.04)), mottled(rng, 0.7, 0.2), 0.016)
        return
    outline = arch_outline(a, sill - 0.02, SPRING_Y, ARCH_R + 0.02)
    flat(part_of("darkness"), [wall(p, q, -depth + 0.02) for p, q in outline], wall.normal)
    if filling == "grate":
        rust, tone = part_of("rust"), (0.72, 0.6, 0.52)
        for k in range(1, 12):
            x = a - ARCH_R + 2 * ARCH_R * k / 12
            top = SPRING_Y + math.sqrt(ARCH_R ** 2 - (x - a) ** 2)
            bent = rng.uniform(-0.04, 0.04) if k in (3, 7, 8) else 0.0
            tube(rust, [wall(x, sill, -0.13), wall(x + bent, (sill + top) / 2, -0.13 + abs(bent)), wall(x, top, -0.13)], 0.016, 5, tone, False)
        for y in (sill + 0.25, (sill + SPRING_Y) / 2, SPRING_Y):
            beam(rust, wall(a - ARCH_R, y, -0.105), wall(a + ARCH_R, y, -0.105), 0.022, 0.06, tone, ends=False)
    else:
        wood, y = part_of("wood_dark"), sill + 0.03
        while y < SPRING_Y + 0.75:
            tall = rng.uniform(0.17, 0.26)
            half = ARCH_R + 0.04 if y + tall < SPRING_Y else math.sqrt(max(0.05, (ARCH_R + 0.03) ** 2 - (y + tall - SPRING_Y) ** 2))
            if rng.random() > 0.14:
                tilt = rng.uniform(-0.02, 0.02)
                beam(wood, wall(a - half, y + tall / 2 - tilt, -0.1), wall(a + half, y + tall / 2 + tilt, -0.1), 0.03, tall,
                     tint(rng, (0.62, 0.55, 0.48), 0.16), 0.006)
            y += tall + rng.uniform(0.01, 0.05)
        for x in (-0.75, 0.7):
            beam(wood, wall(a + x, sill, -0.066), wall(a + x + 0.05, SPRING_Y + 0.7, -0.066), 0.035, 0.12, (0.5, 0.44, 0.38), 0.006)


def lip(part_of, wall, a, half, y, depth, rng, back_falls=True):
    """The sill of an overflow: four slabs through the whole wall, worn hollow by the water, with
    moss hanging from their edge. Without back_falls both edges look alike."""
    slab, moss = part_of("zone_6_slab"), part_of("moss")
    ends = [a - half - 0.1 + (2 * half + 0.2) * k / 4 + (rng.uniform(-0.06, 0.06) if 0 < k < 4 else 0) for k in range(5)]
    front = [(0.0, 0.17), (0.038, 0.16), (0.046, 0.07), (0.03, 0.022), (-0.03, 0.004)]
    back = [(-depth + 0.03, 0.02), (-depth, 0.06), (-depth - 0.05, 0.16)] if back_falls else [(-depth - o, d) for o, d in reversed(front)]
    profile = front + [(-depth * 0.5, 0.0)] + back

    def top_at(x):
        return y - 0.02 * max(0.0, 1 - ((x - a) / half) ** 2) + 0.004 * noise(x, y, 2, 2.3)
    for start, stop in zip(ends, ends[1:]):
        level = mottled(rng, 0.8, 0.12)
        stations = [start, start + 0.012] + steps(start + 0.012, stop - 0.012, 0.16)[1:-1] + [stop - 0.012, stop]
        rows = []
        for k, x in enumerate(stations):
            sunk = 0.014 if k in (0, len(stations) - 1) else 0.0
            rows.append([wall(x, top_at(x) - down - sunk, out) for out, down in profile])
        middle = wall((start + stop) / 2, y - 0.12, -depth / 2)
        # Dark and green where the water always runs.
        patch(slab, rows, lambda p, m=middle: sub(p, m), lambda p, k=level: tuple(c * f * g for c, f, g in zip(weather(p), k, (0.78, 0.86, 0.68))))
    seed = rng.uniform(0, 50)
    for sign, foot in ((1, 0.0),) if back_falls else ((1, 0.0), (-1, -depth)):
        rows, shades = [[] for _ in range(5)], [[] for _ in range(5)]
        for x in steps(a - half, a + half, 0.05):
            thick = smoothstep(-0.4, 0.35, noise(x, seed, 0.0, 1.4) + 0.5 * noise(x, seed, 3.0, 5.0))
            long = 0.05 + 0.3 * thick * (0.75 + 0.6 * noise(x, seed, 7.0, 8.0))
            for v, (out, down) in enumerate(((-0.12, -0.006 + 0.012 * (1 - thick)), (0.02, 0.006), (0.047 + 0.012 * thick, 0.05), (0.036 + 0.012 * thick, long * 0.6), (0.004, long))):
                k = (0.75 + 0.35 * noise(x, seed, v, 2.5)) * (1.0 if v < 3 else 0.8)
                rows[v].append(wall(x, top_at(x) - down, foot + sign * out))
                shades[v].append((k, k, k * 0.9))
        points, flat_shades, wide = [q for row in rows for q in row], [c for row in shades for c in row], len(rows[0])
        faces = [(r * wide + c, r * wide + c + 1, (r + 1) * wide + c + 1, (r + 1) * wide + c) for r in range(4) for c in range(wide - 1)]
        moss.add(points, turned(points, faces, add(mul(wall.normal, sign), (0, 1, 0))), flat_shades, True)


def bars(part, wall, alongs, foot, tops, beams, rng, out=-0.13):
    """Upright bars, some of them bent, and the flat irons that hold them: (from, to, height)."""
    tone = (0.72, 0.6, 0.52)
    for k, (x, top) in enumerate(zip(alongs, tops)):
        bent = rng.uniform(-0.04, 0.04) if k % 4 == 2 else 0.0
        tube(part, [wall(x, foot, out), wall(x + bent, (foot + top) / 2, out + abs(bent)), wall(x, top, out)], 0.017, 5, tone, False)
    for start, stop, y in beams:
        beam(part, wall(start, y, out + 0.025), wall(stop, y, out + 0.025), 0.022, 0.06, tone, ends=False)


def overflow(part_of, wall, a, sill, rng):
    """An arch of the old overflow that is still open. When a surge stands above its lip, the water
    runs through the bars and down a drain into the dark."""
    bricks, stones = part_of("brick_wall"), part_of("stone")
    middle = wall(a, (sill + SPRING_Y) / 2 + 0.6, -DRAIN_DEPTH / 2)

    def fading(p):
        """The light ends a little behind the wall."""
        deep = abs((p[0] if wall.axis == "z" else p[2]) - wall.place)
        k = 0.74 * smoothstep(DRAIN_DEPTH - 0.1, 0.35, deep)
        return tuple(c * k * f for c, f in zip(weather(p), (0.95, 1.0, 0.9)))
    path = arch_outline(a, sill - 0.03, SPRING_Y, ARCH_R)
    patch(bricks, [[wall(p, q, out) for p, q in path] for out in (0.0, -LIP_DEPTH / 2, -LIP_DEPTH - 0.02)], lambda p: sub(middle, p), fading)
    foot = sill - DRAIN_FALL * (DRAIN_DEPTH - LIP_DEPTH) - 0.1
    inner = arch_outline(a, foot, SPRING_Y, ARCH_R)
    patch(bricks, [[wall(p, q, -d) for p, q in inner] for d in steps(LIP_DEPTH, DRAIN_DEPTH, 0.3)], lambda p: sub(middle, p), fading)
    # The drain begins under the edge of the lip.
    chute = [[wall(x, sill - 0.05 - DRAIN_FALL * (d - LIP_DEPTH), -d) for x in steps(a - ARCH_R - 0.03, a + ARCH_R + 0.03, 0.3)]
             for d in steps(LIP_DEPTH - 0.04, DRAIN_DEPTH, 0.24)]
    patch(stones, chute, (0, 1, 0), lambda p: tuple(c * f for c, f in zip(fading(p), (0.7, 0.8, 0.55))))
    flat(part_of("darkness"), [wall(p, q, -DRAIN_DEPTH + 0.02) for p, q in arch_outline(a, foot, SPRING_Y, ARCH_R + 0.02)], wall.normal)
    lip(part_of, wall, a, ARCH_R, sill, LIP_DEPTH, rng)
    alongs = [a - ARCH_R + 2 * ARCH_R * k / 12 for k in range(1, 12)]
    bars(part_of("rust"), wall, alongs, sill - 0.02, [SPRING_Y + math.sqrt(ARCH_R ** 2 - (x - a) ** 2) for x in alongs],
         [(a - ARCH_R, a + ARCH_R, y) for y in (sill + 0.85, (sill + SPRING_Y) / 2 + 0.55, SPRING_Y)], rng)
    # What the last surges have left at the bars.
    for _ in range(9):
        x, long = a + rng.gauss(0, 0.55), rng.uniform(0.2, 0.55)
        lean, up = rng.uniform(-0.8, 0.8), sill + rng.uniform(0.02, 0.2)
        if abs(x - a) + long < ARCH_R:
            tube(part_of("rope"), [wall(x, up, -0.09), wall(x + long * 0.5, up + 0.05 * lean, -0.085), wall(x + long, up + 0.12 * lean, -0.1)],
                 rng.uniform(0.004, 0.009), 4, tint(rng, (0.42, 0.35, 0.24), 0.2), False)


def ring_of_bricks(bricks, wall, a, rng):
    count = 41
    for i in range(count):
        t0, t1 = math.pi * i / count + 0.003, math.pi * (i + 1) / count - 0.003
        slip = rng.uniform(-0.006, 0.006)
        stone(bricks, lambda t, r, out: wall(a + r * math.cos(t), SPRING_Y + r * math.sin(t), out), (t0, t1),
              (ARCH_R - 0.012 + slip, ARCH_R + RING + slip), (-0.08, 0.032 + rng.uniform(-0.008, 0.008)), mottled(rng, 0.92, 0.2), 0.006)


def shaft(part_of, wall, a, foot, rng, half=SHAFT_HALF, top=GIRDER_Y):
    """A buttress. Up to above people's heads it barely stands out; from there stones carry a deeper
    one that takes the end of a girder."""
    bricks, slab = part_of("brick_wall"), part_of("zone_6_slab")
    lower = half + 0.05
    for s0, s1, facing in ((-1, 1, wall.normal), (-1, -1, None), (1, 1, None)):
        if facing:
            rows = [[wall(a + s * lower, y, 0.036) for s in (-1, -0.3, 0.3, 1)] for y in heights(foot - UNDER, SHAFT_FOOT_Y + 0.03, 0.5)]
        else:
            rows = [[wall(a + s0 * lower, y, out) for out in (-0.04, 0.036)] for y in heights(foot - UNDER, SHAFT_FOOT_Y + 0.03, 0.5)]
            facing = sub(wall(a + s0, 1.0), wall(a, 1.0))
        patch(bricks, rows, facing, 1.0)
    for k, (wide, out) in enumerate(((half - 0.09, 0.11), (half - 0.02, 0.21), (half + 0.05, SHAFT_OUT + 0.05))):
        y = SHAFT_FOOT_Y + 0.12 * k
        stone(slab, wall, (a - wide, a + wide), (y, y + 0.12), (-0.05, out), mottled(rng, 0.95), 0.02)
    foot = SHAFT_FOOT_Y + 0.35
    for s0, facing in ((None, wall.normal), (-1, None), (1, None)):
        if facing:
            rows = [[wall(a + s * half, y, SHAFT_OUT) for s in (-1, 0, 1)] for y in heights(foot, top - 0.16, 0.5)]
        else:
            rows = [[wall(a + s0 * half, y, out) for out in (-0.04, SHAFT_OUT / 2, SHAFT_OUT)] for y in heights(foot, top - 0.16, 0.5)]
            facing = sub(wall(a + s0, 1.0), wall(a, 1.0))
        patch(bricks, rows, facing, 0.96)
    stone(slab, wall, (a - half - 0.07, a + half + 0.07), (top - 0.18, top + 0.02), (-0.05, SHAFT_OUT + 0.09), mottled(rng, 0.95), 0.02)


def build_side_walls(batch, rng):
    for wall, name, foot, sill, fillings in ((Wall("z", RIGHT_X, -1), "PlatformWall", PLATFORM_Y, SILL_PLATFORM, PLATFORM_ARCHES),):
        middles = [NEAR_Z - BAY * (i + 0.5) for i in range(BAYS)]
        sills = [sill] * len(fillings)
        for i, z in enumerate(middles):
            if fillings[i] == "grate":
                for off in (-0.7, 0.45):
                    streak(wall(z + off, sill - 0.1), 0.2, 1.5)
            if i:
                streak(wall(z + BAY / 2 + 0.28, GIRDER_Y - 0.25), 0.22, 2.0)
        for i in range(0, BAYS, BAYS // THIRDS):
            z0 = NEAR_Z - BAY * i + (UNDER if i == 0 else 0)
            z1 = NEAR_Z - BAY * (i + BAYS // THIRDS) - (UNDER if i + BAYS // THIRDS == BAYS else 0)

            def part_of(material, n=i // (BAYS // THIRDS) + 1):
                return batch.part(f"{name}_{n}", material)
            mine = range(i, i + BAYS // THIRDS)
            near = [(middles[k] + off, sill - 1.7, sill - 0.2) for k in mine if fillings[k] == "grate" for off in (-0.7, 0.45)]
            brickwork(part_of("brick_wall"), wall, [(z0, foot - UNDER), (z0, CEILING_Y - 0.02), (z1, CEILING_Y - 0.02), (z1, foot - UNDER)],
                      [arch_outline(middles[k], sills[k], SPRING_Y, ARCH_R) for k in mine], 1.0, 0.55, [n for n in near if n[1] > foot])
            for k in mine:
                niche(part_of, wall, middles[k], sills[k], fillings[k], rng)
                # The stones from which the arches spring.
                for side in (-1, 1):
                    start = middles[k] + side * (ARCH_R + 0.005)
                    stop = middles[k] + side * (BAY / 2 - SHAFT_HALF - (0.0 if 0 < k + (side < 0) < BAYS else -0.3))
                    stone(part_of("zone_6_slab"), wall, tuple(sorted((start, stop))), (SPRING_Y - 0.17, SPRING_Y), (-0.06, 0.05), mottled(rng, 0.98), 0.014)
                if k:
                    shaft(part_of, wall, NEAR_Z - BAY * k, foot, rng)


def build_overflow_corner(batch, rng):
    """The wall of the bank between the hut of the keeper and the end wall, with the arch of the old overflow."""
    wall, z0, z1 = Wall("z", LEFT_X, 1), KEEPER_LOW[2] + UNDER, END_Z - UNDER
    a, sill = OVERFLOW[2], LIP_Y

    def part_of(material):
        return batch.part("BankWall_3", material)
    near = [(a + off, sill - 1.9, sill - 0.1) for off in (-1.2, -0.6, 0.0, 0.6, 1.2)]
    brickwork(part_of("brick_wall"), wall, [(z0, BANK_Y - UNDER), (z0, CEILING_Y - 0.02), (z1, CEILING_Y - 0.02), (z1, BANK_Y - UNDER)],
              [arch_outline(a, sill, SPRING_Y, ARCH_R)], 1.0, 0.55, near)
    ring_of_bricks(part_of("brick_wall"), wall, a, rng)
    overflow(part_of, wall, a, sill, random.Random(700 + round(-a)))
    ends = [z1, a - ARCH_R, a + ARCH_R, z0 - UNDER]
    for start, stop in ((ends[0], ends[1]), (ends[2], ends[3])):
        band(lambda at: part_of("zone_6_slab"), wall, start, stop, 2.62, 2.84, 0.06, rng)
        stone(part_of("zone_6_slab"), wall, (start, stop), (SPRING_Y - 0.17, SPRING_Y), (-0.06, 0.05), mottled(rng, 0.98), 0.014)


def build_near_wall(batch, rng):
    """The wall with the passage from zone 5 and the doorway of the stairs."""
    wall = Wall("x", NEAR_Z, -1)

    def part_of(material):
        return batch.part("NearWall", material)
    left, right, top = PASSAGE
    door_left, door_right, door_top = DOOR
    bottom, lid = BED_Y - UNDER, CEILING_Y - 0.02
    niches = [(7.45, SILL_PLATFORM, "blind")]
    outline = [(LEFT_X - UNDER, BANK_Y - UNDER), (BANK_X, BANK_Y - UNDER), (BANK_X - 0.02, bottom), (left, bottom), (left, top), (right, top),
               (right, bottom), (EDGE_X + 0.02, bottom), (EDGE_X, PLATFORM_Y - UNDER), (door_left, PLATFORM_Y - UNDER), (door_left, door_top),
               (door_right, door_top), (door_right, PLATFORM_Y - UNDER), (RIGHT_X + UNDER, PLATFORM_Y - UNDER), (RIGHT_X + UNDER, lid),
               (VAULT_HIGH[0], lid), (VAULT_HIGH[0], VAULT_LOW[1] + 0.3), (LEFT_X - UNDER, VAULT_LOW[1] + 0.3)]
    for x in (-1.35, 1.05):
        streak(wall(x, top + 0.02), 0.24, 1.2)
    brickwork(part_of("brick_wall"), wall, outline, [arch_outline(a, sill, SPRING_Y, ARCH_R) for a, sill, _ in niches], 1.0, 0.5)
    for a, sill, filling in niches:
        niche(part_of, wall, a, sill, filling, rng)
        for side in (-1, 1):
            stone(part_of("zone_6_slab"), wall, tuple(sorted((a + side * (ARCH_R + 0.005), a + side * (ARCH_R + 0.62)))),
                  (SPRING_Y - 0.17, SPRING_Y), (-0.06, 0.05), mottled(rng, 0.98), 0.014)
    band(lambda a: part_of("zone_6_slab"), wall, LEFT_X, EDGE_X - 0.02, 2.62, 2.84, 0.06, rng)
    # The passage: a cracked lintel, and the arch that carries the wall over it.
    slab, bricks = part_of("zone_6_slab"), part_of("brick_wall")
    stone(slab, wall, (left - 0.42, -0.21), (top - 0.004, top + 0.33), (-0.5, 0.045), mottled(rng, 1.0), 0.018)
    stone(slab, wall, (-0.2, right + 0.42), (top - 0.012, top + 0.33), (-0.5, 0.035), mottled(rng, 0.96), 0.018)
    chord, rise = 1.95, 0.42
    radius = (chord ** 2 + rise ** 2) / (2 * rise)
    centre, reach = top + 0.34 + rise - radius, math.asin(chord / radius)
    count = 50
    for i in range(count):
        t0 = math.pi / 2 - reach + 2 * reach * i / count + 0.0012
        t1 = math.pi / 2 - reach + 2 * reach * (i + 1) / count - 0.0012
        stone(bricks, lambda t, r, out: wall(r * math.cos(t), centre + r * math.sin(t), out), (t0, t1), (radius, radius + 0.13),
              (-0.06, 0.015 + rng.uniform(-0.008, 0.008)), mottled(rng, 0.95, 0.2), 0.005)
    quoins(slab, wall, [(left, -1), (right, 1)], BED_Y - UNDER, top, rng, 0.02)
    # The doorway of the stairs.
    stone(slab, wall, (door_left - 0.3, door_right + 0.42), (door_top - 0.004, door_top + 0.34), (-0.5, 0.05), mottled(rng, 1.02), 0.02)
    stone(slab, wall, ((door_left + door_right) / 2 - 0.2, (door_left + door_right) / 2 + 0.2), (door_top + 0.02, door_top + 0.42), (-0.3, 0.09),
          mottled(rng, 0.95), 0.02)
    quoins(slab, wall, [(door_right, 1)], PLATFORM_Y - UNDER, door_top, rng, 0.035)
    quoins(slab, wall, [(door_left, -1)], PLATFORM_Y - UNDER, door_top, rng, 0.035, (0.29, 0.29))


def build_end_wall(batch, rng):
    """The wall behind the gates with the great mouth of the canal. The Masons have closed it with
    their pale new bricks, and their dam stands before them."""
    wall = Wall("x", END_Z, 1)

    def part_of(material):
        return batch.part("EndWall", material)
    head = arch_outline(0, MOUTH_SPRING_Y, MOUTH_SPRING_Y, MOUTH_R)
    lid, niches = CEILING_Y - 0.02, [(-6.9, SILL_BANK, "patched")]
    outline = [(LEFT_X - UNDER, BANK_Y - UNDER), (-MOUTH_R, BANK_Y - UNDER), *head[::-1], (MOUTH_R, PLATFORM_Y - UNDER),
               (RIGHT_X + UNDER, PLATFORM_Y - UNDER), (RIGHT_X + UNDER, lid), (LEFT_X - UNDER, lid)]
    clean = [q for i, q in enumerate(outline) if math.dist(q, outline[i - 1]) > 1e-4]
    brickwork(part_of("brick_wall"), wall, clean, [arch_outline(a, sill, SPRING_Y, ARCH_R) for a, sill, _ in niches])
    for a, sill, filling in niches:
        niche(part_of, wall, a, sill, filling, rng)
        for side in (-1, 1):
            stone(part_of("zone_6_slab"), wall, tuple(sorted((a + side * (ARCH_R + 0.005), a + side * (ARCH_R + 0.6)))),
                  (SPRING_Y - 0.17, SPRING_Y), (-0.06, 0.05), mottled(rng, 0.98), 0.014)
    band(lambda a: part_of("zone_6_slab"), wall, LEFT_X, -3.45, 2.62, 2.84, 0.06, rng)
    slab = part_of("zone_6_slab")
    count = 17
    for i in range(count):
        t0, t1 = math.pi * i / count + 0.0015, math.pi * (i + 1) / count - 0.0015
        key = i == count // 2
        stone(slab, lambda t, r, out: wall(r * math.cos(t), MOUTH_SPRING_Y + r * math.sin(t), out), (t0, t1),
              (MOUTH_R - 0.03, MOUTH_R + MOUTH_RING + (0.16 if key else rng.uniform(-0.02, 0.02))), (-0.45, 0.13 if key else 0.06 + rng.uniform(-0.01, 0.01)),
              mottled(rng, 1.0, 0.14), 0.02)
    quoins(slab, wall, [(-MOUTH_R, -1), (MOUTH_R, 1)], DEEP_Y - UNDER, MOUTH_SPRING_Y, rng, 0.02, (0.52, 0.4))
    inner = arch_outline(0, DEEP_Y - UNDER, MOUTH_SPRING_Y, MOUTH_R + 0.02)

    def seeping(p):
        """Fresh bricks, dark where the water comes through from behind."""
        wet = smoothstep(0.05, 0.4, noise(p[0], p[1] * 0.35, 5, 0.8) + 0.25 * smoothstep(5.5, 3.0, p[1]))
        k = (0.92 + 0.1 * noise(*p, 1.4)) * (1 - 0.45 * wet)
        return k * (1 - 0.06 * wet), k, k * (1 - 0.05 * wet)
    rows = [q for q in ((x, y) for x in steps(-MOUTH_R, MOUTH_R, 0.4) for y in steps(DEEP_Y, MOUTH_SPRING_Y + MOUTH_R, 0.4))
            if inside(inner, *q) and min(math.dist(q, r) for r in inner) > 0.12]
    points, triangles = triangulate(inner, [], rows)
    at = [wall(a, b, -0.13 + 0.014 * noise(a, b, 9, 0.9)) for a, b in points]
    bricks = part_of("brick_fresh")
    bricks.add(at, turned(at, triangles, wall.normal), dyed(at, seeping), True)


def girders():
    """The girders along the hall: z, and whether it is a main one with a buttress at both ends."""
    return [(NEAR_Z - BAY / 2 * i, i % 2 == 0) for i in range(2 * BAYS + 1)]


def build_ceiling(batch, vaults, rng):
    """Flat brick vaults between iron girders that lie across the hall, with tie rods between them."""
    lines = girders()

    def leak(x, z):
        return max(0.0, noise(x, 6, z, 0.35) - 0.12) * 1.6

    for i, ((z0, main0), (z1, main1)) in enumerate(zip(lines, lines[1:])):
        start, stop = z0 - (MAIN_HALF if main0 else SMALL_HALF) * 0.55, z1 + (MAIN_HALF if main1 else SMALL_HALF) * 0.55
        profile = arc(start - stop, VAULT_CROWN_Y - VAULT_SPRING_Y, 7)

        def colour(p, a=start, b=stop):
            foot = smoothstep(0.3, 0.0, min(a - p[2], p[2] - b))
            wet = min(1.0, leak(p[0], p[2]))
            k = (0.98 + 0.14 * noise(p[0], 9, p[2], 0.8)) * (1 - 0.4 * foot) * (1 + 0.35 * wet)
            soot = smoothstep(1.7, 0.2, math.hypot(p[0] - PIPE_X, p[2] - PIPE_Z))
            k *= 1 - 0.6 * soot
            rusty = foot * smoothstep(-0.1, 0.5, noise(p[0], 5, p[2], 0.9))
            return k, k * (1 - 0.22 * rusty), k * (1 - 0.4 * rusty)
        for n, (x0, x1) in enumerate(((LEFT_X - UNDER, BANK_X), (BANK_X, EDGE_X), (EDGE_X, RIGHT_X + UNDER))):
            # Over the entry basin the wall goes up to the ceiling.
            if z1 > VAULT_LOW[2] and n < 2:
                continue
            columns = steps(x0, x1, 0.75)
            sag = 0.012 * noise(i, 0, 0, 3.7)
            rows = [[(x, VAULT_SPRING_Y + up - abs(sag) * smoothstep(0, 1, up), start - across) for x in columns] for across, up, _ in profile]
            metres = [[(x, along + 0.375 * i) for x in columns] for _, _, along in profile]
            vaults.add(f"Ceiling_{third((z0 + z1) / 2)}_{'LMR'[n]}", rows, metres, (0, -1, 0), colour)
        rods = batch.part(f"Girders_{third((z0 + z1) / 2)}", "rust")
        for x in (-7.8, -4.3, -0.9, 2.2, 5.9, 8.4) if z1 < VAULT_LOW[2] else (5.9, 8.4):
            tube(rods, [(x, VAULT_SPRING_Y + 0.055, z0), (x, VAULT_SPRING_Y + 0.05, z1)], 0.013, 4, (0.62, 0.5, 0.44), False)
        # Lime that the water has washed out of the joints.
        salts = batch.part(f"Girders_{third((z0 + z1) / 2)}", "paint")
        for _ in range(9):
            x, share = rng.uniform(LEFT_X + 0.3, RIGHT_X - 0.3), rng.uniform(0.1, 0.9)
            if leak(x, lerp(start, stop, share)) < 0.1 or x < EDGE_X and z1 > VAULT_LOW[2]:
                continue
            across, up, _ = profile[round(share * (len(profile) - 1))]
            long = rng.uniform(0.04, 0.16)
            root = (x, VAULT_SPRING_Y + up + 0.01, start - across)
            tube(salts, [root, (x, root[1] - long * 0.4, root[2]), (x, max(root[1] - long, GIRDER_Y + 0.01), root[2])],
                 [0.014, 0.007, 0.002], 5, (0.8, 0.76, 0.66), False)
    for z, is_main in lines:
        part = batch.part(f"Girders_{third(z)}", "rust")
        half, y = (MAIN_HALF, GIRDER_Y) if is_main else (SMALL_HALF, VAULT_SPRING_Y - 0.035)
        for x0, x1 in ((LEFT_X - UNDER, BANK_X), (BANK_X, EDGE_X), (EDGE_X, RIGHT_X + UNDER)):
            if z > VAULT_LOW[2] and x0 < EDGE_X:
                continue
            middle = Frame(((x0 + x1) / 2, 0.0, z))
            tone = tint(rng, (0.62, 0.55, 0.5), 0.08)
            box(part, middle, (0, y + 0.0175, 0), (x1 - x0, 0.035, 2 * half), tone, hide=("-x", "+x"))
            if is_main:
                box(part, middle, (0, y + 0.09, 0), (x1 - x0, 0.14, 0.09), shade(tone, 0.8), hide=("-x", "+x", "-y", "+y"))
        if is_main and END_Z + 0.5 < z < NEAR_Z - 0.5:
            rivets = steps(LEFT_X + 0.4, RIGHT_X - 0.4, 0.26)
            for x in rivets:
                for side in (-1, 1):
                    rivet(part, (x, y, z + side * half * 0.62), (0, -1, 0), 0.02)


def build_ironwork(batch, rng):
    """Brackets below the ends of the main girders, chains, a pipe and cables along the walls."""
    tone = (0.6, 0.52, 0.47)
    for z, is_main in girders()[2:-2]:
        if not is_main:
            continue
        for wall_x, side in ((LEFT_X, 1), (RIGHT_X, -1)) if z < KEEPER_LOW[2] else ((RIGHT_X, -1),):
            part, foot = batch.part(f"Girders_{third(z)}", "rust"), wall_x + side * (SHAFT_OUT if side < 0 else 0.0)
            span, drop = 1.25, 1.05
            for off in (-0.045, 0.045):
                beam(part, (foot + side * 0.02, GIRDER_Y - 0.19, z + off), (foot + side * 0.02, GIRDER_Y - drop, z + off), 0.012, 0.07, tone, up=(1.0, 0, 0))
                curve = [(foot + side * (0.02 + span * (1 - math.cos(t))), GIRDER_Y - drop + drop * math.sin(t), z + off) for t in steps(0, math.pi / 2, 0.23)]
                for a, b in zip(curve, curve[1:]):
                    beam(part, a, b, 0.07, 0.016, tone, up=(0, 0, 1.0), ends=False)
            ring = [(foot + side * (0.24 + 0.15 * math.cos(t)), GIRDER_Y - 0.21 + 0.15 * math.sin(t), z) for t in steps(0, math.tau * 13 / 12, math.tau / 12)]
            tube(part, ring, 0.014, 4, tone, False)
            for y in (GIRDER_Y - 0.4, GIRDER_Y - 0.85):
                tube(part, [(foot - side * 0.02, y, z), (foot + side * 0.06, y, z)], 0.026, 6, shade(tone, 1.15), smooth=False)

    lines = [z for z, is_main in girders() if is_main]
    chain(batch.part("Girders_2", "chain"), (-5.6, GIRDER_Y, lines[2]), 1.5, rng, hook=batch.part("Girders_1", "rust"))
    chain(batch.part("Girders_2", "chain"), (-4.7, GIRDER_Y, lines[4]), 1.6, rng, hook=batch.part("Girders_2", "rust"))
    chain(batch.part("Girders_2", "chain"), (-4.45, GIRDER_Y, lines[4]), 1.1, rng)
    chain(batch.part("Girders_3", "chain"), (7.6, GIRDER_Y, lines[4]), 1.7, rng, hook=batch.part("Girders_3", "rust"))
    # The cable of the bell goes up through this plate.
    cable = ZONE.nodes["Props/BellPull"][1]
    frame = Frame((float(cable[0]), vault_y(float(cable[2])) - 0.012, float(cable[2])))
    lathe(batch.part("Girders_2", "rust"), frame, [(0.06, 0.05), (0.06, 0.0), (0.17, 0.0), (0.17, 0.05)], 12, tone, False)
    disc(batch.part("Girders_2", "darkness"), Frame(frame(0, 0.03, 0), 0.0), 0.075)
    points = [(x, y, z) for x, y, z in (frame(0.062 * math.cos(t), 0.012, 0.062 * math.sin(t)) for t in steps(0, math.tau, math.tau / 10)[:-1])]
    flat(batch.part("Girders_2", "darkness"), points, (0, -1, 0))

    # A cable for the lamps along the wall of the platform, on clips.
    wall = Wall("z", RIGHT_X, -1)
    clips = [NEAR_Z - 0.05] + [NEAR_Z - BAY * i + d for i in range(1, BAYS) for d in (0.5, -0.5)] + [END_Z + 0.05]
    for off, slack in ((0.0, 0.05), (0.035, 0.09)):
        for a, b in zip(clips, clips[1:]):
            rope(batch.part(f"PlatformWall_{third((a + b) / 2)}", "cable"), wall(a, 5.06 - off, 0.045), wall(b, 5.06 - off, 0.045), slack, 0.012, 6, 5)
    for z in clips:
        stone(batch.part(f"PlatformWall_{third(z)}", "rust"), wall, (z - 0.012, z + 0.012), (4.99, 5.09), (-0.02, 0.062), 0.7, 0.004)


def build_waterworks(batch, rng):
    """The air vessel of the old pumps in the back passage of the platform. Its pipe goes through the wall
    and high over the basin to the front girder. It has leaked at its joints for years."""
    start, stop = low("Props/AirVessel"), high("Props/AirVessel")
    x, z = (start[0] + stop[0]) / 2, (start[2] + stop[2]) / 2
    iron, rust = batch.part("Vessel", "iron_painted"), batch.part("Vessel", "rust")
    tone, r = (0.62, 0.64, 0.6), 0.55
    f = Frame((x, PLATFORM_Y, z))
    lathe(rust, f, [(r + 0.05, 0.0), (r + 0.05, 0.07), (0.3, 0.12), (0.26, 0.3), (0.3, 0.34)], 20, shade(IRON, 0.9), False)
    body = [(0.3, 0.34), (r - 0.06, 0.42), (r, 0.58), (r, 1.25), (r, 1.95), (r - 0.05, 2.18), (r - 0.2, 2.36), (0.12, 2.46)]
    lathe(iron, f, body, 20, lambda i, j: shade(tone, (0.7, 0.75, 0.9, 1.0, 1.0, 0.95, 0.9, 0.85)[i] * (0.92 + 0.12 * math.sin(3 * j + i))))
    for y in (0.6, 1.25, 1.93):
        lathe(rust, f, [(r - 0.01, y - 0.05), (r + 0.016, y - 0.05), (r + 0.016, y + 0.05), (r - 0.01, y + 0.05)], 20, IRON, False)
        for t in steps(0, math.tau, math.tau / 22)[:-1]:
            out = (math.cos(t), 0.0, math.sin(t))
            for d in (-0.028, 0.028):
                rivet(rust, add(f(0, y + d, 0), mul(out, r + 0.016)), out, 0.012)
    # A manometer, a small vessel on each side, and their pipes.
    out = (-1.0, 0.0, 0.0)
    dial = add(f(0, 1.6, 0.18), mul(out, r + 0.02))
    tube(batch.part("Vessel", "brass"), [add(dial, (0.06, 0, 0)), add(dial, (-0.035, 0, 0))], 0.1, 16, (0.7, 0.62, 0.45), smooth=False)
    flat(batch.part("Vessel", "paint"), [add(dial, (-0.037, 0.085 * math.sin(t), 0.085 * math.cos(t))) for t in steps(0, math.tau, math.tau / 14)[:-1]], out, lambda p: (0.7, 0.68, 0.58))
    beam(batch.part("Vessel", "darkness"), add(dial, (-0.04, 0.0, 0.0)), add(dial, (-0.04, -0.045, 0.045)), 0.006, 0.002, ends=False)
    for side in (-1, 1):
        g = f.moved(0.22, 0, side * 0.72)
        lathe(iron, g, [(0.17, 0.0), (0.17, 1.5), (0.12, 1.62), (0.0, 1.66)], 12, shade(tone, 0.85))
        tube(rust, [g(0, 1.1, 0), g(0, 1.1, -side * 0.3)], 0.06, 8, IRON, False)
    r, y, over_x, over_z = 0.13, 6.95, 2.45, low("Walls/WallNearMiddle")[2]
    front = VAULT_LOW[2]
    way = [f(0, 2.4, 0), (x, y - 0.35, z), (x - 0.1, y - 0.1, z), (x - 0.35, y, z), (over_x + 0.35, y, z), (over_x + 0.1, y, z + 0.1), (over_x, y, z + 0.35), (over_x, y, front - 0.02)]
    for a, b in zip(way, way[1:]):
        cuts = [tuple(lerp(p, q, t) for p, q in zip(a, b)) for t in steps(0, 1, 2.4 / max(math.dist(a, b), 0.1))]
        for p, q in zip(cuts, cuts[1:]):
            middle = mul(add(p, q), 0.5)
            name = "Vessel" if middle[0] > PART_RIGHT else f"Girders_{third(middle[2])}"
            tube(batch.part(name, "iron_painted"), [p, q], r, 12, (0.66, 0.67, 0.63), False)
    joints = [((x, PLATFORM_Y + 2.75, z), 1), ((over_x + 1.2, y, z), 0), ((over_x + 3.6, y, z), 0)] + [((over_x, y, at), 2) for at in (-88.4, -86.0, -83.6, -81.2)]
    for at, axis in joints:
        half = tuple(0.04 if k == axis else 0.0 for k in range(3))
        name = "Vessel" if at[0] > PART_RIGHT else f"Girders_{third(at[2])}"
        tube(batch.part(name, "rust"), [sub(at, half), add(at, half)], r + 0.055, 12, (0.66, 0.56, 0.5), smooth=False)
        if axis == 2:
            for side in (-1, 1):
                tube(batch.part(name, "rust"), [(over_x + side * (r + 0.01), y, at[2] - 0.35), (over_x + side * (r + 0.01), vault_y(at[2] - 0.35) + 0.03, at[2] - 0.35)], 0.011, 4, IRON, False)
            beam(batch.part(name, "rust"), (over_x - r - 0.03, y - r - 0.012, at[2] - 0.35), (over_x + r + 0.03, y - r - 0.012, at[2] - 0.35), 0.05, 0.014, IRON)
    # Crates and a coil beside the wall that parts the platform.
    kit = fu.Kit(batch, "Vessel")
    a, b = low("Props/PlatformCrates"), high("Props/PlatformCrates")
    c = Frame((b[0] - 0.42, PLATFORM_Y, b[2] - 0.33), 0.05)
    fu.crate(kit, c, rng, 0.78, 0.5, 0.58)
    fu.crate(kit, c.moved(0.03, 0.5, 0.0, 0.12), rng, 0.62, 0.46, 0.5)
    fu.crate(kit, Frame((b[0] - 0.32, PLATFORM_Y, a[2] + 0.28), -0.08), rng, 0.55, 0.42, 0.46, False)
    for k in range(5):
        around = [(b[0] - 0.33 + 0.17 * math.cos(t), PLATFORM_Y + 0.45 + 0.022 * k, a[2] + 0.28 + 0.17 * math.sin(t)) for t in steps(0, math.tau, math.tau / 14)]
        tube(kit("rope"), around, 0.013, 5, (0.62, 0.53, 0.4), False)


def build_bell_cable(batch, rng):
    """The cable of the bell: the one bright thing in the dark, because it is still in use. It comes out of the
    wall beside the passage, runs to the door of the machine rooms, and is seen again on the gallery."""
    r, tone = 0.011, (0.64, 0.68, 0.72)
    near, bank = Wall("x", NEAR_Z, -1), Wall("z", LEFT_X, 1)
    y = 2.1
    first = [near(PASSAGE[0] - 0.62, y + 0.06, -0.06), near(PASSAGE[0] - 0.75, y, 0.037)]
    first += [near(x, y - 0.018 * math.sin(math.pi * ((x + 10) / 1.15 % 1)), 0.037) for x in steps(-3.3, LEFT_X + 0.12, 0.575)]
    first += [(LEFT_X + 0.05, y, NEAR_Z - 0.09), (LEFT_X + 0.037, y, SERVICE[1] + 0.12), (LEFT_X + 0.02, y, SERVICE[1] + 0.02), (LEFT_X - 0.02, y, SERVICE[1] - 0.04)]
    tube(batch.part("BellCable_1", "paint"), first, r, 6, tone, False)
    lathe_ = batch.part("BellCable_1", "rust")
    tube(lathe_, [near(PASSAGE[0] - 0.62, y + 0.06, -0.02), near(PASSAGE[0] - 0.62, y + 0.06, 0.02)], 0.06, 8, IRON, smooth=False)
    for x in steps(-3.3, LEFT_X + 0.4, 1.15):
        eye(lathe_, near, x, y, IRON)
    (f0, f1, _), (n0, n1, _) = GALLERY_DOORS[1], GALLERY_DOORS[0]
    y = 7.0
    ends = n0 + 0.0, f1
    second = [(LEFT_X - 0.02, y, n0 + 0.04), (LEFT_X + 0.02, y, n0 - 0.02), (LEFT_X + 0.037, y, n0 - 0.12)]
    second += [(LEFT_X + 0.037, y - 0.02 * math.sin(math.pi * ((ends[0] - z) / 1.2 % 1)), z) for z in steps(ends[0] - 0.3, ends[1] + 0.3, 0.6)]
    second += [(LEFT_X + 0.037, y, f1 + 0.12), (LEFT_X + 0.02, y, f1 + 0.02), (LEFT_X - 0.02, y, f1 - 0.04)]
    tube(batch.part("Gallery", "paint"), second, r, 6, tone, False)
    for z in steps(ends[0] - 0.3, ends[1] + 0.3, 1.2):
        eye(batch.part("Gallery", "rust"), bank, z, y, IRON)


def eye(part, wall, a, b, tone):
    """An iron eye in the wall that holds the cable."""
    tube(part, [wall(a, b, -0.03), wall(a, b, 0.014)], 0.008, 5, tone)
    tube(part, [wall(a, b + 0.022 * math.sin(t), 0.034 + 0.022 * math.cos(t)) for t in steps(0, math.tau, math.tau / 8)], 0.005, 4, tone, False)


def vault_y(z):
    """The height of the brick vaults at a place along the hall."""
    for (z0, main0), (z1, main1) in zip(girders(), girders()[1:]):
        if z1 <= z <= z0:
            start, stop = z0 - (MAIN_HALF if main0 else SMALL_HALF) * 0.55, z1 + (MAIN_HALF if main1 else SMALL_HALF) * 0.55
            across = [(start - a, VAULT_SPRING_Y + up) for a, up, _ in arc(start - stop, VAULT_CROWN_Y - VAULT_SPRING_Y, 24)]
            return min(across, key=lambda q: abs(q[0] - z))[1]
    raise ValueError(z)


def build_stairs(batch, vaults, rng):
    """Stone steps between brick walls below a vault, and the landing where zone 7 begins."""
    x0, (x1, head_y) = low("Connections/StairRamp")[0], high("Connections/StairRamp")[:2]
    foot_z, head_z = low("Connections/StairRamp")[2], high("Connections/StairRamp")[2]
    room_x0, room_x1 = high("Connections/LandingWallRight")[0], low("Connections/StairWallLeft")[0]
    start_z, end_z = high("Connections/LandingWallStart")[2], high("Connections/LandingWallEnd")[2]
    open_x1, open_z = low("Connections/LandingWallEnd")[0], low("Connections/LandingWallEnd")[2]
    lid = CEILING_Y + 0.02

    def part_of(material):
        return batch.part("Stairs", material)
    slab, bricks = part_of("zone_6_slab"), part_of("brick_wall")
    count = 15
    rise, run = (head_y - PLATFORM_Y) / count, (head_z - foot_z) / count
    for i in range(count):
        y, front = PLATFORM_Y + rise * (i + 1), foot_z + run * (i + 0.5) - 0.02
        level, back = mottled(rng, 1.0, 0.1), min(front + run + 0.07, head_z - 0.04)
        rows = []
        for x in steps(x0 - UNDER if front > NEAR_Z else x0 + 0.01, x1 + UNDER if front > NEAR_Z else x1 - 0.01, 0.22):
            across = (x - x0) / (x1 - x0)
            dip = 0.022 * max(0.0, math.sin(math.pi * across)) ** 2 + 0.004 * noise(x, y, front, 2.0)
            top = y + 0.012 - dip
            rows.append([(x, top, back), (x, top, front + 0.05), (x, top - 0.006, front + 0.02), (x, top - 0.028, front), (x, y - rise - 0.02, front + 0.006)])
        patch(slab, rows, lambda p, m=(front + 0.3, y - 0.3): (0, p[1] - m[1], p[2] - m[0]),
              lambda p, k=level: tuple(c * f * (0.55 if p[1] < y - rise * 0.8 else 1.0) for c, f in zip(weather(p), k)))
        if front < NEAR_Z:
            for x, facing in ((x0 + 0.01, -1), (x1 - 0.01, 1)):
                side = [(PLATFORM_Y - 0.02, front + 0.006), (y - 0.02, front), (y + 0.005, front + 0.03), (y + 0.005, NEAR_Z), (PLATFORM_Y - 0.02, NEAR_Z)]
                flat(slab, [(x, *q) for q in side], (facing, 0, 0), 0.9)

    # The walls start below the steps.
    def shaft_wall(axis, place, facing, a0, a1, bottom, top=lid):
        wall = Wall(axis, place, facing)
        brickwork(bricks, wall, [(a0, bottom), (a1, bottom), (a1, top), (a0, top)] if not callable(bottom) else
                  [(a0, bottom(a0)), (a1, bottom(a1)), (a1, top), (a0, top)], colour=1.0, longest=0.5)
        return wall

    def under_steps(z):
        return lerp(PLATFORM_Y, head_y, (z - foot_z) / (head_z - foot_z)) - 0.2
    streak((x1, 7.7, -74.0), 0.3, 2.0)
    shaft_wall("z", x1, -1, NEAR_Z, head_z, under_steps)
    shaft_wall("z", x0, 1, NEAR_Z, start_z, under_steps)
    shaft_wall("z", room_x1, -1, head_z, open_z + UNDER, head_y - UNDER)
    shaft_wall("z", room_x0, 1, start_z - UNDER, end_z, head_y - UNDER)
    shaft_wall("x", start_z, 1, room_x0 - UNDER, x0, head_y - UNDER)
    shaft_wall("x", open_z, -1, open_x1, room_x1 + UNDER, head_y - UNDER)
    solid(bricks, (open_x1, head_y - UNDER, open_z), (open_x1, lid, end_z), ["-x"], 0.9)
    # The end of the wall beside the steps, and the inner side of the wall over the doorway.
    quoins(slab, Wall("z", x0, 1), [(start_z, -1)], head_y - UNDER, lid - 0.36, rng, 0.012, (0.3, 0.17), (0.17, 0.3))
    door_back = high("Walls/WallNearOverDoorway")[2]
    solid(bricks, (x0 - UNDER, DOOR[2], NEAR_Z), (x1 + UNDER, lid, door_back), ["+z", "-y"], 0.85)

    landing = trodden([("x", room_x0, 0.4), ("x", room_x1, 0.7), ("z", start_z, 0.4)], None, 1.0)
    paving(batch.part("Landing", "stone"), room_x0 - UNDER, room_x1 + UNDER, head_z - 0.06, end_z, head_y, landing)
    # A vault along the steps and one over the landing, with an iron girder where they meet.
    joint = head_z + 0.12
    for name, a0, a1, z0, z1 in (("StairsVault", x0, x1, NEAR_Z + 0.4, joint), ("LandingVault", room_x0, room_x1, joint, end_z)):
        profile = arc(a1 - a0, VAULT_CROWN_Y - VAULT_SPRING_Y - 0.02, 9)
        zs = steps(z0, z1, 0.6)
        rows = [[(a0 + across, VAULT_SPRING_Y + 0.02 + up, z) for z in zs] for across, up, _ in profile]
        metres = [[(z, along) for z in zs] for _, _, along in profile]

        def colour(p, left=a0, right=a1):
            foot = smoothstep(0.35, 0.0, min(p[0] - left, right - p[0]))
            k = (0.92 + 0.16 * noise(*p, 0.7)) * (1 - 0.35 * foot)
            return k, k * 0.98, k * 0.95
        vaults.add(name, rows, metres, (0, -1, 0), colour)
        if name == "LandingVault":
            # Its edge above the way to zone 7, whose ceiling is a little higher.
            for (b0, u0, _), (b1, u1, _) in zip(profile, profile[1:]):
                bottom0, bottom1 = VAULT_SPRING_Y + 0.02 + u0, VAULT_SPRING_Y + 0.02 + u1
                flat(batch.part("Landing", "brick_wall"), [(a0 + b0, bottom0, end_z), (a0 + b1, bottom1, end_z), (a0 + b1, CEILING_Y + 0.26, end_z),
                                                           (a0 + b0, CEILING_Y + 0.26, end_z)], (0, 0, 1), 0.8)
    box(batch.part("Landing", "rust"), Frame(((room_x0 + room_x1) / 2, VAULT_SPRING_Y + 0.17, joint)), (0, 0, 0), (room_x1 - room_x0 + 0.1, 0.34, 0.2),
        (0.6, 0.52, 0.47))


def flood_debris(batch, rng):
    """Straw, twigs and rags that a surge has left where they caught, on the stones of the band."""
    wall = Wall("z", LEFT_X, 1)
    for _ in range(11):
        z = rng.uniform(END_Z + 0.3, KEEPER_LOW[2] - 0.2)
        if z > KEEPER_LOW[2] or abs(z - OVERFLOW[2]) < ARCH_R + 0.35:
            continue
        part = batch.part(f"BankWall_{third(z)}", "rope")
        for _ in range(rng.randint(5, 10)):
            a, long = z + rng.gauss(0, 0.16), rng.uniform(0.1, 0.35)
            lean = rng.uniform(-0.5, 0.5)
            start = wall(a, 2.845 + rng.uniform(0.0, 0.03), rng.uniform(0.01, 0.055))
            droop = rng.uniform(-0.02, 0.14)
            tube(part, [start, add(start, (0.02, 0.008 - droop * 0.2, long * 0.5 * lean + 0.05)), add(start, (0.035, -droop, long * lean + 0.08))],
                 rng.uniform(0.002, 0.005), 3, tint(rng, (0.52, 0.44, 0.3), 0.2), False)
    for z in (-97.4,):
        f, tone = Frame(wall(z, 2.86, 0.05), math.pi / 2), (0.42, 0.38, 0.3)
        phase = rng.uniform(0, 6)

        def rag(u, v):
            fold = math.sin(9 * u + phase)
            point = f((u - 0.5) * 0.42 * (1 - 0.3 * v), 0.012 - v * (0.22 + 0.08 * math.sin(5 * u + phase)), 0.022 + 0.03 * fold * v)
            return point, shade(tone, 0.8 + 0.2 * fold)
        grid(batch.part(f"BankWall_{third(z)}", "sailcloth"), rag, steps(0, 1, 1 / 8), steps(0, 1, 0.25))

def build():
    use_weather()
    STREAKS.clear()
    batch = Batch()
    vaults = Vaults(batch)

    # Each part has random numbers of its own, so that a change in one does not move the others.
    def rng_of(number):
        return random.Random(600 + number)
    for number, make in enumerate((build_channel, build_channel_walls, build_far_bank, build_platform, build_side_walls, build_near_wall,
                                   build_end_wall, build_ironwork, build_way_up, build_overflow_corner, build_waterworks, build_bell_cable,
                                   flood_debris)):
        make(batch, rng_of(number))
    shell.build(batch, vaults, lambda number: rng_of(20 + number))
    closet.build_curtain(fu.Kit(batch, "BankWall_3"), rng_of(36))
    build_ceiling(batch, vaults, rng_of(50))
    build_stairs(batch, vaults, rng_of(51))
    batch.build()
    vaults.lay()
    triangles = batch.triangles()
    print(f"[poltva] zone_6: {sum(triangles.values())} triangles in {len(triangles)} objects")
    for name, count in sorted(triangles.items()):
        print(f"[poltva]   {name} {count}")
    common.split_for_lamps(ZONE.lamps(zone_blocks.read("zone_5_passage"), zone_blocks.read("zone_7_walkway")))
    common.export("zone_6.glb")


common.run(build)
