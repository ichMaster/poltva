"""A person of the film: Body of the game with more points, on the skeleton of rig.py and with the measures
of one person. The film is rendered picture by picture, so nothing here has to be cheap."""

import math

import bpy
import numpy as np
from mathutils import Matrix, Vector

import common
from figures import head
from figures.face import MOUTH_Y
from figures.body import ALWAYS, CLOSE, HEADROOM, SKIN_SHADE, Body
from figures.skeleton import HIDDEN
from teaser.people import expressions
from teaser.people.garment import shade, tree_of
from teaser.people.rig import RIG, Measures, joints, refined, warp

FINER = 1.6
# Between Godot axes and those of figures/face.py.
FACE_AXES = np.array((1.0, 1.0, -1.0))
CLOTH = ("coat", "laundry", "oilcloth", "wool", "quilt")
# Lighter colours than 1 for the slots that the game does not have, see figures/body.py.
ROOM = HEADROOM | {"wool": 2.1}


def finer_heads():
    """More points on faces than in the game. Between the lips lie rows that go inside when the mouth opens."""
    if getattr(head, "is_finer", False):
        return
    halves = lambda row: sorted({*row, *((a + b) / 2 for a, b in zip(row, row[1:]))})
    rows = [y for y in halves(head.FACE_ROWS) if abs(y - MOUTH_Y) > 0.0016]
    head.FACE_ROWS[:] = sorted([*rows, *(MOUTH_Y + d for d in (-0.0019, -0.0011, -0.0005, 0.0, 0.0005, 0.0011, 0.0019))])
    head.BROW_ROWS[:] = halves(head.BROW_ROWS)[::1]
    front = [c for c in halves(head.COLUMNS) if c < 62]
    head.COLUMNS[:] = front + [c for c in head.COLUMNS if c > 62]
    head.is_finer = True


class FilmBody(Body):
    def __init__(self, measures=Measures(), look=None, finer=FINER, bones=None):
        """look: which of the parts that only some people wear this one has, from 0 to 1."""
        super().__init__(CLOSE, 10 ** 9, fine=True)
        self.measures, self.look, self.finer = measures, look, finer
        self.bones = bones or RIG
        # Other shapes of the same points: name -> {index of the point: its place}.
        self.shapes = {}
        # How loose each point hangs, for cloth that lags behind. A function of its place, or nothing for what follows from the bones.
        self.hangs, self.loose = None, []
        # How far below other cloth each point lies, in metres, see figure_cloth.gdshader. A function of its place, or nothing.
        self.below, self.under = None, []
        # The pattern of the cloth by the places of the points, with its period, where the game would stretch it. And other cloth for a piece of the
        # game whose cloth is fixed: slot -> slot.
        self.pattern, self.instead = None, {}
        # How much the head is that of a child, and all points before that and before the head was bent.
        self.child, self.plain = 0.0, []
        finer_heads()

    def pick(self, close, near, far):
        more = lambda n: round(n * self.finer) if n >= 5 else n
        return tuple(more(n) for n in close) if isinstance(close, tuple) else more(close)

    def add(self, points, faces, slot, weight, *args, **keys):
        if self.option != ALWAYS and self.look is not None and not self.option[0] <= self.look < self.option[1]:
            return
        if not isinstance(weight, list) and set(weight(Vector(points[0]))) <= {*HIDDEN, "lantern"}:
            # What people carry is not a part of them here, see teaser/people/teaser_things.gd.
            return
        before = len(self.points)
        slot = self.instead.get(slot, slot)
        points = np.array(points, dtype=float).reshape(-1, 3)
        if self.pattern is not None:
            keys["places"], keys["period"] = self.pattern(points)
        self.plain += list(points * np.array((keys.get("mirror", 1), 1.0, 1.0)))
        if self.child > 0.0:
            near = (np.abs(points[:, 0]) < 0.17) & (points[:, 1] > 1.41)
            if keys.get("places") is None:
                keys["places"] = points[:, :2].copy()
            # Weights follow from the places of a grown-up.
            if not isinstance(weight, list):
                weight = [weight(Vector(p)) for p in points]
            points[near] = expressions.childlike(points[near] * FACE_AXES, self.child) * FACE_AXES
        super().add(points, faces, slot, weight, *args, **keys)
        for p, share in zip(self.points[before:], self.weights[before:]):
            loose = 0.0
            if slot in CLOTH:
                if self.hangs is not None:
                    loose = self.hangs(p)
                else:
                    loose = sum(w for bone, w in share.items() if bone.startswith("hem")) + 0.35 * sum(w for bone, w in share.items() if bone.startswith("skirt"))
            self.loose.append(loose)
            self.under.append(self.below(p) if self.below is not None and slot in CLOTH else 0.0)

    def express(self, names=("mouth", "fear", "smile")):
        """Gives the head, which is finished, the faces of expressions.py."""
        slot_of = {i: slot for face, slot in zip(self.faces, self.slots) for i in face}
        chosen = {False: [], True: []}
        for index, (p, weight) in enumerate(zip(self.points, self.weights)):
            if slot_of.get(index) in ("skin", "hair") and ("head" in weight or "neck" in weight) and p.y > 1.38 * 0.98:
                chosen[slot_of[index] == "hair"].append(index)
        turn = (self.head_pose or Matrix.Identity(4)).to_3x3()
        # Between the lips it is dark.
        lips = np.array([self.plain[i] for i in chosen[False]]) * FACE_AXES
        dark = (np.abs(expressions.lip_line(lips) - lips[:, 1]) < 0.0007) & (np.abs(lips[:, 0]) < 0.0235) & (lips[:, 2] > 0.06)
        for i in np.array(chosen[False])[dark]:
            self.colors[i] = np.array((*(0.045 * self.colors[i][:3]), self.colors[i][3]))
        for name in names:
            moved = {}
            for is_hair, indices in chosen.items():
                if not indices:
                    continue
                at = np.array([self.plain[i] for i in indices]) * FACE_AXES
                to = expressions.ALL[name](at, is_hair)
                for i, p, q in zip(indices, at, to):
                    if np.abs(p - q).max() > 2e-5:
                        moved[i] = tuple(self.points[i] + turn @ Vector((q - p) * FACE_AXES))
            self.shapes[name] = moved

    def cover(self, hidden):
        """Draws skin that lies under a scarf a little into the head, so that it never comes through. hidden tells it for points of
        figures/face.py."""
        index = [i for i in range(len(self.points)) if self.plain[i][1] > 1.42 and "head" in self.weights[i] and abs(self.plain[i][0]) < 0.12]
        at = np.array([self.plain[i] for i in index]) * FACE_AXES
        for i, p, is_hidden in zip(index, at, hidden(at)):
            if is_hidden:
                middle = Vector((0.0, max(min(self.points[i].y, 1.63), 1.46), 0.0))
                self.points[i] = middle + (self.points[i] - middle) * 0.90

    def _fine_shade(self, slot):
        """The shade that small hollows of the face lie in: beside the nose, between lips, below lids."""
        index = np.array(sorted({i for face, s in zip(self.faces, self.slots) if s == slot for i in face}))
        faces = [f for f, s in zip(self.faces, self.slots) if s == slot]
        points = np.array([tuple(p) for p in self.points])
        normals = np.zeros_like(points)
        for f in faces:
            a, b, c = (points[i] for i in f[:3])
            n = np.cross(b - a, c - a)
            for i in f:
                normals[i] += n
        for i in index:
            if self.normals[i] is not None:
                normals[i] = tuple(self.normals[i])
        normals = normals[index] / np.maximum(np.linalg.norm(normals[index], axis=1, keepdims=True), 1e-12)
        out = np.ones(len(points))
        out[index] = shade(points[index], normals, [tree_of(points, faces)], 0.028, 0.30, 0.0009)
        # Not on hands, where the fingers begin inside of the palm.
        out[np.array([p[1] for p in self.plain]) < 1.42] = 1.0
        return out

    def _set_places(self, mesh):
        """The second pair of numbers says how loose the cloth hangs, and how far below other cloth it lies, instead of what
        the game stores there."""
        super()._set_places(mesh)
        layer = mesh.uv_layers["Option"]
        for corner in mesh.loops:
            layer.data[corner.index].uv = (min(self.loose[corner.vertex_index], 1.0), 1.0 - self.under[corner.vertex_index])

    def shares(self):
        """The weights as {bone: array}, at most four for each point."""
        slot_of = {}
        for face, slot in zip(self.faces, self.slots):
            for index in face:
                slot_of[index] = slot
        table = {}
        for index, (p, weight) in enumerate(zip(self.points, self.weights)):
            for bone, share in refined(p, weight, slot_of.get(index, "")).items():
                if bone not in table:
                    table[bone] = np.zeros(len(self.points))
                table[bone][index] += share
        names = list(table)
        full = np.stack([table[name] for name in names], axis=1)
        if full.shape[1] > 4:
            full[full < np.sort(full, axis=1)[:, -4:-3]] = 0.0
        full /= full.sum(axis=1, keepdims=True)
        return {name: full[:, column] for column, name in enumerate(names)}

    def build(self, name, armature):
        shades = self._shade()
        shares = self.shares()
        placed = warp([tuple(p) for p in self.points], shares, self.measures, self.bones)
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([common.to_blender(*p) for p in placed], [], self.faces)
        names = sorted(set(self.slots))
        for slot in names:
            mesh.materials.append(common.material(slot))
        mesh.polygons.foreach_set("material_index", [names.index(s) for s in self.slots])
        mesh.shade_smooth()
        mesh.set_sharp_from_angle(angle=math.radians(50))
        self._set_normals(mesh)
        skin, room = np.zeros(len(self.points), dtype=bool), np.ones(len(self.points))
        for face, slot in zip(self.faces, self.slots):
            for index in face:
                skin[index] = slot == "skin"
                room[index] = ROOM.get(slot, 1.0)
        shades = np.array(shades)
        fine = self._fine_shade("skin")
        # Fingers begin inside of the palm, where it is dark: this must not be seen on the back of the hand.
        on_hand = np.array([p[1] for p in self.plain]) < 1.30
        shades = np.where(skin, np.where(on_hand, 0.94, (1.0 - SKIN_SHADE * (1.0 - shades)) * (0.25 + 0.75 * fine)), shades)
        colors = np.array(self.colors)
        colors[:, :3] = np.clip(colors[:, :3] * (shades / room)[:, None], 0.0, 1.0)
        layer = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        layer.data.foreach_set("color", colors.astype(np.float32).ravel())
        mesh.color_attributes.active_color_index = 0
        self._set_places(mesh)
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        for bone, share in shares.items():
            group = obj.vertex_groups.new(name=bone)
            for index in np.flatnonzero(share > 0.002):
                group.add([int(index)], float(share[index]), "REPLACE")
        self._add_shapes(obj, placed, shares)
        obj.modifiers.new("Armature", "ARMATURE").object = armature
        obj.parent = armature
        print(f"[poltva] {name}: {sum(len(f) - 2 for f in self.faces)} triangles, {len(names)} slots")
        return obj

    def _add_shapes(self, obj, placed, shares):
        if not self.shapes:
            return
        obj.shape_key_add(name="Basis")
        for name, moved in self.shapes.items():
            points = np.array([tuple(p) for p in self.points])
            index = np.fromiter(moved, dtype=int)
            points[index] = np.array(list(moved.values()))
            other = warp(points, shares, self.measures, self.bones)
            key = obj.shape_key_add(name=name)
            flat = np.stack([other[:, 0], -other[:, 2], other[:, 1]], axis=1)
            key.data.foreach_set("co", flat.astype(np.float32).ravel())


def build_armature(measures, bones):
    """Every bone stands upright, so that none is turned at rest."""
    data = bpy.data.armatures.new("Skeleton")
    armature = bpy.data.objects.new("Skeleton", data)
    bpy.context.scene.collection.objects.link(armature)
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.mode_set(mode="EDIT")
    places = joints(measures, bones)
    for name, (parent, _) in bones.items():
        bone = data.edit_bones.new(name)
        bone.head = common.to_blender(*places[name])
        bone.tail = common.to_blender(*(places[name] + Vector((0, 0.03, 0))))
        bone.roll = 0.0
        if parent:
            bone.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    return armature
