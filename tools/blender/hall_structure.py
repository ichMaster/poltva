"""Vault, walls, quays, canal, tunnel mouths and doorways of the main hall.

Everything that touches a wall is placed through a frame: a function (along, up, out) that
returns a point `out` metres in front of the settled surface. Pilasters, mouldings and arches
therefore follow the irregular masonry without gaps.
"""

import math
import pathlib
import random
import sys

import bpy
import numpy as np
from mathutils import Vector, noise
from mathutils.geometry import delaunay_2d_cdt

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402

HALL = common.LAYOUT["hall"]
MARKS = common.LAYOUT["marks_wall"]
HALF_WIDTH = HALL["width"] / 2
END_Z = HALL["length"] / 2
QUAY_Y = HALL["quay_y"]
SPRING_Y = HALL["vault_spring_y"]
VAULT_RISE = HALL["vault_apex_y"] - SPRING_Y
CANAL_X = HALL["canal_half_width"]
BED_Y = HALL["canal_bed_y"]
TUNNEL_R = HALL["tunnel_radius"]
TUNNEL_END_Z = END_Z + HALL["tunnel_depth"]
TUNNEL_FACE_X, TUNNEL_FACE_Y = 3.1, 4.1  # brickwork around the outer end of a tunnel

WALL_FOOT_Y = QUAY_Y - 0.1   # walls start below the paving
CANAL_FOOT_Y = -2.0          # canal walls start below the silt
BRICK, COURSE = 0.26, 0.075  # a brick with its joint, as the brick material lays them
BAYS = 6                     # objects along z, one pilaster in the middle of each
BAY = HALL["length"] / BAYS
PILASTER_Z = [-END_Z + BAY * (i + 0.5) for i in range(BAYS)]
CORBEL_Z = [-END_Z + BAY * i for i in range(1, BAYS)]
PILASTER_HALF, PILASTER_DEPTH = 0.45, 0.35
CORBEL_HALF = 0.24
CORNER_HALF, CORNER_DEPTH = 0.5, 0.2

# Side arches: side of the hall, z, what closes the arch. Clear of the wall lamps and the marks.
ARCH_R, ARCH_SPRING_Y = 1.35, 2.15
SIDE_ARCHES = [(1, 0.0, "bricks"), (1, 15.0, "grate"), (-1, -15.0, "bricks"),
               (-1, 0.0, "grate"), (-1, 7.5, "bricks")]
# Outfall pipes: side, z, y, radius.
SIDE_PIPES = [(1, -8.6, 4.3, 0.24), (1, 5.4, 4.7, 0.17), (1, 18.0, 3.9, 0.2),
              (-1, -9.3, 4.6, 0.2), (-1, 2.5, 4.1, 0.26), (-1, 13.2, 4.8, 0.17)]
# Outfall pipes in both end walls: x, y, radius.
END_PIPES = [(-5.1, 4.0, 0.28), (4.7, 4.7, 0.2)]
OCULUS_Y, OCULUS_R = 9.9, 1.0
# Doorways in the end walls. Stone and brick stay this far away from the clear opening.
DOORWAYS = list(common.LAYOUT["openings"].values())
DOOR_GAP = 0.01
DOOR_DEPTH = 0.75      # from z = END_Z to the back of the wall, where the next zone joins
DOOR_LINTEL = 0.26
DOOR_SILL = 0.2
DOOR_JAMBS = (0.24, 0.38)  # widths of the short and the long stones
# This one is an old opening that has been bricked up. It has no stones around it, only a flat arch of
# bricks on edge and a sill of bricks. What closes it is in thin_brickwork.py, and the player can break
# that from behind, so the brick sides go through the wall as in every doorway.
BRICKED_UP = common.LAYOUT["openings"]["way_out_of_zone_5"]
BRICKED_UP_ARCH, BRICKED_UP_SPLAY = 0.24, 0.45  # height of its bricks, and how much they lean outwards
# Drains under the quays, seen in a drought: side, z.
CULVERT_Y, CULVERT_R = -0.72, 0.36
CULVERTS = [(1, -10.0), (1, 9.0), (-1, -4.0), (-1, 11.0)]
# Stairs to the canal bed: side, z of the top, direction of the descent along z.
STAIRS = [(1, 4.2, -1), (-1, 17.6, -1)]
STAIR_STEPS, STAIR_TREAD, STAIR_WIDTH, STAIR_LANDING = 9, 0.28, 0.85, 0.9
# Places where the face of the brickwork has fallen out: side, metres up the wall and on over
# the vault, z, width, height.
FALLEN = [(1, 3.4, 2.5, 0.8, 0.5), (1, 1.5, -5.6, 1.1, 0.7), (1, 2.3, -20.5, 0.9, 0.6), (1, 3.5, 9.8, 0.8, 0.5),
          (-1, 3.3, -7.6, 1.0, 0.6), (-1, 1.4, 5.0, 0.8, 0.9), (-1, 3.5, -20.4, 0.8, 0.6), (-1, 1.8, 16.8, 1.1, 0.6),
          (-1, 9.0, 5.7, 1.2, 0.8), (1, 10.5, -5.4, 1.4, 0.9), (-1, 13.0, -13.2, 1.3, 0.9), (1, 8.2, 13.1, 1.0, 0.7),
          (-1, 11.5, 16.9, 1.2, 0.8), (1, 15.0, 9.2, 1.4, 1.0)]
FALLEN_DEPTH = 0.07
RINGS_Z = [-17.0, -13.2, -7.6, -1.6, 6.6, 12.4, 19.4]


# --- Numbers -----------------------------------------------------------------------------

def smoothstep(edge0, edge1, x):
    t = min(max((x - edge0) / (edge1 - edge0), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def perlin(x, y, z, scale):
    return noise.noise(Vector((x * scale + 11.3, y * scale + 5.7, z * scale + 2.9)))


def spread(start, stop, step):
    """Evenly spaced numbers from start to stop, at most `step` apart."""
    return np.linspace(start, stop, max(int(math.ceil(abs(stop - start) / step)), 1) + 1)


def pieces(start, stop, shortest, longest, rng):
    """Cuts a length into stones of random size and returns the cuts."""
    cuts = [start]
    while stop - cuts[-1] > longest:
        cuts.append(cuts[-1] + rng.uniform(shortest, longest))
    if stop - cuts[-1] < shortest * 0.6 and len(cuts) > 1:
        cuts.pop()
    return cuts + [stop]


def inside(polygon, x, y):
    result = False
    for (x1, y1), (x2, y2) in zip(polygon, polygon[1:] + polygon[:1]):
        if (y1 > y) != (y2 > y) and x < (x2 - x1) * (y - y1) / (y2 - y1) + x1:
            result = not result
    return result


# --- Geometry collected per object -------------------------------------------------------

class Part:
    """One object: vertices with a normal and a tint, faces sorted by material."""

    def __init__(self, name):
        self.name = name
        self.points, self.normals, self.tints = [], [], []
        self.faces, self.face_materials, self.materials = [], [], []

    def add(self, points, normals, tints, faces, material):
        base = len(self.points)
        self.points += [tuple(map(float, p)) for p in points]
        self.normals += [tuple(map(float, n)) for n in normals]
        self.tints += [tuple(min(max(float(c), 0.0), 1.0) for c in t) for t in tints]
        if material not in self.materials:
            self.materials.append(material)
        self.faces += [tuple(base + i for i in face) for face in faces]
        self.face_materials += [self.materials.index(material)] * len(faces)

    def build(self):
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata([common.to_blender(*p) for p in self.points], [], self.faces, shade_flat=False)
        for name in self.materials:
            mesh.materials.append(common.material(name))
        mesh.polygons.foreach_set("material_index", self.face_materials)
        colour = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        colour.data.foreach_set("color", [c for t in self.tints for c in (*t, 1.0)])
        mesh.color_attributes.active_color = colour
        mesh.normals_split_custom_set_from_vertices([common.to_blender(*n) for n in self.normals])
        if mesh.validate():
            raise ValueError(f"{self.name} has broken faces")
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        return obj


def unit(vectors):
    return vectors / np.maximum(np.linalg.norm(vectors, axis=-1, keepdims=True), 1e-9)


def tinted(points, tint):
    """Tints for points: the weather, times a factor, a colour, or a function of the point."""
    result = []
    for p in points:
        value = tint(p) if callable(tint) else np.asarray(weather(p)) * tint
        result.append(np.broadcast_to(value, 3))
    return result


def strip_normals(rows, facing):
    """Smooth normals of a grid, on the side that `facing` maps a point to."""
    p = np.asarray(rows, dtype=float)

    def slope(axis):
        d = np.gradient(p, axis=axis)
        q, e = np.moveaxis(p, axis, 0), np.moveaxis(d, axis, 0)
        if len(q) > 3 and np.allclose(q[0], q[-1]):
            e[0] = e[-1] = (q[1] - q[-2]) / 2
        return d

    normals = unit(np.cross(slope(0), slope(1)))
    n, m = p.shape[:2]
    return normals if np.dot(normals[n // 2, m // 2], facing(p[n // 2, m // 2])) >= 0 else -normals


def strip(part, rows, material, facing, tint=1.0, normals=None):
    """A smooth grid of quads. `facing` maps a point to the direction its front side looks."""
    p = np.asarray(rows, dtype=float)
    normals = strip_normals(p, facing) if normals is None else normals
    n, m = p.shape[:2]
    i, j = (n - 1) // 2, (m - 1) // 2
    turned = np.dot(np.cross(p[i + 1, j] - p[i, j], p[i, j + 1] - p[i, j]), normals[i, j]) < 0
    faces = [(i * m + j, (i + 1) * m + j, (i + 1) * m + j + 1, i * m + j + 1)
             for i in range(n - 1) for j in range(m - 1)]
    if turned:
        faces = [face[::-1] for face in faces]
    points = p.reshape(-1, 3)
    part.add(points, normals.reshape(-1, 3), tinted(points, tint), faces, material)


def polygon(part, points, material, facing, tint=1.0, normals=None):
    """One flat face. Normals of its own points round it off towards its neighbours."""
    p = np.asarray(points, dtype=float)
    normal = sum(np.cross(p[i] - p[0], p[i + 1] - p[0]) for i in range(1, len(p) - 1))
    normal = unit(normal)
    order = tuple(range(len(p)))
    if np.dot(normal, facing) < 0:
        normal, order = -normal, order[::-1]
    part.add(p, [normal] * len(p) if normals is None else normals, tinted(p, tint), [order], material)


def block(part, place, a, b, c, material, chamfer=0.0, tint=1.0, closed=False):
    """A stone or brick given by ranges along, up and out. The side in the wall stays open,
    unless the block is `closed` because people also see it from behind."""
    (a0, a1), (b0, b1), (c0, c1), h = a, b, c, chamfer

    def ring(inset, out):
        return [np.array(place(s, t, out)) for s, t in
                ((a0 + inset, b0 + inset), (a1 - inset, b0 + inset),
                 (a1 - inset, b1 - inset), (a0 + inset, b1 - inset))]

    back, shoulder = ring(0, c0), ring(0, c1 - h)
    front = ring(h, c1) if h else shoulder
    centre = np.mean(back + shoulder, axis=0)

    def face(points, shades, normals=None):
        colours = {tuple(p): np.asarray(weather(p)) * tint * f for p, f in zip(points, shades)}
        polygon(part, points, material, np.mean(points, axis=0) - centre, lambda p: colours[tuple(p)], normals)

    def normal_of(points):
        n = unit(np.cross(points[1] - points[0], points[2] - points[0]))
        return n if np.dot(n, np.mean(points, axis=0) - centre) > 0 else -n

    ahead = normal_of(front)
    face(front, [1.0] * 4)
    if closed:
        face(back, [0.55] * 4)
    for i in range(4):
        j = (i + 1) % 4
        side = [back[i], back[j], shoulder[j], shoulder[i]]
        face(side, [0.55, 0.55, 1.0, 1.0])
        if h:
            sideways = normal_of(side)
            face([shoulder[i], shoulder[j], front[j], front[i]], [1.0] * 4, [sideways, sideways, ahead, ahead])


def triangulate(outline, holes, points):
    """Triangles over an outline with holes, using the given inner points. Returns (points, triangles)."""
    loops = [outline] + holes
    coordinates, edges = [], []
    for loop in loops:
        base = len(coordinates)
        coordinates += loop
        edges += [(base + i, base + (i + 1) % len(loop)) for i in range(len(loop))]
    clear = 0.1
    borders = np.array([q for loop in holes for q in loop]).reshape(-1, 2)
    for x, y in points:
        if any(inside(hole, x, y) for hole in holes):
            continue
        if len(borders) and np.min(np.hypot(borders[:, 0] - x, borders[:, 1] - y)) < clear:
            continue
        coordinates.append((x, y))
    out_points, _, triangles, *_ = delaunay_2d_cdt([Vector(q) for q in coordinates], edges, [], 0, 1e-4)
    kept = []
    for triangle in triangles:
        x = sum(out_points[i][0] for i in triangle) / 3
        y = sum(out_points[i][1] for i in triangle) / 3
        if inside(outline, x, y) and not any(inside(hole, x, y) for hole in holes):
            kept.append(tuple(triangle))
    return [tuple(q) for q in out_points], kept


def sheet(part_of, points, triangles, material, facing, tint=1.0):
    """A large smooth surface, cut between objects without a seam in the shading."""
    p = np.asarray(points, dtype=float)
    t = np.asarray(triangles)
    cross = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]])
    solid = np.linalg.norm(cross, axis=1) > 1e-7
    t, cross = t[solid], cross[solid]
    centres = p[t].mean(axis=1)
    wrong = np.array([np.dot(n, facing(c)) < 0 for n, c in zip(cross, centres)])
    t[wrong] = t[wrong][:, ::-1]
    cross[wrong] *= -1
    normals = np.zeros_like(p)
    for corner in range(3):
        np.add.at(normals, t[:, corner], cross)
    normals = unit(normals)
    groups = {}
    for triangle, centre in zip(t, centres):
        groups.setdefault(part_of(centre[2]), []).append(triangle)
    for part, members in groups.items():
        used, faces = np.unique(np.array(members), return_inverse=True)
        part.add(p[used], normals[used], tinted(p[used], tint),
                 [tuple(int(i) for i in f) for f in faces.reshape(-1, 3)], material)


# --- The settled surface of the hall -----------------------------------------------------

_theta = np.linspace(math.pi, 0, 2001)
_arc = np.stack([HALF_WIDTH * np.cos(_theta), SPRING_Y + VAULT_RISE * np.sin(_theta)], axis=1)
_length = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(_arc, axis=0), axis=1))])
WALL_U = SPRING_Y - WALL_FOOT_Y
VAULT_U = float(_length[-1])
TOTAL_U = 2 * WALL_U + VAULT_U


def profile(u):
    """Point (x, y) and inward direction of the cross-section, u metres from the foot of the
    wall at x < 0, up that wall, over the vault and down the other wall."""
    if u <= WALL_U:
        return -HALF_WIDTH, WALL_FOOT_Y + u, 1.0, 0.0
    if u >= WALL_U + VAULT_U:
        return HALF_WIDTH, WALL_FOOT_Y + TOTAL_U - u, -1.0, 0.0
    theta = float(np.interp(u - WALL_U, _length, _theta))
    nx, ny = -math.cos(theta) / HALF_WIDTH, -math.sin(theta) / VAULT_RISE
    size = math.hypot(nx, ny)
    return HALF_WIDTH * math.cos(theta), SPRING_Y + VAULT_RISE * math.sin(theta), nx / size, ny / size


def settle(x, y, z):
    """How far the old masonry has moved inwards. Zero where the painted marks need a flat wall."""
    move = 0.05 * perlin(x, y, z, 0.27) + 0.022 * perlin(x, y, z, 0.9)
    move *= smoothstep(0.0, 1.6, END_Z - abs(z))
    if x > HALF_WIDTH - 0.5:
        beside = abs(z - MARKS["z"]) - MARKS["width"] / 2
        move *= max(smoothstep(0.3, 1.1, beside), smoothstep(3.4, 4.6, y))
    return move


def shell(u, z, out=0.0):
    x, y, nx, ny = profile(u)
    d = settle(x, y, z) + out
    return x + nx * d, y + ny * d, z


def side_wall(side):
    """Frame of a side wall: along z, up y, out towards the canal."""
    def frame(z, y, out):
        u = y - WALL_FOOT_Y
        return shell(u if side < 0 else TOTAL_U - u, z, out)
    return frame


def end_wall(end):
    """Frame of an end wall: along x, up y, out into the hall. `end` is the sign of its z."""
    def frame(x, y, out):
        edge = min(HALF_WIDTH - abs(x), (VAULT_RISE + SPRING_Y - y) * 0.5)
        if y > SPRING_Y:
            reach = math.hypot(x / HALF_WIDTH, (y - SPRING_Y) / VAULT_RISE)
            edge = min(edge, (1 - reach) * VAULT_RISE)
        move = 0.045 * perlin(x, y, end * 40, 0.3) + 0.02 * perlin(x, y, end * 40, 0.9)
        return x, y, end * (END_Z - move * smoothstep(0.0, 1.2, edge) - out)
    return frame


def canal_wall(side):
    """Frame of a canal wall: along z, up y, out over the canal."""
    def frame(z, y, out):
        move = 0.02 * perlin(side * 7, y, z, 0.5) + 0.01 * perlin(side * 7, y, z, 1.7)
        return side * (CANAL_X - out - move), y, z
    return frame


def bed_height(x, z):
    """Silt with a winding channel that keeps a little water in a drought. In the tunnels it
    evens out to BED_Y, the floor of the next zones."""
    centre = 1.15 * math.sin(z * 0.23 + 0.7) + 0.35 * perlin(0, 3, z, 0.3)
    deep = 0.34 + 0.05 * perlin(1, 9, z, 0.35)
    channel = smoothstep(0.95 + 0.25 * perlin(4, 0, z, 0.5), 0.1, abs(x - centre))
    bank = 0.1 * smoothstep(1.9, 3.0, abs(x))
    waves = 0.028 * perlin(x, 0, z, 0.55) + 0.02 * perlin(x, 0, z, 1.6)
    height = BED_Y + 0.025 + bank + waves - deep * channel
    return height + (BED_Y - height) * smoothstep(END_Z, TUNNEL_END_Z - 0.3, abs(z))


# --- Tints -------------------------------------------------------------------------------

STREAKS = [(side_wall(s)(z, y, 0), 0.34 + r, y - r) for s, z, y, r in SIDE_PIPES] + \
          [(end_wall(e)(x, y, 0), 0.34 + r, y - r) for e in (-1, 1) for x, y, r in END_PIPES]


def weather(p):
    """Tint of old masonry: blotches, damp below and shade in the corners of the hall. The
    materials add their own algae and soot, so this stays light."""
    x, y, z = map(float, p)
    shade = 0.92 + 0.1 * perlin(x, y, z, 0.24) + 0.1 * perlin(x, y, z, 0.95)
    line = 2.4 + 1.0 * perlin(x, 0, z, 0.42)
    damp = smoothstep(line, line - 1.7, y)
    shade *= 1 - 0.22 * damp
    shade *= 1 - 0.35 * smoothstep(0.9, 0.0, min(HALF_WIDTH - abs(x), 3) + END_Z - abs(z))
    return shade * (1 - 0.08 * damp), shade, shade * (1 - 0.1 * damp)


def shell_tint(p):
    """The weather, with shade beside ribs and mouldings and rust below the pipes."""
    x, y, z = map(float, p)
    tint = np.asarray(weather(p))
    ribs = [(r, PILASTER_HALF) for r in PILASTER_Z]
    if y > SPRING_Y - 0.8:
        ribs += [(r, CORBEL_HALF) for r in CORBEL_Z]
    if abs(z) < END_Z - 0.1:
        gap = min(abs(z - r) - half for r, half in ribs)
        tint = tint * (1 - 0.38 * smoothstep(0.5, 0.0, gap))
    if y < SPRING_Y:
        tint = tint * (1 - 0.35 * smoothstep(SPRING_Y - 0.9, SPRING_Y - 0.15, y))
        tint = tint * (1 - 0.3 * smoothstep(0.75, 0.3, y))
    for (sx, _, sz), width, top in STREAKS:
        away = math.hypot(x - sx, z - sz)
        if away < width and y < top + 0.1:
            wander = 0.75 + 0.5 * perlin(x * 6, y, z * 6, 0.8)
            strength = smoothstep(width, width * 0.25, away) * smoothstep(-1.5, top, y) * wander
            tint = tint * (1 - np.array([0.55, 0.68, 0.78]) * min(strength, 1.0))
    return tint


def mottled(level, rng, amount=0.12):
    """A tint factor for a single stone."""
    shade = level + rng.uniform(-amount, amount)
    return np.array([shade, shade * rng.uniform(0.96, 1.0), shade * rng.uniform(0.92, 1.0)])


# --- Parts of the hall -------------------------------------------------------------------

def arch_outline(a, foot, spring, radius, step=0.25):
    """An opening with straight sides and a round head, as a polygon in (along, up)."""
    head = [(a + radius * math.cos(t), spring + radius * math.sin(t))
            for t in spread(0, math.pi, step / radius)]
    return [(a + radius, foot)] + head + [(a - radius, foot)]


def circle_outline(a, b, radius, count=24):
    return [(a + radius * math.cos(2 * math.pi * i / count),
             b + radius * math.sin(2 * math.pi * i / count)) for i in range(count)]


def ragged_outline(a, b, width, height, rng):
    """The edge of missing brickwork in (along, up), stepped along the joints of the material."""
    lowest = round((b - height / 2 + WALL_FOOT_Y) / COURSE)
    rows = max(int(height / COURSE), 3)
    right, left = [], []
    first = last = a
    for i in range(rows):
        low = (lowest + i) * COURSE - WALL_FOOT_Y
        reach = width / 2 * math.sqrt(1 - ((i + 0.5) / rows * 2 - 1) ** 2)
        if i == 0 or rng.random() < 0.6:
            first = round((a - reach + rng.uniform(-0.1, 0.1)) / BRICK * 2) * BRICK / 2
        if i == 0 or rng.random() < 0.6:
            last = round((a + reach + rng.uniform(-0.1, 0.1)) / BRICK * 2) * BRICK / 2
        last = max(last, first + BRICK)
        right += [(last, low), (last, low + COURSE)]
        left += [(first, low), (first, low + COURSE)]
    loop = right + left[::-1]
    return [q for i, q in enumerate(loop) if math.dist(q, loop[i - 1]) > 1e-6]


def along_u(side, up):
    """The place on the cross-section `up` metres from the foot of the wall on that side."""
    return up if side < 0 else TOTAL_U - up


def streak_points(along, top):
    """Closer points below a pipe, so that the rust streak in the tint is drawn sharply."""
    return [(float(along + d), float(y)) for y in spread(WALL_FOOT_Y + 0.1, top, 0.3) for d in spread(-0.5, 0.5, 0.125)]


def below_pipe(pipes, along, y):
    return any(abs(along - a) < 0.6 and y < top for a, top in pipes)


def doorways(end):
    return [door for door in DOORWAYS if door["end"] == end]


def doorway_side(door):
    """One side of the hole for a doorway in the brickwork, from below the sill to behind the
    lintel: its distance from the middle, and heights."""
    return door["width"] / 2 + 2 * DOOR_GAP, [float(y) for y in spread(door["y"] - 0.1, door["y"] + door["height"] + 0.1, 0.25)]


def doorway_hole(door):
    half, heights = doorway_side(door)
    return [(door["x"] + half, y) for y in heights] + [(door["x"] - half, y) for y in heights[::-1]]


def build_shell(bays):
    """Walls, vault and end walls in one mesh, with openings for the arches."""
    part = Part("HallShell")
    rng = random.Random(3)
    step = 0.42
    stops = sorted([-END_Z, *PILASTER_Z, *CORBEL_Z, END_Z])
    lines_z = [-END_Z] + [float(z) for a, b in zip(stops, stops[1:]) for z in spread(a, b, step)[1:]]
    lines_u = [0.0] + [float(u) for a, b in ((0, WALL_U), (WALL_U, WALL_U + VAULT_U), (WALL_U + VAULT_U, TOTAL_U))
                       for u in spread(a, b, step)[1:]]

    holes = [[(along_u(side, y - WALL_FOOT_Y), z)
              for z, y in arch_outline(z0, WALL_FOOT_Y - 0.3, ARCH_SPRING_Y, ARCH_R)] for side, z0, _ in SIDE_ARCHES]
    for side, up0, z0, width, height in FALLEN:
        hole = [(along_u(side, up), z) for z, up in ragged_outline(z0, up0, width, height, rng)]
        holes.append(hole)
        fallen_bricks(bays(z0), hole)
    outline = [(u, -END_Z) for u in lines_u] + [(TOTAL_U, z) for z in lines_z[1:]] + \
              [(u, END_Z) for u in lines_u[::-1][1:]] + [(0.0, z) for z in lines_z[::-1][1:-1]]
    points = []
    for side in (-1, 1):
        pipes = [(z, y) for s, z, y, _ in SIDE_PIPES if s == side]
        points += [(along_u(side, y - WALL_FOOT_Y), z) for z0, top in pipes for z, y in streak_points(z0, top)]
        points += [(u, z) for u in lines_u[1:-1] if (u < TOTAL_U / 2) == (side < 0) for z in lines_z[1:-1]
                   if not below_pipe(pipes, z, WALL_FOOT_Y + min(u, TOTAL_U - u))]
    flat, triangles = triangulate(outline, holes, points)
    sheet(lambda z: part, [shell(u, z) for u, z in flat], triangles, "brick",
          lambda p: np.array([-p[0], SPRING_Y - p[1] if p[1] > SPRING_Y else 0, 0]), shell_tint)

    outline = [profile(u)[:2] for u in lines_u]
    inner = [(x * 0.98, y * 0.985 + 0.05) for x, y in outline]
    pipes = [(x, y) for x, y, _ in END_PIPES]
    points = [q for x0, top in pipes for q in streak_points(x0, top)]
    points += [(float(x), float(y)) for x in spread(-HALF_WIDTH, HALF_WIDTH, step)
               for y in spread(WALL_FOOT_Y, HALL["vault_apex_y"], step) if inside(inner, x, y) and not below_pipe(pipes, x, y)]
    holes = [arch_outline(0, WALL_FOOT_Y - 0.5, QUAY_Y, TUNNEL_R), circle_outline(0, OCULUS_Y, OCULUS_R)]
    for end in (-1, 1):
        frame = end_wall(end)
        flat, triangles = triangulate(outline, holes + [doorway_hole(door) for door in doorways(end)], points)
        sheet(lambda z: part, [frame(x, y, 0) for x, y in flat], triangles, "brick",
              lambda p, e=end: np.array([0, 0, -e]), shell_tint)
    return part


def fallen_bricks(part, hole):
    """The rough brickwork behind a hole in the face of the wall."""
    middle = np.mean(hole, axis=0)
    centre = np.array(shell(*middle))
    inwards = np.array(shell(*middle, 1.0)) - centre
    across, along = np.array(shell(middle[0] + 0.1, middle[1])) - centre, np.array([0, 0, 0.1])
    loop = hole + hole[:1]
    turn = math.copysign(1, sum(q[0] * r[1] - r[0] * q[1] for q, r in zip(loop, loop[1:])))
    for q, r in zip(loop, loop[1:]):
        quad = [shell(*q, 0.0), shell(*r, 0.0), shell(*r, -FALLEN_DEPTH - 0.025), shell(*q, -FALLEN_DEPTH - 0.025)]
        # The inner side of an edge is to the left of a loop that runs counter-clockwise.
        polygon(part, quad, "brick", turn * (across * (q[1] - r[1]) + along * (r[0] - q[0])), 0.7)
    us, zs = [q[0] for q in hole], [q[1] for q in hole]
    points = [(float(u), float(z)) for u in spread(min(us), max(us), 0.16) for z in spread(min(zs), max(zs), 0.16)
              if inside(hole, u, z) and min(math.dist(q, (u, z)) for q in hole) > 0.05]
    flat, triangles = triangulate(hole, [], points)
    sheet(lambda z: part, [shell(u, z, -FALLEN_DEPTH + 0.02 * perlin(u, 0, z, 3.1)) for u, z in flat], triangles,
          "brick", lambda p: inwards, lambda p: np.asarray(shell_tint(p)) * 0.5)


def rib(part, z0, section, u_values, seed, mirrored=1):
    """Brickwork swept over the vault. `section` lists (across, out) points of its profile."""
    rng = random.Random(seed)
    grid = []
    for u in u_values:
        x, y, *_ = profile(u)
        wave = 0.018 * perlin(x + z0, y, z0, 0.8)
        chips = {}
        row = []
        for across, out in section:
            if out > 0.05 and abs(across) > 0.1:
                # Both points of a bevel move together, every corner on its own.
                corner = (across > 0, out > 0.2)
                if corner not in chips:
                    chips[corner] = rng.uniform(0.0, 0.003) + (rng.uniform(0.01, 0.035) if rng.random() < 0.05 else 0)
                across -= math.copysign(chips[corner], across)
                out -= chips[corner] * 0.8
            row.append(shell(u, z0 + mirrored * across, out + (wave if out > 0 else 0)))
        grid.append(row)
    grid = np.array(grid)
    *_, nx, ny = profile(u_values[len(u_values) // 2])
    normals, bevels = [], []
    for j, ((a0, c0), (a1, c1)) in enumerate(zip(section, section[1:])):
        # The section runs from low to high `across`, so its outer side is to the left.
        facing = np.array([nx * (a1 - a0), ny * (a1 - a0), mirrored * (c0 - c1)])
        normals.append(strip_normals(grid[:, j:j + 2], lambda p: facing))
        bevels.append(math.hypot(a1 - a0, c1 - c0) < 0.035)
    for j, bevel in enumerate(bevels):
        shading = normals[j]
        if bevel:
            # Worn corners look round: the bevel goes over from one face to the other.
            shading = np.stack([normals[j - 1][:, 1], normals[j + 1][:, 0]], axis=1)
        strip(part, grid[:, j:j + 2], "brick", None, 0.8 if bevel else 0.95, shading)


def build_ribs(bays):
    pilaster = [(-0.45, -0.08), (-0.45, 0.108), (-0.443, 0.115), (-0.3, 0.115), (-0.3, 0.342), (-0.292, 0.35),
                (0.292, 0.35), (0.3, 0.342), (0.3, 0.115), (0.443, 0.115), (0.45, 0.108), (0.45, -0.08)]
    slim = [(-0.24, -0.08), (-0.24, 0.16), (-0.22, 0.18), (0.22, 0.18), (0.24, 0.16), (0.24, -0.08)]
    corner = [(-0.05, 0.2), (0.48, 0.2), (0.5, 0.18), (0.5, -0.08)]
    # From inside the footing, course by course where people pass and coarser above.
    lower = np.concatenate([spread(0.7, 3.1, 0.12)[:-1], spread(3.1, WALL_U, 0.3)])
    upper = spread(WALL_U, WALL_U + VAULT_U, 0.36)
    whole = [float(u) for u in np.concatenate([lower[:-1], upper[:-1], (TOTAL_U - lower)[::-1]])]
    vault = [float(u) for u in spread(WALL_U - 0.1, WALL_U + VAULT_U + 0.1, 0.5)]
    for i, z in enumerate(PILASTER_Z):
        rib(bays(z), z, pilaster, whole, 100 + i)
    for i, z in enumerate(CORBEL_Z):
        rib(bays(z), z, slim, vault, 200 + i)
    ends = [float(u) for u in np.concatenate([spread(0, WALL_U, 0.5)[:-1], spread(WALL_U, WALL_U + VAULT_U, 0.5)[:-1],
                                              spread(WALL_U + VAULT_U, TOTAL_U, 0.5)])]
    for end in (-1, 1):
        rib(bays(end * END_Z), end * END_Z, corner, ends, 300 + end, mirrored=-end)


def around(z, half, depth):
    """Plan of a projection from the wall: (along, out, direction in which a moulding grows)."""
    return [(z - half, 0.0, (-1, 1)), (z - half, depth, (-1, 1)),
            (z + half, depth, (1, 1)), (z + half, 0.0, (1, 1))]


def outside_gaps(start, stop, gaps):
    """What is left of a length between the gaps. Slivers beside a gap are dropped."""
    result = [(start, stop)]
    for low, high in gaps:
        left = []
        for a, b in result:
            if b <= low or a >= high:
                left.append((a, b))
            else:
                left += [(c, d) for c, d in ((a, low), (high, b)) if d - c > 0.05]
        result = left
    return result


def moulding(part_of, frame, plan, section, material, rng, level=0.95, shortest=0.8, longest=1.5, gaps=()):
    """A course of stones along a plan with mitred corners. `section` lists (out, up) from below.
    `gaps` are ranges along the plan that stay free."""
    groove, sunk = 0.007, 0.014
    for (a0, c0, d0), (a1, c1, d1) in zip(plan, plan[1:]):
        length = math.hypot(a1 - a0, c1 - c0)
        if length < 1e-6:
            continue
        straight = (0, 1) if abs(a1 - a0) > abs(c1 - c0) else (d0[0], 0)
        cuts = pieces(0.0, length, shortest, longest, rng) if length > longest else [0.0, length]
        for k, (s0, s1) in enumerate(zip(cuts, cuts[1:])):
            jitter = rng.uniform(-0.005, 0.005)
            tint = mottled(level, rng)
            for low, high in outside_gaps(s0, s1, [(g - a0, h - a0) for g, h in gaps]):
                first, last = k == 0 and low == s0, k == len(cuts) - 2 and high == s1
                stations = [(low, sunk, d0 if first else straight), (low + groove, 0.0, d0 if first else straight),
                            (high - groove, 0.0, d1 if last else straight), (high, sunk, d1 if last else straight)]
                if first:
                    stations = [(low, 0.0, d0)] + stations[2:]
                if last:
                    stations = stations[:-2] + [(high, 0.0, d1)]
                rows = []
                for s, inset, (da, dc) in stations:
                    t = s / length
                    a, c = a0 + (a1 - a0) * t, c0 + (c1 - c0) * t
                    rows.append([frame(a + da * (p - inset), b + jitter, c + dc * (p - inset) + (jitter if dc and p > 0 else 0))
                                 for p, b in section])
                rows = np.array(rows)
                part = part_of(float(rows[:, :, 2].mean()))
                ahead = np.array(frame(a0, section[0][1], 1.0)) - np.array(frame(a0, section[0][1], 0.0))
                sideways = np.array(frame(a0 + 1, section[0][1], 0.0)) - np.array(frame(a0, section[0][1], 0.0))
                outward = ahead * straight[1] + sideways * straight[0]
                for j in range(len(section) - 1):
                    (p0, b0), (p1, b1) = section[j], section[j + 1]
                    facing = outward * (b1 - b0) + np.array([0, 1, 0]) * -(p1 - p0)
                    strip(part, rows[:, j:j + 2], material, lambda p, f=facing: f, tint)


def build_string_course(bays):
    """Stone course at the springing, brick dentils under it, corbels, footings of the pilasters."""
    rng = random.Random(7)
    y = SPRING_Y
    course = [(-0.02, y - 0.17), (0.05, y - 0.15), (0.09, y - 0.07), (0.15, y - 0.05), (0.15, y + 0.06), (-0.04, y + 0.17)]
    footing = [(0.16, WALL_FOOT_Y), (0.14, QUAY_Y + 0.55)]
    cap = [(0.1, QUAY_Y + 0.55), (0.18, QUAY_Y + 0.56), (0.18, QUAY_Y + 0.65), (-0.03, QUAY_Y + 0.8)]
    corbel = [(-0.02, y - 0.95), (0.05, y - 0.88), (0.08, y - 0.68), (0.16, y - 0.6), (0.18, y - 0.4), (0.25, y - 0.32),
              (0.25, y - 0.17)]
    for side in (-1, 1):
        frame = side_wall(side)
        corner = END_Z - CORNER_HALF
        stops = sorted([(z, PILASTER_HALF, PILASTER_DEPTH) for z in PILASTER_Z] +
                       [(z, CORBEL_HALF, 0.18) for z in CORBEL_Z])
        plan = [(-END_Z, CORNER_DEPTH, (0, 1)), (-corner, CORNER_DEPTH, (1, 1)), (-corner, 0.0, (1, 1))]
        for stop in stops:
            plan += around(*stop)
        plan += [(corner, 0.0, (-1, 1)), (corner, CORNER_DEPTH, (-1, 1)), (END_Z, CORNER_DEPTH, (0, 1))]
        moulding(bays, frame, plan, course, "stone", rng)
        for z in PILASTER_Z:
            shape = around(z, PILASTER_HALF, PILASTER_DEPTH)
            moulding(bays, frame, shape, footing, "brick", rng, 0.85)
            moulding(bays, frame, shape, cap, "stone", rng, 0.85)
        for z in CORBEL_Z:
            moulding(bays, frame, around(z, CORBEL_HALF - 0.1, 0.0), corbel, "stone", rng, 0.9)
        for z in spread(-corner + 0.2, corner - 0.2, 0.25):
            if all(abs(z - stop) > half + 0.25 for stop, half, _ in stops) and rng.random() > 0.05:
                block(bays(z), frame, (z - 0.055, z + 0.055), (y - 0.33, y - 0.16), (-0.02, 0.07), "brick",
                      tint=mottled(0.85, rng))
    for end in (-1, 1):
        frame = end_wall(end)
        # The course ends in the jambs of the doorways that reach up through it.
        cut = [(door["x"], door["width"] / 2) for door in doorways(end)
               if door["y"] < y and door["y"] + door["height"] + DOOR_LINTEL > y - 0.33]
        moulding(bays, frame, [(-HALF_WIDTH, 0.0, (0, 1)), (HALF_WIDTH, 0.0, (0, 1))], course, "stone", rng,
                 gaps=[(x - half - 0.1, x + half + 0.1) for x, half in cut])
        for x in spread(-HALF_WIDTH + 0.4, HALF_WIDTH - 0.4, 0.25):
            tint = mottled(0.85, rng)
            if all(abs(x - middle) > half + DOOR_JAMBS[1] for middle, half in cut):
                block(bays(end * END_Z), frame, (x - 0.055, x + 0.055), (y - 0.33, y - 0.16), (-0.02, 0.07), "brick",
                      tint=tint)


def voussoirs(part, frame, a, b, radius, height, proud, rng, full=False, depth=0.24, pitch=COURSE, arc=None,
              closed=False):
    """A ring of bricks on edge around a round opening. `arc` is (start, sweep) of a part of it."""
    start, sweep = arc or (0.0, 2 * math.pi if full else math.pi)
    count = int(round(sweep * radius / pitch))
    joint = 0.004 / radius
    for i in range(count):
        t0, t1 = start + sweep * i / count + joint, start + sweep * (i + 1) / count - joint
        shift = rng.uniform(-0.007, 0.007)

        def place(t, r, out):
            return frame(a + r * math.cos(t), b + r * math.sin(t), out)

        # The chamfer is given in metres, so the angle is scaled to metres as well.
        scale = radius + height / 2
        block(part, lambda s, r, out: place(s / scale, r, out), (t0 * scale, t1 * scale),
              (radius - 0.012 + shift, radius + height + shift), (-depth, proud + rng.uniform(-0.008, 0.008)),
              "brick", 0.008, mottled(0.85, rng, 0.17), closed)


def reveal(part, frame, path, inner, facing_to, tint=0.8, front=0.0):
    """The sides of an opening, from `front`, normally the wall surface, back to `inner` (negative)."""
    rows = [[frame(a, b, out) for a, b in path] for out in (front, inner * 0.5, inner)]
    target = np.array(frame(*facing_to, inner * 0.5))
    fade = {tuple(np.round(p, 5)): f for row, f in zip(rows, (1.0, 0.75, 0.5)) for p in row}
    strip(part, rows, "brick", lambda p: target - p,
          lambda p: np.asarray(weather(p)) * tint * fade[tuple(np.round(p, 5))])


def bar(part, frame, corners, size):
    """A straight square iron bar between two points (along, up, out)."""
    start, stop = (np.array(frame(*c)) for c in corners)
    axis = unit(stop - start)
    helper = np.array([0.0, 1.0, 0.0]) if abs(axis[1]) < 0.9 else np.array([1.0, 0.0, 0.0])
    u = unit(np.cross(axis, helper)) * size / 2
    v = unit(np.cross(axis, u)) * size / 2
    ring = [u + v, u - v, -u - v, -u + v]
    for i in range(4):
        p, q = ring[i], ring[(i + 1) % 4]
        polygon(part, [start + p, start + q, stop + q, stop + p], "iron", p + q, 0.9)


def build_side_arches(bays):
    rng = random.Random(21)
    for side, z, filling in SIDE_ARCHES:
        part, frame = bays(z), side_wall(side)
        opening = arch_outline(z, WALL_FOOT_Y, ARCH_SPRING_Y, ARCH_R)
        inner = -0.27 if filling == "bricks" else -0.7
        reveal(part, frame, opening, inner - 0.03, (z, 1.5))
        voussoirs(part, frame, z, ARCH_SPRING_Y, ARCH_R, 0.24, 0.045, rng)
        voussoirs(part, frame, z, ARCH_SPRING_Y, ARCH_R + 0.25, 0.115, 0.025, rng, pitch=0.23)
        for s in (-1, 1):
            block(part, frame, tuple(sorted((z + s * (ARCH_R - 0.05), z + s * (ARCH_R + 0.38)))),
                  (ARCH_SPRING_Y - 0.17, ARCH_SPRING_Y), (-0.2, 0.07), "stone", 0.012, mottled(0.85, rng))
        block(part, frame, (z - ARCH_R - 0.02, z + ARCH_R + 0.02), (WALL_FOOT_Y, QUAY_Y + 0.05), (-0.75, 0.05),
              "stone", 0.015, mottled(0.7, rng))
        toward = np.array(frame(z, 1, 1)) - np.array(frame(z, 1, 0))
        if filling == "bricks":
            points = [(float(a), float(b)) for a in spread(z - ARCH_R, z + ARCH_R, 0.3)
                      for b in spread(0.3, ARCH_SPRING_Y + ARCH_R, 0.3) if inside(opening, a, b)]
            flat, triangles = triangulate(opening, [], [q for q in points if abs(q[0] - z) < ARCH_R - 0.05])
            sheet(bays, [frame(a, b, inner + 0.02 + 0.03 * perlin(a, b, side * 5, 1.1)) for a, b in flat], triangles,
                  "brick", lambda p, t=toward: t,
                  lambda p: np.asarray(weather(p)) * (0.62 + 0.2 * perlin(*p, 1.4)))
        else:
            polygon(part, [frame(a, b, inner + 0.01) for a, b in opening], "darkness", toward, 1.0)
            for k in range(1, 12):
                a = z - ARCH_R + 2 * ARCH_R * k / 12
                top = ARCH_SPRING_Y + math.sqrt(ARCH_R ** 2 - (a - z) ** 2)
                bar(part, frame, ((a, QUAY_Y, -0.12), (a, top, -0.12)), 0.038)
            for b in (QUAY_Y + 0.35, 1.25, ARCH_SPRING_Y):
                bar(part, frame, ((z - ARCH_R, b, -0.095), (z + ARCH_R, b, -0.09)), 0.055)


def tube(part, centre, axis, stations, material, sides=16, tint=1.0):
    """A round surface along an axis. `stations` lists (distance, radius) and may fold back."""
    axis = unit(np.asarray(axis, dtype=float))
    helper = np.array([0.0, 1.0, 0.0]) if abs(axis[1]) < 0.9 else np.array([1.0, 0.0, 0.0])
    u = unit(np.cross(axis, helper))
    v = np.cross(axis, u)
    turns = np.linspace(0, 2 * math.pi, sides + 1)
    for (d0, r0), (d1, r1) in zip(stations, stations[1:]):
        rows = [[np.asarray(centre) + axis * d + (u * math.cos(t) + v * math.sin(t)) * r for t in turns]
                for d, r in ((d0, r0), (d1, r1))]

        def facing(p, dd=d1 - d0, dr=r1 - r0):
            radial = unit(p - centre - axis * np.dot(p - centre, axis))
            return radial * dd - axis * dr

        strip(part, rows, material, facing, tint)


def build_pipes(bays):
    """Iron outfall pipes with a flange against the wall, and two downpipes."""
    places = [(side_wall(s), z, y, r) for s, z, y, r in SIDE_PIPES] + \
             [(end_wall(e), x, y, r) for e in (-1, 1) for x, y, r in END_PIPES]
    for frame, a, b, r in places:
        centre = np.array(frame(a, b, 0))
        axis = np.array(frame(a, b, 1)) - centre
        part = bays(centre[2])
        tube(part, centre, axis, [(-0.05, r + 0.09), (0.045, r + 0.09), (0.045, r + 0.012), (0.24, r + 0.012),
                                  (0.24, r + 0.03), (0.3, r + 0.03), (0.3, r - 0.015), (0.04, r - 0.015)], "iron")
        turns = [2 * math.pi * i / 16 for i in range(16)]
        polygon(part, [frame(a + r * math.cos(t), b + r * math.sin(t), 0.06) for t in turns], "darkness", axis, 1.0)
        for i in range(6):
            t = math.pi * (i + 0.5) / 3
            ca, cb = a + (r + 0.052) * math.cos(t), b + (r + 0.052) * math.sin(t)
            block(part, frame, (ca - 0.013, ca + 0.013), (cb - 0.013, cb + 0.013), (0.04, 0.062), "iron")
    for side, z in ((1, 12.15), (-1, -12.15)):
        frame = side_wall(side)
        foot = np.array(frame(z, QUAY_Y + 0.12, 0.13))
        tube(bays(z), foot, (0, 1, 0), [(0.0, 0.062), (SPRING_Y - 0.75, 0.062)], "iron", 12)
        for y in (0.7, 2.3, 3.9, 5.3):
            tube(bays(z), np.array(frame(z, y, 0.13)), (0, 1, 0),
                 [(0, 0.06), (0, 0.082), (0.07, 0.082), (0.07, 0.06)], "iron", 12)
            block(bays(z), frame, (z - 0.05, z + 0.05), (y + 0.01, y + 0.06), (-0.05, 0.09), "iron")
        top = np.array(frame(z, SPRING_Y - 0.65, 0.13))
        tube(bays(z), top, (0, 1, 0), [(0, 0.06), (0.16, 0.14), (0.3, 0.14), (0.3, 0.12), (0.16, 0.1)], "iron", 12)


def build_quays(bays):
    """Coping stones with worn edges, and paving up to the walls. The material lays the slabs."""
    rng = random.Random(33)
    back = CANAL_X + 0.52
    under_wall = 0.1  # the paving runs in under the walls, which are not straight
    for side in (-1, 1):
        cuts = pieces(-END_Z - under_wall, END_Z + under_wall, 1.0, 1.7, rng)
        for z0, z1 in zip(cuts, cuts[1:]):
            tint = mottled(0.86, rng, 0.1)
            lift, push = rng.uniform(-0.006, 0.004), rng.uniform(-0.012, 0.012)
            rows = []
            stations = [z0, z0 + 0.012] + [float(z) for z in spread(z0 + 0.012, z1 - 0.012, 0.2)[1:-1]] + [z1 - 0.012, z1]
            for k, z in enumerate(stations):
                worn = 0.035 + 0.012 * perlin(side * 3, 0, z, 1.3)
                if k in (0, len(stations) - 1):
                    # The bottom of the joint is the same for both neighbours.
                    sunk, x, y = 0.022, CANAL_X - 0.02, QUAY_Y - 0.022
                else:
                    sunk, x, y = 0.0, CANAL_X - 0.045 + push, QUAY_Y + lift
                    worn += rng.uniform(0.02, 0.05) if rng.random() < 0.12 else 0
                    worn += 0.02 if k in (1, len(stations) - 2) else 0
                row = [(back + 0.01, QUAY_Y - 0.035), (back - 0.014, y), (x + worn * 1.5, y),
                       (x + worn * 0.45, y - worn * 0.3), (x, y - worn),
                       (x, 0.055 + sunk), (x + 0.012, 0.043 + sunk), (CANAL_X + 0.06, 0.043 + sunk)]
                rows.append([(side * px, py, z) for px, py in row])
            rows = np.array(rows)
            dark = {round(z0, 4), round(z1, 4)}

            def colour(p, t=tint, d=dark):
                shade = 0.4 if round(float(p[2]), 4) in d else 1.0
                return floor_tint(p) * t * shade

            part = bays((z0 + z1) / 2)
            strip(part, rows[:, 0:2], "stone", lambda p: np.array([0, 1, 0]), colour)
            strip(part, rows[:, 1:3], "stone", lambda p: np.array([0, 1, 0]), colour)
            strip(part, rows[:, 2:6], "stone", lambda p, s=side: np.array([-s, 0.5, 0]), colour)
            strip(part, rows[:, 5:8], "stone", lambda p, s=side: np.array([-s * 0.3, -1, 0]), colour)

        # The first column goes down behind the coping, which leaves a joint and no gap.
        xs = np.concatenate([[back - 0.03], spread(back - 0.005, HALF_WIDTH + under_wall, 0.45)])
        zs = spread(-END_Z - under_wall, END_Z + under_wall, 0.45)
        points = [(side * float(x), paving_height(side * x, z) - (0.05 if x < back - 0.01 else 0), float(z))
                  for z in zs for x in xs]
        sheet(bays, points, grid_triangles(len(zs), len(xs)), "stone", lambda p: np.array([0, 1, 0]), floor_tint)


def paving_height(x, z):
    """The paving has settled by up to a centimetre."""
    return QUAY_Y - 0.003 + 0.008 * perlin(x, 0, z, 0.5) + 0.005 * perlin(x, 0, z, 1.4)


def grid_triangles(rows, columns):
    result = []
    for i in range(rows - 1):
        for j in range(columns - 1):
            a, b = i * columns + j, (i + 1) * columns + j
            result += [(a, a + 1, b + 1), (a, b + 1, b)]
    return result


def floor_tint(p):
    """Tint of the paving: dirty at the walls, wet at the edge of the canal."""
    x, y, z = map(float, p)
    shade = 0.9 + 0.12 * perlin(x, 0, z, 0.35) + 0.08 * perlin(x, 0, z, 1.3)
    shade *= 1 - 0.4 * smoothstep(1.3, 0.1, HALF_WIDTH - abs(x))
    shade *= 1 - 0.2 * smoothstep(1.0, 0.1, abs(x) - CANAL_X) * (0.8 + 0.4 * perlin(x, 0, z, 0.7))
    return np.full(3, shade * (1 - 0.3 * smoothstep(1.0, 0.0, END_Z - abs(z))))


def build_canal(bays, beds, tunnels):
    """Brick canal walls with drains, the silt bed, stairs, mooring rings and loose bricks."""
    rng = random.Random(55)
    lines_y = [CANAL_FOOT_Y, -1.6, -1.3, -1.0, -0.7, -0.4, -0.15, 0.02, 0.1]
    lines_z = [float(z) for z in spread(-END_Z, END_Z, 0.4)]
    outline = [(z, lines_y[0]) for z in lines_z] + [(END_Z, y) for y in lines_y[1:]] + \
              [(z, lines_y[-1]) for z in lines_z[::-1][1:]] + [(-END_Z, y) for y in lines_y[::-1][1:-1]]
    for side in (-1, 1):
        frame = canal_wall(side)
        drains = [z for s, z in CULVERTS if s == side]
        flat, triangles = triangulate(outline, [circle_outline(z, CULVERT_Y, CULVERT_R, 16) for z in drains],
                                      [(z, y) for z in lines_z[1:-1] for y in lines_y[1:-1]])
        toward = np.array([-side, 0, 0])
        sheet(bays, [frame(z, y, 0) for z, y in flat], triangles, "brick", lambda p, t=toward: t)
        for z in drains:
            ring = circle_outline(z, CULVERT_Y, CULVERT_R, 16)
            reveal(bays(z), frame, ring + ring[:1], -0.6, (z, CULVERT_Y))
            polygon(bays(z), [frame(a, b, -0.59) for a, b in ring], "darkness", toward, 1.0)
            voussoirs(bays(z), frame, z, CULVERT_Y, CULVERT_R, 0.18, 0.03, rng, full=True)
        for z in RINGS_Z:
            mooring_ring(bays(z), side, z)

    def part_of(z):
        return beds(z) if abs(z) < END_Z else tunnels[int(math.copysign(1, z))]

    xs = spread(-CANAL_X - 0.06, CANAL_X + 0.06, 0.24)
    zs = np.concatenate([spread(-TUNNEL_END_Z, -END_Z, 0.4)[:-1], spread(-END_Z, END_Z, 0.32)[:-1],
                         spread(END_Z, TUNNEL_END_Z, 0.4)])
    points = [(float(x), bed_height(x, z), float(z)) for z in zs for x in xs]

    def silt_tint(p):
        x, y, z = map(float, p)
        shade = 0.85 + 0.15 * perlin(x, 0, z, 0.8) - 0.35 * smoothstep(BED_Y - 0.03, BED_Y - 0.3, y)
        return np.full(3, shade * depth_shade(z))

    sheet(part_of, points, grid_triangles(len(zs), len(xs)), "silt", lambda p: np.array([0, 1, 0]), silt_tint)

    for _ in range(90):
        side, z = rng.choice((-1, 1)), rng.uniform(-END_Z + 0.5, END_Z - 0.5)
        x = side * (2.8 - abs(rng.gauss(0, 0.8)))
        if abs(x) > 2.85 or any(s * x > CANAL_X - STAIR_WIDTH - 0.2 and abs(z - top - d * 1.7) < 2.2 for s, top, d in STAIRS):
            continue
        loose_brick(bays(z), x, bed_height(x, z), z, rng)
    for side, top, direction in STAIRS:
        stairs(bays(top), side, top, direction, rng)


def depth_shade(z):
    """The tunnels are a little darker than the hall."""
    return 1 - 0.35 * smoothstep(END_Z - 0.2, TUNNEL_END_Z - 0.4, abs(z))


def loose_brick(part, x, y, z, rng):
    turn, lean, roll = rng.uniform(0, math.pi), rng.uniform(-0.35, 0.35), rng.uniform(-0.3, 0.3)
    half = [0.125 * rng.uniform(0.45, 1.0), 0.06, 0.036]
    along = np.array([math.cos(turn) * math.cos(lean), math.sin(lean), math.sin(turn) * math.cos(lean)])
    across = unit(np.cross(along, [math.sin(roll), math.cos(roll), 0]))
    up = np.cross(across, along)
    up = up if up[1] > 0 else -up
    centre = np.array([x, y + rng.uniform(-0.005, 0.03), z])
    block(part, lambda a, b, c: centre + along * a + across * b + up * c, (-half[0], half[0]), (-half[1], half[1]),
          (-half[2], half[2]), "brick", 0.008, mottled(0.9, rng, 0.1))


def mooring_ring(part, side, z):
    """An iron ring hanging from an eye in the face of the coping."""
    x, y = side * (CANAL_X - 0.05), 0.17
    axis = np.array([-side, 0, 0])
    eye = [(-0.02, 0.05), (0.018, 0.05), (0.018, 0.018), (0.075, 0.018), (0.075, 0.0)]
    tube(part, np.array([x, y, z]), axis, eye, "iron", 10)
    major, minor = 0.105, 0.014
    centre = np.array([x - side * 0.05, y - major + 0.005, z])
    rows = [[centre + np.array([-side * minor * math.sin(b), 0, 0]) +
             np.array([0, math.cos(a), math.sin(a)]) * (major + minor * math.cos(b))
             for b in np.linspace(0, 2 * math.pi, 7)] for a in np.linspace(0, 2 * math.pi, 19)]

    def facing(p):
        spoke = np.array([0, p[1] - centre[1], p[2] - centre[2]])
        return p - centre - unit(spoke) * major

    strip(part, rows, "iron", facing, 0.9)


def stairs(part, side, top, direction, rng):
    """Stone steps along the quay wall, on a brick base, from the quay down to the silt."""
    rise = (QUAY_Y - BED_Y) / (STAIR_STEPS + 1)
    outer = CANAL_X - STAIR_WIDTH
    edge = top
    for k in range(STAIR_STEPS):
        y = QUAY_Y - rise * (k + 1)
        run = STAIR_LANDING if k == 0 else STAIR_TREAD
        a, b = edge, edge + direction * run
        worn = 0.012 + rng.uniform(0, 0.01)
        zs = [a - direction * 0.03, b - direction * worn * 1.5, b, b]
        ys = [y, y, y - worn, y - 0.13]
        rows = []
        for x in spread(outer - 0.03, CANAL_X + 0.03, 0.15):
            dip = 0.014 * math.sin(math.pi * min(max((x - outer) / STAIR_WIDTH, 0), 1)) if k else 0.0
            rows.append([(side * x, py - (dip if i in (1, 2) else 0), pz) for i, (py, pz) in enumerate(zip(ys, zs))])
        rows = np.array(rows)
        tint = mottled(0.82, rng, 0.08)
        strip(part, rows[:, 0:2], "stone", lambda p: np.array([0, 1, 0]), tint)
        strip(part, rows[:, 1:3], "stone", lambda p: np.array([0, 1, direction]), tint)
        strip(part, rows[:, 2:4], "stone", lambda p: np.array([0, 0, direction]), tint)
        polygon(part, rows[0], "stone", np.array([-side, 0, 0]), tint)
        polygon(part, [rows[0][0], rows[0][3], (side * (outer - 0.03), y - 0.13, zs[0])], "stone",
                np.array([-side, 0, 0]), tint)
        polygon(part, [(side * outer, y - 0.13, b - direction * 0.03), (side * CANAL_X, y - 0.13, b - direction * 0.03),
                       (side * CANAL_X, y - rise - 0.02, b - direction * 0.03),
                       (side * outer, y - rise - 0.02, b - direction * 0.03)], "brick", np.array([0, 0, direction]), 0.7)
        start = a - direction * 0.03 if k else a
        polygon(part, [(side * outer, y - 0.13, start), (side * outer, y - 0.13, b - direction * 0.03),
                       (side * outer, CANAL_FOOT_Y, b - direction * 0.03), (side * outer, CANAL_FOOT_Y, start)],
                "brick", np.array([-side, 0, 0]), 0.85)
        edge = b
    landing, back, behind = QUAY_Y - rise, top - direction * 0.03, np.array([0, 0, -direction])
    polygon(part, [(side * (outer - 0.03), landing, back), (side * CANAL_X, landing, back),
                   (side * CANAL_X, landing - 0.13, back), (side * (outer - 0.03), landing - 0.13, back)],
            "stone", behind, 0.8)
    polygon(part, [(side * outer, CANAL_FOOT_Y, top), (side * CANAL_X, CANAL_FOOT_Y, top),
                   (side * CANAL_X, landing - 0.12, top), (side * outer, landing - 0.12, top)],
            "brick", behind, 0.85)


def build_ends(bays, tunnels):
    """Tunnel mouths, the open tunnels behind them and a barred round vent above each. People
    come out of the tunnels, so the stones that stand out from the tunnel wall are closed."""
    rng = random.Random(77)
    for end in (-1, 1):
        part, frame, tunnel = bays(end * END_Z), end_wall(end), tunnels[end]
        toward = np.array([0, 0, -end])

        path = [(q[0], q[1]) for q in arch_outline(0, QUAY_Y, QUAY_Y, TUNNEL_R)][1:-1]
        path = [(TUNNEL_R, y) for y in (CANAL_FOOT_Y, -1.2, -0.5)] + path + [(-TUNNEL_R, y) for y in (-0.5, -1.2, CANAL_FOOT_Y)]
        # The first row stands behind the bricks and stones around the mouth, so that no light
        # comes through their joints.
        rows = [[frame(x, y, 0.1) if y >= QUAY_Y else (x, y, end * (END_Z - 0.04)) for x, y in path]]
        for depth in spread(0, HALL["tunnel_depth"], 0.5):
            row = []
            for x, y in path:
                # Both ends have the exact outline, so that nothing gapes where the next zone joins.
                even = smoothstep(0, 0.5, depth) * smoothstep(0, 0.5, HALL["tunnel_depth"] - depth)
                bump = 0.035 * perlin(x, y, end * (END_Z + depth), 0.7) * even
                spoke = unit(np.array([x, max(y - QUAY_Y, 0)]))
                start = frame(x, y, 0)[2] if y >= WALL_FOOT_Y else end * END_Z
                z = start if depth == 0 else end * (END_Z + depth)
                row.append((x - spoke[0] * bump, y - spoke[1] * bump, z))
            rows.append(row)

        def tunnel_tint(p, e=end):
            return np.asarray(weather((p[0], p[1], e * 15.0))) * depth_shade(p[2])

        strip(tunnel, rows, "brick", lambda p: np.array([-p[0], QUAY_Y - p[1], 0]), tunnel_tint)
        # The face of the wall around the arch, seen from the next zone: its blocks have no round edge.
        x, y = TUNNEL_FACE_X, TUNNEL_FACE_Y
        flat, triangles = triangulate(path + [(-x, CANAL_FOOT_Y), (-x, y), (x, y), (x, CANAL_FOOT_Y)], [], [])
        sheet(lambda z, t=tunnel: t, [(a, b, end * TUNNEL_END_Z) for a, b in flat], triangles, "brick",
              lambda p, t=toward: -t, tunnel_tint)

        # Every ring has as many bricks as the inner one, so that the joints run through.
        courses = math.pi * TUNNEL_R / COURSE
        voussoirs(part, frame, 0, QUAY_Y, TUNNEL_R, BRICK - 0.01, 0.12, rng, depth=0.35, closed=True)
        voussoirs(part, frame, 0, QUAY_Y, TUNNEL_R + BRICK, BRICK - 0.01, 0.07, rng,
                  pitch=math.pi * (TUNNEL_R + BRICK) / courses)
        block(part, lambda a, r, c: frame(a * (0.75 + 0.35 * (r - TUNNEL_R)), QUAY_Y + r, c), (-0.17, 0.17),
              (TUNNEL_R - 0.05, TUNNEL_R + 0.62), (-0.35, 0.19), "stone", 0.02, mottled(0.8, rng), closed=True)
        for side in (-1, 1):
            # Dressed stones of the jambs, long and short by turns.
            cuts = pieces(CANAL_FOOT_Y, QUAY_Y - 0.2, 0.3, 0.4, rng)
            for i, (y0, y1) in enumerate(zip(cuts, cuts[1:])):
                block(part, lambda a, b, c, s=side: (s * a, b, end * (END_Z - c)), (TUNNEL_R - 0.03, CANAL_X + 0.05),
                      (y0 + 0.004, y1 - 0.004), (-0.3 - 0.2 * (i % 2), 0.05), "stone", 0.012, mottled(0.8, rng),
                      closed=True)
            polygon(part, [(side * x, y, end * END_Z) for x, y in (
                (TUNNEL_R, CANAL_FOOT_Y), (CANAL_X + 0.1, CANAL_FOOT_Y), (CANAL_X + 0.1, QUAY_Y), (TUNNEL_R, QUAY_Y))],
                "brick", toward, 0.4)
            block(part, lambda a, b, c, s=side: (s * a, b, end * (END_Z - c)), (TUNNEL_R - 0.08, TUNNEL_R + 0.72),
                  (QUAY_Y - 0.2, QUAY_Y + 0.06), (-0.5, 0.17), "stone", 0.018, mottled(0.8, rng), closed=True)

        ring = circle_outline(0, OCULUS_Y, OCULUS_R)
        reveal(part, frame, ring + ring[:1], -0.8, (0, OCULUS_Y))
        polygon(part, [frame(a, b, -0.78) for a, b in ring], "darkness", toward, 1.0)
        voussoirs(part, frame, 0, OCULUS_Y, OCULUS_R, 0.24, 0.06, rng, full=True)
        voussoirs(part, frame, 0, OCULUS_Y, OCULUS_R + 0.25, 0.115, 0.035, rng, full=True, pitch=0.23)
        for k in range(1, 6):
            a = -OCULUS_R + 2 * OCULUS_R * k / 6
            reach = math.sqrt(OCULUS_R ** 2 - a ** 2)
            bar(part, frame, ((a, OCULUS_Y - reach, -0.12), (a, OCULUS_Y + reach, -0.12)), 0.05)
        for b in (-0.4, 0.4):
            reach = math.sqrt(OCULUS_R ** 2 - b ** 2)
            bar(part, frame, ((-reach, OCULUS_Y + b, -0.09), (reach, OCULUS_Y + b, -0.08)), 0.06)


def build_bricked_up(part):
    """What stays of the old opening: everything but the bricks that close it."""
    door, rng = BRICKED_UP, random.Random(92)
    end, middle, half = door["end"], door["x"], door["width"] / 2 + DOOR_GAP
    frame, foot, top = end_wall(end), door["y"], door["y"] + door["height"] + DOOR_GAP
    edge, heights = doorway_side(door)

    def through(a, b, out):
        return frame(a, b, out) if out > -DOOR_DEPTH else (a, b, end * (END_Z + DOOR_DEPTH))

    def plain(a, b, out):
        return a, b, end * (END_Z - out)

    for side in (-1, 1):
        reveal(part, through, [(middle + side * edge, y) for y in heights], -DOOR_DEPTH,
               (middle, foot + door["height"] / 2), 0.65)
        strip(part, [[through(middle + side * a, y, -DOOR_DEPTH) for y in heights] for a in (edge, edge + 0.15)],
              "brick", lambda p: np.array([0, 0, end]), 0.5)
    # The slab of the floor, and in front of it the sill: bricks on edge, as good as flush with the wall.
    block(part, through, (middle - half - 0.05, middle + half + 0.05), (foot - DOOR_SILL, foot - 0.005),
          (-DOOR_DEPTH, -0.12), "stone", 0.0, mottled(0.7, rng), closed=True)
    count = 2 * round((edge + 0.06) / COURSE) + 1
    for a in spread(middle - edge - 0.06, middle + edge + 0.06, 2 * (edge + 0.06) / count)[:-1]:
        block(part, plain, (a + 0.003, a + 2 * (edge + 0.06) / count - 0.003), (foot - 0.125, foot - 0.005),
              (-0.2, 0.012 + rng.uniform(-0.005, 0.005)), "brick", 0.006, mottled(0.72, rng, 0.14))
    # Mortar in the joints between them.
    block(part, plain, (middle - edge - 0.06, middle + edge + 0.06), (foot - 0.125, foot - 0.008), (-0.2, 0.003),
          "stone", 0.0, mottled(0.6, rng), closed=True)
    # A plain slab closes the wall above the opening behind the joints of the arch.
    block(part, through, (middle - half - 0.1, middle + half + 0.1), (top, top + 0.2), (-DOOR_DEPTH, -0.16),
          "brick", 0.0, mottled(0.6, rng), closed=True)
    reach = edge + 0.09
    count = round(2 * reach / COURSE)

    def leaning(a, b, out):
        return frame(middle + (a - middle) * (1 + BRICKED_UP_SPLAY * (b - top)), b, out)

    for i in range(count):
        low = middle - reach + 2 * reach * i / count
        block(part, leaning, (low + 0.003, low + 2 * reach / count - 0.003),
              (top, top + BRICKED_UP_ARCH + rng.uniform(-0.007, 0.007)), (-0.22, 0.02 + rng.uniform(-0.007, 0.007)),
              "brick", 0.007, mottled(0.8, rng, 0.17), closed=True)


def build_doorways(bays):
    """Doorways right through the end walls: stone sill, jambs and lintel, brick sides behind."""
    rng = random.Random(91)
    for door in (d for d in DOORWAYS if d is not BRICKED_UP):
        end, middle, half = door["end"], door["x"], door["width"] / 2 + DOOR_GAP
        part, frame = bays(end * END_Z), end_wall(end)
        foot, top = door["y"], door["y"] + door["height"] + DOOR_GAP

        def through(a, b, out, face=frame, e=end):
            """Follows the face of the wall and is even at the back, where the next zone joins."""
            return face(a, b, out) if out > -DOOR_DEPTH else (a, b, e * (END_Z + DOOR_DEPTH))

        # Boards of a landing lie on the front edge of the sill, so its top is a little lower.
        block(part, lambda a, b, c, e=end: (a, b, e * (END_Z - c)), (middle - half - 0.05, middle + half + 0.05),
              (foot - DOOR_SILL, foot - 0.005), (-DOOR_DEPTH, 0.08), "stone", 0.01, mottled(0.8, rng), closed=True)
        for side in (-1, 1):
            edge, heights = doorway_side(door)
            reveal(part, through, [(middle + side * edge, y) for y in heights], -DOOR_DEPTH,
                   (middle, foot + door["height"] / 2), 1.0, front=0.15)
            # The end of the brick side, seen from the next zone where its opening is wider.
            strip(part, [[through(middle + side * a, y, -DOOR_DEPTH) for y in heights] for a in (edge, edge + 0.15)],
                  "brick", lambda p, e=end: np.array([0, 0, e]), 0.5)
            cuts = pieces(foot - DOOR_SILL, top, 0.24, 0.42, rng)
            for i, (y0, y1) in enumerate(zip(cuts, cuts[1:])):
                block(part, lambda a, b, c, s=side: frame(middle + s * a, b, c), (half, half + DOOR_JAMBS[i % 2]),
                      (y0 + 0.004, y1 - 0.004), (-0.32 + 0.12 * (i % 2), 0.17), "stone", 0.012, mottled(0.85, rng),
                      closed=True)
        reach = half + 0.32
        block(part, through, (middle - reach, middle + reach), (top, top + DOOR_LINTEL),
              (-DOOR_DEPTH, 0.19), "stone", 0.015, mottled(0.85, rng), closed=True)
        if end < 0:
            # Boards and a sailcloth hide these two, see props/boarding.py. An arch would show above them.
            continue
        # A flat arch of bricks takes the load off the lintel.
        rise = 0.2
        radius = (half ** 2 + rise ** 2) / (2 * rise)
        spread_angle = math.asin(half / radius)
        voussoirs(part, frame, middle, top + DOOR_LINTEL + rise - radius, radius, 0.24, 0.03, rng,
                  arc=(math.pi / 2 - spread_angle, 2 * spread_angle))


def build():
    bay_parts = [Part(f"HallBay{i + 1}") for i in range(BAYS)]
    bed_parts = [Part(f"CanalBed{i + 1}") for i in range(BAYS)]
    tunnels = {-1: Part("TunnelMinusZ"), 1: Part("TunnelPlusZ")}

    def index(z):
        return min(max(int((z + END_Z) // BAY), 0), BAYS - 1)

    def bays(z):
        return bay_parts[index(z)]

    shell_part = build_shell(bays)
    build_ribs(bays)
    build_string_course(bays)
    build_side_arches(bays)
    build_pipes(bays)
    build_quays(bays)
    build_canal(bays, lambda z: bed_parts[index(z)], tunnels)
    build_ends(bays, tunnels)
    build_doorways(bays)
    # On its own, because it also gets the light of the corridor behind it, see STATION_LAMPS_PER_MESH.
    bricked_up = Part("BrickedUpOpening")
    build_bricked_up(bricked_up)

    total = 0
    for part in [shell_part, *bay_parts, *bed_parts, *tunnels.values(), bricked_up]:
        part.build()
        triangles = sum(len(face) - 2 for face in part.faces)
        total += triangles
        print(f"[poltva] {part.name}: {triangles} triangles, {len(part.materials)} materials")
    print(f"[poltva] hall_structure: {total} triangles")
    common.split_for_lamps()
    common.export("hall_structure.glb")


common.run(build)
