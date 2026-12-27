"""The old sluice at the end of the settling chamber, for level/old_sluice.tscn: the stone portal, an iron
leaf between two guides with its name in large letters, the bolt that holds it, the racks and pinions that
lift it, the shafts high up in the tower, and the wheel on its stand on the balcony. Nobody has worked it
for decades, so all of its iron is bare rust, and the plate with the name most of all.

What stands still or moves on the wall is in the coordinates of that scene: the origin is the middle of
the sill on the face of the wall, and +X points into the tower. The wheel and its stand are in those of
the node Wheel, where the reader stands on the +z side. Every part has its origin where the scene has the
node that moves it."""

import math
import pathlib
import random
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402
import zone_blocks  # noqa: E402
from props import geo  # noqa: E402
from props.geo import Batch, Frame, add, beam, box, lerp, mix, mul, shade, smoothstep, sub, tint, tube  # noqa: E402
from sluice.numbers import constants  # noqa: E402
from sluice.shapes import X, Y, Z, basis, gear, ring_faces, rough, turned  # noqa: E402

SCENE = zone_blocks.read("../old_sluice")
NUMBERS = constants("old_sluice.gd")
HALF, LIFT, PINION_R = NUMBERS["half_width_m"], NUMBERS["leaf_lift_m"], NUMBERS["pinion_radius_m"]


def place_of(node):
    return tuple(float(n) for n in SCENE.nodes[node][1])


AXLE = place_of("Drive/Pinions")
UPRIGHT = place_of("Drive/Upright")
SHAFT = place_of("Drive/Shaft")
BOLT = place_of("Bolt")
WHEEL = place_of("Wheel")
# In the coordinates of the wheel.
HUB = tuple(float(n) for n in SCENE.nodes["Wheel"][0].T @ (SCENE.nodes["Wheel/Turning"][1] - SCENE.nodes["Wheel"][1]))

HERE = Frame((0.0, 0.0, 0.0))
# The wall as the reader sees it: to the right, up, and out of the wall.
WALL = Frame((0.0, 0.0, 0.0), math.pi / 2)

OPENING_H, ARCH_H = 4.3, 0.78
# The side walls of the tower. The stones of the portal end a little before them.
SIDE = 2.5
# The leaf runs between these two planes before the wall, and its racks before them.
LEAF_HALF, LEAF_H, LEAF_BACK, LEAF_FRONT = 2.1, 4.4, 0.06, 0.19
# The racks stand on the upper edge of the leaf, and what is on it below them is free for the letters.
RACKS, RACK_BACK, RACK_LOW, RACK_TOP = (-1.7, 1.7), 0.2, 4.14, 7.82
TEETH = 12
MODULE = 2 * PINION_R / TEETH
PITCH = math.pi * MODULE
CONTACT = AXLE[0] - PINION_R
# Behind the leaf nothing may stand out farther than this, and nobody may bump into anything lower
# than OVERHEAD that stands out farther than the other.
BEHIND_LEAF, PROUD, OVERHEAD = 0.05, 0.118, 2.2
GUIDE_TOP = 7.62
# The bearings of the axle stand between the guides and the side walls.
BEARINGS = (-2.36, 2.36)
# The stones beside the leaf.
FACE = 0.098
# The water has stood up to here for long times, and above it the iron is dry.
WET_Y = 1.95

# What turns or rises flakes in orange. The frame that holds it is of a darker rust, so that one sees the
# leaf in it.
RUST, WET, FRAME, STONE, LIME, SLIME, OCHRE = "old_sluice_rust", "old_sluice_wet", "rust", "zone_6_slab", "zone_7_calcite", "moss", "zone_7_ochre"
# In Polish, as the city wrote on its buildings when this one was cast.
NAME, YEAR = "ŚLUZA", "1889"


def rusty(p, level=1.0, seed=0.0):
    """Tint of a place on old iron: orange where the rust has flaked off, dark where it still sits."""
    dark = smoothstep(-0.15, 0.45, rough(p, 2.3, seed) + 0.45 * rough(p, 7.0, seed + 3))
    return shade(mix((1.0, 0.98, 0.92), (0.50, 0.44, 0.42), dark), level * (1.0 + 0.12 * rough(p, 13.0, seed)))


def rusts(points, level=1.0, seed=0.0):
    return [rusty(p, level, seed) for p in points]


# --- Shapes ---------------------------------------------------------------------------------------

def paint(part, start, level=1.0, seed=0.0):
    """Gives everything that was added since `start` the uneven tint of rust, over its own shade."""
    for i in range(start, len(part.vertices)):
        own = part.colours[i]
        part.colours[i] = tuple(min(1.0, a * b) for a, b in zip(own, rusty(part.vertices[i], level, seed)))


class Rusting:
    """with Rusting(part): what is added inside is painted as rust."""

    def __init__(self, part, level=1.0, seed=0.0):
        self.part, self.level, self.seed = part, level, seed

    def __enter__(self):
        self.start = len(self.part.vertices)
        return self.part

    def __exit__(self, *_):
        paint(self.part, self.start, self.level, self.seed)


def moved(part, make, place):
    """Adds what make(part) builds, with every point put through place()."""
    start = len(part.vertices)
    make(part)
    for i in range(start, len(part.vertices)):
        part.vertices[i] = place(part.vertices[i])


def about_z(centre):
    """From an axle along x at the origin to one along z at the centre."""
    return lambda p: (centre[0] - p[2], centre[1] + p[1], centre[2] + p[0])


def inset(outline, by):
    """A convex outline, counter-clockwise, made smaller on all sides."""
    result, n = [], len(outline)
    for i in range(n):
        (px, py), (x, y), (qx, qy) = outline[i - 1], outline[i], outline[(i + 1) % n]
        normals = []
        for dx, dy in ((x - px, y - py), (qx - x, qy - y)):
            long = math.hypot(dx, dy)
            normals.append((-dy / long, dx / long))
        (ax, ay), (bx, by_) = normals
        k = by / (1 + ax * bx + ay * by_)
        result.append((x + (ax + bx) * k, y + (ay + by_) * k))
    return result


def prism(part, frame, outline, back, front, colour, bevel=0.012):
    """A plate or a dressed stone with this outline, as the reader sees it, and broken edges in front."""
    n = len(outline)
    small = inset(outline, bevel)
    points = [frame(a, b, back) for a, b in outline] + [frame(a, b, front - bevel) for a, b in outline] + [frame(a, b, front) for a, b in small]
    faces = [(k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i) for k in range(2) for i in range(n)]
    faces.append(tuple(range(2 * n, 3 * n)))
    part.add(points, faces, [shade(colour, 0.6)] * n + [shade(colour, 0.92)] * n + [colour] * n)


def slab(part, frame, a, b, out, colour, bevel=0.012):
    (a0, a1), (b0, b1) = a, b
    prism(part, frame, [(a0, b0), (a1, b0), (a1, b1), (a0, b1)], *out, colour, bevel)


def bar(part, start, stop, width, height, up=Y, longest=0.35, level=1.0):
    """A flat or square bar, divided along its way so that its rust can change."""
    u, v, along = basis(sub(stop, start), up)
    long = math.dist(start, stop)
    count = max(1, round(long / longest))
    corners = [(-width / 2, -height / 2), (width / 2, -height / 2), (width / 2, height / 2), (-width / 2, height / 2)]
    with Rusting(part, level) as here:
        for k in range(4):
            (px, py), (qx, qy) = corners[k], corners[(k + 1) % 4]
            points = []
            for i in range(count + 1):
                middle = add(start, mul(along, long * i / count))
                points += [add(middle, add(mul(u, x), mul(v, y))) for x, y in ((px, py), (qx, qy))]
            here.add(points, [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(count)])
        for middle, order in ((start, (3, 2, 1, 0)), (stop, (0, 1, 2, 3))):
            here.add([add(middle, add(mul(u, x), mul(v, y))) for x, y in corners], [order])


def round_bar(part, start, stop, radius, sides=10, longest=0.4, level=1.0, caps=True):
    along = sub(stop, start)
    count = max(1, round(math.dist(start, stop) / longest))
    with Rusting(part, level) as here:
        tube(here, [add(start, mul(along, i / count)) for i in range(count + 1)], radius, sides, caps=caps)


def dome(part, place, axis, radius, level=1.0, sides=6):
    """The head of a rivet."""
    with Rusting(part, level) as here:
        u, v, w = basis(axis)
        rings = [(radius, 0.0), (radius * 0.70, radius * 0.52)]
        points = [add(add(place, mul(w, h)), add(mul(u, r * math.cos(k * math.tau / sides)), mul(v, r * math.sin(k * math.tau / sides))))
                  for r, h in rings for k in range(sides)]
        points.append(add(place, mul(w, radius * 0.72)))
        here.add(points, ring_faces(0, sides, sides) + [(sides + k, sides + (k + 1) % sides, 2 * sides) for k in range(sides)],
                 [(0.35, 0.32, 0.30)] * sides + [(1.0, 1.0, 1.0)] * (sides + 1), True)


def nut(part, place, axis, radius=0.02, height=0.018, level=0.8):
    with Rusting(part, level) as here:
        turned(here, place, axis, [(radius, 0.0), (radius, height), (0.0, height * 1.05)], 6)


def iron(part, centre, axis, profile, sides=14, level=1.0):
    """A turned or cast body of rusty iron."""
    with Rusting(part, level) as here:
        turned(here, centre, axis, profile, sides)


def chip(part, frame, a, b, out, radius, rng, level=1.0):
    """A flake of rust that has come loose on one side and stands off the iron."""
    count = 5
    turn, lean = rng.uniform(0, math.tau), rng.uniform(0.25, 0.7)
    ring = []
    for k in range(count):
        t = k * math.tau / count
        r = radius * rng.uniform(0.6, 1.25)
        x, y = r * math.cos(t), r * math.sin(t)
        ring.append(frame(a + x, b + y, out + 0.002 + max(0.0, x * math.cos(turn) + y * math.sin(turn)) * lean))
    part.add(ring, [tuple(range(count))], shade(rng.choice([(1.0, 0.95, 0.85), (0.95, 0.80, 0.66), (0.45, 0.38, 0.34)]), level))


def run(part, frame, a, b, long, width, rng, out, colour):
    """Lime that has run down from a place: a narrow crooked strip that gets thin and dark toward its
    end. out is a function of the place on the surface."""
    steps = max(4, round(long / 0.05))
    points, colours, faces = [], [], []
    x, drift, half = a, 0.0, width / 2
    for k in range(steps + 1):
        t = k / steps
        half = lerp(half, width / 2 * rng.uniform(0.35, 1.4), 0.6)
        wide = half * min(1.0, 6 * t + 0.1, 5 * (1 - t) + 0.12)
        drift = 0.6 * drift + rng.uniform(-0.0025, 0.0025)
        x += drift
        y = b - long * t
        points += [frame(x - wide, y, out(x - wide, y) + 0.003), frame(x + wide, y, out(x + wide, y) + 0.003)]
        colours += [shade(colour, lerp(1.0, 0.45, t) * rng.uniform(0.85, 1.1))] * 2
        if k:
            faces.append((2 * k, 2 * k + 1, 2 * k - 1, 2 * k - 2))
    part.add(points, faces, colours)


def crust(part, frame, a, b, wide, high, rng, out, colour):
    """A thin uneven patch of lime."""
    count = 12
    ring = []
    for k in range(count):
        t = k * math.tau / count
        x, y = a + wide / 2 * math.cos(t) * rng.uniform(0.65, 1.2), b + high / 2 * math.sin(t) * rng.uniform(0.65, 1.2)
        ring.append(frame(x, y, out(x, y) + 0.0025))
    part.add(ring, [tuple(range(count))], [shade(colour, rng.uniform(0.8, 1.05)) for _ in ring])


def thread(part, start, long, rng, radius=0.006, out=(0.0, 0.0, 0.0)):
    """A thread of slime that hangs down."""
    points = [start]
    for k in range(1, 4):
        points.append(add(start, (out[0] * k / 3 + rng.uniform(-0.006, 0.01), -long * k / 3, out[2] * k / 3 + rng.uniform(-0.02, 0.02))))
    k = rng.uniform(0.5, 1.1)
    tube(part, points, [radius, radius * 1.3, radius, radius * 0.3], 3, (k, k, k * 0.8), False)


def web(part, corners, rng, rings=7, sag=0.02, thick=0.0013, colour=(0.62, 0.62, 0.60)):
    """A cobweb between the given corners: threads from its middle and rings between them."""
    middle = mul(tuple(sum(c[i] for c in corners) for i in range(3)), 1 / len(corners))
    middle = add(middle, (rng.uniform(-0.02, 0.02), rng.uniform(-0.03, 0.01), 0.0))
    for corner in corners:
        tube(part, [middle, corner], thick, 3, colour, False, False)
    n = len(corners)
    for ring in range(1, rings + 1):
        t = (ring / (rings + 0.6)) ** 0.9
        for i in range(n):
            if rng.random() < 0.12:
                continue
            p, q = (add(middle, mul(sub(corners[j % n], middle), t * rng.uniform(0.96, 1.03))) for j in (i, i + 1))
            tube(part, [p, add(mul(add(p, q), 0.5), (0, -sag * t, 0)), q], thick * 0.8, 3, colour, False, False)


# --- Letters --------------------------------------------------------------------------------------

STROKE = 0.17
_A, _LO, _HI, _C = STROKE / 2, STROKE / 2, 1 - STROKE / 2, 0.15


def _bowl(b, low, high):
    """The closed line of a rounded half of 8 or 9 between two heights."""
    c = min(_C, (high - low) * 0.32)
    return [(b, high - c), (b - c, high), (_A + c, high), (_A, high - c), (_A, low + c), (_A + c, low), (b - c, low), (b, low + c)]


# Cast letters in a box 1 high: the width, then lines, (points, closed) or (points, closed, breadth).
LETTERS = {
    # The accent is thinner than the letter, so that it is not a blot from far away.
    "Ś": (0.60, [([(0.515, 0.74), (0.515, _HI - _C), (0.515 - _C, _HI), (_A + _C, _HI), (_A, _HI - _C), (_A, 0.65), (_A + 0.11, 0.55), (0.405, 0.45), (0.515, 0.35), (0.515, _LO + _C), (0.515 - _C, _LO), (_A + _C, _LO), (_A, _LO + _C), (_A, 0.26)], False),
                 ([(0.17, 1.15), (0.48, 1.36)], False, 0.135)]),
    "L": (0.50, [([(_A, 1.0), (_A, _LO), (0.50, _LO)], False)]),
    "U": (0.62, [([(_A, 1.0), (_A, _LO + _C), (_A + _C, _LO), (0.535 - _C, _LO), (0.535, _LO + _C), (0.535, 1.0)], False)]),
    "Z": (0.60, [([(0.02, _HI), (0.46, _HI), (0.14, _LO), (0.58, _LO)], False)]),
    "A": (0.72, [([(0.075, 0.0), (0.31, _HI), (0.41, _HI), (0.645, 0.0)], False), ([(0.17, 0.27), (0.55, 0.27)], False)]),
    "1": (0.40, [([(0.30, 0.0), (0.30, 1.0)], False), ([(0.30, 0.90), (0.07, 0.70)], False)]),
    "8": (0.62, [(_bowl(0.535, 0.52, _HI), True), (_bowl(0.535, _LO, 0.52), True)]),
    "9": (0.62, [(_bowl(0.535, 0.42, _HI), True), ([(0.535, 0.60), (0.535, _LO + _C), (0.535 - _C, _LO), (_A + _C, _LO), (_A, _LO + _C), (_A, 0.26)], False)]),
}
LETTER_GAP = 0.16


def text_width(text, height):
    return height * (sum(LETTERS[c][0] for c in text) + LETTER_GAP * (len(text) - 1))


# The rows of the plate: the text, its foot over the lower edge, its height, and how far it stands out. The
# letters pass close behind the posts on the walkway when the leaf rises, so they cannot stand out farther.
ROWS_OF_NAME = [(NAME, 0.665, 0.73, 0.076), (YEAR, 0.125, 0.48, 0.066)]
# What has broken off: the letter, its number in the row, the place in its box and the radius of the hole.
LOST = {(NAME, 4): (0.66, 0.0, 0.15), (NAME, 0): (0.04, 0.25, 0.10), (YEAR, 3): (0.05, 0.25, 0.12)}
# The corner of the plate that is gone, to the right below: along the lower edge and up the side.
BROKEN = (0.46, 0.38)


class Stroke:
    """A line of a letter on the plate. dark says how many dark scales sit on it."""

    def __init__(self, line, closed, breadth, high, lost, dark):
        self.line, self.closed, self.breadth, self.high, self.lost, self.dark = line, closed, breadth, high, lost, dark

    def kept(self, x, y):
        """How much of its height is left at a place: all of it, or a stump where a piece has broken off."""
        if self.lost is None:
            return 1.0
        a, b, radius = self.lost
        far = math.hypot(x - a, y - b) + 0.35 * radius * rough((x, y, 0.0), 19.0, 5.0)
        return lerp(0.10, 1.0, smoothstep(0.80 * radius, 1.02 * radius, far))


def strokes():
    (a, b), (_, h) = PLATE
    result = []
    for text, foot, height, high in ROWS_OF_NAME:
        left, low = a - text_width(text, height) / 2, b - h / 2 + foot
        for number, letter in enumerate(text):
            width, lines = LETTERS[letter]
            lost = LOST.get((text, number))
            if lost:
                lost = (left + lost[0] * height, low + lost[1] * height, lost[2] * height)
            for line, closed, *breadth in lines:
                # The accent, the only line with a breadth of its own, would be lost under dark scales.
                result.append(Stroke([(left + x * height, low + y * height) for x, y in line], closed, (breadth or [STROKE])[0] * height, high, lost, 0.2 if breadth else 1.0))
            left += (width + LETTER_GAP) * height
    return result


def divided(line, closed, step):
    """The same line with more points: none are farther apart than step."""
    result = []
    for p, q in zip(line, line[1:] + line[:1] if closed else line[1:]):
        count = max(1, round(math.dist(p, q) / step))
        result += [(lerp(p[0], q[0], i / count), lerp(p[1], q[1], i / count)) for i in range(count)]
    return result if closed else result + [line[-1]]


def across(line, closed):
    """For every point of a line the way to its left side, longer at the corners."""
    n, offsets = len(line), []
    for i, (x, y) in enumerate(line):
        before = line[i - 1] if i or closed else None
        after = line[(i + 1) % n] if i < n - 1 or closed else None
        normals = []
        for (px, py), (qx, qy) in ((pair for pair in ((before, (x, y)), ((x, y), after)) if None not in pair)):
            long = math.hypot(qx - px, qy - py)
            normals.append((-(qy - py) / long, (qx - px) / long))
        (ax, ay), (bx, by) = normals[0], normals[-1]
        k = 1 / (1 + ax * bx + ay * by)
        offsets.append(((ax + bx) * k, (ay + by) * k))
    return offsets


def scaled(p, level=1.0, dark=1.0):
    """Tint of iron that stands out of the plate and dries first: orange rust, dark scales that still hold on
    it, and pits that are nearly black. dark says how many of the scales there are."""
    scale = dark * smoothstep(0.22, 0.42, rough(p, 5.5, 21.0) + 0.5 * rough(p, 15.0, 22.0))
    pit = smoothstep(0.42, 0.56, rough(p, 24.0, 23.0))
    colour = mix(mix((1.0, 0.94, 0.84), (0.98, 0.74, 0.54), smoothstep(-0.2, 0.3, rough(p, 8.0, 24.0))), (0.46, 0.38, 0.35), scale)
    return shade(mix(colour, (0.20, 0.17, 0.16), pit), level)


def corroded(part, line, closed, breadth, high, step, kept=lambda _x, _y: 1.0, level=1.0, dark=1.0):
    """A raised line of cast iron from which the rust has eaten the edges. Its sides are dark at the foot."""
    dense = divided(line, closed, step)
    offsets = across(dense, closed)
    foot_l, top_l, crest, top_r, foot_r = [], [], [], [], []
    tints, sides = [], []
    for (x, y), (ox, oy) in zip(dense, offsets):
        here = kept(x, y)
        tall = high * here
        for side, foot, top in ((1, foot_l, top_l), (-1, foot_r, top_r)):
            spot = (x + side * breadth * ox, y + side * breadth * oy, 0.0)
            eaten = 0.05 + 0.26 * smoothstep(0.05, 0.5, rough(spot, 7.0, 31.0)) + 0.10 * rough(spot, 26.0, 32.0)
            half = breadth * (0.44 - eaten * 0.6)
            foot.append(WALL(x + side * breadth * 0.5 * ox, y + side * breadth * 0.5 * oy, PLATE_OUT - 0.006))
            top.append(WALL(x + side * half * ox, y + side * half * oy, PLATE_OUT + tall * (0.90 - 0.45 * eaten)))
        crest.append(WALL(x, y, PLATE_OUT + tall * (1.0 - 0.07 * abs(rough((x, y, 0.0), 11.0, 33.0)))))
        tints.append(scaled(WALL(x, y, 0.0), level * lerp(0.35, 1.0, here), dark))
        sides.append(rough((x, y, 0.0), 6.0, 34.0))
    n = len(dense)
    pairs = [(i, (i + 1) % n) for i in range(n if closed else n - 1)]
    # The face, whose edges have flaked off to the bright rust in some places.
    edge = [[scaled(p, level * lerp(0.35, 1.0, kept(*q)), dark) for p, q in zip(top, dense)] for top in (top_r, top_l)]
    part.add(top_r + crest + top_l, [(r * n + i, r * n + j, (r + 1) * n + j, (r + 1) * n + i) for r in range(2) for i, j in pairs], edge[0] + tints + edge[1], True)
    deep, mid = [(0.16, 0.14, 0.13)] * n, [shade((0.62, 0.50, 0.42), level * (0.85 + 0.4 * k)) for k in sides]
    part.add(foot_r + top_r, [(i, j, n + j, n + i) for i, j in pairs], deep + mid)
    part.add(top_l + foot_l, [(i, j, n + j, n + i) for i, j in pairs], mid + deep)
    if not closed:
        for i, order in ((0, (4, 3, 2, 1, 0)), (n - 1, (0, 1, 2, 3, 4))):
            part.add([foot_l[i], top_l[i], crest[i], top_r[i], foot_r[i]], [order], [deep[0], mid[i], mid[i], mid[i], deep[0]])


def to_line(x, y, line, closed):
    """How far a place is from a line."""
    best = math.inf
    for (px, py), (qx, qy) in zip(line, line[1:] + line[:1] if closed else line[1:]):
        dx, dy = qx - px, qy - py
        t = min(1.0, max(0.0, ((x - px) * dx + (y - py) * dy) / (dx * dx + dy * dy)))
        best = min(best, math.hypot(x - px - t * dx, y - py - t * dy))
    return best


def blister(part, a, b, radius, rng, burst):
    """A bubble of rust. One that has burst has an edge of scale around a dark hole."""
    count, high = 7, radius * rng.uniform(0.18, 0.30)
    turns = [(k + rng.uniform(-0.25, 0.25)) * math.tau / count for k in range(count)]
    wide = [radius * rng.uniform(0.8, 1.25) for _ in range(count)]
    points = [WALL(a + r * k * math.cos(t), b + r * k * math.sin(t), PLATE_OUT + out) for k, out in ((1.0, -0.003), (0.62, high)) for t, r in zip(turns, wide)]
    light = shade(rng.choice([(1.0, 0.86, 0.70), (0.90, 0.62, 0.44), (0.58, 0.46, 0.40)]), rng.uniform(0.75, 1.0))
    if burst:
        points.append(WALL(a, b, PLATE_OUT + 0.001))
        part.add(points, ring_faces(0, count, count), [shade(light, 0.35)] * count + [light] * count + [light])
        part.add(points[count:2 * count] + points[-1:], [(k, (k + 1) % count, count) for k in range(count)], [(0.20, 0.16, 0.15)] * count + [(0.08, 0.07, 0.07)])
    else:
        part.add(points, ring_faces(0, count, count) + [tuple(range(count, 2 * count))], [shade(light, 0.35)] * count + [light] * count, True)


def name_plate(batch, rng):
    """The cast plate with the name of the sluice and its year, eaten by rust: the letters are of the same
    iron as the plate and are read by their relief and because they are less dark. A corner has broken off."""
    rust, ochre, lime = batch.part("Leaf", RUST), batch.part("Leaf", OCHRE), batch.part("Leaf", LIME)
    (a, b), (w, h) = PLATE
    a0, a1, b0, b1 = a - w / 2, a + w / 2, b - h / 2, b + h / 2
    cut = 0.18
    letters = strokes()

    def limits(y):
        """From where to where the plate goes at a height."""
        slope = max(0.0, cut - (y - b0), cut - (b1 - y))
        left = a0 + slope + 0.016 * max(0.0, rough((a0, y, 0.0), 9.0, 41.0))
        right = a1 - slope - 0.016 * max(0.0, rough((a1, y, 0.0), 9.0, 42.0))
        gone = a1 - BROKEN[0] * (1 - (y - b0) / BROKEN[1])
        if gone < right:
            right = gone + 0.05 * rough((a1, y, 0.0), 14.0, 43.0)
        return left, right

    def tone(p, x, y):
        """Dark scale, orange where it has come off, and dark again around the letters, where the wet stays."""
        near = min(to_line(x, y, s.line, s.closed) - s.breadth / 2 for s in letters)
        bare = smoothstep(0.12, 0.42, rough(p, 3.1, 44.0) + 0.6 * rough(p, 8.5, 45.0)) * smoothstep(0.08, 0.26, near)
        drawn = smoothstep(0.15, 0.6, rough((x * 9.0, y * 1.1, 0.0), 1.0, 46.0))
        colour = mix(mix((0.40, 0.33, 0.30), (0.62, 0.43, 0.33), 0.7 * drawn), (0.98, 0.80, 0.62), 0.75 * bare)
        return shade(colour, lerp(0.55, 1.0, smoothstep(0.0, 0.07, near)))

    # The plate, in strips from its left to its right edge.
    na, nb = 50, 22
    grid = []
    for j in range(nb + 1):
        y = lerp(b0, b1, j / nb)
        left, right = limits(y)
        line = []
        for i in range(na + 1):
            x = lerp(left, right, i / na)
            up = y + (0.012 * rough((x, y, 0.0), 11.0, 47.0) if j in (0, nb) else 0.0)
            line.append((x, up, PLATE_OUT + 0.0035 * rough((x, up, 0.0), 7.0, 48.0)))
        grid.append(line)
    flat = [p for line in grid for p in line]
    points = [WALL(*p) for p in flat]
    faces = [(j * (na + 1) + i, j * (na + 1) + i + 1, (j + 1) * (na + 1) + i + 1, (j + 1) * (na + 1) + i) for j in range(nb) for i in range(na)]
    rust.add(points, faces, [tone(q, p[0], p[1]) for p, q in zip(flat, points)], True)
    # Its thickness, with bright rust where it has broken.
    border = grid[0][:-1] + [line[-1] for line in grid[:-1]] + grid[-1][:0:-1] + [line[0] for line in grid[:0:-1]]
    n = len(border)
    rust.add([WALL(x, y, LEAF_FRONT - 0.03) for x, y, _ in border] + [WALL(*p) for p in border], [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)],
             [(0.12, 0.10, 0.10)] * n + [(0.80, 0.58, 0.42)] * n)
    # The raised rim ends on both sides of the broken corner.
    near = 0.066
    rim = [(a1 - near, b0 + BROKEN[1] + 0.02), (a1 - near, b1 - cut - 0.03), (a1 - cut - 0.03, b1 - near), (a0 + cut + 0.03, b1 - near), (a0 + near, b1 - cut - 0.03),
           (a0 + near, b0 + cut + 0.03), (a0 + cut + 0.03, b0 + near), (a1 - BROKEN[0] - 0.04, b0 + near)]
    corroded(rust, rim, False, 0.075, 0.034, 0.085, level=0.72)
    for stroke in letters:
        corroded(rust, stroke.line, stroke.closed, stroke.breadth, stroke.high, 0.045, stroke.kept, dark=stroke.dark)
    for x, y in ((a0 + 0.235, b0 + 0.235), (a0 + 0.235, b1 - 0.235), (a1 - 0.235, b1 - 0.235)):
        dome(rust, WALL(x, y, PLATE_OUT), WALL.z, 0.040, 0.8, 7)

    def free(x, y, far):
        left, right = limits(y)
        return left + 0.12 < x < right - 0.12 and min(to_line(x, y, s.line, s.closed) - s.breadth / 2 for s in letters) > far
    done = 0
    while done < 34:
        radius = rng.uniform(0.014, 0.05) * rng.choice((0.7, 1.0, 1.0))
        x, y = rng.uniform(a0, a1), rng.uniform(b0 + 0.12, b1 - 0.12)
        if free(x, y, radius * 1.1):
            blister(rust, x, y, radius, rng, rng.random() < 0.45)
            done += 1
    done = 0
    while done < 70:
        x, y = rng.uniform(a0, a1), rng.uniform(b0 + 0.05, b1 - 0.05)
        if free(x, y, 0.02):
            chip(rust, WALL, x, y, PLATE_OUT + 0.002, rng.uniform(0.012, 0.04), rng, rng.uniform(0.6, 0.95))
            done += 1
    # The rust that the water washes out of the letters runs down over the plate.
    year = b0 + ROWS_OF_NAME[1][1] + ROWS_OF_NAME[1][2] + 0.02
    for stroke in letters:
        spots = divided(stroke.line, stroke.closed, 0.05)
        low = min(y for _, y in spots)
        feet = [p for p in spots if p[1] < low + 0.05] or spots
        for _ in range(3 if stroke.high > 0.07 else 2):
            x, y = rng.choice(feet if rng.random() < 0.75 else spots)
            y -= stroke.breadth * 0.45
            # Down to the rim, but not between the figures of the year.
            ends = year if y > year and abs(x - a) < 0.76 else b0 + 0.05
            if y - ends > 0.06:
                run(ochre, WALL, x + rng.uniform(-0.3, 0.3) * stroke.breadth, y, min(y - ends, rng.uniform(0.12, 0.45)), rng.uniform(0.010, 0.030), rng, lambda _p, _q: PLATE_OUT + 0.003,
                    tint(rng, (0.62, 0.74, 0.80), 0.25))
    # The last flakes of the old light paint on the letters.
    for number, t in ((1, 0.35), (4, 0.15), (5, 0.62), (7, 0.80)):
        stroke = letters[number]
        spots = divided(stroke.line, stroke.closed, 0.03)
        x, y = spots[int(t * (len(spots) - 1))]
        wide = rng.uniform(0.030, 0.050)
        crust(lime, WALL, x, y, wide, wide * rng.uniform(1.0, 1.7), rng, lambda _p, _q, top=stroke.high: PLATE_OUT + top, (0.72, 0.68, 0.60))


PLATE_OUT = LEAF_FRONT + 0.014


# --- The portal and everything else that stands still ------------------------------------------------

def mottled(rng, level=1.0):
    k = level * rng.uniform(0.86, 1.06)
    return k, k * rng.uniform(0.97, 1.0), k * rng.uniform(0.92, 0.99)


def aged(colour, b):
    """Stone below the line of the surges is dark and a little green."""
    k = smoothstep(WET_Y + 0.25, WET_Y - 0.35, b)
    return tuple(c * lerp(1.0, f, k) for c, f in zip(colour, (0.60, 0.63, 0.50)))


def build_portal(batch, rng):
    part = batch.part("Fixed", STONE)
    # Long and short stones on both sides. Behind the leaf they step back.
    for side in (-1, 1):
        b, long = 0.0, side > 0
        while b < OPENING_H - 0.01:
            high = rng.uniform(0.44, 0.58)
            if OPENING_H - b - high < 0.3:
                high = OPENING_H - b
            colour = aged(mottled(rng), b + high / 2)
            joint, wide = 0.006, SIDE - HALF - (0.012 if long else 0.10) + rng.uniform(-0.01, 0.01)

            def across(p, q):
                return (p, q) if side > 0 else (-q, -p)
            rows = (b + joint, b + high - joint)
            slab(part, WALL, across(HALF, HALF + 0.24), rows, (-0.5, BEHIND_LEAF - 0.008), shade(colour, 0.94), 0.010)
            slab(part, WALL, across(HALF + 0.2, HALF + wide), rows, (-0.05, FACE + rng.uniform(-0.012, 0.006)), colour, 0.022)
            b, long = b + high, not long
    # A flat arch of wedges. The joints point to one place far below.
    count, top = 11, OPENING_H + ARCH_H
    half = HALF + 0.24
    for k in range(count):
        t0, t1 = (2 * k / count - 1), (2 * (k + 1) / count - 1)
        key = k == count // 2
        up = top + (0.20 if key else 0.0)
        spread0, spread1 = (1 + 0.12 * (up - OPENING_H) / ARCH_H for _ in range(2))
        j = 0.005
        outline = [(t0 * half + j, OPENING_H), (t1 * half - j, OPENING_H), (t1 * half * spread1 - j, up), (t0 * half * spread0 + j, up)]
        prism(part, WALL, outline, -0.5, BEHIND_LEAF - (0.0 if key else rng.uniform(0.008, 0.018)), mottled(rng), 0.012)
    _sill(part, rng)
    # Lime that has come out of the joints, and what has grown at the foot.
    lime, moss = batch.part("Fixed", LIME), batch.part("Fixed", SLIME)
    for _ in range(26):
        side = rng.choice((-1, 1))
        a, b = side * rng.uniform(HALF + 0.29, HALF + 0.37), rng.uniform(1.6, OPENING_H)
        run(lime, WALL, a, b, rng.uniform(0.15, 0.7), rng.uniform(0.012, 0.03), rng, lambda _a, _b: FACE + 0.006, tint(rng, (0.62, 0.58, 0.48), 0.1))
    for _ in range(40):
        side = rng.choice((-1, 1))
        a, b = side * rng.uniform(HALF + 0.29, HALF + 0.38), rng.uniform(0.15, 1.9)
        thread(moss, WALL(a, b, FACE - 0.004), min(b, rng.uniform(0.1, 0.35)), rng, 0.006)


def _sill(part, rng):
    """Slabs level with the floor of the chamber, worn hollow in the middle by the water, with a groove for
    the foot of the leaf."""
    cuts = [-SIDE, -1.45, -0.55, 0.45, 1.4, SIDE]
    for a0, a1 in zip(cuts, cuts[1:]):
        colour = tuple(c * f for c, f in zip(mottled(rng, 0.85), (0.78, 0.80, 0.66)))
        for out0, out1 in ((-0.5, 0.05), (0.22, 0.62)):
            count = 4
            points, faces = [], []
            for i in range(count + 1):
                a = lerp(a0 + 0.004, a1 - 0.004, i / count)
                hollow = 0.013 * max(0.0, 1 - (a / HALF) ** 2)
                edge = 0.012 if i in (0, count) else 0.0
                points += [WALL(a, y - edge, out) for out, y in ((out0, -0.12), (out0, 0.016 - hollow), (out0 + 0.012, 0.022 - hollow), (out1 - 0.012, 0.022 - hollow), (out1, 0.016 - hollow), (out1, -0.12))]
                if i:
                    faces += [(6 * i - 6 + r, 6 * i - 5 + r, 6 * i + r + 1, 6 * i + r) for r in range(5)]
            part.add(points, faces, colour)
    slab(part, Frame((0, 0, 0), math.pi / 2), (-HALF - 0.4, HALF + 0.4), (-0.2, -0.02), (0.0, 0.3), (0.35, 0.34, 0.28), 0.0)


def build_guides(batch, rng):
    """Angle irons beside the leaf. Up to over people's heads they only hold it sideways, because the
    water presses it against the stone. Above that they go around its edge."""
    part = batch.part("Fixed", FRAME)
    edge = LEAF_HALF + 0.015
    for side in (-1, 1):
        def at(a, b, out):
            return WALL(side * a, b, out)
        t = 0.024
        bar(part, at(edge + t / 2, 0.0, PROUD / 2), at(edge + t / 2, OVERHEAD, PROUD / 2), t, PROUD, WALL.z)
        bar(part, at(edge + t / 2, OVERHEAD, 0.135), at(edge + t / 2, GUIDE_TOP, 0.135), t, 0.27, WALL.z)
        bar(part, at(edge - 0.045, OVERHEAD + 0.05, 0.258), at(edge - 0.045, GUIDE_TOP, 0.258), 0.14, t, WALL.z)
        foot = OPENING_H + ARCH_H
        bar(part, at(edge + 0.085, 0.0, FACE + 0.004), at(edge + 0.085, OPENING_H, FACE + 0.004), 0.13, 0.012, WALL.z)
        bar(part, at(edge + 0.085, foot, 0.012), at(edge + 0.085, GUIDE_TOP, 0.012), 0.16, 0.024, WALL.z)
        b = 0.22
        while b < GUIDE_TOP - 0.1:
            if b < OPENING_H or b > foot + 0.05:
                dome(part, at(edge + 0.10, b, FACE + 0.009 if b < OPENING_H else 0.024), WALL.z, 0.015 if b < OPENING_H else 0.02)
            b += 0.34
        # Ribs that hold the upper part on the wall.
        for b in (2.45, 3.05, 5.45, 6.2, 6.95):
            deep = FACE if b < OPENING_H else 0.0
            with Rusting(part, 0.9) as here:
                outline = [(edge + t, deep), (edge + t + 0.20, deep), (edge + t + 0.20, deep + 0.03), (edge + t + 0.02, 0.26), (edge + t, 0.26)]
                for face in (-0.012, 0.012):
                    points = [at(a, b + face, out) for a, out in outline]
                    order = tuple(range(5))
                    here.add(points, [order if (face < 0) == (side > 0) else tuple(reversed(order))])
                n = len(outline)
                points = [at(a, b + face, out) for face in (-0.012, 0.012) for a, out in outline]
                here.add(points, [(i, n + i, n + (i + 1) % n, (i + 1) % n) if side > 0 else ((i + 1) % n, n + (i + 1) % n, n + i, i) for i in range(n)])


def bearing_bracket(part, z, face, rng):
    """A cast arm from the wall to a bearing of the axle: a plate, two ribs and a cap with bolts."""
    x, y, _ = AXLE
    a = -z
    with Rusting(part, 0.95) as here:
        slab(here, WALL, (a - 0.125, a + 0.125), (y - 0.62, y + 0.30), (face - 0.02, face + 0.035), (1, 1, 1), 0.008)
        # The web, with a curved lower edge.
        lower = [(lerp(face, x, t), y - 0.55 + 0.50 * t ** 0.55) for t in (0.0, 0.12, 0.3, 0.55, 0.8, 1.0)]
        for s in (-1, 1):
            points = [(px, py, z + s * 0.016) for px, py in lower] + [(px, y + 0.03 + 0.10 * (1 - t), z + s * 0.016) for (px, _), t in zip(lower, (0.0, 0.12, 0.3, 0.55, 0.8, 1.0))]
            n = len(lower)
            here.add(points, [(i, i + 1, n + i + 1, n + i) if s > 0 else (n + i, n + i + 1, i + 1, i) for i in range(n - 1)])
        for (px, py), (qx, qy) in zip(lower, lower[1:]):
            beam(here, (px, py, z), (qx, qy, z), 0.11, 0.024, (1, 1, 1), 0.0)
        beam(here, (face, y + 0.13, z), (x - 0.06, y + 0.035, z), 0.11, 0.024)
    iron(part, (x, y, z - 0.075), Z, [(0.0, 0.0), (0.088, 0.0), (0.088, 0.15), (0.0, 0.15)], 14)
    with Rusting(part, 0.9) as here:
        box(here, HERE, (x, y, z), (0.27, 0.05, 0.12), (1, 1, 1), 0.008)
    for s in (-1, 1):
        nut(part, (x + s * 0.112, y + 0.025, z), Y, 0.02, 0.022)
    for da in (-0.085, 0.085):
        for b in (y - 0.54, y - 0.25, y + 0.22):
            nut(part, WALL(a + da, b, face + 0.035), WALL.z, 0.02, 0.02)


def gear_case(part, lime, centre, openings, rng):
    """The case of two bevel gears: a box with a lid, and a flanged sleeve for each shaft that leaves it."""
    x, y, z = centre
    with Rusting(part, 0.95) as here:
        box(here, HERE, (x, y - 0.02, z), (0.40, 0.46, 0.44), (1, 1, 1), 0.05)
        box(here, HERE, (x, y, z), (0.47, 0.045, 0.52), (1, 1, 1), 0.008)
    for dx in (-0.21, 0.21):
        for dz in (-0.2, 0.0, 0.2):
            nut(part, (x + dx, y + 0.022, z + dz), Y, 0.016)
    for dz in (-0.235, 0.235):
        nut(part, (x, y + 0.022, z + dz), Y, 0.016)
    for axis in openings:
        u, v, _ = basis(axis)
        iron(part, centre, axis, [(0.17, 0.0), (0.17, 0.225), (0.14, 0.235), (0.10, 0.30), (0.085, 0.31), (0.085, 0.35), (0.0, 0.35)], 16)
        for k in range(6):
            turn = (k + 0.5) * math.tau / 6
            nut(part, add(centre, add(mul(axis, 0.232), add(mul(u, 0.152 * math.cos(turn)), mul(v, 0.152 * math.sin(turn))))), axis, 0.012, 0.014)
    # Old grease and lime below the joint of the lid.
    for _ in range(5):
        run(lime, Frame((x + 0.2, 0, z), math.pi / 2), rng.uniform(-0.14, 0.14), y - 0.03, rng.uniform(0.08, 0.18), 0.03, rng, lambda _a, _b: 0.002, (0.7, 0.66, 0.58))


def build_gears(batch, rng):
    """Two cases on the wall. In the upper one the shaft of the wheel meets the upright shaft, and in the
    lower one that meets the axle of the racks. Beside the lower case nothing may be in the way of the leaf,
    so it hangs on arms from above."""
    part, lime = batch.part("Fixed", FRAME), batch.part("Fixed", LIME)
    gear_case(part, lime, SHAFT, ((1.0, 0.0, 0.0), (0.0, -1.0, 0.0)), rng)
    gear_case(part, lime, AXLE, ((0.0, 1.0, 0.0), (0.0, 0.0, 1.0), (0.0, 0.0, -1.0)), rng)
    x, y, _ = SHAFT
    with Rusting(part, 0.9) as here:
        for z in (-0.27, 0.27):
            # Under the upper case: a post on the wall, an arm and a stay.
            box(here, HERE, (0.02, y - 0.42, z), (0.04, 1.0, 0.13), (1, 1, 1), 0.006)
            beam(here, (0.03, y - 0.27, z), (x + 0.20, y - 0.27, z), 0.06, 0.07)
            beam(here, (0.03, y - 0.78, z), (x + 0.12, y - 0.29, z), 0.05, 0.05)
    x, y, _ = AXLE
    with Rusting(part, 0.9) as here:
        for z in (-0.27, 0.27):
            box(here, HERE, (0.02, y + 0.50, z), (0.04, 0.70, 0.13), (1, 1, 1), 0.006)
            beam(here, (0.03, y + 0.21, z), (x + 0.20, y + 0.21, z), 0.06, 0.06)
            beam(here, (0.03, y + 0.76, z), (x + 0.14, y + 0.23, z), 0.05, 0.05)
        # Behind each rack a shoe on the wall, against which its pinion presses it.
        for a in RACKS:
            slab(here, WALL, (a - 0.12, a + 0.12), (y - 0.055, y + 0.26), (-0.02, RACK_BACK - 0.012), (1, 1, 1), 0.01)
    for a in (-0.27, 0.27):
        for b in (SHAFT[1] - 0.86, SHAFT[1] - 0.10, AXLE[1] + 0.40, AXLE[1] + 0.80):
            nut(part, WALL(a, b, 0.04), WALL.z, 0.022, 0.02)


def build_bearer(batch, rng):
    """A riveted girder from wall to wall, on which the shaft lies half way to the wheel."""
    part = batch.part("Fixed", FRAME)
    x, y, z = BEARER_X, SHAFT[1], SHAFT[2]
    low, high = y - 0.34, y - 0.12
    for b in (low, high):
        bar(part, (x, b, -SIDE), (x, b, SIDE), 0.15, 0.018, longest=0.5)
    bar(part, (x, low, 0.0), (x, high, 0.0), 0.02, 2 * SIDE, Z, longest=0.4, level=0.7)
    for side in (-1, 1):
        with Rusting(part) as here:
            box(here, HERE, (x, (low + high) / 2, side * (SIDE - 0.012)), (0.34, 0.38, 0.03), (1, 1, 1), 0.006)
        for dx in (-0.12, 0.12):
            for b in (low - 0.02, high + 0.02):
                nut(part, (x + dx, b, side * (SIDE - 0.027)), (0, 0, -side), 0.022)
        for i in range(12):
            for b in (low + 0.03, high - 0.03):
                dome(part, (x + side * 0.012, b, -2.2 + 0.4 * i), (side, 0, 0), 0.014)
    # The bearing: a block with a cap.
    with Rusting(part, 0.95) as here:
        box(here, HERE, (x, y - 0.06, z), (0.14, 0.11, 0.26), (1, 1, 1), 0.01)
        box(here, HERE, (x, y, z), (0.12, 0.045, 0.32), (1, 1, 1), 0.006)
    iron(part, (x - 0.08, y, z), X, [(0.0, 0.0), (0.082, 0.0), (0.082, 0.16), (0.0, 0.16)], 12)
    for s in (-1, 1):
        nut(part, (x, y + 0.022, z + s * 0.125), Y, 0.02, 0.025)


BEARER_X = 4.3


# The bolt: half of its thickness out of the wall and of its height, and how far it reaches to both sides.
BOLT_THICK, BOLT_HIGH, BOLT_LEFT, BOLT_RIGHT = 0.029, 0.065, 0.50, 0.49
# The posts with the loops in which it slides, and where the iron tongue of the leaf is, seen from the bolt.
LOOPS, TONGUE = (-0.70, -0.32, 0.43), 0.07
WALKWAY_Y = 5.0


def loop(part, a, b, back, front, half=0.05, thick=0.03):
    """A flat iron bent around the bolt: above it, before it and below it."""
    high = BOLT_HIGH + 0.008
    with Rusting(part) as here:
        for s in (-1, 1):
            slab(here, WALL, (a - half, a + half), tuple(sorted((b + s * high, b + s * (high + thick)))), (back, front), (1, 1, 1), 0.003)
        slab(here, WALL, (a - half, a + half), (b - high - thick, b + high + thick), (front - 0.012, front), (1, 1, 1), 0.004)


def build_loops(batch, rng):
    """Posts on the near edge of the walkway. They stand clear of the leaf, which passes behind them."""
    part = batch.part("Fixed", FRAME)
    middle = -BOLT[2]
    back, front = BOLT[0] - BOLT_THICK - 0.004, BOLT[0] + BOLT_THICK + 0.02
    for off in LOOPS:
        a = middle + off
        loop(part, a, BOLT[1], back - 0.012, front)
        with Rusting(part, 0.9) as here:
            slab(here, WALL, (a - 0.05, a + 0.05), (WALKWAY_Y - 0.12, BOLT[1] - BOLT_HIGH - 0.03), (back - 0.006, front), (1, 1, 1), 0.006)
            # A foot on the walkway, and a stay behind which one can put a boot.
            slab(here, WALL, (a - 0.10, a + 0.10), (WALKWAY_Y - 0.002, WALKWAY_Y + 0.016), (0.36, 0.56), (1, 1, 1), 0.003)
            beam(here, WALL(a, WALKWAY_Y + 0.01, 0.53), WALL(a, WALKWAY_Y + 0.42, front - 0.01), 0.04, 0.02)
        for d in (-0.06, 0.06):
            nut(part, WALL(a + d, WALKWAY_Y + 0.016, 0.50), Y, 0.016, 0.016)


def build_bolt(batch, rng):
    """A square bar, beaten broad at the end on which the hammer falls, with a ring to draw it by hand."""
    part, pale = batch.part("Bolt", RUST), batch.part("Bolt", FRAME)
    batch.set_origin("Bolt", BOLT)
    x, y, z = BOLT
    middle = -z
    with Rusting(part, 1.05) as here:
        slab(here, WALL, (middle - BOLT_LEFT, middle + BOLT_RIGHT), (y - BOLT_HIGH, y + BOLT_HIGH), (x - BOLT_THICK, x + BOLT_THICK), (1.0, 0.95, 0.88), 0.008)
        here.add([WALL(middle + a, y + b, x - BOLT_THICK) for a, b in ((BOLT_RIGHT, -BOLT_HIGH), (-BOLT_LEFT, -BOLT_HIGH), (-BOLT_LEFT, BOLT_HIGH), (BOLT_RIGHT, BOLT_HIGH))], [(0, 1, 2, 3)])
        end = middle + BOLT_RIGHT
        slab(here, WALL, (end - 0.015, end + 0.055), (y - BOLT_HIGH - 0.022, y + BOLT_HIGH + 0.022), (x - BOLT_THICK - 0.006, x + BOLT_THICK + 0.014), (1.0, 0.96, 0.9), 0.012)
        ring = [WALL(middle + 0.24 + 0.055 * math.sin(k * math.tau / 10), y - 0.05 + 0.055 * math.cos(k * math.tau / 10), x + BOLT_THICK + 0.014) for k in range(11)]
        tube(here, ring, 0.009, 5, caps=False)
    # Old blows have kept the end bright.
    pale.add([WALL(end + 0.0556, y + b, x + c) for b, c in ((-0.05, 0.028), (-0.05, -0.02), (0.05, -0.02), (0.05, 0.028))], [(0, 1, 2, 3)], (1.0, 0.98, 0.94))


def build_bars(batch, rng):
    """The bars in the opening, behind the leaf: nobody gets into the drain."""
    part = batch.part("Fixed", FRAME)
    out = float(SCENE.blocks["Bars"].center[0])
    a = -HALF + BAR_GAP
    while a < HALF - 0.05:
        lean = rng.uniform(-0.03, 0.03) if rng.random() < 0.3 else 0.0
        with Rusting(part, 0.7) as here:
            tube(here, [WALL(a, 0.0, out), WALL(a + lean, 1.5, out), WALL(a + lean, 2.8, out), WALL(a, OPENING_H, out)], 0.019, 6, caps=False)
        a += BAR_GAP
    for b in (0.95, 2.3, 3.6):
        bar(part, WALL(-HALF, b, out + 0.03), WALL(HALF, b, out + 0.03), 0.022, 0.07, level=0.7)


BAR_GAP = 0.25


def build_fixed(batch, rng):
    build_portal(batch, rng)
    build_guides(batch, rng)
    part = batch.part("Fixed", FRAME)
    for z in BEARINGS:
        bearing_bracket(part, z, 0.03, rng)
    build_gears(batch, rng)
    build_bearer(batch, rng)
    build_loops(batch, rng)
    build_bars(batch, rng)


# --- The leaf -----------------------------------------------------------------------------------------

ROWS = [0.0, 1.12, 2.22, 3.34, LEAF_H]
SEAMS = ([-0.75, 0.62], [-0.42, 0.98], [-0.78, 0.55], [-0.5, 0.9])
SHELVES = (0.10, 0.80, 1.55, 2.26, 4.24)
PLATE = ((0.0, 3.245), (3.14, 1.82))    # the middle and the size of the name plate, between two shelves


def leaf_out(a, b):
    """How far the plates stand out at a place. Every second row lies over its neighbours."""
    row = max(0, sum(b >= r - (0.05 if k % 2 == 0 else -0.05) for k, r in enumerate(ROWS)) - 1)
    row = min(row, 3)
    return LEAF_FRONT - (0.0 if row % 2 == 0 else 0.020) + 0.004 * rough((a, b, 0), 1.6, 4)


def build_leaf(batch, rng):
    rust, wet = batch.part("Leaf", RUST), batch.part("Leaf", WET)

    def is_wet(_a, b):
        """The two lower rows of plates. The seam above them is where the water has stood."""
        return b < ROWS[2]

    def iron_at(b):
        return wet if b < ROWS[2] else rust

    def tone(p):
        b = p[1]
        k = 1.0 - 0.30 * smoothstep(1.0, 0.1, b)
        # Darker below every shelf, where the damp stays.
        for shelf in SHELVES:
            k *= 1.0 - 0.45 * smoothstep(0.24, 0.02, shelf - b) * (b < shelf)
        # And where a corner of the name plate has covered it.
        (pa, pb), (pw, ph) = PLATE
        if -p[2] > pa + pw / 2 - BROKEN[0] and pb - ph / 2 < b < pb - ph / 2 + BROKEN[1]:
            k *= 0.55
        return rusty(p, k, 6.0)

    # The body behind the plates. Its edges are seen from the side.
    with Rusting(rust, 0.55) as here:
        slab(here, WALL, (-LEAF_HALF, LEAF_HALF), (0.0, LEAF_H), (LEAF_BACK, LEAF_FRONT - 0.035), (1, 1, 1), 0.004)
        here.add([WALL(a, b, LEAF_BACK) for a, b in ((LEAF_HALF, 0.0), (-LEAF_HALF, 0.0), (-LEAF_HALF, LEAF_H), (LEAF_HALF, LEAF_H))], [(0, 1, 2, 3)])
    for row, (low, high) in enumerate(zip(ROWS, ROWS[1:])):
        over = 0.05 if row % 2 == 0 else -0.05
        b0, b1 = low - (over if row else 0.0), high + (over if row < 3 else 0.0)
        edges = [-LEAF_HALF + 0.004] + SEAMS[row] + [LEAF_HALF - 0.004]
        for column, (a0, a1) in enumerate(zip(edges, edges[1:])):
            proud = 0.007 if column % 2 else 0.0
            level = (0.80, 1.0, 0.88, 1.06, 0.84, 0.97)[(row * 2 + column * 3 + row // 2) % 6]
            _plate_of_leaf(rust, wet, (a0 - (0.03 if proud else 0), a1 + (0.03 if proud else 0)), (b0, b1), proud, is_wet,
                           lambda p, k=level: shade(tone(p), k))
    _rivets(rust, wet, rng, is_wet)
    # Stiffeners: a flat iron with a shelf. Between the racks and the pinions there is room for the shelf only at the sides.
    for b in SHELVES:
        part = iron_at(b)
        bar(part, WALL(-1.98, b, LEAF_FRONT + 0.006), WALL(1.98, b, LEAF_FRONT + 0.006), 0.014, 0.10, longest=0.22, level=0.70)
        spans = [(-1.98, 1.98)] if b < RACK_LOW - 0.1 else [(-1.98, RACKS[0] - 0.16), (RACKS[0] + 0.16, RACKS[1] - 0.16), (RACKS[1] + 0.16, 1.98)]
        for a0, a1 in spans:
            bar(part, WALL(a0, b + 0.045, LEAF_FRONT + 0.025), WALL(a1, b + 0.045, LEAF_FRONT + 0.025), 0.05, 0.016, longest=0.22, level=1.1)
        for i in range(20):
            a = -1.9 + 0.2 * i
            if min(abs(a - r) for r in RACKS) > 0.1 or b < RACK_LOW:
                dome(part, WALL(a, b - 0.010, LEAF_FRONT + 0.013), WALL.z, 0.024)
    for a in RACKS:
        _rack(batch.part("Leaf", RUST), a, rng)
        # The strap that goes on below the rack.
        for part, low, high in ((wet, 0.02, ROWS[2]), (rust, ROWS[2], RACK_LOW + 0.1)):
            bar(part, WALL(a, low, LEAF_FRONT + 0.012), WALL(a, high, LEAF_FRONT + 0.012), 0.15, 0.018, WALL.z, 0.2)
        for i in range(22):
            for s in (-0.045, 0.045):
                dome(iron_at(0.2 + 0.18 * i), WALL(a + s, 0.2 + 0.18 * i, LEAF_FRONT + 0.021), WALL.z, 0.017)
    _tongue(rust, rng)
    name_plate(batch, rng)
    _what_runs_down(batch, rng)


def _tongue(part, rng):
    """A strong flat iron that goes up from the leaf, with the loop through which the bolt holds it down."""
    a, top = -BOLT[2] + TONGUE, BOLT[1] + BOLT_HIGH + 0.10
    back, front = 0.205, 0.255
    with Rusting(part, 0.95) as here:
        slab(here, WALL, (a - 0.15, a + 0.15), (4.17, top), (back, front), (1, 1, 1), 0.01)
        here.add([WALL(p, q, back) for p, q in ((a + 0.15, LEAF_H), (a - 0.15, LEAF_H), (a - 0.15, top), (a + 0.15, top))], [(0, 1, 2, 3)])
    loop(part, a, BOLT[1], front - 0.004, BOLT[0] + BOLT_THICK + 0.016, 0.085, 0.034)
    for b in (4.225, 4.35, BOLT[1] - 0.18, BOLT[1] - 0.34):
        for s in (-0.09, 0.09):
            nut(part, WALL(a + s, b, front), WALL.z, 0.022, 0.018)


def _plate_of_leaf(rust, wet, across, up, proud, is_wet, tone):
    """A plate of the leaf without what the plate with the name hides."""
    (a0, a1), (b0, b1) = across, up
    na, nb = max(2, round((a1 - a0) / 0.125)), max(2, round((b1 - b0) / 0.125))

    def point(i, j):
        a, b = lerp(a0, a1, i / na), lerp(b0, b1, j / nb)
        # All places of a plate belong to its own row.
        inside = min(max(b, b0 + 0.11), b1 - 0.11)
        return WALL(a, b, leaf_out(a, inside) + proud)
    grid = [[point(i, j) for i in range(na + 1)] for j in range(nb + 1)]
    for part, wanted in ((rust, False), (wet, True)):
        index, points, faces = {}, [], []

        def number(i, j):
            if (i, j) not in index:
                index[i, j] = len(points)
                points.append(grid[j][i])
            return index[i, j]
        for j in range(nb):
            for i in range(na):
                a, b = lerp(a0, a1, (i + 0.5) / na), lerp(b0, b1, (j + 0.5) / nb)
                if is_wet(a, b) == wanted and not (abs(a) < PLATE[1][0] / 2 - 0.5 and abs(b - PLATE[0][1]) < PLATE[1][1] / 2 - 0.15):
                    faces.append((number(i, j), number(i + 1, j), number(i + 1, j + 1), number(i, j + 1)))
        if faces:
            part.add(points, faces, [tone(p) for p in points], True)
    # The thickness of the plate at its edges.
    border = [grid[0][i] for i in range(na)] + [grid[j][na] for j in range(nb)] + [grid[nb][na - i] for i in range(na)] + [grid[nb - j][0] for j in range(nb)]
    n = len(border)
    low = [add(p, mul(WALL.z, -0.022)) for p in border]
    rust.add(low + border, [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], (0.36, 0.30, 0.27))


def _rivets(rust, wet, rng, is_wet):
    """Two rows along every seam and one along the edges. Some are lost."""
    places = []
    for low in ROWS[1:-1]:
        places += [(-1.98 + 0.13 * i + (0.065 if d > 0 else 0.0), low + d) for i in range(31) for d in (-0.034, 0.034)]
    for row, (low, high) in enumerate(zip(ROWS, ROWS[1:])):
        for seam in SEAMS[row]:
            places += [(seam + d, low + 0.15 + 0.13 * i) for i in range(int((high - low - 0.25) / 0.13) + 1) for d in (-0.036, 0.036)]
    for side in (-1, 1):
        places += [(side * 2.04, 0.07 + 0.13 * i) for i in range(33)]
    (pa, pb), (pw, ph) = PLATE
    for a, b in places:
        behind = abs(a - pa) < pw / 2 + 0.02 and abs(b - pb) < ph / 2 + 0.02
        if behind or min(abs(a - r) for r in RACKS) < 0.10 or b > 4.05 and abs(a + BOLT[2] - TONGUE) < 0.17:
            continue
        if min(abs(b - s) for s in SHELVES) < 0.075:
            continue
        part = wet if is_wet(a, b) else rust
        a, b = a + rng.uniform(-0.004, 0.004), b + rng.uniform(-0.004, 0.004)
        out = leaf_out(a, b)
        if rng.random() < 0.035:
            hole = [WALL(a + 0.018 * math.cos(k * math.tau / 7), b + 0.018 * math.sin(k * math.tau / 7), out + 0.0045) for k in range(7)]
            part.add(hole, [tuple(range(7))], (0.06, 0.05, 0.05))
        else:
            dome(part, WALL(a, b, out + 0.001), WALL.z, 0.026 * rng.uniform(0.92, 1.06), rng.uniform(0.85, 1.15))


def _rack(part, a, rng):
    """A toothed bar. In the leaf at rest one of its gaps stands before the middle of the pinion."""
    root, tip = CONTACT - MODULE * 1.1, CONTACT + MODULE * 0.85
    bar(part, WALL(a, RACK_LOW, (RACK_BACK + root) / 2 - 0.006), WALL(a, RACK_TOP, (RACK_BACK + root) / 2 - 0.006), 0.17, root - RACK_BACK + 0.012, WALL.z, 0.25, 0.75)
    first = math.ceil((RACK_LOW + 0.05 - AXLE[1]) / PITCH - 0.5)
    k = first
    while AXLE[1] + (k + 0.5) * PITCH < RACK_TOP - 0.03:
        b = AXLE[1] + (k + 0.5) * PITCH
        rows = [(root, 0.30 * PITCH), (tip, 0.14 * PITCH)]
        half = 0.078
        points = [WALL(a + x, b + s * h, out) for out, h in rows for x in (-half, half) for s in (-1, 1)]
        faces = [(4, 6, 7, 5), (1, 5, 7, 3), (0, 2, 6, 4), (0, 4, 5, 1), (2, 3, 7, 6)]
        light = tint(rng, (1.0, 0.92, 0.82), 0.08)
        part.add(points, faces, [shade(light, 0.42)] * 4 + [light] * 4)
        k += 1
    for b in (RACK_LOW + 0.06, LEAF_H - 0.06):
        for s in (-1, 1):
            with Rusting(part) as here:
                slab(here, WALL, tuple(sorted((a + s * 0.08, a + s * 0.15))), (b - 0.05, b + 0.05), (LEAF_FRONT - 0.01, LEAF_FRONT + 0.022), (1, 1, 1), 0.006)
            nut(part, WALL(a + s * 0.118, b, LEAF_FRONT + 0.022), WALL.z, 0.018)


def _what_runs_down(batch, rng):
    lime, slime, rust, ochre = (batch.part("Leaf", slot) for slot in (LIME, SLIME, RUST, OCHRE))

    def free(a, b, long):
        (pa, pb), (pw, ph) = PLATE
        if abs(a - pa) < pw / 2 + 0.04 and b > pb - ph / 2 and b - long < pb + ph / 2:
            return False
        return b < RACK_LOW or min(*(abs(a - r) for r in RACKS), abs(a + BOLT[2] - TONGUE)) > 0.19
    # Out of the seams the lime comes in many places close together.
    done = 0
    while done < 9:
        a, b = rng.uniform(-1.95, 1.95), rng.choice([4.20, 4.20, 1.50, 1.07])
        wide = rng.uniform(0.10, 0.40)
        if not free(a, b, 0.5):
            continue
        colour = tint(rng, (0.52, 0.44, 0.32), 0.12)
        for _ in range(rng.randint(3, 8)):
            run(lime, WALL, a + rng.uniform(-0.5, 0.5) * wide, b, rng.uniform(0.05, 0.6) ** 1.3, rng.uniform(0.008, 0.026), rng, lambda p, q: leaf_out(p, q) + 0.005, shade(colour, rng.uniform(0.6, 1.0)))
        done += 1
    # Rust from the plate with the name, over the two lower rows of plates.
    (pa, _), (pw, _) = PLATE
    for _ in range(30):
        a, b = pa + rng.uniform(-0.5, 0.5) * pw, rng.choice((2.205, 2.205, 1.50))
        run(ochre, WALL, a, b, rng.uniform(0.15, 0.85), rng.uniform(0.010, 0.034), rng, lambda p, q: leaf_out(p, q) + 0.009, tint(rng, (0.54, 0.52, 0.50), 0.3))
    # Weed at the foot, and threads of slime from the shelves that lie below the line of the water.
    for shelf, count, longest in ((0.86, 62, 0.62), (0.16, 40, 0.15), (1.61, 44, 0.42), (0.52, 34, 0.34)):
        for _ in range(count):
            a = rng.uniform(-1.98, 1.98)
            out = LEAF_FRONT + (0.052 if shelf != 0.52 else 0.004)
            thread(slime, WALL(a, shelf, out), min(shelf - 0.01, rng.uniform(0.25, 1.0) * longest), rng, rng.uniform(0.004, 0.009))
    for _ in range(110):
        a, b = rng.uniform(-1.9, 1.9), rng.uniform(1.0, 4.3)
        if free(a, b, 0.05):
            chip(rust, WALL, a, b, leaf_out(a, b) + 0.003, rng.uniform(0.015, 0.045), rng)


# --- The drive ----------------------------------------------------------------------------------------

def build_pinions(batch, rng):
    part = batch.part("Pinions", RUST)
    batch.set_origin("Pinions", AXLE)
    x, y, _ = AXLE
    round_bar(part, (x, y, -SIDE + 0.03), (x, y, SIDE - 0.03), 0.045, 10)
    for a in RACKS:
        with Rusting(part) as here:
            moved(here, lambda p: gear(p, TEETH, PINION_R, 0.19, (1.0, 0.94, 0.86)), about_z((x, y, -a)))
        for s in (-1, 1):
            iron(part, (x, y, -a + s * 0.12), (0, 0, s), [(0.075, 0.0), (0.075, 0.05), (0.0, 0.05)], 10)
    for z in BEARINGS:
        s = -1 if z > 0 else 1
        iron(part, (x, y, z + s * 0.085), (0, 0, s), [(0.066, 0.0), (0.066, 0.035), (0.0, 0.035)], 10)


def coupling(part, centre, axis):
    """Two flanges with nuts, where one shaft goes on in the next."""
    u, v, _ = basis(axis)
    for s in (-1, 1):
        iron(part, centre, mul(axis, s), [(0.125, 0.004), (0.125, 0.032), (0.070, 0.036), (0.070, 0.12), (0.045, 0.125)], 14)
        for k in range(6):
            t = k * math.tau / 6
            nut(part, add(add(centre, mul(axis, s * 0.032)), add(mul(u, 0.098 * math.cos(t)), mul(v, 0.098 * math.sin(t)))), mul(axis, s), 0.014, 0.018)


def build_upright(batch, rng):
    """The upright shaft between the two gear cases."""
    part = batch.part("Upright", RUST)
    batch.set_origin("Upright", UPRIGHT)
    x, y, z = UPRIGHT
    round_bar(part, (x, y + 0.28, z), (x, SHAFT[1] - 0.28, z), 0.045, 10, 0.3)
    coupling(part, (x, (y + SHAFT[1]) / 2, z), Y)


def build_shaft(batch, rng):
    """High over the water to the wheel. The couplings and the crust on it show that it turns."""
    part = batch.part("Shaft", RUST)
    batch.set_origin("Shaft", SHAFT)
    x0, y, z = SHAFT
    # In the coordinates of the scene the hub is on this axis.
    end = WHEEL[0] + HUB[2] - 0.06
    round_bar(part, (x0 + 0.3, y, z), (end, y, z), 0.045, 10, 0.45)
    x = x0 + 1.9
    while x < end - 1.2:
        coupling(part, (x, y, z), X)
        x += 3.0
    for _ in range(90):
        turn, x = rng.uniform(0, math.tau), rng.uniform(x0 + 0.6, end - 0.5)
        up, side = math.cos(turn), math.sin(turn)
        radius, size = 0.045, rng.uniform(0.012, 0.035)
        points = []
        for k in range(5):
            t = k * math.tau / 5
            along, around = size * 1.6 * math.cos(t), size * 0.7 * math.sin(t)
            lift = radius + 0.002 + max(0.0, along) * 0.35
            c = turn + around / radius
            points.append((x + along, y + lift * math.cos(c), z + lift * math.sin(c)))
        part.add(points, [(4, 3, 2, 1, 0)], rng.choice([(1.0, 0.95, 0.85), (0.5, 0.42, 0.38)]))


# --- The wheel and its column ----------------------------------------------------------------------------

RIM_IN, RIM_OUT, RIM_HALF, GRIPS_R = 0.595, 0.665, 0.032, 0.80
# Four spokes that stand like an X, so that both plates of the sluice are seen between them.
SPOKES, GRIPS, BENT = 4, 12, 2


def spoke_line(k, steps=14):
    """The middle line of a spoke in the plane of the wheel: bent like an S. One has been bent by force."""
    base = math.pi / 2 + (k + 0.5) * math.tau / SPOKES
    points = []
    for i in range(steps + 1):
        t = i / steps
        r = lerp(0.07, RIM_IN + 0.01, t)
        turn = base + 0.20 * math.sin(math.tau * t) * (1.15 - 0.4 * t)
        z = 0.0
        if k == BENT:
            turn += 0.16 * math.sin(math.pi * t) ** 2
            z = 0.075 * math.sin(math.pi * t) ** 2
        points.append((r * math.cos(turn), r * math.sin(turn), z))
    return points


def build_wheel(batch, rng):
    part, lime = batch.part("Wheel", RUST), batch.part("Wheel", LIME)
    # The rim, square in section and eaten away here and there.
    n = 48
    with Rusting(part, 1.0, 9.0) as here:
        rings = []
        for i in range(n):
            t = i * math.tau / n
            worn = 0.006 * rough((math.cos(t), math.sin(t), 0), 3.0, 2)
            inner, outer, half = RIM_IN - worn, RIM_OUT + 1.4 * worn, RIM_HALF + 0.7 * worn
            rings.append([(r * math.cos(t), r * math.sin(t), z) for r, z in ((outer, -half), (outer, half), (inner, half), (inner, -half))])
        for side in range(4):
            points = [ring[k] for ring in rings for k in (side, (side + 1) % 4)]
            here.add(points, [(2 * i, 2 * ((i + 1) % n), 2 * ((i + 1) % n) + 1, 2 * i + 1) for i in range(n)])
        # Flat spokes on edge.
        for k in range(SPOKES):
            line = spoke_line(k)
            wide = [lerp(0.050, 0.036, abs(2 * i / (len(line) - 1) - 1) ** 0.5) + 0.006 for i in range(len(line))]
            _flat_bar(here, line, wide, 0.030)
            for s in (-0.022, 0.022):
                t = math.atan2(line[-1][1], line[-1][0])
                dome(here, ((RIM_IN + 0.035) * math.cos(t) - s * math.sin(t), (RIM_IN + 0.035) * math.sin(t) + s * math.cos(t), RIM_HALF + 0.002), Z, 0.012)
    # The grips: turned iron, some of them with what is left of the wood. Two have broken off.
    wood = batch.part("Wheel", "wood_dark")
    for k in range(GRIPS):
        t = math.pi / 2 + k * math.tau / GRIPS
        out = (math.cos(t), math.sin(t), 0.0)
        root = mul(out, RIM_OUT - 0.004)
        long = GRIPS_R - RIM_OUT
        if k in (3, 8):
            iron(part, root, out, [(0.022, 0.0), (0.020, 0.018), (0.009, 0.03), (0.0, 0.026)], 8, 0.8)
        else:
            iron(part, root, out, [(0.026, 0.0), (0.026, 0.012), (0.013, 0.02), (0.015, 0.05), (0.021, 0.085), (0.020, 0.115), (0.012, long), (0.0, long + 0.002)], 8)
            if k in (1, 5, 6, 10):
                for j in range(4):
                    a = j * math.tau / 5 + k
                    u, v, _ = basis(out)
                    away = add(mul(u, 0.021 * math.cos(a)), mul(v, 0.021 * math.sin(a)))
                    beam(wood, add(add(root, mul(out, 0.028)), away), add(add(root, mul(out, rng.uniform(0.07, 0.11))), away), 0.020, 0.010, tint(rng, (0.62, 0.52, 0.42), 0.2), 0.0, away)
    # The hub, with a square end of the shaft and its nut.
    iron(part, (0, 0, -0.075), Z, [(0.0, 0.0), (0.085, 0.0), (0.092, 0.012), (0.092, 0.05), (0.115, 0.055), (0.115, 0.095), (0.092, 0.10), (0.080, 0.145), (0.0, 0.145)], 16)
    iron(part, (0, 0, 0.07), Z, [(0.048, 0.0), (0.044, 0.05), (0.0, 0.052)], 6, 0.85)
    iron(part, (0, 0, 0.12), Z, [(0.022, 0.0), (0.020, 0.03), (0.0, 0.032)], 8, 0.85)
    # Crust, and lime that has run down over the wheel as it stands.
    for _ in range(80):
        t, r = rng.uniform(0, math.tau), rng.uniform(RIM_IN + 0.012, RIM_OUT - 0.012)
        chip(part, HERE, r * math.cos(t), r * math.sin(t), RIM_HALF + 0.001, rng.uniform(0.008, 0.022), rng)
    for _ in range(8):
        t, r = rng.uniform(0, math.tau), (RIM_IN + RIM_OUT) / 2
        crust(lime, HERE, r * math.cos(t), r * math.sin(t), rng.uniform(0.03, 0.06), rng.uniform(0.03, 0.06), rng, lambda _a, _b: RIM_HALF + 0.002, tint(rng, (0.34, 0.27, 0.18), 0.15))
    # A cobweb between two spokes.
    left, right = spoke_line(0), spoke_line(1)
    corners = [left[3], left[7], left[11], left[14], mul(add(left[14], right[14]), 0.53), right[14], right[11], right[7], right[3]]
    web(lime, [add(c, (0, 0, 0.004)) for c in corners], rng)


def _flat_bar(part, line, wide, thick):
    """A bar of rectangular section along a line that lies nearly in the plane of the wheel."""
    rows = []
    for i, p in enumerate(line):
        q, r = line[max(i - 1, 0)], line[min(i + 1, len(line) - 1)]
        long = math.hypot(r[0] - q[0], r[1] - q[1])
        nx, ny = -(r[1] - q[1]) / long, (r[0] - q[0]) / long
        h, t = wide[i] / 2, thick / 2
        rows.append([(p[0] + s * nx * h, p[1] + s * ny * h, p[2] + o * t) for s, o in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    for side in range(4):
        points = [row[k] for row in rows for k in (side, (side + 1) % 4)]
        part.add(points, [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(len(rows) - 1)], (1, 1, 1))


def build_stand(batch, rng):
    """Two fluted posts with a girder between them, which carries the end of the shaft. Below it the view
    of the sluice stays free for whoever stands at the wheel."""
    part, lime = batch.part("Stand", RUST), batch.part("Stand", LIME)
    y = HUB[1]
    flutes = 12
    count = 2 * flutes
    for path in ("Wheel/StandLeft", "Wheel/StandRight"):
        x = float((SCENE.nodes["Wheel"][0].T @ (SCENE.nodes[path][1] - SCENE.nodes["Wheel"][1]))[0])
        foot = (x, 0.0, 0.0)
        iron(part, foot, Y, [(0.0, 0.0), (0.17, 0.0), (0.17, 0.025), (0.155, 0.04), (0.115, 0.05), (0.10, 0.09), (0.085, 0.10), (0.085, 0.13), (0.07, 0.15)], 14, 0.9)
        for k in range(6):
            t = (k + 0.5) * math.tau / 6
            nut(part, (x + 0.137 * math.cos(t), 0.040, 0.137 * math.sin(t)), Y, 0.018, 0.02)
        profile = [(0.066, 0.14), (0.060, 0.35), (0.055, 0.75), (0.052, 1.12)]
        with Rusting(part) as here:
            points = []
            for r, b in profile:
                points += [(x + r * (1.0 if j % 2 else 0.84) * math.cos(j * math.pi / flutes), b, r * (1.0 if j % 2 else 0.84) * math.sin(j * math.pi / flutes)) for j in range(count)]
            faces = [tuple(reversed(f)) for i in range(len(profile) - 1) for f in ring_faces(i * count, (i + 1) * count, count)]
            here.add(points, faces, [(1, 1, 1) if j % 2 else (0.55, 0.52, 0.50) for _ in profile for j in range(count)])
        iron(part, foot, Y, [(0.05, 1.10), (0.075, 1.12), (0.075, 1.15), (0.062, 1.16), (0.062, 1.46), (0.075, 1.47), (0.075, 1.50), (0.045, 1.52), (0.032, 1.55), (0.052, 1.60), (0.035, 1.645), (0.0, 1.655)], 14)
        # A bent stay from the post to the girder.
        side = -1 if x > 0 else 1
        curve = [(x + side * (0.05 + 0.30 * math.sin(t * math.pi / 2)), 0.94 + 0.34 * (1 - math.cos(t * math.pi / 2)), 0.0) for t in (0.0, 0.25, 0.5, 0.75, 1.0)]
        with Rusting(part) as here:
            tube(here, curve, 0.016, 6)
        for _ in range(16):
            t, b = rng.uniform(0, math.tau), rng.uniform(0.2, 1.05)
            chip(part, Frame((x + 0.058 * math.sin(t), 0, 0.058 * math.cos(t)), t), 0.0, b, -0.003, rng.uniform(0.008, 0.018), rng)
        for _ in range(7):
            t, b = rng.uniform(0, math.tau), rng.choice([1.46, 1.10, 0.95])
            at = 0.0635 if b == 1.46 else 0.058
            run(lime, Frame((x, 0, 0), t), 0.0, b, rng.uniform(0.08, 0.26), rng.uniform(0.007, 0.013), rng, lambda _a, _b, at=at: at, tint(rng, (0.62, 0.54, 0.42), 0.1))
    # The girder, and the bearing in its middle.
    reach = 0.99
    bar(part, (-reach, y + 0.055, 0.0), (reach, y + 0.055, 0.0), 0.10, 0.016, longest=0.25)
    bar(part, (-reach, y - 0.055, 0.0), (reach, y - 0.055, 0.0), 0.10, 0.016, longest=0.25)
    bar(part, (-reach, y, 0.0), (reach, y, 0.0), 0.016, 0.10, longest=0.25, level=0.8)
    for i in range(9):
        for s in (-1, 1):
            dome(part, (-0.8 + 0.2 * i, y, s * 0.008), (0, 0, s), 0.012)
    iron(part, (0, y, -0.17), Z, [(0.0, 0.0), (0.070, 0.0), (0.085, 0.012), (0.085, 0.05), (0.105, 0.06), (0.105, 0.28), (0.085, 0.29), (0.075, 0.35), (0.0, 0.35)], 16, 0.95)
    for k in range(6):
        t = k * math.tau / 6
        nut(part, (0.095 * math.cos(t), y + 0.095 * math.sin(t), 0.11), Z, 0.010, 0.014)
    # A cobweb between a post and the girder.
    x = 1.0
    web(lime, [(x - 0.03, 1.28, -0.03), (x - 0.18, 1.28, -0.03), (x - 0.34, 1.27, -0.02), (x - 0.24, 1.10, 0.0), (x - 0.10, 0.97, 0.0), (x - 0.05, 1.08, 0.0)], rng, 5)


# --- The drain ---------------------------------------------------------------------------------------------

DRAIN_FROM, EDGE, DRAIN_TO, FALLS, PIT_Y = 0.5, 1.95, 4.0, 0.8, -3.4


def build_drain(batch, rng):
    """Behind the wall. Its floor falls away as the water in OverflowWater does, and ends at a pit. The
    light ends there as well."""
    bricks, stones = batch.part("Drain", "brick_wall"), batch.part("Drain", STONE)

    def lit(p, level=1.0):
        k = level * 0.8 * smoothstep(DRAIN_TO - 0.3, 0.3, -p[0]) * (0.85 + 0.25 * rough(p, 1.1, 3))
        return k, k * 0.98, k * 0.88

    def sheet(part, rows, level=1.0):
        w = len(rows[0])
        points = [p for row in rows for p in row]
        part.add(points, [(r * w + c, r * w + c + 1, (r + 1) * w + c + 1, (r + 1) * w + c) for r in range(len(rows) - 1) for c in range(w - 1)],
                 [lit(p, level) for p in points], True)
    deep = [DRAIN_FROM - 0.02, 0.9, 1.4, EDGE, 2.4, 2.9, 3.4, DRAIN_TO]
    ups = [PIT_Y, -1.2, 0.0, 1.0, 2.0, 3.2, OPENING_H]
    sheet(bricks, [[WALL(-HALF, b, -d) for d in deep] for b in ups])
    sheet(bricks, [[WALL(HALF, b, -d) for d in reversed(deep)] for b in ups])
    acrosses = [-HALF + 2 * HALF * i / 6 for i in range(7)]
    sheet(bricks, [[WALL(a, OPENING_H, -d) for a in acrosses] for d in reversed(deep)])
    floor = [(d, -0.06 - FALLS * (d - DRAIN_FROM)) for d in (DRAIN_FROM - 0.05, 0.8, 1.2, 1.6, EDGE)]
    sheet(stones, [[WALL(a, b, -d) for a in acrosses] for d, b in floor], 0.7)
    sheet(bricks, [[WALL(a, b, -EDGE) for a in reversed(acrosses)] for b in (PIT_Y, floor[-1][1])])
    batch.part("Drain", "darkness").add([WALL(a, b, -DRAIN_TO + 0.01) for a, b in ((-HALF, PIT_Y), (HALF, PIT_Y), (HALF, OPENING_H), (-HALF, OPENING_H))], [(0, 1, 2, 3)])
    batch.part("Drain", "darkness").add([WALL(a, PIT_Y, -d) for a, d in ((-HALF, EDGE), (HALF, EDGE), (HALF, DRAIN_TO), (-HALF, DRAIN_TO))], [(0, 1, 2, 3)])


def build():
    batch = Batch()
    for make, seed in ((build_fixed, 1889), (build_leaf, 1890), (build_pinions, 1891), (build_shaft, 1892), (build_wheel, 1893),
                       (build_stand, 1894), (build_drain, 1895), (build_upright, 1896), (build_bolt, 1897)):
        make(batch, random.Random(seed))
    batch.build()
    triangles = batch.triangles()
    for name, count in triangles.items():
        print(f"[poltva] {name}: {count} triangles")
    print(f"[poltva] old_sluice.glb: {sum(triangles.values())} triangles in {len(triangles)} objects")
    common.export("old_sluice.glb")


common.run(build)
