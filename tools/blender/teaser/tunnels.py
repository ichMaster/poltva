"""Vaulted tunnels along a line, their ribs, side openings and what hangs and lies in them."""

import math

import numpy as np

import kit
from kit import Arch, WHITE, fbm, frame, place_matrix, tint, unit, vec


class Spine:
    """The middle line of a tunnel at the height 0. s is the way along it in metres. It starts
    where the first point is and leads to the last."""

    def __init__(self, points):
        p = np.asarray(points, dtype=float)
        t = np.linspace(0, len(p) - 1, 2000)
        # Catmull and Rom's curve through the points.
        i = np.clip(np.floor(t).astype(int), 0, len(p) - 2)
        f = (t - i)[:, None]
        q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
        a, b, c, d = q[i], q[i + 1], q[i + 2], q[i + 3]
        self.line = 0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f ** 2 + (3 * b - a - 3 * c + d) * f ** 3)
        step = np.linalg.norm(np.diff(self.line, axis=0), axis=1)
        self.s = np.concatenate([[0], np.cumsum(step)])
        self.length = float(self.s[-1])

    def at(self, s):
        s = np.asarray(s, dtype=float)
        p = np.stack([np.interp(s, self.s, self.line[:, k]) for k in range(3)], axis=-1)
        # Straight on beyond the ends.
        over = np.where(s < 0, s, np.where(s > self.length, s - self.length, 0.0))
        return p + self.ahead(s) * over[..., None]

    def ahead(self, s):
        s = np.clip(np.asarray(s, dtype=float), 0.2, self.length - 0.2)
        a = np.stack([np.interp(s + 0.2, self.s, self.line[:, k]) - np.interp(s - 0.2, self.s, self.line[:, k])
                      for k in range(3)], axis=-1)
        return unit(a)

    def right(self, s):
        return np.cross(self.ahead(s), kit.UP)

    def point(self, s, x=0.0, y=0.0):
        """x metres to the right of the middle and y above the ground."""
        return self.at(s) + self.right(s) * np.asarray(x, dtype=float)[..., None] + kit.UP * np.asarray(y, dtype=float)[..., None]

    def basis(self, s):
        """Right, up and back, so that -Z leads along the tunnel."""
        a = self.ahead(s)
        r = np.cross(a, kit.UP)
        return np.stack([r, kit.UP, -a], axis=1)

    def matrix(self, s, x=0.0, y=0.0):
        return place_matrix(self.point(s, x, y), self.basis(s))


class Tunnel:
    """Upright walls and a round vault: half the width, and the height at which the vault begins."""

    def __init__(self, spine, half, spring, rough=0.035, squash=1.0, seed=3):
        self.spine, self.half, self.spring, self.rough, self.squash, self.seed = spine, half, spring, rough, squash, seed
        self.crown = spring + half * math.pi / 2 * (1 + squash) / 2

    def section(self, v, inward=0.0):
        """Across and up for the way v along the wall and the vault, starting at the ground."""
        h = self.half - inward
        a = np.clip((v - self.spring) / (self.crown - self.spring), 0, 1) * math.pi / 2
        up = v > self.spring
        return np.where(up, h * np.cos(a), h), np.where(up, self.spring + (h * self.squash) * np.sin(a), v)

    def wall(self, side, inward=0.0):
        """place(s, v) for Batch.surface(). side is 1 on the right and -1 on the left."""
        def place(s, v):
            x, y = self.section(v, inward)
            p = self.spine.point(s, x * side, y)
            bulge = fbm(p * 0.55, 3, self.seed) * self.rough + fbm(p * 0.13, 2, self.seed + 5) * self.rough * 1.8
            centre = self.spine.point(s, 0 * s, np.minimum(y, self.spring))
            return p + unit(centre - p) * bulge[..., None]
        return place

    def shell(self, batch, obj, mat, s0, s1, step=0.3, holes=(), below=0.12, uv_shift=0.0):
        """Both walls with the vault. Holes are given as (side, Arch)."""
        for side in (-1, 1):
            place = self.wall(side)
            batch.surface(obj, mat, place, (s0, s1), (-below, self.crown), step,
                          lambda s, v: self.spine.point(s, 0 * s, 0 * s + min(self.spring, 1.5)),
                          [a for d, a in holes if d == side], (uv_shift + (57.3 if side > 0 else 0), 0))

    def floor(self, batch, obj, mat, s0, s1, y=-0.18, step=0.4, bumps=0.05, half=None, dish=0.0):
        half = self.half if half is None else half
        ns, nx = max(2, int((s1 - s0) / step)), max(4, int(2 * half / step))
        s, x = np.meshgrid(np.linspace(s0, s1, ns), np.linspace(-half, half, nx), indexing="ij")
        p = self.spine.point(s, x, 0 * s + y)
        p[..., 1] += fbm(p * vec(0.9, 0.9, 0.9), 3, 77) * bumps + dish * (x / half) ** 2
        batch.grid(obj, mat, p, np.stack([s, x], -1), toward=p + kit.UP)

    def rib(self, batch, obj, mat="brick", width=0.55, thick=0.2, below=0.12, steps=44, foot="stone"):
        """One arch of brick that stands out of the wall, around the origin, facing along z."""
        v = np.linspace(-below, self.crown, steps // 2 + 1)
        for side in (-1, 1):
            xo, yo = self.section(v, -0.05)
            xi, yi = self.section(v, thick)
            for z, uv_u in ((width / 2, 0.0), (-width / 2, 3.1)):
                p = np.stack([np.stack([xo * side, yo, 0 * v + z], -1), np.stack([xi * side, yi, 0 * v + z], -1)])
                uv = np.stack([np.stack([0 * v + uv_u, v], -1), np.stack([0 * v + uv_u + thick + 0.05, v], -1)])
                batch.grid(obj, mat, p, uv, toward=p + vec(0, 0, np.sign(z)))
            z = np.array([width / 2, -width / 2])
            p = np.stack([np.stack([xi * side, yi, 0 * v + k], -1) for k in z])
            uv = np.stack([np.stack([0 * v + 7 + side - k, v], -1) for k in z])
            batch.grid(obj, mat, p, uv, toward=vec(0, self.spring, 0))
            if foot:
                x0 = (self.half - thick / 2) * side
                batch.box(obj, foot, (x0, 0.12, 0), (thick + 0.16, 0.62, width + 0.12), None, 0.03, WHITE, uv0=(0.05, 0.02))
                batch.box(obj, foot, (x0, self.spring - 0.06, 0), (thick + 0.14, 0.16, width + 0.1), None, 0.025, WHITE, uv0=(0.3, 0.06))

    def side_tunnel(self, batch, obj, mat, side, arch, depth, floor_y=-0.18, slope=0.0, end=None):
        """A smaller tunnel that leads away at a right angle behind an opening of the wall."""
        base = self.spine.point(np.array([arch.s]), np.array([self.half * side]), np.array([0.0]))[0]
        out = self.spine.right(np.array([arch.s]))[0] * side
        along = self.spine.ahead(np.array([arch.s]))[0]
        n = max(3, int(depth / 0.35))
        top = arch.spring - arch.base + arch.half * math.pi / 2
        for hand in (-1, 1):
            d, v = np.meshgrid(np.linspace(-0.25, depth, n), np.linspace(0, top, 22), indexing="ij")
            rise = arch.spring - arch.base
            a = np.clip((v - rise) / arch.half, 0, math.pi / 2)
            x = np.where(v > rise, arch.half * np.cos(a), arch.half) * hand
            y = arch.base + np.where(v > rise, rise + arch.half * np.sin(a), v)
            p = base + out * d[..., None] + along * x[..., None] + kit.UP * (y + slope * d)[..., None]
            p = p + along * (fbm(p * 0.8, 2, 9) * 0.03 * np.clip(d, 0, 1))[..., None]
            middle = base + out * d[..., None] + kit.UP * (arch.base + rise * 0.8)
            batch.grid(obj, mat, p, np.stack([d + hand * 31.7, v], -1), toward=middle)
        d, x = np.meshgrid(np.linspace(-0.4, depth, n), np.linspace(-arch.half, arch.half, 6), indexing="ij")
        p = base + out * d[..., None] + along * x[..., None] + kit.UP * (max(floor_y, arch.base) + slope * np.maximum(d, 0))[..., None]
        batch.grid(obj, "mud" if arch.base < 0 else "stone", p, np.stack([d, x], -1), toward=p + kit.UP)
        if end:
            p = np.array([[base + out * depth + along * a + kit.UP * b for b in (arch.base - 0.3, arch.spring + arch.half + 0.3)]
                          for a in (-arch.half - 0.3, arch.half + 0.3)])
            batch.grid(obj, end, p, np.array([[(0, 0), (0, 3)], [(3, 0), (3, 3)]]), toward=base)
        return base, out, along


def pipe_run(batch, obj, tunnel, side, x_in, y, radius, s0, s1, mat="pipe", every=2.4, sag=0.0, sides=14, bracket=2.4, gaps=()):
    """A pipe along the wall with collars and brackets."""
    s = np.arange(s0, s1 + 0.3, 0.6)
    p = tunnel.spine.point(s, 0 * s + (tunnel.half - x_in) * side, y - sag * np.abs(np.sin(s * math.pi / bracket)))
    batch.tube(obj, mat, p, radius, sides)
    for c in np.arange(s0 + 0.5, s1, every):
        q = tunnel.spine.point(np.array([c - 0.05, c + 0.05]), np.array([1, 1]) * (tunnel.half - x_in) * side, np.array([y, y]))
        batch.tube(obj, mat, q, radius * 1.28, sides)
    for c in np.arange(s0 + 1.1, s1, bracket):
        w = tunnel.spine.point(np.array([c]), np.array([tunnel.half * side]), np.array([y - radius - 0.02]))[0]
        e = tunnel.spine.point(np.array([c]), np.array([(tunnel.half - x_in - radius * 1.4) * side]), np.array([y - radius - 0.02]))[0]
        batch.beam(obj, "rust", w, e, 0.05, 0.02)
        f = tunnel.spine.point(np.array([c]), np.array([(tunnel.half - 0.02) * side]), np.array([y - radius - 0.3]))[0]
        batch.beam(obj, "rust", e, f, 0.035, 0.015)


def cable_run(batch, obj, tunnel, side, x_in, y, s0, s1, count=3, hold=3.2, sag=0.09, radius=0.014):
    for k in range(count):
        s = np.arange(s0, s1, 0.4)
        droop = sag * (0.7 + 0.5 * batch.rng.random()) * np.abs(np.sin(s * math.pi / hold)) ** 1.0
        p = tunnel.spine.point(s, 0 * s + (tunnel.half - x_in + 0.012 * (k % 2)) * side, y - k * 0.05 - droop)
        batch.tube(obj, "iron", p, radius, 6, tint(batch.rng, (0.35, 0.33, 0.3), 0.3))


def stalactites(batch, obj, points, longest=0.5):
    """Lime that has grown down from the joints: thin cones in groups."""
    for p in points:
        for _ in range(batch.rng.integers(2, 7)):
            q = np.asarray(p) + vec(batch.rng.normal(0, 0.16), 0.03, batch.rng.normal(0, 0.16))
            length = longest * batch.rng.uniform(0.15, 1.0) ** 1.6
            r = 0.008 + length * 0.05
            t = np.linspace(0, 1, 6)
            line = q - np.outer(t, vec(0, length, 0)) + np.outer(t ** 2, vec(batch.rng.normal(0, 0.01), 0, batch.rng.normal(0, 0.01)))
            batch.tube(obj, "lime", line, r * (1 - t) ** 0.7 + 0.003, 7, caps=False)


def lime_sheet(batch, obj, place, s, v0, v1, width, toward):
    """A curtain of lime that has flowed down a wall given by place(s, v)."""
    n = 14
    a, b = np.meshgrid(np.linspace(-1, 1, 11), np.linspace(0, 1, n), indexing="ij")
    ss = s + a * width * (0.5 + 0.5 * b) * (1 + 0.25 * np.sin(b * 9 + s))
    vv = v0 + (v1 - v0) * b
    p = place(ss, vv)
    inward = unit(toward - p)
    thick = 0.075 * (1 - np.abs(a) ** 2.2) * (0.35 + 0.65 * np.sin(np.clip(b, 0.02, 1) * math.pi) ** 0.5) \
        * (0.7 + 0.5 * np.abs(np.sin(ss * 23 + np.sin(vv * 3) * 0.7))) - 0.012
    p = p + inward * thick[..., None]
    batch.grid(obj, "lime", p, np.stack([ss, vv], -1), toward=toward)


def rubble(batch, obj, points, mat="brick", size=1.0):
    """Bricks that have come down."""
    for p in points:
        basis = kit.turn_y(batch.rng.uniform(0, 360)) @ kit.turn_x(batch.rng.uniform(-25, 25)) @ kit.turn_z(batch.rng.uniform(-20, 20))
        s = np.array([0.25, 0.065, 0.12]) * size * np.array([batch.rng.choice([1, 1, 0.55]), 1, 1])
        batch.box(obj, mat, p, s, basis, 0.008, tint(batch.rng, WHITE, 0.2), alpha=batch.rng.integers(0, 128) / 255)


def planks(batch, obj, a, b, width, mat="wood", board=0.18, thick=0.04, up=kit.UP, lengthwise=False, gap=0.012, rough=0.01):
    """A floor of boards from a to b. They lie across, or along if lengthwise."""
    a, b = np.asarray(a, dtype=float), np.asarray(b, dtype=float)
    f = frame(b - a, up)
    length = float(np.linalg.norm(b - a))
    along, side, high = f[:, 0], f[:, 1], f[:, 2]
    if lengthwise:
        n = max(1, int(round(width / board)))
        for k in range(n):
            o = side * ((k + 0.5) / n - 0.5) * width + high * batch.rng.normal(0, rough * 0.6)
            e0, e1 = batch.rng.uniform(-0.05, 0.05, 2)
            batch.beam(obj, mat, a + o - along * e0, b + o + along * e1, width / n - gap, thick, high)
    else:
        n = max(1, int(round(length / board)))
        for k in range(n):
            c = a + along * ((k + 0.5) / n) * length + high * batch.rng.normal(0, rough * 0.6)
            w = width * batch.rng.uniform(0.95, 1.05) / 2
            tilt = high * batch.rng.normal(0, rough)
            batch.beam(obj, mat, c - side * w - tilt, c + side * w + tilt, length / n - gap, thick, high)
