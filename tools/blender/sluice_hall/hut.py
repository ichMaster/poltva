"""The hut of Ostap: a room of boards on a crib of posts, which he has built onto the wall of the bank from
what the water has brought him. What is in the room is in closet.py.

Each piece is an object of its own, because the water tears them apart one after another
(level/keeper_hut.gd): the roof in two parts, three walls, the floor with the furniture, and three sides of
the crib. "Stays" stands before and after, "Stumps" is seen only when the rest is gone, and "Glow" is the
light of his lantern in the panes and in the joints."""

import math

from props import furniture as fu
from props.geo import Frame, add, beam, box, grid, lathe, lerp, mix, rope, shade, smoothstep, sub, tint, tube
from sluice.shapes import in_water, rivet, rough, timber

from .closet import PIPE_JOINT, PIPE_R, X0, X1, Z0, Z1, pipe
from .masonry import noise, steps, turned
from .place import BANK_Y, HIDEOUT, KEEPER_HIGH, KEEPER_LOW, PIPE_X, PIPE_Z, PLATFORM_Y, high, hut_high, hut_low, low, marker
from .shell import IRON

X, Y, Z = (1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (0.0, 0.0, 1.0)
HERE = Frame((0.0, 0.0, 0.0))
FLOOR = PLATFORM_Y
OUT_X, FAR, NEAR = KEEPER_HIGH[0], KEEPER_LOW[2], KEEPER_HIGH[2]
FOOT_Y = high("Walls/KeeperFoot")[1]
DOOR = (hut_high("WallChannel1")[2], hut_low("WallChannel3")[2], hut_low("WallChannel2")[1])
WINDOW = (hut_low("WallChannel4")[2], hut_high("WallChannel4")[2], hut_high("WallChannel4")[1], hut_low("WallChannel5")[1])
LANDING_X, LANDING_Z = high("Floor/GalleryLanding")[0], low("Floor/GalleryLanding")[2]
# The leaf of the door goes up between two guides (keeper_door.py), and the roof ends before them.
GUIDES = (DOOR[0] - 0.17, DOOR[1] + 0.17)
BOARD, POST = 0.028, 0.12
# The underside of the roof boards at the wall and over the wall toward the channel, and how far they reach.
ROOF_HIGH, ROOF_LOW, EAVE_X = 5.285, 5.045, -7.2
RAFTER = 0.08
# A sash laid over a hole in the roof: from and to along x and z.
SKY = (-8.86, -8.16, -95.32, -94.8)
# The water of a surge has left the timber green up to here.
WET_Y = 2.35

# Tints of wood: what has lain in the water, what came from a ship, a new board, a black one.
GREY, BROWN, PALE, BLACK = (0.92, 0.94, 0.94), (0.84, 0.70, 0.55), (1.15, 1.0, 0.82), (0.5, 0.46, 0.43)
AGES = [GREY, GREY, BROWN, BROWN, PALE, BLACK, (0.72, 0.68, 0.62)]
# Paint that is left on boards from doors and boats.
PAINTS = [(0.30, 0.42, 0.44), (0.42, 0.46, 0.34), (0.55, 0.30, 0.24)]
CLOTH = (0.31, 0.34, 0.25)


def roof_y(x):
    return lerp(ROOF_HIGH, ROOF_LOW, (x - X0) / (X1 - X0))


def worn(colour, seed=0.0):
    """The tint of one timber: blotches, and the green and the dark of the water low down."""
    def at(p):
        spot = 1.0 + 0.2 * rough(p, 2.6, seed) + 0.12 * rough(p, 8.0, seed)
        return shade(in_water(colour, p[1] + 0.12 * rough(p, 1.3, 4.0), WET_Y, 0.55), spot)
    return at


def aged(rng, ages=AGES):
    return worn(tint(rng, rng.choice(ages), 0.12), rng.uniform(0, 40))


class Side:
    """A wall of the hut. a runs along it, up is up, and out leads away from the room."""

    def __init__(self, axis, plane, out):
        self.axis, self.plane, self.out = axis, plane, out

    def __call__(self, a, y, out=0.0):
        c = self.plane + self.out * out
        return (a, y, c) if self.axis == "x" else (c, y, a)

    @property
    def normal(self):
        return (0.0, 0.0, self.out) if self.axis == "x" else (self.out, 0.0, 0.0)


FAR_SIDE, NEAR_SIDE, FRONT = Side("x", Z0, -1), Side("x", Z1, 1), Side("z", X1, 1)


def plank(batch, name, a, b, wide, up, rng, thick=BOARD, painted=False, cuts=3, ages=AGES):
    """A board from a to b, whose broad side looks along up. An old one is a little bent, and a painted one
    has flakes of another colour left."""
    material = rng.choice(("wood", "wood", "wood_dark"))
    warp = [rng.uniform(-0.006, 0.006) for _ in range(3)]
    timber(batch.part(name, material), a, b, wide, thick, aged(rng, ages), up, 0.004, cuts,
           lambda t: tuple(w * math.sin(math.pi * t) for w in warp))
    if painted:
        colour = shade(rng.choice(PAINTS), rng.uniform(0.8, 1.1))
        for side in (-1, 1):
            shift = tuple(c * side * (thick / 2 + 0.0012) for c in up)
            u = [lerp(0.03, 0.97, k / 9) for k in range(10)]
            across = sub(b, a)
            length = math.sqrt(sum(c * c for c in across))
            wide_way = tuple(c / length for c in (across[1] * up[2] - across[2] * up[1], across[2] * up[0] - across[0] * up[2], across[0] * up[1] - across[1] * up[0]))
            points, faces = [], []
            for k in u:
                edge = 0.5 * wide * (0.97 - 0.5 * max(0.0, rough((k * 5, side, a[1]), 1.7, a[0] + a[2])))
                low_edge = 0.5 * wide * (0.97 - 0.5 * max(0.0, rough((k * 5, side + 7, a[1]), 1.9, a[0] - a[2])))
                middle = add(add(tuple(lerp(p, q, k) for p, q in zip(a, b)), shift), tuple(w * math.sin(math.pi * k) for w in warp))
                points += [add(middle, tuple(c * edge for c in wide_way)), add(middle, tuple(-c * low_edge for c in wide_way))]
            faces = [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(len(u) - 1)]
            batch.part(name, "paint").add(points, turned(points, faces, tuple(c * side for c in up)), [shade(colour, 0.85 + 0.3 * rough(p, 6.0)) for p in points])


def nails(batch, name, side, places):
    for a, y, out in places:
        rivet(batch.part(name, "rust"), side(a, y, out), side.normal, 0.009, IRON, 0.004)


def upright(batch, name, side, a0, a1, foot, top, rng, painted=(), gap=0.006):
    """Boards beside one another that stand upright. top is a height or a function of the place."""
    a, number = a0, 0
    while a < a1 - 0.02:
        wide = min(rng.uniform(0.13, 0.21), a1 - a)
        wide = a1 - a if a1 - a - wide < 0.08 else wide
        middle = a + wide / 2
        ends = top(middle) if callable(top) else top
        plank(batch, name, side(middle, foot + rng.uniform(-0.01, 0.015), BOARD / 2), side(middle + rng.uniform(-0.004, 0.004), ends, BOARD / 2),
              wide - rng.uniform(gap, gap * 2.6), side.normal, rng, painted=number in painted)
        nails(batch, name, side, [(middle + d, y, BOARD) for d in (-0.04, 0.045) for y in (foot + 0.12, ends - 0.14)])
        a += wide
        number += 1


def lying(batch, name, side, a0, a1, foot, top, rng, posts=(), painted=(), gap=0.006, out=0.0, missing=(), broken=()):
    """Boards on top of one another. Most are of one length, the others meet at a post. The numbers in
    missing leave a hole, and of those in broken only a part is left."""
    y, number = foot, 0
    while y < top - 0.02:
        tall = min(rng.uniform(0.14, 0.23), top - y)
        tall = top - y if top - y - tall < 0.08 else tall
        spans = [(a0 - rng.uniform(0.0, 0.03), a1 + rng.uniform(0.0, 0.03))]
        if posts and rng.random() < 0.45:
            cut = rng.choice(posts)
            spans = [(spans[0][0], cut - 0.003), (cut + 0.003, spans[0][1])]
        if number in broken:
            spans = [(spans[0][0], lerp(a0, a1, rng.uniform(0.3, 0.6)))]
        for start, stop in spans if number not in missing else ():
            tilt = rng.uniform(-0.006, 0.006)
            plank(batch, name, side(start, y + tall / 2 - tilt, out + BOARD / 2), side(stop, y + tall / 2 + tilt, out + BOARD / 2), tall - rng.uniform(gap, gap * 2.6),
                  side.normal, rng, painted=number in painted)
            nails(batch, name, side, [(a, y + tall / 2 + d, out + BOARD) for a in (start + 0.05, stop - 0.05) for d in (-0.04, 0.04)])
            if number in broken:
                splinters(batch.part(name, "wood"), side(stop, y + tall / 2, out + BOARD / 2), sub(side(1, 0), side(0, 0)), (BOARD * 0.8, tall * 0.8), rng, 0.16)
        y += tall
        number += 1


def splinters(part, end, along, size, rng, longest=0.22, count=7):
    """The end of a timber that has broken: tongues of wood of any length along its grain."""
    up = Y if abs(along[1]) < 0.7 else X
    side = (up[1] * along[2] - up[2] * along[1], up[2] * along[0] - up[0] * along[2], up[0] * along[1] - up[1] * along[0])
    colour = tint(rng, (1.2, 1.02, 0.8), 0.12)
    for k in range(count):
        s, u = (rng.uniform(-0.5, 0.5) * c for c in size)
        half_s, half_u = size[0] * 0.24 + 0.004, size[1] / count * 1.1 + 0.004
        foot = [add(end, add(tuple(c * (s + a * half_s) - d * 0.02 for c, d in zip(side, along)), tuple(c * (u + b * half_u) for c in up))) for a, b in ((-1, -1), (1, -1), (0, 1))]
        reach = rng.uniform(0.25, 1.0) * longest
        tip = add(end, add(tuple(c * reach for c in along), add(tuple(c * s * 0.8 for c in side), tuple(c * u * 0.9 for c in up))))
        points = foot + [tip]
        middle = tuple(sum(p[i] for p in points) / 4 for i in range(3))
        faces = []
        for f in ((0, 1, 3), (1, 2, 3), (2, 0, 3)):
            normal = [sum(points[i][c] for i in f) / 3 - middle[c] for c in range(3)]
            faces += turned(points, [f], tuple(normal))
        part.add(points, faces, shade(colour, rng.uniform(0.75, 1.1)))


def post(batch, name, place, foot, top, rng, thick=POST, lean=0.012, colour=None):
    x, z = place
    material = rng.choice(("wood", "wood_dark"))
    timber(batch.part(name, material), (x, foot, z), (x + rng.uniform(-lean, lean), top, z + rng.uniform(-lean, lean)), thick, thick * rng.uniform(0.9, 1.05),
           colour or aged(rng), X, 0.012, 5)


def rail(batch, name, a, b, wide, tall, rng, colour=None):
    material = rng.choice(("wood", "wood_dark"))
    timber(batch.part(name, material), a, b, wide, tall, colour or aged(rng), Y, 0.01, 4, lambda t, s=rng.uniform(-0.012, 0.012): (0.0, s * math.sin(math.pi * t), 0.0))


def iron_sheet(batch, name, corner, u, v, rng, waves=0, lift=0.0, tone=IRON):
    """A sheet of iron from an old roof. It lies on corner + s u + t v, with waves across u or flat, and
    curls up at the far corner by lift."""
    normal = (v[1] * u[2] - v[2] * u[1], v[2] * u[0] - v[0] * u[2], v[0] * u[1] - v[1] * u[0])
    size = math.sqrt(sum(c * c for c in normal))
    normal = tuple(c / size for c in normal)
    count = waves * 6 if waves else 5
    seed = rng.uniform(0, 30)

    def at(s, t, back):
        out = 0.011 * math.sin(math.tau * waves * s) + 0.011 if waves else 0.006 * rough((s * 3, t * 3, seed), 1.0) + 0.006
        out += lift * smoothstep(0.55, 1.0, s) * smoothstep(0.4, 1.0, t) + (-0.003 if back else 0.0)
        point = add(add(corner, tuple(c * s for c in u)), add(tuple(c * t for c in v), tuple(c * out for c in normal)))
        eaten = 0.75 + 0.5 * rough(point, 4.0, seed) - (0.22 if waves and math.sin(math.tau * waves * s) < -0.3 else 0.0)
        return point, tuple(c * eaten for c in tone)
    grid(batch.part(name, "rust"), lambda s, t: at(s, t, False), steps(0, 1, 1 / count), steps(0, 1, 0.2))
    grid(batch.part(name, "rust"), lambda s, t: at(1 - s, t, True), steps(0, 1, 1 / count), steps(0, 1, 0.2))


# --- The walls ---------------------------------------------------------------------------

def build_far_wall(batch, rng):
    """Toward the dam. It is the wall that the water strikes first."""
    name, right = "WallFar", OUT_X - 0.13
    lying(batch, name, FAR_SIDE, X0 + 0.01, right, FLOOR, 4.97, rng, (-8.72,), (3, 8))
    # The gap below the slope of the roof.
    plank(batch, name, FAR_SIDE(X0 + 0.02, 5.1, BOARD / 2), FAR_SIDE(X1 - 0.6, 5.04, BOARD / 2), 0.2, FAR_SIDE.normal, rng)
    for x in (X0 + 0.08, -8.72, right - 0.06):
        post(batch, name, (x, Z0 - BOARD - POST / 2), FLOOR - 0.04, roof_y(x) - 0.07, rng)
    out = BOARD + POST + 0.022
    rail(batch, name, FAR_SIDE(X0 + 0.06, FLOOR + 0.16, out), FAR_SIDE(right - 0.05, 4.76, out), 0.035, 0.12, rng)
    rail(batch, name, FAR_SIDE(X0 + 0.02, 4.92, out), FAR_SIDE(right, 4.86, out), 0.04, 0.11, rng)
    # Sheet iron over the worst place, held by a lath.
    iron_sheet(batch, name, FAR_SIDE(right + 0.02, FLOOR + 0.03, BOARD + POST + 0.002), (-1.02, 0.0, 0.0), (0.0, 0.86, 0.0), rng, 9, 0.03)
    rail(batch, name, FAR_SIDE(right - 1.05, FLOOR + 0.66, out + 0.02), FAR_SIDE(right + 0.03, FLOOR + 0.7, out + 0.02), 0.025, 0.06, rng)


def build_near_wall(batch, rng):
    """Toward the gallery, half below its slabs."""
    name = "WallNear"
    upright(batch, name, NEAR_SIDE, X0 + 0.01, OUT_X - 0.13, FLOOR, 4.95, rng, (4, 9))
    out = BOARD + 0.04
    for y, tall in ((FLOOR + 0.3, 0.1), (4.66, 0.1)):
        rail(batch, name, NEAR_SIDE(X0 + 0.02, y, out), NEAR_SIDE(OUT_X - 0.15, y + rng.uniform(-0.03, 0.03), out), 0.07, tall, rng)
    for x in (X0 + 0.07, OUT_X - 0.19):
        post(batch, name, (x, Z1 + BOARD + 0.12), FLOOR - 0.04, 4.96, rng)


def build_front(batch, rng):
    """Toward the channel, with the door and the window."""
    name, top = "WallFront", X1 + 0.02
    lid = roof_y(top) - RAFTER - 0.005
    upright(batch, name, FRONT, FAR + 0.17, DOOR[0], FLOOR, lid, rng, (1,))
    upright(batch, name, FRONT, DOOR[1], WINDOW[0], FLOOR, lid, rng)
    upright(batch, name, FRONT, WINDOW[1], NEAR - 0.17, FLOOR, lid, rng)
    lying(batch, name, FRONT, WINDOW[0], WINDOW[1], FLOOR, WINDOW[2], rng, (), (2,))
    lying(batch, name, FRONT, WINDOW[0], WINDOW[1], WINDOW[3], lid, rng)
    middle = BOARD + POST / 2
    for z in (FAR + 0.2, DOOR[0] - 0.13, DOOR[1] + 0.13, NEAR - 0.2):
        post(batch, name, (X1 + middle, z), FLOOR - 0.04, lid, rng)
    # The reveals of the door, up to the leaf, and the beam over it.
    for z, side in ((DOOR[0], -1), (DOOR[1], 1)):
        plank(batch, name, (X1 + 0.045, FLOOR, z + side * 0.013), (X1 + 0.045, DOOR[2], z + side * 0.013), 0.1, Z, rng, 0.026)
    rail(batch, name, FRONT(DOOR[0] - 0.2, DOOR[2] + 0.055, 0.035), FRONT(DOOR[1] + 0.2, DOOR[2] + 0.05, 0.035), 0.07, 0.1, rng)
    # The window: a sash from some house, with one pane of glass, one of oiled paper and one board.
    z0, z1, y0, y1 = WINDOW
    out, thick = 0.06, 0.05
    frame = worn(tint(rng, GREY, 0.05), 3.0)
    wood = batch.part(name, "wood")
    for a, b in (((z0, y0 + 0.025), (z1, y0 + 0.025)), ((z0, y1 - 0.025), (z1, y1 - 0.025)), ((z0, (y0 + y1) / 2), (z1, (y0 + y1) / 2 - 0.006))):
        timber(wood, FRONT(*a, out), FRONT(*b, out), thick, 0.05 if a[1] != b[1] + 0.006 else 0.03, frame, Y, 0.006, 2)
    for z in (z0 + 0.025, z1 - 0.025, (z0 + z1) / 2 + 0.01):
        timber(wood, FRONT(z, y0, out), FRONT(z, y1, out), 0.05 if abs(z - (z0 + z1) / 2) > 0.1 else 0.03, thick, frame, X, 0.006, 2)
    half_z, half_y = (z0 + z1) / 2 + 0.01, (y0 + y1) / 2
    plank(batch, name, FRONT(z0 + 0.02, half_y + 0.2, out + 0.03), FRONT(half_z + 0.02, half_y + 0.17, out + 0.03), 0.3, X, rng, 0.02)
    paper = [FRONT(half_z, y0 + 0.03, out), FRONT(z1 - 0.03, y0 + 0.03, out), FRONT(z1 - 0.03, half_y, out), FRONT(half_z, half_y, out)]
    for facing in (1, -1):
        batch.part(name, "raincoat").add(paper, turned(paper, [(0, 1, 2, 3)], (facing, 0, 0)), (0.9, 0.8, 0.55))
    # Boards on the outer side under the window, over older ones, and a small roof above it.
    lying(batch, name, Side("z", X1 + BOARD + POST, 1), DOOR[1] + 0.2, NEAR - 0.13, FLOOR - 0.02, FLOOR + 0.62, rng, (), (1,))
    lid_y = y1 + 0.12
    plank(batch, name, (X1 + 0.24, lid_y - 0.03, z0 - 0.12), (X1 + 0.24, lid_y - 0.05, z1 + 0.1), 0.24, (0.28, 0.96, 0.0), rng, 0.022)
    # A sheet of iron at the corner toward the dam, and a coil of rope on a peg.
    iron_sheet(batch, name, (X1 + BOARD + POST + 0.002, FLOOR + 0.02, FAR + 0.15), (0.0, 0.0, 0.52), (0.0, 1.2, 0.0), rng, 0, 0.02)
    at = (X1 + BOARD + POST + 0.03, 4.42, FAR + 0.42)
    tube(batch.part(name, "rust"), [(at[0] - 0.06, at[1], at[2]), (at[0] + 0.05, at[1] + 0.012, at[2])], 0.008, 5, IRON)
    for k in range(4):
        wide, tall = 0.11 + 0.008 * k, 0.17 + 0.012 * k
        ring = [(at[0] + 0.004 * k + 0.01 * math.sin(3 * t), at[1] - tall + tall * math.cos(t), at[2] + wide * math.sin(t)) for t in steps(0, math.tau, math.tau / 12)]
        tube(batch.part(name, "rope"), ring, 0.009, 5, tint(rng, (0.8, 0.7, 0.54), 0.08), False)


# --- The roof ----------------------------------------------------------------------------

def build_roof(batch, rng):
    """It leans on the wall of the bank and slopes toward the channel. Its boards have begun to rot, and over
    them lies whatever keeps the water off."""
    split = -94.72

    def of(z):
        return "RoofFar" if z < split else "RoofNear"
    for z, reach in ((Z0 + 0.05, EAVE_X - 0.02), (-95.42, X1 - 0.02), (split - 0.03, X1 - 0.02), (split + 0.04, X1 - 0.02), (-94.16, EAVE_X), (LANDING_Z - 0.03, EAVE_X - 0.05)):
        start = X0 + 0.02
        rail(batch, of(z), (start, roof_y(start) - RAFTER / 2, z), (reach, roof_y(reach) - RAFTER / 2, z), 0.065, RAFTER, rng)
    rail(batch, "RoofNear", (LANDING_X + 0.1, roof_y(LANDING_X) - RAFTER / 2, NEAR + 0.03), (EAVE_X - 0.05, roof_y(EAVE_X) - RAFTER / 2, NEAR + 0.03), 0.06, 0.07, rng)
    # Two beams on the wall of the bank carry the upper ends.
    rail(batch, "RoofFar", (X0 + 0.045, roof_y(X0) - RAFTER - 0.06, FAR + 0.1), (X0 + 0.045, roof_y(X0) - RAFTER - 0.055, split), 0.08, 0.11, rng)
    rail(batch, "RoofNear", (X0 + 0.045, roof_y(X0) - RAFTER - 0.055, split), (X0 + 0.045, roof_y(X0) - RAFTER - 0.06, Z1 - 0.02), 0.08, 0.11, rng)
    z, number = FAR - 0.09, 0
    while z < NEAR + 0.2:
        wide = min(rng.uniform(0.15, 0.24), NEAR + 0.22 - z)
        # No board lies across the end of the landing, across the middle or over the sash.
        for line in (SKY[2], SKY[3], split, LANDING_Z - 0.03):
            if z < line - 0.01 < z + wide or 0 < line - z - wide < 0.06:
                wide = line - z
        middle = z + wide / 2
        start = X0 + 0.015 if middle < LANDING_Z - 0.02 else LANDING_X + 0.07
        eave = EAVE_X + rng.uniform(-0.09, 0.05)
        if GUIDES[0] < z + wide and z < GUIDES[1]:
            eave = X1 + 0.035
        spans = [(start, eave)]
        if SKY[2] < middle < SKY[3]:
            spans = [(start, SKY[0]), (SKY[1], eave)]
        elif number % 4 == 2:
            cut = rng.uniform(-8.9, -8.3)
            spans = [(start, cut), (cut + 0.012, eave)]
        lift, tilt = rng.uniform(0.0, 0.012), rng.uniform(-0.004, 0.004)
        for a, b in spans:
            plank(batch, of(middle), (a, roof_y(a) + 0.014 + lift, middle - tilt), (b, roof_y(b) + 0.014 + lift, middle + tilt), wide - rng.uniform(0.005, 0.016), Y, rng, 0.026,
                  painted=number in (3, 13), cuts=4)
            for x in (a + 0.1, b - 0.12):
                rivet(batch.part(of(middle), "rust"), (x, roof_y(x) + 0.028 + lift, middle), Y, 0.009, IRON, 0.004)
        z += wide
        number += 1

    def top(x, up=0.0):
        return roof_y(x) + 0.042 + up
    # Narrow boards over some of the joints.
    for z, a, b in ((-96.12, -9.85, -7.4), (-95.6, -9.9, -8.6), (-94.3, -9.9, -7.75), (-93.86, -9.2, -7.3)):
        plank(batch, of(z), (a, top(a), z), (b, top(b), z + 0.02), 0.075, Y, rng, 0.02)
    # Sheets of iron, one with waves and one flat, both nailed down by laths.
    iron_sheet(batch, "RoofFar", (-8.05, top(-8.05, 0.006), -96.3), (0.0, 0.0, 0.92), (0.95, roof_y(-7.1) - roof_y(-8.05), 0.0), rng, 11, 0.05)
    plank(batch, "RoofFar", (-7.62, top(-7.62, 0.034), -96.36), (-7.6, top(-7.6, 0.03), -95.5), 0.07, Y, rng, 0.02)
    iron_sheet(batch, "RoofFar", (-9.75, top(-9.75), -95.9), (0.0, 0.0, 0.7), (1.0, roof_y(-8.75) - roof_y(-9.75), 0.0), rng, 0, 0.035, (0.7, 0.66, 0.64))
    # The sash over the hole, with a rim of clay.
    frame = worn(tint(rng, PALE, 0.05), 8.0)
    x0, x1, z0, z1 = SKY
    up = 0.03
    for a, b in (((x0, z0), (x1, z0)), ((x0, z1), (x1, z1)), ((x0, (z0 + z1) / 2), (x1, (z0 + z1) / 2))):
        thin = a[1] not in (z0, z1)
        timber(batch.part("RoofFar", "wood"), (a[0] - 0.03, top(a[0], up), a[1]), (b[0] + 0.03, top(b[0], up), b[1]), 0.03 if thin else 0.055, 0.05, frame, Y, 0.006, 1)
    for x in (x0, x1):
        timber(batch.part("RoofFar", "wood"), (x, top(x, up), z0 - 0.02), (x, top(x, up), z1 + 0.02), 0.055, 0.052, frame, Y, 0.006, 1)
    tarpaulin(batch, rng, top)
    chimney(batch, rng, top)
    # Bricks and a stone keep it all down.
    for x, z, turn in ((-9.25, -95.72, 0.3), (-8.9, -94.12, 1.2), (-7.75, -93.98, 0.2), (-7.5, -93.12, 1.5), (-9.45, -96.05, 0.9)):
        box(batch.part(of(z), "brick_wall"), Frame((x, top(x) + 0.05, z), turn), (0, 0, 0), (0.25, 0.066, 0.12), tint(rng, (0.86, 0.8, 0.76), 0.15), 0.006)


def tarpaulin(batch, rng, top):
    """Oilcloth over the part above his stool, held down by two laths. It hangs over the eave."""
    x0, x1, z0, z1 = -8.95, EAVE_X + 0.03, -94.08, -93.02
    phase = [rng.uniform(0, 6) for _ in range(4)]

    def at(u, v):
        x, z = lerp(x0, x1, min(u, 1.0)), lerp(z0, z1, v) + 0.03 * math.sin(5 * u + phase[0]) * (2 * v - 1)
        fold = 0.026 * max(0.0, math.sin(7 * u + 5 * v + phase[1])) ** 2 + 0.022 * max(0.0, math.sin(15 * v - 4 * u + phase[2])) ** 2
        # Between the boards and over the rafters it has sunk a little, and water has dried in the hollows.
        point = (x + 0.02 * math.sin(9 * v + phase[3]) * max(0.0, u - 0.9) * 10, top(x) + 0.006 + fold, z)
        if u > 1.0:
            hang = (u - 1.0) * 0.9 * (0.75 + 0.35 * math.sin(6 * v + phase[1]))
            point = (x + 0.02 + 0.015 * math.sin(11 * v + phase[2]), top(x) + 0.004 - hang, z)
        # Soot of the pipe has run down it with the drips, and the folds are worn pale.
        soot = 0.45 * max(0.0, rough((point[0] * 0.6, 0.0, point[2] * 2.4), 4.0)) + 0.3 * smoothstep(0.35, 0.0, u)
        return point, shade(CLOTH, max(0.18, 0.52 + 12 * fold + 0.12 * rough(point, 7.0) - soot))
    us = steps(0, 1, 0.07) + [1.06, 1.14, 1.22]
    grid(batch.part("RoofNear", "raincoat"), at, us, steps(0, 1, 1 / 12))
    turned_over = [u for u in us if u >= 0.8]
    grid(batch.part("RoofNear", "raincoat"), lambda u, v: at(turned_over[-1] + turned_over[0] - u, v), turned_over, steps(0, 1, 1 / 12))
    for x in (-8.7, -7.55):
        plank(batch, "RoofNear", (x, top(x, 0.035), z0 - 0.05), (x + 0.03, top(x, 0.03), z1 + 0.04), 0.06, Y, rng, 0.022)


def chimney(batch, rng, top):
    """The pipe of the stove, with a plate where it goes through the boards and a lid against the drips."""
    rust = batch.part("RoofNear", "rust")
    end = 5.92
    pipe(rust, [PIPE_JOINT, 5.42, end], [-0.008, 0.004, 0.02], 0.8)
    box(rust, Frame((PIPE_X + 0.03, top(PIPE_X) + 0.004, PIPE_Z), 0.12), (0, 0, 0), (0.42, 0.006, 0.36), (0.55, 0.5, 0.48))
    lathe(rust, Frame((PIPE_X, top(PIPE_X) + 0.004, PIPE_Z)), [(0.15, 0.0), (0.085, 0.07), (0.08, 0.075)], 12, (0.5, 0.45, 0.42))
    for k in range(3):
        t = k * math.tau / 3 + 0.4
        at = (PIPE_X + 0.02 + 0.07 * math.cos(t), end - 0.03, PIPE_Z + 0.07 * math.sin(t))
        beam(rust, at, (at[0] + 0.02 * math.cos(t), end + 0.09, at[2] + 0.02 * math.sin(t)), 0.012, 0.004, IRON, ends=False)
    lid = Frame((PIPE_X + 0.022, end + 0.085, PIPE_Z))
    lathe(rust, lid, [(0.14, 0.0), (0.0, 0.075)], 12, (0.5, 0.44, 0.4))
    lathe(rust, lid, [(0.0, 0.07), (0.138, -0.002)], 12, (0.3, 0.26, 0.24))
    # A wire holds it to the rafters.
    for x, z in ((PIPE_X - 0.35, PIPE_Z - 0.4), (PIPE_X + 0.5, PIPE_Z - 0.3)):
        tube(rust, [(PIPE_X + 0.01, end - 0.12, PIPE_Z), (x, top(x), z)], 0.0035, 3, IRON, False)


# --- What carries it ---------------------------------------------------------------------

def build_floor_frame(batch, rng):
    """The joists below the boards of closet.py and the beams around them."""
    name, y = "Inside", FLOOR - 0.115
    for z in (Z0 + 0.06, -95.3, -94.55, -93.8, Z1 - 0.06):
        rail(batch, name, (X0 + 0.01, y, z), (OUT_X - 0.12, y + rng.uniform(-0.012, 0.0), z), 0.09, 0.15, rng)
    rail(batch, name, (OUT_X - 0.07, y, FAR + 0.03), (OUT_X - 0.07, y - 0.01, NEAR - 0.05), 0.11, 0.17, rng)
    rail(batch, name, (X0 + 0.01, y, FAR + 0.09), (OUT_X - 0.1, y, FAR + 0.09), 0.11, 0.17, rng)
    rail(batch, name, (X0 + 0.01, y, NEAR - 0.09), (OUT_X - 0.1, y, NEAR - 0.09), 0.11, 0.17, rng)


def build_crib(batch, rng):
    """Posts on a foot of stones, boards nailed behind them, and props against the push of the water. Half of
    the boards have come off in the surges of the last years."""
    top = FLOOR - 0.2
    far, near = FAR + 0.09, NEAR - 0.09
    right = OUT_X - 0.08
    for name, z in (("CribFar", far), ("CribNear", near)):
        out = -1 if z < -94 else 1
        for x in (X0 + 0.1, -8.72, right):
            post(batch, name, (x, z), FOOT_Y, top, rng, 0.15, 0.02)
        rail(batch, name, (X0 + 0.02, FOOT_Y + 0.07, z), (right + 0.07, FOOT_Y + 0.07, z), 0.16, 0.13, rng)
        side = Side("x", z - out * 0.105, out)
        lying(batch, name, side, X0 + 0.02, right + 0.05, FOOT_Y + 0.12, top - 0.02, rng, (-8.72,), (5,) if out < 0 else (), 0.016, 0.0,
              (6,) if out < 0 else (3, 7), (3,) if out < 0 else (8,))
    # The front, between the two posts that also carry the end of the gangway.
    name, side = "CribFront", Side("z", right - 0.105, 1)
    lying(batch, name, side, far + 0.02, near - 0.02, FOOT_Y + 0.12, top - 0.02, rng, (-94.85,), (6,), 0.018, 0.0, (4,), (7, 2))
    rail(batch, name, (right, FOOT_Y + 0.07, far), (right, FOOT_Y + 0.07, near), 0.16, 0.13, rng)
    for (a, y0), (b, y1), out in (((-95.42, 0.95), (-94.27, 2.5), 0.085), ((-95.4, 2.42), (-94.3, 1.0), 0.12)):
        rail(batch, name, (right + out, y0, a), (right + out, y1, b), 0.035, 0.12, rng)
    # Between the outer posts of the front there is one brace only.
    rail(batch, name, (right + 0.09, 2.6, far + 0.02), (right + 0.09, 1.2, -95.45), 0.035, 0.11, rng)
    rail(batch, name, (right + 0.09, 1.0, near - 0.02), (right + 0.09, 2.55, -94.25), 0.035, 0.11, rng)
    # The props toward the dam stand on the bank behind a stone.
    for number in (1, 2):
        a, b = hut_low(f"Shore{number}"), hut_high(f"Shore{number}")
        x = (a[0] + b[0]) / 2
        timber(batch.part("CribFar", "wood_dark"), (x, BANK_Y + 0.02, a[2] + 0.1), (x + rng.uniform(-0.03, 0.03), b[1] - 0.12, b[2] - 0.03), 0.14, 0.15, aged(rng), Y, 0.014, 6)
        rail(batch, "CribFar", (x + 0.11, FOOT_Y + 0.1, FAR + 0.02), (x + 0.1, BANK_Y + 0.3, a[2] + 0.12), 0.04, 0.12, rng)
        box(batch.part("CribFar", "stone"), Frame((x, BANK_Y + 0.07, a[2] + 0.05), rng.uniform(-0.12, 0.12)), (0, 0, 0), (0.26, 0.2, 0.16), (0.8, 0.78, 0.72), 0.03)
    # Cramps at the corners.
    for z in (far, near):
        for y in (1.1, 2.3):
            box(batch.part("CribFront", "rust"), Frame((right + 0.078, y, z)), (0, 0, 0), (0.008, 0.05, 0.22), IRON, 0.002)


def build_stays(batch, rng):
    """The two posts below the end of the gangway, which hold longer than everything else."""
    ends = []
    for name in ("KeeperPostFar", "KeeperPostNear"):
        a, b = low(f"Walls/{name}"), high(f"Walls/{name}")
        x, z = (a[0] + b[0]) / 2, (a[2] + b[2]) / 2
        post(batch, "Stays", (x, z), FOOT_Y, b[1], rng, 0.15, 0.01)
        ends.append((x, b[1], z))
    rail(batch, "Stays", add(ends[0], (0.02, 0.04, -0.13)), add(ends[1], (0.02, 0.04, 0.13)), 0.12, 0.1, rng)


def build_stumps(batch, rng):
    """What is left in the masonry and on the foot afterwards."""
    name = "Stumps"
    wood = batch.part(name, "wood_dark")
    for z, reach in ((Z0 + 0.06, 0.5), (-95.3, 0.22), (-94.55, 0.75), (-93.8, 0.34), (Z1 - 0.06, 0.6)):
        y = FLOOR - 0.115
        end = (X0 + reach, y - reach * rng.uniform(0.02, 0.1), z + rng.uniform(-0.02, 0.02))
        timber(wood, (X0 - 0.05, y, z), end, 0.09, 0.15, aged(rng), Y, 0.01, 3)
        splinters(batch.part(name, "wood"), end, X, (0.08, 0.13), rng, 0.3)
    y = roof_y(X0) - RAFTER - 0.06
    for a, b in ((FAR + 0.1, FAR + 0.75), (-94.2, -93.6)):
        timber(wood, (X0 + 0.045, y, a), (X0 + 0.045, y - 0.03, b), 0.08, 0.11, aged(rng), Y, 0.01, 2)
        splinters(batch.part(name, "wood"), (X0 + 0.045, y - 0.03, b), Z, (0.07, 0.1), rng, 0.25)
    for x, z, tall in ((X0 + 0.1, FAR + 0.09, 0.95), (-8.72, FAR + 0.09, 0.3), (OUT_X - 0.08, FAR + 0.09, 0.5), (X0 + 0.1, NEAR - 0.09, 0.7), (OUT_X - 0.08, NEAR - 0.09, 1.15)):
        lean = rng.uniform(0.0, 0.1), rng.uniform(0.02, 0.14)
        end = (x + lean[0] * tall, FOOT_Y + tall, z + lean[1] * tall)
        timber(wood, (x, FOOT_Y, z), end, 0.15, 0.14, aged(rng), X, 0.012, 3)
        splinters(batch.part(name, "wood"), end, Y, (0.13, 0.12), rng, 0.32, 9)
    # A strip of oilcloth and two boards hang on the last nails.
    for z, long in ((-95.3, 0.8), (-93.8, 0.55)):
        plank(batch, name, (X0 + 0.16, FLOOR - 0.04, z + 0.06), (X0 + 0.24, FLOOR - 0.04 - long, z + 0.16), 0.17, Z, rng)


def build_glow(batch, rng):
    """The light of the lantern where it comes out: in the sash of the roof and in the widest joints. It is
    drawn as a colour of its own, because light does not come through the narrow joints of the solid boards."""
    part, amber = batch.part("Glow", "keeper_hut_glow"), (1.0, 0.56, 0.2)

    def pane(points, facing, level, edges=0.45):
        middle = tuple(sum(p[i] for p in points) / 4 for i in range(3))
        corners = points + [middle]
        faces = turned(corners, [(i, (i + 1) % 4, 4) for i in range(4)], facing)
        part.add(corners, faces, [shade(amber, level * edges)] * 4 + [shade(amber, level)])

    def on_roof(x, z, up=0.05):
        return x, roof_y(x) + up, z
    x0, x1, z0, z1 = SKY
    half = (z0 + z1) / 2
    for a, b, level in ((z0, half, 0.5), (half, z1, 0.62)):
        pane([on_roof(x0, a), on_roof(x1, a), on_roof(x1, b), on_roof(x0, b)], Y, level)
    # Joints of the roof, seen from the gallery: just above the boards, hardly wider than a finger.
    for x, z, long, wide, level in ((-9.3, -94.52, 0.5, 0.012, 0.4), (-8.35, -95.52, 0.34, 0.01, 0.34), (-7.95, -94.5, 0.3, 0.014, 0.42), (-9.1, -95.05, 0.26, 0.009, 0.3)):
        pane([on_roof(x, z, 0.046), on_roof(x + long, z, 0.046), on_roof(x + long, z + wide, 0.046), on_roof(x, z + wide, 0.046)], Y, level, 0.6)
    # Joints of the walls, seen from the bank and from the gangway.
    for a, y0, y1, wide, level in ((DOOR[1] + 0.1, 3.5, 4.4, 0.009, 0.42), (DOOR[0] - 0.2, 3.9, 4.7, 0.008, 0.36), (WINDOW[1] + 0.13, 3.3, 3.9, 0.01, 0.4)):
        pane([FRONT(a, y0, BOARD + 0.003), FRONT(a + wide, y0, BOARD + 0.003), FRONT(a + wide, y1, BOARD + 0.003), FRONT(a, y1, BOARD + 0.003)], FRONT.normal, level, 0.6)
    for x, y, long, wide, level in ((-9.5, 3.86, 0.5, 0.01, 0.4), (-8.3, 4.33, 0.6, 0.009, 0.44), (-9.2, 4.62, 0.4, 0.01, 0.36), (-8.5, 3.55, 0.3, 0.012, 0.32)):
        pane([FAR_SIDE(x, y, BOARD + 0.003), FAR_SIDE(x + long, y, BOARD + 0.003), FAR_SIDE(x + long, y + wide, BOARD + 0.003), FAR_SIDE(x, y + wide, BOARD + 0.003)], FAR_SIDE.normal, level, 0.6)


# --- Afterwards --------------------------------------------------------------------------

def build_remains(batch, rng):
    """Boards of the hut that float: seven different ones, each around its own middle, which lies on the water.
    They are pale, so that they are seen on the dark water."""
    def lies(name, x, z):
        # Built at the height of the roof: what is made low down gets the green of the water.
        batch.set_origin(name, (x, KEEPER_HIGH[1], z))
        return Frame((x, KEEPER_HIGH[1], z), rng.uniform(-0.6, 0.6))

    def straight(name, f, half, wide, shift=0.0, painted=False, thick=BOARD):
        plank(batch, name, f(-half, 0.004, shift), f(half, 0.004, shift), wide, Y, rng, thick, painted, 5, (PALE,))
    f = lies("Board1", 0.0, 0.0)                    # a long one from the roof, broken at one end
    straight("Board1", f, 1.05, 0.21)
    splinters(batch.part("Board1", "wood"), f(1.05, 0.004, 0.0), f.x, (0.18, BOARD), rng, 0.3, 9)
    f = lies("Board2", 1.5, 1.1)                    # three boards that a lath still holds together
    for i, half in enumerate((0.62, 0.7, 0.45)):
        straight("Board2", f.moved((i - 1) * 0.06, 0, 0), half, 0.17, (i - 1) * 0.18)
    plank(batch, "Board2", f(0.2, 0.032, -0.3), f(0.24, 0.032, 0.3), 0.07, Y, rng, 0.03)
    f = lies("Board3", -1.6, 0.7)                   # painted, from a door
    straight("Board3", f, 0.72, 0.2, 0.0, True)
    f = lies("Board4", -0.7, -1.3)                  # a post
    timber(batch.part("Board4", "wood_dark"), f(-0.75, -0.03, 0), f(0.7, -0.02, 0), 0.12, 0.12, worn(PALE, 5.0), Y, 0.012, 5)
    splinters(batch.part("Board4", "wood"), f(0.7, -0.02, 0), f.x, (0.1, 0.1), rng, 0.34, 9)
    f = lies("Board5", 1.3, -0.9)                   # the sash of the window
    for a, b in (((-0.42, -0.34), (0.42, -0.34)), ((-0.42, 0.34), (0.42, 0.34)), ((-0.42, 0.0), (0.42, 0.0)), ((-0.42, -0.34), (-0.42, 0.34)), ((0.42, -0.34), (0.42, 0.34)), ((0.0, -0.34), (0.0, 0.34))):
        timber(batch.part("Board5", "wood"), f(a[0], 0.006, a[1]), f(b[0], 0.006, b[1]), 0.045, 0.045, worn(PALE, 3.0), Y, 0.006, 2)
    f = lies("Board6", -2.2, -0.7)                  # a short one with nails in it
    straight("Board6", f, 0.38, 0.16)
    for x in (-0.31, -0.27, 0.3):
        beam(batch.part("Board6", "rust"), f(x, 0.0, 0.03), f(x + 0.012, 0.07, 0.034), 0.006, 0.006, IRON)
    f = lies("Board7", 2.6, 0.2)                    # one with a rag of the oilcloth
    straight("Board7", f, 0.85, 0.15)
    phase = rng.uniform(0, 6)

    def rag(u, v):
        x, z = lerp(-0.5, 0.15, u) + 0.05 * math.sin(6 * v + phase), lerp(-0.06, 0.62, v)
        return f(x, 0.022 - 0.02 * smoothstep(0.2, 0.5, v) + 0.012 * math.sin(9 * u + 4 * v + phase), z), shade(CLOTH, 0.85 + 0.2 * math.sin(9 * u + 4 * v + phase))
    grid(batch.part("Board7", "raincoat"), rag, steps(0, 1, 0.1), steps(0, 1, 0.1))


PIECES = ("RoofFar", "RoofNear", "WallFar", "WallNear", "WallFront", "Inside", "CribFar", "CribFront", "CribNear")


def build(batch, rng_of):
    for number, make in enumerate((build_far_wall, build_near_wall, build_front, build_roof, build_floor_frame, build_crib, build_stays, build_stumps, build_glow)):
        make(batch, rng_of(number))
