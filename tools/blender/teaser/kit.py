"""Geometry for the sets of the teaser, in Godot axes: x right, y up, z towards the viewer.

Every vertex carries its own normal and a UV in metres, because the materials of the teaser lay
bricks, grain and weave by UV. Masonry: u along the courses, v up. Timber: u along the grain."""

import json
import math
import os
import pathlib
import struct

import bpy
import numpy as np

ROOT = pathlib.Path(__file__).resolve().parents[3]
MODELS = ROOT / "teaser" / "models"
# With TEASER_SCENES_ONLY=1 the scripts write the scenes and leave the models as they are.
SCENES_ONLY = bool(os.environ.get("TEASER_SCENES_ONLY"))
WHITE = (1.0, 1.0, 1.0)
UP = np.array([0.0, 1.0, 0.0])


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def vec(*v):
    return np.array(v, dtype=float)


def unit(v):
    v = np.asarray(v, dtype=float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def noise(p, seed=0):
    """Smooth value noise from -1 to 1 at points (..., 3), one bump per metre."""
    p = np.asarray(p, dtype=float)
    cell = np.floor(p).astype(np.int64)
    f = p - cell
    f = f * f * (3 - 2 * f)

    def corner(dx, dy, dz):
        n = ((cell[..., 0] + dx) * 374761393 + (cell[..., 1] + dy) * 668265263
             + (cell[..., 2] + dz) * 1440662683 + seed * 1274126177) & 0xFFFFFFFF
        n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
        return ((n ^ (n >> 16)) & 0xFFFF) / 32767.5 - 1.0

    x, y, z = f[..., 0], f[..., 1], f[..., 2]
    low = (corner(0, 0, 0) * (1 - x) + corner(1, 0, 0) * x) * (1 - y) \
        + (corner(0, 1, 0) * (1 - x) + corner(1, 1, 0) * x) * y
    high = (corner(0, 0, 1) * (1 - x) + corner(1, 0, 1) * x) * (1 - y) \
        + (corner(0, 1, 1) * (1 - x) + corner(1, 1, 1) * x) * y
    return low * (1 - z) + high * z


def fbm(p, octaves=3, seed=0):
    p = np.asarray(p, dtype=float)
    total, share, reach = 0.0, 1.0, 0.0
    for i in range(octaves):
        total = total + noise(p * 2 ** i, seed + i * 17) * share
        reach += share
        share *= 0.5
    return total / reach


def frame(along, up=UP):
    """A basis whose columns are along, side and up, for boards and beams."""
    a = unit(along)
    up = np.asarray(up, dtype=float)
    if abs(a @ unit(up)) > 0.98:
        up = vec(1, 0, 0) if abs(a[0]) < 0.9 else vec(0, 0, 1)
    side = unit(np.cross(a, up))
    return np.stack([a, side, np.cross(side, a)], axis=1)


def turn_y(degrees):
    a = math.radians(degrees)
    return np.array([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]])


def turn_x(degrees):
    a = math.radians(degrees)
    return np.array([[1, 0, 0], [0, math.cos(a), -math.sin(a)], [0, math.sin(a), math.cos(a)]])


def turn_z(degrees):
    a = math.radians(degrees)
    return np.array([[math.cos(a), -math.sin(a), 0], [math.sin(a), math.cos(a), 0], [0, 0, 1]])


def tint(rng, base=WHITE, spread=0.12):
    k = 1.0 + rng.uniform(-spread, spread)
    return tuple(float(min(1.0, max(0.0, c * k * (1 + rng.uniform(-spread, spread) * 0.35)))) for c in base)


_BOXES = {}


def box_template(grain):
    """Corners, inward steps, normals and faces of a box with 24 corners, worked out once for each grain."""
    if grain in _BOXES:
        return _BOXES[grain]
    corner, inner, normal, u, v, off, key = [], [], [], [], [], [], {}
    for axis in range(3):
        a1, a2 = [a for a in (grain, (grain + 1) % 3, (grain + 2) % 3) if a != axis]
        for sign in (-1.0, 1.0):
            for c1, c2 in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                p, step, n = np.zeros(3), np.zeros(3), np.zeros(3)
                p[axis], p[a1], p[a2] = sign, c1, c2
                step[a1], step[a2] = c1, c2
                n[axis] = sign
                key[(axis, *p.astype(int))] = len(corner)
                corner.append(p)
                inner.append(step)
                normal.append(n)
                u.append([a1])
                v.append([a2])
                off.append(axis * 0.37 + (0.19 if sign > 0 else 0))
    corner, inner, normal = np.array(corner), np.array(inner), np.array(normal)
    at = corner - inner * 0.2

    def outward(f):
        c = at[list(f)]
        if np.cross(c[1] - c[0], c[2] - c[0]) @ c.mean(0) < 0:
            f = f[::-1]
        return f

    plain = [outward((4 * k, 4 * k + 1, 4 * k + 2, 4 * k + 3)) for k in range(6)]
    sloped = list(plain)
    for axis in range(3):
        a1, a2 = (axis + 1) % 3, (axis + 2) % 3
        for s1 in (-1, 1):
            for s2 in (-1, 1):
                def find(side, end):
                    p = [0, 0, 0]
                    p[axis], p[a1], p[a2] = end, s1, s2
                    return key[(side, *p)]
                sloped.append(outward((find(a1, -1), find(a1, 1), find(a2, 1), find(a2, -1))))
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                f = outward(tuple(key[(axis, sx, sy, sz)] for axis in range(3)))
                sloped.append((*f, f[2]))
    _BOXES[grain] = (corner, inner, normal, np.array(u), np.array(v), np.array(off), np.array(plain), np.array(sloped))
    return _BOXES[grain]


class Arch:
    """An opening in the unrolled surface: straight up to the spring line, then half a circle."""

    def __init__(self, s, base, half, spring):
        self.s, self.base, self.half, self.spring = s, base, half, spring

    def distance(self, s, v):
        """Metres to the edge, negative inside."""
        ds = np.abs(s - self.s)
        top = np.hypot(ds, v - self.spring) - self.half
        side = np.maximum(ds - self.half, self.base - v)
        return np.where(v > self.spring, top, side)

    def snapped(self, s, v):
        """The nearest places on the edge."""
        ds, dv = s - self.s, v - self.spring
        r = np.maximum(np.hypot(ds, dv), 1e-6)
        above = v > self.spring
        side = np.where(ds >= 0, 1.0, -1.0)
        ns = np.where(above, self.s + ds / r * self.half, self.s + side * self.half)
        nv = np.where(above, self.spring + dv / r * self.half, v)
        # Below the sill the edge is the sill itself.
        low = (~above) & (np.abs(ds) < self.half * 0.93) & (np.abs(v - self.base) < np.abs(np.abs(ds) - self.half))
        return np.where(low, s, ns), np.where(low, self.base, nv)

    def outline(self, step=0.13):
        """Points along jambs and arch, from the lower left to the lower right."""
        left = [(self.s - self.half, y) for y in np.arange(self.base, self.spring, step)]
        n = max(6, int(math.pi * self.half / step))
        arc = [(self.s - self.half * math.cos(a), self.spring + self.half * math.sin(a))
               for a in np.linspace(0, math.pi, n + 1)]
        right = [(self.s + self.half, y) for _, y in reversed(left)]
        return left, arc, right


class Batch:
    """Collects geometry by object and material and turns it into Blender meshes."""

    def __init__(self, seed=1):
        self.parts = {}
        self.origins = {}
        self.instances = []
        self.rng = np.random.default_rng(seed)

    # -- raw geometry

    def add(self, obj, mat, v, n, uv, faces, colour=WHITE, alpha=1.0):
        v = np.asarray(v, dtype=float).reshape(-1, 3)
        colour = np.asarray(colour, dtype=float)
        rgba = np.empty((len(v), 4))
        rgba[:, :3] = colour if colour.ndim == 1 else colour.reshape(-1, 3)
        rgba[:, 3] = alpha
        self.parts.setdefault(obj, {}).setdefault(mat, []).append(
            (v, np.asarray(n, dtype=float).reshape(-1, 3), np.asarray(uv, dtype=float).reshape(-1, 2),
             np.asarray(faces, dtype=np.int64), rgba))

    def grid(self, obj, mat, points, uv, flip=False, toward=None, keep=None, colour=WHITE, closed=False, alpha=1.0):
        """A smooth sheet through points (m, n, 3). Its front is where the cross product of the
        first and the second direction points, or towards the given place."""
        p = np.asarray(points, dtype=float)
        m, n = p.shape[:2]
        du, dv = np.empty_like(p), np.empty_like(p)
        du[1:-1] = p[2:] - p[:-2]
        du[0], du[-1] = p[1] - p[0], p[-1] - p[-2]
        if closed:
            du[0] = du[-1] = p[1] - p[-2]
        dv[:, 1:-1] = p[:, 2:] - p[:, :-2]
        dv[:, 0], dv[:, -1] = p[:, 1] - p[:, 0], p[:, -1] - p[:, -2]
        normal = unit(np.cross(du, dv))
        if toward is not None:
            flip = float(np.sum(normal * (np.asarray(toward, dtype=float) - p))) < 0
        if flip:
            normal = -normal
        i = np.arange((m - 1) * n).reshape(m - 1, n)[:, :-1]
        quads = np.stack([i, i + n, i + n + 1, i + 1], axis=-1)
        if keep is not None:
            quads = quads[keep]
        quads = quads.reshape(-1, 4)
        if flip:
            quads = quads[:, ::-1]
        self.add(obj, mat, p, normal, uv, quads, colour, alpha)

    def surface(self, obj, mat, place, s_range, v_range, step, toward, holes=(), uv_shift=(0.0, 0.0), colour=WHITE):
        """A wall given by place(s, v) -> points, with arched openings. s and v are metres."""
        steps = step if isinstance(step, tuple) else (step, step)
        ns = max(2, int(round((s_range[1] - s_range[0]) / steps[0])) + 1)
        nv = max(2, int(round((v_range[1] - v_range[0]) / steps[1])) + 1)
        s, v = np.meshgrid(np.linspace(*s_range, ns), np.linspace(*v_range, nv), indexing="ij")
        keep = np.ones((ns - 1, nv - 1), dtype=bool)
        for hole in holes:
            near = np.abs(hole.distance(s, v)) < 0.56 * max(steps)
            hs, hv = hole.snapped(s, v)
            s, v = np.where(near, hs, s), np.where(near, hv, v)
            cs = (s[1:, 1:] + s[:-1, :-1] + s[1:, :-1] + s[:-1, 1:]) / 4
            cv = (v[1:, 1:] + v[:-1, :-1] + v[1:, :-1] + v[:-1, 1:]) / 4
            keep &= hole.distance(cs, cv) > -0.02
        points = place(s, v)
        target = toward(s, v) if callable(toward) else toward
        self.grid(obj, mat, points, np.stack([s + uv_shift[0], v + uv_shift[1]], axis=-1),
                  toward=target, keep=keep, colour=colour)

    # -- solids

    def box(self, obj, mat, centre, size, basis=None, bevel=0.0, colour=WHITE, alpha=1.0, grain=0, uv0=None):
        """A box whose size is given along the columns of the basis. grain is the axis along which
        the timber or the course runs. With a bevel the edges are round to the eye: their slopes
        share the corners and normals of the sides."""
        h = np.asarray(size, dtype=float) / 2
        shift = self.rng.uniform(0, 40, 2) if uv0 is None else np.asarray(uv0, dtype=float)
        b = min(bevel, 0.9 * float(h.min()))
        corner, inner, normal, u, v, off, plain, sloped = box_template(grain)
        p = corner * h - inner * b
        uv = np.stack([np.take_along_axis(p, u, 1)[:, 0] + shift[0], np.take_along_axis(p, v, 1)[:, 0] + shift[1] + off], 1)
        n = normal
        if basis is not None:
            basis = np.asarray(basis, dtype=float)
            p, n = p @ basis.T, n @ basis.T
        self.add(obj, mat, p + np.asarray(centre, dtype=float), n, uv, sloped if b > 0 else plain, colour, alpha)

    def beam(self, obj, mat, a, b, width, height, up=UP, bevel=0.008, colour=None, **more):
        """A squared timber from a to b. width lies sideways, height along up."""
        a, b = np.asarray(a, dtype=float), np.asarray(b, dtype=float)
        colour = tint(self.rng) if colour is None else colour
        self.box(obj, mat, (a + b) / 2, (np.linalg.norm(b - a), width, height), frame(b - a, up), bevel, colour, **more)

    def tube(self, obj, mat, points, radius, sides=10, colour=WHITE, caps=True, closed=False):
        """A round bar, pipe or rope along points. radius may be one number for each point."""
        p = np.asarray(points, dtype=float)
        n = len(p)
        r = np.broadcast_to(np.asarray(radius, dtype=float), (n,))
        t = np.empty_like(p)
        t[1:-1] = p[2:] - p[:-2]
        t[0], t[-1] = p[1] - p[0], p[-1] - p[-2]
        t = unit(t)
        side = np.cross(t[0], UP if abs(t[0][1]) < 0.9 else vec(1, 0, 0))
        rings, normals = np.empty((n, sides + 1, 3)), np.empty((n, sides + 1, 3))
        angle = np.linspace(0, 2 * math.pi, sides + 1)
        for i in range(n):
            side = unit(side - t[i] * (side @ t[i]))
            other = np.cross(t[i], side)
            normals[i] = np.cos(angle)[:, None] * side + np.sin(angle)[:, None] * other
            rings[i] = p[i] + normals[i] * r[i]
        along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]) + self.rng.uniform(0, 20)
        around = angle * float(r.mean())
        uv = np.stack(np.broadcast_arrays(along[:, None], around[None, :]), axis=-1)
        i = np.arange((n - 1) * (sides + 1)).reshape(n - 1, sides + 1)[:, :-1]
        w = sides + 1
        quads = np.stack([i, i + 1, i + w + 1, i + w], axis=-1).reshape(-1, 4)
        self.add(obj, mat, rings, normals, uv, quads, colour)
        if caps:
            for end, sign in ((0, -1), (n - 1, 1)):
                v = np.vstack([p[end], rings[end][:-1]])
                f = [(0, 1 + k, 1 + (k + 1) % sides, 1 + (k + 1) % sides) for k in range(sides)]
                if sign < 0:
                    f = [(q[0], q[2], q[1], q[1]) for q in f]
                self.add(obj, mat, v, np.tile(t[end] * sign, (len(v), 1)),
                         np.vstack([[0, 0], np.stack([np.cos(angle[:-1]), np.sin(angle[:-1])], 1) * r[end]]), f, colour)

    def lathe(self, obj, mat, centre, profile, sides=20, basis=None, colour=WHITE, arc=(0.0, 360.0), squash=(1.0, 1.0)):
        """Turns a profile of (radius, height) around the second column of the basis. Going up the
        profile the front is outside. Sharp corners: give the point twice."""
        profile = np.asarray(profile, dtype=float)
        basis = np.eye(3) if basis is None else np.asarray(basis)
        angle = np.radians(np.linspace(arc[0], arc[1], sides + 1))
        d = np.gradient(profile, axis=0)
        same = np.linalg.norm(np.diff(profile, axis=0), axis=1) < 1e-9
        length = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(profile, axis=0), axis=1))])
        runs, start = [], 0
        for k, s in enumerate(same):
            if s:
                runs.append((start, k + 1))
                start = k + 1
        runs.append((start, len(profile)))
        for a, b in runs:
            if b - a < 2:
                continue
            q = profile[a:b]
            d = np.gradient(q, axis=0) if len(q) > 2 else np.tile(q[1] - q[0], (2, 1))
            nr, ny = d[:, 1], -d[:, 0]
            v = np.stack([q[:, 0, None] * np.cos(angle) * squash[0], np.broadcast_to(q[:, 1, None], (len(q), len(angle))),
                          -q[:, 0, None] * np.sin(angle) * squash[1]], axis=-1)
            n = np.stack([nr[:, None] * np.cos(angle), np.broadcast_to(ny[:, None], (len(q), len(angle))),
                          -nr[:, None] * np.sin(angle)], axis=-1)
            uv = np.stack(np.broadcast_arrays(angle[None, :] * float(q[:, 0].max()), length[a:b, None]), axis=-1)
            w = sides + 1
            i = np.arange((len(q) - 1) * w).reshape(len(q) - 1, w)[:, :-1]
            quads = np.stack([i, i + 1, i + w + 1, i + w], axis=-1).reshape(-1, 4)
            self.add(obj, mat, np.asarray(centre, dtype=float) + v.reshape(-1, 3) @ basis.T,
                     unit(n.reshape(-1, 3)) @ basis.T, uv, quads, colour)

    def ball(self, obj, mat, centre, radius, sides=10, colour=WHITE, squash=(1, 1, 1)):
        a = np.linspace(-math.pi / 2, math.pi / 2, max(4, sides // 2) + 1)
        basis = np.diag(np.asarray(squash, dtype=float))
        self.lathe(obj, mat, centre, np.stack([np.cos(a) * radius, np.sin(a) * radius], 1), sides, basis, colour)

    # -- masonry in single stones

    def ring(self, obj, mat, place, hole, width=0.26, proud=0.05, brick=0.085, depth=0.3, jambs=True, stone=False):
        """Bricks on end around an opening of surface(), each a piece of its own."""
        left, arc, right = hole.outline(brick if not stone else 0.34)
        jamb_step = brick if not stone else 0.34
        line = [np.array(p) for p in (left if jambs else [])]
        entries = []
        for q in line:
            entries.append((q + (0, jamb_step / 2), np.array([-1.0, 0.0]), np.array([0.0, 1.0]), jamb_step))
        for a, b in zip(arc[:-1], arc[1:]):
            a, b = np.array(a), np.array(b)
            mid = (a + b) / 2
            out = unit(mid - np.array([hole.s, hole.spring]))
            entries.append((mid, out, np.array([out[1], -out[0]]), float(np.linalg.norm(b - a)) * (1 + width / 2 / hole.half)))
        if jambs:
            for q in line:
                q = np.array([2 * hole.s - q[0], q[1]])
                entries.append((q + (0, jamb_step / 2), np.array([1.0, 0.0]), np.array([0.0, 1.0]), jamb_step))
        e = 0.01
        for k, (mid, out, along, size) in enumerate(entries):
            w = width * (1.0 if not stone else (1.25 if k % 2 else 0.85)) * self.rng.uniform(0.96, 1.03)
            c = mid + out * (w / 2)
            p = place(np.array([c[0]]), np.array([c[1]]))[0]
            po = place(np.array([c[0] + out[0] * e]), np.array([c[1] + out[1] * e]))[0] - p
            pa = place(np.array([c[0] + along[0] * e]), np.array([c[1] + along[1] * e]))[0] - p
            po, pa = unit(po), unit(pa)
            pa = unit(pa - po * (pa @ po))
            n = np.cross(po, pa)
            towards = hole.front if hasattr(hole, "front") else None
            if towards is not None and n @ (np.asarray(towards) - p) < 0:
                n = -n
                pa = -pa
            basis = np.stack([po, pa, n], axis=1)
            if np.linalg.det(basis) < 0:
                basis[:, 1] *= -1
            back = self.rng.uniform(-0.008, 0.008)
            self.box(obj, mat, p + n * (proud - depth / 2 + back), (w, size * 0.9, depth), basis, 0.006 if not stone else 0.012,
                     tint(self.rng, WHITE, 0.16), alpha=self.rng.integers(0, 128) / 255.0)

    # -- output

    def instance(self, name, source, matrix):
        """Another object with the mesh of an object of this batch. matrix is 4 x 4 in Godot axes."""
        self.instances.append((name, source, np.asarray(matrix, dtype=float)))

    def vertices(self):
        return sum(len(p[0]) for mats in self.parts.values() for pieces in mats.values() for p in pieces)

    def build(self, only_sources=()):
        """Makes the Blender objects. Objects named in only_sources serve as meshes for instances."""
        if SCENES_ONLY:
            return
        meshes = {}
        for obj, mats in self.parts.items():
            vs, ns, uvs, cols, fs, slots = [], [], [], [], [], []
            base = 0
            names = list(mats)
            for slot, mat in enumerate(names):
                for v, n, uv, f, rgba in mats[mat]:
                    vs.append(v)
                    ns.append(n)
                    uvs.append(uv)
                    cols.append(rgba)
                    fs.append(f + base)
                    slots.append(np.full(len(f), slot))
                    base += len(v)
            v, n, uv, rgba = np.vstack(vs), np.vstack(ns), np.vstack(uvs), np.vstack(cols)
            f, slot = np.vstack(fs), np.concatenate(slots)
            v = v - np.asarray(self.origins.get(obj, (0, 0, 0)), dtype=float)
            count = np.where(f[:, 2] == f[:, 3], 3, 4)
            corners = f[np.arange(4)[None, :] < count[:, None]]
            mesh = bpy.data.meshes.new(obj)
            mesh.vertices.add(len(v))
            mesh.vertices.foreach_set("co", np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1).ravel())
            mesh.loops.add(len(corners))
            mesh.loops.foreach_set("vertex_index", corners.astype(np.int32))
            mesh.polygons.add(len(f))
            mesh.polygons.foreach_set("loop_start", np.concatenate([[0], np.cumsum(count)[:-1]]).astype(np.int32))
            mesh.polygons.foreach_set("material_index", slot.astype(np.int32))
            for name in names:
                mesh.materials.append(bpy.data.materials.get(name) or bpy.data.materials.new(name))
            layer = mesh.uv_layers.new(name="UVMap")
            # glTF counts v from the top.
            uv = uv[corners]
            layer.uv.foreach_set("vector", np.stack([uv[:, 0], 1.0 - uv[:, 1]], 1).ravel())
            if np.any(rgba != 1.0):
                attribute = mesh.color_attributes.new("Color", "BYTE_COLOR", "POINT")
                attribute.data.foreach_set("color", rgba.ravel())
                mesh.color_attributes.active_color = attribute
            mesh.update(calc_edges=True)
            mesh.normals_split_custom_set_from_vertices(np.stack([n[:, 0], -n[:, 2], n[:, 1]], 1))
            meshes[obj] = mesh
            if obj not in only_sources:
                o = bpy.data.objects.new(obj, mesh)
                p = self.origins.get(obj, (0, 0, 0))
                o.location = (p[0], -p[2], p[1])
                bpy.context.scene.collection.objects.link(o)
        from mathutils import Matrix
        swap = np.array([[1, 0, 0, 0], [0, 0, -1, 0], [0, 1, 0, 0], [0, 0, 0, 1]], dtype=float)
        for name, source, matrix in self.instances:
            o = bpy.data.objects.new(name, meshes[source])
            o.matrix_world = Matrix((swap @ matrix @ swap.T).tolist())
            bpy.context.scene.collection.objects.link(o)


def place_matrix(position, basis=None):
    m = np.eye(4)
    m[:3, 3] = position
    if basis is not None:
        m[:3, :3] = basis
    return m


def export(filename):
    if SCENES_ONLY:
        return
    MODELS.mkdir(parents=True, exist_ok=True)
    path = MODELS / filename
    bpy.ops.export_scene.gltf(
        filepath=str(path), export_format="GLB", export_yup=True, export_apply=False,
        export_animations=False, export_vertex_color="ACTIVE", export_cameras=False, export_lights=False)
    shrink(path)
    print(f"[teaser] wrote teaser/models/{filename}, {path.stat().st_size / 1e6:.2f} MB")


def shrink(path):
    """Stores normals and colours as bytes and indices as short as they can be. Halves the file."""
    data = path.read_bytes()
    size = struct.unpack("<I", data[12:16])[0]
    head = json.loads(data[20:20 + size])
    body = data[20 + size + 8:]
    kinds = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
    wide = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
    uses = {}
    for mesh in head.get("meshes", []):
        for part in mesh["primitives"]:
            uses[part["indices"]] = "INDEX"
            for name, index in part["attributes"].items():
                uses[index] = name
    out, views = bytearray(), []
    for index, accessor in enumerate(head["accessors"]):
        view = head["bufferViews"][accessor["bufferView"]]
        start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
        n = accessor["count"] * wide[accessor["type"]]
        a = np.frombuffer(body, kinds[accessor["componentType"]], n, start).reshape(accessor["count"], -1)
        use = uses.get(index, "")
        entry = {"buffer": 0}
        if use == "NORMAL":
            a = np.concatenate([np.round(np.clip(a, -1, 1) * 127), np.zeros((len(a), 1))], 1).astype(np.int8)
            accessor.update(componentType=5120, normalized=True)
            entry["byteStride"] = 4
        elif use.startswith("COLOR"):
            top = 65535.0 if a.dtype == np.uint16 else (255.0 if a.dtype == np.uint8 else 1.0)
            a = np.round(np.clip(a / top, 0, 1) * 255).astype(np.uint8)
            if a.shape[1] == 3:
                a = np.concatenate([a, np.full((len(a), 1), 255, np.uint8)], 1)
            accessor.update(componentType=5121, normalized=True, type="VEC4")
        elif use == "INDEX" and a.dtype == np.uint32 and a.max() < 65535:
            a = a.astype(np.uint16)
            accessor["componentType"] = 5123
        accessor.pop("byteOffset", None)
        raw = a.tobytes()
        out += b"\0" * (-len(out) % 4)
        entry.update(byteOffset=len(out), byteLength=len(raw))
        if view.get("target"):
            entry["target"] = view["target"]
        accessor["bufferView"] = len(views)
        views.append(entry)
        out += raw
    out += b"\0" * (-len(out) % 4)
    head["bufferViews"] = views
    head["buffers"] = [{"byteLength": len(out)}]
    text = json.dumps(head, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(out)) + struct.pack("<I4s", len(text), b"JSON") + text
                     + struct.pack("<I4s", len(out), b"BIN\0") + bytes(out))
