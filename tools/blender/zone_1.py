"""The entrance tunnel: a brick storm drain that falls from the street grate to the footbridge.

The sizes come from the solid blocks of the zone. A place on the brickwork is given by z along
the tunnel and by v, the metres along the cross-section: from below the floor at x < 0 up the
wall, over the vault and down the other wall. The courses run along z, so (z, v) is also the UV
of the brick materials, and everything cut out of a wall follows their joints.
"""

import math
import pathlib
import random
import sys

import bpy
import numpy as np

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402
import zone_blocks  # noqa: E402
from hall_structure import inside, perlin, triangulate  # noqa: E402
from props import geo, marks  # noqa: E402
from props.geo import lerp, smoothstep  # noqa: E402

ZONE = zone_blocks.read("zone_1_tunnel")
NEIGHBOUR = zone_blocks.read("zone_2_footbridge")
LANDING, SLOPE = ZONE.blocks["Floor/Landing"], ZONE.blocks["Floor/Slope"]
HALF = LANDING.size[0] / 2
TOP_Y, FOOT_Y = LANDING.high[1], SLOPE.low[1]
KINK_Z, END_Z = SLOPE.high[2], SLOPE.low[2]
FALL = (TOP_Y - FOOT_Y) / (KINK_Z - END_Z)
GRATE_Z = ZONE.blocks["Connections/GrateBar1"].center[2]
CLOSED_Z = 101.4              # the wall with the door at the end of the way behind the grate
SURGE = ZONE.blocks["Props/SurgeLine"]
FLOOD_Y = SURGE.center[1]

BRICK, COURSE = 0.26, 0.075   # a brick with its joint, as the brick materials lay them
UNDER = 2 * COURSE            # the walls start this far below the floor
SPRING, RISE = 1.8, 1.17      # the vault above the floor; the solid ceiling is at 3 m
ROUND = 2.3                   # 2 is an ellipse; more makes the corners of the vault fuller

# The opening in the wall at x > 0 through which one looks into the shaft of the water marks.
SHAFT_BACK, SHAFT_TOP = ZONE.blocks["Walls/GaugeBack"], ZONE.blocks["Walls/WallOverGauge"]
SHAFT_Z = (SHAFT_TOP.low[2], SHAFT_TOP.high[2])
SHAFT_X, SHAFT_Y = SHAFT_BACK.low[0] - 0.004, (ZONE.blocks["Walls/GaugeBottom"].high[1], SHAFT_TOP.low[1])

# Transverse arches: z, what they are made of. They hide the joints between different brickwork.
RIBS = [(92.5, "stone"), (85.4, "brick_wall"), (76.2, "brick_wall"), (68.7, "stone"), (63.4, "brick_wall"),
        (57.4, "brick_wall"), (48.9, "stone"), (43.2, "brick_wall")]
RIB_HALF, RIB_OUT = 0.18, 0.045
PARTS_Z = [84.0, 72.0, 60.0, 48.0]  # where the model is divided, away from the arches

# Patches of other brickwork: side (0 is the crown of the vault), z, height or metres from the
# crown, length, height, material.
REPAIRS = [(-1, 90.2, 1.15, 2.1, 1.0, "zone_1_brick_repair"), (0, 88.0, 0.5, 2.6, 1.5, "zone_1_brick_dark"),
           (1, 82.2, 0.9, 1.9, 1.3, "zone_1_brick_repair"), (0, 80.6, -0.55, 1.1, 1.1, "zone_1_brick_repair"),
           (-1, 73.4, 1.25, 1.6, 0.9, "zone_1_brick_dark"), (0, 70.64, 0.9, 1.8, 1.2, "zone_1_brick_repair"),
           (1, 62.0, 0.7, 1.5, 1.1, "zone_1_brick_dark"), (0, 61.5, -0.4, 2.2, 2.0, "zone_1_brick_repair"),
           (-1, 59.2, 0.75, 1.3, 0.8, "zone_1_brick_repair"), (1, 51.6, 1.0, 1.8, 1.2, "zone_1_brick_repair"),
           (0, 45.6, 0.3, 2.2, 1.4, "zone_1_brick_repair"), (-1, 39.9, 0.7, 1.4, 0.9, "zone_1_brick_dark")]
# A whole length of tunnel in hard burnt brick, between two arches.
BURNT_Z = (48.9, 57.4)
# Where the face of the brickwork has fallen out: as above without the material.
FALLEN = [(1, 93.9, 1.2, 0.8, 0.6), (0, 90.6, -0.9, 0.9, 0.8), (-1, 86.6, 0.45, 0.7, 0.5), (0, 82.5, 0.0, 1.5, 1.0),
          (-1, 77.9, 1.35, 0.9, 0.6), (1, 74.6, 0.5, 0.8, 0.6), (0, 73.4, -0.6, 1.0, 0.7), (-1, 66.9, 0.35, 0.9, 0.4),
          (1, 64.5, 1.3, 0.7, 0.5), (0, 58.6, 1.5, 0.8, 0.7), (1, 55.3, 0.45, 0.8, 0.5), (0, 52.6, -0.5, 1.2, 0.8),
          (1, 45.0, 1.25, 0.9, 0.6), (-1, 42.3, 0.5, 0.7, 0.5)]
FALLEN_DEPTH = 0.075
# Openings in the walls: side, z, height of the middle, radius.
PIPE_INLETS = [(1, 90.1, 1.3, 0.15), (-1, 82.0, 0.95, 0.11), (1, 78.2, 0.62, 0.1), (-1, 62.4, 0.36, 0.13),
               (1, 47.0, 0.8, 0.14)]
FLAP = (1, 71.0, 0.95, 0.4)
# Barred inlet and walled-up side passage: side, z, height of the spring line, radius.
BARRED = (1, 58.8, 0.75, 0.42)
WALLED_UP = (-1, 88.3, 1.0, 0.68)
HATCH = (1, 41.6, 0.95, 0.33)       # a square iron door, rusted shut
# Holes in the crown under the gratings of the street: z, half a side.
GRATINGS = [(95.6, 0.4), (66.0, 0.3)]
GRATING_RISE = 1.5
SKY_M = 18.0                        # from the street up to where the sky is drawn
RUNGS_Z = 80.6                      # iron rungs under a closed crown
TIMBER_Z = (81.6, 83.4)             # beams and boards under a sagging crown
PLASTER = [(1, 95.4, 1.5, 1.2, 0.9), (-1, 94.3, 1.0, 1.0, 1.1), (0, 86.9, -1.5, 1.3, 0.7), (1, 86.6, 1.45, 0.9, 0.5),
           (-1, 83.7, 1.35, 1.3, 0.7), (1, 67.2, 1.35, 1.1, 0.7), (0, 55.4, 1.1, 1.5, 0.8),
           (-1, 46.2, 0.55, 1.1, 0.7)]
# Bulges of the masonry: side, z, height or metres from the crown, radius, how far it comes in.
BULGES = [(0, 82.6, 0.0, 1.5, 0.085), (0, 74.2, 0.9, 1.3, 0.06), (0, 60.8, -1.0, 1.4, 0.07),
          (0, 53.0, 0.4, 1.4, 0.05),
          (0, 46.4, -1.0, 1.1, 0.04), (-1, 70.4, 0.9, 1.2, 0.018), (1, 66.0, 1.0, 1.2, 0.018),
          (-1, 52.4, 0.8, 1.0, 0.018)]
CRACKS = [(-1, 84.6, 0.7, 2.6), (1, 72.6, 1.2, 2.4), (-1, 61.4, 1.6, 2.2), (1, 50.4, 1.3, 2.0)]
# Lengths of the floor that are paved with bricks; the rest has stone slabs beside the gutter.
BRICK_FLOORS = [(68.7, 76.2), (43.2, 51.0)]
GUTTER = 0.3                        # half its width
# Nothing lies here: the harpoon and the matches must stay in sight.
KEEP_CLEAR = [(-1, 36.5, 38.2), (1, 95.7, 96.5)]
LIGHT_LINE_X = 0.35                 # and nothing hangs in the line from the start to the lantern

WHITE_PAINT = (0.96, 0.95, 0.92)
LINE_FROM_Z = 80.5                  # there the floor reaches the height of a surge
DATE, DATES_Z = "9.IV", (70.0, 41.5)


# --- The surface of the brickwork --------------------------------------------------------

def floor_y(z):
    """The solid floor. Behind the grate it goes on level."""
    return TOP_Y - max(KINK_Z - z, 0.0) * FALL


def _section():
    """Points of the cross-section as (x, height above the floor) with their v."""
    turns = np.linspace(0, math.pi / 2, 1201)
    x = np.cos(turns) ** (2 / ROUND) * -HALF
    h = SPRING + np.sin(turns) ** (2 / ROUND) * RISE
    x, h = np.concatenate([x, -x[-2::-1]]), np.concatenate([h, h[-2::-1]])
    length = np.concatenate([[0], np.cumsum(np.hypot(np.diff(x), np.diff(h)))])
    return x, h, length + UNDER + SPRING


_X, _H, _V = _section()
_NORMALS = np.stack([np.gradient(_H, _V), -np.gradient(_X, _V)], axis=1)
WALL_V = UNDER + SPRING
TOTAL_V = float(_V[-1]) + WALL_V
CROWN_V = TOTAL_V / 2
HEIGHT = SPRING + RISE


def profile(v):
    """Point (x, height) of the cross-section and the direction into the room."""
    if v <= WALL_V:
        return -HALF, v - UNDER, 1.0, 0.0
    if v >= TOTAL_V - WALL_V:
        return HALF, TOTAL_V - v - UNDER, -1.0, 0.0
    i = min(max(int(np.searchsorted(_V, v)), 1), len(_V) - 1)
    t = (v - _V[i - 1]) / (_V[i] - _V[i - 1])
    n = _NORMALS[i - 1] * (1 - t) + _NORMALS[i] * t
    size = math.hypot(*n)
    return lerp(_X[i - 1], _X[i], t), lerp(_H[i - 1], _H[i], t), n[0] / size, n[1] / size


def v_at(side, h):
    """The v of a height above the floor on one side. For side 0, of metres from the crown."""
    if side == 0:
        return CROWN_V + h
    half = len(_V) // 2 + 1
    v = h + UNDER if h <= SPRING else float(np.interp(h, _H[:half], _V[:half]))
    return v if side < 0 else TOTAL_V - v


def settle(z, v):
    """How far the old masonry has come into the room. The walls stay within 2 cm of the solid
    ones, and the ends are even, where the next zone and the frame of the marks begin."""
    x, h, *_ = profile(v)
    vault = smoothstep(1.7, 2.4, h)
    move = 0.016 * perlin(x, h, z, 0.42) + 0.009 * perlin(x, h, z, 1.4)
    move += vault * (0.012 + 0.03 * perlin(x + 7, h, z, 0.3))
    for side, z0, up, radius, depth in BULGES:
        away = math.hypot(z - z0, v - v_at(side, up)) / radius
        if away < 1:
            move += depth * (1 - away * away) ** 2
    move = min(max(move, -0.012), 0.02 + 0.09 * vault)
    if x > 0:
        move *= smoothstep(0.55, 1.6, abs(z - sum(SHAFT_Z) / 2))
    return move * smoothstep(END_Z + 0.1, END_Z + 1.2, z)


def shell(z, v, out=0.0):
    """A place `out` metres before the settled brickwork."""
    x, h, nx, nh = profile(v)
    d = settle(z, v) + out
    return x + nx * d, floor_y(z) + h + nh * d, z


def shell_normal(z, v):
    step = 0.04
    along = geo.sub(shell(z + step, v), shell(z - step, v))
    up = geo.sub(shell(z, v + step), shell(z, v - step))
    n = geo.norm(geo.cross(along, up))
    _, _, nx, nh = profile(v)
    return n if n[0] * nx + n[1] * nh > 0 else geo.mul(n, -1)


def wall(side):
    """A frame on one wall: z, height above the floor, metres out into the room."""
    return lambda z, h, out: shell(z, v_at(side, h), out)


# --- Tints ---------------------------------------------------------------------------------

def tide(x, y, z):
    """How the floods have left the wall: dark below their line, with a pale edge at the line."""
    wave = 0.022 * perlin(x * 3, 0, z, 1.1) + 0.012 * perlin(x * 3, 0, z, 4.0)
    line = FLOOD_Y + wave
    below = smoothstep(line + 0.01, line - 0.035, y)
    tint = np.array([1.0, 1.0, 1.0]) - below * (np.array([0.5, 0.48, 0.55]) - 0.16 * smoothstep(0.15, 1.6, line - y))
    # Lower lines, where the water has often stood for a while.
    for level, strength in ((1.31, 0.5), (0.56, 0.7)):
        tint = tint * (1 + 0.45 * strength * smoothstep(0.05, 0.0, abs(y - level - wave)))
    # Algae in the half that the floods reach most often.
    green = (smoothstep(1.7, 0.5, y + 0.9 * perlin(x * 2, y, z, 0.9))
             * smoothstep(-0.25, 0.3, perlin(x * 2, y, z + 40, 1.3)))
    tint = tint * (1 - green * np.array([0.42, 0.16, 0.5]))
    return tint * (1 + 0.8 * smoothstep(0.05, 0.0, abs(y - line - 0.015)))


STREAKS = []  # filled by the parts that rust: z, v at the top, half width, length, tint lost


def rust_below(side, z, h, width, length, strength=1.0):
    STREAKS.append((side, z, h, width, length, np.array([0.42, 0.62, 0.76]) * strength))


def lime_below(side, z, h, width, length, strength=1.0):
    STREAKS.append((side, z, h, width, length, np.array([-0.5, -0.48, -0.42]) * strength))


def weather(z, v):
    """Tint of the brickwork at a place: blotches, floods, damp at the foot, shade in the corners,
    and what runs down from iron and lime."""
    x, h, *_ = profile(v)
    y = floor_y(z) + h
    shade = 0.8 + 0.13 * perlin(x, h, z, 0.31) + 0.12 * perlin(x, h, z, 1.1) + 0.06 * perlin(x, h, z, 3.3)
    tint = shade * tide(x, y, z)
    tint = tint * (1 - np.array([0.42, 0.36, 0.42]) * smoothstep(0.5 + 0.3 * perlin(x, 0, z, 0.8), 0.0, h))
    for rib, _ in RIBS:
        tint = tint * (1 - 0.35 * smoothstep(RIB_HALF + 0.22, RIB_HALF, abs(z - rib)))
    side = -1 if x < 0 else 1
    for on, z0, top, width, length, lost in STREAKS:
        if on != side or h > top + 0.05 or abs(z - z0) > width:
            continue
        wander = 0.7 + 0.6 * perlin(z * 5, h, z0, 0.9)
        strength = smoothstep(width, width * 0.2, abs(z - z0)) * smoothstep(top - length, top - length * 0.3, h)
        tint = tint * (1 - lost * min(max(strength * wander, 0.0), 1.0))
    if z > GRATE_Z:
        tint = tint * lerp(0.95, 0.65, smoothstep(GRATE_Z, CLOSED_Z, z))
    return np.clip(tint, 0.05, 1.0)


def on_part(tint):
    """The tint for geo.Batch, which makes the colours deeper than they are given."""
    return tuple(float(min(max(c, 0.02), 1.0)) ** (1 / 1.35) for c in tint)


def near_wall(z, v, rng, spread=0.12):
    """The tint of a single brick that belongs to the wall around it."""
    return on_part(weather(z, v) * (1 + rng.uniform(-spread, spread)))


# --- Geometry ------------------------------------------------------------------------------

class Sheets:
    """Smooth brickwork with the metres along and across its courses as UV."""

    def __init__(self, name):
        self.name = name
        self.points, self.normals, self.tints, self.uvs = [], [], [], []
        self.faces, self.slots, self.materials = [], [], []

    def add(self, points, normals, tints, uvs, faces, material):
        """Faces may wind either way; the normals say which side is seen."""
        base = len(self.points)
        self.points += [tuple(map(float, p)) for p in points]
        self.normals += [tuple(map(float, n)) for n in normals]
        self.tints += [tuple(map(float, t)) for t in tints]
        self.uvs += [tuple(map(float, q)) for q in uvs]
        if material not in self.materials:
            self.materials.append(material)
        for face in faces:
            a, b, c = (points[i] for i in face[:3])
            seen = geo.dot(geo.cross(geo.sub(b, a), geo.sub(c, a)), normals[face[0]]) > 0
            self.faces.append(tuple(base + i for i in (face if seen else face[::-1])))
            self.slots.append(self.materials.index(material))

    def build(self):
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata([common.to_blender(*p) for p in self.points], [], self.faces, shade_flat=False)
        for name in self.materials:
            mesh.materials.append(common.material(name))
        mesh.polygons.foreach_set("material_index", self.slots)
        colour = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        colour.data.foreach_set("color", [c for t in self.tints for c in (*t, 1.0)])
        mesh.color_attributes.active_color = colour
        corners = [i for face in self.faces for i in face]
        mesh.uv_layers.new(name="UVMap").uv.foreach_set("vector", [c for i in corners for c in self.uvs[i]])
        mesh.normals_split_custom_set_from_vertices([common.to_blender(*n) for n in self.normals])
        if mesh.validate():
            raise ValueError(f"{self.name} has broken faces")
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(obj)


def part_name(kind, z):
    return f"{kind}{1 + sum(z < border for border in PARTS_Z)}"


def solid(part, place, a, b, c, chamfer, colour, back=False):
    """A brick, a stone or a bar in the ranges a, b and c of a frame. Its front is at c[1]; the
    side at c[0] is in the masonry and stays open, unless `back` is set."""
    (a0, a1), (b0, b1), (c0, c1) = a, b, c

    def ring(inset, out):
        return [place(s, t, out) for s, t in ((a0 + inset, b0 + inset), (a1 - inset, b0 + inset),
                                              (a1 - inset, b1 - inset), (a0 + inset, b1 - inset))]

    rings = [ring(0, c0), ring(0, c1 - chamfer)] + ([ring(chamfer, c1)] if chamfer else [])
    vertices = [p for r in rings for p in r]
    centre = tuple(sum(p[k] for p in vertices) / len(vertices) for k in range(3))
    top = 4 * (len(rings) - 1)
    faces = [(top, top + 1, top + 2, top + 3)] + ([(0, 1, 2, 3)] if back else [])
    faces += [(4 * r + i, 4 * r + (i + 1) % 4, 4 * r + 4 + (i + 1) % 4, 4 * r + 4 + i)
              for r in range(len(rings) - 1) for i in range(4)]
    # In the wall it is darker, so that its edge stands out.
    colours = [geo.shade(colour, 0.6)] * 4 + [colour] * (len(vertices) - 4)
    add_facing(part, vertices, faces, lambda p: geo.sub(p, centre), colours)


def add_facing(part, vertices, faces, toward, colours, smooth=False):
    """Adds faces, each turned so that it looks to the side that toward(its middle) points to."""
    turned = []
    for face in faces:
        a, b, c = (vertices[i] for i in face[:3])
        n = geo.cross(geo.sub(b, a), geo.sub(c, a))
        middle = tuple(sum(vertices[i][k] for i in face) / len(face) for k in range(3))
        turned.append(face if geo.dot(n, toward(middle)) >= 0 else face[::-1])
    part.add(vertices, turned, colours, smooth)


def rows_of(part, rows, toward, colour, smooth=True):
    """A sheet given as rows of points. colour is one, or a function of the point."""
    width = len(rows[0])
    vertices = [p for row in rows for p in row]
    faces = [(r * width + i, (r + 1) * width + i, (r + 1) * width + i + 1, r * width + i + 1)
             for r in range(len(rows) - 1) for i in range(width - 1)]
    add_facing(part, vertices, faces, toward, [colour(p) if callable(colour) else colour for p in vertices], smooth)


def clump(part, place, a, b, half_a, half_b, thick, colour, rng, spokes=11, ragged=0.35, rings=(0.4, 0.75, 1.0)):
    """A low heap with a ragged edge on a surface: moss, silt, lime. Its edge goes into the ground."""
    seed = rng.uniform(0, 100)
    vertices, colours = [place(a, b, thick)], [colour]
    for radius in rings:
        for k in range(spokes):
            t = 2 * math.pi * k / spokes
            reach = radius * (1 + ragged * (perlin(math.cos(t), math.sin(t), seed, 1.7) + rng.uniform(-0.25, 0.25)))
            uneven = 0.5 * perlin(math.cos(t) * radius, math.sin(t) * radius, seed, 3.0)
            lift = thick * (1 - radius ** 2) + thick * uneven
            vertices.append(place(a + math.cos(t) * half_a * reach, b + math.sin(t) * half_b * reach,
                                  lift if radius < 1 else -0.006))
            colours.append(geo.shade(colour, rng.uniform(0.75, 1.15) * lerp(1.0, 0.7, radius)))
    faces = [(0, 1 + k, 1 + (k + 1) % spokes) for k in range(spokes)]
    faces += [(1 + r * spokes + k, 1 + (r + 1) * spokes + k, 1 + (r + 1) * spokes + (k + 1) % spokes,
               1 + r * spokes + (k + 1) % spokes)
              for r in range(len(rings) - 1) for k in range(spokes)]
    outside = geo.sub(place(a, b, 1.0), place(a, b, 0.0))
    add_facing(part, vertices, faces, lambda p: outside, colours, True)


def tuft(part, place, a, b, reach_a, reach_b, count, colour, rng):
    """Moss: many small cushions close together."""
    for _ in range(count):
        size = rng.uniform(0.012, 0.04)
        clump(part, place, a + rng.gauss(0, reach_a), b + rng.gauss(0, reach_b), size * rng.uniform(0.9, 1.9), size,
              rng.uniform(0.007, 0.02),
              geo.shade(colour, rng.uniform(0.6, 1.1)), rng, 7, 0.4, (1.0,))


def flowstone(part, place, z, top, length, reach, count, colour, rng):
    """Lime that has run down a wall for years: long low tongues that have grown together."""
    for _ in range(count):
        aside = rng.gauss(0, 0.8)
        half = length * rng.uniform(0.25, 0.5) * math.exp(-0.4 * aside * aside)
        clump(part, place, z + aside * reach, top - half - abs(rng.gauss(0, 0.05)), rng.uniform(0.018, 0.05), half,
              rng.uniform(0.006, 0.014), geo.shade(colour, rng.uniform(0.7, 1.1)), rng, 10, 0.45)


# --- Outlines on the brickwork in (z, v) -----------------------------------------------------

def joint_z(z, course):
    """The nearest upright joint of a course. Every other course is shifted by half a brick."""
    shift = BRICK / 2 if course % 2 else 0.0
    return round((z + shift) / BRICK) * BRICK - shift


def toothed(z, v, length, height, rng):
    """The edge of a patch of brickwork, stepped along the joints."""
    lowest, rows = round((v - height / 2) / COURSE), max(round(height / COURSE), 3)
    left, right = [], []
    for i in range(rows):
        course = lowest + i
        reach = length / 2 * (1 - abs((i + 0.5) / rows * 2 - 1) ** 3) + 0.05
        first = joint_z(z - reach + rng.uniform(-0.14, 0.14), course)
        last = max(joint_z(z + reach + rng.uniform(-0.14, 0.14), course), first + BRICK)
        left += [(first, course * COURSE), (first, (course + 1) * COURSE)]
        right += [(last, course * COURSE), (last, (course + 1) * COURSE)]
    loop = left + right[::-1]
    return [q for i, q in enumerate(loop) if math.dist(q, loop[i - 1]) > 1e-6]


def brick_cell(z, v):
    """The brick that covers a place: its ranges along z and v."""
    course = math.floor(v / COURSE)
    shift = BRICK / 2 if course % 2 else 0.0
    column = math.floor((z + shift) / BRICK)
    return (column * BRICK - shift, (column + 1) * BRICK - shift), (course * COURSE, (course + 1) * COURSE)


def arch_loop(side, z, spring, radius, foot=0.0, steps=14):
    """An opening with a round head in the wall, as a polygon in (z, v)."""
    head = [(z + radius * math.cos(math.pi * i / steps), spring + radius * math.sin(math.pi * i / steps))
            for i in range(steps + 1)]
    return [(a, v_at(side, h)) for a, h in [(z + radius, foot)] + head + [(z - radius, foot)]]


def round_loop(side, z, h, radius, steps=20):
    return [(z + radius * math.cos(2 * math.pi * i / steps),
             v_at(side, h + radius * math.sin(2 * math.pi * i / steps)))
            for i in range(steps)]


def box_loop(z0, z1, v0, v1, step=0.2):
    along = geo.spread(z0, z1, max(round((z1 - z0) / step), 1))
    up = geo.spread(v0, v1, max(round((v1 - v0) / step), 1))
    return [(z, v0) for z in along[:-1]] + [(z1, v) for v in up[:-1]] + [(z, v1) for z in along[:0:-1]] + \
        [(z0, v) for v in up[:0:-1]]


def ragged(z, v, length, height, rng, points=84):
    """A cloud-like outline, for what is not laid of bricks."""
    seed = rng.uniform(0, 100)
    result = []
    for i in range(points):
        t = 2 * math.pi * i / points
        x, y = math.cos(t), math.sin(t)
        reach = 1 + sum(size * perlin(x, y, seed, scale) for size, scale in ((0.6, 1.3), (0.4, 3.1), (0.16, 7.3)))
        result.append((z + length / 2 * reach * math.cos(t), v + height / 2 * reach * math.sin(t)))
    return result


def grow(loop, metres):
    """The outline moved out by about so much."""
    middle = np.mean(loop, axis=0)
    result = []
    for q in loop:
        away = np.asarray(q) - middle
        result.append(tuple(middle + away * (1 + metres / max(float(np.hypot(*away)), 0.01))))
    return result


def bounds(loop):
    return min(q[0] for q in loop), max(q[0] for q in loop), min(q[1] for q in loop), max(q[1] for q in loop)


def overlaps(loop, others, gap=0.1):
    z0, z1, v0, v1 = bounds(loop)
    return any(z0 < b + gap and z1 > a - gap and v0 < d + gap and v1 > c - gap for a, b, c, d in map(bounds, others))


def shaft_loop():
    """The opening before the water marks. Its top is level, so it runs up into the vault."""
    (z0, z1), low = SHAFT_Z, TOTAL_V - 0.04
    ends = []
    for z in (z0, z1):
        top = v_at(1, SHAFT_Y[1] - floor_y(z))
        ends.append([(z, v) for v in geo.spread(low, top, 16)])
    head = [(z, v_at(1, SHAFT_Y[1] - floor_y(z))) for z in geo.spread(z0, z1, 8)[1:-1]]
    return ends[0] + head + ends[1][::-1] + [(z, low) for z in geo.spread(z1, z0, 6)[1:-1]]


# --- The parts of the tunnel -----------------------------------------------------------------

class Openings:
    """Everything that is cut into the brickwork, collected before the brickwork is made."""

    def __init__(self):
        rng = random.Random(41)
        self.holes, self.patches = [shaft_loop()], []
        for z, half in GRATINGS:
            self.holes.append(box_loop(z - half, z + half, CROWN_V - half, CROWN_V + half))
        for side, z, h, radius in PIPE_INLETS:
            self.holes.append(round_loop(side, z, h, radius + 0.02, 14))
        self.holes.append(round_loop(*FLAP))
        self.holes.append(arch_loop(*BARRED, foot=0.18))
        self.holes.append(arch_loop(*WALLED_UP, foot=-0.05))
        self.fallen = [toothed(z, v_at(side, up), length, height, rng) for side, z, up, length, height in FALLEN]
        self.holes += self.fallen
        for side, z, up, length, height, material in REPAIRS:
            loop = toothed(z, v_at(side, up), length, height, rng)
            if overlaps(loop, self.holes, 0.03):
                raise ValueError(f"The repair at z {z} runs into an opening")
            self.patches.append((loop, material))
        for loop in self.holes + [q for q, _ in self.patches]:
            z0, z1, *_ = bounds(loop)
            if any(z0 - 0.05 < border < z1 + 0.05 for border in PARTS_Z):
                raise ValueError(f"The opening from z {z0:.2f} to {z1:.2f} runs over the end of a part")
        self.missing, self.proud = [], []
        self._scatter(rng)

    def _scatter(self, rng):
        """Single bricks that are gone, and others that stand out of the wall."""
        taken = [grow(loop, 0.02) for loop in self.holes + [q for q, _ in self.patches]]
        seen = set()
        for count, target in ((95, self.missing), (460, self.proud)):
            for _ in range(count):
                z, v = rng.uniform(END_Z + 0.4, GRATE_Z), rng.uniform(UNDER + 0.05, TOTAL_V - UNDER - 0.05)
                zs, vs = brick_cell(z, v)
                x, h, *_ = profile(v)
                on_the_line = x < 0 and -0.12 < floor_y(z) + h - FLOOD_Y < 0.36
                if (zs, vs) in seen or on_the_line or any(abs(z - rib) < RIB_HALF + 0.3 for rib, _ in RIBS):
                    continue
                loop = [(zs[0], vs[0]), (zs[1], vs[0]), (zs[1], vs[1]), (zs[0], vs[1])]
                on_a_border = any(zs[0] - 0.05 < border < zs[1] + 0.05 for border in PARTS_Z)
                if on_a_border or zs[0] < END_Z + 0.3 or overlaps(loop, taken, 0.03):
                    continue
                seen.add((zs, vs))
                target.append((zs, vs))
                if target is self.missing:
                    taken.append(loop)


def build_shell(openings, sheets):
    """Walls and vault, up to the dark end behind the grate."""
    rng = random.Random(5)
    borders = [CLOSED_Z, *PARTS_Z, END_Z]
    missing = [[(z0 + 0.005, v0 + 0.005), (z1 - 0.005, v0 + 0.005), (z1 - 0.005, v1 - 0.005),
                (z0 + 0.005, v1 - 0.005)]
               for (z0, z1), (v0, v1) in openings.missing]
    lines_v = geo.spread(0.0, TOTAL_V, 40)
    known = {}

    def corner(z, v):
        key = (round(z, 5), round(v, 5))
        if key not in known:
            known[key] = (shell(z, v), shell_normal(z, v), weather(z, v))
        return known[key]

    for z1, z0 in zip(borders, borders[1:]):
        def own(loop):
            return z0 < np.mean(loop, axis=0)[0] < z1

        holes = [q for q in openings.holes + missing if own(q)]
        patches = [(q, material) for q, material in openings.patches if own(q)]
        lines_z = geo.spread(z0, z1, round((z1 - z0) / 0.215))
        outline = [(z0, v) for v in lines_v] + [(z, TOTAL_V) for z in lines_z[1:]] + \
                  [(z1, v) for v in lines_v[::-1][1:]] + [(z, 0.0) for z in lines_z[::-1][1:-1]]
        points = [(z + rng.uniform(-0.03, 0.03), v + rng.uniform(-0.03, 0.03)) for z in lines_z[1:-1]
                  for v in lines_v[1:-1]]
        points += tide_points(z0 + 0.1, z1 - 0.1)
        for side, z, top, width, length, _ in STREAKS:
            if z0 + width < z < z1 - width:
                points += [(z + width * t, v_at(side, h)) for t in (-0.8, -0.5, -0.25, 0, 0.25, 0.5, 0.8)
                           for h in geo.spread(max(top - length, 0.05), top, max(round(length / 0.12), 1))]
        areas = [(outline, holes + [q for q, _ in patches], None)] + [(q, [], material) for q, material in patches]
        for area, cut, material in areas:
            chosen = points
            if material is not None:
                chosen = [q for q in points if inside(area, *q) and min(math.dist(q, r) for r in area) > 0.05]
            flat, triangles = triangulate(area, cut, chosen)
            groups = {}
            for triangle in triangles:
                middle = sum(flat[i][0] for i in triangle) / 3
                burnt = BURNT_Z[0] < middle < BURNT_Z[1]
                groups.setdefault(material or ("zone_1_brick_dark" if burnt else "brick_arch"), []).append(triangle)
            for name, members in groups.items():
                used = sorted({i for triangle in members for i in triangle})
                index = {i: k for k, i in enumerate(used)}
                found = [corner(*flat[i]) for i in used]
                sheets((z0 + z1) / 2).add([f[0] for f in found], [f[1] for f in found], [f[2] for f in found],
                                          [flat[i] for i in used], [tuple(index[i] for i in t) for t in members],
                                          name)


def tide_points(z0, z1):
    """Closer points along the line of the floods, so that its edge is drawn sharply."""
    result = []
    for z in geo.spread(z0, z1, round((z1 - z0) / 0.16)):
        h = FLOOD_Y - floor_y(z)
        if 0.02 < h < HEIGHT - 0.1:
            result += [(z, v_at(side, h + d)) for side in (-1, 1) for d in (-0.08, -0.03, 0.01, 0.05) if h + d > 0.0]
    return result


def build_holes_of_bricks(openings, batch, sheets):
    """Behind the missing bricks and where the face has fallen out, and the bricks that stand out."""
    rng = random.Random(6)
    for (z0, z1), (v0, v1) in openings.missing:
        depth = rng.uniform(0.09, 0.12)
        part = batch.part(part_name("Masonry", z0), "brick_wall")
        ring = [(z0 + 0.005, v0 + 0.005), (z1 - 0.005, v0 + 0.005), (z1 - 0.005, v1 - 0.005),
                (z0 + 0.005, v1 - 0.005)]
        front, back = [shell(*q) for q in ring], [shell(*q, -depth) for q in ring]
        centre = shell((z0 + z1) / 2, (v0 + v1) / 2, -depth * 0.4)
        colour = near_wall(z0, v0, rng)
        add_facing(part, front + back, [(i, (i + 1) % 4, 4 + (i + 1) % 4, 4 + i) for i in range(4)] + [(4, 5, 6, 7)],
                   lambda p, c=centre: geo.sub(c, p), [geo.shade(colour, 0.5)] * 4 + [geo.shade(colour, 0.08)] * 4)
    for (z0, z1), (v0, v1) in openings.proud:
        gap = rng.uniform(0.004, 0.009)
        solid(batch.part(part_name("Masonry", z0), "brick_wall"), shell, (z0 + gap, z1 - gap),
              (v0 + gap, v1 - gap * 0.7),
              (-0.012, rng.uniform(0.006, 0.02)), worn_edge(v0, 0.005), near_wall(z0, v0, rng, 0.2))
    for loop in openings.fallen:
        z = np.mean(loop, axis=0)[0]
        fallen_face(loop, batch.part(part_name("Masonry", z), "brick_wall"), sheets(z), rng)


def worn_edge(v, chamfer):
    """Bricks high in the vault get no bevel: nobody sees it from below."""
    return chamfer if profile(v)[1] < 2.2 else 0.0


def fallen_face(loop, part, sheet, rng):
    """The rough bricks behind the face of the wall."""
    middle = np.mean(loop, axis=0)
    centre = shell(*middle, -FALLEN_DEPTH / 2)
    for q, r in zip(loop, loop[1:] + loop[:1]):
        wall_points = [shell(*q), shell(*r), shell(*r, -FALLEN_DEPTH - 0.02), shell(*q, -FALLEN_DEPTH - 0.02)]
        colour = near_wall(*q, rng)
        add_facing(part, wall_points, [(0, 1, 2, 3)], lambda p: geo.sub(centre, p),
                   [geo.shade(colour, 0.75)] * 2 + [geo.shade(colour, 0.35)] * 2)
    z0, z1, v0, v1 = bounds(loop)
    points = [(z, v) for z in np.arange(z0, z1, 0.13).tolist() for v in np.arange(v0, v1, 0.11).tolist()
              if inside(loop, z, v) and min(math.dist(q, (z, v)) for q in loop) > 0.04]
    flat, triangles = triangulate(loop, [], points)
    places = [shell(z, v, -FALLEN_DEPTH + 0.03 * perlin(0, z, v, 4.3)) for z, v in flat]
    sheet.add(places, [shell_normal(z, v) for z, v in flat],
              [weather(z, v) * (0.5 + 0.25 * perlin(z, v, 3, 5.0)) for z, v in flat], flat, triangles, "brick_arch")
    # A few bricks of the second layer still hold their neighbours.
    for _ in range(max(int((z1 - z0) * (v1 - v0) * 18), 3)):
        (a0, a1), (b0, b1) = brick_cell(rng.uniform(z0, z1), rng.uniform(v0, v1))
        if all(inside(loop, a, b) for a in (a0 + 0.02, a1 - 0.02) for b in (b0 + 0.02, b1 - 0.02)):
            solid(part, shell, (a0 + 0.008, a1 - 0.008), (b0 + 0.008, b1 - 0.008),
                  (-FALLEN_DEPTH - 0.03, -FALLEN_DEPTH + rng.uniform(0.02, 0.06)), 0.007,
                  geo.shade(near_wall(a0, b0, rng, 0.25), 0.6))


def rib_out(h):
    """How far the arches stand out: little where people pass, more in the vault."""
    return RIB_OUT + 0.035 * smoothstep(1.9, 2.4, h)


def build_ribs(batch):
    rng = random.Random(8)
    for z, material in RIBS:
        part = batch.part(part_name("Masonry", z), material)
        lengths = [0.0]
        while lengths[-1] < TOTAL_V:
            lengths.append(lengths[-1] + (COURSE if material == "brick_wall" else rng.uniform(0.26, 0.46)))
        half = RIB_HALF if material == "brick_wall" else RIB_HALF - 0.02
        for number, (v0, v1) in enumerate(zip(lengths, lengths[1:])):
            v1 = min(v1, TOTAL_V)
            out = rib_out(profile((v0 + v1) / 2)[1])
            joint = 0.004 if material == "brick_wall" else 0.006
            cuts = [-half, half]
            if material == "brick_wall":
                # A long and a short brick by turns.
                cuts = [-half, half / 3, half] if number % 2 else [-half, -half / 3, half]
            for a, b in zip(cuts, cuts[1:]):
                gone = rng.random() < 0.02 and material == "brick_wall"
                jut = -0.03 if gone else rng.uniform(-0.007, 0.005)
                worn = (worn_edge(v0, rng.uniform(0.006, 0.012)) if material == "brick_wall" else
                        rng.uniform(0.012, 0.022))
                solid(part, shell, (z + a + joint, z + b - joint), (v0 + joint, v1 - joint),
                      (-0.04, max(out + jut, -0.03)),
                      worn, geo.shade(near_wall(z + half + 0.45, v0, rng, 0.16),
                                      1.0 if material == "brick_wall" else 0.72))


def ring_of_bricks(part, side, z, h, radius, height, start, sweep, rng, proud=0.02, level=0.9):
    """Bricks on edge around an opening in a wall."""
    count = round(sweep * radius / COURSE)
    frame, reach = wall(side), radius + height / 2

    def place(s, r, out):
        return frame(z + r * math.cos(s / reach), h + r * math.sin(s / reach), out)

    for i in range(count):
        a, b = start + sweep * i / count, start + sweep * (i + 1) / count
        middle = (a + b) / 2
        colour = near_wall(z + reach * math.cos(middle), v_at(side, max(h + reach * math.sin(middle), 0.02)), rng,
                           0.2)
        solid(part, place, (a * reach + 0.004, b * reach - 0.004),
              (radius - 0.01, radius + height + rng.uniform(-0.01, 0.01)),
              (-0.06, proud + rng.uniform(-0.007, 0.007)), 0.007, geo.shade(colour, level))


def reveal(part, side, loop, depth, colour):
    """The sides of an opening, back into the wall."""
    centre = tuple(np.mean([shell(*q, -depth / 2) for q in loop], axis=0))
    closed = loop + loop[:1]
    rows = [[shell(*q, -depth * t) for q in closed] for t in (0.0, 0.35, 1.0)]
    width = len(closed)
    vertices = [p for row in rows for p in row]
    colours = [geo.shade(colour, k) for k in (0.85, 0.5, 0.15) for _ in closed]
    faces = [(r * width + i, r * width + i + 1, (r + 1) * width + i + 1, (r + 1) * width + i)
             for r in range(2) for i in range(width - 1)]
    add_facing(part, vertices, faces, lambda p: geo.sub((centre[0], centre[1], centre[2]), (centre[0], p[1], p[2])),
               colours, True)


def dark_end(batch, loop, depth, toward=None):
    z = np.mean(loop, axis=0)[0]
    centre = shell(*np.mean(loop, axis=0), 1.0)
    add_facing(batch.part(part_name("Masonry", z), "darkness"), [shell(*q, -depth) for q in loop],
               [tuple(range(len(loop)))], lambda p: geo.sub(toward or centre, p), geo.WHITE)


def build_inlets(batch, sheets, openings):
    """Pipes, the inlet with a flap, the barred one, the walled-up side passage and the hatch."""
    rng = random.Random(12)
    for side, z, h, radius in PIPE_INLETS:
        frame, name = wall(side), part_name("Masonry", z)
        inner = radius - 0.018
        rows = [[frame(z + r * math.cos(t), h + r * math.sin(t), out) for t in np.linspace(0, 2 * math.pi, 17)]
                for r, out in ((radius + 0.03, -0.02), (radius + 0.03, 0.02), (radius, 0.045), (inner, 0.045),
                               (inner, -0.4))]
        middle = frame(z, h, 0.0)
        for i, (low, high) in enumerate(zip(rows, rows[1:])):
            inwards = i == 3
            rows_of(batch.part(name, "rust"), [low, high],
                    (lambda p, m=middle: geo.sub(m, (m[0], p[1], p[2]))) if inwards else
                    (lambda p, m=middle, s=side: geo.add(geo.sub(p, m), (-s * 0.2, 0, 0))),
                    geo.shade(geo.WHITE, 0.35 if inwards else 0.85))
        dark_end(batch, round_loop(side, z, h, inner + 0.01, 14), 0.38)
        if h - radius > 0.4:
            flowstone(batch.part(name, "zone_1_calcite"), frame, z, h - radius - 0.01, 0.5, 0.04, 4,
                      (0.5, 0.46, 0.38), rng)
        tuft(batch.part(name, "moss"), frame, z, max(h - radius - 0.2, 0.05), 0.05, 0.08, 16, (0.5, 0.55, 0.42), rng)

    side, z, h, radius = FLAP
    frame, name = wall(side), part_name("Masonry", z)
    loop = round_loop(*FLAP)
    reveal(batch.part(name, "brick_wall"), side, loop, 0.5, (0.8, 0.8, 0.8))
    dark_end(batch, loop, 0.48)
    ring_of_bricks(batch.part(name, "brick_wall"), side, z, h, radius, 0.2, 0.0, 2 * math.pi, rng)
    build_flap(batch.part(name, "rust"), batch.part(name, "iron"), frame, z, h, radius)

    side, z, h, radius = BARRED
    frame, name = wall(side), part_name("Masonry", z)
    loop = arch_loop(*BARRED, foot=0.18)
    reveal(batch.part(name, "brick_wall"), side, loop, 0.7, (0.8, 0.8, 0.8))
    dark_end(batch, loop, 0.68)
    ring_of_bricks(batch.part(name, "brick_wall"), side, z, h, radius, 0.2, 0.0, math.pi, rng)
    solid(batch.part(name, "stone"), frame, (z - radius - 0.12, z + radius + 0.12), (0.03, 0.19), (-0.3, 0.035),
          0.014,
          on_part((0.6, 0.58, 0.52)))
    for i in range(1, 6):
        a = z - radius + 2 * radius * i / 6
        top = h + math.sqrt(radius ** 2 - (a - z) ** 2)
        geo.tube(batch.part(name, "rust"),
                 [frame(a, 0.17, -0.06), frame(a + rng.uniform(-0.01, 0.01), 0.7, -0.055),
                  frame(a, top + 0.02, -0.06)],
                 0.013, 6, (0.8, 0.8, 0.8), caps=False)
    for b in (0.42, h):
        geo.tube(batch.part(name, "rust"), [frame(z - radius - 0.02, b, -0.04), frame(z + radius + 0.02, b, -0.04)],
                 0.011, 6, (0.75, 0.75, 0.75), caps=False)

    side, z, h, radius = WALLED_UP
    frame, name = wall(side), part_name("Masonry", z)
    loop = arch_loop(*WALLED_UP, foot=-0.05)
    reveal(batch.part(name, "brick_wall"), side, loop, 0.075, (0.8, 0.8, 0.8))
    ring_of_bricks(batch.part(name, "brick_wall"), side, z, h, radius, 0.24, 0.0, math.pi, rng, proud=0.025)
    z0, z1, v0, v1 = bounds(loop)
    points = [(a, b) for a in np.arange(z0, z1, 0.16).tolist() for b in np.arange(v0, v1, 0.16).tolist()
              if inside(loop, a, b) and min(math.dist(q, (a, b)) for q in loop) > 0.06]
    flat, triangles = triangulate(loop, [], points)
    # Other courses than the wall around it: it was filled later.
    sheets(z).add([shell(a, b, -0.05 + 0.022 * perlin(a, b, 4, 1.9)) for a, b in flat],
                  [shell_normal(a, b) for a, b in flat],
                  [weather(a, b) * (0.8 + 0.2 * perlin(a, b, 9, 1.4)) for a, b in flat],
                  [(a + 0.09, b * 1.04 + 0.031) for a, b in flat], triangles, "zone_1_brick_repair")

    side, z, h, half = HATCH
    frame, name = wall(side), part_name("Masonry", z)
    dull = (0.75, 0.75, 0.75)
    solid(batch.part(name, "iron_painted"), frame, (z - half, z + half), (h - half, h + half), (-0.02, 0.022), 0.006,
          dull)
    for a, b in (((z - half - 0.05, z + half + 0.05), (h + half, h + half + 0.05)),
                 ((z - half - 0.05, z + half + 0.05), (h - half - 0.05, h - half)),
                 ((z - half - 0.05, z - half), (h - half, h + half)),
                 ((z + half, z + half + 0.05), (h - half, h + half))):
        solid(batch.part(name, "rust"), frame, a, b, (-0.02, 0.034), 0.005, dull)
    for b in (h - 0.2, h + 0.2):
        solid(batch.part(name, "rust"), frame, (z - half - 0.03, z + half * 0.55), (b - 0.022, b + 0.022),
              (0.0, 0.032), 0.004, dull)
        geo.tube(batch.part(name, "rust"),
                 [frame(z - half - 0.01, b - 0.05, 0.036), frame(z - half - 0.01, b + 0.05, 0.036)], 0.013, 7, dull)
    solid(batch.part(name, "rust"), frame, (z + half * 0.6, z + half + 0.03), (h - 0.03, h + 0.03), (0.0, 0.044),
          0.006, dull)


def build_flap(rust, iron, frame, z, h, radius):
    """A round iron flap on two hinges. It has rusted fast a little open."""
    lean = math.radians(1.5)
    top = h + radius + 0.05

    def leaf(a, r, out):
        x, y = r * math.cos(a), r * math.sin(a)
        down = top - h - y
        return frame(z + x, top - down * math.cos(lean), 0.012 + down * math.sin(lean) + out)

    turns = [2 * math.pi * i / 28 for i in range(28)]
    reach = radius + 0.035
    ahead = geo.sub(frame(z, h, 1.0), frame(z, h, 0.0))
    dull = (0.72, 0.72, 0.72)
    # A disc with a raised rim and a boss, from the middle outwards.
    rings = [(0.03, 0.028), (0.07, 0.024), (0.09, 0.008), (reach - 0.05, 0.004), (reach - 0.04, 0.014),
             (reach - 0.005, 0.014), (reach, 0.0), (reach, -0.012)]
    vertices = [leaf(a, r, out) for r, out in rings for a in turns]
    n = len(turns)
    middle = leaf(0, 0, -0.05)
    faces = [(r * n + i, r * n + (i + 1) % n, (r + 1) * n + (i + 1) % n, (r + 1) * n + i)
             for r in range(len(rings) - 1) for i in range(n)]
    faces.append(tuple(range(n)))
    add_facing(rust, vertices, faces, lambda p: geo.add(ahead, geo.mul(geo.sub(p, middle), 0.4)),
               [geo.shade(dull, 0.75 + 0.5 * perlin(*p, 3.0)) for p in vertices])
    for a in (-0.15, 0.15):
        solid(iron, frame, (z + a - 0.028, z + a + 0.028), (top - 0.17, top + 0.1), (-0.02, 0.034), 0.004, dull)
        geo.tube(rust, [frame(z + a - 0.045, top, 0.036), frame(z + a + 0.045, top, 0.036)], 0.014, 8, dull)


def build_gratings(batch, sheets):
    """Shafts up to the gratings of the street, with what is left of the daylight."""
    rng = random.Random(14)
    for number, (z, half) in enumerate(GRATINGS):
        name, top = part_name("Masonry", z), floor_y(z) + HEIGHT + GRATING_RISE
        build_street_shaft(sheets(z), z, half, top)
        for i in range(4):
            # A frame of bricks on edge around the hole.
            for k in range(round(2 * half / COURSE)):
                a = -half + (k + 0.5) * COURSE + 0.01
                za, zb, va, vb = ((a - 0.034, a + 0.034, half, half + 0.12),
                                  (a - 0.034, a + 0.034, -half - 0.12, -half),
                                  (half, half + 0.12, a - 0.034, a + 0.034),
                                  (-half - 0.12, -half, a - 0.034, a + 0.034))[i]
                solid(batch.part(name, "brick_wall"), shell, (z + za, z + zb), (CROWN_V + va, CROWN_V + vb),
                      (-0.05, 0.018 + rng.uniform(-0.009, 0.009)), 0.006,
                      geo.shade(near_wall(z + za, CROWN_V + va, rng, 0.3), 0.8))
        build_grating(batch, name, z, half, top, rng)
        build_street(batch, f"Sky{number + 1}", z, half, top, rng)


def build_street_shaft(sheet, z, half, top):
    """The four sides of the shaft. They are pale at the top, where the rain and the light come in,
    and dark below."""
    crown = floor_y(z) + HEIGHT
    corners = [(-half, -half), (half, -half), (half, half), (-half, half)]
    # The bricks begin where the shader has no gap between two runs of water, 3.7 m from each other.
    for side, (q, r) in enumerate(zip(corners, corners[1:] + corners[:1])):
        inwards = geo.norm((float(-(q[0] + r[0])), 0.0, float(-(q[1] + r[1]))))
        points, tints, uvs = [], [], []
        for t in geo.spread(0.0, 1.0, 9):
            x, away = lerp(q[0], r[0], t), lerp(q[1], r[1], t)
            low = shell(z + away, CROWN_V + x)[1]
            for y in geo.spread(low, top, 13):
                into = 0.06 * t * (1 - t) * perlin(x * 2, y, away * 2 + side, 2.0) * smoothstep(crown, crown + 0.2, y)
                points.append((x + inwards[0] * into, y, z + away + inwards[2] * into))
                up = smoothstep(crown, top, y)
                tint = np.array([0.52, 0.51, 0.49]) * lerp(0.7, 1.55, up)
                tint = tint * (0.9 + 0.35 * perlin(x * 3, y, away * 3, 1.2))
                # Water runs down from the grating, and leaves soot where it runs.
                run = smoothstep(-0.35, 0.4, perlin(t * 2.6 + side * 7, y * 0.35, z, 1.0))
                tint = tint * (1 - run * np.array([0.5, 0.52, 0.55]) * lerp(0.5, 1.0, up))
                tints.append(np.clip(tint, 0.03, 1.0))
                uvs.append((side * 3.7 + 0.2 + t * 2 * half, y - crown))
        lines = 14
        faces = [(a * lines + b, a * lines + b + 1, (a + 1) * lines + b + 1, (a + 1) * lines + b) for a in range(9)
                 for b in range(lines - 1)]
        sheet.add(points, [inwards] * len(points), tints, uvs, faces, "brick_arch")


def build_grating(batch, name, z, half, top, rng):
    """Four kerb stones, an iron frame, flat bars on edge, and splinters that lie on them."""
    stone, iron, rust = (batch.part(name, k) for k in ("stone", "iron", "rust"))
    below = lambda p: (0.0, -1.0, 0.0)
    for turn in range(4):
        c, s = ((1, 0), (0, 1), (-1, 0), (0, -1))[turn]

        def place(a, b, out, c=c, s=s):
            return a * c - (half - out) * s, b, z + a * s + (half - out) * c

        middle = rng.uniform(-0.1, 0.1)
        for a0, a1 in ((-half - 0.02, middle), (middle, half + 0.02)):
            solid(stone, place, (a0 + 0.003, a1 - 0.003), (top - 0.17 + rng.uniform(-0.01, 0.01), top - 0.03),
                  (-0.03, 0.035 + rng.uniform(-0.006, 0.006)),
                  0.014, on_part((0.44, 0.43, 0.41)))
        solid(iron, place, (-half, half), (top - 0.03, top + 0.03), (-0.02, 0.05), 0.004, (0.55, 0.6, 0.62))
    inner, dull = half - 0.05, (0.5, 0.52, 0.54)
    bars = round(2 * inner / 0.075)
    broken = bars // 2 + 1
    for i in range(1, bars):
        x = -inner + 2 * inner * i / bars
        reach = [(z - inner, z + inner)]
        if i == broken:
            # One bar has rusted through; its end hangs down a little.
            reach = [(z - inner, z - 0.4 * inner)]
            geo.beam(rust, (x, top, z + inner), (x + 0.02, top - 0.09, z + 0.1 * inner), 0.014, 0.04,
                     geo.shade(dull, 0.8))
        for z0, z1 in reach:
            part = rust if rng.random() < 0.3 else iron
            geo.beam(part, (x, top, z0), (x + rng.uniform(-0.004, 0.004), top, z1), 0.014, 0.045,
                     geo.shade(dull, rng.uniform(0.7, 1.1)), ends=i == broken)
    for a in (-0.36 * inner, 0.36 * inner):
        geo.tube(rust, [(-inner, top - 0.012, z + a), (inner, top - 0.012, z + a)], 0.011, 6, geo.shade(dull, 0.9),
                 caps=False)
    for _ in range(round(60 * half)):
        # Splinters of plaster and slate lie on the bars, most of them along the frame. The light comes
        # from behind them.
        a, b = (rng.choice((-1, 1)) * inner * (1 - 0.8 * rng.random() ** 2),
                rng.uniform(-inner, inner))[::rng.choice((-1, 1))]
        size, turn, y = rng.uniform(0.025, 0.06), rng.uniform(0, 6.3), top + 0.024 + rng.uniform(0, 0.01)
        corners = sorted(rng.uniform(0, 2 * math.pi) for _ in range(rng.randint(4, 6)))
        rim = [(a + size * math.cos(t + turn), y, z + b + 0.7 * size * math.sin(t + turn)) for t in corners]
        add_facing(batch.part(name, "zone_1_daylight"), rim, [tuple(range(len(rim)))], below,
                   on_part(np.array([0.07, 0.066, 0.062]) * rng.uniform(0.5, 1.6)))


def build_street(batch, name, z, half, top, rng):
    """What is seen of the city through the bars: a dull sky, over the first grating the front of a
    house that has burnt out, over the second only bare stones. Nothing lives there. The way of
    the light ends here: it is drawn without any shading."""
    part, below = batch.part(name, "zone_1_daylight"), lambda p: (0.0, -1.0, 0.0)
    high = top + SKY_M
    reach = half + SKY_M * 2 * half / GRATING_RISE + 0.2
    rows = [[(x, high, z + a) for x in geo.spread(-reach, reach, 10)] for a in geo.spread(-reach, reach, 10)]
    rows_of(part, rows, below,
            lambda p: on_part(np.array([0.5, 0.49, 0.47])
                              * (1 + 0.55 * perlin(p[0], 0, p[2], 0.2) + 0.25 * perlin(p[0], 5, p[2], 0.55))))
    if z == GRATINGS[0][0]:
        build_ruin(part, half + 2.2, z, top, half, rng)
    else:
        build_stones(part, z, half, top, rng)


def build_ruin(part, x, z, top, half, rng):
    """The front of a house across the pavement, as whoever looks up through the bars sees it: the sky
    in the windows, no roof, a ragged edge, soot over each window, and what is left of the balconies."""
    cell, thick, storey, pitch, window = 0.35, 0.2, 3.5, 2.1, 1.05
    reach = half + 0.3 + 0.6 * SKY_M
    columns, seed = round(2 * reach / cell), 23.0
    # A window stands before the grating, so that the sky is seen in it.
    first = z - pitch * math.ceil(reach / pitch) - 0.5 * window

    def edge(a):
        """How high the wall still stands at a place along the street: on one side to the last floor,
        on the other it has come down in steps."""
        fallen = 8.5 * smoothstep(-0.5, 2.6, a - z) + 2.5 * smoothstep(-2.2, -4.5, a - z)
        return SKY_M - 1.6 - fallen + 1.2 * perlin(a, seed, 7, 0.8) + 0.7 * perlin(a, seed, 3, 1.9)

    def stands(column, row):
        a, up = z - reach + (column + 0.5) * cell, (row + 0.5) * cell
        along, high = (a - first) % pitch, up % storey
        return 0 <= column < columns and 0 <= row and up < edge(a) and not (along < window and 0.7 < high < 2.8)

    def colour(a, up, k=1.0):
        # Soot over the window below, and plaster where it has not fallen off.
        along, high = (a - first) % pitch - 0.5 * window, up % storey
        soot = smoothstep(1.0, 0.4, abs(along)) * (smoothstep(2.4, 2.9, high) + smoothstep(0.9, 0.0, high))
        plaster = smoothstep(-0.05, 0.08, perlin(a, up, seed, 0.6))
        tint = np.array([0.24, 0.19, 0.165]) * (1 - plaster) + np.array([0.42, 0.42, 0.39]) * plaster
        return on_part(tint * (1 + 0.4 * perlin(a, up, seed + 9, 1.6)) * (1 - 0.8 * min(soot, 1.0)) * k)

    for column in range(columns):
        for row in range(round(SKY_M / cell)):
            a0, b0 = z - reach + column * cell, top + row * cell
            # What no eye below the bars can see is left out.
            hidden = b0 - top < 1.6 or abs(a0 + cell / 2 - z) > half + 0.3 + 0.6 * (b0 - top)
            if hidden or not stands(column, row):
                continue
            face = [(x, b0, a0), (x, b0, a0 + cell), (x, b0 + cell, a0 + cell), (x, b0 + cell, a0)]
            add_facing(part, face, [(0, 1, 2, 3)], lambda p: (-1.0, 0.0, 0.0),
                       [colour(p[2], p[1] - top) for p in face], True)
            for other, (p, q), out in (((column, row - 1), (0, 1), (0.0, -1.0, 0.0)),
                                       ((column - 1, row), (0, 3), (0.0, 0.0, -1.0)),
                                       ((column + 1, row), (1, 2), (0.0, 0.0, 1.0))):
                # The thickness of the wall is seen from below and in the windows.
                if not stands(*other):
                    ring = [face[p], face[q]] + [(x + thick, c[1], c[2]) for c in (face[q], face[p])]
                    add_facing(part, ring, [(0, 1, 2, 3)], lambda _, out=out: out,
                               colour(face[p][2], face[p][1] - top, 0.45 if out[1] else 0.7))
    # Two iron girders of each balcony; the slab has broken away, or hangs from them.
    iron = on_part((0.05, 0.045, 0.042))
    for level in range(1, 4):
        for number in range(math.ceil(2 * reach / pitch)):
            a, y = first + pitch * number + 0.5 * window, top + level * storey + 0.35
            if (number + level) % 2 or abs(a - z) > half + 0.6 * (y - top) or y > top + edge(a) - 0.3:
                continue
            for side in (-0.5, 0.5):
                out, down = rng.uniform(0.7, 1.15), rng.choice((0.0, 0.05, 0.4))
                geo.beam(part, (x + 0.05, y, a + side), (x - out, y - down, a + side + rng.uniform(-0.15, 0.15)),
                         0.09, 0.14, iron)
            if rng.random() < 0.5:
                geo.beam(part, (x - 0.02, y + 0.08, a - 0.2), (x - 0.75, y - 0.1, a - 0.35), 0.75, 0.09,
                         on_part((0.16, 0.155, 0.15)))
    # The torn wire of the tram hangs from the wall across the street.
    points = [(x - 5.0 * t, top + 7.4 - 3.4 * math.sin(0.62 * math.pi * t) - 1.4 * t * t, z - 2.2 + 3.2 * t)
              for t in geo.spread(0.0, 1.0, 14)]
    geo.tube(part, points, 0.02, 4, iron, caps=False)


def build_stones(part, z, half, top, rng):
    """Bare stones lie heaped around the grating, and some of them on its bars."""

    def stone(middle, size):
        turn, flat = rng.uniform(0, 2 * math.pi), rng.uniform(0.55, 0.8)
        tone, sides = rng.uniform(0.75, 1.2), 7
        rings = [[(0.0, -flat, 0.0)]]
        for level, wide in ((-0.55, 0.8), (0.1, 1.0), (0.65, 0.65)):
            rings.append([(wide * math.cos(turn + 2 * math.pi * k / sides) * rng.uniform(0.8, 1.15),
                           flat * level + rng.uniform(-0.1, 0.1),
                           0.8 * wide * math.sin(turn + 2 * math.pi * k / sides) * rng.uniform(0.8, 1.15))
                          for k in range(sides)])
        for low, high in zip(rings, rings[1:]):
            for k in range(sides):
                m = (k + 1) % sides
                corners = [low[0], high[k], high[m]] if len(low) == 1 else [low[k], low[m], high[m], high[k]]
                normal = geo.norm(geo.cross(geo.sub(corners[1], corners[0]), geo.sub(corners[2], corners[0])))
                centre = tuple(sum(c[i] for c in corners) / len(corners) for i in range(3))
                if geo.dot(normal, centre) < 0:
                    normal = geo.mul(normal, -1.0)
                # The sky lights them from above; what looks down to the bars is dark.
                light = 0.05 + 0.2 * smoothstep(-0.75, 0.7, normal[1]) + 0.045 * normal[0]
                add_facing(part, [geo.add(middle, geo.mul(c, size)) for c in corners], [tuple(range(len(corners)))],
                           lambda _, normal=normal: normal,
                           on_part(np.array([1.0, 0.97, 0.92]) * max(light, 0.025) * tone))

    for x, a, size in ((-0.13, 0.12, 0.085), (0.17, 0.16, 0.06), (0.03, 0.2, 0.05), (-0.19, -0.05, 0.05),
                       (0.15, -0.19, 0.07)):
        stone((x, top + 0.02 + 0.7 * size, z + a), size)
    for number in range(26):
        # The heap is higher the farther it is from the opening, so that it frames the sky.
        turn, out = 2 * math.pi * (number + rng.uniform(0.0, 0.9)) / 26, rng.uniform(0.0, 1.0)
        size = rng.uniform(0.13, 0.26) * (1 + 0.7 * out)
        away = half + 0.8 * size + 0.55 * out
        stone((away * math.cos(turn), top + 0.12 + 0.95 * out + rng.uniform(0.0, 0.15), z + away * math.sin(turn)), size)


def build_timber(batch):
    """Two beams with wedges and boards on them hold up a sagging crown."""
    rng = random.Random(17)
    name = part_name("Things", TIMBER_Z[1])
    beam_h, thick = 2.52, 0.17
    for z in TIMBER_Z:
        y, reach = floor_y(z) + beam_h, 1.66
        geo.beam(batch.part(name, "wood_dark"), (-reach, y + 0.01, z), (reach, y - 0.012, z + 0.03), 0.15, thick,
                 (0.75, 0.72, 0.68), 0.012, ends=False)
        for side in (-1, 1):
            geo.beam(batch.part(name, "wood"), (side * 1.42, y + thick / 2 + 0.02, z + 0.02),
                     (side * 1.24, y + thick / 2 + 0.035, z + 0.01), 0.09, 0.04, (0.7, 0.68, 0.62))
            geo.tube(batch.part(name, "rust"),
                     [(side * 1.1, y - thick / 2 - 0.012, z), (side * 1.1, y - thick / 2 + 0.03, z)], 0.014, 6,
                     (0.7, 0.7, 0.7))
    low, high = TIMBER_Z[0] - 0.35, TIMBER_Z[1] + 0.3
    for i, x in enumerate((-1.02, -0.74, -0.47, 0.06, 0.36, 0.64, 0.98)):
        a, b = low + rng.uniform(-0.2, 0.25), high + rng.uniform(-0.3, 0.2)
        lift = beam_h + thick / 2 + 0.02
        geo.beam(batch.part(name, "wood" if i % 3 else "wood_dark"),
                 (x + rng.uniform(-0.02, 0.02), floor_y(a) + lift, a),
                 (x + rng.uniform(-0.03, 0.03), floor_y(b) + lift, b),
                 rng.uniform(0.17, 0.23), 0.028, geo.shade((0.8, 0.77, 0.7), rng.uniform(0.6, 1.0)))
    for x, z in ((-0.72, 82.3), (-0.4, 82.9), (0.4, 82.2), (0.62, 82.75), (0.05, 83.0)):
        loose_brick(batch, x, floor_y(z) + beam_h + thick / 2 + 0.065, z, rng)


def build_rungs(batch):
    """Rungs up one wall to a shaft that was closed long ago. Most are gone."""
    rng = random.Random(19)
    name, frame = part_name("Things", RUNGS_Z), wall(-1)
    iron, dull = batch.part(name, "rust"), (1.0, 1.0, 1.0)
    for h, state in ((0.55, "stubs"), (0.87, "gone"), (1.19, "stubs"), (1.51, "flat"), (1.86, "bent"),
                     (2.18, "whole"), (2.47, "whole")):
        ends = [RUNGS_Z - 0.2, RUNGS_Z + 0.2]
        if state in ("stubs", "gone"):
            for z in ends:
                if state == "stubs" or z > RUNGS_Z:
                    geo.tube(iron, [frame(z, h, -0.02), frame(z, h, rng.uniform(0.02, 0.045))], 0.016, 7, dull)
            continue
        # Low rungs are beaten flat to the wall, so that nobody walks into them.
        out = {"flat": 0.035, "bent": 0.05, "whole": 0.12}[state]
        sag = {"flat": -0.06, "bent": -0.05, "whole": 0.0}[state]
        geo.tube(iron, [frame(ends[0], h, -0.02), frame(ends[0], h + sag * 0.5, out * 0.8),
                        frame(ends[0] + 0.03, h + sag, out),
                        frame(ends[1] - 0.03, h + sag * 0.3, out), frame(ends[1], h, out * 0.8),
                        frame(ends[1], h, -0.02)], 0.017, 7, dull, caps=False)


def build_pipe(batch):
    """An old water main along one wall, and a dead cable along the other."""
    frame = wall(1)
    h, out, radius = 2.1, 0.1, 0.05
    # Darker than the other iron: it sweats all the year.
    first, last = GRATE_Z + 3.0, 69.9

    def at(z):
        return frame(z, h + 0.012 * math.sin(z * 0.9), out)

    dull = (0.6, 0.62, 0.64)
    stops = [first, *PARTS_Z[:2], last]
    for start, stop in zip(stops, stops[1:]):
        name = part_name("Things", (start + stop) / 2)
        points = [at(z) for z in geo.spread(start, stop, round((start - stop) / 0.8))]
        if stop == last:
            points += [frame(last - 0.07, h, 0.06), frame(last - 0.09, h, -0.05)]
        geo.tube(batch.part(name, "rust"), points, radius, 10,
                 [geo.shade(dull, 0.8 + 0.35 * perlin(*p, 1.2)) for p in points for _ in range(10)], caps=False)
    for i, z in enumerate(np.arange(last + 1.6, first, 2.9).tolist()):
        name = part_name("Things", z)
        geo.tube(batch.part(name, "rust"), [at(z - 0.045), at(z + 0.045)], radius + 0.017, 10, geo.shade(dull, 0.9))
        geo.tube(batch.part(name, "rust"), [at(z - 0.012), at(z + 0.012)], radius + 0.034, 10, dull)
        b = z + 1.3
        if b < first:
            name = part_name("Things", b)
            y = h + 0.012 * math.sin(b * 0.9)
            points = [frame(b, y + radius + 0.012, -0.02), frame(b, y + radius + 0.012, out),
                      frame(b, y, out + radius + 0.01), frame(b, y - radius - 0.012, out),
                      frame(b, y - radius - 0.012, -0.02)]
            geo.tube(batch.part(name, "iron"), points, 0.011, 5, dull, caps=False)

    # The cable hangs from nails in the vault and has torn in the middle.
    frame, rng = wall(-1), random.Random(23)
    for start, stop in ((101.0, 72.8), (69.2, END_Z + 0.4)):
        z = start
        while z > stop + 0.5:
            following = max(z - rng.uniform(1.1, 1.9), stop)
            name = part_name("Things", (z + following) / 2)
            a, b = frame(z, 2.32, 0.03), frame(following, 2.32 + rng.uniform(-0.04, 0.04), 0.03)
            geo.rope(batch.part(name, "cable"), a, b, 0.045, 0.011, 5, 5, (0.8, 0.8, 0.8))
            geo.tube(batch.part(name, "rust"), [frame(following, 2.33, -0.02), frame(following, 2.335, 0.05)], 0.006,
                     5, dull)
            z = following
    a = frame(72.8, 2.32, 0.03)
    geo.tube(batch.part(part_name("Things", 72.8), "cable"),
             [a, geo.add(a, (0.01, -0.12, -0.03)), geo.add(a, (0.03, -0.42, -0.02)), geo.add(a, (0.06, -0.55, 0.02))],
             0.011, 5, (0.8, 0.8, 0.8))


def build_grate(batch):
    """The grate at the upper end: the solid bars, a gate in it on a chain, what the rain has left."""
    rng = random.Random(29)
    iron, rust = batch.part("Grate", "iron"), batch.part("Grate", "rust")
    dull = (0.78, 0.78, 0.78)
    for name, block in ZONE.blocks.items():
        x, _, z = block.center
        if "GrateBar" in name:
            top = float(np.interp(abs(x), _X[len(_X) // 2:], _H[len(_X) // 2:])) + TOP_Y + 0.02
            points = [(x + rng.uniform(-0.006, 0.006), y, z + rng.uniform(-0.006, 0.006))
                      for y in geo.spread(TOP_Y - 0.03, top, 6)]
            geo.tube(rust, points, 0.026, 8, [geo.shade(dull, rng.uniform(0.7, 1.1)) for _ in range(len(points) * 8)],
                     caps=False)
        elif "GrateCrossbar" in name:
            y = block.center[1]
            reach = HALF if y < TOP_Y + SPRING else 1.95
            geo.beam(iron, (-reach, y, z), (reach, y, z), 0.016, 0.07, dull, ends=False)
            for bar in (b for n, b in ZONE.blocks.items() if "GrateBar" in n):
                geo.tube(rust, [(bar.center[0], y - 0.045, bar.center[2]), (bar.center[0], y + 0.045, bar.center[2])],
                         0.034, 8, dull)
    # The gate: a frame between the crossbars and the floor, with two bars of its own.
    z, half, top = GRATE_Z - 0.03, 0.57, TOP_Y + 1.98
    for x in (-half, half):
        geo.beam(rust, (x, TOP_Y + 0.05, z), (x, top, z), 0.05, 0.02, dull, up=(0, 0, 1))
    for y in (TOP_Y + 0.07, TOP_Y + 1.02, top - 0.02):
        geo.beam(rust, (-half, y, z), (half, y, z), 0.02, 0.05, dull)
    geo.tube(rust, [(0.0, TOP_Y + 0.07, z), (0.0, top, z)], 0.013, 6, dull)
    for y in (TOP_Y + 0.35, TOP_Y + 1.7):
        geo.tube(iron, [(-half - 0.035, y - 0.07, z), (-half - 0.035, y + 0.07, z)], 0.02, 8, dull)
        geo.beam(iron, (-half - 0.28, y, z - 0.005), (-half + 0.12, y, z - 0.005), 0.012, 0.045, dull)
    # A chain around the gate and the next bar, and its lock.
    centre = (0.715, TOP_Y + 1.0, GRATE_Z)
    links = 20
    for turn in (0.0, 0.07):
        for i in range(links):
            t = 2 * math.pi * i / links
            at = (centre[0] + 0.185 * math.cos(t),
                  centre[1] + turn + 0.05 * math.sin(t * 1.0) - 0.03 * (1 - math.sin(t)),
                  centre[2] + 0.065 * math.sin(t))
            ahead = geo.norm((-0.185 * math.sin(t), 0.05 * math.cos(t), 0.065 * math.cos(t)))
            across = geo.norm(geo.cross(ahead, (0, 1, 0) if i % 2 else (0.3, 0.2, 1)))
            loop = [geo.add(at, geo.add(geo.mul(ahead, 0.034 * math.cos(s)), geo.mul(across, 0.017 * math.sin(s))))
                    for s in np.linspace(0, 2 * math.pi, 9).tolist()]
            geo.tube(batch.part("Grate", "chain"), loop, 0.0055, 4, dull, caps=False)
    lock = geo.Frame((centre[0] - 0.05, centre[1] - 0.17, GRATE_Z - 0.085))
    geo.box(batch.part("Grate", "brass"), lock, (0, 0, 0), (0.075, 0.085, 0.032), (0.7, 0.68, 0.6), 0.008, yaw=0.2)
    geo.tube(iron, [lock(0.025, 0.03, 0), lock(0.025, 0.085, 0.01), lock(0, 0.105, 0.02), lock(-0.025, 0.085, 0.01),
                    lock(-0.025, 0.03, 0)], 0.006, 5, dull)
    for _ in range(46):
        # Twigs and straw that the rain has washed against the bars.
        x, turn = rng.uniform(-1.8, 1.3), rng.uniform(-0.5, 0.5)
        y, length = TOP_Y + abs(rng.gauss(0.02, 0.035)), rng.uniform(0.12, 0.45)
        a = (x, y, GRATE_Z + rng.uniform(0.03, 0.1))
        geo.tube(batch.part("Grate", "wood_dark"),
                 [a, geo.add(a, (length * 0.5 * math.cos(turn), length * 0.18 * math.sin(turn) + 0.02, 0.01)),
                  geo.add(a, (length * math.cos(turn), length * 0.4 * math.sin(turn), rng.uniform(-0.02, 0.05)))],
                 rng.uniform(0.003, 0.008), 4, geo.shade((0.8, 0.72, 0.6), rng.uniform(0.6, 1.1)), caps=False)
    build_way_behind(batch)


def build_way_behind(batch):
    """Behind the grate a few steps lead up to a door into the next drain. It is the way she came, and
    it is shut."""
    rng = random.Random(31)
    foot, rise, tread, count = 98.3, 0.17, 0.42, 4
    stone, brick = batch.part("Grate", "stone"), batch.part("Grate", "brick_wall")
    for i in range(count):
        # The last one is the landing before the door.
        z, y = foot + i * tread, TOP_Y + i * rise
        deep = tread if i < count - 1 else CLOSED_Z - z
        solid(stone, lambda a, b, c, z=z, deep=deep: (a, b, z + deep - c), (-HALF - 0.05, HALF + 0.05),
              (y - 0.05, y + rise), (0.0, deep + 0.03), 0.015,
              on_part(np.array([0.4, 0.39, 0.35]) * rng.uniform(0.8, 1.1)))
    sill, half, high = TOP_Y + count * rise, 0.48, 1.88
    outline = [shell(CLOSED_Z, v)[:2] for v in geo.spread(0.0, TOTAL_V, 40)]
    door = [(-half, sill - 0.1), (half, sill - 0.1), (half, sill + high), (-half, sill + high)]
    flat, triangles = triangulate(outline, [door],
                                  [(x, y) for x in np.arange(-1.8, 1.9, 0.4).tolist()
                                   for y in np.arange(TOP_Y, TOP_Y + 2.9, 0.4).tolist()
                                   if inside(outline, x, y)])
    add_facing(brick, [(x, y, CLOSED_Z) for x, y in flat], triangles, lambda p: (0, 0, -1),
               [on_part(np.full(3, 0.5 + 0.2 * perlin(x, y, 5, 0.9))) for x, y in flat], True)
    # The door stands a little back in the wall.
    face = CLOSED_Z + 0.09
    ring = [(x, y, z) for z in (CLOSED_Z, face) for x, y in door]
    add_facing(brick, ring, [(i, (i + 1) % 4, 4 + (i + 1) % 4, 4 + i) for i in range(4)],
               lambda p: (-p[0], sill + 1.0 - p[1], 0.0), (0.3, 0.3, 0.3))
    for i in range(5):
        x = -half + 2 * half * (i + 0.5) / 5
        geo.beam(batch.part("Grate", "wood_dark"), (x, sill, face), (x, sill + high, face), half * 0.4 - 0.006, 0.04,
                 geo.shade((0.62, 0.6, 0.55), rng.uniform(0.75, 1.1)), 0.004, up=(0, 0, 1))
    for y in (0.3, 1.5):
        geo.beam(batch.part("Grate", "iron"), (-half, sill + y, face - 0.025), (half - 0.12, sill + y, face - 0.025),
                 0.012, 0.07, (0.6, 0.6, 0.6))
    solid(stone, lambda a, b, c: (a, b, CLOSED_Z - c), (-half - 0.2, half + 0.2), (sill + high, sill + high + 0.2),
          (-0.09, 0.025), 0.012, on_part((0.42, 0.4, 0.36)))


# --- The floor ---------------------------------------------------------------------------------

def groove_x(z):
    return 0.11 * perlin(8, 0, z, 0.4)


def dish(x, z):
    """The paving against the solid floor: hollow in the middle, higher at the walls."""
    across = abs(x) / HALF
    worn = 0.012 * across ** 2 - 0.004 + 0.005 * perlin(x, 0, z, 0.6) + 0.003 * perlin(x, 0, z, 1.9)
    if abs(x) < GUTTER:
        # The water has worn a winding groove into the bricks.
        groove = max(1 - ((x - groove_x(z)) / 0.19) ** 2, 0.0)
        worn -= 0.012 * (1 - (x / GUTTER) ** 2) + 0.02 * groove * (1 + 0.5 * perlin(3, 0, z, 0.45))
    # Level with the footbridge at the end.
    return worn * smoothstep(END_Z + 0.2, END_Z + 1.2, z)


def paving_y(x, z):
    return floor_y(z) + dish(x, z)


def floor_tint(x, z):
    shade = 0.68 + 0.2 * perlin(x, 1, z, 0.5) + 0.14 * perlin(x, 1, z, 1.7)
    shade *= 1 - 0.45 * smoothstep(0.45, 0.0, HALF - abs(x))
    if floor_y(z) < FLOOD_Y:
        shade *= 0.86
    if z > GRATE_Z:
        shade *= lerp(0.95, 0.65, smoothstep(GRATE_Z, CLOSED_Z, z))
    return np.clip(np.array([shade, shade * 0.99, shade * 0.95]), 0.04, 1.0)


def on_brick_floor(z):
    return any(low < z < high for low, high in BRICK_FLOORS)


def build_floor(batch, sheets):
    rng = random.Random(37)
    ground_steps = geo.spread(END_Z, CLOSED_Z, 120)
    for z0, z1 in zip(ground_steps, ground_steps[1:]):
        # Under the slabs, so that nothing is open between them.
        part = batch.part(part_name("Floor", (z0 + z1) / 2), "silt")
        rows_of(part, [[(x, floor_y(z) - 0.034 - 0.006 * math.sin(x * 5 + z * 3), z)
                        for x in geo.spread(-HALF - 0.03, HALF + 0.03, 8)] for z in (z0, z1)],
                lambda p: (0, 1, 0), (0.5, 0.48, 0.42))
    build_brickwork_of_floor(sheets)
    build_slabs(batch, rng)
    build_trickle(batch)
    # The sill to the footbridge, of three long stones.
    for a, b in ((-2.0, -0.72), (-0.71, 0.64), (0.65, 2.0)):
        solid(batch.part(part_name("Floor", END_Z), "stone"), lambda x, z, c: (x, FOOT_Y + c, z), (a, b),
              (END_Z, END_Z + 0.38), (-0.3, rng.uniform(-0.003, 0.002)), 0.012,
              on_part((0.62, 0.6, 0.54)))


def build_brickwork_of_floor(sheets):
    """The gutter, and the lengths of floor that are paved with bricks from wall to wall."""
    stops = [END_Z + 0.38, BRICK_FLOORS[1][0], PARTS_Z[3], BRICK_FLOORS[1][1], PARTS_Z[2], BRICK_FLOORS[0][0],
             PARTS_Z[1], BRICK_FLOORS[0][1],
             PARTS_Z[0], CLOSED_Z - 3.0]
    for z0, z1 in zip(stops, stops[1:]):
        wide = on_brick_floor((z0 + z1) / 2)
        xs = geo.spread(-HALF - 0.03, HALF + 0.03, 26) if wide else geo.spread(-GUTTER - 0.005, GUTTER + 0.005, 12)
        zs = geo.spread(z0, z1, round((z1 - z0) / 0.18))
        points = [(x, paving_y(x, z) - (0.0 if wide else 0.004), z) for z in zs for x in xs]
        normals = [geo.norm((paving_y(x - 0.03, z) - paving_y(x + 0.03, z), 0.06,
                             paving_y(x, z - 0.03) - paving_y(x, z + 0.03))) for z in zs for x in xs]
        tints = []
        for z in zs:
            for x in xs:
                hollow = smoothstep(GUTTER, 0.05, abs(x))
                tints.append(np.clip(floor_tint(x, z) * (1.1 - np.array([0.35, 0.3, 0.38]) * hollow), 0.04, 1.0))
        w = len(xs)
        faces = [(i * w + k, i * w + k + 1, (i + 1) * w + k + 1, (i + 1) * w + k) for i in range(len(zs) - 1)
                 for k in range(w - 1)]
        sheets((z0 + z1) / 2).add(points, normals, tints, [(z, x) for z in zs for x in xs], faces, "zone_1_paving")


def build_slabs(batch, rng):
    """Stone slabs on both sides of the gutter, each settled by itself. They fill the pattern of
    the material zone_1_slabs, whose joints begin at the edge of the gutter."""
    length, width = 0.9, 0.6
    for side in (-1, 1):
        for row in range(3):
            low = GUTTER + row * width
            number = row if side > 0 else -row - 2
            shift = length / 2 if number % 2 else 0.0
            for column in range(math.floor(END_Z / length), math.ceil((CLOSED_Z - 3.0) / length) + 1):
                z0, z1 = column * length - shift, (column + 1) * length - shift
                z0, z1 = max(z0, END_Z + 0.385), min(z1, CLOSED_Z - 3.0)
                if z1 - z0 < 0.05 or (on_brick_floor(z0 + 0.05) and on_brick_floor(z1 - 0.05)):
                    continue
                low_z, high_z = z0, z1
                for a, b in BRICK_FLOORS:
                    if a < z0 < b:
                        z0 = b
                    if a < z1 < b:
                        z1 = a
                x0, x1 = side * low, side * min(low + width, HALF + 0.03)
                slab(batch, (min(x0, x1), max(x0, x1)), (z0, z1), rng,
                     keep=z1 > GRATE_Z - 1.6 or low_z < END_Z + 2 or high_z - low_z < 0.6)


def slab(batch, xs, zs, rng, keep):
    chance = rng.random()
    if chance < 0.05 and not keep:
        # It is gone: gravel in the mud.
        middle = (sum(xs) / 2, sum(zs) / 2)
        for _ in range(16):
            x, z = rng.uniform(*xs), rng.uniform(*zs)
            pebble(batch.part(part_name("Floor", z), "stone"), x, floor_y(z) - 0.026, z, rng.uniform(0.012, 0.035),
                   rng)
        clump(batch.part(part_name("Floor", middle[1]), "silt"), lambda a, b, c: (a, floor_y(b) - 0.03 + c, b),
              *middle,
              0.33, 0.45, 0.02, (0.75, 0.72, 0.62), rng, 13, 0.2)
        return
    pieces = [(zs[0], zs[1])]
    if chance > 0.86 and zs[1] - zs[0] > 0.6:
        cut = lerp(*zs, rng.uniform(0.35, 0.65))
        pieces = [(zs[0], cut), (cut, zs[1])]
    for number, (z0, z1) in enumerate(pieces):
        lean, tilt, sunk = rng.uniform(-0.006, 0.006), rng.uniform(-0.006, 0.006), rng.uniform(-0.007, 0.004)
        skew = rng.uniform(-0.05, 0.05) if len(pieces) == 2 else 0.0
        sunk -= 0.008 if len(pieces) == 2 else 0.0
        colour = rng.uniform(0.85, 1.12)
        part = batch.part(part_name("Floor", (z0 + z1) / 2), "zone_1_slabs")
        columns, lines = geo.spread(xs[0] + 0.003, xs[1] - 0.003, 2), geo.spread(z0 + 0.003, z1 - 0.003, 2)
        last = len(columns)
        vertices, colours = [], []
        for i in range(-1, last + 1):
            for k in range(-1, last + 1):
                x, z = columns[min(max(k, 0), last - 1)], lines[min(max(i, 0), last - 1)]
                across = (x - sum(xs) / 2) / (xs[1] - xs[0])
                if number == 0 and i >= last - 1 or number == 1 and i <= 0:
                    z += skew * across
                edge = i in (-1, last) or k in (-1, last)
                y = paving_y(x, z) + lean * across + tilt * ((z - z0) / (z1 - z0) - 0.5) + sunk
                vertices.append((x, y - (0.03 if edge else 0.0), z))
                colours.append(on_part(floor_tint(x, z) * colour * (0.45 if edge else 1.0)))
        width = last + 2
        faces = [(i * width + k, i * width + k + 1, (i + 1) * width + k + 1, (i + 1) * width + k)
                 for i in range(last + 1) for k in range(last + 1) if not (i in (0, last) and k in (0, last))]
        centre = (sum(xs) / 2, floor_y((z0 + z1) / 2) - 0.2, (z0 + z1) / 2)
        add_facing(part, vertices, faces, lambda p, c=centre: geo.sub(p, c), colours)


def build_trickle(batch):
    """A thread of water in the gutter. It lies where the bricks are worn below it."""
    zs = geo.spread(END_Z + 0.42, 95.4, 330)
    level = [floor_y(z) - 0.029 + 0.012 * perlin(9, 0, z, 0.45) + 0.005 * perlin(9, 0, z, 2.1) for z in zs]
    for border in range(0, len(zs) - 1, 33):
        chosen = range(border, min(border + 34, len(zs)))
        middle = zs[border]
        rows_of(batch.part(part_name("Floor", middle), "zone_1_trickle"),
                [[(groove_x(zs[i]) + x, level[i], zs[i]) for x in (-0.2, 0.0, 0.2)] for i in chosen],
                lambda p: (0, 1, 0), geo.WHITE)


def pebble(part, x, y, z, size, rng):
    """An uneven small stone."""
    points = []
    for a, b, c in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -0.4, 0), (0, 0, 1), (0, 0, -1)):
        k = size * rng.uniform(0.7, 1.2)
        points.append((x + a * k + rng.uniform(-0.2, 0.2) * size, y + b * k * 0.7,
                       z + c * k + rng.uniform(-0.2, 0.2) * size))
    faces = [(i, j, k) for i in (0, 1) for j in (2, 3) for k in (4, 5)]
    add_facing(part, points, faces, lambda p: geo.sub(p, (x, y, z)),
               geo.shade((0.5, 0.47, 0.42), rng.uniform(0.5, 1.1)))


def loose_brick(batch, x, y, z, rng, whole=0.5):
    size = (0.25 * (1.0 if rng.random() < whole else rng.uniform(0.35, 0.7)), 0.065, 0.12)
    frame = geo.Frame((x, y, z), rng.uniform(0, math.pi))
    colour = geo.tint(rng, (0.62, 0.58, 0.54), 0.2)
    geo.box(batch.part(part_name("Masonry", z), "brick_wall"), frame, (0, 0, 0), size, colour, 0.009,
            roll=rng.uniform(-0.25, 0.25))


def room_for_dirt(side, z):
    """1 where things may lie at the foot of a wall, 0 where something else must stay in sight."""
    clear = [(low, high) for on, low, high in KEEP_CLEAR if on == side] + ([SHAFT_Z] if side > 0 else [])
    return min([smoothstep(0.05, 0.9, max(low - z, z - high)) for low, high in clear], default=1.0)


def may_lie(side, z):
    return room_for_dirt(side, z) > 0.1


def build_dirt(batch):
    """What lies along the walls: silt, bricks, gravel, sticks. More of it toward the lower end."""
    rng = random.Random(43)
    for side in (-1, 1):
        zs = geo.spread(END_Z + 0.5, GRATE_Z + 1.5, 230)
        rows = []
        for z in zs:
            low = smoothstep(80, 45, z)
            much = max(perlin(side * 5, 0, z, 0.55) + 0.12 + 0.25 * low, 0.0) * room_for_dirt(side, z)
            width, height = 0.07 + 0.5 * much, 0.012 + 0.07 * much
            row = []
            for k, (a, b) in enumerate(((0.0, 1.0), (0.3, 0.8), (0.65, 0.35), (0.9, 0.05), (1.0, -0.3))):
                x = HALF + 0.02 - a * width * (1 + 0.2 * perlin(side, k, z, 1.6))
                row.append((side * x,
                            paving_y(x, z) + b * height
                            * (1 + 0.3 * perlin(side, k, z, 2.3)) - (0.012 if k > 2 or much == 0.0 else 0.0), z))
            rows.append(row)
        for start in range(0, len(rows) - 1, 23):
            piece = rows[start:start + 24]
            rows_of(batch.part(part_name("Floor", piece[0][0][2]), "silt"), piece, lambda p: (0, 1, 0),
                    lambda p: geo.shade((1.0, 0.95, 0.85), 0.75 + 0.35 * perlin(*p, 1.8)))
    heaps = [(side, z, 7) for side, z, *_ in FALLEN if side != 0]
    heaps += [(rng.choice((-1, 1)), z, 5) for side, z, *_ in FALLEN if side == 0]
    heaps += [(rng.choice((-1, 1)), rng.uniform(END_Z + 1, GRATE_Z), 2) for _ in range(34)]
    for side, z, count in heaps:
        for _ in range(count):
            at = z + rng.gauss(0, 0.35)
            if not may_lie(side, at) or at < END_Z + 0.3 or at > GRATE_Z - 0.3:
                continue
            x = side * (HALF - 0.09 - abs(rng.gauss(0, 0.06)))
            if rng.random() < 0.45:
                loose_brick(batch, x, paving_y(x, at) + 0.018 + rng.uniform(-0.012, 0.012), at, rng, 0.3)
            for _ in range(3):
                x, near = side * (HALF - 0.04 - abs(rng.gauss(0, 0.13))), at + rng.gauss(0, 0.2)
                if may_lie(side, near):
                    pebble(batch.part(part_name("Masonry", near), "brick_wall" if rng.random() < 0.6 else "stone"), x,
                           paving_y(x, near) + 0.004, near, rng.uniform(0.01, 0.03), rng)
    for _ in range(26):
        side, z = rng.choice((-1, 1)), rng.uniform(END_Z + 1, GRATE_Z - 1)
        if not may_lie(side, z) or not may_lie(side, z - 0.8):
            continue
        length, turn = rng.uniform(0.25, 0.8), rng.uniform(-0.25, 0.25)
        a = side * (HALF - 0.1)
        points = [(a - side * abs(turn) * t * 0.5, paving_y(a, z - length * t) + 0.03 + 0.012 * math.sin(t * 5 + z),
                   z - length * t) for t in (0, 0.35, 0.7, 1.0)]
        geo.tube(batch.part(part_name("Things", z), "wood_dark"), points, [0.016, 0.014, 0.011, 0.006], 5,
                 geo.shade((0.9, 0.85, 0.75), rng.uniform(0.6, 1.0)))


# --- What grows and what the water leaves --------------------------------------------------------

def build_growth(batch, openings):
    rng = random.Random(47)
    frames = {side: wall(side) for side in (-1, 1)}
    for _ in range(140):
        # Moss at the foot of the walls and in damp places, more toward the lower end.
        side, z = rng.choice((-1, 1)), END_Z + 0.5 + (GRATE_Z - END_Z - 1) * rng.random() ** 1.7
        h = abs(rng.gauss(0.0, 0.16)) if rng.random() < 0.6 else rng.uniform(0.1, 1.5) * smoothstep(75, 50, z) + 0.03
        y = floor_y(z) + h
        if side < 0 and abs(y - FLOOD_Y - 0.1) < 0.35 or side > 0 and SHAFT_Z[0] - 0.4 < z < SHAFT_Z[1] + 0.4:
            continue
        if overlaps([(z - 0.12, v_at(side, h) - 0.08), (z + 0.12, v_at(side, h) + 0.08)], openings.holes, 0.05):
            continue
        green = rng.uniform(0.45, 0.75)
        tuft(batch.part(part_name("Growth", z), "moss"), lambda a, b, c, s=side: frames[s](a, max(b, 0.0), c), z, h,
             rng.uniform(0.05, 0.2), rng.uniform(0.015, 0.06),
             rng.randint(4, 7), (green, green, green * rng.uniform(0.7, 0.95)), rng)
    for _ in range(48):
        # And along the edges of the gutter.
        z, side = END_Z + 0.6 + 40 * rng.random() ** 1.5, rng.choice((-1, 1))
        x = side * (GUTTER + rng.uniform(-0.06, 0.05))
        tuft(batch.part(part_name("Growth", z), "moss"), lambda a, b, c: (b, paving_y(b, a) + c, a), z, x,
             rng.uniform(0.06, 0.25), 0.02,
             rng.randint(4, 7), (0.55, 0.6, 0.48), rng)

    lime = (0.8, 0.77, 0.68)
    for rib, _ in RIBS + [(z, "") for z in (90.6, 82.5, 73.4, 58.6, 52.6, 45.6)]:
        for _ in range(rng.randint(3, 5)):
            # Lime comes out of the joints of the vault: a crust, and drops of stone below it.
            z, v = rib + rng.choice((-1, 1)) * rng.uniform(0.2, 0.5), CROWN_V + rng.gauss(0, 0.9)
            if z < END_Z + 0.5 or profile(v)[1] < 2.0:
                continue
            part = batch.part(part_name("Growth", z), "zone_1_calcite")
            if not overlaps([(z - 0.1, v - 0.1), (z + 0.1, v + 0.1)], openings.holes, 0.05):
                tuft(part, shell, z, v, 0.05, 0.09, rng.randint(4, 8), geo.shade(lime, 0.85), rng)
            for _ in range(rng.randint(1, 5)):
                a, b = z + rng.gauss(0, 0.07), v + rng.gauss(0, 0.1)
                p = shell(a, b, -0.005)
                if abs(p[0]) < LIGHT_LINE_X and z < 70 or overlaps([(a, b), (a, b)], openings.holes, 0.02):
                    continue
                length, thick = rng.uniform(0.03, 0.16), rng.uniform(0.005, 0.011)
                geo.tube(part, [p, geo.add(p, (0.0, -length * 0.4, 0.0)), geo.add(p, (0.003, -length, 0.002))],
                         [thick * 1.6, thick, thick * 0.35], 6, lime)
    for side, z, h, length in ((1, 89.0, 1.7, 1.3), (-1, 74.9, 1.75, 1.1), (1, 69.3, 1.75, 1.2), (-1, 64.2, 1.7, 0.6),
                               (1, 60.9, 1.7, 1.4)):
        # Lime where water runs down a wall.
        flowstone(batch.part(part_name("Growth", z), "zone_1_calcite"), frames[side], z, h, length, 0.09, 6,
                  geo.shade(lime, 0.5), rng)


def build_plaster(batch, openings):
    """What is left of the plaster of the builders: a rough coat and a smooth one over it."""
    rng = random.Random(53)
    for side, z, up, length, height in PLASTER:
        for scale, out, level in ((1.0, 0.007, 0.4), (0.72, 0.013, 0.52)):
            loop = ragged(z + (1 - scale) * rng.uniform(-0.3, 0.3), v_at(side, up), length * scale, height * scale,
                          rng)
            if side:
                loop = [(a, min(max(b, UNDER + 0.05), TOTAL_V - UNDER - 0.05)) for a, b in loop]
            if overlaps(loop, openings.holes, 0.0):
                raise ValueError(f"The plaster at z {z} runs over an opening")
            coat(batch.part(part_name("Growth", z), "plaster"), loop, out, level)


def coat(part, loop, out, level):
    z0, z1, v0, v1 = bounds(loop)
    points = [(a, b) for a in np.arange(z0, z1, 0.13).tolist() for b in np.arange(v0, v1, 0.13).tolist()
              if inside(loop, a, b) and min(math.dist(q, (a, b)) for q in loop) > 0.05]
    flat, triangles = triangulate(loop, [], points)
    middle = np.mean(loop, axis=0)
    ahead = geo.sub(shell(*middle, 1.0), shell(*middle))

    def surface(a, b):
        return shell(a, b, out + 0.004 * perlin(a, b, 2, 4.0))

    add_facing(part, [surface(*q) for q in flat], triangles, lambda p: ahead,
               [on_part(weather(*q) * level * (1 + 0.35 * perlin(*q, 6, 2.2))) for q in flat], True)
    rim, centre = len(loop), shell(*middle)
    add_facing(part, [surface(*q) for q in loop] + [shell(*q, -0.004) for q in loop],
               [(i, (i + 1) % rim, rim + (i + 1) % rim, rim + i) for i in range(rim)], lambda p: geo.sub(p, centre),
               geo.shade(geo.WHITE, level * 0.6))


def build_cracks(batch):
    """Cracks run up the walls into the vault, along the joints."""
    rng = random.Random(59)
    for side, z, h, length in CRACKS:
        step = 0.075
        a, v, up = z, v_at(side, h), -side
        points = [(a, v)]
        for _ in range(int(length / step)):
            if rng.random() < 0.45:
                a += rng.choice((-1, 1, 1)) * rng.uniform(0.04, 0.13)
            else:
                v += up * step
            points.append((a, v))
        left, right = [], []
        for i, (a, v) in enumerate(points):
            wide = 0.007 * math.sin(math.pi * (i + 0.5) / len(points)) * rng.uniform(0.4, 1.4) + 0.0008
            left.append(shell(a - wide, v - wide * 0.4, 0.0035))
            right.append(shell(a + wide, v + wide * 0.4, 0.0035))
        ahead = geo.sub(shell(z, v_at(side, h), 1.0), shell(z, v_at(side, h)))
        rows_of(batch.part(part_name("Masonry", z), "darkness"), [left, right], lambda p, d=ahead: d, geo.WHITE,
                False)


# --- The lower end --------------------------------------------------------------------------------

def build_mouth(batch):
    """The end of the tunnel as one sees it from the footbridge: the face of the wall with a ring
    of bricks around the vault. The next zone goes on at x 2.58 with the same pattern."""
    rng = random.Random(61)
    left = ZONE.blocks["Walls/WallLeft"]
    x, low, high = -left.low[0], left.low[1], 4.02
    hole = [shell(END_Z, v)[:2] for v in geo.spread(UNDER, TOTAL_V - UNDER, 46)]
    outline = [(a, low) for a in geo.spread(-x, x, 12)] + [(x, b) for b in geo.spread(low, high, 14)[1:]] + \
              [(a, high) for a in geo.spread(x, -x, 12)[1:]] + [(-x, b) for b in geo.spread(high, low, 14)[1:-1]]
    points = [(a, b) for a in geo.spread(-x, x, 16)[1:-1] for b in geo.spread(low, high, 18)[1:-1]]
    flat, triangles = triangulate(outline, [hole], points)

    def tint(a, b):
        shade = 0.8 + 0.14 * perlin(a, b, 1, 0.6) + 0.1 * perlin(a, b, 1, 1.9)
        return on_part(np.clip(shade * tide(a, b, END_Z), 0.05, 1))

    part = batch.part(part_name("Masonry", END_Z), "brick_wall")
    add_facing(part, [(a, b, END_Z) for a, b in flat], triangles, lambda p: (0, 0, -1), [tint(a, b) for a, b in flat],
               True)
    count = round((TOTAL_V - 2 * UNDER) / COURSE)

    def place(v, r, c):
        p = shell(END_Z, v, -r)
        return p[0], p[1], END_Z - c

    for i in range(count):
        a = UNDER + (TOTAL_V - 2 * UNDER) * i / count
        b = UNDER + (TOTAL_V - 2 * UNDER) * (i + 1) / count
        solid(part, place, (a + 0.004, b - 0.004), (-0.008, 0.24 + rng.uniform(-0.012, 0.008)),
              (-0.05, 0.022 + rng.uniform(-0.007, 0.007)), 0.008,
              geo.shade(tint(*place((a + b) / 2, 0.1, 0)[:2]), rng.uniform(0.75, 1.1)))
    # The boards that close the sides, where the deck is narrower than the tunnel.
    for name in ("Props/EndRailLeft", "Props/EndRailRight"):
        block = ZONE.blocks[name]
        side = math.copysign(1, block.center[0])
        z, foot = block.center[2], FOOT_Y
        inner, outer = side * (abs(block.center[0]) - block.size[0] / 2), side * HALF
        wood = batch.part(part_name("Things", END_Z), "wood_dark")
        for y, thick in ((block.low[1] + 0.055, 0.11), (block.high[1] - 0.055, 0.11)):
            lean = rng.uniform(-0.008, 0.008)
            geo.beam(wood, (inner - side * 0.02, y + lean, z - 0.012), (outer, y - lean, z - 0.012), 0.032, thick,
                     (0.85, 0.82, 0.76), 0.004)
        geo.beam(wood, (inner + side * 0.04, foot - 0.02, z + 0.022),
                 (inner + side * 0.04, block.high[1] + 0.05, z + 0.022), 0.05, 0.075, (0.75, 0.72, 0.66), 0.006,
                 up=(0, 0, 1))
        for y in (block.low[1] + 0.055, block.high[1] - 0.055):
            for dy in (-0.025, 0.025):
                geo.tube(batch.part(part_name("Things", END_Z), "rust"),
                         [(inner + side * 0.04, y + dy, z - 0.026), (inner + side * 0.04, y + dy, z - 0.036)], 0.007,
                         6, (0.8, 0.8, 0.8))


def build_shaft(batch):
    """The shaft of the water marks: its lining behind the paint, the rail before it, the tin
    plate for the mark of today. The marks themselves are painted by water_marks.gd."""
    rng = random.Random(67)
    part, (z0, z1), (y0, y1) = batch.part("Shaft", "brick_wall"), SHAFT_Z, SHAFT_Y

    def tint(x, y, z):
        shade = 0.72 + 0.12 * perlin(x, y, z, 1.0) + 0.1 * perlin(x, y, z, 2.7)
        shade *= 1 - 0.3 * smoothstep(0.14, 0.0, min(z - z0, z1 - z)) * smoothstep(2.1, 2.5, x)
        return on_part(np.clip(shade * tide(x, y, z), 0.05, 1))

    ys = geo.spread(y0, y1, 34)
    rows_of(part, [[(SHAFT_X, y, z) for z in geo.spread(z0, z1, 7)] for y in ys], lambda p: (-1, 0, 0),
            lambda p: tint(*p))

    def edge_x(y, z):
        """Where the opening begins at this height: at the wall, higher up at the vault."""
        h = y - floor_y(z)
        return HALF if h <= SPRING else shell(z, v_at(1, h))[0]

    for z, toward in ((z0, 1), (z1, -1)):
        rows_of(part, [[(lerp(edge_x(y, z), SHAFT_X, t), y, z) for t in (0.0, 0.35, 0.7, 1.0)] for y in ys],
                lambda p, d=toward: (0, 0, d), lambda p: tint(*p))
    rows_of(part, [[(lerp(edge_x(y1, z), SHAFT_X, t), y1, z) for t in (0.0, 0.5, 1.0)]
                   for z in geo.spread(z0, z1, 8)], lambda p: (0, -1, 0),
            lambda p: geo.shade(tint(*p), 0.7))
    frame = wall(1)
    stone = batch.part("Shaft", "stone")
    for z, away in ((z0, -1), (z1, 1)):
        h, number = -0.05, 0
        while h < 1.72:
            size = rng.uniform(0.24, 0.36)
            width = (0.16, 0.27)[number % 2]
            a, b = sorted((z + away * 0.003, z + away * width))
            solid(stone, frame, (a, b), (h + 0.004, min(h + size, 1.8) - 0.004),
                  (-0.1, 0.014 + rng.uniform(-0.004, 0.004)), 0.012,
                  geo.shade(near_wall(z + away * 0.8, v_at(1, max(h, 0.02)), rng, 0.1), 0.85))
            h, number = h + size, number + 1
    sill = floor_y(sum(SHAFT_Z) / 2)
    solid(stone, lambda z, y, c: (2.0 + 0.04 - c, y, z), (z0, z1), (sill - 0.3, sill + 0.012), (0.0, 0.05), 0.012,
          on_part((0.5, 0.48, 0.42)), back=True)
    for number in range(round((z1 - z0) / COURSE)):
        # Bricks on edge along the top of the opening.
        a = z0 + (number + 0.5) * (z1 - z0) / round((z1 - z0) / COURSE)
        top = v_at(1, y1 - floor_y(a))
        solid(batch.part("Shaft", "brick_wall"), shell, (a - 0.034, a + 0.034), (top - 0.15, top + 0.004),
              (-0.05, 0.02 + rng.uniform(-0.006, 0.006)), 0.007,
              near_wall(a, top - 0.2, rng, 0.2))

    rail, dull = ZONE.blocks["Props/GaugeRail"], (0.8, 0.8, 0.8)
    x, y, _ = rail.center
    geo.tube(batch.part("Shaft", "iron"),
             [(x, y, z0 - 0.02), (x + 0.004, y - 0.006, sum(SHAFT_Z) / 2), (x, y, z1 + 0.02)], 0.021, 9, dull,
             caps=False)
    for z in (z0 + 0.012, z1 - 0.012):
        geo.tube(batch.part("Shaft", "rust"), [(x, y, z - 0.012), (x, y, z + 0.012)], 0.05, 10, dull)

    plate = ZONE.blocks["Props/TodayPlate"]
    front, (_, height, width), (_, middle, z) = plate.low[0] + 0.0015, plate.size, plate.center
    tin = []
    for i in range(9):
        row = []
        for k in range(5):
            a, b = i / 8 * 2 - 1, k / 4 * 2 - 1
            # Only the corners are bent away from the wall; the writing needs it flat.
            bent = max(abs(a) - 0.93, 0) * max(abs(b) - 0.7, 0) * 0.4
            row.append((front - bent, middle + b * height / 2, z + a * width / 2))
        tin.append(row)
    rows_of(batch.part("Shaft", "iron_painted"), tin, lambda p: (-1, 0, 0),
            lambda p: geo.shade((1.0, 1.0, 1.0), 0.85 + 0.2 * perlin(*p, 4.0)))
    for a in (-1, 1):
        rows_of(batch.part("Shaft", "iron_painted"),
                [[(front, middle + b * height / 2, z + a * width / 2) for b in (-1, 1)],
                 [(SHAFT_X, middle + b * height / 2, z + a * width / 2) for b in (-1, 1)]],
                lambda p, d=a: (0, 0, d), (0.4, 0.4, 0.4))
        for b in (-1, 1):
            at = (front, middle + b * (height / 2 - 0.03), z + a * (width / 2 - 0.05))
            geo.tube(batch.part("Shaft", "rust"), [at, geo.add(at, (-0.006, 0, 0))], 0.009, 7, dull)
    rows_of(batch.part("Shaft", "iron_painted"),
            [[(x, middle + height / 2, z + a * width / 2) for a in (-1, 1)] for x in (front, SHAFT_X)],
            lambda p: (0, 1, 0), (0.6, 0.6, 0.6))
    for _ in range(26):
        # Weed and moss where the working water ends.
        side, y = rng.choice((z0, z1, None)), rng.gauss(-0.1, 0.16)
        green = rng.uniform(0.6, 1.0)
        if side is None:
            z = rng.uniform(z0 + 0.05, z1 - 0.05)
            if y > -0.35:
                continue
            clump(batch.part("Shaft", "moss"), lambda a, b, c: (SHAFT_X - c, b, a), z, y, rng.uniform(0.04, 0.1),
                  rng.uniform(0.03, 0.07), 0.012, (green, green, green * 0.8), rng, 9, 0.5)
        else:
            d = 1 if side == z0 else -1
            clump(batch.part("Shaft", "moss"), lambda a, b, c, s=side, d=d: (a, b, s + d * c), rng.uniform(2.05, 2.5),
                  y, rng.uniform(0.04, 0.12), rng.uniform(0.03, 0.08), 0.014,
                  (green, green, green * 0.8), rng, 9, 0.5)


def build_surge_line(batch):
    """The white line of the highest water along the wall at x < 0, up to where a surge ends."""
    rng = random.Random(5)

    def out(z, h):
        rib = any(abs(z - at) < RIB_HALF for at, _ in RIBS)
        # The brickwork is made of flat faces, which cut off the curve where the vault begins.
        return (rib_out(h) if rib else 0.0) + 0.0075 + 0.013 * smoothstep(1.75, 2.0, h)

    layer = [0]

    def stroke(points, width, step, rough):
        """points are (z, y). Letters run toward -z, which is left to right for who faces the wall."""
        dense = []
        for (za, ya), (zb, yb) in zip(points, points[1:]):
            n = max(1, round(math.hypot(zb - za, yb - ya) / step))
            dense += [(lerp(za, zb, i / n), lerp(ya, yb, i / n)) for i in range(n)]
        dense.append(points[-1])
        lift = 0.0004 * (layer[0] % 8)
        layer[0] += 1
        rows, colours = [[], []], [[], []]
        for i, (z, y) in enumerate(dense):
            (z0, y0), (z1, y1) = dense[max(i - 1, 0)], dense[min(i + 1, len(dense) - 1)]
            size = math.hypot(z1 - z0, y1 - y0) or 1.0
            taper = 0.7 if i in (0, len(dense) - 1) else 1.0
            for k, s in enumerate((-1, 1)):
                w = s * width / 2 * taper * (1 + rng.uniform(-rough, rough))
                a, b = z + (y1 - y0) / size * w, y - (z1 - z0) / size * w
                h = b - floor_y(a)
                rows[k].append(shell(a, v_at(-1, h), out(z, h) + lift))
                colours[k].append(geo.tint(rng, WHITE_PAINT, 0.1))
        width_n = len(dense)
        vertices = rows[0] + rows[1]
        faces = [(i, i + 1, width_n + i + 1, width_n + i) for i in range(width_n - 1)]
        add_facing(batch.part("SurgeLine", "paint"), vertices, faces, lambda p: (1.0, -0.2, 0.0),
                   colours[0] + colours[1])

    edges = sorted({LINE_FROM_Z, END_Z + 0.06} | {at + s * RIB_HALF for at, _ in RIBS for s in (-1, 1)
                                                  if END_Z < at < LINE_FROM_Z}, reverse=True)
    for start, stop in zip(edges, edges[1:]):
        count = max(round((start - stop) / 0.5), 1)
        gap = 0.004
        points = [(lerp(start - gap, stop + gap, i / count),
                   FLOOD_Y + 0.008 * math.sin(lerp(start, stop, i / count) * 1.3)) for i in range(count + 1)]
        stroke(points, 0.07, 0.12, 0.2)
    for at in DATES_Z:
        # Two dates: where the wall comes into the light from above, and before the footbridge.
        size, z = 0.2, at
        for letter in DATE:
            tilt, lift = rng.uniform(-0.05, 0.05), rng.uniform(-0.04, 0.04) * size
            for line in marks.GLYPHS[letter]:
                stroke([(z - (x + tilt * y) * size, FLOOD_Y + 0.09 + lift + y * size) for x, y in line], 0.032, 0.03,
                       0.18)
            z -= marks.WIDTH.get(letter, 0.74) * size


# --- All of it --------------------------------------------------------------------------------------

def collect_streaks():
    STREAKS.clear()
    for side, z, h, radius in PIPE_INLETS:
        rust_below(side, z, h - radius, 0.16 + radius, 1.2)
    side, z, h, radius = FLAP
    rust_below(side, z, h - radius * 0.6, radius + 0.15, 1.0)
    side, z, h, half = HATCH
    rust_below(side, z, h - half, half + 0.05, 0.9)
    side, z, _, radius = BARRED
    rust_below(side, z, 0.2, radius, 0.3)
    for a in (-0.2, 0.2):
        rust_below(-1, RUNGS_Z + a, 2.2, 0.1, 1.9)
    for z, width, length in ((86.0, 0.25, 1.7), (77.3, 0.3, 1.9), (70.0, 0.22, 1.8)):
        rust_below(1, z, 2.05, width, length)
    for side, z, h, width, length in ((-1, 91.4, 2.2, 0.35, 1.6), (1, 88.9, 2.0, 0.3, 1.6),
                                      (-1, 74.9, 2.1, 0.35, 1.7), (1, 69.3, 2.0, 0.3, 1.6), (1, 60.9, 2.1, 0.35, 1.9),
                                      (-1, 64.2, 2.0, 0.3, 1.0), (1, 52.9, 2.2, 0.3, 1.5)):
        lime_below(side, z, h, width, length)


def build():
    collect_streaks()
    batch = geo.Batch()
    shells = {}

    def sheets(z):
        name = part_name("Brickwork", z)
        return shells.setdefault(name, Sheets(name))

    openings = Openings()
    build_shell(openings, sheets)
    build_holes_of_bricks(openings, batch, sheets)
    build_ribs(batch)
    build_inlets(batch, sheets, openings)
    build_gratings(batch, sheets)
    build_timber(batch)
    build_rungs(batch)
    build_pipe(batch)
    build_grate(batch)
    build_floor(batch, sheets)
    build_dirt(batch)
    build_growth(batch, openings)
    build_plaster(batch, openings)
    build_cracks(batch)
    build_mouth(batch)
    build_shaft(batch)
    build_surge_line(batch)

    counts = batch.triangles()
    for sheet in shells.values():
        sheet.build()
        counts[sheet.name] = sum(len(f) - 2 for f in sheet.faces)
    batch.build()
    for name, count in sorted(counts.items()):
        print(f"[poltva] {name}: {count} triangles")
    print(f"[poltva] zone_1: {sum(counts.values())} triangles")
    common.split_for_lamps(ZONE.lamps(NEIGHBOUR))
    common.export("zone_1.glb")


common.run(build)
