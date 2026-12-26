"""The sluice hall, zone 6, as a building: the channel with its pool, the platform, the far bank with
the hideout of its keeper Ostap, the walls, the ceiling, and the stairs up to zone 7.

All sizes come from the solid blocks of the scene, and what is seen lies on their faces. Only out of
reach something stands out from them: above people's heads, over the bed and the stove. The gates,
their controls, the rails, the dam, the gangway and the cable of the bell are another model.
"""

import math
import pathlib
import random
import re
import sys

import bpy
import numpy as np

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402
import zone_blocks  # noqa: E402
from hall_structure import arch_outline, circle_outline, inside, perlin, pieces, triangulate  # noqa: E402
from props import cloth, furniture as fu  # noqa: E402
from props.geo import (Batch, Frame, add, beam, box, cross, disc, dot, grid, lathe, lerp, mix, mul, norm,  # noqa: E402
                       rope, shade, smoothstep, sub, tint, tube)

ZONE = zone_blocks.read("zone_6_sluice")
BLOCKS = ZONE.blocks


def low(path):
    return tuple(float(n) for n in BLOCKS[path].low)


def high(path):
    return tuple(float(n) for n in BLOCKS[path].high)


BANK_X, BANK_Y = high("Floor/FarBankNear")[:2]          # the edge of the far bank and its floor
EDGE_X, PLATFORM_Y = low("Floor/Platform")[0], high("Floor/Platform")[1]
LEFT_X, RIGHT_X = high("Walls/WallFarBankSide")[0], low("Walls/WallPlatformSide")[0]
NEAR_Z, END_Z = low("Walls/WallNearMiddle")[2], high("Walls/WallEnd")[2]
START_Z = high("Floor/BedNear")[2]                      # where the floors begin
CEILING_Y = low("Walls/CeilingNear")[1]
BED_Y, DEEP_Y = high("Floor/BedNear")[1], high("Floor/PoolBottom")[1]
POOL_X = low("Floor/PoolBottom")[0]                     # between the dry way and the pool
POOL_NEAR, POOL_FAR = high("Floor/PoolSlopeNear")[2], low("Floor/PoolSlopeFar")[2]
SLOPE_M = high("Floor/PoolSlopeNear")[2] - low("Floor/PoolSlopeNear")[2]
GATES_Z = low("Floor/BedAtGates")[2]                    # behind it the bed is deep
PASSAGE = (low("Walls/WallNearOverPassage")[0], high("Walls/WallNearOverPassage")[0],
           low("Walls/WallNearOverPassage")[1])
DOOR = (low("Walls/WallNearOverDoorway")[0], high("Walls/WallNearOverDoorway")[0],
        low("Walls/WallNearOverDoorway")[1])
FLOOD_Y = float(re.search(r"water_level_surge_m = ([\d.]+)", (common.ROOT / "data" / "balance.tres").read_text())[1])

UNDER = 0.06        # surfaces go on so far behind each other
OVERHEAD = 2.2      # above a floor; higher up things may stand out
BAYS = 6            # of the walls, between the main girders
BAY = (NEAR_Z - END_Z) / BAYS
THIRDS = 3          # parts of the hall along its length, so that not all of it is always drawn

# The blind arches in the walls: once openings of the old overflow, most of them long since closed.
ARCH_R, SPRING_Y, RING = 1.3, 5.5, 0.24
SILL_BANK, SILL_PLATFORM = 2.86, 4.0
# From the entrance to the gates and on to the end wall.
# Two are still open. Their lips, which the scene places, are a little lower than a surge stands.
BANK_ARCHES = ("blind", "overflow", "alcove", "patched", "alcove", "overflow")
PLATFORM_ARCHES = ("patched", "blind", "grate", "blind", "boards", "patched")
ARCH_DEPTH = {"blind": 0.2, "patched": 0.11, "alcove": 0.24, "boards": 0.32, "grate": 0.62}
OVERFLOWS = {name: tuple(float(n) for n in ZONE.nodes[f"Props/{name}"][1]) for name in ("OverflowNear", "OverflowFar", "Spillway")}
LIP_Y = OVERFLOWS["OverflowNear"][1]
# The lip is as deep as the wall. Behind it a drain leads down, and after so much of it nothing is seen.
LIP_DEPTH, DRAIN_DEPTH, DRAIN_FALL = 0.5, 1.9, 0.8
# The opening in the wall behind the gates, which leads the water to the far overflow.
SPILLWAY_Z, SPILLWAY_HALF, SPILLWAY_TOP_Y = OVERFLOWS["Spillway"][2], 1.25, 3.72
SHAFT_FOOT_Y, SHAFT_OUT, SHAFT_HALF = PLATFORM_Y + OVERHEAD + 0.03, 0.28, 0.35

# The mouth through which the water used to come. The dam of the Masons stands in it.
MOUTH_R, MOUTH_SPRING_Y, MOUTH_RING = 2.9, 3.3, 0.55

# The ceiling: brick between iron girders. Nothing hangs lower than 0.4 m below the solid ceiling.
GIRDER_Y = CEILING_Y - 0.4
VAULT_SPRING_Y, VAULT_CROWN_Y = CEILING_Y - 0.31, CEILING_Y - 0.005
MAIN_HALF, SMALL_HALF = 0.18, 0.11

HIDEOUT = "Props/Hideout/"
PIPE_X, _, PIPE_Z = (float(n) for n in BLOCKS[HIDEOUT + "StovePipe"].center)

# --- Tints -------------------------------------------------------------------------------

# Rust runs down from here: x, y, z, half width, length.
STREAKS = []


def streak(point, width, length):
    STREAKS.append((*point, width, length))


def slime(x, y, z):
    """How much of the slime of the overflows lies on a place of the bank wall, 0 to 1: it hangs in
    streaks from their lips, where the last water of every surge drips off."""
    for _, lip_y, lip_z in (OVERFLOWS["OverflowNear"], OVERFLOWS["OverflowFar"]):
        beside = abs(z - lip_z) - ARCH_R
        if abs(x - LEFT_X) < 0.12 and beside < 0.25 and y < lip_y + 0.02:
            long = 1.15 + 0.95 * noise(3, lip_z, z * 3.1, 1.0)
            return smoothstep(0.25, -0.1, beside) * smoothstep(lip_y - long - 0.5, lip_y - long * 0.35, y) * (0.72 + 0.5 * noise(z * 5.5, y * 0.4, 8, 1.0))
    return 0.0


def noise(x, y, z, scale):
    return perlin(float(x), float(y), float(z), scale)


def weather(p):
    """Tint of masonry: blotches, the film and the pale lines that the surges have left up to
    FLOOD_Y, rust below iron, soot above the stove. Damp, moss and salts are in the materials."""
    x, y, z = p
    k = 0.93 + 0.13 * noise(x, y, z, 0.24) + 0.10 * noise(x, y, z, 0.95)
    red, blue = 1.0, 1.0
    if y < FLOOD_Y + 0.03:
        k *= 0.83 + 0.05 * smoothstep(FLOOD_Y, BANK_Y, y)
        red, blue = 0.95, 0.88
    for height, strength in ((FLOOD_Y, 0.55), (FLOOD_Y - 0.42, 0.18), (FLOOD_Y - 1.1, 0.12)):
        line = max(0.0, 1 - abs(y - height) / 0.055)
        k *= 1 + strength * line * max(0.0, 0.75 + 1.1 * noise(x, height, z, 0.6))
    k *= 1 - 0.28 * smoothstep(CEILING_Y - 1.3, CEILING_Y - 0.4, y)
    colour = (k * red, k, k * blue)
    for sx, sy, sz, width, length in STREAKS:
        away = math.hypot(x - sx, z - sz)
        if away < width and sy - length < y < sy + 0.08:
            wander = 0.75 + 0.5 * noise(x * 6, y, z * 6, 0.8)
            strength = min(1.0, smoothstep(width, width * 0.2, away) * smoothstep(sy - length, sy, y) * wander)
            colour = tuple(c * (1 - s * strength) for c, s in zip(colour, (0.42, 0.64, 0.78)))
    green = min(1.0, slime(x, y, z))
    colour = tuple(c * (1 - s * green) for c, s in zip(colour, (0.78, 0.62, 0.80)))
    # The smoke of the stove comes out at its door and at the joints of the pipe.
    reach = 0.55 + 0.17 * max(y - 1.3, 0.0)
    away = math.hypot(x - PIPE_X, (z - PIPE_Z) * (1.0 + 0.3 * noise(3, y, z, 0.8)))
    soot = smoothstep(reach * 1.5, reach * 0.45, away) * smoothstep(0.5, 1.6, y) * (1 - 0.45 * smoothstep(3.0, 7.0, y))
    return tuple(c * (1 - 0.72 * soot) for c in colour)


def dyed(points, colour):
    """Colours of points. A number or a colour is laid over the weather, a function stands alone."""
    if callable(colour):
        return [colour(p) for p in points]
    k = (colour,) * 3 if isinstance(colour, (int, float)) else colour
    return [tuple(min(1.0, max(0.0, c * f)) for c, f in zip(weather(p), k)) for p in points]


def mottled(rng, level=1.0, amount=0.1):
    """The factor for the tint of a single stone."""
    k = level * (1 + rng.uniform(-amount, amount))
    return k, k * rng.uniform(0.96, 1.0), k * rng.uniform(0.92, 1.0)


# --- Surfaces and stones -----------------------------------------------------------------

def steps(start, stop, longest):
    count = max(1, math.ceil(abs(stop - start) / longest - 1e-6))
    return [start + (stop - start) * i / count for i in range(count + 1)]


def heights(start, stop, longest):
    """Heights for the rows of a wall, close together where the surges have left their line."""
    line = [y for y in (FLOOD_Y + d for d in (-0.11, -0.055, 0.0, 0.055, 0.11)) if start + 0.02 < y < stop - 0.02]
    kept = [y for y in steps(start, stop, longest) if all(abs(y - other) > longest * 0.35 for other in line)]
    return sorted({start, stop, *kept, *line})


def turned(vertices, faces, facing):
    """The faces with their front to the side where facing, a direction or a function of the middle
    of a face, points to."""
    result = []
    for face in faces:
        a, b, c = (vertices[i] for i in face[:3])
        normal = cross(sub(b, a), sub(c, a))
        if callable(facing):
            to = facing(mul(add(add(a, b), c), 1 / 3))
        else:
            to = facing
        result.append(face if dot(normal, to) >= 0 else tuple(reversed(face)))
    return result


def patch(part, rows, facing, colour=1.0, smooth=True):
    """A sheet given by rows of points."""
    width = len(rows[0])
    points = [tuple(float(c) for c in p) for row in rows for p in row]
    faces = [(r * width + c, r * width + c + 1, (r + 1) * width + c + 1, (r + 1) * width + c)
             for r in range(len(rows) - 1) for c in range(width - 1)]
    part.add(points, turned(points, faces, facing), dyed(points, colour), smooth)


def flat(part, points, facing, colour=1.0):
    points = [tuple(float(c) for c in p) for p in points]
    part.add(points, turned(points, [tuple(range(len(points)))], facing), dyed(points, colour))


def stone(part, place, a, b, c, colour=1.0, chamfer=0.012, behind=False):
    """A dressed stone or a brick in three ranges. place maps them to a point; c grows out of the
    wall. The side in the wall stays open, unless it is seen from `behind` as well."""
    (a0, a1), (b0, b1), (c0, c1), h = a, b, c, chamfer
    corners = [(a0, b0), (a1, b0), (a1, b1), (a0, b1)]
    inner = [(a0 + h, b0 + h), (a1 - h, b0 + h), (a1 - h, b1 - h), (a0 + h, b1 - h)]
    points = [place(*q, c0) for q in corners] + [place(*q, c1 - h) for q in corners] + [place(*q, c1) for q in inner]
    faces = [(8, 9, 10, 11)] + ([(0, 1, 2, 3)] if behind else [])
    for i in range(4):
        j = (i + 1) % 4
        faces += [(i, j, 4 + j, 4 + i), (4 + i, 4 + j, 8 + j, 8 + i)]
    middle = mul(add(points[0], points[6]), 0.5)
    # One shade for the whole stone, darker where it goes into the wall.
    whole = dyed([mul(add(points[8], points[10]), 0.5)], colour)[0]
    part.add(points, turned(points, faces, lambda p: sub(p, middle)), [shade(whole, 0.6)] * 4 + [whole] * 8)


class Wall:
    """An upright plane: along x or z, up y, out into the room. Old masonry is not quite even."""

    def __init__(self, axis, place, facing):
        self.axis, self.place, self.facing = axis, place, facing
        self.normal = (float(facing), 0.0, 0.0) if axis == "z" else (0.0, 0.0, float(facing))

    def __call__(self, a, b, out=0.0):
        out += 0.009 * noise(self.place, b, a, 0.4) + 0.005 * noise(self.place, b, a, 1.3) - 0.004
        across = self.place + self.facing * out
        return (across, b, a) if self.axis == "z" else (a, b, across)


def brickwork(part, wall, outline, holes=(), colour=1.0, longest=0.55, closer=()):
    """A wall with openings. `closer` lists places (along, from, to) that need more points, because
    rust runs down there."""
    alongs, ups = [q[0] for q in outline], [q[1] for q in outline]
    columns, rows = steps(min(alongs), max(alongs), longest), heights(min(ups), max(ups), longest)
    points = [(a, b) for a in columns[1:-1] for b in rows[1:-1]
              if not any(abs(a - c) < 0.4 and y0 < b < y1 for c, y0, y1 in closer)]
    points += [(c + d, b) for c, y0, y1 in closer for b in heights(y0, y1, 0.3) for d in (-0.3, -0.18, -0.08, 0, 0.08, 0.18, 0.3)]
    edge = [(q, r) for q, r in zip(outline, outline[1:] + outline[:1])]
    points = [q for q in points if inside(outline, *q) and all(_apart(q, *e) > 0.06 for e in edge)]
    flat_points, triangles = triangulate(_divided(outline, longest), [list(h) for h in holes], points)
    at = [wall(a, b) for a, b in flat_points]
    part.add(at, turned(at, triangles, wall.normal), dyed(at, colour), True)


def _apart(q, start, stop):
    along = np.subtract(stop, start)
    t = np.clip(np.dot(np.subtract(q, start), along) / max(np.dot(along, along), 1e-9), 0, 1)
    return float(np.linalg.norm(np.subtract(q, np.add(start, along * t))))


def _divided(outline, longest):
    """The outline with more points on its long sides, so that no triangle gets too long."""
    result = []
    for (a0, b0), (a1, b1) in zip(outline, outline[1:] + outline[:1]):
        if a0 == a1:
            middle = heights(min(b0, b1), max(b0, b1), longest)
            result += [(a0, b) for b in (middle if b0 < b1 else middle[::-1])[:-1]]
        else:
            result += [(lerp(a0, a1, t), lerp(b0, b1, t)) for t in steps(0, 1, longest / math.dist((a0, b0), (a1, b1)))[:-1]]
    return result


def solid(part, start, stop, sides, colour=1.0, longest=0.5):
    """The named sides of a block of masonry, such as "+x", with rows for the lines of the floods."""
    for side in sides:
        axis = "xyz".index(side[1])
        u, v = [k for k in range(3) if k != axis]
        cuts = [heights(start[k], stop[k], longest) if k == 1 else steps(start[k], stop[k], longest) for k in range(3)]
        at = stop[axis] if side[0] == "+" else start[axis]
        rows = []
        for one in cuts[v]:
            rows.append([])
            for other in cuts[u]:
                p = [0.0, 0.0, 0.0]
                p[axis], p[u], p[v] = at, other, one
                rows[-1].append(tuple(p))
        facing = [0.0, 0.0, 0.0]
        facing[axis] = 1.0 if side[0] == "+" else -1.0
        patch(part, rows, tuple(facing), colour)


def third(z):
    """The part of the hall in which a place lies: 1 at the entrance to 3 at the dam."""
    return min(THIRDS, max(1, 1 + int((NEAR_Z - z) / (NEAR_Z - END_Z) * THIRDS)))


def cuts_at_thirds(start, stop):
    """Cuts a way along z where one part of the hall ends and the next begins."""
    inner = [NEAR_Z - (NEAR_Z - END_Z) * i / THIRDS for i in range(1, THIRDS)]
    return [start] + [z for z in inner if stop + 0.3 < z < start - 0.3] + [stop]


# --- The ground --------------------------------------------------------------------------

def ground_y(x, y, z):
    """Paving that has settled by up to a centimetre."""
    return y - 0.004 + 0.008 * noise(x, 1, z, 0.45) + 0.004 * noise(x, 1, z, 1.4)


def paving(part, x0, x1, z0, z1, y, tone, longest=0.45):
    rows = [[(x, ground_y(x, y, z), z) for x in steps(x0, x1, longest)] for z in steps(z0, z1, longest)]
    patch(part, rows, (0, 1, 0), tone)


def trodden(edges, path=None, level=0.95):
    """A tint for floors: dirt along the edges, given as (axis, place), and paler where people walk."""
    def colour(p):
        x, _, z = p
        k = level + 0.13 * noise(x, 0, z, 0.33) + 0.08 * noise(x, 0, z, 1.2)
        for axis, place, reach in edges:
            away = abs((x if axis == "x" else z) - place)
            k *= 1 - 0.42 * smoothstep(reach, 0.05, away + 0.25 * noise(x, 4, z, 0.9))
        if path is not None:
            k *= 1 + 0.16 * smoothstep(1.0, 0.2, abs(x - path(z)))
        return k, k * 0.985, k * 0.95
    return colour


def coping(part_of, wall_x, facing, y, width, thick, z0, z1, rng, longest=2.3, shortest=1.4, gaps=()):
    """The slabs along an edge, worn round by hands, ropes and boots, with a chip here and there."""
    cuts = [-c for c in pieces(-z0, -z1, shortest, longest, rng)]
    inward = -facing
    for start, stop in zip(cuts, cuts[1:]):
        if any(low_z < (start + stop) / 2 < high_z for low_z, high_z in gaps):
            continue
        level, lift, push = mottled(rng, 0.98, 0.12), rng.uniform(-0.006, 0.005), rng.uniform(-0.01, 0.006)
        stations = [start, start - 0.014] + steps(start - 0.014, stop + 0.014, 0.22)[1:-1] + [stop + 0.014, stop]
        chips = {k: rng.uniform(0.02, 0.055) for k in range(2, len(stations) - 2) if rng.random() < 0.13}
        rows = []
        for k, z in enumerate(stations):
            joint = k in (0, len(stations) - 1)
            worn = 0.035 + 0.014 * noise(wall_x, 0, z, 1.1) + chips.get(k, 0.0) + (0.015 if k in (1, len(stations) - 2) else 0)
            top, front = (y - 0.02, wall_x - facing * 0.012) if joint else (y + lift, wall_x + facing * (0.012 + push))
            sag = 0.0 if joint else 0.01 * math.sin(math.pi * k / (len(stations) - 1))
            profile = [(width, 0.04), (width, 0.0), (width * 0.5, sag * 0.6), (worn * 3.0, sag), (worn * 1.5, sag + worn * 0.08),
                       (worn * 0.45, sag + worn * 0.4), (0.0, sag + worn), (0.0, thick * 0.6), (0.0, thick - 0.012),
                       (0.014, thick), (0.08, thick)]
            rows.append([(front + inward * into, top - down, z) for into, down in profile])

        def colour(p, k=level, ends=(start, stop)):
            grime = 0.42 if min(abs(p[2] - ends[0]), abs(p[2] - ends[1])) < 0.004 else 1.0
            return tuple(min(1.0, c * f * grime) for c, f in zip(weather(p), k))
        patch(part_of((start + stop) / 2), rows, lambda p, x=wall_x - facing * 0.3: (p[0] - x, p[1] - y + thick * 0.75, 0), colour)


def silt_drift(part, x0, x1, z0, z1, height, longest=0.3):
    """Mud that the water has left. It lies on the ground only where height(x, z) is above it."""
    rows = [[(x, height(x, z), z) for x in steps(x0, x1, longest)] for z in steps(z0, z1, longest)]

    def colour(p):
        k = 0.95 + 0.25 * noise(p[0], 0, p[2], 0.7)
        return k, k * 0.98, k * 0.9
    patch(part, rows, (0, 1, 0), colour)


def rubble(part, x, y, z, rng, size=1.0):
    """A piece of a broken brick, half sunk into the dirt."""
    f = Frame((x, y, z), rng.uniform(0, math.tau))
    half = 0.065 * size * rng.uniform(0.6, 1.2)
    stone(part, lambda a, b, c: f(a, c, b), (-half, half), (-0.045 * size, 0.05 * size), (-0.02, 0.022 * size),
          mottled(rng, 0.8, 0.2), 0.008)


def build_channel(batch, rng):
    """The bed, the pool before the gates with the dry way beside it, and the deep part behind them.
    The rim of pale stones shows where the pool begins, and moss where the water always stands."""
    def on(z, material):
        return batch.part(f"Channel_{third(z)}", material)

    under_left, under_right = BANK_X - UNDER, EDGE_X + UNDER
    dry = trodden([("x", BANK_X, 0.5), ("x", EDGE_X, 0.7)], lambda z: -1.0, 0.86)
    for z0, z1 in ((START_Z + 0.02, POOL_NEAR), (POOL_FAR, GATES_Z)):
        paving(on((z0 + z1) / 2, "stone"), under_left, under_right, z0, z1, BED_Y, dry, 0.42)
    way = trodden([("x", BANK_X, 0.25)], lambda z: (BANK_X + POOL_X) / 2, 1.12)
    paving(on(POOL_NEAR - 1, "stone"), under_left, POOL_X - 0.36, POOL_NEAR, POOL_FAR, BED_Y, way, 0.3)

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
    def rim(z, along, across, length, wide, facing):
        """facing is the side of the water: +x along the dry way, and along z at the slopes."""
        part = on(z, "zone_6_slab")
        level = mottled(rng, 1.14, 0.08)
        out = rng.uniform(-0.004, 0.012)
        lift = rng.uniform(-0.002, 0.012)

        def place(a, b, c):
            return (across + facing * (b + out), c, z - a) if along == "z" else (across + a, c, z + facing * (b + out))
        stone(part, place, (0.004, length - 0.004), (-wide, 0.0), (BED_Y - 0.2, BED_Y + lift), level, 0.022)
        # Moss hangs over the edge in an uneven fringe. Where it is thin it lies inside the stone.
        seed = rng.uniform(0, 50)

        def fringe(u, v):
            a = u * (length - 0.03) + 0.015
            thick = smoothstep(-0.35, 0.4, noise(a, seed, 0.0, 1.6) + 0.5 * noise(a, seed, 3.0, 5.0))
            out, down = ((-0.02 - 0.07 * thick, 0.012 * (1 - thick) - 0.002), (-0.004, 0.012 * (1 - thick) - 0.007), (0.012 * thick - 0.004, 0.01),
                         (0.022 * thick - 0.012, 0.03 + 0.05 * thick), (0.014 * thick - 0.01, 0.04 + 0.17 * thick * (0.8 + 0.5 * noise(a, seed, 7.0, 9.0))))[v]
            k = (0.8 + 0.35 * noise(a, seed, v, 2.5)) * (1.0 if v < 3 else 0.8)
            return place(a, out, BED_Y + lift - down), (k, k, k * 0.9)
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
    for z, facing in ((POOL_NEAR, -1), (POOL_FAR, 1)):
        for start, stop in zip(*(lambda c: (c, c[1:]))(pieces(POOL_X + 0.01, EDGE_X, 0.7, 1.2, rng))):
            rim(z, "x", start, stop - start, 0.38, facing)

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
    silt_drift(on(START_Z - 1, "silt"), under_left, under_right, START_Z, POOL_NEAR + 0.4, mud, 0.24)
    silt_drift(on(POOL_FAR - 1, "silt"), under_left, under_right, POOL_FAR - 0.4, GATES_Z, mud, 0.24)
    for _ in range(26):
        z = rng.choice((rng.uniform(POOL_NEAR + 0.6, START_Z), rng.uniform(GATES_Z + 0.2, POOL_FAR - 0.5)))
        x = rng.choice((-1, 1)) * rng.uniform(2.72, 2.94)
        rubble(on(z, "brick_wall"), x, BED_Y + 0.01, z, rng)
    _bones(on(POOL_NEAR, "paint"), rng)


def _bones(part, rng):
    """What the feeler of the pool leaves on the rim: the bones of fish."""
    for x, z, yaw, size in ((0.95, POOL_NEAR + 0.24, 0.4, 1.0), (1.45, POOL_NEAR + 0.2, 2.2, 0.7), (-0.6, POOL_NEAR + 0.3, 1.2, 0.8),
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
    """The brick wall below the far bank, the ashlar below the platform, and the walls behind the
    gates that stand on the far bank."""
    left, right = Wall("z", BANK_X, 1), Wall("z", EDGE_X, -1)
    drains_left, drains_right = [(-85.2, -0.55, 0.3)], [(-80.4, -0.5, 0.36), (-90.3, -0.62, 0.3)]
    rings_left = [(-78.3, -0.12), (-86.9, -0.1), (-90.6, -0.12)]
    rings_right = [(-79.2, 1.35), (-84.3, 1.35), (-89.6, 1.35), (-79.2, -0.3)]
    for a, b in rings_left:
        streak(left(a, b), 0.16, 0.9)
    for a, b in rings_right:
        streak(right(a, b), 0.16, 1.3)
    streak(right(-86.2, 1.95), 0.34, 2.6)
    for z0, z1 in zip(*(lambda c: (c, c[1:]))(cuts_at_thirds(START_Z + 0.02, END_Z - UNDER))):
        middle = (z0 + z1) / 2

        def within(places):
            return [q for q in places if z1 < q[0] < z0]
        for wall, foot, top, drains, rings, material, owner in (
                (left, DEEP_Y - UNDER, BANK_Y - 0.2, drains_left, rings_left, "brick_wall", "Bank"),
                (right, DEEP_Y - UNDER, PLATFORM_Y - 0.26, drains_right, rings_right, "stone", "Platform")):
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

    coping(lambda z: batch.part(f"Bank_{third(z)}", "zone_6_slab"), BANK_X, 1, BANK_Y, 0.62, 0.23,
           START_Z + 0.02, high("Walls/WallBehindGatesNear")[2] - 0.03, rng, 1.9, 1.1)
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
        part = batch.part(f"Bank_{third((z0 + z1) / 2)}", "stone")
        paving(part, LEFT_X - UNDER, inner, z0, z1, BANK_Y, walked)

        def mud(x, z):
            away = min(x - LEFT_X, (START_Z - z) * 1.2, (z - END_Z) * 0.45)
            return BANK_Y - 0.035 + 0.032 * noise(x, 7, z, 0.6) + 0.06 * smoothstep(0.75, 0.0, away) * (0.75 + 0.5 * noise(x, 8, z, 0.7))
        silt_drift(batch.part(f"Bank_{third((z0 + z1) / 2)}", "silt"), LEFT_X - UNDER, inner, z0, z1, mud, 0.3)
    # Behind the walls at the gates the edge has no slabs.
    start = high("Walls/WallBehindGatesNear")[2] - 0.02
    for z0, z1 in zip(*(lambda c: (c, c[1:]))(cuts_at_thirds(start, END_Z - UNDER))):
        paving(batch.part(f"Bank_{third((z0 + z1) / 2)}", "stone"), inner - 0.01, BANK_X + 0.01, z0, z1, BANK_Y, walked)
    for _ in range(34):
        z = rng.uniform(END_Z + 0.2, START_Z - 0.2)
        if any(low(HIDEOUT + n)[2] - 0.1 < z < high(HIDEOUT + n)[2] + 0.1 for n in ("BedFrame", "Stove", "WallNear", "WallFar")):
            continue
        rubble(batch.part(f"Bank_{third(z)}", "brick_wall"), LEFT_X + abs(rng.gauss(0.08, 0.14)), BANK_Y + 0.008, z, rng, rng.uniform(0.6, 1.1))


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
    part, f = batch.part("Platform_2", "rust"), Frame((7.6, PLATFORM_Y, -87.0), 0.0)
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
    for i, z in enumerate(steps(-80.0, -99.0, 4.75)):
        part, f = batch.part(f"Platform_{third(z)}", "rust"), Frame((9.55, PLATFORM_Y + 0.004, z), 0.0)
        flat(batch.part(f"Platform_{third(z)}", "darkness"), [f(sx * 0.16, 0.006, sz * 0.24) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))], (0, 1, 0))
        for k in range(8):
            box(part, f, (0, 0.012, (k - 3.5) * 0.066), (0.34, 0.012, 0.026), (0.66, 0.56, 0.5), hide=("-y",))
        for x in (-0.17, 0.17):
            box(part, f, (x, 0.012, 0), (0.03, 0.014, 0.52), (0.6, 0.5, 0.44), hide=("-y",))


# --- Walls -------------------------------------------------------------------------------

def niche(part_of, wall, a, sill, filling, rng):
    """A blind arch: its hole is cut by the wall, this adds the sides, the ring, the sill and what
    closes it."""
    bricks = part_of("brick_wall")
    if filling == "overflow":
        ring_of_bricks(bricks, wall, a, rng)
        overflow(part_of, wall, a, sill, random.Random(700 + round(-a)))
        return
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
            for v, (out, down) in enumerate(((-0.12, -0.006 + 0.012 * (1 - thick)), (0.02, 0.006), (0.052 + 0.012 * thick, 0.05), (0.036 + 0.012 * thick, long * 0.6), (0.004, long))):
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


def band(part_of, wall, a0, a1, b0, b1, out, rng, gaps=(), longest=1.5):
    """A course of dressed stones."""
    cuts = pieces(a0, a1, 0.8, longest, rng)
    for start, stop in zip(cuts, cuts[1:]):
        if not any(g0 < (start + stop) / 2 < g1 for g0, g1 in gaps):
            jitter = rng.uniform(-0.005, 0.005)
            stone(part_of((start + stop) / 2), wall, (start + 0.004, stop - 0.004), (b0 + jitter, b1 + jitter), (-0.05, out + jitter), mottled(rng, 1.0, 0.13), 0.016)


def build_side_walls(batch, rng):
    for wall, name, foot, sill, fillings in (
            (Wall("z", LEFT_X, 1), "BankWall", BANK_Y, SILL_BANK, BANK_ARCHES),
            (Wall("z", RIGHT_X, -1), "PlatformWall", PLATFORM_Y, SILL_PLATFORM, PLATFORM_ARCHES)):
        middles = [NEAR_Z - BAY * (i + 0.5) for i in range(BAYS)]
        sills = [LIP_Y if filling == "overflow" else sill for filling in fillings]
        open_at = [z for z, filling in zip(middles, fillings) if filling == "overflow"]
        assert not open_at or np.allclose(open_at, [OVERFLOWS[n][2] for n in ("OverflowNear", "OverflowFar")], atol=0.01), open_at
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
            near += [(middles[k] + off, LIP_Y - 1.9, LIP_Y - 0.1) for k in mine if fillings[k] == "overflow" for off in (-1.2, -0.6, 0.0, 0.6, 1.2)]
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
            if name == "BankWall":
                # The course of stones ends at the open arches.
                ends = [z1] + sorted(z + side * ARCH_R for z in open_at if z1 < z < z0 for side in (-1, 1)) + [z0]
                for start, stop in zip(ends[::2], ends[1::2]):
                    band(lambda a: part_of("zone_6_slab"), wall, start, stop, 2.62, 2.84, 0.06, rng)


def build_near_wall(batch, rng):
    """The wall with the passage from zone 5 and the doorway of the stairs."""
    wall = Wall("x", NEAR_Z, -1)

    def part_of(material):
        return batch.part("NearWall", material)
    left, right, top = PASSAGE
    door_left, door_right, door_top = DOOR
    bottom, lid = BED_Y - UNDER, CEILING_Y - 0.02
    niches = [(-6.9, SILL_BANK, "blind"), (7.45, SILL_PLATFORM, "blind")]
    outline = [(LEFT_X - UNDER, BANK_Y - UNDER), (BANK_X, BANK_Y - UNDER), (BANK_X - 0.02, bottom), (left, bottom), (left, top), (right, top),
               (right, bottom), (EDGE_X + 0.02, bottom), (EDGE_X, PLATFORM_Y - UNDER), (door_left, PLATFORM_Y - UNDER), (door_left, door_top),
               (door_right, door_top), (door_right, PLATFORM_Y - UNDER), (RIGHT_X + UNDER, PLATFORM_Y - UNDER), (RIGHT_X + UNDER, lid),
               (LEFT_X - UNDER, lid)]
    for x in (-1.35, 1.05):
        streak(wall(x, top + 0.02), 0.24, 1.2)
    brickwork(part_of("brick_wall"), wall, outline, [arch_outline(a, sill, SPRING_Y, ARCH_R) for a, sill, _ in niches], 1.0, 0.5)
    for a, sill, filling in niches:
        niche(part_of, wall, a, sill, filling, rng)
        for side in (-1, 1):
            stone(part_of("zone_6_slab"), wall, tuple(sorted((a + side * (ARCH_R + 0.005), a + side * (ARCH_R + 0.62)))),
                  (SPRING_Y - 0.17, SPRING_Y), (-0.06, 0.05), mottled(rng, 0.98), 0.014)
    shaft(part_of, wall, -2.75, FLOOD_Y + 0.4, rng)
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


def quoins(part, wall, edges, start, stop, rng, out, widths=(0.42, 0.27), depths=(0.5, 0.5)):
    """The stones up the sides of an opening, long and short by turns. The side is +1 where the wall
    goes on toward greater numbers."""
    for edge, side in edges:
        cuts = pieces(start, stop, 0.28, 0.4, rng)
        for i, (y0, y1) in enumerate(zip(cuts, cuts[1:])):
            across = sorted((edge - side * 0.008, edge + side * widths[i % 2]))
            stone(part, wall, tuple(across), (y0 + 0.004, y1 - 0.004), (-depths[i % 2], out + rng.uniform(-0.006, 0.006)), mottled(rng, 0.96, 0.12), 0.014)


def build_end_wall(batch, rng):
    """The wall behind the gates with the great mouth of the canal. The Masons have closed it with
    their pale new bricks, and their dam stands before them."""
    wall = Wall("x", END_Z, 1)

    def part_of(material):
        return batch.part("EndWall", material)
    head = arch_outline(0, MOUTH_SPRING_Y, MOUTH_SPRING_Y, MOUTH_R)
    lid, niches = CEILING_Y - 0.02, [(-6.9, SILL_BANK, "patched"), (6.9, SILL_PLATFORM, "blind")]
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


# --- Ceiling -----------------------------------------------------------------------------

def girders():
    """The girders along the hall: z, and whether it is a main one with a buttress at both ends."""
    return [(NEAR_Z - BAY / 2 * i, i % 2 == 0) for i in range(2 * BAYS + 1)]


class Vaults:
    """Vaults have the metres along and across their courses as UV, which the material brick_arch
    asks for. So they are objects of their own."""

    def __init__(self, batch):
        self.batch, self.metres = batch, {}

    def add(self, name, rows, metres, facing, colour):
        patch(self.batch.part(name, "brick_arch"), rows, facing, colour)
        self.metres.setdefault(name, []).extend(m for row in metres for m in row)

    def lay(self):
        """After Batch.build(). The points of an object with one material keep their order."""
        for name, metres in self.metres.items():
            mesh = bpy.data.objects[name].data
            layer = mesh.uv_layers.new(name="Metres")
            layer.uv.foreach_set("vector", [c for loop in mesh.loops for c in metres[loop.vertex_index]])


def arc(width, rise, count):
    """Points (across, up, metres along the arc) of a flat arch from its foot over the crown."""
    radius = ((width / 2) ** 2 + rise ** 2) / (2 * rise)
    half = math.asin(width / 2 / radius)
    return [(width / 2 + radius * math.sin(t), rise - radius + radius * math.cos(t), (t + half) * radius) for t in steps(-half, half, 2 * half / count)]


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
            columns = steps(x0, x1, 0.75)
            sag = 0.012 * noise(i, 0, 0, 3.7)
            rows = [[(x, VAULT_SPRING_Y + up - abs(sag) * smoothstep(0, 1, up), start - across) for x in columns] for across, up, _ in profile]
            metres = [[(x, along + 0.375 * i) for x in columns] for _, _, along in profile]
            vaults.add(f"Ceiling_{third((z0 + z1) / 2)}_{'LMR'[n]}", rows, metres, (0, -1, 0), colour)
        rods = batch.part(f"Girders_{third((z0 + z1) / 2)}", "rust")
        for x in (-7.8, -4.3, -0.9, 2.2, 5.9, 8.4):
            tube(rods, [(x, VAULT_SPRING_Y + 0.055, z0), (x, VAULT_SPRING_Y + 0.05, z1)], 0.013, 4, (0.62, 0.5, 0.44), False)
        # Lime that the water has washed out of the joints.
        salts = batch.part(f"Girders_{third((z0 + z1) / 2)}", "paint")
        for _ in range(9):
            x, share = rng.uniform(LEFT_X + 0.3, RIGHT_X - 0.3), rng.uniform(0.1, 0.9)
            if leak(x, lerp(start, stop, share)) < 0.1:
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
            middle = Frame(((x0 + x1) / 2, 0.0, z))
            tone = tint(rng, (0.62, 0.55, 0.5), 0.08)
            box(part, middle, (0, y + 0.0175, 0), (x1 - x0, 0.035, 2 * half), tone, hide=("-x", "+x"))
            if is_main:
                box(part, middle, (0, y + 0.09, 0), (x1 - x0, 0.14, 0.09), shade(tone, 0.8), hide=("-x", "+x", "-y", "+y"))
        if is_main and END_Z + 0.5 < z < NEAR_Z - 0.5:
            rivets = steps(LEFT_X + 0.4, RIGHT_X - 0.4, 0.26)
            for x in rivets:
                for side in (-1, 1):
                    _rivet(part, (x, y, z + side * half * 0.62), (0, -1, 0), 0.02)


def _rivet(part, at, out, size, tone=(0.7, 0.62, 0.56)):
    """A head of four faces, enough for its size."""
    side = norm(cross(out, (0.31, 0.2, 0.93)))
    up = cross(side, out)
    ring = [add(at, add(mul(side, size * math.cos(t)), mul(up, size * math.sin(t)))) for t in (0, math.pi / 2, math.pi, 1.5 * math.pi)]
    points = ring + [add(at, mul(out, size * 0.6))]
    part.add(points, turned(points, [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], out), shade(tone, 0.9), True)


def build_ironwork(batch, rng):
    """Brackets below the ends of the main girders, chains, a pipe and cables along the walls."""
    tone = (0.6, 0.52, 0.47)
    for z, is_main in girders()[2:-2]:
        if not is_main:
            continue
        for wall_x, side in ((LEFT_X, 1), (RIGHT_X, -1)):
            part, foot = batch.part(f"Girders_{third(z)}", "rust"), wall_x + side * SHAFT_OUT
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
    chain(batch.part("Girders_1", "chain"), (-5.6, GIRDER_Y, lines[1]), 1.5, rng, hook=batch.part("Girders_1", "rust"))
    chain(batch.part("Girders_2", "chain"), (1.7, GIRDER_Y, lines[3]), 2.0, rng, hook=batch.part("Girders_2", "rust"))
    chain(batch.part("Girders_2", "chain"), (1.95, GIRDER_Y, lines[3]), 1.2, rng)
    chain(batch.part("Girders_3", "chain"), (7.6, GIRDER_Y, lines[4]), 1.7, rng, hook=batch.part("Girders_3", "rust"))
    # The cable of the bell goes up through this plate.
    cable = ZONE.nodes["Props/BellPull"][1]
    frame = Frame((float(cable[0]), vault_y(float(cable[2])) - 0.012, float(cable[2])))
    lathe(batch.part("Girders_2", "rust"), frame, [(0.06, 0.05), (0.06, 0.0), (0.17, 0.0), (0.17, 0.05)], 12, tone, False)
    disc(batch.part("Girders_2", "darkness"), Frame(frame(0, 0.03, 0), 0.0), 0.075)
    points = [(x, y, z) for x, y, z in (frame(0.062 * math.cos(t), 0.012, 0.062 * math.sin(t)) for t in steps(0, math.tau, math.tau / 10)[:-1])]
    flat(batch.part("Girders_2", "darkness"), points, (0, -1, 0))

    # The pipe along the wall of the far bank. It has leaked at two joints for years.
    y, x, z0, z1 = 4.92, LEFT_X + 0.17, NEAR_Z + 0.02, END_Z - 0.02
    wall = Wall("z", LEFT_X, 1)
    for a, b in zip(*(lambda c: (c, c[1:]))(cuts_at_thirds(z0, z1))):
        part = batch.part(f"BankWall_{third((a + b) / 2)}", "iron_painted")
        sagging = [(x, y - 0.02 * math.sin(math.pi * ((z - NEAR_Z) / BAY % 1)), z) for z in steps(a, b, 1.4)]
        tube(part, sagging, 0.085, 10, (0.75, 0.75, 0.72), False)
    for z in steps(z0 - 1.05, z1 + 1.0, 2.75):
        part = batch.part(f"BankWall_{third(z)}", "rust")
        tube(part, [(x, y, z - 0.045), (x, y, z + 0.045)], 0.125, 10, (0.66, 0.56, 0.5), smooth=False)
    for i in range(1, BAYS):
        z = NEAR_Z - BAY * i + 0.3
        part = batch.part(f"BankWall_{third(z)}", "rust")
        tube(part, [(LEFT_X, y - 0.1, z), (x, y - 0.1, z), (x + 0.1, y - 0.02, z), (x + 0.1, y + 0.06, z)], 0.014, 5, tone, False)
    # A cable for the lamps along the wall of the platform, on clips.
    wall = Wall("z", RIGHT_X, -1)
    clips = [NEAR_Z - 0.05] + [NEAR_Z - BAY * i + d for i in range(1, BAYS) for d in (0.5, -0.5)] + [END_Z + 0.05]
    for off, slack in ((0.0, 0.05), (0.035, 0.09)):
        for a, b in zip(clips, clips[1:]):
            rope(batch.part(f"PlatformWall_{third((a + b) / 2)}", "cable"), wall(a, 5.06 - off, 0.045), wall(b, 5.06 - off, 0.045), slack, 0.012, 6, 5)
    for z in clips:
        stone(batch.part(f"PlatformWall_{third(z)}", "rust"), wall, (z - 0.012, z + 0.012), (4.99, 5.09), (-0.02, 0.062), 0.7, 0.004)


def vault_y(z):
    """The height of the brick vaults at a place along the hall."""
    for (z0, main0), (z1, main1) in zip(girders(), girders()[1:]):
        if z1 <= z <= z0:
            start, stop = z0 - (MAIN_HALF if main0 else SMALL_HALF) * 0.55, z1 + (MAIN_HALF if main1 else SMALL_HALF) * 0.55
            across = [(start - a, VAULT_SPRING_Y + up) for a, up, _ in arc(start - stop, VAULT_CROWN_Y - VAULT_SPRING_Y, 24)]
            return min(across, key=lambda q: abs(q[0] - z))[1]
    raise ValueError(z)


def chain(part, top, length, rng, hook=None):
    """Links hanging from a girder, with a hook at the end if there is a part for it."""
    x, y, z = top
    pitch, half, wide, wire = 0.082, 0.055, 0.03, 0.008
    tone, turn = tint(rng, (0.7, 0.62, 0.56), 0.1), rng.uniform(0, math.pi)
    count = int(length / pitch)
    for i in range(count):
        angle = turn + (i % 2) * math.pi / 2 + rng.uniform(-0.15, 0.15)
        middle = y - 0.03 - i * pitch
        outline = [(half * math.sin(t), wide * math.cos(t)) for t in steps(0, math.tau, math.tau / 6)]
        tube(part, [(x + v * math.cos(angle), middle + u, z + v * math.sin(angle)) for u, v in outline], wire, 3, tone, False)
    if hook:
        end = y - 0.03 - count * pitch
        bend = [(0.0, 0.0), (0.0, -0.09), (0.05, -0.14), (0.06, -0.2), (0.0, -0.25), (-0.06, -0.21), (-0.065, -0.16)]
        tube(hook, [(x + a, end + b, z) for a, b in bend], [0.013, 0.015, 0.018, 0.019, 0.018, 0.013, 0.006], 6, tone)


# --- Stairs and landing ------------------------------------------------------------------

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


# --- The hideout -------------------------------------------------------------------------

def build_low_walls(batch, rng):
    """Ostap has built two low walls of old bricks against the draught and the eyes of others."""
    bricks = batch.part("Hideout", "brick_wall")
    for name in ("WallNear", "WallFar"):
        start, stop = low(HIDEOUT + name), high(HIDEOUT + name)
        top = stop[1] - 0.075
        solid(bricks, (start[0], start[1] - UNDER, start[2]), (stop[0], top, stop[2]), ["+x", "-z", "+z", "+y"], 0.9, 0.4)
        # The course on top: bricks on edge, some of them lost.
        x = start[0] + 0.02
        while x < stop[0] - 0.05:
            wide = 0.068
            if rng.random() > 0.07:
                stone(bricks, lambda a, b, c: (a, c, b), (x, x + wide), (start[2] + rng.uniform(0, 0.012), stop[2] - rng.uniform(0, 0.012)),
                      (top - 0.01, stop[1] + rng.uniform(-0.012, 0.004)), mottled(rng, 0.92, 0.22), 0.007)
            x += wide + 0.012
    kit = fu.Kit(batch, "Hideout", "HideoutCloth")
    # Things on the walls: nobody can stand there.
    top = high(HIDEOUT + "WallNear")[1]
    middle = (low(HIDEOUT + "WallNear")[2] + high(HIDEOUT + "WallNear")[2]) / 2
    fu.jars(kit, Frame((-6.45, top, middle)), rng, 0.5, 3, 0.05)
    candle(kit, Frame((-8.35, top, middle)), rng)
    tin(kit, Frame((-8.75, top, middle - 0.03), 0.4), rng)
    top = high(HIDEOUT + "WallFar")[1]
    middle = (low(HIDEOUT + "WallFar")[2] + high(HIDEOUT + "WallFar")[2]) / 2
    fu.bucket(kit, Frame((-9.55, top, middle), 0.5), rng, 0.12, 0.21)
    candle(kit, Frame((-6.3, top, middle)), rng)
    tin(kit, Frame((-6.62, top, middle + 0.04), 1.3), rng)


def candle(kit, frame, rng):
    """A stub on a lid. It does not burn."""
    lathe(kit("lamp_metal"), frame, [(0.045, 0.0), (0.055, 0.012), (0.045, 0.006), (0, 0.006)], 10, (0.7, 0.66, 0.6))
    tall = rng.uniform(0.035, 0.08)
    lathe(kit("paint"), frame, [(0.026, 0.004), (0.019, 0.015), (0.017, tall), (0.012, tall - 0.003), (0, tall - 0.004)], 8, (0.95, 0.88, 0.68))
    tube(kit("darkness"), [frame(0, tall - 0.004, 0), frame(0.003, tall + 0.012, 0)], 0.0015, 3)


def tin(kit, frame, rng, r=0.045, h=0.11):
    tone = tint(rng, rng.choice(((0.75, 0.7, 0.62), (0.6, 0.46, 0.38), (0.66, 0.66, 0.6))), 0.1)
    lathe(kit("lamp_metal"), frame, [(r, 0.0), (r, h), (r * 0.93, h), (r * 0.92, 0.02), (0, 0.02)], 12, lambda i, j: shade(tone, 1.0 if i < 3 else 0.35))
    for y in (h * 0.33, h * 0.66):
        lathe(kit("lamp_metal"), frame, [(r, y - 0.004), (r + 0.002, y), (r, y + 0.004)], 12, shade(tone, 0.8))


def book(part_paper, part_cover, frame, size, cover, thick=0.03):
    wide, tall = size
    box(part_cover, frame, (0, thick / 2, 0), (wide, thick, tall), cover, 0.003)
    box(part_paper, frame, (0.006, thick / 2, 0), (wide - 0.006, thick - 0.008, tall - 0.012), (0.8, 0.74, 0.6))


def lantern(kit, frame, rng):
    """A storm lantern that has run dry: no flame, and soot on the glass."""
    tone = tint(rng, (0.62, 0.56, 0.5), 0.05)
    lathe(kit("lamp_metal"), frame, [(0.075, 0.0), (0.08, 0.015), (0.08, 0.05), (0.045, 0.066), (0.04, 0.075)], 12, tone)
    lathe(kit("paint"), frame, [(0.038, 0.072), (0.058, 0.11), (0.052, 0.165), (0.034, 0.2)], 12, lambda i, j: (0.95 - 0.2 * i,) * 3)
    lathe(kit("lamp_metal"), frame, [(0.036, 0.196), (0.062, 0.21), (0.045, 0.235), (0.03, 0.25), (0.0, 0.262)], 12, tone)
    for x in (-1, 1):
        tube(kit("lamp_metal"), [frame(x * 0.075, 0.03, 0), frame(x * 0.092, 0.12, 0), frame(x * 0.06, 0.225, 0)], 0.005, 4, tone, False)
    loop = [frame(0.075 * math.cos(t), 0.22 + 0.1 * math.sin(t), 0.02) for t in steps(0, math.pi, 0.5)]
    tube(kit("lamp_metal"), loop, 0.003, 4, shade(tone, 0.8), False)


def build_bed(batch, rng):
    kit = fu.Kit(batch, "Hideout", "HideoutCloth")
    start, stop = low(HIDEOUT + "BedFrame"), high(HIDEOUT + "BedFrame")
    f = Frame((LEFT_X, BANK_Y, stop[2]), math.pi / 2)
    length, depth, top = stop[2] - start[2], stop[0] - start[0], stop[1] - BANK_Y
    # x runs along the bed, away from the entrance, and z out from the wall. It stands on bricks.
    for x in (0.18, length - 0.2):
        for z in (0.15, depth - 0.15):
            for row in range(3):
                turn = row % 2 == 0
                long, wide = (0.125, 0.06) if turn else (0.06, 0.125)
                for off in (-0.064, 0.064):
                    place = (x + (0 if turn else off), 0.0, z + (off if turn else 0))
                    g = f.moved(*place, rng.uniform(-0.06, 0.06))
                    stone(kit("brick_wall"), lambda a, b, c, g=g: g(a, c, b), (-long, long), (-wide, wide),
                          (0.066 * row, 0.066 * row + 0.063), mottled(rng, 0.9, 0.18), 0.006)
    boards = [0.0]
    while boards[-1] < depth - 0.1:
        boards.append(min(boards[-1] + rng.uniform(0.13, 0.2), depth))
    for z0, z1 in zip(boards, boards[1:]):
        box(kit("wood"), f, (length / 2, top - 0.02, (z0 + z1) / 2), (length - 0.02, 0.035, z1 - z0 - 0.008), fu.wood(rng), 0.004)
    for x in (0.06, length - 0.06):
        box(kit("wood_dark"), f, (x, top - 0.085, depth / 2), (0.09, 0.1, depth - 0.04), (0.6, 0.54, 0.48))
    box(kit("wood"), f, (length / 2, top - 0.05, depth - 0.015), (length, 0.13, 0.028), fu.wood(rng), 0.006)
    # A straw mattress in sailcloth, a pillow, two blankets.
    cover = (0.66, 0.58, 0.44)
    phase = rng.uniform(0, 6)

    def straw(x, z):
        """The height of the mattress above the boards. x and z are metres from its corner."""
        edge = min(x, length - x, z, depth - z)
        lump = 0.012 * math.sin(11 * x / length + phase) * math.sin(5 * z / depth + 1) + 0.008 * math.sin(23 * x / length + 7 * z / depth)
        return 0.02 + (0.115 + lump) * smoothstep(0.0, 0.07, edge), lump

    def ticking(u, v):
        x, z = 0.03 + u * (length - 0.06), 0.02 + v * (depth - 0.05)
        up, lump = straw(x, z)
        return f(x, top + up, z), shade(cover, 0.85 + 5 * lump)
    grid(kit("sailcloth"), ticking, steps(0, 1, 1 / 18), steps(0, 1, 1 / 10))
    cloth.cushion(kit("laundry"), f.moved(0.27, top + 0.125, depth / 2 - 0.02, 0.12), 0.42, 0.13, 0.66, (0.62, 0.57, 0.48), 12)

    ph = [rng.uniform(0, 6) for _ in range(5)]

    def blanket(x0, x1, z0, over, lift, colour, skew=0.0):
        """It lies on the mattress everywhere, in low folds, and hangs over the front by `over`. All
        have the same folds, so that each lies on the one below it."""
        rows = steps(z0, depth - 0.045, 0.11)
        hang = [over * t for t in (0.06, 0.3, 0.65, 1.0)]

        def fold(x, z):
            ridge = math.sin(9 * x + 5 * z + ph[0]) + 0.7 * math.sin(17 * x - 6 * z + ph[1]) + 0.5 * math.sin(4 * x + 13 * z + ph[2])
            return 0.022 * max(0.0, ridge * 0.55) ** 1.5

        def surface(u, row):
            if row < len(rows):
                z = rows[row]
                x = lerp(x0, x1, u) + skew * z / depth
                y, d = max(straw(x, z)[0], 0.12) + lift + fold(x, z), 0.0
            else:
                x, d = lerp(x0, x1, u) + skew, hang[row - len(rows)]
                wave = math.sin(8 * x + ph[3]) + 0.5 * math.sin(19 * x + ph[4])
                z = depth + 0.006 + lift * 0.9 + 0.009 * (1 + wave) * smoothstep(0.0, 0.12, d)
                y = 0.118 + lift + fold(x, depth) - d * (1 + 0.08 * math.sin(3 * x + ph[1]))
            hem = 0.75 if row in (0, len(rows) + 3) or u in (0.0, 1.0) else 1.0
            return f(x, top + y, z), shade(colour, hem * (0.82 + 14 * fold(x, z)))
        us = steps(0, 1, 0.07 / (x1 - x0))
        grid(kit("sailcloth"), surface, us, range(len(rows) + 4))
    blanket(0.6, length - 0.02, 0.0, 0.3, 0.018, (0.42, 0.36, 0.29))
    # The cover is turned down where he gets in, with its pale lining out.
    blanket(0.56, 0.78, 0.0, 0.26, 0.032, (0.66, 0.6, 0.48))
    blanket(1.28, 1.98, 0.14, 0.2, 0.034, (0.5, 0.26, 0.2), 0.06)
    # Under it: his trunk and boots.
    fu.trunk(kit, f.moved(1.1, 0.0, 0.45), rng, 0.8, 0.42, 0.24)
    fu.boots(kit, f.moved(0.52, 0.0, 0.68, 0.1), rng)
    for i in range(5):
        g = f.moved(1.78, 0.05 + 0.085 * (i // 3), 0.35 + 0.1 * (i % 3) + 0.05 * (i // 3), 0.0)
        tube(kit("wood"), [g(-0.18, 0, 0), g(0.16, 0, 0.01)], rng.uniform(0.038, 0.05), 6, tint(rng, (0.7, 0.6, 0.48), 0.18), smooth=False)


def build_table(batch, rng):
    kit = fu.Kit(batch, "Hideout", "HideoutCloth")
    start, stop = low(HIDEOUT + "Table"), high(HIDEOUT + "Table")
    middle = ((start[0] + stop[0]) / 2, BANK_Y, (start[2] + stop[2]) / 2)
    f = Frame(middle, math.pi / 2)
    length, depth = stop[2] - start[2], stop[0] - start[0]
    top = fu.table(kit, f, rng, length, depth, stop[1] - BANK_Y, "wood_dark", 0.004)
    fu.crate(kit, f.moved(-0.32, 0, 0.0), rng, 0.52, 0.34, 0.5, False)
    fu.lumps(kit, "clay", f.moved(-0.32, 0.12, 0.0), rng, 0.2, 11, 0.13, [(0.8, 0.7, 0.5), (0.66, 0.56, 0.42)])
    fu.bucket(kit, f.moved(0.3, 0, 0.12), rng, 0.17, 0.3)
    on = f.moved(0, top, 0)
    lantern(kit, on.moved(-0.5, 0, -0.2, 0.3), rng)
    # The book in which he counts the pressure, open, with a pencil.
    page, ink = kit("paper"), kit("paint")
    g = on.moved(0.12, 0.0, 0.1, 0.12)
    box(kit("wood_dark"), g, (0, 0.006, 0), (0.43, 0.01, 0.29), (0.42, 0.3, 0.24))
    for side in (-1, 1):
        def leaf(u, v, s=side):
            return g(s * u * 0.2, 0.012 + 0.03 * math.sin(math.pi * min(1.0, u * 1.25 + 0.05)) ** 0.7 * (1 - 0.45 * u), (v - 0.5) * 0.27), (0.86, 0.8, 0.64)
        grid(page, leaf if side > 0 else (lambda u, v: leaf(1 - u, v)), steps(0, 1, 1 / 7), steps(0, 1, 0.5))
        for row in range(9):
            for column in range(4):
                if rng.random() < 0.82 and not (side > 0 and row > 5):
                    u = 0.2 + 0.19 * column
                    p = leaf(u, 0.12 + 0.088 * row)[0]
                    q = leaf(u + rng.uniform(0.06, 0.13), 0.12 + 0.088 * row)[0]
                    beam(ink, add(p, (0, 0.0015, 0)), add(q, (0, 0.0015, 0)), 0.004, 0.0012, ends=False)
    tube(kit("wood"), [on(0.36, 0.006, 0.12), on(0.5, 0.006, 0.05)], 0.0045, 5, (0.8, 0.5, 0.3))
    for x, z, r, h in ((-0.3, -0.27, 0.045, 0.11), (-0.18, -0.29, 0.04, 0.085), (0.6, -0.3, 0.05, 0.13)):
        tin(kit, on.moved(x, 0, z, rng.uniform(0, 3)), rng, r, h)
    candle(kit, on.moved(0.46, 0, -0.17), rng)
    lathe(kit("paint"), on.moved(-0.17, 0, 0.24), [(0.035, 0), (0.04, 0.08), (0.036, 0.08), (0.034, 0.01), (0, 0.01)], 10, (0.44, 0.48, 0.46))
    # Tools: a spanner, a hammer, a file.
    iron, wood = kit("iron"), kit("wood")
    beam(iron, on(0.16, 0.012, -0.28), on(0.4, 0.012, -0.32), 0.026, 0.012, (0.72, 0.68, 0.62), 0.003)
    box(iron, on.moved(0.42, 0.012, -0.325, 0.16), (0, 0, 0), (0.06, 0.016, 0.062), (0.72, 0.68, 0.62), 0.004)
    beam(wood, on(-0.62, 0.016, 0.3), on(-0.36, 0.016, 0.33), 0.022, 0.026, (0.7, 0.56, 0.4), 0.004)
    box(iron, on.moved(-0.35, 0.02, 0.33, -0.1), (0, 0, 0), (0.035, 0.036, 0.11), (0.66, 0.6, 0.55), 0.005)
    beam(iron, on(0.56, 0.006, 0.3), on(0.62, 0.006, 0.12), 0.016, 0.006, (0.6, 0.55, 0.5))


def build_stove(batch, rng):
    """A hearth of old bricks with an iron top. The door with the fire is stove.tscn, in the middle of
    the side toward the channel; nothing here stands out there."""
    kit = fu.Kit(batch, "Hideout", "HideoutCloth")
    start, stop = low(HIDEOUT + "Stove"), high(HIDEOUT + "Stove")
    middle, front = (start[2] + stop[2]) / 2, stop[0] - 0.02
    top = stop[1] - 0.045
    sooty = (0.86, 0.8, 0.76)

    def burnt(p):
        """Black around the door and below the plate."""
        door = math.hypot((p[2] - middle) * 0.9, (p[1] - 0.98) * 1.2) if p[0] > front - 0.01 else 1.0
        k = (0.95 + 0.2 * noise(*p, 1.6)) * (1 - 0.6 * smoothstep(0.5, 0.2, door)) * (1 - 0.35 * smoothstep(top - 0.2, top, p[1]))
        return tuple(c * k for c in sooty)
    solid(kit("zone_6_hearth"), (start[0] - 0.1, BANK_Y - UNDER, start[2]), (front, top, stop[2]), ["+x", "-z", "+z"], burnt, 0.12)
    rust, tone = kit("rust"), (0.52, 0.45, 0.42)
    for z in (start[2], stop[2]):
        # Angle irons on the corners, and a strap below the plate.
        side = 1 if z > middle else -1
        box(rust, Frame((front, 0, z)), (0.004, (BANK_Y + top) / 2, -side * 0.028), (0.01, top - BANK_Y, 0.06), tone, hide=("-x", "-y", "+y"))
        box(rust, Frame((front, 0, z)), (-0.028, (BANK_Y + top) / 2, side * 0.004), (0.06, top - BANK_Y, 0.01), tone, hide=("-y", "+y"))
    box(rust, Frame((front, 0, middle)), (0.006, 1.12, 0), (0.01, 0.04, stop[2] - start[2]), tone, hide=("-x",))
    box(rust, Frame((front, 0, middle)), (0.008, 0.41, 0), (0.018, 0.12, 0.24), shade(tone, 1.15), 0.004)
    plate = kit("iron")
    f = Frame(((start[0] + stop[0]) / 2, stop[1], middle), math.pi / 2)
    box(plate, f, (0, -0.0225, 0.0), (stop[2] - start[2] + 0.03, 0.045, stop[0] - start[0] + 0.02), (0.42, 0.38, 0.36), 0.008)
    for r in (0.15, 0.09):
        lathe(plate, f.moved(0.2, 0.0, 0.18), [(r, 0.0), (r - 0.004, 0.005), (r - 0.014, 0.005), (r - 0.018, 0.0)], 16, (0.6, 0.52, 0.46))
    fu.kettle(kit, f.moved(0.2, 0.004, 0.18, 2.2), rng)
    fu.pot(kit, f.moved(-0.24, 0.0, 0.14, 0.4), rng, 0.12, True, 12)
    tube(kit("wood"), [f(-0.38, 0.012, -0.25), f(-0.05, 0.012, -0.32)], 0.011, 5, (0.66, 0.54, 0.4))

    # The pipe goes up through the vault. Its joints leak smoke.
    foot, pipe_top = stop[1] - 0.02, vault_y(PIPE_Z)
    joints = [foot, 2.1, 3.6, 5.1, 6.6, pipe_top + 0.05]
    lean = {foot: 0.0, 2.1: 0.012, 3.6: -0.01, 5.1: 0.014, 6.6: 0.0, joints[-1]: 0.0}
    for a, b in zip(joints, joints[1:]):
        dark = 0.62 if a < 3 else 0.8
        tube(rust, [(PIPE_X + lean[a], a, PIPE_Z), (PIPE_X + lean[b], b, PIPE_Z)], 0.082, 14, (0.66 * dark, 0.55 * dark, 0.5 * dark), False)
        if a > foot:
            tube(rust, [(PIPE_X + lean[a], a - 0.05, PIPE_Z), (PIPE_X + lean[a], a + 0.05, PIPE_Z)], 0.093, 14, (0.5, 0.42, 0.38), smooth=False)
    tube(rust, [(PIPE_X, foot, PIPE_Z), (PIPE_X, foot + 0.07, PIPE_Z)], 0.115, 14, (0.4, 0.35, 0.33), smooth=False)
    tube(rust, [(PIPE_X, pipe_top - 0.02, PIPE_Z), (PIPE_X, pipe_top + 0.04, PIPE_Z)], 0.16, 14, (0.45, 0.38, 0.35), smooth=False)
    for y in (3.3, 6.1):
        beam(rust, (LEFT_X - 0.02, y, PIPE_Z), (PIPE_X - 0.09, y, PIPE_Z), 0.03, 0.012, tone, ends=False)
        tube(rust, [(PIPE_X, y - 0.02, PIPE_Z), (PIPE_X, y + 0.02, PIPE_Z)], 0.09, 14, tone, False, False)


def tally(part, wall, a0, a1, b0, b1, count, rng, level=1.0, tall=0.1):
    """Chalk strokes, a day each, crossed out by fives. They end in the middle of a row."""
    a, b = a0, b1
    for group in range(count):
        level_here = level * rng.uniform(0.7, 1.0)
        for i in range(5):
            if i < 4:
                x = a + 0.019 * i + rng.uniform(-0.003, 0.003)
                start, stop = (x + rng.uniform(-0.006, 0.006), b - tall * rng.uniform(0.9, 1.08)), (x, b + rng.uniform(-0.01, 0.01))
            else:
                start, stop = (a - 0.014, b - tall * 0.78), (a + 0.071, b - tall * 0.2)
            along = norm((stop[0] - start[0], stop[1] - start[1], 0))
            wide = rng.uniform(0.0028, 0.0048)
            side = (-along[1] * wide, along[0] * wide)
            points = [wall(start[0] - side[0], start[1] - side[1], 0.004), wall(stop[0] - side[0] * 0.6, stop[1] - side[1] * 0.6, 0.004),
                      wall(stop[0] + side[0] * 0.6, stop[1] + side[1] * 0.6, 0.004), wall(start[0] + side[0], start[1] + side[1], 0.004)]
            flat(part, points, wall.normal, lambda p, k=level_here: (0.95 * k, 0.94 * k, 0.88 * k))
        a += rng.uniform(0.118, 0.132)
        if a > a1 - 0.08:
            a, b = a0 + rng.uniform(-0.01, 0.02), b - tall - rng.uniform(0.035, 0.05)
            if b - tall < b0:
                return


def build_alcove(batch, rng):
    """What must stay dry lies in the blind arch above the bed, higher than any surge: books, tins,
    and on the wall the map of the drains, drawn by himself."""
    middle = NEAR_Z - BAY * 2.5
    kit = fu.Kit(batch, "Hideout", "HideoutCloth")
    depth = ARCH_DEPTH["alcove"]
    # x runs away from the entrance, z out of the wall. The sill is a shelf.
    f = Frame((LEFT_X - depth, SILL_BANK, middle), math.pi / 2)
    covers = [(0.42, 0.24, 0.18), (0.25, 0.3, 0.28), (0.5, 0.42, 0.28), (0.24, 0.22, 0.26), (0.4, 0.3, 0.2), (0.3, 0.34, 0.24)]
    x = -1.12
    while x < -0.5:
        thick, tall, wide = rng.uniform(0.022, 0.05), rng.uniform(0.19, 0.27), rng.uniform(0.13, 0.17)
        cover = tint(rng, rng.choice(covers), 0.15)
        box(kit("paint"), f, (x + thick / 2, tall / 2, 0.03 + wide / 2), (thick, tall, wide), cover, 0.003)
        box(kit("paper"), f, (x + thick / 2, tall - 0.003, 0.03 + wide / 2), (thick - 0.008, 0.008, wide - 0.008), (0.75, 0.68, 0.52))
        x += thick + 0.003
    g = f.moved(-0.3, 0.0, 0.13, 0.25)
    for i in range(3):
        book(kit("paper"), kit("paint"), g.moved(0, 0.034 * i, 0, rng.uniform(-0.25, 0.25)), (0.17, 0.23), tint(rng, rng.choice(covers), 0.15))
    fu.jars(kit, f.moved(0.12, 0, 0.13), rng, 0.45, 4, 0.02)
    for i in range(4):
        tin(kit, f.moved(0.46 + 0.1 * i, 0, 0.12 + 0.03 * (i % 2)), rng, 0.042, rng.uniform(0.08, 0.13))
    lantern(kit, f.moved(0.98, 0, 0.13, 0.8), rng)

    # The map: the loop of the drains as he knows it, two sheets pinned with nails.
    wall = Wall("z", LEFT_X - depth, 1)

    def at(u, v, out=0.0):
        """u to the right as the reader sees it, v up."""
        return wall(middle - u, 3.92 + v, out + 0.016 + 0.006 * math.sin(3 * u + 5 * v))
    rows = [[at(u, v) for u in steps(-0.62, 0.62, 0.16)] for v in steps(-0.42, 0.42, 0.21)]

    def aged(p):
        k = 0.8 + 0.18 * noise(p[0], p[1] * 2, p[2] * 2, 1.4)
        return k, k * 0.95, k * 0.8
    patch(kit("paper"), rows, wall.normal, aged)

    def line(points, wide, red=False):
        # Thick enough to be a drawing from across the water.
        part, wide = kit("paint"), wide * 1.5
        for (u0, v0), (u1, v1) in zip(points, points[1:]):
            along = norm((u1 - u0, v1 - v0, 0))
            side = (-along[1] * wide / 2, along[0] * wide / 2)
            quad = [at(u0 - side[0], v0 - side[1], 0.003), at(u1 - side[0], v1 - side[1], 0.003),
                    at(u1 + side[0], v1 + side[1], 0.003), at(u0 + side[0], v0 + side[1], 0.003)]
            flat(part, quad, wall.normal, lambda p: (1.0, 0.16, 0.1) if red else (0.2, 0.2, 0.24))

    def room(u, v, wide, tall):
        # Rooms are shaded with a thin brown wash.
        flat(kit("paper"), [at(u, v, 0.0015), at(u + wide, v, 0.0015), at(u + wide, v + tall, 0.0015), at(u, v + tall, 0.0015)], wall.normal,
             lambda p: (0.6, 0.47, 0.33))
        line([(u, v), (u + wide, v), (u + wide, v + tall), (u, v + tall), (u, v)], 0.007)
    room(-0.12, -0.1, 0.36, 0.17)
    line([(0.24, -0.01), (0.4, 0.0), (0.5, 0.06), (0.58, 0.05)], 0.011)
    line([(0.24, -0.03), (0.41, -0.02), (0.52, 0.04), (0.58, 0.03)], 0.005)
    line([(-0.12, -0.02), (-0.3, -0.015), (-0.36, -0.02)], 0.011)
    line([(-0.12, 0.04), (-0.2, 0.09), (-0.33, 0.085), (-0.36, 0.04)], 0.006)
    room(-0.54, -0.1, 0.18, 0.15)
    line([(-0.54, -0.03), (-0.6, -0.05)], 0.02, True)
    line([(-0.1, 0.27), (0.02, 0.16), (0.06, 0.07)], 0.005)
    line([(0.3, 0.33), (0.24, 0.2), (0.17, 0.07)], 0.005)
    line([(0.1, -0.1), (0.13, -0.22), (0.05, -0.34)], 0.005)
    line([(-0.45, -0.1), (-0.42, -0.24), (-0.3, -0.33)], 0.005)
    for i in range(7):
        line([(-0.09 + 0.05 * i, -0.02), (-0.06 + 0.05 * i, -0.012)], 0.004)
    for t in steps(0, math.tau, math.tau / 14)[:-1]:
        line([(-0.45 + 0.13 * math.cos(t), -0.025 + 0.12 * math.sin(t)), (-0.45 + 0.13 * math.cos(t + 0.4), -0.025 + 0.12 * math.sin(t + 0.4))], 0.007, True)
    for u, v in ((-0.6, 0.4), (0.6, 0.4), (0.0, 0.405), (-0.59, -0.4), (0.6, -0.39)):
        tube(kit("rust"), [at(u, v, -0.01), at(u, v, 0.014)], 0.008, 6, (0.7, 0.6, 0.5))

    # His coat hangs over the bed on a nail, and beside it a bag.
    peg = Wall("z", LEFT_X, 1)
    for z, y in ((-85.4, 2.34), (-86.75, 2.2)):
        tube(kit("rust"), [peg(z, y, -0.02), peg(z, y + 0.03, 0.09)], 0.007, 5, (0.6, 0.5, 0.44))
    long_coat(kit, Frame((LEFT_X + 0.1, 2.28, -85.4), math.pi / 2), rng)
    haversack(kit, Frame((LEFT_X + 0.02, 1.62, -86.75), math.pi / 2), 0.6)


def long_coat(kit, f, rng):
    """An old watchman's coat on a nail: the shoulders have sunk, the front stands open."""
    colour, phase = (0.72, 0.62, 0.45), rng.uniform(0, 6)
    # Rings from the collar down: height, half width, half depth.
    rings = ((0.03, 0.055, 0.035), (-0.03, 0.09, 0.05), (-0.09, 0.15, 0.062), (-0.17, 0.195, 0.072), (-0.34, 0.19, 0.08), (-0.55, 0.182, 0.078),
             (-0.6, 0.18, 0.076), (-0.75, 0.2, 0.082), (-0.95, 0.225, 0.088), (-1.14, 0.24, 0.092))
    # Around the body from one edge of the front to the other. The gap between them widens downward.
    count = 26

    def cloth_at(u, i):
        y, half, deep = rings[i]
        gap = 0.06 + 0.2 * smoothstep(0.0, -1.1, y)
        a = math.pi / 2 + gap + u * (math.tau - 2 * gap)
        fold = 0.016 * math.sin(7 * a + phase) * smoothstep(-0.2, -1.1, y) + 0.007 * math.sin(11 * a + 6 * y)
        x, z = (half + fold) * math.cos(a), (deep + fold) * math.sin(a)
        lit = 0.86 + 9 * fold - (0.16 if i in (5, 6) else 0.0) - 0.12 * smoothstep(-0.8, -1.14, y)
        return f(x, y - 0.35 * abs(x) * smoothstep(-0.2, 0.0, y), z), shade(colour, lit)
    grid(kit("coat"), cloth_at, steps(0, 1, 1 / count), range(len(rings)))
    # The dark lining seen through the open front.
    rows = [[f(s * half * 0.6, y, deep * 0.35) for s in (-1, 0, 1)] for y, half, deep in rings[1:]]
    points = [p for row in rows for p in row]
    faces = [(r * 3 + c, r * 3 + c + 1, r * 3 + c + 4, r * 3 + c + 3) for r in range(len(rows) - 1) for c in (0, 1)]
    kit("coat").add(points, turned(points, faces, (1, 0, 0)), (0.46, 0.37, 0.28))
    # Lapels, a collar, the flaps of two pockets and the buttons that are left.
    for side in (-1, 1):
        lapel = [f(side * 0.02, -0.02, 0.066), f(side * 0.105, -0.05, 0.062), f(side * 0.13, -0.2, 0.088), f(side * 0.05, -0.36, 0.096)]
        kit("coat").add(lapel, turned(lapel, [(0, 1, 2, 3)], (1, 0, 0)), shade(colour, 1.06))
        flap = [f(side * 0.075, -0.72, 0.105), f(side * 0.185, -0.7, 0.078), f(side * 0.19, -0.76, 0.082), f(side * 0.078, -0.785, 0.11)]
        kit("coat").add(flap, turned(flap, [(0, 1, 2, 3)], (1, 0, 0)), shade(colour, 1.08))
        # The sleeves hang down before the sides, a little bent.
        arm = [(side * 0.165, -0.1, 0.0, 0.05, 0.05), (side * 0.205, -0.2, 0.012, 0.062, 0.058), (side * 0.222, -0.42, 0.03, 0.058, 0.054),
               (side * 0.215, -0.6, 0.05, 0.052, 0.05), (side * 0.2, -0.73, 0.07, 0.056, 0.048)]
        cloth.hung_tube(kit("coat"), f, arm, 9, shade(colour, 0.94), 0.005, phase + side, 2)
    collar = [(0.0, 0.055, 0.0, 0.075, 0.052), (0.0, 0.0, 0.006, 0.105, 0.07)]
    cloth.hung_tube(kit("coat"), f, collar, 10, shade(colour, 0.8))
    for y in (-0.42, -0.66, -0.84):
        lathe(kit("lamp_metal"), Frame(f(0.075, y, 0.1)), [(0.011, -0.004), (0.011, 0.004), (0, 0.006)], 6, (0.8, 0.72, 0.5))


def haversack(kit, f, strap):
    """A flat bag of sailcloth with a flap and two buckles, on its strap."""
    colour, leather = (0.5, 0.46, 0.32), (0.4, 0.26, 0.17)
    rings = ((0.0, 0.135, 0.02), (0.012, 0.16, 0.04), (0.06, 0.168, 0.052), (0.15, 0.165, 0.048), (0.23, 0.158, 0.034), (0.262, 0.15, 0.018), (0.264, 0.0, 0.0))

    def outline(u, deep, half, out=0.0):
        a = u * math.tau
        c, s = math.cos(a), math.sin(a)
        return (half + out) * math.copysign(abs(c) ** 0.45, c), (deep + out) * math.copysign(abs(s) ** 0.6, s)

    def body(u, i):
        y, half, deep = rings[i]
        x, z = outline(u, deep, half)
        return f(x, y + 0.006 * math.sin(20 * x), z + 0.055), shade(colour, 0.8 + 0.8 * y)
    grid(kit("sailcloth"), body, steps(0, 1, 1 / 20), range(len(rings)))

    def flap(u, v):
        x = lerp(-0.158, 0.158, u)
        y = 0.268 - 0.17 * v * (1 - 0.18 * abs(2 * u - 1) ** 4)
        deep = lerp(0.02, 0.056, smoothstep(0.0, 0.5, v)) * (1 - 0.45 * abs(2 * u - 1) ** 5)
        return f(x, y, 0.055 + deep + 0.004), shade(colour, 1.08 - 0.12 * v)
    grid(kit("sailcloth"), flap, steps(0, 1, 0.1), steps(0, 1, 0.2))
    for x in (-0.085, 0.085):
        beam(kit("coat"), f(x, 0.2, 0.119), f(x, 0.065, 0.117), 0.022, 0.004, leather, up=(1.0, 0, 0))
        box(kit("lamp_metal"), f, (x, 0.092, 0.121), (0.032, 0.026, 0.005), (0.7, 0.62, 0.45))
    for side in (-1, 1):
        way = [f(side * 0.155, 0.2, 0.05), f(side * 0.15, 0.27, 0.05), f(side * 0.08, 0.27 + 0.6 * (strap - 0.27), 0.05), f(side * 0.004, strap, 0.05)]
        for a, b in zip(way, way[1:]):
            beam(kit("sailcloth"), a, b, 0.004, 0.032, shade(colour, 0.85), up=(1.0, 0, 0), ends=False)


def build_loft(batch, rng):
    """The boards on which he waits until the water has gone, with the days of his life here."""
    kit = fu.Kit(batch, "Loft", "LoftCloth")
    start, stop = low(HIDEOUT + "Loft"), high(HIDEOUT + "Loft")
    x = start[0]
    wood, dark = kit("wood"), kit("wood_dark")
    while x < stop[0] - 0.03:
        wide = min(rng.uniform(0.17, 0.25), stop[0] - x)
        wide = stop[0] - x if stop[0] - x - wide < 0.08 else wide
        ends = rng.uniform(0, 0.02), rng.uniform(0, 0.02)
        box(wood, Frame((x + wide / 2, stop[1] - 0.02 + rng.uniform(-0.004, 0.003), (start[2] + stop[2]) / 2 + ends[0] - ends[1])), (0, 0, 0),
            (wide - 0.01, 0.04, stop[2] - start[2] - ends[0] - ends[1]), fu.wood(rng), 0.004)
        for z in (start[2] + 0.1, start[2] + 1.0, stop[2] - 1.0, stop[2] - 0.1):
            for off in (-0.05, 0.05):
                _rivet(kit("iron"), (x + wide / 2 + off, stop[1] - 0.001, z), (0, 1, 0), 0.007, (0.5, 0.45, 0.4))
        x += wide
    posts = [BLOCKS[HIDEOUT + n].center for n in ("LoftPostNear", "LoftPostFar")]
    for z in (float(posts[0][2]), start[2] + 1.0, stop[2] - 1.0, float(posts[1][2])):
        beam(dark, (start[0] - 0.05, stop[1] - 0.115, z), (stop[0] - 0.02, stop[1] - 0.115, z), 0.11, 0.15, tint(rng, (0.72, 0.64, 0.56), 0.1), 0.008)
    front = float(posts[0][0])
    beam(dark, (front, stop[1] - 0.2 - 0.05, start[2] + 0.02), (front, stop[1] - 0.25, stop[2] - 0.02), 0.13, 0.14, (0.66, 0.58, 0.5), 0.01)
    for px, _, pz in posts:
        beam(dark, (px, BANK_Y - 0.03, pz), (px + 0.008, stop[1] - 0.2, pz), 0.165, 0.165, tint(rng, (0.7, 0.62, 0.54), 0.08), 0.016)
        box(kit("rust"), Frame((px, BANK_Y + 0.09, pz)), (0, 0, 0), (0.178, 0.05, 0.178), (0.6, 0.5, 0.44))
        toward = 1 if pz < -94 else -1
        beam(dark, (px, BANK_Y + OVERHEAD, pz + toward * 0.07), (px, stop[1] - 0.24, pz + toward * 0.36), 0.07, 0.08, (0.62, 0.54, 0.46), 0.006)
    # The boards on which the rungs sit.
    ladder = low(HIDEOUT + "LoftLadderBoards"), high(HIDEOUT + "LoftLadderBoards")
    z, across = ladder[0][2], (ladder[1][2] - ladder[0][2]) / 4
    for i in range(4):
        box(wood, Frame((ladder[1][0] - 0.02, (ladder[0][1] + ladder[1][1]) / 2, z + across * (i + 0.5))), (0, 0, 0),
            (0.038, ladder[1][1] - ladder[0][1] - rng.uniform(0, 0.03), across - rng.uniform(0.006, 0.014)), fu.wood(rng), 0.005)
    for y in (0.62, 1.55, 2.45):
        beam(dark, (ladder[0][0] + 0.03, y, z + 0.02), (ladder[0][0] + 0.03, y, ladder[1][2] - 0.02), 0.045, 0.1, (0.6, 0.52, 0.45), 0.006)

    # A mat and a folded blanket, thin enough to walk over, and a tin plate.
    f = Frame((LEFT_X + 0.08, stop[1] + 0.002, stop[2] - 0.08), math.pi / 2)

    def mat(u, v):
        edge = smoothstep(0, 0.05, min(u, 1 - u, v, 1 - v))
        k = 0.72 + 0.22 * smoothstep(-0.2, 0.4, math.sin(22 * v)) + 0.1 * math.sin(6 * u + 3 * v)
        return f(u * 1.75, 0.008 + 0.026 * edge + 0.005 * math.sin(9 * u + 4 * v), v * 0.72), shade((0.56, 0.47, 0.33), k)
    grid(kit("sailcloth"), mat, steps(0, 1, 1 / 12), steps(0, 1, 1 / 20))
    lathe(kit("lamp_metal"), f.moved(2.05, 0, 0.25), [(0.075, 0), (0.11, 0.016), (0.106, 0.018), (0.07, 0.005), (0, 0.005)], 14, (0.7, 0.66, 0.6))
    # The strokes: the old ones in the blind arch beside the loft, the new ones on the wall by the bed.
    middle = NEAR_Z - BAY * 4.5
    chalk = kit("paint")
    tally(chalk, Wall("z", LEFT_X - ARCH_DEPTH["alcove"], 1), middle + 0.12, middle + ARCH_R - 0.06, 3.2, 4.72, 80, rng)
    tally(chalk, Wall("z", LEFT_X, 1), stop[2] + 0.28, stop[2] + 0.98, 3.25, 4.6, 48, rng, 0.9)
    tally(batch.part("Hideout", "paint"), Wall("z", LEFT_X, 1), -88.62, -87.45, 1.25, 2.05, 37, rng, 0.8)
    # A coil of rope hangs below the loft, over her head.
    rope_part, tone = kit("rope"), (0.62, 0.53, 0.4)
    for k in range(9):
        wide, tall, off = 0.135 + rng.uniform(-0.012, 0.016), 0.115 + rng.uniform(-0.01, 0.012), rng.uniform(-0.01, 0.01)
        tilt = rng.uniform(-0.03, 0.03)
        loop = [(-8.7 + wide * math.cos(t) + off, 2.66 + tall * math.sin(t), -93.4 + 0.018 * (k % 5) + 0.012 * (k // 5) + tilt * math.cos(t))
                for t in steps(0, math.tau, math.tau / 14)]
        tube(rope_part, loop, 0.0105, 5, tint(rng, tone, 0.14), False)
    for t in (0.35, 2.7):
        x, y = -8.7 + 0.135 * math.cos(t), 2.66 + 0.115 * math.sin(t)
        tube(rope_part, [(x, y, -93.425), (x, y, -93.31)], 0.032, 8, shade(tone, 0.8), smooth=False)


def flood_debris(batch, rng):
    """Straw, twigs and rags that a surge has left where they caught, on the stones of the band."""
    wall = Wall("z", LEFT_X, 1)
    for _ in range(11):
        z = rng.uniform(END_Z + 0.5, NEAR_Z - 0.5)
        if -92.4 < z < -84.6 or any(abs(z - lip_z) < ARCH_R + 0.35 for _, _, lip_z in OVERFLOWS.values()):
            continue
        part = batch.part(f"BankWall_{third(z)}", "rope")
        for _ in range(rng.randint(5, 10)):
            a, long = z + rng.gauss(0, 0.16), rng.uniform(0.1, 0.35)
            lean = rng.uniform(-0.5, 0.5)
            start = wall(a, 2.845 + rng.uniform(0.0, 0.03), rng.uniform(0.01, 0.055))
            droop = rng.uniform(-0.02, 0.14)
            tube(part, [start, add(start, (0.02, 0.008 - droop * 0.2, long * 0.5 * lean + 0.05)), add(start, (0.035, -droop, long * lean + 0.08))],
                 rng.uniform(0.002, 0.005), 3, tint(rng, (0.52, 0.44, 0.3), 0.2), False)
    for z in (-79.6, -97.8):
        f, tone = Frame(wall(z, 2.86, 0.05), math.pi / 2), (0.42, 0.38, 0.3)
        phase = rng.uniform(0, 6)

        def rag(u, v):
            fold = math.sin(9 * u + phase)
            point = f((u - 0.5) * 0.42 * (1 - 0.3 * v), 0.012 - v * (0.22 + 0.08 * math.sin(5 * u + phase)), 0.022 + 0.03 * fold * v)
            return point, shade(tone, 0.8 + 0.2 * fold)
        grid(batch.part(f"BankWall_{third(z)}", "sailcloth"), rag, steps(0, 1, 1 / 8), steps(0, 1, 0.25))


def build():
    STREAKS.clear()
    batch = Batch()
    vaults = Vaults(batch)
    # Each part has random numbers of its own, so that a change in one does not move the others.
    for number, make in enumerate((build_channel, build_channel_walls, build_far_bank, build_platform, build_side_walls, build_near_wall,
                                   build_end_wall, build_ironwork, build_low_walls, build_bed, build_table, build_stove, build_alcove,
                                   build_loft, flood_debris)):
        make(batch, random.Random(600 + number))
    build_ceiling(batch, vaults, random.Random(650))
    build_stairs(batch, vaults, random.Random(651))
    batch.build()
    vaults.lay()
    triangles = batch.triangles()
    print(f"[poltva] zone_6: {sum(triangles.values())} triangles in {len(triangles)} objects")
    common.split_for_lamps(ZONE.lamps(zone_blocks.read("zone_5_passage"), zone_blocks.read("zone_7_walkway")))
    common.export("zone_6.glb")


common.run(build)
