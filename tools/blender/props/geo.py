"""Collects geometry in Godot axes and turns it into mesh objects with few material slots."""

import math

import bpy

import common

WHITE = (1.0, 1.0, 1.0)

# Colours here are chosen by eye, while the materials multiply by them as linear light, which makes
# them paler. The exponent brings them back; coats stay lighter because their material is dark.
DEPTH_OF_COLOUR = {"paint": 1.7, "skin": 1.5, "raincoat": 1.15}


def tint(rng, base, spread=0.08):
    """A colour near base: one shift of brightness and a small one per channel."""
    k = 1.0 + rng.uniform(-spread, spread)
    return tuple(min(1.0, max(0.02, c * k * (1.0 + rng.uniform(-spread, spread) * 0.35))) for c in base)


def shade(colour, k):
    return tuple(min(1.0, c * k) for c in colour)


def mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def lerp(a, b, t):
    return a + (b - a) * t


def smoothstep(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def add(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def mul(a, k):
    return (a[0] * k, a[1] * k, a[2] * k)


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def norm(a):
    n = math.sqrt(dot(a, a)) or 1.0
    return (a[0] / n, a[1] / n, a[2] / n)


class Batch:
    """All geometry of the model, grouped by object name and then by material."""

    def __init__(self):
        self._objects = {}
        self._origins = {}

    def part(self, object_name, material_name):
        parts = self._objects.setdefault(object_name, {})
        return parts.setdefault(material_name, Part())

    def set_origin(self, object_name, origin):
        """Vertices stay where they are in the hall; the object's own origin moves."""
        self._origins[object_name] = origin

    def triangles(self):
        return {name: sum(len(f) - 2 for p in parts.values() for f in p.faces)
                for name, parts in self._objects.items()}

    def build(self):
        for name in sorted(self._objects):
            vertices, faces, colours, smooth, slots, materials = [], [], [], [], [], []
            origin = self._origins.get(name, (0.0, 0.0, 0.0))
            for material_name in sorted(self._objects[name]):
                part = self._objects[name][material_name]
                if not part.faces:
                    continue
                start = len(vertices)
                vertices += [common.to_blender(*sub(v, origin)) for v in part.vertices]
                faces += [tuple(i + start for i in f) for f in part.faces]
                k = DEPTH_OF_COLOUR.get(material_name, 1.35)
                colours += [tuple(c ** k for c in rgb) for rgb in part.colours]
                smooth += part.smooth
                slots += [len(materials)] * len(part.faces)
                materials.append(material_name)
            mesh = bpy.data.meshes.new(name)
            mesh.from_pydata(vertices, [], faces)
            for material_name in materials:
                mesh.materials.append(common.material(material_name))
            mesh.polygons.foreach_set("material_index", slots)
            mesh.polygons.foreach_set("use_smooth", smooth)
            attribute = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
            attribute.data.foreach_set("color", [c for rgb in colours for c in (*rgb, 1.0)])
            mesh.color_attributes.active_color = attribute
            mesh.update()
            obj = bpy.data.objects.new(name, mesh)
            obj.location = common.to_blender(*origin)
            bpy.context.scene.collection.objects.link(obj)


class Part:
    """Geometry of one material in one object."""

    def __init__(self):
        self.vertices = []
        self.faces = []
        self.colours = []
        self.smooth = []

    def add(self, vertices, faces, colour=WHITE, smooth=False):
        start = len(self.vertices)
        self.vertices += vertices
        self.faces += [tuple(i + start for i in f) for f in faces]
        if isinstance(colour, list):
            assert len(colour) == len(vertices), "one colour per vertex"
            self.colours += colour
        else:
            self.colours += [colour] * len(vertices)
        self.smooth += [smooth] * len(faces)


class Frame:
    """A local frame: x to the right, y up, z toward the viewer, turned by yaw around y."""

    def __init__(self, origin, yaw=0.0):
        self.origin = origin
        self.yaw = yaw
        c, s = math.cos(yaw), math.sin(yaw)
        self.x, self.y, self.z = (c, 0.0, -s), (0.0, 1.0, 0.0), (s, 0.0, c)

    def __call__(self, x, y, z):
        o, a, c = self.origin, self.x, self.z
        return (o[0] + a[0] * x + c[0] * z, o[1] + y, o[2] + a[2] * x + c[2] * z)

    def moved(self, x, y, z, yaw=0.0):
        return Frame(self(x, y, z), self.yaw + yaw)


def _outward(vertices, faces, center):
    """Turns every face of a convex body so that it looks away from the centre."""
    result = []
    for f in faces:
        a, b, c = vertices[f[0]], vertices[f[1]], vertices[f[2]]
        n = cross(sub(b, a), sub(c, a))
        result.append(f if dot(n, sub(a, center)) >= 0 else tuple(reversed(f)))
    return result


def _chamfer_topology():
    signs = [(sx, sy, sz) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
    index = {(s, axis): i * 3 + axis for i, s in enumerate(signs) for axis in range(3)}
    faces = [tuple(index[(s, axis)] for axis in range(3)) for s in signs]
    for axis in range(3):
        u, w = (axis + 1) % 3, (axis + 2) % 3
        for side in (-1, 1):
            quad = []
            for su, sw in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                s = [0, 0, 0]
                s[axis], s[u], s[w] = side, su, sw
                quad.append(index[(tuple(s), axis)])
            faces.append(tuple(quad))
        for su in (-1, 1):
            for sw in (-1, 1):
                a, b = [0, 0, 0], [0, 0, 0]
                a[axis], a[u], a[w] = -1, su, sw
                b[axis], b[u], b[w] = 1, su, sw
                a, b = tuple(a), tuple(b)
                faces.append((index[(a, u)], index[(b, u)], index[(b, w)], index[(a, w)]))
    return signs, faces


_SIGNS, _CHAMFERED = _chamfer_topology()
_PLAIN = {"-x": (0, 1, 3, 2), "+x": (4, 6, 7, 5), "-y": (0, 4, 5, 1), "+y": (2, 3, 7, 6), "-z": (0, 2, 6, 4), "+z": (1, 5, 7, 3)}


def _body(part, center, axes, half, colour, chamfer, hide=()):
    if chamfer > 0:
        c = min(chamfer, 0.45 * min(half) * 2)
        local, faces = [], _CHAMFERED
        for s in _SIGNS:
            for axis in range(3):
                local.append([s[k] * (half[k] - (0.0 if k == axis else c)) for k in range(3)])
    else:
        local, faces = [[s[k] * half[k] for k in range(3)] for s in _SIGNS], [f for k, f in _PLAIN.items() if k not in hide]
    v = [add(center, add(add(mul(axes[0], p[0]), mul(axes[1], p[1])), mul(axes[2], p[2]))) for p in local]
    part.add(v, _outward(v, faces, center), colour)


def box(part, frame, center, size, colour=WHITE, chamfer=0.0, yaw=0.0, roll=0.0, hide=()):
    """A box in a local frame. roll tilts it around the frame's own z axis. hide names the faces of
    a plain box that nobody can see, such as "-y" for one that stands on something."""
    f = Frame(frame(*center), frame.yaw + yaw)
    x, y = f.x, f.y
    if roll:
        c, s = math.cos(roll), math.sin(roll)
        x, y = add(mul(f.x, c), mul(f.y, s)), add(mul(f.y, c), mul(f.x, -s))
    _body(part, f.origin, (x, y, f.z), tuple(k / 2 for k in size), colour, chamfer, hide)


def beam(part, a, b, width, height, colour=WHITE, chamfer=0.0, up=(0.0, 1.0, 0.0), ends=True):
    """A bar of rectangular section between two points of the hall. Without ends when both are
    buried in something else."""
    along = norm(sub(b, a))
    if abs(dot(along, up)) > 0.98:
        up = (1.0, 0.0, 0.0)
    side = norm(cross(along, up))
    top = cross(side, along)
    length = math.sqrt(dot(sub(b, a), sub(b, a)))
    _body(part, mul(add(a, b), 0.5), (side, top, along), (width / 2, height / 2, length / 2), colour, chamfer,
          () if ends else ("-z", "+z"))


def tube(part, points, radius, sides=6, colour=WHITE, caps=True, smooth=True):
    """A round bar along a path. radius is a number or one number per point, colour one or one per vertex."""
    radii = radius if isinstance(radius, list) else [radius] * len(points)
    vertices, faces = [], []
    n = None
    for i, p in enumerate(points):
        t = norm(sub(points[min(i + 1, len(points) - 1)], points[max(i - 1, 0)]))
        if n is None:
            n = norm(cross(t, (0.0, 1.0, 0.0) if abs(t[1]) < 0.9 else (1.0, 0.0, 0.0)))
        n = norm(sub(n, mul(t, dot(n, t))))
        b = cross(t, n)
        for j in range(sides):
            a = 2 * math.pi * j / sides
            vertices.append(add(p, add(mul(n, radii[i] * math.cos(a)), mul(b, radii[i] * math.sin(a)))))
    for i in range(len(points) - 1):
        for j in range(sides):
            k = (j + 1) % sides
            faces.append((i * sides + j, i * sides + k, (i + 1) * sides + k, (i + 1) * sides + j))
    part.add(vertices, faces, colour, smooth)
    if caps:
        last = (len(points) - 1) * sides
        first, end = (colour[:sides], colour[last:]) if isinstance(colour, list) else (colour, colour)
        part.add(vertices[:sides], [tuple(reversed(range(sides)))], first)
        part.add(vertices[last:], [tuple(range(sides))], end)


def lathe(part, frame, profile, sides=12, colour=WHITE, smooth=True, squash=(1.0, 1.0), wobble=None):
    """A body of rotation around the frame's y axis. profile lists (radius, y) from the outer
    bottom upward; it may continue down the inside of a vessel. colour may be a function of (i, j)."""
    vertices, faces, colours = [], [], []
    for i, (r, y) in enumerate(profile):
        for j in range(sides):
            a = 2 * math.pi * j / sides
            k = wobble(i, j) if wobble else 1.0
            vertices.append(frame(r * k * math.cos(a) * squash[0], y, r * k * math.sin(a) * squash[1]))
            colours.append(colour(i, j) if callable(colour) else colour)
    for i in range(len(profile) - 1):
        for j in range(sides):
            k = (j + 1) % sides
            a, b, c, d = i * sides + j, (i + 1) * sides + j, (i + 1) * sides + k, i * sides + k
            if profile[i][0] < 1e-6:
                faces.append((a, b, c))
            elif profile[i + 1][0] < 1e-6:
                faces.append((a, b, d))
            else:
                faces.append((a, b, c, d))
    part.add(vertices, faces, colours, smooth)


def disc(part, frame, radius, y=0.0, sides=12, colour=WHITE):
    v = [frame(radius * math.cos(2 * math.pi * j / sides), y, radius * math.sin(2 * math.pi * j / sides))
         for j in range(sides)]
    part.add(v, [tuple(reversed(range(sides)))], colour)


def grid(part, surface, us, vs, smooth=True):
    """A sheet. surface(u, v) returns a point and a colour."""
    vertices, colours = [], []
    for v in vs:
        for u in us:
            p, c = surface(u, v)
            vertices.append(p)
            colours.append(c)
    w = len(us)
    faces = [(r * w + c, (r + 1) * w + c, (r + 1) * w + c + 1, r * w + c + 1)
             for r in range(len(vs) - 1) for c in range(w - 1)]
    part.add(vertices, faces, colours, smooth)


def spread(a, b, n):
    """n steps between a and b, both ends included."""
    return [a + (b - a) * i / n for i in range(n + 1)]


def rope(part, a, b, sag=0.05, radius=0.008, steps=6, sides=4, colour=WHITE):
    """A slack rope between two points. Returns a function that gives its point at t in 0..1."""
    def at(t):
        return (lerp(a[0], b[0], t), lerp(a[1], b[1], t) - sag * 4 * t * (1 - t), lerp(a[2], b[2], t))
    tube(part, [at(t) for t in spread(0.0, 1.0, steps)], radius, sides, colour, caps=False)
    return at


def lashing(part, a, b, radius, colour, turns=0.05):
    """A few turns of rope around a pole that runs from a to b, seen as one short sleeve."""
    mid = mul(add(a, b), 0.5)
    d = mul(norm(sub(b, a)), turns / 2)
    tube(part, [sub(mid, d), add(mid, d)], radius, 6, colour, caps=False)
