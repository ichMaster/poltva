"""Builds the things that she holds from turned, bent and cut pieces. The one shader of all of them,
shaders/hands_thing.gdshader, gets what it needs from the vertices: the colour (alpha is how much
air a place sees), UV in metres along and across a piece, and UV2 with the wear of a place, 0 to 1,
and what it is made of. Everything is in Godot axes and in metres."""

import math

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

import common

# What a piece is made of, as in the shader.
STEEL, BRASS, PAINT, WOOD, CORD, DIAL, GLASS, LEATHER = range(8)
COLOURS = {
    STEEL: (0.20, 0.195, 0.185), BRASS: (0.40, 0.255, 0.098), PAINT: (0.30, 0.045, 0.028), WOOD: (0.20, 0.105, 0.050),
    CORD: (0.30, 0.225, 0.130), DIAL: (0.62, 0.55, 0.40), GLASS: (0.9, 0.7, 0.4), LEATHER: (0.105, 0.062, 0.036),
}
SHARP_DEG = 38.0
RAYS = 48


def place(origin=(0.0, 0.0, 0.0), z=(0.0, 0.0, 1.0), up=(0.0, 1.0, 0.0)):
    """A frame whose z axis goes along z."""
    z = Vector(z).normalized()
    up = Vector(up)
    if abs(up.normalized().dot(z)) > 0.99:
        up = Vector((1.0, 0.0, 0.0))
    x = up.cross(z).normalized()
    out = Matrix((x, z.cross(x), z)).transposed().to_4x4()
    out.translation = Vector(origin)
    return out


class Thing:
    """One mesh of the game, which moves as a whole."""

    def __init__(self, name):
        self.name = name
        self.points, self.faces, self.uvs = [], [], []
        self.colours, self.wear, self.kinds, self.flat = [], [], [], []

    def add(self, points, faces, uvs, kind, colour=None, wear=0.0, flat=False):
        """uvs has a pair for each corner of each face. colour and wear may be lists, one per point."""
        start = len(self.points)
        self.points += [Vector(p) for p in points]
        self.faces += [tuple(i + start for i in face) for face in faces]
        self.uvs += uvs
        colour = colour or COLOURS[kind]
        self.colours += colour if isinstance(colour, list) else [colour] * len(points)
        self.wear += list(wear) if isinstance(wear, (list, np.ndarray)) else [wear] * len(points)
        self.kinds += [kind] * len(points)
        self.flat += [flat] * len(faces)

    def turned(self, frame, profile, sides, kind, colour=None, oval=1.0, wear=None, caps=(False, False), turn=0.0,
               flat=False, wobble=0.0):
        """A piece from the lathe. profile holds (radius, z) and goes along +z for a surface that looks out."""
        points, faces, uvs, worn = [], [], [], []
        way = [0.0]
        for (r0, z0), (r1, z1) in zip(profile, profile[1:]):
            way.append(way[-1] + math.hypot(r1 - r0, z1 - z0))
        widest = max(r for r, _ in profile)
        for k, (r, z) in enumerate(profile):
            edge = 0.0
            if 0 < k < len(profile) - 1:
                a = Vector((profile[k][0] - profile[k - 1][0], profile[k][1] - profile[k - 1][1]))
                b = Vector((profile[k + 1][0] - profile[k][0], profile[k + 1][1] - profile[k][1]))
                # Out of the material, so that hands and pockets rub it.
                if a.length > 0 and b.length > 0 and a.x * b.y - a.y * b.x > 0:
                    edge = min(a.angle(b) / 0.8, 1.0)
            for j in range(sides):
                angle = 2 * math.pi * j / sides + turn
                r_here = r * (1.0 + wobble * math.sin(3 * angle + 40.0 * z))
                points.append(frame @ Vector((r_here * math.cos(angle), r_here * oval * math.sin(angle), z)))
                worn.append(max(edge, wear[k] if wear else 0.0))
        for k in range(len(profile) - 1):
            for j in range(sides):
                n = (j + 1) % sides
                faces.append((k * sides + j, k * sides + n, (k + 1) * sides + n, (k + 1) * sides + j))
                u0, u1 = (2 * math.pi * widest * q / sides for q in (j, j + 1))
                uvs.append([(u0, way[k]), (u1, way[k]), (u1, way[k + 1]), (u0, way[k + 1])])
        last = (len(profile) - 1) * sides
        for is_wanted, ring in zip(caps, (tuple(reversed(range(sides))), tuple(range(last, last + sides)))):
            if is_wanted:
                faces.append(ring)
                uvs.append([tuple((frame.inverted() @ Vector(points[i])).xy) for i in ring])
        self.add(points, faces, uvs, kind, colour, worn, flat)

    def tube(self, path, radius, sides, kind, colour=None, closed=False, wear=0.2, oval=1.0, caps=True):
        """A bent wire or pipe. radius may be a list, one per point."""
        path = [Vector(p) for p in path]
        radii = radius if isinstance(radius, list) else [radius] * len(path)
        points, faces, uvs = [], [], []
        count, along, normal = len(path), 0.0, None
        ways = []
        for i, p in enumerate(path):
            ahead = path[(i + 1) % count] if closed or i + 1 < count else p
            behind = path[i - 1] if closed or i > 0 else p
            t = (ahead - behind).normalized()
            if normal is None:
                normal = t.orthogonal().normalized()
            normal = (normal - t * normal.dot(t)).normalized()
            other = t.cross(normal)
            ways.append(along)
            along += (path[(i + 1) % count] - p).length
            for j in range(sides):
                a = 2 * math.pi * j / sides
                points.append(p + normal * radii[i] * math.cos(a) + other * radii[i] * oval * math.sin(a))
        for i in range(count if closed else count - 1):
            k = (i + 1) % count
            end = ways[i] + (path[k] - path[i]).length
            for j in range(sides):
                n = (j + 1) % sides
                faces.append((i * sides + j, i * sides + n, k * sides + n, k * sides + j))
                u0, u1 = (2 * math.pi * radii[i] * q / sides for q in (j, j + 1))
                uvs.append([(u0, ways[i]), (u1, ways[i]), (u1, end), (u0, end)])
        if caps and not closed:
            for ring in (tuple(reversed(range(sides))), tuple(range((count - 1) * sides, count * sides))):
                faces.append(ring)
                uvs.append([(0.0, 0.0)] * sides)
        self.add(points, faces, uvs, kind, colour, wear)

    def wound(self, frame, length, radii, oval, turns, sides, thick, colour=None):
        """Cord wound tightly around a round stick along z. radii are those of the stick at its ends."""
        steps = 3
        points, faces, uvs = [], [], []
        for i in range(turns * steps + 1):
            for j in range(sides + 1):
                share = (i / steps + j / sides) / (turns + 1)
                angle = 2 * math.pi * j / sides
                r = radii[0] + (radii[1] - radii[0]) * share + thick * abs(math.sin(math.pi * i / steps)) ** 0.7
                points.append(frame @ Vector((r * math.cos(angle), r * oval * math.sin(angle), share * length)))
        ring = sides + 1
        for i in range(turns * steps):
            for j in range(sides):
                faces.append((i * ring + j, i * ring + j + 1, (i + 1) * ring + j + 1, (i + 1) * ring + j))
                # Along the cord, and across it from 0 to 1.
                u = [(i // steps * sides + q) * 2 * math.pi * radii[0] / sides for q in (j, j + 1)]
                v0 = i % steps / steps
                uvs.append([(u[0], v0), (u[1], v0), (u[1], v0 + 1 / steps), (u[0], v0 + 1 / steps)])
        self.add(points, faces, uvs, CORD, colour, 0.3)

    def cut(self, frame, outline, thick, kind, colour=None, bevel=0.0, wear=0.25):
        """A flat piece along z from an outline in x and y, with broken edges."""
        outline = [Vector(p) for p in outline]
        if sum(a.x * b.y - a.y * b.x for a, b in zip(outline, outline[1:] + outline[:1])) < 0:
            outline.reverse()
        count = len(outline)
        inner = []
        for i, p in enumerate(outline):
            a, b = (p - outline[i - 1]).normalized(), (outline[(i + 1) % count] - p).normalized()
            out = Vector((a.y + b.y, -a.x - b.x))
            out = out.normalized() if out.length > 1e-6 else Vector((a.y, -a.x))
            inner.append(p - out * bevel / max(math.sqrt(max((1 + a.dot(b)) / 2, 0.1)), 0.35))
        half = thick / 2
        rings = [(inner, -half), (outline, -half + bevel), (outline, half - bevel), (inner, half)] if bevel else [(outline, -half), (outline, half)]
        points = [frame @ Vector((p.x, p.y, z)) for ring, z in rings for p in ring]
        worn = [0.75 if bevel else wear] * len(points)
        faces, uvs, way = [], [], [0.0]
        for i in range(count):
            way.append(way[-1] + (outline[(i + 1) % count] - outline[i]).length)
        for k in range(len(rings) - 1):
            for i in range(count):
                n = (i + 1) % count
                faces.append((k * count + i, k * count + n, (k + 1) * count + n, (k + 1) * count + i))
                z0, z1 = rings[k][1], rings[k + 1][1]
                uvs.append([(way[i], z0), (way[i + 1], z0), (way[i + 1], z1), (way[i], z1)])
        self.add(points, faces, uvs, kind, colour, worn)
        last = (len(rings) - 1) * count
        for ring, z, turned in ((rings[0][0], -half, True), (rings[-1][0], half, False)):
            face = tuple(range(count))
            uv = [(p.x, p.y) for p in ring]
            if turned:
                face, uv = tuple(reversed(face)), uv[::-1]
            self.add([frame @ Vector((p.x, p.y, z)) for p in ring], [face], [uv], kind, colour, wear)

    def block(self, frame, size, kind, colour=None, bevel=0.0012, wear=0.25):
        x, y = size[0] / 2, size[1] / 2
        self.cut(frame, [(-x, -y), (x, -y), (x, y), (-x, y)], size[2], kind, colour, bevel, wear)

    def nut(self, frame, across, thick, kind=STEEL, colour=None, sides=6):
        r = across / math.sqrt(3) if sides == 6 else across / 2
        b = thick * 0.16
        self.turned(frame, [(0.0002, 0.0), (r - b, 0.0), (r, b), (r, thick - b), (r - b, thick), (0.0002, thick)], sides, kind, colour, flat=True)

    def screw(self, at, out, radius, colour=None, kind=STEEL):
        """The round head of a screw with a dark slot."""
        frame = place(at, out)
        self.turned(frame, [(radius, -0.0005), (radius, radius * 0.25), (radius * 0.72, radius * 0.6), (0.0002, radius * 0.68)], 10, kind, colour)
        self.block(frame @ Matrix.Rotation(at[2] * 90.0, 4, "Z") @ Matrix.Translation((0, 0, radius * 0.62)),
                   (radius * 1.5, radius * 0.26, radius * 0.2), kind, (0.012, 0.010, 0.009), 0.0, 0.0)

    # The mesh

    def tree(self):
        return BVHTree.FromPolygons(self.points, self.faces)

    def build(self, around=()):
        """Makes the object. around holds other things that keep light away from this one."""
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata([common.to_blender(*p) for p in self.points], [], self.faces)
        mesh.materials.append(common.material("hands_thing"))
        mesh.polygons.foreach_set("use_smooth", [not flat for flat in self.flat])
        first, second = mesh.uv_layers.new(name="UVMap"), mesh.uv_layers.new(name="Made")
        first.uv.foreach_set("vector", [c for face in self.uvs for pair in face for c in pair])
        corners = [i for face in self.faces for i in face]
        second.uv.foreach_set("vector", [c for i in corners for c in (self.wear[i], 1.0 - self.kinds[i] / 8.0)])
        mesh.set_sharp_from_angle(angle=math.radians(SHARP_DEG))
        air = self._air([self.tree()] + [other.tree() for other in around])
        colours = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        colours.data.foreach_set("color", [c for rgb, a in zip(self.colours, air) for c in (*rgb, a)])
        mesh.color_attributes.active_color = colours
        mesh.update()
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        return obj

    def triangles(self):
        return sum(len(face) - 2 for face in self.faces)

    def _air(self, trees):
        """How much of the space around each point is free, with what is near counted most."""
        normals = [Vector() for _ in self.points]
        for face in self.faces:
            a, b, c = (self.points[i] for i in face[:3])
            n = (b - a).cross(c - a)
            for i in face:
                normals[i] += n
        turn = math.pi * (3 - math.sqrt(5))
        rays = []
        for k in range(RAYS):
            z = math.sqrt((k + 0.5) / RAYS)
            r = math.sqrt(1 - z * z)
            rays.append(Vector((r * math.cos(k * turn), r * math.sin(k * turn), z)))
        reach, out, known = 0.07, [], {}
        for p, n in zip(self.points, normals):
            if n.length < 1e-12:
                out.append(1.0)
                continue
            n = n.normalized()
            key = tuple(round(c, 4) for c in (*p, *n))
            if key not in known:
                frame = place((0, 0, 0), n)
                free = 0.0
                for ray in rays:
                    way = frame @ ray
                    hits = [tree.ray_cast(p + n * 0.0006, way, reach)[3] for tree in trees]
                    near = min((h for h in hits if h is not None), default=reach)
                    free += (near / reach) ** 0.6
                known[key] = free / RAYS
            out.append(known[key])
        return out
