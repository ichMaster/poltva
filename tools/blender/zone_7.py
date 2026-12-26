"""The upper walkway: a ledge high on the wall of a deep shaft, and the plank door at its end.

Writes two models. zone_7.glb is everything that stands still. zone_7_door.glb is the leaf of the
door with its bolt and its bar, drawn around the middle of the leaf, because the leaf slides away.
The leaf hangs before the wall of the hall. On that side old boards are nailed all over it, so that
the doorway and its stone frame cannot be seen there: see props/boarding.py for what is around them.

The solid ground is made of the blocks of zone_7_walkway.tscn, and all sizes come from there. Iron
girders cross the shaft from wall to wall with small brick vaults between them, and everything else
keeps to their rhythm: the piers of the ledge wall stand under every second girder, those of the
far wall under the others. A girder runs over every lamp of the ledge, so that the lamp has
something to hang from. When the lamps move, build the model again.
"""

import math
import pathlib
import random
import sys

import numpy as np

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402
import hall_structure as masonry  # noqa: E402
import zone_blocks  # noqa: E402
from hall_structure import (  # noqa: E402
    arch_outline, circle_outline, inside, perlin, pieces, polygon, sheet, smoothstep, spread, strip, strip_normals,
    triangulate)
from props import boarding, cloth, furniture, geo, marks  # noqa: E402
from props.geo import lerp  # noqa: E402

ZONE = zone_blocks.read("zone_7_walkway")
NEIGHBOURS = [zone_blocks.read(name) for name in ("zone_5_passage", "zone_6_sluice")]


def _low(path):
    return [float(v) for v in ZONE.blocks[path].low]


def _high(path):
    return [float(v) for v in ZONE.blocks[path].high]


# --- Sizes, from the solid blocks ----------------------------------------------------------

FLOOR_Y = _high("Floor/LedgeNear")[1]
START_Z, END_Z = _low("Floor/LedgeFar")[2], _high("Floor/LedgeNear")[2]  # from the sluice hall to the main hall
WALL_X, EDGE_X = _high("Walls/LedgeWallNear")[0], _high("Floor/LedgeNear")[0]
SHAFT_X = _low("Walls/ShaftWallFar")[0]
SHAFT_START_Z = _high("Walls/ShaftEndAtSluice")[2]
BED_Y, CEILING_Y = _high("Walls/ShaftBed")[1], _low("Walls/Ceiling")[1]
DOOR_LEFT, DOOR_RIGHT = _high("Connections/ThresholdLeft")[0], _low("Connections/ThresholdRight")[0]
DOOR_TOP, DOOR_BACK_Z = _low("Connections/ThresholdLintel")[1], _high("Connections/ThresholdFloor")[2]
LANDING_TOP = float(NEIGHBOURS[1].blocks["Connections/StairCeiling"].low[1])
RAIL_X, RAIL_TOP_Y = (float(v) for v in ZONE.blocks["Props/RailTop"].center[:2])
RAIL_MIDDLE_Y = float(ZONE.blocks["Props/RailMiddle"].center[1])
RAIL_POSTS = sorted(float(b.center[2]) for path, b in ZONE.blocks.items() if path.startswith("Props/RailPost"))
LAMPS = sorted((light for path, light in ZONE.lights.items() if "LedgeLamp" in path), key=lambda light: light.place[2])
DOOR = [float(v) for v in ZONE.nodes["Connections/DoorToHall"][1]]
# The doorway in the wall of the hall is a little narrower than the way through this zone.
HALL_DOOR = common.LAYOUT["openings"]["upper_walkway"]

# --- What the model adds to them -----------------------------------------------------------

BRICK, COURSE = 0.26, 0.075   # a brick with its joint, as the brick material lays them
SLAB, SLAB_ROW = 0.9, 0.6     # a slab along and across the ledge, as the stone material lays them
WALL_TOP = CEILING_Y + 0.42   # the walls end behind the vaults
FOOT_Y = BED_Y - 0.2
GIRDER_PITCH = 2.2
FLANGE_Y = CEILING_Y - 0.1    # underside of the girders
RISE = 0.4                    # of the vaults between them
FACE_OUT = 0.2                # the front of the far wall stands before its solid block
COPING_X, COPING_OUT = EDGE_X - 0.38, 0.08
SILL_Y, BAND_Y = 2.7, 7.5     # stone courses of the far wall
ARCH_SPRING_Y, PIER = 5.2, 0.8
OUTLET_Y, OUTLET_R = 5.55, 0.48
TUNNEL_DEPTH = 2.6
PIPE_Y = 7.86
CABLE_Y = 7.62

STONE, CALCITE, OCHRE, GLOW = "zone_7_stone", "zone_7_calcite", "zone_7_ochre", "zone_7_glow"
WARM = (1.0, 0.62, 0.27)


def _girders():
    """One girder over every lamp of the ledge, and between them at an even distance."""
    fixed = [float(light.place[2]) for light in LAMPS]
    places = []
    for a, b in zip(fixed, fixed[1:]):
        places += [float(z) for z in np.linspace(a, b, round((b - a) / GIRDER_PITCH) + 1)[:-1]]
    places.append(fixed[-1])
    step = places[1] - places[0]
    while places[0] - step > SHAFT_START_Z + 0.4:
        places.insert(0, places[0] - step)
    while places[-1] + step < END_Z - 0.4:
        places.append(places[-1] + step)
    return places


GIRDERS = _girders()
NEAR_PIERS, FAR_PIERS = GIRDERS[0::2], GIRDERS[1::2]
# Objects along the walkway end behind a pier or a girder, where nobody sees the cut.
CUTS_NEAR = [NEAR_PIERS[len(NEAR_PIERS) * i // 4] for i in (1, 2, 3)]
CUTS_FAR = [FAR_PIERS[len(FAR_PIERS) * i // 4] for i in (1, 2, 3)]
NEAR_BAYS = list(zip([START_Z] + NEAR_PIERS, NEAR_PIERS + [END_Z]))
FAR_BAYS = list(zip([SHAFT_START_Z] + FAR_PIERS, FAR_PIERS + [END_Z]))
ARCH_R = (FAR_PIERS[1] - FAR_PIERS[0] - PIER) / 2


def middle(bay):
    return (bay[0] + bay[1]) / 2


# What the bays of the two walls show, from the sluice hall to the main hall.
NEAR_SHOWS = ["", "niche", "walled_door", "niche", "vent", "niche", "tally", "niche", "niche", ""]
FAR_SHOWS = ["rungs", "outlet", "calcite", "fallen", "open", "pipes", "outlet", "plaster", "plain", ""]
assert (len(NEAR_SHOWS), len(FAR_SHOWS)) == (len(NEAR_BAYS), len(FAR_BAYS)), "the lamps have moved so far that the bays are others"
NICHE_HALF, NICHE_FOOT, NICHE_SPRING, NICHE_DEPTH = 0.42, FLOOR_Y + 0.72, FLOOR_Y + 1.42, 0.34
VENT = (0.36, FLOOR_Y + 0.35, FLOOR_Y + 0.95)  # half width, foot, spring


def in_bay(bays, number, offset):
    """A place along the wall: metres from the middle of a bay."""
    return middle(bays[number]) + offset


# Where the face of the brickwork has fallen out: z, y, width, height.
FALLEN_NEAR = [(in_bay(NEAR_BAYS, *place), *size) for place, size in (
    ((1, -1.24), (6.15, 0.8, 0.5)), ((3, -1.29), (7.0, 0.7, 0.5)), ((4, -1.32), (6.85, 0.95, 0.6)), ((4, 1.4), (6.0, 0.6, 0.45)),
    ((5, 1.4), (6.1, 0.7, 0.45)), ((6, 1.45), (7.15, 0.6, 0.35)), ((7, -1.35), (6.0, 0.8, 0.5)), ((8, -1.24), (7.1, 0.65, 0.4)))]
FALLEN_LOW = [(in_bay(FAR_BAYS, *place), *size) for place, size in (
    ((1, -1.1), (1.4, 1.1, 0.7)), ((4, -2.0), (0.9, 0.9, 0.6)), ((7, -1.3), (1.7, 1.2, 0.7)))]
FALLEN_DEPTH = 0.07
# Goes over into brickwork without any light, which the haze still lies upon.
PLASTER = 0.016
INTO_THE_DARK = (1.0, 0.6, 0.33, 0.16, 0.06, 0.0)
# Drains near the bed: z, y, radius.
LOW_DRAINS = [(in_bay(FAR_BAYS, 2, -1.1), 0.55, 0.34), (in_bay(FAR_BAYS, 5, 1.2), 0.75, 0.4), (in_bay(FAR_BAYS, 8, -1.5), 0.35, 0.3)]

# Marks that water has left, as (z, top, half width, length, share of red, green and blue it takes).
RED = (0.35, 0.62, 0.8)
DARK = (0.5, 0.5, 0.5)
STAINS_NEAR = [(in_bay(NEAR_BAYS, *place), *mark) for place, mark in (
    ((0, 0.0), (8.1, 0.5, 2.5, DARK)), ((3, 0.0), (7.95, 0.5, 2.2, DARK)), ((5, -1.6), (7.8, 0.25, 1.6, RED)), ((7, 0.5), (7.9, 0.6, 2.3, DARK)),
    ((8, 0.8), (7.8, 0.2, 1.2, RED)))]
STAINS_FAR = []


# --- Tints ----------------------------------------------------------------------------------

def weather(p):
    """Tint of the old walls: blotches, soot under the ceiling and shade down in the shaft."""
    x, y, z = map(float, p)
    shade = 0.9 + 0.11 * perlin(x, y, z, 0.24) + 0.11 * perlin(x, y, z, 0.95)
    shade *= 1 - 0.35 * smoothstep(CEILING_Y - 0.7, CEILING_Y + 0.1, y)
    shade *= 1 - 0.3 * smoothstep(2.0, BED_Y, y)
    if x < EDGE_X - 0.2 and y < FLOOR_Y + 0.6:
        shade *= 1 - 0.4 * smoothstep(0.45, 0.0, y - FLOOR_Y) * (0.75 + 0.5 * perlin(x, y, z, 1.7))
    return np.array([shade, shade * 0.985, shade * 0.95])


def stained(stains):
    """The weather with the marks of running water."""
    def tint(p):
        colour = weather(p)
        y, z = float(p[1]), float(p[2])
        for at, top, half, length, takes in stains:
            away = abs(z - at)
            if away > half or y > top + 0.1 or y < top - length:
                continue
            wander = 0.8 + 0.6 * perlin(z * 5, y * 0.7, at, 0.9)
            strength = smoothstep(half, half * 0.2, away) * smoothstep(top - length, top, y) * wander
            colour = colour * (1 - np.array(takes) * min(max(strength, 0.0), 1.0))
        return colour
    return tint


def mottled(level, rng, amount=0.12):
    """A tint factor for one stone or brick."""
    shade = level + rng.uniform(-amount, amount)
    return np.array([shade, shade * rng.uniform(0.95, 1.0), shade * rng.uniform(0.9, 1.0)])


# --- Walls as frames: a place along, up and out of the wall ----------------------------------

def near(z, y, out):
    """The wall beside the ledge. People touch it, so it is out of true by a centimetre only."""
    move = 0.011 * perlin(1, y, z, 0.6) + 0.006 * perlin(1, y, z, 1.8)
    return WALL_X + out + move, y, z


def far(z, y, out):
    """The wall across the shaft, `out` from the front of its piers."""
    move = 0.04 * perlin(9, y, z, 0.3) + 0.018 * perlin(9, y, z, 1.0)
    return SHAFT_X - FACE_OUT - out - move, y, z


def panel(z, y, out):
    """The back of its arches."""
    return far(z, y, out - FACE_OUT)


def hall_end(x, y, out):
    return x, y, END_Z - out


def sluice_end(x, y, out):
    return x, y, SHAFT_START_Z + out


TO_SHAFT, TO_LEDGE = np.array([1.0, 0, 0]), np.array([-1.0, 0, 0])
TO_HALL, TO_SLUICE = np.array([0, 0, 1.0]), np.array([0, 0, -1.0])
UP = np.array([0, 1.0, 0])


# --- Pieces of masonry ----------------------------------------------------------------------

class LaidPart(masonry.Part):
    """A part whose courses lie as its UV says, in metres along and across them."""

    def __init__(self, name):
        super().__init__(name)
        self.uvs = []

    def build(self):
        obj = super().build()
        assert len(self.uvs) == len(self.points), "every point has a UV"
        layer = obj.data.uv_layers.new(name="UVMap")
        for loop in obj.data.loops:
            u, v = self.uvs[loop.vertex_index]
            # The exporter turns v around, because glTF counts it from the top.
            layer.uv[loop.index].vector = (u, 1.0 - v)
        return obj


def block(part, place, a, b, c, material, chamfer=0.0, tint=1.0, closed=False, colour=weather):
    """A stone or brick given by ranges along, up and out. Its back stays open unless it is closed."""
    (a0, a1), (b0, b1), (c0, c1), h = a, b, c, chamfer

    def ring(inset, out):
        return [np.array(place(s, t, out)) for s, t in
                ((a0 + inset, b0 + inset), (a1 - inset, b0 + inset), (a1 - inset, b1 - inset), (a0 + inset, b1 - inset))]

    back, shoulder = ring(0, c0), ring(0, c1 - h)
    front = ring(h, c1) if h else shoulder
    centre = np.mean(back + shoulder, axis=0)
    tone = np.asarray(colour(np.mean(front, axis=0))) * tint

    def face(points, shades, normals=None):
        colours = {tuple(p): tone * f for p, f in zip(points, shades)}
        polygon(part, points, material, np.mean(points, axis=0) - centre, lambda p: colours[tuple(p)], normals)

    def normal_of(points):
        n = masonry.unit(np.cross(points[1] - points[0], points[2] - points[0]))
        return n if np.dot(n, np.mean(points, axis=0) - centre) > 0 else -n

    ahead = normal_of(front)
    face(front, [1.0] * 4)
    if closed:
        face(back, [0.6] * 4)
    for i in range(4):
        j = (i + 1) % 4
        side = [back[i], back[j], shoulder[j], shoulder[i]]
        face(side, [0.55, 0.55, 0.95, 0.95])
        if h:
            sideways = normal_of(side)
            face([shoulder[i], shoulder[j], front[j], front[i]], [1.0] * 4, [sideways, sideways, ahead, ahead])


def voussoirs(part, place, a, b, radius, height, proud, rng, start=0.0, sweep=math.pi, depth=0.12, pitch=COURSE,
              material="brick_wall", level=0.85):
    """A ring of bricks on edge around a round opening."""
    count = max(round(sweep * radius / pitch), 3)
    joint = 0.0028 / radius
    scale = radius + height / 2
    for i in range(count):
        t0, t1 = start + sweep * i / count + joint, start + sweep * (i + 1) / count - joint
        shift = rng.uniform(-0.006, 0.006)

        def at(s, r, out):
            return place(a + r * math.cos(s / scale), b + r * math.sin(s / scale), out)

        block(part, at, (t0 * scale, t1 * scale), (radius - 0.01 + shift, radius + height + shift),
              (-depth, proud + rng.uniform(-0.007, 0.007)), material, 0.007, mottled(level, rng, 0.17))


def reveal(part, place, path, back, toward, front=0.0, material="brick_wall", level=0.8, fade=(1.0, 0.72, 0.45)):
    """The sides of an opening, from the front of the wall back to `back`, a negative number. The
    tints of `fade` lie at even distances; one that ends near 0 goes over into darkness."""
    outs = [front + (back - front) * i / (len(fade) - 1) for i in range(len(fade))]
    rows = np.array([[place(a, b, out) for a, b in path] for out in outs])
    target = np.array(place(*toward, back * 0.5))
    depth = {tuple(np.round(p, 5)): f for row, f in zip(rows, fade) for p in row}
    strip(part, rows, material, lambda p: target - p, lambda p: weather(p) * level * depth[tuple(np.round(p, 5))])


def missing_bricks(z, y, width, height, rng):
    """The edge of a hole in the face of a wall, in steps along the joints of the material."""
    lowest, rows = round((y - height / 2) / COURSE), max(int(height / COURSE), 3)
    right, left = [], []
    first = last = z
    for i in range(rows):
        low = (lowest + i) * COURSE
        reach = width / 2 * math.sqrt(1 - ((i + 0.5) / rows * 2 - 1) ** 2)
        if i == 0 or rng.random() < 0.6:
            first = round((z - reach + rng.uniform(-0.1, 0.1)) / BRICK * 2) * BRICK / 2
        if i == 0 or rng.random() < 0.6:
            last = round((z + reach + rng.uniform(-0.1, 0.1)) / BRICK * 2) * BRICK / 2
        last = max(last, first + BRICK)
        right += [(last, low), (last, low + COURSE)]
        left += [(first, low), (first, low + COURSE)]
    loop = right + left[::-1]
    return [q for i, q in enumerate(loop) if math.dist(q, loop[i - 1]) > 1e-6]


def fallen(part, place, hole, toward, rng):
    """The rough brickwork behind such a hole, and a few bricks that still stand out of it."""
    turn = math.copysign(1, sum(q[0] * r[1] - r[0] * q[1] for q, r in zip(hole, hole[1:] + hole[:1])))
    along = np.array(place(1.0, 0, 0)) - np.array(place(0.0, 0, 0))
    along[0] = 0
    for q, r in zip(hole, hole[1:] + hole[:1]):
        quad = [place(*q, 0.0), place(*r, 0.0), place(*r, -FALLEN_DEPTH - 0.03), place(*q, -FALLEN_DEPTH - 0.03)]
        polygon(part, quad, "brick_wall", turn * (along * (q[1] - r[1]) + UP * (r[0] - q[0])), 0.6 * weather(quad[0]))
    zs, ys = [q[0] for q in hole], [q[1] for q in hole]
    points = [(float(a), float(b)) for a in spread(min(zs), max(zs), 0.14) for b in spread(min(ys), max(ys), 0.14)
              if inside(hole, a, b) and min(math.dist(q, (a, b)) for q in hole) > 0.04]
    flat, triangles = triangulate(hole, [], points)
    sheet(lambda z: part, [place(a, b, -FALLEN_DEPTH + 0.025 * perlin(a, b, 3, 3.1)) for a, b in flat], triangles,
          "brick_wall", lambda p: toward, lambda p: weather(p) * 0.55)
    for _ in range(max(2, int(len(hole) / 6))):
        a, b = rng.choice(points) if points else (np.mean(zs), np.mean(ys))
        a, b = round(a / (BRICK / 2)) * BRICK / 2, math.floor(b / COURSE) * COURSE
        if inside(hole, a - 0.1, b + 0.03) and inside(hole, a + 0.1, b + 0.03):
            block(part, place, (a - 0.115, a + 0.115), (b + 0.005, b + 0.068), (-FALLEN_DEPTH - 0.02, rng.uniform(-0.05, -0.015)),
                  "brick_wall", 0.008, mottled(0.8, rng, 0.15))


def crust(part, place, alongs, ups, height, colour, material):
    """A layer on a wall as high as height(along, up) says. Where that is below zero the layer lies
    behind the wall, so its outline follows the numbers and not the grid."""
    n, m = len(ups), len(alongs)
    high = np.array([[height(float(a), float(y)) for a in alongs] for y in ups])
    points = np.array([[place(float(a), float(y), max(high[j, i], -0.008)) for i, a in enumerate(alongs)] for j, y in enumerate(ups)])
    a, y = float(alongs[m // 2]), float(ups[n // 2])
    toward = np.array(place(a, y, 1.0)) - np.array(place(a, y, 0.0))
    normals = strip_normals(points, lambda q: toward)
    turned = np.dot(np.cross(points[1, 0] - points[0, 0], points[0, 1] - points[0, 0]), toward) < 0
    numbers, faces = {}, []
    for j in range(n - 1):
        for i in range(m - 1):
            corners = [(j, i), (j + 1, i), (j + 1, i + 1), (j, i + 1)]
            if max(high[c] for c in corners) <= 0:
                continue
            face = [numbers.setdefault(c, len(numbers)) for c in corners]
            faces.append(tuple(face[::-1] if turned else face))
    if faces:
        used = list(numbers)
        part.add(np.array([points[c] for c in used]), np.array([normals[c] for c in used]),
                 [colour(points[c], high[c]) for c in used], faces, material)


def flow(part, place, along, top, half, length, material, rng, thick=0.02, edge=(0.46, 0.37, 0.32), core=(0.7, 0.65, 0.57)):
    """What water has laid on a wall: a thin ragged layer above, which divides into many narrow runs
    of different length further down. Where it is thin it has the tint `edge`, close to that of the wall."""
    seed = rng.uniform(0, 50)
    # Across the shaft nobody sees it from less than three metres.
    coarse = 1.7 if place in (far, panel) else 1.0
    edge, core = np.array(edge), np.array(core)

    def height(a, y):
        s, t = (a - along) / half, (top - y) / length
        side = 1 - abs(s) ** 2.5
        if side <= 0:
            return -1.0
        a += 0.02 * perlin(seed, a * 2, y, 1.3)
        broad, narrow = perlin(a, seed, y * 0.06, 9 / coarse), perlin(a, seed, y * 0.05, 27 / coarse)
        reach = side * (0.5 + 0.7 * broad + 0.8 * narrow)
        start = 0.08 + 0.2 * perlin(a, 7, seed, 5.0) + 0.1 * narrow
        body = min(1.0, 1.7 * (reach - t)) * min(1.0, 7 * (t - start) + 0.25) * min(1.0, 2 * side)
        patches = 0.42 * perlin(a, y * 0.6, seed, 6.0) + 0.25 * perlin(a, y, seed, 17 / coarse)
        return 0.75 * thick * (body * (0.62 + 0.5 * broad + 0.75 * narrow + patches) - 0.17) if body > 0 else -1.0

    def colour(q, h):
        k = smoothstep(0.0, 0.6 * thick, h)
        streak = 0.84 + 0.45 * perlin(float(q[2]), float(q[1]) * 0.12, seed, 21 / coarse) + 0.2 * perlin(*map(float, q), 2.2)
        return (edge * (1 - k) + core * k) * min(max(streak, 0.4), 1.25)

    crust(part, place, spread(along - half, along + half, 0.0115 * coarse), spread(top, top - length, 0.05 * coarse), height, colour, material)


# --- The parts of the model -----------------------------------------------------------------

class Model:
    """The objects of the model along the walkway. Masonry and things are kept apart, because their
    shading is made in different ways."""

    def __init__(self):
        self.masonry = {}
        self.things = geo.Batch()

    @staticmethod
    def _section(z, cuts):
        return 1 + sum(z > cut for cut in cuts)

    def part(self, name, z, cuts, kind=masonry.Part):
        key = f"{name}{self._section(z, cuts)}"
        if key not in self.masonry:
            self.masonry[key] = kind(key)
        return self.masonry[key]

    def ledge(self, z):
        return self.part("Ledge", z, CUTS_NEAR)

    def shaft(self, z):
        return self.part("Shaft", z, CUTS_FAR)

    def vault(self, z):
        return self.part("Vault", z, CUTS_NEAR, LaidPart)

    def thing(self, name, z, material):
        """Things: name is Iron for what holds the walkway together, or Goods for what people left."""
        return self.things.part(f"{name}{self._section(z, CUTS_NEAR)}", material)

    def kit(self, name, z):
        return lambda material: self.thing(name, z, material)


def grid_points(a0, a1, b0, b1, step):
    return [(float(a), float(b)) for a in spread(a0, a1, step)[1:-1] for b in spread(b0, b1, step)[1:-1]]


def edges(a0, a1, b0, b1, step):
    """The outline of a rectangle with points along its sides."""
    along, up = [float(a) for a in spread(a0, a1, step)], [float(b) for b in spread(b0, b1, step)]
    return [(a, b0) for a in along] + [(a1, b) for b in up[1:]] + [(a, b1) for a in along[::-1][1:]] + \
           [(a0, b) for b in up[::-1][1:-1]]


def build_floor(model):
    """Worn slabs, each a little out of level, and the coping along the edge of the shaft."""
    rng = random.Random(701)
    deep = FLOOR_Y - 0.022

    def slab(x0, x1, z0, z1):
        if x1 - x0 < 0.03 or z1 - z0 < 0.03:
            return
        lift, tilt_x, tilt_z = rng.uniform(-0.004, 0.004), rng.uniform(-0.006, 0.006), rng.uniform(-0.006, 0.006)
        tone = mottled(0.9, rng, 0.13)
        bevel = [min(rng.uniform(0.008, 0.02), (x1 - x0) / 4), min(rng.uniform(0.008, 0.02), (z1 - z0) / 4)]
        xs = [x0 + bevel[0], (x0 + x1) / 2, x1 - bevel[0]]
        zs = [float(z) for z in spread(z0 + bevel[1], z1 - bevel[1], 0.32)]

        def top(x, z):
            worn = 0.008 * math.exp(-((x - (WALL_X + EDGE_X) / 2) / 0.45) ** 2) * (1 + 0.5 * perlin(x, 0, z, 0.7))
            return FLOOR_Y + lift + tilt_x * ((x - x0) / (x1 - x0) - 0.5) + tilt_z * ((z - z0) / (z1 - z0) - 0.5) - worn

        def colour(x, z, k=1.0):
            dirt = 1 - 0.5 * smoothstep(0.45, 0.0, x - WALL_X) * (0.7 + 0.6 * perlin(x, 0, z, 1.3))
            path = 1 + 0.12 * math.exp(-((x - 2.75) / 0.5) ** 2)
            return tone * k * dirt * path * (0.94 + 0.14 * perlin(x, 0, z, 0.6))

        part = model.ledge((z0 + z1) / 2)
        points = [(x, top(x, z), z) for z in zs for x in xs]
        n = len(xs)
        faces = [(i * n + j, i * n + n + j, i * n + n + j + 1, i * n + j + 1) for i in range(len(zs) - 1) for j in range(n - 1)]
        part.add(points, [(0, 1, 0)] * len(points), [colour(x, z) for z in zs for x in xs], faces, "stone")
        # The bevel follows every point of the uneven top, so that no slit is left between them.
        rim = [(x, zs[0]) for x in xs] + [(xs[-1], z) for z in zs[1:]] + [(x, zs[-1]) for x in xs[-2::-1]] + [(xs[0], z) for z in zs[-2:0:-1]]
        outward = {xs[0]: x0, xs[-1]: x1}, {zs[0]: z0, zs[-1]: z1}
        for (xa, za), (xb, zb) in zip(rim, rim[1:] + rim[:1]):
            quad = [(outward[0].get(xa, xa), deep, outward[1].get(za, za)), (outward[0].get(xb, xb), deep, outward[1].get(zb, zb)),
                    (xb, top(xb, zb), zb), (xa, top(xa, za), za)]
            shades = dict(zip(quad, (0.35, 0.35, 0.85, 0.85)))
            polygon(part, quad, "stone", UP, lambda p, s=shades: colour(p[0], p[2], s[tuple(p)]))

    def paving(x0, x1, z0, z1):
        for row in range(math.floor(x0 / SLAB_ROW), math.ceil(x1 / SLAB_ROW)):
            shift = SLAB / 2 * (row % 2)
            for k in range(math.floor((z0 - shift) / SLAB), math.ceil((z1 - shift) / SLAB)):
                slab(max(row * SLAB_ROW, x0), min((row + 1) * SLAB_ROW, x1),
                     max(k * SLAB + shift, z0), min((k + 1) * SLAB + shift, z1))

    paving(WALL_X - 0.03, COPING_X, START_Z, END_Z)
    paving(DOOR_LEFT - 0.03, DOOR_RIGHT + 0.03, END_Z, DOOR_BACK_Z)

    def top_of(z, x, y):
        return x, y, z

    cuts = pieces(START_Z, END_Z, 0.8, 1.5, rng)
    for i, (z0, z1) in enumerate(zip(cuts, cuts[1:])):
        push, lift = rng.uniform(-0.02, 0.015), rng.uniform(-0.004, 0.004)
        part = model.ledge((z0 + z1) / 2)
        tone = mottled(0.92, rng, 0.12)
        edge = EDGE_X + COPING_OUT + push
        if i % 7 == 3:
            # A corner has broken off this one.
            z_cut = lerp(z0, z1, 0.62)
            block(part, top_of, (z0 + 0.004, z_cut), (COPING_X, edge), (FLOOR_Y - 0.2, FLOOR_Y + lift), STONE, 0.02, tone)
            block(part, top_of, (z_cut + 0.012, z1 - 0.004), (COPING_X, edge - 0.09), (FLOOR_Y - 0.2, FLOOR_Y + lift - 0.004), STONE, 0.03,
                  tone * 0.9)
        else:
            block(part, top_of, (z0 + 0.004, z1 - 0.004), (COPING_X, edge), (FLOOR_Y - 0.2, FLOOR_Y + lift), STONE,
                  rng.uniform(0.01, 0.022), tone)

    # What lies in the joints of the coping, or one would see the shaft through them.
    beds = spread(START_Z, END_Z, 10.0)
    for z0, z1 in zip(beds, beds[1:]):
        corners = [(COPING_X - 0.02, z0), (COPING_X - 0.02, z1), (EDGE_X - 0.02, z1), (EDGE_X - 0.02, z0)]
        polygon(model.ledge(float(z0 + z1) / 2), [(x, FLOOR_Y - 0.03, float(z)) for x, z in corners], "silt", UP, np.full(3, 0.5))

    # Under the coping: stone corbels, and the wall down to the bed, which only the water sees.
    def under(z, y, out):
        return EDGE_X + out, y, z

    for a, b in zip(GIRDERS, GIRDERS[1:]):
        for z in (a, (a + b) / 2):
            block(model.ledge(z), under, (z - 0.12, z + 0.12), (FLOOR_Y - 0.42, FLOOR_Y - 0.2), (-0.05, 0.24), STONE, 0.02, mottled(0.8, rng))
            block(model.ledge(z), under, (z - 0.1, z + 0.1), (FLOOR_Y - 0.62, FLOOR_Y - 0.42), (-0.05, 0.13), STONE, 0.02, mottled(0.75, rng))
    for z0, z1 in zip([START_Z] + CUTS_NEAR, CUTS_NEAR + [END_Z]):
        rows = [[under(float(z), y, 0.0) for z in spread(z0, z1, 1.1)] for y in (FOOT_Y, 0.4, 2.6, FLOOR_Y - 0.1)]
        strip(model.ledge((z0 + z1) / 2), rows, "brick_wall", lambda p: TO_SHAFT, weather)


def build_dirt(model):
    """Silt that has gathered where the ledge meets its wall, and pieces of brick below the holes."""
    rng = random.Random(713)
    zs = spread(START_Z, END_Z, 0.24)
    for a, b in zip(zs, zs[1:]):
        rows = []
        for z in (float(a), float((a + b) / 2), float(b)):
            much = smoothstep(-0.25, 0.45, perlin(2, 0, z, 0.8) + 0.4 * perlin(2, 5, z, 2.6))
            wide, high = 0.02 + 0.13 * much, 0.004 + 0.03 * much
            rows.append([near(z, FLOOR_Y + high, -0.004), near(z, FLOOR_Y + high * 0.55, wide * 0.45), near(z, FLOOR_Y - 0.008, wide)])
        strip(model.ledge(float(a)), rows, "silt", lambda p: np.array([0.4, 1.0, 0]), lambda p: np.full(3, 0.95 + 0.25 * perlin(p[0] * 3, 0, p[2], 2.0)))
    for z0, *_ in FALLEN_NEAR:
        for _ in range(rng.randint(2, 5)):
            z, x = z0 + rng.gauss(0, 0.25), WALL_X + rng.uniform(0.04, 0.13)
            turn = rng.uniform(0, math.pi)
            c, s, k = math.cos(turn), math.sin(turn), rng.uniform(0.25, 0.6)
            block(model.ledge(z), lambda a, b, h: (x + a * c + b * s, FLOOR_Y + h, z - a * s + b * c), (-0.06 * k, 0.06 * k), (-0.05 * k, 0.05 * k),
                  (-0.004, 0.06 * k), "brick_wall", 0.006, mottled(0.85, rng))


def build_near_wall(model):
    """The wall beside the ledge: shallow piers, niches and what else the bays show."""
    rng = random.Random(702)
    holes, tint = [], stained(STAINS_NEAR)
    for bay, shows in zip(NEAR_BAYS, NEAR_SHOWS):
        z = middle(bay)
        if shows == "niche":
            holes.append(arch_outline(z, NICHE_FOOT, NICHE_SPRING, NICHE_HALF, 0.08))
        elif shows == "vent":
            holes.append(arch_outline(z, VENT[1], VENT[2], VENT[0], 0.08))
        elif shows == "walled_door":
            holes.append(arch_outline(z, FLOOR_Y + 0.02, FLOOR_Y + 1.5, 0.5, 0.1))
    patches = [missing_bricks(*place, rng) for place in FALLEN_NEAR]
    step = 0.36
    points = grid_points(START_Z, END_Z, FLOOR_Y - 0.12, WALL_TOP, step)
    points += [(at + s * half, float(y)) for at, top, half, length, _ in STAINS_NEAR for s in (-0.8, -0.4, 0.0, 0.4, 0.8)
               for y in spread(max(top - length, FLOOR_Y), top, 0.18)]
    flat, triangles = triangulate(edges(START_Z, END_Z, FLOOR_Y - 0.12, WALL_TOP, step), holes + patches, points)
    sheet(model.ledge, [near(z, y, 0) for z, y in flat], triangles, "brick_wall", lambda p: TO_SHAFT, tint)
    for place, hole in zip(FALLEN_NEAR, patches):
        fallen(model.ledge(place[0]), near, hole, TO_SHAFT, rng)

    for z in NEAR_PIERS:
        half, out = 0.32, 0.048
        section = [(-half, -0.03), (-half, out - 0.012), (-half + 0.012, out), (half - 0.012, out), (half, out - 0.012), (half, -0.03)]
        ys = spread(FLOOR_Y - 0.03, WALL_TOP - 0.3, 0.3)
        part = model.ledge(z - 0.01)
        for (a0, c0), (a1, c1) in zip(section, section[1:]):
            normal = np.array([a1 - a0, 0, -(c1 - c0)])
            strip(part, [[near(z + a, y, c) for a, c in ((a0, c0), (a1, c1))] for y in ys], "brick_wall", lambda p, n=normal: n,
                  lambda p: tint(p) * 0.96)
        girder_pad(part, near, z, rng)
    for z in FAR_PIERS:
        girder_pad(model.ledge(z), near, z, rng)

    for bay, shows in zip(NEAR_BAYS, NEAR_SHOWS):
        z, part = middle(bay), model.ledge(middle(bay))
        if shows == "niche":
            niche(part, z, rng)
        elif shows == "vent":
            half, foot, spring = VENT
            opening = arch_outline(z, foot, spring, half, 0.08)
            reveal(part, near, opening + opening[:1], -1.0, (z, spring), fade=INTO_THE_DARK)
            polygon(part, [near(a, b, -0.99) for a, b in opening], "brick_wall", TO_SHAFT, np.zeros(3))
            voussoirs(part, near, z, spring, half, 0.2, 0.018, rng)
            block(part, near, (z - half - 0.12, z + half + 0.12), (foot - 0.14, foot + 0.005), (-0.3, 0.04), STONE, 0.015, mottled(0.85, rng))
            iron = model.thing("Iron", z, "rust")
            for k in range(1, 6):
                a = z - half + 2 * half * k / 6
                top = spring + math.sqrt(half ** 2 - (a - z) ** 2)
                bend = 0.05 if k == 3 else 0.0
                geo.tube(iron, [near(a, foot, -0.07), near(a + bend, lerp(foot, top, 0.5), -0.07 - bend), near(a, top, -0.07)], 0.011, 6)
            geo.beam(iron, near(z - half - 0.02, spring - 0.1, -0.07), near(z + half + 0.02, spring - 0.1, -0.07), 0.012, 0.045)
        elif shows == "walled_door":
            # A doorway that somebody closed long ago, with other bricks.
            opening = arch_outline(z, FLOOR_Y + 0.02, FLOOR_Y + 1.5, 0.5, 0.1)
            reveal(part, near, opening + opening[:1], -0.09, (z, FLOOR_Y + 1.0))
            inner = [q for q in grid_points(z - 0.5, z + 0.5, FLOOR_Y, FLOOR_Y + 2.0, 0.2) if inside(opening, *q)]
            flat, triangles = triangulate(opening, [], inner)
            sheet(lambda _: part, [near(a, b, -0.075 + 0.02 * perlin(a, b, 5, 1.3)) for a, b in flat], triangles, "brick_wall",
                  lambda p: TO_SHAFT, lambda p: tint(p) * np.array([0.98, 0.78, 0.66]) * (0.86 + 0.3 * perlin(*p, 2.0)))
            voussoirs(part, near, z, FLOOR_Y + 1.5, 0.5, 0.2, 0.02, rng)
            for side in (-1, 1):
                cuts = pieces(FLOOR_Y + 0.03, FLOOR_Y + 1.5, 0.24, 0.4, rng)
                for i, (y0, y1) in enumerate(zip(cuts, cuts[1:])):
                    block(part, lambda a, b, c, s=side: near(z + s * a, b, c), (0.5, 0.72 + 0.12 * (i % 2)), (y0 + 0.004, y1 - 0.004),
                          (-0.1, 0.02), STONE, 0.02, mottled(0.5, rng) * np.array([1, 0.94, 0.86]))

    for bay, offset, top, half, length, thick in (
            (0, 0.1, 8.0, 0.35, 1.9, 0.02), (1, 1.35, 7.55, 0.16, 1.2, 0.014), (3, -0.8, 7.6, 0.36, 1.8, 0.024), (3, 0.75, 7.55, 0.24, 1.2, 0.02),
            (6, 1.5, 7.0, 0.2, 1.0, 0.014), (7, 0.9, 7.6, 0.28, 1.6, 0.02), (8, 0.8, 7.5, 0.14, 0.9, 0.014)):
        z = in_bay(NEAR_BAYS, bay, offset)
        flow(model.ledge(z), near, z, top, half, length, CALCITE, rng, thick)


def girder_pad(part, place, z, rng):
    """The stone on which a girder lies, above everybody's head."""
    block(part, place, (z - 0.19, z + 0.19), (FLANGE_Y - 0.17, FLANGE_Y), (-0.1, 0.15), STONE, 0.018, mottled(0.85, rng))


def niche(part, z, rng):
    opening = arch_outline(z, NICHE_FOOT, NICHE_SPRING, NICHE_HALF, 0.08)
    reveal(part, near, opening, -NICHE_DEPTH, (z, NICHE_SPRING))
    points = [q for q in grid_points(z - NICHE_HALF, z + NICHE_HALF, NICHE_FOOT, NICHE_SPRING + NICHE_HALF, 0.2) if inside(opening, *q)]
    flat, triangles = triangulate(opening, [], points)
    sheet(lambda _: part, [near(a, b, -NICHE_DEPTH + 0.012 * perlin(a, b, 7, 1.7)) for a, b in flat], triangles, "brick_wall",
          lambda p: TO_SHAFT, lambda p: weather(p) * 0.62)
    voussoirs(part, near, z, NICHE_SPRING, NICHE_HALF, 0.2, 0.02, rng)
    block(part, near, (z - NICHE_HALF - 0.1, z + NICHE_HALF + 0.1), (NICHE_FOOT - 0.12, NICHE_FOOT), (-NICHE_DEPTH - 0.02, 0.045), STONE, 0.014,
          mottled(0.9, rng))


def build_far_wall(model):
    """The wall across the shaft: blind arches between piers, two courses of stone, the outlets of
    side drains with what their water has left, and the wall below down to the bed."""
    rng = random.Random(703)
    arches = [(middle(bay), shows) for bay, shows in zip(FAR_BAYS, FAR_SHOWS) if shows not in ("rungs", "")]
    outlets = [(z, OUTLET_Y, OUTLET_R) for z, shows in arches if shows == "outlet"]
    for z, y, r in outlets:
        STAINS_FAR.append((z, y, r + 0.5, 3.4, RED))
    STAINS_FAR.extend([(z, y, r + 0.3, 2.2, RED) for z, y, r in LOW_DRAINS])
    STAINS_FAR.extend([(z + 0.35, 7.0, 0.5, 2.6, DARK) for z, _ in arches[1::3]])
    tint = stained(STAINS_FAR)
    foot = SILL_Y + 0.15

    openings = [arch_outline(z, foot, ARCH_SPRING_Y, ARCH_R, 0.3) for z, _ in arches]
    patches = [missing_bricks(*place, rng) for place in FALLEN_LOW]
    drains = [circle_outline(z, y, r, 16) for z, y, r in LOW_DRAINS]
    step = 0.5
    points = grid_points(SHAFT_START_Z, END_Z, FOOT_Y, WALL_TOP, step)
    points += [(z + d, float(y)) for z, _, r in outlets for d in (-0.75, -0.45, -0.2, 0.0, 0.2, 0.45, 0.75) for y in spread(0.2, SILL_Y, 0.25)]
    flat, triangles = triangulate(edges(SHAFT_START_Z, END_Z, FOOT_Y, WALL_TOP, step), openings + patches + drains, points)
    sheet(model.shaft, [far(z, y, 0) for z, y in flat], triangles, "brick_wall", lambda p: TO_LEDGE, tint)
    for place, hole in zip(FALLEN_LOW, patches):
        fallen(model.shaft(place[0]), far, hole, TO_LEDGE, rng)
    for (z, y, r), ring in zip(LOW_DRAINS, drains):
        part = model.shaft(z)
        reveal(part, far, ring + ring[:1], -1.0, (z, y), fade=INTO_THE_DARK)
        polygon(part, [far(a, b, -0.99) for a, b in ring], "brick_wall", TO_LEDGE, np.zeros(3))
        voussoirs(part, far, z, y, r, 0.18, 0.03, rng, sweep=2 * math.pi)

    for y0, y1, out, longest in ((SILL_Y, SILL_Y + 0.17, 0.09, 1.5), (BAND_Y, BAND_Y + 0.13, 0.07, 1.3)):
        cuts = pieces(SHAFT_START_Z, END_Z, 0.8, longest, rng)
        for z0, z1 in zip(cuts, cuts[1:]):
            block(model.shaft((z0 + z1) / 2), far, (z0 + 0.004, z1 - 0.004), (y0, y1), (-FACE_OUT - 0.05, out + rng.uniform(-0.012, 0.012)),
                  STONE, 0.018, mottled(0.86, rng))

    for z in FAR_PIERS:
        part = model.shaft(z - 0.01)
        half, out = 0.24, 0.09
        section = [(-half, -0.03), (-half, out - 0.012), (-half + 0.012, out), (half - 0.012, out), (half, out - 0.012), (half, -0.03)]
        ys = spread(foot, BAND_Y, 0.45)
        for (a0, c0), (a1, c1) in zip(section, section[1:]):
            normal = np.array([-(a1 - a0), 0, -(c1 - c0)])
            strip(part, [[far(z + a, y, c) for a, c in ((a0, c0), (a1, c1))] for y in ys], "brick_wall", lambda p, n=normal: n, tint)
        block(part, far, (z - 0.3, z + 0.3), (foot, foot + 0.22), (-0.05, 0.15), STONE, 0.02, mottled(0.8, rng))
        block(part, far, (z - PIER / 2 - 0.02, z + PIER / 2 + 0.02), (ARCH_SPRING_Y - 0.16, ARCH_SPRING_Y), (-FACE_OUT, 0.13), STONE, 0.018,
              mottled(0.85, rng))
    for z in GIRDERS:
        girder_pad(model.shaft(z), far, z, rng)

    for (z, shows), opening in zip(arches, openings):
        part = model.shaft(z)
        if shows == "open":
            reveal(part, far, opening, -TUNNEL_DEPTH, (z, 4.0), fade=INTO_THE_DARK)
        else:
            reveal(part, far, opening, -FACE_OUT - 0.03, (z, 4.0))
        voussoirs(part, far, z, ARCH_SPRING_Y, ARCH_R, 0.24, 0.035, rng)
        voussoirs(part, far, z, ARCH_SPRING_Y, ARCH_R + 0.25, 0.1, 0.015, rng, pitch=0.22)
        if shows == "open":
            side_tunnel(model, z, opening, foot)
            continue
        holes = []
        if shows == "outlet":
            holes = [circle_outline(z, OUTLET_Y, OUTLET_R, 20)]
        elif shows == "pipes":
            holes = [circle_outline(*place, 14) for place in outfalls(z)]
        elif shows == "fallen":
            holes = [missing_bricks(z - 0.6, 5.75, 1.3, 0.95, rng)]
        tone = np.array({"outlet": (0.95, 0.9, 0.86), "calcite": (0.8, 0.82, 0.8), "fallen": (0.98, 0.84, 0.74), "pipes": (0.88, 0.9, 0.86),
                         "plaster": (0.95, 0.88, 0.8), "plain": (0.86, 0.8, 0.74)}[shows])
        inner = [q for q in grid_points(z - ARCH_R, z + ARCH_R, foot, ARCH_SPRING_Y + ARCH_R, 0.24) if inside(opening, *q)]
        flat, triangles = triangulate(opening, holes, inner)
        sheet(lambda _: part, [panel(a, b, 0.03 * perlin(a, b, z, 0.9)) for a, b in flat], triangles, "brick_wall",
              lambda p: TO_LEDGE, lambda p: tint(p) * tone * 0.9)
        if shows == "fallen":
            fallen(part, panel, holes[0], TO_LEDGE, rng)
        elif shows == "outlet":
            ring = holes[0]
            reveal(part, panel, ring + ring[:1], -1.4, (z, OUTLET_Y), 0.04, fade=INTO_THE_DARK)
            polygon(part, [panel(a, b, -1.39) for a, b in ring], "brick_wall", TO_LEDGE, np.zeros(3))
            voussoirs(part, panel, z, OUTLET_Y, OUTLET_R, 0.22, 0.05, rng, sweep=2 * math.pi)
            spout(part, model.thing("Iron", z, "zone_7_ochre"), z, rng)
        elif shows == "pipes":
            for ring, (a, b, r) in zip(holes, outfalls(z)):
                outfall(part, model.thing("Iron", z, "rust"), a, b, r)
        elif shows == "plaster":
            for a, b, w, h in ((z - 0.7, 5.6, 1.5, 1.2), (z + 0.7, 4.0, 1.3, 1.5), (z + 0.35, 6.3, 0.9, 0.7)):
                plaster(part, panel, a, b, w, h, rng)

    red = {"edge": (0.5, 0.52, 0.62), "core": (0.74, 0.68, 0.64)}
    for z, y, r in outlets:
        part = model.shaft(z)
        flow(part, panel, z, y - r - 0.12, 0.42, y - r - SILL_Y - 0.25, OCHRE, rng, 0.05, **red)
        flow(part, panel, z + 0.05, y - r - 0.1, 0.62, 1.5, OCHRE, rng, 0.025, **red)
        flow(part, panel, z + 0.55, y - 0.25, 0.22, 1.7, CALCITE, rng, 0.03)
        flow(part, panel, z - 0.62, y - 0.1, 0.16, 1.3, CALCITE, rng, 0.03)
        flow(part, far, z + 0.05, SILL_Y + 0.02, 0.62, 2.9, OCHRE, rng, 0.05, **red)
        flow(part, far, z + 0.62, SILL_Y + 0.02, 0.3, 1.9, CALCITE, rng, 0.04)
    for z, shows in arches:
        part = model.shaft(z)
        if shows == "calcite":
            for a, top, half, length in ((z - 0.45, 6.75, 0.85, 3.7), (z - 0.6, 6.6, 0.4, 3.6), (z + 0.75, 6.5, 0.5, 2.9), (z + 1.3, 6.0, 0.3, 1.9)):
                flow(part, panel, a, top, half, length, CALCITE, rng, 0.06)
            flow(part, far, z - 0.4, SILL_Y + 0.02, 0.9, 2.2, CALCITE, rng, 0.05)
        elif shows == "pipes":
            for a, y, r in outfalls(z):
                flow(part, panel, a, y - r * 0.8, r * 1.5, y - r - SILL_Y - 0.2, CALCITE, rng, 0.04)
                flow(part, far, a, SILL_Y + 0.02, r * 1.8, 2.3, CALCITE, rng, 0.04)
        elif shows == "plain":
            flow(part, panel, z + 0.9, 6.4, 0.3, 2.6, CALCITE, rng, 0.03)
            flow(part, panel, z - 0.4, 6.95, 0.2, 1.6, OCHRE, rng, 0.02, **red)
        elif shows == "fallen":
            flow(part, far, z - 0.9, SILL_Y + 0.02, 0.4, 2.3, OCHRE, rng, 0.03, **red)
            shoring(model, z, rng)
    for z in FAR_PIERS[1::3]:
        flow(model.shaft(z), far, z + 0.33, BAND_Y - 0.01, 0.2, 2.0, OCHRE, rng, 0.015, **red)
    for z, y, r in LOW_DRAINS:
        flow(model.shaft(z), far, z, y - r * 0.8, r, y - r - BED_Y, OCHRE, rng, 0.04, **red)
    # Moss on the lower course, just above the water of a surge.
    for _ in range(110):
        z, r = rng.uniform(SHAFT_START_Z, END_Z), rng.uniform(0.03, 0.12)
        if perlin(z, 2, 0, 0.35) > -0.08:
            moss(model.shaft(z), far(z, SILL_Y + 0.168, rng.uniform(-0.05, 0.085)), r, rng)


def outfalls(z):
    """Two iron pipes in one arch: z, y, radius."""
    return (z - 0.75, 5.9, 0.2), (z + 0.6, 5.2, 0.26)


def moss(part, place, r, rng):
    """A cushion of moss on something level."""
    x, y, z = place
    sides, points, normals = 7, [], []
    for ring, (k, h) in enumerate(((1.0, 0.0), (0.72, 0.28), (0.0, 0.4))):
        for i in range(sides if k else 1):
            t = 2 * math.pi * i / sides + 0.4 * ring
            q = k * rng.uniform(0.75, 1.2)
            points.append((x + r * q * math.cos(t) * 0.8, y + r * h * rng.uniform(0.8, 1.1) - 0.004, z + r * q * math.sin(t)))
            normals.append(masonry.unit(np.array([math.cos(t) * k, 0.8, math.sin(t) * k])))
    faces = []
    for i in range(sides):
        j = (i + 1) % sides
        faces += [(i, sides + i, sides + j, j), (sides + i, 2 * sides, sides + j)]
    part.add(points, normals, [mottled(0.8, rng, 0.2) * (0.6 if i < sides else 1.0) for i in range(len(points))], faces, "moss")


def spout(part, crust, z, rng):
    """The stone lip under an outlet, hollowed by the water and red with what it carries."""
    y, r = OUTLET_Y - OUTLET_R, OUTLET_R
    red = np.array([1, 0.66, 0.45])
    for a, b, high in ((-r - 0.05, -0.2, 0.09), (-0.2, 0.2, 0.02), (0.2, r + 0.05, 0.09)):
        block(part, panel, (z + a, z + b), (y - 0.13, y + high), (-0.12, 0.3), STONE, 0.018, mottled(0.8, rng) * red)
    rows = []
    for out in geo.spread(-0.5, 0.315, 10):
        wide = 0.9 + 0.5 * perlin(out * 6, z, 0, 1.0)
        rows.append([panel(z + a * wide + 0.03 * perlin(out * 4, 3, z, 1.0), y + 0.026 + 0.05 * (a / 0.2) ** 2 - 0.03 * (abs(a) > 0.19)
                           + 0.008 * perlin(a * 9, out * 9, z, 1.0), out) for a in geo.spread(-0.2, 0.2, 6)])
    rows.append([panel(z + a * 0.7 + 0.02 * math.sin(a * 40), y - 0.14 - 0.05 * math.cos(a * 26), 0.31) for a in geo.spread(-0.2, 0.2, 6)])
    geo.grid(crust, lambda u, v: (rows[v][u], geo.shade((0.95, 0.95, 0.95), 0.7 if u in (0, 6) else 1.0)), range(7), range(12))


def shoring(model, z, rng):
    """Timber that holds the arch whose brickwork has begun to fall."""
    wood = model.thing("Iron", z, "wood_dark")
    foot, tone = SILL_Y + 0.17, (0.82, 0.76, 0.68)
    for a, top in ((z - 0.3, 6.7), (z + 1.1, 6.2)):
        geo.beam(wood, far(a, foot, 0.02), far(a + 0.02, top, -0.02), 0.17, 0.16, geo.tint(rng, tone), 0.012)
    geo.beam(wood, far(z - 0.75, 6.0, 0.13), far(z + 1.6, 5.9, 0.13), 0.09, 0.2, geo.tint(rng, tone), 0.01)
    geo.beam(wood, far(z + 1.02, foot + 0.2, 0.14), far(z - 0.28, 5.75, 0.14), 0.07, 0.15, geo.tint(rng, tone), 0.01)
    for a, b in ((z - 0.3, 5.98), (z + 1.1, 5.92)):
        geo.tube(model.thing("Iron", z, "rust"), [far(a, b, 0.17), far(a, b, 0.2)], 0.028, 6)


def side_tunnel(model, z, opening, foot):
    """The one arch that is open: a dark side drain behind bars, with a bar bent apart."""
    part = model.shaft(z)
    polygon(part, [far(a, b, 0.01 - TUNNEL_DEPTH) for a, b in opening], "brick_wall", TO_LEDGE, np.zeros(3))
    floor = [[far(a, foot + 0.005, out) for a in (z - ARCH_R, z, z + ARCH_R)] for out in (0.0, -0.6, -1.3, -TUNNEL_DEPTH)]
    strip(part, floor, "silt", lambda p: UP, lambda p: np.full(3, 0.75 * smoothstep(SHAFT_X + TUNNEL_DEPTH, SHAFT_X, p[0]) ** 2))
    iron = model.thing("Iron", z, "rust")
    count = 11
    for k in range(1, count):
        a = z - ARCH_R + 2 * ARCH_R * k / count
        top = ARCH_SPRING_Y + math.sqrt(ARCH_R ** 2 - (a - z) ** 2)
        bend = {4: -0.13, 5: 0.16}.get(k, 0.0)
        if k == 8:
            # Broken off below, the rest hangs.
            geo.tube(iron, [far(a, top, -0.3), far(a, 5.4, -0.3), far(a + 0.05, 5.05, -0.26)], 0.02, 6)
            continue
        geo.tube(iron, [far(a, foot, -0.3), far(a + bend * 0.5, 3.6, -0.3), far(a + bend, 4.15, -0.3), far(a + bend * 0.5, 4.7, -0.3), far(a, 5.2, -0.3),
                        far(a, top, -0.3)], 0.02, 6)
    for y in (foot + 0.4, ARCH_SPRING_Y - 0.05):
        geo.beam(iron, far(z - ARCH_R, y, -0.27), far(z + ARCH_R, y, -0.27), 0.02, 0.07)
    # What the water carried against the bars: branches and rags.
    rng = random.Random(708)
    wood = model.thing("Iron", z, "wood_dark")
    for _ in range(14):
        a, out = z + rng.uniform(-1.4, 1.4), rng.uniform(-0.45, -0.1)
        length, turn = rng.uniform(0.4, 1.3), rng.uniform(-0.5, 0.5)
        y = foot + rng.uniform(0.02, 0.16)
        geo.tube(wood, [far(a - length / 2, y, out), far(a, y + 0.05, out + 0.06), far(a + length / 2, y + abs(turn) * 0.3, out - turn * 0.2)],
                 [0.022, 0.018, 0.008], 5, geo.tint(rng, (0.8, 0.72, 0.62)))


def outfall(part, iron, z, y, r):
    """An iron pipe that ends a hand's breadth before the wall."""
    centre = np.array(panel(z, y, 0))
    masonry.tube(part, centre, TO_LEDGE, [(-0.05, r + 0.08), (0.05, r + 0.08), (0.05, r + 0.012), (0.24, r + 0.012), (0.24, r + 0.03), (0.3, r + 0.03),
                                          (0.3, r - 0.015)], "rust", 14, np.ones(3) * 0.8)
    masonry.tube(part, centre, TO_LEDGE, [(0.3, r - 0.015), (0.12, r - 0.015)], "rust", 14, np.ones(3) * 0.3)
    masonry.tube(part, centre, TO_LEDGE, [(0.12, r - 0.015), (-0.3, r - 0.015)], "rust", 14, np.ones(3) * 0.06)
    polygon(part, [panel(a, b, -0.29) for a, b in circle_outline(z, y, r, 14)], "rust", TO_LEDGE, np.zeros(3))
    for i in range(6):
        t = math.pi * (i + 0.5) / 3
        a, b = z + (r + 0.045) * math.cos(t), y + (r + 0.045) * math.sin(t)
        geo.tube(iron, [panel(a, b, 0.04), panel(a, b, 0.075)], 0.016, 6)


def plaster(part, place, z, y, width, height, rng):
    """What is left of a coat of plaster, a centimetre and a half thick, broken away around."""
    seed = rng.uniform(0, 40)
    step = 0.045 if place is near else 0.07

    def layer(a, b):
        away = (abs(a - z) / (width * 0.62)) ** 2.6 + (abs(b - y) / (height * 0.62)) ** 2.6
        left = 1 - away + 0.75 * perlin(a, b, seed, 2.1) + 0.4 * perlin(a, b, seed, 5.5) + 0.2 * perlin(a, b, seed, 13.0)
        return min((left - 0.28) * 0.11, PLASTER) + 0.002 * perlin(a, b, seed, 3.0)

    crust(part, place, spread(z - width * 0.8, z + width * 0.8, step), spread(y + height * 0.8, y - height * 0.8, step), layer,
          lambda q, h: weather(q) * np.array([0.72, 0.68, 0.6]) * (0.9 + 0.35 * perlin(*q, 1.6)) * (0.6 + 0.4 * smoothstep(0, PLASTER, h)), "plaster")


def build_ceiling(model):
    """Iron girders from wall to wall and small vaults of brick between them."""
    rng = random.Random(704)
    x0, x1 = WALL_X - 0.08, SHAFT_X + 0.05
    spring = FLANGE_Y + 0.06
    places = [SHAFT_START_Z - 0.02] + GIRDERS + [END_Z + 0.02]
    for index, (a, b) in enumerate(zip(places, places[1:])):
        half = (b - a) / 2
        rise = RISE * min(1.0, (half / (GIRDER_PITCH / 2)) ** 2)
        radius = (half ** 2 + rise ** 2) / (2 * rise)
        reach = math.asin(half / radius)
        length = 2 * reach * radius

        def shape(x, s, inward=0.0, a=a, half=half, rise=rise, radius=radius, reach=reach):
            """A place under the vault: metres along the girders and across the courses."""
            t = s / radius - reach
            sag = 0.012 * perlin(x, 0, a + s, 0.6) + 0.008 * perlin(x, 3, a + s, 1.7)
            r = radius - inward - sag * min(1.0, 4 * (1 - abs(t) / reach))
            return x, spring + rise - radius + r * math.cos(t), a + half + r * math.sin(t)

        def tint(p, a=a, b=b):
            edge = min(p[2] - a, b - p[2])
            shade = weather((p[0], CEILING_Y - 1.2, p[2]))
            damp = 1 - 0.35 * smoothstep(0.1, 0.6, perlin(p[0], 5, p[2], 0.35))
            return shade * (1 - 0.4 * smoothstep(0.35, 0.0, edge)) * damp

        part = model.vault((a + b) / 2)
        holes = []
        if index % 5 == 2:
            # Bricks have fallen out here.
            x, s = rng.uniform(2.4, 5.2), length * rng.uniform(0.4, 0.6)
            holes = [missing_bricks(x, s, rng.uniform(0.6, 1.0), 0.4, rng)]
        flat, triangles = triangulate(edges(x0, x1, 0.0, length, 0.26), holes, grid_points(x0, x1, 0.0, length, 0.26))
        before = len(part.points)
        inwards = np.array([(x0 + x1) / 2, spring - 4.0, (a + b) / 2])
        sheet(lambda _: part, [shape(x, s) for x, s in flat], triangles, "brick_arch", lambda p: inwards - p, tint)
        # sheet() keeps the order of the points and leaves out those that no triangle uses.
        used = sorted({i for t in triangles for i in t})
        assert len(part.points) - before == len(used), "a point of the vault without a UV"
        part.uvs += [flat[i] for i in used]
        for hole in holes:
            rough = model.ledge((a + b) / 2)
            for q, r in zip(hole, hole[1:] + hole[:1]):
                quad = [shape(*q), shape(*r), shape(*r, -0.1), shape(*q, -0.1)]
                centre = np.array(shape(*np.mean(hole, axis=0), -0.05))
                polygon(rough, quad, "brick_wall", centre - np.mean(quad, axis=0), 0.5 * weather(quad[0]))
            polygon(rough, [shape(x, s, -0.09) for x, s in hole], "brick_wall", -UP, 0.4 * np.ones(3))

    for z in GIRDERS:
        rust = model.thing("Iron", z, "rust")
        bow = rng.uniform(-0.012, 0.004)
        steps = spread(x0, x1, 1.3)
        for xa, xb in zip(steps, steps[1:]):
            sag = [bow * math.sin(math.pi * (x - x0) / (x1 - x0)) for x in (xa, xb)]
            tone = geo.tint(rng, (0.85, 0.8, 0.76), 0.12)
            geo.beam(rust, (xa, FLANGE_Y + 0.009 + sag[0], z), (xb, FLANGE_Y + 0.009 + sag[1], z), 0.17, 0.018, tone, ends=False)
            geo.beam(rust, (xa, FLANGE_Y + 0.12, z), (xb, FLANGE_Y + 0.12, z), 0.016, 0.22, tone, ends=False)
        for x in spread(x0 + 0.16, x1 - 0.1, 0.24):
            for side in (-1, 1):
                rivet(rust, (float(x), FLANGE_Y + 0.001, z + side * 0.055))

    # Stone straws in clusters, where water drips from the girders.
    for _ in range(46):
        z, x = rng.choice(GIRDERS), rng.uniform(1.8, 6.4)
        for _ in range(rng.randint(2, 8)):
            longest = 0.09 if x < EDGE_X else 0.2
            straw(model.thing("Iron", z, CALCITE), (x + rng.gauss(0, 0.07), FLANGE_Y + 0.004, z + rng.uniform(-0.08, 0.08)),
                  longest * rng.uniform(0.15, 1.0) ** 1.6, rng)


def rivet(part, place):
    """The head of a rivet on the underside of something."""
    x, y, z = place
    r, h = 0.016, 0.011
    ring = [(x + r * math.cos(t), y, z + r * math.sin(t)) for t in (k * math.pi / 2.5 for k in range(5))]
    part.add(ring + [(x, y - h, z)], [(i, (i + 1) % 5, 5) for i in range(5)], (0.8, 0.76, 0.72), True)


def straw(part, top, length, rng):
    x, y, z = top
    r = rng.uniform(0.0025, 0.0045)
    c = geo.tint(rng, (0.62, 0.56, 0.46), 0.15)
    geo.tube(part, [(x, y, z), (x, y - 0.012, z), (x + rng.uniform(-0.003, 0.003), y - length * 0.6 - 0.01, z), (x, y - length - 0.012, z + rng.uniform(-0.004, 0.004))],
             [r * 2.6, r * 1.3, r, r * 0.8], 4, c, caps=False)


def build_ends(model):
    """The wall at the sluice with the lintel over the landing, and the thick wall of the hall."""
    rng = random.Random(705)
    part = model.shaft(SHAFT_START_Z)
    flat, triangles = triangulate(edges(EDGE_X, SHAFT_X, FOOT_Y, WALL_TOP, 0.5), [], grid_points(EDGE_X, SHAFT_X, FOOT_Y, WALL_TOP, 0.5))
    sheet(lambda _: part, [sluice_end(x, y, 0.02 * perlin(x, y, 1, 0.8) * smoothstep(0, 0.5, x - EDGE_X)) for x, y in flat], triangles,
          "brick_wall", lambda p: TO_HALL, weather)
    # The end of that wall beside the ledge, and stones that hold its corner.
    ledge = model.ledge(START_Z)
    strip(ledge, [[(EDGE_X + 0.001, y, z) for z in (START_Z - 0.005, SHAFT_START_Z + 0.01)] for y in spread(FLOOR_Y - 0.1, WALL_TOP, 0.4)],
          "brick_wall", lambda p: TO_LEDGE, weather)
    cuts = pieces(FLOOR_Y + 0.004, LANDING_TOP, 0.26, 0.42, rng)
    for i, (y0, y1) in enumerate(zip(cuts, cuts[1:])):
        block(ledge, sluice_end, (EDGE_X + 0.001, EDGE_X + 0.26 + 0.14 * (i % 2)), (y0 + 0.004, y1 - 0.004), (-0.2, 0.04), STONE, 0.014,
              mottled(0.85, rng))
    # Over the way from the landing: an iron lintel and brickwork up to the vault.
    face = SHAFT_START_Z
    beam = model.thing("Iron", START_Z, "rust")
    geo.beam(beam, (WALL_X - 0.05, LANDING_TOP + 0.07, face - 0.02), (EDGE_X + 0.2, LANDING_TOP + 0.07, face - 0.02), 0.09, 0.14, (0.8, 0.75, 0.72))
    strip(ledge, [[(x, y, face) for x in spread(WALL_X - 0.05, EDGE_X + 0.05, 0.5)] for y in (LANDING_TOP + 0.12, WALL_TOP)],
          "brick_wall", lambda p: TO_HALL, weather)
    strip(ledge, [[(x, LANDING_TOP + 0.004, z) for x in spread(WALL_X - 0.05, EDGE_X + 0.05, 0.5)] for z in (START_Z, face)],
          "brick_wall", lambda p: -UP, lambda p: weather(p) * 0.6)

    # The wall of the hall, with the way to the door through it.
    way = [(DOOR_LEFT, FLOOR_Y - 0.1), (DOOR_RIGHT, FLOOR_Y - 0.1), (DOOR_RIGHT, DOOR_TOP), (DOOR_LEFT, DOOR_TOP)]
    for name, x0, x1, holes in (("ledge", WALL_X - 0.05, EDGE_X, [way]), ("shaft", EDGE_X, SHAFT_X, [])):
        part = model.ledge(END_Z) if name == "ledge" else model.shaft(END_Z)
        y0 = FLOOR_Y - 0.15 if name == "ledge" else FOOT_Y
        flat, triangles = triangulate(edges(x0, x1, y0, WALL_TOP, 0.4), holes, grid_points(x0, x1, y0, WALL_TOP, 0.4))
        sheet(lambda _: part, [hall_end(x, y, 0.02 * perlin(x, y, 2, 0.8) * smoothstep(0, 0.6, x - EDGE_X)) for x, y in flat], triangles,
              "brick_wall", lambda p: TO_SLUICE, weather)
    part = model.ledge(END_Z)
    depth = END_Z - DOOR_BACK_Z

    def deeper(p):
        return weather(p) * (1 - 0.45 * (p[2] - END_Z) / -depth)

    for x, facing in ((DOOR_LEFT, TO_SHAFT), (DOOR_RIGHT, TO_LEDGE)):
        strip(part, [[(x, float(y), float(z)) for z in spread(END_Z, DOOR_BACK_Z, 0.3)] for y in spread(FLOOR_Y - 0.05, DOOR_TOP + 0.02, 0.3)],
              "brick_wall", lambda p, f=facing: f, deeper)
    timber = model.thing("Iron", END_Z, "wood_dark")
    for k in range(4):
        z = lerp(END_Z, DOOR_BACK_Z, (k + 0.5) / 4)
        geo.beam(timber, (DOOR_LEFT - 0.05, DOOR_TOP + 0.075, z), (DOOR_RIGHT + 0.05, DOOR_TOP + 0.075 + rng.uniform(-0.004, 0.004), z), abs(depth) / 4 - 0.012,
                 0.15, geo.tint(rng, (0.86, 0.78, 0.7)), 0.01)
    for side, edge in ((-1, DOOR_LEFT), (1, DOOR_RIGHT)):
        cuts = pieces(FLOOR_Y, DOOR_TOP, 0.26, 0.44, rng)
        for i, (y0, y1) in enumerate(zip(cuts, cuts[1:])):
            block(part, lambda a, b, c, s=side, e=edge: hall_end(e + s * a, b, c), (0.0, 0.2 + 0.13 * (i % 2)), (y0 + 0.004, y1 - 0.004), (-0.3, 0.045),
                  STONE, 0.016, mottled(0.88, rng))
    block(part, hall_end, (DOOR_LEFT - 0.28, DOOR_RIGHT + 0.36), (DOOR_TOP, DOOR_TOP + 0.24), (-0.25, 0.05), STONE, 0.018, mottled(0.9, rng))


def build_bed(model):
    """Silt with a channel that keeps a little water in a drought, and what has fallen into it."""
    rng = random.Random(706)

    def height(x, z):
        channel = smoothstep(0.75, 0.15, abs(x - 5.1 - 0.5 * math.sin(z * 0.31)))
        return BED_Y + 0.06 + 0.05 * perlin(x, 0, z, 0.6) + 0.03 * perlin(x, 0, z, 1.9) - 0.26 * channel \
            + 0.14 * smoothstep(0.6, 0.0, SHAFT_X - FACE_OUT - x)

    xs, zs = spread(EDGE_X - 0.05, SHAFT_X - FACE_OUT + 0.1, 0.28), spread(SHAFT_START_Z - 0.05, END_Z + 0.05, 0.4)
    points = [(float(x), height(x, z), float(z)) for z in zs for x in xs]
    sheet(model.shaft, points, masonry.grid_triangles(len(zs), len(xs)), "silt", lambda p: UP, lambda p: np.full(3, 0.8 + 0.2 * perlin(p[0], 0, p[2], 0.8)))
    for _ in range(46):
        x, z = rng.uniform(EDGE_X + 0.2, SHAFT_X - FACE_OUT - 0.1), rng.uniform(SHAFT_START_Z + 0.3, END_Z - 0.3)
        turn = rng.uniform(0, math.pi)
        c, s = math.cos(turn), math.sin(turn)
        y = height(x, z) + rng.uniform(-0.01, 0.02)
        block(model.shaft(z), lambda a, b, h: (x + a * c + b * s, y + h, z - a * s + b * c), (-0.12 * rng.uniform(0.5, 1), 0.12), (-0.058, 0.058),
              (-0.05, 0.035), "brick_wall", 0.008, mottled(0.85, rng), closed=True)
    beams = [((4.0, -45.8), (5.9, -47.4)), ((6.2, -31.0), (4.6, -33.2)), ((4.4, -58.0), (4.9, -60.4))]
    for (xa, za), (xb, zb) in beams:
        geo.beam(model.thing("Iron", za, "wood_dark"), (xa, height(xa, za) + 0.12, za), (xb, height(xb, zb) + 0.05, zb), 0.16, 0.16, (0.7, 0.66, 0.6), 0.012)


def build_rail(model):
    """Two bars and posts, bent and rusty. A piece of the lower bar is gone, and somebody has tied
    a rope there. The slim posts stand between those of the solid rail."""
    rng = random.Random(707)
    posts = []
    for a, b in zip(RAIL_POSTS, RAIL_POSTS[1:]):
        count = max(round((b - a) / 1.98), 1)
        posts += [(lerp(a, b, k / count), k == 0) for k in range(count)]
    posts.append((RAIL_POSTS[-1], True))
    knocks = {}
    for z, _ in posts:
        knocks[z] = (rng.uniform(-0.02, 0.014), rng.uniform(-0.012, 0.004))
    # Something heavy has hit the rail here.
    hit = min(posts, key=lambda p: abs(p[0] + 47.0))[0]
    knocks[hit] = (0.085, -0.03)

    def lean(z, height):
        """How far the rail is out of line at this place, and how far down."""
        places = sorted(knocks)
        x = float(np.interp(z, places, [knocks[p][0] for p in places]))
        y = float(np.interp(z, places, [knocks[p][1] for p in places]))
        return (x + 0.007 * perlin(3, height, z, 0.8)) * (height - FLOOR_Y) / 0.95, y + 0.006 * perlin(4, height, z, 0.9)

    def along(z0, z1, height):
        result = []
        for z in spread(z0, z1, 0.33):
            dx, dy = lean(float(z), height)
            result.append((RAIL_X + dx, height + dy, float(z)))
        return result

    gap = next((a[0], b[0]) for a, b in zip(posts, posts[1:]) if a[0] == hit)
    joints = [START_Z] + [z for i, (z, _) in enumerate(posts) if i % 2 == 0][1:-1] + [END_Z]
    for z0, z1 in zip(joints, joints[1:]):
        part = model.thing("Iron", (z0 + z1) / 2, "iron")
        geo.tube(part, along(z0, z1, RAIL_TOP_Y), 0.026, 8, geo.tint(rng, (0.72, 0.62, 0.56), 0.1), caps=False)
        # A sleeve covers the joint.
        geo.tube(part, along(z0 - 0.07, z0 + 0.07, RAIL_TOP_Y), 0.034, 8, (0.6, 0.5, 0.45))
        for a, b in masonry.outside_gaps(z0, z1, [(gap[0] + 0.32, gap[1] - 0.05)]):
            geo.tube(model.thing("Iron", (a + b) / 2, "rust"), along(a, b, RAIL_MIDDLE_Y), 0.017, 6, geo.tint(rng, (0.9, 0.84, 0.8), 0.1))
    for z, thick in posts:
        dx, dy = lean(z, RAIL_TOP_Y)
        mid = lean(z, RAIL_MIDDLE_Y)
        part, size = model.thing("Iron", z, "rust"), 0.05 if thick else 0.034
        tone = geo.tint(rng, (0.88, 0.8, 0.75), 0.12)
        geo.beam(part, (RAIL_X, FLOOR_Y - 0.01, z), (RAIL_X + mid[0], RAIL_MIDDLE_Y, z), size, size, tone, 0.004, ends=False)
        geo.beam(part, (RAIL_X + mid[0], RAIL_MIDDLE_Y, z), (RAIL_X + dx, RAIL_TOP_Y + dy + 0.01, z), size, size, tone, 0.004, ends=False)
        geo.box(part, geo.Frame((RAIL_X, FLOOR_Y + 0.006, z)), (0, 0, 0), (0.13, 0.014, 0.13 if thick else 0.1), tone, 0.004)
        for sx in (-1, 1):
            geo.tube(part, [(RAIL_X + sx * 0.045, FLOOR_Y + 0.01, z + 0.03 * sx), (RAIL_X + sx * 0.045, FLOOR_Y + 0.026, z + 0.03 * sx)], 0.011, 6, tone)
        if thick:
            geo.lathe(part, geo.Frame((RAIL_X + dx, RAIL_TOP_Y + dy + 0.02, z)), [(0.03, 0), (0.036, 0.02), (0.022, 0.045), (0, 0.05)], 8, tone)

    # The rope in the place of the missing bar, with its ends hanging.
    cord = model.thing("Goods", gap[0], "rope")
    a, b = along(gap[0], gap[1], RAIL_MIDDLE_Y)[0], along(gap[0], gap[1], RAIL_MIDDLE_Y)[-1]
    colour = (0.66, 0.6, 0.5)
    for drop, sag in ((0.02, 0.07), (-0.02, 0.1)):
        geo.rope(cord, geo.add(a, (0, drop, 0)), geo.add(b, (0, drop, 0)), sag, 0.009, 10, 5, colour)
    for end in (a, b):
        for k in range(4):
            geo.lathe(cord, geo.Frame((end[0], end[1] - 0.045 + k * 0.022, end[2])), [(0.034, 0), (0.038, 0.011), (0.034, 0.02)], 8, colour)
        geo.tube(cord, [geo.add(end, (0.03, 0, 0)), geo.add(end, (0.05, -0.12, 0.01)), geo.add(end, (0.045, -0.27, 0.0))], [0.009, 0.008, 0.012], 5, colour)


def build_iron(model):
    """Pipes on brackets, cables and rungs."""
    rng = random.Random(709)

    # A pipe over the heads along the ledge wall. It has lost a length, and ends in the wall there.
    x = WALL_X + 0.085
    joints = [float(z) for z in spread(START_Z, END_Z, 2.75)]
    for i, (z0, z1) in enumerate(zip(joints, joints[1:])):
        part = model.thing("Iron", (z0 + z1) / 2, "rust")
        tone = geo.tint(rng, (0.82, 0.76, 0.72), 0.12)
        if i == 6:
            continue
        geo.tube(part, [(x, PIPE_Y + 0.004 * math.sin(i), z0), (x, PIPE_Y - 0.008, (z0 + z1) / 2), (x, PIPE_Y + 0.004 * math.sin(i + 1), z1)], 0.045, 8, tone,
                 caps=i in (5, 7))
        for z in (z0 + 0.012, z1 - 0.012):
            geo.tube(part, [(x, PIPE_Y, z - 0.011), (x, PIPE_Y, z + 0.011)], 0.072, 10, tone, smooth=False)
        clamp = lerp(z0, z1, 0.3)
        geo.tube(part, [(x, PIPE_Y, clamp - 0.02), (x, PIPE_Y, clamp + 0.02)], 0.052, 8, geo.shade(tone, 0.85))
        geo.beam(part, (WALL_X - 0.02, PIPE_Y - 0.052, clamp), (x + 0.05, PIPE_Y - 0.052, clamp), 0.035, 0.012, geo.shade(tone, 0.85))
        geo.beam(part, (WALL_X + 0.004, PIPE_Y - 0.13, clamp), (x + 0.03, PIPE_Y - 0.055, clamp), 0.02, 0.012, geo.shade(tone, 0.8))

    # Two cables on hooks below it, and a branch along a girder to every lamp.
    hooks = [START_Z]
    while hooks[-1] < END_Z - 1.6:
        hooks.append(hooks[-1] + rng.uniform(1.0, 1.5))
    hooks.append(END_Z)
    for lane, (y, radius) in enumerate(((CABLE_Y, 0.011), (CABLE_Y - 0.035, 0.008))):
        for z0, z1 in zip(hooks, hooks[1:]):
            part = model.thing("Iron", (z0 + z1) / 2, "cable")
            sag = rng.uniform(0.015, 0.06) + 0.02 * lane
            out = 0.03 + 0.008 * lane
            geo.tube(part, [(WALL_X + out, y - sag * 4 * t * (1 - t), z) for t in spread(0, 1, 0.2)
                            for z in (float(lerp(z0, z1, t)),)], radius, 5, (0.55, 0.52, 0.5), caps=False)
    for z in hooks[1:-1]:
        geo.beam(model.thing("Iron", z, "rust"), (WALL_X - 0.01, CABLE_Y - 0.055, z), (WALL_X + 0.05, CABLE_Y - 0.05, z), 0.014, 0.01)
        geo.beam(model.thing("Iron", z, "rust"), (WALL_X + 0.046, CABLE_Y - 0.055, z), (WALL_X + 0.046, CABLE_Y + 0.01, z), 0.014, 0.008)
    for light in LAMPS:
        lx, z = float(light.place[0]), float(light.place[2])
        cable = model.thing("Iron", z, "cable")
        up = [(WALL_X + 0.03, CABLE_Y, z + 0.16), (WALL_X + 0.035, CABLE_Y + 0.2, z + 0.13), (WALL_X + 0.17, FLANGE_Y - 0.03, z + 0.1),
              (WALL_X + 0.35, FLANGE_Y - 0.012, z + 0.07)]
        geo.tube(cable, up + [(float(px), FLANGE_Y - 0.012 - 0.012 * math.sin(px * 7), z + 0.07) for px in spread(WALL_X + 0.6, lx, 0.35)], 0.009, 5,
                 (0.55, 0.52, 0.5))
        box_at = geo.Frame((WALL_X + 0.024, CABLE_Y, z + 0.16))
        geo.box(model.thing("Iron", z, "iron"), box_at, (0, 0, 0), (0.046, 0.12, 0.12), (0.5, 0.52, 0.5), 0.008)

    # A thicker pipe outside the edge of the ledge, on brackets. It breaks off and drips.
    for first, last in ((START_Z + 0.4, -47.9), (-42.4, END_Z)):
        px, py = EDGE_X + 0.3, FLOOR_Y - 0.27
        stops = [first] + [z for z in GIRDERS if first + 0.6 < z < last - 0.6] + [last]
        for z0, z1 in zip(stops, stops[1:]):
            part = model.thing("Iron", (z0 + z1) / 2, "rust")
            tone = geo.tint(rng, (0.9, 0.82, 0.76), 0.12)
            geo.tube(part, [(px, py, z0), (px, py - 0.012, (z0 + z1) / 2), (px, py, z1)], 0.085, 10, tone, caps=True)
            geo.tube(part, [(px, py, z0 - 0.02), (px, py, z0 + 0.02)], 0.125, 12, geo.shade(tone, 0.9), smooth=False)
            geo.beam(part, (EDGE_X, py - 0.1, z0 + 0.1), (px + 0.12, py - 0.1, z0 + 0.1), 0.05, 0.02, geo.shade(tone, 0.85))
    for z in (-47.95, -42.35):
        for _ in range(5):
            straw(model.thing("Iron", z, CALCITE), (EDGE_X + 0.3 + rng.uniform(-0.05, 0.05), FLOOR_Y - 0.35, z + rng.uniform(-0.06, 0.06)), rng.uniform(0.06, 0.2), rng)

    # Rungs across the shaft, out of everybody's reach, up to a hatch that has rusted shut.
    z = middle(FAR_BAYS[0]) - 0.2
    part = model.thing("Iron", z, "rust")
    for k, y in enumerate(spread(BED_Y + 0.4, 5.2, 0.32)):
        if k in (6, 13):
            continue
        droop = rng.uniform(-0.02, 0.01)
        geo.tube(part, [far(z - 0.2, float(y), -0.02), far(z - 0.2, float(y) + droop, 0.13), far(z + 0.2, float(y) + droop * 0.4, 0.13), far(z + 0.2, float(y), -0.02)],
                 0.013, 6, geo.tint(rng, (0.9, 0.82, 0.76), 0.12))
    frame = geo.Frame(far(z, 5.95, 0.0), -math.pi / 2)
    for a, b, w, h in ((0, 0.52, 0.92, 0.07), (0, -0.52, 0.92, 0.07), (-0.43, 0, 0.07, 1.0), (0.43, 0, 0.07, 1.0)):
        geo.box(part, frame, (a, b, 0.0), (w, h, 0.1), (0.7, 0.66, 0.62), 0.008)
    geo.box(part, frame, (0, 0, 0.0), (0.82, 0.98, 0.05), (0.85, 0.76, 0.7), 0.006)
    for a in (-0.3, 0.0, 0.3):
        for b in (-0.4, -0.13, 0.13, 0.4):
            geo.tube(part, [frame(a, b, 0.02), frame(a, b, 0.036)], 0.016, 6)
    geo.tube(part, [frame(0.3, -0.1, 0.03), frame(0.3, -0.1, 0.09), frame(0.3, 0.1, 0.09), frame(0.3, 0.1, 0.03)], 0.012, 6)

    # A downpipe beside a pier of the far wall, down into the water.
    z = FAR_PIERS[2] + 0.62
    part = model.thing("Iron", z, "rust")
    for y0, y1 in ((BED_Y, 1.6), (1.6, 4.4), (4.4, 7.4)):
        geo.tube(part, [far(z, y0, 0.14), far(z, y1, 0.14)], 0.07, 10, geo.tint(rng, (0.84, 0.78, 0.74), 0.1), caps=False)
        geo.tube(part, [far(z, y1 - 0.09, 0.14), far(z, y1, 0.14)], 0.09, 10, (0.75, 0.7, 0.66))
        geo.box(part, geo.Frame(far(z, y1 - 0.35, 0.06)), (0, 0, 0), (0.18, 0.04, 0.2), (0.7, 0.66, 0.62))
    geo.lathe(part, geo.Frame(far(z, 7.38, 0.14)), [(0.07, 0), (0.15, 0.14), (0.15, 0.28), (0.13, 0.28), (0.13, 0.15)], 10, (0.8, 0.74, 0.7))


def chalk(part, place, lines, a, b, size, rng, colour=(0.62, 0.64, 0.63), width=0.012, mirror=1):
    """Strokes of chalk: lines of points in a box 1 high, put at (a, b) with this size. mirror is -1
    where the wall is seen from the side on which `along` grows to the left."""
    for number, line in enumerate(lines):
        dense = []
        for (u0, v0), (u1, v1) in zip(line, line[1:]):
            n = max(1, round(math.hypot(u1 - u0, v1 - v0) * size / 0.03))
            dense += [(geo.lerp(u0, u1, i / n), geo.lerp(v0, v1, i / n)) for i in range(n)]
        dense.append(line[-1])
        path = [(a + mirror * u * size, b + v * size) for u, v in dense]
        out = 0.004 + 0.0006 * (number % 5)
        vertices, colours = [], []
        for i, (u, v) in enumerate(path):
            p, q = path[max(i - 1, 0)], path[min(i + 1, len(path) - 1)]
            du, dv = q[0] - p[0], q[1] - p[1]
            n = math.hypot(du, dv) or 1.0
            for side in (-1, 1):
                w = side * width / 2 * (0.6 if i in (0, len(path) - 1) else 1.0) * rng.uniform(0.7, 1.25)
                vertices.append(place(u - dv / n * w, v + du / n * w, out))
                colours.append(geo.tint(rng, colour, 0.14))
        toward = np.array(place(a, b, 1.0)) - np.array(place(a, b, 0.0))
        faces = []
        for i in range(len(path) - 1):
            for f in ((2 * i, 2 * i + 1, 2 * i + 3), (2 * i, 2 * i + 3, 2 * i + 2)):
                p, q, r = (np.array(vertices[k]) for k in f)
                faces.append(f if np.dot(np.cross(q - p, r - p), toward) > 0 else f[::-1])
        part.add(vertices, faces, colours)


ARROW = [[(0.0, 0.5), (1.6, 0.52)], [(1.2, 0.8), (1.62, 0.52), (1.24, 0.22)]]


def build_traces(model):
    """What the people of the station have left: bundles in the niches, chalk, ropes, a painted gauge."""
    rng = random.Random(710)
    niches = [middle(bay) for bay, shows in zip(NEAR_BAYS, NEAR_SHOWS) if shows == "niche"]
    fills = [candle_niche, wet_niche, bundle_niche, rope_niche, food_niche]
    for z, fill in zip(niches, fills):
        fill(model, z, rng)

    def paint(z):
        return model.thing("Goods", z, "paint")

    # Someone who faces the ledge wall has the hall on the left, so strokes that are read from left
    # to right run toward -z there, and toward +z on the wall across the shaft.
    z = middle(NEAR_BAYS[6])
    plaster(model.ledge(z), near, z, FLOOR_Y + 1.25, 1.9, 1.15, rng)

    def on_plaster(a, b, out):
        return near(a, b, out + PLASTER + 0.002)

    for group in range(7):
        strokes = [[(0.2 * k, rng.uniform(-0.05, 0.05)), (0.2 * k + rng.uniform(-0.04, 0.04), 1 + rng.uniform(-0.08, 0.08))] for k in range(4)]
        if group < 6:
            strokes.append([(-0.12, 0.2), (0.75, 0.85)])
        else:
            strokes = strokes[:3]
        chalk(paint(z), on_plaster, strokes, z + 0.62 - 0.3 * (group % 4), FLOOR_Y + 1.42 - 0.24 * (group // 4), 0.17, rng, mirror=-1)
    chalk(paint(z), on_plaster, marks.DRAWINGS["fish"], z + 0.25, FLOOR_Y + 0.84, 0.24, rng, mirror=-1)
    # Arrows to the hall, where the way is long and dark.
    for z, y, size in ((NEAR_BAYS[1][0] + 0.75, 6.95, 0.14), (NEAR_BAYS[4][1] - 0.95, 7.05, 0.13), (NEAR_BAYS[9][0] + 1.1, 6.95, 0.15)):
        chalk(paint(z), near, ARROW, z, y, size, rng, width=0.016)

    # Counters painted a gauge on a pier of the far wall: a stroke every tenth of a metre.
    z = FAR_PIERS[4] - 0.02
    white = (0.8, 0.78, 0.7)

    def on_pier(a, b, out):
        return far(a, b, out + (0.092 if b > SILL_Y + 0.4 else 0.004))

    scale = z + 0.08
    for low, high in ((-1.2, SILL_Y - 0.05), (SILL_Y + 0.42, 4.6)):
        chalk(paint(z), on_pier, [[(0, 0), (0, high - low)]], scale, low, 1.0, rng, white, 0.035)
    for tenth in range(-11, 46):
        y = tenth / 10
        if SILL_Y - 0.1 < y < SILL_Y + 0.45:
            continue
        chalk(paint(z), on_pier, [[(0, 0), (0.22 if tenth % 5 == 0 else 0.11, 0)]], scale, y, 1.0, rng, white, 0.026)
        if tenth % 10 == 0 and tenth >= 0:
            chalk(paint(z), on_pier, marks.GLYPHS[str(tenth // 10)], scale - 0.24, y - 0.09, 0.2, rng, white, 0.03)

    # A hoist: a pulley under a girder, and a rope with a bucket that hangs in the shaft.
    z, x = GIRDERS[7], EDGE_X + 0.75
    iron, cord = model.thing("Goods", z, "iron"), model.thing("Goods", z, "rope")
    geo.tube(iron, [(x, FLANGE_Y + 0.02, z), (x, FLANGE_Y - 0.12, z)], 0.012, 6)
    geo.lathe(iron, WheelFrame((x, FLANGE_Y - 0.2, z)), [(0.02, -0.03), (0.09, -0.028), (0.07, 0), (0.09, 0.028), (0.02, 0.03)], 14, (0.7, 0.66, 0.62), smooth=False)
    for side in (-1, 1):
        geo.beam(iron, (x, FLANGE_Y - 0.1, z + side * 0.04), (x, FLANGE_Y - 0.24, z + side * 0.04), 0.03, 0.01)
    color = (0.64, 0.58, 0.48)
    bucket_y = 3.55
    geo.tube(cord, [(x + 0.08, FLANGE_Y - 0.2, z), (x + 0.082, 6.0, z + 0.01), (x + 0.08, bucket_y + 0.32, z)], 0.011, 6, color)
    tie = (RAIL_X + 0.03, RAIL_TOP_Y - 0.02, z - 0.35)
    geo.tube(cord, [(x + 0.08 * math.cos(t), FLANGE_Y - 0.2 + 0.08 * math.sin(t), z) for t in spread(0, math.pi * 0.95, 0.4)], 0.011, 6, color)
    geo.rope(cord, (x - 0.08, FLANGE_Y - 0.2, z), tie, 0.03, 0.011, 6, 6, color)
    for k in range(4):
        geo.tube(cord, [(tie[0] - 0.036, tie[1] + 0.02, tie[2] - 0.03 + k * 0.022), (tie[0] - 0.03, tie[1] + 0.055, tie[2] - 0.03 + k * 0.022),
                        (tie[0] + 0.006, tie[1] + 0.05, tie[2] - 0.03 + k * 0.022), (tie[0] + 0.006, tie[1] - 0.01, tie[2] - 0.03 + k * 0.022),
                        (tie[0] - 0.03, tie[1] - 0.012, tie[2] - 0.03 + k * 0.022)], 0.011, 5, color)
    furniture.bucket(model.kit("Goods", z), geo.Frame((x + 0.08, bucket_y, z), 0.4), rng, 0.15, 0.27)

    # Coils on the outer side of the rail, and rags tied to its posts for a hand in the dark.
    for z in (-58.9, -29.1):
        hung_coil(model.thing("Goods", z, "rope"), z, rng)
    for i, z in enumerate(RAIL_POSTS[1:-1] + [END_Z - 1.4]):
        rag(model.thing("Goods", z, "sailcloth"), z, rng, 1 + 0.5 * (i % 2))


class WheelFrame(geo.Frame):
    """A frame whose y axis lies along the canal, for a wheel that turns across it."""

    def __call__(self, x, y, z):
        o = self.origin
        return o[0] + x, o[1] - z, o[2] + y


def hung_coil(part, z, rng):
    """A coil of rope over the upper bar of the rail, on the side of the shaft."""
    x, colour = RAIL_X + 0.05, (0.62, 0.57, 0.48)
    for turn in range(6):
        drop, half = 0.4 + rng.uniform(-0.05, 0.06), 0.1 + rng.uniform(-0.02, 0.025)
        path = []
        for t in spread(0, 2 * math.pi, 0.42):
            over = smoothstep(0.75, 0.97, math.cos(t))
            path.append((x + 0.011 * (turn % 3) - over * (0.05 + 0.01 * (turn % 3)), RAIL_TOP_Y + 0.036 + 0.006 * (turn % 2) - drop / 2 + drop / 2 * math.cos(t),
                         z + half * math.sin(t) * (1 - 0.35 * over) + 0.014 * (turn - 2.5) * over))
        geo.tube(part, path, 0.0095, 5, geo.tint(rng, colour, 0.1), caps=False)
    for k in range(4):
        y = RAIL_TOP_Y - 0.11 - 0.019 * k
        ring = [(x + 0.012 + 0.032 * math.cos(t), y + 0.004 * math.sin(t), z + 0.085 * math.sin(t)) for t in spread(0, 2 * math.pi, 0.7)]
        geo.tube(part, ring, 0.0095, 5, geo.tint(rng, colour, 0.1), caps=False)


def rag(part, z, rng, size):
    """A strip of cloth knotted around the upper bar, leaning a little with the draught from the hall."""
    colour = geo.shade(geo.tint(rng, rng.choice(cloth.SAILCLOTH[:4]), 0.1), 0.62)
    geo.tube(part, [(RAIL_X, RAIL_TOP_Y, z + 0.085), (RAIL_X + 0.004, RAIL_TOP_Y, z + 0.1), (RAIL_X, RAIL_TOP_Y, z + 0.115)], [0.03, 0.037, 0.031], 8, geo.shade(colour, 0.8))
    for k in range(2):
        length, width = 0.24 * size * rng.uniform(0.8, 1.1), 0.05
        lean, twist = 0.35 + 0.2 * k, rng.uniform(-0.6, 0.6)

        def surface(u, v, length=length, lean=lean, twist=twist, k=k):
            turn = twist + 1.1 * v
            w = (u - 0.5) * width * (1 - 0.2 * v)
            return ((RAIL_X + 0.035 + w * math.sin(turn) * 0.8 + 0.02 * v, RAIL_TOP_Y - 0.01 - length * v + 0.01 * math.sin(9 * v + k),
                     z + 0.1 - lean * length * v * v + w * math.cos(turn)), geo.shade(colour, 0.95 - 0.35 * v))
        geo.grid(part, surface, geo.spread(0, 1, 3), geo.spread(0, 1, 7))


def shelf_frame(z, along=0.0, back=0.17, yaw=0.0):
    """A frame on the floor of a niche: x runs along the wall, z toward the ledge."""
    return geo.Frame((WALL_X - back, NICHE_FOOT + 0.002, z + along), math.pi / 2 + yaw)


def bundle(kit, frame, rng, r, h, colour):
    """Food or linen tied up in a cloth by its four corners. The cloth gathers toward the knot."""
    sides, part = 16, kit("sailcloth")
    bumps = [rng.uniform(0.93, 1.07) for _ in range(sides)]
    dent = rng.uniform(0, 6)
    profile = [(r * 0.75, 0), (r * 1.02, h * 0.12), (r * 1.05, h * 0.36), (r * 0.9, h * 0.62), (r * 0.52, h * 0.84), (r * 0.2, h * 0.96), (r * 0.12, h * 1.02)]

    def pleat(i, j):
        gathered = min(1.0, max(0.0, (i - 1) / 4))
        return (1 - 0.2 * gathered * (j % 2)) * bumps[j] * (1 + 0.06 * math.sin(dent + j * 0.8 + i))

    geo.lathe(part, frame, profile, sides, lambda i, j: geo.shade(colour, (0.5 + 0.5 * min(1, (i + 0.6) / 2.5)) * (0.66 if j % 2 and i > 1 else 1.0) * bumps[j]),
              squash=(1.0, 0.86), wobble=pleat)
    geo.lathe(part, frame.moved(0, h, 0), [(r * 0.12, 0), (r * 0.25, 0.012), (r * 0.27, 0.028), (r * 0.12, 0.042), (0, 0.044)], 7, geo.shade(colour, 0.75))
    for k in range(4):
        a, reach_out, droop = k * math.pi / 2 + rng.uniform(0.2, 0.9), rng.uniform(0.5, 0.75), rng.uniform(0.05, 0.09)

        def ear(u, v, a=a, reach_out=reach_out, droop=droop):
            reach = r * (0.1 + reach_out * v)
            w = (u - 0.5) * 0.085 * (1.0 - v) ** 0.7
            fold = 0.012 * math.cos((u - 0.5) * 5)
            x, z = math.cos(a) * reach - math.sin(a) * w, math.sin(a) * reach + math.cos(a) * w
            return frame(x, h + 0.028 + fold + 0.045 * math.sin(v * 2.2) - droop * v * v, z), geo.shade(colour, 0.95 - 0.3 * v)
        geo.grid(part, ear, geo.spread(0, 1, 2), geo.spread(0, 1, 4))


def candle_niche(model, z, rng):
    kit = model.kit("Goods", z)
    wax = kit("paint")
    for along, height in ((-0.2, 0.05), (-0.1, 0.09), (-0.14, 0.03)):
        f = shelf_frame(z, along, 0.12 + 0.05 * abs(along))
        geo.lathe(wax, f, [(0.035, 0), (0.026, 0.008), (0.018, 0.012), (0.016, height), (0.008, height - 0.006), (0, height - 0.006)], 8, (0.86, 0.76, 0.55))
        geo.tube(kit("cable"), [f(0, height - 0.006, 0), f(0.003, height + 0.012, 0)], 0.002, 4, (0.2, 0.18, 0.16))
    bundle(kit, shelf_frame(z, 0.18), rng, 0.13, 0.17, (0.52, 0.43, 0.33))


def wet_niche(model, z, rng):
    """Water runs through this one, so nobody leaves anything here."""
    for half, length in ((0.32, 1.0), (0.2, 1.05)):
        flow(model.ledge(z), lambda a, b, out: near(a, b, out - NICHE_DEPTH), z + 0.05, NICHE_SPRING + 0.33, half, length, CALCITE, rng, 0.045)
    part = model.thing("Iron", z, CALCITE)
    for _ in range(16):
        along = rng.uniform(-0.3, 0.3)
        straw(part, near(z + along, NICHE_SPRING + math.sqrt(NICHE_HALF ** 2 - along ** 2) + 0.005, rng.uniform(-0.28, -0.05)), rng.uniform(0.02, 0.13), rng)
    for along, r in ((0.02, 0.07), (-0.14, 0.045)):
        geo.lathe(part, shelf_frame(z, along, 0.15), [(r * 1.5, 0), (r, 0.02), (r * 0.7, 0.05), (0, 0.075)], 9, (0.9, 0.82, 0.66))


def bundle_niche(model, z, rng):
    """Under the middle lamp: what Teofila carries to the station and could not take in one go."""
    kit = model.kit("Goods", z)
    bundle(kit, shelf_frame(z, -0.2, 0.18), rng, 0.17, 0.22, (0.66, 0.6, 0.5))
    bundle(kit, shelf_frame(z, 0.15, 0.2, 0.7), rng, 0.15, 0.18, (0.4, 0.25, 0.21))
    furniture.jars(kit, shelf_frame(z, 0.02, 0.27), rng, 0.2, 1)


def rope_niche(model, z, rng):
    kit = model.kit("Goods", z)
    f = shelf_frame(z, -0.12, 0.17)
    path = []
    for i in range(46):
        a = i * math.tau / 10
        path.append(f((0.14 - 0.004 * (i // 10)) * math.cos(a), 0.014 + 0.026 * i / 10, (0.12 - 0.004 * (i // 10)) * math.sin(a)))
    geo.tube(kit("rope"), path, 0.013, 5, (0.66, 0.6, 0.5))
    furniture.bucket(kit, shelf_frame(z, 0.2, 0.17), rng, 0.12, 0.23)


def food_niche(model, z, rng):
    kit = model.kit("Goods", z)
    f = shelf_frame(z, -0.16, 0.18)
    furniture.basket(kit, f, rng, 0.17, 0.15)
    furniture.lumps(kit, "rope", f.moved(0, 0.06, 0), rng, 0.11, 6, 0.1, [(0.62, 0.44, 0.27), (0.7, 0.52, 0.32)])
    furniture.jars(kit, shelf_frame(z, 0.2, 0.2), rng, 0.3, 2, 0.02)


def build_boards(model):
    """Boards over a broken slab, and a shuttering that keeps up a vault."""
    rng = random.Random(711)
    z = -48.6
    for k in range(5):
        width = rng.uniform(0.15, 0.2)
        geo.beam(model.thing("Iron", z, "wood_dark"), (WALL_X + 0.08 + rng.uniform(0, 0.05), FLOOR_Y + 0.004, z), (COPING_X + rng.uniform(-0.06, 0.05), FLOOR_Y + 0.004, z + rng.uniform(-0.015, 0.015)),
                 width, 0.022, furniture.wood(rng), 0.003)
        z += width + rng.uniform(0.004, 0.014)
    a, b = GIRDERS[5], GIRDERS[6]
    for k in range(13):
        x = 2.0 + k * 0.205 + rng.uniform(-0.01, 0.01)
        if k in (4, 9):
            continue
        end = (x + rng.uniform(-0.02, 0.02), FLANGE_Y + 0.032 + rng.uniform(0, 0.012), b - 0.02)
        geo.beam(model.thing("Iron", (a + b) / 2, "wood_dark"), (x, FLANGE_Y + 0.032, a + 0.02), end,
                 0.18, 0.026, furniture.wood(rng), 0.003)


def build_door_frame(model):
    """Around the leaf, in the doorway of the hall: the slot into which its bolt, its bar and its
    handle go when it slides, a post on the other side with the holds for them, and the light that
    comes in from the hall."""
    left, right = (HALL_DOOR["x"] + s * (HALL_DOOR["width"] / 2 + 0.01) for s in (-1, 1))
    top = HALL_DOOR["y"] + HALL_DOOR["height"] + 0.01
    front, back = DOOR[2] - 0.2, DOOR[2] - LEAF_THICK / 2 - 0.01
    wood, iron = model.thing("Iron", END_Z, "wood_dark"), model.thing("Iron", END_Z, "rust")
    shaft = model.ledge(END_Z)
    polygon(shaft, [(right - 0.004, y, z) for y, z in ((FLOOR_Y, front), (FLOOR_Y, back), (top, back), (top, front))], "darkness", TO_LEDGE, np.ones(3))
    tone = (0.84, 0.76, 0.68)
    middle_y = (FLOOR_Y + top) / 2
    geo.box(wood, geo.Frame((right + 0.002, middle_y, front - 0.03)), (0, 0, 0), (0.04, top - FLOOR_Y, 0.07), tone, 0.006)
    geo.box(wood, geo.Frame((left + 0.014, middle_y, front + 0.05)), (0, 0, 0), (0.04, top - FLOOR_Y, 0.16), tone, 0.006)
    geo.box(wood, geo.Frame(((left + right) / 2, top - 0.012, front)), (0, 0, 0), (right - left - 0.01, 0.05, 0.1), tone, 0.006)
    # The hold of the bolt, and the hook under the bar.
    geo.box(iron, geo.Frame((left + 0.046, DOOR[1] + LEAF_MIDDLE + BOLT_Y, DOOR[2] - 0.1)), (0, 0, 0), (0.02, 0.09, 0.075), (0.75, 0.7, 0.66), 0.004)
    y = DOOR[1] + LEAF_MIDDLE + BAR_Y - 0.05
    geo.beam(iron, (left + 0.03, y, DOOR[2] - 0.13), (left + 0.13, y, DOOR[2] - 0.13), 0.05, 0.014, (0.75, 0.7, 0.66))
    geo.beam(iron, (left + 0.125, y, DOOR[2] - 0.158), (left + 0.125, y + 0.09, DOOR[2] - 0.158), 0.04, 0.01, (0.75, 0.7, 0.66))

    # The glow is added to what lies behind it. OneWayDoor sets its strength by the lamps of the hall.
    glow = model.things.part("DoorGlow", GLOW)
    near, away = DOOR[2] - 0.06, DOOR[2] - 1.6

    def light(p, k):
        return p, tuple(max(c * k, 0.0) for c in WARM)

    def on_floor(u, v):
        x, z = lerp(left + 0.03, right - 0.03, u), lerp(near, away, v)
        return light((x, FLOOR_Y + 0.012, z), 0.1 * (1 - v) ** 2.4 * math.sin(math.pi * u) ** 0.7)

    geo.grid(glow, on_floor, geo.spread(0, 1, 8)[::-1], geo.spread(0, 1, 10))
    for x, turn in ((left + 0.012, 1), (right - 0.012, -1)):
        def on_side(u, v, x=x):
            return light((x, lerp(FLOOR_Y, top, v), lerp(DOOR[2] - 0.21, away, u)), 0.04 * (1 - u) ** 1.8 * (1 - 0.6 * v))
        us = geo.spread(0, 1, 6)
        geo.grid(glow, on_side, us[::-1] if turn > 0 else us, geo.spread(0, 1, 5))


# --- The leaf of the door ---------------------------------------------------------------------

# The middle of the leaf above the threshold, as in one_way_door.tscn. Heights on the leaf, from its
# middle, and where its bar turns.
LEAF_MIDDLE, LEAF_THICK = 1.125, 0.09
BOLT_Y, BAR_Y, BAR_PIVOT_X = -0.52, 0.42, 0.42


def build_door():
    """Planks held by iron straps. The side of the walkway has the handle, the bolt and the bar. The
    side of the hall is covered with boards, which reach far over the doorway on all sides."""
    rng = random.Random(712)
    batch = geo.Batch()
    at = geo.Frame((0.0, 0.0, 0.0))
    leaf = ZONE.nodes["Connections/DoorToHall"]
    assert np.allclose(leaf[0], np.eye(3)), "the door is not turned"
    width, bottom, top, thick = 1.4, -1.11, 1.17, LEAF_THICK
    joints = build_boards_of_door(batch)
    wood, iron = batch.part("Leaf", "wood_dark"), batch.part("Leaf", "rust")
    chinks = batch.part("Chinks", GLOW)

    edge, cuts = -width / 2, []
    while edge < width / 2 - 0.02:
        board = min(rng.uniform(0.15, 0.21), width / 2 - edge)
        if width / 2 - edge - board < 0.1:
            board = width / 2 - edge
        gap = rng.uniform(0.003, 0.008)
        low = bottom + rng.uniform(-0.002, 0.016)
        geo.box(wood, at, (edge + board / 2, (low + top) / 2, rng.uniform(-0.003, 0.003)), (board - gap, top - low, thick), furniture.wood(rng), 0.006)
        edge += board
        cuts.append((edge, gap))
    # Light gets in only where a chink of the leaf crosses a joint between the boards.
    for x, gap in cuts[:-1]:
        w = gap / 2 + 0.0015
        for joint in joints:
            if not bottom + 0.05 < joint < top - 0.2:
                continue
            half, strength = rng.uniform(0.012, 0.04), rng.uniform(0.25, 1.0)
            ys = (joint - half, joint, joint + half)
            vertices = [(x + s * w, y, -0.036) for y in ys for s in (-1, 1)]
            colours = [tuple(c * k for c in WARM) for k in (0.0, strength, 0.0) for _ in (-1, 1)]
            chinks.add(vertices, [(0, 2, 3, 1), (2, 4, 5, 3)], colours)
    # The gap under the leaf, before which the lowest board stands.
    n = 14
    vertices = [(lerp(-0.6, 0.6, i / n), y, -0.03) for y in (bottom - 0.016, bottom + 0.006) for i in range(n + 1)]
    colours = [tuple(c * max(0.0, 0.3 + 0.35 * math.sin(i * 1.7)) for c in WARM) for _ in (0, 1) for i in range(n + 1)]
    chinks.add(vertices, [(i, n + 1 + i, n + 2 + i, i + 1) for i in range(n)], colours)

    dark = (0.64, 0.6, 0.57)
    for y in (0.86, 0.06, -0.82):
        geo.box(iron, at, (0, y, -thick / 2 - 0.004), (width - 0.02, 0.075, 0.01), geo.tint(rng, dark, 0.08), 0.003)
        for k in range(8):
            stud(iron, (lerp(-0.62, 0.62, k / 7), y + rng.uniform(-0.006, 0.006), -thick / 2 - 0.009), -1)
    plate = batch.part("Leaf", "iron")

    # The handle, in the place of its solid block, and worn by hands.
    grip = [(-0.4, 0.23, -0.05), (-0.4, 0.21, -0.095), (-0.4, 0.13, -0.108), (-0.4, -0.05, -0.112), (-0.4, -0.23, -0.108), (-0.4, -0.31, -0.095), (-0.4, -0.33, -0.05)]
    geo.tube(plate, grip, [0.013, 0.014, 0.016, 0.017, 0.016, 0.014, 0.013], 8, (0.95, 0.92, 0.88))
    for y in (0.24, -0.34):
        geo.box(iron, at, (-0.4, y, -thick / 2 - 0.006), (0.075, 0.12, 0.012), dark, 0.004)
        for dy in (-0.04, 0.04):
            stud(iron, (-0.4, y + dy, -thick / 2 - 0.012), -1)

    # The bolt in its two guides.
    bolt = batch.part("Bolt", "iron")
    batch.set_origin("Bolt", (-0.46, BOLT_Y, -0.078))
    geo.tube(bolt, [(-0.68, BOLT_Y, -0.078), (-0.2, BOLT_Y, -0.078)], 0.015, 8, (0.9, 0.86, 0.82))
    geo.tube(bolt, [(-0.36, BOLT_Y, -0.078), (-0.36, BOLT_Y - 0.03, -0.1), (-0.36, BOLT_Y - 0.09, -0.112)], [0.012, 0.012, 0.016], 6, (0.95, 0.9, 0.86))
    geo.box(iron, at, (-0.42, BOLT_Y, -thick / 2 - 0.004), (0.4, 0.11, 0.008), dark, 0.003)
    for x in (-0.55, -0.27):
        geo.tube(iron, [(x, BOLT_Y - 0.034, -0.045), (x, BOLT_Y - 0.024, -0.09), (x, BOLT_Y, -0.1), (x, BOLT_Y + 0.024, -0.09), (x, BOLT_Y + 0.034, -0.045)], 0.009, 5, dark)

    # The bar: a beam that turns on a spike and lies in a hook of the post.
    batch.set_origin("Bar", (BAR_PIVOT_X, BAR_Y, -0.1))
    bar = batch.part("Bar", "wood")
    geo.beam(bar, (BAR_PIVOT_X + 0.13, BAR_Y, -0.1), (-0.655, BAR_Y, -0.1), 0.055, 0.085, (0.78, 0.68, 0.56), 0.008)
    bar_iron = batch.part("Bar", "rust")
    for x in (BAR_PIVOT_X, -0.28):
        geo.box(bar_iron, at, (x, BAR_Y, -0.1), (0.05, 0.097, 0.066), dark, 0.004)
    geo.tube(bar_iron, [(BAR_PIVOT_X, BAR_Y, -0.04), (BAR_PIVOT_X, BAR_Y, -0.15)], 0.016, 8, dark)

    batch.build()
    report(batch.triangles())
    common.export("zone_7_door.glb")


def build_boards_of_door(batch):
    """What is seen of the door from the hall: boards of all kinds, nailed over one another, with
    old things on nails. They have an object of their own, "Boards". Returns the heights of the
    joints, from the middle of the leaf."""
    rng = random.Random(719)
    kit = furniture.Kit(batch, "Boards")

    def at(x, y, out):
        """`out` from the front of the leaf, which is where the boards begin."""
        return x, y, LEAF_THICK / 2 + out

    half, low, high = boarding.FRONT_HALF, boarding.FRONT_LOW - LEAF_MIDDLE, boarding.FRONT_HIGH - LEAF_MIDDLE
    boarding.darkness(kit, at, (-half + 0.01, half - 0.07), (low + 0.01, high - 0.01), 0.004)
    # A batten holds them together at the edge that goes ahead when they slide.
    geo.beam(kit("wood_dark"), at(half - 0.035, low + 0.02, -0.057), at(half - 0.035, high - 0.02, -0.057), 0.114, 0.066, boarding.old_wood(rng), 0.004)
    joints = boarding.rows(kit, at, -half, half, low, high, 0.006, rng, (0.03, 0.06))
    boarding.across(kit, at, [
        (-0.93, -0.74, 0.90, -0.33, 0.16), (-0.90, 0.99, 0.32, 0.80, 0.14), (0.02, 0.24, 0.97, 0.10, 0.19),
        (-0.70, 0.10, -0.40, -0.72, 0.15), (0.52, 1.44, 0.66, 0.34, 0.13)], 0.041, rng)
    assert abs(DOOR[2] + LEAF_THICK / 2 + 0.075 - (boarding.FRONT_OUT - common.LAYOUT["hall"]["length"] / 2)) < 0.006, "the front lies where the hall expects it"
    boarding.coil(kit, at, -0.40, 0.60, 0.06, rng, 0.18)
    boarding.empty_sack(kit, at, 0.28, 0.46, 0.06, rng)
    boarding.empty_sack(kit, at, 0.70, 0.30, 0.06, rng, 0.28, 0.46)
    boarding.bunch(kit, at, -0.10, 0.62, 0.036, rng, (0.36, 0.33, 0.2))
    boarding.bunch(kit, at, 0.16, 1.30, 0.036, rng, (0.42, 0.3, 0.2), 13, 0.28)
    return joints


def stud(part, place, side, r=0.013):
    """The round head of a nail that looks along z on this side."""
    x, y, z = place
    ring = [(x + r * math.cos(t), y + r * math.sin(t), z) for t in (k * math.pi / 3 for k in range(6))]
    faces = [(i, (i + 1) % 6, 6) if side > 0 else ((i + 1) % 6, i, 6) for i in range(6)]
    part.add(ring + [(x, y, z + side * r * 0.55)], faces, (0.8, 0.74, 0.7), True)


def report(triangles):
    for name in sorted(triangles):
        print(f"[poltva] {name}: {triangles[name]} triangles")
    print(f"[poltva] together: {sum(triangles.values())} triangles")


def build():
    model = Model()
    STAINS_FAR.clear()
    build_floor(model)
    build_dirt(model)
    build_near_wall(model)
    build_far_wall(model)
    build_ceiling(model)
    build_ends(model)
    build_bed(model)
    build_rail(model)
    build_iron(model)
    build_boards(model)
    build_traces(model)
    build_door_frame(model)
    triangles = model.things.triangles()
    for part in model.masonry.values():
        part.build()
        triangles[part.name] = sum(len(face) - 2 for face in part.faces)
    model.things.build()
    report(triangles)
    common.split_for_lamps(ZONE.lamps(*NEIGHBOURS))
    common.export("zone_7.glb")
    common.reset()
    build_door()


common.run(build)
