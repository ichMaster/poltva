"""The heads of the guards: a face from bumps on a skull, ears, hair, beards and caps."""

import math

from mathutils import Vector

from masons.sculpt import CLOTH, GLOW, HAIR, LEATHER, METAL, SKIN, ladder, noise, rounded, spline, tube
from masons.skeleton import smooth

# Height, half width, distance to the front and to the back, and where the middle lies in z.
SKULL = [
    (1.450, 0.070, 0.060, 0.074, 0.022), (1.500, 0.060, 0.056, 0.070, 0.018), (1.545, 0.057, 0.058, 0.070, 0.012),
    (1.562, 0.056, 0.072, 0.070, 0.008), (1.570, 0.054, 0.090, 0.070, 0.005), (1.580, 0.055, 0.0985, 0.072, 0.003),
    (1.595, 0.0600, 0.0995, 0.076, 0.002), (1.611, 0.0640, 0.0985, 0.082, 0.002), (1.630, 0.0675, 0.0975, 0.090, 0.002),
    (1.655, 0.0705, 0.0965, 0.097, 0.002), (1.682, 0.0730, 0.0960, 0.101, 0.002), (1.703, 0.0750, 0.0985, 0.103, 0.002),
    (1.727, 0.0760, 0.0985, 0.103, 0.002), (1.752, 0.0735, 0.0920, 0.099, 0.002), (1.775, 0.0640, 0.0760, 0.086, 0.002),
    (1.792, 0.0430, 0.0500, 0.058, 0.002), (1.800, 0.0120, 0.0140, 0.016, 0.002),
]
EYE_X, EYE_Y = 0.0315, 1.6815
FOLLOWS_HEAD = {"head": 1.0}
NECK_WEIGHT = ladder([(1.450, "chest"), (1.500, "neck"), (1.535, "neck"), (1.572, "head")])


def bump(value, middle, width):
    return math.exp(-((value - middle) / width) ** 2)


class Face:
    """The surface of a head. The numbers make people differ: jaw, nose and cheeks are shares of
    the usual size, and gaunt is how hollow the cheeks are."""

    def __init__(self, jaw=1.0, nose=1.0, cheeks=1.0, gaunt=0.0, brow=1.0):
        self.jaw, self.nose, self.cheeks, self.gaunt, self.brow = jaw, nose, cheeks, gaunt, brow

    def at(self, angle, y, grow=0.0):
        """Angle 0 is the front, and a positive one lies at his left hand."""
        w, f, b, z = spline(SKULL, y)
        w *= 1 + (self.jaw - 1) * smooth(1.675, 1.62, y) * smooth(1.53, 1.58, y)
        c, n = rounded(angle, 2.15)
        front = smooth(-0.1, 0.45, c)
        # The cheeks lie farther back than the round of a skull.
        width = w + grow
        x = -n * width
        depth = -c * ((f if c >= 0 else b) + grow)
        depth -= self._relief(x, y) * front
        return Vector((x, y, z + depth))

    def _relief(self, x, y):
        a = abs(x)
        out = 0.0
        # The nose: a ridge that rises to the tip, wings, and nothing below them.
        tip, bridge, base = 1.6425, 1.692, 1.6295
        if y >= tip:
            ridge = 0.0045 + 0.0225 * self.nose * (1 - smooth(tip, bridge, y)) ** 0.85
            ridge *= 1 - 0.75 * smooth(bridge, 1.712, y)
        else:
            ridge = 0.027 * self.nose * math.sqrt(max(0.0, 1 - ((tip - y) / (tip - base + 0.0015)) ** 2))
        sigma = 0.0072 + 0.0034 * smooth(bridge, tip, y)
        out += ridge * math.exp(-(a / sigma) ** 2.3)
        out += 0.0125 * self.nose * bump(a, 0.0125, 0.0052) * bump(y, 1.6372, 0.0062)
        # Eyes: a socket with the ball in it, a brow above.
        out -= 0.0105 * bump(a, 0.0300, 0.0165) * bump(y, 1.6845, 0.0125)
        out += 0.0070 * bump(a, EYE_X, 0.0112) * bump(y, EYE_Y, 0.0078)
        out += 0.0062 * self.brow * bump(a, 0.0270, 0.0195) * bump(y, 1.7040, 0.0070)
        out -= 0.0020 * bump(a, 0.0, 0.007) * bump(y, 1.7000, 0.006)
        # Bags below the eyes, cheek bones and the hollows under them.
        out += 0.0016 * bump(a, 0.0300, 0.0130) * bump(y, 1.6685, 0.0045)
        out += 0.0058 * self.cheeks * bump(a, 0.0460, 0.0165) * bump(y, 1.6580, 0.0125)
        out -= (0.0030 + 0.0050 * self.gaunt) * bump(a, 0.0440, 0.0150) * bump(y, 1.6220, 0.0150)
        # The fold from the nose to the corner of the mouth.
        fold = 0.0175 + (1.6370 - y) * 0.55
        out -= 0.0022 * bump(a, fold, 0.0042) * smooth(1.600, 1.610, y) * smooth(1.644, 1.634, y)
        # The mouth: two lips with a line between them, a dent below, and the chin.
        lips = 1 - smooth(0.012, 0.026, a)
        out += 0.0036 * lips * bump(y, 1.6172, 0.0046) + 0.0040 * lips * bump(y, 1.6048, 0.0048)
        out -= 0.0034 * (1 - smooth(0.018, 0.028, a)) * bump(y, 1.6110, 0.0022)
        out -= 0.0032 * bump(a, 0.0, 0.018) * bump(y, 1.5960, 0.0045)
        out += 0.0060 * bump(a, 0.0, 0.0190) * bump(y, 1.5820, 0.0100)
        out -= 0.0014 * bump(a, 0.0, 0.0028) * bump(y, 1.6245, 0.0050)
        # Lines across the forehead.
        out += 0.0010 * math.sin((y - 1.708) * 900) * smooth(0.045, 0.02, a) * smooth(1.708, 1.715, y)
        return out


def face_angles(front, rest):
    """Close together in front and wide apart behind."""
    half = 1.30
    result = [half * (2 * i / front - 1) for i in range(front)]
    # Closest at the nose.
    result = [a * (0.62 + 0.38 * (a / half) ** 2) for a in result]
    return result + [half + (2 * math.pi - 2 * half) * i / rest for i in range(rest)]


def add_head(body, face, skin, stubble=0.0):
    rows_y = [1.452, 1.490, 1.525, 1.552, 1.566]
    rows_y += [1.574 + 0.0051 * i for i in range(29)]
    rows_y += [1.730, 1.750, 1.770, 1.788, 1.799]
    angles = face_angles(28, 11)
    rows = [[face.at(a, y) for a in angles] for y in rows_y]

    def color(p, r, s):
        a, y = abs(p.x), p.y
        tone = [skin[0], skin[1], skin[2]]
        shade = 1.0
        shade *= 1 - 0.42 * bump(a, 0.0290, 0.0150) * bump(y, 1.6890, 0.0080)
        shade *= 1 - 0.35 * bump(a, 0.0, 0.0120) * bump(y, 1.6275, 0.0040)
        shade *= 1 - 0.30 * bump(a, 0.0, 0.0200) * bump(y, 1.5955, 0.0040)
        shade *= 1 - 0.45 * smooth(1.578, 1.560, y)
        shade *= 1 - 0.18 * bump(a, 0.0460, 0.0150) * bump(y, 1.6200, 0.0140)
        if p.z < -0.05:
            lips = (1 - smooth(0.017, 0.025, a)) * smooth(1.6000, 1.6035, y) * smooth(1.6215, 1.6180, y)
            red = lips * 0.75 + 0.30 * bump(a, 0.0, 0.014) * bump(y, 1.641, 0.010) + 0.22 * bump(a, 0.044, 0.016) * bump(y, 1.652, 0.014)
            tone = [tone[0] * (1 - 0.16 * red), tone[1] * (1 - 0.42 * red), tone[2] * (1 - 0.40 * red)]
            beard = stubble * smooth(1.655, 1.625, y) * smooth(1.550, 1.575, y) * (1 - 0.8 * lips)
            beard *= 1 - 0.8 * bump(a, 0.036, 0.012) * smooth(1.622, 1.640, y)
            tone = [t * (1 - beard) + g * beard for t, g in zip(tone, (0.085, 0.080, 0.078))]
        return [t * shade for t in tone]

    body.surface(rows, SKIN, color, NECK_WEIGHT, caps=(False, True))
    for side in (1, -1):
        add_ear(body, face, side, skin)


def add_ear(body, face, side, skin):
    middle = Vector((0.0745, 1.668, 0.012))
    out = Vector((0.93, 0.0, 0.42)).normalized()
    back = Vector((-0.42, 0.10, 0.93)).normalized()
    up = Vector((0.0, 1.0, -0.12)).normalized()
    # From the head outward, over the rim, and into the ear.
    rings = ((0.72, 0.000), (1.00, 0.010), (1.02, 0.017), (0.80, 0.0175), (0.55, 0.010), (0.12, 0.007))
    rows = []
    for size, height in rings:
        row = []
        for i in range(10):
            a = 2 * math.pi * i / 10
            wide = 0.0180 * (1.12 if math.sin(a) < 0 else 0.80)
            long = 0.0320
            row.append(middle + back * (math.cos(a) * wide * size) - up * (math.sin(a) * long * size) + out * height)
        rows.append(row)
    shades = (0.7, 0.9, 1.0, 0.85, 0.5, 0.35)
    body.surface(rows, SKIN, lambda p, r, s: [c * shades[r] * m for c, m in zip(skin, (1.0, 0.88, 0.86))], FOLLOWS_HEAD, mirror=side)


def add_eyebrows(body, face, color, thick=1.0):
    for side in (1, -1):
        rows = []
        for t in range(3):
            row = []
            for i in range(7):
                s = i / 6
                x = 0.0095 + 0.0400 * s
                y = 1.7005 + 0.0065 * math.sin(math.pi * min(s * 0.85 + 0.05, 1.0)) - 0.0035 * (1 - s)
                half = 0.0052 * thick * (1 - 0.65 * s ** 2)
                angle = -math.asin(min(x / 0.0755, 1.0))
                p = face.at(angle, y + half * (t - 1), 0.0005 + (0.0035 if t == 1 else 0.0))
                row.append(p)
            # From his right side of the picture to the left, as every surface runs.
            rows.append(row[::-1])
        body.surface(rows, HAIR, color, FOLLOWS_HEAD, closed=False, mirror=side)


def add_hair(body, face, color):
    """Short hair at the temples, over the ears and down to the nape. The cap hides the rest."""
    count = 24
    line = [(1.24, 1.654), (1.40, 1.654), (1.54, 1.658), (1.68, 1.696), (1.90, 1.690), (2.06, 1.640), (2.35, 1.596), (2.75, 1.584), (math.pi, 1.582)]
    rows = []
    for t in range(6):
        row = []
        for s in range(count + 1):
            a = 1.24 + (2 * math.pi - 2.48) * s / count
            low = spline(line, min(a, 2 * math.pi - a))[0] + 0.004 * noise(s * 1.6, 2.0) * smooth(2, 6, min(s, count - s))
            share = t / 5
            thick = 0.0010 + 0.0062 * smooth(0.0, 0.3, share) * (1 - 0.6 * smooth(0.6, 1.0, share)) * (0.45 + 0.55 * smooth(0, 2.5, min(s, count - s)))
            row.append(face.at(a, low + (1.7165 - low) * share, thick + 0.0010 * noise(s * 1.7, t * 0.9, 3.0)))
        rows.append(row)
    body.surface(rows, HAIR, color, FOLLOWS_HEAD, closed=False)


def add_beard(body, face, color, length=0.055):
    """A full beard from ear to ear. It hangs below the chin and leaves the mouth free."""
    count = 24
    angles = [-1.62 + 3.24 * i / count for i in range(count + 1)]
    steps = 7
    line = [(0.0, 1.6000), (0.30, 1.6010), (0.44, 1.6130), (0.60, 1.6290), (0.80, 1.6390), (1.00, 1.6470), (1.25, 1.6600), (1.45, 1.6760), (1.62, 1.6880)]
    rows = []
    for t in range(steps + 1):
        share = t / steps
        row = []
        for s, a in enumerate(angles):
            top = spline(line, abs(a))[0] + 0.0012 * noise(s * 2.3, 20.0)
            middle = 1 - smooth(0.0, 1.35, abs(a))
            low = 1.585 - length * (0.35 + 0.65 * middle) + 0.006 * noise(s * 1.3, 7.0)
            y = low + (top - low) * share
            thick = (0.006 + 0.012 * middle) * math.sin(math.pi * min(0.16 + share * 0.84, 1.0)) ** 0.7
            thick += 0.0022 * noise(s * 1.9, share * 3.0, 11.0) * (1 - share * 0.7)
            p = face.at(a, max(y, 1.584), thick)
            below = max(1.584 - y, 0.0)
            # Below the chin it hangs forward and gets narrower.
            p.y = y
            p.x *= 1 - 3.2 * below * (0.6 + 0.4 * middle)
            p.z -= 0.10 * below * middle - 0.45 * below * (1 - middle)
            row.append(p)
        rows.append(row)

    def shade(p, r, s):
        return [c * (0.62 + 0.38 * r / steps) * (1 + 0.16 * noise(s * 0.9, r * 0.35, 5.0)) for c in color]

    weight = ladder([(1.500, "neck"), (1.560, "head"), (1.561, "head")])
    body.surface(rows, HAIR, shade, weight, closed=False)
    # The underside, back to the throat.
    under = [[Vector((p.x * 0.72, p.y + 0.012, p.z + 0.045)) for p in rows[0]], rows[0]]
    body.surface(under, HAIR, [c * 0.4 for c in color], FOLLOWS_HEAD, closed=False)


def add_moustache(body, face, color, droop=0.010, thick=1.0, width=0.034):
    count = 14
    rows = []
    for t in range(5):
        row = []
        for i in range(count + 1):
            s = 1 - 2 * i / count
            a = abs(s)
            x = s * width
            middle = 1.6215 - 0.003 * a - droop * a ** 2.2
            half = (0.0068 * (1 - a ** 3) + 0.0014) * thick
            v = t / 2 - 1
            lift = (0.0068 * thick * (1 - 0.55 * a)) * math.sqrt(max(0.0, 1 - v * v)) + 0.0006
            lift *= 1 - 0.35 * bump(a, 0.0, 0.07)
            row.append(face.at(-math.asin(max(min(x / 0.0665, 1.0), -1.0)), middle + v * half, lift))
        rows.append(row)
    body.surface(rows, HAIR, lambda p, r, s: [c * (0.70 + 0.10 * r) * (1 + 0.15 * noise(s * 1.7, r)) for c in color],
                 FOLLOWS_HEAD, closed=False)


CAP_CLOTH = (0.022, 0.024, 0.030)
BRASS = (0.62, 0.42, 0.16)


def add_cap(body, face, color=CAP_CLOTH, size=1.0, slouch=0.0, band=(0.050, 0.030, 0.018), tilt=0.0, peak=1.0, droop=0.20):
    """A cap with a leather band and a peak, and in front the brass disc of the Masons, which
    shines in every light. size widens the crown and slouch lets it hang to one side."""
    turn = lambda p: Vector((p.x, p.y + tilt * p.x, p.z))
    count = 22
    angles = [2 * math.pi * i / count for i in range(count)]
    band_rows = [[turn(face.at(a, y - 0.010 * smooth(0.2, -0.8, math.cos(a)), grow)) for a in angles]
                 for y, grow in ((1.7100, 0.0050), (1.7110, 0.0085), (1.7430, 0.0092), (1.7440, 0.0070))]
    body.surface(band_rows, LEATHER, band, FOLLOWS_HEAD)

    crown = []
    keys = [(0.0, 1.7430, 0.082, 0.103, 0.110), (0.25, 1.7545, 0.093, 0.114, 0.117), (0.50, 1.7740, 0.106, 0.130, 0.124),
            (0.68, 1.7900, 0.105, 0.129, 0.121), (0.84, 1.8030, 0.083, 0.102, 0.098), (0.95, 1.8090, 0.045, 0.054, 0.055), (1.0, 1.8100, 0.012, 0.014, 0.014)]
    for step in range(9):
        t = step / 8
        y, w, f, b = spline(keys, t)
        big = 1 + (size - 1) * smooth(0.0, 0.5, t)
        row = []
        for a in angles:
            c, n = rounded(a, 2.1)
            crease = 1 + 0.018 * noise(math.cos(a) * 2.2, math.sin(a) * 2.2, t * 5.0) * smooth(0.0, 0.4, t) * (1.6 if size > 1.03 else 1.0)
            p = Vector((-n * w * big * crease, y + 0.012 * (size - 1) / 0.08 * smooth(0.3, 1, t), 0.002 - c * (f if c > 0 else b) * big * crease))
            sag = smooth(0.0, 1.0, (p.x * 7 + 0.3)) * slouch + 0.10 * max(0.0, p.z)
            p.y -= sag * smooth(0.2, 0.7, t)
            row.append(turn(p))
        crown.append(row)
    body.surface(crown, CLOTH, lambda p, r, s: [c * (0.75 + 0.25 * min(r / 3, 1.0)) for c in color], FOLLOWS_HEAD, caps=(False, True), lime=0.12)

    across = 12
    peak_rows = []
    for t in range(4):
        share = t / 3
        row = []
        for i in range(across + 1):
            a = -1.12 + 2.24 * i / across
            edge = math.cos(a * 0.5 * math.pi / 1.12)
            p = face.at(a, 1.7145, 0.0075)
            long = 0.046 * peak * edge ** 0.6 * share
            p += Vector((-math.sin(a) * 0.35, 0, -1)).normalized() * long
            p.y -= droop * long + 0.30 * long * smooth(0.02, 0.07, abs(p.x))
            row.append(turn(p))
        peak_rows.append(row)
    # From below to above: the row at the edge comes first.
    thick = [[p + Vector((0, 0.0030, 0)) for p in row] for row in peak_rows]
    body.surface(peak_rows + thick[::-1], LEATHER, lambda p, r, s: [c * (0.5 if r < 4 else 1.0) for c in band], FOLLOWS_HEAD, closed=False)
    add_badge(body, turn(face.at(0.0, 1.7290, 0.0100)))


def add_badge(body, middle):
    """The disc: a rim of brass around a mirror that shines."""
    ahead, up = Vector((0, 0.05, -1)).normalized(), Vector((0, 1, 0))
    angles = [2 * math.pi * i / 16 for i in range(16)]

    def ring(depth, radius):
        return tube(middle + ahead * depth, ahead, up, radius, radius, radius, angles)

    body.surface([ring(-0.004, 0.0195), ring(0.0030, 0.0195), ring(0.0045, 0.0172), ring(0.0035, 0.0152)], METAL, BRASS, FOLLOWS_HEAD)
    body.surface([ring(0.0034, 0.0154), ring(0.0050, 0.0095)], GLOW, (0.50, 0.42, 0.26), FOLLOWS_HEAD, caps=(False, True))
