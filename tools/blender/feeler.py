"""The feeler: a blind animal of the deep pools, 2 m long, with eight whiskers. Also writes the
picture of its skin. shaders/feeler.gdshader bends all of it, so nothing here has bones.

The body lies along z with the snout at 0 and the tail at LENGTH, y is up. Every vertex says in
its colour what it is made of: red the raw flesh of mouth and gills, green how thin it is, blue how
far it follows the breath, alpha how far it follows the lower jaw.

UV2 is (0, light) for the body, where light is below 1 deep in the mouth and in the gills, and
UV its place in the picture of the skin. A whisker stands straight: x and y are its cross-section
and z runs from 0 at the root to 1 at the tip. Its UV2 is (number from 1, z of the root) and its UV
the x and y of the root, all three on the body. The mesh Rings holds squares for the rings on the
water, with their numbers in UV2."""

import math
import pathlib
import random
import struct
import sys
import zlib

import bpy
import numpy as np

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402

TAU = math.tau
LENGTH = 1.96
RINGS_ALONG = 112
SIDES = 44

# z, half of the width, height above the axis, depth below it.
PROFILE = [
    (0.0, 0.0, 0.0, 0.0), (0.012, 0.07, 0.03, 0.026), (0.04, 0.13, 0.052, 0.046), (0.09, 0.185, 0.074, 0.066),
    (0.16, 0.22, 0.09, 0.086), (0.24, 0.218, 0.102, 0.104), (0.32, 0.178, 0.116, 0.118), (0.42, 0.16, 0.136, 0.13),
    (0.54, 0.172, 0.166, 0.15), (0.7, 0.192, 0.196, 0.17), (0.9, 0.19, 0.2, 0.17), (1.1, 0.164, 0.184, 0.154),
    (1.3, 0.128, 0.154, 0.13), (1.5, 0.09, 0.12, 0.1), (1.7, 0.054, 0.082, 0.07), (1.85, 0.026, 0.048, 0.04),
    (1.96, 0.004, 0.01, 0.008)]

# The mouth is a cut along the sides of the head as far as here, and the jaw turns around this line.
MOUTH_END = 0.265
JAW_Y = -0.012

GILLS = 4
GILL_FROM = 0.362
GILL_STEP = 0.047
GILL_ANGLES = (math.radians(6), math.radians(82))

# Roots of the whiskers on the right side, from the snout to the cheek: angle on the body and z.
ROOTS = [(math.radians(62), 0.02), (math.radians(38), 0.052), (math.radians(25), 0.105), (math.radians(15), 0.18)]
JOINTS = 30
WHISKER_SIDES = 6
WHISKER_RADIUS = (0.0125, 0.0048)
# The rounded beginning, as a share of the length.
BULB = 0.01
# Only for the slope of the normals: about the length of a whisker in metres.
WHISKER_LENGTH = 1.2

RINGS_ON_WATER = 12

SKIN = common.ROOT / "materials" / "textures" / "feeler_skin.png"
SKIN_SIZE = (1024, 1024)  # Around the body and along it.


def smooth(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def profile(z):
    """Width, height and depth at z, on a smooth curve through PROFILE that never overshoots."""
    rows = PROFILE
    z = min(max(z, 0.0), LENGTH)
    i = max(k for k in range(len(rows) - 1) if rows[k][0] <= z)
    step = rows[i + 1][0] - rows[i][0]
    t = (z - rows[i][0]) / step
    result = []
    for column in (1, 2, 3):
        def slope(k):
            if k in (0, len(rows) - 1):
                k = min(k, len(rows) - 2)
                return (rows[k + 1][column] - rows[k][column]) / (rows[k + 1][0] - rows[k][0])
            a = (rows[k][column] - rows[k - 1][column]) / (rows[k][0] - rows[k - 1][0])
            b = (rows[k + 1][column] - rows[k][column]) / (rows[k + 1][0] - rows[k][0])
            return 0.0 if a * b <= 0 else 2 * a * b / (a + b)
        a, b = rows[i][column], rows[i + 1][column]
        ma, mb = slope(i) * step, slope(i + 1) * step
        result.append((2 * t**3 - 3 * t**2 + 1) * a + (t**3 - 2 * t**2 + t) * ma
                      + (3 * t**2 - 2 * t**3) * b + (t**3 - t**2) * mb)
    return result


def gill_field(angle, z):
    """1 where the raw flesh is, a hollow under the lids of the gills on both sides."""
    side = angle if math.cos(angle) >= 0 else math.pi - angle
    side = math.atan2(math.sin(side), math.cos(side))
    middle, half = sum(GILL_ANGLES) / 2, (GILL_ANGLES[1] - GILL_ANGLES[0]) / 2 * 0.82
    length = GILL_STEP * (GILLS - 1) + 0.05
    far = math.hypot((side - middle) / half, (z - GILL_FROM - 0.02 - length / 2) / (length / 2))
    return 1 - smooth(0.7, 1.0, far)


def skin_point(angle, z, out=0.0):
    """A place on the body. 0 is the right side, a quarter turn the back."""
    width, height, depth = profile(z)
    c, s = math.cos(angle), math.sin(angle)
    # A little squarer than an ellipse, and flatter on the head.
    power = 0.86 if z > 0.4 else 0.8
    x = width * math.copysign(abs(c) ** power, c)
    y = (height if s >= 0 else depth) * math.copysign(abs(s) ** (power + 0.08), s)
    from_back = abs(math.atan2(math.sin(angle - math.pi / 2), math.cos(angle - math.pi / 2)))
    swell = out
    # Knobs of the spine under the skin, and the furrow beside them.
    along = smooth(0.4, 0.62, z) * (1 - smooth(1.55, 1.85, z))
    knob = 0.5 + 0.5 * math.cos(TAU * z / 0.092)
    swell += along * (0.017 * knob * math.exp(-(from_back / 0.13) ** 2) + 0.012 * math.exp(-(from_back / 0.16) ** 2)
                      - 0.009 * math.exp(-((from_back - 0.42) / 0.16) ** 2))
    # Skin has grown over the places where its ancestors had eyes.
    for side in (0.72, math.pi - 0.72):
        swell -= 0.014 * math.exp(-((angle - side) / 0.2) ** 2 - ((z - 0.155) / 0.034) ** 2)
    # Two bulges of the skull, the lips, folds of loose skin at the neck and at the throat.
    swell += 0.01 * math.exp(-((from_back - 0.5) / 0.3) ** 2 - ((z - 0.25) / 0.06) ** 2)
    lip = min(abs(math.sin(angle)), 1.0)
    swell += 0.009 * math.exp(-((lip - 0.16) / 0.12) ** 2) * (1 - smooth(0.2, 0.3, z)) * smooth(0.0, 0.03, z)
    swell += 0.0045 * math.cos(TAU * z / 0.036 + 1.5 * math.sin(3 * angle)) * smooth(0.27, 0.34, z) \
        * (1 - smooth(0.6, 0.72, z)) * (1 if s < 0 else 0.35)
    swell -= 0.02 * gill_field(angle, z)
    # Every whisker grows out of a bump.
    for root, at in ROOTS:
        for side in (root, math.pi - root):
            swell += 0.019 * math.exp(-(((angle - side) * width) ** 2 + (z - at) ** 2) / 0.021**2)
    near = width if width > 0 else 1e-6
    n = math.hypot(c / near, s / max(height if s >= 0 else depth, 1e-6)) or 1.0
    k = swell * min(1.0, z / 0.05)
    return (x + k * (c / near) / n, y + k * (s / max(height if s >= 0 else depth, 1e-6)) / n, z)


def skin_normal(angle, z):
    da, dz = 0.02, 0.004
    z = min(max(z, 0.004), LENGTH - 0.004)
    a = np.subtract(skin_point(angle + da, z), skin_point(angle - da, z))
    b = np.subtract(skin_point(angle, z + dz), skin_point(angle, z - dz))
    n = np.cross(a, b)
    return tuple(n / (np.linalg.norm(n) or 1.0))


def jaw_share(z):
    return 1.0 - smooth(0.2, MOUTH_END + 0.03, z)


class Part:
    """Vertices with everything that the shader needs, and faces."""

    def __init__(self):
        self.points, self.normals, self.colours, self.uvs, self.places, self.faces = [], [], [], [], [], []

    def add(self, point, normal, colour, uv, place):
        self.points.append(tuple(point))
        self.normals.append(tuple(normal))
        self.colours.append(tuple(colour))
        self.uvs.append(tuple(uv))
        self.places.append(tuple(place))
        return len(self.points) - 1

    def sheet(self, rows):
        """Quads between rows of vertices with equal lengths."""
        for a, b in zip(rows, rows[1:]):
            for i in range(len(a) - 1):
                self.faces.append((a[i], a[i + 1], b[i + 1], b[i]))

    def soft_sheet(self, points, colours, uvs, places, mirrored=False):
        """A sheet whose normals follow from its own form. The arguments are rows of values."""
        if mirrored:
            points, colours, uvs, places = ([list(reversed(row)) for row in rows] for rows in (points, colours, uvs, places))
        grid = np.array(points)
        across = np.gradient(grid, axis=1)
        along = np.gradient(grid, axis=0)
        normals = np.cross(across, along)
        normals /= np.maximum(np.linalg.norm(normals, axis=2, keepdims=True), 1e-9)
        self.sheet([[self.add(grid[r][c], normals[r][c], colours[r][c], uvs[r][c], places[r][c])
                     for c in range(grid.shape[1])] for r in range(grid.shape[0])])

    def build(self, name):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([common.to_blender(*p) for p in self.points], [], self.faces)
        mesh.materials.append(common.material(name.lower()))
        corners = np.empty(len(mesh.loops), dtype=np.int32)
        mesh.loops.foreach_get("vertex_index", corners)
        for layer, values in (("UVMap", self.uvs), ("Place", self.places)):
            # The export turns v around.
            data = np.array(values, dtype=np.float32)[corners]
            data[:, 1] = 1.0 - data[:, 1]
            mesh.uv_layers.new(name=layer).uv.foreach_set("vector", data.ravel())
        attribute = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        attribute.data.foreach_set("color", np.array(self.colours, dtype=np.float32).ravel())
        mesh.color_attributes.active_color = attribute
        mesh.shade_smooth()
        mesh.normals_split_custom_set_from_vertices([common.to_blender(*n) for n in self.normals])
        mesh.update()
        bpy.context.scene.collection.objects.link(bpy.data.objects.new(name, mesh))
        print(f"[poltva] {name}: {sum(len(f) - 2 for f in self.faces)} triangles")


def skin_uv(angle, z):
    return ((angle / TAU + 0.25) % 1.0, z / LENGTH)


def stations():
    """Places of the rings along the body: close on the head, wider toward the tail."""
    result = [0.0]
    for i in range(1, RINGS_ALONG):
        t = i / (RINGS_ALONG - 1)
        result.append(LENGTH * (0.55 * t + 0.45 * t * t) if i > 3 else 0.006 * i * i / 1.6)
    return sorted(result)


def trunk(part):
    """The skin in two shells, above and below the cut of the mouth."""
    half = SIDES // 2
    for lower in (False, True):
        rows = []
        for z in stations():
            row = []
            for j in range(half + 1):
                angle = math.pi * j / half + (math.pi if lower else 0.0)
                raw = gill_field(angle, z)
                # The tail and the snout are thinner than the trunk.
                thin = 0.1 + 0.55 * smooth(1.3, 1.9, z) + 0.12 * (1 - smooth(0.0, 0.3, z))
                breath = 0.35 * math.exp(-((z - 0.62) / 0.2) ** 2)
                if lower:
                    breath += 0.5 * math.exp(-((z - 0.3) / 0.1) ** 2) * -math.sin(angle)
                # The picture must not run back to its beginning within one face.
                u, v = skin_uv(angle, z)
                if lower and j <= half // 2 and u < 0.5:
                    u += 1.0
                if lower and j == half // 2:
                    u = 1.0
                row.append(part.add(skin_point(angle, z), skin_normal(angle, z),
                                    (raw, thin, min(breath, 1.0), jaw_share(z) if lower else 0.0),
                                    (u, v), (0.0, 1.0 - 0.75 * raw)))
            rows.append(row)
        if lower:
            # The belly line is the edge of the picture, so its vertices are there twice.
            middle = half // 2
            twins = []
            for row in rows:
                i = row[middle]
                twins.append(part.add(part.points[i], part.normals[i], part.colours[i], (0.0, part.uvs[i][1]), part.places[i]))
            part.sheet([row[:middle + 1] for row in rows])
            part.sheet([[twin] + row[middle + 1:] for twin, row in zip(twins, rows)])
        else:
            part.sheet(rows)


def lip(z, side):
    return skin_point(0.0 if side > 0 else math.pi, z)


def cavity(part):
    """Palate and floor of the mouth, both fixed to the lips, with rows of small rasps."""
    zs = [0.004 + (MOUTH_END - 0.004) * (i / 13) ** 1.3 for i in range(14)]
    across = [k / 10 * 2 - 1 for k in range(11)]

    def wall(z, x, lower):
        width = lip(z, 1)[0]
        depth = math.sqrt(max(0.0, 1 - (z / MOUTH_END) ** 2)) * smooth(-0.01, 0.06, z)
        y = 0.052 * (1 - x * x) ** 0.7 * depth
        return (width * x * 0.985, -y if lower else y, z)

    for lower in (False, True):
        points, colours, uvs, places = [], [], [], []
        for z in zs:
            points.append([wall(z, x, lower) for x in across])
            colours.append([(1.0, 0.25, 0.0, jaw_share(z) if lower else 0.0)] * len(across))
            uvs.append([(0.3 + 0.1 * x, 0.3 + z) for x in across])
            places.append([(0.0, 0.25 + 0.75 * (1 - smooth(0.02, 0.22, z)) * (0.55 + 0.45 * x * x)) for x in across])
        part.soft_sheet(points, colours, uvs, places)
        for row, count, size in ((0.92, 24, 0.016), (0.72, 18, 0.012), (0.5, 12, 0.010)):
            for i in range(count):
                # Along the bow of the lip, from the corner of the mouth to the other one.
                turn = math.pi * (i + 0.5) / count
                x = math.cos(turn) * row
                z = MOUTH_END * (0.86 - (0.86 - 0.06 - 0.35 * (1 - row)) * math.sin(turn) ** 0.75)
                foot = wall(z, x, lower)
                rasp(part, foot, size * (0.8 + 0.4 * ((i * 7) % 5) / 4), lower)


def rasp(part, foot, size, lower):
    up = 1.0 if lower else -1.0
    top = (foot[0] * (1 - size), foot[1] + up * size, foot[2] + size * 0.75)
    colour = (0.0, 0.7, 0.0, jaw_share(foot[2]) if lower else 0.0)
    ring = []
    for j in range(4):
        a = TAU * j / 4
        n = (math.cos(a), 0.35 * up, math.sin(a))
        ring.append(part.add((foot[0] + 0.32 * size * n[0], foot[1] - up * 0.002, foot[2] + 0.32 * size * n[2]),
                             n, colour, (0.5, 0.02), (0.0, 0.62)))
    tip = part.add(top, (0.0, up, 0.0), colour, (0.5, 0.02), (0.0, 0.85))
    for j in range(4):
        part.faces.append((ring[j], ring[(j + 1) % 4], tip))


def gills(part):
    """Four lids on each side with a fringe. The breath lifts their free edge."""
    steps, rows = 12, 4
    for side in (1, -1):
        for gill in range(GILLS):
            points, colours, uvs, places = [], [], [], []
            for r in range(rows + 1):
                free = r / rows
                line = [[], [], [], []]
                for i in range(steps + 1):
                    t = i / steps
                    angle = GILL_ANGLES[0] + (GILL_ANGLES[1] - GILL_ANGLES[0]) * t
                    bow = math.sin(math.pi * t) ** 0.5
                    # The lids lean back toward the belly like the slits of a fish.
                    z = GILL_FROM + GILL_STEP * gill + 0.02 * (1 - t) + free * 0.062 * (0.3 + 0.7 * bow)
                    hem = 0.004 * math.sin(TAU * t * 5 + gill) * free
                    place = skin_point(angle, z, 0.02 * gill_field(angle, z) + 0.001 + 0.016 * free * bow + hem)
                    line[0].append((place[0] * side, place[1], place[2]))
                    line[1].append((0.5 * free ** 4, 0.12 + 0.7 * free ** 2, 0.05 + 0.95 * free * bow, 0.0))
                    line[2].append(skin_uv(angle if side > 0 else math.pi - angle, z))
                    line[3].append((0.0, 1.0))
                for rows_of, values in zip((points, colours, uvs, places), line):
                    rows_of.append(values)
            part.soft_sheet(points, colours, uvs, places, mirrored=side < 0)
            edge = points[-1]
            rng = random.Random(gill * 2 + (side > 0))
            for i in range(steps):
                foot = np.add(edge[i], np.multiply(np.subtract(edge[i + 1], edge[i]), rng.uniform(0.1, 0.9)))
                share = (i + 0.5) / steps
                filament(part, foot, rng.uniform(0.01, 0.03) * math.sin(math.pi * share) ** 0.5, side, rng.uniform(-0.25, 0.25))


def filament(part, foot, length, side, lean):
    """One thread of the fringe: a flat strip that ends in a point."""
    out = np.array((side * 0.35, 0.12 + lean, 0.93))
    wide = np.array((0.0, 0.0024, 0.0))
    normal = (side * 0.8, 0.6, 0.0)
    rows = []
    for k in range(3):
        t = k / 3
        middle = foot + out * length * t
        rows.append([part.add(middle + wide * sign * (1 - t * 0.5) * 1.6, normal, (0.45, 0.8, 1.0, 0.0), (0.4, 0.2), (0.0, 1.0))
                     for sign in (-1, 1)])
    part.sheet(rows)
    tip = part.add(foot + out * length, normal, (0.6, 0.9, 1.0, 0.0), (0.4, 0.2), (0.0, 1.0))
    part.faces.append((rows[-1][0], rows[-1][1], tip))


def fold(part, angle, start, end, width, direction, steps, wave):
    """A thin fold of skin along the body, such as a fin. It is thinner toward its edge."""
    points, colours, uvs, places = [], [], [], []
    rows = 4
    for r in range(rows + 1):
        free = r / rows
        line = [[], [], [], []]
        for i in range(steps + 1):
            t = i / steps
            z = start + (end - start) * t
            foot = skin_point(angle, z, -0.006)
            reach = width(t) * free
            ripple = wave * math.sin(TAU * z / 0.115 + 2.0 * angle) * free * free
            rim = 0.0065 * math.sin(TAU * z / 0.041) * free ** 4
            d = direction
            # Along the fold's own direction, and the ripple across it.
            line[0].append((foot[0] + d[0] * (reach + rim) - d[1] * ripple, foot[1] + d[1] * (reach + rim) + d[0] * ripple, z))
            line[1].append((0.0, 0.3 + 0.7 * free, 0.0, 0.0))
            line[2].append((skin_uv(angle, z)[0] + 0.05 * free, z / LENGTH))
            line[3].append((0.0, 1.0))
        for rows_of, values in zip((points, colours, uvs, places), line):
            rows_of.append(values)
    part.soft_sheet(points, colours, uvs, places)


def fins(part):
    def bow(size, power):
        return lambda t: size * max(math.sin(math.pi * t), 0.0) ** power
    for side in (1, -1):
        angle = -0.22 if side > 0 else math.pi + 0.22
        fold(part, angle, 0.58, 1.74, bow(0.085, 0.45), (side * 0.93, 0.36), 64, 0.016)
    fold(part, math.pi / 2, 0.98, LENGTH - 0.005, bow(0.082, 0.6), (0.0, 1.0), 44, 0.006)
    fold(part, -math.pi / 2, 1.42, LENGTH - 0.005, bow(0.075, 0.7), (0.0, -1.0), 24, 0.006)


def whiskers(part):
    """Numbered from the outermost on the left to the outermost on the right."""
    # Three rings for each joint: the narrow neck, the swelling and the shoulder.
    ring_at = [0.0, 0.003] + [max((j + s) / JOINTS, BULB) for j in range(JOINTS) for s in (0.0, 0.3, 0.72)] + [1.0]

    def radius(t):
        base = WHISKER_RADIUS[0] + (WHISKER_RADIUS[1] - WHISKER_RADIUS[0]) * t ** 0.8
        within = (t * JOINTS) % 1.0
        swelling = 0.19 * math.sin(math.pi * min(within / 0.75, 1.0)) ** 1.2 if t < 1 else 0.0
        # It begins as a bulb in the lip, and ends in a pad.
        root = 0.005 * (1 - smooth(0.0, 0.05, t))
        pad = 0.0045 * smooth(0.945, 0.985, t) * (1 - smooth(0.985, 1.0, t))
        round_off = math.sqrt(max(0.02, 1 - (1 - t / BULB) ** 2)) if t < BULB else 1.0
        return (base * (0.86 + swelling) + root + pad) * round_off

    places = [(math.pi - a, z) for a, z in reversed(ROOTS)] + ROOTS
    for number, (angle, z) in enumerate(places, 1):
        x, y, z = skin_point(angle, z, -0.022)
        rows = []
        for t in ring_at:
            r = radius(t)
            slope = (radius(min(t + 0.004, 1.0)) - radius(max(t - 0.004, 0.0))) / 0.008 / WHISKER_LENGTH
            row = []
            for j in range(WHISKER_SIDES + 1):
                a = TAU * j / WHISKER_SIDES
                n = np.array((math.cos(a), math.sin(a), -slope))
                row.append(part.add((r * math.cos(a), r * math.sin(a), t), n / np.linalg.norm(n),
                                    (0.0, 0.45 + 0.55 * t, 0.0, 0.0), (x, y), (number, z)))
            rows.append(row)
        part.sheet([list(reversed(row)) for row in rows])
        end = part.add((0.0, 0.0, 1.004), (0.0, 0.0, 1.0), (0.0, 1.0, 0.0, 0.0), (x, y), (number, z))
        for j in range(WHISKER_SIDES):
            part.faces.append((rows[-1][j], rows[-1][j + 1], end))


def rings():
    part = Part()
    for number in range(RINGS_ON_WATER):
        corners = [part.add((x, 0.0, z), (0.0, 1.0, 0.0), (1.0, 1.0, 1.0, 1.0), (x * 0.5 + 0.5, z * 0.5 + 0.5), (number, 0.0))
                   for x, z in ((-1, -1), (-1, 1), (1, 1), (1, -1))]
        part.faces.append(tuple(corners))
    part.build("Rings")


# The picture of the skin: red the veins under it, green and blue the slope of its relief around
# and along the body, 0.5 is level, alpha how blotched it is. The columns begin at the belly.


def soft_noise(rng, feature_m, stretch=1.0):
    """Noise that repeats around the body, 0 to 1, with features of about this size."""
    wide, high = SKIN_SIZE
    spectrum = np.fft.rfft2(rng.standard_normal((high, wide)))
    fy = np.fft.fftfreq(high, LENGTH / high)[:, None] * stretch
    fx = np.fft.rfftfreq(wide, 1.25 / wide)[None, :]
    spectrum *= np.exp(-((fx**2 + fy**2) * feature_m**2) * 1.6)
    field = np.fft.irfft2(spectrum, s=(high, wide))
    field = (field - field.mean()) / field.std()
    return np.clip(0.5 + field * 0.2, 0.0, 1.0)


def veins():
    """Stems along the back and the flanks that branch again and again."""
    wide, high = SKIN_SIZE
    rng = random.Random(23)
    around = 1.25
    drawn = np.zeros((high, wide), dtype=np.float32)

    def stamp(x, y, r, strength):
        cx, cy = x / around * wide, y / LENGTH * high
        size = max(r / around * wide, 0.62)
        reach = int(size * 2.4) + 1
        for row in range(max(0, int(cy) - reach), min(high, int(cy) + reach + 2)):
            columns = np.arange(int(cx) - reach, int(cx) + reach + 2)
            far = ((columns - cx) ** 2 + ((row - cy) * around / wide * high / LENGTH) ** 2) / size**2
            values = strength * np.exp(-far * 1.3)
            columns %= wide
            drawn[row, columns] = np.maximum(drawn[row, columns], values)

    def grow(x, y, heading, r, length, level):
        step = 0.0022
        course, bend, gone, until_branch, side = heading, 0.0, 0.0, rng.uniform(0.02, 0.06), rng.choice((-1, 1))
        while gone < length and 0.03 < y < LENGTH - 0.02:
            share = gone / length
            # It winds, but keeps to its course.
            bend = bend * 0.9 + rng.gauss(0.0, 0.1) - 0.045 * (heading - course)
            heading += bend * 0.3
            x += math.cos(heading) * step
            y += math.sin(heading) * step
            gone += step
            here = r * (1 - 0.75 * share)
            stamp(x, y, here, min(1.0, 0.42 + here * 150))
            until_branch -= step
            if until_branch <= 0 and level < 4:
                side = -side
                turn = side * rng.uniform(0.45, 1.0)
                grow(x, y, heading + turn, here * rng.uniform(0.55, 0.75), length * rng.uniform(0.28, 0.5) * (1 - 0.4 * share), level + 1)
                until_branch = rng.uniform(0.03, 0.085) * (1 if level else 1.3)

    middle = around / 2
    for x, r in ((middle - 0.075, 0.0036), (middle + 0.07, 0.0033), (middle - 0.27, 0.003), (middle + 0.28, 0.0031),
                 (0.09, 0.0024), (around - 0.1, 0.0026)):
        grow(x, 0.34 + rng.uniform(-0.03, 0.03), math.pi / 2, r, 1.5, 0)
        # Toward the snout.
        grow(x, 0.34, -math.pi / 2 + rng.uniform(-0.2, 0.2), r * 0.8, 0.3, 1)
    return drawn


def sense_pits():
    """Rows of small pits along the flanks and in bows over the head, with which it feels the water."""
    wide, high = SKIN_SIZE
    drawn = np.zeros((high, wide), dtype=np.float32)
    places = [(side * (0.3 + 0.02 * math.sin(z * 9)), z) for side in (-1, 1) for z in np.arange(0.56, 1.8, 0.034)]
    places += [(side * (0.06 + 0.17 * (z / 0.3) ** 0.6 + bow), z) for side in (-1, 1) for bow in (0.0, 0.07)
               for z in np.arange(0.05, 0.3, 0.019)]
    rows, columns = np.arange(high), np.arange(wide)
    for u, z in places:
        cx, cy = (0.5 + u) * wide, z / LENGTH * high
        far = ((rows - cy) / 2.6)[:, None] ** 2 + ((columns - cx) / 3.6)[None, :] ** 2
        drawn = np.maximum(drawn, np.exp(-far))
    return drawn


def skin_picture():
    wide, high = SKIN_SIZE
    rng = np.random.default_rng(5)
    vein = veins()
    y = (np.arange(high) + 0.5) / high * LENGTH
    u = (np.arange(wide) + 0.5) / wide
    from_back = np.abs(u - 0.5) * 2
    # Bows of muscle on the flanks, wrinkles across the body, pores.
    bow = y[:, None] + 0.05 * np.abs(np.sin(from_back * math.pi * 1.5))[None, :]
    flank = np.exp(-((from_back - 0.42) / 0.2) ** 2)[None, :] * np.clip((y - 0.6) / 0.15, 0, 1)[:, None]
    muscle = np.abs(np.sin(math.pi * bow / 0.046)) ** 0.4 * flank
    wrinkles = soft_noise(rng, 0.006, stretch=2.6)
    pores = soft_noise(rng, 0.0042)
    lumps = soft_noise(rng, 0.03)
    pits = sense_pits()
    height_m = 0.0011 * muscle + 0.0008 * wrinkles + 0.0007 * np.clip(pores - 0.5, 0, 1) * 2 + 0.0024 * lumps + 0.0012 * vein - 0.0016 * pits
    slope_x = (np.roll(height_m, -1, 1) - np.roll(height_m, 1, 1)) / (2 * 1.25 / wide)
    slope_y = np.gradient(height_m, LENGTH / high, axis=0)
    blotches = 0.55 * soft_noise(rng, 0.07) + 0.3 * soft_noise(rng, 0.02) + 0.15 * pores
    blotches = np.clip((blotches - 0.5) * 1.9 + 0.5 + 0.55 * pits, 0, 1)
    picture = np.stack([vein, 0.5 + slope_x * 0.9, 0.5 + slope_y * 0.9, blotches], axis=2)
    write_png(SKIN, np.round(np.clip(picture, 0, 1) * 255).astype(np.uint8))


def write_png(path, pixels):
    high, wide, _ = pixels.shape
    # Each row as the difference to the one above, which packs far better.
    rows = np.diff(pixels.astype(np.int16), axis=0, prepend=0).astype(np.uint8)
    raw = np.concatenate([np.full((high, 1), 2, np.uint8), rows.reshape(high, -1)], axis=1).tobytes()

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", wide, high, 8, 6, 0, 0, 0))
                     + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))
    print(f"[poltva] wrote {path.relative_to(common.ROOT)}")


def build():
    animal = Part()
    trunk(animal)
    cavity(animal)
    gills(animal)
    fins(animal)
    whiskers(animal)
    animal.build("Animal")
    rings()
    skin_picture()
    common.export("feeler.glb")


common.run(build)
