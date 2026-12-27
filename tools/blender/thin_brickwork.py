"""The thin brickwork that closes the way out of zone 5 toward the hall: level/thin_brickwork.tscn.

From the hall it is the filling of an old opening like the other bricked-up arches there: a smooth
face a little behind the wall, whose courses go on those of the wall. A sailcloth hangs before it. From
the corridor behind it one sees that the masonry is new and thin: clean bricks in crooked courses, light
mortar that has come out of the joints and has run down, and near an upper corner a place that nobody has
finished. There one sees the ends of the bricks and that nothing stands behind them.

It is divided along its bricks into the three parts that the three blows knock out, Blow1 to Blow3,
and Rest, which stays at the edges. Brick is one of the bricks that fall. Crumbs lie on the floor of
the corridor. Cloth is the sailcloth, which the first bricks tear down, and ClothFallen is what lies on
the quay then. The opening itself belongs to hall_structure.py, and the pole of the cloth to
props/boarding.py.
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
from props import boarding, furniture, geo  # noqa: E402
from props.geo import Frame, box, shade, smoothstep, spread, tint  # noqa: E402
from sluice_hall import masonry  # noqa: E402
from tunnels import things  # noqa: E402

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
# The bricks and the mortar toward the corridor. Neither soot nor salt nor water has got at them.
NEW_BRICK, FRESH = "zone_5_brick", "fresh_mortar"
MORTAR = (0.66, 0.62, 0.55)
# The bricks lie with their long side along the wall, so it is as thick as one brick is wide.
LEAF = 0.098
# The place that is not finished: from where to where along x no bricks lie in the last courses, from the top
# down. It lies at the side, so that one sees the bare end of the brick beside it.
UNFINISHED = ((0.10, 0.47), (0.15, 0.49), (0.23, 0.46))
ROWS = 26


def loose_at(x, y):
    """1 in the middle of the loose patch, 0 at its edge and less outside."""
    return 1 - math.hypot((x - MIDDLE) / LOOSE[0], (y - EYES) / LOOSE[1])


def part_of(x, y, is_cut):
    """The part to which the brick with this middle belongs. is_cut: only its end is in the opening."""
    if is_cut and y > FOOT + 0.2 and hall.perlin(x, y, 5.0, 9.0) > -0.25:
        return "Rest"
    # The first hole reaches up to the place that is not finished, so that nothing hangs in the air between them.
    if y > FOOT + 1.5 and MIDDLE < x < MIDDLE + UNFINISHED[0][1]:
        return "Blow1"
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


def is_hollow(x, y):
    """Whether nothing stands behind the bricks here. That goes on a little around the unfinished place."""
    low, high = min(a for a, _ in UNFINISHED), max(b for _, b in UNFINISHED)
    return low - 0.13 < x - MIDDLE < high + 0.13 and y > FOOT + DOOR["height"] - 0.075 * (len(UNFINISHED) + 1)


def body(batch):
    """The parts themselves: the face toward the hall, the mortar toward the corridor, and the broken
    sides where they part. Behind the unfinished place there is a hollow instead of the mortar."""
    xs, ys, parts = lattice()
    hollow = {cell for cell in parts
              if is_hollow((xs[cell[0]] + xs[cell[0] + 1]) / 2, (ys[cell[1]] + ys[cell[1] + 1]) / 2)}

    def front(x, y):
        return FACE(x, y, -RECESS + 0.012 * hall.perlin(x, y, 3.0, 1.1))

    def back(x, y, thick=THICK):
        return (x, y, front(x, y)[2] + DOOR["end"] * (thick + 0.01 * hall.perlin(x, y, 7.0, 3.0)))

    for (i, j), name in parts.items():
        corners = [(xs[i], ys[j]), (xs[i + 1], ys[j]), (xs[i + 1], ys[j + 1]), (xs[i], ys[j + 1])]
        points = [front(*q) for q in corners]
        batch.part(name, "brick").add(points, [(0, 1, 2, 3)], [hall_tint(p) for p in points], True)
        thick = 0.014 if (i, j) in hollow else THICK
        dirt = [shade(MORTAR, 0.04 if thick < THICK else 0.55 + 0.35 * hall.perlin(*q, 4.0, 2.2)) for q in corners]
        batch.part(name, "zone_5_mortar").add([back(*q, thick) for q in corners], [(3, 2, 1, 0)], dirt)
        for side, (di, dj) in enumerate(((0, -1), (1, 0), (0, 1), (-1, 0))):
            other = (i + di, j + dj)
            a, b = corners[side], corners[(side + 1) % 4]
            if (i, j) in hollow and other in parts and other not in hollow:
                # The end of the hollow, seen from inside it.
                points = [back(*a, thick), back(*a), back(*b), back(*b, thick)]
                batch.part(name, "zone_5_mortar").add(points, [(0, 1, 2, 3), (3, 2, 1, 0)], shade(MORTAR, 0.04))
            if parts.get(other, name) == name:
                continue
            batch.part(name, "zone_5_mortar").add(
                [front(*a), back(*a, thick), back(*b, thick), front(*b)], [(0, 1, 2, 3)],
                [shade(MORTAR, k) for k in (0.75, 0.5, 0.5, 0.75)])
    return back


def new_brick(rng, light=1.0):
    """Most bricks are alike. Some have been burnt too little or too much."""
    base = rng.choice(((0.80, 0.88, 0.92), (0.80, 0.88, 0.92), (0.74, 0.80, 0.84), (0.86, 0.97, 0.96), (0.58, 0.60, 0.68)))
    return shade(tint(rng, base, 0.12), light)


def wet_mortar(rng, light=1.0):
    return shade(tint(rng, (0.98, 0.96, 0.90), 0.05), light)


def crooked(x, y):
    """How far a course hangs below its line: every one sags, and they lean to one side and to the other."""
    side = x - MIDDLE
    return (0.020 * math.cos(side * 2.4) * min((y - FOOT) / 0.6, 1.0) + 0.072 * side * math.sin((y - FOOT) * 2.3)
            + 0.010 * hall.perlin(x, y, 2.0, 1.6))


def squeezed_out(part, a, b, line, face, rng):
    """The mortar of a bed joint between two places along x. More has come out of it than was needed, nobody
    has struck it off, and here and there it has run down over the brick below. line(x) is the height of the
    joint and face the z in which the bricks end."""
    out = DOOR["end"]
    rows = []
    for x in spread(a, b, max(2, round((b - a) / 0.045))):
        y, thick = line(x), rng.uniform(0.006, 0.010)
        swell = rng.choice((0.004, 0.010, 0.014, 0.018, 0.024))
        rows.append([(x, y + thick, face - out * 0.012), (x, y + thick * 0.3 - swell * 0.25, face + out * swell),
                     (x, y - thick - swell * 0.5, face + out * swell * 0.55), (x, y - thick * 1.3 - swell * 0.4, face - out * 0.010)])
    masonry.patch(part, rows, (0, 0, out), lambda p, k=rng.uniform(0.86, 1.0): wet_mortar(rng, k))
    for _ in range(rng.choice((0, 0, 1, 1, 2))):
        x, long, wide = rng.uniform(a + 0.015, b - 0.015), rng.uniform(0.02, 0.085), rng.uniform(0.007, 0.018)
        y, lean = line(x), rng.uniform(-0.006, 0.006)
        rows = []
        for step in range(6):
            t = step / 5
            # It ends in a drop.
            half = wide * (1 - 0.45 * t + 0.25 * smoothstep(0.55, 0.85, t)) * (1 if t < 1 else 0.3)
            thick = 0.007 + 0.006 * smoothstep(0.4, 0.85, t) * (1 if t < 1 else 0.2)
            rows.append([(x + lean * t + half * k, y - 0.006 - long * t, face + out * (thick * (1 - k * k) - 0.001))
                         for k in (-1.0, -0.55, 0.0, 0.55, 1.0)])
        masonry.patch(part, rows, (0, 0, out), lambda p, k=rng.uniform(0.9, 1.0): wet_mortar(rng, k))


def corridor_side(batch, back, rng):
    """One layer of bricks that somebody has laid by eye and in a hurry. Around the height of the eyes
    some of them stand out of the wall."""
    low, high = MIDDLE - DOOR["width"] / 2 + 0.004, MIDDLE + DOOR["width"] / 2 - 0.004
    behind, top = DOOR["end"], FOOT + DOOR["height"]
    for row in range(ROWS):
        y = FOOT + 0.006 + 0.075 * row
        spans = [(low, high)]
        if row >= ROWS - len(UNFINISHED):
            begins, ends = UNFINISHED[ROWS - 1 - row]
            spans = [(low, MIDDLE + begins), (MIDDLE + ends, high)]
        for first, last in spans:
            x = first - (0.0 if row % 2 else 0.12) - rng.uniform(0.0, 0.05)
            while x < last - 0.03:
                a, b = max(x, first), min(x + rng.uniform(0.225, 0.25), last)
                b = last if last - b < 0.05 else b
                x = b + rng.uniform(0.008, 0.017)
                if b - a > 0.045:
                    _brick(batch, back, rng, a, b, y, (a == first > low, b == last < high), row)
    # What was stuffed between the bricks and the old opening.
    face = back(MIDDLE, EYES)[2] + behind * (LEAF - 0.006)
    for u, inward, until in ((low - 0.004, 1, top), (high + 0.004, -1, top)):
        rows = []
        for v in spread(FOOT, until, 44):
            wide, thick = rng.uniform(0.006, 0.030), rng.uniform(0.002, 0.014)
            rows.append([(u + inward * wide * t, v, face + behind * thick * k) for t, k in ((-0.2, 1.0), (0.45, 0.9), (0.85, 0.2), (1.0, -0.9))])
        masonry.patch(batch.part("Rest", FRESH), rows, (0, 0, behind), lambda p: wet_mortar(rng, rng.uniform(0.8, 1.0)))


def _brick(batch, back, rng, a, b, y, is_bare, row):
    """One brick between two places along x with the mortar around it. is_bare: whether its left and its right
    end, seen from the hall, belong to the unfinished place, where no mortar hides them."""
    behind, top, across = DOOR["end"], FOOT + DOOR["height"], (a + b) / 2
    up = min(y + 0.033 - crooked(across, y), top - 0.034)
    loose = max(loose_at(across, up), 0.0)
    # Only at the sides does a short piece stay in the wall. Beside the unfinished place it falls with the others.
    name = part_of(across, up, b - a < 0.12 and abs(across - MIDDLE) > DOOR["width"] / 2 - 0.12)
    brick, mortar = batch.part(name, NEW_BRICK), batch.part(name, FRESH)
    out = LEAF + rng.uniform(-0.007, 0.005) + (rng.choice((0.0, 0.0, 0.012, 0.028)) if loose > 0.15 else 0.0)
    face, roll = back(across, up)[2], math.atan2(crooked(a, y) - crooked(b, y), b - a) + rng.gauss(0, 0.012)
    box(brick, Frame((across, up, face + behind * (out - LEAF / 2))), (0, 0, 0), (b - a, rng.uniform(0.0595, 0.063), LEAF),
        new_brick(rng), 0.004, rng.gauss(0, 0.012 if loose < 0.15 else 0.03), roll)
    left, right = a + (0.012 if is_bare[0] else -0.007), b + (-0.012 if is_bare[1] else 0.008)
    # Up to the lintel in the last course.
    high = top + 0.012 if row == ROWS - 1 else up + 0.0375
    box(mortar, Frame(((left + right) / 2, (up - 0.0415 + high) / 2, face + behind * (out - 0.012) / 2)), (0, 0, 0),
        (right - left, high - up + 0.0415, out - 0.012), wet_mortar(rng, 0.72), 0.0, 0.0, roll)
    ends = face + behind * (out - 0.006)

    def line(x):
        return up - 0.0375 + (x - across) * math.tan(roll)
    if row > 0:
        squeezed_out(mortar, a - 0.004, b + 0.004, line, ends, rng)
    if not is_bare[1] and rng.random() < 0.8:
        # The upright joint.
        wide, swell = rng.uniform(0.006, 0.010), rng.uniform(0.004, 0.017)
        rows = [[(b + 0.005 + wide * k, up + h, ends + behind * (swell * (1 - k * k) * rng.uniform(0.6, 1.1) - 0.006))
                 for k in (-1.0, 0.0, 1.0)] for h in (-0.036, -0.012, 0.012, 0.036)]
        masonry.patch(mortar, rows, (0, 0, behind), lambda p, k=rng.uniform(0.86, 1.0): wet_mortar(rng, k))


def crumbs(batch, rng):
    """Mortar has dropped on the floor before it. A few bricks were left over, and some are broken."""
    back = PLACE[2] + DOOR["end"] * (RECESS + THICK + LEAF)
    bricks, mortar = batch.part("Crumbs", NEW_BRICK), batch.part("Crumbs", FRESH)
    for x, away, yaw, lean, height, long in ((-7.80, 0.27, 0.5, 0.0, 0.031, 0.245), (-7.74, 0.25, -0.35, 0.03, 0.094, 0.245),
                                             (-7.00, 0.34, 1.9, 0.0, 0.031, 0.15), (-7.12, 0.62, 0.3, 0.0, 0.031, 0.11)):
        f = Frame((x, FOOT + height, back - away))
        box(bricks, f, (0, 0, 0), (long, 0.062, 0.115), new_brick(rng), 0.004, yaw, lean)
        things.splat(mortar, x, FOOT + height + 0.03, back - away, 0.045, 0.012, rng, wet_mortar(rng))
    for _ in range(46):
        near = abs(rng.gauss(0, 0.27))
        x = MIDDLE + rng.uniform(-0.55, 0.55)
        things.splat(mortar, x, FOOT + 0.002, back - 0.02 - near, rng.uniform(0.012, 0.065) * (1.15 - min(near, 0.8)),
                     rng.uniform(0.004, 0.012), rng, wet_mortar(rng, rng.uniform(0.75, 1.0)))
    for _ in range(38):
        away, size = 0.03 + abs(rng.gauss(0, 0.22)), rng.uniform(0.008, 0.034)
        x = min(max(rng.gauss(MIDDLE, 0.36), MIDDLE - 0.57), MIDDLE + 0.57)
        box(bricks, Frame((x, FOOT + size * 0.3, back - away)), (0, 0, 0), (size * 1.4, size * 0.8, size),
            new_brick(rng, 0.9), size * 0.25, rng.uniform(0, 3), rng.gauss(0, 0.3))


def fallen_cloth(batch, rng):
    """The sailcloth as it lies on the quay below the opening, in folds."""
    colour = shade(rng.choice(boarding.cloth.SAILCLOTH[1:5]), 0.42)
    seed, quay = rng.uniform(0, 50), common.LAYOUT["hall"]["quay_y"]
    middle = (MIDDLE - 0.1, -DOOR["end"] * 0.62 + PLACE[2])

    def surface(u, v):
        turn, share = u * math.tau, v
        reach = 1 + 0.16 * math.sin(3 * turn + seed) + 0.08 * math.sin(7 * turn + seed * 2)
        x, z = middle[0] + 1.02 * share * reach * math.cos(turn), middle[1] + 0.44 * share * reach * math.sin(turn)
        fold = abs(hall.perlin(x * 1.0 + seed, z * 2.2, seed, 2.6))
        height = (0.03 + 0.34 * fold) * smoothstep(1.0, 0.55, share) + 0.006
        return (x, quay + height, z), shade(colour, 0.55 + 1.1 * fold)
    geo.grid(batch.part("ClothFallen", "sailcloth"), surface, spread(0, 1, 40), spread(0.02, 1, 12))


def build():
    batch = geo.Batch()
    back = body(batch)
    corridor_side(batch, back, random.Random(541))
    crumbs(batch, random.Random(542))
    # The only one around its own middle.
    box(batch.part("Brick", NEW_BRICK), Frame((0.0, 0.0, 0.0)), (0, 0, 0), (0.25, 0.065, 0.12), (0.78, 0.86, 0.90), 0.006)
    rope = boarding.hang_before_the_hole(furniture.Kit(batch, "Cloth"))
    fallen_cloth(batch, random.Random(543))
    place = tuple(float(v) for v in PLACE)
    for name in (*PARTS, "Crumbs", "ClothFallen"):
        batch.set_origin(name, place)
    # It falls from its upper edge.
    batch.set_origin("Cloth", rope)
    batch.build()
    # The scene puts the whole model there.
    for obj in bpy.context.scene.objects:
        obj.location = common.to_blender(*geo.sub(rope, place)) if obj.name == "Cloth" else (0.0, 0.0, 0.0)
    common.lay_no_pattern(NEW_BRICK)
    for name, triangles in batch.triangles().items():
        print(f"[poltva] {name}: {triangles} triangles")
    common.export("thin_brickwork.glb")


common.run(build)
