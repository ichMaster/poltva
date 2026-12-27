"""Things that several rooms of the old waterworks have: rusty iron, pipes, hand wheels, letters on a wall,
moss, silt, bones, prints of boots. Each function adds to a geo.Part."""

import math

from props import geo
from props.geo import Frame, add, cross, dot, lathe, lerp, mix, mul, norm, shade, smoothstep, sub, tint, tube
from props.marks import GLYPHS, WIDTH
from sluice.shapes import basis, ring_faces, rough, turned as cast
from sluice_hall import masonry
from sluice_hall.masonry import dyed, noise, patch, steps, turned

X, Y, Z = (1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (0.0, 0.0, 1.0)

# Letters that the wall of marks in the station does not need.
LETTERS = dict(GLYPHS)
LETTERS.update({
    "Б": [[(0.48, 1), (0.05, 1), (0.05, 0), (0.42, 0.04), (0.48, 0.3), (0.38, 0.54), (0.06, 0.55)]],
    "Г": [[(0.05, 0), (0.05, 1), (0.48, 0.98)]],
    "Ж": [[(0.3, 0), (0.3, 1)], [(0.02, 1), (0.3, 0.5), (0.02, 0)], [(0.6, 1), (0.3, 0.5), (0.6, 0)]],
    "Х": GLYPHS["X"],
    "Ц": [[(0.04, 1), (0.04, 0.05), (0.5, 0.05), (0.54, -0.14)], [(0.46, 1), (0.46, 0.06)]],
    "A": GLYPHS["А"], "B": GLYPHS["В"], "E": GLYPHS["Е"], "K": GLYPHS["К"], "M": GLYPHS["М"], "H": GLYPHS["Н"], "O": GLYPHS["О"],
    "P": GLYPHS["Р"], "C": GLYPHS["С"], "T": GLYPHS["Т"],
    "D": [[(0.05, 0), (0.05, 1), (0.36, 0.9), (0.52, 0.55), (0.4, 0.12), (0.05, 0)]],
    "F": [[(0.05, 0), (0.05, 1), (0.48, 0.98)], [(0.06, 0.52), (0.4, 0.54)]],
    "G": [[(0.5, 0.86), (0.28, 1), (0.05, 0.75), (0.04, 0.28), (0.26, 0), (0.5, 0.12), (0.5, 0.45), (0.3, 0.45)]],
    "J": [[(0.44, 1), (0.44, 0.2), (0.24, 0), (0.04, 0.16)]],
    "L": [[(0.05, 1), (0.05, 0), (0.46, 0.02)]],
    "N": [[(0.04, 0), (0.04, 1), (0.5, 0), (0.5, 1)]],
    "R": [[(0.05, 0), (0.05, 1), (0.4, 0.95), (0.44, 0.65), (0.06, 0.48)], [(0.2, 0.5), (0.5, 0)]],
    "S": [[(0.48, 0.88), (0.26, 1), (0.06, 0.8), (0.26, 0.53), (0.48, 0.26), (0.28, 0), (0.03, 0.12)]],
    "U": [[(0.04, 1), (0.05, 0.2), (0.27, 0), (0.48, 0.2), (0.5, 1)]],
    "W": [[(0, 1), (0.16, 0), (0.33, 0.7), (0.5, 0), (0.66, 1)]],
    "Z": [[(0.04, 1), (0.5, 1), (0.03, 0), (0.52, 0.02)]],
    "†": [[(0.25, 0), (0.25, 1)], [(0.05, 0.7), (0.45, 0.72)]],
    "-": [[(0.08, 0.5), (0.4, 0.51)]],
})
BREADTH = dict(WIDTH, W=0.86, L=0.62)



# --- Bodies with few triangles -------------------------------------------------------------------

# A broken edge that is narrower than this cannot be seen in the light of a lamp in the hand, and it costs more
# than half of the triangles of a stone or a board. Such bodies get sharp edges.
SEEN_EDGE = 0.009
_dressed = masonry.stone


def stone(part, place, a, b, c, colour=1.0, chamfer=0.012, behind=False):
    """As masonry.stone."""
    if chamfer >= SEEN_EDGE:
        _dressed(part, place, a, b, c, colour, chamfer, behind)
        return
    points = [place(p, q, r) for r in c for p, q in ((a[0], b[0]), (a[1], b[0]), (a[1], b[1]), (a[0], b[1]))]
    faces = [(4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)] + ([(0, 1, 2, 3)] if behind else [])
    middle = mul(add(points[0], points[6]), 0.5)
    whole = dyed([mul(add(points[4], points[6]), 0.5)], colour)[0]
    part.add(points, turned(points, faces, lambda p: sub(p, middle)), [shade(whole, 0.6)] * 4 + [whole] * 4)


class SharpEdges:
    """with SharpEdges(): the arches, stones and bricks that masonry.py makes get few triangles as well."""

    def __enter__(self):
        self.kept = masonry.stone
        plain = stone

        def either(part, place, a, b, c, colour=1.0, chamfer=0.012, behind=False):
            (self.kept if chamfer >= SEEN_EDGE else plain)(part, place, a, b, c, colour, chamfer, behind)
        masonry.stone = either

    def __exit__(self, *_):
        masonry.stone = self.kept


def box(part, frame, center, size, colour=geo.WHITE, chamfer=0.0, yaw=0.0, roll=0.0, hide=()):
    """As geo.box."""
    geo.box(part, frame, center, size, colour, chamfer if chamfer >= SEEN_EDGE else 0.0, yaw, roll, hide)


def beam(part, a, b, width, height, colour=geo.WHITE, chamfer=0.0, up=(0.0, 1.0, 0.0), ends=True):
    """As geo.beam."""
    geo.beam(part, a, b, width, height, colour, chamfer if chamfer >= SEEN_EDGE else 0.0, up, ends)


# --- Iron --------------------------------------------------------------------------------

def rust_tint(p, seed=0.0):
    """Orange where the rust has flaked off, dark where it still sits."""
    dark = smoothstep(-0.15, 0.45, rough(p, 2.3, seed) + 0.45 * rough(p, 7.0, seed + 3))
    return shade(mix((1.0, 0.95, 0.86), (0.50, 0.44, 0.42), dark), 1.0 + 0.12 * rough(p, 13.0, seed))


class Rusting:
    """with Rusting(part) as here: what is added inside gets the uneven tint of rust over its own."""

    def __init__(self, part, level=1.0, seed=0.0):
        self.part, self.level, self.seed = part, level, seed

    def __enter__(self):
        self.start = len(self.part.vertices)
        return self.part

    def __exit__(self, *_):
        for i in range(self.start, len(self.part.vertices)):
            rusty = shade(rust_tint(self.part.vertices[i], self.seed), self.level)
            self.part.colours[i] = tuple(min(1.0, a * b) for a, b in zip(self.part.colours[i], rusty))


def rivet(part, at, out, size=0.014, tone=(0.8, 0.7, 0.62)):
    """The head of a rivet or a nail: a pyramid of four faces."""
    side = norm(cross(out, (0.31, 0.2, 0.93)))
    up = cross(side, out)
    ring = [add(at, add(mul(side, size * math.cos(t)), mul(up, size * math.sin(t)))) for t in (0, math.pi / 2, math.pi, 1.5 * math.pi)]
    points = ring + [add(at, mul(out, size * 0.6))]
    part.add(points, turned(points, [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], out), tone, True)


def flange(part, at, axis, radius, wide=0.05, sides=12, bolts=0, tone=(0.9, 0.86, 0.82)):
    """A ring around a pipe where two lengths of it meet, with bolts on the side toward the axis."""
    cast(part, add(at, mul(norm(axis), -wide / 2)), axis, [(radius * 0.7, 0.0), (radius, 0.0), (radius, wide), (radius * 0.7, wide)], sides, tone)
    if bolts:
        u, v, w = basis(axis)
        for k in range(bolts):
            t = math.tau * (k + 0.5) / bolts
            place = add(at, add(mul(w, wide / 2), add(mul(u, radius * 0.85 * math.cos(t)), mul(v, radius * 0.85 * math.sin(t)))))
            cast(part, place, axis, [(radius * 0.09, 0.0), (radius * 0.09, 0.016), (0.0, 0.018)], 5, shade(tone, 0.85))


def bent(points, radius, count=4):
    """A way with round corners."""
    result = [points[0]]
    for a, b, c in zip(points, points[1:], points[2:]):
        before, after = norm(sub(a, b)), norm(sub(c, b))
        reach = min(radius, 0.45 * math.dist(a, b), 0.45 * math.dist(b, c))
        p, q = add(b, mul(before, reach)), add(b, mul(after, reach))
        for i in range(count + 1):
            t = i / count
            result.append(tuple((1 - t) ** 2 * m + 2 * t * (1 - t) * n + t * t * o for m, n, o in zip(p, b, q)))
    return result + [points[-1]]


def pipe(part, points, radius, sides=10, level=1.0, turn=None, joints=(), caps=False):
    """A rusty pipe with round bends. joints are shares of the way at which a flange sits."""
    way = bent(points, turn or radius * 2.4, 3) if len(points) > 2 else list(points)
    dense = [way[0]]
    for a, b in zip(way, way[1:]):
        dense += [tuple(lerp(m, n, t) for m, n in zip(a, b)) for t in steps(0, 1, 1.5 / max(math.dist(a, b), 1e-6))[1:]]
    with Rusting(part, level) as here:
        tube(here, dense, radius, sides, (0.95, 0.92, 0.88), caps)
        lengths = [0.0]
        for a, b in zip(dense, dense[1:]):
            lengths.append(lengths[-1] + math.dist(a, b))
        for share in joints:
            goal = share * lengths[-1]
            k = next(i for i in range(1, len(lengths)) if lengths[i] >= goal - 1e-6)
            t = (goal - lengths[k - 1]) / max(lengths[k] - lengths[k - 1], 1e-6)
            flange(here, tuple(lerp(m, n, t) for m, n in zip(dense[k - 1], dense[k])), sub(dense[k], dense[k - 1]), radius * 1.55, max(0.03, radius * 0.4), sides)


def handwheel(part, centre, axis, radius, rng, spokes=5, rim=0.016, tone=(1.0, 0.96, 0.9), sides=5, count=16):
    """A hand wheel of a valve. The axis points to whoever turns it."""
    u, v, w = basis(axis)
    turn = rng.uniform(0, math.tau)

    def at(r, t, h=0.0):
        return add(centre, add(mul(w, h), add(mul(u, r * math.cos(t)), mul(v, r * math.sin(t)))))
    with Rusting(part, 1.0, rng.uniform(0, 9)) as here:
        tube(here, [at(radius, turn + math.tau * k / count) for k in range(count + 1)], rim, sides, tone, False)
        for k in range(spokes):
            t = turn + math.tau * k / spokes
            tube(here, [at(0.02, t, -0.012), at(radius * 0.5, t + 0.12, -0.02), at(radius, t, 0)], rim * 0.72, 4, shade(tone, 0.85), False)
        cast(here, add(centre, mul(w, -0.04)), axis, [(radius * 0.17, 0.0), (radius * 0.17, 0.05), (radius * 0.08, 0.055), (radius * 0.08, 0.075), (0.0, 0.075)], 8, tone)


def valve(part, at, along, up, radius, rng, wheel=0.17, stem=0.3):
    """The body of a gate valve on a pipe, with its bonnet, stem and wheel."""
    along, up = norm(along), norm(up)
    with Rusting(part, 1.0, rng.uniform(0, 9)) as here:
        for side in (-1, 1):
            flange(here, add(at, mul(along, side * radius * 1.35)), along, radius * 1.6, 0.03, 12)
        cast(here, add(at, mul(along, -radius * 1.35)), along, [(radius * 1.05, 0.0), (radius * 1.3, radius * 0.6), (radius * 1.3, radius * 2.1), (radius * 1.05, radius * 2.7)], 10)
        cast(here, at, up, [(radius * 0.95, 0.0), (radius * 0.95, radius * 1.7), (radius * 1.25, radius * 1.7), (radius * 1.25, radius * 1.95), (radius * 0.5, radius * 2.2),
                            (radius * 0.35, radius * 2.7), (0.02, radius * 2.75)], 10)
        tube(here, [add(at, mul(up, radius * 2.6)), add(at, mul(up, stem))], 0.013, 5, (1.0, 0.96, 0.9), False)
    handwheel(part, add(at, mul(up, stem)), up, wheel, rng)


def nail_out(part, wall, a, b, out):
    """A long nail or a peg of iron in a wall."""
    tube(part, [wall(a, b, -0.01), wall(a, b + 0.012, out)], 0.006, 4, (0.8, 0.68, 0.58))


def clip(part, wall, a, b, radius, tone=(0.85, 0.75, 0.68)):
    """A flat iron that holds a pipe or a cable on the wall."""
    stone(part, wall, (a - 0.014, a + 0.014), (b - radius - 0.03, b + radius + 0.03), (-0.02, 2 * radius + 0.012), tone, 0.004)


# --- Strokes on a wall -------------------------------------------------------------------

def stroke(part, wall, points, width, colour, rng, out=0.004, step=0.05, rough_by=0.2):
    """A flat strip with uneven edges on a wall: paint, chalk or a scratch. points are (along, up)."""
    dense = []
    for (a0, b0), (a1, b1) in zip(points, points[1:]):
        dense += [(lerp(a0, a1, t), lerp(b0, b1, t)) for t in steps(0, 1, step / max(math.hypot(a1 - a0, b1 - b0), 1e-6))[:-1]]
    dense.append(points[-1])
    vertices, colours = [], []
    for i, (a, b) in enumerate(dense):
        p, q = dense[max(i - 1, 0)], dense[min(i + 1, len(dense) - 1)]
        da, db = q[0] - p[0], q[1] - p[1]
        long = math.hypot(da, db) or 1.0
        wide = width / 2 * (0.6 if i in (0, len(dense) - 1) else 1.0)
        for side in (-1, 1):
            w = side * wide * (1 + rng.uniform(-rough_by, rough_by))
            vertices.append(wall(a - db / long * w, b + da / long * w, out))
            colours.append(tint(rng, colour, 0.12))
    faces = [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(len(dense) - 1)]
    part.add(vertices, turned(vertices, faces, wall.normal), colours)


def text_width(text, height):
    return sum(BREADTH.get(letter, 0.74) for letter in text) * height


def text(part, wall, words, a, b, height, colour, rng, width=None, to=None, out=0.004, step=None):
    """Letters from left to right for whoever faces the wall. `a` is the left end of the line."""
    right = to or (-1 if (wall.axis == "z") == (wall.facing > 0) else 1)
    for letter in words:
        lean, lift = rng.uniform(-0.05, 0.05), rng.uniform(-0.05, 0.05) * height
        for line in LETTERS.get(letter, []):
            stroke(part, wall, [(a + right * (x + lean * y) * height, b + lift + y * height) for x, y in line], width or height * 0.14, colour, rng, out,
                   step or max(0.02, height * 0.8))
        a += right * BREADTH.get(letter, 0.74) * height
    return a


def scratches(part, wall, a, b, rng, count=4, long=0.5, spread=0.05, lean=0.3, colour=(0.95, 0.86, 0.74)):
    """Lines that claws have left side by side, pale because the skin of the bricks is gone."""
    slope = rng.uniform(-lean, lean)
    for k in range(count):
        at = a + (k - (count - 1) / 2) * spread * rng.uniform(0.85, 1.15)
        l = long * rng.uniform(0.6, 1.1)
        top = b + rng.uniform(-0.05, 0.05)
        stroke(part, wall, [(at, top), (at + slope * l * 0.5 + rng.uniform(-0.012, 0.012), top - l * 0.5), (at + slope * l, top - l)], rng.uniform(0.007, 0.014), colour, rng, 0.004, 0.12, 0.5)


# --- What grows and what lies about --------------------------------------------------------

def fringe(part, wall, a0, a1, b, rng, long=0.3, step=0.065, thick=0.03, tone=0.62):
    """Moss and slime that hang along a line on a wall, in a ragged edge."""
    seed = rng.uniform(0, 50)
    rows, shades = [[] for _ in range(4)], [[] for _ in range(4)]
    for a in steps(a0, a1, step):
        # Where it is thin it lies inside of the wall. At both ends it stops.
        k = smoothstep(-0.25, 0.5, noise(a, seed, 0.0, 1.2) + 0.5 * noise(a, seed, 3.0, 5.0)) * smoothstep(0.0, 0.25, min(a - a0, a1 - a))
        down = 0.02 + long * k * (0.55 + 1.3 * abs(noise(a, seed, 7.0, 7.0)))
        high = 0.09 * k * (0.6 + noise(a, seed, 9.0, 6.0))
        for v, (out, drop) in enumerate(((-0.012, -high), (thick * k - 0.006, 0.015), (thick * 0.8 * k - 0.006, down * 0.6), (-0.012, down))):
            level = tone * (0.95 + 0.4 * noise(a, seed, v, 2.5)) * (1.0, 1.0, 0.85, 0.6)[v]
            rows[v].append(wall(a, b - drop, out))
            shades[v].append((level, level * 0.92, level * 0.8))
    points, colours, wide = [p for row in rows for p in row], [c for row in shades for c in row], len(rows[0])
    faces = [(r * wide + c, r * wide + c + 1, (r + 1) * wide + c + 1, (r + 1) * wide + c) for r in range(3) for c in range(wide - 1)]
    part.add(points, turned(points, faces, wall.normal), colours, True)


def thread(part, top, long, rng, radius=0.006, sway=0.03):
    """A thread of slime that hangs down."""
    points = [top] + [(top[0] + rng.uniform(-sway, sway) * t, top[1] - long * t, top[2] + rng.uniform(-sway, sway) * t) for t in (0.4, 1.0)]
    k = rng.uniform(0.5, 1.05)
    tube(part, points, [radius, radius * 1.2, radius * 0.25], 3, (k, k, k * 0.8), False)


def heap(part, x, z, floor, radius, height, rng, colour=(1.0, 0.98, 0.9), count=12, squash=1.0, inside=None):
    """A flat heap of silt on a floor. inside(x, z) cuts it where a wall stands."""
    points, colours = [(x, floor + height, z)], [colour]
    turn = rng.uniform(0, 1)
    for ring, (r, h) in enumerate(((0.45, 0.8), (0.8, 0.35), (1.0, -0.004 / max(height, 1e-3)))):
        for k in range(count):
            t = math.tau * (k + turn) / count
            reach = radius * r * (1 + rng.uniform(-0.08, 0.08))
            p = (x + reach * math.cos(t), floor + height * h * (1 + rng.uniform(-0.2, 0.2) * (ring < 2)), z + reach * squash * math.sin(t))
            if inside:
                cx, cz = inside(p[0], p[2])
                p = (cx, p[1], cz)
            points.append(p)
            colours.append(shade(colour, rng.uniform(0.85, 1.1)))
    faces = [(0, 1 + k, 1 + (k + 1) % count) for k in range(count)]
    for ring in range(2):
        a, b = 1 + ring * count, 1 + (ring + 1) * count
        faces += [(a + k, a + (k + 1) % count, b + (k + 1) % count, b + k) for k in range(count)]
    part.add(points, turned(points, faces, Y), colours, True)


def splat(part, x, y, z, radius, height, rng, colour, sides=12):
    """Something soft that has fallen on a floor."""
    rim, top = [], []
    for i in range(sides):
        t, k = 2 * math.pi * i / sides, radius * rng.uniform(0.55, 1.25)
        rim.append((x + k * math.cos(t), y - 0.004, z + k * math.sin(t)))
        top.append((x + 0.6 * k * math.cos(t), y + height * rng.uniform(0.5, 1.0), z + 0.6 * k * math.sin(t)))
    faces = [(i, (i + 1) % sides, sides + (i + 1) % sides, sides + i) for i in range(sides)]
    faces += [(sides + i, sides + (i + 1) % sides, 2 * sides) for i in range(sides)]
    points = rim + top + [(x, y + height, z)]
    part.add(points, masonry.turned(points, faces, Y), [shade(colour, 0.6)] * sides + [colour] * (sides + 1), True)


def boot(part, x, y, z, heading, right, rng, wet=1.0):
    """A wet print of a sole and a heel, as a flat dark spot. heading is (x, z) of the way."""
    dx, dz = heading
    long = math.hypot(dx, dz)
    dx, dz = dx / long, dz / long
    side = 1 if right else -1

    def at(along, across):
        return x + dx * along - dz * (across * side + 0.09 * side), y, z + dz * along + dx * (across * side + 0.09 * side)
    sole = [(0.15, 0.0), (0.135, 0.032), (0.08, 0.046), (0.02, 0.036), (-0.02, 0.026), (-0.02, -0.024), (0.03, -0.034), (0.09, -0.038), (0.138, -0.024)]
    heel = [(-0.05, 0.028), (-0.10, 0.031), (-0.125, 0.012), (-0.125, -0.012), (-0.10, -0.03), (-0.05, -0.026)]
    for shape in (sole, heel):
        points = [at(*q) for q in shape]
        k = 0.62 * wet * rng.uniform(0.85, 1.1)
        part.add(points, turned(points, [tuple(range(len(points)))], Y), (k, k, k))


def fish_bones(part, frame, long, rng, colour=(0.95, 0.92, 0.82), ribs=7):
    """The spine of a fish with its ribs, a tail and a skull, lying flat."""
    curve = rng.uniform(-0.12, 0.12) * long

    def at(t, across=0.0, up=0.006):
        return frame(long * (t - 0.5), up, curve * 4 * t * (1 - t) + across)
    tube(part, [at(t) for t in (0.0, 0.35, 0.7, 1.0)], [0.005, 0.005, 0.004, 0.003], 3, colour, False)
    for k in range(ribs):
        t = 0.16 + 0.62 * k / ribs
        wide = long * 0.17 * math.sin(math.pi * (0.25 + 0.7 * t))
        for side in (-1, 1):
            strip = [at(t - 0.02, 0.0, 0.009), at(t + 0.03, 0.0, 0.009), at(t + 0.085, side * wide, 0.004)]
            part.add(strip, turned(strip, [(0, 1, 2)], Y), shade(colour, 0.92))
    skull = [at(0.02, 0.0, 0.03), at(-0.16, 0.0, 0.004), at(-0.02, long * 0.09, 0.003), at(0.06, 0.0, 0.004), at(-0.02, -long * 0.09, 0.003)]
    part.add(skull, turned(skull, [(0, 1, 2), (0, 2, 3), (0, 3, 4), (0, 4, 1)], Y), shade(colour, 0.95))
    for side in (-1, 1):
        tube(part, [at(1.0), at(1.12, side * long * 0.09, 0.004)], [0.003, 0.002], 3, colour, False)


def plank(part, a, b, wide, thick, rng, tone=None, up=Y, cuts=False):
    """An old board between two places, its upper side toward `up`."""
    colour = tone or tint(rng, (0.72, 0.64, 0.55), 0.16)
    beam(part, a, b, wide, thick, colour, 0.004 if not cuts else 0.0, up=up)


def crust(part, wall, a, b, wide, high, rng, colour, out=0.005, count=14, ragged=0.35):
    """A flat patch with a ragged edge on a wall: whitewash, soot or lime."""
    ring = []
    for k in range(count):
        t = math.tau * k / count
        s = 1 / max(abs(math.cos(t)), abs(math.sin(t))) ** 0.7
        ring.append((a + wide / 2 * math.cos(t) * s * rng.uniform(1 - ragged, 1.0), b + high / 2 * math.sin(t) * s * rng.uniform(1 - ragged, 1.0)))
    points = [wall(a, b, out)] + [wall(*q, out) for q in ring] + [wall(*q, -0.004) for q in ((lerp(a, p, 1.03), lerp(b, r, 1.03)) for p, r in ring)]
    faces = [(0, 1 + k, 1 + (k + 1) % count) for k in range(count)]
    faces += [(1 + k, 1 + (k + 1) % count, 1 + count + (k + 1) % count, 1 + count + k) for k in range(count)]
    part.add(points, turned(points, faces, wall.normal), [colour] + [shade(colour, rng.uniform(0.86, 1.06)) for _ in ring] + [shade(colour, 0.6)] * count, False)


def web(part, corners, rng, rings=5, colour=(0.62, 0.62, 0.60), thick=0.0013):
    """A cobweb between corners."""
    middle = mul(tuple(sum(c[i] for c in corners) for i in range(3)), 1 / len(corners))
    for corner in corners:
        tube(part, [middle, corner], thick, 3, colour, False, False)
    n = len(corners)
    for ring in range(1, rings + 1):
        t = (ring / (rings + 0.5)) ** 0.9
        for i in range(n):
            p, q = (add(middle, mul(sub(corners[j % n], middle), t * rng.uniform(0.96, 1.03))) for j in (i, i + 1))
            tube(part, [p, add(mul(add(p, q), 0.5), (0, -0.02 * t, 0)), q], thick * 0.8, 3, colour, False, False)


def lantern(kit, f, rng, broken=False, tone=None, sides=8, frame=True):
    """A lamp of the keepers without a flame: tank, glass, cap and handle."""
    tone = tone or tint(rng, (0.62, 0.56, 0.5), 0.15)
    metal = kit("lamp_metal")
    lathe(metal, f, [(0.07, 0.0), (0.076, 0.04), (0.042, 0.06)], sides, tone)
    if broken:
        lathe(metal, f, [(0.044, 0.058), (0.0, 0.06)], sides, shade(tone, 0.5))
    else:
        lathe(kit("paint"), f, [(0.036, 0.058), (0.054, 0.1), (0.032, 0.18)], sides, lambda i, j: (0.3 - 0.08 * i, 0.28 - 0.08 * i, 0.24 - 0.07 * i))
    lathe(metal, f, [(0.034, 0.178), (0.058, 0.192), (0.03, 0.225), (0.0, 0.236)], sides, tone)
    for side in (-1, 1) if frame else ():
        tube(metal, [f(side * 0.07, 0.03, 0), f(side * 0.084, 0.11, 0), f(side * 0.054, 0.2, 0)], 0.0045, 3, tone, False)
    if frame and rng.random() < 0.6:
        lean = rng.choice((-1, 1)) * rng.uniform(0.3, 1.2)
        tube(metal, [f(0.07 * math.cos(t), 0.2 + 0.1 * math.sin(t) * math.cos(lean), 0.1 * math.sin(t) * math.sin(lean)) for t in steps(0, math.pi, 0.8)], 0.003, 3, shade(tone, 0.8), False)


def can(kit, f, rng, size=1.0, spout=True):
    """An oil can with a long spout."""
    tone = tint(rng, (0.58, 0.5, 0.42), 0.15)
    metal = kit("lamp_metal")
    s = size
    lathe(metal, f, [(0.075 * s, 0.0), (0.08 * s, 0.12 * s), (0.02 * s, 0.17 * s), (0.016 * s, 0.2 * s), (0.0, 0.2 * s)], 9, tone)
    if spout:
        tube(metal, [f(0.06 * s, 0.05 * s, 0), f(0.13 * s, 0.13 * s, 0), f(0.17 * s, 0.24 * s, 0)], [0.014 * s, 0.008 * s, 0.004 * s], 4, tone, False)
    tube(metal, [f(-0.075 * s, 0.03 * s, 0), f(-0.13 * s, 0.08 * s, 0), f(-0.075 * s, 0.13 * s, 0)], 0.005 * s, 3, shade(tone, 0.8), False)
