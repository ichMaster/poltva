"""The parts of a figure: trunk, limbs, heads, clothes and what people carry. Each part is a row
of cross-sections skinned into one mesh with several material slots and weights for the bones."""

import math

import bpy
from mathutils import Matrix, Vector

import common  # The folder of the scripts is on the path, see figure.py.
from figures.skeleton import BONES, ELBOW, GRIP, HIP, SHOULDER, SIDES, WARE, WRIST, smooth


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

    def __init__(self, near, limit):
        self.near = near
        self.limit = limit
        # Moves the head from its usual place: a bent neck, or the large head of a child.
        self.head_pose = None
        self.vertices, self.faces, self.slots = [], [], []
        self.weights, self.colors, self.places = [], [], []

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
        shade = (shade, shade, shade) if isinstance(shade, (int, float)) else tuple(shade)
        self.colors.append(shade if len(shade) == 4 else (*shade, 1.0))
        self.places.append((p.x * mirror, p.y))
        if self.head_pose is not None:
            p = p.lerp(self.head_pose @ p, smooth(1.40, 1.50, p.y) if abs(p.x) < 0.2 else 0.0)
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
            colors.data[i].color = c
        mesh.color_attributes.active_color_index = 0
        # Where a vertex would be with the usual head, x and y: the shader draws the face there.
        places = mesh.uv_layers.new(name="Place")
        for corner in mesh.loops:
            x, y = self.places[corner.vertex_index]
            places.data[corner.index].uv = (x, 1.0 - y)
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
        print(f"[poltva] {name}: {triangles} triangles, {len(names)} slots")
        assert triangles < self.limit, f"{name} has {triangles} triangles, limit {self.limit}"
        return obj


def trunk_weight(p, angle, r):
    """Weights of the clothes on the trunk, by height; the skirt and its hem split into four
    parts each."""
    knots = [(0.43, "hem"), (0.57, "skirt"), (0.86, "skirt"), (0.97, "pelvis"), (1.12, "spine"), (1.28, "chest"), (1.45, "chest"), (1.51, "head")]
    lower, upper, t = knots[0][1], knots[0][1], 0.0
    for (y0, b0), (y1, b1) in zip(knots, knots[1:]):
        if p.y >= y0:
            lower, upper, t = b0, b1, min((p.y - y0) / (y1 - y0), 1.0)
    result = {}
    for name, w in ((lower, 1.0 - t), (upper, t)):
        if w <= 0.0:
            continue
        if name not in ("skirt", "hem"):
            result[name] = result.get(name, 0.0) + w
            continue
        right = smooth(-0.13, 0.13, p.x)
        front = smooth(0.12, -0.12, p.z)
        for key, side_share in (("r", right), ("l", 1.0 - right)):
            for part, share in (("front", front), ("back", 1.0 - front)):
                bone = f"{name}_{part}_{key}"
                result[bone] = result.get(bone, 0.0) + w * side_share * share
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
    body.loft(picked(rings, body.near), 20 if body.near else 8, "coat", trunk_weight,
              shade or 1.0, shape=folding if body.near else None, start=False)


def scaled(profile, width, depth):
    """The same clothes for a broader or a thinner body; the neck keeps its size."""
    result = []
    for y, half_width, front, back in profile:
        t = smooth(1.47, 1.38, y)
        w, d = 1 + (width - 1) * t, 1 + (depth - 1) * t
        result.append((y, half_width * w, front * d, back * d))
    return result


def add_arms(body, girth=1.0, hand_shade=1.0, slim=1.0, out=0.0):
    """slim makes the shoulders narrower, out moves the arms away from the body."""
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
        rings = [limb_ring((c[0] * (slim if i < 3 else 1.0) + out, *c[1:]), a, r * girth) for i, (c, a, r, _) in enumerate(path)]
        shares = [w for *_, w in path]
        # Bone names carry the side already, so the mirrored loft keeps its weights.
        body.loft(rings, 9 if body.near else 5, "coat", ladder(*shares),
                  lambda p, angle, r: 0.72 + 0.28 * smooth(0.10, 0.19, p.x), mirror=side)
        if body.near:
            add_hand(body, fore, side, hand_shade)
            add_things(body, side)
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


def add_things(body, side):
    """What the hands hold in some clips: bread or goods in the right one, a bowl in the left."""
    if side > 0:
        lumps = lambda t, angle: 1.0 + 0.10 * math.cos(2 * angle + 6 * t)
        loaf = [limb_ring(WARE + Vector((0, y, 0)), (0, 1, 0), r) for y, r in ((-0.075, 0.034), (-0.010, 0.064), (0.065, 0.038))]
        body.loft(loaf, 6, "skin", only("ware"), (0.85, 0.80, 0.66), shape=lumps)
        return
    middle = GRIP + Vector((0.02, 0.0, -0.03))
    bowl = [ring(middle.y + y, r, r, r, middle.z, 2.0) for y, r in ((0.000, 0.034), (0.058, 0.072), (0.030, 0.050))]
    for section in bowl:
        section["c"].x = middle.x
    body.loft(bowl, 8, "wood_dark", only("bowl"), lambda p, angle, r: 0.45 if r == 2 else 1.0)


def add_legs(body, top, girth=1.0, boot_top=0.30, boots=1.0):
    """Trousers from the given height down, and boots."""
    for key, side in SIDES.items():
        thigh, shin, foot = f"thigh_{key}", f"shin_{key}", f"foot_{key}"
        levels = [(0.92, 0.086), (0.76, 0.083), (0.62, 0.074), (0.53, 0.066), (0.49, 0.064),
                  (0.44, 0.064), (0.36, 0.064), (boot_top - 0.03, 0.058)]
        levels = [level for level in levels if level[0] <= top]
        if top < 0.7:
            # Under long clothes nobody sees the knee.
            levels = [level for level in levels if level[0] not in (0.53, 0.44)]
        if not body.near:
            levels = [levels[0], (0.49, 0.064), (0.10, 0.055)]

        def leg_weight(p, angle, r, thigh=thigh, shin=shin):
            t = smooth(0.55, 0.43, p.y)
            return {thigh: 1.0 - t, shin: t}

        rings = [limb_ring((HIP.x, y, 0.004), (0, -1, 0), r * girth) for y, r in levels]
        body.loft(rings, 8 if body.near else 5, "coat", leg_weight, 0.62, mirror=side, start=False, end=not body.near)
        sole = [(0.078, 0.030, 0.030, 0.030), (0.055, 0.045, 0.055, 0.037), (0.0, 0.055, 0.075, 0.041),
                (-0.07, 0.038, 0.052, 0.045), (-0.13, 0.030, 0.038, 0.050), (-0.18, 0.024, 0.026, 0.040),
                (-0.205, 0.020, 0.012, 0.018)]
        if not body.near:
            sole = [sole[0], sole[2], sole[6]]
        turn = math.tan(math.radians(6))
        rings = [limb_ring((HIP.x - z * turn, y * boots, z * boots), (0, 0, -1), h * boots, w * boots, up=Vector((0, 1, 0)), power=2.6)
                 for z, y, h, w in sole]
        body.loft(rings, 8 if body.near else 5, "wood_dark", only(foot),
                  lambda p, angle, r: 0.55 + 0.45 * smooth(0.0, 0.05, p.y), mirror=side, floor=0.0)
        if body.near:
            shaft = [limb_ring((HIP.x, y, z), (0, -1, 0), d * boots, w * boots) for y, z, d, w in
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
# The alpha of a colour below 1 makes a surface shine by itself, see shaders/figure.gdshader.
FLAME_GLOW = 0.0
DISC_GLOW = 0.90


def skull_rings(grow, first, last, z=-0.012, jaw=1.0):
    """jaw below 1 makes the lower part of the face narrower."""
    return [ring(y, w * (1 + (jaw - 1) * smooth(1.60, 1.53, y)) + grow, f + grow, b + grow, z, 2.15)
            for y, w, f, b in SKULL[first:last]]


def add_head(body, ears=True, jaw=1.0, lips=0.0):
    if not body.near:
        body.loft([skull_rings(0.0, i, i + 1, jaw=jaw)[0] for i in (0, 3, 8, 11)], 7, "skin", only("head"))
        return
    segments = 16

    def shade(p, angle, r):
        turn = abs((angle + math.pi) % (2 * math.pi) - math.pi)
        if r == EYES and 0.2 < turn < 0.6:
            return (0.66, 0.60, 0.58)
        if r == MOUTH and turn < 0.3:
            return (0.90, 0.74 - 0.16 * lips, 0.70 - 0.14 * lips)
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

    body.loft(skull_rings(0.0, 0, len(SKULL), jaw=jaw), segments, "skin", weight, shade, start=False, shape=dents)
    nose = [(0, 1.614, -0.108), (0, 1.557, -0.142), (0.020, 1.549, -0.105), (-0.020, 1.549, -0.105), (0, 1.543, -0.110)]
    body.polygon(nose, [(0, 2, 1), (0, 1, 3), (1, 2, 4), (1, 4, 3)], "skin", "head", 0.96)
    if ears:
        for side in (1, -1):
            ear = [(0.070, 1.612, 0.000), (0.092, 1.610, 0.016), (0.086, 1.572, 0.010), (0.070, 1.562, -0.004), (0.070, 1.590, 0.024)]
            body.polygon(ear, [(0, 1, 2, 3), (1, 4, 2), (0, 4, 1), (3, 2, 4)], "skin", "head", 0.85, mirror=side)


def add_hair(body, beard, color=HAIR, length=0.0):
    """Hair at the nape and sides, and a beard, which can reach down to the chest."""
    if beard and length > 0.0:
        tip = [ring(y, w, f, b, z, 2.0) for y, w, f, b, z in
               ((1.500 - length, 0.022, 0.020, 0.014, -0.150), (1.545 - length, 0.046, 0.034, 0.018, -0.138),
                (1.462, 0.060, 0.046, 0.030, -0.100), (1.520, 0.058, 0.030, 0.030, -0.082))]
        body.loft(tip, 9 if body.near else 5, "laundry", only("head"),
                  color, end=False)
    if not body.near:
        return
    segments = 16
    face = 4
    body.loft(skull_rings(0.007, 4, 10), segments, "laundry", only("head"), color,
              skip=lambda r, s: s < face or s >= segments - face, start=False, end=False)
    if beard:
        lower = [ring(y, w, f, b, -0.012, 2.2) for y, w, f, b in
                 ((1.436, 0.040, 0.092, 0.0), (1.462, 0.056, 0.110, 0.0), (1.494, 0.066, 0.113, 0.0),
                  (1.517, 0.070, 0.105, 0.0), (1.545, 0.0735, 0.090, 0.0))]
        body.loft(lower, 8, "laundry", only("head"), color, arc=1.45)
        whiskers = [(0, 1.546, -0.120), (0.036, 1.524, -0.106), (0, 1.530, -0.121), (-0.036, 1.524, -0.106)]
        body.polygon(whiskers, [(0, 1, 2), (0, 2, 3)], "laundry", "head", color)


def add_flat_cap(body, size=1.0):
    """size widens the crown: a cap too large hangs over the ears."""
    wide = 1 + (size - 1) * 1.6
    rings = [ring(1.640 - 0.05 * (size - 1), 0.082 * size, 0.108 * size, 0.112 * size, -0.012),
             ring(1.668, 0.098 * wide, 0.124 * size, 0.122 * wide, -0.012),
             ring(1.694, 0.096 * wide, 0.128 * size, 0.110 * wide, -0.010),
             ring(1.712 + 0.02 * (size - 1), 0.066 * size, 0.092 * size, 0.070 * size, -0.006)]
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


def add_mason_cap(body):
    """The flat cap of the Masons with a disc that shines."""
    add_flat_cap(body, 1.03)
    if body.near:
        disc = [limb_ring((0, 1.674, z), (0, 0, -1), r, up=Vector((0, 1, 0))) for z, r in ((-0.120, 0.030), (-0.150, 0.028))]
        body.loft(disc, 8, "laundry", only("head"), (1.0, 0.96, 0.82, DISC_GLOW), start=False)


def add_moustache(body, color):
    if body.near:
        half = [(0, 1.547, -0.122), (0.030, 1.540, -0.118), (0.062, 1.512, -0.092), (0.030, 1.522, -0.114), (0, 1.533, -0.122)]
        for side in (1, -1):
            body.polygon(half, [(0, 1, 3, 4), (1, 2, 3)], "laundry", "head", color, mirror=side)


def add_plait(body):
    """Hair under the hood and a plait over the left shoulder."""
    if not body.near:
        return
    segments, face = 16, 3
    body.loft(skull_rings(0.006, 4, 11), segments, "wood_dark", only("head"), start=False, end=False,
              skip=lambda r, s: r < 4 and (s < face or s >= segments - face))
    path = [((-0.066, 1.500, -0.085), 0.020), ((-0.088, 1.440, -0.128), 0.024), ((-0.094, 1.370, -0.156), 0.026),
            ((-0.092, 1.300, -0.172), 0.024), ((-0.088, 1.235, -0.176), 0.020), ((-0.086, 1.175, -0.176), 0.010)]
    bulge = lambda t, angle: 1.0 + 0.10 * math.cos(2 * angle)
    body.loft([limb_ring(c, (0, -1, 0), r) for c, r in path], 6, "wood_dark", ladder({"head": 0.7, "chest": 0.3}, {"chest": 1.0}),
              shape=bulge)


def add_rain_hat(body):
    """A rain hat of oilcloth: a round crown and a wide brim, longest over the neck."""
    crown = [ring(1.655, 0.090, 0.112, 0.118, -0.012), ring(1.722, 0.084, 0.104, 0.110, -0.010), ring(1.768, 0.046, 0.058, 0.062, -0.006)]
    body.loft(crown, 14 if body.near else 6, "coat", only("head"), 0.62, start=False)
    brim = [ring(1.606, 0.215, 0.200, 0.280, -0.012), ring(1.645, 0.140, 0.150, 0.184, -0.012), ring(1.676, 0.086, 0.106, 0.112, -0.012)]
    under = [brim[2], ring(1.641, 0.139, 0.149, 0.183, -0.012), ring(1.603, 0.215, 0.200, 0.280, -0.012)]
    for section in brim + under:
        # Higher in front, lower at the neck.
        section["u"] = Vector((0, 0.20, -1))
    body.loft(brim, 16 if body.near else 8, "coat", only("head"), 0.60, start=False, end=False)
    body.loft(under, 16 if body.near else 8, "coat", only("head"), 0.32, start=False, end=False)


def add_headwrap(body, slot, grow, point, shade, tail=False):
    """A headscarf or a hood: a shell around the head that leaves the face open. tail adds the
    corner of a scarf at the nape."""
    if tail:
        corner = [(-0.085, 1.500, 0.085), (0.085, 1.500, 0.085), (0.0, 1.330, 0.150), (0.0, 1.500, 0.120)]
        body.polygon(corner, [(0, 2, 3), (3, 2, 1), (0, 1, 2)], slot, "head", shade)
    segments = 16 if body.near else 7
    sections = [(1.440, 0.074, 0.074, 0.088), (1.474, 0.070, 0.097, 0.090), (1.512, 0.076, 0.106, 0.098),
                (1.560, 0.084, 0.105, 0.110), (1.604, 0.087, 0.102, 0.118), (1.634, 0.086, 0.109, 0.116),
                (1.676, 0.076, 0.094, 0.104), (1.708, 0.044, 0.056, 0.064)]
    rings = [ring(y + (grow * 0.6 if y > 1.6 else 0), w + grow, f + grow * 0.8, b + grow + point * smooth(1.5, 1.68, y), -0.010)
             for y, w, f, b in sections]
    face = 2
    body.loft(picked(rings, body.near), segments, slot, only("head"), shade, start=False,
              skip=(lambda r, s: 1 <= r <= 4 and (s < face or s >= segments - face)) if body.near else None)
    if body.near:
        add_rim(body, rings[1:6], face, segments, slot, shade)


def add_rim(body, rings, face, segments, slot, shade):
    """Closes the gap between the edge of a scarf or a hood and the face."""
    def at(section, s, scale):
        angle, e = 2 * math.pi * s / segments, 2.0 / section["power"]
        c, n = math.cos(angle), math.sin(angle)
        return (section["c"] + section["u"] * (math.copysign(abs(c) ** e, c) * section["front"] * scale)
                + section["a"].cross(section["u"]) * (math.copysign(abs(n) ** e, n) * section["side"] * scale))

    edge = [(section, face) for section in rings] + [(rings[-1], s) for s in range(face - 1, -face, -1)]
    edge += [(section, -face) for section in reversed(rings)]
    points = [at(section, s, scale) for section, s in edge for scale in (1.0, 0.68)]
    faces = [(2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1) for i in range(len(edge) - 1)]
    dark = [c * 0.6 for c in shade] if isinstance(shade, tuple) else shade * 0.6
    body.polygon(points, faces, slot, "head", tuple(dark) if isinstance(dark, list) else dark)


def add_collar(body, slot, height, spread, shade):
    """A turned-up collar, a scarf or a shawl around the neck."""
    rings = [ring(1.430, 0.112 + spread, 0.098 + spread * 0.7, 0.100 + spread * 0.6),
             ring(1.462, 0.092 + spread * 0.5, 0.088 + spread * 0.4, 0.090 + spread * 0.3),
             ring(1.462 + height, 0.080, 0.076, 0.086), ring(1.455 + height, 0.064, 0.060, 0.070)]

    def weight(p, angle, r):
        t = 0.35 * smooth(1.44, 1.52, p.y)
        return {"chest": 1.0 - t, "head": t}

    body.loft(rings, 14, slot, weight, shade, start=False, end=False)


def shoulder_weight(p, angle, r):
    """What lies over the shoulders moves with the chest, and a part of it with the arms."""
    t = 0.55 * smooth(0.13, 0.25, abs(p.x)) * smooth(1.44, 1.33, p.y)
    return {"chest": 1.0 - t, "upper_arm_r" if p.x > 0 else "upper_arm_l": t}


def add_shawl(body, color):
    """A big shawl over the shoulders: its corner hangs down the back, its ends cross in front."""
    sections = [(1.040, 0.292, 0.170, 0.205), (1.160, 0.298, 0.186, 0.200), (1.270, 0.284, 0.184, 0.192),
                (1.350, 0.258, 0.170, 0.186), (1.412, 0.212, 0.138, 0.162), (1.450, 0.130, 0.100, 0.122), (1.480, 0.074, 0.078, 0.086)]

    def corner(p, angle, r):
        return tuple(c * (0.55 if r == len(sections) - 1 else 0.86 if r == 0 else 1.0) for c in color)

    rings = [ring(*section) for section in sections]
    segments = 20 if body.near else 8
    base = len(body.vertices)
    body.loft(picked(rings, body.near), segments, "laundry", shoulder_weight, corner, start=False, end=False)
    # The lowest row is not level: low at the back, high over the arms.
    for i in range(segments):
        angle = 2 * math.pi * i / segments
        x, y, z = body.vertices[base + i]
        body.vertices[base + i] = (x, y - 0.20 * max(0.0, -math.cos(angle)) ** 3 - 0.05 * max(0.0, math.cos(angle)) ** 4, z)


def add_cape(body):
    """A short cape over the shoulders of a coat."""
    sections = [(1.150, 0.352, 0.222, 0.232), (1.250, 0.340, 0.214, 0.226), (1.345, 0.306, 0.190, 0.204),
                (1.408, 0.236, 0.146, 0.166), (1.455, 0.114, 0.092, 0.108)]
    body.loft(picked([ring(*section) for section in sections], body.near), 18 if body.near else 8, "coat", shoulder_weight,
              hem_shade(1.15, 1.30, 0.6), start=False, end=False)


def box(body, center, size, slot, bone, color, turn=None):
    """A box; turn is a matrix around its centre."""
    x, y, z = (s / 2 for s in size)
    points = [Vector((sx * x, sy * y, sz * z)) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
    points = [Vector(center) + (turn @ p if turn else p) for p in points]
    body.polygon(points, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], slot, bone, color)


def add_ledger(body):
    """A thick book in the left hand, with its back down along the leg."""
    tilt = Matrix.Rotation(math.radians(-8), 4, "X")
    box(body, (-0.262, 0.800, -0.020), (0.052, 0.250, 0.330), "wood_dark", "forearm_l", (1.0, 0.72, 0.55), tilt)
    if body.near:
        box(body, (-0.262, 0.806, -0.026), (0.036, 0.250, 0.330), "laundry", "forearm_l", (0.95, 0.88, 0.70), tilt)


def add_maps(body):
    """A bag on the back whose strap goes over the right shoulder, with rolled maps that stick
    out over the left one."""
    along = Vector((-0.42, 1.0, 0.10)).normalized()
    turn = Vector((0, 1, 0)).rotation_difference(along).to_matrix().to_4x4()
    box(body, (0.030, 1.060, 0.215), (0.235, 0.330, 0.105), "wood_dark", "chest", 1.0, turn)
    rolls = ((-0.035, 0.018, 0.60, 0.030, 0.98), (0.030, -0.014, 0.66, 0.026, 0.86), (0.075, 0.022, 0.52, 0.028, 0.92))
    for x, z, length, radius, shade in rolls if body.near else rolls[:2]:
        start = Vector((0.030, 1.060, 0.220)) + turn @ Vector((x, 0.10, z))
        ends = [limb_ring(start + along * d, along, r) for d, r in ((0.0, radius), (length - 0.10, radius), (length - 0.10, radius * 0.6))]
        body.loft(ends, 7 if body.near else 4, "laundry", only("chest"), lambda p, angle, r, shade=shade: (shade, shade * 0.92, shade * 0.74),
                  start=False)
    if body.near:
        strap = [((0.150, 0.930, 0.140), 0.02), ((0.192, 1.050, 0.020), 0.02), ((0.130, 1.120, -0.128), 0.02), ((0.020, 1.240, -0.152), 0.02),
                 ((-0.080, 1.360, -0.120), 0.02), ((-0.120, 1.425, -0.010), 0.02), ((-0.105, 1.370, 0.135), 0.02), ((-0.060, 1.250, 0.175), 0.02)]
        points, faces = [], []
        for (x, y, z), w in strap:
            points += [(x - 0.4 * w, y + w, z), (x + 0.4 * w, y - w, z)]
        for i in range(len(strap) - 1):
            faces.append((2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1))
        body.polygon(points, faces, "wood_dark", "chest", 0.9)


def add_leather_apron(body):
    """The apron of the Masons from the chest to the knees."""
    color = (0.98, 0.72, 0.46)
    skirt = [ring(y, w, f, 0.0) for y, w, f in ((0.430, 0.200, 0.190), (0.520, 0.200, 0.186), (0.720, 0.202, 0.178), (0.900, 0.198, 0.172), (1.040, 0.188, 0.166))]
    bib = [ring(y, w, f, 0.0) for y, w, f in ((1.040, 0.190, 0.166), (1.180, 0.200, 0.168), (1.330, 0.200, 0.158))]
    body.loft(picked(skirt, body.near), 8 if body.near else 4, "laundry", trunk_weight, color, arc=1.05)
    if body.near:
        body.loft(bib, 6, "laundry", trunk_weight, color, arc=0.72)


def add_hammer(body):
    """A mason's hammer that hangs at the belt behind the right hip."""
    handle = [limb_ring((0.205, y, 0.085), (0, -1, 0), 0.015) for y in (1.06, 0.62)]
    body.loft(handle, 6 if body.near else 3, "laundry", only("pelvis"), (0.72, 0.52, 0.34))
    box(body, (0.205, 1.085, 0.085), (0.075, 0.075, 0.20), "wood_dark", "pelvis", (1.0, 1.0, 1.0))


def add_lantern(body):
    """An iron lantern with a flame behind glass, which hangs from the left hand."""
    x, z = GRIP.x, GRIP.z

    def level(y, r):
        section = ring(y, r, r, r, z, 2.0)
        section["c"].x = x
        return section

    sides, hangs = (8, only("lantern")) if body.near else (4, only("lantern"))
    top = GRIP.y - 0.085
    body.loft([level(top, 0.070), level(top + 0.030, 0.052), level(top + 0.062, 0.018)], sides, "wood_dark", hangs)
    body.loft([level(top - 0.180, 0.070), level(top - 0.155, 0.070)], sides, "wood_dark", hangs)
    body.loft([level(top - 0.155, 0.050), level(top - 0.080, 0.056), level(top, 0.050)], sides, "laundry", hangs, (1.0, 0.80, 0.46, FLAME_GLOW),
              start=False, end=False)
    if body.near:
        for turn in range(4):
            a = math.pi * (0.25 + 0.5 * turn)
            px, pz = x + 0.064 * math.cos(a), z + 0.064 * math.sin(a)
            body.loft([limb_ring((px, top - 0.16, pz), (0, 1, 0), 0.005), limb_ring((px, top + 0.004, pz), (0, 1, 0), 0.005)], 3, "wood_dark", hangs, start=False, end=False)
        handle = [(x + 0.045 * math.cos(a), top + 0.045 + 0.050 * math.sin(a), z) for a in (math.pi * i / 6 for i in range(7))]
        body.loft([limb_ring(c, (-math.sin(math.pi * i / 6), math.cos(math.pi * i / 6), 0), 0.005) for i, c in enumerate(handle)], 3, "wood_dark", hangs, start=False, end=False)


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
    # As many rows as the dress has, at the same heights: so both bend alike when she sits.
    skirt = [hem] + [y for y, *_ in profile if hem + 0.05 < y < 0.98] + [1.03]
    hem_t = [(y - profile[0][0]) / (profile[-1][0] - profile[0][0]) for y in skirt]

    def pleats(t, angle):
        return folding(hem_t[round(t * (len(skirt) - 1))], angle)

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


