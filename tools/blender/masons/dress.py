"""The body of a guard below the head: coat, apron, belt, arms with fists, legs and boots, and
what he carries."""

import math

from mathutils import Matrix, Vector

from masons.sculpt import CLOTH, GLOW, LEATHER, METAL, SKIN, WOOD, ladder, noise, rounded, spline, tube, turns
from masons.skeleton import (ANKLE, BALL, BELT_HAMMER, ELBOW, GRIP, HEEL_Z, HIP, KNEE, SHOULDER, SIDES, WRIST, mirrored,
                             smooth)

FRONT = Vector((0, 0, -1))
BELT_Y = 1.065
# The coat from the hem to the neck: height, half width, front, back.
COAT = [
    (0.595, 0.250, 0.200, 0.212), (0.700, 0.238, 0.190, 0.202), (0.850, 0.219, 0.175, 0.185), (0.960, 0.200, 0.163, 0.169),
    (1.040, 0.181, 0.151, 0.147), (1.075, 0.179, 0.150, 0.144), (1.140, 0.188, 0.158, 0.151), (1.240, 0.202, 0.166, 0.163),
    (1.340, 0.207, 0.162, 0.167), (1.405, 0.200, 0.143, 0.155), (1.450, 0.172, 0.118, 0.137), (1.482, 0.134, 0.097, 0.118),
    (1.512, 0.092, 0.080, 0.096),
]
LEATHER_BROWN = (0.075, 0.042, 0.022)
APRON = (0.078, 0.047, 0.026)
BOOTS = (0.040, 0.027, 0.018)
IRON = (0.115, 0.112, 0.110)
STEEL = (0.300, 0.290, 0.275)
BRASS = (0.50, 0.33, 0.13)
HANDLE = (0.270, 0.180, 0.095)


def skirt_shares(p):
    """How the cloth below the belt follows its four halves."""
    right = smooth(-0.12, 0.12, p.x)
    front = smooth(0.09, -0.09, p.z)
    return {("front", "r"): right * front, ("front", "l"): (1 - right) * front,
            ("back", "r"): right * (1 - front), ("back", "l"): (1 - right) * (1 - front)}


def trunk_weight(p, *_):
    if p.y < 1.00:
        hangs = smooth(1.00, 0.86, p.y)
        low = smooth(0.70, 0.58, p.y)
        result = {"pelvis": 1 - hangs} if hangs < 1 else {}
        for (part, key), share in skirt_shares(p).items():
            if share <= 0:
                continue
            if part == "front" and low > 0:
                result[f"hem_front_{key}"] = hangs * share * low
                result[f"skirt_front_{key}"] = hangs * share * (1 - low)
            else:
                result[f"skirt_{part}_{key}"] = hangs * share
        return result
    result = ladder([(1.02, "pelvis"), (1.13, "spine"), (1.19, "spine"), (1.31, "chest"), (1.46, "chest"), (1.53, "neck")])(p)
    # The shoulders rise with the arms.
    lifted = 0.8 * smooth(0.07, 0.19, abs(p.x)) * smooth(1.33, 1.42, p.y)
    if lifted > 0:
        result = {bone: w * (1 - lifted) for bone, w in result.items()}
        result["clavicle_r" if p.x > 0 else "clavicle_l"] = lifted
    return result


class Coat:
    """The surface of the coat, so that the apron, the belt and the straps lie on it."""

    def __init__(self, girth=1.0, belly=0.0, seed=0.0):
        self.girth, self.belly, self.seed = girth, belly, seed

    def at(self, angle, y, gap=0.0, folds=1.0):
        w, f, b = spline(COAT, y)
        stout = smooth(1.49, 1.40, y)
        w *= 1 + (self.girth - 1) * stout
        f *= 1 + (self.girth - 1) * stout
        b *= 1 + (self.girth - 1) * stout
        f += self.belly * math.exp(-((y - 1.13) / 0.13) ** 2)
        c, n = rounded(angle, 2.35)
        depth = f if c >= 0 else b
        # The hollow of the back and the blades beside it.
        if c < 0:
            depth -= 0.010 * math.exp(-(n / 0.25) ** 2) * smooth(1.05, 1.2, y) * smooth(1.46, 1.38, y)
        reach = 1.0 + folds * self._folds(angle, y)
        gap_x = gap * abs(n)
        return Vector((-n * (w * reach + gap_x), y, -c * (depth * reach + gap)))

    def _folds(self, angle, y):
        s = self.seed
        below = smooth(1.03, 0.62, y)
        result = below * 0.050 * math.cos(7 * angle + 0.9 * math.sin(2 * angle + s) + s)
        result += below * 0.020 * noise(math.cos(angle) * 5, math.sin(angle) * 5, y * 4 + s)
        # The belt gathers the cloth above and below it.
        near_belt = math.exp(-((y - BELT_Y) / 0.075) ** 2)
        result += near_belt * 0.030 * noise(math.cos(angle) * 9, math.sin(angle) * 9, y * 3 + s)
        # It lies loose on the chest and the back.
        result += 0.028 * noise(math.cos(angle) * 3.2, math.sin(angle) * 3.2, y * 8 + s) * smooth(1.08, 1.18, y) * smooth(1.48, 1.40, y)
        # What is pulled together over the belt hangs a little over it.
        return result + 0.040 * math.exp(-((y - 1.118) / 0.022) ** 2)


def add_coat(body, coat, color):
    rows_y = [0.595, 0.602, 0.65, 0.71, 0.78, 0.85, 0.92, 0.985, 1.03, 1.065, 1.095, 1.118, 1.15, 1.20, 1.26, 1.32, 1.375, 1.41, 1.44, 1.465, 1.488, 1.512]
    angles = turns(36)
    # The hem has a thickness: the first row lies inside.
    rows = [[coat.at(a, y, -0.012 if r == 0 else 0.0) for a in angles] for r, y in enumerate(rows_y)]
    body.surface(rows, CLOTH, lambda p, r, s: [c * (0.55 if r == 0 else 0.78 + 0.22 * smooth(0.60, 0.95, p.y)) for c in color], trunk_weight,
                 lime=lambda p, r, s: 0.42 * smooth(0.95, 0.62, p.y) + 0.12)
    # Where the left side lies over the right one, with brass buttons.
    edge = [[coat.at(a, y, gap) for a, gap in ((-0.42, 0.001), (-0.40, 0.0055), (-0.16, 0.0045), (0.10, 0.001))] for y in (1.330, 1.370, 1.405, 1.435, 1.462, 1.482)]
    body.surface(edge, CLOTH, [c * 0.92 for c in color], trunk_weight, closed=False, lime=0.12)
    for y in (1.375, 1.442):
        middle = coat.at(-0.27, y, 0.0045)
        body.surface([tube(middle + Vector((0, 0, -dz)), (0, 0.05, -1), (0, 1, 0), size, size, size, turns(7)) for dz, size in ((0.0, 0.0105), (0.0035, 0.0100), (0.0050, 0.0060))], METAL,
                     BRASS, trunk_weight, caps=(False, True))


def add_collar(body, color, height=0.080, open_deg=24.0, spread=1.0):
    """The collar of the coat, turned up against the draught and open in front."""
    half = math.radians(open_deg)
    count = 22
    angles = [half + (2 * math.pi - 2 * half) * i / count for i in range(count + 1)]

    def row(y, w, f, b, low=0.0):
        result = []
        for a in angles:
            c, n = rounded(a, 2.1)
            behind = smooth(0.8, -0.6, c)
            result.append(Vector((-n * w, 1.478 + (y * (0.62 + 0.38 * behind)) - low * smooth(0.55, 0.95, c), 0.006 - c * (f if c > 0 else b))))
        return result

    s = spread
    rows = [row(0.0, 0.108 * s, 0.094, 0.102, 0.035), row(height * 0.5, 0.099 * s, 0.092, 0.098, 0.016), row(height * 0.96, 0.098 * s, 0.097, 0.099),
            row(height, 0.093 * s, 0.092, 0.094), row(height * 0.5, 0.090 * s, 0.083, 0.090, 0.016), row(0.0, 0.092 * s, 0.080, 0.088, 0.035)]
    weight = ladder([(1.40, "chest"), (1.50, "chest"), (1.60, "neck")])
    body.surface(rows, CLOTH, lambda p, r, s: [c * (1.0 if r < 3 else 0.6) for c in color], weight, closed=False)


def add_scarf(body, color):
    """A thick scarf in two turns with a knot in front."""
    for turn, (y, w, f, b, thick) in enumerate(((1.497, 0.088, 0.080, 0.090, 0.021), (1.527, 0.080, 0.078, 0.084, 0.019))):
        rows = []
        steps = 20
        around = 7
        for i in range(steps + 1):
            a = 2 * math.pi * i / steps
            c, n = math.cos(a), math.sin(a)
            middle = Vector((-n * w, y + 0.007 * math.sin(a + turn * 2.2) - 0.012 * max(c, 0) ** 2, 0.008 - c * (f if c > 0 else b)))
            out = Vector((-n, 0, -c))
            row = []
            for j in range(around):
                t = 2 * math.pi * j / around
                bulge = thick * (1 + 0.22 * noise(i * 0.55, j * 1.1, turn * 9.0))
                row.append(middle - out * (math.cos(t) * bulge * 0.72) + Vector((0, math.sin(t) * bulge, 0)))
            rows.append(row)
        body.surface(rows, CLOTH, lambda p, r, s: color, ladder([(1.40, "chest"), (1.49, "chest"), (1.55, "neck")]))
    for x, length, lean in ((0.014, 0.17, 0.05), (-0.018, 0.13, -0.10)):
        rows = [tube((x + lean * t * length, 1.500 - t * length, -0.098 - 0.052 * smooth(0, 0.7, t)), (0, -1, 0), FRONT, 0.009, 0.009, 0.020 + 0.010 * t, turns(6))
                for t in (0.0, 0.33, 0.66, 1.0)]
        body.surface(rows, CLOTH, [c * 0.85 for c in color], {"chest": 1.0}, caps=(True, True))


def add_apron(body, coat, color, top=1.350, bottom=0.500):
    """The leather apron over the coat, from the chest to the knees."""
    heights = [bottom, bottom + 0.05, 0.61, 0.67, 0.73, 0.80, 0.87, 0.94, 1.00, 1.045, 1.085, 1.12, 1.16, 1.21, 1.26, 1.31, top]
    count = 14

    def half(y):
        # Narrow on the chest and wide from the belt down.
        return 0.52 + 0.56 * smooth(1.20, 1.02, y) - 0.10 * smooth(0.72, 0.50, y)

    def place(y, s, gap):
        a = half(y) * (2 * s / count - 1)
        on = coat.at(a, max(y, 0.597), gap, 0.45)
        # Stiff leather bridges the hollows of the cloth and has long, soft bends of its own.
        stiff = 0.010 * math.cos(3.2 * a + 1.1 + coat.seed) * smooth(1.0, 0.6, y)
        on.z -= stiff + 0.004
        on.y = y - 0.012 * smooth(0.6, 1.0, abs(2 * s / count - 1)) * smooth(0.6, 0.5, y)
        return on

    rows = [[place(y, s, 0.0125) for s in range(count + 1)] for y in heights]

    def shade(p, r, s):
        edge = min(s, count - s)
        dark = 0.62 if edge == 0 or r in (0, len(heights) - 1) else 1.0
        return [c * dark * (1 + 0.10 * noise(p.x * 9, p.y * 9, 4 + coat.seed)) for c in color]

    def lime(p, r, s):
        # Most of it where he kneels and wipes his hands.
        lap = math.exp(-((p.y - 0.83) / 0.17) ** 2) * math.exp(-((p.x - 0.03) / 0.12) ** 2)
        return 0.38 + 0.42 * lap + 0.24 * smooth(0.66, 0.50, p.y) + 0.12 * noise(p.x * 7, p.y * 7, 2.5)

    def weight(p, r, s):
        if p.y > 0.60:
            return trunk_weight(p)
        # No coat below it any more: it only hangs.
        right = smooth(-0.12, 0.12, p.x)
        return {"hem_front_r": right, "hem_front_l": 1 - right}

    body.surface(rows, LEATHER, shade, weight, closed=False, lime=lime)
    # A pocket on the thigh.
    pocket = [[place(y, 8.0 + 4.2 * i / 5, 0.0215 if 0 < i < 5 and j < 3 else 0.0145) for i in range(6)] for j, y in enumerate((0.800, 0.835, 0.905, 0.945))]
    body.surface(pocket, LEATHER, [c * 0.80 for c in color], trunk_weight, closed=False, lime=0.45)
    add_straps(body, coat, [c * 0.55 for c in color], top)


def ribbon(body, places, width, kind, color, weight, lime=0.0):
    """A strap through points that lie on the coat. It has a slight thickness in the middle."""
    rows = []
    for i, p in enumerate(places):
        before, after = places[max(i - 1, 0)], places[min(i + 1, len(places) - 1)]
        along = (after - before).normalized()
        out = Vector((p.x, 0.0 if p.y < 1.42 else 0.12, p.z)).normalized()
        across = along.cross(out).normalized()
        rows.append([p + across * (width * k) + out * (0.004 if k == 0 else 0.0) for k in (0.5, 0.0, -0.5)])
    body.surface(rows, kind, color, weight, closed=False, lime=lime)


def add_straps(body, coat, color, top):
    for side in (1, -1):
        path = [(0.46, top - 0.015), (0.52, 1.395), (0.68, 1.440), (1.02, 1.474), (1.50, 1.484), (2.00, 1.462), (2.35, 1.410),
                (2.58, 1.330), (2.72, 1.230), (2.80, 1.140), (2.84, 1.080)]
        places = [coat.at(side * a, y, 0.012) for a, y in path]
        ribbon(body, places, 0.034, LEATHER, color, trunk_weight, 0.25)


def add_belt(body, coat, color=LEATHER_BROWN):
    angles = turns(28)
    rows = [[coat.at(a, BELT_Y + dy, gap, 0.15) for a in angles] for dy, gap in ((-0.027, 0.014), (-0.024, 0.0215), (0.024, 0.0215), (0.027, 0.014))]
    body.surface(rows, LEATHER, color, trunk_weight, lime=0.20)
    ahead = coat.at(0.0, BELT_Y, 0.0265, 0.15)
    # The buckle: a frame of brass with a pin.
    for x, y, w, h in ((0.032, 0, 0.009, 0.066), (-0.032, 0, 0.009, 0.066), (0, 0.030, 0.064, 0.009), (0, -0.030, 0.064, 0.009), (0.006, 0, 0.052, 0.006)):
        body.box(ahead + Vector((x, y, -0.003)), (w, h, 0.008), METAL, BRASS, {"pelvis": 0.8, "spine": 0.2})
    # A pouch behind the right hip, a ring for the hammer and a hook for the lantern.
    on = coat.at(-2.15, BELT_Y - 0.045, 0.045, 0.15)
    turn = Matrix.Rotation(2.15 - math.pi, 3, "Y")
    body.box(on, (0.125, 0.135, 0.060), LEATHER, [c * 0.75 for c in color], {"pelvis": 1.0}, turn, lime=0.3, taper=0.90)
    body.box(on + Vector((0, 0.032, 0)) + turn @ Vector((0, 0, 0.006)), (0.133, 0.080, 0.062), LEATHER, [c * 0.95 for c in color], {"pelvis": 1.0}, turn, lime=0.25, taper=0.92)
    for angle, drop in ((-1.45, 0.050), (1.10, 0.050)):
        on = coat.at(angle, BELT_Y - drop * 0.35, 0.030, 0.15)
        body.box(on, (0.018, drop * 1.7, 0.012), METAL, IRON, {"pelvis": 1.0}, Matrix.Rotation(angle, 3, "Y"))


def add_arms(body, color, girth=1.0, wide=0.0):
    """Sleeves with turned-back cuffs. wide moves the shoulders out for a stout man."""
    down, low = (ELBOW - SHOULDER).normalized(), (WRIST - ELBOW).normalized()
    path = [
        # Place, axis, radius ahead and behind, radius to the sides, bones.
        (Vector((0.098, 1.440, 0.006)), (1, -0.20, 0), 0.056, 0.060, "root"),
        (Vector((0.140, 1.436, 0.006)), (1, -0.45, 0), 0.066, 0.068, "root"),
        (Vector((0.174, 1.417, 0.007)), (0.75, -0.75, 0), 0.073, 0.070, "cap"),
        (Vector((0.194, 1.375, 0.008)), (0.28, -1, 0), 0.073, 0.068, "deltoid"),
        (Vector((0.203, 1.325, 0.009)), down, 0.070, 0.064, "upper"),
        (Vector((0.209, 1.275, 0.011)), down, 0.067, 0.061, "upper"),
        (Vector((0.214, 1.230, 0.013)), down, 0.064, 0.060, "upper"),
        (Vector((0.218, 1.195, 0.016)), down, 0.062, 0.059, "above"),
        (Vector((0.222, 1.160, 0.019)), down + low, 0.061, 0.058, "elbow"),
        (Vector((0.225, 1.125, 0.016)), low, 0.060, 0.057, "below"),
        (Vector((0.229, 1.085, 0.010)), low, 0.059, 0.057, "fore"),
        (Vector((0.233, 1.040, 0.004)), low, 0.056, 0.055, "fore"),
        (Vector((0.236, 1.000, -0.001)), low, 0.054, 0.052, "fore"),
        (Vector((0.238, 0.975, -0.004)), low, 0.051, 0.049, "fore"),
        # The cuff.
        (Vector((0.238, 0.978, -0.004)), low, 0.057, 0.055, "fore"),
        (Vector((0.242, 0.918, -0.011)), low, 0.058, 0.055, "fore"),
        (Vector((0.242, 0.914, -0.012)), low, 0.052, 0.049, "fore"),
        (Vector((0.241, 0.930, -0.010)), low, 0.038, 0.034, "fore"),
    ]
    cuff = 14
    angles = turns(13)
    for key, side in SIDES.items():
        upper, fore, collar = f"upper_arm_{key}", f"forearm_{key}", f"clavicle_{key}"
        shares = {"root": {collar: 0.75, "chest": 0.25}, "cap": {collar: 0.62, upper: 0.38}, "deltoid": {collar: 0.22, upper: 0.78}, "upper": {upper: 1.0},
                  "above": {upper: 0.80, fore: 0.20}, "elbow": {upper: 0.5, fore: 0.5}, "below": {upper: 0.18, fore: 0.82}, "fore": {fore: 1.0}}
        rows = []
        for r, (c, axis, thick, broad, _) in enumerate(path):
            def folds(a, r=r, y=c.y):
                if r < 2 or r >= cuff:
                    return 1.0
                # Creases run round the elbow and pile up above the cuff.
                deep = 0.045 + 0.055 * math.exp(-((y - 1.15) / 0.05) ** 2) + 0.055 * smooth(1.05, 0.98, y)
                return 1.0 + deep * noise(math.cos(a) * 1.3 + side * 5, y * 34, math.sin(a) * 1.3) + 0.03 * noise(math.cos(a) * 2 + side, y * 9, math.sin(a) * 2)
            middle = Vector((c.x + wide * smooth(1.46, 1.36, c.y), c.y, c.z))
            grown = girth if r < cuff else 1 + (girth - 1) * 0.5
            rows.append(tube(middle, axis, FRONT, thick * grown, thick * grown, broad * grown, angles, 2.1, folds))

        def weight(p, r, s, shares=shares):
            return shares[path[r][4]]

        def shade(p, r, s):
            return [c * (0.45 if r == len(path) - 1 else 0.80 if r == cuff - 1 else 1.0) for c in color]

        body.surface(rows, CLOTH, shade, weight, lime=lambda p, r, s: 0.10 + 0.35 * smooth(1.08, 0.94, p.y), mirror=side)


def add_fist(body, side, skin):
    """A hand closed around a bar that lies along z. The thumb is in front."""
    key = "r" if side > 0 else "l"
    weight = {f"hand_{key}": 1.0}
    dirty = lambda p, r, s: 0.22 + 0.20 * noise(p.y * 60, p.z * 60)
    grime = [c * 0.92 for c in skin]
    wrist = tube((0.2420, 0.945, -0.010), (0, -1, 0), FRONT, 0.030, 0.030, 0.022, turns(10))
    palm = [((0.2425, 0.905, -0.012), 0.0290, 0.0205, 2.1), ((0.2440, 0.880, -0.010), 0.0370, 0.0190, 2.5), ((0.2450, 0.850, -0.006), 0.0420, 0.0175, 2.8),
            ((0.2440, 0.828, -0.003), 0.0415, 0.0160, 2.8), ((0.2400, 0.812, -0.002), 0.0380, 0.0110, 2.6)]
    rows = [wrist] + [tube(c, (0, -1, 0), FRONT, long, long, thick, turns(10), power) for c, long, thick, power in palm]
    body.surface(rows, SKIN, grime, weight, caps=(False, True), lime=dirty, mirror=side)
    bar = Vector((GRIP.x, GRIP.y, 0))
    for finger, (z, thick, end) in enumerate(((-0.0335, 0.0098, -205), (-0.0115, 0.0102, -215), (0.0105, 0.0098, -212), (0.0310, 0.0086, -200))):
        rows = []
        bends = [34, 0, -42, -88, -132, end]
        for i, degrees in enumerate(bends):
            a = math.radians(degrees)
            reach = 0.0128 + thick
            c = bar + Vector((math.cos(a) * reach, math.sin(a) * reach, z + 0.0030 * math.sin(i * 0.7)))
            along = Vector((math.sin(a), -math.cos(a), 0.0))
            # Knuckles are thicker than what lies between them.
            size = thick * (1.10 if i in (1, 3) else 0.86 if i == len(bends) - 1 else 0.96)
            rows.append(tube(c, along, (0, 0, -1), size, size, size, turns(5)))
        body.surface(rows, SKIN, lambda p, r, s: [c * (1.05 if r in (1, 3) else 0.90) for c in grime], weight, caps=(False, True), lime=dirty, mirror=side)
    thumb = [((0.2400, 0.888, -0.034), (-0.2, -1, -0.55), 0.0150), ((0.2330, 0.862, -0.050), (-0.45, -1, -0.35), 0.0135), ((0.2180, 0.843, -0.053), (-1, -0.55, 0.10), 0.0118),
             ((0.2010, 0.833, -0.044), (-0.75, -0.8, 0.55), 0.0108), ((0.1925, 0.820, -0.032), (-0.2, -1, 0.8), 0.0080)]
    body.surface([tube(c, axis, (0, 0, -1), r, r, r, turns(7)) for c, axis, r in thumb], SKIN, grime, weight, caps=(False, True), lime=dirty, mirror=side)


def add_legs(body, color, girth=1.0):
    """Trousers tucked into high boots."""
    levels = [(0.930, 0.098, 0.090), (0.840, 0.095, 0.088), (0.740, 0.089, 0.083), (0.650, 0.082, 0.077), (0.590, 0.078, 0.073), (0.545, 0.077, 0.071), (0.515, 0.076, 0.070),
              (0.485, 0.075, 0.070), (0.455, 0.080, 0.077), (0.430, 0.081, 0.078), (0.412, 0.072, 0.070)]
    angles = turns(10)
    for key, side in SIDES.items():
        thigh, shin, foot, toes = (f"{bone}_{key}" for bone in ("thigh", "shin", "foot", "toes"))
        rows = []
        for y, deep, broad in levels:
            def folds(a, y=y):
                return 1 + (0.03 + 0.05 * math.exp(-((y - 0.52) / 0.07) ** 2)) * noise(math.cos(a) * 1.2 + side * 3, y * 28, math.sin(a) * 1.2)
            x = HIP.x + (KNEE.x - HIP.x) * (HIP.y - y) / (HIP.y - KNEE.y)
            rows.append(tube((x, y, -0.002), (0, -1, 0), FRONT, deep * girth, deep * girth, broad * girth, angles, 2.0, folds))
        body.surface(rows, CLOTH, color, lambda p, r, s, thigh=thigh, shin=shin: {thigh: 1 - smooth(0.575, 0.455, p.y), shin: smooth(0.575, 0.455, p.y)},
                     lime=lambda p, r, s: 0.3 * smooth(0.7, 0.5, p.y) * (1 if p.z < 0 else 0.3), mirror=side)
        add_boot(body, side, shin, foot, toes)


def add_boot(body, side, shin, foot, toes):
    shaft = [(0.425, 0.004, 0.0790, 0.0745), (0.4245, 0.004, 0.0820, 0.0775), (0.395, 0.004, 0.0800, 0.0755), (0.392, 0.004, 0.0755, 0.0710), (0.330, 0.008, 0.0735, 0.0690), (0.260, 0.010, 0.0680, 0.0630),
             (0.195, 0.010, 0.0620, 0.0560), (0.150, 0.008, 0.0600, 0.0520), (0.110, 0.006, 0.0640, 0.0510), (0.070, 0.004, 0.0680, 0.0490)]
    angles = turns(12)

    def ankle_folds(y):
        def reach(a):
            near = math.exp(-((y - 0.17) / 0.06) ** 2)
            return 1 + (0.015 + 0.06 * near) * noise(math.cos(a) * 1.1 + side, y * 45, math.sin(a) * 1.1)
        return reach

    rows = [tube((ANKLE.x, y, z), (0, -1, 0), FRONT, d, d, w, angles, 2.1, ankle_folds(y)) for y, z, d, w in shaft]

    def shaft_weight(p, r, s):
        t = smooth(0.175, 0.085, p.y)
        return {shin: 1 - t, foot: t}

    muddy = lambda p, r, s: 0.10 + 0.40 * smooth(0.22, 0.02, p.y)
    body.surface(rows, LEATHER, lambda p, r, s: [c * (1.25 if r in (1, 2) else 1.0) for c in BOOTS], shaft_weight, lime=muddy, mirror=side)

    # From the heel to the toe: z, height of the middle, half height, half width.
    along = [(0.088, 0.060, 0.030, 0.022), (0.080, 0.062, 0.050, 0.033), (0.045, 0.066, 0.058, 0.0400), (0.000, 0.066, 0.060, 0.0410), (-0.040, 0.058, 0.052, 0.0430),
             (-0.080, 0.050, 0.041, 0.0470), (-0.125, 0.045, 0.033, 0.0500), (-0.160, 0.043, 0.030, 0.0480), (-0.188, 0.040, 0.026, 0.0400), (-0.205, 0.036, 0.018, 0.0260), (-0.211, 0.033, 0.008, 0.0120)]
    turned = math.tan(math.radians(6))

    def foot_weight(p, r, s):
        t = smooth(BALL.z + 0.030, BALL.z - 0.030, p.z)
        return {foot: 1 - t, toes: t}

    rows = []
    for z, y, high, wide in along:
        row = tube((ANKLE.x - z * turned, y, z), (0, 0, -1), (0, 1, 0), high, high, wide, turns(12), 2.5)
        for p in row:
            p.y = max(p.y, 0.020)
        rows.append(row)
    body.surface(rows, LEATHER, BOOTS, foot_weight, caps=(True, True), lime=muddy, mirror=side)
    # The sole, as wide as the boot, and the heel.
    outline = [(0.090, 0.018), (0.080, 0.034), (0.040, 0.041), (0.000, 0.040), (-0.050, 0.042), (-0.100, 0.050), (-0.150, 0.0515), (-0.185, 0.044), (-0.207, 0.028), (-0.216, 0.010)]
    around = [(w, z) for z, w in outline] + [(-w, z) for z, w in outline[::-1]]
    # Seen from above it runs from the right heel over the toe to the left.
    rows = []
    for y, grow in ((0.0, 0.94), (0.0015, 1.0), (0.021, 1.0), (0.025, 0.95)):
        row = []
        for x, z in around:
            step = 0.007 * smooth(0.028, 0.018, z) * smooth(-0.075, -0.055, z) if y < 0.002 else 0.0
            row.append(Vector((ANKLE.x - z * turned + x * grow, y + step, z * (0.99 if y in (0.0, 0.025) else 1.0))))
        rows.append(row)
    body.surface(rows, LEATHER, [c * 0.7 for c in BOOTS], foot_weight, caps=(True, False), lime=0.55, mirror=side)


def add_hammer(body, bone="hammer", around=GRIP):
    """The hammer of a mason: a square face on the lower side and an edge on the upper one. The
    handle points forward from the fist."""
    weight = {bone: 1.0}
    x, y, z = around
    handle = [(0.125, 0.0150, 0.0120), (0.118, 0.0185, 0.0140), (0.060, 0.0165, 0.0120), (-0.120, 0.0155, 0.0115), (-0.300, 0.0150, 0.0115), (-0.500, 0.0170, 0.0125), (-0.505, 0.0140, 0.0100)]
    body.surface([tube((x, y, z + dz), (0, 0, -1), (0, 1, 0), h, h, w, turns(8)) for dz, h, w in handle], WOOD,
                 lambda p, r, s: [c * (0.7 if r in (0, 6) else 1.0) for c in HANDLE], weight, caps=(True, True), lime=0.45)
    # From the face at the bottom to the edge at the top: height, half length along the handle, half width.
    head = [(-0.125, 0.0310, 0.0290), (-0.118, 0.0350, 0.0330), (-0.078, 0.0350, 0.0330), (-0.066, 0.0290, 0.0270), (-0.034, 0.0320, 0.0300), (0.034, 0.0320, 0.0300), (0.060, 0.0300, 0.0230), (0.118, 0.0300, 0.0060), (0.121, 0.0280, 0.0035)]
    corners = [math.pi * (0.25 + 0.5 * i) + turn for i in range(4) for turn in (-0.16, 0.16)]
    body.surface([tube((x, y + dy, z - 0.462), (0, 1, 0), FRONT, long, long, wide, corners, 7.0) for dy, long, wide in head], METAL,
                 lambda p, r, s: [c * (1.4 if r in (0, 7, 8) else 1.0) for c in STEEL], weight, caps=(True, True), lime=0.45)


def add_lantern(body):
    """An iron lantern that hangs by a ring from the fist, with a flame behind glass."""
    weight = {"lantern": 1.0}
    x, y, z = mirrored(GRIP, -1)

    def level(drop, radius, count=10, power=2.0):
        return tube((x, y - drop, z), (0, 1, 0), FRONT, radius, radius, radius, turns(count), power)

    # From below: a tank for the oil, a gallery, the glass, a roof and a chimney.
    body.surface([level(0.292, 0.050), level(0.288, 0.058), level(0.262, 0.060), level(0.250, 0.052), level(0.244, 0.057), level(0.236, 0.057)], METAL, IRON, weight, caps=(True, True), lime=0.12)
    body.surface([level(0.237, 0.040), level(0.215, 0.0475), level(0.180, 0.0490), level(0.150, 0.0440), level(0.134, 0.0360)], GLOW,
                 lambda p, r, s: [c * (0.62, 0.95, 1.0, 0.72, 0.45)[r] for c in (1.0, 0.66, 0.30)], weight)
    body.surface([level(0.137, 0.058), level(0.131, 0.060), level(0.108, 0.034), level(0.094, 0.030), level(0.090, 0.042), level(0.078, 0.036), level(0.070, 0.010)], METAL,
                 lambda p, r, s: [c * (0.55 if r == 3 else 1.0) for c in IRON], weight, caps=(True, True))
    for i in range(4):
        a = math.pi * (0.25 + 0.5 * i)
        at = Vector((x + 0.0555 * math.cos(a), y - 0.186, z + 0.0555 * math.sin(a)))
        body.box(at, (0.006, 0.104, 0.006), METAL, IRON, weight)
    for drop in (0.168, 0.204):
        for i in range(4):
            a = math.pi * 0.5 * i
            at = Vector((x + 0.052 * math.cos(a), y - drop, z + 0.052 * math.sin(a)))
            body.box(at, (0.0035, 0.0035, 0.080) if i % 2 == 0 else (0.080, 0.0035, 0.0035), METAL, IRON, weight)
    # The ring goes through the fist, so it lies along z like the bar in it.
    ring = []
    for i in range(9):
        a = math.pi * i / 8
        at = Vector((x, y - 0.094 + 0.094 * math.sin(a) ** 0.8, z + 0.052 * math.cos(a)))
        along = Vector((0, math.cos(a), -math.sin(a)))
        ring.append(tube(at, along, (1, 0, 0), 0.0042, 0.0042, 0.0042, turns(4)))
    body.surface(ring, METAL, IRON, weight)
