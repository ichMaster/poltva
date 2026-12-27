"""Her hands: those of the game (tools/blender/player/hand.py) with finer points, a glove whose ribbed cuff goes past the
wrist, and the bare forearm that ends in the rolled sleeve. The loops of the wool are drawn by figure_knit.gdshader: the
two numbers of a point count stitches around and along. grip_table() says how the hands hold things."""

import math

import numpy as np
from mathutils import Matrix

from player.field import clouds, ellipsoid, join, noise, oval_cone, settle, slope, smooth, surface, vec
from player.grips import bend, grips
from player.hand import CHAINS, FINGERS, GLOVE, GLOVE_ENDS, bare, dress, glove, weights
from teaser.people.garment import four, make, part, shade, tree_of
from teaser.people.rig import HAND_AXES, HAND_SIZE

MIRROR = np.diag([-1.0, 1.0, 1.0])
# The glove ends here behind the wrist.
CUFF_END = 0.068
# Stitches around the palm and around a finger, and how long one is.
AROUND_PALM, AROUND_FINGER, STITCH_M = 48, 16, 0.0034
WOOL, WOOL_WORN = vec(0.046, 0.041, 0.034), vec(0.085, 0.072, 0.055)


class Arm:
    def __init__(self, her):
        self.wrist = her.spread.rest["hand_r"]
        self.elbow = HAND_AXES.T @ (her.spread.rest["forearm_r"] - self.wrist) / HAND_SIZE
        self.long = float(np.linalg.norm(self.elbow))

    def forearm(self, p):
        start, end = vec(0.0, -0.001, 0.045), self.elbow
        d = oval_cone(p, start, end, vec(1.0, 0.0, 0.0), 0.0275, 0.0415, 0.80)
        along = (end - start) / np.linalg.norm(end - start)
        side = np.cross(vec(0.0, 1.0, 0.0), along)
        side /= np.linalg.norm(side)
        frame = (side, np.cross(along, side), along)
        # The muscles on the side of the thumb and below.
        d = join(d, ellipsoid(p, start + along * (self.long - 0.105) - side * 0.015 + vec(0, 0.004, 0), frame, vec(0.026, 0.024, 0.075)), 0.02)
        return join(d, ellipsoid(p, start + along * (self.long - 0.115) + side * 0.010 - vec(0, 0.007, 0), frame, vec(0.026, 0.024, 0.080)), 0.02)

    def skin(self, p):
        return join(bare(p), self.forearm(p), 0.014)

    def knit(self, p):
        skin = self.skin(p)
        end = CUFF_END + 0.0016 * noise(p, 0.016, 61)
        # The cuff is thicker, and thickest at its end.
        cuff = 0.0009 * smooth(0.002, 0.014, p[:, 2]) + 0.0010 * smooth(CUFF_END - 0.007, CUFF_END - 0.003, p[:, 2])
        out = glove(p, skin) - 0.0004 - cuff + 0.0006 * noise(p, 0.013, 62)
        # Wrinkles where the wrist bends.
        out -= 0.0011 * np.exp(-np.square((p[:, 2] - 0.006) / 0.014)) * np.sin(p[:, 2] * 620.0 + 3.0 * noise(p, 0.03, 63))
        return np.maximum(out, p[:, 2] - end)

    def shares(self, p):
        out = {}
        for name, share in weights(p).items():
            if name in ("forearm", "elbow"):
                along = p[:, 2] / self.long
                twist = smooth(0.92, 0.35, along)
                for bone, own in (("twist_r", twist), ("forearm_r", 1.0 - twist)):
                    out[bone] = out.get(bone, 0.0) + share * own
            else:
                out[f"{name}_r"] = share
        return four(out)

    def body(self, p):
        return self.wrist + p @ HAND_AXES.T * HAND_SIZE

    def place(self, name, points, faces, normals, colors, uv, uv2, slot, armature):
        shares = self.shares(points)
        there, away = self.body(points), normals @ HAND_AXES.T
        # The game mirrors it for the left hand, see TeaserFigure.
        make(f"{name}_r", there, faces, away, colors, uv, uv2, slot, shares, armature)


def _wool(arm, armature):
    low, high = (-0.076, -0.046, -0.152), (0.062, 0.040, 0.076)
    points, faces = surface(arm.knit, low, high, 0.0017)
    points = settle(arm.knit, points)
    normals = slope(arm.knit, points, 3e-4)
    air = shade(points, normals, [tree_of(points, faces)], 0.05, 0.25, 0.0012)
    near = np.stack([CHAINS[name].distance(points) for name in FINGERS])
    which = near.argmin(axis=0)
    places = [CHAINS[name].place(points) for name in FINGERS]
    # Every square lies either on a finger or on the palm, and its corners are counted in the same way.
    of = np.zeros(len(points), dtype=int) - 1
    hem = smooth(0.0, 0.010, points[:, 2] + 0.004)
    for i, name in enumerate(FINGERS):
        finger = CHAINS[name]
        s = places[i][0]
        own = (which == i) & (s > (0.012 if name == "thumb" else 0.014))
        of[own] = i
        end = finger.reach[1] + finger.lengths[1] * GLOVE_ENDS[name] if name == "thumb" else finger.lengths[0] * GLOVE_ENDS[name]
        hem = np.maximum(hem, np.where(which == i, smooth(end - 0.0075, end - 0.0060, s), 0.0))
    around = np.arctan2(points[:, 1] * 1.4, points[:, 0])
    owner = of[faces].max(axis=1)
    uv = np.zeros((len(faces), 4, 2))
    for i in range(-1, len(FINGERS)):
        mine = owner == i
        if not mine.any():
            continue
        corner = faces[mine]
        if i < 0:
            count, turn, along = AROUND_PALM, around, -points[:, 2]
        else:
            s, x, y = places[i]
            count, turn, along = AROUND_FINGER, np.arctan2(y, x), s
        u = turn[corner] / (2 * math.pi) * count
        u = np.where(u.max(axis=1, keepdims=True) - u > count / 2, u + count, u)
        uv[mine] = np.stack([u, along[corner] / STITCH_M], axis=2)
    worn = smooth(0.0, 0.7, clouds(points, 0.030, 44))[:, None]
    wool = WOOL * (1.0 + 0.30 * clouds(points, 0.020, 43)[:, None])
    wool = wool * (1 - 0.6 * worn) + 0.6 * worn * WOOL_WORN
    # A darned place on the back of the hand, in the yarn that was there.
    q = np.abs((points - vec(0.012, 0.016, -0.052)) @ np.array([[1.0, 0.0, -0.25], [0.0, 0.0, 0.0], [0.25, 0.0, 1.0]])).max(axis=1)
    darned = smooth(0.0110, 0.0095, q + 0.001 * noise(points, 0.004, 45)) * (points[:, 1] > 0.0)
    wool = wool * (1 - darned[:, None]) + darned[:, None] * vec(0.120, 0.050, 0.030)
    colors = np.concatenate([np.sqrt(np.clip(wool * 2.0, 0, 1)), air[:, None]], axis=1)
    arm.place("glove", points, faces, normals, colors, uv.reshape(-1, 2), np.stack([hem, darned], axis=1), "her_knit", armature)


def _skin_colors(tone, air):
    # The shader of the skin multiplies its own colour with these.
    base = vec(0.64, 0.545, 0.485) ** 2.2
    return np.concatenate([np.clip(tone / base * (0.45 + 0.55 * air[:, None]), 0, 1), np.ones((len(tone), 1))], axis=1)


def _fingers(arm, armature):
    points, faces = surface(bare, (-0.100, -0.056, -0.205), (0.075, 0.040, -0.040), 0.00125)
    # Only what lies beyond the end of the glove, and a little of what is in it: more would come through the wool when the hand closes.
    near = np.stack([CHAINS[name].distance(points) for name in FINGERS]).argmin(axis=0)
    keep = np.zeros(len(points), dtype=bool)
    for i, name in enumerate(FINGERS):
        finger = CHAINS[name]
        end = finger.reach[1] + finger.lengths[1] * GLOVE_ENDS[name] if name == "thumb" else finger.lengths[0] * GLOVE_ENDS[name]
        keep |= (near == i) & (finger.place(points)[0] > end - 0.0045)
    used, faces = part(points, faces, keep)
    points = settle(bare, points[used])
    normals = slope(bare, points, 2e-4)
    lift, tone, _, _ = dress(points, normals)
    points = points + normals * lift[:, None] * 1.2
    corner = points[faces]
    flat = np.cross(corner[:, 2] - corner[:, 0], corner[:, 3] - corner[:, 1])
    fine = np.zeros_like(points)
    for k in range(4):
        np.add.at(fine, faces[:, k], flat)
    fine /= np.maximum(np.linalg.norm(fine, axis=1, keepdims=True), 1e-12)
    if (fine * normals).sum() < 0:
        fine = -fine
    air = shade(points, normals, [tree_of(points, faces)], 0.03, 0.3, 0.0012)
    uv = np.stack([points[:, 0] + 0.3 * points[:, 1], points[:, 2]], axis=1)
    # Not "fingers", which is a bone.
    arm.place("fingertips", points, faces, fine, _skin_colors(tone, air), uv, np.zeros((len(points), 2)), "skin", armature)


def _forearm(arm, armature):
    cut = lambda p: np.maximum(arm.skin(p), 0.052 - p[:, 2])
    points, faces = surface(cut, (-0.075, -0.075, 0.045), (0.075, 0.075, arm.long - 0.012), 0.0036)
    points = settle(cut, points)
    normals = slope(cut, points, 5e-4)
    tone = np.tile(vec(0.44, 0.275, 0.190), (len(points), 1))
    tone *= (1.0 + 0.10 * clouds(points, 0.012, 15) + 0.07 * clouds(points, 0.05, 16))[:, None]
    # Veins under the skin, and what sticks to it.
    vein = np.exp(-np.square(noise(points * vec(1.0, 1.0, 0.30), 0.013, 17) / 0.09))[:, None]
    tone = tone * (1 - 0.16 * vein * vec(1.3, 1.0, 0.8))
    dirt = 0.62 * smooth(0.0, 0.7, clouds(points, 0.022, 11) + 0.4 * clouds(points, 0.006, 12))[:, None]
    tone = tone * (1 - dirt) + dirt * vec(0.075, 0.050, 0.034)
    # It grows dark at the end of the glove and in the sleeve.
    air = smooth(CUFF_END - 0.002, CUFF_END + 0.012, points[:, 2]) * smooth(arm.long - 0.030, arm.long - 0.075, points[:, 2])
    uv = np.stack([np.arctan2(points[:, 1], points[:, 0]) * 0.035, points[:, 2]], axis=1)
    arm.place("arm", points, faces, normals, _skin_colors(tone, air), uv, np.zeros((len(points), 2)), "skin", armature)


def build(her, armature):
    arm = Arm(her)
    _wool(arm, armature)
    _fingers(arm, armature)
    _forearm(arm, armature)


# --- How they hold things ----------------------------------------------------------------------

# Angles of the joints, see player/grips.py: a hand that lies flat on a wall, one that holds the hand of a child, and a loose fist.
OWN = {
    "flat": {name: [0, 4, 7, 5] for name in FINGERS[1:]} | {"thumb": [-6, 2, 0, 4, 8]},
    "led": {"index": [2, 44, 46, 26], "middle": [0, 50, 48, 28], "ring": [-2, 54, 48, 28], "little": [-4, 56, 46, 28], "thumb": [16, 30, 14, 18, 22]},
    "fist": {"index": [2, 52, 66, 36], "middle": [0, 58, 70, 40], "ring": [-2, 62, 72, 40], "little": [-4, 64, 70, 40], "thumb": [10, 34, 20, 26, 34]},
}


def _numbers(turn):
    q = Matrix([list(row) for row in turn]).to_quaternion()
    return [round(v, 5) for v in (q.x, q.y, q.z, q.w)]


def grip_table():
    """For each hand: the grips by name, each with the place of the wrist and the turn of the hand in the space of the thing, and the
    turns of the fingers against the bone before them. All in the axes of the body, whose arms hang down."""
    names = [f"{name}{i}" for name in FINGERS for i in (1, 2, 3)]
    found = grips()
    for name, angles in OWN.items():
        moves = {"hand": np.eye(4)}
        for finger in FINGERS:
            for i, move in enumerate(bend(finger, angles[finger])):
                moves[f"{finger}{i + 1}"] = move
        found["right"][name] = moves
        mirror = np.diag([-1.0, 1.0, 1.0, 1.0])
        found["left"][name] = {bone: mirror @ move @ mirror for bone, move in moves.items()}
    out = {"names": names}
    for key, side in (("r", "right"), ("l", "left")):
        axes = HAND_AXES if key == "r" else MIRROR @ HAND_AXES @ MIRROR
        out[key] = {}
        for grip, moves in found[side].items():
            whole = {bone: move[:3, :3] @ axes.T for bone, move in moves.items()}
            fingers = []
            for finger in FINGERS:
                above = whole["hand"]
                for i in (1, 2, 3):
                    fingers.append(_numbers(above.T @ whole[f"{finger}{i}"]))
                    above = whole[f"{finger}{i}"]
            out[key][grip] = {"at": [round(float(v), 5) for v in moves["hand"][:3, 3]], "turn": _numbers(whole["hand"]), "fingers": fingers}
    return out
