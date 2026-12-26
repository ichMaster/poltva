"""The thin brickwork that closes the way out of zone 5 toward the hall: level/thin_brickwork.tscn.

From the hall it is the filling of an old opening like the other bricked-up arches there: a smooth
face a little behind the wall, whose courses go on those of the wall. From the corridor behind it one
sees half a brick, laid in a hurry: crooked courses, crumbling mortar and loose bricks at the height
of the eyes.

It is divided along its bricks into the three parts that the three blows knock out, Blow1 to Blow3,
and Rest, which stays at the edges. Brick is one of the bricks that fall. Crumbs lie on the floor of
the corridor. The opening itself belongs to hall_structure.py.
"""

import math
import pathlib
import random
import sys

import bpy
import numpy as np

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402
import hall_structure as hall  # noqa: E402
import zone_blocks  # noqa: E402
from props import geo  # noqa: E402
from props.geo import Frame, box, shade, tint  # noqa: E402

PLACE = zone_blocks.read("zone_5_passage").nodes["Connections/WayOut/ThinBrickwork"][1]
DOOR = hall.BRICKED_UP
BRICK, COURSE = hall.BRICK, hall.COURSE
FACE = hall.end_wall(DOOR["end"])
MIDDLE = DOOR["x"]
FOOT = DOOR["y"]
EYES = FOOT + 1.58

# How far the face lies behind that of the wall, as in the side arches only less, and how thick the bed
# of mortar behind it is, out of which the bricks of the other side stand.
RECESS, THICK = 0.075, 0.06
# It reaches a little into the brick sides, so that nothing shines through along its edges.
INTO_SIDES = 0.01
HALF = DOOR["width"] / 2 + 2 * hall.DOOR_GAP + INTO_SIDES
LOW, HIGH = FOOT - 0.015, FOOT + DOOR["height"] + 0.03
# The first blow meets the loose bricks: half the width and the height of that patch.
LOOSE = (0.46, 0.42)
# The second blow brings down what is above this height.
UPPER = FOOT + 0.95
PARTS = ("Blow1", "Blow2", "Blow3", "Rest")
OLD_BRICK = (0.80, 0.76, 0.72)
MORTAR = (0.66, 0.62, 0.55)


def loose_at(x, y):
    """1 in the middle of the loose patch, 0 at its edge and less outside."""
    return 1 - math.hypot((x - MIDDLE) / LOOSE[0], (y - EYES) / LOOSE[1])


def part_of(x, y, is_cut):
    """The part to which the brick with this middle belongs. is_cut: only its end is in the opening."""
    if is_cut and y > FOOT + 0.2 and hall.perlin(x, y, 5.0, 9.0) > -0.25:
        return "Rest"
    if loose_at(x, y) + 0.25 * hall.perlin(x, y, 1.0, 4.0) > 0:
        return "Blow1"
    return "Blow2" if y > UPPER + 0.3 * hall.perlin(x, 0.0, 2.0, 2.5) else "Blow3"


def lattice():
    """Lines along x and y on the joints of the material brick, and the part of every cell between
    them. The lines along x are half a brick apart, because every other course is shifted by that."""
    step = BRICK / 2
    first, last = math.ceil((MIDDLE - HALF) / step), math.floor((MIDDLE + HALF) / step)
    xs = [MIDDLE - HALF, *(i * step for i in range(first, last + 1)), MIDDLE + HALF]
    ys = [LOW, *(i * COURSE for i in range(math.ceil((LOW + 0.03) / COURSE), math.floor((HIGH - 0.03) / COURSE) + 1)), HIGH]
    parts = {}
    for j, (y0, y1) in enumerate(zip(ys, ys[1:])):
        course = math.floor((y0 + y1) / 2 / COURSE)
        shift = 0.5 * (course % 2)
        for i, (x0, x1) in enumerate(zip(xs, xs[1:])):
            column = math.floor((x0 + x1) / 2 / BRICK + shift)
            a, b = (column - shift) * BRICK, (column + 1 - shift) * BRICK
            is_cut = min(b, MIDDLE + HALF) - max(a, MIDDLE - HALF) < 0.6 * BRICK
            parts[i, j] = part_of((a + b) / 2, (course + 0.5) * COURSE, is_cut)
    return xs, ys, parts


def hall_tint(p):
    """The same as on the filling of the side arches. The exponent is that of geo.Batch."""
    colour = np.asarray(hall.weather(p)) * (0.74 + 0.2 * hall.perlin(*p, 1.4))
    return tuple(float(c) ** (1 / 1.35) for c in colour)


def body(batch):
    """The parts themselves: the face toward the hall, the mortar toward the corridor, and the broken
    sides where they part."""
    xs, ys, parts = lattice()

    def front(x, y):
        return FACE(x, y, -RECESS + 0.012 * hall.perlin(x, y, 3.0, 1.1))

    def back(x, y):
        return (x, y, front(x, y)[2] + DOOR["end"] * (THICK + 0.01 * hall.perlin(x, y, 7.0, 3.0)))

    for (i, j), name in parts.items():
        corners = [(xs[i], ys[j]), (xs[i + 1], ys[j]), (xs[i + 1], ys[j + 1]), (xs[i], ys[j + 1])]
        points = [front(*q) for q in corners]
        batch.part(name, "brick").add(points, [(0, 1, 2, 3)], [hall_tint(p) for p in points], True)
        dirt = [shade(MORTAR, 0.55 + 0.35 * hall.perlin(*q, 4.0, 2.2)) for q in corners]
        batch.part(name, "zone_5_mortar").add([back(*q) for q in corners], [(3, 2, 1, 0)], dirt)
        for side, (di, dj) in enumerate(((0, -1), (1, 0), (0, 1), (-1, 0))):
            if parts.get((i + di, j + dj), name) == name:
                continue
            a, b = corners[side], corners[(side + 1) % 4]
            batch.part(name, "zone_5_mortar").add(
                [front(*a), back(*a), back(*b), front(*b)], [(0, 1, 2, 3)],
                [shade(MORTAR, k) for k in (0.75, 0.5, 0.5, 0.75)])
    return back


def corridor_side(batch, back, rng):
    """Bricks laid in a hurry, and the mortar that has come out of the joints. The courses sag, and
    around the height of the eyes bricks have slid out or are missing."""
    low, high = MIDDLE - DOOR["width"] / 2 + 0.004, MIDDLE + DOOR["width"] / 2 - 0.004
    behind = DOOR["end"]

    def sag(x, y):
        return 0.022 * math.cos((x - MIDDLE) * 2.4) * min((y - FOOT) / 0.6, 1.0) + 0.014 * hall.perlin(x, y, 2.0, 1.6)

    y = FOOT + 0.006
    while y + 0.066 < FOOT + DOOR["height"] + 0.02:
        x = low - rng.uniform(0.0, 0.2)
        while x < high - 0.03:
            a, b = max(x, low), min(x + rng.uniform(0.23, 0.255), high)
            x = b + rng.uniform(0.008, 0.024)
            if b - a < 0.05:
                continue
            across = (a + b) / 2
            up = min(y + 0.033 - sag(across, y), FOOT + DOOR["height"] - 0.034)
            loose = max(loose_at(across, up), 0.0)
            name = part_of(across, up, b - a < 0.12)
            face = back(across, up)[2]
            if loose > 0.08 and rng.random() < 0.3:
                # The hole of a brick that lies on the floor now.
                box(batch.part(name, "zone_5_mortar"), Frame((across, up, face)), (0, 0, 0),
                    (b - a + 0.01, 0.07, 0.02), (0.05, 0.045, 0.04), 0.0, 0.0, rng.gauss(0, 0.02))
                continue
            out = rng.uniform(0.046, 0.06) + (rng.choice((-0.02, 0.0, 0.03, 0.055, 0.08)) if loose > 0 else 0.0)
            wild = 1.0 + 9.0 * min(loose * 2, 1)
            colour = tint(rng, shade(OLD_BRICK, 1.2 if loose > 0 else 0.95), 0.24)
            box(batch.part(name, "brick_wall"), Frame((across, up, face + behind * (out - 0.045))), (0, 0, 0),
                (b - a, rng.uniform(0.058, 0.066), 0.09), colour, 0.006, rng.gauss(0, 0.012) * wild,
                math.atan2(sag(a, y) - sag(b, y), b - a) + rng.gauss(0, 0.010) * wild)
            # Mortar over the joints. Around the loose bricks most of it has crumbled away.
            for along in (True, False):
                if rng.random() < (0.8 if loose > 0 else 0.3):
                    continue
                length = min(rng.uniform(0.08, 0.2), b - a) if along else 0.06
                place = (rng.uniform(a + length / 2, b - length / 2) if along else x - 0.008,
                         up - 0.037 if along else up, face + behind * rng.uniform(0.020, 0.040))
                size = (length, rng.uniform(0.012, 0.026), 0.035) if along else (rng.uniform(0.012, 0.022), length, 0.035)
                box(batch.part(name, "zone_5_mortar"), Frame(place), (0, 0, 0), size, tint(rng, MORTAR, 0.16), 0.006,
                    0.0, rng.gauss(0, 0.06))
        y += 0.075


def crumbs(batch, rng):
    """What has come out of it by itself lies on the floor at both walls, out of the way."""
    back = PLACE[2] + DOOR["end"] * (RECESS + THICK + 0.045)
    for x, away, yaw, lean, height in ((-7.83, 0.24, 0.5, 0.0, 0.034), (-7.72, 0.50, -1.2, 0.0, 0.034),
                                       (-6.94, 0.30, 1.9, 0.0, 0.034), (-7.05, 0.22, 0.3, 0.0, 0.034),
                                       (-7.00, 0.26, 1.2, 0.05, 0.10), (-7.45, 0.21, 0.1, 0.0, 0.034),
                                       (-7.72, 0.20, 0.4, 0.2, 0.09), (-6.98, 0.66, 0.8, 0.0, 0.034)):
        box(batch.part("Crumbs", "brick_wall"), Frame((x, FOOT + height, back - away)), (0, 0, 0),
            (0.25 * rng.uniform(0.6, 1.0), 0.064, 0.115), tint(rng, OLD_BRICK, 0.15), 0.006, yaw, lean)
    for _ in range(110):
        away = 0.03 + abs(rng.gauss(0, 0.24))
        size = rng.uniform(0.008, 0.045)
        x = min(max(rng.gauss(MIDDLE, 0.36), MIDDLE - 0.57), MIDDLE + 0.57)
        name, colour = rng.choice((("zone_5_mortar", MORTAR), ("zone_5_mortar", MORTAR), ("brick_wall", OLD_BRICK)))
        box(batch.part("Crumbs", name), Frame((x, FOOT + size * 0.3, back - away)), (0, 0, 0),
            (size * 1.4, size * 0.8, size), tint(rng, colour, 0.2), size * 0.25, rng.uniform(0, 3), rng.gauss(0, 0.3))


def build():
    batch = geo.Batch()
    back = body(batch)
    corridor_side(batch, back, random.Random(541))
    crumbs(batch, random.Random(542))
    # The only one around its own middle.
    box(batch.part("Brick", "brick_wall"), Frame((0.0, 0.0, 0.0)), (0, 0, 0), (0.25, 0.065, 0.12), OLD_BRICK, 0.006)
    for name in (*PARTS, "Crumbs"):
        batch.set_origin(name, tuple(float(v) for v in PLACE))
    batch.build()
    # The scene puts the whole model there.
    for obj in bpy.context.scene.objects:
        obj.location = (0.0, 0.0, 0.0)
    for name, triangles in batch.triangles().items():
        print(f"[poltva] {name}: {triangles} triangles")
    common.export("thin_brickwork.glb")


common.run(build)
