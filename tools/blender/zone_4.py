"""The bell room (zone 4): a brick chamber with timber above and below, where Teofila lives
beside the bell. Writes three models:

  zone_4.glb         the room and everything that stands still in it
  zone_4_supper.glb  the four bowls and the basket on her table, each a node of its own
  zone_4_bell.glb    what moves when the bell rings, for level/bell.tscn. The model shows the
                     moment of a blow: the clapper touches the wall of the bell

Nothing here is solid. The player walks up to the walls, so below 2.2 m only the table with what
stands under it reaches into the room; the rest is flat on the walls or lies in niches.
"""

import json
import math
import pathlib
import random
import sys

import bpy
import numpy as np
from mathutils import Vector, noise
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import basket  # noqa: E402
import common  # noqa: E402
import zone_blocks  # noqa: E402
from props import cloth, furniture as fu  # noqa: E402
from props.geo import (Batch, Frame, add, beam, box, cross, disc, dot, grid, lathe, lerp, mix, mul, norm,  # noqa: E402
                       rope, shade, smoothstep, spread, sub, tint, tube)
from props.marks import GLYPHS, LEVELS, WIDTH  # noqa: E402

TAU = 2 * math.pi
ZONE = zone_blocks.read("zone_4_bell_room")
BLOCKS = ZONE.blocks
FLOOR_Y = round(float(BLOCKS["Floor/Boards"].high[1]), 4)
TOP_Y = round(float(BLOCKS["Walls/Ceiling"].low[1]), 4)
X0, X1 = float(BLOCKS["Walls/WallLeft"].high[0]), float(BLOCKS["Walls/WallRight"].low[0])
Z0, Z1 = float(BLOCKS["Connections/ThresholdLeft"].high[2]), float(BLOCKS["Walls/WallBack"].low[2])
WIDE = X1 - X0
DOOR_X = float(BLOCKS["Connections/ThresholdLeft"].high[0]), float(BLOCKS["Connections/ThresholdRight"].low[0])
DOOR_TOP = float(BLOCKS["Connections/ThresholdLintel"].low[1])
# The brickwork of the hall ends here inside the doorway.
HALL_Z = float(BLOCKS["Connections/ThresholdFloor"].low[2])
BEAM = BLOCKS["Props/BellBeam"]
TABLE = BLOCKS["Props/TableTop"]
TABLE_Y = float(TABLE.high[1])
LEDGER = BLOCKS["Props/SurgeLedger"]

# The bell turns around this line below its beam, along x.
PIVOT = (float(BEAM.center[0]), float(BEAM.low[1]) - 0.1, float(BEAM.center[2]))
LIP_Y = float(BLOCKS["Props/BellLip"].low[1]) - PIVOT[1]
CABLE_HOLE = (PIVOT[0], TOP_Y - 0.1, Z0)

# Each wall has a frame whose x runs to the right for someone who faces it, y is the height of the
# level and z points into the room.
RIGHT = Frame((X1, 0.0, Z0), -math.pi / 2)
BACK = Frame((X1, 0.0, Z1), math.pi)
LEFT = Frame((X0, 0.0, Z1), math.pi / 2)
FRONT = Frame((X0, 0.0, Z0), 0.0)
WORLD = Frame((0.0, 0.0, 0.0))

BRICK, COURSE = 0.26, 0.075  # a brick with its joint, as the brick material lays them
# The blind arch in the back wall: middle along the wall, radius, foot, spring line, depth.
ARCH_U, ARCH_R, ARCH_FOOT, ARCH_SPRING, ARCH_DEEP = WIDE / 2, 1.44, FLOOR_Y + 0.3, FLOOR_Y + 1.35, 0.1
# The niche of the ledgers over the table: along the wall, heights, depth.
NICHE = (2.74, 4.26, 6.735, 7.71, 0.26)
SHELF_Y = 7.225

LIME = (0.99, 0.97, 0.92)
CHARCOAL = (0.13, 0.12, 0.12)
WHITE_PAINT = (0.84, 0.82, 0.76)
RED_PAINT = (0.62, 0.22, 0.14)
INK = (0.16, 0.12, 0.11)
RED_INK = (0.55, 0.14, 0.10)
LEATHER = [(0.42, 0.32, 0.25), (0.35, 0.29, 0.24), (0.47, 0.38, 0.29), (0.33, 0.34, 0.29), (0.42, 0.26, 0.22), (0.39, 0.35, 0.30), (0.27, 0.27, 0.27)]
WAX = (0.93, 0.85, 0.66)
TIN = (0.86, 0.80, 0.66)
EMBROIDERY = (0.66, 0.16, 0.13)


def perlin(x, y, z, scale):
    return noise.noise(Vector((x * scale + 3.1, y * scale + 8.7, z * scale + 1.3)))


def clamp(value, low=0.0, high=1.0):
    return min(high, max(low, value))


# --- Shapes ------------------------------------------------------------------------------

def timber(part, a, b, width, height, colour, step=0.5, chamfer=0.008, up=(0.0, 1.0, 0.0), only_top=False, bend=0.0015,
           ends=True):
    """A sawn timber from a to b with stations along it, so that dirt and shadow can change on the
    way. a and b are in the middle of its upper side. colour may be a function of the point.
    With only_top it is a board of which nobody sees the underside."""
    along = norm(sub(b, a))
    if abs(dot(along, up)) > 0.98:
        up = (1.0, 0.0, 0.0)
    side = norm(cross(along, up))
    top = cross(side, along)
    w, c = width / 2, chamfer
    section = [(w, -height), (w, -c), (w - c, 0.0), (c - w, 0.0), (-w, -c), (-w, -height)]
    if not only_top:
        section = [(w - c, -height), (w, c - height), *section[1:5], (-w, c - height), (c - w, -height)]
    length = math.sqrt(dot(sub(b, a), sub(b, a)))
    stations = spread(0.0, 1.0, max(1, round(length / step)))
    vertices, colours, faces, n = [], [], [], len(section)
    for t in stations:
        middle = add(a, mul(sub(b, a), t))
        lift = bend * perlin(*middle, 1.7)
        shift = bend * perlin(middle[2], middle[0], middle[1], 1.3)
        for s, h in section:
            p = add(middle, add(mul(side, s + shift), mul(top, h + lift)))
            vertices.append(p)
            colours.append(colour(p) if callable(colour) else colour)
    for i in range(len(stations) - 1):
        for j in range(n - 1 if only_top else n):
            k = (j + 1) % n
            faces.append((i * n + j, (i + 1) * n + j, (i + 1) * n + k, i * n + k))
    if ends:
        faces += [tuple(range(n)), tuple(reversed(range((len(stations) - 1) * n, len(stations) * n)))]
    part.add(vertices, faces, colours)


def recess(part, frame, u0, u1, y0, y1, depth, colour, step=0.2, back=True):
    """The sides, and the back, of a hole in a wall."""
    us, ys = spread(u0, u1, max(1, round((u1 - u0) / step))), spread(y1, y0, max(1, round((y1 - y0) / step)))
    outs = spread(0.0, -depth, max(1, round(depth / step)))

    def at(u, y, out):
        p = frame(u, y, out)
        return p, shade(colour, 1.0 - 0.35 * clamp(-out / 0.2))
    if back:
        grid(part, lambda u, y: at(u, y, -depth), us, ys, False)
    grid(part, lambda o, y: at(u0, y, o), outs, ys, False)
    grid(part, lambda o, y: at(u1, y, o), outs[::-1], ys, False)
    grid(part, lambda u, o: at(u, y0, o), us, outs[::-1], False)
    grid(part, lambda u, o: at(u, y1, o), us, outs, False)


class Pen:
    """Draws flat strokes on a surface. place(a, b, lift) gives the point a to the right and b up
    for the reader, lift in front of the surface. Crossing strokes lie on thin layers of their own."""

    def __init__(self, part, place, rng, lift=0.0008):
        self.part, self.place, self.rng, self.lift, self.count = part, place, rng, lift, 0

    def line(self, points, width, colour, step=0.05, rough=0.18, taper=0.7):
        rng, dense = self.rng, []
        for (a0, b0), (a1, b1) in zip(points, points[1:]):
            n = max(1, round(math.hypot(a1 - a0, b1 - b0) / step))
            dense += [(lerp(a0, a1, i / n), lerp(b0, b1, i / n)) for i in range(n)]
        dense.append(points[-1])
        lift = self.lift * (1.0 + 0.25 * (self.count % 8))
        self.count += 1
        flat, vertices, colours, faces = [], [], [], []
        last = len(dense) - 1
        for i, (a, b) in enumerate(dense):
            p, q = dense[max(i - 1, 0)], dense[min(i + 1, last)]
            da, db = q[0] - p[0], q[1] - p[1]
            n = math.hypot(da, db) or 1.0
            for s in (1, -1):
                w = s * width / 2 * (taper if i in (0, last) else 1.0) * (1 + rng.uniform(-rough, rough))
                flat.append((a - db / n * w, b + da / n * w))
                vertices.append(self.place(*flat[-1], lift))
                colours.append(tint(rng, colour, 0.12))
        for i in range(last):
            for a, b, c in ((2 * i, 2 * i + 1, 2 * i + 3), (2 * i, 2 * i + 3, 2 * i + 2)):
                (xa, ya), (xb, yb), (xc, yc) = flat[a], flat[b], flat[c]
                # In a sharp corner a piece of the strip folds over; it still has to face the reader.
                faces.append((a, b, c) if (xb - xa) * (yc - ya) - (xc - xa) * (yb - ya) > 0 else (a, c, b))
        self.part.add(vertices, faces, colours)

    def text(self, text, a, b, height, colour, width):
        for letter in text:
            lean, up = self.rng.uniform(-0.05, 0.05), self.rng.uniform(-0.05, 0.05) * height
            for line in GLYPHS.get(letter, []):
                self.line([(a + (x + lean * y) * height, b + up + y * height) for x, y in line], width, colour, 0.03)
            a += WIDTH.get(letter, 0.74) * height
        return a

    def scribble(self, a0, a1, b, height, colour, width):
        """A line of handwriting that nobody can read: words of quick up and down strokes."""
        rng, a = self.rng, a0
        while a < a1 - height * 0.8:
            end = min(a1, a + height * rng.uniform(1.6, 5.5))
            points = [(a, b)]
            while a < end:
                tall = 1.7 if rng.random() < 0.16 else -0.7 if rng.random() < 0.12 else 1.0
                a += height * rng.uniform(0.16, 0.3)
                points.append((a, b + height * tall * rng.uniform(0.7, 1.0)))
                a += height * rng.uniform(0.12, 0.26)
                points.append((a, b + height * rng.uniform(-0.05, 0.12)))
            self.line(points, width, colour, 1.0, 0.25)
            a += height * rng.uniform(0.6, 1.1)


# --- The shell ---------------------------------------------------------------------------

def wall_tint(p):
    """Soot under the ceiling, dirt from hands and mops below, and lighter and darker patches."""
    x, y, z = p
    high = y - FLOOR_Y
    value = 0.98 + 0.16 * perlin(x, y, z, 0.8) + 0.10 * perlin(x, y, z, 2.6)
    value *= 1.0 - 0.26 * (1.0 - smoothstep(0.0, 0.55 + 0.2 * perlin(x, 0.0, z, 1.1), high))
    value *= 1.0 - 0.30 * smoothstep(2.9, 4.0, high + 0.4 * perlin(x, y, z, 1.0))
    # The grease of the cable runs down the wall below its hole.
    streak = math.exp(-((x - CABLE_HOLE[0] - 0.02 * math.sin(9 * y)) / 0.05) ** 2) * smoothstep(8.2, 9.4, y)
    value *= 1.0 - 0.45 * streak * (1.0 - smoothstep(0.0, 0.2, z - Z0))
    warm = 0.03 * perlin(z, x, y, 0.6)
    return tuple(clamp(c) for c in (value * (1.0 + warm), value, value * (1.0 - warm)))


def wall(part, frame, seed, holes=(), warp=None, extra=()):
    """One wall with bulges of up to 16 mm. holes are ranges along and up. warp moves points of the
    grid in the plane of the wall, for the arch; extra are more stations along the wall."""
    us = sorted({round(u, 5) for u in (*spread(0.0, WIDE, 36), *extra, *(u for h in holes for u in h[:2]))})
    ys = sorted({round(y, 5) for y in (*spread(FLOOR_Y - 0.05, TOP_Y + 0.02, 24), *(y for h in holes for y in h[2:4]))}, reverse=True)
    # Stations closer than this to one that is needed would only make splinters.
    fixed_u, fixed_y = {round(u, 5) for u in (*extra, *(u for h in holes for u in h[:2]))}, {round(y, 5) for h in holes for y in h[2:4]}
    us = [u for u in us if u in fixed_u or all(abs(u - f) > 0.05 for f in fixed_u)]
    ys = [y for y in ys if y in fixed_y or all(abs(y - f) > 0.04 for f in fixed_y)]

    def surface(u, y):
        s, t = warp(u, y) if warp else (u, y)
        even = smoothstep(0.0, 0.35, min(s, WIDE - s))
        for u0, u1, y0, y1 in holes:
            away = math.hypot(max(u0 - s, s - u1, 0.0), max(y0 - t, t - y1, 0.0))
            even = min(even, smoothstep(0.0, 0.3, away))
        out = 0.016 * clamp(0.45 + perlin(s, t, seed, 0.75) + 0.35 * perlin(s, t, seed, 2.1)) * even
        p = frame(s, t, out)
        return p, wall_tint(p)

    vertices, colours, faces, index = [], [], [], {}

    def corner(i, j):
        if (i, j) not in index:
            index[(i, j)] = len(vertices)
            p, c = surface(us[i], ys[j])
            vertices.append(p)
            colours.append(c)
        return index[(i, j)]
    for i in range(len(us) - 1):
        for j in range(len(ys) - 1):
            u, y = (us[i] + us[i + 1]) / 2, (ys[j] + ys[j + 1]) / 2
            if not any(u0 < u < u1 and y0 < y < y1 for u0, u1, y0, y1 in holes):
                faces.append((corner(i, j), corner(i, j + 1), corner(i + 1, j + 1), corner(i + 1, j)))
    part.add(vertices, faces, colours, True)


def brick_at(y):
    """The course of the pattern that lies at a height: from its lower to its upper edge."""
    row = math.floor(y / COURSE)
    return row * COURSE + 0.004, (row + 1) * COURSE - 0.004


def missing_bricks(places):
    """Holes where a brick has fallen out."""
    result = []
    for u, y in places:
        y0, y1 = brick_at(y)
        result.append((u, u + BRICK - 0.01, y0, y1))
    return result


def proud_bricks(part, frame, rng, count, keep_out):
    """Bricks that have worked loose and stand out of the wall by up to 2 cm."""
    placed = 0
    while placed < count:
        u, y = rng.uniform(0.2, WIDE - 0.5), rng.uniform(FLOOR_Y + 0.2, TOP_Y - 0.4)
        if any(u + 0.3 > a and u < b and y + 0.1 > c and y < d for a, b, c, d in keep_out):
            continue
        y0, y1 = brick_at(y)
        out = rng.uniform(0.024, 0.034)
        p = frame(u, y, 0.0)
        box(part, frame, (u + 0.125, (y0 + y1) / 2, out / 2 - 0.01), (0.246, y1 - y0, out + 0.02),
            shade(wall_tint(p), rng.uniform(0.75, 1.05)), 0.006, yaw=rng.uniform(-0.02, 0.02), roll=rng.uniform(-0.03, 0.03))
        placed += 1


def arch_rise(u):
    return math.sqrt(max(0.0, ARCH_R ** 2 - (u - ARCH_U) ** 2))


def build_walls(batch):
    rng = random.Random(401)
    part = batch.part("Walls", "brick_wall")

    # Left wall and right wall with the niche of the ledgers.
    gaps = missing_bricks([(0.9, 8.75), (4.7, 7.05), (5.2, 8.32)])
    wall(part, LEFT, 11.0, gaps)
    for u0, u1, y0, y1 in gaps:
        recess(part, LEFT, u0, u1, y0, y1, 0.09, (0.55, 0.5, 0.48))
    proud_bricks(part, LEFT, rng, 7, [(1.0, 3.6, 5.6, 8.6), *gaps])
    gaps = missing_bricks([(0.75, 8.9), (5.15, 8.5)])
    wall(part, RIGHT, 23.0, [NICHE[:4], *gaps])
    for u0, u1, y0, y1 in gaps:
        recess(part, RIGHT, u0, u1, y0, y1, 0.09, (0.55, 0.5, 0.48))
    recess(part, RIGHT, *NICHE, (0.8, 0.77, 0.74), 0.15)
    proud_bricks(part, RIGHT, rng, 6, [(0.0, 2.7, 6.2, 8.4), (2.3, 4.7, 5.6, 8.3), (4.2, 6.0, 6.3, 8.2), *gaps])

    # Back wall with the blind arch.
    def around_arch(u, y):
        if y > ARCH_SPRING - 0.001 and abs(u - ARCH_U) < ARCH_R:
            return u, lerp(ARCH_SPRING + arch_rise(u), TOP_Y + 0.02, (y - ARCH_SPRING) / (TOP_Y + 0.02 - ARCH_SPRING))
        return u, y
    stations = [ARCH_U - ARCH_R * math.cos(math.pi * i / 22) for i in range(23)]
    gaps = missing_bricks([(0.55, 8.5), (5.3, 6.6)])
    wall(part, BACK, 37.0, [(ARCH_U - ARCH_R, ARCH_U + ARCH_R, ARCH_FOOT, ARCH_SPRING), *gaps], around_arch, stations)
    for u0, u1, y0, y1 in gaps:
        recess(part, BACK, u0, u1, y0, y1, 0.09, (0.55, 0.5, 0.48))
    proud_bricks(part, BACK, rng, 6, [(1.1, 4.9, 5.6, 8.9), *gaps])
    build_arch(batch, rng)

    # Front wall with the doorway. Its sides go on to where the brickwork of the hall ends.
    u0, u1 = DOOR_X[0] - X0, DOOR_X[1] - X0
    door = (u0, u1, FLOOR_Y - 0.05, DOOR_TOP)
    wall(part, FRONT, 51.0, [door])
    proud_bricks(part, FRONT, rng, 6, [(1.4, 4.4, 5.6, 8.5)])
    recess(part, FRONT, *door, Z0 - HALL_Z, (0.85, 0.82, 0.8), 0.25, back=False)


def build_arch(batch, rng):
    """A wide arch that was bricked up long ago. Its field is limewashed, and the Counters keep
    their tally on it: a stroke for every day, every fifth across the four before it."""
    part = batch.part("Walls", "brick_wall")
    left, right = ARCH_U - ARCH_R, ARCH_U + ARCH_R
    angles = spread(math.pi, 0.0, 30)
    path = [(left, y) for y in spread(ARCH_FOOT, ARCH_SPRING, 6)[:-1]]
    path += [(ARCH_U + ARCH_R * math.cos(a), ARCH_SPRING + ARCH_R * math.sin(a)) for a in angles]
    path += [(right, y) for y in spread(ARCH_SPRING, ARCH_FOOT, 6)[1:]]
    grid(part, lambda o, i: (BACK(*path[int(i)], o), (0.78, 0.74, 0.72)), [0.0, -ARCH_DEEP / 2, -ARCH_DEEP], list(range(len(path)))[::-1])
    # Two rings of bricks on edge, the outer one a little behind the inner.
    for radius, tall, proud, pitch in ((ARCH_R, 0.24, 0.022, COURSE), (ARCH_R + 0.25, 0.115, 0.010, 0.235)):
        count = round(math.pi * radius / pitch)
        for i in range(count):
            a = math.pi * (i + 0.5) / count
            r = radius + tall / 2 + rng.uniform(-0.005, 0.005)
            u, y = ARCH_U + r * math.cos(a), ARCH_SPRING + r * math.sin(a)
            k = shade(wall_tint(BACK(u, y, 0.0)), rng.uniform(0.7, 1.1))
            out = proud + rng.uniform(-0.006, 0.006)
            box(part, BACK, (u, y, (out - 0.05) / 2), (tall, math.pi * r / count - 0.009, out + 0.05), k, 0.006, roll=a, hide=("-z",))
    stone = batch.part("Walls", "stone")
    for u in (left - 0.125, right + 0.125):
        box(stone, BACK, (u, ARCH_SPRING - 0.06, 0.0), (0.33, 0.12, 0.07), (0.85, 0.83, 0.8), 0.012)
    box(stone, BACK, (ARCH_U, ARCH_FOOT - 0.045, -0.045), (2 * ARCH_R + 0.3, 0.09, 0.15), (0.8, 0.78, 0.75), 0.012)

    field = batch.part("Walls", "plaster")

    def washed(u, y):
        near = min(u - left, right - u, y - ARCH_FOOT)
        p = BACK(u, y, -ARCH_DEEP + 0.004 * perlin(u, y, 5.0, 1.4))
        k = 0.95 + 0.10 * perlin(u, y, 7.0, 1.6) - 0.30 * (1 - smoothstep(0.0, 0.35, y - ARCH_FOOT + 0.12 * perlin(u, 0.0, 3.0, 3.0)))
        k -= 0.12 * (1 - smoothstep(0.0, 0.15, near))
        return p, tuple(clamp(c * k) for c in LIME)
    rows = spread(ARCH_SPRING, ARCH_FOOT, 9)
    us = [ARCH_U - ARCH_R * math.cos(math.pi * i / 22) for i in range(23)]
    grid(field, washed, us, rows)
    grid(field, lambda u, t: washed(u, ARCH_SPRING + arch_rise(u) * t), us, spread(1.0, 0.0, 10))

    # Where the lime has come off, the bricks look out.
    for u, y, wide, high in ((left + 0.3, ARCH_FOOT + 0.16, 0.42, 0.2), (right - 0.42, ARCH_FOOT + 0.22, 0.5, 0.26),
                             (ARCH_U + 0.95, ARCH_SPRING + 0.62, 0.2, 0.16), (ARCH_U - 1.16, ARCH_SPRING + 0.3, 0.16, 0.2)):
        rim = []
        for j in range(18):
            a = TAU * j / 18
            k = 0.75 + 0.45 * perlin(math.cos(a), math.sin(a), u * 7, 1.6)
            rim.append((clamp(u + wide * k * math.cos(a), left + 0.002, right - 0.002), max(ARCH_FOOT + 0.002, y + high * k * math.sin(a))))
        points = [BACK(u, y, -ARCH_DEEP + 0.006), *(BACK(*q, -ARCH_DEEP + 0.0055) for q in rim)]
        part.add(points, [(0, 1 + j, 1 + (j + 1) % 18) for j in range(18)], [(0.8, 0.76, 0.74)] + [(0.55, 0.52, 0.5)] * 18)

    pen = Pen(batch.part("Walls", "paint"), lambda a, b, o: BACK(a, b, -ARCH_DEEP + 0.0065 + o), rng, 0.0005)
    y, row = ARCH_SPRING + ARCH_R - 0.34, 0
    while y > ARCH_FOOT + 0.42:
        reach = (arch_rise_at(y + 0.09) if y + 0.09 > ARCH_SPRING else ARCH_R) - 0.12
        u, end = ARCH_U - reach + rng.uniform(0.0, 0.05), ARCH_U + reach - 0.1
        while u < end:
            # A line left out now and then: a day on which nobody could come down to the mark.
            colour = RED_PAINT if rng.random() < 0.02 else CHARCOAL
            tilt = rng.uniform(-0.006, 0.006)
            for k in range(4):
                a = u + k * 0.017 + rng.uniform(-0.002, 0.002)
                pen.line([(a, y + rng.uniform(-0.003, 0.004)), (a + tilt, y + 0.066 + rng.uniform(-0.005, 0.005))], 0.0062, colour, 0.04, 0.3, 0.6)
            pen.line([(u - 0.012, y + 0.012 + tilt), (u + 0.064, y + 0.054)], 0.0058, colour, 0.04, 0.3, 0.6)
            u += 0.098 + rng.uniform(-0.004, 0.006)
        y -= 0.094
        row += 1
        # The end of a year.
        if row % 6 == 0:
            pen.line([(ARCH_U - reach, y + 0.074), (ARCH_U + reach, y + 0.078)], 0.006, RED_PAINT, 0.12, 0.3)
            y -= 0.024


def arch_rise_at(y):
    """Half of the width of the arch at a height above its spring line."""
    return math.sqrt(max(0.0, ARCH_R ** 2 - (y - ARCH_SPRING) ** 2))


def build_floor(batch):
    rng = random.Random(402)
    part, nails = batch.part("Floor", "wood"), batch.part("Floor", "iron")
    # Darkness between the boards.
    hollow = FLOOR_Y - 0.016
    batch.part("Floor", "wood_dark").add([(X0, hollow, Z0), (X0, hollow, Z1), (X1, hollow, Z1), (X1, hollow, Z0)], [(0, 1, 2, 3)], (0.1, 0.1, 0.1))

    def worn(p):
        """Paler where she walks: from the door to the table and along it."""
        to_table = clamp((p[2] - Z0) / 3.3)
        way = lerp((DOOR_X[0] + DOOR_X[1]) / 2, 4.35, smoothstep(0.0, 1.0, to_table))
        path = math.exp(-((p[0] - way) / 0.55) ** 2) * (1.0 - smoothstep(4.4, 5.6, p[2] - Z0))
        edge = min(p[0] - X0, X1 - p[0], Z1 - p[2], p[2] - Z0 + 0.2)
        return (0.84 + 0.12 * perlin(*p, 0.9) + 0.2 * path) * (0.72 + 0.28 * smoothstep(0.0, 0.4, edge))

    x, row = X0, 0
    joists = [Z0 + 0.35 + 1.06 * i for i in range(6)]
    while x < X1 - 0.02:
        wide = min(rng.uniform(0.155, 0.215), X1 - x)
        if X1 - x - wide < 0.1:
            wide = X1 - x
        cuts = [Z0, *(z + rng.uniform(-0.002, 0.002) for z in rng.sample(joists[1:5], 2 if row % 3 else 1)), Z1]
        cuts.sort()
        for z0, z1 in zip(cuts, cuts[1:]):
            base = tint(rng, rng.choice(fu.OLD_WOOD[:4]), 0.10)
            y = FLOOR_Y + rng.uniform(-0.002, 0.0015)
            timber(part, (x + wide / 2, y, z0 + 0.0015), (x + wide / 2, y, z1 - 0.0015), wide - 0.005, 0.03,
                   lambda p, c=base: tuple(clamp(k * worn(p)) for k in c), 0.34, 0.004, only_top=True)
            for z in [z0 + 0.03, z1 - 0.03] + [j for j in joists if z0 + 0.1 < j < z1 - 0.1]:
                for u in (0.03, wide - 0.03):
                    disc(nails, Frame((x + u, y + 0.0012, z + rng.uniform(-0.006, 0.006))), 0.0055, 0.0, 5, (0.6, 0.55, 0.5))
        x += wide
        row += 1

    # The threshold: one long stone, hollowed by feet.
    stone = batch.part("Floor", "stone")
    grid(stone, lambda x, z: ((x, FLOOR_Y - 0.007 * math.exp(-((x - 2.7) / 0.35) ** 2), z),
                              shade((0.82, 0.8, 0.77), 0.8 + 0.2 * math.exp(-((x - 2.7) / 0.4) ** 2))),
         spread(DOOR_X[0], DOOR_X[1], 10), [HALL_Z, (HALL_Z + Z0) / 2, Z0])
    build_skirting(batch, rng)
    build_rug(batch, rng)
    build_mat(batch, rng)


def build_skirting(batch, rng):
    part = batch.part("Floor", "wood_dark")
    runs = [(RIGHT, 0.0, WIDE), (BACK, 0.0, WIDE), (LEFT, 0.0, WIDE), (FRONT, 0.0, DOOR_X[0] - X0 - 0.13), (FRONT, DOOR_X[1] - X0 + 0.13, WIDE)]
    for frame, u0, u1 in runs:
        cuts = [u0, *(u0 + (u1 - u0) * k for k in ([rng.uniform(0.4, 0.6)] if u1 - u0 > 3.5 else [])), u1]
        for a, b in zip(cuts, cuts[1:]):
            timber(part, frame(a + 0.001, FLOOR_Y + 0.115, 0.014), frame(b - 0.001, FLOOR_Y + 0.115, 0.014), 0.026, 0.125,
                   tint(rng, (0.72, 0.66, 0.6), 0.1), 0.4, 0.006)


def build_rug(batch, rng):
    """A woven runner before the table, striped, with fringes at both ends."""
    part = batch.part("Floor", "sailcloth")
    x0, x1, z0, z1 = 3.62, 4.74, 25.92, 28.16
    palette = [(0.40, 0.22, 0.19), (0.56, 0.49, 0.39), (0.25, 0.27, 0.29), (0.47, 0.36, 0.23), (0.38, 0.21, 0.18), (0.30, 0.32, 0.25)]
    lift = FLOOR_Y + 0.009

    def at(x, z):
        edge = min(x - x0, x1 - x)
        y = lift + 0.004 * perlin(x, 0.0, z, 2.4) - 0.006 * (1 - smoothstep(0.0, 0.02, edge))
        return (x + 0.012 * math.sin(2.1 * z), y, z)

    def trodden(colour, x, z):
        """Dust and wear, most of all where she stands at the table."""
        wear = clamp(0.35 + 0.8 * perlin(x, 1.0, z, 3.0) + 0.5 * math.exp(-((x - 4.5) / 0.25) ** 2 - ((z - 27.0) / 0.4) ** 2))
        return shade(mix(colour, (0.42, 0.37, 0.30), 0.45 * wear), 0.92 + 0.16 * perlin(x, 4.0, z, 7.0))
    xs = [x0, x0 + 0.02, *spread(x0 + 0.1, x1 - 0.1, 8), x1 - 0.02, x1]
    z, k = z0, 0
    while z < z1 - 0.01:
        wide = rng.choice((0.03, 0.045, 0.09, 0.14, 0.2))
        end = min(z1, z + wide) if z1 - z - wide > 0.03 else z1
        base = tint(rng, palette[k % len(palette)], 0.08)
        # Broad stripes carry a row of small lozenges.
        grid(part, lambda x, zz, c=base: (at(x, zz), trodden(c, x, zz)),
             xs, spread(z, end, max(1, round((end - z) / 0.1))))
        if end - z > 0.12:
            n, middle, high = 9, (z + end) / 2, (end - z) * 0.3
            other = palette[(k + 1) % len(palette)]
            for i in range(n):
                x = lerp(x0 + 0.08, x1 - 0.08, i / (n - 1))
                points = [at(x + a, middle + b) for a, b in ((-0.045, 0.0), (0.0, high), (0.045, 0.0), (0.0, -high))]
                part.add([(p[0], p[1] + 0.0015, p[2]) for p in points], [(0, 1, 2, 3)], trodden(other, x, middle))
        z, k = end, k + 1
    for z, out in ((z0, -1), (z1, 1)):
        for i in range(56):
            x = lerp(x0 + 0.01, x1 - 0.01, i / 55)
            a, b = at(x, z), (x + 0.012 * math.sin(2.1 * z) + rng.uniform(-0.012, 0.012), FLOOR_Y + 0.003, z + out * rng.uniform(0.045, 0.06))
            part.add([add(a, (-0.004, 0, 0)), add(a, (0.004, 0, 0)), add(b, (0.003, 0, 0)), add(b, (-0.003, 0, 0))],
                     [(0, 1, 2, 3) if out < 0 else (3, 2, 1, 0)], (0.52, 0.46, 0.36))


def build_mat(batch, rng):
    """An oval mat of plaited rags before the bed, where bare feet come down in the morning."""
    part = batch.part("Floor", "sailcloth")
    middle, half, sides = (0.62, 27.38), 0.34, 44
    colours = [(0.58, 0.50, 0.43), (0.62, 0.39, 0.33), (0.78, 0.70, 0.58), (0.44, 0.47, 0.50), (0.70, 0.57, 0.40)]

    def at(r, j):
        a = TAU * j / sides
        x, z = r * math.cos(a), r * math.sin(a) + half * math.copysign(1.0, math.sin(a)) * min(1.0, 6 * abs(math.sin(a)))
        lump = 0.0035 * math.sin(22.0 * a + 40.0 * r)
        return (middle[0] + x * (1.0 + 0.02 * math.sin(3 * a)), FLOOR_Y + 0.010 + lump * (1.0 if r > 0.02 else 0.0), middle[1] + z)
    rings = [0.0, *spread(0.035, 0.36, 9)]
    for r0, r1 in zip(rings, rings[1:]):
        c = rng.choice(colours)
        for a, b, dark in ((r0, (r0 + r1) / 2, 0.72), ((r0 + r1) / 2, r1 - 0.004, 1.0)):
            grid(part, lambda t, j, c=c, a=a, b=b, dark=dark: (at(lerp(b, a, t), j), shade(c, (dark if t > 0.5 else 1.0) * (0.86 + 0.14 * math.sin(11 * j)))),
                 [0.0, 1.0], list(range(sides + 1)))
    rim = [at(rings[-1] - 0.004, j) for j in range(sides + 1)]
    grid(part, lambda t, j: ((rim[j][0], lerp(rim[j][1], FLOOR_Y - 0.004, t), rim[j][2]), (0.24, 0.20, 0.17)), [1.0, 0.0], list(range(sides + 1)))


def build_ceiling(batch):
    rng = random.Random(403)
    part, iron, stone = batch.part("Ceiling", "wood_dark"), batch.part("Ceiling", "iron"), batch.part("Ceiling", "stone")

    def sooty(p):
        """Black above the lamp, and paler where the bell keeps the air moving."""
        lamp = ZONE.nodes["Lights/TableLamp"][1]
        away = math.hypot(p[0] - lamp[0], p[2] - lamp[2])
        return (0.95 + 0.14 * perlin(*p, 1.1)) * (0.55 + 0.45 * smoothstep(0.15, 1.1, away))

    def old(base):
        return lambda p: tuple(clamp(k * sooty(p)) for k in base)
    # Darkness between the boards.
    hollow = TOP_Y + 0.018
    part.add([(X0, hollow, Z0 - 0.02), (X1, hollow, Z0 - 0.02), (X1, hollow, Z1 + 0.02), (X0, hollow, Z1 + 0.02)], [(0, 1, 2, 3)], (0.1, 0.1, 0.1))
    z = Z0 - 0.02
    while z < Z1 - 0.02:
        wide = min(rng.uniform(0.17, 0.25), Z1 + 0.02 - z)
        if Z1 + 0.02 - z - wide < 0.1:
            wide = Z1 + 0.02 - z
        cut = rng.choice(JOISTS_X[1:-1])
        for a, b in ((X0, cut), (cut, X1)):
            y = TOP_Y + rng.uniform(-0.002, 0.004)
            timber(part, (a + 0.001, y, z + wide / 2), (b - 0.001, y, z + wide / 2), wide - 0.006, 0.02,
                   old(tint(rng, rng.choice(fu.OLD_WOOD), 0.12)), 0.45, 0.004, (0.0, -1.0, 0.0), only_top=True)
        z += wide
    for x in JOISTS_X:
        timber(part, (x, TOP_Y + 0.01, Z0 - 0.02), (x, TOP_Y + 0.01, Z1 + 0.02), 0.16 + rng.uniform(-0.01, 0.01), TOP_Y + 0.01 - float(BEAM.high[1]) + 0.004,
               old(tint(rng, (0.86, 0.8, 0.74), 0.08)), 0.32, 0.014, bend=0.004)

    # The beam of the bell, on two braces that stand on stones in the walls.
    y, z = float(BEAM.high[1]), PIVOT[2]
    timber(part, (X0 - 0.02, y, z), (X1 + 0.02, y, z), float(BEAM.size[2]), float(BEAM.size[1]), old((0.98, 0.9, 0.82)), 0.25, 0.016, bend=0.002)
    for wall_x, inward in ((X0, 1), (X1, -1)):
        foot, head = (wall_x - inward * 0.02, 8.36, z), (wall_x + inward * 0.86, 9.14, z)
        timber(part, foot, head, 0.13, 0.14, old((0.9, 0.83, 0.76)), 0.25, 0.012, (0.0, 1.0, 0.0))
        box(stone, WORLD, (wall_x + inward * 0.05, 8.2, z), (0.2, 0.2, 0.24), (0.8, 0.78, 0.74), 0.015)
        for t in (0.88, 0.96):
            p = add(foot, mul(sub(head, foot), t))
            tube(iron, [(p[0], p[1] - 0.05, z - 0.075), (p[0], p[1] - 0.05, z + 0.075)], 0.014, 6, (0.7, 0.62, 0.56))

    # Straps around the beam carry the bearings of the bell.
    for x in (PIVOT[0] - 0.44, PIVOT[0] + 0.44):
        colour = (0.82, 0.74, 0.68)
        low = PIVOT[1] - 0.05
        for side in (-1, 1):
            box(iron, WORLD, (x, (y + 0.012 + low) / 2, z + side * 0.107), (0.075, y + 0.012 - low, 0.014), colour, 0.003)
            for high in (y - 0.05, y - 0.15, PIVOT[1] + 0.055):
                tube(iron, [(x, high, z + side * 0.112), (x, high, z + side * 0.128)], 0.014, 6, (0.9, 0.82, 0.74))
        box(iron, WORLD, (x, y + 0.006, z), (0.075, 0.012, 0.22), colour)
        box(iron, WORLD, (x, PIVOT[1], z), (0.06, 0.1, 0.2), shade(colour, 0.8), 0.01)
        # Black grease around the pin.
        tube(iron, [(x - 0.034, PIVOT[1], z), (x + 0.034, PIVOT[1], z)], 0.034, 10, (0.25, 0.24, 0.23))

    # The plate and the collar through which the cable comes in from the hall and the sluice behind it.
    hx, hy, hz = CABLE_HOLE
    box(iron, WORLD, (hx, hy, hz + 0.012), (0.17, 0.17, 0.02), (0.72, 0.64, 0.58), 0.004)
    tube(iron, [(hx, hy, hz), (hx, hy, hz + 0.06)], [0.05, 0.042], 10, (0.8, 0.72, 0.66), caps=False)
    tube(batch.part("Ceiling", "darkness"), [(hx, hy, hz + 0.03), (hx, hy, hz + 0.052)], 0.04, 10)
    for a in (-1, 1):
        for b in (-1, 1):
            tube(iron, [(hx + a * 0.065, hy + b * 0.065, hz + 0.02), (hx + a * 0.065, hy + b * 0.065, hz + 0.032)], 0.01, 6, (0.9, 0.8, 0.7))

    # The frame of the doorway.
    for x in (DOOR_X[0] - 0.065, DOOR_X[1] + 0.065):
        timber(part, (x, FLOOR_Y, Z0 + 0.024), (x, DOOR_TOP, Z0 + 0.024), 0.13, 0.05, tint(rng, (0.9, 0.82, 0.74), 0.05), 0.3, 0.01, (0.0, 0.0, 1.0))
    timber(part, (DOOR_X[0] - 0.24, DOOR_TOP + 0.2, Z0), (DOOR_X[1] + 0.24, DOOR_TOP + 0.2, Z0), 0.07, 0.2, tint(rng, (0.86, 0.78, 0.7), 0.05), 0.3, 0.012)


JOISTS_X = [0.12, 1.0, 1.88, 3.52, 4.4, 5.28]


# --- Things ------------------------------------------------------------------------------

def book(kit, frame, u, y, out, thick, high, deep, colour, lean=0.0, label=True, rng=None):
    """A ledger that stands on a shelf and shows its back, seen by someone who faces the wall."""
    c, s = math.cos(lean), math.sin(lean)

    def at(a, b, o):
        return frame(u + a * c + b * s, y - a * s * (a * s < 0) + b * c, out + o)
    half, board = thick / 2, 0.0035
    cover = kit("paint")
    back = [(half * math.sin(math.pi * t / 2), 0.007 * math.cos(math.pi * t / 2)) for t in (-1, -0.5, 0, 0.5, 1)]
    grid(cover, lambda i, b: (at(back[int(i)][0], b, back[int(i)][1]), shade(colour, 0.95 + 0.25 * back[int(i)][1] / 0.007)), list(range(5)), [high, 0.0], True)
    for side in (-1, 1):
        o = half * side
        v = [at(o, b, z) for b, z in ((0, 0), (high, 0), (high, -deep), (0, -deep))]
        cover.add(v, [(0, 1, 2, 3) if side > 0 else (3, 2, 1, 0)], shade(colour, 0.9))
        i = o - side * board
        cover.add([at(o, high, 0), at(i, high, 0), at(i, high, -deep), at(o, high, -deep)], [(0, 1, 2, 3) if side > 0 else (3, 2, 1, 0)], shade(colour, 0.7))
    a, b = half - board, high - 0.006
    kit("paper").add([at(-a, b, 0), at(a, b, 0), at(a, b, -deep + 0.006), at(-a, b, -deep + 0.006)], [(0, 1, 2, 3)], (0.62, 0.55, 0.42))
    for t in (0.16, 0.8):
        ring = [(x * 1.02, z + 0.0016) for x, z in back]
        grid(cover, lambda i, b: (at(ring[int(i)][0], b, ring[int(i)][1]), shade(colour, 0.6)), list(range(5)), [high * t + 0.005, high * t - 0.005], True)
    if label:
        w, middle, tall = half * rng.uniform(0.5, 0.75), high * rng.uniform(0.56, 0.7), rng.uniform(0.03, 0.06)
        paper = tint(rng, (0.74, 0.66, 0.52), 0.15)
        kit("paper").add([at(x, middle + b, 0.0085 - 0.002 * abs(x) / w) for x, b in ((-w, tall / 2), (-w, -tall / 2), (w, -tall / 2), (w, tall / 2))], [(0, 1, 2, 3)], paper)
        for b in (0.007, -0.006):
            length = w * rng.uniform(0.45, 0.75)
            kit("paper").add([at(x, middle + b + d, 0.0092) for x, d in ((-length, 0.002), (-length, -0.001), (length, -0.001), (length, 0.002))], [(0, 1, 2, 3)], INK)


def build_archive(batch):
    """Sixty years of ledgers, a book for each: 59 in the niche and the last one on the table."""
    rng = random.Random(404)
    kit = fu.Kit(batch, "Archive", "ArchiveCloth")
    u0, u1, y0, y1, deep = NICHE
    wood = kit("wood")
    for y in (y0 + 0.026, SHELF_Y):
        timber(wood, RIGHT(u0, y, -deep / 2 - 0.004), RIGHT(u1, y, -deep / 2 - 0.004), deep - 0.01, 0.026, (0.72, 0.64, 0.55), 0.25, 0.004)
    timber(wood, RIGHT(u0 - 0.17, y1 + 0.13, -0.05), RIGHT(u1 + 0.17, y1 + 0.13, -0.05), 0.135, 0.145, (0.82, 0.74, 0.64), 0.25, 0.01)
    count = 0
    for y, number in ((y0 + 0.026, 30), (SHELF_Y, 29)):
        widths = [rng.uniform(0.034, 0.056) for _ in range(number)]
        room = u1 - u0 - 0.03
        gap_at = rng.randrange(12, 22)
        scale = min(1.0, (room - 0.09) / sum(widths))
        u = u0 + 0.012
        for i, w in enumerate(w * scale for w in widths):
            lean = 0.0
            if gap_at - 3 <= i < gap_at:
                lean = 0.10 + 0.03 * (i - gap_at + 3)
            elif i == gap_at:
                u += 0.055
            age = count / 58
            colour = shade(tint(rng, rng.choice(LEATHER), 0.12), lerp(0.8, 1.25, age))
            high = rng.choice((0.33, 0.35, 0.36, 0.37)) + rng.uniform(-0.008, 0.008)
            book(kit, RIGHT, u + w / 2, y + 0.0005, -0.035 + rng.uniform(-0.012, 0.008), w - 0.0015, high, 0.2, colour, lean, rng.random() < 0.6, rng)
            u += w + (0.012 if lean else 0.0)
            count += 1
    assert count == 59

    # An embroidered towel hangs over the timber, as over a picture that is honoured.
    linen = kit("laundry")
    for side, hem in ((u0 - 0.10, 6.86), (u1 + 0.10, 6.93)):
        phase = rng.uniform(0, TAU)

        def towel(u, y, s=side, h=hem, f=phase):
            v = clamp((7.87 - y) / (7.87 - h))
            wide = 0.085 * (1.0 - 0.18 * smoothstep(0.0, 0.3, v) + 0.25 * v)
            out = 0.026 + 0.009 * math.sin(3.2 * math.pi * u + f + v) * (0.4 + 0.6 * v)
            return RIGHT(s + u * wide, y, out), (0.97, 0.95, 0.9)
        rows = [(hem + 0.02, hem + 0.045), (hem + 0.06, hem + 0.12), (hem + 0.135, hem + 0.15), (hem + 0.18, hem + 0.20)]
        edges = sorted({7.87, 7.7, 7.5, 7.3, hem + 0.25, hem, *(e for r in rows for e in r)}, reverse=True)
        for y_top, y_low in zip(edges, edges[1:]):
            red = any(a - 1e-6 <= y_low and y_top <= b + 1e-6 for a, b in rows)
            broad = y_top - y_low > 0.05 and red
            us = spread(-1, 1, 12)
            if broad:
                # Lozenges: cells of thread, red and white by turns.
                ys = spread(y_top, y_low, 4)
                for i in range(12):
                    for j in range(4):
                        c = EMBROIDERY if (abs(i % 6 - 2.5) + abs(j - 1.5)) < 2.6 else (0.95, 0.93, 0.88)
                        grid(linen, lambda u, y, k=c: (towel(u, y)[0], k), us[i:i + 2], ys[j:j + 2])
            else:
                grid(linen, lambda u, y, r=red: (towel(u, y)[0], EMBROIDERY if r else shade(towel(u, y)[1], 0.94 + 0.05 * math.sin(3.2 * math.pi * u + phase))), us, [y_top, y_low])
        grid(linen, lambda u, o, s=side: (RIGHT(s + u * 0.085, 7.872 + 0.002 * o, 0.028 * o), (0.93, 0.91, 0.86)), spread(-1, 1, 4), [0.0, 1.0])


def build_table(batch):
    rng = random.Random(405)
    kit = fu.Kit(batch, "Table")
    part = kit("wood")
    x0, x1 = float(TABLE.low[0]), float(TABLE.high[0])
    z0, z1 = float(TABLE.low[2]), float(TABLE.high[2])

    def scrubbed(base):
        """Pale from sand and soap, darker at the front edge where the hands lie."""
        return lambda p: tuple(clamp(c * (1.0 + 0.10 * perlin(*p, 2.4) - 0.25 * (1 - smoothstep(0.0, 0.05, p[0] - x0)))) for c in base)
    n = 4
    for i in range(n):
        x = lerp(x0, x1, (i + 0.5) / n)
        timber(part, (x, TABLE_Y, z0 + rng.uniform(0.0, 0.012)), (x, TABLE_Y, z1 - rng.uniform(0.0, 0.012)), (x1 - x0) / n - 0.003, 0.036,
               scrubbed(tint(rng, (0.93, 0.86, 0.76), 0.06)), 0.2, 0.004, bend=0.0005)
    for x in (x0 + 0.05, x1 - 0.05):
        timber(part, (x, TABLE_Y - 0.036, z0 + 0.05), (x, TABLE_Y - 0.036, z1 - 0.05), 0.026, 0.07, (0.74, 0.66, 0.56), 0.3, 0.004)
    for name in ("Props/TableLegNear", "Props/TableLegFar"):
        leg = BLOCKS[name]
        z, high = float(leg.center[2]), float(leg.high[1])
        for x in (float(leg.low[0]) + 0.05, float(leg.high[0]) - 0.05):
            timber(part, (x, FLOOR_Y, z + 0.036), (x, high, z + 0.036), 0.085, 0.072, tint(rng, (0.80, 0.72, 0.62), 0.05), 0.2, 0.008, (0.0, 0.0, 1.0))
        for y, tall in ((high, 0.09), (FLOOR_Y + 0.17, 0.07)):
            timber(part, (float(leg.low[0]) + 0.03, y, z), (float(leg.high[0]) - 0.03, y, z), 0.045, tall, (0.76, 0.68, 0.58), 0.2, 0.005)
    timber(part, (5.48, FLOOR_Y + 0.165, float(BLOCKS["Props/TableLegNear"].center[2])),
           (5.48, FLOOR_Y + 0.165, float(BLOCKS["Props/TableLegFar"].center[2])), 0.04, 0.06, (0.72, 0.64, 0.55), 0.3, 0.005)
    build_ledger(kit, rng)
    build_table_things(kit, rng)
    build_under_table(kit, rng)


def build_ledger(kit, rng):
    """The surge ledger, open at the last pages. For its reader, who faces the wall, the lines run
    toward +z. Every day has a line: the date, some words, and a bar as long as the water was high.
    The six great surges of this year are written in red."""
    cx, cz = float(LEDGER.center[0]), float(LEDGER.center[2])
    deep, wide = float(LEDGER.size[0]), float(LEDGER.size[2]) / 2
    frame = Frame((cx, TABLE_Y, cz), -math.pi / 2)  # x to the right of the reader, z toward the reader
    cover, paper = kit("paint"), kit("paper")
    leather = (0.27, 0.13, 0.09)
    box(cover, frame, (0.0, 0.004, 0.0), (2 * wide, 0.008, deep), leather, 0.002)
    heights = {-1: 0.064, 1: 0.036}  # most of the pages are full

    def page(side, a):
        """The height of the paper at a distance from the fold."""
        t = clamp(a / (wide - 0.012))
        full = heights[side]
        return 0.008 + full * (0.45 + 0.55 * smoothstep(0.0, 0.22, t) + 0.10 * math.sin(math.pi * t) - 0.10 * t * t)
    end = wide - 0.012
    for side in (-1, 1):
        steps = [0.0, 0.006, 0.015, 0.03, 0.05, 0.08, 0.12, 0.17, 0.22, end]
        us = [side * a for a in steps]
        us = us if side > 0 else us[::-1]
        z_near, z_far = deep / 2 - 0.01, -deep / 2 + 0.01
        page_tint = (0.97, 0.93, 0.83)
        grid(paper, lambda u, z, s=side: (frame(u, page(s, abs(u)), z),
                                          shade(page_tint, 0.98 - 0.32 * math.exp(-abs(u) / 0.012) - 0.10 * smoothstep(0.7, 1.0, abs(z) / z_near))),
             us, spread(z_far, z_near, 6))
        # The edges of the leaves, in layers.
        layers = 7
        for k in range(layers):
            c = shade((0.86, 0.78, 0.62), 0.9 if k % 2 else 0.62)
            t0, t1 = k / layers, (k + 1) / layers
            for z, order in ((z_near, us), (z_far, us[::-1])):
                grid(paper, lambda u, t, zz=z, s=side: (frame(u, 0.008 + (page(s, abs(u)) - 0.008) * t, zz), c), order, [t1, t0], False)
            outer = side * end
            zs = [z_near, z_far] if side > 0 else [z_far, z_near]
            grid(paper, lambda z, t, o=outer, s=side: (frame(o, 0.008 + (page(s, abs(o)) - 0.008) * t, z), c), zs, [t1, t0], False)

    floods = {(-1, 2), (-1, 9), (-1, 16), (1, 1), (1, 6), (1, 10)}
    pen = Pen(paper, lambda a, b, lift: frame(a, page(-1 if a < 0 else 1, abs(a)) + lift, -b), rng, 0.0007)
    lines, pitch = 21, (deep - 0.075) / 21
    for side in (-1, 1):
        left = -end + 0.014 if side < 0 else 0.026
        right = -0.026 if side < 0 else end - 0.014
        top = deep / 2 - 0.034
        for a in (left + 0.046, right - 0.062):
            pen.line([(a, top + 0.008), (a, -deep / 2 + 0.03)], 0.0011, (0.72, 0.42, 0.34), 0.08, 0.1, 1.0)
        pen.scribble(left + 0.05, left + 0.14, top + 0.009, 0.007, INK, 0.0016)
        written = lines if side < 0 else 11
        for k in range(lines):
            b = top - k * pitch
            for a0, a1 in ((left, left + 0.02), (left + 0.02, left + 0.05), (left + 0.05, right)):
                pen.line([(a0, b - 0.002), (a1, b - 0.002)], 0.0009, (0.66, 0.66, 0.62), 0.03, 0.0, 1.0)
            if k >= written:
                continue
            flood = (side, k) in floods
            ink = RED_INK if flood else tint(rng, INK, 0.2)
            thick = 0.0021 if flood else 0.0016
            pen.scribble(left + 0.004, left + 0.042, b, 0.006, ink, thick)
            pen.scribble(left + 0.052, lerp(left + 0.052, right - 0.068, 1.0 if flood else rng.uniform(0.45, 1.0)), b, 0.006, ink, thick)
            level = 0.056 if flood else 0.016 + 0.012 * (0.5 + 0.5 * math.sin(k * 0.55 + side)) + rng.uniform(0.0, 0.004)
            pen.line([(right - 0.058, b + 0.003), (right - 0.058 + level, b + 0.003)], 0.0062 if flood else 0.0042, ink, 0.02, 0.15, 1.0)
    # A ribbon in the fold and the pen where she has stopped writing.
    tape = [(0.004, page(1, 0.004) + 0.002, -deep / 2 + 0.01), (0.007, page(1, 0.007) + 0.002, 0.0), (0.012, page(1, 0.012) + 0.002, deep / 2 - 0.02),
            (0.018, 0.018, deep / 2 + 0.008), (0.022, 0.002, deep / 2 + 0.03)]
    ribbon = [(frame(x - 0.004, y, z), frame(x + 0.004, y, z)) for x, y, z in tape]
    cover.add([p for pair in ribbon for p in pair], [(2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1) for i in range(4)], (0.55, 0.13, 0.10))
    y = page(1, 0.14)
    tube(cover, [frame(0.07, y + 0.006, 0.055), frame(0.19, y + 0.008, 0.10)], [0.0026, 0.004], 6, (0.30, 0.16, 0.10))
    tube(kit("brass"), [frame(0.07, y + 0.006, 0.055), frame(0.045, page(1, 0.045) + 0.0035, 0.0455)], [0.0028, 0.0006], 5, (0.8, 0.75, 0.6))


def candle(kit, frame, height, radius=0.011, lit_before=True):
    """A candle that stands on y = 0 and has burnt before: a hollow top and a black wick."""
    lathe(kit("paint"), frame, [(radius, 0.0), (radius, height * 0.5), (radius * 0.97, height - 0.004), (radius * 0.8, height), (radius * 0.4, height - 0.004), (0.0, height - 0.005)], 9, WAX)
    if lit_before:
        beam(kit("paint"), frame(0.0, height - 0.006, 0.0), frame(0.002, height + 0.009, 0.001), 0.002, 0.002, (0.08, 0.07, 0.06))


def match_tube(kit, a, b, radius=0.0115):
    """A tin tube of dry matches, closed with red wax: the money of the station."""
    d = norm(sub(b, a))
    tube(kit("brass"), [a, b], radius, 9, TIN)
    tube(kit("paint"), [add(b, mul(d, -0.012)), add(b, mul(d, 0.005))], [radius * 1.12, radius * 0.8], 9, (0.60, 0.10, 0.07))


def build_table_things(kit, rng):
    y = TABLE_Y
    # Inkwell: a square glass, nearly black, with a brass rim.
    f = Frame((5.545, y, 26.87), 0.2)
    box(kit("clay"), f, (0.0, 0.02, 0.0), (0.05, 0.04, 0.05), (0.30, 0.36, 0.42), 0.006)
    lathe(kit("brass"), Frame(f(0, 0.04, 0)), [(0.017, 0.0), (0.018, 0.01), (0.013, 0.012), (0.012, 0.002)], 10)
    disc(kit("paint"), Frame(f(0, 0.045, 0)), 0.0125, 0.0, 10, (0.05, 0.05, 0.08))
    # A candle on a tin plate.
    f = Frame((5.55, y, 27.02))
    lathe(kit("brass"), f, [(0.036, 0.0), (0.05, 0.008), (0.047, 0.010), (0.034, 0.003), (0.014, 0.003), (0.014, 0.02), (0.012, 0.02), (0.0, 0.004)], 14, (0.8, 0.74, 0.62))
    candle(kit, Frame(f(0, 0.004, 0)), 0.075, 0.0105)
    for a in (0.4, 2.2, 3.9):
        lathe(kit("paint"), Frame(f(0.018 * math.cos(a), 0.0035, 0.018 * math.sin(a))), [(0.008, 0.0), (0.006, 0.003), (0.0, 0.004)], 6, WAX)
    # Tubes with matches in a small rack, and two that lie before it.
    f = Frame((5.565, y, 27.19), 0.06)
    box(kit("wood"), f, (0.0, 0.014, 0.0), (0.05, 0.028, 0.17), (0.72, 0.62, 0.5), 0.003)
    for i in range(6):
        match_tube(kit, f(0.0, 0.012, -0.068 + 0.0272 * i), f(rng.uniform(-0.002, 0.002), 0.13 + rng.uniform(-0.004, 0.004), -0.068 + 0.0272 * i))
    match_tube(kit, (5.50, y + 0.0115, 27.32), (5.60, y + 0.0115, 27.35))
    # A jug for the bowls, and four spoons beside it.
    f = Frame((5.565, y, 26.4), 0.5)
    glaze = (0.62, 0.50, 0.42)
    profile = [(0.045, 0.0), (0.062, 0.02), (0.075, 0.07), (0.070, 0.11), (0.047, 0.155), (0.041, 0.18), (0.049, 0.205), (0.045, 0.206), (0.036, 0.18), (0.04, 0.15), (0.0, 0.14)]
    lathe(kit("clay"), f, profile, 18, lambda i, j: shade(glaze, 1.35 if 3 <= i <= 6 else 0.8 if i > 7 else 1.0))
    tube(kit("clay"), [f(0.047, 0.185, 0.0), f(0.085, 0.175, 0.0), f(0.098, 0.125, 0.0), f(0.072, 0.075, 0.0)], [0.008, 0.009, 0.009, 0.007], 7, glaze)


def build_under_table(kit, rng):
    """Her chest and her stool stand under the table, where nobody can walk."""
    wood, iron = kit("wood"), kit("iron")
    f = Frame((5.32, FLOOR_Y, 27.2), -math.pi / 2)  # its front looks into the room
    wide, deep = 0.74, 0.5
    colour = (0.62, 0.42, 0.30)
    for r in range(3):
        y0, h = 0.03 + r * 0.095, 0.092
        box(wood, f, (0.0, y0 + h / 2, 0.0), (wide, h, deep), tint(rng, colour, 0.08), 0.004)
    box(wood, f, (0.0, 0.0155, 0.0), (wide + 0.02, 0.03, deep + 0.02), shade(colour, 0.7), 0.004)
    lid = [(-0.26, 0.0), (-0.25, 0.035), (-0.17, 0.068), (0.0, 0.082), (0.17, 0.068), (0.25, 0.035), (0.26, 0.0)]
    verts = [f(x, 0.318 + b, a) for x in (-wide / 2 - 0.008, wide / 2 + 0.008) for a, b in lid]
    n = len(lid)
    wood.add(verts, [(j, n + j, n + j + 1, j + 1)[::-1] for j in range(n - 1)] + [tuple(range(n)), tuple(reversed(range(n, 2 * n)))], tint(rng, colour, 0.05))
    for x in (-0.27, 0.27):
        strip = [f(x + s, 0.3195 + b * 1.02, a * 1.012) for a, b in lid for s in (-0.018, 0.018)]
        iron.add(strip, [(2 * j, 2 * j + 1, 2 * j + 3, 2 * j + 2)[::-1] for j in range(n - 1)], (0.8, 0.72, 0.66))
        box(iron, f, (x, 0.16, deep / 2 + 0.002), (0.036, 0.3, 0.005), (0.8, 0.72, 0.66))
    box(iron, f, (0.0, 0.275, deep / 2 + 0.004), (0.075, 0.085, 0.008), (0.75, 0.68, 0.6), 0.002)
    box(iron, f, (0.0, 0.325, deep / 2 + 0.012), (0.03, 0.06, 0.008), (0.85, 0.78, 0.7), 0.002)
    disc(iron, Frame(f(0.0, 0.27, deep / 2 + 0.009)), 0.002, 0.0, 4, (0.05, 0.05, 0.05))
    # Painted flowers on the front, nearly rubbed off.
    pen = Pen(kit("paint"), lambda a, b, o: f(a, b, deep / 2 + 0.0005 + o), rng)
    for cx, k in ((-0.14, 1), (0.14, -1)):
        for j in range(6):
            a = TAU * j / 6
            pen.line([(cx + 0.012 * math.cos(a), 0.17 + 0.012 * math.sin(a)), (cx + 0.036 * math.cos(a), 0.17 + 0.036 * math.sin(a))], 0.016, (0.62, 0.24, 0.16), 0.02, 0.2)
        pen.line([(cx, 0.13), (cx + k * 0.02, 0.09), (cx + k * 0.06, 0.07)], 0.006, (0.30, 0.38, 0.22), 0.02)
        pen.line([(cx + k * 0.015, 0.095), (cx - k * 0.03, 0.08)], 0.012, (0.30, 0.38, 0.22), 0.02)
    fu.stool(kit, Frame((5.15, FLOOR_Y, 26.60), 0.05), rng, 0.45)


def pinned(kit, frame, u, y, wide, high, rng, draw, roll=0.0):
    """A sheet of paper on the wall, held by a nail in two corners, its lower corners curling."""
    c, s = math.cos(roll), math.sin(roll)

    def at(a, b, lift=0.0):
        curl = 0.018 * smoothstep(0.3, 1.0, -b / high + 0.3) * (abs(a) / (wide / 2)) ** 2
        return frame(u + a * c - b * s, y + a * s + b * c, 0.019 + curl + lift)
    base = tint(rng, (0.93, 0.87, 0.74), 0.06)
    grid(kit("paper"), lambda a, b: (at(a, b), shade(base, 0.9 + 0.12 * perlin(a, b, u, 6.0) - 0.18 * smoothstep(0.8, 1.0, max(abs(a) / wide, abs(b) / high) * 2))),
         spread(-wide / 2, wide / 2, 6), spread(high / 2, -high / 2, 6))
    for a in (-1, 1):
        p = at(a * (wide / 2 - 0.012), high / 2 - 0.012, 0.003)
        lathe(kit("iron"), Frame(p), [(0.006, -0.003), (0.006, 0.003), (0.0, 0.004)], 6, (0.8, 0.7, 0.6))
    draw(Pen(kit("paper"), at, rng, 0.0009), wide, high)


def draw_levels(pen, wide, high):
    """The water of a year as a curve over a grid."""
    w, h = wide / 2 - 0.02, high / 2 - 0.03
    for k in range(6):
        b = lerp(-h, h, k / 5)
        pen.line([(-w, b), (w, b)], 0.0014, (0.62, 0.62, 0.58), 0.06, 0.1)
    for k in range(13):
        a = lerp(-w, w, k / 12)
        pen.line([(a, -h), (a, h)], 0.0014, (0.62, 0.62, 0.58), 0.06, 0.1)
    points = []
    for k in range(73):
        t = k / 72
        flood = sum(math.exp(-((t - c) / 0.014) ** 2) * k2 for c, k2 in ((0.09, 0.7), (0.24, 0.85), (0.31, 0.75), (0.47, 0.95), (0.66, 0.7), (0.86, 0.8)))
        points.append((lerp(-w, w, t), lerp(-h, h, clamp(0.22 + 0.05 * math.sin(9 * t) + 0.04 * math.sin(23 * t) + flood * 0.72))))
    pen.line(points, 0.0045, (0.18, 0.24, 0.32), 1.0, 0.15)


def draw_letter(pen, wide, high):
    for k in range(int((high - 0.05) / 0.017)):
        b = high / 2 - 0.03 - 0.017 * k
        pen.scribble(-wide / 2 + 0.018, wide / 2 - 0.018 * (1 + (k % 3)), b, 0.0075, INK, 0.0019)


def draw_section(pen, wide, high):
    """A section of a vaulted canal with the levels of its water."""
    w, h = wide * 0.38, high * 0.36
    for r in (1.0, 0.93):
        arch = [(-w * r, -h), *((w * r * -math.cos(math.pi * i / 14), h * 1.7 * r * math.sin(math.pi * i / 14) - h * 0.75) for i in range(15)), (w * r, -h)]
        pen.line(arch, 0.0028, INK, 0.05)
    for b, c in ((-0.8, (0.20, 0.30, 0.42)), (-0.45, (0.20, 0.30, 0.42)), (0.05, RED_INK)):
        half = w * 0.9
        pen.line([(lerp(-half, half, i / 10), h * b + 0.002 * (-1) ** i) for i in range(11)], 0.003, c, 1.0)
        pen.scribble(half + 0.01, wide / 2 - 0.004, h * b, 0.006, c, 0.0017)


def build_wall_things(batch):
    rng = random.Random(406)
    kit = fu.Kit(batch, "WallThings", "WallCloth")
    iron = kit("iron")
    build_water_marks(kit, rng)

    # To the right of the niche: papers, candles by their wicks, a ladle and a strainer.
    pinned(kit, RIGHT, 5.02, 7.42, 0.42, 0.30, rng, draw_levels, 0.015)
    pinned(kit, RIGHT, 5.50, 7.36, 0.20, 0.28, rng, draw_letter, -0.03)
    pinned(kit, RIGHT, 4.94, 7.06, 0.26, 0.22, rng, draw_section, -0.02)
    pinned(kit, RIGHT, 5.24, 7.04, 0.17, 0.23, rng, draw_letter, 0.04)
    for u, count in ((5.56, 7), (5.72, 6)):
        tube(iron, [RIGHT(u, 7.0, 0.0), RIGHT(u, 7.004, 0.04)], 0.004, 5, (0.7, 0.6, 0.52))
        for i in range(count):
            a = (i - (count - 1) / 2) * 0.0205
            foot, head = RIGHT(u + a, 6.70 + rng.uniform(-0.006, 0.006), 0.023 + 0.006 * (i % 2)), RIGHT(u + a * 0.75, 6.92, 0.026 + 0.006 * (i % 2))
            tube(kit("paint"), [foot, head], [0.0105, 0.0095], 7, tint(rng, WAX, 0.05))
            beam(kit("paint"), head, RIGHT(u, 7.0, 0.03), 0.0018, 0.0018, (0.8, 0.76, 0.66))
        tube(kit("rope"), [RIGHT(u - 0.08, 6.82, 0.034), RIGHT(u, 6.815, 0.044), RIGHT(u + 0.08, 6.82, 0.034)], 0.004, 5, (0.8, 0.7, 0.55))

    build_bed(kit, rng)
    build_ladder(kit, rng)

    # The curtain of the doorway, drawn aside, and pegs beside it.
    rail = 8.13
    tube(iron, [FRONT(1.95, rail, 0.032), FRONT(4.45, rail, 0.032)], 0.009, 7, (0.75, 0.68, 0.62))
    for u in (2.0, 4.4):
        box(iron, FRONT, (u, rail, 0.016), (0.02, 0.04, 0.034), (0.75, 0.68, 0.62))

    def on_rail(t):
        return FRONT(lerp(3.86, 4.24, t), rail, 0.034)
    colour = (0.60, 0.42, 0.30)
    curtain = cloth.Hanging(rng, on_rail, 0.0, 1.0, FRONT.z, rail - FLOOR_Y - 0.09, 9, 0.016, [colour], 0.4, 0.02, 0.02, 0.25, 0.01)
    curtain.build([kit("sailcloth")], 4, 12)
    curtain.tabs(kit("sailcloth"), shade(colour, 0.8), 0.03)
    tube(kit("rope"), [FRONT(3.97, 6.77, 0.018), FRONT(4.05, 6.755, 0.05), FRONT(4.13, 6.77, 0.018)], 0.007, 5, (0.85, 0.74, 0.55))

    board = (4.62, 5.78, 7.32)
    timber(kit("wood"), FRONT(board[0], board[2] + 0.05, 0.012), FRONT(board[1], board[2] + 0.05, 0.012), 0.024, 0.1, (0.78, 0.69, 0.58), 0.3, 0.006)
    for i in range(5):
        u = lerp(board[0] + 0.1, board[1] - 0.1, i / 4)
        tube(kit("wood"), [FRONT(u, board[2], 0.02), FRONT(u, board[2] + 0.014, 0.05)], [0.009, 0.012], 7, (0.7, 0.6, 0.48))
    shawl(kit, rng, FRONT, 4.95, board[2] + 0.012, 0.40, 0.98, (0.46, 0.28, 0.25), (0.24, 0.25, 0.28))
    apron(kit, rng, FRONT, 5.42, board[2] + 0.012, 0.36, 0.72, (0.52, 0.55, 0.58))

    # To the left of the door: a coil of rope and the tools for the bearings of the bell.
    timber(kit("wood"), FRONT(0.35, 7.40, 0.012), FRONT(1.45, 7.40, 0.012), 0.024, 0.09, (0.74, 0.66, 0.56), 0.3, 0.006)
    for u in (0.55, 0.95, 1.18, 1.36):
        tube(iron, [FRONT(u, 7.36, 0.02), FRONT(u, 7.352, 0.042), FRONT(u, 7.372, 0.048)], 0.0045, 5, (0.75, 0.66, 0.58))
    for k in range(7):
        r, drop = 0.115 + 0.006 * (k % 3), 0.20 + 0.012 * (k % 4)
        loop = [FRONT(0.55 + r * math.sin(a) * (0.75 + 0.25 * math.cos(a / 2)), 7.365 - drop * (1 - math.cos(a)), 0.016 + 0.0045 * k) for a in spread(0.0, TAU, 18)]
        tube(kit("rope"), loop, 0.0065, 5, tint(rng, (0.82, 0.72, 0.55), 0.08), caps=False)
    # A mallet, a grease tin on a wire and a spanner for the bolts of the straps.
    tube(kit("wood"), [FRONT(0.95, 7.38, 0.03), FRONT(0.95, 7.10, 0.03)], [0.009, 0.011], 7, (0.86, 0.76, 0.6))
    box(kit("wood"), FRONT, (0.95, 7.08, 0.026), (0.14, 0.075, 0.05), (0.62, 0.52, 0.42), 0.008)
    tube(iron, [FRONT(1.18, 7.36, 0.04), FRONT(1.145, 7.24, 0.03), FRONT(1.145, 7.2, 0.028)], 0.002, 4, (0.7, 0.62, 0.55))
    tube(iron, [FRONT(1.18, 7.36, 0.04), FRONT(1.215, 7.24, 0.03), FRONT(1.215, 7.2, 0.028)], 0.002, 4, (0.7, 0.62, 0.55))
    lathe(iron, Frame(FRONT(1.18, 7.1, 0.026)), [(0.034, 0.0), (0.037, 0.004), (0.037, 0.105), (0.035, 0.106), (0.034, 0.085), (0.0, 0.085)], 14,
          lambda i, j: (0.12, 0.11, 0.10) if i >= 4 else (0.68, 0.6, 0.52), squash=(1.0, 0.62))
    tube(iron, [FRONT(1.36, 7.36, 0.03), FRONT(1.36, 7.12, 0.022)], 0.010, 6, (0.9, 0.84, 0.78))
    for a in (-1, 1):
        beam(iron, FRONT(1.36, 7.13, 0.022), FRONT(1.36 + a * 0.028, 7.075, 0.022), 0.016, 0.014, (0.9, 0.84, 0.78))


def build_water_marks(kit, rng):
    """The great surges of the wall in the hall once more, side by side, each with its date."""
    pen = Pen(kit("paint"), lambda a, b, o: RIGHT(a, b, 0.0175 + o), rng, 0.0006)
    base, scale = 6.55, 0.52
    left, right = 0.34, 2.30
    pen.line([(lerp(left - 0.1, right + 0.06, i / 40), base + 0.007 * math.sin(i * 1.4)) for i in range(41)], 0.022, (0.46, 0.60, 0.70), 0.06)
    pen.line([(left - 0.06, base - 0.04), (left - 0.056, 7.3), (left - 0.06, 8.05)], 0.014, WHITE_PAINT, 0.1)
    for k in range(1, 14):
        pen.line([(left - 0.06, base + k * 0.1 * scale * 2), (left - (0.0 if k % 5 == 0 else 0.03), base + k * 0.1 * scale * 2)], 0.01, WHITE_PAINT)
    marks = [*LEVELS, (2.5, "9.IV", (0.68, 0.27, 0.17), 1.0)]
    order = list(range(len(marks) - 1))
    rng.shuffle(order)
    order.append(len(marks) - 1)
    for i, k in enumerate(order):
        height, date, colour, _length = marks[k]
        colour = shade(colour, rng.uniform(0.78, 0.95))
        u = lerp(left + 0.09, right - 0.05, i / (len(order) - 1))
        top = base + height * scale
        last = i == len(order) - 1
        pen.line([(u, base + 0.03), (u + rng.uniform(-0.006, 0.006), top)], 0.016 if last else 0.011, colour, 0.08, 0.3)
        pen.line([(u - 0.055, top), (u + 0.055, top + rng.uniform(-0.004, 0.004))], 0.026 if last else 0.018, colour, 0.04)
        size = 0.062 if last else 0.05
        length = sum(WIDTH.get(c, 0.74) for c in date) * size
        pen.text(date, u - length / 2, top + 0.032, size, colour, 0.0095 if last else 0.008)
    # Today's tally at the foot of it.
    for g in range(11):
        u = left + 0.03 + g * 0.115
        for j in range(4):
            pen.line([(u + j * 0.018, base - 0.17), (u + j * 0.018 + rng.uniform(-0.004, 0.004), base - 0.09)], 0.007, WHITE_PAINT, 0.05)
        if g < 10:
            pen.line([(u - 0.014, base - 0.155), (u + 0.068, base - 0.105)], 0.007, WHITE_PAINT, 0.05)


def build_bed(kit, rng):
    """Her bed is hinged to the left wall and folded up by day: slats and the striped sack of straw
    behind them, two legs folded flat, and the chains on which it hangs at night. Over it hangs a
    woven rug, as over every bed that stands at a cold wall."""
    wood, iron = kit("wood"), kit("iron")
    u0, u1, y0, y1 = 1.14, 3.10, 6.02, 6.80

    def ticking(u, y):
        stripe = (u * 24.0) % 1.0 < 0.3
        puff = 0.5 + 0.5 * math.cos((u - u0) / 0.151 * TAU)
        return LEFT(u, y, 0.015 + 0.009 * puff + 0.002 * perlin(u, y, 2.0, 6.0)), shade((0.34, 0.38, 0.44) if stripe else (0.70, 0.64, 0.54), 0.75 + 0.25 * puff)
    stations = [u0 + 0.04 + k * 0.0416667 / 2 for k in range(int((u1 - u0 - 0.08) / 0.0208333) + 1)]
    for a, b in zip(stations, stations[1:]):
        middle = ticking((a + b) / 2, y0)[1]
        grid(kit("sailcloth"), lambda u, y, c=middle: (ticking(u, y)[0], c), [a, b], spread(y1 - 0.03, y0 + 0.03, 4), False)
    count = 13
    for k in range(count):
        u = lerp(u0 + 0.10, u1 - 0.10, k / (count - 1)) + rng.uniform(-0.006, 0.006)
        timber(wood, LEFT(u, y0 + 0.03, 0.030), LEFT(u, y1 - 0.03, 0.030), 0.068, 0.010, tint(rng, (0.84, 0.74, 0.60), 0.10), 0.3, 0.003, LEFT.z)
    for y in (y0 + 0.07, y1):
        timber(wood, LEFT(u0, y, 0.034), LEFT(u1, y, 0.034), 0.032, 0.07, tint(rng, (0.92, 0.80, 0.64), 0.05), 0.35, 0.006)
    for u in (u0 + 0.03, u1 - 0.03):
        timber(wood, LEFT(u, y0 + 0.065, 0.046), LEFT(u, y1 - 0.065, 0.046), 0.062, 0.030, tint(rng, (0.88, 0.77, 0.62), 0.05), 0.35, 0.005, LEFT.z)
    for u, way in ((u0 + 0.13, 1), (u1 - 0.13, -1)):
        timber(wood, LEFT(u, y1 - 0.13, 0.049), LEFT(u + way * 0.44, y1 - 0.15, 0.049), 0.05, 0.018, (0.98, 0.86, 0.68), 0.3, 0.004, LEFT.z)
        tube(iron, [LEFT(u + way * 0.025, y1 - 0.131, 0.03), LEFT(u + way * 0.025, y1 - 0.131, 0.0505)], 0.012, 7, (0.8, 0.72, 0.64))
    for u in (u0 + 0.3, u1 - 0.3):
        box(iron, LEFT, (u, y0 - 0.03, 0.006), (0.05, 0.11, 0.008), (0.75, 0.66, 0.58))
        tube(iron, [LEFT(u - 0.03, y0 + 0.004, 0.02), LEFT(u + 0.03, y0 + 0.004, 0.02)], 0.011, 7, (0.7, 0.62, 0.55))
        # The hook that keeps it up.
        box(iron, LEFT, (u, y1 + 0.05, 0.007), (0.035, 0.08, 0.008), (0.75, 0.66, 0.58))
        tube(iron, [LEFT(u, y1 + 0.07, 0.012), LEFT(u, y1 + 0.065, 0.045), LEFT(u, y1 - 0.012, 0.05)], 0.0055, 5, (0.85, 0.78, 0.7))
    for u, way in ((u0 - 0.03, 1), (u1 + 0.03, -1)):
        tube(iron, [LEFT(u, 7.20, 0.0), LEFT(u, 7.205, 0.03)], 0.006, 5, (0.8, 0.7, 0.6))
        chain(iron, [LEFT(u, 7.19, 0.028), LEFT(u - way * 0.01, 6.95, 0.022), LEFT(u + way * 0.02, 6.72, 0.03), LEFT(u + way * 0.05, 6.70, 0.046)], 0.03)
    build_kilim(kit, rng, u0 + 0.06, u1 - 0.06, 6.98, 7.86)


def build_kilim(kit, rng, u0, u1, y0, y1):
    """A rug with stepped lozenges, woven in cells of colour."""
    part = kit("sailcloth")
    madder, night, ochre, sheep, moss = (0.40, 0.21, 0.18), (0.21, 0.23, 0.27), (0.50, 0.38, 0.23), (0.58, 0.51, 0.41), (0.29, 0.32, 0.25)
    columns, rows = 60, 30

    def colour_of(i, j):
        i, j = min(i, columns - 1 - i), min(j, rows - 1 - j)
        if min(i, j) < 1:
            return night
        if min(i, j) < 3:
            along = i if j < 3 else j
            return sheep if (along + min(i, j)) % 4 == 0 else madder if (along + min(i, j)) % 4 == 2 else ochre
        if min(i, j) < 4:
            return night
        # Three lozenges in a row, one inside the other.
        across = abs((i - 4) % 17 - 8.5)
        ring = across + abs(j - 14.5) * 0.95
        for reach, colour in ((2.0, sheep), (4.0, madder), (5.5, night), (7.5, ochre), (9.0, moss)):
            if ring < reach:
                return colour
        return sheep if (i % 6 == 0 and j % 5 == 0) else madder

    def at(u, y):
        v = (y1 - y) / (y1 - y0)
        return LEFT(u, y - 0.012 * v * math.sin(3 * u), 0.028 + 0.009 * math.sin(7.3 * u + 1.2 * v) * (0.3 + 0.7 * v))
    wide, high = (u1 - u0) / columns, (y1 - y0) / rows
    for i in range(columns):
        for j in range(rows):
            u, y = u0 + i * wide, y1 - j * high
            c = tint(rng, colour_of(i, j), 0.07)
            c = shade(mix(c, (0.40, 0.36, 0.30), 0.25), 0.94 + 0.18 * perlin(u, y, 1.0, 2.5))
            part.add([at(u, y), at(u, y - high), at(u + wide, y - high), at(u + wide, y)], [(0, 1, 2, 3)], c)
    for i in range(70):
        u = lerp(u0 + 0.008, u1 - 0.008, i / 69)
        a, b = at(u, y0), at(u + rng.uniform(-0.01, 0.01), y0 - rng.uniform(0.045, 0.06))
        part.add([add(a, mul(LEFT.x, -0.003)), add(b, mul(LEFT.x, -0.003)), add(b, mul(LEFT.x, 0.003)), add(a, mul(LEFT.x, 0.003))], [(0, 1, 2, 3)], sheep)
    timber(kit("wood"), LEFT(u0 - 0.05, y1 + 0.02, 0.026), LEFT(u1 + 0.05, y1 + 0.02, 0.026), 0.024, 0.03, (0.8, 0.7, 0.56), 0.4, 0.005)
    for u in spread(u0 + 0.05, u1 - 0.05, 7):
        box(kit("iron"), LEFT, (u, y1 + 0.02, 0.0405), (0.008, 0.008, 0.004), (0.8, 0.7, 0.6))


def build_ladder(kit, rng):
    """A light ladder for the bell and the shelf, hung flat on the left wall."""
    part = kit("wood")
    u0, u1, y0, y1 = 3.52, 5.66, 6.96, 7.28
    for y in (y0, y1):
        timber(part, LEFT(u0, y, 0.046), LEFT(u1, y, 0.046), 0.042, 0.026, tint(rng, (0.88, 0.78, 0.64), 0.05), 0.4, 0.006, LEFT.z)
    for i in range(8):
        u = lerp(u0 + 0.13, u1 - 0.13, i / 7)
        tube(part, [LEFT(u, y0, 0.034), LEFT(u, y1, 0.034)], 0.0125, 7, tint(rng, (0.94, 0.84, 0.7), 0.05))
    for u in (u0 + 0.45, u1 - 0.45):
        tube(kit("iron"), [LEFT(u, y1 - 0.035, 0.0), LEFT(u, y1 - 0.038, 0.048), LEFT(u, y1 + 0.02, 0.05)], 0.006, 5, (0.76, 0.66, 0.58))


def chain(part, points, pitch, thick=0.0028, colour=(0.8, 0.74, 0.68)):
    """Links along a path, each turned across the one before."""
    lengths = [math.sqrt(dot(sub(b, a), sub(b, a))) for a, b in zip(points, points[1:])]
    count = max(2, round(sum(lengths) / pitch))

    def at(s):
        for a, b, n in zip(points, points[1:], lengths):
            if s <= n:
                return add(a, mul(sub(b, a), s / n))
            s -= n
        return points[-1]
    for i in range(count):
        a, b = at(sum(lengths) * i / count), at(sum(lengths) * (i + 1) / count)
        d = norm(sub(b, a))
        side = norm(cross(d, (0.0, 0.0, 1.0) if abs(d[2]) < 0.8 else (1.0, 0.0, 0.0)))
        if i % 2:
            side = cross(d, side)
        a, b = sub(a, mul(d, pitch * 0.16)), add(b, mul(d, pitch * 0.16))
        w = pitch * 0.27
        ring = [add(a, mul(side, w * 0.6)), add(b, mul(side, w * 0.6)), add(b, mul(side, -w * 0.6)), add(a, mul(side, -w * 0.6))]
        ring = [ring[0], ring[1], ring[2], ring[3], ring[0]]
        tube(part, ring, thick, 4, colour, caps=False)


def shawl(kit, rng, frame, u, y, wide, drop, colour, border):
    """A woollen shawl thrown over a peg: folds that fall from one point, a border and tassels."""
    part = kit("laundry")
    phase = rng.uniform(0, TAU)

    def at(a, v):
        half = wide / 2 * (0.14 + 0.62 * smoothstep(0.0, 0.14, v) + 0.24 * v)
        fold = 0.7 * math.sin(3.5 * math.pi * a + phase) + 0.3 * math.sin(8.0 * math.pi * a + 2.0 * phase)
        hang = drop * v * (0.86 + 0.14 * a * math.sin(phase + 1.0) + 0.05 * fold) - 0.03 * (1 - v) * (1 - abs(a))
        return frame(u + a * half + 0.012 * v * math.sin(5 * v), y - hang, 0.028 + 0.018 * fold * (0.55 + 0.45 * v)), fold
    rows = [0.0, 0.03, 0.07, 0.12, 0.2, 0.32, 0.45, 0.58, 0.7, 0.8, 0.85, 0.89, 0.92, 1.0]
    for v0, v1 in zip(rows, rows[1:]):
        base = border if v0 in (0.85, 0.92) else colour
        grid(part, lambda a, v, c=base: (at(a, v)[0], shade(c, 0.80 + 0.22 * at(a, v)[1])), spread(-1, 1, 30), [v0, v1])
    for i in range(27):
        a = -1 + 2 * i / 26
        p, q = at(a, 1.0)[0], at(a, 1.05)[0]
        part.add([add(p, mul(frame.x, -0.002)), add(q, mul(frame.x, -0.0035)), add(q, mul(frame.x, 0.0035)), add(p, mul(frame.x, 0.002))], [(0, 1, 2, 3)], border)


def apron(kit, rng, frame, u, y, wide, drop, colour):
    part = kit("laundry")
    phase = rng.uniform(0, TAU)

    def at(a, v):
        half = wide / 2 * (0.30 + 0.45 * smoothstep(0.0, 0.2, v) + 0.25 * v)
        fold = math.sin(3.4 * math.pi * a + phase)
        return frame(u + a * half, y - 0.09 - drop * v + 0.03 * abs(a) * (1 - v), 0.025 + 0.014 * fold * (0.4 + 0.6 * v)), shade(colour, 0.85 + 0.13 * fold - 0.12 * v)
    grid(part, at, spread(-1, 1, 14), spread(0.0, 1.0, 7))
    for a in (-1, 1):
        tube(part, [frame(u, y, 0.04), at(a, 0.0)[0]], 0.004, 4, shade(colour, 0.8), caps=False)


def build_high_things(batch):
    """Above 2.2 m: the shelf with her bedding, a line with washing, bundles under the joists."""
    rng = random.Random(407)
    kit = fu.Kit(batch, "HighThings", "HighCloth")
    wood, iron = kit("wood"), kit("iron")
    y, deep = 8.10, 0.34
    for k in range(2):
        timber(wood, LEFT(0.98, y, deep * (k + 0.5) / 2), LEFT(3.55, y, deep * (k + 0.5) / 2), deep / 2 - 0.003, 0.028, tint(rng, (0.80, 0.70, 0.58), 0.08), 0.35, 0.004)
    for u in (1.2, 2.26, 3.32):
        timber(iron, LEFT(u, y - 0.03, 0.0), LEFT(u, y - 0.03, deep - 0.03), 0.03, 0.008, (0.72, 0.64, 0.56), 0.4, 0.001)
        beam(iron, LEFT(u, y - 0.26, 0.006), LEFT(u, y - 0.036, deep - 0.07), 0.024, 0.009, (0.72, 0.64, 0.56))
        box(iron, LEFT, (u, y - 0.16, 0.005), (0.03, 0.26, 0.009), (0.72, 0.64, 0.56))
    # A quilt in a roll, tied twice.
    f = LEFT.moved(1.44, y, 0.17)
    ticking = (0.70, 0.64, 0.54)
    sides = 20
    vertices, colours, faces = [], [], []
    stations = [-0.38, -0.37, -0.22, -0.2, -0.18, 0.0, 0.18, 0.2, 0.22, 0.37, 0.38]
    for i, a in enumerate(stations):
        r = 0.150 * (0.93 if i in (0, 10) else 0.88 if i in (3, 7) else 1.0)
        for j in range(sides):
            t = TAU * j / sides
            k = r * (1 + 0.04 * math.sin(3 * t + a * 6))
            vertices.append(f(a, max(0.002, 0.148 + k * math.sin(t)), k * math.cos(t)))
            colours.append(shade(ticking if j % 4 else (0.36, 0.40, 0.46), 0.95))
    for i in range(len(stations) - 1):
        for j in range(sides):
            k = (j + 1) % sides
            faces.append((i * sides + j, (i + 1) * sides + j, (i + 1) * sides + k, i * sides + k))
    kit("sailcloth").add(vertices, faces, colours, True)
    for a, order in ((-0.38, 1), (0.38, -1)):
        n = 40
        spiral = [(0.142 * (1 - i / n) + 0.01, TAU * 3.2 * i / n) for i in range(n + 1)]
        kit("sailcloth").add([f(a, 0.148 + r * math.sin(t), r * math.cos(t)) for r in (0.142,) for t in spread(0, TAU, sides)[:-1]],
                             [tuple(range(sides))[::-order]], shade(ticking, 0.6))
        tube(kit("sailcloth"), [f(a, 0.148 + r * math.sin(t), r * math.cos(t)) for r, t in spiral], 0.007, 4, shade(ticking, 0.95), caps=False)
    for a in (-0.2, 0.2):
        tube(kit("rope"), [f(a, 0.148 + 0.136 * math.sin(t), 0.136 * math.cos(t)) for t in spread(0, TAU, 16)], 0.006, 5, (0.8, 0.7, 0.52), caps=False)
    # Folded blankets with a pillow on them.
    f = LEFT.moved(2.16, y, 0.17)
    high = 0.0
    for colour in ((0.46, 0.24, 0.18), (0.34, 0.38, 0.40), (0.58, 0.50, 0.36), (0.40, 0.22, 0.18)):
        folded(kit("sailcloth"), f.moved(rng.uniform(-0.01, 0.01), high, rng.uniform(-0.008, 0.008), rng.uniform(-0.03, 0.03)), 0.5, 0.055, 0.29, tint(rng, colour, 0.06))
        high += 0.055
    cloth.cushion(kit("laundry"), f.moved(0.02, high - 0.01, 0.0, 0.1), 0.46, 0.13, 0.30, (0.92, 0.89, 0.82), 14)
    # A box, jars tied with cloth, and a lantern without glass that waits for repair.
    f = LEFT.moved(2.72, y, 0.16)
    fu.crate(kit, f, rng, 0.32, 0.2, 0.24)
    for u, r, tall, colour in ((3.0, 0.055, 0.15, (0.62, 0.52, 0.40)), (3.13, 0.045, 0.12, (0.42, 0.50, 0.42)), (3.27, 0.06, 0.18, (0.70, 0.46, 0.34)), (3.42, 0.045, 0.13, (0.56, 0.5, 0.44))):
        g = LEFT.moved(u, y, 0.15 + rng.uniform(-0.05, 0.04))
        lathe(kit("clay"), g, [(r * 0.8, 0.0), (r, 0.02), (r, tall * 0.7), (r * 0.72, tall * 0.9), (r * 0.78, tall), (0.0, tall)], 14, colour)
        lathe(kit("laundry"), g, [(r * 1.05, tall * 0.84), (r * 0.82, tall * 0.92), (r * 0.84, tall + 0.006), (0.0, tall + 0.012)], 14,
              (0.86, 0.8, 0.7), wobble=lambda i, j: 1 + (0.09 * math.sin(5 * TAU * j / 14) if i == 0 else 0.0))

    # The washing line across the corner between the left and the back wall.
    a, b = LEFT(0.62, 9.02, 0.03), BACK(4.72, 9.05, 0.03)
    for p, d in ((a, LEFT), (b, BACK)):
        tube(iron, [sub(p, mul(d.z, 0.04)), add(p, mul(d.z, 0.02))], 0.006, 5, (0.75, 0.66, 0.58))
    at = rope(kit("rope"), a, b, 0.05, 0.004, 10, 5, (0.85, 0.78, 0.64))
    along = norm(sub(b, a))
    normal = norm((-along[2], 0.0, along[0]))
    if dot(normal, sub(PIVOT, a)) < 0:
        normal = mul(normal, -1)
    pegs = []
    length = math.sqrt(dot(sub(b, a), sub(b, a)))
    x = 0.12
    for kind, wide in (("towel", 0.34), ("shift", 0.5), ("stocking", 0.12), ("stocking", 0.12)):
        t0, t1 = x / length, (x + wide) / length
        if t1 > 0.97:
            break
        p = at((t0 + t1) / 2)
        f = Frame(p, math.atan2(-along[2], along[0]))
        if kind == "towel":
            cloth.sheet(kit("laundry"), rng, at, t0, t1, normal, 0.52, 0.30, (0.74, 0.70, 0.60), 10, 5)
            pegs += [at(lerp(t0, t1, 0.1)), at(lerp(t0, t1, 0.9))]
        elif kind == "shift":
            cloth.shirt(kit("laundry"), f, rng, (0.76, 0.73, 0.66), 0.98)
            pegs += [at((t0 + t1) / 2 - 0.16 / length), at((t0 + t1) / 2 + 0.16 / length)]
        else:
            stocking = [(0.0, -0.005, 0.0, 0.045, 0.012), (0.0, -0.2, 0.0, 0.042, 0.022), (0.0, -0.42, 0.0, 0.033, 0.02), (0.02, -0.52, 0.0, 0.045, 0.02), (0.05, -0.60, 0.0, 0.03, 0.016)]
            cloth.hung_tube(kit("laundry"), f, stocking, 8, (0.34, 0.30, 0.30), 0.004, rng.uniform(0, 6), 2)
            pegs.append(p)
        x += wide + 0.10
    cloth.pegs(kit("wood"), pegs, (0.9, 0.8, 0.64))

    # Bundles of candles and dried water mint under the joists.
    for x, z, kind in ((4.4, 24.6, "mint"), (4.4, 24.95, "mint"), (5.28, 25.25, "candles"), (3.52, 28.6, "mint"), (4.4, 28.75, "candles"), (1.0, 25.0, "mint")):
        top = float(BEAM.high[1])
        tube(iron, [(x, top + 0.02, z), (x, top - 0.03, z)], 0.004, 5, (0.7, 0.62, 0.55))
        tube(kit("rope"), [(x, top - 0.02, z), (x + 0.004, top - 0.16, z)], 0.0035, 5, (0.8, 0.7, 0.54))
        if kind == "candles":
            for i in range(9):
                a, r = TAU * i / 7, 0.021 if i < 7 else 0.004
                c = (x + r * math.cos(a), 0.0, z + r * math.sin(a))
                tube(kit("paint"), [(c[0], top - 0.42, c[2]), (c[0], top - 0.20, c[2])], [0.0105, 0.0095], 7, tint(rng, WAX, 0.05))
            tube(kit("rope"), [(x + 0.034 * math.cos(t), top - 0.29, z + 0.034 * math.sin(t)) for t in spread(0, TAU, 10)], 0.0035, 4, (0.8, 0.7, 0.54), caps=False)
        else:
            herb(kit("rope"), rng, (x, top - 0.15, z), 0.42)


def herb(part, rng, top, length):
    """A bunch of dried stalks, tied at the top and hanging head down."""
    for _ in range(22):
        a, lean = rng.uniform(0, TAU), rng.uniform(0.02, 0.2)
        d = norm((lean * math.cos(a), -1.0, lean * math.sin(a)))
        reach = length * rng.uniform(0.6, 1.0)
        colour = tint(rng, (0.62, 0.62, 0.42), 0.2)
        end = add(top, mul(d, reach))
        beam(part, top, end, 0.0025, 0.0025, colour, ends=False)
        for _leaf in range(7):
            p = add(top, mul(d, reach * rng.uniform(0.35, 1.0)))
            b = rng.uniform(0, TAU)
            side = (math.cos(b), rng.uniform(-0.9, 0.1), math.sin(b))
            across = norm(cross(side, d))
            size = rng.uniform(0.018, 0.034)
            q = add(p, mul(norm(side), size))
            middle = mul(add(p, q), 0.5)
            v = [p, add(middle, mul(across, size * 0.3)), q, sub(middle, mul(across, size * 0.3))]
            part.add(v, [(0, 1, 2, 3)], shade(colour, rng.uniform(0.6, 1.1)))
            part.add(v, [(3, 2, 1, 0)], shade(colour, rng.uniform(0.6, 1.0)))


def folded(part, frame, wide, high, deep, colour):
    """A folded blanket: a flat body whose front shows the round of its folds."""
    profile = []
    for k in range(2):
        y0 = high * k / 2
        profile += [(deep / 2 - 0.012, y0), (deep / 2 - 0.002, y0 + high * 0.08), (deep / 2 + 0.004, y0 + high * 0.25), (deep / 2 - 0.002, y0 + high * 0.42)]
    profile += [(deep / 2 - 0.014, high), (-deep / 2, high)]
    us = spread(-wide / 2, wide / 2, 6)
    n = len(profile)
    grid(part, lambda u, i: (frame(u, profile[int(i)][1] * (1 + 0.05 * math.sin(7 * u)), profile[int(i)][0]), shade(colour, 0.7 if int(i) in (0, 4) else 1.0)), us, list(range(n))[::-1])
    for u, order in ((-wide / 2, 1), (wide / 2, -1)):
        part.add([frame(u, y, z) for z, y in profile] + [frame(u, 0.0, -deep / 2)], [tuple(range(n + 1))[::order]], shade(colour, 0.75))


# --- The supper --------------------------------------------------------------------------

def build_supper():
    batch = Batch()
    rng = random.Random(408)
    names = ("BowlOne", "BowlTwo", "BowlThree", "BowlFour")
    glazes = [(0.92, 0.80, 0.68), (0.78, 0.66, 0.56), (0.98, 0.86, 0.66), (0.70, 0.62, 0.56)]
    for i, name in enumerate(names):
        middle = SUPPER[name]
        f = Frame((middle[0], TABLE_Y, middle[2]), rng.uniform(0, TAU))
        clay, glaze = batch.part(name, "clay"), glazes[i]
        profile = [(0.0, 0.0), (0.043, 0.0), (0.045, 0.004), (0.043, 0.009), (0.060, 0.022), (0.080, 0.042), (0.092, 0.060), (0.0955, 0.065),
                   (0.0925, 0.0665), (0.088, 0.060), (0.080, 0.048)]
        phase = rng.uniform(0, TAU)
        lathe(clay, f, profile, 28, lambda r, j: shade(glaze, 0.62 if r < 4 else 1.2 if r in (6, 7, 8) else 0.95),
              wobble=lambda r, j: 1 + 0.008 * math.sin(2 * TAU * j / 28 + phase))
        # Fish soup: a surface with a rim of fat, and what floats in it.
        soup = batch.part(name, "paint")
        broth = (0.62, 0.47, 0.27)
        rings = [(0.0815, 0.0505), (0.070, 0.0495), (0.045, 0.0493), (0.0, 0.0493)]
        lathe(soup, f, rings, 28, lambda r, j: shade(broth, 0.7 if r == 0 else 0.95 + 0.2 * perlin(r, 0.3 * j, middle[0], 1.0)))
        for _ in range(9):
            a, r = rng.uniform(0, TAU), rng.uniform(0.0, 0.058)
            g = Frame(f(r * math.cos(a), 0.0485, r * math.sin(a)), rng.uniform(0, TAU))
            colour = rng.choice(((0.88, 0.82, 0.68), (0.86, 0.80, 0.70), (0.30, 0.40, 0.14), (0.72, 0.36, 0.14)))
            size = rng.uniform(0.006, 0.013)
            lathe(soup, g, [(size, 0.0), (size * 0.8, size * 0.35), (0.0, size * 0.5)], 6, colour, squash=(1.0, rng.uniform(0.4, 0.9)))
        batch.set_origin(name, middle)

    # The basket that she carries to the sluice, the same as in basket.glb.
    parts = Batch()
    basket.wicker(parts)
    basket.loaf(parts)
    basket.cloth(parts, random.Random(4))
    place = Frame((SUPPER["Basket"][0], TABLE_Y, SUPPER["Basket"][2]), -0.12)
    for material_name in ("rope", "skin", "laundry"):
        source, target = parts.part(basket.NAME, material_name), batch.part("Basket", material_name)
        for face, smooth in zip(source.faces, source.smooth):
            target.faces.append(face)
            target.smooth.append(smooth)
        target.vertices += [place(*v) for v in source.vertices]
        target.colours += source.colours
    batch.set_origin("Basket", SUPPER["Basket"])
    shadow_in_corners(batch, 0.2, extra=[table_plate()])
    batch.build()
    for name in SUPPER:
        obj = bpy.data.objects[name]
        obj.location = common.to_blender(*sub(SUPPER[name], SUPPER_AT))
    return batch


SUPPER_AT = tuple(float(c) for c in ZONE.nodes["Props/Supper"][1])
SUPPER = {"BowlOne": (-0.2, 0.0325, -0.42), "BowlTwo": (0.03, 0.0325, -0.38), "BowlThree": (-0.17, 0.0325, -0.66),
          "BowlFour": (0.07, 0.0325, -0.62), "Basket": (0.0, 0.085, 0.56)}
SUPPER = {name: add(SUPPER_AT, place) for name, place in SUPPER.items()}


def table_plate():
    """The top of the table as something that casts shadow, for models without the table."""
    x0, x1, z0, z1 = float(TABLE.low[0]), float(TABLE.high[0]), float(TABLE.low[2]), float(TABLE.high[2])
    return [(x0, TABLE_Y - 0.002, z0), (x0, TABLE_Y - 0.002, z1), (x1, TABLE_Y - 0.002, z1), (x1, TABLE_Y - 0.002, z0)], [(0, 1, 2, 3)]


# --- The bell ----------------------------------------------------------------------------

# Radius and height, relative to the pivot, from the lip up.
OUTER = [(0.600, 0.022), (0.590, 0.055), (0.560, 0.105), (0.518, 0.185), (0.477, 0.285), (0.442, 0.40), (0.417, 0.52), (0.402, 0.63), (0.392, 0.70)]
SHOULDER = [(0.384, 0.735), (0.366, 0.768), (0.336, 0.792), (0.290, 0.805), (0.235, 0.812), (0.225, 0.826), (0.12, 0.832), (0.0, 0.834)]
INNER = [(0.548, 0.0), (0.522, 0.032), (0.506, 0.07), (0.498, 0.10), (0.480, 0.15), (0.448, 0.22), (0.415, 0.32), (0.392, 0.42), (0.374, 0.54),
         (0.362, 0.64), (0.352, 0.70), (0.330, 0.745), (0.27, 0.77), (0.15, 0.778), (0.0, 0.78)]
# Raised lines around the bell: height above the lip, half width, how far they stand out.
LINES = [(0.082, 0.005, 0.005), (0.158, 0.004, 0.004), (0.172, 0.0075, 0.008), (0.186, 0.004, 0.004), (0.300, 0.004, 0.004), (0.498, 0.0045, 0.0045), (0.512, 0.007, 0.008),
         (0.606, 0.007, 0.008), (0.620, 0.0045, 0.0045), (0.690, 0.006, 0.006)]
BELL_SIDES = 80
CLAPPER_TOP = 0.765      # height of the staple in the crown above the lip
CLAPPER_LENGTH = 0.80    # from the staple to the middle of the ball
BALL_R = 0.082


def curve(points, h):
    """Radius of the bell at a height above the lip, smooth between the given points."""
    hs, rs = [p[1] for p in points], [p[0] for p in points]
    h = clamp(h, hs[0], hs[-1])
    i = max(0, min(len(hs) - 2, next((k for k in range(len(hs) - 1) if h <= hs[k + 1]), len(hs) - 2)))

    def slope(k):
        a, b = max(k - 1, 0), min(k + 1, len(hs) - 1)
        return (rs[b] - rs[a]) / (hs[b] - hs[a])
    w = hs[i + 1] - hs[i]
    t = (h - hs[i]) / w
    return ((2 * t ** 3 - 3 * t ** 2 + 1) * rs[i] + (t ** 3 - 2 * t ** 2 + t) * w * slope(i)
            + (3 * t ** 2 - 2 * t ** 3) * rs[i + 1] + (t ** 3 - t ** 2) * w * slope(i + 1))


def outside(h):
    lines = sum(out * math.sqrt(max(0.0, 1 - ((h - at) / half) ** 2)) for at, half, out in LINES)
    return curve(OUTER, h) + lines


def bell_point(angle, h, r):
    return add(PIVOT, (r * math.cos(angle), LIP_Y + h, r * math.sin(angle)))


# The clapper hits the side toward the door: the cable pulls the head of the bell there, so its lip
# swings away and the wall behind meets the clapper.
BLOW_ANGLE = -math.pi / 2


def clapper_at_wall():
    """The angle of the clapper from the vertical at which the ball touches the bell."""
    low, high = 0.0, 1.2
    for _ in range(40):
        angle = (low + high) / 2
        r, h = CLAPPER_LENGTH * math.sin(angle), CLAPPER_TOP - CLAPPER_LENGTH * math.cos(angle)
        # The nearest place of the inner side in the plane of the swing.
        gap = min(math.hypot(curve(INNER[:11], k) - r, k - h) for k in spread(0.0, 0.5, 200))
        if gap > BALL_R and r < curve(INNER[:11], h):
            low = angle
        else:
            high = angle
    return low


def patina(angle, h):
    """Brown bronze that has gone green where water runs down it, and dark under its lines."""
    x, z = math.cos(angle), math.sin(angle)
    run = 0.5 + 0.5 * perlin(x * 2.2, h * 0.35, z * 2.2, 2.6)
    spots = 0.5 + 0.5 * perlin(x, h * 1.6, z, 5.5)
    green = clamp(0.95 * smoothstep(0.42, 0.75, run) * (0.55 + 0.45 * spots) + 0.45 * smoothstep(0.62, 0.8, h))
    base = mix((1.0, 0.86, 0.68), (0.72, 1.0, 0.86), green)
    dirt = 1.0 - 0.35 * sum(math.exp(-((h - at + half * 1.6) / 0.010) ** 2) for at, half, _ in LINES if half > 0.005)
    return shade(base, dirt * (0.85 + 0.2 * spots))


def build_bell():
    batch = Batch()
    rng = random.Random(409)
    name = "BronzeBell"
    bronze, bright, iron, wood = (batch.part(name, m) for m in ("zone_4_bronze", "brass", "iron", "wood_dark"))
    centre = Frame(PIVOT)

    heights = set(spread(0.022, 0.70, 24))
    for at, half, _out in LINES:
        heights |= {at + half * k for k in (-1.0, -0.75, 0.0, 0.75, 1.0)}
    heights = sorted(h for h in heights if 0.022 <= h <= 0.70)
    heights = [h for i, h in enumerate(heights) if i == 0 or h - heights[i - 1] > 0.0009]
    profile = [(0.548, 0.0), (0.585, 0.004), (0.597, 0.012), *((outside(h), h) for h in heights), *SHOULDER]
    lathe(bronze, centre, [(r, LIP_Y + h) for r, h in profile], BELL_SIDES,
          lambda i, j: shade(patina(TAU * j / BELL_SIDES, profile[i][1]), 1.1 if i in (1, 2) else 1.0))

    # Inside it is darker, and the ball has worn a bright place on either side of where it hits.
    contact = clapper_at_wall()
    hit_h = CLAPPER_TOP - CLAPPER_LENGTH * math.cos(contact) + 0.02
    inner = [(curve(INNER[:11], h), h) for h in (0.0, 0.012, 0.025, 0.04, 0.055, 0.07, 0.085, 0.10, 0.12, 0.145, 0.18, 0.22, 0.27, 0.33, 0.40, 0.48, 0.56, 0.64, 0.70)] + INNER[11:]
    inner = inner[::-1]

    def worn(angle, h):
        away = abs((angle - BLOW_ANGLE + math.pi) % TAU - math.pi) * 0.5
        return math.hypot(away / 0.085, (h - hit_h) / 0.055)
    vertices, colours, faces, shiny = [], [], [], []
    for i, (r, h) in enumerate(inner):
        for j in range(BELL_SIDES):
            a = TAU * j / BELL_SIDES
            vertices.append(centre(r * math.cos(a), LIP_Y + h, r * math.sin(a)))
            colours.append(shade(patina(a + 1.0, h), 0.62))
    for i in range(len(inner) - 1):
        for j in range(BELL_SIDES):
            k = (j + 1) % BELL_SIDES
            a, b, c, d = i * BELL_SIDES + j, (i + 1) * BELL_SIDES + j, (i + 1) * BELL_SIDES + k, i * BELL_SIDES + k
            face = (a, b, c) if i == 0 else (a, b, c, d)
            middle = worn(TAU * (j + 0.5) / BELL_SIDES, (inner[i][1] + inner[i + 1][1]) / 2)
            (shiny if middle < 1.25 else faces).append(face)
    bronze.add(vertices, faces, colours, True)
    # At its edge the bright place has the colour of what is around it.
    used = sorted({v for f in shiny for v in f})
    index = {v: n for n, v in enumerate(used)}
    glow = []
    for v in used:
        i, j = divmod(v, BELL_SIDES)
        near = 1.0 - smoothstep(0.45, 1.3, worn(TAU * j / BELL_SIDES, inner[i][1]))
        glow.append(mix((0.24, 0.24, 0.24), (1.0, 0.97, 0.85), near))
    bright.add([vertices[v] for v in used], [tuple(index[v] for v in f) for f in shiny], glow, True)

    build_ornament(bronze)

    # The head: loops cast with the bell, iron straps, the headstock and the pins it turns on.
    head_low, head_high = -0.10, 0.068
    timber(wood, centre(-0.37, head_high, 0.0), centre(0.37, head_high, 0.0), 0.18, head_high - head_low, (0.95, 0.88, 0.78), 0.12, 0.014)
    crown = LIP_Y + 0.83
    for x in (-0.20, -0.07, 0.07, 0.20):
        loop = [centre(x * 0.9, crown - 0.015, -0.105), centre(x, crown + 0.05, -0.092), centre(x, head_low + 0.012, -0.05), centre(x, head_low + 0.012, 0.05),
                centre(x, crown + 0.05, 0.092), centre(x * 0.9, crown - 0.015, 0.105)]
        tube(bronze, loop, 0.021, 8, (0.80, 0.84, 0.68))
    for x in (-0.135, 0.135, -0.29, 0.29):
        colour = tint(rng, (0.80, 0.70, 0.62), 0.06)
        for side in (-1, 1):
            box(iron, centre, (x, (head_high + crown + 0.03) / 2, side * 0.097), (0.045, head_high - crown - 0.03 + 0.012, 0.01), colour, 0.002)
            for y in (0.035, -0.06):
                tube(iron, [centre(x, y, side * 0.10), centre(x, y, side * 0.114)], 0.013, 6, (0.92, 0.84, 0.76))
        box(iron, centre, (x, head_high + 0.006, 0.0), (0.045, 0.01, 0.204), colour, 0.002)
        box(iron, centre, (x, crown + 0.035, 0.0), (0.045, 0.012, 0.204), colour, 0.002)
    for side in (-1, 1):
        tube(iron, [centre(side * 0.34, 0.0, 0.0), centre(side * 0.476, 0.0, 0.0)], 0.021, 10, (0.95, 0.9, 0.85))
        tube(iron, [centre(side * 0.372, 0.0, 0.0), centre(side * 0.38, 0.0, 0.0)], 0.052, 12, (0.75, 0.66, 0.6))

    # The arm to which the cable is made fast.
    arm = [(0.0, -0.03, -0.085), (0.0, -0.028, -0.13), (0.0, -0.005, -0.18), (0.0, 0.06, -0.212), (0.0, 0.135, CABLE_PIN[2]), CABLE_PIN]
    box(iron, centre, (0.0, -0.022, -0.096), (0.11, 0.12, 0.014), (0.78, 0.68, 0.6), 0.003)
    for x in (-0.036, 0.036):
        for y in (0.012, -0.058):
            tube(iron, [centre(x, y, -0.10), centre(x, y, -0.112)], 0.010, 6, (0.92, 0.84, 0.76))
    for a, b in zip(arm, arm[1:]):
        beam(iron, centre(*a), centre(*b), 0.034, 0.016, (0.82, 0.74, 0.66), up=(1.0, 0.0, 0.0))
    tube(iron, [centre(-0.032, *CABLE_PIN[1:]), centre(0.032, *CABLE_PIN[1:])], 0.011, 8, (0.95, 0.9, 0.84))

    # A short chain holds the clapper a hand's breadth from the wall, so a pull of the cable is enough
    # for a blow. It is slack while the clapper is thrown.
    r, h = CLAPPER_LENGTH * math.sin(contact - REST_GAP), CLAPPER_TOP - CLAPPER_LENGTH * math.cos(contact - REST_GAP)
    up = 0.17
    neck = bell_point(BLOW_ANGLE, h + up * math.cos(contact), r - up * math.sin(contact) + 0.02)
    eye = bell_point(BLOW_ANGLE, h + up * math.cos(contact) + 0.03, curve(INNER[:11], h + up * math.cos(contact) + 0.03) - 0.004)
    chain(iron, [eye, neck], 0.03, 0.0034)
    tube(iron, [add(eye, (0.0, 0.0, -0.01)), add(eye, (0.0, 0.0, 0.02))], 0.012, 7, (0.8, 0.7, 0.62))
    batch.set_origin(name, PIVOT)

    # The clapper hangs straight down here; its node turns it to the wall.
    top = add(PIVOT, (0.0, LIP_Y + CLAPPER_TOP, 0.0))
    f = Frame(top)
    metal = batch.part("Clapper", "iron")
    lathe(metal, f, [(0.0, -CLAPPER_LENGTH - 0.215), (0.022, -CLAPPER_LENGTH - 0.21), (0.028, -CLAPPER_LENGTH - 0.19), (0.021, -CLAPPER_LENGTH - 0.12), (0.034, -CLAPPER_LENGTH - 0.078),
                     *((BALL_R * math.cos(a), -CLAPPER_LENGTH + BALL_R * math.sin(a)) for a in spread(-1.15, 1.2, 9)),
                     (0.026, -CLAPPER_LENGTH + 0.10), (0.019, -CLAPPER_LENGTH + 0.2), (0.016, -CLAPPER_LENGTH + 0.5), (0.018, -0.06), (0.014, -0.045), (0.0, -0.042)], 18,
          lambda i, j: (0.86, 0.82, 0.76) if 6 <= i <= 12 else (0.68, 0.6, 0.54))
    ring = [f(0.0, -0.022 + 0.034 * math.sin(t), 0.034 * math.cos(t)) for t in spread(0, TAU, 14)]
    tube(metal, ring, 0.011, 7, (0.8, 0.72, 0.64), caps=False)
    lathe(metal, Frame(f(0.0, -CLAPPER_LENGTH + 0.17, 0.0)), [(0.026, -0.012), (0.032, -0.006), (0.032, 0.006), (0.026, 0.012)], 12, (0.62, 0.56, 0.5))
    batch.set_origin("Clapper", top)

    # The cable from the arm into the wall, along -z from its own origin; the game aims it.
    pin = centre(*CABLE_PIN)
    f = Frame(pin)
    reach = math.sqrt(dot(sub(CABLE_HOLE, pin), sub(CABLE_HOLE, pin)))
    steel, clamp_iron = batch.part("PullCable", "cable"), batch.part("PullCable", "iron")
    tube(steel, [f(0.0, 0.0, -z) for z in (0.14, 0.6, 1.2, 1.8, 2.4, reach + 0.3)], 0.012, 8, (0.75, 0.72, 0.68))
    eye = [f(0.0, 0.0, -0.15), f(0.0, 0.022, -0.10), f(0.0, 0.026, -0.03), f(0.0, 0.0, 0.012), f(0.0, -0.026, -0.03), f(0.0, -0.022, -0.10), f(0.0, 0.0, -0.15)]
    tube(steel, eye, 0.0105, 7, (0.95, 0.93, 0.9), caps=False)
    tube(steel, [f(0.0, -0.018, -0.14), f(0.0, -0.022, -0.33)], 0.0105, 7, (0.95, 0.93, 0.9))
    for z in (0.17, 0.23, 0.29):
        box(clamp_iron, f, (0.0, -0.011, -z), (0.036, 0.055, 0.02), (0.85, 0.78, 0.7), 0.004)
    batch.set_origin("PullCable", pin)

    shadow_in_corners(batch, 0.35, only={"BronzeBell"})
    batch.build()
    body, clapper = bpy.data.objects["BronzeBell"], bpy.data.objects["Clapper"]
    clapper.parent = body
    clapper.location = common.to_blender(*sub(top, PIVOT))
    clapper.rotation_euler = (contact, 0.0, 0.0)
    for title, place, parent in (("CablePin", CABLE_PIN, body), ("CableHole", CABLE_HOLE, None)):
        empty = bpy.data.objects.new(title, None)
        empty.location = common.to_blender(*place)
        empty.parent = parent
        bpy.context.scene.collection.objects.link(empty)
    print(f"[poltva] the clapper touches the bell at {math.degrees(contact):.1f} degrees")
    return batch


CABLE_PIN = (0.0, 0.2, -0.215)  # relative to the pivot
REST_GAP = math.radians(5.0)    # the same as REST_GAP_DEG in level/bell.gd


def build_ornament(part):
    """The cast band between the upper lines: a running wave with leaves, and tassels below it."""
    colour = (0.95, 0.86, 0.66)

    def ridge(points, width, out):
        """A raised line. Points are metres along the band, to the right, and heights above the lip."""
        rows = []
        last = len(points) - 1
        for i, (s, h) in enumerate(points):
            (sa, ha), (sb, hb) = points[max(i - 1, 0)], points[min(i + 1, last)]
            n = math.hypot(sb - sa, hb - ha) or 1.0
            ds, dh = -(hb - ha) / n, (sb - sa) / n
            w, o = (width * (0.25 if i in (0, last) else 1.0)) / 2, out * (0.4 if i in (0, last) else 1.0)
            rows.append([(s + ds * w, h + dh * w, -0.002), (s + ds * w * 0.4, h + dh * w * 0.4, o), (s - ds * w * 0.4, h - dh * w * 0.4, o), (s - ds * w, h - dh * w, -0.002)])
        vertices = [bell_point(-s / 0.41, h, curve(OUTER, h) + lift) for row in rows for s, h, lift in row]
        faces = [(4 * i + j, 4 * i + j + 1, 4 * i + j + 5, 4 * i + j + 4) for i in range(last) for j in range(3)]
        shades = [shade(colour, 0.62 if j in (0, 3) else 1.0) for _ in rows for j in range(4)]
        part.add(vertices, faces, shades, True)
    count = 24
    pitch = TAU * 0.41 / count
    middle = 0.559
    for k in range(count):
        s = k * pitch
        # A wave that curls over, as the water of the canal, and a leaf under it.
        curl = [(s + pitch * t, middle - 0.026 + 0.012 * t) for t in (0.0, 0.2, 0.4)]
        curl += [(s + pitch * (0.62 + 0.24 * math.cos(a)), middle + 0.004 + 0.027 * math.sin(a)) for a in spread(-0.9, 3.9, 9)]
        curl += [(s + pitch * (0.62 + 0.12 * math.cos(a)), middle + 0.004 + 0.014 * math.sin(a)) for a in spread(4.4, 6.9, 4)]
        ridge(curl, 0.0085, 0.0055)
        ridge([(s + pitch * 0.12, middle + 0.030), (s + pitch * 0.24, middle + 0.016), (s + pitch * 0.27, middle - 0.004)], 0.012, 0.0045)
        # A small arch with a drop at its foot.
        ridge([(s + pitch * (0.5 - 0.5 * math.cos(a)), 0.486 - 0.034 * math.sin(a)) for a in spread(0.0, math.pi, 8)], 0.0065, 0.0045)
        ridge([(s, 0.480), (s, 0.462), (s, 0.440), (s, 0.425)], 0.013, 0.006)


# --- Shadow ------------------------------------------------------------------------------

def shadow_in_corners(batch, reach, extra=(), only=None):
    """Darkens every point by how much of what is around it is close, because the lights of the
    zone cast no shadow. extra are more (vertices, faces) that stand in the way of the light."""
    vertices, faces = [], []
    groups = [(p.vertices, p.faces) for parts in batch._objects.values() for p in parts.values()]
    for points, polygons in (*groups, *extra):
        start = len(vertices)
        vertices += points
        faces += [tuple(i + start for i in f) for f in polygons]
    tree = BVHTree.FromPolygons(vertices, faces)
    count = 36
    rays = []
    for i in range(count):
        up = math.sqrt(1.0 - (i + 0.5) / count)
        turn, side = i * math.pi * (3.0 - math.sqrt(5.0)), math.sqrt((i + 0.5) / count)
        rays.append((side * math.cos(turn), side * math.sin(turn), up))
    rays = np.array(rays)
    known = {}

    def open_sky(place, n):
        """The share of the light that reaches a point. Points of the same three centimetres share it."""
        key = (*(math.floor(c / 0.03) for c in place), *(round(2.0 * c) for c in n))
        if key not in known:
            t = norm(cross((0.0, 1.0, 0.0) if abs(n[1]) < 0.9 else (1.0, 0.0, 0.0), n))
            b = cross(n, t)
            start = Vector(add(place, mul(n, 0.004)))
            closed = 0.0
            for d in (rays @ np.array([t, b, n])).tolist():
                distance = tree.ray_cast(start, d, reach)[3]
                if distance is not None:
                    closed += 1.0 - 0.6 * distance / reach
            known[key] = 1.0 - 0.62 * closed / count
        return known[key]
    for name, parts in batch._objects.items():
        if only is not None and name not in only:
            continue
        for part in parts.values():
            normals = [(0.0, 0.0, 0.0)] * len(part.vertices)
            for f in part.faces:
                a = part.vertices[f[0]]
                n = cross(sub(part.vertices[f[1]], a), sub(part.vertices[f[2]], a))
                for i in f:
                    normals[i] = add(normals[i], n)
            part.colours = [shade(c, open_sky(p, norm(n))) for c, p, n in zip(part.colours, part.vertices, normals)]


# --- Build -------------------------------------------------------------------------------

def keep_flat(batch, names):
    """Where a player can walk along the walls, nothing on them stands out by more than 5 cm,
    because only the walls are solid."""
    most = 0.0495
    for name in names:
        for part in batch._objects[name].values():
            part.vertices = [(clamp(x, X0 - 1.0, X0 + most) if x < X0 + 0.1 else clamp(x, X1 - most, X1 + 1.0) if x > X1 - 0.1 else x, y,
                              clamp(z, Z0 - 1.0, Z0 + most) if z < Z0 + 0.1 else clamp(z, Z1 - most, Z1 + 1.0) if z > Z1 - 0.1 else z)
                             if y < FLOOR_Y + 2.2 else (x, y, z) for x, y, z in part.vertices]


def build():
    batch = Batch()
    build_walls(batch)
    build_floor(batch)
    build_ceiling(batch)
    build_archive(batch)
    build_table(batch)
    build_wall_things(batch)
    build_high_things(batch)
    keep_flat(batch, ("WallThings", "WallCloth"))
    shadow_in_corners(batch, 0.7)
    batch.build()
    report(batch, "zone_4")
    common.split_for_lamps(ZONE.lamps())
    common.export("zone_4.glb")
    for name, make in (("zone_4_supper", build_supper), ("zone_4_bell", build_bell)):
        common.reset()
        report(make(), name)
        common.export(f"{name}.glb")
    put_in_order("zone_4_supper.glb", list(SUPPER))


def put_in_order(filename, names):
    """Blender writes the nodes by the alphabet. In the game the four bowls come first, one to
    four, and then the basket."""
    path = common.MODELS / filename
    data = path.read_bytes()
    length = int.from_bytes(data[12:16], "little")
    model, rest = json.loads(data[20:20 + length]), data[20 + length:]
    model["scenes"][0]["nodes"].sort(key=lambda i: names.index(model["nodes"][i]["name"]))
    text = json.dumps(model, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    path.write_bytes(data[:8] + (20 + len(text) + len(rest)).to_bytes(4, "little") + len(text).to_bytes(4, "little") + data[16:20] + text + rest)


def report(batch, name):
    for title, triangles in batch.triangles().items():
        print(f"[poltva] {title}: {triangles} triangles")
    print(f"[poltva] {name}: {sum(batch.triangles().values())} triangles")


common.run(build)
