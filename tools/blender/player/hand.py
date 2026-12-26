"""The right hand of the heroine in a fingerless knitted glove, with the end of a canvas sleeve:
its bones, its shape and its colours. The wrist is the origin, the fingers point to -Z, the back
of the hand looks up and the thumb is on the side of -X. The left hand is its mirror image.
Lengths are in metres."""

import numpy as np

from player.field import box, clouds, cone, ellipsoid, join, noise, oval_cone, smooth, unit, vec

FINGERS = ("thumb", "index", "middle", "ring", "little")
# For each finger: the first joint, the direction of each bone, the lengths of the bones, the
# radii at the joints and at the tip, and the direction that the nail looks in.
_SHAPES = {
    "thumb": (vec(-0.018, -0.009, -0.020), [(-0.66, -0.26, -0.70), (-0.46, -0.20, -0.87), (-0.36, -0.16, -0.92)],
              (0.044, 0.033, 0.025), (0.0135, 0.0112, 0.0098, 0.0080), (-0.66, 0.74, 0.0)),
    "index": (vec(-0.0265, 0.002, -0.084), [(-0.05, -0.05, -1.0)] * 3,
              (0.043, 0.026, 0.0205), (0.0105, 0.0087, 0.0077, 0.0065), (-0.05, 1.0, 0.0)),
    "middle": (vec(-0.0050, 0.005, -0.087), [(0.005, -0.05, -1.0)] * 3,
               (0.047, 0.030, 0.0215), (0.0106, 0.0089, 0.0079, 0.0067), (0.0, 1.0, 0.0)),
    "ring": (vec(0.0150, 0.003, -0.081), [(0.07, -0.05, -1.0)] * 3,
             (0.043, 0.028, 0.0210), (0.0101, 0.0084, 0.0075, 0.0063), (0.05, 1.0, 0.0)),
    "little": (vec(0.0325, -0.003, -0.072), [(0.17, -0.06, -1.0)] * 3,
               (0.034, 0.020, 0.0190), (0.0090, 0.0074, 0.0066, 0.0056), (0.12, 1.0, 0.0)),
}
# The glove ends at this share of the second bone of the thumb and of the first of the others.
GLOVE_ENDS = {"thumb": 0.50, "index": 0.60, "middle": 0.58, "ring": 0.60, "little": 0.62}
GLOVE = 0.0019
# The sleeve begins here behind the wrist and ends outside of the picture.
SLEEVE_FROM, SLEEVE_TO = 0.022, 0.340
SLEEVE_RADII = (0.0400, 0.0585)

SKIN, KNIT, CLOTH, NAIL = range(4)


class Finger:
    """The joints of a finger, and at each of its bones the directions ahead, to the nail and aside."""

    def __init__(self, name):
        start, ways, self.lengths, self.radii, nail = _SHAPES[name]
        self.name = name
        self.ahead = [unit(way) for way in ways]
        self.joints = [start]
        for way, length in zip(self.ahead, self.lengths):
            self.joints.append(self.joints[-1] + way * length)
        self.nail = [unit(np.asarray(nail) - way * (np.asarray(nail) @ way)) for way in self.ahead]
        self.aside = [np.cross(up, way) for up, way in zip(self.nail, self.ahead)]
        self.reach = np.concatenate([[0.0], np.cumsum(self.lengths)])

    def distance(self, p):
        """Bones with round pads below them and a knuckle above."""
        out = None
        for i in range(3):
            a, b = self.joints[i], self.joints[i + 1]
            ra, rb = self.radii[i], self.radii[i + 1]
            up = self.nail[i]
            part = cone(p, a, b, ra, rb)
            middle = (a + b) / 2 - up * (0.0014 if i < 2 else 0.0010)
            pad = ellipsoid(p, middle, (self.aside[i], up, self.ahead[i]),
                            np.array([0.93, 0.92, 0.0]) * (ra + rb) / 2 + np.array([0.0, 0.0, self.lengths[i] * 0.52]))
            part = join(part, pad, 0.004)
            out = part if out is None else join(out, part, 0.0025)
        for i in (1, 2):
            top = self.joints[i] + self.nail[i] * 0.0016
            out = join(out, cone(p, top - self.ahead[i] * 0.003, top + self.ahead[i] * 0.003,
                                 self.radii[i] * 0.88, self.radii[i] * 0.86), 0.004)
        return out

    def place(self, p):
        """Along the finger from its first joint, and beside it: aside and towards the nail."""
        best, along, aside, up = None, None, None, None
        for i in range(3):
            q = p - self.joints[i]
            s = q @ self.ahead[i]
            low = -np.inf if i == 0 else 0.0
            high = np.inf if i == 2 else self.lengths[i]
            d = np.linalg.norm(q - np.clip(s, low, high)[:, None] * self.ahead[i], axis=1)
            x, y = q @ self.aside[i], q @ self.nail[i]
            if best is None:
                best, along, aside, up = d, s + self.reach[i], x, y
            else:
                nearer = d < best - 1e-9
                best = np.where(nearer, d, best)
                along = np.where(nearer, np.clip(s, low, high) + self.reach[i], along)
                aside, up = np.where(nearer, x, aside), np.where(nearer, y, up)
        return along, aside, up


CHAINS = {name: Finger(name) for name in FINGERS}


def bones():
    """The name of each bone, that of its parent, and its ends. The game moves the elbow away from the wrist to
    draw out the sleeve of an arm that reaches far."""
    out = {"hand": (None, vec(0.0, 0.0, 0.0), vec(0.0, 0.0, -0.05)),
           "forearm": ("hand", vec(0.0, 0.0, 0.0), vec(0.0, 0.0, 0.12)),
           "elbow": ("forearm", vec(0.0, 0.0, 0.12), vec(0.0, 0.0, SLEEVE_TO))}
    for name, finger in CHAINS.items():
        for i in range(3):
            parent = "hand" if i == 0 else f"{name}{i}"
            out[f"{name}{i + 1}"] = (parent, finger.joints[i], finger.joints[i + 1])
    return out


# The bare hand


def palm(p):
    out = None
    for name, back in (("index", 0.50), ("middle", 0.42), ("ring", 0.46), ("little", 0.52)):
        end = CHAINS[name].joints[0]
        start = np.array([end[0] * back, 0.001, -0.012])
        bone = cone(p, start, end + vec(0.0, -0.0008, 0.0), 0.0126, CHAINS[name].radii[0] + 0.0006)
        out = bone if out is None else join(out, bone, 0.011)
    # Between the fingers the hand goes on for a third of their first bones.
    names = ("index", "middle", "ring", "little")
    for a, b in zip(names, names[1:]):
        ends = [CHAINS[n].joints[0] + CHAINS[n].ahead[0] * CHAINS[n].lengths[0] * 0.30 - CHAINS[n].nail[0] * 0.0035
                for n in (a, b)]
        out = join(out, cone(p, ends[0], ends[1], 0.0070, 0.0066), 0.009)
    out = join(out, ellipsoid(p, vec(0.020, -0.009, -0.040), np.eye(3), np.array([0.0145, 0.0125, 0.034])), 0.012)
    thenar = unit(vec(-0.42, -0.10, -0.90))
    side = unit(np.cross(vec(0.0, 1.0, 0.0), thenar))
    out = join(out, ellipsoid(p, vec(-0.0205, -0.0115, -0.040), (side, np.cross(thenar, side), thenar),
                              np.array([0.0150, 0.0135, 0.032])), 0.014)
    wrist = oval_cone(p, vec(0.0, -0.001, 0.080), vec(0.0, -0.001, -0.012), vec(1.0, 0.0, 0.0), 0.0290, 0.0262, 0.72)
    return join(out, wrist, 0.018)


def bare(p):
    hand = palm(p)
    thumb = CHAINS["thumb"].distance(p)
    fingers = None
    for name in FINGERS[1:]:
        finger = CHAINS[name].distance(p)
        fingers = finger if fingers is None else np.minimum(fingers, finger)
    return join(join(hand, fingers, 0.006), thumb, 0.012)


# What she wears


def _cut(p, name, shift=0.0):
    """Above zero where the finger is out of the glove."""
    finger = CHAINS[name]
    bone = 1 if name == "thumb" else 0
    end = finger.joints[bone] + finger.ahead[bone] * (finger.lengths[bone] * GLOVE_ENDS[name] + shift)
    ahead = (p - end) @ finger.ahead[bone]
    near = np.linalg.norm(p - end - ahead[:, None] * finger.ahead[bone], axis=1) - 0.0165
    return ahead, near


def glove(p, skin=None):
    skin = bare(p) if skin is None else skin
    out = skin - GLOVE
    for name in FINGERS:
        ahead, near = _cut(p, name)
        # Only this finger and what is ahead of it is cut away.
        along, _, _ = CHAINS[name].place(p)
        own = np.maximum(near, -along) if name != "thumb" else near
        out = np.maximum(out, np.where(own < 0.004, ahead, -0.05))
        hem = np.maximum(skin - GLOVE - 0.0011, np.maximum(np.abs(ahead + 0.0022) - 0.0024, near))
        out = join(out, hem, 0.0012)
    return out


def _sleeve_axis(p):
    along = np.clip((p[:, 2] - SLEEVE_FROM) / (SLEEVE_TO - SLEEVE_FROM), 0.0, 1.0)
    radius = SLEEVE_RADII[0] + (SLEEVE_RADII[1] - SLEEVE_RADII[0]) * along
    # Heavy cloth: it hangs a little below the arm and is never quite round.
    around = np.arctan2(p[:, 1] + 0.004 + 0.004 * along, p[:, 0])
    radius = radius * (1.0 + 0.035 * np.cos(2 * around + 0.5) + 0.02 * np.cos(3 * around + 2.0 + 9.0 * along))
    across = np.hypot(p[:, 0], (p[:, 1] + 0.004 + 0.004 * along) / 0.86)
    return along, around, radius, across


def _wall(p):
    """How far a place is outside of the cloth, folds and all."""
    along, around, radius, across = _sleeve_axis(p)
    ring = np.stack([np.cos(around) * 0.045, np.sin(around) * 0.045, p[:, 2]], axis=1)
    # Folds lie across the arm where the elbow pushes the cloth down to the hem.
    folds = 1.0 - np.abs(noise(ring + vec(0.0, 0.0, 1.0) * (ring[:, :1] * 0.35), np.array([0.050, 0.050, 0.026]), 3))
    folds = (folds ** 3 - 0.45) * 0.0062 * smooth(0.10, 0.34, along)
    folds += 0.0020 * clouds(ring, 0.030, 5, 2)
    return across - radius - folds


def sleeve(p):
    around = _sleeve_axis(p)[1]
    wall = _wall(p)
    # Only the opening is hollow. Farther in, thin cloth would have holes where the folds are steep.
    thick = 0.0034 + 0.10 * smooth(0.028, 0.050, p[:, 2] - SLEEVE_FROM)
    out = np.maximum(np.maximum(wall, -(wall + thick)), SLEEVE_FROM + 0.0012 * np.sin(2 * around) - p[:, 2])
    # The hem is folded over, and a strap with a button holds it together.
    hem = np.maximum(np.maximum(wall - 0.0011, -(wall + 0.003)), np.abs(p[:, 2] - SLEEVE_FROM - 0.014) - 0.0135)
    out = join(out, hem, 0.0010)
    return np.maximum(out, p[:, 2] - SLEEVE_TO)


def body(p):
    skin = bare(p)
    return np.minimum(np.minimum(np.maximum(skin, p[:, 2] - 0.05), np.maximum(glove(p, skin), p[:, 2] - 0.07)), sleeve(p))


# Fine detail, colour


def _nearest_finger(p):
    values = np.stack([CHAINS[name].distance(p) for name in FINGERS])
    return values.argmin(axis=0), values


def _gauss(x, width):
    return np.exp(-np.square(x / width))


def _knit(along, across, wale=0.0032, course=0.0026):
    """Rows of knitted loops: each is a V of two strands. From 0 to 1."""
    column = np.abs(across / wale - np.floor(across / wale) - 0.5) * 2.0
    strand = 0.5 + 0.5 * np.cos(2 * np.pi * (along / course - 0.62 * column))
    return strand ** 0.8 * (0.25 + 0.75 * np.sin(np.pi * np.clip(column * 0.92 + 0.04, 0.0, 1.0)) ** 0.6)


def dress(p, normal):
    """For points on the surface: how far each stands out, its colour as light (not sRGB), its roughness, and
    what it is made of."""
    n = len(p)
    out, rough = np.zeros(n), np.full(n, 0.5)
    colour = np.zeros((n, 3))
    skin = np.maximum(bare(p), p[:, 2] - 0.05)
    knit = np.maximum(glove(p), p[:, 2] - 0.07)
    cloth = sleeve(p)
    kind = np.stack([skin, knit, cloth]).argmin(axis=0)
    which, _ = _nearest_finger(p)
    places = [CHAINS[name].place(p) for name in FINGERS]

    # Skin: pale and worked, redder at the joints and tips, with dirt that does not wash out.
    m = kind == SKIN
    if m.any():
        q = p[m]
        tone = np.tile(vec(0.44, 0.262, 0.176), (len(q), 1))
        lift = np.zeros(len(q))
        dirt = 0.30 * smooth(-0.1, 0.8, clouds(q, 0.012, 11))
        wet = np.full(len(q), 0.44)
        red = np.zeros(len(q))
        for i, name in enumerate(FINGERS):
            own = which[m] == i
            if not own.any():
                continue
            finger = CHAINS[name]
            s, x, y = (value[m][own] for value in places[i])
            r = np.interp(s, finger.reach, finger.radii)
            top = smooth(-0.1, 0.55, y / r)
            under = smooth(-0.15, -0.6, y / r)
            wobble = 0.0007 * noise(q[own], 0.004, 21 + i)
            d = np.zeros(own.sum())
            crease = np.zeros(own.sum())
            for joint, strength in ((1, 1.0), (2, 0.7)):
                at = s - finger.reach[joint] + wobble
                # Below: one or two deep lines. Above: a field of small folds over the knuckle.
                lines = _gauss(at + 0.0010, 0.00055) + (0.8 * _gauss(at - 0.0014, 0.0005) if joint == 1 else 0.0)
                crease += lines * under * strength
                folds = sum(w * _gauss(at - 0.0016 * k - 0.0004 * np.sin(5.0 * x / r + k), 0.00042)
                            for k, w in ((-2, 0.45), (-1, 0.85), (0, 1.0), (1, 0.8), (2, 0.5)))
                crease += folds * top * strength * 0.62
                red[own] += 0.75 * _gauss(at, 0.0062) * top
            d -= 0.00050 * crease
            red[own] += 0.65 * smooth(finger.reach[3] - 0.012, finger.reach[3] + 0.004, s) * (1.0 - 0.4 * top)
            # The nail: a plate with a groove around it.
            half, first = finger.radii[3] * 0.93, finger.reach[2] + finger.lengths[2] * 0.42
            last = finger.reach[3] + finger.radii[3] * 0.62
            middle, long = (first + last) / 2, (last - first) / 2
            inside = 1.0 - ((np.abs(x) / half) ** 3.2 + (np.abs(s - middle) / long) ** 3.2) ** (1 / 3.2)
            inside = np.where(y > 0.25 * r, inside, -1.0)
            plate = smooth(0.0, 0.10, inside)
            d += plate * 0.00028 - 0.00055 * _gauss(inside + 0.03, 0.045) * (y > 0)
            free = plate * smooth(last - 0.0020, last - 0.0012, s)
            nail = np.stack([np.full(own.sum(), v) for v in (0.50, 0.315, 0.235)], axis=1)
            nail = nail * (1 - free[:, None]) + free[:, None] * vec(0.40, 0.35, 0.26)
            shade = tone[own] * (1 - plate[:, None]) + nail * plate[:, None]
            tone[own] = shade
            rim = _gauss(inside + 0.02, 0.05) * (y > 0) + 0.8 * _gauss(s - last - 0.0003, 0.0009) * top
            dirt[own] = np.maximum(dirt[own] * (1 - 0.5 * plate), np.clip(0.60 * crease + 0.75 * rim, 0.0, 0.85))
            wet[own] = np.where(plate > 0.5, 0.27, 0.46 + 0.1 * (1 - top))
            lift[own] = d
        lift += 0.00010 * noise(q, 0.0011, 31) + 0.00007 * noise(q, 0.0006, 32)
        red = np.clip(red + 0.25 * clouds(q, 0.010, 14), 0.0, 1.0)
        tone = tone * (1.0 - red[:, None] * vec(0.06, 0.34, 0.36))
        tone = tone * (1.0 - dirt[:, None]) + dirt[:, None] * vec(0.055, 0.036, 0.024)
        # Freckles and old scratches.
        tone *= (1.0 + 0.13 * clouds(q, 0.006, 15))[:, None]
        scratch = _gauss(noise(q @ np.array([[1, 0.4, 0], [0, 1, 0.5], [0.3, 0, 1]]), np.array([0.05, 0.006, 0.05]), 17) - 0.42, 0.016)
        lift += 0.00012 * scratch * (noise(q, 0.02, 18) > 0.35)
        tone += (scratch * (noise(q, 0.02, 18) > 0.35))[:, None] * vec(0.10, 0.02, 0.01)
        out[m], colour[m], rough[m] = lift, tone, wet

    m = kind == KNIT
    if m.any():
        q = p[m]
        around = np.arctan2(q[:, 1] * 1.4, q[:, 0])
        along, across = -q[:, 2], around * 0.030
        hem = smooth(0.0, 0.012, q[:, 2] - 0.004)
        for i, name in enumerate(FINGERS):
            finger = CHAINS[name]
            s, x, y = (value[m] for value in places[i])
            from_ = 0.012 if name == "thumb" else 0.014
            own = (which[m] == i) & (s > from_)
            along = np.where(own, s, along)
            across = np.where(own, np.arctan2(y, x) * 0.0105, across)
            end = (finger.reach[1] + finger.lengths[1] * GLOVE_ENDS[name] if name == "thumb"
                   else finger.lengths[0] * GLOVE_ENDS[name])
            hem = np.maximum(hem, np.where(which[m] == i, smooth(end - 0.0062, end - 0.0050, s), 0.0))
        loops = _knit(along, across)
        ribs = 0.5 + 0.5 * np.cos(2 * np.pi * across / 0.0030)
        height = loops * (1 - hem) + (0.75 * ribs + 0.25 * loops) * hem
        fuzz = clouds(q, 0.0022, 41, 2)
        out[m] = 0.00085 * (height - 0.5) + 0.00022 * fuzz + 0.0005 * clouds(q, 0.018, 42)
        wool = vec(0.062, 0.056, 0.046) * (1.0 + 0.35 * clouds(q, 0.020, 43)[:, None])
        worn = smooth(0.1, 0.7, clouds(q, 0.030, 44))[:, None]
        wool = wool * (1 - 0.5 * worn) + 0.5 * worn * vec(0.105, 0.090, 0.068)
        # A darned place on the back of the hand, in the yarn that was at hand.
        square = np.abs((q - vec(0.012, 0.016, -0.052)) @ np.array([[1.0, 0.0, -0.25], [0.0, 0.0, 0.0], [0.25, 0.0, 1.0]]))
        spot = smooth(0.0095, 0.0080, square.max(axis=1) + 0.0010 * fuzz)
        weave = 0.5 + 0.5 * np.sign(np.sin(q[:, 0] * 2300.0) * np.sin(q[:, 2] * 2300.0)) * 0.6
        spot = spot * (q[:, 1] > 0.0)
        wool = wool * (1 - spot[:, None]) + spot[:, None] * vec(0.115, 0.058, 0.036) * (0.6 + 0.6 * weave[:, None])
        colour[m] = wool * (0.42 + 0.80 * height[:, None]) * (1.0 + 0.25 * fuzz[:, None])
        rough[m] = 0.86

    m = kind == CLOTH
    if m.any():
        q = p[m]
        around = _sleeve_axis(q)[1]
        depth = q[:, 2] - SLEEVE_FROM
        warp, weft = around * 0.045, depth
        thread = 0.5 * np.sin(2 * np.pi * warp / 0.0012) * np.sin(2 * np.pi * weft / 0.0012)
        stitch = np.zeros(len(q))
        for line in (0.0042, 0.0062, 0.0232):
            dash = smooth(0.30, 0.42, np.abs(warp / 0.0034 - np.floor(warp / 0.0034) - 0.5) * 2 * 0.5 + 0.18)
            stitch += _gauss(depth - line, 0.0005) * (0.4 + 0.6 * dash)
        seam = _gauss(warp + 0.105, 0.0008) * (depth > 0.0275)
        out[m] = 0.00010 * thread + 0.00035 * clouds(q, 0.009, 51) - 0.00055 * stitch - 0.0009 * seam
        cloth_colour = vec(0.105, 0.088, 0.052) * (1.0 + 0.30 * clouds(q, 0.035, 52)[:, None])
        # Water has soaked the hem and dried in rings before; the edges are rubbed pale.
        soaked = smooth(0.075, 0.020, depth + 0.018 * clouds(q, 0.030, 53))
        cloth_colour = cloth_colour * (1.0 - 0.42 * soaked[:, None])
        edge = _gauss(depth - 0.0010, 0.0016) + 0.7 * _gauss(depth - 0.0268, 0.0011)
        rubbed = np.clip(edge * smooth(-0.3, 0.4, noise(q, 0.007, 54)), 0.0, 1.0)
        cloth_colour = cloth_colour * (1 - 0.55 * rubbed[:, None]) + 0.55 * rubbed[:, None] * vec(0.27, 0.22, 0.14)
        cloth_colour += stitch[:, None] * vec(0.050, 0.042, 0.026)
        inner = _wall(q) < -0.0017
        cloth_colour = np.where(inner[:, None], cloth_colour * 0.45, cloth_colour)
        colour[m] = cloth_colour * (1.0 + 0.10 * thread[:, None])
        rough[m] = 0.62 - 0.22 * soaked
    return out, colour, rough, kind


# How the skin follows the bones


def weights(p):
    """The share of each bone in the movement of each point, as {name: array}."""
    shares = [palm(p)] + [CHAINS[name].distance(p) for name in FINGERS]
    fields = np.stack(shares)
    pull = np.exp(-np.clip(fields - fields.min(axis=0), 0.0, 0.05) / 0.0026)
    pull /= pull.sum(axis=0)
    out = {name: np.zeros(len(p)) for name in bones()}
    out["hand"] += pull[0]
    for i, name in enumerate(FINGERS):
        finger = CHAINS[name]
        s, _, _ = finger.place(p)
        first = (-0.014, 0.016) if name == "thumb" else (-0.010, 0.014)
        steps = [smooth(first[0], first[1], s)] + [smooth(-0.0060, 0.0060, s - finger.reach[j]) for j in (1, 2)]
        parts = [1 - steps[0], steps[0] * (1 - steps[1]), steps[1] * (1 - steps[2]), steps[2]]
        out["hand"] += pull[i + 1] * parts[0]
        for j in range(3):
            out[f"{name}{j + 1}"] += pull[i + 1] * parts[j + 1]
    cloth = sleeve(p) < np.minimum(glove(p), bare(p))
    bend = np.where(cloth, 1.0, smooth(-0.006, 0.030, p[:, 2]))
    for name in out:
        out[name] = out[name] * (1 - bend)
    drawn = np.clip((p[:, 2] - 0.10) / (SLEEVE_TO - 0.10), 0.0, 1.0)
    out["forearm"], out["elbow"] = bend * (1 - drawn), bend * drawn
    return out
