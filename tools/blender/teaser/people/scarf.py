"""A headscarf that is tied under the chin, taken out of a distance field: it lies on the crown, folds run from the knot up the
cheeks, and one corner hangs over the nape. Points are those of figures/face.py: x, y up and f forward."""

import math

import numpy as np

from figures import face as shape
from figures.hats import drape_weight
from player.field import ellipsoid, join, noise, settle, slope, smooth, surface, unit, vec
from teaser.people.garment import shade, tree_of

BACK = np.array((1.0, 1.0, -1.0))


class Scarf:
    def __init__(self, face, *, loose=0.007, folds=0.008, seed=1, up=1.660, wide=0.0605, heavy=0.0):
        """loose and folds: how far the cloth stands off, in metres. up: how high it begins above the brow. heavy: how much
        thicker the cloth of a woollen shawl is."""
        self.face, self.loose, self.folds, self.seed, self.wide, self.heavy = face, loose, folds, seed, wide, heavy
        self.low = 1.4865 - face.long
        self.middle, self.high = (up + self.low) / 2, (up - self.low) / 2
        self.knot = None

    def opening(self, p):
        """1 at the edge around the face, less inside of it."""
        # It is pointed below and round above.
        narrow = 1.0 - 0.27 * smooth(self.middle + 0.01, self.low, p[:, 1])
        return np.hypot(p[:, 0] / (self.wide * narrow), (p[:, 1] - self.middle) / self.high) + 9.0 * (p[:, 2] < 0.0)

    def head(self, p):
        d = shape.skin(p, self.face, False)
        d = shape.join(d, shape.chain(p, [(0, 1.548, 0.004), (0, 1.480, 0.012)], [0.0735, 0.0660]), 0.022)
        return shape.join(d, shape.chain(p, [(0, 1.480, 0.004), (0, 1.395, -0.014)], [0.0660, 0.100]), 0.035)

    def cloth(self, p):
        x, y, f = p[:, 0], p[:, 1], p[:, 2]
        d = self.head(p) - self.loose - self.heavy
        # The way from the knot up beside the face and over the crown.
        knot = vec(0.0, 1.462, 0.080)
        q = p - knot
        turn = np.arctan2(np.abs(x) + 0.004, q[:, 1] + 0.35 * np.maximum(-q[:, 2], 0.0) + 0.020)
        far = np.linalg.norm(q, axis=1)
        fan = np.stack([turn * 0.10, np.sign(x) * 0.5 + far * 0.10, far * 0.12], axis=1)
        run = (1.0 - np.abs(noise(fan, np.array((0.021, 0.30, 0.05)), self.seed))) ** 2.0
        strong = smooth(0.0, 0.05, far) * (1.0 - 0.62 * smooth(1.600, 1.690, y)) * smooth(0.040, -0.010, f - 0.04)
        d -= self.folds * (0.35 + strong) * (run - 0.42)
        # Behind, the cloth sags across.
        sag = (1.0 - np.abs(noise(np.stack([x, y - 1.6 * x * x / 0.1, 0 * f], axis=1), np.array((0.16, 0.030, 1.0)), self.seed + 5))) ** 2.0
        d -= 0.75 * self.folds * smooth(0.010, -0.050, f) * smooth(1.66, 1.56, y) * (sag - 0.42)
        # The corner that lies on the back.
        down = np.clip((1.500 - y) / 0.155, 0.0, 1.0)
        half = 0.108 * (1.0 - down) ** 0.85
        flap = np.maximum(np.abs(f + 0.078 + 0.048 * down + 0.10 * np.square(x) / 0.1 * -0.5) - 0.0042, np.maximum(np.abs(x) - half, np.maximum(1.345 - y, y - 1.520)))
        d = join(d, flap, 0.012)
        return np.maximum(d, 1.408 - y) if not self.heavy else np.maximum(d, 1.400 - y)

    def body(self, p):
        """The cloth with the hole for the face. It is filled down to the skin: a thin sheet would need far more points."""
        cloth, o = self.cloth(p), self.opening(p)
        d = np.maximum(cloth, (1.0 - o) * 0.055)
        # The edge is turned in twice, which makes it thick.
        rim = np.hypot((o - 1.02) * 0.055, cloth + 0.0010) - 0.0042 - 0.4 * self.heavy
        return join(d, np.where(o < 5.0, rim, 1.0), 0.0045)

    def tied(self, p):
        if self.knot is None:
            spot = shape.meet(lambda q: self.cloth(q), np.array([(0.0, 1.463, 0.0)]), np.array([(0.0, 0.0, 1.0)]))[0]
            self.knot = spot + vec(0.002, 0.0, 0.004)
        k = self.knot
        d = ellipsoid(p, k, np.eye(3), vec(0.0175, 0.0125, 0.0120))
        d = join(d, ellipsoid(p, k + vec(-0.004, 0.003, 0.006), np.eye(3), vec(0.0095, 0.0145, 0.0085)), 0.003)
        for side, long, turn, out in ((1.0, 0.105, 0.42, 0.012), (-1.0, 0.086, 0.55, 0.018)):
            way = unit(vec(side * turn, -1.0, 0.22))
            across = unit(vec(1.0, side * turn, 0.35 * side))
            across = unit(across - way * (across @ way))
            q = p - k - vec(side * 0.007, -0.004, 0.0)
            s, u, v = q @ way, q @ across, q @ np.cross(way, across)
            t = np.clip(s / long, 0.0, 1.0)
            half = 0.0065 + 0.0205 * np.sin(np.minimum(t * 1.35, 1.0) * math.pi / 2)
            bend = 0.0045 * np.cos(u * 230.0 + 5.0 * t) * t + out * np.sin(t * 2.4) * -0.4
            # The end is cut slantwise.
            end = np.maximum(np.maximum(np.abs(v - bend) - 0.0032, np.abs(u) - half), np.maximum(-s - 0.004, s - long - 0.45 * u * side))
            d = join(d, end, 0.005)
        return d

    def add(self, body, color, slot="laundry", border=None):
        color = np.array(color, dtype=float)
        whole = lambda p: np.minimum(self.body(p), self.tied(p))
        points, faces = surface(whole, (-0.140, 1.338, -0.165), (0.140, 1.765, 0.150), 0.0058)
        points = settle(whole, points)
        normals = slope(whole, points, 5e-4)
        air = shade(points, normals, [tree_of(points, faces)], 0.06, 0.30, 0.0015)
        o = self.opening(points)
        colors = np.tile(color, (len(points), 1)) * (0.94 + 0.12 * noise(points, 0.03, self.seed + 9))[:, None]
        if border is not None:
            # A woven band along the edge and a thin line beside it, and the same on the corner behind and on the ends.
            band = smooth(1.045, 1.060, o) * smooth(1.215, 1.200, o) + smooth(1.245, 1.255, o) * smooth(1.300, 1.290, o)
            down = np.clip((1.500 - points[:, 1]) / 0.155, 0.0, 1.0)
            inside = 0.108 * (1.0 - down) ** 0.85 - np.abs(points[:, 0])
            band += (points[:, 2] < -0.085) * (points[:, 1] < 1.48) * smooth(0.006, 0.008, inside) * smooth(0.021, 0.019, inside)
            band = np.clip(band, 0.0, 1.0)[:, None]
            colors = colors * (1 - band) + band * np.array(border, dtype=float)
        colors *= air[:, None]
        around = np.arctan2(points[:, 0], points[:, 2])
        places = np.stack([around * 0.10, points[:, 1] - 0.9 * np.hypot(points[:, 0], points[:, 2])], axis=1)
        body.add(points * BACK, [tuple(int(i) for i in f[::-1]) for f in faces], slot, drape_weight, colors, normals=normals * BACK, places=places, period=0.2 * math.pi)

    def covers(self, p):
        """Points of the head that cannot be seen below the cloth."""
        return (self.opening(p) > 1.16) & (p[:, 1] > 1.44)
