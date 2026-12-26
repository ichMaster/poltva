"""Hair, beards and moustaches: shells over the field of the head. Where nothing grows the shell
sinks below the skin, so it needs no edge of its own. The strands are ridges that end unevenly."""

import math

import numpy as np

from figures import face as shape
from figures.body import grid_faces, only
from figures.head import CROWN_ROWS, HAIR, angles, rays, turned, _used
from figures.noise import noise, ridged, step

# The alpha of hair says how much it follows the lower jaw: 1 not at all, 0 fully.
STILL = 1.0
EVEN = [0, 6, 12, 18, 25, 32, 40, 48, 56, 64, 72, 80, 88, 97, 107, 118, 130, 143, 156, 168, 180]
FEW = [0, 28, 60, 92, 135, 180]
# The lower edge of hair by the angle from the face to the nape.
SHORT = [(0, 1.668), (22, 1.664), (38, 1.650), (52, 1.628), (64, 1.612), (72, 1.578), (79, 1.578), (86, 1.612), (104, 1.606),
         (116, 1.545), (135, 1.508), (180, 1.500)]
RECEDED = [(0, 1.700), (22, 1.690), (38, 1.668), (52, 1.636), (64, 1.612), (72, 1.572), (79, 1.572), (86, 1.612), (104, 1.606),
           (116, 1.545), (135, 1.505), (180, 1.497)]


def _around(p):
    """Degrees from the face to the nape."""
    return np.degrees(np.arctan2(np.abs(p[:, 0]), p[:, 2] + 0.010))


def add_hair(body, face, color, *, line=SHORT, thick=0.010, strands=26, below=None, seed=3):
    """Hair on the head down to a line. below: nothing is built above this height, under a hat."""
    if body.is_far:
        return
    turns = angles(EVEN if body.is_close else FEW)
    heights = np.arange(1.496, 1.655, 0.0085 if body.is_close else 0.036)
    rows = [float(y) for y in heights] + [row for row in (CROWN_ROWS[1:] if body.is_close else CROWN_ROWS[1::2])]
    line_at, line_y = zip(*line)

    def grown(p):
        around = _around(p)
        over = p[:, 1] - np.interp(around, line_at, line_y)
        locks = ridged(np.stack([np.sin(np.radians(around)) * np.sign(p[:, 0]) * strands / 3, around / 180 * strands / 2,
                                 p[:, 1] * 14], axis=1), seed)
        return (thick * (0.62 + 0.62 * locks) * step(-0.006, 0.020, over)) - 0.0035 * (1 - step(-0.010, 0.004, over)), over

    field = lambda p: shape.skin(p, face, False) - grown(p)[0]
    starts, directions = rays(rows, turns)
    points = shape.meet(field, starts, directions)
    normals = shape.outward(field, points, 0.0012)
    bare = grown(points)[1] < -0.012
    if below is not None:
        bare |= points[:, 1] > below
    columns = len(turns)
    keep = lambda r, c: not all(bare[i] for i in (r * columns + c, r * columns + (c + 1) % columns,
                                                  (r + 1) * columns + (c + 1) % columns, (r + 1) * columns + c))
    last = (len(rows) - 1) * columns
    faces = _used(grid_faces(len(rows), columns, True, keep))
    if below is None:
        faces.append(tuple(range(last, last + columns)))
    _add(body, points, normals, faces, color, turns, len(rows))


def _add(body, points, normals, faces, color, turns, rows, jaw=None, weight=None):
    """Colours the strands: dark between them, lighter at the ends. The second numbers for the
    shader run along the strands."""
    streak = noise(np.stack([points[:, 0] * 190, points[:, 1] * 9, points[:, 2] * 190], axis=1), 5)
    colors = np.ones((len(points), 4))
    colors[:, :3] = np.array(color) * (0.88 + 0.22 * streak)[:, None]
    if jaw is not None:
        colors[:, 3] = 1.0 - jaw
    places = np.stack([np.tile(turns * 0.085, rows), points[:, 1]], axis=1)
    body.add(turned(points), faces, HAIR, weight or only("head"), colors, normals=turned(normals), places=places)


def add_beard(body, face, color, *, length=0.030, thick=0.012, wide=1.0, seed=7, cheeks=1.0):
    """A full beard. length: metres below the chin."""
    if body.is_far:
        _add_far_beard(body, face, length)
        return
    turns = np.radians(np.linspace(-84, 84, 29 if body.is_close else 8))
    slopes = [0.0, -0.06, -0.13, -0.21, -0.30, -0.42, -0.56, -0.74, -0.95, -1.20, -1.50, -1.85, -2.3]
    rows = [float(y) for y in np.arange(1.596, 1.521, -0.0085 if body.is_close else -0.037)]
    rows += [(1.520, slope, slope * 0.5) for slope in (slopes if body.is_close else slopes[1::3])]
    low = 1.490 - face.long - length
    # Below the chin it narrows and leans a little to the chest.
    hanging = [(0, 1.505, 0.072), (0, 1.490 - 0.45 * length, 0.080 + 0.10 * length), (0, low, 0.080 + 0.16 * length)]
    sizes = [0.027 * wide, (0.024 + 0.045 * length) * wide, 0.006 * wide]

    def grown(p):
        around = _around(p)
        # The upper edge runs from before the ear to the corner of the mouth, and leaves the lips free.
        edge = np.interp(around, [0, 11, 16, 30, 55, 72, 90], [1.5125, 1.5125, 1.530, 1.5385, 1.556, 1.592, 1.600])
        edge = edge - (1 - cheeks) * 0.014 * step(20, 40, around)
        # Behind the chin it ends along the edge of the jaw.
        jaw = 1.5215 - 0.32 * (p[:, 2] - 0.014)
        throat = step(jaw - 0.004, jaw - 0.026, p[:, 1]) * step(0.072, 0.050, p[:, 2])
        return step(-0.003, 0.012, edge - p[:, 1]) * step(90, 72, around) * (1.0 - throat)

    def field(p):
        share = grown(p)
        around = np.degrees(np.arctan2(p[:, 0], p[:, 2] + 0.010))
        wave = 0.8 * noise(np.stack([around * 0.08, p[:, 1] * 22, 0 * around], axis=1), seed)
        locks = ridged(np.stack([around * 0.115 + wave, p[:, 1] * 7, np.zeros(len(p))], axis=1), seed + 1)
        uneven = 0.18 * length * noise(np.stack([around * 0.16, 0 * around, 0 * around], axis=1), seed + 2)
        d = shape.skin(p, face, False)
        q = p.copy()
        q[:, 1] -= uneven * step(1.50, 1.44, p[:, 1])
        q[:, 0] *= 0.80
        if length > 0.004:
            d = shape.join(d, shape.chain(q, hanging, sizes), 0.030)
        return d - (thick * (0.55 + 0.70 * locks) + 0.0020) * share + 0.0045 * (1 - share)

    starts, directions = rays(rows, turns)
    points = shape.meet(field, starts, directions, 0.40)
    normals = shape.outward(field, points, 0.0012)
    bare = grown(points) < 0.02
    columns = len(turns)
    keep = lambda r, c: not all(bare[i] for i in (r * columns + c, r * columns + c + 1, (r + 1) * columns + c + 1,
                                                  (r + 1) * columns + c))
    jaw = np.clip((1.545 - points[:, 1]) / 0.03, 0.0, 1.0) * np.clip((points[:, 2] - 0.0) / 0.06, 0.0, 1.0)
    _add(body, points, normals, grid_faces(len(rows), columns, False, keep), color, turns, len(rows), jaw)


def _add_far_beard(body, face, length):
    low = 1.490 - face.long - length
    points = [(-0.055, 1.52, -0.05), (0.055, 1.52, -0.05), (0.0, 1.52, -0.110), (-0.030, (1.5 + low) / 2, -0.105),
              (0.030, (1.5 + low) / 2, -0.105), (0.0, low, -0.100 - 0.1 * length)]
    body.add(points, [(0, 2, 3), (3, 2, 4), (2, 1, 4), (3, 4, 5), (0, 4, 1), (0, 3, 4)], HAIR, only("head"))


# The tufts of one half of a moustache: from where to where along its line, how far up and ahead of it
# they lie, and how thick they are.
TUFTS = [(0.00, 0.52, 0.0030, 0.0000, 0.0038), (0.00, 0.74, -0.0014, 0.0012, 0.0042), (0.02, 0.66, 0.0010, 0.0024, 0.0040),
         (0.18, 0.90, 0.0026, 0.0008, 0.0038), (0.24, 1.00, 0.0002, 0.0022, 0.0040), (0.20, 0.94, -0.0026, 0.0008, 0.0036),
         (0.45, 1.08, 0.0012, 0.0006, 0.0032)]


def add_moustache(body, face, color, *, droop=0.010, size=1.0, wide=1.0):
    """Tufts from below the nose past the corners of the mouth, which end one after the other."""
    if not body.is_close:
        if not body.is_far:
            _add_few_moustache(body, color, droop)
        return
    corner = 0.0245 * face.mouth * wide
    line = np.array([(0.0010, 1.5388, 0.1022), (0.012, 1.5352, 0.1002), (corner, 1.5270 - 0.35 * droop, 0.0915),
                     (corner + 0.010, 1.5200 - droop, 0.0815), (corner + 0.011, 1.5185 - 1.15 * droop, 0.0800)])
    known = [0.0, 0.33, 0.67, 1.0, 1.10]
    around, long = (7, 7) if body.fine else (5, 6)
    for index, (first, last, up, ahead_by, thick) in enumerate(TUFTS):
        along = np.linspace(first, last, long)
        middle = np.stack([np.interp(along, known, line[:, i]) for i in range(3)], axis=1)
        way = np.gradient(middle, axis=0)
        way /= np.linalg.norm(way, axis=1)[:, None]
        share = np.linspace(0.0, 1.0, long)
        radius = thick * size * (np.sin(np.clip(share * 0.86 + 0.14, 0.0, 1.0) * math.pi) ** 0.6 * (1.0 - 0.35 * share) + 0.06)
        points, colors, normals = [], [], []
        for i in range(long):
            across = np.cross(way[i], (0.0, 0.0, 1.0))
            across /= np.linalg.norm(across)
            ahead = np.cross(across, way[i])
            # The tufts part towards their ends.
            center = middle[i] - across * up * size * (0.7 + 0.8 * share[i]) + ahead * ahead_by * size
            for k in range(around):
                a = 2 * math.pi * k / around
                normal = across * math.cos(a) + ahead * math.sin(a)
                points.append(center + normal * radius[i] * (1.0 if math.sin(a) > 0 else 0.6))
                normals.append(normal)
                colors.append((*(np.array(color) * (0.72 + 0.30 * math.sin(a) + 0.12 * math.cos(2.6 * index))),
                               1.0 - 0.25 * along[i]))
        faces = grid_faces(long, around, True)
        for side in (1, -1):
            body.add(turned(np.array(points)), faces, HAIR, only("head"), np.clip(colors, 0, 1), normals=turned(np.array(normals)),
                     mirror=side,
                     places=[(k * 0.0035 + 0.031 * index, along[i] * 0.05) for i in range(long) for k in range(around)])


def _add_few_moustache(body, color, droop):
    half = [(0, 1.5400, -0.1130), (0.026, 1.5330, -0.1050), (0.036, 1.5190 - droop, -0.0870), (0.022, 1.5245, -0.1080),
            (0, 1.5300, -0.1150)]
    for side in (1, -1):
        body.add(half, [(0, 1, 3, 4), (1, 2, 3)], HAIR, only("head"), color, mirror=side)


def _strand_path(body, path, color, around, weight):
    """A plaited rope of hair: its strands cross at every step."""
    points, colors = [], []
    for index, ((x, y, z), r) in enumerate(path):
        for k in range(around):
            a = 2 * math.pi * k / around
            cross = 1.0 + 0.20 * math.cos(2 * a + math.pi * index) + 0.06 * math.cos(6 * a)
            points.append((x + r * math.cos(a) * cross, y, z - r * math.sin(a) * cross * 0.85))
            colors.append((*(np.array(color) * (0.55 + 0.55 * cross / 1.2)), STILL))
    last = (len(path) - 1) * around
    # The path runs down.
    faces = grid_faces(len(path), around, True) + [tuple(range(last, last + around))]
    body.add(points, _used(faces), HAIR, weight, np.array(colors), places=[(p[0], p[1]) for p in points])


def add_plait(body, trunk, color):
    """A plait that comes out of the hood and lies on the left breast of the trunk."""
    if body.is_far:
        return
    knots = [((-0.050, 1.496, -0.072), 0.017)]
    for y, r in ((1.440, 0.021), (1.370, 0.022), (1.300, 0.020), (1.235, 0.018), (1.190, 0.013), (1.182, 0.008), (1.150, 0.012),
                 (1.120, 0.003)):
        knots.append((tuple(trunk.at(-0.62 + 0.4 * (1.44 - y), y, 0.6 * r, True)[0]), r))
    count = body.pick(24, 8, 0)
    at = np.linspace(0, len(knots) - 1, count)
    numbers = np.array([[*p, r] for p, r in knots])
    path = [((float(np.interp(t, range(len(knots)), numbers[:, 0])), float(np.interp(t, range(len(knots)), numbers[:, 1])),
              float(np.interp(t, range(len(knots)), numbers[:, 2]))),
             float(np.interp(t, range(len(knots)), numbers[:, 3]))) for t in at]
    _strand_path(body, path, color, body.pick(10, 5, 0),
                 lambda p: {"head": 0.7 * step(1.38, 1.48, p.y), "chest": 1.0 - 0.7 * step(1.38, 1.48, p.y)})


def add_bun(body, color):
    """Hair in a knot low at the back of the head."""
    if body.is_far:
        return
    around, rows = body.pick((18, 9), (8, 4), (0, 0))
    points, colors = [], []
    for i in range(rows):
        b = math.pi * (i / (rows - 1) - 0.5)
        for k in range(around):
            a = 2 * math.pi * k / around
            twist = 1.0 + 0.07 * math.cos(3 * a + 4 * b)
            points.append((0.036 * math.cos(b) * math.cos(a) * twist, 1.578 + 0.034 * math.cos(b) * math.sin(a) * twist,
                           0.108 + 0.026 * math.sin(b)))
            colors.append((*(np.array(color) * (0.45 + 0.55 * twist)), STILL))
    body.add(points, grid_faces(rows, around, True), HAIR, only("head"), np.clip(np.array(colors), 0, 1))
