"""Myroslava, after menu/poster.jpg. She is only seen from behind and from the side: a short olive work jacket with a yoke
and a patch on the back, its sleeves rolled up, a wide belt, dark trousers with pockets on the thighs, rubber boots, and
knitted gloves without fingertips. The hair is in heroine_hair.py and the hands are in heroine_hands.py."""

import math

import numpy as np

from figures.face import Face
from figures.head import add_ear, add_head
from player.field import cone, ellipsoid, join, noise, oval_cone, settle, slope, smooth, surface, unit, vec
from teaser.people import heroine_hair, heroine_hands
from teaser.people.film_body import FilmBody
from teaser.people.garment import Spread, four, make, shade, tree_of, two_ways
from teaser.people.rig import RIG, Measures, finger_bones, joints

MEASURES = Measures(shoulders=0.90, girth=0.90, depth=0.92, arms=0.985, head=0.955, neck=1.15, hips=0.98)
BONES = RIG | finger_bones()
# Colours as light.
OLIVE, OLIVE_DARK = vec(0.066, 0.067, 0.041), vec(0.038, 0.037, 0.026)
TROUSERS = vec(0.037, 0.033, 0.027)
LEATHER, BRASS = vec(0.070, 0.038, 0.021), vec(0.42, 0.29, 0.12)
RUBBER = vec(0.016, 0.016, 0.017)
BELT_Y = 1.022


def ridges(p, size, seed):
    """From 0 to 1: sharp crests with wide hollows, as folds of heavy cloth."""
    return (1.0 - np.abs(noise(p, np.asarray(size), seed))) ** 2.4


def soft_ridges(p, size, seed):
    """The same without edges."""
    return (1.0 - np.square(noise(p, np.asarray(size), seed))) ** 3.0


def cut_off(a, b, k):
    """What lies in both bodies, with a rounded edge."""
    return -join(-a, -b, k)


def gauss(x, width):
    return np.exp(-np.square(x / width))


def stored(near):
    """The distance to a seam as the shader reads it: 0.5 on the seam, and a side for each side of it."""
    return np.clip(0.5 + near / 0.05, 0.0, 1.0)


def mirrored(p):
    return p * np.array((-1.0, 1.0, 1.0))


class Her:
    def __init__(self):
        self.places = joints(MEASURES, BONES)
        self.spread = Spread(self.places)
        at = self.spread.at
        self.shoulder, self.elbow, self.wrist = at["upper_arm_r"], at["forearm_r"], at["hand_r"]
        self.hip, self.knee, self.ankle = at["thigh_r"], at["shin_r"], at["foot_r"]
        self.upper = unit(self.elbow - self.shoulder)
        self.fore = unit(self.wrist - self.elbow)
        self.shin = unit(self.ankle - self.knee)
        self.thigh = unit(self.knee - self.hip)
        # The sleeve is rolled up to here, below the elbow.
        self.cuff_end = self.elbow + self.fore * 0.062

    # --- The jacket --------------------------------------------------------------------------

    def sleeve_place(self, p):
        """Metres along the arm from the shoulder, and the angle around it: 0 on the side of the back of the hand."""
        along = (p - self.shoulder) @ self.upper
        lower = (p - self.elbow) @ self.fore
        long = np.linalg.norm(self.elbow - self.shoulder)
        below = along > long
        s = np.where(below, long + np.maximum(lower, 0.0), along)
        axis = np.where(below[:, None], self.fore, self.upper)
        middle = np.where(below[:, None], self.elbow + np.maximum(lower, 0.0)[:, None] * self.fore, self.shoulder + along[:, None] * self.upper)
        out = p - middle
        up = unit(np.cross(axis, vec(0.0, 0.0, -1.0)))
        ahead = np.cross(up, axis)
        return s, np.arctan2((out * ahead).sum(axis=1), (out * up).sum(axis=1)), out

    def arm(self, p):
        """One sleeve, on the right side."""
        s, around, _ = self.sleeve_place(p)
        long = np.linalg.norm(self.elbow - self.shoulder)
        d = join(cone(p, self.shoulder + self.upper * 0.01, self.elbow, 0.0575, 0.0510), cone(p, self.elbow, self.cuff_end, 0.0510, 0.0500), 0.02)
        ring = np.stack([np.cos(around) * 0.05, np.sin(around) * 0.05, s], axis=1)
        # Folds that run round the arm at the elbow and slanted above it.
        slanted = ring.copy()
        slanted[:, 2] += ring[:, 0] * 0.55
        near = smooth(0.06, long - 0.02, s)
        d -= 0.0125 * near * (ridges(slanted, (0.075, 0.075, 0.034), 3) - 0.42)
        d -= 0.0055 * (1.0 - near) * (ridges(slanted, (0.09, 0.09, 0.075), 4) - 0.4)
        # Rolled up twice: a thick band with the edge of the roll in it.
        lower = (p - self.elbow) @ self.fore
        roll = cone(p, self.cuff_end - self.fore * 0.058, self.cuff_end, 0.0548, 0.0560)
        roll -= 0.0045 * (ridges(ring, (0.055, 0.055, 0.030), 9) - 0.4)
        cut = (np.abs(lower - (0.062 - 0.030)) - 0.031 + 0.0025 * noise(ring, 0.05, 11))
        roll = cut_off(roll, cut, 0.007)
        inner_roll = np.maximum(cone(p, self.cuff_end - self.fore * 0.03, self.cuff_end + self.fore * 0.01, 0.0520, 0.0525),
                                np.abs(lower - 0.040) - 0.031)
        d = np.maximum(d, lower - 0.050)
        d = join(d, join(roll, inner_roll, 0.002), 0.004)
        # The opening is hollow.
        hole = np.maximum(cone(p, self.elbow, self.cuff_end + self.fore * 0.05, 0.0420, 0.0445), 0.022 - lower)
        return np.maximum(d, -hole)

    def trunk(self, p):
        x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
        q = np.stack([x, y, z], axis=1)
        d = oval_cone(p, vec(0, 1.075, 0.004), vec(0, 1.255, 0.002), vec(1, 0, 0), 0.1500, 0.1600, 0.72)
        d = join(d, oval_cone(p, vec(0, 1.255, 0.002), vec(0, 1.395, 0.008), vec(1, 0, 0), 0.1600, 0.1060, 0.70), 0.05)
        # Up to the collar.
        d = join(d, oval_cone(p, vec(0, 1.380, 0.008), vec(0, 1.452, 0.007), vec(1, 0, 0), 0.1090, 0.0800, 0.73), 0.02)
        d = join(d, oval_cone(p, vec(0, 1.02, 0.004), vec(0, 1.075, 0.004), vec(1, 0, 0), 0.1300, 0.1480, 0.74), 0.02)
        shoulder = self.spread.rest["upper_arm_r"]
        d = join(d, cone(q, vec(0.045, 1.432, 0.012), vec(shoulder[0] - 0.008, 1.388, 0.006), 0.044, 0.0560), 0.035)
        d = join(d, ellipsoid(q, vec(0.066, 1.268, -0.074), np.eye(3), vec(0.066, 0.068, 0.050)), 0.045)
        d = join(d, ellipsoid(q, vec(0.078, 1.300, 0.066), np.eye(3), vec(0.066, 0.092, 0.044)), 0.045)
        # The hollow along the spine.
        d += 0.0065 * gauss(p[:, 0], 0.028) * smooth(0.04, 0.09, z) * smooth(1.06, 1.16, y) * smooth(1.40, 1.32, y)
        around = np.arctan2(p[:, 0], z)
        ring = np.stack([np.sin(around) * 0.14, y, np.cos(around) * 0.14], axis=1)
        # The cloth sags over the belt, and is pulled from the shoulder blades down to the sides.
        sags = gauss(y - 1.078, 0.038)
        d -= 0.0165 * sags * (ridges(ring, (0.050, 0.030, 0.050), 21) - 0.22)
        slanted = ring.copy()
        slanted[:, 1] += 0.55 * np.abs(ring[:, 0])
        middle = smooth(1.08, 1.15, y) * smooth(1.37, 1.27, y)
        d -= 0.0105 * middle * (ridges(slanted, (0.085, 0.055, 0.085), 22) - 0.42)
        long = ring * vec(1.0, 0.35, 1.0)
        d -= 0.0060 * middle * (ridges(long, (0.050, 0.055, 0.050), 23) - 0.42)
        return d

    def jacket(self, p):
        right = np.where(p[:, :1] >= 0, p, mirrored(p))
        d = join(self.trunk(p), self.arm(right), 0.024)
        # The hole for the neck, and a flat end below the belt.
        neck = oval_cone(p, vec(0, 1.36, 0.012), vec(0, 1.52, -0.004), vec(1, 0, 0), 0.054, 0.056, 0.94)
        d = np.maximum(d, -np.maximum(neck, 1.405 - p[:, 1]))
        d = np.maximum(d, 1.012 - p[:, 1])
        return d + self.sewn(p)[0]

    def patch(self, p):
        """The square on the back: how far a place is outside of it."""
        q = p[:, :2] - vec(0.030, 1.262)
        a = 0.05
        u, v = q[:, 0] * math.cos(a) + q[:, 1] * math.sin(a), -q[:, 0] * math.sin(a) + q[:, 1] * math.cos(a)
        return np.where(p[:, 2] > 0.02, np.maximum(np.abs(u) - 0.052, np.abs(v) - 0.069), 1.0), u, v

    def sewn(self, p):
        """What seams and patches change: how far they draw the cloth in, the distance to the nearest seam, and the way along
        it."""
        right = np.where(p[:, :1] >= 0, p, mirrored(p))
        x, y, z = right[:, 0], p[:, 1], p[:, 2]
        depth = np.zeros(len(p))
        near, along = np.full(len(p), 0.05), y.copy()

        def seam(distance, way, valid):
            nonlocal near, along
            closer = valid & (np.abs(distance) < np.abs(near))
            near = np.where(closer, distance, near)
            along = np.where(closer, way, along)

        s, around, _ = self.sleeve_place(right)
        in_arm = s > -0.02
        on_trunk = x < self.shoulder[0] - 0.004
        yoke = y - (1.338 + 0.010 * np.cos(p[:, 0] * 11.0))
        seam(yoke, p[:, 0], (z > 0.0) & on_trunk)
        # The sleeve is set in along a plane through the shoulder.
        armhole = (right - self.shoulder) @ unit(vec(0.90, 0.10, 0.0)) + 0.012
        seam(armhole, y + z, (y > 1.24) & (np.abs(z) < 0.14))
        side = np.abs(np.arctan2(z, x)) * 0.15
        seam(side, y, on_trunk & (y < 1.27))
        seam((around - 2.6) * 0.05, s, in_arm & ~on_trunk & (s < 0.30))
        # Two long seams from the yoke to the belt.
        seam(x - 0.082 + 0.10 * (1.338 - y) * 0.3, y, (z > 0.03) & (y < 1.335))
        depth += 0.0026 * gauss(near, 0.0078)
        square, u, v = self.patch(p)
        depth -= 0.0024 * smooth(0.0015, -0.0015, square)
        edge = square + 0.004
        closer = np.abs(edge) < np.abs(near)
        near, along = np.where(closer, edge, near), np.where(closer, u + v, along)
        # The front: an edge with buttons, and two pockets on the breast.
        front = z < -0.03
        depth -= 0.0030 * smooth(0.0190, 0.0170, np.abs(p[:, 0] - 0.004)) * front
        seam(np.abs(p[:, 0] - 0.004) - 0.0140, y, front)
        pocket = np.maximum(np.abs(x - 0.072) - 0.043, np.abs(y - 1.270) - 0.052)
        flap = np.maximum(np.abs(x - 0.072) - 0.046, np.abs(y - 1.309) - 0.019)
        depth -= front * (0.0035 * smooth(0.0015, -0.0015, pocket) + 0.0030 * smooth(0.0015, -0.0015, flap))
        return depth, near, along

    def jacket_shares(self, p):
        right = np.where(p[:, :1] >= 0, p, mirrored(p))
        y = p[:, 1]
        s, _, _ = self.sleeve_place(right)
        near_arm, near_trunk = self.arm(right), self.trunk(p)
        pull = np.clip((near_trunk - near_arm) / 0.030, -12.0, 12.0)
        arm = 1.0 / (1.0 + np.exp(-pull * 1.6)) * smooth(-0.060, 0.045, s)
        arm = np.maximum(arm, smooth(0.07, 0.11, s) * smooth(self.shoulder[0] + 0.01, self.shoulder[0] + 0.05, right[:, 0]))
        long = np.linalg.norm(self.elbow - self.shoulder)
        fore = smooth(long - 0.055, long + 0.050, s) * arm
        is_right = p[:, 0] >= 0
        rest = 1.0 - arm
        chest = smooth(1.12, 1.27, y)
        pelvis = smooth(1.10, 0.99, y)
        spine = 1.0 - chest - pelvis
        out = {"chest": rest * chest, "spine": rest * np.maximum(spine, 0.0), "pelvis": rest * pelvis}
        for key, own in (("r", is_right), ("l", ~is_right)):
            out[f"upper_arm_{key}"] = (arm - fore) * own
            out[f"forearm_{key}"] = fore * own
        return four(out)

    def build_jacket(self, armature, around):
        points, faces = surface(self.jacket, (-0.52, 1.00, -0.20), (0.52, 1.50, 0.20), 0.0053)
        points = settle(self.jacket, points)
        normals = slope(self.jacket, points, 6e-4)
        shares = self.jacket_shares(points)
        air = shade(points, normals, [tree_of(points, faces)])
        depth, near, along = self.sewn(points)
        square, _, _ = self.patch(points)
        worn = smooth(0.0, 0.8, noise(points, 0.10, 31)) * 0.18
        crest = np.clip(noise(points, 0.018, 32), 0.0, 1.0) * 0.10
        colors = np.tile(OLIVE, (len(points), 1)) * (0.92 + worn + crest)[:, None]
        inside = smooth(0.001, -0.001, square)[:, None]
        colors = colors * (1 - inside) + inside * OLIVE_DARK * 1.05
        colors *= (1.0 - 0.25 * smooth(1.10, 1.03, points[:, 1]))[:, None]
        right = np.where(points[:, :1] >= 0, points, mirrored(points))
        s, turn, _ = self.sleeve_place(right)
        on_arm = shares.get("upper_arm_r", 0) + shares.get("upper_arm_l", 0) + shares.get("forearm_r", 0) + shares.get("forearm_l", 0) > 0.5
        flat = np.arctan2(points[:, 0], points[:, 2])
        uv = two_ways(faces, on_arm, (np.stack([turn * 0.055, s + 2.0], axis=1), np.stack([flat * 0.145, points[:, 1]], axis=1)), (0.055 * 2 * math.pi, 0.145 * 2 * math.pi))
        rest, away = self.spread.back(points, normals, shares)
        colors = np.concatenate([np.sqrt(np.clip(colors * 2.0, 0, 1)), air[:, None]], axis=1)
        make("jacket", rest, faces, away, colors, uv, np.stack([stored(near), along], axis=1), "her_cloth", shares, armature)

    # --- The trousers ------------------------------------------------------------------------

    def leg_place(self, q):
        """Metres down the leg from the hip, and the angle around it: 0 on the outer side, growing to the back."""
        along = (q - self.hip) @ self.thigh
        out = q - self.hip - along[:, None] * self.thigh
        side = unit(np.cross(self.thigh, vec(0.0, 0.0, 1.0)))
        side = side if side[0] > 0 else -side
        return along, np.arctan2(out[:, 2], out @ side), np.linalg.norm(out, axis=1)

    def leg(self, q):
        s, around, _ = self.leg_place(q)
        long = np.linalg.norm(self.knee - self.hip)
        top = self.ankle - self.shin * 0.225
        d = join(cone(q, self.hip + vec(0.004, -0.015, 0.006), self.knee + vec(0.0, 0.0, 0.004), 0.0885, 0.0680),
                 cone(q, self.knee + vec(0.0, 0.0, 0.004), top + vec(0.0, 0.0, 0.010), 0.0675, 0.0690), 0.02)
        # The calf, and the cloth that hangs over the boot.
        d = join(d, ellipsoid(q, self.knee + self.shin * 0.12 + vec(0, 0, 0.022), np.eye(3), vec(0.056, 0.085, 0.054)), 0.03)
        ring = np.stack([np.cos(around) * 0.07, np.sin(around) * 0.07, s], axis=1)
        over = gauss(s - (long + 0.150), 0.040)
        d -= 0.0130 * over * (0.45 + 0.75 * soft_ridges(ring, (0.070, 0.070, 0.030), 41))
        slanted = ring.copy()
        slanted[:, 2] += 0.6 * ring[:, 1]
        knee = gauss(s - long, 0.085)
        d -= 0.0100 * knee * (soft_ridges(slanted, (0.085, 0.085, 0.040), 42) - 0.5)
        d -= 0.0085 * (1.0 - knee) * (ridges(ring * vec(1.0, 1.0, 0.42) + vec(0, 0, 0.25) * ring[:, :1], (0.055, 0.055, 0.065), 43) - 0.42)
        # From the crotch the folds go out in a fan.
        fan = gauss(s - 0.10, 0.07)
        d -= 0.0080 * fan * (ridges(slanted * vec(1, 1, 1.2), (0.060, 0.060, 0.030), 44) - 0.45)
        return np.maximum(d, (q - top) @ self.shin - 0.03)

    def seat(self, p):
        q = np.stack([np.abs(p[:, 0]), p[:, 1], p[:, 2]], axis=1)
        d = oval_cone(p, vec(0, 0.905, 0.004), vec(0, 1.045, 0.002), vec(1, 0, 0), 0.1540, 0.1250, 0.72)
        d = join(d, ellipsoid(q, vec(0.066, 0.886, 0.052), np.eye(3), vec(0.076, 0.084, 0.066)), 0.035)
        d = join(d, ellipsoid(q, vec(0.096, 0.892, 0.004), np.eye(3), vec(0.068, 0.105, 0.080)), 0.035)
        ring = np.stack([p[:, 0], p[:, 1] + 0.5 * np.abs(p[:, 0]), p[:, 2]], axis=1)
        d -= 0.0055 * smooth(1.02, 0.96, p[:, 1]) * (ridges(ring, (0.07, 0.034, 0.07), 45) - 0.42)
        # The seam in the middle draws the cloth in.
        return d + 0.010 * gauss(p[:, 0], 0.016) * smooth(0.97, 0.88, p[:, 1]) * (p[:, 2] > 0)

    def pockets(self, q):
        """Pockets on the outer side of the thigh, and two behind: distances to their edges and what they add."""
        s, around, _ = self.leg_place(q)
        u, v = (around - 0.16) * 0.088, s - 0.225
        bag = np.maximum(np.abs(u) - 0.078, np.abs(v) - 0.088)
        flap = np.maximum(np.abs(u) - 0.082, np.abs(v + 0.066) - 0.030)
        behind = np.maximum(np.abs(q[:, 0] - 0.070) - 0.044, np.abs(q[:, 1] - 0.905 + 0.10 * (q[:, 0] - 0.07)) - 0.050)
        behind = np.where(q[:, 2] > 0.03, behind, 1.0)
        behind_flap = np.where(q[:, 2] > 0.03, np.maximum(np.abs(q[:, 0] - 0.070) - 0.047, np.abs(q[:, 1] - 0.945 + 0.10 * (q[:, 0] - 0.07)) - 0.017), 1.0)
        full = 0.0130 * smooth(0.002, -0.010, bag) * (0.75 + 0.25 * np.cos(v * 14.0))
        height = full + 0.0045 * smooth(0.0015, -0.0015, flap) + 0.0028 * smooth(0.0015, -0.0015, behind) + 0.0024 * smooth(0.0015, -0.0015, behind_flap)
        button = np.minimum(np.hypot(u, v + 0.050), 1.0)
        height = height + 0.0030 * smooth(0.0090, 0.0060, button)
        return bag, flap, behind, behind_flap, height, button, u, v

    def trousers(self, p):
        right = np.where(p[:, :1] >= 0, p, mirrored(p))
        d = join(self.seat(p), self.leg(right), 0.020)
        return np.maximum(d, p[:, 1] - 1.034) - self.pockets(right)[4]

    def trousers_shares(self, p):
        right = np.where(p[:, :1] >= 0, p, mirrored(p))
        s, _, _ = self.leg_place(right)
        long = np.linalg.norm(self.knee - self.hip)
        own = smooth(-0.028, 0.028, p[:, 0])
        pelvis = smooth(0.835, 0.985, p[:, 1])
        # Behind, the seat stays with the pelvis a little longer.
        pelvis = np.clip(pelvis + 0.10 * smooth(0.02, 0.08, p[:, 2]) * smooth(0.80, 0.86, p[:, 1]), 0.0, 1.0)
        shin = smooth(long - 0.060, long + 0.055, s)
        out = {"pelvis": pelvis}
        for key, share in (("r", own), ("l", 1.0 - own)):
            out[f"thigh_{key}"] = (1.0 - pelvis) * share * (1.0 - shin)
            out[f"shin_{key}"] = (1.0 - pelvis) * share * shin
        return four(out)

    def build_trousers(self, armature, around):
        points, faces = surface(self.trousers, (-0.30, 0.26, -0.20), (0.30, 1.045, 0.20), 0.0061)
        points = settle(self.trousers, points)
        normals = slope(self.trousers, points, 6e-4)
        shares = self.trousers_shares(points)
        air = shade(points, normals, [tree_of(points, faces)], 0.14)
        right = np.where(points[:, :1] >= 0, points, mirrored(points))
        s, turn, _ = self.leg_place(right)
        bag, flap, behind, behind_flap, _, button, u, v = self.pockets(right)
        near, along = np.full(len(points), 0.05), s.copy()
        for distance, way in ((bag + 0.004, u + v), (flap + 0.004, u + v), (behind + 0.004, right[:, 0] + right[:, 1]),
                              (behind_flap + 0.004, right[:, 0] + right[:, 1]), (turn * 0.08 + 0.05 * (bag < 0.01), s),
                              (np.where(turn > 0, turn - math.pi, turn + math.pi) * 0.07, s), (np.where(points[:, 2] > 0, points[:, 0], 1.0), points[:, 1])):
            closer = np.abs(distance) < np.abs(near)
            near, along = np.where(closer, distance, near), np.where(closer, way, along)
        knee = gauss(s - np.linalg.norm(self.knee - self.hip), 0.06) * smooth(0.2, 0.9, -np.sin(turn))
        colors = np.tile(TROUSERS, (len(points), 1)) * (0.90 + 0.22 * noise(points, 0.09, 51) + 0.45 * knee)[:, None]
        colors *= (1.0 - 0.35 * smooth(0.50, 0.34, points[:, 1]))[:, None]
        colors = np.where((button < 0.0075)[:, None], vec(0.10, 0.075, 0.04), colors)
        on_leg = s > 0.02
        flat = np.arctan2(points[:, 0], points[:, 2])
        uv = two_ways(faces, on_leg, (np.stack([turn * 0.075, s + 4.0], axis=1), np.stack([flat * 0.14, points[:, 1]], axis=1)), (0.075 * 2 * math.pi, 0.14 * 2 * math.pi))
        rest, away = self.spread.back(points, normals, shares)
        colors = np.concatenate([np.sqrt(np.clip(colors * 2.0, 0, 1)), air[:, None]], axis=1)
        make("trousers", rest, faces, away, colors, uv, np.stack([stored(near), along], axis=1), "her_cloth", shares, armature)

    # --- The boots ---------------------------------------------------------------------------

    def boot(self, q):
        """The right boot on the leg at rest."""
        ankle = self.spread.rest["foot_r"]
        p = q - vec(ankle[0], 0.0, 0.0)
        turn = math.radians(6.0)
        p = np.stack([p[:, 0] * math.cos(turn) + p[:, 2] * math.sin(turn), p[:, 1], -p[:, 0] * math.sin(turn) + p[:, 2] * math.cos(turn)], axis=1)
        around = np.arctan2(p[:, 0], p[:, 2])
        shaft = oval_cone(p, vec(0, 0.10, 0.010), vec(0, 0.345, 0.014), vec(1, 0, 0), 0.0500, 0.0700, 1.08)
        ring = np.stack([np.sin(around) * 0.06, p[:, 1], np.cos(around) * 0.06], axis=1)
        bend = gauss(p[:, 1] - 0.135, 0.040)
        shaft -= 0.0050 * bend * (soft_ridges(ring + vec(0, 0.5, 0) * p[:, 2:3], (0.10, 0.028, 0.10), 61) - 0.5)
        shaft -= 0.0026 * smooth(0.16, 0.22, p[:, 1]) * (soft_ridges(ring, (0.09, 0.08, 0.09), 62) - 0.5)
        shaft = np.maximum(shaft, p[:, 1] - 0.345)
        rim = np.maximum(oval_cone(p, vec(0, 0.325, 0.014), vec(0, 0.350, 0.014), vec(1, 0, 0), 0.0725, 0.0740, 1.08), np.abs(p[:, 1] - 0.335) - 0.012)
        shaft = join(shaft, rim, 0.003)
        # Open above, for the trousers that go in.
        shaft = np.maximum(shaft, -np.maximum(oval_cone(p, vec(0, 0.24, 0.014), vec(0, 0.40, 0.014), vec(1, 0, 0), 0.0600, 0.0660, 1.08), 0.29 - p[:, 1]))
        foot = join(cone(p, vec(0, 0.050, 0.046), vec(0.004, 0.046, -0.080), 0.0410, 0.0440), cone(p, vec(0.004, 0.046, -0.080), vec(-0.004, 0.036, -0.142), 0.0440, 0.0330), 0.02)
        foot = join(foot, cone(p, vec(0, 0.110, 0.012), vec(0.002, 0.066, -0.070), 0.0470, 0.0330), 0.035)
        d = join(shaft, foot, 0.022)
        # The sole with a heel, and a band above it.
        x, z = p[:, 0], p[:, 2]
        middle = np.interp(-z, [-0.09, 0.0, 0.06, 0.12, 0.19], [0.0, 0.0, 0.004, 0.003, -0.006])
        half = np.interp(-z, [-0.095, -0.080, -0.050, 0.0, 0.05, 0.10, 0.14, 0.165, 0.182, 0.188], [0.0, 0.026, 0.040, 0.040, 0.044, 0.051, 0.047, 0.035, 0.016, 0.0])
        plan = np.maximum(np.abs(x - middle) - half, np.maximum(-z - 0.186, z - 0.093))
        sole = np.maximum(plan, np.abs(p[:, 1] - 0.0125) - 0.0125)
        arch = np.maximum(np.maximum(0.018 - z - 0.055, z - 0.020), p[:, 1] - 0.010)
        band = np.maximum(plan + 0.0015, np.abs(p[:, 1] - 0.032) - 0.005)
        d = join(np.maximum(d, 0.004 - p[:, 1]), band, 0.004)
        return np.minimum(d, np.maximum(sole, -np.maximum(arch, -1.0)))

    def build_boots(self, armature):
        low, high = (0.0, -0.005, -0.22), (0.19, 0.36, 0.13)
        points, faces = surface(self.boot, low, high, 0.0053)
        points = settle(self.boot, points)
        normals = slope(self.boot, points, 6e-4)
        air = shade(points, normals, [tree_of(points, faces)], 0.10)
        ankle = self.spread.rest["foot_r"]
        # The game mirrors the right one, see TeaserFigure.
        for key, side in (("r", 1.0),):
            y, z = points[:, 1], points[:, 2]
            up = smooth(0.075, 0.155, y)
            toes = smooth(-0.095, -0.140, z) * (1.0 - up)
            shares = four({f"shin_{key}": up, f"foot_{key}": (1.0 - up) * (1.0 - toes), f"toes_{key}": toes})
            around = np.arctan2(points[:, 0] - ankle[0], z)
            mud = smooth(0.10, 0.0, y + 0.03 * noise(points, 0.03, 63))
            colors = np.tile(RUBBER, (len(points), 1)) * (1.0 - 0.4 * mud)[:, None] + mud[:, None] * vec(0.030, 0.022, 0.014)
            colors = np.concatenate([np.sqrt(np.clip(colors * 2.0, 0, 1)), air[:, None]], axis=1)
            flip = vec(side, 1.0, 1.0)
            ordered = faces if side > 0 else faces[:, ::-1]
            make(f"boot_{key}", points * flip, ordered, normals * flip, colors, np.stack([around * 0.065, y], axis=1), np.ones((len(points), 2)), "her_rubber",
                 shares, armature, np.full(len(points), 0.065 * 2 * math.pi))

    # --- Belt and collar ---------------------------------------------------------------------

    def waist(self, p):
        """What lies below the belt."""
        return np.minimum(self.trousers(p), self.jacket(p))

    def build_belt(self, armature):
        """A wide leather belt with loops and a buckle, and the bags on it."""
        count = 120
        turns = np.arange(count) * 2 * math.pi / count
        ways = np.stack([np.sin(turns), np.zeros(count), np.cos(turns)], axis=1)
        half = 0.0215

        def out_to(y, extra):
            """Rays from outside to the cloth, evened so that the belt does not follow every fold."""
            reach = np.full(count, 0.30)
            for _ in range(60):
                reach -= 0.7 * np.maximum(self.waist(ways * reach[:, None] + vec(0, y, 0)), 0.0)
            wave = np.fft.rfft(reach)
            wave[7:] = 0.0
            return ways * (np.fft.irfft(wave, count) + extra)[:, None] + vec(0, y, 0)

        rows = [out_to(BELT_Y + dy, extra) for dy, extra in ((-half, 0.000), (-half, 0.0065), (-half + 0.002, 0.0085), (0.0, 0.0085), (half - 0.002, 0.0085), (half, 0.0065), (half, 0.000))]
        dip = -0.006 * np.cos(turns + math.pi)
        for row in rows:
            row[:, 1] += dip
        points = np.concatenate(rows)
        faces = [(r * count + i, r * count + (i + 1) % count, (r + 1) * count + (i + 1) % count, (r + 1) * count + i) for r in range(6) for i in range(count)]
        normals = np.concatenate([unit(ways + vec(0, dy, 0)) for dy in (-3.0, -1.0, -0.2, 0.0, 0.2, 1.0, 3.0)])
        colors = np.tile(LEATHER, (len(points), 1)) * np.repeat([0.5, 0.75, 1.0, 1.0, 1.0, 0.75, 0.5], count)[:, None] * (0.9 + 0.25 * noise(points, 0.05, 71))[:, None]
        uv = np.stack([np.tile(turns * 0.145, 7), points[:, 1]], axis=1)
        near = np.repeat([-0.004, -0.002, 0.0, half - 0.002, 0.0, -0.002, -0.004], count) + 0.0015
        pieces = [(points, faces, normals, colors, uv, near, np.full(len(points), 0.145 * 2 * math.pi))]

        def slab(middle, away, size, color, thick, round_=0.0015):
            """A small plate that stands on the cloth. size: half its width and height."""
            away = unit(np.asarray(away, dtype=float))
            side = unit(np.cross(vec(0, 1, 0), away))
            up = np.cross(away, side)
            corners, bends, plate = [], [], []
            for share, height in ((1.0, 0.0), (1.0, thick - round_), (1.0 - round_ / min(size), thick)):
                for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    corners.append(middle + side * a * size[0] * share + up * b * size[1] * share + away * height)
                    bends.append(unit(side * a + up * b + away * (0.2 if height < thick else 2.5)))
            for r in range(2):
                plate += [(r * 4 + i, r * 4 + (i + 1) % 4, r * 4 + 4 + (i + 1) % 4, r * 4 + 4 + i) for i in range(4)]
            plate.append((8, 9, 10, 11))
            corners = np.array(corners)
            pieces.append((corners, plate, np.array(bends), np.tile(color, (12, 1)), corners[:, :2] * vec(1, 1) + corners[:, 2:3] * 0.7, np.full(12, 0.024), np.zeros(12)))

        at = lambda angle: rows[2][int(round(angle / (2 * math.pi) * count)) % count] * vec(1, 0, 1) + vec(0, BELT_Y + dip[int(round(angle / (2 * math.pi) * count)) % count], 0)
        for angle in (0.55, 1.45, 2.40, -0.55, -1.45, -2.40, 0.0):
            way = vec(math.sin(angle), 0, math.cos(angle))
            slab(at(angle % (2 * math.pi)) - way * 0.0045, way, (0.0085, 0.0295), TROUSERS * 1.15, 0.0085)
        front = at(math.pi)
        for dx, dy, w, h in ((0.0, 0.0245, 0.030, 0.0035), (0.0, -0.0245, 0.030, 0.0035), (-0.027, 0.0, 0.0035, 0.026), (0.027, 0.0, 0.0035, 0.026), (0.0, 0.0, 0.0025, 0.024)):
            slab(front + vec(dx, dy, -0.001), vec(0, 0, -1), (w, h), BRASS, 0.005, 0.0012)
        # The hook of the lamp.
        behind = at((-0.62) % (2 * math.pi))
        slab(behind + vec(0, 0.002, 0), vec(math.sin(-0.62), 0, math.cos(-0.62)), (0.017, 0.026), LEATHER * 1.3, 0.004)
        base, everything = 0, [[] for _ in range(7)]
        for piece in pieces:
            everything[1] += [tuple(i + base for i in f) for f in piece[1]]
            for k in (0, 2, 3, 4, 5, 6):
                everything[k].append(piece[k])
            base += len(piece[0])
        points, normals, colors, uv, near, periods = (np.concatenate(everything[k]) for k in (0, 2, 3, 4, 5, 6))
        y = points[:, 1]
        shares = four({"pelvis": smooth(1.07, 0.98, y), "spine": 1.0 - smooth(1.07, 0.98, y)})
        colors = np.concatenate([np.sqrt(np.clip(colors * 2.0, 0, 1)), np.full((len(points), 1), 0.95)], axis=1)
        metal = (colors[:, 0] > 0.8) & (points[:, 2] < -0.05)
        slots = ["her_metal" if metal[f[0]] else "her_leather" for f in everything[1]]
        make("belt", points, everything[1], normals, colors, uv, np.stack([stored(near), uv[:, 0]], axis=1), slots, shares, armature, periods)

    def build_collar(self, armature):
        """A shirt collar that stands up at the neck and is turned down, a little uneven, open in front."""
        around, rows = 90, []
        turns = np.linspace(0.24, 2 * math.pi - 0.24, around)
        c, s = np.cos(turns), np.sin(turns)
        out = np.stack([s, np.zeros(around), -c], axis=1)
        behind = 0.5 - 0.5 * c
        foot = np.stack([0.0585 * s, 1.418 + 0.024 * behind, -(0.0560 * c) + 0.008], axis=1)
        stand = foot + out * 0.003 + np.outer(0.030 + 0.012 * behind, (0, 1, 0))
        wave = 0.0035 * np.sin(3 * turns + 0.6) + 0.002 * np.sin(7 * turns)
        length = 0.050 + 0.016 * np.exp(-((np.abs(c) - 1.0) / 0.30) ** 2) * (c > 0) + 0.017 * behind ** 5
        tip = stand + out * (0.024 + 0.004 * behind)[:, None] - np.outer(length + wave, (0, 1, 0)) * 0.92
        # Its foot goes down into the jacket, or one would see the neck below it.
        under = foot + out * 0.0135 - np.outer(0.022 + 0.030 * behind, (0, 1, 0))
        profile = [(under, 0.0), (foot, 0.0), (foot * 0.5 + stand * 0.5 + out * 0.001, 0.0), (stand, 0.0), (stand + out * 0.0045 + vec(0, 0.0035, 0), 0.0),
                   (stand + out * 0.0100 - vec(0, 0.002, 0), 0.0)]
        rows = [row for row, _ in profile]
        rows += [stand * (1 - t) + tip * t + out * (0.0100 * (1 - t) + 0.007 * math.sin(math.pi * t)) for t in (0.3, 0.6, 0.85, 1.0)]
        rows += [tip - out * 0.003 - vec(0, 0.001, 0), stand * 0.4 + tip * 0.6 + out * 0.0015]
        points = np.concatenate(rows)
        count = len(rows)
        faces = [(r * around + i, r * around + i + 1, (r + 1) * around + i + 1, (r + 1) * around + i) for r in range(count - 1) for i in range(around - 1)]
        normals = np.zeros_like(points)
        for f in faces:
            a, b, c_ = points[f[0]], points[f[1]], points[f[3]]
            normal = np.cross(b - a, c_ - a)
            for i in f:
                normals[i] += normal
        normals = unit(normals + 1e-12)
        # Seen from outside, whichever way the rows ran.
        middle = 7 * around + around // 2
        if normals[middle] @ out[around // 2] < 0:
            faces, normals = [f[::-1] for f in faces], -normals
        way = np.concatenate([[0.0], np.cumsum([np.linalg.norm(b - a, axis=1).mean() for a, b in zip(rows, rows[1:])])])
        near = np.repeat([0.024, 0.024, 0.024, 0.024, 0.024, 0.024, 0.024, 0.020, 0.0088, 0.0014, -0.002, -0.006], around)
        colors = np.tile(OLIVE, (len(points), 1)) * np.repeat([0.6, 0.5, 0.5, 0.8, 1.05, 1.1, 1.0, 1.0, 1.0, 1.08, 0.5, 0.3], around)[:, None]
        t = 0.45 * smooth(1.42, 1.50, points[:, 1]) * np.repeat([0, 1, 1, 1, 1, 1, 0.8, 0.5, 0.2, 0.0, 0.0, 0.3], around)
        colors = np.concatenate([np.sqrt(np.clip(colors * 2.0, 0, 1)), np.full((len(points), 1), 0.9)], axis=1)
        # What stands at the neck is also seen from behind, below the part that is turned down.
        behind_too = np.concatenate([np.arange(len(points)), np.arange(4 * around)])
        faces += [tuple(i + len(points) for i in f[::-1]) for f in faces[:3 * (around - 1)]]
        normals = np.concatenate([normals, -normals[:4 * around]])
        uv, t = np.stack([np.tile(turns * 0.07, count), np.repeat(way, around)], axis=1), t[behind_too]
        make("collar", points[behind_too], faces, normals, colors[behind_too], uv[behind_too],
             np.stack([stored(near), np.tile(turns * 0.07, count)], axis=1)[behind_too], "her_cloth", four({"chest": 1.0 - t, "neck": t}), armature)


    # --- The strap of the gun ------------------------------------------------------------------

    def build_strap(self, armature):
        """Over the left shoulder and under the right arm, of worn leather."""
        count, half = 110, 0.0165
        high, low = vec(-0.088, 1.425, 0.004), vec(0.148, 1.105, 0.004)
        middle, up = (high + low) / 2, unit(high - low)
        ahead = vec(0.0, 0.0, 1.0)
        turns = np.arange(count) * 2 * math.pi / count
        ways = np.cos(turns)[:, None] * up + np.sin(turns)[:, None] * ahead
        side = np.cross(up, ahead)
        trunk = self.jacket

        def out_to(shift, extra):
            reach = np.full(count, 0.34)
            for _ in range(70):
                reach -= 0.7 * np.maximum(trunk(middle + side * shift + ways * reach[:, None]), 0.0)
            wave = np.fft.rfft(reach)
            wave[14:] = 0.0
            even = np.fft.irfft(wave, count)
            return middle + side * shift + ways * (even + 1.2 * np.maximum(reach - even, 0.0) + extra)[:, None]

        rows = [out_to(-half, 0.0), out_to(-half, 0.0032), out_to(-half + 0.002, 0.0048), out_to(0.0, 0.0050), out_to(half - 0.002, 0.0048), out_to(half, 0.0032), out_to(half, 0.0)]
        points = np.concatenate(rows)
        faces = [(r * count + i, r * count + (i + 1) % count, (r + 1) * count + (i + 1) % count, (r + 1) * count + i) for r in range(6) for i in range(count)]
        normals = np.concatenate([unit(ways + side * k) for k in (-3.0, -1.0, -0.2, 0.0, 0.2, 1.0, 3.0)])
        first = faces[2 * count]
        if np.cross(points[first[1]] - points[first[0]], points[first[3]] - points[first[0]]) @ normals[first[0]] < 0:
            faces = [f[::-1] for f in faces]
        colors = np.tile(LEATHER * 0.8, (len(points), 1)) * (0.85 + 0.3 * noise(points, 0.05, 72))[:, None]
        colors = np.concatenate([np.sqrt(np.clip(colors * 2.0, 0, 1)), np.full((len(points), 1), 0.95)], axis=1)
        way = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(rows[2], axis=0), axis=1))])
        near = np.repeat([-0.004, -0.002, 0.0, half - 0.002, 0.0, -0.002, -0.004], count) + 0.0015
        uv = np.stack([np.repeat([0.0, 0.003, 0.005, 0.020, 0.034, 0.036, 0.039], count), np.tile(way, 7)], axis=1)
        chest = smooth(1.12, 1.27, points[:, 1])
        make("strap", points, faces, normals, colors, uv, np.stack([stored(near), np.tile(way, 7)], axis=1), "her_leather",
             four({"chest": chest, "spine": 1.0 - chest}), armature)


def build(armature):
    her = Her()
    her.build_strap(armature)
    her.build_jacket(armature, None)
    her.build_trousers(armature, None)
    her.build_boots(armature)
    her.build_belt(armature)
    her.build_collar(armature)
    heroine_hands.build(her, armature)
    head = FilmBody(MEASURES, bones=BONES)
    face = Face(jaw=0.88, chin=0.82, brow=0.60, nose=0.84, nose_wide=0.86, lips=1.15, eyes=1.05, neck=0.84, plump=0.15, cheekbones=1.02)
    add_head(head, face, brows=(0.030, 0.018, 0.012), bushy=0.1, ears=False)
    for side in (1, -1):
        add_ear(head, face, side)
    # The neck is narrower inside the collar, or it would stand out of the jacket behind.
    for p in head.points:
        if p.y < 1.475:
            share = 1.0 - 0.34 * min((1.475 - p.y) / 0.035, 1.0)
            p.x, p.z = p.x * share, 0.004 + (p.z - 0.004) * share
    heroine_hair.add_ground(head, face)
    # A mesh must not have the name of a bone: Godot would give the bone another one.
    head.build("neck_and_face", armature)
    heroine_hair.build(her, armature, face)
