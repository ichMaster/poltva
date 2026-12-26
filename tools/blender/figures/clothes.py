"""Clothes: a trunk of cloth with folds, sleeves, trousers, boots, and everything that lies on the
trunk and follows its folds, such as belts, aprons, collars, pockets and patches."""

import math

import numpy as np
from mathutils import Vector

from figures.body import grid_faces, limb_ring, only
from figures.noise import noise, ridged, step
from figures.skeleton import ELBOW, HIP, SHOULDER, SIDES, WRIST, smooth


def trunk_weight(p):
    """Weights of the clothes on the trunk, by height; the skirt and its hem split into four
    parts each."""
    knots = [(0.43, "hem"), (0.57, "skirt"), (0.86, "skirt"), (0.97, "pelvis"), (1.12, "spine"), (1.28, "chest"), (1.45, "chest"),
             (1.51, "head")]
    lower, upper, t = knots[0][1], knots[0][1], 0.0
    for (y0, b0), (y1, b1) in zip(knots, knots[1:]):
        if p.y >= y0:
            lower, upper, t = b0, b1, min((p.y - y0) / (y1 - y0), 1.0)
    result = {}
    for name, w in ((lower, 1.0 - t), (upper, t)):
        if w <= 0.0:
            continue
        if name not in ("skirt", "hem"):
            result[name] = result.get(name, 0.0) + w
            continue
        right = smooth(-0.13, 0.13, p.x)
        front = smooth(0.12, -0.12, p.z)
        for key, side_share in (("r", right), ("l", 1.0 - right)):
            for part, share in (("front", front), ("back", 1.0 - front)):
                bone = f"{name}_{part}_{key}"
                result[bone] = result.get(bone, 0.0) + w * side_share * share
    return result


def shoulder_weight(p):
    """What lies over the shoulders moves with the trunk below it, and beside the trunk with the
    arms, over which it hangs."""
    arm = smooth(0.12, 0.27, abs(p.x)) * smooth(1.455, 1.36, p.y)
    result = {bone: share * (1.0 - 0.88 * arm) for bone, share in trunk_weight(p).items()}
    bone = "upper_arm_r" if p.x > 0 else "upper_arm_l"
    result[bone] = result.get(bone, 0.0) + 0.88 * arm
    return result


def hem_shade(low, high, dark=0.55):
    """Wet and dirty at the hem."""
    return lambda p: dark + (1.0 - dark) * smooth(low, high, p[1])


class Trunk:
    """The surface of the clothes on the trunk for every height and every angle, which is 0 in
    front and grows to the right hand. Its profile is a list of heights with half the width, the
    front and the back."""

    def __init__(self, profile, *, seed=1, pleats=0, pleat_depth=0.0, waist=1.05, creases=1.0, belly=0.0, open_front=0.0):
        self.profile = np.array(profile, dtype=float)
        self.seed, self.pleats, self.pleat_depth = seed, pleats, pleat_depth
        self.waist, self.creases, self.belly, self.open_front = waist, creases, belly, open_front
        self.low, self.high = self.profile[0, 0], self.profile[-1, 0]
        # The net of points that add_trunk() made: angles, heights, points and weights.
        self.net = None

    def on_net(self, angles, heights):
        """Points on the flat faces between the points of the net, and what they weigh. What lies there
        bends with the cloth below it."""
        turns, levels, points, weights = self.net
        found, shares = [], []
        for angle, height in zip(np.ravel(angles), np.ravel(heights)):
            column = min(max(int(np.searchsorted(turns, angle, "right")) - 1, 0), len(turns) - 2)
            row = min(max(int(np.searchsorted(levels, height, "right")) - 1, 0), len(levels) - 2)
            s = min(max((angle - turns[column]) / (turns[column + 1] - turns[column]), 0.0), 1.0)
            t = min(max((height - levels[row]) / (levels[row + 1] - levels[row]), 0.0), 1.0)
            # A face is split from its upper left to its lower right point.
            if s + t <= 1.0:
                parts = ((row, column, 1.0 - s - t), (row, column + 1, s), (row + 1, column, t))
            else:
                parts = ((row + 1, column + 1, s + t - 1.0), (row + 1, column, 1.0 - s), (row, column + 1, 1.0 - t))
            found.append(sum(points[r, c] * share for r, c, share in parts))
            weight = {}
            for r, c, share in parts:
                for bone, w in weights[r * len(turns) + c].items():
                    weight[bone] = weight.get(bone, 0.0) + w * share
            shares.append(weight)
        return np.array(found), shares

    def scaled(self, width, depth):
        """The same clothes for a broader or a thinner body; the neck keeps its size."""
        other = Trunk(self.profile, seed=self.seed, pleats=self.pleats, pleat_depth=self.pleat_depth, waist=self.waist,
                      creases=self.creases, belly=self.belly, open_front=self.open_front)
        t = step(1.47, 1.38, self.profile[:, 0])
        other.profile = self.profile.copy()
        other.profile[:, 1] *= 1 + (width - 1) * t
        other.profile[:, 2:] *= (1 + (depth - 1) * t)[:, None]
        return other

    def at(self, angles, heights, gap=0.0, smoothly=False):
        """Points on the surface, moved out by a gap. smoothly: without the small creases."""
        angles, heights = np.broadcast_arrays(np.asarray(angles, dtype=float), np.asarray(heights, dtype=float))
        angles, heights = angles.ravel(), heights.ravel()
        rows = self.profile
        # A soft line through the profile.
        place = np.interp(heights, rows[:, 0], np.arange(len(rows)))
        index = np.clip(place.astype(int), 0, len(rows) - 2)
        t = (heights - rows[index, 0]) / (rows[index + 1, 0] - rows[index, 0])
        before, after = np.maximum(index - 1, 0), np.minimum(index + 2, len(rows) - 1)
        size = []
        for k in (1, 2, 3):
            a, b, c, d = rows[before, k], rows[index, k], rows[index + 1, k], rows[after, k]
            size.append(b + 0.5 * t * (c - a + t * (2 * a - 5 * b + 4 * c - d + t * (3 * (b - c) + d - a))))
        half, front, back = size
        c, s = np.cos(angles), np.sin(angles)
        front = front + self.belly * np.exp(-((heights - 1.10) / 0.12) ** 2)
        power = 2.0 / 2.3
        x = np.sign(s) * np.abs(s) ** power * half
        ahead = np.sign(c) * np.abs(c) ** power * np.where(c >= 0, front, back)
        out = self._folds(angles, heights, smoothly) + gap
        long = np.maximum(np.hypot(x, ahead), 1e-6)
        points = np.stack([x + out * x / long, heights, -(ahead + out * ahead / long)], axis=1)
        return points

    def _folds(self, angles, heights, smoothly):
        c, s = np.cos(angles), np.sin(angles)
        below = np.clip((self.waist - 0.03 - heights) / max(self.waist - self.low, 0.1), 0.0, 1.0)
        out = np.zeros(len(angles))
        if self.pleats:
            # Folds begin at the belt, some of them join, and they fall wider to the hem.
            wander = 0.5 * noise(np.stack([c * 1.5, s * 1.5, heights * 2.2], axis=1), self.seed)
            wave = 0.5 + 0.5 * np.cos(self.pleats * angles + 2.2 * wander + self.seed)
            other = 0.5 + 0.5 * np.cos((self.pleats * 2 - 1) * angles + 3.0 * wander + 2.0 * self.seed)
            out += self.pleat_depth * below ** 0.7 * (wave ** 1.7 + 0.45 * other ** 1.5 * (1 - 0.5 * below) - 0.55)
        if self.creases <= 0.0:
            return out
        # Cloth hangs from the shoulders, is pressed together at the waist and pulled at the arms.
        round_ = np.stack([c * 2.6, s * 2.6], axis=1)
        chest = step(self.waist - 0.02, self.waist + 0.08, heights) * step(1.45, 1.36, heights)
        slanted = ridged(np.concatenate([round_ * 0.9, (heights * 7.0 + np.abs(s) * 2.6)[:, None]], axis=1), self.seed + 3)
        out += 0.0095 * self.creases * chest * (slanted - 0.45)
        pressed = np.exp(-((heights - self.waist - 0.035) / 0.045) ** 2)
        out += 0.0080 * self.creases * pressed * (ridged(np.concatenate([round_ * 1.5, heights[:, None] * 24], axis=1),
                                                         self.seed + 4) - 0.35)
        skirt = step(self.waist - 0.02, self.waist - 0.12, heights)
        out += 0.0075 * self.creases * skirt * (ridged(np.concatenate([round_ * 1.7, heights[:, None] * 3.0], axis=1),
                                                       self.seed + 5) - 0.45)
        if self.open_front > 0.0:
            # One side of a coat lies over the other.
            edge = angles - 0.16
            out += self.open_front * 0.006 * step(0.03, -0.03, edge) * step(-0.9, -0.3, edge) * step(1.45, 1.41, heights)
        if not smoothly:
            out += 0.0020 * self.creases * noise(np.concatenate([round_ * 6, heights[:, None] * 22], axis=1), self.seed + 6)
        return out

    def normals(self, angles, heights, gap=0.0):
        """Away from the body."""
        angles, heights = np.broadcast_arrays(np.asarray(angles, dtype=float), np.asarray(heights, dtype=float))
        angles, heights = angles.ravel(), heights.ravel()
        turn = self.at(angles + 0.03, heights, gap) - self.at(angles - 0.03, heights, gap)
        low, high = np.maximum(heights - 0.008, self.low), np.minimum(heights + 0.008, self.high)
        rise = self.at(angles, high, gap) - self.at(angles, low, gap)
        normal = np.cross(rise, turn)
        return normal / np.maximum(np.linalg.norm(normal, axis=1)[:, None], 1e-9)


def _metres(angles, heights, radius=0.19):
    return np.stack([np.ravel(angles) * radius, np.ravel(heights)], axis=1)


def add_trunk(body, trunk, shade=None, *, color=(1.0, 1.0, 1.0), slot="coat", uneven=0.010, top=None):
    """The cloth from the hem to the neck, and a strip of its inside at the hem."""
    around = body.pick(42, 16, 7)
    rows = body.pick(40, 12, 7)
    top = top or trunk.high
    if trunk.low < 0.6:
        # More rows where it bends when somebody sits.
        heights = np.concatenate([np.linspace(trunk.low, 0.62, rows // 3, endpoint=False),
                                  np.linspace(0.62, top, rows - rows // 3)])
    else:
        heights = np.linspace(trunk.low, top, rows)
    turns = -math.pi + np.arange(around) * 2 * math.pi / around
    if body.is_close:
        turns = turns - 0.12 * np.sin(2 * turns)
    angles, levels = np.tile(turns, rows), np.repeat(heights, around)
    points = trunk.at(angles, levels)
    # The hem does not hang level.
    sag = uneven * (np.cos(2 * angles + trunk.seed) + 0.6 * np.cos(5 * angles)) * step(trunk.low + 0.18, trunk.low, levels)
    points[:, 1] += sag
    trunk.net = turns, heights, points.reshape(rows, around, 3), [trunk_weight(Vector(p)) for p in points]
    normals = trunk.normals(angles, levels)
    shades = np.ones(len(points)) if shade is None else np.array([shade(p) for p in points])
    colors = np.array(color)[None, :] * shades[:, None]
    # Columns run from the back over the left hand to the front, rows upwards.
    faces = [f[::-1] for f in grid_faces(rows, around, True)]
    body.add(points, faces, slot, trunk_weight, colors, normals=None if body.is_far else normals, places=_metres(angles, levels),
             period=0.38 * math.pi)
    if body.is_close:
        inner = trunk.at(np.tile(turns, 3), np.repeat([trunk.low, trunk.low, trunk.low + 0.10], around), -0.004)
        inner[:, 1] += np.concatenate([sag[:around]] * 2 + [np.zeros(around)])
        inner[:around] = points[:around]
        body.add(inner, grid_faces(3, around, True), slot, trunk_weight, colors[:around].mean(axis=0) * 0.45)


def add_strip(body, trunk, slot, color, corners, *, gap=0.004, columns=None, rows=None, shade=None, weight=trunk_weight,
              edge=0.0035):
    """A piece of cloth on the trunk: corners are the left and right angle at the bottom and at the
    top, and the lowest and highest height. Its edges sink to the cloth below. Without columns and
    rows it has those of the trunk, so that both bend alike when somebody sits."""
    (left0, right0), (left1, right1), low, high = corners
    if body.is_far:
        return
    if columns is None:
        turns, levels = trunk.net[:2]
        left, right = max(left0, left1), min(right0, right1)
        u = [(a - left) / (right - left) for a in turns if left + 0.02 < a < right - 0.02]
        v = [(y - low) / (high - low) for y in levels if low + 0.008 < y < high - 0.008]
        u, v = np.array([0.0, *u, 1.0]), np.array([0.0, *v, 1.0])
    else:
        u, v = np.linspace(0.0, 1.0, columns), np.linspace(0.0, 1.0, rows)
    if body.is_close:
        u, v = np.concatenate([[0.0], u, [1.0]]), np.concatenate([[0.0], v, [1.0]])
    across, up = np.meshgrid(u, v)
    angles = (left0 + (left1 - left0) * up) * (1 - across) + (right0 + (right1 - right0) * up) * across
    heights = low + (high - low) * up
    raised = np.full(across.shape, gap)
    if body.is_close:
        raised[0, :] = raised[-1, :] = raised[:, 0] = raised[:, -1] = gap - edge - 0.002
    flat = angles.ravel(), heights.ravel()
    points = trunk.at(*flat)
    if columns is None:
        points, weight = trunk.on_net(*flat)
    points = points + trunk.normals(*flat) * raised.ravel()[:, None]
    colors = np.tile(np.array(color, dtype=float), (len(points), 1))
    if shade is not None:
        colors[:, :3] *= np.array([shade(p) for p in points])[:, None]
    if body.is_close:
        rim = np.ones(across.shape)
        rim[:2, :] = rim[-2:, :] = 0.80
        rim[:, :2] = rim[:, -2:] = 0.80
        colors[:, :3] *= rim.ravel()[:, None]
    body.add(points, [f[::-1] for f in grid_faces(len(v), len(u))], slot, weight, colors, normals=trunk.normals(*flat),
             places=_metres(*flat))


def add_coat_front(body, trunk, *, low, high, color=(0.92, 0.92, 0.92), slot="coat", buttons=5, at=0.14,
                   button_color=(0.42, 0.36, 0.30)):
    """The edge of a coat that lies over the other side, with its buttons."""
    if body.is_far:
        return
    add_strip(body, trunk, slot, color, ((at - 0.30, at), (at - 0.30, at), low, high), gap=0.0045)
    if not body.is_close:
        return
    for index in range(buttons):
        y = high - 0.035 - (high - max(low, 0.80) - 0.05) * index / max(buttons - 1, 1)
        (place,), (weight,) = trunk.on_net(at - 0.10, y)
        out = Vector(trunk.normals(at - 0.10, y)[0])
        center = Vector(place) + out * 0.0060
        body.loft([limb_ring(center, out, 0.0105), limb_ring(center + out * 0.0035, out, 0.0100),
                   limb_ring(center + out * 0.0030, out, 0.0055)],
                  8, "wood_dark", lambda p: weight, button_color, start=False)


def add_pocket(body, trunk, angle, y, *, wide=0.42, tall=0.15, slot="coat", color=(0.90, 0.90, 0.90)):
    if not body.is_close:
        return
    add_strip(body, trunk, slot, color, ((angle - wide / 2, angle + wide / 2), (angle - wide / 2, angle + wide / 2), y - tall, y),
              gap=0.004)
    add_strip(body, trunk, slot, tuple(0.88 * c for c in color),
              ((angle - wide / 2 - 0.02, angle + wide / 2 + 0.02),) * 2 + (y - 0.045, y + 0.008), gap=0.008)


def add_patch(body, trunk, angle, y, *, wide=0.30, tall=0.085, color=(1.0, 0.85, 0.65), slot="coat", lean=0.05):
    """Mended with another cloth."""
    if not body.is_close:
        return
    add_strip(body, trunk, slot, color,
              ((angle - wide / 2, angle + wide / 2), (angle - wide / 2 + lean, angle + wide / 2 + lean), y - tall / 2,
               y + tall / 2),
              gap=0.0028)


def add_belt(body, trunk, y, *, color=(0.95, 0.85, 0.75), wide=0.042, buckle=True, gap=0.004):
    if body.is_far:
        return
    # On the "near" body with the columns of the trunk, and further out: it lies on its flat faces.
    around = body.pick(40, 16, 0)
    turns = -math.pi + np.arange(around) * 2 * math.pi / around
    half = wide / 2
    steps = ((-half, 0.013), (half, 0.013))
    if body.is_close:
        steps = ((-half, -0.003), (-half + 0.002, 0.005), (half - 0.002, 0.005), (half, -0.003))
    points, normals = [], []
    for dy, out in steps:
        row = trunk.at(turns, y, gap + out, True)
        normal = trunk.normals(turns, y)
        row[:, 1] += dy - 0.006 * np.cos(turns)
        points.append(row)
        normals.append(normal + np.array((0.0, 1.0 if dy > 0 else -1.0, 0.0)) * (0.7 if abs(out) == 0.003 else 0.25))
    normals = np.concatenate(normals)
    faces = [f[::-1] for f in grid_faces(len(steps), around, True)]
    body.add(np.concatenate(points), faces, "wood_dark", trunk_weight, color,
             normals=normals / np.linalg.norm(normals, axis=1)[:, None],
             places=np.stack([np.tile(turns * 0.19, len(steps)), np.repeat([dy for dy, _ in steps], around)], axis=1),
             period=0.38 * math.pi)
    if buckle and body.is_close:
        center = Vector(trunk.at(0.03, y, gap + 0.009, True)[0]) + Vector((0, -0.006, 0))
        frame = [(-0.026, -0.024), (0.026, -0.024), (0.026, 0.024), (-0.026, 0.024)]
        points = [center + Vector((x * f, dy * f, z))
                  for f, z in ((1.0, 0.004), (1.0, -0.002), (0.68, -0.002), (0.68, 0.004)) for x, dy in frame]
        body.add(points, [f[::-1] for f in grid_faces(4, 4, True)], "wood_dark", trunk_weight, (1.0, 0.92, 0.70))


def add_apron(body, trunk, *, hem, bib, color, slot="laundry", spread=1.10, bib_spread=0.55, shade=None, gap=0.010, straps=True):
    """An apron over the front of the clothes, as wide as spread on both sides, with a bib and
    the strings that hold it."""
    if body.is_far:
        return
    waist = trunk.waist
    add_strip(body, trunk, slot, color, ((-spread, spread), (-spread * 0.92, spread * 0.92), hem, waist), gap=gap,
              shade=shade or hem_shade(hem, hem + 0.45, 0.55))
    if bib:
        add_strip(body, trunk, slot, tuple(0.95 * c for c in color),
                  ((-bib_spread * 1.1, bib_spread * 1.1), (-bib_spread * 0.9, bib_spread * 0.9), waist - 0.01, bib),
                  gap=gap, columns=body.pick(8, 4, 0), rows=body.pick(8, 3, 0))
        if straps and body.is_close:
            for side in (1, -1):
                ends = side * bib_spread * 0.80
                add_strip(body, trunk, slot, tuple(0.80 * c for c in color),
                          ((ends - 0.10, ends + 0.10), (side * 0.95 - 0.12, side * 0.95 + 0.12), bib - 0.02, 1.445),
                          gap=gap - 0.002, columns=2, rows=6)
    add_tie(body, trunk, waist, tuple(0.72 * c for c in color), slot, gap)


def add_tie(body, trunk, y, color, slot, gap=0.010):
    """The band of an apron."""
    around = body.pick(30, 12, 0)
    turns = -math.pi + np.arange(around) * 2 * math.pi / around
    points = np.concatenate([trunk.at(turns, y, gap + out, True) + np.array((0, dy, 0))
                             for dy, out in ((-0.017, 0.0), (0.0, 0.007), (0.017, 0.0))])
    body.add(points, [f[::-1] for f in grid_faces(3, around, True)], slot, trunk_weight, color)


# --- Collars ---------------------------------------------------------------------------------

def collar_weight(p):
    t = 0.40 * smooth(1.45, 1.53, p.y)
    return {"chest": 1.0 - t, "head": t}


def add_coat_collar(body, trunk, color, *, slot="coat", tall=0.048, lapels=0.150, raised=0.0, spread=0.0):
    """A collar that is turned down, or up when raised is 1, and lapels on the chest."""
    if body.is_far:
        return
    around = body.pick(26, 9, 0)
    turns = np.linspace(0.30, 2 * math.pi - 0.30, around)
    c, s = np.cos(turns), np.sin(turns)
    foot = np.stack([(0.078 + spread) * s, np.full(around, 1.440) + 0.018 * (0.5 - 0.5 * c), -(0.068 + spread) * c + 0.013], axis=1)
    out = np.stack([s, np.zeros(around), -c], axis=1)
    ahead = np.maximum(c, 0.0) ** 2
    height = tall * (1.0 - 0.35 * ahead)
    stand = foot + out * 0.004 + np.outer(height, (0, 1, 0))
    lie = 1.0 - raised
    edge = stand + out * (0.030 * lie + 0.010)
    edge = edge + np.outer(-height * 1.15 * lie + 0.004 * raised + 0.004 * np.sin(5 * turns), (0, 1, 0))
    if body.is_close:
        rows = [foot - out * 0.004, stand - out * 0.004, stand + np.array((0, 0.004, 0)),
                stand + out * 0.010 * (1 + lie) - np.array((0, 0.004 * lie, 0)), edge, edge - out * 0.007 + np.array((0, 0.004, 0))]
        shades = np.repeat([0.40, 0.55, 0.95, 1.0, 0.95, 0.45], around)
    else:
        rows, shades = [foot, stand, edge], np.repeat([0.45, 0.95, 0.95], around)
    if raised > 0.5:
        # It shows its outer side as well.
        if body.is_close:
            rows = rows[:4] + [(foot + stand) / 2 + out * 0.0135, foot + out * 0.0130]
        else:
            rows = [foot - out * 0.004, stand, foot + out * 0.010]
    points = np.concatenate(rows)
    colors = np.array(color)[None, :] * shades[:, None]
    # Rows run from the neck up and over, columns from the front over the right hand.
    body.add(points, grid_faces(len(rows), around), slot, collar_weight, colors)
    if lapels > 0.0:
        for side in (1, -1):
            _add_lapel(body, trunk, side, color, slot, lapels)


def _add_lapel(body, trunk, side, color, slot, long):
    """A flap from the collar down to the first button, folded outwards."""
    rows, columns = body.pick((8, 5), (4, 2), (0, 0))
    points, angles, heights = [], [], []
    for v in np.linspace(0.0, 1.0, rows):
        y = 1.432 - long * (1 - v)
        inner = side * (0.05 + 0.22 * v)
        wide = 0.46 * math.sin(min(v * 1.12, 1.0) * math.pi * 0.62) ** 0.8 + 0.02
        for u in np.linspace(0.0, 1.0, columns):
            angles.append(inner + side * wide * u)
            heights.append(y)
    thick = np.array([0.0075 + 0.004 * math.sin(math.pi * u) for _ in range(rows) for u in np.linspace(0.0, 1.0, columns)])
    points = trunk.at(angles, heights) + trunk.normals(angles, heights) * thick[:, None]
    faces = grid_faces(rows, columns)
    rim = np.array([0.78 if u > 0.9 or v < 0.05 or v > 0.95 else 1.0
                    for v in np.linspace(0, 1, rows) for u in np.linspace(0, 1, columns)])
    body.add(points, [f[::-1] for f in faces] if side > 0 else faces, slot, trunk_weight, np.array(color)[None, :] * rim[:, None],
             normals=trunk.normals(angles, heights),
             places=_metres(np.array(angles), np.array(heights)))


def add_shirt(body, color=(0.92, 0.88, 0.80), *, slot="laundry", tall=0.030, wide=0.0):
    """What shows of a shirt between the lapels: a small collar."""
    if not body.is_close:
        return
    around = 22
    turns = np.linspace(0.16, 2 * math.pi - 0.16, around)
    c, s = np.cos(turns), np.sin(turns)
    out = np.stack([s, np.zeros(around), -c], axis=1)
    foot = np.stack([(0.066 + wide) * s, 1.440 + 0.016 * (0.5 - 0.5 * c), -(0.056 + wide) * c + 0.014], axis=1)
    rows = [foot, foot + np.array((0, tall, 0)), foot + out * 0.006 + np.array((0, tall + 0.002, 0)),
            foot + out * 0.012 + np.array((0, 0.002, 0))]
    shades = np.repeat([0.5, 0.7, 1.0, 0.9], around)
    body.add(np.concatenate(rows), grid_faces(4, around), slot, collar_weight, np.array(color)[None, :] * shades[:, None])
    # The breast of the shirt between the lapels.
    points = [(-0.060, 1.446, -0.052), (0.060, 1.446, -0.052), (-0.052, 1.390, -0.108), (0.052, 1.390, -0.108),
              (-0.030, 1.300, -0.135), (0.030, 1.300, -0.135)]
    body.add(points, [(0, 1, 3, 2), (2, 3, 5, 4)], slot, trunk_weight, tuple(0.75 * c_ for c_ in color))


def add_neck_scarf(body, trunk, color, *, slot="laundry", size=1.0, end=0.20, thick=0.021, up=0.0):
    """A scarf that is wound twice round the neck, with one end on the breast of the trunk."""
    if body.is_far:
        return
    around, across = body.pick((30, 9), (11, 4), (0, 0))
    color = np.array(color, dtype=float)
    turns = ((1.452, 0.098, 1.05), (1.480, 0.086, 0.95)) if body.is_close else ((1.462, 0.094, 1.5),)
    for turn, (y, wide, high) in enumerate(turns):
        points, colors = [], []
        for i in range(around):
            a = 2 * math.pi * i / around
            tilt = 0.012 * math.sin(a + turn * 2.4) - 0.012 * math.cos(a)
            middle = Vector((wide * size * math.sin(a), y + up + tilt, -(wide * size * 0.94) * math.cos(a) + 0.010))
            out = Vector((math.sin(a), 0, -math.cos(a)))
            for k in range(across):
                b = 2 * math.pi * k / across
                ridge = 1.0 + 0.22 * math.cos(3 * b + 2 * a + turn) + 0.10 * math.cos(5 * a + b)
                points.append(middle + out * (math.cos(b) * thick * ridge) + Vector((0, math.sin(b) * thick * high * ridge, 0)))
                shade = color.copy()
                shade[:3] *= min(0.80 + 0.20 * ridge, 1.0)
                colors.append(shade)
        faces = [(i * across + k, i * across + (k + 1) % across, (i + 1) % around * across + (k + 1) % across,
                  (i + 1) % around * across + k) for i in range(around) for k in range(across)]
        body.add(points, faces, slot, collar_weight, np.array(colors))
    if end > 0.0 and body.is_close:
        for left, right, low, gap in ((0.02, 0.44, 1.440 - end, 0.013), (-0.20, 0.20, 1.440 - 0.72 * end, 0.020)):
            add_strip(body, trunk, slot, color, ((left, right), (left + 0.06, right - 0.06), low, 1.444), gap=gap, columns=7,
                      rows=8, edge=0.004)


# --- Over the shoulders ----------------------------------------------------------------------

def add_mantle(body, sections, slot, color, *, seed=5, folds=9, depth=0.016, front=0.0, back=0.0, sides=0.0, border=None,
               crossed=False):
    """A shawl or a cape over the shoulders and the upper arms. sections as in the profile of a
    trunk, from the edge to the neck. front and back: metres by which the edge hangs lower there,
    sides: by which it lies higher over the arms.
    border: the colour of its edge. crossed: one end lies over the other in front."""
    shape = Trunk(sections, seed=seed, creases=0.0)
    around, rows = body.pick((52, 15), (18, 6), (8, 3))
    turns = -math.pi + np.arange(around) * 2 * math.pi / around
    angles, shares = np.tile(turns, rows), np.repeat(np.linspace(0.0, 1.0, rows) ** 0.85, around)
    heights = shape.low + (shape.high - shape.low) * shares
    free = (1.0 - shares) ** 0.8

    def place(angles, heights):
        free = np.clip((shape.high - heights) / (shape.high - shape.low), 0.0, 1.0)
        c, s = np.cos(angles), np.sin(angles)
        wander = noise(np.stack([c * 1.6, s * 1.6, heights * 3], axis=1), seed)
        wave = (0.5 + 0.5 * np.cos(folds * angles + 2.4 * wander + seed)) ** 1.6
        small = ridged(np.stack([c * 3, s * 3, heights * 13 + np.abs(s) * 3], axis=1), seed + 1)
        out = depth * free ** 0.8 * (wave - 0.35) + 0.006 * small * free ** 0.4
        if crossed:
            # The upper end begins on the right breast and runs down to the left.
            line = 0.55 - 1.9 * (shape.high - heights) / (shape.high - shape.low)
            out = out + 0.012 * step(0.05, -0.05, angles - line) * step(-1.9, -1.3, angles)
        points = shape.at(angles, heights)
        way = points * np.array((1, 0, 1))
        way /= np.maximum(np.linalg.norm(way, axis=1)[:, None], 1e-6)
        points = points + way * out[:, None]
        lower = back * np.maximum(-c, 0.0) ** 2.5 + front * np.maximum(c, 0.0) ** 2.5 - sides * s ** 4
        points[:, 1] -= free ** 1.4 * (lower + 0.012 * np.cos(folds * angles + 1.0))
        return points

    points = place(angles, heights)
    turn = place(angles + 0.03, heights) - place(angles - 0.03, heights)
    rise = place(angles, np.minimum(heights + 0.008, shape.high)) - place(angles, np.maximum(heights - 0.008, shape.low))
    normals = np.cross(rise, turn)
    normals /= np.maximum(np.linalg.norm(normals, axis=1)[:, None], 1e-9)
    colors = np.tile(np.array(color, dtype=float), (len(points), 1))
    if border is not None:
        near_edge = (shares < 0.16) & (shares > 0.0)
        colors[near_edge] = border
    if body.is_close:
        points = np.concatenate([points[:around] - normals[:around] * 0.007, points])
        normals = np.concatenate([normals[:around] * 0.2 + np.array((0, -0.9, 0)), normals])
        colors = np.concatenate([colors[:around] * 0.5, colors])
        angles, heights = np.concatenate([angles[:around], angles]), np.concatenate([heights[:around], heights])
        rows += 1
    faces = [f[::-1] for f in grid_faces(rows, around, True)]
    body.add(points, faces, slot, shoulder_weight, colors, normals=None if body.is_far else normals,
             places=_metres(angles, heights, 0.26), period=0.52 * math.pi)


# --- Sleeves, trousers and boots -------------------------------------------------------------

def add_sleeves(body, girth=1.0, *, slim=1.0, out=0.0, seed=2, color=(1.0, 1.0, 1.0), slot="coat", cuff=0.0, cuff_color=None,
                short=0.0, creases=1.0, shoulders=1.0, hidden=1.0):
    """slim makes the shoulders narrower and out moves the arms away from the body. cuff: how far
    the sleeve is turned up. short: metres by which it ends before the wrist. hidden: the share of
    their thickness that shoulders keep under a cape."""
    for key, side in SIDES.items():
        _add_sleeve(body, key, side, girth, slim, out, seed, color, slot, cuff, cuff_color, short, creases, shoulders, hidden)


def _add_sleeve(body, key, side, girth, slim, out, seed, color, slot, cuff, cuff_color, short, creases, shoulders, hidden):
    upper, fore = f"upper_arm_{key}", f"forearm_{key}"
    down, low = (ELBOW - SHOULDER).normalized(), (WRIST - ELBOW).normalized()
    line = [((0.098, 1.392, 0.004), (1, -0.35, 0), 0.040), ((0.142, 1.376, 0.002), (1, -0.70, 0), 0.056 * shoulders),
            ((0.172, 1.342, 0.001), (0.6, -1, 0), 0.0630 * shoulders),
            ((0.192, 1.295, 0.002), (0.22, -1, 0), 0.0612), ((0.206, 1.225, 0.005), down, 0.0570),
            ((0.217, 1.160, 0.010), down, 0.0540),
            ((0.222, 1.112, 0.013), down + low, 0.0545), ((0.227, 1.060, 0.008), low, 0.0525),
            ((0.233, 0.965, -0.008), low, 0.0470), ((0.238, 0.882, -0.019), low, 0.0445)]
    line = [(Vector((c[0] * (slim if i < 4 else 1.0) + out * min(i / 3, 1), *c[1:])), Vector(a).normalized(),
             r * girth * (hidden if i < 4 else 1.0)) for i, (c, a, r) in enumerate(line)]
    ends = np.array([0.0] + [(b[0] - a[0]).length for a, b in zip(line, line[1:])]).cumsum()
    total = ends[-1] - short
    rows, around = body.pick((25, 14), (7, 6), (4, 4))
    ways = np.linspace(0.0, total, rows)
    elbow = float(ends[6])
    if body.is_close:
        # More of them at the elbow.
        ways = ways + 0.030 * np.sin((ways - elbow) / total * 2 * math.pi) * -1.0
        ways[0], ways[-1] = 0.0, total
    places = np.stack([[c.x for c, _, _ in line], [c.y for c, _, _ in line], [c.z for c, _, _ in line]], axis=1)
    axes = np.array([a[:] for _, a, _ in line])
    radii = np.array([r for *_, r in line])

    def at(ways, angles):
        center = np.stack([np.interp(ways, ends, places[:, i]) for i in range(3)], axis=1)
        axis = np.stack([np.interp(ways, ends, axes[:, i]) for i in range(3)], axis=1)
        axis /= np.linalg.norm(axis, axis=1)[:, None]
        radius = np.interp(ways, ends, radii)
        ahead = np.array((0.0, 0.0, -1.0)) - axis * (axis @ np.array((0.0, 0.0, -1.0)))[:, None]
        ahead /= np.linalg.norm(ahead, axis=1)[:, None]
        across = np.cross(axis, ahead)
        c, s = np.cos(angles), np.sin(angles)
        # Creases lie across the bend of the elbow and run round the lower sleeve.
        near = np.exp(-((ways - elbow) / 0.075) ** 2)
        lower = step(elbow, total, ways) * 0.75
        ring_ = ridged(np.stack([c * 1.1, s * 1.1, ways * 27], axis=1), seed + side)
        out = creases * girth * (0.0105 * near * (ring_ - 0.35) * (0.65 + 0.35 * c) + 0.0080 * lower * (ring_ - 0.35))
        out = out + creases * 0.0055 * (ridged(np.stack([c * 1.3 + 4, s * 1.3, ways * 8 + c * 0.8], axis=1),
                                               seed + 2) - 0.4) * step(0.03, 0.10, ways)
        radius = radius + out
        return center + ahead * (c * radius)[:, None] + across * (s * radius)[:, None] * 0.96

    angles = np.tile(np.arange(around) * 2 * math.pi / around, rows)
    levels = np.repeat(ways, around)
    points = at(levels, angles)
    normals = np.cross(at(levels, angles + 0.05) - at(levels, angles - 0.05),
                       at(np.minimum(levels + 0.006, total), angles) - at(np.maximum(levels - 0.006, 0.0), angles))
    normals /= np.maximum(np.linalg.norm(normals, axis=1)[:, None], 1e-9)

    def weight(p):
        # By the way along the arm: x tells it at the shoulder and y below.
        arm = smooth(0.105, 0.190, abs(p.x) - out) if p.y > 1.27 else 1.0
        if p.y > 1.27:
            return {"chest": 1.0 - arm, upper: arm}
        t = smooth(ELBOW.y + 0.055, ELBOW.y - 0.055, p.y)
        return {upper: 1.0 - t, fore: t}

    inside = 0.72 + 0.28 * step(0.10, 0.19, points[:, 0])
    worn = np.ones(len(points)) - 0.14 * np.exp(-((levels - total) / 0.03) ** 2)
    colors = np.array(color)[None, :] * (inside * worn)[:, None]
    faces = grid_faces(rows, around, True)
    if normals[around].dot(points[around] - points[around * 2 - around // 2]) < 0:
        faces = [f[::-1] for f in faces]
    body.add(points, faces, slot, weight, colors, normals=None if body.is_far else normals, mirror=side, group=f"arm_{key}",
             places=np.stack([angles * 0.055, levels], axis=1), period=0.11 * math.pi)
    if body.is_close:
        # The end of the sleeve is open, and dark inside.
        center, axis = Vector(places[-1]) - low * short, low
        r = float(np.interp(total, ends, radii))
        if cuff > 0.0:
            turned_up = [limb_ring(center - axis * cuff, axis, r + 0.006), limb_ring(center - axis * cuff, axis, r + 0.0115),
                         limb_ring(center - axis * cuff * 0.4, axis, r + 0.0125),
                         limb_ring(center + axis * 0.004, axis, r + 0.0100),
                         limb_ring(center + axis * 0.004, axis, r - 0.003), limb_ring(center - axis * 0.02, axis, r - 0.008)]
            body.loft(turned_up, 14, slot, weight, cuff_color or tuple(0.90 * c for c in color), mirror=side, start=False,
                      group=f"arm_{key}")
        else:
            body.loft([limb_ring(center - axis * 0.003, axis, r + 0.001), limb_ring(center + axis * 0.003, axis, r - 0.001),
                       limb_ring(center + axis * 0.001, axis, r - 0.006), limb_ring(center - axis * 0.02, axis, r - 0.010)],
                      14, slot, weight, tuple(0.55 * c for c in color), mirror=side, start=False, group=f"arm_{key}")


def add_legs(body, top, girth=1.0, *, boot_top=0.30, boots=1.0, color=(0.62, 0.62, 0.62), slot="coat", boot_color=(1.0, 1.0, 1.0),
             seed=8, wraps=False):
    """Trousers from the given height down, and boots into which they are put. wraps: cloth is
    wound round the calves instead of high boots."""
    for key, side in SIDES.items():
        _add_leg(body, key, side, top, girth, boot_top, boots, color, slot, boot_color, seed, wraps)


def _add_leg(body, key, side, top, girth, boot_top, boots, color, slot, boot_color, seed, wraps):
    thigh, shin, foot = f"thigh_{key}", f"shin_{key}", f"foot_{key}"

    def leg_weight(p):
        t = smooth(0.55, 0.43, p.y)
        return {thigh: 1.0 - t, shin: t}

    end = boot_top - 0.03 if not body.is_far else 0.10
    long = top > 0.70
    rows, around = body.pick((22 if long else 11, 14), (6 if long else 3, 6), (3, 4))
    heights = np.linspace(top, end, rows)
    angles = np.tile(np.arange(around) * 2 * math.pi / around, rows)
    levels = np.repeat(heights, around)

    def at(angles, levels):
        c, s = np.cos(angles), np.sin(angles)
        radius = np.interp(levels, [0.10, 0.27, 0.36, 0.44, 0.50, 0.62, 0.76, 0.92],
                           [0.052, 0.058, 0.066, 0.064, 0.066, 0.075, 0.084, 0.088]) * girth
        # Creases behind and above the knee, and the cloth that hangs over the boots.
        near = np.exp(-((levels - 0.49) / 0.08) ** 2)
        over = np.exp(-((levels - boot_top - 0.035) / 0.040) ** 2)
        lines = ridged(np.stack([c * 1.2 + side * 5, s * 1.2, levels * 24], axis=1), seed)
        broad = ridged(np.stack([c * 1.4, s * 1.4 + side * 7, levels * 6], axis=1), seed + 1)
        radius = radius + 0.0085 * near * (lines - 0.4) + 0.012 * over * (0.4 + 0.8 * lines) + 0.0055 * (broad - 0.4)
        calf = 0.010 * np.exp(-((levels - 0.34) / 0.07) ** 2)
        return np.stack([HIP.x + s * radius, levels, 0.004 - c * radius + calf], axis=1)

    points = at(angles, levels)
    normals = np.cross(at(angles, levels + 0.005) - at(angles, levels - 0.005),
                       at(angles + 0.05, levels) - at(angles - 0.05, levels))
    normals /= np.maximum(np.linalg.norm(normals, axis=1)[:, None], 1e-9)
    worn = 1.0 + 0.18 * np.exp(-((levels - 0.50) / 0.05) ** 2) * np.maximum(np.cos(angles), 0.0)
    colors = np.clip(np.array(color)[None, :] * worn[:, None], 0, 1)
    if top > 0.0 and end < top:
        body.add(points, grid_faces(rows, around, True), slot, leg_weight, colors, normals=None if body.is_far else normals,
                 mirror=side,
                 places=np.stack([angles * 0.07, levels], axis=1), period=0.14 * math.pi)
    _add_boot(body, side, shin, foot, boot_top, boots, boot_color, wraps, girth)


def _add_boot(body, side, shin, foot, boot_top, boots, color, wraps, girth):
    turn = math.tan(math.radians(6))
    # Ahead from the heel: z, the height and thickness of the upper leather, and half its width.
    upper = [(0.082, 0.050, 0.030, 0.024), (0.070, 0.056, 0.044, 0.034), (0.040, 0.062, 0.052, 0.038), (0.005, 0.064, 0.054, 0.039),
             (-0.030, 0.058, 0.046, 0.041), (-0.070, 0.050, 0.036, 0.045),
             (-0.110, 0.044, 0.029, 0.049), (-0.145, 0.041, 0.026, 0.048), (-0.175, 0.038, 0.022, 0.040),
             (-0.196, 0.034, 0.015, 0.026)]
    if not body.is_close:
        upper = [upper[0], upper[2], upper[5], upper[9]]
    if body.is_far:
        upper = [upper[0], upper[3]]

    def foot_ring(z, y, high, wide):
        return limb_ring((HIP.x - z * turn, max(y, high * 0.6) * boots, z * boots), (0, 0, -1), high * boots, wide * boots,
                         up=Vector((0, 1, 0)), power=2.5)

    def leather(p):
        mud = 0.55 + 0.45 * smooth(0.0, 0.07, p[1])
        return tuple(c * mud for c in color)

    rings = [foot_ring(*section) for section in upper]
    if body.is_far:
        body.loft(rings, 4, "wood_dark", only(foot), mirror=side, start=False)
        return
    base = len(body.points)
    body.loft(rings, body.pick(12, 6, 0), "wood_dark", only(foot), leather, mirror=side)
    for index in range(base, len(body.points)):
        # Flat below.
        body.points[index].y = max(body.points[index].y, 0.004)
    if body.is_close:
        # A sole with a heel.
        outline = [(0.084, 0.022), (0.060, 0.037), (0.0, 0.036), (-0.070, 0.047), (-0.125, 0.052), (-0.170, 0.044), (-0.203, 0.020)]
        points = []
        for y in (0.0, 0.017):
            points += [(HIP.x - z * turn + s * w * boots, y, z * boots) for s in (1, -1) for z, w in outline]
        n = len(outline)
        loop = list(range(n)) + list(range(2 * n - 1, n - 1, -1))
        faces = [(loop[i], loop[(i + 1) % (2 * n)], loop[(i + 1) % (2 * n)] + 2 * n,
                  loop[i] + 2 * n) for i in range(2 * n)] + [tuple(loop[::-1])]
        body.add(points, faces, "wood_dark", only(foot), (0.45, 0.42, 0.40), mirror=side)

    def shaft_weight(p):
        t = smooth(0.15, 0.07, p.y)
        return {shin: 1.0 - t, foot: t}

    around = body.pick(14, 6, 0)
    if wraps:
        rows = body.pick(13, 3, 0)
        rings = [limb_ring((HIP.x, 0.07 + (boot_top - 0.06) * i / (rows - 1), 0.006 + 0.008 * math.sin(i / (rows - 1) * 2.6)),
                           (0, 1, 0), (0.050 + 0.014 * math.sin(i / (rows - 1) * 2.4) + 0.0035 * (i % 2))
                           * girth) for i in range(rows)]
        body.loft(rings, around, "laundry", shaft_weight, (0.62, 0.55, 0.44), mirror=side, start=False, end=False)
        return
    creases = lambda t, a: (1.0 + 0.055 * math.exp(-((t - 0.28) / 0.20) ** 2) * math.cos(t * 42 + 1.4 * math.cos(a))
                            + 0.02 * math.cos(3 * a + 5 * t))
    levels = [(0.062, 0.002, 0.061, 0.044), (0.085, 0.004, 0.058, 0.046), (0.110, 0.006, 0.056, 0.048),
              (0.135, 0.008, 0.056, 0.050), (0.160, 0.008, 0.058, 0.053), (0.200, 0.007, 0.062, 0.058),
              (0.250, 0.006, 0.068, 0.064), (boot_top, 0.004, 0.073, 0.069), (boot_top + 0.002, 0.004, 0.068, 0.064),
              (boot_top - 0.03, 0.004, 0.062, 0.058)]
    levels = [level for level in levels if level[0] <= boot_top + 0.002]
    if not body.is_close:
        levels = [levels[0], levels[3], levels[-3]]
    rings = [limb_ring((HIP.x, y, z), (0, 1, 0), d * boots, w * boots) for y, z, d, w in levels]
    body.loft(rings, around, "wood_dark", shaft_weight, leather, mirror=side, start=False, end=False,
              shape=creases if body.is_close else None)
