"""Old boards nailed over bad places of the end walls, and what hangs and stands before them.

Two of these places hide a way. The boards before the upper walkway belong to the leaf of its door
and move with it, so zone_7.py builds them with the functions here, and this file adds what stays:
the beam above them, the boards on both sides, the shelf and the washing. Before the hole through
which one drops out of zone 5 hangs a sailcloth. The first bricks that fall out of it tear the cloth
down, so it belongs to the model of thin_brickwork.py, and only its pole is here. The other places have
nothing behind them. They are there so that no single one attracts attention."""

import math
import random

import common

from . import cloth, furniture as fu, laundry
from .geo import Frame, beam, cross, dot, grid, lerp, mix, shade, smoothstep, spread, sub, tint, tube
from .homes import chunk_of

END_Z = common.LAYOUT["hall"]["length"] / 2
DOOR = common.LAYOUT["openings"]["upper_walkway"]
HOLE = common.LAYOUT["openings"]["way_out_of_zone_5"]

# The boards that move with the leaf: how far they reach to both sides of the doorway's middle, and
# from where to where above its floor. They end above the landing and below the beam.
FRONT_HALF, FRONT_LOW, FRONT_HIGH = 1.0, 0.018, 2.63
# How far the front of these boards stands out from the wall of the hall. The stone frame of the
# doorway stands out by 0.2 m, and the leaf passes before it.
FRONT_OUT = 0.40
BEAM_Y = DOOR["y"] + 2.735
# The boards beside the front that lie over it end before the doorway begins.
OVER_THE_FRONT_X = DOOR["x"] - DOOR["width"] / 2 - 0.04

DUST = (0.62, 0.60, 0.55)
THICK = 0.026


def old_wood(rng):
    """The tint of a board that has been damp for years: dark, and some of them grey with dust."""
    return shade(mix(fu.wood(rng), DUST, rng.uniform(0.0, 0.7)), rng.uniform(0.75, 1.25))


def bent_nail(kit, at, x, y, out, rng):
    """A nail that was beaten flat and has not gone in."""
    a, reach = rng.uniform(0, math.tau), rng.uniform(0.018, 0.034)
    bend = (x + 0.4 * reach * math.cos(a), y + 0.4 * reach * math.sin(a))
    tube(kit("rust"), [at(x, y, out - 0.004), at(*bend, out + 0.012), at(x + reach * math.cos(a), y + reach * math.sin(a), out + 0.006)],
         0.0032, 4, (0.62, 0.52, 0.46))


def nail(kit, at, x, y, out, rng):
    if rng.random() < 0.3:
        bent_nail(kit, at, x, y, out, rng)
        return
    r = rng.uniform(0.006, 0.009)
    ring = [at(x + r * math.cos(t), y + r * math.sin(t), out) for t in (k * math.tau / 6 for k in range(6))]
    kit("rust").add(ring + [at(x, y, out + 0.6 * r)], [(i, (i + 1) % 6, 6) for i in range(6)], (0.66, 0.56, 0.5), True)


def board(kit, at, a, b, height, out, rng, thick=THICK):
    """A board whose back lies `out` from the wall, between two places (along, up), with its nails."""
    middle = out + thick / 2
    # Some come from newer things: their wood is lighter, but as dirty as the rest.
    material, dirt = ("wood", 0.5) if rng.random() < 0.4 else ("wood_dark", 1.0)
    beam(kit(material), at(a[0], a[1], middle), at(b[0], b[1], middle), thick, height, shade(old_wood(rng), dirt), 0.004)
    length = math.dist(a, b)
    for end, along in ((a, 0.06), (b, 1 - 0.06)):
        for side in (-1, 1):
            t = along + rng.uniform(-0.02, 0.02) if length > 0.6 else (0.12 if end is a else 0.88)
            if rng.random() < 0.88:
                nail(kit, at, lerp(a[0], b[0], t), lerp(a[1], b[1], t) + side * height * rng.uniform(0.2, 0.34), out + thick, rng)


def rows(kit, at, x0, x1, y0, y1, out, rng, ragged=(0.06, 0.06), crooked=0.022):
    """Boards one above the other, each with a tilt and a length of its own. `ragged` is how far
    their ends lie apart on both sides. Returns the heights of the joints between them."""
    joints, y = [], y0
    while y < y1 - 0.02:
        height = min(rng.uniform(0.12, 0.23), y1 - y)
        if y1 - y - height < 0.09:
            height = y1 - y
        edge = [0.0 if y == y0 or y + height >= y1 else rng.uniform(-crooked, crooked) for _ in range(2)]
        a = (x0 + rng.uniform(0, ragged[0]), y + height / 2 + edge[0])
        b = (x1 - rng.uniform(0, ragged[1]), y + height / 2 + edge[1])
        lift, seen = rng.uniform(0, 0.006), height - rng.uniform(0.004, 0.016)
        if b[0] - a[0] > 1.3 and rng.random() < 0.45:
            # Two pieces that were too short for the whole way.
            t = rng.uniform(0.3, 0.7)
            middle = (lerp(a[0], b[0], t), lerp(a[1], b[1], t))
            board(kit, at, a, (middle[0] - 0.004, middle[1]), seen, out + lift, rng)
            board(kit, at, (middle[0] + 0.004, middle[1] + rng.uniform(-0.01, 0.01)), b, seen, out + rng.uniform(0, 0.006), rng)
        else:
            board(kit, at, a, b, seen, out + lift, rng)
        y += height
        joints.append(y)
    return joints[:-1]


def across(kit, at, places, out, rng):
    """Later boards, nailed over the rows wherever something had come loose: (x, y, x, y, height)."""
    for x0, y0, x1, y1, height in places:
        board(kit, at, (x0, y0), (x1, y1), height, out, rng)


def patch(kit, at, x0, x1, y0, y1, rng, over):
    """A closed place with nothing behind it: rows of boards on the wall and some across them."""
    # The boards lie on two battens, which level out the wall.
    for x in (x0 + 0.14, x1 - 0.14):
        beam(kit("wood_dark"), at(x, y0 + 0.03, 0.02), at(x, y1 - 0.03, 0.02), 0.08, 0.1, old_wood(rng))
    darkness(kit, at, (x0 + 0.08, x1 - 0.08), (y0 + 0.02, y1 - 0.02), 0.058)
    rows(kit, at, x0, x1, y0, y1, 0.06, rng, (0.14, 0.14), 0.03)
    across(kit, at, over, 0.093, rng)


def darkness(kit, at, along, up, out):
    """A dark sheet behind the joints, so that neither light nor brickwork shows there."""
    corners = [at(x, y, out) for x, y in ((along[0], up[0]), (along[1], up[0]), (along[1], up[1]), (along[0], up[1]))]
    ahead = sub(at(0, 0, 1), at(0, 0, 0))
    faces_hall = dot(cross(sub(corners[1], corners[0]), sub(corners[2], corners[0])), ahead) > 0
    kit("wood_dark").add(corners, [(0, 1, 2, 3) if faces_hall else (3, 2, 1, 0)], (0.05, 0.045, 0.04))


# --- What hangs on nails --------------------------------------------------------------------

def coil(kit, at, x, y, out, rng, size=0.17):
    """Rope in many turns on one nail. Its weight pulls it long."""
    colour = shade(fu.cord(rng), 0.72)
    tube(kit("rust"), [at(x, y, out - 0.02), at(x, y + 0.004, out + 0.06), at(x, y + 0.022, out + 0.066)], 0.006, 5, (0.6, 0.5, 0.44))
    for turn in range(7):
        r, drop = size * rng.uniform(0.86, 1.1), rng.uniform(0.0, 0.05)
        path = []
        for t in spread(0, math.tau, 16):
            wide = math.sin(t) * r * (0.62 - 0.3 * math.cos(t))
            path.append(at(x + wide + 0.004 * (turn - 3), y + 0.012 - (1.15 * r + drop) * (1 - math.cos(t)), out + 0.012 + 0.007 * (turn % 4) + 0.008 * abs(math.sin(t))))
        tube(kit("rope"), path, 0.0085, 5, tint(rng, colour, 0.1), caps=False)
    # The end of the rope holds the turns together.
    for k in range(4):
        level = y - 0.16 - 0.018 * k
        tube(kit("rope"), [at(x + 0.052 * math.cos(t), level + 0.004 * math.sin(t), out + 0.024 + 0.03 * math.sin(t)) for t in spread(0, math.tau, 8)],
             0.0085, 5, tint(rng, colour, 0.1), caps=False)


def empty_sack(kit, at, x, y, out, rng, width=0.34, length=0.56):
    """A limp sack that hangs by two corners of its hem, flat against the boards."""
    base = shade(tint(rng, tuple(p * q for p, q in zip(rng.choice(cloth.SAILCLOTH[1:5]), fu.HESSIAN)), 0.1), 0.62)
    wave, lower = rng.uniform(0, 6), rng.uniform(-0.05, 0.05)
    for side in (-1, 1):
        nx, ny = x + side * width * 0.42, y + side * lower
        tube(kit("rust"), [at(nx, ny, out - 0.02), at(nx, ny + 0.004, out + 0.042), at(nx, ny + 0.016, out + 0.046)], 0.0055, 5, (0.6, 0.5, 0.44))

    def surface(u, v):
        s = 2 * u - 1
        # Between the nails the hem sags, and the cloth below it falls in folds toward them.
        sag = 0.075 * (1 - s * s) * (1 - v) ** 1.5
        fold = math.cos(s * 6.5 + wave) * (0.35 + 0.65 * v) + 0.5 * math.cos(s * 13 + 2.6 * wave + 3 * v)
        wide = width / 2 * (0.86 + 0.14 * math.sin(math.pi * v)) * (1 + 0.03 * math.sin(9 * v + wave))
        drop = length * v * (1 + 0.05 * math.sin(3.1 * s + wave) + 0.05 * s)
        depth = 0.02 + 0.02 * (1 - abs(s) ** 3) * (0.4 + v) + 0.009 * fold
        dirt = smoothstep(0.35, 1.0, v + 0.15 * math.sin(4 * s + wave))
        return at(x + s * wide, y + s * lower - sag - drop, out + depth), shade(base, (0.86 + 0.14 * fold) * (1 - 0.5 * dirt))
    grid(kit("sailcloth"), surface, spread(0, 1, 16), spread(0, 1, 8))


def bunch(kit, at, x, y, out, rng, colour, count=16, length=0.34):
    """Dried herbs or roots, tied together and hung with their heads down."""
    tube(kit("rust"), [at(x, y, out - 0.02), at(x, y, out + 0.045)], 0.005, 4, (0.6, 0.5, 0.44))
    for _ in range(count):
        a, open_by = rng.uniform(0, math.tau), rng.uniform(0.2, 1.0)
        reach, own = 0.075 * open_by, length * rng.uniform(0.7, 1.1)
        sx, so = reach * math.cos(a), 0.034 + 0.026 * open_by * math.sin(a)
        tube(kit("rope"), [at(x + 0.004 * math.cos(a), y - 0.02, out + 0.03), at(x + 0.3 * sx, y - 0.4 * own, out + 0.5 * (0.03 + so)), at(x + sx, y - own, out + so)],
             [0.0035, 0.004, rng.uniform(0.007, 0.013)], 4, tint(rng, colour, 0.18))
    tube(kit("rope"), [at(x + 0.013 * math.cos(t), y - 0.075, out + 0.032 + 0.013 * math.sin(t)) for t in spread(0, math.tau, 6)], 0.006, 4, (0.5, 0.43, 0.33), caps=False)


# --- The places in the hall -----------------------------------------------------------------

def build(batch):
    _beside_the_door(batch)
    _before_the_hole(batch)
    rng = random.Random(941)
    for end, x0, x1, y0, y1, over in (
            (-1, -6.15, -4.55, 5.95, 7.75, [(-6.05, 6.35, -4.7, 6.75, 0.15), (-5.95, 7.35, -4.95, 7.2, 0.13)]),
            (-1, 4.3, 5.7, 2.9, 4.45, [(4.35, 3.4, 5.6, 3.25, 0.16)]),
            (-1, 1.9, 3.3, 9.25, 10.55, [(2.0, 10.2, 3.2, 9.75, 0.14)]),
            (1, -6.0, -4.5, 5.9, 7.45, [(-5.9, 6.3, -4.6, 6.55, 0.15), (-5.7, 7.1, -4.7, 6.95, 0.12)])):
        kit = fu.Kit(batch, f"Boards_{chunk_of(end * (END_Z - 1))}")
        at = _wall(end)
        patch(kit, at, x0, x1, y0, y1, rng, over)
        hung = (x0 + x1) / 2 + rng.uniform(-0.3, 0.3)
        if y0 > 5 and y0 < 8:
            coil(kit, at, hung, y1 - 0.25, 0.12, rng)
        else:
            empty_sack(kit, at, hung, y1 - 0.2, 0.12, rng)


def _wall(end):
    """A place on an end wall: along x, up, and out into the hall."""
    return lambda x, y, out: (x, y, end * (END_Z - out))


def _beside_the_door(batch):
    """What stays when the boards before the upper walkway move away to the right."""
    rng = random.Random(937)
    at, kit = _wall(DOOR["end"]), fu.Kit(batch, f"Boards_{chunk_of(-END_Z)}")
    middle, floor = DOOR["x"], DOOR["y"]
    low, high = floor + FRONT_LOW, floor + FRONT_HIGH
    left = middle - FRONT_HALF
    timber = kit("wood_dark")
    # The beam, which rests on ends of timber let into the wall.
    beam(timber, at(0.8, BEAM_Y, 0.30), at(5.75, BEAM_Y - 0.03, 0.30), 0.18, 0.15, shade(fu.OLD_WOOD[2], 0.55), 0.012)
    for x in (1.0, 2.55, 4.05, 5.6):
        beam(timber, at(x, BEAM_Y + 0.105, -0.08), at(x, BEAM_Y + 0.10, 0.44), 0.12, 0.075, old_wood(rng), 0.006)
    # Below the boards, on both sides of the landing: timbers along the wall, as high as its floor.
    for x0, x1 in ((0.72, 1.9), (3.5, 4.0)):
        beam(timber, at(x0, floor - 0.09, 0.2), at(x1, floor - 0.09, 0.2), 0.4, 0.18, shade(old_wood(rng), 0.8), 0.008)
    # Left of the front: boards on posts of their own. The later ones among them lie over the edge of the
    # front, each as far as it is long, so that no line shows where the one begins and the other ends.
    for x in (0.93, 1.5):
        beam(timber, at(x, low - 0.1, 0.12), at(x, BEAM_Y - 0.06, 0.12), 0.30, 0.09, old_wood(rng))
    darkness(kit, at, (0.9, left - 0.02), (low, high), 0.29)
    rows(kit, at, 0.72, left - 0.03, low - 0.06, high, 0.30, rng, (0.2, 0.0), 0.02)
    beam(timber, at(1.52, low, 0.367), at(1.52, high, 0.367), 0.08, 0.10, old_wood(rng))
    y = low + 0.01
    while y < high - 0.1:
        height = rng.uniform(0.11, 0.2)
        board(kit, at, (rng.uniform(0.76, 1.42), y + height / 2 + rng.uniform(-0.03, 0.03)),
              (rng.uniform(left + 0.03, OVER_THE_FRONT_X), y + height / 2 + rng.uniform(-0.03, 0.03)), height, FRONT_OUT + 0.006, rng)
        y += height + rng.choice((-0.02, 0.01, 0.05, 0.12))
    # Behind both edges of the front a post hides the stone frame of the doorway and the wall beside it.
    # The left one ends behind the boards of the front, the right one behind the leaf that passes it.
    beam(timber, at(left + 0.06, low, 0.255), at(left + 0.06, high, 0.255), 0.10, 0.24, shade(old_wood(rng), 0.7))
    beam(timber, at(middle + 1.0, low, 0.155), at(middle + 1.0, high, 0.155), 0.10, 0.17, shade(old_wood(rng), 0.7))
    # Right of it: boards on the wall itself, below and above its stone course. The front passes over them.
    for y0, y1, x1 in ((floor + 0.02, floor + 0.46, 4.65), (floor + 0.98, floor + 2.62, 4.95)):
        darkness(kit, at, (middle + 1.0, x1 - 0.3), (y0 + 0.02, y1 - 0.02), 0.055)
        rows(kit, at, middle + 1.0, x1, y0, y1, 0.058, rng, (0.0, 0.34), 0.025)
    _shelf(kit, at, floor, rng)
    # Washing on a rope between two arms of the beam, over the depth beside the landing.
    a, b = (3.78, BEAM_Y + 0.05, -END_Z + 0.86), (5.62, BEAM_Y + 0.02, -END_Z + 0.82)
    for x, _, z in (a, b):
        beam(timber, (x, BEAM_Y + 0.105, -END_Z + 0.2), (x, BEAM_Y + 0.10, z + 0.08), 0.07, 0.07, old_wood(rng), 0.005)
    laundry.line(kit, random.Random(7), a, b, 0.02, 0.97)


def _shelf(kit, at, floor, rng):
    """Two sacks and a jar on a board left of the landing, where one reaches them over its rope."""
    y, x0, x1 = floor + 0.36, 0.84, 1.58
    board(kit, at, (x0, y), (x1, y), 0.03, 0.33, rng, thick=0.33)
    for x in (x0 + 0.1, x1 - 0.1):
        beam(kit("wood_dark"), at(x, y - 0.26, 0.33), at(x, y - 0.02, 0.6), 0.04, 0.04, old_wood(rng))
    for x, out, r, h in ((1.03, 0.49, 0.145, 0.42), (1.34, 0.48, 0.125, 0.33)):
        fu.sack(kit, Frame(at(x, y + 0.014, out), rng.uniform(0, 6)), rng, r, h)


def _before_the_hole(batch):
    """The pole of a heavy sailcloth, as old as the boards."""
    rng = random.Random(953)
    at, kit = _wall(HOLE["end"]), fu.Kit(batch, f"Boards_{chunk_of(-END_Z)}")
    y, x0, x1 = _pole_of_the_cloth()
    tube(kit("wood_dark"), [at(x0 - 0.12, y, 0.33), at(x1 + 0.12, y - 0.02, 0.33)], 0.032, 7, old_wood(rng))
    for x in (x0 + 0.03, x1 - 0.03):
        beam(kit("wood_dark"), at(x, y - 0.03, -0.08), at(x, y - 0.03, 0.40), 0.07, 0.06, old_wood(rng))


def _pole_of_the_cloth():
    """Its height and the places along x between which the cloth hangs."""
    return HOLE["y"] + HOLE["height"] + 0.5, HOLE["x"] - 1.12, HOLE["x"] + 1.12


def hang_before_the_hole(kit):
    """The sailcloth itself. Returns the middle of its upper edge."""
    rng, at = random.Random(954), _wall(HOLE["end"])
    y, x0, x1 = _pole_of_the_cloth()
    colours = [shade(cloth.pick(rng, cloth.SAILCLOTH[1:5]), 0.42) for _ in range(3)]
    curtain = cloth.Hanging(rng, lambda t: at(lerp(x0, x1, t), y - 0.02 * t, 0.33), 0.0, 1.0, (0.0, 0.0, -HOLE["end"]),
                            2.62, 13, 0.085, colours, grime=0.7, hem=0.07)
    curtain.build([kit("sailcloth")] * len(colours))
    return at((x0 + x1) / 2, y, 0.33)
