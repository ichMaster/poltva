"""Her hair: dark brown, drawn back into a loose low bun, with many strands that have come out of it. It is made of some thousand
narrow bands, each of which figure_strands.gdshader divides into single hairs. The second number of a point says
how loose it hangs: the game lets it lag behind the head."""

import math

import numpy as np

from figures import face as shape
from figures.face import Face
from player.field import smooth, unit, vec
from teaser.people.garment import make
from teaser.people.rig import warp

COLOR = vec(0.0290, 0.0190, 0.0128)
CENTRE = vec(0.0, 1.612, 0.004)
BUN = vec(0.004, 1.598, 0.127)
# The edge of the hair by the angle from the face to the nape, in degrees and metres.
EDGE = [(0, 1.672), (20, 1.669), (38, 1.655), (52, 1.632), (66, 1.606), (74, 1.580), (84, 1.590), (92, 1.618), (104, 1.606), (116, 1.560), (135, 1.524), (180, 1.512)]


def _to_field(p):
    """Between Godot axes and those of face.py. It is its own opposite."""
    return p * np.array((1.0, 1.0, -1.0))


class Strands:
    def __init__(self, face):
        self.random = np.random.default_rng(63)
        self.skin = lambda p: shape.skin(_to_field(p), face, False)
        self.parts = []

    def on_skin(self, ways, height):
        """Points above the skin in these directions from the middle of the head."""
        flat = ways.reshape(-1, 3)
        # The rays begin on the axis of the head at the height of the place, or those to the nape would run along the neck.
        aim = CENTRE + flat * (0.090 + 0.028 * smooth(-0.45, -0.88, flat[:, 1]))[:, None]
        start = np.stack([0 * aim[:, 0], np.clip(aim[:, 1], 1.500, 1.640), np.full(len(aim), CENTRE[2])], axis=1)
        found = shape.meet(self.skin, start, unit(aim - start))
        normal = shape.outward(self.skin, found, 0.004)
        return (found + normal * np.asarray(height).reshape(-1, 1)).reshape(ways.shape), normal.reshape(ways.shape)

    def keep_out(self, points, by=0.003):
        flat = points.reshape(-1, 3).copy()
        for _ in range(3):
            d = self.skin(flat)
            near = d < by
            if near.any():
                flat[near] += shape.outward(self.skin, flat[near], 0.002) * (by - d[near])[:, None]
        return flat.reshape(points.shape)

    def add(self, points, normals, widths, loose, tone, light, name):
        """points and normals: (strands, steps, 3)."""
        way = np.gradient(points, axis=1)
        way = unit(way + 1e-9)
        normals = unit(normals - way * (normals * way).sum(axis=2, keepdims=True) + 1e-9)
        across = np.cross(way, normals)
        self.parts.append((points, normals, across, widths, loose, tone, light, name))

    # --- The parts of the hair -----------------------------------------------------------------

    def roots(self, count):
        """Places all over the hairy part of the head, more of them at its edge."""
        r = self.random
        out = []
        while len(out) < count:
            around, up = r.uniform(-180, 180), r.uniform(1.505, 1.700)
            edge = np.interp(abs(around), *zip(*EDGE)) + 0.003 * math.sin(around * 0.9) + 0.002 * math.sin(around * 2.3)
            if r.uniform() < 0.55:
                up = edge + abs(r.normal(0.0, 0.007))
            if up < edge:
                continue
            a = math.radians(around)
            # From the axis at this height to a direction from the middle of the head.
            ring = 0.074 * math.sqrt(max(1.0 - ((up - 1.628) / 0.088) ** 2, 0.02))
            place = vec(math.sin(a) * ring, up, -math.cos(a) * ring * 1.28)
            if np.linalg.norm(place - BUN) < 0.050:
                continue
            out.append(place - CENTRE)
        return unit(np.array(out))

    def paths(self, roots, steps, height, jitter=0.10):
        """From the roots over the head to the bun."""
        r = self.random
        count = len(roots)
        t = np.linspace(0.0, 1.0, steps)[None, :, None]
        end = unit(BUN - CENTRE) + r.normal(0.0, jitter, (count, 3)) * vec(1, 1, 0.2)
        # They reach the bun on the side from which they come.
        end = unit(end + roots * vec(0.24, 0.24, 0.0))[:, None, :]
        start = roots[:, None, :]
        angle = np.arccos(np.clip((start * end).sum(axis=2, keepdims=True), -0.9999, 0.9999))
        ways = (np.sin((1 - t) * angle) * start + np.sin(t * angle) * end) / np.sin(angle)
        # Hair of the front goes over the ears, not across them.
        ways = ways + vec(0, 1, 0) * 0.26 * np.sin(np.pi * t) * smooth(0.2, -0.7, start[:, :, 2:3]) * smooth(0.0, 0.5, np.abs(start[:, :, :1]))
        side = np.cross(start, end)
        side = side / np.maximum(np.linalg.norm(side, axis=2, keepdims=True), 1e-6)
        # Locks swing a little from side to side, neighbours together.
        lock = np.sin(roots[:, :1] * 17.0 + 3.0) + np.sin(roots[:, 1:2] * 23.0)
        ways = ways + side * (0.022 * np.sin(t * 5.0 + 2.0 * lock[:, :, None]) + 0.012 * np.sin(t * 11.0 + 5.0 * lock[:, :, None])) * np.sin(np.pi * t)
        ways = unit(ways)
        rise = smooth(0.0, 0.14, t[..., 0]) * (1.0 - 0.35 * smooth(0.82, 1.0, t[..., 0]))
        # Loose on the crown and behind the ears, tight above the nape.
        loft = 0.0080 * np.exp(-np.square((ways[..., 1] - 0.75) / 0.45)) * smooth(0.9, 0.0, np.abs(ways[..., 2]) - 0.1)
        high = 0.0015 + rise * (height[:, None] + loft + 0.0022 * np.sin(9.0 * roots[:, :1] + 14.0 * roots[:, 1:2] + 2.5 * t[..., 0]))
        return self.on_skin(ways, high)

    def laid(self, count=1200, steps=10):
        r = self.random
        height = 0.0035 + 0.0085 * r.uniform(size=count) ** 1.3
        points, normals = self.paths(self.roots(count), steps, height)
        t = np.linspace(0, 1, steps)
        widths = r.uniform(0.0022, 0.0050, count)[:, None] * (0.35 + 0.65 * smooth(0.0, 0.2, t)) * np.where(t > 0.9, 0.8, 1.0)
        light = np.clip((height[:, None] - 0.002) / 0.008, 0.25, 1.0) * np.ones(steps)
        self.add(points, normals, widths, np.zeros((count, steps)), self.tones(count), light, "laid")

    def stray(self, count=330, steps=7):
        """Single hairs that stand off the head in low arcs."""
        r = self.random
        points, normals = self.paths(self.roots(count), 24, np.full(count, 0.010), 0.16)
        first = r.uniform(0.0, 0.55, count)
        last = np.minimum(first + r.uniform(0.2, 0.5, count), 1.0)
        s = np.linspace(0, 1, steps)
        at = (first[:, None] + (last - first)[:, None] * s) * 23
        low = np.minimum(at.astype(int), 22)
        share = (at - low)[..., None]
        row = np.arange(count)[:, None]
        p = points[row, low] * (1 - share) + points[row, low + 1] * share
        n = normals[row, low] * (1 - share) + normals[row, low + 1] * share
        open_end = r.uniform(size=count) < 0.45
        arc = np.where(open_end[:, None], s ** 1.6, np.sin(np.pi * s))
        p = p + n * (r.uniform(0.003, 0.017, count)[:, None] * arc)[..., None] + (r.normal(0.0, 0.006, (count, 1, 3)) * (s ** 2)[None, :, None])
        widths = r.uniform(0.0004, 0.0011, count)[:, None] * (1.0 - 0.75 * s)
        self.add(p, n, widths, 0.25 * arc, self.tones(count), np.ones((count, steps)), "stray")

    def bun(self, count=430, steps=14):
        """Turns around an axis that points back, wound over each other and none of them round."""
        r = self.random
        s = np.linspace(0, 1, steps)[None, :]
        a = r.uniform(0, 2 * math.pi, count)[:, None] + s * r.uniform(1.3, 3.6, count)[:, None] * 1.0
        b = r.uniform(-0.6, math.pi + 0.6, count)[:, None] + s * r.normal(0.60, 0.70, count)[:, None]
        thick = 0.0192 * r.uniform(0.80, 1.12, count)[:, None] * (1.0 + 0.10 * np.sin(3 * a + 1.0))
        big = 0.0185 * (1.0 + 0.10 * np.sin(2 * a + 0.5))
        out = big + thick * np.cos(b)
        points = np.stack([out * np.cos(a) * 1.05, out * np.sin(a) * 0.98 - 0.004 * (1 - np.sin(a)), thick * np.sin(b) * 1.15], axis=2)
        points += (0.0024 * np.sin(4 * a + 9 * r.uniform(size=(count, 1))))[..., None] * vec(0.4, 0.4, 1.0)
        normals = np.stack([np.cos(b) * np.cos(a), np.cos(b) * np.sin(a), np.sin(b)], axis=2)
        lean = math.radians(-14.0)
        turn = np.array([[1, 0, 0], [0, math.cos(lean), -math.sin(lean)], [0, math.sin(lean), math.cos(lean)]])
        points, normals = points @ turn.T + BUN, normals @ turn.T
        ends = np.minimum(smooth(0.0, 0.12, s), smooth(1.0, 0.88, s))
        widths = r.uniform(0.0024, 0.0050, count)[:, None] * (0.4 + 0.6 * ends)
        light = np.clip(0.30 + 0.75 * (thick / 0.0195) ** 3 * (0.55 + 0.45 * np.sin(b)), 0.2, 1.0)
        self.add(points, normals, widths, np.full((count, steps), 0.10), self.tones(count), light, "bun")

    def hanging(self, starts, out, long, steps, widths, stiff, wave, name, least=0.0):
        """Strands that leave the head in a direction and then hang down."""
        r = self.random
        count = len(starts)
        s = np.linspace(0, 1, steps)
        down = np.zeros((count, steps, 3))
        way = out.copy()
        place = starts.copy()
        step = (long / (steps - 1))[:, None]
        phase = r.uniform(0, 2 * math.pi, (count, 3))
        for i in range(steps):
            down[:, i] = place
            way = unit(way + vec(0, -1, 0) * (1.0 - stiff)[:, None] * 0.9 + wave[:, None] * np.sin(s[i] * vec(9.0, 5.0, 7.0) + phase))
            place = place + way * step
        points = self.keep_out(down)
        # A half of them shows its flat side to somebody behind, the others to the side.
        face_way = np.where(r.uniform(size=(count, 1)) < 0.6, 1.0, 0.0) * vec(0.2, 0.1, 1.0) + r.normal(0.0, 0.5, (count, 3))
        normals = np.tile(unit(face_way)[:, None, :], (1, steps, 1))
        loose = least + (1.0 - least) * s ** 1.5 * np.clip(long / 0.15, 0.25, 1.0)[:, None]
        self.add(points, normals, widths[:, None] * (1.0 - 0.80 * s ** 1.5), loose, self.tones(count), np.ones((count, steps)), name)

    def loose(self):
        r = self.random
        # At the temples and before the ears.
        count = 52
        side = np.where(np.arange(count) % 2 == 0, 1.0, -1.0)
        around = np.radians(r.uniform(30, 84, count)) * side
        height = np.interp(np.degrees(np.abs(around)), *zip(*EDGE)) + r.uniform(-0.002, 0.012, count)
        ways = unit(np.stack([np.sin(around) * 0.080, height - CENTRE[1], -np.cos(around) * 0.095], axis=1))
        starts, normals = self.on_skin(ways[:, None, :], np.full(count, 0.004))
        starts, normals = starts[:, 0], normals[:, 0]
        out = unit(normals * 0.5 + vec(0, -0.25, 0) + np.stack([side * 0.1, 0 * side, r.normal(0, 0.35, count)], axis=1))
        self.hanging(starts, out, r.uniform(0.05, 0.150, count), 11, r.uniform(0.0007, 0.0022, count), r.uniform(0.15, 0.42, count), r.uniform(0.05, 0.15, count), "temple")
        # Short ones on the nape.
        count = 140
        around = np.radians(r.uniform(112, 180, count)) * np.where(np.arange(count) % 2 == 0, 1.0, -1.0)
        height = np.interp(np.degrees(np.abs(around)), *zip(*EDGE)) + r.uniform(-0.006, 0.010, count)
        starts, normals = self.on_skin(unit(np.stack([np.sin(around) * 0.056, height - CENTRE[1], -np.cos(around) * 0.076], axis=1))[:, None, :], np.full(count, 0.002))
        self.hanging(starts[:, 0], unit(normals[:, 0] + r.normal(0, 0.35, (count, 3))), r.uniform(0.018, 0.085, count), 7, r.uniform(0.0006, 0.0020, count),
                     r.uniform(0.55, 0.85, count), r.uniform(0.05, 0.22, count), "nape")
        # Ends that stick out of the bun, and some that fall from it.
        count = 180
        way = unit(r.normal(0.0, 1.0, (count, 3)) * vec(1.0, 1.0, 0.7) + vec(0, -0.10, 0.35))
        starts = BUN + way * vec(0.036, 0.034, 0.018)
        out = unit(way + np.cross(way, vec(0, 0, 1)) * r.normal(0.0, 0.9, (count, 1)))
        self.hanging(starts, out, 0.016 + 0.070 * r.uniform(size=count) ** 1.8, 9, r.uniform(0.0006, 0.0022, count), r.uniform(0.60, 0.95, count), r.uniform(0.05, 0.20, count), "ends", 0.12)

    def tones(self, count):
        r = self.random
        tone = COLOR * r.uniform(0.62, 1.55, count)[:, None]
        # Some of it is a little red, some is bleached.
        return tone * (1.0 + r.uniform(0.0, 0.30, count)[:, None] * vec(0.7, 0.35, 0.10))

    # --- The mesh -------------------------------------------------------------------------------

    def build(self, measures, bones, armature):
        points, faces, normals, colors, uv, uv2 = [], [], [], [], [], []
        base = 0
        for p, n, across, widths, loose, tone, light, name in self.parts:
            count, steps = p.shape[:2]
            long = np.concatenate([np.zeros((count, 1)), np.cumsum(np.linalg.norm(np.diff(p, axis=1), axis=2), axis=1)], axis=1)
            shift = self.random.uniform(0.0, 1.0, (count, 1))
            for side in (-1.0, 1.0):
                points.append((p + across * (widths * side / 2)[..., None]).reshape(-1, 3))
                # Bent as if the band were round.
                normals.append(unit(n + across * 0.75 * side).reshape(-1, 3))
                colors.append(np.concatenate([np.sqrt(np.clip(np.repeat(tone, steps, axis=0) * 4.0, 0, 1)), light.reshape(-1, 1)], axis=1))
                uv.append(np.stack([(shift * 7.0 + widths.max(axis=1, keepdims=True) * side / 2 * 100.0 * np.ones(steps)).ravel(), (long + shift).ravel()], axis=1))
                uv2.append(np.stack([loose.ravel(), np.full(count * steps, 0.5 + 0.5 * side)], axis=1))
            own = np.arange(count * steps).reshape(count, steps) + base
            other = own + count * steps
            faces.append(np.stack([own[:, :-1], other[:, :-1], other[:, 1:], own[:, 1:]], axis=2).reshape(-1, 4))
            base += 2 * count * steps
        points = np.concatenate(points)
        shares = {"head": np.ones(len(points))}
        placed = warp(points, shares, measures, bones)
        make("strands", placed, np.concatenate(faces), np.concatenate(normals), np.concatenate(colors), np.concatenate(uv), np.concatenate(uv2), "her_hair", shares, armature)


def add_ground(head, face):
    """What lies below the bands: a dark cap, and a dark ball in the bun."""
    from figures.hair import add_hair
    add_hair(head, face, tuple(COLOR * 0.45), line=[(a, y + 0.004) for a, y in EDGE], thick=0.0045, strands=34)
    around, rows = 20, 10
    ball = np.array([(math.cos(b) * math.cos(a), math.cos(b) * math.sin(a), math.sin(b)) for b in np.linspace(-1.5, 1.5, rows) for a in np.arange(around) * 2 * math.pi / around])
    faces = [(r * around + i, r * around + (i + 1) % around, (r + 1) * around + (i + 1) % around, (r + 1) * around + i) for r in range(rows - 1) for i in range(around)]
    head.add(BUN + ball * vec(0.031, 0.030, 0.017), faces, "hair", lambda p: {"head": 1.0}, tuple(COLOR * 0.30), normals=ball)


def build(her, armature, face=Face()):
    from teaser.people.heroine import BONES, MEASURES
    strands = Strands(face)
    strands.laid()
    strands.bun()
    strands.stray()
    strands.loose()
    strands.build(MEASURES, BONES, armature)
