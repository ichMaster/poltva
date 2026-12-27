"""Clothes of one piece, taken out of a distance field (tools/blender/player/field.py). They are modelled with the arms
and legs spread, so that nothing grows together, and then put back to the skeleton at rest: when a clip spreads an
arm like that again, every point lies exactly where it was modelled."""

import math

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

import common
from player import field

ARMS_DEG, LEGS_DEG = 48.0, 7.0


def turned(p, about, degrees):
    """Around an axis along z."""
    a = math.radians(degrees)
    q = np.asarray(p, dtype=float) - about
    x = q[..., 0] * math.cos(a) - q[..., 1] * math.sin(a)
    y = q[..., 0] * math.sin(a) + q[..., 1] * math.cos(a)
    return np.stack([x, y, q[..., 2]], axis=-1) + about


class Spread:
    """The joints of a person with the arms and legs spread."""

    def __init__(self, places):
        self.rest = {name: np.array(p, dtype=float) for name, p in places.items()}
        self.turn = {}
        for name in places:
            side = -1.0 if name.endswith("_l") else 1.0
            part = name.rsplit("_", 1)[0]
            if part in ("upper_arm", "forearm", "twist", "hand"):
                self.turn[name] = (self.rest[f"upper_arm_{name[-1]}"], ARMS_DEG * side)
            elif part in ("thigh", "shin", "foot", "toes"):
                self.turn[name] = (self.rest[f"thigh_{name[-1]}"], LEGS_DEG * side)
        self.at = {name: self.moved(name, p) for name, p in self.rest.items()}

    def moved(self, bone, p):
        return turned(p, *self.turn[bone]) if bone in self.turn else np.asarray(p, dtype=float)

    def back(self, points, normals, shares):
        """Points and normals of the spread figure on the figure at rest."""
        matrix, offset = np.zeros((len(points), 3, 3)), np.zeros((len(points), 3))
        for bone, share in shares.items():
            about, degrees = self.turn.get(bone, (np.zeros(3), 0.0))
            a = math.radians(degrees)
            turn = np.array([[math.cos(a), -math.sin(a), 0], [math.sin(a), math.cos(a), 0], [0, 0, 1]])
            matrix += share[:, None, None] * turn
            offset += share[:, None] * (about - turn @ about)
        rest = np.linalg.solve(matrix, (points - offset)[:, :, None])[:, :, 0]
        away = np.einsum("nji,nj->ni", matrix, normals)
        return rest, field.unit(away)


def ways():
    golden = math.pi * (3.0 - math.sqrt(5.0))
    out = []
    for i in range(32):
        z = math.sqrt(1.0 - (i + 0.5) / 32)
        r = math.sqrt(1.0 - z * z)
        out.append(Vector((r * math.cos(golden * i), r * math.sin(golden * i), z)))
    return out


def shade(points, normals, trees, reach=0.16, darkest=0.14, start=0.003):
    """How much light from everywhere reaches each point."""
    out = np.ones(len(points))
    rays = ways()
    for index, (p, n) in enumerate(zip(points, normals)):
        n = Vector(n)
        turn = Vector((0, 0, 1)).rotation_difference(n)
        begin = Vector(p) + n * start
        hidden = 0.0
        for ray in rays:
            way = turn @ ray
            near = min((d for d in (tree.ray_cast(begin, way, reach)[3] for tree in trees) if d is not None), default=None)
            if near is not None:
                hidden += 1.0 - (near / reach) ** 2
        out[index] = darkest + (1.0 - darkest) * (1.0 - hidden / len(rays)) ** 1.15
    return out


def tree_of(points, faces):
    return BVHTree.FromPolygons([tuple(p) for p in points], [tuple(f) for f in faces])


def four(shares):
    """At most four bones for each point, together 1."""
    names = list(shares)
    table = np.stack([shares[name] for name in names], axis=1)
    if table.shape[1] > 4:
        table[table < np.sort(table, axis=1)[:, -4:-3]] = 0.0
    table[table < 0.004] = 0.0
    table /= table.sum(axis=1, keepdims=True)
    return {name: table[:, i] for i, name in enumerate(names) if table[:, i].any()}


def make(name, points, faces, normals, colors, uv, uv2, slots, shares, armature, periods=None):
    """The object. colors are rows of four, uv metres, uv2 two numbers more for the shader. slots: a name, or one for each
    face. periods: after how many metres the first number of uv begins again, where a piece closes."""
    faces = [tuple(int(i) for i in f) for f in faces]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([common.to_blender(*p) for p in points], [], faces)
    slots = [slots] * len(faces) if isinstance(slots, str) else list(slots)
    names = sorted(set(slots))
    for slot in names:
        mesh.materials.append(common.material(slot))
    mesh.polygons.foreach_set("material_index", [names.index(s) for s in slots])
    mesh.shade_smooth()
    corners = np.array([i for f in faces for i in f])
    uv, uv2 = np.asarray(uv, dtype=float), np.asarray(uv2, dtype=float)
    # One pair for each point, or one for each corner of each face.
    flat = uv[corners].copy() if len(uv) == len(points) else uv.copy()
    if periods is not None:
        at = 0
        for f in faces:
            n = len(f)
            xs, period = flat[at:at + n, 0], periods[f[0]]
            if period > 0.0:
                xs[xs.max() - xs > period / 2] += period
            at += n
    first, second = mesh.uv_layers.new(name="Place"), mesh.uv_layers.new(name="More")
    flat[:, 1] = 1.0 - flat[:, 1]
    first.uv.foreach_set("vector", flat.astype(np.float32).ravel())
    more = uv2[corners].copy()
    more[:, 1] = 1.0 - more[:, 1]
    second.uv.foreach_set("vector", more.astype(np.float32).ravel())
    layer = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    layer.data.foreach_set("color", np.clip(colors, 0.0, 1.0).astype(np.float32).ravel())
    mesh.color_attributes.active_color_index = 0
    turned_ = np.stack([normals[:, 0], -normals[:, 2], normals[:, 1]], axis=1)
    mesh.normals_split_custom_set([tuple(turned_[i]) for i in corners])
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    for bone, share in shares.items():
        group = obj.vertex_groups.new(name=bone)
        for index in np.flatnonzero(share > 0.0):
            group.add([int(index)], float(share[index]), "REPLACE")
    if armature is not None:
        obj.modifiers.new("Armature", "ARMATURE").object = armature
        obj.parent = armature
    print(f"[poltva] {name}: {sum(len(f) - 2 for f in faces)} triangles, {len(points)} points")
    return obj


def two_ways(faces, first, places, periods):
    """The pattern for each corner of each face, where a piece has two ways to count it: places and periods hold one for each
    way, and first tells for each point whether it belongs to the first. No face lies between both."""
    faces = np.asarray(faces)
    own = first[faces].mean(axis=1) > 0.5
    out = np.where(own[:, None, None], places[0][faces], places[1][faces])
    period = np.where(own, periods[0], periods[1])[:, None]
    u = out[:, :, 0]
    out[:, :, 0] = np.where(u.max(axis=1, keepdims=True) - u > period / 2, u + period, u)
    return out.reshape(-1, 2)


def part(points, faces, keep):
    """Only the faces whose points are all to be kept, and only the points that they need."""
    faces = np.asarray(faces)
    faces = faces[keep[faces].all(axis=1)]
    used, index = np.unique(faces, return_inverse=True)
    return used, index.reshape(faces.shape)
