"""How the parts of a guard are made: surfaces of rows of points, all in one mesh with one
material. What the shader has to know of a corner is in its UVs and its colour, see build()."""

import math

import bpy
from mathutils import Vector

import common  # The folder of the scripts is on the path, see mason_guard.py.
from masons.skeleton import BONES, smooth

# What a surface is made of, as shaders/mason_guard.gdshader counts.
CLOTH, LEATHER, SKIN, METAL, WOOD, HAIR, GLOW = range(7)


def _hash(x, y, z):
    n = (x * 374761393 + y * 668265263 + z * 2147483647) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def noise(x, y=0.0, z=0.0):
    """Smooth noise from -1 to 1 with one bump per unit."""
    cell = [math.floor(v) for v in (x, y, z)]
    part = [v - c for v, c in zip((x, y, z), cell)]
    part = [v * v * (3 - 2 * v) for v in part]
    total = 0.0
    for i in range(8):
        corner = (i & 1, i >> 1 & 1, i >> 2 & 1)
        share = 1.0
        for bit, v in zip(corner, part):
            share *= v if bit else 1.0 - v
        total += share * _hash(*(c + bit for c, bit in zip(cell, corner)))
    return total * 2.0 - 1.0


def spline(keys, t):
    """Values through keys of (place, value, ...), smooth and without overshoot at even keys."""
    if t <= keys[0][0]:
        return keys[0][1:]
    if t >= keys[-1][0]:
        return keys[-1][1:]
    i = next(i for i in range(len(keys) - 1) if t < keys[i + 1][0])
    (t0, *a), (t1, *b) = keys[i], keys[i + 1]
    before = keys[i - 1] if i > 0 else keys[i]
    after = keys[i + 2] if i + 2 < len(keys) else keys[i + 1]
    s, width = (t - t0) / (t1 - t0), t1 - t0
    result = []
    for k in range(len(a)):
        slope0 = (b[k] - before[k + 1]) / max(t1 - before[0], 1e-9) * width
        slope1 = (after[k + 1] - a[k]) / max(after[0] - t0, 1e-9) * width
        result.append((2 * s**3 - 3 * s**2 + 1) * a[k] + (s**3 - 2 * s**2 + s) * slope0
                      + (3 * s**2 - 2 * s**3) * b[k] + (s**3 - s**2) * slope1)
    return result


def rounded(angle, power):
    """Cosine and sine of a cross-section: a circle at power 2, more like a box above."""
    e = 2.0 / power
    c, n = math.cos(angle), math.sin(angle)
    return math.copysign(abs(c) ** e, c), math.copysign(abs(n) ** e, n)


def turns(count, start=0.0):
    return [start + 2 * math.pi * i / count for i in range(count)]


def tube(center, axis, up, front, back, side, angles, power=2.0, reach=None):
    """A cross-section square to an axis. Angle 0 is at "up". reach(angle) scales the radius."""
    a = Vector(axis).normalized()
    u = Vector(up)
    u = (u - a * u.dot(a)).normalized()
    v = a.cross(u)
    row = []
    for angle in angles:
        c, n = rounded(angle, power)
        scale = reach(angle) if reach else 1.0
        row.append(Vector(center) + u * (c * (front if c >= 0 else back) * scale) + v * (n * side * scale))
    return row


class Sculpture:
    """One mesh. A row of a surface runs so that the next point lies to the left of somebody who
    looks at it from outside with the next row above."""

    def __init__(self):
        self.points, self.faces = [], []
        self.weights, self.colors, self.kinds = [], [], []

    def surface(self, rows, kind, color, weight, *, closed=True, caps=(False, False), lime=0.0, mirror=1, skip=None):
        """color and lime are values or functions of (point, row, column). weight is a dictionary of
        bones or such a function."""
        base, count = len(self.points), len(rows[0])
        for r, row in enumerate(rows):
            for s, p in enumerate(row):
                self._point(p, kind, color, weight, lime, mirror, r, s)
        for r in range(len(rows) - 1):
            for s in range(count if closed else count - 1):
                if skip and skip(r, s):
                    continue
                t = (s + 1) % count
                self._face((base + r * count + s, base + r * count + t,
                            base + (r + 1) * count + t, base + (r + 1) * count + s), mirror)
        for wanted, r, turned in ((caps[0], 0, True), (caps[1], len(rows) - 1, False)):
            if wanted:
                middle = len(self.points)
                self._point(sum(rows[r], Vector()) / count, kind, color, weight, lime, mirror, r, 0)
                for s in range(count):
                    pair = (base + r * count + s, base + r * count + (s + 1) % count)
                    self._face((*(pair[::-1] if turned else pair), middle), mirror)

    def box(self, center, size, kind, color, weight, turn=None, *, lime=0.0, mirror=1, taper=1.0):
        """taper makes the upper end narrower."""
        x, y, z = (s / 2 for s in size)
        rows = []
        for h, scale in ((-y, 1.0), (y, taper)):
            row = [Vector((sx * x * scale, h, sz * z * scale)) for sx, sz in ((1, -1), (-1, -1), (-1, 1), (1, 1))]
            rows.append([Vector(center) + (turn @ p if turn else p) for p in row])
        self.surface(rows, kind, color, weight, caps=(True, True), lime=lime, mirror=mirror)

    def _point(self, p, kind, color, weight, lime, mirror, r, s):
        shade = color(p, r, s) if callable(color) else color
        amount = lime(p, r, s) if callable(lime) else lime
        self.weights.append(weight(p, r, s) if callable(weight) else weight)
        self.colors.append((*shade, min(max(amount, 0.0), 1.0)))
        self.kinds.append(kind)
        self.points.append((p.x * mirror, p.y, p.z))

    def _face(self, corners, mirror):
        self.faces.append(tuple(corners if mirror > 0 else corners[::-1]))

    def build(self, name, armature, limit):
        """UV holds x and y of the resting body and UV2 its z and the kind, because the renderer
        gives the shader only the points as they are bent. The alpha of the colour is lime. Without
        an armature the mesh is rigid."""
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([common.to_blender(*p) for p in self.points], [], self.faces)
        mesh.materials.append(common.material("mason_guard"))
        colors = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        for i, c in enumerate(self.colors):
            colors.data[i].color = c
        mesh.color_attributes.active_color_index = 0
        for layer, values in (("Place", [(p[0], 1.0 - p[1]) for p in self.points]),
                              ("Matter", [(p[2], 1.0 - kind) for p, kind in zip(self.points, self.kinds)])):
            uvs = mesh.uv_layers.new(name=layer)
            for corner in mesh.loops:
                uvs.data[corner.index].uv = values[corner.vertex_index]
        mesh.shade_smooth()
        mesh.set_sharp_from_angle(angle=math.radians(58))
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        triangles = sum(len(f) - 2 for f in self.faces)
        print(f"[poltva] {name}: {triangles} triangles")
        assert triangles <= limit, f"{name} has {triangles} triangles, limit {limit}"
        if armature is None:
            return obj
        groups = {bone: obj.vertex_groups.new(name=bone) for bone in BONES}
        for i, influence in enumerate(self.weights):
            strongest = sorted(influence.items(), key=lambda item: -item[1])[:4]
            total = sum(w for _, w in strongest)
            assert total > 0.0, f"point {i} of {name} follows no bone"
            for bone, w in strongest:
                if w > 0.001:
                    groups[bone].add([i], w / total, "REPLACE")
        obj.modifiers.new("Armature", "ARMATURE").object = armature
        obj.parent = armature
        return obj


def ladder(keys):
    """Weights by height: keys of (y, bone) from low to high."""
    def weight(p, *_):
        for (y0, low), (y1, high) in zip(keys, keys[1:]):
            if p.y < y1:
                t = smooth(y0, y1, p.y)
                return {low: 1.0} if low == high else {low: 1.0 - t, high: t}
        return {keys[-1][1]: 1.0}
    return weight
