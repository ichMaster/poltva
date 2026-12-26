"""Collects the parts of one figure into a single mesh with several material slots, weights for the
bones, shades of baked daylight and two pairs of numbers for the shader. The parts themselves are
in head.py, hands.py, clothes.py and things.py.

A figure is built three times. "close" is for somebody who stands before the camera, "near" for
everybody up to 20 m, and "far" is the silhouette and the shadow: one bone for each vertex and one
slot. All three come from the same shapes and only take another number of points from them."""

import math

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

import common  # The folder of the scripts is on the path, see figure.py.
from figures.skeleton import BONES, smooth

CLOSE, NEAR, FAR = "close", "near", "far"
# Every person wears everything that has no option. What has one is worn by those whose random
# number lies between these two, see shaders/figure_pose.gdshaderinc.
ALWAYS = (0.0, 1.0)
# Colours are shares of the usual colour of a slot. Some things are lighter than that, but a
# colour in a mesh ends at 1: the materials in actors/materials/ are brighter by these numbers.
HEADROOM = {"laundry": 2.1, "wood_dark": 4.0}
# What the slot of the cloth looks like in light, for hair, which has no slot of its own from afar.
LAUNDRY = np.array((0.214, 0.188, 0.141))
# Rays for the shade of a point, how far they reach, and how dark a hidden place gets.
RAYS = 40
REACH_M = 0.22
DARKEST = 0.16
# How much of the shade a point of the skin gets.
SKIN_SHADE = 0.62


def only(bone):
    return lambda p: {bone: 1.0}


def _ray_directions():
    """Evenly spread over the half of a ball around +z, more of them near the pole, as light from
    everywhere counts for a surface."""
    golden = math.pi * (3.0 - math.sqrt(5.0))
    rays = []
    for i in range(RAYS):
        z = math.sqrt(1.0 - (i + 0.5) / RAYS)
        r = math.sqrt(1.0 - z * z)
        rays.append(Vector((r * math.cos(golden * i), r * math.sin(golden * i), z)))
    return rays


class Body:
    def __init__(self, detail, limit, fine=True):
        """fine: somebody whom the player looks in the face. Others have fewer points on the "close" body."""
        self.detail = detail
        self.fine = fine
        self.limit = limit
        self.is_close, self.is_far = detail == CLOSE, detail == FAR
        # Moves the head from its usual place: a bent neck, or the large head of a child.
        self.head_pose = None
        self.option = ALWAYS
        self.points, self.normals, self.colors, self.places, self.options = [], [], [], [], []
        self.weights, self.groups, self.periods = [], [], []
        self.faces, self.slots = [], []

    def pick(self, close, near, far):
        """A number of points, or several, for the level of detail."""
        if self.is_close and not self.fine:
            fewer = lambda n: round(n * 0.75) if n >= 10 else n
            close = tuple(fewer(n) for n in close) if isinstance(close, tuple) else fewer(close)
        return {CLOSE: close, NEAR: near, FAR: far}[self.detail]

    def add(self, points, faces, slot, weight, color=1.0, *, normals=None, places=None, period=0.0, mirror=1, group="body"):
        """Adds a part. Points are rows of x, y, z in Godot axes. weight(p) gives the bones of a
        point and their shares; it can also be a list with those of every point. color is a number, a colour or one for each point; an alpha below 1
        means something else in each slot, see the shaders. places: two numbers for each point for
        the pattern of the surface; without them they are x and y of the usual body. period: after
        which their first one begins again at 0, where a part closes. group: what moves apart from
        the rest, such as an arm, neither gives shade to the rest nor gets any."""
        points = np.array(points, dtype=float).reshape(-1, 3)
        base = len(self.points)
        shades = np.ones((len(points), 4))
        given = np.array(color, dtype=float)
        if given.ndim == 0 or (given.ndim == 1 and len(given) == len(points) and len(points) > 4):
            shades[:, :3] = given.reshape(-1, 1)
        elif given.ndim == 1:
            shades[:, :len(given)] = given
        else:
            shades[:, :given.shape[1]] = given
        if slot == "hair" and not self.is_close:
            slot = "laundry"
            shades[:, :3] /= LAUNDRY
            shades[:, 3] = 1.0
        self.weights += weight if isinstance(weight, list) else [weight(Vector(p)) for p in points]
        points[:, 0] *= mirror
        places = points[:, :2].copy() if places is None else np.asarray(places, dtype=float)
        if normals is not None:
            normals = np.array(normals, dtype=float)
            normals[:, 0] *= mirror
        for index, p in enumerate(points):
            normal = Vector(normals[index]) if normals is not None else None
            p = Vector(p)
            if self.head_pose is not None and abs(p.x) < 0.2:
                share = smooth(1.40, 1.50, p.y)
                p = p.lerp(self.head_pose @ p, share)
                if normal is not None:
                    normal = normal.lerp((self.head_pose.to_3x3() @ normal).normalized(), share)
            self.points.append(p)
            self.normals.append(normal)
        self.colors += list(shades)
        self.places += list(places)
        self.periods += [period] * len(points)
        self.options += [self.option] * len(points)
        self.groups += [group] * len(points)
        self.faces += [tuple(base + i for i in (face if mirror > 0 else face[::-1])) for face in faces]
        self.slots += ["coat" if self.is_far else slot] * len(faces)

    def loft(self, rings, segments, slot, weight, color=1.0, *, mirror=1, start=True, end=True, shape=None,
             group="body"):
        """Skins a row of cross-sections, see ring() and limb_ring(). start and end close it. shape
        gives a scale for a place along the row, from 0 to 1, and an angle."""
        points, places = [], []
        way = 0.0
        around = math.pi * max(section["front"] + section["side"] for section in rings)
        for r, section in enumerate(rings):
            if r > 0:
                before = rings[r - 1]
                way += math.hypot((section["c"] - before["c"]).length, section["front"] - before["front"])
            across = section["a"].cross(section["u"])
            power = 2.0 / section["power"]
            for s in range(segments):
                angle = 2 * math.pi * s / segments
                c, n = math.cos(angle), math.sin(angle)
                reach = section["front"] if c >= 0 else section["back"]
                scale = shape(r / max(len(rings) - 1, 1), angle) if shape else 1.0
                points.append(section["c"] + section["u"] * (math.copysign(abs(c) ** power, c) * reach * scale)
                              + across * (math.copysign(abs(n) ** power, n) * section["side"] * scale))
                places.append((around * s / segments, way))
        faces = [(r * segments + s, r * segments + (s + 1) % segments, (r + 1) * segments + (s + 1) % segments,
                  (r + 1) * segments + s) for r in range(len(rings) - 1) for s in range(segments)]
        for wanted, r, turn in ((start, 0, True), (end, len(rings) - 1, False)):
            if wanted:
                center = len(points)
                points.append(rings[r]["c"].copy())
                places.append((0.0, 0.0))
                pairs = [(r * segments + s, r * segments + (s + 1) % segments) for s in range(segments)]
                faces += [(*(pair[::-1] if turn else pair), center) for pair in pairs]
        shades = color
        if callable(color):
            shades = [color(p) for p in points]
        self.add(points, faces, slot, weight, shades, places=places, period=around, mirror=mirror, group=group)

    def build(self, name, armature):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([common.to_blender(*p) for p in self.points], [], self.faces)
        names = sorted(set(self.slots))
        for slot in names:
            mesh.materials.append(common.material(slot))
        mesh.polygons.foreach_set("material_index", [names.index(s) for s in self.slots])
        mesh.shade_smooth()
        mesh.set_sharp_from_angle(angle=math.radians(50))
        self._set_normals(mesh)
        skin = {vertex for face, slot in zip(self.faces, self.slots) if slot == "skin" for vertex in face}
        colors = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        shade = [1.0] * len(self.points) if self.is_far else self._shade()
        # Light goes a little way through skin.
        shade = [1.0 - SKIN_SHADE * (1.0 - s) if i in skin else s for i, s in enumerate(shade)]
        room = [1.0] * len(self.points)
        if not self.is_far:
            for face, slot in zip(self.faces, self.slots):
                for vertex in face:
                    room[vertex] = HEADROOM.get(slot, 1.0)
        for i, color in enumerate(self.colors):
            colors.data[i].color = (*(min(c * shade[i] / room[i], 1.0) for c in color[:3]), color[3])
        mesh.color_attributes.active_color_index = 0
        self._set_places(mesh)
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        groups = {bone: obj.vertex_groups.new(name=bone) for bone in BONES}
        for i, influence in enumerate(self.weights):
            strongest = sorted(influence.items(), key=lambda item: -item[1])[:1 if self.is_far else 4]
            total = sum(w for _, w in strongest)
            assert total > 0.0, f"vertex {i} of {name} follows no bone"
            for bone, w in strongest:
                if w > 0.0:
                    groups[bone].add([i], w / total, "REPLACE")
        obj.modifiers.new("Armature", "ARMATURE").object = armature
        obj.parent = armature
        triangles = sum(len(f) - 2 for f in self.faces)
        print(f"[poltva] {name}: {triangles} triangles, {len(names)} slots")
        assert triangles <= self.limit, f"{name} has {triangles} triangles, limit {self.limit}"
        return obj

    def _set_places(self, mesh):
        places, options = mesh.uv_layers.new(name="Place"), mesh.uv_layers.new(name="Option")
        for face in mesh.polygons:
            corners = [(corner, mesh.loops[corner].vertex_index) for corner in face.loop_indices]
            most = max(self.places[vertex][0] for _, vertex in corners)
            for corner, vertex in corners:
                x, y = self.places[vertex]
                period = self.periods[vertex]
                if period > 0.0 and most - x > period / 2:
                    x += period
                # The export turns the second one round.
                places.data[corner].uv = (x, 1.0 - y)
                options.data[corner].uv = (self.options[vertex][0], 1.0 - self.options[vertex][1])

    def _set_normals(self, mesh):
        """Parts that know their shape give their normals, the others get them from their faces."""
        found = [tuple(normal.vector) for normal in mesh.corner_normals]
        for corner in mesh.loops:
            normal = self.normals[corner.vertex_index]
            if normal is not None:
                found[corner.index] = common.to_blender(*normal)
        mesh.normals_split_custom_set(found)

    def _shade(self):
        """How much light from everywhere reaches each point past the other parts of its group."""
        rays = _ray_directions()
        around = [Vector((0, 0, 0)) for _ in self.points]
        for face in self.faces:
            a, b, c = (self.points[i] for i in face[:3])
            normal = (b - a).cross(c - a)
            for i in face:
                around[i] = around[i] + normal
        trees = {}
        corners = [tuple(p) for p in self.points]
        for group, option in sorted(set(zip(self.groups, self.options))):
            # What only others wear gives no shade.
            faces = [f for f in self.faces if self.groups[f[0]] == group and self.options[f[0]] in (ALWAYS, option)]
            trees[group, option] = BVHTree.FromPolygons(corners, faces) if faces else None
        result = []
        for index, point in enumerate(self.points):
            tree = trees[self.groups[index], self.options[index]]
            normal = self.normals[index] or around[index]
            if tree is None or normal.length < 1e-12:
                result.append(1.0)
                continue
            normal = normal.normalized()
            turn = Vector((0, 0, 1)).rotation_difference(normal)
            start = point + normal * 0.0025
            hidden = 0.0
            for ray in rays:
                _, _, _, distance = tree.ray_cast(start, turn @ ray, REACH_M)
                if distance is not None:
                    hidden += 1.0 - (distance / REACH_M) ** 2
            free = 1.0 - hidden / RAYS
            result.append(DARKEST + (1.0 - DARKEST) * free ** 1.2)
        return result


# --- Cross-sections --------------------------------------------------------------------------

def ring(y, half_width, front, back, z=0.0, power=2.3, x=0.0):
    """A horizontal cross-section."""
    return {"c": Vector((x, y, z)), "a": Vector((0, 1, 0)), "u": Vector((0, 0, -1)),
            "front": front, "back": back, "side": half_width, "power": power}


def limb_ring(center, axis, thickness, width=None, up=Vector((0, 0, -1)), power=2.0):
    """A cross-section square to an axis."""
    a = Vector(axis).normalized()
    u = (up - a * up.dot(a)).normalized()
    return {"c": Vector(center), "a": a, "u": u, "front": thickness, "back": thickness,
            "side": width if width is not None else thickness, "power": power}


def grid_faces(rows, columns, closed=False, keep=None):
    """The faces of a net of points given row by row. closed joins the last column to the first."""
    faces = []
    for r in range(rows - 1):
        for c in range(columns if closed else columns - 1):
            after = (c + 1) % columns
            if keep is None or keep(r, c):
                faces.append((r * columns + c, r * columns + after, (r + 1) * columns + after, (r + 1) * columns + c))
    return faces
