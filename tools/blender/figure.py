"""Residents for the technical probe: four builds on one skeleton. The origin is between
the feet and a figure faces -Z. Each build has a near mesh and a silhouette mesh:
<Build>_near and <Build>_far. The clips idle, stroll and walk are looping actions; a new
animation is one more entry in CLIPS."""

import math
import pathlib
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402

FPS = 30
NEAR_TRIANGLES = 2500
FAR_TRIANGLES = 500

# Joints of the right half of the body, in Godot axes. The left half mirrors x.
PELVIS = Vector((0, 0.94, 0))
SPINE = Vector((0, 1.05, 0))
CHEST = Vector((0, 1.21, 0.005))
NECK = Vector((0, 1.47, 0.0))
SHOULDER = Vector((0.178, 1.385, 0))
ELBOW = Vector((0.222, 1.115, 0.012))
WRIST = Vector((0.238, 0.875, -0.02))
HIP = Vector((0.09, 0.90, 0))
KNEE = Vector((0.09, 0.49, 0))
ANKLE = Vector((0.09, 0.08, 0))
SKIRT = Vector((0.07, 0.93, 0))
HEEL_Z = 0.06
BALL_Z = -0.12
THIGH = HIP.y - KNEE.y
SHIN = KNEE.y - ANKLE.y
SIDES = {"r": 1, "l": -1}


def mirrored(v, side):
    return Vector((v.x * side, v.y, v.z))


def bone_table():
    """Name -> (parent, head, tail)."""
    bones = {
        "pelvis": (None, PELVIS, SPINE),
        "spine": ("pelvis", SPINE, CHEST),
        "chest": ("spine", CHEST, NECK),
        "head": ("chest", NECK, Vector((0, 1.70, 0))),
    }
    for key, side in SIDES.items():
        toe = Vector((ANKLE.x, 0.02, -0.17))
        bones |= {
            f"upper_arm_{key}": ("chest", mirrored(SHOULDER, side), mirrored(ELBOW, side)),
            f"forearm_{key}": (f"upper_arm_{key}", mirrored(ELBOW, side), mirrored(WRIST, side)),
            f"thigh_{key}": ("pelvis", mirrored(HIP, side), mirrored(KNEE, side)),
            f"shin_{key}": (f"thigh_{key}", mirrored(KNEE, side), mirrored(ANKLE, side)),
            f"foot_{key}": (f"shin_{key}", mirrored(ANKLE, side), mirrored(toe, side)),
            # Cloth below the waist: the front is pushed by a leg going forward and the
            # back by a leg going backward, so the hem never follows a leg through itself.
            f"skirt_front_{key}": ("pelvis", mirrored(SKIRT, side), mirrored(SKIRT, side) + Vector((0, -0.4, -0.1))),
            f"skirt_back_{key}": ("pelvis", mirrored(SKIRT, side), mirrored(SKIRT, side) + Vector((0, -0.4, 0.1))),
        }
    return bones


BONES = bone_table()


# --- Mesh -----------------------------------------------------------------------------

def smooth(edge0, edge1, x):
    t = min(max((x - edge0) / (edge1 - edge0), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def ring(y, half_width, front, back, z=0.0, power=2.3):
    """A horizontal cross-section of the body."""
    return {"c": Vector((0, y, z)), "a": Vector((0, 1, 0)), "u": Vector((0, 0, -1)),
            "front": front, "back": back, "side": half_width, "power": power}


def limb_ring(center, axis, thickness, width=None, up=Vector((0, 0, -1)), power=2.0):
    """A cross-section of an arm, a leg or a boot, square to its axis."""
    a = Vector(axis).normalized()
    u = (up - a * up.dot(a)).normalized()
    return {"c": Vector(center), "a": a, "u": u, "front": thickness, "back": thickness,
            "side": width if width is not None else thickness, "power": power}


class Body:
    """Collects the parts of one figure into a single mesh with several material slots."""

    def __init__(self, near):
        self.near = near
        self.vertices, self.faces, self.slots = [], [], []
        self.weights, self.colors = [], []

    def loft(self, rings, segments, slot, weight, color=1.0, *, mirror=1, start=True, end=True,
             shape=None, skip=None, arc=None, floor=None):
        """Skins cross-sections. arc limits the surface to +-arc radians around the front."""
        base = len(self.vertices)
        count = segments + 1 if arc else segments
        for r, section in enumerate(rings):
            v_axis = section["a"].cross(section["u"])
            e = 2.0 / section["power"]
            for s in range(count):
                angle = -arc + 2 * arc * s / segments if arc else 2 * math.pi * s / segments
                c, n = math.cos(angle), math.sin(angle)
                reach = section["front"] if c >= 0 else section["back"]
                scale = shape(r / max(len(rings) - 1, 1), angle) if shape else 1.0
                p = (section["c"]
                     + section["u"] * (math.copysign(abs(c) ** e, c) * reach * scale)
                     + v_axis * (math.copysign(abs(n) ** e, n) * section["side"] * scale))
                self._vertex(p, angle, r, weight, color, mirror, floor)
        for r in range(len(rings) - 1):
            for s in range(segments):
                following = s + 1 if arc else (s + 1) % segments
                if skip and skip(r, s):
                    continue
                self._face([base + r * count + s, base + r * count + following,
                            base + (r + 1) * count + following, base + (r + 1) * count + s],
                           slot, mirror)
        if not arc:
            last = len(rings) - 1
            for wanted, r, turn in ((start, 0, True), (end, last, False)):
                if not wanted:
                    continue
                center = len(self.vertices)
                self._vertex(rings[r]["c"].copy(), 0.0, r, weight, color, mirror, floor)
                for s in range(segments):
                    pair = [base + r * count + s, base + r * count + (s + 1) % segments]
                    self._face((pair[::-1] if turn else pair) + [center], slot, mirror)

    def polygon(self, points, faces, slot, bone, color=1.0, mirror=1):
        base = len(self.vertices)
        for p in points:
            self._vertex(Vector(p), 0.0, 0, lambda *_: {bone: 1.0}, color, mirror, None)
        for face in faces:
            self._face([base + i for i in face], slot, mirror)

    def _vertex(self, p, angle, r, weight, color, mirror, floor):
        if floor is not None:
            p.y = max(p.y, floor)
        self.weights.append(weight(p, angle, r))
        shade = color(p, angle, r) if callable(color) else color
        self.colors.append((shade, shade, shade) if isinstance(shade, (int, float)) else shade)
        self.vertices.append((p.x * mirror, p.y, p.z))

    def _face(self, indices, slot, mirror):
        self.faces.append(tuple(indices if mirror > 0 else indices[::-1]))
        self.slots.append(slot if self.near else "coat")

    def build(self, name, armature):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([common.to_blender(*v) for v in self.vertices], [], self.faces)
        names = sorted(set(self.slots))
        for slot in names:
            mesh.materials.append(common.material(slot))
        mesh.polygons.foreach_set("material_index", [names.index(s) for s in self.slots])
        colors = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        for i, c in enumerate(self.colors):
            colors.data[i].color = (*c, 1.0)
        mesh.color_attributes.active_color_index = 0
        mesh.shade_smooth()
        mesh.set_sharp_from_angle(angle=math.radians(62))
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        groups = {bone: obj.vertex_groups.new(name=bone) for bone in BONES}
        for i, influence in enumerate(self.weights):
            strongest = sorted(influence.items(), key=lambda item: -item[1])[:4 if self.near else 1]
            total = sum(w for _, w in strongest)
            assert total > 0.0, f"vertex {i} of {name} follows no bone"
            for bone, w in strongest:
                if w > 0.0:
                    groups[bone].add([i], w / total, "REPLACE")
        obj.modifiers.new("Armature", "ARMATURE").object = armature
        obj.parent = armature
        triangles = sum(len(f) - 2 for f in self.faces)
        limit = NEAR_TRIANGLES if self.near else FAR_TRIANGLES
        print(f"[poltva] {name}: {triangles} triangles, {len(names)} slots")
        assert triangles <= limit, f"{name} has {triangles} triangles, limit {limit}"
        return obj


def trunk_weight(p, angle, r):
    """Weights of the clothes on the trunk, by height; the skirt splits into four parts."""
    knots = [(0.86, "skirt"), (0.97, "pelvis"), (1.12, "spine"), (1.28, "chest"), (1.45, "chest"), (1.51, "head")]
    lower, upper, t = knots[0][1], knots[0][1], 0.0
    for (y0, b0), (y1, b1) in zip(knots, knots[1:]):
        if p.y >= y0:
            lower, upper, t = b0, b1, min((p.y - y0) / (y1 - y0), 1.0)
    result = {}
    for name, w in ((lower, 1.0 - t), (upper, t)):
        if w <= 0.0:
            continue
        if name != "skirt":
            result[name] = result.get(name, 0.0) + w
            continue
        right = smooth(-0.13, 0.13, p.x)
        front = smooth(0.12, -0.12, p.z)
        for key, side_share in (("r", right), ("l", 1.0 - right)):
            result[f"skirt_front_{key}"] = w * side_share * front
            result[f"skirt_back_{key}"] = w * side_share * (1.0 - front)
    return result


def only(bone):
    return lambda p, angle, r: {bone: 1.0}


def ladder(*shares):
    """Weights per cross-section: each entry is {bone: share}."""
    return lambda p, angle, r: dict(shares[min(r, len(shares) - 1)])


def folds(count, depth, phase=0.0, top=0.35):
    """Folds that start at the waist and deepen to the hem. The hem is the first ring."""
    return lambda t, angle: 1.0 + depth * max(0.0, 1.0 - t / top) * math.cos(count * angle + phase)


def hem_shade(low, high, dark=0.55):
    return lambda p, angle, r: dark + (1.0 - dark) * smooth(low, high, p.y)


def picked(rings, near):
    """The silhouette keeps every second cross-section and both ends."""
    if near:
        return rings
    return [rings[0]] + rings[2:-1:2] + [rings[-1]]


def add_trunk(body, profile, folding=None, shade=None):
    rings = [ring(*section) for section in profile]
    body.loft(picked(rings, body.near), 22 if body.near else 8, "coat", trunk_weight,
              shade or 1.0, shape=folding if body.near else None, start=False)


def add_arms(body, girth=1.0, hand_shade=1.0):
    for key, side in SIDES.items():
        upper, fore = f"upper_arm_{key}", f"forearm_{key}"
        down = ELBOW - SHOULDER
        low = WRIST - ELBOW
        path = [
            ((0.105, 1.385, 0.0), (1, -0.35, 0), 0.044, {"chest": 1.0}),
            ((0.152, 1.366, 0.0), (1, -0.75, 0), 0.062, {"chest": 0.6, upper: 0.4}),
            ((0.186, 1.318, 0.0), (0.35, -1, 0), 0.066, {"chest": 0.2, upper: 0.8}),
            ((0.203, 1.240, 0.004), down, 0.061, {upper: 1.0}),
            ((0.217, 1.165, 0.010), down, 0.055, {upper: 0.85, fore: 0.15}),
            ((0.222, 1.115, 0.014), down + low, 0.054, {upper: 0.5, fore: 0.5}),
            ((0.226, 1.060, 0.008), low, 0.053, {upper: 0.12, fore: 0.88}),
            ((0.233, 0.960, -0.008), low, 0.047, {fore: 1.0}),
            ((0.238, 0.885, -0.019), low, 0.046, {fore: 1.0}),
        ]
        if not body.near:
            path = [path[1], path[3], path[5], path[8]]
        rings = [limb_ring(c, a, r * girth) for c, a, r, _ in path]
        shares = [w for *_, w in path]
        # Bone names carry the side already, so the mirrored loft keeps its weights.
        body.loft(rings, 9 if body.near else 5, "coat", ladder(*shares),
                  lambda p, angle, r: 0.72 + 0.28 * smooth(0.10, 0.19, p.x), mirror=side)
        if body.near:
            add_hand(body, fore, side, hand_shade)
        else:
            tip = [limb_ring(WRIST, (0, -1, 0), 0.034), limb_ring((0.238, 0.72, -0.045), (0, -1, -0.2), 0.016)]
            body.loft(tip, 4, "skin", only(fore), mirror=side)


def add_hand(body, bone, side, shade):
    palm = [((0.238, 0.892, -0.018), 0.024, 0.021), ((0.239, 0.850, -0.024), 0.034, 0.018),
            ((0.238, 0.805, -0.034), 0.040, 0.017), ((0.232, 0.762, -0.046), 0.035, 0.015),
            ((0.224, 0.728, -0.051), 0.026, 0.011), ((0.217, 0.710, -0.050), 0.012, 0.006)]
    down = Vector((-0.04, -1, -0.18))
    body.loft([limb_ring(c, down, w, t, power=2.6) for c, w, t in palm], 7, "skin", only(bone), shade, mirror=side)
    thumb = [limb_ring((0.236, 0.852, -0.045), (-0.1, -1, -0.9), 0.012),
             limb_ring((0.230, 0.815, -0.078), (-0.1, -1, -0.5), 0.011),
             limb_ring((0.226, 0.785, -0.088), (-0.1, -1, -0.1), 0.007)]
    body.loft(thumb, 5, "skin", only(bone), shade, mirror=side, start=False)


def add_legs(body, top, girth=1.0, boot_top=0.30):
    """Trousers from the given height down, and boots."""
    for key, side in SIDES.items():
        thigh, shin, foot = f"thigh_{key}", f"shin_{key}", f"foot_{key}"
        levels = [(0.92, 0.086), (0.76, 0.083), (0.62, 0.074), (0.53, 0.066), (0.49, 0.064),
                  (0.44, 0.064), (0.36, 0.064), (boot_top - 0.03, 0.058)]
        levels = [level for level in levels if level[0] <= top]
        if not body.near:
            levels = [levels[0], (0.49, 0.064), (0.10, 0.055)]

        def leg_weight(p, angle, r, thigh=thigh, shin=shin):
            t = smooth(0.55, 0.43, p.y)
            return {thigh: 1.0 - t, shin: t}

        rings = [limb_ring((HIP.x, y, 0.004), (0, -1, 0), r * girth) for y, r in levels]
        body.loft(rings, 9 if body.near else 5, "coat", leg_weight, 0.62, mirror=side, start=False, end=not body.near)
        sole = [(0.078, 0.030, 0.030, 0.030), (0.055, 0.045, 0.055, 0.037), (0.0, 0.055, 0.075, 0.041),
                (-0.07, 0.038, 0.052, 0.045), (-0.13, 0.030, 0.038, 0.050), (-0.18, 0.024, 0.026, 0.040),
                (-0.205, 0.020, 0.012, 0.018)]
        if not body.near:
            sole = [sole[0], sole[2], sole[6]]
        turn = math.tan(math.radians(6))
        rings = [limb_ring((HIP.x - z * turn, y, z), (0, 0, -1), h, w, up=Vector((0, 1, 0)), power=2.6)
                 for z, y, h, w in sole]
        body.loft(rings, 8 if body.near else 5, "wood_dark", only(foot),
                  lambda p, angle, r: 0.55 + 0.45 * smooth(0.0, 0.05, p.y), mirror=side, floor=0.0)
        if body.near:
            shaft = [limb_ring((HIP.x, y, z), (0, -1, 0), d, w) for y, z, d, w in
                     ((boot_top, 0.004, 0.071, 0.068), (0.22, 0.006, 0.066, 0.062),
                      (0.13, 0.008, 0.058, 0.050), (0.07, 0.004, 0.062, 0.046))]
            body.loft(shaft, 8, "wood_dark", ladder({shin: 1.0}, {shin: 1.0}, {shin: 0.6, foot: 0.4}, {foot: 1.0}),
                      mirror=side, end=False)


# Height, half width, front, back: a head from the neck to the crown.
SKULL = [
    (1.440, 0.056, 0.040, 0.062), (1.476, 0.052, 0.050, 0.060), (1.488, 0.046, 0.088, 0.060),
    (1.503, 0.056, 0.100, 0.066), (1.526, 0.064, 0.102, 0.078), (1.552, 0.069, 0.100, 0.092),
    (1.576, 0.073, 0.098, 0.100), (1.600, 0.075, 0.090, 0.104), (1.618, 0.076, 0.101, 0.106),
    (1.645, 0.075, 0.097, 0.104), (1.676, 0.063, 0.080, 0.090), (1.698, 0.036, 0.046, 0.054),
]
EYES = 7
HAIR = (0.25, 0.20, 0.16)
MOUTH = 4


def skull_rings(grow, first, last, z=-0.012):
    return [ring(y, w + grow, f + grow, b + grow, z, 2.15) for y, w, f, b in SKULL[first:last]]


def add_head(body, ears=True):
    if not body.near:
        body.loft([skull_rings(0.0, i, i + 1)[0] for i in (0, 3, 8, 11)], 7, "skin", only("head"))
        return
    segments = 16

    def shade(p, angle, r):
        turn = abs((angle + math.pi) % (2 * math.pi) - math.pi)
        if r == EYES and 0.2 < turn < 0.6:
            return (0.66, 0.60, 0.58)
        if r == MOUTH and turn < 0.3:
            return (0.90, 0.74, 0.70)
        if r in (6, 5) and 0.3 < turn < 0.9:
            return (1.06, 0.92, 0.88)
        return 0.62 if r <= 2 else 1.0

    def dents(t, angle):
        r = round(t * (len(SKULL) - 1))
        turn = abs((angle + math.pi) % (2 * math.pi) - math.pi)
        if r == EYES and 0.2 < turn < 0.6:
            return 0.93
        if r in (5, 6) and 0.6 < turn < 1.0:
            return 1.04
        return 1.0

    def weight(p, angle, r):
        t = smooth(1.42, 1.485, p.y)
        return {"chest": 1.0 - t, "head": t}

    body.loft(skull_rings(0.0, 0, len(SKULL)), segments, "skin", weight, shade, start=False, shape=dents)
    nose = [(0, 1.614, -0.108), (0, 1.557, -0.142), (0.020, 1.549, -0.105), (-0.020, 1.549, -0.105), (0, 1.543, -0.110)]
    body.polygon(nose, [(0, 2, 1), (0, 1, 3), (1, 2, 4), (1, 4, 3)], "skin", "head", 0.96)
    if ears:
        for side in (1, -1):
            ear = [(0.070, 1.612, 0.000), (0.092, 1.610, 0.016), (0.086, 1.572, 0.010), (0.070, 1.562, -0.004), (0.070, 1.590, 0.024)]
            body.polygon(ear, [(0, 1, 2, 3), (1, 4, 2), (0, 4, 1), (3, 2, 4)], "skin", "head", 0.85, mirror=side)


def add_hair(body, beard):
    """Hair at the nape and sides, and a beard."""
    if not body.near:
        return
    segments = 16
    face = 4
    body.loft(skull_rings(0.007, 4, 10), segments, "laundry", only("head"), HAIR,
              skip=lambda r, s: s < face or s >= segments - face, start=False, end=False)
    if beard:
        lower = [ring(y, w, f, b, -0.012, 2.2) for y, w, f, b in
                 ((1.436, 0.040, 0.092, 0.0), (1.462, 0.056, 0.110, 0.0), (1.494, 0.066, 0.113, 0.0),
                  (1.517, 0.070, 0.105, 0.0), (1.545, 0.0735, 0.090, 0.0))]
        body.loft(lower, 8, "laundry", only("head"), HAIR, arc=1.45)
        whiskers = [(0, 1.546, -0.120), (0.036, 1.524, -0.106), (0, 1.530, -0.121), (-0.036, 1.524, -0.106)]
        body.polygon(whiskers, [(0, 1, 2), (0, 2, 3)], "laundry", "head", HAIR)


def add_flat_cap(body):
    rings = [ring(1.640, 0.082, 0.108, 0.112, -0.012), ring(1.668, 0.098, 0.124, 0.122, -0.012),
             ring(1.694, 0.096, 0.128, 0.110, -0.010), ring(1.712, 0.066, 0.092, 0.070, -0.006)]
    body.loft(rings, 14 if body.near else 6, "coat", only("head"), 0.5, start=False)
    if body.near:
        visor = [ring(1.632, 0.080, 0.166, 0.0, -0.012), ring(1.652, 0.084, 0.118, 0.0, -0.012)]
        body.loft(visor, 8, "coat", only("head"), 0.36, arc=1.0)
        under = [ring(1.650, 0.080, 0.100, 0.0, -0.012), ring(1.631, 0.080, 0.166, 0.0, -0.012)]
        body.loft(under, 8, "coat", only("head"), 0.25, arc=1.0)


def add_knit_hat(body):
    rings = [ring(1.632, 0.086, 0.108, 0.114, -0.012), ring(1.662, 0.088, 0.110, 0.114, -0.012),
             ring(1.664, 0.082, 0.104, 0.108, -0.012), ring(1.706, 0.070, 0.086, 0.092, -0.008),
             ring(1.734, 0.036, 0.042, 0.050, 0.0)]
    body.loft(picked(rings, body.near), 12 if body.near else 6, "laundry", only("head"), 0.42, start=False)


def add_headwrap(body, slot, grow, point, shade):
    """A headscarf or a hood: a shell around the head that leaves the face open."""
    segments = 16 if body.near else 7
    sections = [(1.440, 0.074, 0.074, 0.088), (1.474, 0.070, 0.097, 0.090), (1.512, 0.076, 0.106, 0.098),
                (1.560, 0.084, 0.105, 0.110), (1.604, 0.087, 0.102, 0.118), (1.634, 0.086, 0.109, 0.116),
                (1.676, 0.076, 0.094, 0.104), (1.708, 0.044, 0.056, 0.064)]
    rings = [ring(y + (grow * 0.6 if y > 1.6 else 0), w + grow, f + grow * 0.8, b + grow + point * smooth(1.5, 1.68, y), -0.010)
             for y, w, f, b in sections]
    face = 2
    body.loft(picked(rings, body.near), segments, slot, only("head"), shade, start=False,
              skip=(lambda r, s: 1 <= r <= 4 and (s < face or s >= segments - face)) if body.near else None)


def add_collar(body, slot, height, spread, shade):
    """A turned-up collar, a scarf or a shawl around the neck."""
    rings = [ring(1.430, 0.112 + spread, 0.098 + spread * 0.7, 0.100 + spread * 0.6),
             ring(1.462, 0.092 + spread * 0.5, 0.088 + spread * 0.4, 0.090 + spread * 0.3),
             ring(1.462 + height, 0.080, 0.076, 0.086), ring(1.455 + height, 0.064, 0.060, 0.070)]

    def weight(p, angle, r):
        t = 0.35 * smooth(1.44, 1.52, p.y)
        return {"chest": 1.0 - t, "head": t}

    body.loft(rings, 14, slot, weight, shade, start=False, end=False)


def over_trunk(profile, y, gap):
    """The cross-section of the trunk at a height, moved out by a gap."""
    for low, high in zip(profile, profile[1:]):
        if low[0] <= y <= high[0]:
            t = (y - low[0]) / (high[0] - low[0])
            return [low[i] + (high[i] - low[i]) * t + (0 if i == 0 else gap) for i in range(4)]
    raise ValueError(y)


def add_belt(body, profile, y):
    rings = [ring(*over_trunk(profile, y + dy, gap)) for dy, gap in ((-0.024, 0.004), (-0.020, 0.012), (0.020, 0.012), (0.024, 0.004))]
    body.loft(rings, 16, "wood_dark", trunk_weight, 0.8, start=False, end=False)


def add_apron(body, profile, hem, bib, folding):
    if not body.near:
        return
    skirt = [hem + (1.03 - hem) * i / 5 for i in range(6)]
    hem_t = [(y - profile[0][0]) / (profile[-1][0] - profile[0][0]) for y in skirt]

    def pleats(t, angle):
        return folding(hem_t[round(t * 5)], angle)

    body.loft([ring(*over_trunk(profile, y, 0.013)) for y in skirt], 10, "laundry", trunk_weight,
              hem_shade(hem, hem + 0.45, 0.5), arc=1.15, shape=pleats)
    body.loft([ring(*over_trunk(profile, y, 0.011)) for y in (1.02, 1.12, bib)], 6, "laundry", trunk_weight, 0.92, arc=0.62)
    tie = [ring(*over_trunk(profile, 1.03 + dy, gap)) for dy, gap in ((-0.016, 0.008), (0.0, 0.018), (0.016, 0.008))]
    body.loft(tie, 16, "laundry", trunk_weight, 0.7, start=False, end=False)


def add_basket(body):
    """A wicker basket on the back with a bundle in it."""
    def level(y, w, d, slot_power=2.8):
        return ring(y, w, d, d, 0.285, slot_power)

    segments = 10 if body.near else 6
    levels = [level(0.98, 0.115, 0.080), level(1.10, 0.140, 0.098), level(1.24, 0.160, 0.112), level(1.40, 0.180, 0.124)]
    weave = lambda p, angle, r: 0.62 + 0.38 * smooth(0.98, 1.4, p.y)
    body.loft(picked(levels, body.near), segments, "wood_dark", only("chest"), weave, end=False)
    if body.near:
        rim = [level(1.385, 0.182, 0.126), level(1.398, 0.194, 0.138), level(1.414, 0.182, 0.126), level(1.36, 0.160, 0.104)]
        body.loft(rim, segments, "wood_dark", only("chest"), 0.9, start=False, end=False)
        for side in (1, -1):
            strap = [((0.105, 1.370, 0.165), 0.018), ((0.105, 1.446, 0.070), 0.02), ((0.105, 1.452, -0.010), 0.02),
                     ((0.110, 1.415, -0.092), 0.02), ((0.120, 1.350, -0.128), 0.02), ((0.140, 1.260, -0.132), 0.02), ((0.176, 1.190, -0.078), 0.016), ((0.192, 1.160, 0.0), 0.012)]
            points, faces = [], []
            for (x, y, z), w in strap:
                points += [(x - w, y, z), (x + w, y, z)]
            for i in range(len(strap) - 1):
                faces.append((2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2))
            body.polygon(points, faces, "wood_dark", "chest", 0.7, mirror=-side)
    bundle = [level(1.36, 0.150, 0.098, 2.0), level(1.44, 0.165, 0.112, 2.0), level(1.52, 0.130, 0.090, 2.0), level(1.565, 0.060, 0.040, 2.0)]
    lumps = lambda t, angle: 1.0 + 0.07 * math.sin(3 * angle + 5 * t)
    body.loft(picked(bundle, body.near), segments, "laundry", only("chest"), hem_shade(1.36, 1.5, 0.5), start=False, shape=lumps)


# Clothes on the trunk from the hem to the neck: height, half width, front, back.
SHOULDERS = [(1.352, 0.182, 0.130, 0.144), (1.396, 0.164, 0.114, 0.130), (1.432, 0.122, 0.090, 0.106), (1.470, 0.064, 0.058, 0.070)]
GREATCOAT = [(0.330, 0.238, 0.212, 0.218), (0.450, 0.228, 0.200, 0.206), (0.600, 0.214, 0.184, 0.192),
             (0.760, 0.200, 0.168, 0.178), (0.900, 0.188, 0.152, 0.164), (1.000, 0.172, 0.138, 0.144),
             (1.070, 0.164, 0.132, 0.134), (1.170, 0.174, 0.140, 0.142), (1.270, 0.186, 0.144, 0.152)] + SHOULDERS
DRESS = [(0.130, 0.262, 0.240, 0.252), (0.280, 0.250, 0.224, 0.238), (0.460, 0.234, 0.204, 0.218),
         (0.640, 0.214, 0.182, 0.196), (0.800, 0.196, 0.160, 0.176), (0.920, 0.178, 0.142, 0.158),
         (1.040, 0.146, 0.118, 0.120), (1.150, 0.156, 0.134, 0.126), (1.260, 0.166, 0.148, 0.136),
         (1.345, 0.168, 0.126, 0.134), (1.392, 0.150, 0.106, 0.120), (1.430, 0.112, 0.082, 0.098), (1.470, 0.060, 0.054, 0.066)]
JACKET = [(0.720, 0.196, 0.160, 0.170), (0.800, 0.196, 0.160, 0.170), (0.900, 0.192, 0.156, 0.166),
          (1.000, 0.182, 0.150, 0.150), (1.080, 0.180, 0.150, 0.146), (1.180, 0.190, 0.154, 0.152),
          (1.270, 0.198, 0.154, 0.160), (1.352, 0.192, 0.138, 0.152), (1.396, 0.172, 0.120, 0.136),
          (1.434, 0.126, 0.092, 0.108), (1.470, 0.064, 0.058, 0.070)]
CLOAK = [(0.420, 0.292, 0.256, 0.276), (0.540, 0.280, 0.242, 0.260), (0.680, 0.264, 0.224, 0.240),
         (0.820, 0.244, 0.202, 0.218), (0.940, 0.226, 0.184, 0.198), (1.060, 0.208, 0.168, 0.180),
         (1.170, 0.200, 0.160, 0.172), (1.270, 0.196, 0.152, 0.166), (1.352, 0.188, 0.136, 0.154),
         (1.396, 0.170, 0.118, 0.136), (1.434, 0.126, 0.092, 0.108), (1.470, 0.066, 0.060, 0.072)]


def greatcoat(body):
    """A man in a belted coat below the knee, with a flat cap and a beard."""
    add_trunk(body, GREATCOAT, folds(5, 0.055, 0.4, 0.62), hem_shade(0.33, 0.85))
    add_legs(body, 0.62)
    add_arms(body, 1.05)
    add_head(body)
    add_hair(body, True)
    add_flat_cap(body)
    if body.near:
        add_belt(body, GREATCOAT, 1.06)
        add_collar(body, "coat", 0.040, 0.012, 0.8)


def apron(body):
    """A woman in a headscarf, a long dress and an apron."""
    pleats = folds(6, 0.060, 0.9, 0.62)
    add_trunk(body, DRESS, pleats, hem_shade(0.13, 0.75))
    add_legs(body, 0.36)
    add_arms(body, 0.90)
    add_head(body, ears=False)
    add_headwrap(body, "laundry", 0.004, 0.0, 0.82)
    add_apron(body, DRESS, 0.30, 1.27, pleats)
    if body.near:
        add_collar(body, "laundry", 0.010, 0.030, 0.74)


def porter(body):
    """A man in a short jacket and trousers with a basket on his back."""
    add_trunk(body, JACKET, folds(4, 0.03, 0.2, 0.4), hem_shade(0.70, 0.95, 0.7))
    add_legs(body, 0.92, 1.05, 0.34)
    add_arms(body, 1.10)
    add_head(body)
    add_hair(body, False)
    add_knit_hat(body)
    add_basket(body)
    if body.near:
        add_collar(body, "laundry", 0.022, 0.006, 0.6)


def cloak(body):
    """A broad figure in a wide hooded coat."""
    add_trunk(body, CLOAK, folds(5, 0.050, 1.7, 0.75), hem_shade(0.42, 0.95))
    add_legs(body, 0.62, 1.0, 0.36)
    add_arms(body, 1.22)
    add_head(body, ears=False)
    add_headwrap(body, "coat", 0.020, 0.035, 0.7)
    if body.near:
        add_collar(body, "coat", 0.004, 0.044, 0.78)


BUILDS = {"Greatcoat": greatcoat, "Apron": apron, "Porter": porter, "Cloak": cloak}


# --- Animation ------------------------------------------------------------------------

def rotation(x=0.0, y=0.0, z=0.0):
    """Degrees. +x swings a leg forward or lifts a toe, +y turns left, +z tips to the left."""
    return (Matrix.Rotation(math.radians(y), 4, "Y") @ Matrix.Rotation(math.radians(x), 4, "X")
            @ Matrix.Rotation(math.radians(z), 4, "Z"))


def about(parent, pivot, turn):
    """The movement of a bone that turns around its joint and follows its parent."""
    return parent @ Matrix.Translation(pivot) @ turn @ Matrix.Translation(-pivot)


def foot_path(q, gait):
    """Height and depth of the ankle and the pitch of the foot. While the foot stands, the
    point it stands on moves back by one stride per cycle, so it does not slide."""
    stance, stride = gait["stance"], gait["stride"]
    strike, rise = 0.10, 0.36

    def standing(at):
        flat = gait["reach"] + stride * at
        if at < strike:
            pitch, pivot = gait["strike"] * (1 - smooth(0, strike, at)), HEEL_Z
        else:
            pitch, pivot = -gait["push"] * max(0.0, (at - rise) / (stance - rise)) ** 1.6, BALL_Z
        a = math.radians(pitch)
        return (ANKLE.y * math.cos(a) + pivot * math.sin(a),
                flat + pivot + ANKLE.y * math.sin(a) - pivot * math.cos(a), pitch)

    if q < stance:
        return standing(q)
    t = (q - stance) / (1 - stance)
    (y0, z0, pitch0), (y1, z1, pitch1) = standing(stance), standing(0.0)
    speed = stride * (1 - stance) * 0.7
    h = (2 * t**3 - 3 * t**2 + 1, t**3 - 2 * t**2 + t, -2 * t**3 + 3 * t**2, t**3 - t**2)
    z = h[0] * z0 + h[1] * speed + h[2] * z1 + h[3] * speed
    y = y0 + (y1 - y0) * smooth(0, 1, t) + gait["lift"] * math.sin(math.pi * t ** 0.8)
    return y, z, pitch0 + (pitch1 - pitch0) * smooth(0, 0.85, t)


def aim(rest_from, to_from, to_to):
    """The movement of a vertical bone whose ends go to two points."""
    y = (to_from - to_to).normalized()
    x = Vector((1, 0, 0))
    x = (x - y * x.dot(y)).normalized()
    turn = Matrix((x, y, x.cross(y))).transposed().to_4x4()
    return Matrix.Translation(to_from) @ turn @ Matrix.Translation(-rest_from), turn


def soft_max(a, b, k=6.0):
    return 0.5 * (a + b + math.sqrt((a - b) ** 2 + k * k))


def body_pose(p, gait):
    """Movement of every bone from its rest place at phase p, in Godot axes. Phase 0 is the
    moment the left heel lands."""
    wave, turn = 2 * math.pi * p, gait["turn"]
    feet = {key: foot_path((p + shift) % 1.0, gait) for key, shift in (("l", 0.0), ("r", 0.5))}
    moves = {}
    height = -gait["drop"] - gait["bob"] * math.cos(2 * wave - 0.6)
    pelvis_turn = rotation(x=-gait["lean"] * 0.4, y=-turn * math.cos(wave), z=-gait["tilt"] * math.sin(wave))
    shift = Vector((-gait["sway"] * math.sin(wave), height, 0))
    for _ in range(4):
        moves["pelvis"] = about(Matrix.Translation(shift), PELVIS, pelvis_turn)
        for key, side in SIDES.items():
            hip = moves["pelvis"] @ mirrored(HIP, side)
            dy, dz = hip.y - feet[key][0], hip.z - feet[key][1]
            longest = (THIGH + SHIN) * 0.9985
            excess = math.sqrt(dy * dy + dz * dz) - longest
            if excess > 0:
                shift.y -= excess * 1.05
    chest_yaw = turn * 1.7 * math.cos(wave)
    breath = gait.get("breath", 0.0) * math.sin(wave)
    moves["spine"] = about(moves["pelvis"], SPINE, rotation(x=-gait["lean"] * 0.4, y=chest_yaw * 0.5, z=gait["tilt"] * 0.6 * math.sin(wave)))
    moves["chest"] = about(moves["spine"], CHEST, rotation(x=-gait["lean"] * 0.5 + breath, y=chest_yaw * 0.6, z=gait["tilt"] * 0.4 * math.sin(wave)))
    look = gait.get("look", 0.0) * math.sin(wave)
    moves["head"] = about(moves["chest"], NECK, rotation(x=gait["lean"] * 0.7 - gait["nod"], y=-0.6 * turn * math.cos(wave) + look))
    for key, side in SIDES.items():
        leg_wave = wave if key == "l" else wave + math.pi
        ankle_y, ankle_z, pitch = feet[key]
        hip = moves["pelvis"] @ mirrored(HIP, side)
        ankle = Vector((ANKLE.x * side * gait["track"], ankle_y, ankle_z))
        line = ankle - hip
        reach = min(line.length, (THIGH + SHIN) * 0.9995)
        along = (THIGH**2 - SHIN**2 + reach**2) / (2 * reach)
        out = math.sqrt(max(THIGH**2 - along**2, 0.0))
        down = line.normalized()
        ahead = Vector((0.06 * side, 0, -1))
        ahead = (ahead - down * ahead.dot(down)).normalized()
        knee = hip + down * along + ahead * out
        moves[f"thigh_{key}"], _ = aim(mirrored(HIP, side), hip, knee)
        moves[f"shin_{key}"], _ = aim(mirrored(KNEE, side), knee, ankle)
        moves[f"foot_{key}"] = Matrix.Translation(ankle) @ rotation(x=pitch) @ Matrix.Translation(-mirrored(ANKLE, side))
        thigh_angle = math.degrees(math.atan2(hip.z - knee.z, hip.y - knee.y))
        leg_angle = math.degrees(math.atan2(hip.z - ankle.z, hip.y - ankle.y))
        front = (soft_max(soft_max(thigh_angle * 0.8, leg_angle, 3.0), 0.0) - 3.0) * 0.9
        back = -(soft_max(-leg_angle, 0.0) - 3.0) * 0.78
        for part, angle in (("front", front), ("back", back)):
            pivot = mirrored(SKIRT, side)
            moves[f"skirt_{part}_{key}"] = (Matrix.Translation(moves["pelvis"] @ pivot) @ rotation(x=angle, y=-turn * 0.5 * math.cos(wave))
                                            @ Matrix.Translation(-pivot))
        swing = -gait["arm"] * math.cos(leg_wave - 0.15) + gait["arm_rest"]
        bend = gait["elbow"] + gait["arm"] * 0.45 * (1 - math.cos(leg_wave - 0.4))
        moves[f"upper_arm_{key}"] = about(moves["chest"], mirrored(SHOULDER, side), rotation(x=swing, z=1.5 * side))
        moves[f"forearm_{key}"] = about(moves[f"upper_arm_{key}"], mirrored(ELBOW, side), rotation(x=bend))
    return moves


# stride: metres walked in one cycle. reach: where the ankle lands, ahead is negative.
CLIPS = {
    "walk": (30, dict(stride=1.30, reach=-0.30, stance=0.62, strike=20, push=46, lift=0.055, drop=0.030, bob=0.017,
                      sway=0.018, turn=5.0, tilt=2.5, lean=6.0, nod=2.0, arm=23, arm_rest=-1, elbow=10, track=0.75)),
    "stroll": (36, dict(stride=0.90, reach=-0.215, stance=0.64, strike=13, push=33, lift=0.045, drop=0.024, bob=0.011,
                        sway=0.024, turn=3.5, tilt=2.2, lean=6.5, nod=6.0, arm=13, arm_rest=2, elbow=12, track=0.85)),
    "idle": (150, dict(stride=0.0, reach=0.0, stance=1.0, strike=0, push=0, lift=0.0, drop=0.012, bob=0.0,
                       sway=0.014, turn=0.0, tilt=1.2, lean=4.0, nod=4.0, arm=0, arm_rest=3, elbow=16, track=1.0,
                       breath=0.7, look=9.0)),
}


def build_armature():
    data = bpy.data.armatures.new("Skeleton")
    armature = bpy.data.objects.new("Skeleton", data)
    bpy.context.scene.collection.objects.link(armature)
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (parent, head, tail) in BONES.items():
        bone = data.edit_bones.new(name)
        bone.head, bone.tail = common.to_blender(*head), common.to_blender(*tail)
        if parent:
            bone.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    return armature


def animate(armature):
    to_blender = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
    from_blender = to_blender.inverted()
    armature.animation_data_create()
    for clip, (frames, gait) in CLIPS.items():
        action = bpy.data.actions.new(f"{clip}-loop")
        armature.animation_data.action = action
        previous = {}
        for frame in range(frames + 1):
            moves = body_pose((frame / frames) % 1.0, gait)
            moves = {name: to_blender @ move @ from_blender for name, move in moves.items()}
            for name, (parent, _, _) in BONES.items():
                rest = armature.data.bones[name].matrix_local
                bone = armature.pose.bones[name]
                above = moves[parent].inverted() if parent else Matrix.Identity(4)
                place, turn, _ = (rest.inverted() @ above @ moves[name] @ rest).decompose()
                if name in previous:
                    turn.make_compatible(previous[name])
                previous[name] = turn
                bone.location, bone.rotation_quaternion = place, turn
                bone.keyframe_insert("location", frame=frame)
                bone.keyframe_insert("rotation_quaternion", frame=frame)
        track = armature.animation_data.nla_tracks.new()
        track.name = action.name
        track.strips.new(action.name, 0, action)
        armature.animation_data.action = None
    for bone in armature.pose.bones:
        bone.matrix_basis = Matrix.Identity(4)


def build():
    bpy.context.scene.render.fps = FPS
    armature = build_armature()
    for name, dress in BUILDS.items():
        for level in ("near", "far"):
            body = Body(level == "near")
            dress(body)
            body.build(f"{name}_{level}", armature)
    animate(armature)
    common.export("figure.glb", animations=True)


common.run(build)
