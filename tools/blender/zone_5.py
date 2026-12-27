"""The walled-up passage, zone 5: the Masons' brickwork with its crawl hole, the old drain behind
it with two deep pools and the sunken stretch between them, the ford, which even a drought leaves
under water, and the shaft and the corridor that lead back to the hall. The way back, way_back.py,
ends in an opening high above that corridor; the shaft below its mouth is made here.

The blocks of level/zones/zone_5_passage.tscn are the solid ground. All sizes come from there, and
what is seen lies at their surface. Most of the passage is under water in the working state, so
its walls carry slime and the lines of the water, and the bed is covered with silt.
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
import zone_blocks  # noqa: E402
from props import geo  # noqa: E402
from props.geo import Frame, add, beam, box, lerp, mix, mul, shade, smoothstep  # noqa: E402
from props.geo import spread, tint, tube  # noqa: E402
from sluice_hall import masonry  # noqa: E402
from tunnels import things  # noqa: E402

ZONE = zone_blocks.read("zone_5_passage")
BLOCKS = ZONE.blocks
BED = float(BLOCKS["Floor/HallEnd"].high[1])
HALF = -float(BLOCKS["Walls/Left1"].high[0])
CEILING = float(BLOCKS["Walls/Ceiling1"].low[1])
UPPER = float(BLOCKS["Connections/WayOut/Floor"].high[1])
UPPER_CEILING = float(BLOCKS["Connections/WayOut/Ceiling"].low[1])
# The brickwork: its sides toward the hall and toward the passage, and the crawl hole in it.
FRONT_Z = float(BLOCKS["Walls/BrickworkLeft"].high[2])
BACK_Z = float(BLOCKS["Walls/BrickworkLeft"].low[2])
GAP_HALF = float(BLOCKS["Walls/BrickworkRight"].low[0])
GAP_TOP = float(BLOCKS["Walls/BrickworkOverGap"].low[1])
END_Z = float(BLOCKS["Floor/SluiceEnd"].low[2])
# The old mouth of the tunnel in the hall, which the brickwork closes.
MOUTH_R = common.LAYOUT["hall"]["tunnel_radius"]
MOUTH_Y = common.LAYOUT["hall"]["quay_y"]
# The hole in the vault below the shaft.
SHAFT_X = float(BLOCKS["Connections/WayOut/ShaftSideRight"].low[0])
SHAFT_Z = (float(BLOCKS["Connections/WayOut/ShaftSideSluice"].high[2]),
           float(BLOCKS["Connections/WayOut/ShaftSideHall"].low[2]))
# The doorway of the hall ends here, see DOOR_DEPTH in hall_structure.py.
DOORWAY_Z = float(BLOCKS["Connections/WayOut/CorridorFloor"].high[2])
# The last part of the corridor is higher, and so one sees the wall above the bricked-up exit.
CORRIDOR_TOP = float(BLOCKS["Connections/WayOut/CorridorCeiling"].low[1])
# The way back opens above the corridor.
WAY_BACK = zone_blocks.read("../way_back").blocks
SILL_Y = float(WAY_BACK["Floor/EndSill"].high[1])
DROP_X = float(WAY_BACK["Walls/DropWallRight"].low[0])
DROP_TOP = float(WAY_BACK["Walls/DropCeiling"].low[1])

BRICK, COURSE = 0.26, 0.075    # a brick with its joint, as the brick materials lay them
SLAB_LONG, SLAB_WIDE = 0.9, 0.6  # the same of the material stone
# The vault is flat in the middle: over 1.4 m it leaves the headroom of the solid ceiling.
SPRING, RISE = 1.12, 0.58
ROUND = 0.8                    # 1 is an ellipse, less is flatter in the middle
WORKING, DROUGHT = 0.0, -1.5   # levels of the water
RIB_HALF, RIB_OUT = 0.13, 0.04
RIBS = [-30.8 - 5.1 * i for i in range(9)]
# The meshes are divided at ribs, which hide the seams.
CUTS = [FRONT_Z, RIBS[1], RIBS[3], RIBS[5], RIBS[7], END_Z]
FALLEN_DEPTH = 0.065
# The new bricks are single ones, each with its own tint, so their material lays no pattern.
NEW_BRICK = "zone_5_brick"
# The bricks and the mortar of the walled-up exit, as those of thin_brickwork.py, which closes the doorway below.
WALLING_UP = [(0.80, 0.88, 0.92), (0.80, 0.88, 0.92), (0.74, 0.80, 0.84), (0.58, 0.60, 0.68)]
FRESH_MORTAR = "fresh_mortar"
LEAF_DEPTH = 0.045             # the mortar behind the bricks of the brickwork
# Places where the face of the wall has fallen out: side, height, z, width, height of the hole.
FALLEN = [(-1, 0.42, -31.8, 0.9, 0.5), (1, -0.12, -34.6, 0.9, 0.45), (1, 0.5, -38.7, 1.1, 0.55),
          (-1, 0.1, -42.3, 0.8, 0.6), (-1, 0.62, -44.5, 0.9, 0.4), (1, -0.05, -48.2, 1.0, 0.5),
          (-1, 0.45, -53.6, 1.1, 0.6), (1, 0.25, -54.8, 0.7, 0.45), (-1, -0.15, -58.6, 1.1, 0.55),
          (1, 0.55, -60.2, 0.9, 0.5), (-1, 0.55, -64.7, 1.0, 0.45), (-1, -0.2, -69.4, 0.9, 0.6),
          (1, 0.45, -71.0, 0.8, 0.5), (1, -0.1, -74.6, 1.0, 0.5)]
# Old side drains: side, height, z, radius.
CULVERTS = [(-1, -0.62, -39.7, 0.3), (1, -0.4, -44.6, 0.26), (-1, -0.45, -50.0, 0.28),
            (1, -0.7, -58.9, 0.3), (-1, -0.35, -67.6, 0.26), (1, -0.5, -31.7, 0.22),
            (1, -1.62, -52.8, 0.34)]
# The last one opens at the water of the ford, and its bars are broken: a feeler lives in it. Its
# place is that of Places/FeelerInDrain/Mouth in actors/enemies.tscn.
LAIR = CULVERTS[-1]
XS = [-1.52, -1.38, -1.2, -1.0, -0.8, -0.6, -0.4, -0.2, 0.0, 0.2, 0.4, 0.6, 0.8, 1.0, 1.2, 1.38,
      1.52]
Z_STEP = 0.25
Y_LINES = [-2.4, -2.0, -1.7, -1.45, -1.2, -0.95, -0.7, -0.45, -0.25, -0.13, -0.05, 0.02, 0.09,
           0.3, 0.6, 0.9]


class Pool:
    """One of the two pools, from its blocks: the side of the wall that it reaches, the edge of
    the ledge, and the ends of its slopes along z."""

    def __init__(self, name):
        bottom = BLOCKS[f"Floor/Pool{name}Bottom"]
        ledge = BLOCKS[f"Floor/Pool{name}Ledge"]
        self.side = 1 if bottom.center[0] > 0 else -1
        # Rounded, so that it is the same number as the line of XS at that place.
        self.edge = round(float(ledge.high[0] if self.side > 0 else ledge.low[0]), 4)
        self.near, self.far = float(bottom.high[2]), float(bottom.low[2])
        self.deep = float(bottom.high[1])
        # How long each slope is and to which height it leads: up to the bed, or to the ford.
        self.slopes = [(float(b.size[2]), float(b.high[1])) for b in (
            BLOCKS[f"Floor/Pool{name}SlopeHallSide"], BLOCKS[f"Floor/Pool{name}SlopeSluiceSide"])]

    def holds(self, x, z):
        return self.far < z < self.near and (x - self.edge) * self.side > 0

    def solid(self, z):
        return max(lerp(top, self.deep, min(1.0, max(0.0, way / long)))
                   for way, (long, top) in zip((self.near - z, z - self.far), self.slopes))


class Ford:
    """The sunken middle of the passage, from its blocks: its ground from wall to wall, and the
    ramps that lead down to it from the ledges of the two pools."""

    def __init__(self):
        ground = BLOCKS["Floor/Ford"]
        self.near, self.far = float(ground.high[2]), float(ground.low[2])
        self.deep = float(ground.high[1])
        # From and to along x and z, and the end of z that is up at the ledge.
        self.ramps = []
        for name in ("HallSide", "SluiceSide"):
            block = BLOCKS[f"Floor/FordRamp{name}"]
            x0, x1, z0, z1 = (round(float(k), 4) for k in (block.low[0], block.high[0],
                                                           block.low[2], block.high[2]))
            self.ramps.append((x0, x1, z0, z1, z1 if name == "HallSide" else z0))

    def holds(self, z):
        return self.far <= z <= self.near

    def solid(self, x, z):
        for x0, x1, z0, z1, up in self.ramps:
            if x0 <= x <= x1 and z0 <= z <= z1:
                return lerp(BED, self.deep, abs(z - up) / (z1 - z0))
        return self.deep

    def areas(self):
        """From and to along x and z. Between two of them the height of the ground may jump."""
        (a0, a1, az, _, _), (b0, b1, _, bz, _) = self.ramps
        return [(-HALF, a0, self.near, az), (a0, a1, self.near, az), (-HALF, HALF, az, bz),
                (b0, b1, bz, self.far), (b1, HALF, bz, self.far)]


POOLS = [Pool("A"), Pool("B")]
FORD = Ford()


# --- Numbers -----------------------------------------------------------------------------

def perlin(x, y, z, scale):
    """Smooth noise, seldom beyond -0.6 to 0.6."""
    return noise.noise(Vector((x * scale + 3.7, y * scale + 8.1, z * scale + 1.3)))


def settle(x, y, z):
    """How far the old masonry has moved inward. Nothing at the end, where zone 6 begins."""
    return (0.017 * perlin(x, y, z, 0.45) + 0.008 * perlin(x, y, z, 1.3)) * smoothstep(0.0, 0.6,
                                                                                       z - END_Z)


def unit(v):
    return geo.norm(v)


def section(z):
    return next((i for i in range(len(CUTS) - 2) if z >= CUTS[i + 1]), len(CUTS) - 2) + 1


def inside(polygon, x, y):
    result = False
    for (x1, y1), (x2, y2) in zip(polygon, polygon[1:] + polygon[:1]):
        if (y1 > y) != (y2 > y) and x < (x2 - x1) * (y - y1) / (y2 - y1) + x1:
            result = not result
    return result


def triangulate(outline, holes, points, clear=0.06):
    """Triangles over a flat outline with holes, using the inner points that keep clear of the
    holes. Returns (points, triangles)."""
    coordinates, edges = [], []
    for loop in [outline] + holes:
        base = len(coordinates)
        coordinates += loop
        edges += [(base + i, base + (i + 1) % len(loop)) for i in range(len(loop))]
    borders = np.array([q for loop in holes for q in loop]).reshape(-1, 2)
    for x, y in points:
        if not inside(outline, x, y) or any(inside(hole, x, y) for hole in holes):
            continue
        if len(borders) and np.min(np.hypot(borders[:, 0] - x, borders[:, 1] - y)) < clear:
            continue
        coordinates.append((x, y))
    flat, _, triangles, *_ = delaunay_2d_cdt([Vector(q) for q in coordinates], edges, [], 0, 1e-5)
    kept = []
    for t in triangles:
        x, y = (sum(flat[i][k] for i in t) / 3 for k in (0, 1))
        if inside(outline, x, y) and not any(inside(hole, x, y) for hole in holes):
            kept.append(tuple(t))
    return [tuple(q) for q in flat], kept


def sheet(part, points, faces, facing, colour, smooth=True):
    """A surface whose front looks along `facing`, a direction or a function of the middle of a
    face. `colour` is one, or a function of a point."""
    turned = []
    for f in faces:
        a, b, c = (points[i] for i in f[:3])
        n = geo.cross(geo.sub(b, a), geo.sub(c, a))
        if geo.dot(n, n) < 1e-14:
            continue
        middle = mul(add(add(a, b), c), 1 / 3)
        ahead = facing(middle) if callable(facing) else facing
        turned.append(tuple(f) if geo.dot(n, ahead) > 0 else tuple(reversed(f)))
    colours = [colour(p) for p in points] if callable(colour) else colour
    part.add([tuple(map(float, p)) for p in points], turned, colours, smooth)


def grid_faces(rows, columns, skip=lambda i, j: False):
    return [(i * columns + j, (i + 1) * columns + j, (i + 1) * columns + j + 1,
             i * columns + j + 1)
            for i in range(rows - 1) for j in range(columns - 1) if not skip(i, j)]


def grid_sheet(part, rows, facing, colour, smooth=True, skip=lambda i, j: False):
    sheet(part, [p for row in rows for p in row], grid_faces(len(rows), len(rows[0]), skip),
          facing, colour, smooth)


def patch(field, us, vs, step):
    """The part of a rectangle where field(u, v) is above zero, as (points, faces, border). Its
    border runs where the field crosses zero, as pairs of points with the patch on their left."""
    columns, rows = [spread(*r, max(2, math.ceil((r[1] - r[0]) / step))) for r in (us, vs)]
    index, points, faces, border = {}, [], [], {}

    def number(key, point):
        if key not in index:
            index[key] = len(points)
            points.append(point)
        return index[key]
    values = [[field(u, v) for v in rows] for u in columns]
    for i in range(len(columns) - 1):
        for j in range(len(rows) - 1):
            ring, corners = [], [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            for p, q in zip(corners, corners[1:] + corners[:1]):
                a, b = values[p[0]][p[1]], values[q[0]][q[1]]
                here, there = (columns[p[0]], rows[p[1]]), (columns[q[0]], rows[q[1]])
                if a > 0:
                    ring.append(number(p, here))
                if (a > 0) != (b > 0):
                    ring.append(number((min(p, q), max(p, q)),
                                       tuple(lerp(s, e, a / (a - b))
                                             for s, e in zip(here, there))))
            if len(ring) > 2:
                faces.append(tuple(ring))
                for a, b in zip(ring, ring[1:] + ring[:1]):
                    if border.pop((b, a), None) is None:
                        border[a, b] = True
    return points, faces, list(border)


# --- The surfaces of the drain -----------------------------------------------------------

def wall_point(side, z, y, out=0.0):
    return (side * (HALF - settle(side * HALF, y, z) - out), y, z)


def _arch(angle):
    c = math.cos(angle)
    return HALF * math.copysign(abs(c) ** ROUND, c), SPRING + RISE * math.sin(angle)


def _arch_normal(angle):
    a, b = _arch(max(angle - 1e-4, 0.0)), _arch(min(angle + 1e-4, math.pi))
    x, y, _ = unit((-(b[1] - a[1]), b[0] - a[0], 0.0))
    return x, y


# From the left wall over the crown to the right one, with a line at the edge of the shaft.
_SHAFT_ANGLE = math.pi - math.acos((-SHAFT_X / HALF) ** (1 / ROUND))
ANGLES = sorted([math.pi * i / 14 for i in range(15)
                 if abs(math.pi * i / 14 - _SHAFT_ANGLE) > 0.05] + [_SHAFT_ANGLE],
                reverse=True)
_FINE = [_arch(math.pi * (1 - i / 400)) for i in range(401)]
_LENGTH = np.concatenate([[0.0], np.cumsum([math.dist(a, b) for a, b in zip(_FINE, _FINE[1:])])])


def arch_length(angle):
    return float(np.interp(1 - angle / math.pi, np.linspace(0, 1, 401), _LENGTH))


def vault_point(angle, z, out=0.0):
    x, y = _arch(angle)
    nx, ny = _arch_normal(angle)
    d = settle(x, y, z) + out
    return (x + nx * d, y + ny * d, z)


def vault_height(x):
    """Height of the vault above a place across the passage, without its unevenness."""
    c = min(1.0, abs(x) / HALF) ** (1 / ROUND)
    return SPRING + RISE * math.sqrt(1 - c * c)


def near_rib(z):
    return min(abs(z - r) - RIB_HALF for r in RIBS)


def wall_tint(p):
    """Tint of the old brick: blotches, the dark part that is under water most of the time, the
    pale lines of sediment where the water stood, and what the side drains have left below
    them."""
    x, y, z = p
    k = 0.74 + 0.18 * perlin(x, y, z, 0.4) + 0.12 * perlin(x, y, z, 1.4)
    k *= 1 - 0.25 * smoothstep(0.3, 0.0, near_rib(z))
    wave = 0.05 * perlin(x, 0, z, 0.35) + 0.02 * perlin(x, 4, z, 1.6)
    under = smoothstep(0.06, -0.06, y + wave)
    colour = mul((1.0, 1.0, 1.0), k)
    colour = mix(colour, mul((0.74, 0.80, 0.62), k), under)
    for line, strength in ((0.025, 0.9), (-0.45, 0.35), (-0.95, 0.45)):
        ridge = max(0.0, 1 - abs(y + wave - line) / 0.05) * strength
        ridge *= 0.7 + 0.8 * perlin(x, 7, z, 0.8)
        colour = mix(colour, (1.0, 0.96, 0.82), min(1.0, max(0.0, ridge)))
    colour = mul(colour, 1 - 0.3 * smoothstep(BED + 0.45, BED + 0.05, y))
    for side, cy, cz, r in CULVERTS:
        if side * x > 0 and y < cy:
            wide = r * (0.9 + 0.4 * (cy - y))
            colour = mul(colour, 1 - 0.5 * smoothstep(wide, wide * 0.4, abs(z - cz)))
    return colour


def vault_tint(p):
    x, y, z = p
    k = 0.78 + 0.18 * perlin(x, y, z, 0.35) + 0.14 * perlin(x, y, z, 1.2)
    return mul((1.0, 0.97, 0.93), k * (1 - 0.3 * smoothstep(0.3, 0.0, near_rib(z))))


class Vaults:
    """The vaults. Their bricks are laid by a UV map in metres, so they are objects of their
    own."""

    def __init__(self):
        self.objects = {}

    def add(self, name, rows, uvs, facing, colour, skip=lambda i, j: False):
        points, coordinates, colours, faces = self.objects.setdefault(name, ([], [], [], []))
        start = len(points)
        flat = [p for row in rows for p in row]
        for f in grid_faces(len(rows), len(rows[0]), skip):
            a, b, c = (flat[i] for i in f[:3])
            n = geo.cross(geo.sub(b, a), geo.sub(c, a))
            f = f if geo.dot(n, facing(mul(add(a, c), 0.5))) > 0 else tuple(reversed(f))
            faces.append(tuple(i + start for i in f))
        points += flat
        coordinates += [q for row in uvs for q in row]
        colours += [colour(p) for p in flat]

    def build(self):
        for name, (points, coordinates, colours, faces) in self.objects.items():
            obj = common.mesh_object(name, points, faces, "brick_arch", smooth=True)
            mesh = obj.data
            layer = mesh.uv_layers.new(name="UVMap")
            corners = [i for polygon in mesh.polygons for i in polygon.vertices]
            layer.uv.foreach_set("vector", [k for i in corners for k in coordinates[i]])
            attribute = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
            attribute.data.foreach_set("color", [k for c in colours
                                                 for k in (*(v ** 1.35 for v in c), 1.0)])
            mesh.color_attributes.active_color = attribute


def build_vault(vaults):
    """The flattened vault, open below the shaft, and its ribs."""
    for number, (z0, z1) in enumerate(zip([BACK_Z + 0.02] + CUTS[1:-1], CUTS[1:]), 1):
        lines = set(np.round(spread(z0, z1, math.ceil((z0 - z1) / 0.5)), 4).tolist())
        if number == 1:
            lines = {z for z in lines if min(abs(z - s) for s in SHAFT_Z) > 0.08} | set(SHAFT_Z)
        lines = sorted(lines, reverse=True)
        rows = [[vault_point(a, z) for a in ANGLES] for z in lines]
        uvs = [[(z, arch_length(a)) for a in ANGLES] for z in lines]

        def open_shaft(i, j, zs=lines):
            x = _arch((ANGLES[j] + ANGLES[j + 1]) / 2)[0]
            return SHAFT_Z[0] < (zs[i] + zs[i + 1]) / 2 < SHAFT_Z[1] and x < SHAFT_X
        vaults.add(f"Vault{number}", rows, uvs, lambda p: (-p[0], -1.0, 0.0), vault_tint,
                   open_shaft)


def build_ribs(batch, vaults):
    """Ribs one brick wide, up one wall, over the vault and down the other one."""
    def side_tint(p):
        return shade(wall_tint(p), 0.75)

    for z in RIBS:
        part = batch.part(f"Passage{section(z - 0.01)}", "brick_wall")
        name = f"Vault{section(z - 0.01)}"
        ends, depths = ((z + RIB_HALF, 1), (z - RIB_HALF, -1)), (-0.01, RIB_OUT)
        for side in (-1, 1):
            heights = spread(max(foot(side, z), -2.2), SPRING, 12)
            grid_sheet(part, [[wall_point(side, e, y, RIB_OUT) for y in heights]
                              for e, _ in ends], (-side, 0, 0), wall_tint)
            for e, look in ends:
                grid_sheet(part, [[wall_point(side, e, y, out) for y in heights]
                                  for out in depths], (0, 0, look), side_tint)
        vaults.add(name, [[vault_point(a, e, RIB_OUT) for a in ANGLES] for e, _ in ends],
                   [[(e, arch_length(a)) for a in ANGLES] for e, _ in ends],
                   lambda p: (-p[0], -1.0, 0.0), vault_tint)
        for e, look in ends:
            vaults.add(name, [[vault_point(a, e, out) for a in ANGLES] for out in depths],
                       [[(e - look * out, arch_length(a)) for a in ANGLES] for out in depths],
                       lambda p, n=look: (0.0, 0.0, n), lambda p: shade(vault_tint(p), 0.75))


def ragged_outline(z, y, width, height, rng):
    """The edge of missing brickwork in (z, y), stepped along the joints of the material."""
    lowest = round((y - height / 2) / COURSE)
    rows = max(int(height / COURSE), 3)
    right, left = [], []
    first = last = z
    for i in range(rows):
        low = (lowest + i) * COURSE
        reach = width / 2 * math.sqrt(1 - ((i + 0.5) / rows * 2 - 1) ** 2)
        if i == 0 or rng.random() < 0.65:
            first = round((z - reach + rng.uniform(-0.1, 0.1)) / BRICK * 2) * BRICK / 2
        if i == 0 or rng.random() < 0.65:
            last = round((z + reach + rng.uniform(-0.1, 0.1)) / BRICK * 2) * BRICK / 2
        last = max(last, first + BRICK)
        right += [(last, low), (last, low + COURSE)]
        left += [(first, low), (first, low + COURSE)]
    loop = right + left[::-1]
    return [q for i, q in enumerate(loop) if math.dist(q, loop[i - 1]) > 1e-6]


def foot(side, z):
    """The wall begins below the bed, and in a pool or in the ford below its bottom."""
    return min([p.deep - 0.15 for p in POOLS if p.side == side and p.far < z < p.near]
               + [FORD.deep - 0.15] * FORD.holds(z), default=BED - 0.15)


def build_walls(batch, rng):
    for side in (-1, 1):
        for number, (z0, z1) in enumerate(zip([BACK_Z + 0.02] + CUTS[1:-1], CUTS[1:]), 1):
            part = batch.part(f"Passage{number}", "brick_wall")
            lines = np.round(spread(z0, z1, math.ceil((z0 - z1) / 0.45)), 4).tolist()
            lines = sorted(set(lines) | {e for p in POOLS
                                         for e in (p.near, p.far) if z1 < e < z0}, reverse=True)
            bottom = []
            for a, b in zip(lines, lines[1:]):
                low = foot(side, (a + b) / 2)
                bottom += [q for q in ((a, low), (b, low)) if not bottom or bottom[-1] != q]
            top = [(z, SPRING) for z in lines]
            if side < 0 and number == 1:
                # Below and behind the rungs the wall goes on up to the floor of the way out.
                near = [q for q in top if q[0] > SHAFT_Z[1] + 0.05]
                far = [q for q in top if q[0] < SHAFT_Z[0] - 0.05]
                notch = [(SHAFT_Z[1], SPRING)] + [(SHAFT_Z[1], y)
                                                  for y in (1.6, 2.1, 2.6, UPPER - 0.02)]
                notch += [((SHAFT_Z[0] + SHAFT_Z[1]) / 2, UPPER - 0.02)]
                notch += [(SHAFT_Z[0], y) for y in (UPPER - 0.02, 2.6, 2.1, 1.6, SPRING)]
                top = near + notch + far
            ends = [[(z, y) for y in Y_LINES if y > foot(side, z) + 0.05]
                    for z in (z0 - 0.001, z1 + 0.001)]
            ends = [[(round(z, 2), y) for z, y in end] for end in ends]
            outline = bottom + ends[1] + top[::-1] + ends[0][::-1]
            holes = [ragged_outline(z, y, w, h, rng) for s, y, z, w, h in FALLEN if s == side
                     and z1 < z < z0]
            for hole in holes:
                fallen_bricks(part, side, hole, rng)
            holes += [circle(z, y, r) for s, y, z, r in CULVERTS if s == side and z1 < z < z0]
            points = [(z, y) for z in lines[1:-1] for y in Y_LINES]
            points += [((SHAFT_Z[0] + SHAFT_Z[1]) / 2, y)
                       for y in (1.3, 1.6, 2.1, 2.6)] if side < 0 else []
            flat, triangles = triangulate(outline, holes, points)
            sheet(part, [wall_point(side, z, y) for z, y in flat], triangles, (-side, 0, 0),
                  wall_tint)


def circle(z, y, radius, count=16):
    return [(z + radius * math.cos(2 * math.pi * i / count),
             y + radius * math.sin(2 * math.pi * i / count))
            for i in range(count)]


def fallen_bricks(part, side, hole, rng):
    """The rough inside of the wall behind a hole in its face, and a few bricks left in it."""
    middle = [sum(q[k] for q in hole) / len(hole) for k in (0, 1)]
    for a, b in zip(hole, hole[1:] + hole[:1]):
        quad = [wall_point(side, *a), wall_point(side, *b),
                wall_point(side, *b, -FALLEN_DEPTH - 0.03),
                wall_point(side, *a, -FALLEN_DEPTH - 0.03)]
        inward = (0.0, middle[1] - (a[1] + b[1]) / 2, middle[0] - (a[0] + b[0]) / 2)
        if a[0] == b[0]:
            inward = (0.0, 0.0, inward[2])
        else:
            inward = (0.0, 1.0 if inside(hole, (a[0] + b[0]) / 2, a[1] + 0.01) else -1.0, 0.0)
        sheet(part, quad, [(0, 1, 2, 3)], inward, lambda p: mul(wall_tint(p), 0.7), False)
    low = [min(q[k] for q in hole) for k in (0, 1)]
    high = [max(q[k] for q in hole) for k in (0, 1)]
    points = [(z, y) for z in spread(low[0], high[0], 7)
              for y in spread(low[1], high[1], 5) if inside(hole, z, y)]
    flat, triangles = triangulate(hole, [], [q for q in points
                                             if min(math.dist(q, r) for r in hole) > 0.05])
    sheet(part, [wall_point(side, z, y, -FALLEN_DEPTH + 0.03 * perlin(side, y, z, 3.1))
                 for z, y in flat], triangles,
          (-side, 0, 0), lambda p: mul(wall_tint(p), 0.5))
    for _ in range(rng.randrange(2, 5)):
        y = (round(rng.uniform(low[1], high[1]) / COURSE) + 0.5) * COURSE
        z = rng.uniform(low[0] + 0.1, high[0] - 0.1)
        if inside(hole, z, y):
            x, _, _ = wall_point(side, z, y, -0.05)
            box(part, Frame((x, y, z)), (0, 0, 0), (0.1, 0.064, 0.24),
                mul(wall_tint((x, y, z)), 0.8), 0.006,
                rng.uniform(-0.12, 0.12))


def ring_of_bricks(part, points, normal, depth, height, rng, colour=(0.82, 0.78, 0.74)):
    """Bricks on edge along a line. `points` lists (place, direction away from the opening)."""
    for (a, out), (b, _) in zip(points, points[1:]):
        middle = mul(add(a, b), 0.5)
        wide = math.dist(a, b) - 0.009
        shift = rng.uniform(-0.006, 0.006)
        start = add(middle, mul(normal(middle), depth + rng.uniform(-0.005, 0.005)))
        beam(part, add(start, mul(out, shift)), add(start, mul(out, height + shift)), wide, 0.1,
             tint(rng, colour, 0.16), 0.007, normal(middle))


def build_culverts(batch, rng):
    """The mouths of side drains: a ring of bricks, bars, and darkness behind them."""
    for side, y, z, r in CULVERTS:
        name = f"Passage{section(z)}"
        part, iron = batch.part(name, "brick_wall"), batch.part(name, "iron")
        rim = circle(z, y, r)
        rows = [[wall_point(side, a, b, out) for a, b in rim + rim[:1]]
                for out in (0.0, -0.2, -0.45)]
        centre = wall_point(side, z, y)
        grid_sheet(part, rows, lambda p: (0.0, centre[1] - p[1], centre[2] - p[2]),
                   lambda p: mul(wall_tint(p), 0.75 if abs(p[0]) < HALF + 0.05 else 0.35))
        dark = [wall_point(side, a, b, -0.44) for a, b in rim]
        sheet(batch.part(name, "darkness"), dark, [tuple(range(len(dark)))], (-side, 0, 0),
              geo.WHITE, False)
        count = round(2 * math.pi * (r + 0.05) / COURSE)
        turns = [2 * math.pi * i / count for i in range(count + 1)]
        ring = [((side * HALF, y + r * math.sin(t), z + r * math.cos(t)),
                 (0.0, math.sin(t), math.cos(t))) for t in turns]
        ring_of_bricks(part, ring, lambda p: (-side, 0.0, 0.0), -0.025, 0.12, rng)
        for k in (-0.5, 0.0, 0.5):
            reach = math.sqrt(r * r - (k * r) ** 2) + 0.01
            x = side * (HALF + 0.05)
            if (side, y, z, r) == LAIR:
                # Only stumps are left, bent outward.
                for way, long in ((1, rng.uniform(0.05, 0.14)), (-1, rng.uniform(0.04, 0.1))):
                    ends = [(x, y + way * reach, z + k * r),
                            (x, y + way * (reach - long * 0.6), z + k * r),
                            (x - side * 0.05, y + way * (reach - long), z + k * r + 0.02)]
                    tube(iron, ends, 0.011, 5, tint(rng, (0.75, 0.6, 0.5), 0.1), False)
                continue
            tube(iron, [(x, y - reach, z + k * r), (x, y + reach, z + k * r)], 0.011, 5,
                 tint(rng, (0.75, 0.6, 0.5), 0.1), False)
        # What the drain has brought along lies in its mouth.
        silt = batch.part(name, "silt")
        rows = [[(side * (HALF + d), y - math.sqrt(max(r * r - s * s, 0.0)) + 0.05
                  + 0.05 * perlin(s, d, z, 6.0) * (d > 0), z + s)
                 for s in spread(-r * 0.9, r * 0.9, 6)] for d in (-0.03, 0.0, 0.2, 0.44)]
        rows[0] = [(x, y0 - 0.1, z0) for x, y0, z0 in rows[0]]
        grid_sheet(silt, rows, (0, 1, 0), (0.7, 0.7, 0.62))


# --- The bed -----------------------------------------------------------------------------

def _tracks():
    """The lines along which boots have trodden the silt, from the blocks of the zone."""
    result = {}
    for path, block in BLOCKS.items():
        if path.startswith("Props/Track"):
            along = block.basis[:, 2] * block.size[2] / 2
            ends = [block.center + along, block.center - along]
            # From the hall to the sluice, and from the passage to the rungs.
            ends.sort(key=lambda p: -p[0] if "Rungs" in path else p[2], reverse=True)
            if "Rungs" in path:
                ends.reverse()
            result[path.split("/")[1]] = [(float(p[0]), float(p[2])) for p in ends]
    return result


TRACKS = _tracks()


def track_distance(x, z):
    best = 9.0
    for (ax, az), (bx, bz) in TRACKS.values():
        dx, dz = bx - ax, bz - az
        t = min(1.0, max(0.0, ((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz)))
        best = min(best, math.hypot(x - ax - t * dx, z - az - t * dz))
    return best


def under_water(solid, waves, wall):
    return solid - 0.012 + 0.03 * waves * min(1.0, 0.4 + BED - solid) + 0.05 * wall


def silt_height(x, z):
    """The silt: over the slabs where people tread it and along the walls, below them elsewhere.
    In a pool and in the ford it lies on the slopes and the bottom. Dry silt stays above the water
    of a drought."""
    waves = perlin(x, 0, z, 0.8) + 0.7 * perlin(x, 5, z, 2.3)
    wall = smoothstep(0.32, 0.0, HALF - abs(x)) * (0.7 + 0.9 * perlin(x, 9, z, 0.6))
    for pool in POOLS:
        if pool.holds(x, z):
            return under_water(pool.solid(z), waves, wall)
    if FORD.holds(z):
        return under_water(FORD.solid(x, z), waves, wall)
    y = BED - 0.012 + 0.020 * waves + 0.045 * wall
    for pool in POOLS:
        if pool.far <= z <= pool.near:
            y -= 0.012 * smoothstep(0.2, 0.05, abs(x - pool.edge))
    y = lerp(y, BED + 0.006 + 0.007 * waves, smoothstep(0.42, 0.2, track_distance(x, z)))
    y = max(y, BED - 0.028)
    return lerp(BED, y, smoothstep(0.0, 0.4, min(FRONT_Z - z, z - END_Z)))


def silt_sheet(x, z):
    """Height of the mesh of the silt at a place, which is flat between its points."""
    j = next(i for i in range(len(XS) - 1) if x <= XS[i + 1])
    k = math.floor(z / Z_STEP)
    s, t = (x - XS[j]) / (XS[j + 1] - XS[j]), z / Z_STEP - k
    near, far = ([silt_height(XS[j + i], (k + n) * Z_STEP) for i in (0, 1)] for n in (0, 1))
    return lerp(lerp(near[0], near[1], s), lerp(far[0], far[1], s), t)


def silt_tint(p):
    x, y, z = p
    k = 0.85 + 0.25 * perlin(x, 0, z, 1.1)
    k *= 1 - 0.25 * smoothstep(0.35, 0.1, track_distance(x, z))
    k *= 1 - 0.55 * smoothstep(BED - 0.05, BED - 0.8, y)
    return mul((1.0, 0.98, 0.9), k)


DRY = [(-HALF, HALF, FRONT_Z, POOLS[0].near), (POOLS[0].edge, HALF, POOLS[0].near, POOLS[0].far),
       (-HALF, POOLS[1].edge, POOLS[1].near, POOLS[1].far),
       (-HALF, HALF, POOLS[1].far, END_Z)]


def z_lines(z0, z1):
    return [round(z0 - i * Z_STEP, 4) for i in range(round((z0 - z1) / Z_STEP) + 1)]


def build_bed(batch, rng):
    """Silt over old slabs, the ledges beside the pools, the pools with their sloping ends, and
    the ford between them."""
    wet = [(min(p.edge, p.side * HALF), max(p.edge, p.side * HALF), p.near, p.far) for p in POOLS]
    for x0, x1, z0, z1 in DRY + wet + FORD.areas():
        xs = [x for x in XS if x0 - 0.05 < x < x1 + 0.05]
        zs = z_lines(z0, z1)
        for number in sorted({section(z) for z in zs}):
            part = [z for z in zs if section(z - 0.01) == number]
            if not part:
                continue
            part += [part[-1] - Z_STEP] if part[-1] - Z_STEP >= z1 - 1e-6 else []
            # At the edge of a pool the height jumps, so the border is measured just inside the area.
            nudge = 1e-4
            rows = [[(x, silt_height(x + (nudge if x == x0 else -nudge if x == x1 else 0), z), z)
                     for x in xs] for z in part]
            grid_sheet(batch.part(f"Passage{number}", "silt"), rows, (0, 1, 0), silt_tint)
    build_slabs(batch, rng)
    for pool in POOLS:
        ledge_face(batch, pool)
    for (x0, x1, z0, z1, _), pool in zip(FORD.ramps, POOLS):
        # The side of the ramp that is not at the wall.
        edge, out = (x0, -1) if x1 > HALF - 0.01 else (x1, 1)
        rows = [[(edge, silt_height(edge - out * 1e-4, z), z), (edge, FORD.deep - 0.1, z)]
                for z in z_lines(z1, z0)]
        grid_sheet(batch.part(f"Passage{section(z1)}", "brick_wall"), rows, (out, 0, 0),
                   lambda p: mul((0.75, 0.8, 0.62), 0.8 + 0.3 * perlin(*p, 1.2)))


def slab(part, outline, height, thick, colour, worn=0.02):
    """A flat stone with a worn edge. `outline` lists its corners in (x, z), `height(x, z)` is
    its top."""
    if sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(outline, outline[1:] + outline[:1])) > 0:
        outline = outline[::-1]
    n = len(outline)
    cx, cz = (sum(q[k] for q in outline) / n for k in (0, 1))
    top = []
    for x, z in outline:
        away = max(math.hypot(x - cx, z - cz), 0.01)
        k = 1 - min(0.4, worn * 1.4 / away)
        x, z = cx + (x - cx) * k, cz + (z - cz) * k
        top.append((x, height(x, z), z))
    shoulder = [(x, height(x, z) - worn * 0.3, z) for x, z in outline]
    low = [(x, height(x, z) - thick, z) for x, z in outline]
    ring = [(i, (i + 1) % n) for i in range(n)]
    part.add(top, [tuple(range(n))], colour)
    part.add(shoulder + top, [(a, b, n + b, n + a) for a, b in ring], shade(colour, 0.9))
    part.add(low + shoulder, [(a, b, n + b, n + a) for a, b in ring], shade(colour, 0.55))


def broken_edge(a, b, inward, rng, deep):
    """Points between two corners where bits of the edge are missing."""
    count = max(3, round(math.dist(a, b) / 0.11))
    points = []
    for i in range(1, count):
        t = (i + rng.uniform(-0.3, 0.3)) / count
        d = rng.uniform(0.0, deep) if rng.random() < 0.6 else rng.uniform(0.0, 0.01)
        points.append((lerp(a[0], b[0], t) + inward[0] * d, lerp(a[1], b[1], t) + inward[1] * d))
    return points


def build_slabs(batch, rng):
    """Slabs in the places where the material stone draws them, so that its joints are theirs.
    Some are gone. Those along a pool overhang it a little and their edges are broken."""
    for column in range(math.floor(-HALF / SLAB_WIDE), math.ceil(HALF / SLAB_WIDE)):
        x0, x1 = max(column * SLAB_WIDE, -HALF - 0.01), min((column + 1) * SLAB_WIDE, HALF + 0.01)
        shift = SLAB_LONG / 2 if column % 2 else 0.0
        for k in range(math.floor(END_Z / SLAB_LONG) - 1, math.ceil(FRONT_Z / SLAB_LONG) + 1):
            low, high = k * SLAB_LONG - shift, (k + 1) * SLAB_LONG - shift
            for ax, bx, near, far in DRY:
                xa, xb, za, zb = max(x0, ax), min(x1, bx), max(low, far), min(high, near)
                if xb - xa < 0.1 or zb - za < 0.12:
                    continue
                pool = next((p for p in POOLS if (near, far) == (p.near, p.far)), None)
                kerb = pool is not None and min(abs(xa - pool.edge), abs(xb - pool.edge)) < 0.01
                brink = [z for p in POOLS for z in (p.near, p.far) if pool is None
                         and z in (za, zb)]
                if not kerb and rng.random() < (0.35 if brink else 0.2):
                    continue
                gap = 0.005
                corners = [(xa + gap, za + gap), (xb - gap, za + gap), (xb - gap, zb - gap),
                           (xa + gap, zb - gap)]
                outline = []
                for i, (a, b) in enumerate(zip(corners, corners[1:] + corners[:1])):
                    outline.append(a)
                    if kerb and i == (3 if pool.side < 0 else 1):
                        reach = pool.side * 0.03
                        outline[-1] = (a[0] + reach, a[1])
                        outline += broken_edge((a[0] + reach, a[1]), (b[0] + reach, b[1]),
                                               (-pool.side, 0), rng, 0.055)
                        outline.append((b[0] + reach, b[1]))
                    elif brink and i == (0 if za in brink else 2):
                        outline += broken_edge(a, b, (0, 1 if i == 0 else -1), rng, 0.09)
                level = BED + (rng.uniform(-0.004, 0.004) if kerb else rng.uniform(-0.016, 0.002))
                tx, tz = rng.uniform(-0.012, 0.012), rng.uniform(-0.01, 0.01)
                mx, mz = (xa + xb) / 2, (za + zb) / 2
                colour = tint(rng, (0.98, 0.95, 0.88) if kerb else (0.72, 0.71, 0.63), 0.1)
                slab(batch.part(f"Passage{section(mz)}", "stone"), outline,
                     lambda x, z: level + tx * (x - mx) + tz * (z - mz), 0.09 if kerb else 0.05,
                     colour)
    for pool in POOLS:
        for edge, way, (long, top) in zip((pool.near, pool.far), (-1, 1), pool.slopes):
            for i in range(4 if top > FORD.deep else 0):
                # Slabs that have slid down toward the water.
                down = rng.uniform(0.25, 1.1)
                x = lerp(pool.edge, pool.side * HALF, (i + rng.uniform(0.3, 0.7)) / 4)
                angle = math.atan2(BED - pool.deep, long) + rng.uniform(-0.12, 0.05)
                along = (rng.uniform(-0.25, 0.25), -math.sin(angle), way * math.cos(angle))
                normal = (rng.uniform(-0.08, 0.08), math.cos(angle), way * math.sin(angle))
                middle = (x, pool.solid(edge + way * down) + 0.012, edge + way * down)
                half = rng.uniform(0.13, 0.26)
                beam(batch.part(f"Passage{section(edge)}", "stone"),
                     add(middle, mul(along, -half)), add(middle, mul(along, half)),
                     rng.uniform(0.3, 0.45), 0.06, tint(rng, (0.8, 0.78, 0.68), 0.12), 0.012,
                     normal)


def ledge_face(batch, pool):
    """The side of the ledge, from the edge of its silt down to the bottom of the pool."""
    rows = []
    for z in z_lines(pool.near, pool.far):
        row = [(pool.edge, silt_height(pool.edge - pool.side * 1e-4, z), z)]
        for y in (BED - 0.3, BED - 0.7, pool.deep - 0.1):
            row.append((pool.edge + pool.side * 0.012 * perlin(3, y, z, 1.4), y, z))
        rows.append(row)
    grid_sheet(batch.part(f"Passage{section((pool.near + pool.far) / 2)}", "brick_wall"), rows,
               (pool.side, 0, 0), lambda p: mul((0.75, 0.8, 0.62), 0.8 + 0.3 * perlin(*p, 1.2)))


# Half of the outline of a sole: along the foot, and half its width.
SOLE = [(-0.145, 0.0), (-0.115, 0.035), (-0.03, 0.028), (0.065, 0.047), (0.12, 0.034),
        (0.15, 0.0)]


def build_island(batch, rng):
    """The only dry place in the ford: crates that stand on its ground, and beside them slabs that
    lie on each other as two steps."""
    half, whole, rest = (0.0, 0.5), (0.0, 1.0), (0.5, 1.0)
    crates(batch, "Props/IslandCrates", rng,
           [(whole, half, half, ""), (whole, half, rest, ""), (whole, rest, (0.0, 0.58), ""),
            (whole, rest, (0.58, 1.0), "")])
    for path, count in (("Props/IslandStepHigh", 4), ("Props/IslandStepLow", 2)):
        block = BLOCKS[path]
        low, high = [float(k) for k in block.low], [float(k) for k in block.high]
        part = batch.part(f"Things{section(float(block.center[2]))}", "stone")
        thick = (high[1] - low[1]) / count
        for k in range(count):
            in_x, in_z = (rng.uniform(0.0, 0.025) for _ in range(2))
            top = low[1] + (k + 1) * thick
            corners = [(low[0], low[2] + in_z), (high[0] - in_x, low[2]),
                       (high[0], high[2] - in_z), (low[0], high[2])]
            outline = []
            for a, b in zip(corners, corners[1:] + corners[:1]):
                outline.append(a)
                inward = geo.sub((b[1], 0.0, a[0]), (a[1], 0.0, b[0]))
                length = max(math.hypot(inward[0], inward[2]), 0.01)
                middle = ((low[0] + high[0]) / 2 - a[0], (low[2] + high[2]) / 2 - a[1])
                turn = 1 if inward[0] * middle[0] + inward[2] * middle[1] > 0 else -1
                outline += broken_edge(a, b, (turn * inward[0] / length,
                                              turn * inward[2] / length), rng, 0.03)
            wet = 0.62 if top < DROUGHT else 0.8
            slab(part, outline, lambda x, z, y=top: y + rng.uniform(-0.004, 0.0), thick - 0.006,
                 tint(rng, (wet, wet * 0.98, wet * 0.86), 0.1), 0.03)


def boot_print(part, x, z, direction, right, deep, rng):
    """A print in the silt: a dark sole with a rim of mud that the boot has pressed out."""
    c, s = math.cos(direction), math.sin(direction)
    size = rng.uniform(0.92, 1.04)
    loop = SOLE + [(u, -w) for u, w in SOLE[-2:0:-1]]
    ground = silt_sheet(x, z)

    def ring(wider, height):
        points = []
        for u, w in loop:
            u, w = u * size, (w + (0.006 * right if u > 0 else 0.0)) * size
            far = max(math.hypot(u, w), 0.01)
            u, w = u * (1 + wider / far), w * (1 + wider / far)
            points.append((x + c * u - s * w, ground + height, z + s * u + c * w))
        return points
    n = len(loop)
    rings = [ring(0.035, -0.006), ring(0.008, 0.005 + 0.006 * deep), ring(-0.004, 0.0035)]
    faces = [(k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i)
             for k in (0, 1) for i in range(n)]
    base = silt_tint((x, ground, z))
    colours = [base] * n + [shade(base, 1.08)] * n + [shade(base, 1 - 0.38 * deep)] * n
    sheet(part, [p for r in rings for p in r], faces, (0, 1, 0), colours)
    sheet(part, rings[2], [tuple(range(n))], (0, 1, 0), shade(base, 1 - 0.46 * deep), False)


def build_tracks(batch, rng):
    """People walk here one after another: most prints lead away from the hall, some come back."""
    done = []
    for name, (start, end) in sorted(TRACKS.items()):
        dx, dz = end[0] - start[0], end[1] - start[1]
        length = math.hypot(dx, dz)
        dx, dz = dx / length, dz / length
        for walker, way in enumerate((1, 1, -1, 1)):
            step, at, foot_ = 0.7 + 0.04 * walker, rng.uniform(0.1, 0.6), 1
            drift = rng.uniform(-0.07, 0.07)
            while at < length - 0.05:
                aside = drift + foot_ * way * rng.uniform(0.06, 0.1) + 0.03 * perlin(walker, at,
                                                                                     0, 0.7)
                x, z = start[0] + dx * at - dz * aside, start[1] + dz * at + dx * aside
                turn = math.atan2(dz * way, dx * way) + foot_ * rng.uniform(0.02, 0.2)
                # Where one has trodden on the print of another, only the first one is made.
                if abs(x) < HALF - 0.1 and all(math.hypot(x - a, (z - b) * 0.6) > 0.13
                                               for a, b in done[-60:]):
                    boot_print(batch.part(f"Tracks{section(z)}", "silt"), x, z, turn, foot_,
                               rng.uniform(0.45, 1.0), rng)
                    done.append((x, z))
                at += step * rng.uniform(0.92, 1.08)
                foot_ = -foot_


# --- The brickwork of the Masons ---------------------------------------------------------

def mouth_half(y):
    """Half the width of the old mouth at a height, with what the tunnel around it hides."""
    r = MOUTH_R + 0.1
    return r if y < MOUTH_Y else math.sqrt(max(r * r - (y - MOUTH_Y) ** 2, 0.0))


def fresh_tint(p):
    """The young brick stands in the water up to the working level, which leaves a film of
    silt."""
    x, y, z = p
    k = 0.9 + 0.12 * perlin(x, y, z, 0.9)
    under = smoothstep(0.05, -0.05, y + 0.03 * perlin(x, 0, z, 1.5))
    return mul(mix((1.0, 0.98, 0.95), (0.80, 0.80, 0.68), under), k)


def crooked(x, y):
    """How far a course has strayed from its line. The Masons laid them by eye. Only over the
    hole, where a board lies, are they straight."""
    stray = 0.016 * perlin(x, y * 0.7, 20.0, 0.5) + 0.007 * perlin(x, y, 21.0, 1.7)
    return stray * smoothstep(0.0, 0.3, abs(y - GAP_TOP - 0.02))


def leaf(batch, name, face_z, out, spans, courses, missing, rng):
    """One side of the brickwork: single bricks, hastily laid, and the mortar that has been
    squeezed out of the joints and never struck off. `out` is the direction of z in which it
    looks, spans(y) lists the free widths of the course at that height, and missing(x, y) is the
    share of bricks that have fallen out there."""
    brick, mortar = batch.part(name, NEW_BRICK), batch.part(name, "zone_5_mortar")

    def quad(part, points, faces, colour, smooth=False):
        sheet(part, points, faces, (0, 0, out), colour, smooth)

    def at(x, y, forward):
        return (x, y, face_z + out * forward)

    for course in courses:
        y0 = course * COURSE
        shift = (BRICK / 2 if course % 2 else 0.0) + rng.uniform(-0.03, 0.03)
        for low, high in spans(y0 + COURSE / 2):
            for k in range(math.floor((low + shift) / BRICK), math.ceil((high + shift) / BRICK)):
                a = max(k * BRICK - shift, low) + 0.005
                b = min((k + 1) * BRICK - shift, high) - 0.005
                if b - a < 0.045:
                    continue
                x, y = (a + b) / 2, y0 + COURSE / 2
                if rng.random() < missing(x, y):
                    continue
                half = ((b - a) / 2, 0.0325 + rng.uniform(-0.002, 0.001))
                turn = (crooked(x + 0.1, y) - crooked(x - 0.1, y)) / 0.2 + rng.gauss(0, 0.012)
                y += crooked(x, y) + rng.uniform(-0.002, 0.002)
                proud, lean = rng.uniform(0.004, 0.02), rng.uniform(-0.005, 0.005)
                tip = rng.uniform(-0.002, 0.003)
                rings = []
                for inset, z in ((0.0, -LEAF_DEPTH), (0.0, proud - 0.004), (0.004, proud)):
                    for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                        u, v = sx * (half[0] - inset), sy * (half[1] - inset)
                        rings.append(at(x + u - v * turn, y + v + u * turn,
                                        z + (lean * sx + tip * sy if z > 0 else 0)))
                colour = new_brick_tint(x, y, rng)
                sides = [(i, (i + 1) % 4, 4 + (i + 1) % 4, 4 + i) for i in range(4)]
                sides += [(4 + i, 4 + (i + 1) % 4, 8 + (i + 1) % 4, 8 + i) for i in range(4)]
                centre = at(x, y, 0.0)
                sheet(brick, rings, sides + [(8, 9, 10, 11)],
                      lambda p: (p[0] - centre[0], p[1] - centre[1], out * 0.004),
                      [shade(colour, 0.35)] * 4 + [shade(colour, 0.92)] * 4 + [colour] * 4, False)
                # The upright joint before this brick.
                if a - low > 0.03 and rng.random() < 0.88:
                    z, w, edge = rng.uniform(0.008, 0.024), rng.uniform(0.007, 0.012), y
                    low_y, high_y, middle = edge - 0.036, edge + 0.036, a - 0.005
                    quad(mortar, [at(middle - w, low_y, -0.008), at(middle, low_y, z),
                                  at(middle + w, low_y, -0.008),
                                  at(middle - w, high_y, -0.008),
                                  at(middle + rng.uniform(-0.004, 0.004), high_y, z),
                                  at(middle + w, high_y, -0.008)],
                         [(0, 1, 4, 3), (1, 2, 5, 4)], mortar_tint(rng, y0))
        # The bed joint below this course.
        below, above = spans(y0 - COURSE / 2), spans(y0 + COURSE / 2)
        for low, high in [(max(a, c), min(b, d)) for a, b in below
                          for c, d in above if min(b, d) - max(a, c) > 0.05]:
            xs = spread(low, high, max(1, round((high - low) / 0.16)))
            rows = []
            for x in xs:
                x += rng.uniform(-0.03, 0.03) if low < x < high else 0.0
                y, thick = y0 + crooked(x, y0), rng.uniform(0.005, 0.009)
                swell = rng.uniform(0.014, 0.034) if rng.random() < 0.7 else 0.004
                sag = -0.3 * max(swell - 0.01, 0.0)
                rows.append([at(x, y + thick, -0.006), at(x, y + sag + thick * 0.3, swell),
                             at(x, y + sag * 1.5 - thick * 1.3, swell * 0.4),
                             at(x, y + sag - thick * 1.4, -0.006)])
            quad(mortar, [p for r in rows for p in r], grid_faces(len(rows), 4),
                 mortar_tint(rng, y0), True)
            for _ in range(int((high - low) * rng.uniform(0.0, 0.9) + 0.4)):
                # Here so much came out that it ran down over the bricks.
                x, long = rng.uniform(low + 0.03, high - 0.03), rng.uniform(0.02, 0.07)
                wide = rng.uniform(0.008, 0.022)
                y = y0 + crooked(x, y0)
                rows = [[at(x - wide * k, y - long * i / 3, 0.012),
                         at(x + wide * 0.2, y - long * i / 3 - 0.004, 0.028 - 0.002 * i),
                         at(x + wide * k, y - long * i / 3, 0.012)]
                        for i, k in enumerate((1.0, 0.85, 0.7, 0.25))]
                quad(mortar, [p for r in rows for p in r], grid_faces(4, 3), mortar_tint(rng, y0),
                     True)


def new_brick_tint(x, y, rng):
    """Most new bricks are alike; some are burnt too much or too little."""
    kind = rng.random()
    for share, base in ((0.10, (0.52, 0.47, 0.50)), (0.24, (1.0, 0.92, 0.80)),
                        (0.42, (0.80, 0.68, 0.64)), (1.0, (0.94, 0.86, 0.82))):
        if kind < share:
            break
    return tuple(p * q for p, q in zip(tint(rng, base, 0.12), fresh_tint((x, y, 0.0))))


def mortar_tint(rng, y):
    base = tint(rng, (0.88, 0.86, 0.8), 0.06)
    return mix(mul(base, 0.7), base, smoothstep(-0.25, 0.1, y))


def build_brickwork(batch, rng):
    """The wall with which the Masons have closed the old mouth, seen from both sides, the crawl
    hole with its ragged edge, and what they left lying at its foot."""
    first = math.floor((BED - 0.06) / COURSE)
    last = math.ceil((MOUTH_Y + MOUTH_R + 0.08) / COURSE)
    inner_last = math.ceil((SPRING + RISE + 0.08) / COURSE)
    # The board over the hole takes the place of one course.
    board = math.floor(GAP_TOP / COURSE + 1e-6) + 1

    def bites():
        """How far the bricks beside the hole are broken off, by side and course."""
        result, depth = {}, 0.0
        for side in (-1, 1):
            for course in range(first, board + 1):
                if rng.random() < 0.7:
                    deep = rng.random() < 0.6
                    depth = rng.uniform(0.05, 0.17) if deep else rng.uniform(0.004, 0.03)
                result[course, side] = depth
        return result

    def spans_with(half_at, bite):
        def spans(y):
            half, course = half_at(y), math.floor(y / COURSE)
            if course >= board:
                return [(-half, half)]
            return [(-half, -GAP_HALF - bite.get((course, -1), 0.01)),
                    (GAP_HALF + bite.get((course, 1), 0.01), half)]
        return spans

    def missing(x, y):
        if abs(x) < GAP_HALF + 0.1 and 0 < y - board * COURSE < COURSE:
            return 0.45
        return 0.12 if math.hypot(x, y - GAP_TOP) < 0.75 else 0.004

    hole = [(GAP_HALF + 0.004, BED - 0.1), (GAP_HALF + 0.004, GAP_TOP + 0.002),
            (-GAP_HALF - 0.004, GAP_TOP + 0.002), (-GAP_HALF - 0.004, BED - 0.1)]
    for face_z, out, half_at, top in ((FRONT_Z + 0.001, 1, mouth_half, last),
                                      (BACK_Z - 0.001, -1, lambda y: HALF + 0.06, inner_last)):
        leaf(batch, "Brickwork", face_z, out, spans_with(half_at, bites()), range(first, top),
             missing, rng)
        # A sheet of mortar behind the bricks closes the wall.
        outline = [hole[0], (half_at(BED), BED - 0.1)]
        heights = [0.0] + spread(MOUTH_Y, top * COURSE, 14)
        outline += [(half_at(y), y) for y in heights] + [(-half_at(y), y) for y in heights[::-1]]
        outline += [(-half_at(BED), BED - 0.1), hole[3], hole[2], hole[1]]
        outline = [q for i, q in enumerate(outline) if math.dist(q, outline[i - 1]) > 1e-4]
        flat, triangles = triangulate(outline, [], [])
        layers = [("Brickwork", "zone_5_mortar", -LEAF_DEPTH, (0.42, 0.40, 0.36)),
                  ("BrickworkShadow", "zone_5_mortar", -LEAF_DEPTH, geo.WHITE)]
        layers += [("BrickworkFar", "brick_fresh", 0.012, (0.84, 0.80, 0.76))] if out > 0 else []
        for name, material, forward, colour in layers:
            sheet(batch.part(name, material), [(x, y, face_z + out * forward) for x, y in flat],
                  triangles, (0, 0, out), colour, False)

    # The sides of the hole: the ends of the bricks in the middle of the wall.
    brick, mortar = batch.part("Brickwork", NEW_BRICK), batch.part("Brickwork", "zone_5_mortar")
    middle, deep = (FRONT_Z + BACK_Z) / 2, FRONT_Z - BACK_Z - 2 * LEAF_DEPTH + 0.01
    for course in range(first, board):
        for side in (-1, 1):
            y = min((course + 0.5) * COURSE, GAP_TOP - 0.037)
            box(brick, Frame((side * (GAP_HALF + rng.uniform(0.002, 0.018) + 0.12), y, middle)),
                (0, 0, 0),
                (0.24, COURSE - rng.uniform(0.010, 0.018), deep),
                shade(new_brick_tint(0, y, rng), 0.8), 0.008)
            box(mortar, Frame((side * (GAP_HALF + 0.135), y + COURSE / 2, middle)), (0, 0, 0),
                (0.24, 0.02, deep - 0.01), shade(mortar_tint(rng, y), 0.8))
    wood, thick = batch.part("Brickwork", "wood_dark"), board * COURSE - GAP_TOP - 0.004
    box(wood, Frame((0.03, GAP_TOP + 0.002 + thick / 2, middle)), (0, 0, 0),
        (2 * GAP_HALF + 0.42, thick, FRONT_Z - BACK_Z + 0.05), (0.82, 0.74, 0.60), 0.005)
    _mortar_around_the_mouth(mortar, rng)
    _dropped_mortar(batch, rng)


def _mortar_around_the_mouth(mortar, rng):
    """The gap between the brickwork and the old tunnel is stuffed with mortar."""
    ways = [(-MOUTH_R, y) for y in spread(BED, MOUTH_Y, 14)]
    ways += [(MOUTH_R * math.cos(t), MOUTH_Y + MOUTH_R * math.sin(t))
             for t in spread(math.pi, 0, 66)[1:]]
    ways += [(MOUTH_R, y) for y in spread(MOUTH_Y, BED, 14)[1:]]
    rows = []
    for x, y in ways:
        inward = unit((-x, -max(y - MOUTH_Y, 0.0), 0.0))
        wide, high = rng.uniform(0.004, 0.06), rng.uniform(0.012, 0.045)
        rows.append([(x - inward[0] * 0.02, y - inward[1] * 0.02, FRONT_Z + high),
                     (x + inward[0] * wide * 0.5, y + inward[1] * wide * 0.5,
                      FRONT_Z + high * 0.8),
                     (x + inward[0] * wide, y + inward[1] * wide, FRONT_Z + 0.006)])
    colours = [shade(mortar_tint(rng, y), rng.uniform(0.7, 1.0)) for _, y in ways
               for _ in range(3)]
    sheet(mortar, [p for r in rows for p in r], grid_faces(len(rows), 3), (0, 0, 1), colours)


def _dropped_mortar(batch, rng):
    mortar, brick = batch.part("Brickwork", "zone_5_mortar"), batch.part("Brickwork", NEW_BRICK)
    for z0, z1, wide, count in ((FRONT_Z + 0.03, FRONT_Z + 0.42, 2.45, 46),
                                (BACK_Z - 0.04, BACK_Z - 0.6, 1.4, 34)):
        for _ in range(count):
            x, near = rng.uniform(-wide, wide), rng.random() ** 2
            if abs(x) < GAP_HALF and rng.random() < 0.5:
                continue
            things.splat(mortar, x, BED + 0.004, lerp(z0, z1, near),
                  rng.uniform(0.02, 0.10) * (1.2 - near), rng.uniform(0.005, 0.013), rng,
                  shade(mortar_tint(rng, -1), rng.uniform(0.55, 0.85)))
    for z0, z1, wide, count in ((FRONT_Z + 0.06, FRONT_Z + 0.7, 1.2, 9),
                                (BACK_Z - 0.08, BACK_Z - 1.1, 1.35, 20)):
        for _ in range(count):
            # Shards of bricks, half sunk in the silt.
            x, z = rng.choice((-1, 1)) * rng.uniform(0.42, wide), rng.uniform(z0, z1)
            box(brick, Frame((x, BED + 0.006, z)), (0, 0, 0),
                (rng.uniform(0.04, 0.13), 0.05, rng.uniform(0.04, 0.10)),
                shade(new_brick_tint(0, -1, rng), 0.85), 0.009, rng.uniform(0, 3),
                rng.uniform(-0.3, 0.3))
    for path, block in BLOCKS.items():
        if path.startswith("Props/LooseBrick"):
            # Two bricks on each other: a single one is only half as high as the block.
            w, h, d = (float(k) for k in block.size)
            f = Frame(tuple(map(float, block.center)), rng.uniform(-0.05, 0.05))
            for level in (-1, 1):
                box(brick, f, (0, level * h / 4, 0), (w - 0.02, h / 2 - 0.004, d - 0.02),
                    new_brick_tint(0, -0.7, rng), 0.007, level * rng.uniform(0.02, 0.1))


# --- What grows and hangs in the passage -------------------------------------------------

def moss_patch(part, place, out, radius, rng, stretch=1.0):
    """A thin ragged patch of moss on a surface that looks along `out`."""
    side = unit(geo.cross(out, (0.0, 1.0, 0.0) if abs(out[1]) < 0.9 else (1.0, 0.0, 0.0)))
    up, n = geo.cross(side, out), 10
    high = rng.uniform(0.004, 0.012)
    rim, inner = [], []
    for i in range(n):
        t, k = 2 * math.pi * i / n + rng.uniform(-0.2, 0.2), radius * rng.uniform(0.45, 1.3)
        flat = add(mul(side, k * stretch * math.cos(t)), mul(up, k * math.sin(t)))
        rim.append(add(add(place, flat), mul(out, -0.006)))
        inner.append(add(add(place, mul(flat, rng.uniform(0.5, 0.75))),
                         mul(out, high * rng.uniform(0.6, 1.3))))
    faces = [(i, (i + 1) % n, n + (i + 1) % n, n + i)
             for i in range(n)] + [(n + i, n + (i + 1) % n, 2 * n) for i in range(n)]
    colour = tint(rng, (0.62, 0.66, 0.50), 0.22)
    sheet(part, rim + inner + [add(place, mul(out, high))], faces, out,
          [shade(colour, 0.7)] * n + [colour] * (n + 1))


def strands(part, place, out, count, length, rng, spread_m=0.07):
    """Threads of slime that hang limp since the water has gone."""
    side = unit(geo.cross(out, (0.0, 1.0, 0.0)))
    for _ in range(count):
        at = add(place, mul(side, rng.gauss(0, spread_m)))
        long, wide = length * rng.uniform(0.35, 1.2), rng.uniform(0.003, 0.008)
        rows, drift = [], 0.0
        for i, k in enumerate((1.0, 0.8, 0.1)):
            drift += rng.uniform(-0.01, 0.01)
            p = add(at, (0.0, -long * i / 2, 0.0))
            p = add(add(p, mul(side, drift)), mul(out, 0.006 + 0.008 * (i == 0)))
            rows.append([add(p, mul(side, -wide * k)), add(p, mul(side, wide * k))])
        sheet(part, [p for r in rows for p in r], grid_faces(3, 2), out,
              tint(rng, (0.52, 0.60, 0.36), 0.25), False)


def build_growth(batch, rng):
    def is_free(side, y, z):
        return not any(s == side and math.hypot(z - cz, y - cy) < r + 0.05
                       for s, cy, cz, r in CULVERTS) and \
            not any(s == side and abs(z - cz) < w / 2 + 0.1 and abs(y - cy) < h / 2 + 0.05
                    for s, cy, cz, w, h in FALLEN)

    for _ in range(95):
        # Moss grows in colonies: thickest just below the line of the water and at the foot of
        # the walls.
        side, z0 = rng.choice((-1, 1)), rng.uniform(END_Z + 0.3, BACK_Z - 0.4)
        low = rng.random() < 0.35
        y0 = BED + abs(rng.gauss(0, 0.12)) if low else rng.gauss(-0.1, 0.07)
        for _ in range(rng.randrange(2, 6)):
            z, y = z0 + rng.gauss(0, 0.16), y0 + rng.gauss(0, 0.05)
            if not is_free(side, y, z) or not END_Z < z < BACK_Z:
                continue
            on_rib = near_rib(z) < 0.0
            place = wall_point(side, z, y, RIB_OUT if on_rib else 0.0)
            part = batch.part(f"Passage{section(z)}", "moss")
            moss_patch(part, place, (-side, 0.0, 0.0), rng.uniform(0.02, 0.06), rng,
                       rng.uniform(1.0, 2.2))
            if not low and rng.random() < 0.6:
                strands(part, place, (-side, 0.0, 0.0), rng.randrange(3, 8),
                        rng.uniform(0.06, 0.22), rng)
    for side, y, z, r in CULVERTS:
        part = batch.part(f"Passage{section(z)}", "moss")
        for i in range(5):
            strands(part, (side * (HALF - 0.028), y - r * 0.85 - 0.02, z + (i - 2) * r * 0.4),
                    (-side, 0, 0), 5, 0.4, rng, 0.05)
            moss_patch(part, (side * (HALF - 0.026), y - r * 0.98, z + (i - 2) * r * 0.42),
                       (-side, 0.0, 0), 0.05, rng, 1.4)


# --- Things ------------------------------------------------------------------------------

WET_WOOD = [(0.80, 0.76, 0.62), (0.70, 0.68, 0.56), (0.78, 0.70, 0.56), (0.66, 0.68, 0.54)]


def old_wood(rng):
    return tint(rng, rng.choice(WET_WOOD), 0.12)


def fish(part, frame, length, rng, bend=0.0):
    """A dead fish that lies on its side."""
    stations = [(-0.5, 0.01, 0.008), (-0.42, 0.075, 0.05), (-0.2, 0.12, 0.075), (0.1, 0.10, 0.06),
                (0.35, 0.04, 0.025), (0.44, 0.025, 0.012)]
    sides, vertices, colours = 6, [], []
    grey = tint(rng, (0.8, 0.82, 0.76), 0.12)
    for u, wide, thick in stations:
        for j in range(sides):
            a = 2 * math.pi * j / sides
            vertices.append(frame(u * length, 0.04 * length + thick * length * math.sin(a),
                                  (wide * math.cos(a) + bend * u * u) * length))
            colours.append(shade(grey, 1.15 if math.cos(a) < 0 else 0.55))
    faces = [(i * sides + j, i * sides + (j + 1) % sides, (i + 1) * sides + (j + 1) % sides,
              (i + 1) * sides + j)
             for i in range(len(stations) - 1) for j in range(sides)]
    part.add(vertices, [f[::-1] for f in faces], colours, True)
    tail = [frame(0.42 * length, 0.045 * length, bend * 0.18 * length),
            frame(0.62 * length, 0.03 * length, (0.13 + bend * 0.3) * length),
            frame(0.55 * length, 0.04 * length, bend * 0.28 * length),
            frame(0.62 * length, 0.05 * length, (-0.13 + bend * 0.3) * length)]
    sheet(part, tail, [(0, 1, 2), (0, 2, 3)], (0, 1, 0), shade(grey, 0.8), False)


def fish_cage(batch, name, block, rng, is_open, fishes):
    """A cage of laths over netting, as large as its block. An open one shows what is inside."""
    timber, net = batch.part(name, "wood_dark"), batch.part(name, "rope")
    w, h, d = (float(k) for k in block.size)
    f = Frame((float(block.center[0]), float(block.low[1]), float(block.center[2])))
    post = 0.05
    for sx in (-1, 1):
        for sz in (-1, 1):
            box(timber, f, (sx * (w - post) / 2, h / 2, sz * (d - post) / 2), (post, h, post),
                shade(old_wood(rng), 0.8), 0.006)
    for y in (0.03, h - 0.03):
        for s in (-1, 1):
            box(timber, f, (0, y, s * (d / 2 - 0.02)), (w - 2 * post, 0.06, 0.03), old_wood(rng))
            box(timber, f, (s * (w / 2 - 0.02), y, 0), (0.03, 0.06, d - 2 * post), old_wood(rng))
    # Upright laths, close together: whoever crouches behind the cage is hidden.
    for s in (-1, 1):
        for along, across, turned in ((w, d, False), (d, w, True)):
            count = round((along - 2 * post) / 0.085)
            for i in range(count):
                if rng.random() < 0.05:
                    continue
                t = (i + 0.5) / count * (along - 2 * post) - (along - 2 * post) / 2
                size, at = 0.056 * rng.uniform(0.85, 1.1), (across / 2 - 0.008) * s
                top = h - 0.012 - (rng.uniform(0.0, 0.12) if rng.random() < 0.15 else 0.0)
                c = old_wood(rng)
                if turned:
                    box(timber, f, (at, top / 2, t), (0.014, top, size), c, 0.0, 0.0, 0.0,
                        ("-y",))
                else:
                    box(timber, f, (t, top / 2, at), (size, top, 0.014), c, 0.0, 0.0,
                        rng.uniform(-0.02, 0.02), ("-y",))
    cord = tint(rng, (0.62, 0.62, 0.46), 0.08)
    inner_w, inner_d = w / 2 - 0.035, d / 2 - 0.035
    for s in (-1, 1):
        for i in range(1, 8):
            y = h * i / 8
            tube(net, [f(-inner_w, y, s * inner_d), f(inner_w, y, s * inner_d)], 0.004, 3, cord,
                 False)
            tube(net, [f(s * inner_w, y, -inner_d), f(s * inner_w, y, inner_d)], 0.004, 3, cord,
                 False)
    # The bottom, and a lid of laths. The lid of an open cage covers only half of it.
    sheet(timber, [f(-inner_w, 0.03, -inner_d), f(inner_w, 0.03, -inner_d),
                   f(inner_w, 0.03, inner_d), f(-inner_w, 0.03, inner_d)], [(0, 1, 2, 3)],
          (0, 1, 0), (0.4, 0.4, 0.32), False)
    lid = 0.0 if is_open else -d / 2 + 0.02
    count = round((d / 2 - 0.02 - lid) / 0.085)
    for i in range(count):
        z = lid + (i + 0.5) * (d / 2 - 0.02 - lid) / count
        box(timber, f, (rng.uniform(-0.006, 0.006), h - 0.008, z), (w - 0.01, 0.016, 0.066),
            old_wood(rng), 0.0, rng.uniform(-0.015, 0.015))
    if is_open:
        for i in range(1, 9):
            x = lerp(-inner_w, inner_w, i / 9)
            tube(net, [f(x, h - 0.02, -inner_d), f(x, h - 0.05, -inner_d / 2),
                       f(x, h - 0.02, 0.0)], 0.004, 3, cord, False)
        for i in range(1, 5):
            z = -inner_d * i / 5
            sag = -0.03 * math.sin(math.pi * i / 5)
            tube(net, [f(-inner_w, h - 0.02 + sag, z), f(inner_w, h - 0.02 + sag, z)], 0.004, 3,
                 cord, False)
    for i in range(fishes):
        place = f.moved(rng.uniform(-0.22, 0.22) * w, 0.03 + 0.03 * i,
                        -d * rng.uniform(0.05, 0.34) if is_open else rng.uniform(-0.3, 0.3) * d,
                        rng.uniform(0, 6.28))
        fish(batch.part(name, "zone_5_fish"), place, rng.uniform(0.26, 0.4), rng,
             rng.uniform(-0.25, 0.25))


def crate(batch, name, frame, size, rng, is_open=False, handles=(-1, 1)):
    """A crate of boards that stands on the origin of the frame, with rope handles at its ends."""
    part, (w, h, d) = batch.part(name, "wood_dark"), size
    base, t = old_wood(rng), 0.02
    rows = max(2, round(h / 0.15))
    for r in range(rows):
        y, high = (r + 0.5) * h / rows, h / rows - 0.011
        for s in (-1, 1):
            box(part, frame, (0, y, s * (d / 2 - t)), (w - 0.012, high, t), tint(rng, base, 0.22),
                0.0, 0.0, 0.0, () if is_open else ("-z" if s > 0 else "+z",))
            box(part, frame, (s * (w / 2 - 1.6 * t), y, 0), (t, high, d - 4 * t),
                tint(rng, base, 0.22), 0.0, 0.0, 0.0, ("-z", "+z"))
    for s in (-1, 1):
        # Battens hold the boards together.
        for k in (-1, 1):
            box(part, frame, (k * (w / 2 - 0.05), h / 2, s * (d / 2 - t / 2)),
                (0.07, h - 0.01, t), shade(base, 0.85), 0.003, 0.0, 0.0, ("-y",))
            box(part, frame, (s * (w / 2 - t / 2), h / 2, k * (d / 2 - 0.055)),
                (t, h - 0.01, 0.06), shade(base, 0.85), 0.003, 0.0, 0.0, ("-y",))
    count = max(3, round(d / 0.14))
    for i in range(count):
        z = (i + 0.5) * d / count - d / 2
        if is_open:
            box(part, frame, (0, 0.02, z), (w - 0.06, 0.02, d / count), shade(base, 0.6), 0.0,
                0.0, 0.0, ("-y",))
        else:
            box(part, frame, (rng.uniform(-0.004, 0.004), h - 0.009, z),
                (w, 0.02, d / count - 0.01), tint(rng, base, 0.22), 0.0, 0.0, 0.0, ("-y",))
    for s in handles:
        # A loop of rope through two holes, with its knots inside.
        y, x = h * 0.68, s * (w / 2 + 0.002)
        loop = [frame(x - s * 0.02, y, -0.11)]
        for k in range(9):
            a = math.pi * k / 8
            loop.append(frame(x + s * (0.012 + 0.016 * math.sin(a)),
                              y - 0.012 - 0.075 * math.sin(a) ** 0.7, -0.105 * math.cos(a)))
        loop.append(frame(x - s * 0.02, y, 0.11))
        tube(batch.part(name, "rope"), loop, 0.0095, 6, tint(rng, (0.36, 0.33, 0.27), 0.12),
             False)


def bricks_in_crate(batch, name, frame, size, rng):
    """New bricks for the wall, which the Masons brought in this crate."""
    w, h, d = size
    part = batch.part(name, NEW_BRICK)
    rows, columns = max(1, int((w - 0.1) / 0.26)), max(1, int((d - 0.1) / 0.13))
    for i in range(rows):
        for j in range(columns):
            for level in range(2):
                if level == 1 and rng.random() < 0.4:
                    continue
                at = ((i + 0.5) * (w - 0.1) / rows - (w - 0.1) / 2, h - 0.17 + level * 0.072,
                      (j + 0.5) * (d - 0.1) / columns - (d - 0.1) / 2)
                box(part, frame, at, (0.245, 0.066, 0.118), tint(rng, (0.95, 0.86, 0.8), 0.13),
                    0.005, rng.uniform(-0.05, 0.05))


def crates(batch, path, rng, layout):
    """A stack that fills its block. `layout` lists crates as shares of the block: from and to
    along x, y and z, and what is special about each."""
    block = BLOCKS[path]
    name, low, size = f"Things{section(float(block.center[2]))}", block.low, block.size
    for (x0, x1), (y0, y1), (z0, z1), special in layout:
        inner = [float(size[k]) * (b - a)
                 for k, (a, b) in enumerate(((x0, x1), (y0, y1), (z0, z1)))]
        place = [float(low[k]) + float(size[k]) * (a + b) / 2
                 for k, (a, b) in enumerate(((x0, x1), (y0, y1), (z0, z1)))]
        turned = inner[2] > inner[0]
        f = Frame((place[0], place[1] - inner[1] / 2, place[2]),
                  (math.pi / 2 if turned else 0.0) + rng.uniform(-0.012, 0.012))
        wide, deep = (inner[2], inner[0]) if turned else (inner[0], inner[2])
        box_size = (wide - 0.012, inner[1] - 0.002, deep - 0.012)
        crate(batch, name, f, box_size, rng, special == "bricks")
        if special == "bricks":
            bricks_in_crate(batch, name, f, box_size, rng)


def build_pipes(batch, rng):
    """Iron pipes with sockets, stacked on two timbers and held by ropes."""
    block = BLOCKS["Props/Pipes"]
    name = f"Things{section(float(block.center[2]))}"
    low, high = [float(k) for k in block.low], [float(k) for k in block.high]
    r, sides = float(block.size[0]) / 6, 10
    rise = r * math.sqrt(3)
    iron, ends = batch.part(name, "rust"), batch.part(name, "darkness")
    timbers = 0.05
    layers = round((high[1] - low[1] - timbers - 2 * r) / rise) + 1
    for layer in range(layers):
        for i in range(3 if layer % 2 == 0 else 2):
            x = low[0] + r * (2 * i + (1 if layer % 2 == 0 else 2))
            y = low[1] + timbers + r + layer * rise
            colour = tint(rng, (0.86, 0.80, 0.74), 0.16)
            z0, z1 = low[2] + rng.uniform(0.0, 0.05), high[2] - rng.uniform(0.0, 0.05)
            tube(iron, [(x, y, z0), (x, y, z1)], r - 0.013, sides, colour, False)
            for end, way, socket in ((z0, 1, layer % 2 == i % 2), (z1, -1, layer % 2 != i % 2)):
                # A pipe has its socket at one end.
                outer = r - 0.001 if socket else r - 0.013
                profile = [(outer, 0.16 if socket else 0.05), (outer, 0.0), (outer - 0.022, 0.0),
                           (outer - 0.022, 0.14)]
                rows = [[(x + q * math.cos(t), y + q * math.sin(t), end + way * u)
                         for t in spread(0, 2 * math.pi, sides)] for q, u in profile]
                for n, (row, following) in enumerate(zip(rows, rows[1:])):
                    # The outside, the rim, and the inside.
                    facing = [lambda p, cx=x, cy=y: (p[0] - cx, p[1] - cy, 0), (0, 0, -way),
                              lambda p, cx=x, cy=y: (cx - p[0], cy - p[1], 0)][n]
                    grid_sheet(iron, [row, following], facing,
                               shade(colour, 1.0 if n < 2 else 0.4), n != 1)
                sheet(ends, rows[3][:-1], [tuple(range(sides))], (0, 0, -way), geo.WHITE, False)
    middle = (low[0] + high[0]) / 2
    for z in (low[2] + 0.7, high[2] - 0.8):
        box(batch.part(name, "wood_dark"), Frame((middle, low[1] + timbers / 2, z)), (0, 0, 0),
            (high[0] - low[0], timbers, 0.1), old_wood(rng), 0.006)
        top = low[1] + timbers + 2 * r + (layers - 1) * rise + 0.008
        loop = [(low[0] - 0.006, low[1] + timbers + 0.02), (low[0] - 0.006, top - r),
                (low[0] + r * 0.6, top), (high[0] - r * 0.6, top), (high[0] - 0.02, top - r)]
        for k in (0.0, 0.028):
            tube(batch.part(name, "rope"), [(x, y, z + k) for x, y in loop], 0.012, 5,
                 tint(rng, (0.36, 0.33, 0.27), 0.1), False)


def mason_tools(batch, rng):
    """The tub of mortar with the trowel in it, and some bricks, on the cage behind the
    brickwork."""
    block = BLOCKS["Props/FishCage"]
    name, top = "Things1", float(block.high[1])
    f = Frame((float(block.center[0]) + 0.06, top, float(block.center[2]) + 0.18), 0.22)
    wood, mortar = batch.part(name, "wood_dark"), batch.part(name, "zone_5_mortar")
    w, h, d, t, lean = 0.56, 0.17, 0.34, 0.018, 0.05
    base = (0.86, 0.78, 0.64)
    for s in (-1, 1):
        for y0, y1 in ((0.0, h / 2 - 0.002), (h / 2, h)):
            wide = [w / 2 - lean * (1 - y / h) for y in (y0, y1)]
            deep = [d / 2 - lean * (1 - y / h) for y in (y0, y1)]
            for along, across, turned in ((wide, deep, False), (deep, wide, True)):
                corner = []
                for out in (0.0, -t):
                    for k, y in enumerate((y0, y1)):
                        for e in (-1, 1):
                            p = (e * along[k], y, s * (across[k] + out))
                            corner.append(f(p[2], p[1], p[0]) if turned else f(*p))
                centre = mul((sum(p[0] for p in corner), sum(p[1] for p in corner),
                              sum(p[2] for p in corner)), 1 / 8)
                faces = [(0, 1, 3, 2), (4, 5, 7, 6), (2, 3, 7, 6), (0, 2, 6, 4), (1, 3, 7, 5)]
                sheet(wood, corner, faces, lambda q, c=centre: geo.sub(q, c),
                      tint(rng, base, 0.1), False)
        box(wood, f, (0, h - 0.02, s * (d / 2 + 0.008)), (w + 0.12, 0.034, 0.02),
            tint(rng, base, 0.08), 0.004)
    rows = []
    for x in spread(-w / 2 + 0.03, w / 2 - 0.03, 9):
        heap = h - 0.05 + 0.02 * smoothstep(0.1, 0.25, x)
        rows.append([f(x, heap + 0.03 * perlin(x * 9, 0, z * 9, 1.0), z)
                     for z in spread(-d / 2 + 0.03, d / 2 - 0.03, 6)])
    grid_sheet(mortar, rows, (0, 1, 0), (0.8, 0.78, 0.72))
    trowel(batch, name, f.moved(-0.08, h - 0.03, 0.02), rng)
    for i, (x, y, z, yaw) in enumerate(((-0.12, 0, -0.42, 0.1), (0.15, 0, -0.44, -0.08),
                                        (-0.1, 0.07, -0.43, -0.1), (-0.14, 0, -0.56, 0.05))):
        box(batch.part(name, NEW_BRICK),
            Frame(add((float(block.center[0]), top, float(block.center[2]) + 0.12),
                      (x, y + 0.035, z))), (0, 0, 0),
            (0.25, 0.066, 0.12), tint(rng, (0.95, 0.86, 0.8), 0.12), 0.006, yaw)


def trowel(batch, name, f, rng):
    """Its blade stands in the mortar, and the handle leans up out of it."""
    iron, wood = batch.part(name, "lamp_metal"), batch.part(name, "wood")
    along, side = unit((0.45, 0.86, 0.22)), unit((-0.2, 0.0, 0.42))
    normal = geo.cross(along, side)
    origin = f.origin

    def at(u, v, n=0.0):
        return add(origin, add(mul(along, u), add(mul(side, v), mul(normal, n))))
    blade = [at(-0.08, 0.0), at(0.05, 0.055), at(0.09, 0.02), at(0.09, -0.02), at(0.05, -0.055)]
    for n in (1, -1):
        sheet(iron, [add(p, mul(normal, 0.0012 * n)) for p in blade], [tuple(range(5))],
              mul(normal, n), (0.95, 0.95, 0.95), False)
    tube(iron, [at(0.08, 0), at(0.12, 0, 0.004), at(0.135, 0, 0.03), at(0.165, 0, 0.04)], 0.005,
         5, (0.85, 0.85, 0.85), False)
    tube(wood, [at(0.16, 0, 0.04), at(0.18, 0, 0.041), at(0.23, 0, 0.043), at(0.28, 0, 0.045),
                at(0.29, 0, 0.045)],
         [0.011, 0.014, 0.012, 0.016, 0.011], 7, (0.98, 0.86, 0.7))


def bones(batch, rng):
    """What the feelers have left on the edge of the ledges."""
    for pool, z in ((POOLS[0], -38.3), (POOLS[0], -41.6), (POOLS[1], -58.2), (POOLS[1], -61.7)):
        part = batch.part(f"Passage{section(z)}", "zone_5_fish")
        x = pool.edge - pool.side * rng.uniform(0.09, 0.16)
        f = Frame((x, BED + 0.01, z), rng.uniform(0, 6.28))
        long = rng.uniform(0.2, 0.3)
        colour = (0.95, 0.92, 0.8)
        tube(part, [f(-long / 2, 0.004, 0), f(0, 0.007, 0.01), f(long / 2, 0.004, 0)], 0.0035, 3,
             colour, False)
        for i in range(8):
            u = lerp(-long * 0.3, long * 0.4, i / 7)
            reach = 0.045 * math.sin(math.pi * (i + 1.5) / 10)
            for s in (-1, 1):
                tube(part, [f(u, 0.005, 0.006), f(u + 0.014, 0.004, s * reach)], 0.002, 3, colour,
                     False)
        geo.lathe(part, f.moved(-long / 2 - 0.02, 0.0, 0.0),
                  [(0.022, 0.0), (0.016, 0.012), (0.0, 0.016)], 6, shade(colour, 0.9), True,
                  (1.4, 0.8))


# --- The shaft and the way out -----------------------------------------------------------

def dry_tint(p):
    """Up here the water never comes: dust, pale salts and soot."""
    x, y, z = p
    k = 0.88 + 0.16 * perlin(x, y, z, 0.6) + 0.12 * perlin(x, y, z, 1.7)
    k *= 1 - 0.3 * smoothstep(0.35, 0.0, y - UPPER) * (y > UPPER - 0.1)
    return mul((1.0, 0.97, 0.92), k)


def upright(part, a, b, bottom, top, facing, colour, step=0.45):
    """A flat wall between two places in plan. `bottom` is a height or one per point along it."""
    length = math.dist(a, b)
    ts = spread(0.0, 1.0, max(1, math.ceil(length / step)))
    ts = [t for t, _ in bottom] if isinstance(bottom, list) else ts
    feet = [y for _, y in bottom] if isinstance(bottom, list) else [bottom] * len(ts)
    lines = max(2, math.ceil((top - min(feet)) / step))
    rows = []
    for t, y0 in zip(ts, feet):
        x, z = lerp(a[0], b[0], t), lerp(a[1], b[1], t)
        row = []
        for k in range(lines + 1):
            y = lerp(y0, top, k / lines)
            bump = 0.012 * perlin(x, y, z, 1.1) * smoothstep(0.0, 0.25, min(t, 1 - t) * length)
            row.append((x + facing[0] * bump, y, z + facing[2] * bump))
        rows.append(row)
    grid_sheet(part, rows, facing, colour)


def build_way_out(batch, vaults, rng):
    """The shaft with its rungs, the landing at its top and the corridor to the hall. Its walls
    are built up to a ceiling of stone slabs."""
    name = "WayOut"
    wall, stone = batch.part(name, "brick_wall"), batch.part(name, "stone")
    way = "Connections/WayOut/"
    left = float(BLOCKS[way + "WallLeft"].high[0])
    corner = float(BLOCKS[way + "CorridorWallRight"].low[0])
    hall = float(BLOCKS[way + "WallHall"].low[2])
    sluice = float(BLOCKS[way + "WallSluice"].high[2])
    top = UPPER_CEILING + 0.01

    # The shaft. Its sides begin exactly at the edge of the vault.
    over = [(a, _arch(a)[0]) for a in ANGLES if _arch(a)[0] <= SHAFT_X + 1e-6]
    for z, way_z in ((SHAFT_Z[1], -1), (SHAFT_Z[0], 1)):
        bottom = []
        for a, _ in over:
            x, y, _ = vault_point(a, z)
            bottom.append(((x + HALF) / (SHAFT_X + HALF), y))
        bottom[0], bottom[-1] = (0.0, bottom[0][1]), (1.0, bottom[-1][1])
        upright(wall, (-HALF, z), (SHAFT_X, z), bottom, top, (0, 0, way_z), dry_tint)
        # Beside the upper end of the rungs the shaft is narrower than the landing.
        z_far = hall if way_z < 0 else sluice
        upright(wall, (-HALF, z), (-HALF, z_far), UPPER - 0.03, top, (-1, 0, 0), dry_tint)
    upright(wall, (SHAFT_X, SHAFT_Z[0]), (SHAFT_X, SHAFT_Z[1]), vault_height(SHAFT_X), top,
            (-1, 0, 0), dry_tint)
    _trim_of_the_shaft(batch, rng)
    _rungs(batch, rng)

    # The corridor. Below the mouth of the way back it is open to the top, like a shaft.
    high, over_door = DROP_TOP + 0.01, CORRIDOR_TOP + 0.01
    upright(wall, (DROP_X, hall), (-HALF, hall), UPPER - 0.05, top, (0, 0, -1), dry_tint)
    upright(wall, (DROP_X, sluice), (-HALF, sluice), UPPER - 0.05, top, (0, 0, 1), dry_tint)
    upright(wall, (corner, hall), (DROP_X, hall), UPPER - 0.05, high, (0, 0, -1), dry_tint)
    upright(wall, (left, hall), (corner, hall), CORRIDOR_TOP, high, (0, 0, -1), dry_tint)
    upright(wall, (left, sluice), (DROP_X, sluice), UPPER - 0.05, high, (0, 0, 1), dry_tint)
    upright(wall, (DROP_X, sluice), (DROP_X, hall), UPPER_CEILING, high, (-1, 0, 0), dry_tint)
    upright(wall, (left, sluice), (left, hall), UPPER - 0.05, SILL_Y - 0.02, (1, 0, 0), dry_tint)
    upright(wall, (left, hall), (left, DOORWAY_Z), UPPER - 0.05, over_door, (1, 0, 0), dry_tint)
    upright(wall, (corner, hall), (corner, DOORWAY_Z), UPPER - 0.05, over_door, (-1, 0, 0),
            dry_tint)

    def slabs(x0, x1, z0, z1, along_x, height=UPPER_CEILING):
        """Ceiling slabs from wall to wall."""
        at, end = (x0, x1) if along_x else (z0, z1)
        while at < end - 0.01:
            to = min(end, at + rng.uniform(0.55, 0.85))
            to = end if end - to < 0.3 else to
            y = height + rng.uniform(-0.004, 0.016)
            colour = tint(rng, (0.72, 0.7, 0.64), 0.12)
            size = (x1 - x0, 0.12, to - at - 0.008)
            middle = ((x0 + x1) / 2, y + 0.06, (at + to) / 2)
            if along_x:
                size = (to - at - 0.008, 0.12, z1 - z0)
                middle = ((at + to) / 2, y + 0.06, (z0 + z1) / 2)
            box(stone, Frame(middle), (0, 0, 0), size, colour, 0.012, 0.0,
                rng.uniform(-0.004, 0.004))
            at = to
    slabs(DROP_X + 0.01, SHAFT_X + 0.05, sluice - 0.05, hall + 0.02, True)
    slabs(left - 0.05, corner + 0.05, hall + 0.01, DOORWAY_Z, False, CORRIDOR_TOP)
    slabs(left - 0.05, DROP_X + 0.05, sluice - 0.05, hall + 0.05, True, DROP_TOP)
    for x0, x1, z0, z1, y in ((DROP_X + 0.01, SHAFT_X, sluice, hall, UPPER_CEILING),
                              (left, corner, hall, DOORWAY_Z, CORRIDOR_TOP),
                              (left, DROP_X, sluice, hall, DROP_TOP)):
        sheet(stone, [(x, y + 0.05, z) for x, z in ((x0, z0), (x1, z0), (x1, z1), (x0, z1))],
              [(0, 1, 2, 3)], (0, -1, 0), (0.1, 0.1, 0.1), False)
    _upper_floor(batch, rng, left, corner, hall, sluice)
    _things_of_the_corridor(batch, rng, left, corner, hall, sluice)
    # Its own random numbers, so that the corridor stays as it was.
    masonry.use_weather(dry_tint, -99.0)
    _below_the_mouth(batch, random.Random(512), left, corner, hall, sluice)
    _walled_up_exit(batch, random.Random(513), left, corner)


def _trim_of_the_shaft(batch, rng):
    """Bricks on edge around the hole in the vault."""
    part = batch.part("WayOut", "brick_wall")
    zs = spread(SHAFT_Z[0], SHAFT_Z[1], 13)
    ring_of_bricks(part, [((SHAFT_X, vault_height(SHAFT_X), z), (1.0, 0.0, 0.0)) for z in zs],
                   lambda p: (0.12, -1.0, 0.0), -0.03, 0.12, rng)
    first = arch_length(ANGLES[0])
    last = arch_length(next(a for a in ANGLES if abs(_arch(a)[0] - SHAFT_X) < 1e-6))
    count = round((last - first) / COURSE)
    angles = [float(np.interp(lerp(first, last, i / count), _LENGTH,
                              np.linspace(math.pi, 0, 401))) for i in range(count + 1)]
    for z, way in ((SHAFT_Z[0], -1.0), (SHAFT_Z[1], 1.0)):
        points = [(vault_point(a, z), (0.0, 0.0, way)) for a in angles]

        def normal(p):
            a = min(angles, key=lambda k: abs(_arch(k)[0] - p[0]))
            return (*_arch_normal(a), 0.0)
        ring_of_bricks(part, points, normal, -0.03, 0.12, rng)


def _rungs(batch, rng):
    """Iron staples in the wall. STEP_M and the first height are those of
    level/blocks/rungs.gd."""
    basis, place = ZONE.nodes["Connections/WayOut/Rungs"]
    height, step, wide, stand = UPPER - float(place[1]), 0.3, 0.44, 0.1
    out, side = basis[:, 2], basis[:, 0]
    part = batch.part("WayOut", "rust")
    for i in range(int(height / step) + 1):
        y = min(0.15 + i * step, height)
        if y > height - 0.05:
            continue
        droop = rng.uniform(0.0, 0.012)
        points = []
        for a, b, down in ((-1, -0.03, 0), (-1, 0.8, 0), (-0.86, 1.0, droop),
                           (0, 1.0, droop * 1.6), (0.86, 1.0, droop), (1, 0.8, 0), (1, -0.03, 0)):
            p = place + side * a * wide / 2 + out * b * stand
            points.append((float(p[0]), float(p[1]) + y - down, float(p[2])))
        tube(part, points, 0.0125, 6, tint(rng, (0.9, 0.82, 0.76), 0.12), False)


def _upper_floor(batch, rng, left, corner, hall, sluice):
    """Slabs with dust in the joints, and the worn edge above the rungs."""
    stone, dust = batch.part("WayOut", "stone"), batch.part("WayOut", "silt")
    areas = [(left, -HALF, sluice, hall), (left, corner, hall, DOORWAY_Z)]
    for x0, x1, z0, z1 in areas:
        rows = []
        for z in spread(z0, z1, max(2, round((z1 - z0) / 0.3))):
            row = []
            for x in spread(x0, x1 - (0.02 if x1 == -HALF else 0),
                            max(2, round((x1 - x0) / 0.3))):
                wall = min(x - left, z - sluice, abs(z - hall) if x > corner else 9)
                height = 0.012 * perlin(x, 1, z, 1.3) + 0.018 * smoothstep(0.25, 0.0, wall)
                row.append((x, UPPER - 0.012 + height, z))
            rows.append(row)
        grid_sheet(dust, rows, (0, 1, 0),
                   lambda p: mul((1.0, 0.95, 0.86), 0.95 + 0.2 * perlin(*p, 1.0)))
        for column in range(math.floor(x0 / SLAB_WIDE), math.ceil(x1 / SLAB_WIDE)):
            shift = SLAB_LONG / 2 if column % 2 else 0.0
            for k in range(math.floor(z0 / SLAB_LONG) - 1, math.ceil(z1 / SLAB_LONG) + 2):
                xa, xb = max(column * SLAB_WIDE, x0), min((column + 1) * SLAB_WIDE, x1)
                za, zb = max(k * SLAB_LONG - shift, z0), min((k + 1) * SLAB_LONG - shift, z1)
                if xb - xa < 0.05 or zb - za < 0.05:
                    continue
                g, level = 0.005, UPPER + rng.uniform(-0.008, 0.004)
                tx, tz = rng.uniform(-0.008, 0.008), rng.uniform(-0.008, 0.008)
                mx, mz = (xa + xb) / 2, (za + zb) / 2
                edge = 0.02 if xb == -HALF else 0.0
                slab(stone, [(xa + g, za + g), (xb - g + edge, za + g), (xb - g + edge, zb - g),
                             (xa + g, zb - g)],
                     lambda x, z: level + tx * (x - mx) + tz * (z - mz), 0.1 if edge else 0.04,
                     tint(rng, (0.84, 0.8, 0.72), 0.12), 0.035 if edge else 0.015)


def _things_of_the_corridor(batch, rng, left, corner, hall, sluice):
    """What is left of the old plaster, a cable on nails, and a coil of rope on a hook."""
    plaster = batch.part("WayOut", "plaster")
    for a, b, y, wide, high in (((-5.6, hall), (0, 0, -1), 4.45, 2.0, 1.2),
                                ((-3.0, hall), (0, 0, -1), 4.75, 1.5, 0.7),
                                ((-5.6, sluice), (0, 0, 1), 4.3, 2.4, 1.5),
                                ((-2.5, sluice), (0, 0, 1), 4.7, 1.4, 0.8),
                                ((left, -27.7), (1, 0, 0), 4.5, 1.5, 1.2),
                                ((left, -25.0), (1, 0, 0), 4.3, 2.2, 1.3),
                                ((corner, -25.2), (-1, 0, 0), 4.6, 1.9, 0.9)):
        along, seed = (b[2], 0.0, -b[0]), rng.uniform(0, 50)

        def left_over(u, v, w=wide / 2, h=high / 2, k=seed):
            """Above zero where the plaster still holds."""
            rough = 0.55 * perlin(u, v, k, 1.6) + 0.28 * perlin(u, v, k, 5.0)
            return 0.62 - math.hypot(u / w, v / h) + rough + 0.12 * perlin(u, v, k, 13.0)

        def place(u, v, out, m=a, n=b, d=along, h=y):
            return (m[0] + d[0] * u + n[0] * out, h + v, m[1] + d[2] * u + n[2] * out)
        points, faces, border = patch(left_over, (-wide * 0.75, wide * 0.75),
                                      (-high * 0.7, min(high * 0.7, UPPER_CEILING - 0.006 - y)),
                                      0.055)
        dirt = [mul((0.60, 0.57, 0.50), 0.8 + 0.5 * perlin(u, v, seed, 1.8)) for u, v in points]
        sheet(plaster, [place(u, v, 0.011) for u, v in points], faces, b, dirt)
        for i, j in border:
            # The broken edge, which shows how thick it is.
            (u0, v0), (u1, v1) = points[i], points[j]
            rim = [place(u0, v0, 0.011), place(u1, v1, 0.011), place(u1, v1, 0.0),
                   place(u0, v0, 0.0)]
            sheet(plaster, rim, [(0, 1, 2, 3)], add(mul(along, v1 - v0), (0.0, u0 - u1, 0.0)),
                  shade(dirt[i], 0.45), False)
    y = UPPER_CEILING - 0.1
    cable, iron = batch.part("WayOut", "cable"), batch.part("WayOut", "iron")
    ways = [(corner - 0.02, DOORWAY_Z), (corner - 0.02, hall - 0.02), (-HALF - 0.02, hall - 0.02),
            (-HALF - 0.02, SHAFT_Z[1] - 0.02), (SHAFT_X - 0.25, SHAFT_Z[1] - 0.02)]
    points = []
    for a, b in zip(ways, ways[1:]):
        count = max(1, round(math.dist(a, b) / 0.8))
        for i in range(count):
            x, z = lerp(a[0], b[0], i / count), lerp(a[1], b[1], i / count)
            points.append((x, y, z))
            if count > 1:
                points.append((lerp(x, b[0], 0.5 / (count - i)), y - rng.uniform(0.015, 0.05),
                               lerp(z, b[1], 0.5 / (count - i))))
                box(iron, Frame((x, y + 0.012, z)), (0, 0, 0), (0.014, 0.014, 0.014),
                    (0.8, 0.7, 0.6))
    points.append((*[ways[-1][0], y], ways[-1][1]))
    tube(cable, points, 0.009, 5, (0.8, 0.8, 0.8), False)
    hook = (-4.2, UPPER + 1.32, sluice + 0.02)
    tube(iron, [add(hook, (0, 0, -0.03)), add(hook, (0, 0, 0.025)), add(hook, (0, 0.03, 0.032))],
         0.006, 5, (0.8, 0.7, 0.62))
    turns = [(hook[0] + (0.10 + 0.012 * math.sin(3.1 * t)) * math.sin(t),
              hook[1] - 0.17 + 0.19 * math.cos(t), hook[2] + 0.006 + 0.010 * math.sin(2.3 * t))
             for t in spread(0.0, 10 * math.pi, 70)]
    tube(batch.part("WayOut", "rope"), turns, 0.010, 5, (0.36, 0.33, 0.28), False)


def _below_the_mouth(batch, rng, left, corner, hall, sluice):
    """Lintels where the ceiling begins on both sides, and what the boots of those who have let
    themselves down have left on the wall below the sill."""
    stone, paint = batch.part("WayOut", "stone"), batch.part("WayOut", "paint")
    for place, along, y in ((masonry.Wall("z", DROP_X, -1), (sluice, hall), UPPER_CEILING),
                            (masonry.Wall("x", hall, -1), (left, corner), CORRIDOR_TOP)):
        middle = lerp(*along, rng.uniform(0.4, 0.6))
        for a, b in ((along[0] - 0.05, middle), (middle, along[1] + 0.05)):
            masonry.stone(stone, place, (a + 0.003, b - 0.003), (y - 0.004, y + 0.21),
                          (-0.1, 0.035), masonry.mottled(rng, 0.95), 0.014, True)
    wall, middle = masonry.Wall("z", left, 1), (sluice + hall) / 2 - 0.05
    for _ in range(17):
        z, y = middle + rng.gauss(0, 0.2), rng.uniform(SILL_Y - 1.0, SILL_Y - 0.12)
        long, lean = rng.uniform(0.05, 0.26), rng.uniform(-0.05, 0.05)
        points = [(z, y), (z + lean * 0.6, y - long * 0.5), (z + lean, y - long)]
        is_dark = rng.random() < 0.9
        things.stroke(paint, wall, points, rng.uniform(0.014, 0.034) if is_dark else 0.009,
                      (0.1, 0.09, 0.08) if is_dark else (0.45, 0.4, 0.33), rng, 0.017, 0.05, 0.4)


def _walled_up_exit(batch, rng, left, corner):
    """The old way into the hall: an arch of dressed stones, above it the name of the station, and
    over all this the bricks of those who have walled it up. They have laid them in a hurry, up
    over one side of the arch and over half of the letters."""
    face, middle = masonry.Wall("x", DOORWAY_Z, -1), (left + corner) / 2
    old, stone = batch.part("WayOut", "brick_wall"), batch.part("WayOut", "stone")
    half, foot, rise, ring = (corner - left) / 2, UPPER_CEILING, 0.3, 0.23
    rows = [[face(x, y) for x in spread(left - 0.02, corner + 0.02, 5)]
            for y in spread(foot - 0.02, CORRIDOR_TOP + 0.02, 6)]
    masonry.patch(old, rows, face.normal, dry_tint)
    radius = (half ** 2 + rise ** 2) / (2 * rise)
    low, reach = foot + rise - radius, math.asin(half / radius)
    for i in range(9):
        t0, t1 = (reach * (2 * k / 9 - 1) for k in (i, i + 1))
        key = 0.05 if i == 4 else rng.uniform(-0.01, 0.01)
        masonry.stone(stone, lambda t, r, c: face(max(left, min(corner, middle + r * math.sin(t))),
                                                  low + r * math.cos(t), c),
                      (t0 + 0.003, t1 - 0.003), (radius, radius + ring + key),
                      (-0.05, 0.05 + rng.uniform(-0.005, 0.004)), masonry.mottled(rng, 1.1, 0.12),
                      0.014, True)
    # Its jambs, on both walls of the corridor.
    for wall, sides in ((masonry.Wall("z", left, 1), 1), (masonry.Wall("z", corner, -1), -1)):
        cuts = spread(UPPER - 0.02, foot - 0.18, 6)
        for i, (y0, y1) in enumerate(zip(cuts, cuts[1:])):
            wide = 0.38 if (i + (sides > 0)) % 2 else 0.25
            masonry.stone(stone, wall, (DOORWAY_Z - wide, DOORWAY_Z + 0.03), (y0 + 0.004, y1 - 0.004),
                          (-0.04, 0.016 + rng.uniform(-0.004, 0.004)),
                          masonry.mottled(rng, 0.98, 0.12), 0.007)
    things.LETTERS.setdefault("Х", things.LETTERS["X"])
    paint = batch.part("WayOut", "paint")
    for words, y, high in (("СУХИЙ", 6.09, 0.26), ("БРІД", 5.75, 0.26)):
        start = middle + things.text_width(words, high) / 2 - 0.03
        things.text(paint, face, words, start, y, high, (0.72, 0.68, 0.58), rng, 0.04, None, 0.006,
                    0.045)

    # The new bricks: seen from the corridor its right side is toward -x.
    new, mortar = batch.part("WayOut", NEW_BRICK), batch.part("WayOut", FRESH_MORTAR)

    def edge(x):
        """So high they reach at a place."""
        to_right = (middle - x) / half
        inner = low + math.sqrt(max(0.0, radius ** 2 - (x - middle) ** 2))
        over = lerp(5.42, 6.3, smoothstep(-0.25, 0.72, to_right)) + 0.05 * perlin(x, 0, 7, 3.0)
        return max(inner + 0.02, over if to_right > -0.12 else 0.0)
    y, row = foot + 0.004, 0
    while y < 6.4:
        x = corner - (0.0 if row % 2 else 0.12)
        lean = 0.02 * perlin(row, 3, 1, 0.7)
        while x > left + 0.02:
            wide = rng.uniform(0.215, 0.25)
            a, b = max(left, x - wide), min(corner, x)
            centre = (a + b) / 2
            # Over the arch they stand before its stones, inside of it behind them.
            is_over = y > low + math.sqrt(max(0.0, radius ** 2 - (centre - middle) ** 2)) - 0.03
            if y + 0.04 < edge(centre) and b - a > 0.05:
                out = (0.088 if is_over else 0.034) + rng.uniform(-0.009, 0.009)
                tilt = rng.uniform(-0.035, 0.035) + lean
                f = Frame(face(centre, y + 0.034 + lean * (centre - middle), out - 0.055))
                box(new, f, (0, 0, 0), (b - a - 0.012, 0.062 + rng.uniform(-0.003, 0.003), 0.11),
                    tint(rng, rng.choice(WALLING_UP), 0.2), 0.005, rng.uniform(-0.03, 0.03), tilt)
                # The bed of mortar around it, which has run out here and there.
                box(mortar, f, (0, -0.004, 0.012 + rng.uniform(-0.004, 0.006)),
                    (b - a + 0.012, 0.082, 0.1), mortar_tint(rng, 1.0), 0.0, 0.0, tilt)
            x -= wide
        y, row = y + 0.0755, row + 1


def build_end(batch, rng):
    """The end of the vault in the wall of the sluice hall: a ring of bricks seen from there."""
    part = batch.part(f"Passage{len(CUTS) - 1}", "brick_wall")
    points = [(*_arch(a), END_Z + 0.004) for a in ANGLES]
    outer = [(-HALF - 0.06, SPRING - 0.1), (-HALF - 0.06, SPRING + RISE + 0.12),
             (HALF + 0.06, SPRING + RISE + 0.12), (HALF + 0.06, SPRING - 0.1)]
    flat, triangles = triangulate([p[:2] for p in points] + [(HALF, SPRING - 0.1)] + outer[::-1]
                                  + [(-HALF, SPRING - 0.1)], [], [])
    sheet(part, [(x, y, END_Z + 0.004) for x, y in flat], triangles, (0, 0, -1),
          (0.5, 0.48, 0.45), False)
    for side in (-1, 1):
        rows = [[(side * x, y, END_Z + 0.004) for x in (HALF, HALF + 0.06)]
                for y in (BED - 0.12, SPRING - 0.1)]
        grid_sheet(part, rows, (0, 0, -1), (0.5, 0.48, 0.45), False)


def build():
    batch, vaults = geo.Batch(), Vaults()
    build_vault(vaults)
    build_walls(batch, random.Random(501))
    build_ribs(batch, vaults)
    build_culverts(batch, random.Random(502))
    build_bed(batch, random.Random(503))
    build_tracks(batch, random.Random(504))
    build_brickwork(batch, random.Random(505))
    build_growth(batch, random.Random(506))
    bones(batch, random.Random(508))
    build_way_out(batch, vaults, random.Random(509))
    build_end(batch, random.Random(510))

    rng = random.Random(511)
    fish_cage(batch, "CagesInHall", BLOCKS["Props/FishCageHallLeft"], rng, True, 0)
    fish_cage(batch, "CagesInHall", BLOCKS["Props/FishCageHallRight"], rng, True, 4)
    fish_cage(batch, "Things1", BLOCKS["Props/FishCage"], rng, False, 2)
    mason_tools(batch, rng)
    half, whole = (0.0, 0.5), (0.0, 1.0)
    rest = (0.5, 1.0)
    crates(batch, "Props/Crates1", rng,
           [(whole, half, half, ""), (whole, half, rest, ""), (whole, rest, (0.0, 0.52), ""),
            (whole, rest, (0.52, 1.0), "bricks")])
    build_island(batch, rng)
    crates(batch, "Props/Crates4", rng,
           [(whole, half, half, ""), (whole, half, rest, ""), (whole, rest, whole, "")])
    build_pipes(batch, rng)

    batch.build()
    vaults.build()
    common.lay_no_pattern(NEW_BRICK)
    total = 0
    for obj in sorted((o for o in bpy.context.scene.objects if o.type == "MESH"),
                      key=lambda o: o.name):
        triangles = sum(len(p.vertices) - 2 for p in obj.data.polygons)
        total += triangles
        print(f"[poltva] {obj.name}: {triangles} triangles, {len(obj.data.materials)} materials")
    print(f"[poltva] zone_5: {total} triangles")
    common.split_for_lamps(ZONE.lamps(zone_blocks.read("zone_6_sluice"),
                                      zone_blocks.read("zone_7_walkway")))
    common.export("zone_5.glb")


common.run(build)
