"""Shapes that the sluice needs beside those of props/geo.py: long timbers, turned iron, gears,
bolts, sandbags and lumps of clay. All of them add to a geo.Part."""

import math

import bpy
from mathutils import Vector, noise

import common
from props.geo import WHITE, add, box, cross, dot, lerp, mix, mul, norm, shade, sub, tint, tube

X, Y, Z = (1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (0.0, 0.0, 1.0)

# Tints. The materials bring the colour itself, so these stay near white.
OAK = (0.95, 0.88, 0.78)
SLIME = (0.44, 0.52, 0.30)
WET = (0.55, 0.55, 0.50)
RUSTY = (0.76, 0.68, 0.60)
CAST = (0.80, 0.78, 0.76)


def rough(p, scale, seed=0.0):
    """Smooth noise between about -1 and 1."""
    return noise.noise(Vector((p[0] * scale + seed + 3.7, p[1] * scale + 11.9, p[2] * scale - seed + 5.3)))


def in_water(colour, y, line=0.05, height=0.9):
    """Things in the channel are green and dark up to a little above the working level."""
    k = min(1.0, max(0.0, (y - line) / height + 0.25))
    return mix(tuple(a * b for a, b in zip(SLIME, colour)), colour, k)


def basis(axis, up=Y):
    """Two directions across an axis, so that u x v = axis."""
    axis = norm(axis)
    if abs(dot(axis, up)) > 0.98:
        up = Z
    u = norm(cross(up, axis))
    return u, cross(axis, u), axis


def ring_faces(first, second, count):
    """Quads between two rings of the same number of vertices, looking outward if both run
    counter-clockwise around the way from the first to the second."""
    return [(first + j, first + (j + 1) % count, second + (j + 1) % count, second + j) for j in range(count)]


def timber(part, a, b, width, height, colour, up=Y, chamfer=0.008, cuts=1, bend=None):
    """A squared timber from a to b with broken edges. Its width lies across `up`. colour is a
    colour or a function of a point. With cuts it is divided, so that the colour can change along
    it and `bend`, a function of t from 0 to 1, can shift its middle line."""
    u, v, _ = basis(sub(b, a), up)
    c, x, y = min(chamfer, width * 0.3, height * 0.3), width / 2, height / 2
    outline = [(x - c, -y), (x, -y + c), (x, y - c), (x - c, y), (-x + c, y), (-x, y - c), (-x, -y + c), (-x + c, -y)]
    vertices, faces, colours = [], [], []
    for i in range(cuts + 1):
        t = i / cuts
        middle = tuple(lerp(p, q, t) for p, q in zip(a, b))
        if bend:
            middle = add(middle, bend(t))
        for p, q in outline:
            point = add(middle, add(mul(u, p), mul(v, q)))
            vertices.append(point)
            colours.append(colour(point) if callable(colour) else colour)
        if i:
            faces += ring_faces(8 * (i - 1), 8 * i, 8)
    faces += [tuple(reversed(range(8))), tuple(range(8 * cuts, 8 * cuts + 8))]
    part.add(vertices, faces, colours)


def turned(part, centre, axis, profile, sides=12, colour=WHITE):
    """Turned or cast iron. profile lists (radius, place along the axis) from the back to the front
    of the outside. The edges between its steps stay sharp."""
    u, v, w = basis(axis)
    for (r0, h0), (r1, h1) in zip(profile, profile[1:]):
        vertices = []
        for r, h in ((r0, h0), (r1, h1)):
            for j in range(sides):
                turn = 2 * math.pi * j / sides
                across = add(mul(u, r * math.cos(turn)), mul(v, r * math.sin(turn)))
                vertices.append(add(centre, add(across, mul(w, h))))
        if r0 < 1e-6:
            faces = [(0, sides + (j + 1) % sides, sides + j) for j in range(sides)]
        elif r1 < 1e-6:
            faces = [(j, (j + 1) % sides, sides) for j in range(sides)]
        else:
            faces = ring_faces(0, sides, sides)
        part.add(vertices, faces, colour, bool(abs(h1 - h0) > 0.3 * abs(r1 - r0)))


def bolt(part, place, axis, radius=0.016, height=0.012, colour=CAST, sides=6):
    """The head of a bolt on a surface that looks along the axis."""
    turned(part, place, axis, [(radius, 0.0), (radius * 0.92, height), (0.0, height * 1.05)], sides, colour)


def rivet(part, place, axis, radius=0.014, colour=CAST, height=None):
    """The head of a rivet or of a forged nail: a flat pyramid of five faces, for the many that nobody
    sees from near."""
    u, v, w = basis(axis)
    ring = [add(place, add(mul(u, radius * math.cos(k * math.tau / 5)), mul(v, radius * math.sin(k * math.tau / 5)))) for k in range(5)]
    part.add(ring + [add(place, mul(w, height or radius * 0.7))], [(k, (k + 1) % 5, 5) for k in range(5)], colour)


def corner_stone(part, low, high, colour, towards, bevel=0.012):
    """A dressed stone at the upright corner of a pier: only its two faces outside with broken edges,
    because the others are in the pier. towards says on which side the corner is, along x and z."""
    (sx, sz), (y0, y1) = towards, (low[1], high[1])
    outer_x, inner_x = (high[0], low[0]) if sx > 0 else (low[0], high[0])
    outer_z, inner_z = (high[2], low[2]) if sz > 0 else (low[2], high[2])
    c = bevel
    outside = [(inner_x + sx * c, outer_z), (outer_x - sx * c, outer_z), (outer_x, outer_z - sz * c), (outer_x, inner_z + sz * c)]
    inside = [(inner_x + sx * c, outer_z - sz * c), (outer_x - sx * c, outer_z - sz * c), (outer_x - sx * c, outer_z - sz * c), (outer_x - sx * c, inner_z + sz * c)]
    vertices = [(x, y, z) for y, way in ((y0, inside), (y0 + c, outside), (y1 - c, outside), (y1, inside)) for x, z in way]
    # The two ends go back to the bricks.
    vertices += [(inner_x, y, outer_z - sz * c) for y in (y0 + c, y1 - c)] + [(outer_x - sx * c, y, inner_z) for y in (y0 + c, y1 - c)]
    faces = [(4 * r + k, 4 * r + k + 1, 4 * r + k + 5, 4 * r + k + 4) for r in range(3) for k in range(3) if not (k == 1 and r != 1)]
    faces += [(1, 6, 5), (9, 10, 13), (16, 4, 8, 17), (7, 18, 19, 11)]
    part.add(vertices, faces if sx * sz > 0 else [tuple(reversed(q)) for q in faces], colour)


def gear(part, teeth, pitch_radius, width, colour, spokes=0, turn=0.0, centre=(0.0, 0.0, 0.0)):
    """A cast wheel with teeth, on an axle along x. The angle runs from +z toward +y, and a tooth
    points in the direction `turn`."""
    module = 2 * pitch_radius / teeth
    tip, root = pitch_radius + module * 0.9, pitch_radius - module * 1.1
    pitch = 2 * math.pi / teeth
    rim = root - max(0.022, module) if spokes else 0.0

    def at(radius, angle, x):
        return add(centre, (x, radius * math.sin(angle), radius * math.cos(angle)))

    outline = []
    for i in range(teeth):
        a = turn + i * pitch
        outline += [(root, a - 0.30 * pitch), (tip, a - 0.15 * pitch), (tip, a + 0.15 * pitch), (root, a + 0.30 * pitch)]
    count = len(outline)
    half = width / 2
    dark, tips = shade(colour, 0.7), shade(colour, 1.15)
    # Around the axle from +z to +y as seen from -x, so the outside needs the rings turned.
    left = [at(r, a, -half) for r, a in outline]
    right = [at(r, a, half) for r, a in outline]
    tones = [dark if r < pitch_radius else tips for r, _ in outline]
    part.add(right + left, ring_faces(0, count, count), tones * 2)
    if not spokes:
        part.add(left, [tuple(range(count))], tones)
        part.add(right, [tuple(reversed(range(count)))], tones)
    else:
        # The rim has one corner for every tooth.
        near, far = ([at(rim, turn + i * pitch, x) for i in range(teeth)] for x in (-half, half))
        faces = []
        for i in range(teeth):
            k, o = (i + 1) % teeth, teeth + 4 * i
            faces += [(i, o + 3, o + 2, o + 1, o), (i, k, teeth + 4 * k, o + 3)]
        part.add(near + left, [tuple(reversed(f)) for f in faces], [dark] * teeth + tones)
        part.add(far + right, faces, [dark] * teeth + tones)
        part.add(near + far, ring_faces(0, teeth, teeth), dark)
        for i in range(spokes):
            a = turn + 2 * math.pi * (i + 0.5) / spokes
            timber(part, at(0.05, a, 0.0), at(rim + 0.01, a, 0.0), 0.05, width * 0.45, shade(colour, 0.85), up=X, chamfer=0.006)
    hub = pitch_radius * (0.24 if spokes else 0.42)
    for side in (-1, 1):
        turned(part, centre, (side, 0.0, 0.0), [(hub, 0.0), (hub, half + 0.025), (0.0, half + 0.03)], 12, colour)


def mitre(part, apex, shaft, other, radius, teeth, colour, gap=False, face=0.36):
    """One of two equal cone wheels that lead a turn round a right angle. The middle lines of the two
    shafts meet at the apex. `shaft` points from there along the shaft of this wheel and `other` along
    that of its partner, both of length 1. A tooth points at the partner, or with `gap` a gap does.
    `face` is the length of the teeth as a share of the way to the apex."""
    module, pitch = 2 * radius / teeth, 2 * math.pi / teeth
    third = cross(shaft, other)

    def ring(scale):
        """The outline of the teeth where the wheel is `scale` times as big as at its back."""
        points = []
        for i in range(teeth):
            for deep, turn in ((-1.1, -0.30), (0.9, -0.15), (0.9, 0.15), (-1.1, 0.30)):
                a = (i + turn + (0.5 if gap else 0.0)) * pitch
                out = add(mul(other, math.cos(a)), mul(third, math.sin(a)))
                on_cone = mul(add(shaft, out), radius)
                points.append(add(apex, mul(add(on_cone, mul(sub(out, shaft), deep * module * 0.707)), scale)))
        return points

    count = 4 * teeth
    small, big = ring(1.0 - face), ring(1.0)
    tones = [shade(colour, k) for _ in range(teeth) for k in (0.7, 1.15, 1.15, 0.7)]
    part.add(small + big, ring_faces(0, count, count), tones * 2)
    part.add(small, [tuple(reversed(range(count)))], [shade(colour, 0.8)] * count)
    # The back goes down to the hub.
    hub, behind = radius * 0.5, radius + module * 1.6
    inner = []
    for i in range(count):
        a = (i + 0.5 - 2.0 + (2.0 if gap else 0.0)) * pitch / 4
        out = add(mul(other, math.cos(a)), mul(third, math.sin(a)))
        inner.append(add(apex, add(mul(shaft, behind), mul(out, hub))))
    part.add(big + inner, ring_faces(0, count, count), tones + [shade(colour, 0.9)] * count)
    turned(part, apex, shaft, [(hub, behind), (hub * 0.96, behind + radius * 0.35), (0.0, behind + radius * 0.35)], 12, colour)


def hull(points):
    """The corners of the smallest convex outline around points of a plane, counter-clockwise."""
    points = sorted(set(points))

    def half(row):
        line = []
        for p in row:
            while len(line) > 1 and (line[-1][0] - line[-2][0]) * (p[1] - line[-2][1]) <= (line[-1][1] - line[-2][1]) * (p[0] - line[-2][0]):
                line.pop()
            line.append(p)
        return line[:-1]

    return half(points) + half(reversed(points))


def windings(part, rng, centre, u, v, rounds, turns, wire, spacing, colour, sides=3):
    """Wire wound tightly around round things that lie side by side. `rounds` lists (place along u,
    place along v, radius) of each. The turns follow each other along u x v, crossing now and then."""
    axis = cross(u, v)

    def outline(loose):
        """The corners of one turn, their successors, and the lengths between them."""
        corners = hull([(a + (r + 1.3 * wire) * loose * math.cos(k * math.tau / 14), b + (r + 1.3 * wire) * loose * math.sin(k * math.tau / 14))
                        for a, b, r in rounds for k in range(14)])
        ends = corners[1:] + corners[:1]
        return corners, ends, [math.dist(p, q) for p, q in zip(corners, ends)]

    # As many steps in each turn, evenly along the outline. The wire is straight between them, so it has
    # to be that much looser not to go through what it holds.
    steps, loop = max(10, round(sum(outline(1.0)[2]) / 0.036)), []
    corners, ends, lengths = outline(1.0 / math.cos(math.pi / steps))
    for k in range(steps):
        left = sum(lengths) * k / steps
        for p, q, length in zip(corners, ends, lengths):
            if left <= length:
                loop.append(tuple(lerp(m, n, left / length) for m, n in zip(p, q)))
                break
            left -= length
    path = []
    slant = 0.0
    for i in range(turns * steps + 1):
        if i % steps == 0:
            slant = rng.uniform(-0.9, 0.9) * spacing
        a, b = loop[i % steps]
        t = i / steps
        # Later turns lie on the earlier ones where they cross.
        lift = 1.0 + (wire * 1.2 * abs(math.sin(t * 2.3))) / max(0.02, math.hypot(a, b))
        along = (t - turns / 2) * spacing + slant * math.sin(math.tau * t)
        path.append(add(centre, add(add(mul(u, a * lift), mul(v, b * lift)), mul(axis, along))))
    tube(part, path, wire, sides, [tint(rng, colour, 0.25) for _ in range(len(path) * sides)])


def sandbag(part, centre, size, yaw, colour, seed=0.0, tilt=0.0, rings=(5, 7)):
    """A filled bag of sacking lying flat: length along its own x, height, depth. rings are its faces
    along and around."""
    length, height, depth = size
    c, s, ct, st = math.cos(yaw), math.sin(yaw), math.cos(tilt), math.sin(tilt)
    along, around = rings
    vertices, faces, colours = [], [], []
    for i in range(along + 1):
        # Full in the middle, sewn flat at the ends, where the rings are closer to each other.
        t = math.sin(math.pi / 2 * (-1 + 2 * i / along))
        fill = (1 - abs(t) ** 3.4) ** 0.5
        for j in range(around):
            a = 2 * math.pi * j / around
            y, z = math.sin(a), math.cos(a)
            # Flat below, where it lies on the others.
            y = math.copysign(abs(y) ** (0.6 if y < 0 else 0.8), y)
            z = math.copysign(abs(z) ** 0.72, z)
            wobble = 1 + 0.09 * rough((t * 1.7, y, z), 1.3, seed)
            p = (t * length / 2 * (1 + 0.03 * rough((y, z, t), 2.1, seed)),
                 y * height / 2 * max(fill, 0.30) * wobble, z * depth / 2 * (0.72 + 0.28 * fill) * wobble)
            p = (p[0] * ct - p[1] * st, p[0] * st + p[1] * ct, p[2])
            point = add(centre, (p[0] * c + p[2] * s, p[1], -p[0] * s + p[2] * c))
            vertices.append(point)
            dirt = 0.80 + 0.20 * y + 0.16 * rough(point, 5.0, seed)
            colours.append(shade(colour, max(0.3, dirt * (0.75 + 0.25 * fill))))
        if i:
            faces += [tuple(reversed(f)) for f in ring_faces(around * (i - 1), around * i, around)]
    part.add(vertices, faces, colours, True)
    part.add(vertices[:around], [tuple(range(around))], colours[:around])
    part.add(vertices[-around:], [tuple(reversed(range(around)))], colours[-around:])


def lump(part, low, high, colour, step=0.22, swell=0.05, edge=0.12, seed=0.0, scale=2.3, hide=()):
    """A body of clay or rubble that fills a box, with rounded edges and an uneven surface. colour
    is a colour or a function of (point, noise). hide names sides that nobody can see, such as "-y"."""
    middle = mul(add(low, high), 0.5)
    inner_low = tuple(min(l + edge, m) for l, m in zip(low, middle))
    inner_high = tuple(max(h - edge, m) for h, m in zip(high, middle))
    for axis in range(3):
        for side in (-1, 1):
            if ("-" if side < 0 else "+") + "xyz"[axis] in hide:
                continue
            one, two = (axis + 1) % 3, (axis + 2) % 3
            n1 = max(2, round((high[one] - low[one]) / step))
            n2 = max(2, round((high[two] - low[two]) / step))
            vertices, colours = [], []
            for i in range(n1 + 1):
                for j in range(n2 + 1):
                    p = [0.0, 0.0, 0.0]
                    p[axis] = high[axis] if side > 0 else low[axis]
                    p[one] = lerp(low[one], high[one], i / n1)
                    p[two] = lerp(low[two], high[two], j / n2)
                    core = tuple(min(max(k, l), h) for k, l, h in zip(p, inner_low, inner_high))
                    out = norm(sub(tuple(p), core))
                    n = rough(p, scale, seed) + 0.5 * rough(p, scale * 2.7, seed + 9)
                    point = add(core, mul(out, edge + swell * (n - 0.4)))
                    vertices.append(point)
                    colours.append(colour(point, n) if callable(colour) else shade(colour, 1 + 0.25 * n))
            w = n2 + 1
            faces = [(i * w + j, (i + 1) * w + j, (i + 1) * w + j + 1, i * w + j + 1) for i in range(n1) for j in range(n2)]
            part.add(vertices, faces if side > 0 else [tuple(reversed(f)) for f in faces], colours, True)


def stone(part, centre, size, colour, seed, hide=()):
    """A field stone or a broken piece: a small lump with few faces."""
    low, high = sub(centre, mul(size, 0.5)), add(centre, mul(size, 0.5))
    lump(part, low, high, colour, step=max(size) / 2.4, swell=min(size) * 0.22, edge=min(size) * 0.42, seed=seed, scale=1.6 / max(size), hide=hide)


def brick(part, frame, centre, colour, yaw=0.0, roll=0.0, length=0.25):
    box(part, frame, centre, (length, 0.065, 0.12), colour, 0.006, yaw, roll)


class LaidObject:
    """Brickwork with a UV map in metres, for a material that lays its courses by it. It is an
    object of its own: timber and single bricks must have no UV map."""

    def __init__(self, name, material):
        self.name, self.material = name, material
        self.vertices, self.faces, self.uvs, self.colours = [], [], [], []

    def quad(self, corners, uvs, colours):
        """Corners counter-clockwise as seen from outside."""
        start = len(self.vertices)
        self.vertices += corners
        self.uvs += uvs
        self.colours += colours
        self.faces.append(tuple(range(start, start + len(corners))))

    def slab(self, low, high, colour, cuts=(1, 1), sides=("+z", "-z", "+x", "-x", "+y", "-y"), out=lambda p: 0.0):
        """A block of brickwork. cuts divide its long faces along x and y, `out` moves them toward the viewer."""
        (x0, y0, z0), (x1, y1, z1) = low, high

        def tone(p):
            return colour(p) if callable(colour) else colour

        def face(corner, along, up, n1, n2, uv, move):
            for i in range(n1):
                for j in range(n2):
                    points, places = [], []
                    for a, b in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)):
                        p = add(corner, add(mul(along, a / n1), mul(up, b / n2)))
                        places.append(uv(p))
                        points.append(add(p, (0.0, 0.0, move(p))))
                    self.quad(points, places, [tone(p) for p in points])

        w, h, d = x1 - x0, y1 - y0, z1 - z0
        nx, ny = cuts
        if "+z" in sides:
            face((x0, y0, z1), (w, 0, 0), (0, h, 0), nx, ny, lambda p: (p[0], p[1]), out)
        if "-z" in sides:
            face((x1, y0, z0), (-w, 0, 0), (0, h, 0), 1, 1, lambda p: (-p[0], p[1]), lambda p: 0.0)
        if "+x" in sides:
            face((x1, y0, z1), (0, 0, -d), (0, h, 0), 1, ny, lambda p: (-p[2], p[1]), lambda p: out(p) * (p[2] - z0) / d)
        if "-x" in sides:
            face((x0, y0, z0), (0, 0, d), (0, h, 0), 1, ny, lambda p: (p[2], p[1]), lambda p: out(p) * (p[2] - z0) / d)
        if "+y" in sides:
            face((x0, y1, z1), (w, 0, 0), (0, 0, -d), nx, 1, lambda p: (p[0], -p[2]), lambda p: out(p) * (p[2] - z0) / d)
        if "-y" in sides:
            face((x0, y0, z0), (w, 0, 0), (0, 0, d), nx, 1, lambda p: (p[0], p[2]), lambda p: out(p) * (p[2] - z0) / d)

    def build(self):
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata([common.to_blender(*v) for v in self.vertices], [], self.faces)
        mesh.materials.append(common.material(self.material))
        layer = mesh.uv_layers.new(name="UVMap")
        colours = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        for index, vertex in enumerate(v for face in self.faces for v in face):
            layer.uv[index].vector = self.uvs[vertex]
        colours.data.foreach_set("color", [c for rgb in self.colours for c in (*(k ** 1.35 for k in rgb), 1.0)])
        mesh.color_attributes.active_color = colours
        mesh.update()
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
