"""The guard footbridge: a brick chamber over the canal between the entrance tunnel and the hall.

Shallow brick arches between iron beams carry its ceiling. A wall with the opening of the gate cuts
it in two, and a round arch leads into the tunnel stub of the hall. Over the canal lies the timber
deck of the residents, with the platform of the guard and his things. The canal ends below the mouth
of the entrance tunnel at a wall of ashlar, and its water leaves through the left side wall: under a
brick arch and between iron bars into a round drain that bends away into the dark.

The script also works out how the water runs there and writes it to level/outlet_current.json.

All sizes come from the blocks of the zone, which stay as the solid ground. Whatever stands out
from a block by more than a few centimetres lies where no body gets: above 2.2 m, over the bench of
the guard, or in the narrow gaps beside it."""

import json
import math
import pathlib
import random
import sys

import bpy
import numpy as np

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402
import zone_blocks  # noqa: E402
from hall_structure import (Part, arch_outline, circle_outline, grid_triangles, inside, perlin,  # noqa: E402
                            pieces, polygon, sheet, smoothstep, spread, strip, triangulate, tube, unit)
from outlet.current import Current  # noqa: E402
from props import cloth, furniture, geo  # noqa: E402

ZONE = zone_blocks.read("zone_2_footbridge")
TUNNEL = zone_blocks.read("zone_1_tunnel")
BELL_ROOM = zone_blocks.read("zone_4_bell_room")
BLOCKS = ZONE.blocks

# The chamber.
HALF = float(BLOCKS["Walls/WallRight"].low[0])
CEILING_Y = float(BLOCKS["Walls/Ceiling"].low[1])
BED_Y = float(BLOCKS["Floor/Bed"].high[1])
FOOT_Y = BED_Y - 0.55        # walls start below the silt and the stream in it
TOP_Y = CEILING_Y + 0.03     # and end behind the brick arches of the ceiling
START_Z = float(BLOCKS["Walls/TunnelEndLeft"].low[2])
GATE_Z0, GATE_Z1 = (float(BLOCKS["Walls/GateLintel"].low[2]), float(BLOCKS["Walls/GateLintel"].high[2]))
ARCH_Z0, ARCH_Z1 = (float(BLOCKS["Walls/ArchTop"].low[2]), float(BLOCKS["Walls/ArchTop"].high[2]))
# The opening of the gate.
GATE_HALF = float(BLOCKS["Walls/GateWallRight"].low[0])
GATE_TOP = float(BLOCKS["Walls/GateLintel"].low[1])
LEAF_SLOT = 0.05             # half the width of the slot that takes in the leaf
# The round tunnel of the hall behind the arch.
STUB_R = common.LAYOUT["hall"]["tunnel_radius"]
STUB_Y = common.LAYOUT["hall"]["quay_y"]
# The entrance tunnel at its lower end.
TUNNEL_HALF = float(TUNNEL.blocks["Walls/WallRightLower"].low[0])
TUNNEL_TOP = float(TUNNEL.blocks["Walls/CeilingSlope"].low[1])
# The deck.
DECK = BLOCKS["Floor/Deck"]
DECK_Y = float(DECK.high[1])
DECK_HALF = float(DECK.high[0])
DECK_END_Z = float(BLOCKS["Connections/DeckToHall"].low[2])
PLATFORM = BLOCKS["Floor/GuardPlatform"]
BENCH = BLOCKS["Props/GuardBench"]
PLANK = 0.045
BEAM_LOW = DECK_Y - 0.25     # underside of the timbers that carry the deck

BRICK, COURSE = 0.26, 0.075  # a brick with its joint, as the brick material lays them
# Dressed stones are single pieces, so their material draws no joints.
STONE = "zone_2_stone"
RING = 0.25                  # height of the bricks on edge in an arch
# Iron beams of the ceiling: z. The brick arches between them spring from their lower flanges.
BEAMS = [float(z) for z in np.linspace(GATE_Z1, START_Z, 6)[1:-1]] + [(GATE_Z0 + ARCH_Z1) / 2]
BEAM_Y = CEILING_Y - 0.36    # underside of the beams
SPRING_Y = BEAM_Y + 0.025
CROWN_Y = CEILING_Y - 0.02
# Bricked-up arches in the side walls: z, radius, height of the spring line.
BLIND_Z, BLIND_R, BLIND_Y = 33.7, 1.1, 1.05
BLIND_DEPTH = 0.09
COURSE_Y = (0.12, 0.33)      # stone course above the water line
# Places where the face of the brickwork has fallen out: side, z, y, width, height.
FALLEN = [(-1, 31.0, 2.35, 0.9, 0.5), (-1, 35.7, 1.1, 0.7, 0.6), (-1, 27.8, 1.9, 0.6, 0.7),
          (1, 32.0, 2.75, 0.8, 0.4), (1, 35.5, 2.2, 0.6, 0.7), (1, 27.6, 1.0, 0.7, 0.5)]
FALLEN_DEPTH = 0.07
PIPE = (1, 0.7, 0.1)       # the pipe in the bricked-up arch: side, y, radius

# The outlet of the canal: the arch in the other side wall, opposite to the pipe. The solid block of
# the wall stays, so all of it lies behind the face of the wall.
OUTLET = -1
SILL_Y = FOOT_Y + 0.05       # its opening goes down to below the silt
BARS_OUT = -0.2              # the middle of the bars, behind the face of the wall
BAR, BAR_GAP = 0.048, 0.2    # thickness of the bars, and the distance of their middles
JAMBS = (0.24, 0.36)         # widths of the short and the long stones beside the opening
# The drain: a straight piece, then a bend toward the way that the canal had, so far around that
# nobody sees its end from the chamber. Radius and angle.
DRAIN_STRAIGHT, DRAIN_BEND, DRAIN_ANGLE = 0.9, 2.7, math.radians(118)
DRAIN_LENGTH = DRAIN_STRAIGHT + DRAIN_BEND * DRAIN_ANGLE
DRAIN_INVERT = -1.98
DRAIN_SILT = -1.74
# The stream of a drought comes out under the deck and winds to the outlet: x, z. In front of the
# gate wall it lies as a pool.
STREAM = [(0.0, 26.9), (-0.9, 27.3), (-1.55, 28.2), (-0.9, 28.9), (-0.2, 29.3), (-0.85, 30.2), (-1.75, 31.1), (-2.05, 32.1),
          (-2.3, 33.1), (-2.75, 33.6), (-3.3, 33.7), (-4.0, 33.7)]
STREAM_DEPTH, STREAM_HALF = 0.27, 0.62
# What stays free of rubble: x, z, radius. Matches lie at the first, the others are below rungs.
CLEAR = [(2.5, 27.25, 0.6), (1.6, 28.4, 0.5), (-1.6, 28.4, 0.5), (1.6, 33.5, 0.5), (-1.6, 33.5, 0.5)]

OLD_IRON = (0.8, 0.74, 0.68)
DARK_IRON = (0.55, 0.52, 0.5)


# --- The old masonry ---------------------------------------------------------------------

def settle(a, b, seed):
    """How far a wall has bulged out or sunk in, in metres, within 2 cm."""
    return 0.02 * perlin(a, b, seed, 0.4) + 0.009 * perlin(a, b, seed, 1.3)


# Frames of the walls: a function (along, up, out) gives a point `out` metres before the wall.

def side_wall(side):
    def frame(z, y, out):
        return side * (HALF - settle(z, y, 7 * side) - out), y, z
    return frame


def cross_wall(face_z, toward, even=None):
    """A wall across the canal whose face looks to `toward`, the sign of z. Where `even`, a
    function of (x, y), is 0 the wall has not moved."""
    def frame(x, y, out):
        move = settle(x, y, face_z) * (even(x, y) if even else 1.0)
        return x, y, face_z + toward * (move + out)
    return frame


def beside_gate(x, y):
    return smoothstep(0.05, 0.5, max(abs(x) - GATE_HALF, y - GATE_TOP))


def beside_arch(x, y):
    return smoothstep(0.02, 0.3, math.hypot(x, max(y - STUB_Y, 0)) - STUB_R)


GATE_FRONT = cross_wall(GATE_Z1, 1, beside_gate)   # seen from the tunnel
GATE_BACK = cross_wall(GATE_Z0, -1, beside_gate)   # seen from the hall
ARCH_WALL = cross_wall(ARCH_Z1, 1, beside_arch)
# A finger before the ends of the blocks of the entrance tunnel, whose model may show them too.
START_WALL = cross_wall(START_Z - 0.012, -1, lambda x, y: 0.0)

# Rust that has run down a wall: point at the top, half width, length.
STREAKS = [((side * HALF, SPRING_Y - 0.1, z), 0.16, 1.5) for z in BEAMS for side in (-1, 1)] + \
          [((PIPE[0] * HALF, PIPE[1], BLIND_Z), 0.17, 1.2)] + \
          [((OUTLET * HALF, 0.35, BLIND_Z + s * (BLIND_R + 0.05)), 0.1, 0.9) for s in (-1, 1)]


def look(p):
    """Tint of old masonry: blotches, dirt in the corners, darkness under the deck, soot above the
    lantern and rust below the ironwork. Algae, salts and damp come from the material."""
    x, y, z = map(float, p)
    shade = 0.93 + 0.13 * perlin(x, y, z, 0.35) + 0.1 * perlin(x, y, z, 1.2)
    walls = sorted((HALF - abs(x), abs(CEILING_Y - y), abs(START_Z - z), abs(GATE_Z1 - z), abs(GATE_Z0 - z),
                    abs(ARCH_Z1 - z)))
    # The nearest wall is the one that the point lies on.
    shade *= 1 - 0.42 * smoothstep(0.7, 0.0, walls[1]) - 0.15 * smoothstep(0.8, 0.0, walls[2])
    if y < DECK_Y:
        shade *= 1 - 0.45 * smoothstep(DECK_HALF + 0.7, DECK_HALF - 0.3, abs(x))
    shade *= 1 - 0.25 * smoothstep(0.2, -1.2, y)
    lantern = math.dist((x, y * 0.6, z), (0.0, 3.9 * 0.6, 29.4))
    shade *= 1 - 0.6 * smoothstep(1.3, 0.1, lantern) * smoothstep(3.0, 3.6, y)
    tint = np.full(3, shade)
    for (sx, sy, sz), width, length in STREAKS:
        away = math.hypot(x - sx, z - sz)
        if away < width and sy - length < y < sy + 0.1:
            wander = 0.7 + 0.6 * perlin(x * 6, y, z * 6, 0.8)
            strength = smoothstep(width, width * 0.2, away) * smoothstep(sy - length, sy, y) * wander
            tint = tint * (1 - np.array([0.5, 0.68, 0.8]) * min(max(strength, 0.0), 1.0))
    return tint


def looks(factor):
    """The tint of a point times a number or a colour."""
    return lambda p: look(p) * factor


def slimy(p):
    """What the algae leave of the colour of a stone. Bricks get theirs from the material."""
    x, y, z = map(float, p)
    slime = smoothstep(0.75, -0.25, y + 0.5 * perlin(x, y, z, 1.1))
    return 1 - np.array([0.55, 0.42, 0.68]) * slime


def tint_of(material, factor):
    return (lambda p: look(p) * slimy(p) * factor) if material == STONE else looks(factor)


def mottled(rng, level=0.9, amount=0.13):
    """A tint for a single brick or stone."""
    shade = level + rng.uniform(-amount, amount)
    return np.array([shade, shade * rng.uniform(0.95, 1.0), shade * rng.uniform(0.9, 1.0)])


def block(part, place, a, b, c, material, tint, chamfer=0.01, closed=False):
    """A stone or brick given by ranges along, up and out in a frame. The side in the wall stays
    open, unless the block is `closed` because people also see it from behind."""
    (a0, a1), (b0, b1), (c0, c1), h = a, b, c, chamfer

    def ring(inset, out):
        return [np.array(place(s, t, out)) for s, t in
                ((a0 + inset, b0 + inset), (a1 - inset, b0 + inset), (a1 - inset, b1 - inset), (a0 + inset, b1 - inset))]

    back, shoulder, front = ring(0, c0), ring(0, c1 - h), ring(h, c1)
    centre = np.mean(back + shoulder, axis=0)
    shaded = tint_of(material, tint)

    def face(points, shades, normals=None):
        shade_of = {tuple(p): f for p, f in zip(points, shades)}
        polygon(part, points, material, np.mean(points, axis=0) - centre,
                lambda p: shaded(p) * shade_of[tuple(p)], normals)

    def normal_of(points):
        n = unit(np.cross(points[1] - points[0], points[2] - points[0]))
        return n if np.dot(n, np.mean(points, axis=0) - centre) > 0 else -n

    ahead = normal_of(front)
    face(front, [1.0] * 4)
    # Dirt gathers in the joints between stones.
    joint = 0.45 if material == STONE else 0.8
    if closed:
        face(back, [0.8] * 4)
    for i in range(4):
        j = (i + 1) % 4
        side = [back[i], back[j], shoulder[j], shoulder[i]]
        face(side, [0.8 if closed else 0.5] * 2 + [joint] * 2)
        sideways = normal_of(side)
        face([shoulder[i], shoulder[j], front[j], front[i]], [joint] * 2 + [1.0] * 2, [sideways, sideways, ahead, ahead])


def arch_ring(part, frame, a, b, radius, front, back, rng, arc=(0.0, math.pi), height=RING - 0.01, level=0.9):
    """Bricks on edge around a round head. `arc` is its first angle and its sweep."""
    count = int(round(arc[1] * radius / COURSE))
    scale = radius + height / 2  # turns angles into metres
    for i in range(count):
        t0, t1 = arc[0] + arc[1] * i / count, arc[0] + arc[1] * (i + 1) / count
        shift = rng.uniform(-0.006, 0.006)

        def place(s, r, out):
            return frame(a + r * math.cos(s / scale), b + r * math.sin(s / scale), out)

        block(part, place, (t0 * scale + 0.004, t1 * scale - 0.004), (radius - 0.01 + shift, radius + height + shift),
              (back, front + rng.uniform(-0.007, 0.007)), "brick_wall", mottled(rng, level, 0.18), 0.008, closed=True)


def wall_sheet(part, frame, outline, holes=(), step=0.22, tint=look):
    """The face of a wall within an outline in (along, up), without the holes."""
    xs, ys = [q[0] for q in outline], [q[1] for q in outline]
    grid = [(float(a), float(b)) for a in spread(min(xs), max(xs), step)[1:-1] for b in spread(min(ys), max(ys), step)[1:-1]]
    border = dense(outline, step)
    edge = np.array(border)
    grid = [q for q in grid if inside(outline, *q) and np.min(np.hypot(*(edge - q).T)) > 0.06]
    flat, triangles = triangulate(border, [dense(hole, step) for hole in holes], grid)
    toward = np.array(frame(*flat[0], 1.0)) - np.array(frame(*flat[0], 0.0))
    sheet(lambda _z: part, [frame(a, b, 0.0) for a, b in flat], triangles, "brick_wall", lambda _p: toward, tint)


def dense(outline, step):
    """The same outline with points at most `step` apart."""
    result = []
    for (x0, y0), (x1, y1) in zip(outline, outline[1:] + outline[:1]):
        count = max(int(math.ceil(math.hypot(x1 - x0, y1 - y0) / step - 0.01)), 1)
        result += [(x0 + (x1 - x0) * i / count, y0 + (y1 - y0) * i / count) for i in range(count)]
    return result


def rim(part, frame, path, back, tint, front=0.0):
    """The sides of an opening whose edge is `path`, from `front` to `back`, which is negative. Their
    normals lean out of the wall: wet brick seen along its face would shine in the dark niche."""
    rows = np.array([[frame(a, b, out) for a, b in path] for out in (front, (front + back) / 2, back)])
    middle = rows[1].mean(axis=0)
    toward = np.array(frame(*path[0], 1.0)) - np.array(frame(*path[0], 0.0))
    normals = unit(unit(middle - rows) * 0.35 + toward)
    strip(part, rows, "brick_wall", lambda p: middle - p, looks(tint), normals)


def broken_outline(a, b, width, height, rng):
    """The edge of missing brickwork in (along, up), stepped along the joints of the material."""
    lowest, rows = round((b - height / 2) / COURSE), max(int(height / COURSE), 3)
    left, right = [], []
    for i in range(rows):
        low = (lowest + i) * COURSE
        reach = width / 2 * math.sqrt(1 - ((i + 0.5) / rows * 2 - 1) ** 2)
        if i == 0 or rng.random() < 0.65:
            first = round((a - reach + rng.uniform(-0.1, 0.1)) / BRICK * 2) * BRICK / 2
            last = max(round((a + reach + rng.uniform(-0.1, 0.1)) / BRICK * 2) * BRICK / 2, first + BRICK)
        right += [(last, low), (last, low + COURSE)]
        left += [(first, low), (first, low + COURSE)]
    loop = right + left[::-1]
    return [q for i, q in enumerate(loop) if math.dist(q, loop[i - 1]) > 1e-6]


def broken_place(part, frame, hole):
    """The rough brickwork behind a hole in the face of a wall."""
    loop = hole + hole[:1]
    rim(part, frame, loop, -FALLEN_DEPTH - 0.03, 0.6)

    def deep(a, b, _out):
        return frame(a, b, -FALLEN_DEPTH + 0.025 * perlin(a, 0, b, 3.1))

    toward = np.array(frame(*hole[0], 1.0)) - np.array(frame(*hole[0], 0.0))
    xs, ys = [q[0] for q in hole], [q[1] for q in hole]
    points = [(float(a), float(b)) for a in spread(min(xs), max(xs), 0.15) for b in spread(min(ys), max(ys), 0.15)
              if inside(hole, a, b) and min(math.dist(q, (a, b)) for q in hole) > 0.05]
    flat, triangles = triangulate(hole, [], points)
    sheet(lambda _z: part, [deep(a, b, 0) for a, b in flat], triangles, "brick_wall", lambda _p: toward, looks(0.55))


def stone_course(part, frame, start, stop, section, material, rng, shortest=0.7, longest=1.2, level=0.9):
    """A course of stones along a wall. `section` lists (out, up) from below."""
    cuts = pieces(start, stop, shortest, longest, rng)
    for a0, a1 in zip(cuts, cuts[1:]):
        tint, jitter = mottled(rng, level), rng.uniform(-0.004, 0.004)
        stations = [(a0, 0.02), (a0 + 0.008, 0.0), (a1 - 0.008, 0.0), (a1, 0.02)]
        rows = np.array([[frame(a, up + jitter, out - (sunk if out > 0 else 0)) for out, up in section] for a, sunk in stations])
        ahead = np.array(frame(a0, section[0][1], 1.0)) - np.array(frame(a0, section[0][1], 0.0))
        dirty = {tuple(p) for row in (rows[0], rows[-1]) for p in row}
        colour = tint_of(material, tint)

        def shaded(p, d=dirty, c=colour):
            return c(p) * (0.35 if tuple(p) in d else 1.0)

        for j, ((o0, u0), (o1, u1)) in enumerate(zip(section, section[1:])):
            facing = ahead * (u1 - u0) + np.array([0, 1, 0]) * (o0 - o1)
            strip(part, rows[:, j:j + 2], material, lambda _p, f=facing: f, shaded)


def moss(part, place, a, b, size, rng):
    """A few flat cushions of moss close together, given by a frame and a place in it."""
    for _ in range(rng.randint(3, 6)):
        reach, sides = size * rng.uniform(0.25, 0.6), 6
        u, v = a + rng.gauss(0, size * 0.6), b + rng.gauss(0, size * 0.3)
        height, turn = reach * rng.uniform(0.14, 0.3), rng.uniform(0, 1)
        wobble = [rng.uniform(0.7, 1.25) for _ in range(sides)]
        points = [place(u + reach * r * wobble[j] * math.cos(2 * math.pi * (j + turn) / sides),
                        v + reach * r * wobble[j] * 0.75 * math.sin(2 * math.pi * (j + turn) / sides), up)
                  for r, up in ((1.0, -0.003), (0.6, height * 0.75)) for j in range(sides)] + [place(u, v, height)]
        faces = []
        for j in range(sides):
            k = (j + 1) % sides
            faces += [(j, k, sides + k), (j, sides + k, sides + j), (sides + j, sides + k, 2 * sides)]
        toward = np.array(place(u, v, 1.0)) - np.array(place(u, v, 0.0))
        tint = mottled(rng, 0.85, 0.25)
        sheet(lambda _z: part, points, faces, "moss", lambda _p: toward, lambda p: look(p) * tint)


# --- The chamber -------------------------------------------------------------------------

def build_side_walls(part):
    rng = random.Random(21)
    for side in (-1, 1):
        frame = side_wall(side)
        is_open = side == OUTLET
        niche = arch_outline(BLIND_Z, SILL_Y if is_open else COURSE_Y[1] - 0.05, BLIND_Y, BLIND_R, 0.15)
        if is_open:
            niche = dense(niche, 0.22)
        holes = [niche]
        for where, z, y, width, height in FALLEN:
            if where == side:
                hole = broken_outline(z, y, width, height, rng)
                holes.append(hole)
                broken_place(part, frame, hole)
        wall_sheet(part, frame, [(ARCH_Z1 - 0.1, FOOT_Y), (START_Z + 0.02, FOOT_Y), (START_Z + 0.02, TOP_Y),
                                 (ARCH_Z1 - 0.1, TOP_Y)], holes)
        stretches = [(ARCH_Z1 - 0.05, START_Z + 0.01)]
        if is_open:
            outlet_mouth(part, frame, rng)
            stretches = [(stretches[0][0], BLIND_Z - BLIND_R - 0.1), (BLIND_Z + BLIND_R + 0.1, stretches[0][1])]
        else:
            blind_arch(part, side, frame, niche, rng)
        for z0, z1 in stretches:
            stone_course(part, frame, z0, z1,
                         [(-0.03, COURSE_Y[0]), (0.018, COURSE_Y[0] + 0.012), (0.03, COURSE_Y[0] + 0.05),
                          (0.03, COURSE_Y[1] - 0.05), (0.02, COURSE_Y[1] - 0.035), (-0.03, COURSE_Y[1])], STONE, rng)
        # Two courses of bricks step out under the beams, with teeth of single bricks below.
        for out, low in ((0.035, BEAM_Y - 3 * COURSE), (0.075, BEAM_Y - 2 * COURSE)):
            stone_course(part, frame, ARCH_Z1 - 0.05, START_Z + 0.01,
                         [(-0.02, low), (out - 0.004, low + 0.002), (out, low + 0.008), (out, low + COURSE - 0.008),
                          (-0.02, low + COURSE)], "brick_wall", rng, 0.25, 0.27, 0.85)
        for z in spread(ARCH_Z1 + 0.15, START_Z - 0.15, BRICK):
            if rng.random() > 0.06 and not GATE_Z0 - 0.1 < z < GATE_Z1 + 0.1:
                block(part, frame, (z - 0.055, z + 0.055), (BEAM_Y - 4 * COURSE - 0.03, BEAM_Y - 3 * COURSE), (-0.02, 0.034),
                      "brick_wall", mottled(rng, 0.85), 0.006)
        for z in BEAMS:
            block(part, frame, (z - 0.2, z + 0.2), (BEAM_Y - COURSE, BEAM_Y - 0.002), (-0.02, 0.13), STONE, mottled(rng, 0.85), 0.012)
        for z in spread(ARCH_Z1 + 0.1, START_Z - 0.1, 0.17):
            if rng.random() < 0.55:
                def ledge(a, b, out, s=side):
                    return s * (HALF - 0.012 - b), COURSE_Y[1] - 0.018 + out, a
                if not (is_open and abs(z - BLIND_Z) < BLIND_R + 0.2):
                    moss(part, ledge, z + rng.uniform(-0.08, 0.08), rng.uniform(-0.01, 0.025), rng.uniform(0.03, 0.09), rng)
        for _ in range(26):
            z, y = rng.uniform(ARCH_Z1 + 0.1, START_Z - 0.1), rng.gauss(0.0, 0.09)
            if y < COURSE_Y[0] - 0.02 and not (is_open and abs(z - BLIND_Z) < BLIND_R + 0.15):
                moss(part, frame, z, y, rng.uniform(0.04, 0.12), rng)


def blind_arch(part, side, frame, niche, rng):
    """An old side drain, closed with rough brickwork long ago. A pipe still comes out of it."""
    rim(part, frame, niche + niche[:1], -BLIND_DEPTH - 0.04, 0.75)
    arch_ring(part, frame, BLIND_Z, BLIND_Y, BLIND_R + 0.012, 0.022, -0.03, rng)
    for s in (-1, 1):
        low, high = sorted((BLIND_Z + s * (BLIND_R - 0.02), BLIND_Z + s * (BLIND_R + RING + 0.03)))
        block(part, frame, (low, high), (BLIND_Y - 0.15, BLIND_Y), (-0.14, 0.035), STONE, mottled(rng, 0.88), 0.012)

    def filling(z, y, out):
        x, _, _ = frame(z, y, 0.0)
        return x + side * (BLIND_DEPTH - 0.035 * perlin(z, y, side * 5, 0.9) - out), y, z

    holes = []
    if side == PIPE[0]:
        holes.append(circle_outline(BLIND_Z, PIPE[1], PIPE[2] + 0.035, 14))
    wall_sheet(part, filling, niche, holes, 0.2, lambda p: look(p) * (0.72 + 0.25 * perlin(*map(float, p), 1.6)))
    if side == PIPE[0]:
        centre, axis = np.array([side * (HALF + BLIND_DEPTH), PIPE[1], BLIND_Z]), np.array([-side, 0, 0])
        r = PIPE[2]
        tube(part, centre, axis, [(-0.06, r + 0.045), (0.0, r + 0.045), (0.0, r), (0.1, r), (0.1, r + 0.012), (0.13, r + 0.012),
                                  (0.13, r - 0.012), (-0.05, r - 0.012)], "iron", 14, lambda _p: np.array(DARK_IRON))
        polygon(part, [filling(z, y, -0.04) for z, y in circle_outline(BLIND_Z, PIPE[1], r, 14)], "darkness", axis,
                lambda _p: np.ones(3))


def outlet_mouth(part, frame, rng):
    """The stones beside the opening and two rings of bricks on edge over it."""
    arch_ring(part, frame, BLIND_Z, BLIND_Y, BLIND_R + 0.012, 0.03, -0.12, rng, level=0.98)
    arch_ring(part, frame, BLIND_Z, BLIND_Y, BLIND_R + RING + 0.02, 0.016, -0.03, rng, height=0.12, level=0.86)
    for s in (-1, 1):
        def jamb(a, b, out, turn=s):
            return frame(BLIND_Z + turn * (BLIND_R + a), b, out)

        cuts = pieces(SILL_Y, BLIND_Y - 0.17, 0.28, 0.36, rng)
        for i, (y0, y1) in enumerate(zip(cuts, cuts[1:])):
            block(part, jamb, (-0.012, JAMBS[i % 2]), (y0 + 0.004, y1 - 0.004), (-0.12, 0.028), STONE, mottled(rng, 0.98), 0.012,
                  closed=True)
        block(part, jamb, (-0.03, RING + 0.06), (BLIND_Y - 0.17, BLIND_Y), (-0.13, 0.042), STONE, mottled(rng, 1.0), 0.014, closed=True)


def drain_place(along, aside, y):
    """A point in the drain: metres along its middle from the face of the wall, and to the side
    of the end wall of the canal."""
    x, z = OUTLET * HALF, BLIND_Z
    straight = min(along, DRAIN_STRAIGHT)
    angle = max(along - DRAIN_STRAIGHT, 0.0) / DRAIN_BEND
    r = DRAIN_BEND - aside
    return x + OUTLET * (straight + r * math.sin(angle)), y, z + DRAIN_BEND - r * math.cos(angle)


def drain_half(along, y):
    """Half the width of the drain at a height: upright sides at the mouth, narrower toward the
    bottom further in."""
    deep = min(max((BLIND_Y - y) / (BLIND_Y - DRAIN_INVERT), 0.0), 1.0)
    return BLIND_R * (1 - 0.62 * smoothstep(0.1, 0.9, along) * deep ** 2.4)


def drain_light(along):
    """What the light of the chamber leaves of the brightness of things so far in the drain. The
    lantern shines into it as far as the bend."""
    return math.exp(-max(along - 1.2, 0.0) / 1.5) * smoothstep(DRAIN_LENGTH - 0.1, DRAIN_LENGTH * 0.55, along)


def build_drain(part, bed):
    """The lining of the drain behind the mouth, its silt, and the darkness at its end."""
    rows = []
    head = [(BLIND_R * math.cos(t), BLIND_Y + BLIND_R * math.sin(t)) for t in spread(0, math.pi, 0.14)]
    levels = [float(y) for y in spread(SILL_Y, BLIND_Y, 0.2)][:-1]
    stations = [0.0, 0.12] + [float(a) for a in spread(0.3, DRAIN_LENGTH, 0.2)]
    of_station = {}
    for along in stations:
        settled = smoothstep(0.0, 0.5, along)
        low = SILL_Y + (DRAIN_INVERT - SILL_Y) * settled
        ring = [(0.0, low)]
        ring += [(drain_half(along, y), y) for y in levels] + head
        ring += [(-drain_half(along, y), y) for y in levels[::-1]] + [(0.0, low)]
        row = []
        for a, y in ring:
            x, y, z = drain_place(along, a, y)
            bump = 0.03 * settled * perlin(x, y, z, 0.8) + 0.012 * settled * perlin(x, y, z, 2.4)
            middle = np.array(drain_place(along, 0.0, min(max(y, -0.6), BLIND_Y)))
            p = np.array([x, y, z]) + unit(middle - (x, y, z)) * bump
            # The first ring is the edge of the hole in the wall.
            p = np.array(side_wall(OUTLET)(z, y, 0.0)) if along == 0.0 else p
            of_station[tuple(map(float, p))] = along
            row.append(tuple(map(float, p)))
        rows.append(row)

    def lining(p):
        x, y, z = map(float, p)
        along = of_station[tuple(map(float, p))]
        shade = 0.95 + 0.2 * perlin(x, y, z, 0.6) + 0.12 * perlin(x, y, z, 1.9)
        # Wet up to where the water stands, and black from slime where it always runs.
        shade *= 1 - 0.3 * smoothstep(0.35, -0.1, y)
        return np.array([1.0, 0.97, 0.88]) * shade * drain_light(along)

    middle = np.array(drain_place(DRAIN_LENGTH / 2, 0.0, 0.0))
    strip(part, rows, "brick_wall", lambda p: middle - p, lining)
    end = rows[-1][:-1]
    polygon(part, end, "darkness", np.array(rows[-3][0]) - rows[-1][0], lambda _p: np.ones(3))
    silt = []
    for along in [0.0, 0.15] + [float(a) for a in spread(0.35, DRAIN_LENGTH, 0.35)]:
        row = []
        for a in spread(-1, 1, 0.17):
            x, _, z = drain_place(along, float(a) * (BLIND_R + 0.05), 0.0)
            level = DRAIN_SILT + 0.05 * perlin(x, 0, z, 1.3) + 0.12 * abs(float(a)) ** 3
            y = level + (bed_height(OUTLET * HALF, z) - level) * smoothstep(0.7, 0.0, along)
            of_station[(x, y, z)] = along
            row.append((x, y, z))
        silt.append(row)

    def dark(p):
        return np.full(3, 0.8 * drain_light(of_station[tuple(map(float, p))]))

    strip(bed, silt, "silt", lambda _p: np.array([0, 1.0, 0]), dark)


def build_bars(batch):
    """Heavy upright bars in the mouth of the outlet, one of them bent, on two flat irons."""
    rng = random.Random(71)
    iron = batch.part("Iron", "iron")
    x = OUTLET * (HALF - BARS_OUT)
    count = int((2 * BLIND_R - 0.1) / BAR_GAP)
    for i in range(count):
        a = (i - (count - 1) / 2) * BAR_GAP + rng.uniform(-0.008, 0.008)
        top = BLIND_Y + math.sqrt(BLIND_R ** 2 - a ** 2) + 0.03
        tone = geo.tint(rng, (1.0, 0.86, 0.74), 0.12)
        z = BLIND_Z + a
        if i == count // 2 + 2:
            # A beam in a surge has hit this one once.
            points = [(x, SILL_Y, z), (x, -0.5, z), (x + OUTLET * 0.05, 0.1, z + 0.035), (x + OUTLET * 0.09, 0.6, z + 0.05),
                      (x + OUTLET * 0.03, 1.2, z + 0.02), (x, top, z)]
            geo.tube(iron, points, BAR * 0.62, 7, tone, False)
        else:
            geo.beam(iron, (x, SILL_Y, z), (x, top, z), BAR, BAR, tone, 0.008, ends=False)
    for y in (-0.75, 1.02):
        reach = drain_half(0.0, y) + 0.05
        geo.beam(iron, (x + OUTLET * (BAR / 2 + 0.008), y, BLIND_Z - reach), (x + OUTLET * (BAR / 2 + 0.008), y, BLIND_Z + reach),
                 0.016, 0.07, geo.tint(rng, (0.95, 0.8, 0.68), 0.08), 0.004)
    build_rubbish(batch)


def build_rubbish(batch):
    """What the water has carried against the bars: broken boards, cord, rags and tins. One heap
    hangs where the water usually stands, the other lies on the bottom. All of it is the station's:
    above there is nothing left that could float down."""
    rng = random.Random(73)
    wood, dark = batch.part("Rails", "wood"), batch.part("Iron", "wood_dark")
    iron, cord, rag = batch.part("Iron", "iron"), batch.part("Rails", "rope"), batch.part("Guard", "coat")
    front, back = HALF, HALF - BARS_OUT - BAR / 2     # between the face of the wall and the bars

    def at(a, y, deep):
        return (OUTLET * (front + (back - front) * deep), y, BLIND_Z + a)

    def broken(a0, y0, a1, y1, deep, wide, tone):
        """A board that leans on the bars. Its upper end has broken off along the grain."""
        low, high = np.array(at(a0, y0, deep)), np.array(at(a1, y1, deep + 0.12))
        thick, way = rng.uniform(0.02, 0.03), (high - low) / np.linalg.norm(high - low)
        geo.beam(wood, tuple(low), tuple(high), wide, thick, tone, 0.003, up=(1.0, 0.0, 0.0))
        aside = np.cross(way, (1.0, 0.0, 0.0))
        for share in (-0.32, 0.02, 0.33):
            foot = high + aside * wide * share - way * 0.02
            geo.tube(wood, [tuple(foot), tuple(foot + way * rng.uniform(0.05, 0.16))], [0.3 * thick + 0.12 * wide, 0.002], 4,
                     geo.shade(tone, 1.25), False, False)

    pale = [geo.tint(rng, (0.98, 0.9, 0.76), 0.06) for _ in range(5)]
    broken(-0.98, -0.42, -0.5, 0.52, 0.45, 0.15, pale[0])
    broken(-0.2, -0.3, -0.62, 0.3, 0.62, 0.1, pale[1])
    broken(0.98, -0.5, 0.42, 0.26, 0.5, 0.17, pale[2])
    broken(0.1, -0.2, 0.86, 0.14, 0.3, 0.12, pale[3])
    broken(0.9, -1.6, 0.35, -0.98, 0.5, 0.14, pale[4])
    # The hoop and two staves of a barrel.
    turns = geo.spread(0, 2 * math.pi * 0.86, 15)
    geo.tube(iron, [at(0.16 + 0.27 * math.cos(s), 0.12 + 0.25 * math.sin(s), 0.62 + 0.2 * math.sin(s)) for s in turns], 0.011, 5,
             geo.tint(rng, (1.0, 0.8, 0.62), 0.06), False)
    for a, lean in ((0.05, 0.1), (0.3, -0.07)):
        stave = [at(a + lean * (k - 2) * 0.5, -0.22 + 0.16 * k, 0.75 - 0.05 * (k - 2) ** 2) for k in range(5)]
        for b, c in zip(stave, stave[1:]):
            geo.beam(wood, b, c, 0.085, 0.018, pale[3], 0.0, up=(1.0, 0.0, 0.0), ends=False)
    for level, spread_y, count in ((0.0, 0.08, 14), (-1.42, 0.1, 9)):
        for i in range(count):
            half = rng.uniform(0.14, 0.42)
            a = rng.uniform(-BLIND_R + half + 0.04, BLIND_R - half - 0.04)
            y, lean, deep = level + rng.gauss(0, spread_y), rng.uniform(-0.12, 0.12), rng.uniform(0.35, 0.9)
            tone = geo.shade(geo.tint(rng, rng.choice(furniture.OLD_WOOD), 0.15), rng.uniform(0.75, 1.3))
            geo.beam(rng.choice((wood, wood, dark)), at(a - half, y - lean, deep), at(a + half, y + lean, deep + rng.uniform(-0.15, 0.1)),
                     rng.uniform(0.014, 0.026), rng.uniform(0.04, 0.12), tone, 0.003, up=(rng.uniform(-0.5, 0.5), 1.0, 0.0))
        for _ in range(4):
            a, y = rng.uniform(-0.9, 0.7), level + rng.uniform(-0.05, 0.12)
            points = [at(a + 0.09 * k + rng.uniform(-0.03, 0.03), y + rng.uniform(-0.08, 0.06), rng.uniform(0.3, 0.7)) for k in range(6)]
            geo.tube(cord, points, rng.uniform(0.007, 0.012), 5, furniture.cord(rng), False)
        for _ in range(2):
            frame = geo.Frame(at(rng.uniform(-0.8, 0.8), level + rng.uniform(-0.03, 0.05), 0.4), rng.uniform(0, 3))
            geo.tube(iron, [frame(-0.05, 0, 0), frame(0.05, 0.012, 0)], 0.036, 10, geo.tint(rng, (0.9, 0.78, 0.66), 0.1))
    # Rags that a surge has left hanging over the flat iron and around the bars.
    for a, top, drop, wide, colour in ((-0.72, 1.07, 0.62, 0.17, (0.62, 0.52, 0.42)), (0.16, 1.07, 0.38, 0.12, (0.42, 0.44, 0.42)),
                                       (0.52, 0.34, 0.5, 0.2, (0.6, 0.42, 0.34)), (-0.3, 0.12, 0.35, 0.22, (0.5, 0.5, 0.44))):
        phase = rng.uniform(0, 6)

        def hanging(u, v, a=a, top=top, drop=drop, wide=wide, colour=colour, phase=phase):
            narrow = 1 - 0.45 * v + 0.12 * math.sin(7 * v + phase)
            p = at(a + (u - 0.5) * wide * 2 * narrow + 0.05 * v * math.sin(phase),
                   top - drop * v * (0.8 + 0.2 * math.sin(5 * u + phase)), 0.72 + 0.14 * math.sin(9 * u + 3 * v + phase))
            return p, geo.shade(colour, 0.55 + 0.35 * (0.5 + 0.5 * math.sin(9 * u + 3 * v + phase)) * (1 - 0.4 * v))

        geo.grid(rag, hanging, geo.spread(0, 1, 7), geo.spread(0, 1, 6))


def build_gate_wall(part):
    """The wall with the opening of the gate. Its right side is hollow, so that the leaf slides in."""
    rng = random.Random(29)
    edge, top = GATE_HALF + 0.02, GATE_TOP + 0.02
    outline = [(HALF + 0.03, FOOT_Y), (HALF + 0.03, TOP_Y), (-HALF - 0.03, TOP_Y), (-HALF - 0.03, FOOT_Y), (-edge, FOOT_Y),
               (-edge, top), (edge, top), (edge, FOOT_Y)]
    thick = GATE_Z1 - GATE_Z0
    rise, lintel_top, reach = 0.24, GATE_TOP + 0.3, GATE_HALF + 0.24
    radius = (reach ** 2 + rise ** 2) / (2 * rise)
    angle = math.asin(reach / radius)
    for frame, other in ((GATE_FRONT, 1), (GATE_BACK, -1)):
        crack = broken_outline(-1.75 * other, 1.7, 0.8, 0.45, rng)
        wall_sheet(part, frame, outline, [crack])
        broken_place(part, frame, crack)
        # A flat arch of bricks takes the load off the lintel.
        arch_ring(part, frame, 0.0, lintel_top + 0.015 + rise - radius, radius, 0.024, -0.1, rng,
                  (math.pi / 2 - angle, 2 * angle))
    block(part, GATE_FRONT, (-GATE_HALF - 0.27, GATE_HALF + 0.27), (GATE_TOP, lintel_top), (-thick - 0.03, 0.03), STONE,
          mottled(rng, 0.92), 0.016, closed=True)
    # Dressed stones of the jambs, long and short by turns.
    widths = (0.24, 0.37)
    cuts = pieces(FOOT_Y, GATE_TOP, 0.26, 0.36, rng)
    for i, (y0, y1) in enumerate(zip(cuts, cuts[1:])):
        up = (y0 + 0.004, y1 - 0.004)
        block(part, GATE_FRONT, (-GATE_HALF - widths[i % 2], -GATE_HALF), up, (-thick - 0.02, 0.02), STONE,
              mottled(rng, 0.92), 0.012, closed=True)
        for frame in (GATE_FRONT, GATE_BACK):
            block(part, frame, (GATE_HALF, GATE_HALF + widths[(i + 1) % 2]), up,
                  (LEAF_SLOT - thick / 2, 0.02), STONE, mottled(rng, 0.92), 0.012, closed=True)
    # Nobody sees through the slot into the hollow wall.
    x, middle = GATE_HALF + 0.34, (GATE_Z0 + GATE_Z1) / 2
    polygon(part, [(x, y, middle + dz) for y, dz in ((FOOT_Y, -0.13), (GATE_TOP + 0.1, -0.13), (GATE_TOP + 0.1, 0.13), (FOOT_Y, 0.13))],
            "darkness", np.array([-1.0, 0, 0]), lambda _p: np.ones(3))
    for frame in (GATE_FRONT, GATE_BACK):
        for _ in range(16):
            x, y = rng.uniform(-HALF, HALF), rng.gauss(0.0, 0.08)
            if abs(x) > DECK_HALF + 0.1:
                moss(part, frame, x, y, rng.uniform(0.04, 0.11), rng)


def build_hall_arch(part):
    """The wall with the round arch in front of the tunnel stub of the hall."""
    rng = random.Random(31)
    depth = ARCH_Z1 - ARCH_Z0
    head = [(STUB_R + 0.03) * np.array([math.cos(t), math.sin(t)]) + (0, STUB_Y) for t in spread(0, math.pi, 0.06)]
    path = [(STUB_R + 0.03, FOOT_Y)] + [tuple(map(float, q)) for q in head] + [(-STUB_R - 0.03, FOOT_Y)]
    outline = [(HALF + 0.03, FOOT_Y), (HALF + 0.03, TOP_Y), (-HALF - 0.03, TOP_Y), (-HALF - 0.03, FOOT_Y)] + path[::-1]
    wall_sheet(part, ARCH_WALL, outline)
    # Behind the joints of the bricks, so that no light comes through them.
    rim(part, ARCH_WALL, path, -depth, 0.35)
    arch_ring(part, ARCH_WALL, 0.0, STUB_Y, STUB_R, 0.03, -depth, rng)
    block(part, lambda a, r, c: ARCH_WALL(a * (0.8 + 0.4 * (r - STUB_R)), STUB_Y + r, c), (-0.16, 0.16),
          (STUB_R - 0.035, STUB_R + 0.42), (-depth, 0.075), STONE, mottled(rng, 0.85), 0.016, closed=True)
    for side in (-1, 1):
        def jamb(a, b, c, s=side):
            return ARCH_WALL(s * a, b, c)
        cuts = pieces(FOOT_Y, STUB_Y - 0.17, 0.28, 0.38, rng)
        for y0, y1 in zip(cuts, cuts[1:]):
            block(part, jamb, (STUB_R - 0.012, HALF + 0.03), (y0 + 0.004, y1 - 0.004), (-depth, 0.022), STONE,
                  mottled(rng, 0.88), 0.012, closed=True)
        block(part, jamb, (STUB_R - 0.03, HALF + 0.03), (STUB_Y - 0.17, STUB_Y), (-depth, 0.05), STONE,
              mottled(rng, 0.88), 0.014, closed=True)


def build_start_wall(part):
    """The end of the entrance tunnel, seen from the deck: a flat brick arch over its mouth and the
    stone edge of its floor."""
    rng = random.Random(37)
    spring, crown = TUNNEL_TOP - 0.4, TUNNEL_TOP - 0.02
    rise = crown - spring
    radius = (TUNNEL_HALF ** 2 + rise ** 2) / (2 * rise)
    angle = math.asin(TUNNEL_HALF / radius)

    def head(r, reach):
        return [(r * math.sin(t), crown - radius + r * math.cos(t)) for t in spread(-reach, reach, 0.06)]

    mouth = [(-TUNNEL_HALF - 0.02, DECK_Y - 0.1)] + [tuple(map(float, q)) for q in head(radius + 0.02, angle)] + \
            [(TUNNEL_HALF + 0.02, DECK_Y - 0.1)]
    wall_sheet(part, START_WALL, [(-HALF - 0.03, FOOT_Y), (HALF + 0.03, FOOT_Y), (HALF + 0.03, TOP_Y), (-HALF - 0.03, TOP_Y)], [mouth])
    arch_ring(part, START_WALL, 0.0, crown - radius, radius, 0.024, -0.2, rng, (math.pi / 2 - angle, 2 * angle))
    # The corners above the arch, seen from inside the tunnel.
    for side in (-1, 1):
        corner = [(side * abs(x), y) for x, y in head(radius + 0.02, angle) if side * x >= 0]
        corner = sorted(corner, key=lambda q: abs(q[0]))
        flat, triangles = triangulate(corner + [(side * (TUNNEL_HALF + 0.05), TUNNEL_TOP + 0.1), (0.0, TUNNEL_TOP + 0.1)], [], [])
        sheet(lambda _z: part, [(a, b, START_Z + 0.03) for a, b in flat], triangles, "brick_wall",
              lambda _p: np.array([0, 0, 1.0]), looks(0.6))
        cuts = pieces(DECK_Y, spring, 0.26, 0.38, rng)
        for i, (y0, y1) in enumerate(zip(cuts, cuts[1:])):
            block(part, lambda a, b, c, s=side: START_WALL(s * a, b, c), (TUNNEL_HALF, TUNNEL_HALF + (0.24, 0.36)[i % 2]),
                  (y0 + 0.004, y1 - 0.004), (-0.02, 0.02), STONE, mottled(rng, 0.9), 0.012)
    cuts = pieces(-HALF - 0.02, HALF + 0.02, 0.6, 1.0, rng)
    for x0, x1 in zip(cuts, cuts[1:]):
        block(part, START_WALL, (x0 + 0.004, x1 - 0.004), (DECK_Y - 0.16, DECK_Y - 0.003), (-0.03, 0.05), STONE,
              mottled(rng, 0.9), 0.012)
    # Below it the canal ends: large stones laid close from wall to wall, down to the silt.
    courses = [float(y) for y in np.linspace(FOOT_Y + 0.1, DECK_Y - 0.16, 7)]
    for y0, y1 in zip(courses, courses[1:]):
        cuts = pieces(-HALF - 0.02, HALF + 0.02, 0.55, 0.95, rng)
        for x0, x1 in zip(cuts, cuts[1:]):
            block(part, START_WALL, (x0 + 0.004, x1 - 0.004), (y0 + 0.004, y1 - 0.004), (-0.03, 0.026), STONE,
                  mottled(rng, 1.1, 0.1), 0.012)


def build_piers(part):
    rng = random.Random(41)
    for name in ("PierTunnelSide", "PierHallSide"):
        solid = BLOCKS[f"Props/{name}"]
        (x0, _, z0), (x1, y1, z1) = solid.low, solid.high
        faces = [(lambda a, b, o: (a, b, z1 + o + 0.4 * settle(a, b, z1)), x0, x1), (lambda a, b, o: (a, b, z0 - o - 0.4 * settle(a, b, z0)), x0, x1),
                 (lambda a, b, o: (x1 + o, b, a), z0, z1), (lambda a, b, o: (x0 - o, b, a), z0, z1)]
        for frame, a0, a1 in faces:
            wall_sheet(part, frame, [(a0, FOOT_Y), (a1, FOOT_Y), (a1, y1 - 0.15), (a0, y1 - 0.15)], (), 0.25, looks(1.15))
        # A cap of stones, flush at the sides where the rungs are.
        cuts = pieces(x0, x1, 0.5, 0.9, rng)
        for a0, a1 in zip(cuts, cuts[1:]):
            block(part, lambda a, b, c, z=z0: (a, b, z + c), (a0 + 0.003, a1 - 0.003), (y1 - 0.15, y1 - 0.045),
                  (-0.045, z1 - z0 + 0.045), STONE, mottled(rng, 1.0), 0.012, closed=True)
        for z, toward in ((z0, -1), (z1, 1)):
            for _ in range(9):
                moss(part, lambda a, b, o, f=z, t=toward: (a, b, f + t * (o + 0.004)), rng.uniform(x0 + 0.1, x1 - 0.1),
                     rng.gauss(-0.12, 0.07), rng.uniform(0.04, 0.1), rng)


def build_ceiling(part, arches):
    """Shallow brick arches along the beams. The mesh of `arches` has the metres along and across
    the courses as UV."""
    rng = random.Random(43)
    walls = sorted(BEAMS + [ARCH_Z1, GATE_Z0, GATE_Z1, START_Z])
    for z0, z1 in zip(walls, walls[1:]):
        if (z0, z1) == (GATE_Z0, GATE_Z1):
            continue
        half, rise, middle = (z1 - z0) / 2 + 0.01, CROWN_Y - SPRING_Y, (z0 + z1) / 2
        radius = (half ** 2 + rise ** 2) / (2 * rise)
        angle = math.asin(half / radius)
        courses = max(round(2 * angle * radius / COURSE), 1)
        shift = rng.uniform(0, 4)
        rows, uvs = [], []
        for x in spread(-HALF - 0.03, HALF + 0.03, 0.25):
            row, uv = [], []
            for t in spread(-1, 1, 1.9 / courses):
                bump = 0.009 * perlin(x, t * angle * radius, middle, 0.9) * (1 - t * t)
                r = radius - bump
                row.append((x, CROWN_Y - radius + r * math.cos(t * angle), middle + r * math.sin(t * angle)))
                uv.append((x + shift, (t + 1) / 2 * courses * COURSE))
            rows.append(row)
            uvs += uv
        arches.uvs += uvs

        def tint(p, m=middle, h=half):
            near_beam = smoothstep(0.35, 1.0, abs(p[2] - m) / h)
            return look((p[0], 3.4, p[2])) * (1 - 0.45 * near_beam) * soot(p)

        strip(arches, rows, "brick_arch", lambda p: np.array([0, -1.0, 0]), tint)
        for _ in range(int(rng.uniform(5, 9))):
            # Lime that the water has washed out of the joints.
            x, t = rng.uniform(-HALF + 0.2, HALF - 0.2), rng.uniform(-0.8, 0.8)
            top = (x, CROWN_Y - radius + radius * math.cos(t * angle) + 0.005, middle + radius * math.sin(t * angle))
            length, r = rng.uniform(0.02, 0.13), rng.uniform(0.004, 0.011)
            tube(part, np.array(top), (0, -1, 0), [(0.0, r * 2.6), (length * 0.18, r), (length, r * 0.3)], "plaster", 5,
                 lambda _p, k=rng.uniform(0.7, 1.1): np.array([k, k * 0.95, k * 0.85]))


def soot(p):
    """The lantern has blackened the brickwork above it."""
    return 1 - 0.65 * smoothstep(1.5, 0.15, math.hypot(p[0], p[2] - 29.6))


def bed_height(x, z):
    """Silt with banks at the walls and hollows that stay wet in a drought. It is even where the
    bed of the hall begins."""
    bank = 0.07 * smoothstep(2.2, 3.0, abs(x)) + 0.05 * smoothstep(0.5, 0.0, abs(z - 29.0) - 0.1) * smoothstep(0.7, 1.1, abs(x))
    waves = 0.03 * perlin(x, 0, z, 0.7) + 0.014 * perlin(x, 0, z, 2.1)
    hollow = 0.1 * smoothstep(0.22, 0.45, perlin(x, 4, z, 0.55))
    # Even below the matches too, which lie on the solid bed.
    even = smoothstep(0.2, 0.75, math.hypot(x - CLEAR[0][0], z - CLEAR[0][1]))
    level = (bank + waves - hollow) * smoothstep(ARCH_Z0, ARCH_Z0 + 0.5, z) * even
    return BED_Y + level - (STREAM_DEPTH + level) * stream(x, z)


def stream(x, z):
    """1 in the middle of the stream of a drought, 0 beside it."""
    away = min(math.dist((x, z), closest((x, z), a, b)) for a, b in zip(STREAM, STREAM[1:]))
    half = STREAM_HALF * (1 + 0.35 * perlin(x, 7, z, 0.9))
    return smoothstep(half, half * 0.35, away)


def closest(p, a, b):
    """The point of the line from a to b that is nearest to p."""
    way = (b[0] - a[0], b[1] - a[1])
    t = ((p[0] - a[0]) * way[0] + (p[1] - a[1]) * way[1]) / (way[0] ** 2 + way[1] ** 2)
    t = min(max(t, 0.0), 1.0)
    return a[0] + way[0] * t, a[1] + way[1] * t


def build_bed(part, stones):
    xs, zs = spread(-HALF - 0.05, HALF + 0.05, 0.16), spread(ARCH_Z0, START_Z + 0.05, 0.16)

    def silt(p):
        x, y, z = map(float, p)
        wet = smoothstep(BED_Y + 0.02, BED_Y - 0.07, y)
        under = smoothstep(DECK_HALF + 0.5, DECK_HALF - 0.4, abs(x))
        return np.full(3, (0.95 + 0.2 * perlin(x, 0, z, 1.0)) * (1 - 0.35 * wet) * (1 - 0.35 * under))

    points = [(float(x), bed_height(x, z), float(z)) for z in zs for x in xs]
    sheet(lambda _z: part, points, grid_triangles(len(zs), len(xs)), "silt", lambda _p: np.array([0, 1.0, 0]), silt)
    rng = random.Random(47)
    for _ in range(64):
        x = rng.choice((-1, 1)) * (HALF - 0.1 - abs(rng.gauss(0, 0.45)))
        z = rng.uniform(ARCH_Z1 + 0.15, START_Z - 0.15)
        if abs(x) < 1.35 or any(math.hypot(x - a, z - b) < r for a, b, r in CLEAR) or GATE_Z0 - 0.15 < z < GATE_Z1 + 0.15 \
                or stream(x, z) > 0.05:
            continue
        loose_brick(stones, x, bed_height(x, z), z, rng)
    for _ in range(330):
        # Gravel, most of it along the walls and piers.
        x, z = rng.choice((-1, 1)) * (HALF - abs(rng.gauss(0, 0.7))), rng.uniform(ARCH_Z1 + 0.05, START_Z - 0.05)
        if rng.random() < 0.3:
            x = rng.uniform(-HALF, HALF)
        if not GATE_Z0 - 0.05 < z < GATE_Z1 + 0.05:
            pebble(stones, x, bed_height(x, z), z, rng)


def pebble(part, x, y, z, rng):
    """A rounded stone, half sunk into the silt."""
    size, sides, turn = 0.012 + abs(rng.gauss(0, 0.02)), 5, rng.uniform(0, 1)
    points = [(x + size * r * rng.uniform(0.75, 1.2) * math.cos(2 * math.pi * (j + turn) / sides), y + size * up,
               z + size * r * rng.uniform(0.75, 1.2) * math.sin(2 * math.pi * (j + turn) / sides))
              for r, up in ((1.05, -0.2), (0.75, 0.42)) for j in range(sides)]
    points.append((x, y + size * 0.6, z))
    faces = [f for j in range(sides) for f in ((j, (j + 1) % sides, sides + (j + 1) % sides), (j, sides + (j + 1) % sides, sides + j),
                                               (sides + j, sides + (j + 1) % sides, 2 * sides))]
    tint = mottled(rng, 0.7, 0.25)
    sheet(lambda _z: part, points, faces, STONE, lambda p: np.array(p) - (x, y - 0.3 * size, z), lambda p: look(p) * slimy(p) * tint)


def loose_brick(part, x, y, z, rng):
    turn, lean, roll = rng.uniform(0, math.pi), rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3)
    half = [0.125 * rng.uniform(0.35, 1.0), 0.06, 0.036]
    along = np.array([math.cos(turn) * math.cos(lean), math.sin(lean), math.sin(turn) * math.cos(lean)])
    across = unit(np.cross(along, [math.sin(roll), math.cos(roll), 0]))
    up = np.cross(across, along)
    up = up if up[1] > 0 else -up
    centre = np.array([x, y + rng.uniform(-0.015, 0.02), z])
    block(part, lambda a, b, c: centre + along * a + across * b + up * c, (-half[0], half[0]), (-half[1], half[1]),
          (-half[2], half[2]), "brick_wall", mottled(rng, 1.1), 0.01)


# --- Timber and iron ---------------------------------------------------------------------

def board(part, a, b, width, thickness, tone, rng, worn=None, stations=5):
    """A board between the middles of the ends of its upper side, with broken edges. `worn` gives
    the light of a point by its x and z."""
    a, b = np.array(a, dtype=float), np.array(b, dtype=float)
    along = unit(b - a)
    across = unit(np.cross([0.0, 1.0, 0.0], along))
    w, e = width / 2, rng.uniform(0.004, 0.009)
    profile = [(-w, -thickness, 0.45), (w, -thickness, 0.45), (w, -e, 0.7), (w - e, 0.0, 1.0), (-w + e, 0.0, 1.0), (-w, -e, 0.7)]
    warp, lean, skew = rng.uniform(-0.004, 0.003), rng.uniform(-0.012, 0.012), [rng.uniform(-0.06, 0.06) for _ in range(2)]
    vertices, colours, faces = [], [], []
    for i in range(stations + 1):
        t = i / stations
        point = a + (b - a) * t + np.array([0, warp * math.sin(math.pi * t), 0])
        slant = skew[0] if i == 0 else skew[1] if i == stations else 0.0
        for s, up, shade in profile:
            v = point + across * s + along * s * slant + np.array([0, up + (s * lean if up > -thickness else 0), 0])
            light = shade * rng.uniform(0.94, 1.04) * (worn(v[0], v[2]) if worn else 1.0)
            vertices.append(tuple(map(float, v)))
            colours.append(tuple(min(1.0, c * light) for c in tone))
    n = len(profile)
    for i in range(stations):
        faces += [(i * n + j, (i + 1) * n + j, (i + 1) * n + (j + 1) % n, i * n + (j + 1) % n) for j in range(n)]
    faces += [tuple(range(n)), tuple(range(stations * n + n - 1, stations * n - 1, -1))]
    part.add(vertices, outward(vertices, faces, (a + b) / 2 - [0, thickness / 2, 0], along), colours)


def outward(vertices, faces, middle, along):
    """Turns the faces of a long thin body so that they look away from its axis or its ends."""
    result = []
    for face in faces:
        p = np.array([vertices[i] for i in face])
        normal = np.cross(p[1] - p[0], p[2] - p[0])
        away = p.mean(axis=0) - middle
        if abs(np.dot(unit(normal), along)) < 0.5:
            away = away - along * np.dot(away, along)
        result.append(tuple(face) if np.dot(normal, away) > 0 else tuple(face[::-1]))
    return result


def board_tone(rng):
    if rng.random() < 0.1:
        return geo.tint(rng, (1.0, 0.95, 0.84), 0.06)
    return geo.shade(geo.tint(rng, rng.choice(furniture.OLD_WOOD), 0.12), rng.uniform(0.72, 1.05))


def nail(part, x, y, z, rng):
    """A nail head, only its upper face."""
    r, turn = rng.uniform(0.006, 0.009), rng.uniform(0, 1)
    ring = [(x + r * math.cos(k + turn), y + 0.002, z - r * math.sin(k + turn)) for k in (0, 1.257, 2.513, 3.77, 5.027)]
    part.add(ring, [(0, 1, 2, 3, 4)], geo.tint(rng, DARK_IRON, 0.2))


def footsteps(x, z):
    """Boards are pale where everybody walks and dark with damp at their ends."""
    path = 0.25 * perlin(0, 2, z, 0.5)
    walked = smoothstep(0.95, 0.15, abs(x - path))
    return 0.62 + 0.42 * walked + 0.12 * perlin(x, 0, z, 1.4)


def cut(start, stop, low, high, rng):
    """Divides a length into boards of random width and yields the ends of each."""
    parts = []
    while sum(parts) < stop - start:
        parts.append(rng.uniform(low, high))
    scale = (stop - start) / sum(parts)
    at = start
    for part in parts:
        yield at, at + part * scale
        at += part * scale


def build_deck(batch):
    rng = random.Random(53)
    wood, dark, iron = batch.part("Deck", "wood"), batch.part("Deck", "wood_dark"), batch.part("Deck", "iron")
    bearers = (-1.0, 0.02, 1.0)
    for z0, z1 in ((GATE_Z1 + 0.004, START_Z - 0.062), (DECK_END_Z + 0.004, GATE_Z0 - 0.004)):
        for near, far in cut(z0, z1, 0.15, 0.27, rng):
            z, width = (near + far) / 2, far - near - rng.uniform(0.008, 0.022)
            ends = [DECK_HALF + rng.uniform(-0.012, 0.016) for _ in range(2)]
            y = DECK_Y + rng.uniform(-0.008, 0.002)
            tone = board_tone(rng)
            if rng.random() < 0.14 and abs(z - 33.5) > 0.6:
                # Two short boards instead of a long one.
                x = bearers[1] + rng.uniform(-0.01, 0.01)
                board(wood, (-ends[0], y, z), (x - 0.004, y, z), width, PLANK, tone, rng, footsteps, 3)
                board(wood, (x + 0.004, y - 0.003, z), (ends[1], y - 0.003, z), width, PLANK, board_tone(rng), rng, footsteps, 3)
            else:
                board(wood, (-ends[0], y, z), (ends[1], y, z), width, PLANK, tone, rng, footsteps, 6)
            for x in bearers:
                for side in (-1, 1):
                    if rng.random() > 0.08:
                        nail(iron, x + rng.uniform(-0.03, 0.03), y, z + side * width * rng.uniform(0.22, 0.34), rng)
    # The bearers meet on the piers and end in the walls.
    piers = [float(BLOCKS[f"Props/{name}"].center[2]) for name in ("PierTunnelSide", "PierHallSide")]
    for x in bearers:
        stops = [START_Z + 0.02, piers[0], GATE_Z1 - 0.02, GATE_Z0 + 0.02, piers[1], DECK_END_Z + 0.01]
        for z0, z1 in ((stops[0], stops[1]), (stops[1], stops[2]), (stops[3], stops[4]), (stops[4], stops[5])):
            tone = geo.shade(geo.tint(rng, furniture.OLD_WOOD[1], 0.1), 0.8)
            geo.beam(dark, (x + rng.uniform(-0.015, 0.015), BEAM_LOW + 0.1, z0), (x + rng.uniform(-0.015, 0.015), BEAM_LOW + 0.1, z1),
                     0.14, 0.2, tone, 0.012)
    # An oak sill lies in the opening of the gate.
    board(dark, (-GATE_HALF + 0.002, DECK_Y - 0.001, 29.0), (GATE_HALF - 0.002, DECK_Y - 0.001, 29.0), GATE_Z1 - GATE_Z0 - 0.004, 0.23,
          (0.95, 0.85, 0.74), rng, footsteps, 6)
    build_platform(wood, dark, iron, rng)


def build_platform(wood, dark, iron, rng):
    """Boards along the canal on three bearers between the deck and the wall."""
    (x0, _, z0), (x1, _, z1) = PLATFORM.low, PLATFORM.high
    bearers = (z0 + 0.12, (z0 + z1) / 2, z1 - 0.07)
    for near, far in cut(x0 + 0.018, x1 - 0.01, 0.17, 0.27, rng):
        x, width, y = (near + far) / 2, far - near - rng.uniform(0.005, 0.014), DECK_Y + rng.uniform(-0.004, 0.002)

        def worn(px, pz):
            return 0.72 + 0.35 * smoothstep(0.9, 0.2, math.hypot(px - 1.6, pz - 30.4)) + 0.1 * perlin(px, 3, pz, 1.4)

        board(wood, (x, y, z0 + 0.004), (x, y, z1 + rng.uniform(-0.005, 0.015)), width, PLANK, board_tone(rng), rng, worn, 5)
        for z in bearers:
            for side in (-1, 1):
                nail(iron, x + side * width * 0.28, y, z + rng.uniform(-0.03, 0.03), rng)
    for z in bearers:
        geo.beam(dark, (x0 - 0.12, BEAM_LOW + 0.1, z), (x1 + 0.03, BEAM_LOW + 0.1, z), 0.12, 0.2,
                 geo.shade(geo.tint(rng, furniture.OLD_WOOD[1], 0.1), 0.85), 0.012)


def build_rails(batch):
    """Hand rails with a board below, on posts that stand in the edge of the deck. The posts between
    those of the scene stand below a rail that no body passes."""
    rng = random.Random(59)
    wood, dark = batch.part("Rails", "wood"), batch.part("Rails", "wood_dark")
    iron, cord = batch.part("Rails", "iron"), batch.part("Rails", "rope")
    between = {"RailLeftGate": (29.35, 31.15), "RailLeftTunnel": (35.25,), "RailRightGate": (32.1,), "RailRightTunnel": (35.25,),
               "RailToHallLeft": (24.15, 26.02), "RailToHallRight": (24.15, 26.02), "RailPlatform": (2.05, 2.94)}
    for path, solid in BLOCKS.items():
        name = path.rpartition("/")[2]
        if not name.startswith("Rail"):
            continue
        axis = int(np.argmax(solid.size))
        low, high = float(solid.low[axis]), float(solid.high[axis])
        inner = -math.copysign(1, solid.center[0]) if axis == 2 else -1

        def at(a, y, out, base=solid.center, k=axis, turn=inner):
            """A point of the rail: along it, its height, and to the side of the deck."""
            return (float(base[0]) + turn * out, y, a) if k == 2 else (a, y, float(base[2]) + turn * out)

        places = sorted(set(between[name]) | {float(b.center[axis]) for p, b in BLOCKS.items() if "/Post" in p
                                             and low < b.center[axis] < high and abs(b.center[2 - axis] - solid.center[2 - axis]) < 0.05})
        top = float(solid.high[1])
        for a in places:
            size, lean = rng.uniform(0.07, 0.08), rng.uniform(-0.006, 0.006)
            tone = geo.shade(geo.tint(rng, rng.choice(furniture.OLD_WOOD), 0.12), 0.85)
            geo.beam(dark, at(a, BEAM_LOW + 0.03, 0.0), at(a + lean, top - 0.045, 0.0), size, size, tone, 0.009)
            # A bolt through the bearer, and a strap over the hand rail.
            geo.box(iron, geo.Frame(at(a, DECK_Y - 0.1, -0.042)), (0, 0, 0), (0.03, 0.03, 0.03), OLD_IRON)
            strap = [at(a - 0.018, top - 0.1, -0.043), at(a - 0.018, top + 0.002, -0.043), at(a - 0.018, top + 0.002, 0.043), at(a - 0.018, top - 0.1, 0.043)]
            for p, q in zip(strap, strap[1:]):
                geo.beam(iron, p, q, 0.034, 0.004, geo.tint(rng, OLD_IRON, 0.1))
        # The hand rail: poles that meet over a post.
        stops = [low] + [a for a in places[1:-1] if len(places) > 3 and a == places[len(places) // 2]] + [high]
        for a0, a1 in zip(stops, stops[1:]):
            hand_rail(wood, at, a0, a1, top, rng)
        y0, y1 = (float(solid.low[1]) + rng.uniform(0.06, 0.085) for _ in range(2))
        geo.beam(wood, at(low + 0.01, y0, 0.022), at(high - 0.01, y1, 0.022), 0.024, 0.115, geo.shade(board_tone(rng), 0.9), 0.004)
        for a0, a1 in zip(places, places[1:]):
            geo.rope(cord, at(a0, 0.74, 0.0), at(a1, 0.74, 0.0), rng.uniform(0.03, 0.08), 0.011, 6, 5, furniture.cord(rng))
        for a in places:
            geo.lashing(cord, at(a, 0.6, 0.0), at(a, 0.88, 0.0), 0.054, furniture.cord(rng), 0.06)


def hand_rail(part, at, low, high, top, rng):
    """A pole that many hands have made smooth, a little bent, no higher than its block."""
    count = max(round((high - low) / 0.5), 2)
    tone, bend = geo.tint(rng, (0.98, 0.88, 0.74), 0.08), rng.uniform(0.004, 0.012)
    points, colours = [], []
    for i in range(count + 1):
        t = i / count
        points.append(at(low + (high - low) * t, top - 0.037 - bend * math.sin(math.pi * t), 0.006 * math.sin(5 * t + low)))
        colours += [geo.shade(tone, 0.9 + 0.12 * perlin(low, t * 3, 0, 1.0))] * 8
    geo.tube(part, points, 0.037, 8, colours)


def build_ironwork(batch):
    """The beams of the ceiling, the grate under the gate, a water pipe and the wires to the hall."""
    rng = random.Random(61)
    iron = batch.part("Iron", "iron")
    for z in BEAMS:
        tone = geo.tint(rng, (0.62, 0.55, 0.5), 0.1)
        middle = geo.Frame((0.0, 0.0, z))
        geo.box(iron, middle, (0, BEAM_Y + 0.009, 0), (2 * HALF + 0.1, 0.018, 0.12), tone)
        geo.box(iron, middle, (0, BEAM_Y + 0.12, 0), (2 * HALF + 0.1, 0.21, 0.014), geo.shade(tone, 0.6), hide=("+y", "-y", "-x", "+x"))
    for name in ("GrateBar1", "GrateBar2", "GrateBar3", "GrateCrossbar"):
        solid = BLOCKS[f"Props/{name}"]
        geo.box(iron, geo.Frame(tuple(map(float, solid.center))), (0, 0, 0), tuple(map(float, solid.size)), geo.tint(rng, OLD_IRON, 0.12), 0.007)
    for x in (-0.525, -0.175, 0.175, 0.525):
        geo.tube(iron, [(x, FOOT_Y, 29.0), (x + rng.uniform(-0.015, 0.015), 0.09, 29.0)], 0.013, 6, geo.tint(rng, OLD_IRON, 0.12), False)
    geo.box(iron, geo.Frame((0, -0.13, 29.0)), (0, 0, 0), (1.4, 0.05, 0.03), geo.tint(rng, OLD_IRON, 0.1))
    # What the water has left in the grate.
    dark = batch.part("Iron", "wood_dark")
    for _ in range(9):
        x, y = rng.uniform(-0.6, 0.6), BED_Y + abs(rng.gauss(0.06, 0.12))
        reach = rng.uniform(0.12, 0.4)
        geo.tube(dark, [(x - reach / 2, y, 29.05), (x, y + rng.uniform(-0.03, 0.05), 29.06), (x + reach / 2, y + rng.uniform(-0.1, 0.1), 29.055)],
                 [0.011, 0.009, 0.004], 4, geo.tint(rng, (0.5, 0.45, 0.38), 0.2))
    # The pipe along the left wall, above the heads.
    x, y = -HALF + 0.1, 3.02
    for z0, z1 in ((START_Z + 0.02, GATE_Z1 - 0.02), (GATE_Z0 + 0.02, ARCH_Z1 - 0.02)):
        count = max(round((z0 - z1) / 0.6), 2)
        points = [(x + 0.006 * math.sin(3 * i), y + 0.008 * math.sin(2.1 * i + z0), z0 + (z1 - z0) * i / count) for i in range(count + 1)]
        geo.tube(iron, points, 0.042, 10, geo.tint(rng, (0.62, 0.56, 0.52), 0.05), False)
    for z in (35.6, 33.2, 31.0, 29.5, 27.9):
        geo.tube(iron, [(x, y, z - 0.035), (x, y, z + 0.035)], 0.056, 10, OLD_IRON)
        geo.box(iron, geo.Frame((x - 0.05, y - 0.06, z)), (0, 0, 0), (0.16, 0.014, 0.03), DARK_IRON)
    for z in (30.4, 32.0, 35.9):
        hanging_ring(iron, -HALF, 0.62, z, rng)
    build_wires(iron, batch.part("Iron", "plaster"), rng)


def hanging_ring(iron, x, y, z, rng):
    """An old mooring ring in the left wall."""
    geo.tube(iron, [(x - 0.03, y, z), (x + 0.026, y, z)], 0.017, 7, DARK_IRON)
    ring = [(x + 0.03 - 0.012 * math.cos(k), y - 0.066 + 0.066 * math.cos(k), z + 0.066 * math.sin(k)) for k in geo.spread(0, 2 * math.pi, 16)]
    geo.tube(iron, ring, 0.0095, 6, geo.tint(rng, OLD_IRON, 0.1), False)


def build_wires(iron, white, rng):
    """Two wires on porcelain knobs along the right wall."""
    x, places = HALF - 0.055, [36.2, 34.6, 32.9, 31.3, 29.75, 29.24]
    for k, y in enumerate((3.16, 3.05)):
        for z in places:
            geo.lathe(white, turned((HALF + 0.005, y, z)), [(0.012, 0), (0.021, 0.006), (0.021, 0.02), (0.013, 0.028), (0.021, 0.038), (0.019, 0.056), (0.0, 0.062)],
                      8, geo.tint(rng, (1.0, 0.98, 0.92), 0.05))
        for z0, z1 in zip(places, places[1:]):
            geo.rope(iron, (x + 0.02, y, z0), (x + 0.02, y, z1), 0.022 * (z0 - z1) + 0.004 * k, 0.005, 5, 4, (0.3, 0.27, 0.25))
        # Through the wall to the hall.
        geo.tube(iron, [(x + 0.02, y, places[-1]), (x - 0.02, y + 0.01, GATE_Z1 - 0.02)], 0.005, 4, (0.3, 0.27, 0.25), False)
        geo.rope(iron, (x - 0.02, y + 0.01, GATE_Z0 + 0.02), (x - 0.02, y + 0.03, ARCH_Z1 - 0.02), 0.05, 0.005, 5, 4, (0.3, 0.27, 0.25))


def turned(origin):
    """A frame whose y axis looks from the right wall into the chamber."""
    def frame(x, y, z):
        return origin[0] - y, origin[1] + x, origin[2] + z
    return frame


# --- The place of the guard --------------------------------------------------------------

def build_guard_place(batch):
    """His bench with a blanket and a crate below, a stool for a table, a shelf, an iron board with
    chalk strokes, his coat on a hook, a bucket and a boat hook."""
    rng = random.Random(67)
    kit = furniture.Kit(batch, "Guard")
    (x0, floor, z0), (x1, seat, z1) = map(float, BENCH.low), map(float, BENCH.high)
    wood, dark, iron = kit("wood"), kit("wood_dark"), kit("iron")
    middle, end = (x0 + x1) / 2, z1 - 0.4
    # The bench: two boards on trestles.
    for x in (x0 + 0.105, x1 - 0.105):
        board(wood, (x, seat, z0 + 0.01), (x, seat, end), 0.2, 0.038, geo.tint(rng, (0.9, 0.8, 0.68), 0.06), rng,
              lambda _x, z: 0.85 + 0.2 * smoothstep(0.6, 0.1, abs(z - z0 - 0.5)), 4)
    for z in (z0 + 0.12, end - 0.12):
        geo.box(dark, geo.Frame((middle, floor, z)), (0, (seat - floor - 0.038) / 2, 0), (0.36, seat - floor - 0.04, 0.045), (0.75, 0.68, 0.6))
    geo.beam(dark, (middle, floor + 0.14, z0 + 0.14), (middle, floor + 0.14, end - 0.14), 0.03, 0.07, (0.7, 0.64, 0.56))
    furniture.crate(kit, geo.Frame((middle + 0.03, floor, z0 + 0.5), math.pi / 2), rng, 0.46, 0.27, 0.3)
    blanket_roll(kit, (middle + 0.02, seat, z0 + 0.2), rng)
    # The stool with his supper.
    stool = geo.Frame((middle + 0.02, floor, z1 - 0.17), math.pi / 2)
    furniture.stool(kit, stool, rng, seat - floor)
    mug(kit("iron_painted"), stool.moved(-0.08, seat - floor, 0.05, 0.7), (1.0, 1.0, 1.0))
    bowl = stool.moved(0.07, seat - floor, -0.03)
    geo.lathe(kit("iron_painted"), bowl, [(0.035, 0), (0.05, 0.012), (0.078, 0.05), (0.074, 0.05), (0.045, 0.014), (0, 0.012)], 12, (0.85, 0.9, 0.9))
    geo.tube(iron, [bowl(-0.01, 0.02, 0.0), bowl(0.06, 0.058, 0.03), bowl(0.12, 0.078, 0.055)], [0.006, 0.004, 0.005], 4, (0.9, 0.85, 0.8))
    # A shelf on the wall, with a tin, a mug and the end of a candle.
    wall = geo.Frame((HALF - 0.012, 1.42, 30.3), -math.pi / 2)
    geo.box(wood, wall, (0, 0, 0.085), (0.62, 0.022, 0.17), geo.tint(rng, (0.86, 0.76, 0.64), 0.05), 0.003)
    for x in (-0.22, 0.22):
        geo.beam(iron, wall(x, -0.012, 0.15), wall(x, -0.13, 0.004), 0.018, 0.006, OLD_IRON)
        geo.beam(iron, wall(x, -0.014, 0.005), wall(x, -0.014, 0.16), 0.018, 0.006, OLD_IRON)
    mug(kit("iron_painted"), wall.moved(-0.2, 0.011, 0.09, 2.2), (0.9, 0.95, 1.0))
    tin = wall.moved(0.02, 0.011, 0.085, 0.3)
    geo.lathe(iron, tin, [(0.045, 0), (0.045, 0.1), (0.041, 0.1), (0.041, 0.02), (0, 0.02)], 12, (0.95, 0.85, 0.75))
    for lean, height in ((0.02, 0.19), (-0.024, 0.17), (0.005, 0.21)):
        geo.tube(dark, [tin(0, 0.02, 0), tin(lean, height, lean * 0.6)], 0.004, 4, (1.0, 0.9, 0.7))
    geo.lathe(kit("plaster"), wall.moved(0.2, 0.011, 0.09), [(0.036, 0), (0.03, 0.007), (0.014, 0.012), (0.012, 0.055), (0.0, 0.05)], 8, (1.0, 0.96, 0.85))
    chalk_board(kit, geo.Frame((HALF - 0.012, 1.98, 30.3), -math.pi / 2), rng)
    # The coat hangs in the corner behind the bench, over the bucket.
    peg = geo.Frame((HALF - 0.13, 2.0, z0 - 0.17), -math.pi / 2)
    geo.tube(iron, [(HALF + 0.01, 2.03, z0 - 0.17), (HALF - 0.1, 2.02, z0 - 0.17), (HALF - 0.12, 2.06, z0 - 0.17)], 0.008, 5, DARK_IRON)
    cloth.coat(kit("coat"), peg, rng, (0.55, 0.5, 0.46), 0.94)
    furniture.bucket(kit, geo.Frame((HALF - 0.24, floor, GATE_Z1 + 0.19), 0.4), rng, 0.14, 0.26)
    # A mat of plaited straw where he stands.
    straw = geo.Frame((1.5, DECK_Y + 0.004, 30.5), 0.05)
    for i in range(8):
        geo.box(kit("rope"), straw, ((i - 3.5) * 0.068, 0.004, rng.uniform(-0.012, 0.012)), (0.064, 0.012, 0.92), geo.tint(rng, (0.46, 0.43, 0.37), 0.14), 0.004)
    # The boat hook leans between the bench and the rail.
    foot, tip = np.array([HALF - 0.12, floor, z1 + 0.05]), np.array([HALF - 0.045, 2.42, z1 - 0.16])
    pole = [tuple(map(float, foot + (tip - foot) * t)) for t in (0.0, 0.35, 0.7, 1.0)]
    geo.tube(wood, pole, [0.019, 0.02, 0.018, 0.016], 7, (0.95, 0.82, 0.66))
    way = unit(tip - foot)
    socket = [tuple(map(float, tip + way * d)) for d in (-0.12, 0.05, 0.2)]
    geo.tube(iron, socket, [0.022, 0.017, 0.002], 7, (0.9, 0.85, 0.82))
    hook = [tuple(map(float, tip + np.array(d))) for d in ((0, 0.0, 0), (0, 0.05, -0.07), (0, 0.01, -0.12), (0, -0.06, -0.12))]
    geo.tube(iron, hook, [0.011, 0.01, 0.008, 0.002], 6, (0.9, 0.85, 0.82))
    keys(iron, rng)


def blanket_roll(kit, place, rng):
    """His blanket, rolled up across the bench and tied with cord."""
    x, y, z = place
    r, half, turns = 0.098, 0.19, 14
    wave = [1 + 0.05 * math.sin(3 * k) + rng.uniform(-0.03, 0.03) for k in range(turns)]
    rows = []
    for t in geo.spread(-1, 1, 8):
        # Pressed in where the cords are, and flat on the bench.
        slim = 1 - 0.13 * max(0.0, 1 - abs(abs(t) - 0.55) / 0.14)
        rows.append([(x + half * t, max(y + r * 0.92 + r * slim * wave[k] * math.sin(2 * math.pi * k / turns), y + 0.002),
                      z + r * slim * wave[k] * math.cos(2 * math.pi * k / turns)) for k in range(turns)])
    wool, dark = (0.95, 0.74, 0.62), (0.5, 0.42, 0.4)
    stripes = [dark if i in (1, 7) else wool for i in range(9)]
    faces = [(i * turns + k, (i + 1) * turns + k, (i + 1) * turns + (k + 1) % turns, i * turns + (k + 1) % turns) for i in range(8) for k in range(turns)]
    kit("coat").add([p for row in rows for p in row], faces, [c for c in stripes for _ in range(turns)], True)
    for i, side in ((0, -1), (8, 1)):
        # The end shows the layers as a spiral of ridges.
        centre, ends, tints = (x + side * (half - 0.012), y + r * 0.92, z), [], []
        for ring in range(5):
            k = 1 - ring / 5
            for j in range(turns):
                p = rows[i][j]
                dip = 0.012 * (ring % 2)
                ends.append((p[0] - side * dip, centre[1] + (p[1] - centre[1]) * k, centre[2] + (p[2] - centre[2]) * k))
                tints.append(geo.shade(wool, 0.45 if ring % 2 else 0.95))
        ends.append(centre)
        tints.append(geo.shade(wool, 0.5))
        fan = [(q * turns + j, q * turns + (j + 1) % turns, (q + 1) * turns + (j + 1) % turns, (q + 1) * turns + j) for q in range(4) for j in range(turns)]
        fan += [(4 * turns + j, 4 * turns + (j + 1) % turns, 5 * turns) for j in range(turns)]
        kit("coat").add(ends, [f if side < 0 else f[::-1] for f in fan], tints)
    for t in (-0.55, 0.55):
        ring = [(x + half * t, max(y + r * 0.92 + r * 0.9 * math.sin(k), y + 0.004), z + r * 0.9 * math.cos(k)) for k in geo.spread(0, 2 * math.pi, 14)]
        geo.tube(kit("rope"), ring, 0.007, 5, furniture.cord(rng), False)


def mug(part, frame, colour):
    """An enamelled mug whose handle looks along +x."""
    geo.lathe(part, frame, [(0.034, 0), (0.038, 0.004), (0.04, 0.078), (0.036, 0.08), (0.034, 0.012), (0, 0.01)], 12,
              lambda i, _j: colour if i < 4 else geo.shade(colour, 0.5))
    geo.tube(part, [frame(0.037, 0.066, 0), frame(0.062, 0.06, 0), frame(0.064, 0.032, 0), frame(0.038, 0.018, 0)], 0.0045, 5, colour, False)


def chalk_board(kit, frame, rng):
    """A painted iron sheet in a wooden frame. He makes a stroke for everybody who passes."""
    width, height = 0.62, 0.42
    geo.box(kit("iron_painted"), frame, (0, 0, 0.012), (width, height, 0.008), (0.75, 0.8, 0.8))
    for y in (-1, 1):
        geo.box(kit("wood"), frame, (0, y * height / 2, 0.016), (width + 0.05, 0.034, 0.024), geo.tint(rng, (0.85, 0.72, 0.58), 0.06), 0.004)
    for x in (-1, 1):
        geo.box(kit("wood"), frame, (x * width / 2, 0, 0.015), (0.034, height, 0.022), geo.tint(rng, (0.85, 0.72, 0.58), 0.06), 0.004)
    chalk = kit("paint")

    def stroke(x_a, y_a, x_b, y_b, wide):
        dx, dy = x_b - x_a, y_b - y_a
        length = math.hypot(dx, dy)
        across = (-dy / length * wide / 2, dx / length * wide / 2)
        vertices, colours = [], []
        for t in (0.0, 0.3, 0.7, 1.0):
            k = rng.uniform(0.6, 1.1)
            for s in (-1, 1):
                vertices.append(frame(x_a + dx * t + s * across[0] * k, y_a + dy * t + s * across[1] * k, 0.0185))
                colours.append((rng.uniform(0.7, 1.0),) * 3)
        chalk.add(vertices, [(2 * i + 1, 2 * i, 2 * i + 2, 2 * i + 3) for i in range(3)], colours)

    for row, groups in enumerate((5, 5, 3)):
        y, x = 0.13 - row * 0.115, -0.265
        for group in range(groups):
            last = row == 2 and group == groups - 1
            for i in range(2 if last else 4):
                lean = rng.uniform(-0.008, 0.008)
                stroke(x + i * 0.02, y - 0.034 + rng.uniform(-0.006, 0.006), x + i * 0.02 + lean, y + 0.034 + rng.uniform(-0.006, 0.006), 0.007)
            if not last:
                stroke(x - 0.012, y - 0.026, x + 0.074, y + 0.024, 0.007)
            x += 0.108 + rng.uniform(-0.006, 0.006)


def keys(iron, rng):
    """A ring of keys on a nail beside the gate, flat against the wall."""
    x, y, z = 1.42, 1.62, GATE_Z1 + 0.022
    geo.tube(iron, [(x, y + 0.045, GATE_Z1 - 0.02), (x, y + 0.05, GATE_Z1 + 0.045)], 0.005, 5, DARK_IRON)
    ring = [(x + 0.045 * math.sin(k), y + 0.045 * math.cos(k), z + 0.004) for k in geo.spread(0, 2 * math.pi, 14)]
    geo.tube(iron, ring, 0.0035, 4, (0.95, 0.9, 0.85), False)
    for turn in (-0.55, -0.25, 0.05, 0.4):
        k = math.pi + turn
        root = np.array([x + 0.045 * math.sin(k), y + 0.045 * math.cos(k), z + rng.uniform(0.0, 0.012)])
        way = np.array([math.sin(turn * -0.45), -math.cos(turn * 0.45), 0.0])
        length = rng.uniform(0.09, 0.13)
        tone = geo.tint(rng, (0.95, 0.85, 0.75), 0.12)
        geo.tube(iron, [tuple(map(float, root + way * d)) for d in (0.0, length)], 0.0045, 5, tone)
        tooth = root + way * (length - 0.018)
        side = np.array([-way[1], way[0], 0.0])
        geo.beam(iron, tuple(map(float, tooth)), tuple(map(float, tooth + side * 0.026)), 0.006, 0.022, tone)


# --- How the water runs to the outlet ----------------------------------------------------

# The corners of the mesh of the water lie on every half metre, in level/water_surface.tscn.
CORNER = 0.5
CURRENT_FILE = common.ROOT / "level" / "outlet_current.json"
# An eddy turns slowly in the corner between the outlet and the end wall: x, z, how far it reaches,
# turns in a second.
EDDY = (-2.2, 35.5, 0.75, 0.06)


def write_current():
    """For every corner of the water around the outlet, see outlet/current.py: how far its line lies
    beside it and how far its water is behind, the direction in which it runs, how much the water
    drops there, how much foam it has, how much light reaches it, and how calm it is. And the eddy."""
    middle = [drain_place(float(a), 0.0, 0.0)[::2] for a in spread(0.0, DRAIN_LENGTH, 0.35)]
    current = Current(HALF, ARCH_Z1 + 0.2, START_Z, middle, BLIND_R * 0.95)
    first = np.floor(np.array([current.corner[0], ARCH_Z1 + 0.2]) / CORNER) * CORNER
    last = np.array([HALF, START_Z + CORNER])
    columns, rows = (int(n) + 1 for n in np.round((last - first) / CORNER))
    cells = []
    for row in range(rows):
        for column in range(columns):
            place = first + np.array([column, row]) * CORNER
            cells.append([round(float(v), 4) + 0.0 for v in current_at(current, place)])
    text = json.dumps({
        "_comment": "Written by tools/blender/zone_2.py: how the water runs to the outlet of the canal. Each cell is a corner of "
                    "the mesh of the water, row by row along x: x and z of its line beside it, x and z of its direction, "
                    "how far it drops, its foam, its light, how calm it is. The eddy: x, z, how far it reaches, turns in a second.",
        "eddy": EDDY,
        "corner": [float(v) for v in first], "step": CORNER, "columns": columns, "cells": cells,
    }, indent=None)
    CURRENT_FILE.write_text(text.replace("[[", "[\n[").replace("], [", "],\n[") + "\n")
    print(f"[poltva] wrote level/{CURRENT_FILE.name}")


def current_at(current, place):
    along, aside = current.on_path(place[None])
    along = float(along[0]) if place[0] < -HALF else 0.0
    if place[0] < -HALF and aside[0] > BLIND_R + CORNER * 1.5:
        return [0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0]
    line, way, calm = current.at_corner(place)
    # Upstream the bend begins without a seam.
    share = smoothstep(ARCH_Z1 + 0.2, GATE_Z1 + 0.6, place[1])
    line = (line - place) * share
    way = unit(np.array([0.0, 1.0]) * (1 - share) + way * share)
    in_mouth = smoothstep(BLIND_R + 0.6, BLIND_R - 0.3, abs(place[1] - BLIND_Z)) if place[0] >= -HALF else 1.0
    before = -HALF - place[0]
    drop = 0.13 * smoothstep(-0.8, 1.2, before) * in_mouth
    foam = smoothstep(-1.5, -0.1, before) * smoothstep(1.9, 0.5, before) * in_mouth
    # Water full of air is paler. That shows the way into the outlet from far away too.
    pale = 1 + 0.9 * math.exp(-(max(math.dist(place, (-HALF, BLIND_Z)) - 0.6, 0.0) / 1.3) ** 2) if place[0] >= -HALF - CORNER else 1.9
    # The eddy is drawn where the water is calm, so all corners of the meshes that it touches are.
    away, reach = math.dist(place, EDDY[:2]), EDDY[2]
    still = max(calm * share, smoothstep(reach + CORNER * 1.5, reach * 0.6, away)) if place[0] >= -HALF - CORNER else 0.0
    return [*line, *way, drop, foam, drain_light(along) * pale, still]


# --- Everything --------------------------------------------------------------------------

class ArchPart(Part):
    """A part whose points have UVs, for the material brick_arch."""

    def __init__(self, name):
        super().__init__(name)
        self.uvs = []

    def build(self):
        obj = super().build()
        if len(self.uvs) != len(self.points):
            raise ValueError(f"{self.name}: {len(self.uvs)} UVs for {len(self.points)} points")
        corners = np.empty(len(obj.data.loops), dtype=np.int32)
        obj.data.loops.foreach_get("vertex_index", corners)
        # The export turns v around.
        values = np.array(self.uvs, dtype=np.float32) * (1, -1) + (0, 1)
        obj.data.uv_layers.new(name="UVMap").uv.foreach_set("vector", values[corners].ravel())
        return obj


def build():
    # The shell and the bed cast no shadows (see zone_2.glb.import); the masonry in the room does.
    shell, masonry, arches, bed = Part("Shell"), Part("Masonry"), ArchPart("Ceiling"), Part("Bed")
    build_side_walls(shell)
    build_start_wall(shell)
    build_ceiling(shell, arches)
    build_drain(shell, bed)
    build_bed(bed, shell)
    build_gate_wall(masonry)
    build_hall_arch(masonry)
    build_piers(masonry)
    total = 0
    for part in (shell, masonry, arches, bed):
        part.build()
        triangles = sum(len(face) - 2 for face in part.faces)
        total += triangles
        print(f"[poltva] {part.name}: {triangles} triangles, {len(part.materials)} materials")
    batch = geo.Batch()
    build_deck(batch)
    build_rails(batch)
    build_ironwork(batch)
    build_guard_place(batch)
    build_bars(batch)
    batch.build()
    for name, triangles in sorted(batch.triangles().items()):
        total += triangles
        print(f"[poltva] {name}: {triangles} triangles")
    print(f"[poltva] zone_2: {total} triangles")
    common.split_for_lamps(ZONE.lamps(TUNNEL, BELL_ROOM))
    common.export("zone_2.glb")
    write_current()


common.run(build)
