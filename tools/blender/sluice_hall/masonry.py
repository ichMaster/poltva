"""What the models of the sluice hall and of the tunnels beside it are made of: old masonry, dressed
stones, silt, vaults and chains, and Skin, which covers the solid blocks of the scene.

A model says with use_weather() how its masonry is tinted, before it makes anything.
"""

import math

import bpy
import numpy as np

from hall_structure import inside, perlin, pieces, triangulate
from props.geo import Frame, add, box, cross, dot, lathe, lerp, mul, norm, shade, smoothstep, sub, tint, tube

UNDER = 0.06        # surfaces go on so far behind each other

_weather = None
# Rows of a wall lie close together at this height, where the surges have left their line.
_line_y = None


def use_weather(tint_at, line_y):
    """tint_at(point) is the tint of masonry at a place."""
    global _weather, _line_y
    _weather, _line_y = tint_at, line_y


def weather(p):
    return _weather(p)


def noise(x, y, z, scale):
    return perlin(float(x), float(y), float(z), scale)


def dyed(points, colour):
    """Colours of points. A number or a colour is laid over the weather, a function stands alone."""
    if callable(colour):
        return [colour(p) for p in points]
    k = (colour,) * 3 if isinstance(colour, (int, float)) else colour
    return [tuple(min(1.0, max(0.0, c * f)) for c, f in zip(weather(p), k)) for p in points]


def mottled(rng, level=1.0, amount=0.1):
    """The factor for the tint of a single stone."""
    k = level * (1 + rng.uniform(-amount, amount))
    return k, k * rng.uniform(0.96, 1.0), k * rng.uniform(0.92, 1.0)


# --- Surfaces and stones -----------------------------------------------------------------

def steps(start, stop, longest):
    count = max(1, math.ceil(abs(stop - start) / longest - 1e-6))
    return [start + (stop - start) * i / count for i in range(count + 1)]


def heights(start, stop, longest):
    """Heights for the rows of a wall, close together where the surges have left their line."""
    line = [y for y in (_line_y + d for d in (-0.11, -0.055, 0.0, 0.055, 0.11)) if start + 0.02 < y < stop - 0.02]
    kept = [y for y in steps(start, stop, longest) if all(abs(y - other) > longest * 0.35 for other in line)]
    return sorted({start, stop, *kept, *line})


def turned(vertices, faces, facing):
    """The faces with their front to the side where facing, a direction or a function of the middle
    of a face, points to."""
    result = []
    for face in faces:
        a, b, c = (vertices[i] for i in face[:3])
        normal = cross(sub(b, a), sub(c, a))
        if callable(facing):
            to = facing(mul(add(add(a, b), c), 1 / 3))
        else:
            to = facing
        result.append(face if dot(normal, to) >= 0 else tuple(reversed(face)))
    return result


def patch(part, rows, facing, colour=1.0, smooth=True):
    """A sheet given by rows of points."""
    width = len(rows[0])
    points = [tuple(float(c) for c in p) for row in rows for p in row]
    faces = [(r * width + c, r * width + c + 1, (r + 1) * width + c + 1, (r + 1) * width + c)
             for r in range(len(rows) - 1) for c in range(width - 1)]
    part.add(points, turned(points, faces, facing), dyed(points, colour), smooth)


def flat(part, points, facing, colour=1.0):
    points = [tuple(float(c) for c in p) for p in points]
    part.add(points, turned(points, [tuple(range(len(points)))], facing), dyed(points, colour))


def stone(part, place, a, b, c, colour=1.0, chamfer=0.012, behind=False):
    """A dressed stone or a brick in three ranges. place maps them to a point; c grows out of the
    wall. The side in the wall stays open, unless it is seen from `behind` as well."""
    (a0, a1), (b0, b1), (c0, c1), h = a, b, c, chamfer
    corners = [(a0, b0), (a1, b0), (a1, b1), (a0, b1)]
    inner = [(a0 + h, b0 + h), (a1 - h, b0 + h), (a1 - h, b1 - h), (a0 + h, b1 - h)]
    points = [place(*q, c0) for q in corners] + [place(*q, c1 - h) for q in corners] + [place(*q, c1) for q in inner]
    faces = [(8, 9, 10, 11)] + ([(0, 1, 2, 3)] if behind else [])
    for i in range(4):
        j = (i + 1) % 4
        faces += [(i, j, 4 + j, 4 + i), (4 + i, 4 + j, 8 + j, 8 + i)]
    middle = mul(add(points[0], points[6]), 0.5)
    # One shade for the whole stone, darker where it goes into the wall.
    whole = dyed([mul(add(points[8], points[10]), 0.5)], colour)[0]
    part.add(points, turned(points, faces, lambda p: sub(p, middle)), [shade(whole, 0.6)] * 4 + [whole] * 8)


class Wall:
    """An upright plane: along x or z, up y, out into the room. Old masonry is not quite even."""

    def __init__(self, axis, place, facing):
        self.axis, self.place, self.facing = axis, place, facing
        self.normal = (float(facing), 0.0, 0.0) if axis == "z" else (0.0, 0.0, float(facing))

    def __call__(self, a, b, out=0.0):
        out += 0.009 * noise(self.place, b, a, 0.4) + 0.005 * noise(self.place, b, a, 1.3) - 0.004
        across = self.place + self.facing * out
        return (across, b, a) if self.axis == "z" else (a, b, across)


def brickwork(part, wall, outline, holes=(), colour=1.0, longest=0.55, closer=()):
    """A wall with openings. `closer` lists places (along, from, to) that need more points, because
    rust runs down there."""
    alongs, ups = [q[0] for q in outline], [q[1] for q in outline]
    columns, rows = steps(min(alongs), max(alongs), longest), heights(min(ups), max(ups), longest)
    points = [(a, b) for a in columns[1:-1] for b in rows[1:-1]
              if not any(abs(a - c) < 0.4 and y0 < b < y1 for c, y0, y1 in closer)]
    points += [(c + d, b) for c, y0, y1 in closer for b in heights(y0, y1, 0.3) for d in (-0.3, -0.18, -0.08, 0, 0.08, 0.18, 0.3)]
    edge = [(q, r) for q, r in zip(outline, outline[1:] + outline[:1])]
    points = [q for q in points if inside(outline, *q) and all(_apart(q, *e) > 0.06 for e in edge)]
    flat_points, triangles = triangulate(_divided(outline, longest), [list(h) for h in holes], points)
    at = [wall(a, b) for a, b in flat_points]
    part.add(at, turned(at, triangles, wall.normal), dyed(at, colour), True)


def _apart(q, start, stop):
    along = np.subtract(stop, start)
    t = np.clip(np.dot(np.subtract(q, start), along) / max(np.dot(along, along), 1e-9), 0, 1)
    return float(np.linalg.norm(np.subtract(q, np.add(start, along * t))))


def _divided(outline, longest):
    """The outline with more points on its long sides, so that no triangle gets too long."""
    result = []
    for (a0, b0), (a1, b1) in zip(outline, outline[1:] + outline[:1]):
        if a0 == a1:
            middle = heights(min(b0, b1), max(b0, b1), longest)
            result += [(a0, b) for b in (middle if b0 < b1 else middle[::-1])[:-1]]
        else:
            result += [(lerp(a0, a1, t), lerp(b0, b1, t)) for t in steps(0, 1, longest / math.dist((a0, b0), (a1, b1)))[:-1]]
    return result


def solid(part, start, stop, sides, colour=1.0, longest=0.5):
    """The named sides of a block of masonry, such as "+x", with rows for the lines of the floods."""
    for side in sides:
        axis = "xyz".index(side[1])
        u, v = [k for k in range(3) if k != axis]
        cuts = [heights(start[k], stop[k], longest) if k == 1 else steps(start[k], stop[k], longest) for k in range(3)]
        at = stop[axis] if side[0] == "+" else start[axis]
        rows = []
        for one in cuts[v]:
            rows.append([])
            for other in cuts[u]:
                p = [0.0, 0.0, 0.0]
                p[axis], p[u], p[v] = at, other, one
                rows[-1].append(tuple(p))
        facing = [0.0, 0.0, 0.0]
        facing[axis] = 1.0 if side[0] == "+" else -1.0
        patch(part, rows, tuple(facing), colour)


def ground_y(x, y, z):
    """Paving that has settled by up to a centimetre."""
    return y - 0.004 + 0.008 * noise(x, 1, z, 0.45) + 0.004 * noise(x, 1, z, 1.4)


def paving(part, x0, x1, z0, z1, y, tone, longest=0.45):
    rows = [[(x, ground_y(x, y, z), z) for x in steps(x0, x1, longest)] for z in steps(z0, z1, longest)]
    patch(part, rows, (0, 1, 0), tone)


def trodden(edges, path=None, level=0.95):
    """A tint for floors: dirt along the edges, given as (axis, place), and paler where people walk."""
    def colour(p):
        x, _, z = p
        k = level + 0.13 * noise(x, 0, z, 0.33) + 0.08 * noise(x, 0, z, 1.2)
        for axis, place, reach in edges:
            away = abs((x if axis == "x" else z) - place)
            k *= 1 - 0.42 * smoothstep(reach, 0.05, away + 0.25 * noise(x, 4, z, 0.9))
        if path is not None:
            k *= 1 + 0.16 * smoothstep(1.0, 0.2, abs(x - path(z)))
        return k, k * 0.985, k * 0.95
    return colour


def coping(part_of, wall_x, facing, y, width, thick, z0, z1, rng, longest=2.3, shortest=1.4, gaps=()):
    """The slabs along an edge, worn round by hands, ropes and boots, with a chip here and there."""
    cuts = [-c for c in pieces(-z0, -z1, shortest, longest, rng)]
    inward = -facing
    for start, stop in zip(cuts, cuts[1:]):
        if any(low_z < (start + stop) / 2 < high_z for low_z, high_z in gaps):
            continue
        level, lift, push = mottled(rng, 0.98, 0.12), rng.uniform(-0.006, 0.005), rng.uniform(-0.01, 0.006)
        stations = [start, start - 0.014] + steps(start - 0.014, stop + 0.014, 0.22)[1:-1] + [stop + 0.014, stop]
        chips = {k: rng.uniform(0.02, 0.055) for k in range(2, len(stations) - 2) if rng.random() < 0.13}
        rows = []
        for k, z in enumerate(stations):
            joint = k in (0, len(stations) - 1)
            worn = 0.035 + 0.014 * noise(wall_x, 0, z, 1.1) + chips.get(k, 0.0) + (0.015 if k in (1, len(stations) - 2) else 0)
            top, front = (y - 0.02, wall_x - facing * 0.012) if joint else (y + lift, wall_x + facing * (0.012 + push))
            sag = 0.0 if joint else 0.01 * math.sin(math.pi * k / (len(stations) - 1))
            profile = [(width, 0.04), (width, 0.0), (width * 0.5, sag * 0.6), (worn * 3.0, sag), (worn * 1.5, sag + worn * 0.08),
                       (worn * 0.45, sag + worn * 0.4), (0.0, sag + worn), (0.0, thick * 0.6), (0.0, thick - 0.012),
                       (0.014, thick), (0.08, thick)]
            rows.append([(front + inward * into, top - down, z) for into, down in profile])

        def colour(p, k=level, ends=(start, stop)):
            grime = 0.42 if min(abs(p[2] - ends[0]), abs(p[2] - ends[1])) < 0.004 else 1.0
            return tuple(min(1.0, c * f * grime) for c, f in zip(weather(p), k))
        patch(part_of((start + stop) / 2), rows, lambda p, x=wall_x - facing * 0.3: (p[0] - x, p[1] - y + thick * 0.75, 0), colour)


def silt_drift(part, x0, x1, z0, z1, height, longest=0.3):
    """Mud that the water has left. It lies on the ground only where height(x, z) is above it."""
    rows = [[(x, height(x, z), z) for x in steps(x0, x1, longest)] for z in steps(z0, z1, longest)]

    def colour(p):
        k = 0.95 + 0.25 * noise(p[0], 0, p[2], 0.7)
        return k, k * 0.98, k * 0.9
    patch(part, rows, (0, 1, 0), colour)


def rubble(part, x, y, z, rng, size=1.0):
    """A piece of a broken brick, half sunk into the dirt."""
    f = Frame((x, y, z), rng.uniform(0, math.tau))
    half = 0.065 * size * rng.uniform(0.6, 1.2)
    stone(part, lambda a, b, c: f(a, c, b), (-half, half), (-0.045 * size, 0.05 * size), (-0.02, 0.022 * size),
          mottled(rng, 0.8, 0.2), 0.008)


def quoins(part, wall, edges, start, stop, rng, out, widths=(0.42, 0.27), depths=(0.5, 0.5)):
    """The stones up the sides of an opening, long and short by turns. The side is +1 where the wall
    goes on toward greater numbers."""
    for edge, side in edges:
        cuts = pieces(start, stop, 0.28, 0.4, rng)
        for i, (y0, y1) in enumerate(zip(cuts, cuts[1:])):
            across = sorted((edge - side * 0.008, edge + side * widths[i % 2]))
            stone(part, wall, tuple(across), (y0 + 0.004, y1 - 0.004), (-depths[i % 2], out + rng.uniform(-0.006, 0.006)), mottled(rng, 0.96, 0.12), 0.014)


def band(part_of, wall, a0, a1, b0, b1, out, rng, gaps=(), longest=1.5):
    """A course of dressed stones."""
    cuts = pieces(a0, a1, 0.8, longest, rng)
    for start, stop in zip(cuts, cuts[1:]):
        if not any(g0 < (start + stop) / 2 < g1 for g0, g1 in gaps):
            jitter = rng.uniform(-0.005, 0.005)
            stone(part_of((start + stop) / 2), wall, (start + 0.004, stop - 0.004), (b0 + jitter, b1 + jitter), (-0.05, out + jitter), mottled(rng, 1.0, 0.13), 0.016)


class Vaults:
    """Vaults have the metres along and across their courses as UV, which the material brick_arch
    asks for. So they are objects of their own."""

    def __init__(self, batch):
        self.batch, self.metres = batch, {}

    def add(self, name, rows, metres, facing, colour):
        patch(self.batch.part(name, "brick_arch"), rows, facing, colour)
        self.metres.setdefault(name, []).extend(m for row in metres for m in row)

    def lay(self):
        """After Batch.build(). The points of an object with one material keep their order."""
        for name, metres in self.metres.items():
            mesh = bpy.data.objects[name].data
            layer = mesh.uv_layers.new(name="Metres")
            layer.uv.foreach_set("vector", [c for loop in mesh.loops for c in metres[loop.vertex_index]])


def arc(width, rise, count):
    """Points (across, up, metres along the arc) of a flat arch from its foot over the crown."""
    radius = ((width / 2) ** 2 + rise ** 2) / (2 * rise)
    half = math.asin(width / 2 / radius)
    return [(width / 2 + radius * math.sin(t), rise - radius + radius * math.cos(t), (t + half) * radius) for t in steps(-half, half, 2 * half / count)]


def chain(part, top, length, rng, hook=None):
    """Links hanging from a girder, with a hook at the end if there is a part for it."""
    x, y, z = top
    pitch, half, wide, wire = 0.082, 0.055, 0.03, 0.008
    tone, turn = tint(rng, (0.7, 0.62, 0.56), 0.1), rng.uniform(0, math.pi)
    count = int(length / pitch)
    for i in range(count):
        angle = turn + (i % 2) * math.pi / 2 + rng.uniform(-0.15, 0.15)
        middle = y - 0.03 - i * pitch
        outline = [(half * math.sin(t), wide * math.cos(t)) for t in steps(0, math.tau, math.tau / 6)]
        tube(part, [(x + v * math.cos(angle), middle + u, z + v * math.sin(angle)) for u, v in outline], wire, 3, tone, False)
    if hook:
        end = y - 0.03 - count * pitch
        bend = [(0.0, 0.0), (0.0, -0.09), (0.05, -0.14), (0.06, -0.2), (0.0, -0.25), (-0.06, -0.21), (-0.065, -0.16)]
        tube(hook, [(x + a, end + b, z) for a, b in bend], [0.013, 0.015, 0.018, 0.019, 0.018, 0.013, 0.006], 6, tone)


# --- Stairs and landing ------------------------------------------------------------------


# --- Over the solid blocks -------------------------------------------------------------------

class Face:
    """A rectangle of the skin. axis is the one it faces along, side is +1 or -1 on it, and `at` its place
    there. u and v are the two other axes in the order x, y, z, each as (from, to)."""

    def __init__(self, path, axis, side, at, u, v):
        self.path, self.axis, self.side, self.at, self.u, self.v = path, axis, side, at, u, v
        self.others = [k for k in range(3) if k != axis]

    def point(self, u, v, out=0.0):
        p = [0.0, 0.0, 0.0]
        p[self.axis], p[self.others[0]], p[self.others[1]] = self.at + self.side * out, u, v
        return tuple(p)

    @property
    def normal(self):
        n = [0.0, 0.0, 0.0]
        n[self.axis] = float(self.side)
        return tuple(n)

    @property
    def middle(self):
        return self.point((self.u[0] + self.u[1]) / 2, (self.v[0] + self.v[1]) / 2)


class Skin:
    """The surfaces of the solid blocks that can be seen from inside of the rooms.

    seeds are places in the rooms. Everything that is not solid and can be reached from them is a room, so
    the way out of the rooms has to be closed by a plug, a box that is solid and has no surface. An
    opening is a box in which nothing is solid, where the model shows a hole that the solid blocks do not
    have. Ramps are left out: ramp() makes their surfaces."""

    AIR, PLUG = -1, -2

    def __init__(self, blocks, seeds, plugs=(), openings=()):
        self.paths = [path for path, b in blocks.items() if b.form == "BOX"]
        boxes = [(tuple(map(float, blocks[q].low)), tuple(map(float, blocks[q].high))) for q in self.paths]
        everything = boxes + list(plugs) + list(openings)
        self.cuts = [np.unique(np.round([box[end][k] for box in everything for end in (0, 1)], 4)) for k in range(3)]
        self.owner = np.full([len(c) - 1 for c in self.cuts], self.AIR, dtype=np.int32)
        for i, box in enumerate(boxes):
            self.owner[self._cells(box)] = i
        for box in openings:
            self.owner[self._cells(box)] = self.AIR
        for box in plugs:
            self.owner[self._cells(box)] = self.PLUG
        self.room = self._flood(seeds)

    def _cells(self, box):
        low, high = box
        return tuple(slice(int(np.searchsorted(c, round(low[k], 4))), int(np.searchsorted(c, round(high[k], 4)))) for k, c in enumerate(self.cuts))

    def _index(self, points):
        """The cells of points, and whether they lie on the grid at all."""
        points = np.asarray(points, dtype=float)
        found = [np.searchsorted(self.cuts[k], points[:, k], side="right") - 1 for k in range(3)]
        within = np.all([(f >= 0) & (f < n) for f, n in zip(found, self.owner.shape)], axis=0)
        return tuple(np.clip(f, 0, n - 1) for f, n in zip(found, self.owner.shape)), within

    def _flood(self, seeds):
        air = self.owner == self.AIR
        room = np.zeros_like(air)
        index, within = self._index(seeds)
        assert within.all() and air[index].all(), "a seed lies in a wall"
        room[index] = True
        count = 0
        while count != (count := int(room.sum())):
            for axis in range(3):
                for turn in (slice(None), slice(None, None, -1)):
                    line = [slice(None)] * 3
                    line[axis] = turn
                    self._sweep(room[tuple(line)], air[tuple(line)], axis)
        edge = np.zeros_like(room)
        for axis in range(3):
            for end in (0, -1):
                line = [slice(None)] * 3
                line[axis] = end
                edge[tuple(line)] = True
        leaks = np.argwhere(room & edge)
        assert not len(leaks), "a room is open to the outside:%s" % self._way_out(air, seeds, edge)
        return room

    def _way_out(self, air, seeds, edge):
        """The places through which one gets from the first seed to the outside, for whoever closes the hole."""
        start = tuple(int(i[0]) for i in self._index(seeds)[0])
        before, line, last = {start: None}, [start], None
        while line and last is None:
            following = []
            for cell in line:
                if edge[cell]:
                    last = cell
                    break
                for axis in range(3):
                    for step in (-1, 1):
                        other = tuple(c + (step if k == axis else 0) for k, c in enumerate(cell))
                        if 0 <= other[axis] < air.shape[axis] and air[other] and other not in before:
                            before[other] = cell
                            following.append(other)
            line = following
        text = ""
        while last is not None:
            text = "\n  " + " ".join("%.2f..%.2f" % (self.cuts[k][i], self.cuts[k][i + 1]) for k, i in enumerate(last)) + text
            last = before[last]
        return text

    @staticmethod
    def _sweep(room, air, axis):
        room, air = np.moveaxis(room, axis, 0), np.moveaxis(air, axis, 0)
        for i in range(1, len(room)):
            room[i] |= room[i - 1] & air[i]

    def is_solid(self, points):
        index, within = self._index(points)
        return within & (self.owner[index] != self.AIR)

    def faces(self, wanted=lambda path: True):
        """All rectangles of the blocks whose path is wanted."""
        chosen = np.array([wanted(path) for path in self.paths] + [False, False])    # -1 and -2 are the last two
        result = []
        for axis in range(3):
            room, owner = np.moveaxis(self.room, axis, 0), np.moveaxis(self.owner, axis, 0)
            u_cuts, v_cuts = [self.cuts[k] for k in range(3) if k != axis]
            for i in range(1, len(self.cuts[axis]) - 1):
                for side, front, back in ((1, i, i - 1), (-1, i - 1, i)):
                    seen = np.where(room[front] & (owner[back] >= 0) & chosen[owner[back]], owner[back], -1)
                    for number, (u0, u1), (v0, v1) in _rectangles(seen):
                        result.append(Face(self.paths[number], axis, side, float(self.cuts[axis][i]),
                                           (float(u_cuts[u0]), float(u_cuts[u1])), (float(v_cuts[v0]), float(v_cuts[v1]))))
        return result

    def shadow(self, points, normal, near=0.16, far=0.62):
        """For each point how much of its surroundings is walls, 0 to 1: corners are darker."""
        normal = np.array(normal)
        directions = [np.array(d, dtype=float) for d in np.ndindex(3, 3, 3) for d in [np.subtract(d, 1)] if np.any(d) and not np.dot(np.abs(d), np.abs(normal)) > 0]
        points, sum_ = np.asarray(points, dtype=float), np.zeros(len(points))
        for reach, weight in ((near, 0.6), (far, 0.4)):
            for d in directions:
                sum_ += weight * self.is_solid(points + normal * reach * 0.55 + d / np.linalg.norm(d) * reach) / len(directions)
        return np.minimum(1.0, sum_ * 1.6)

    def cover(self, part, face, colour=1.0, longest=0.6, uneven=0.012):
        """Lays a face of the skin, darker in its corners. Inside of its edges it is a little uneven."""
        us, vs = (_edged(face.u, face.others[0], longest), _edged(face.v, face.others[1], longest))
        points = [face.point(u, v) for v in vs for u in us]
        shadow = self.shadow(points, face.normal)
        shades = dyed(points, colour)
        shades = [shade(c, 1 - 0.55 * float(k)) for c, k in zip(shades, shadow)]
        # The top of a floor lies where she walks, only its middle sinks by a centimetre.
        moved = []
        for index, p in enumerate(points):
            v, u = divmod(index, len(us))
            inner = 0 < u < len(us) - 1 and 0 < v < len(vs) - 1
            out = uneven * (noise(*p, 0.45) * 0.7 + noise(*p, 1.4) * 0.3) - (uneven * 0.3 if face.axis == 1 and face.side > 0 else 0) if inner else 0.0
            moved.append(tuple(c + n * out for c, n in zip(p, face.normal)))
        wide = len(us)
        quads = [(r * wide + c, r * wide + c + 1, (r + 1) * wide + c + 1, (r + 1) * wide + c) for r in range(len(vs) - 1) for c in range(wide - 1)]
        part.add(moved, turned(moved, quads, face.normal), shades, True)


def _edged(span, axis, longest):
    """The rows of a face: the same everywhere, so that neighbours have them at the same places, and more
    of them near its ends, where the corners are dark."""
    start, stop = span
    if axis == 1:
        rows = set(heights(start, stop, longest)) if _line_y is not None else set(steps(start, stop, longest))
    else:
        first = math.ceil(start / longest)
        rows = {start, stop} | {k * longest for k in range(first, math.floor(stop / longest) + 1)}
    for near in (0.14, 0.42):
        if stop - start > near * 3:
            rows |= {start + near, stop - near}
    kept = []
    for row in sorted(rows):
        if kept and row - kept[-1] < 0.05 and row != stop:
            continue
        if row == stop and len(kept) > 1 and row - kept[-1] < 0.05:
            kept.pop()
        kept.append(row)
    return kept


def _rectangles(numbers):
    """Cuts a table into rectangles of equal numbers and leaves out -1: (number, rows, columns)."""
    left, result = numbers.copy(), []
    for r in range(left.shape[0]):
        c = 0
        while c < left.shape[1]:
            number = left[r, c]
            if number < 0:
                c += 1
                continue
            stop = c + 1
            while stop < left.shape[1] and left[r, stop] == number:
                stop += 1
            down = r + 1
            while down < left.shape[0] and (left[down, c:stop] == number).all():
                down += 1
            left[r:down, c:stop] = -1
            result.append((int(number), (r, down), (c, stop)))
            c = stop
    return result


def ramp(part, block, colour=1.0, longest=0.5, sides=True):
    """The surface of a ramp and its two sides."""
    half = block.size / 2

    def at(x, y, z):
        return tuple(float(c) for c in block.center + block.basis @ np.array([x, y, z]))
    across, along = steps(-half[0], half[0], longest), steps(half[2], -half[2], longest)

    def height(z):
        return -half[1] + 2 * half[1] * (half[2] - z) / (2 * half[2])
    patch(part, [[at(x, height(z), z) for x in across] for z in along], (0, 1, 0), colour)
    for x in (-half[0], half[0]) if sides else ():
        facing = np.subtract(at(1 if x > 0 else -1, 0, 0), at(0, 0, 0))
        rows = [[at(x, -half[1], z) for z in along], [at(x, height(z), z) for z in along]]
        patch(part, rows, tuple(facing), colour)


def segment(half, rise, count=14):
    """The curve of a flat arch: (across, up) from one foot over the crown to the other. With a rise of
    half its width it is a round one."""
    radius = (half ** 2 + rise ** 2) / (2 * rise)
    reach = math.asin(min(1.0, half / radius))
    return [(radius * math.sin(t), rise - radius + radius * math.cos(t)) for t in steps(-reach, reach, 2 * reach / count)]


def arched(bricks, slab, wall, depth, middle, half, spring, crown, rng, ring=0.24, count=None, faces=(True, True), out=0.03, keystone=True):
    """Makes a flat arch below a straight lintel: what fills the corners between it and the lintel at the
    height of `crown`, the soffit, and a ring of bricks or stones around it on both faces. wall is the face
    toward the room, and the opening goes `depth` deep behind it. slab makes a ring of stones, None one of
    bricks."""
    curve = [(middle + a, spring + b) for a, b in segment(half, crown - spring)]
    centre = wall(middle, spring - half, -depth / 2)
    patch(bricks, [[wall(a, b, -d) for a, b in curve] for d in steps(0.0, depth, 0.35)], lambda p: sub(centre, p), 0.72)
    for face, is_seen in zip((0.0, -depth), faces):
        if not is_seen:
            continue
        toward = wall.normal if face == 0.0 else mul(wall.normal, -1)
        rows = [[wall(a, b, face) for a, b in curve], [wall(a, crown + 0.02, face) for a, _ in curve]]
        patch(bricks, rows, toward, 0.92)
        radius = (half ** 2 + (crown - spring) ** 2) / (2 * (crown - spring))
        reach, low = math.asin(min(1.0, half / radius)), crown - radius
        long = 2 * reach * (radius + ring / 2)
        number = count or max(5, int(long / (0.34 if slab else 0.082)) | 1)
        sign = 1 if face == 0.0 else -1
        for i in range(number):
            t0, t1 = -reach + 2 * reach * i / number, -reach + 2 * reach * (i + 1) / number
            gap = (0.004 if slab else 0.0035) / radius
            key = keystone and slab and i == number // 2
            slip = rng.uniform(-0.008, 0.008)
            stone(slab or bricks, lambda t, r, c, f=face, s=sign: wall(middle + r * math.sin(t), low + r * math.cos(t), f + s * c),
                  (t0 + gap, t1 - gap), (radius - 0.012, radius + ring + slip + (0.09 if key else 0)),
                  (-0.12, out + rng.uniform(-0.007, 0.007) + (0.025 if key else 0)), mottled(rng, 0.95, 0.17), 0.012 if slab else 0.006, True)
