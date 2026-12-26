"""What people wear on their heads: headscarves and hoods, which are shells over the field of the
head like hair, and caps and hats, which are rows of rings."""

import math

import numpy as np

from figures import face as shape
from figures.body import grid_faces, limb_ring, only, ring
from figures.hair import EVEN, FEW
from figures.head import angles, turned, _used
from figures.noise import noise, ridged, step
from figures.skeleton import smooth

# The alpha of a colour below 0.92 makes cloth shine by itself, see shaders/figure.gdshader.
DISC_GLOW = 0.84


def drape_weight(p):
    """Cloth that lies on the head above and on the shoulders below."""
    t = smooth(1.40, 1.50, p.y)
    return {"chest": 1.0 - t, "head": t}


def _shaded(color, shades):
    """One colour in many shades. A fourth number, what kind of cloth it is, stays the same."""
    colors = np.tile(np.array(color, dtype=float), (len(shades), 1))
    colors[:, :3] = np.clip(colors[:, :3] * shades[:, None], 0.0, 1.0)
    return colors


def _shell(body, field, color, slot, *, oval, low, seed, inside=0.45, thick=0.007, border=None):
    """A shell around the head with an oval hole for the face. Its rows are rings around the hole and
    its last ones lie at the back of the head, so the edge is even. Below the height low it ends.
    border: the shares of the three colours in a woven edge."""
    wide, down, up = oval
    around, rows = body.pick((46, 18), (12, 6), (8, 4))
    turns = np.arange(around) * 2 * math.pi / around
    c, s = np.cos(turns), np.sin(turns)
    middle, half = (down + up) / 2, (up - down) / 2
    power = 2.0 / 2.5
    edge = np.stack([wide * np.sign(c) * np.abs(c) ** power, middle + half * np.sign(s) * np.abs(s) ** power, np.full(around, 0.0)],
                    axis=1)
    edge = shape.meet(field, edge, np.tile((0.0, 0.0, 1.0), (around, 1)), 0.16)
    start = np.array((0.0, 1.580, -0.006))
    way = edge - start
    way /= np.linalg.norm(way, axis=1)[:, None]
    first = np.arccos(way[:, 2])
    flat = way[:, :2] / np.linalg.norm(way[:, :2], axis=1)[:, None]
    points, normals = [edge - way * thick - np.array((0, 0, 0.004)), edge], []
    shades = [np.full(around, inside), np.full(around, 0.80)]
    levels = list(np.linspace(0.0, 1.0, rows)[1:])
    edged = 0
    if border is not None and body.is_close:
        # Its last row lies twice in the same place, in both colours.
        levels = [0.035, 0.070, 0.0705] + [level for level in levels if level > 0.09]
        edged = 2
    for share in levels:
        turn = first + (math.radians(174) - first) * share ** 1.15
        directions = np.concatenate([flat * np.sin(turn)[:, None], np.cos(turn)[:, None]], axis=1)
        found = shape.meet(field, np.tile(start, (around, 1)), directions, 0.36)
        # What points down leaves through the neck.
        far = np.linalg.norm(found - start, axis=1)
        floor = np.where(directions[:, 1] < -0.05, (low - start[1]) / np.minimum(directions[:, 1], -0.05), 9.0)
        far = far + (0.0022 if share <= 0.0705 and edged else 0.0)
        points.append(start + directions * np.minimum(far, floor)[:, None])
        shades.append(np.ones(around))
    # The edge is a rounded hem.
    normals = [np.concatenate([-flat * 0.8, np.full((around, 1), 0.6)], axis=1),
               np.concatenate([flat * 0.25, np.full((around, 1), 0.97)], axis=1)]
    normals += [shape.outward(field, row, 0.0014) for row in points[2:]]
    points, normals, shades = np.concatenate(points), np.concatenate(normals), np.concatenate(shades)
    worn = 1.0 + 0.10 * noise(points * 60, seed + 9)
    colors = _shaded(color, shades * worn)
    colors[around:(2 + edged) * around, :3] *= border if edged else 1.0
    places = np.stack([np.arctan2(points[:, 0], points[:, 2]) * 0.10, points[:, 1]], axis=1)
    rows = len(levels) + 1
    last = rows * around
    # Rings run from the hole to the back, and their points against the clock seen from ahead.
    faces = grid_faces(rows + 1, around, True) + [tuple(range(last, last + around))]
    body.add(turned(points), faces, slot, drape_weight, colors, normals=turned(normals), places=places, period=0.2 * math.pi)


def _bandana(body, field, color, slot, seed):
    """A scarf from the brow over the ears to the nape."""
    turns = angles(EVEN if body.is_close else FEW)
    around = np.abs(turns)
    edge = 1.652 - 0.098 * step(1.0, 2.6, around) - 0.012 * np.sin(np.clip(around, 0, 1.5) * 2)
    rows = body.pick(13, 5, 3)
    points, normals = [], []
    top = 1.660
    for share in np.linspace(0.0, 1.0, rows):
        # From the edge up the sides and then together at the crown.
        level = np.minimum(share * 1.8, 1.0)
        y = edge + (top - edge) * level
        slope = math.tan(max(share - 0.5, 0.0) / 0.5 * 1.42)
        directions = np.stack([np.sin(turns), np.full(len(turns), slope), np.cos(turns)], axis=1)
        directions /= np.linalg.norm(directions, axis=1)[:, None]
        starts = np.stack([np.zeros(len(turns)), y, np.full(len(turns), -0.010)], axis=1)
        points.append(shape.meet(field, starts, directions))
        normals.append(shape.outward(field, points[-1], 0.0014))
    inner = points[0] - normals[0] * 0.012
    points, normals = np.concatenate([inner] + points), np.concatenate([normals[0]] + normals)
    columns = len(turns)
    shades = np.concatenate([np.full(columns, 0.5), np.full(columns, 0.85), np.ones(columns * (rows - 1))])
    colors = _shaded(color, shades * (1.0 + 0.10 * noise(points * 60, seed + 9)))
    places = np.stack([np.tile(turns * 0.10, rows + 1), points[:, 1]], axis=1)
    last = rows * columns
    faces = _used(grid_faces(rows + 1, columns, True)) + [tuple(range(last + columns - 1, last - 1, -1))]
    body.add(turned(points), faces, slot, only("head"), colors, normals=turned(normals), places=places, period=0.2 * math.pi)


def add_headscarf(body, face, color, *, slot="laundry", tied="chin", loose=0.0055, folds=0.0100, seed=2, border=None):
    """A headscarf around the face. tied: under the "chin", or at the "nape". loose and folds: how far
    it stands off, in metres."""
    under_chin = tied == "chin"
    low = 1.415 if under_chin else 1.500

    def field(p):
        d = shape.skin(p, face, False)
        around = np.arctan2(p[:, 0], p[:, 2] + 0.010)
        if under_chin:
            # Around the jaw and out over the collar.
            d = shape.join(d, shape.chain(p, [(0, 1.545, 0.006), (0, 1.480, 0.010)], [0.073, 0.068]), 0.02)
            d = shape.join(d, shape.chain(p, [(0, 1.480, 0.002), (0, 1.400, -0.012)], [0.068, 0.098]), 0.03)
        # Folds run from the crown and from the temples to the knot.
        toward = 1.475 if under_chin else 1.545
        fan = np.arctan2((p[:, 1] - toward) * 9.0, np.abs(around) + 0.25 if under_chin else np.pi + 0.2 - np.abs(around))
        lines = ridged(np.stack([fan * 5.0, np.sign(p[:, 0]) * 3.0, p[:, 1] * 2], axis=1), seed) ** 1.5
        lines = 0.65 * lines + 0.35 * ridged(np.stack([around * 2.2, p[:, 1] * 16, np.zeros(len(p))], axis=1), seed + 1)
        return d - (loose + folds * lines + (0.0 if under_chin else 0.0060))

    if under_chin:
        _shell(body, field, color, slot, oval=(0.0590, 1.4870 - face.long, 1.6620), low=low, seed=seed, border=border)
    else:
        _bandana(body, field, color, slot, seed)
    dark = (*(0.86 * c for c in color[:3]), *color[3:])
    if under_chin:
        _add_knot(body, field, dark, slot)
    else:
        # The corner at the nape, over the knot.
        rows = 5 if body.is_close else 3
        points = []
        for t in np.linspace(0, 1, rows):
            for u in np.linspace(-1, 1, 5):
                half = 0.066 * (1 - t) ** 0.8 + 0.002
                points.append((u * half, 1.530 - 0.115 * t, 0.076 + 0.016 * t + 0.010 * (1 - abs(u)) - 0.006 * abs(u) * (1 - t)))
        body.add(points, _used(grid_faces(rows, 5)), slot, only("head"), dark)


def _add_knot(body, field, color, slot):
    """The knot under the chin with its two ends."""
    if body.is_far:
        return
    spot = shape.meet(field, np.array([(0.0, 1.466, 0.0)]), np.array([(0.0, 0.0, 1.0)]))[0]
    x, y, z = spot[0], spot[1], -spot[2]
    around = body.pick(8, 5, 0)
    body.loft([limb_ring((x - 0.014, y, z), (1, 0.1, 0), 0.006), limb_ring((x - 0.004, y, z - 0.004), (1, 0.1, 0), 0.0135),
               limb_ring((x + 0.007, y + 0.001, z - 0.004), (1, 0.1, 0), 0.0130),
               limb_ring((x + 0.016, y + 0.002, z), (1, 0.1, 0), 0.006)],
              around, slot, drape_weight, color)
    for side, long, out in ((1, 0.115, 0.030), (-1, 0.090, 0.022)):
        points = []
        rows = body.pick(6, 3, 0)
        for t in np.linspace(0, 1, rows):
            half = 0.007 + 0.020 * math.sin(min(t * 1.25, 1.0) * math.pi / 2) - 0.012 * max(t - 0.8, 0) / 0.2
            cx, cy = side * (0.008 + out * t), y - 0.004 - long * t
            cz = z - 0.008 - 0.016 * math.sin(t * math.pi * 0.6)
            for u in (-1, -0.3, 0.4, 1):
                points.append((cx + u * half, cy + 0.004 * u * side, cz - 0.004 * math.cos(u * 4 + t * 3) + 0.002))
        for back in (False, True):
            faces = grid_faces(rows, 4)
            moved = [(px, py, pz + (0.0016 if back else 0.0)) for px, py, pz in points]
            body.add(moved, _used(faces) if back else faces, slot, lambda p: {"chest": 0.7, "head": 0.3}, color)


def add_hood(body, face, color, *, slot="coat", up=True, seed=4):
    """A wide hood with a point behind, over the head or down on the back."""
    if not up:
        rings = [ring(1.395, 0.150, 0.070, 0.150, 0.010), ring(1.432, 0.142, 0.092, 0.150, 0.012),
                 ring(1.470, 0.118, 0.092, 0.135, 0.012),
                 ring(1.482, 0.096, 0.080, 0.110, 0.010), ring(1.452, 0.078, 0.066, 0.080, 0.006)]
        droop = lambda t, angle: 1.0 + 0.05 * math.cos(5 * angle + 4 * t) + 0.30 * max(0.0, -math.cos(angle)) ** 3 * (1 - t)
        body.loft(rings if not body.is_far else rings[::2], body.pick(26, 12, 6), slot, lambda p: {"chest": 0.85, "head": 0.15},
                  color,
                  start=False, end=False, shape=droop)
        return

    def field(p):
        d = shape.skin(p, face, False) - 0.004
        d = shape.join(d, shape.ellipsoid(p, (0, 1.610, -0.014), (0.090, 0.112, 0.114)), 0.02)
        d = shape.join(d, shape.chain(p, [(0, 1.660, -0.055), (0, 1.690, -0.112)], [0.070, 0.024]), 0.05)
        d = shape.join(d, shape.chain(p, [(0, 1.560, 0.004), (0, 1.470, -0.004), (0, 1.400, -0.010)], [0.088, 0.090, 0.128]), 0.03)
        around = np.arctan2(p[:, 0], p[:, 2] + 0.010)
        folds = ridged(np.stack([around * 1.7, p[:, 1] * 11 + np.abs(around) * 1.2, np.zeros(len(p))], axis=1), seed)
        return d - 0.002 - 0.010 * folds

    _shell(body, field, color, slot, oval=(0.0640, 1.4760 - face.long, 1.6720), low=1.405,
           seed=seed, inside=0.25, thick=0.022)


# --- Caps and hats ---------------------------------------------------------------------------

def _tilted(rings, slope):
    for section in rings:
        section["u"] = section["u"].copy()
        section["u"].y = slope
    return rings


def add_flat_cap(body, *, size=1.0, color=0.55, slot="coat", visor=(0.36, 0.33, 0.30), visor_slot=None, tall=0.0, band=None):
    """A cap of eight pieces with a band and a visor. size widens the crown: a cap too large hangs
    over the ears."""
    wide = 1 + (size - 1) * 1.5
    drop = 0.05 * (size - 1)
    around = body.pick(32, 12, 6)
    folds = lambda t, a: (1.0 + (0.022 * math.cos(8 * a) - 0.035 * abs(math.cos(4 * a)) ** 8 * t)
                          * math.sin(min(t * 1.4, 1.0) * math.pi))
    under = [ring(1.6300 - drop, 0.0805 * size, 0.1065 * size, 0.1100 * size, -0.010),
             ring(1.6335 - drop, 0.0840 * size, 0.1100 * size, 0.1130 * size, -0.010),
             ring(1.6540 - drop, 0.0845 * size, 0.1100 * size, 0.1130 * size, -0.011)]
    crown = [ring(1.6480 - drop, 0.0815 * size, 0.1070 * size, 0.1100 * size, -0.011),
             ring(1.6555 - drop, 0.0880 * wide, 0.1160 * wide, 0.1150 * wide, -0.011),
             ring(1.6680 - drop * 0.5, 0.0985 * wide, 0.1270 * wide, 0.1220 * wide, -0.010),
             ring(1.6850 + tall * 0.4, 0.1010 * wide, 0.1320 * wide, 0.1190 * wide, -0.010),
             ring(1.7010 + tall * 0.8, 0.0920 * wide, 0.1220 * wide, 0.1030 * wide, -0.008),
             ring(1.7130 + tall, 0.0680 * wide, 0.0900 * wide, 0.0720 * wide, -0.004),
             ring(1.7190 + tall, 0.0300, 0.0400, 0.0320, 0.0)]
    if body.is_far:
        body.loft([under[0], crown[2], crown[5]], around, slot, only("head"), start=False)
        return
    if not body.is_close:
        under, crown = under[1:], crown[2:6]
    shade = color if not isinstance(color, float) else (color,) * 3
    body.loft(under, around, slot, only("head"), band or tuple(0.80 * c for c in shade), start=False, end=False)
    body.loft(crown, around, slot, only("head"), lambda p: tuple(c * (0.80 + 0.20 * step(1.655, 1.70, p.y)) for c in shade),
              start=False, shape=folds)
    if body.is_close:
        body.loft([ring(1.7180 + tall, 0.007, 0.007, 0.007, 0.0, 2.0), ring(1.7235 + tall, 0.005, 0.005, 0.005, 0.0, 2.0)], 6, slot,
                  only("head"), shade, start=False)
    add_visor(body, visor, visor_slot or slot, size, 1.6400 - drop)


def add_visor(body, color, slot, size=1.0, y=1.640, long=0.058, down=0.021):
    """A stiff curved peak, with its thickness."""
    columns, rows = body.pick((17, 4), (6, 2), (0, 0))
    points = []
    for face_y in (0.0, -0.0042):
        for t in np.linspace(0, 1, rows):
            for a in np.linspace(-1.12, 1.12, columns):
                out = long * math.cos(a / 1.12 * math.pi / 2) ** 0.75 * t
                points.append(((0.0835 * size + 0.10 * out) * math.sin(a),
                               y - down * t * (0.45 + 0.55 * math.cos(a)) - 0.010 * abs(math.sin(a)) + face_y,
                               0.010 - (0.1085 * size) * math.cos(a) - out))
    top = grid_faces(rows, columns)
    half = rows * columns
    edge = [(half - columns + c, half - columns + c + 1, 2 * half - columns + c + 1,
             2 * half - columns + c) for c in range(columns - 1)]
    faces = top + [tuple(half + i for i in f[::-1]) for f in top] + edge
    # Columns run to the right hand and rows ahead: seen from above that is the inside.
    body.add(points, faces, slot, only("head"), color)


def add_mason_cap(body, size=1.03):
    """The peaked cap of the Masons with a disc that shines."""
    add_flat_cap(body, size=size, color=(0.62, 0.62, 0.62), tall=0.010, visor=(0.46, 0.43, 0.42), visor_slot="wood_dark",
                 band=(0.34, 0.34, 0.34))
    if body.is_far:
        return
    z = -0.1430 * size
    body.loft([limb_ring((0, 1.6780, z + 0.014), (0, 0.16, -1), 0.0250), limb_ring((0, 1.6800, z - 0.003), (0, 0.16, -1), 0.0250),
               limb_ring((0, 1.6803, z - 0.0055), (0, 0.16, -1), 0.0215)],
              body.pick(16, 8, 0), "laundry", only("head"), (1.0, 0.96, 0.82, DISC_GLOW), start=False)


def add_knit_hat(body, color, *, slot="laundry"):
    """A knitted hat with a turned-up brim and ribs."""
    around = body.pick(40, 12, 6)
    ribs = (lambda t, a: 1.0 + 0.016 * math.cos(20 * a)) if body.is_close else None
    brim = [ring(1.6320, 0.0815, 0.1080, 0.1110, -0.010), ring(1.6310, 0.0885, 0.1150, 0.1180, -0.010),
            ring(1.6480, 0.0910, 0.1175, 0.1200, -0.010),
            ring(1.6660, 0.0890, 0.1140, 0.1170, -0.010), ring(1.6680, 0.0835, 0.1080, 0.1110, -0.010)]
    crown = [ring(1.6640, 0.0835, 0.1080, 0.1110, -0.010), ring(1.6900, 0.0790, 0.0980, 0.1060, -0.006),
             ring(1.7130, 0.0650, 0.0780, 0.0880, 0.000),
             ring(1.7300, 0.0430, 0.0500, 0.0600, 0.006), ring(1.7390, 0.0180, 0.0200, 0.0260, 0.010)]
    if body.is_far:
        body.loft([brim[1], crown[0], crown[3]], around, slot, only("head"), start=False)
        return
    if not body.is_close:
        brim, crown = brim[1:4], crown[0::2]
    body.loft(brim, around, slot, only("head"), (*(0.92 * c for c in color[:3]), *color[3:]), start=False, end=False, shape=ribs)
    body.loft(crown, around, slot, only("head"), color, start=False, shape=ribs)


def add_rain_hat(body, color=(0.66, 0.64, 0.60)):
    """A rain hat of oilcloth: a round crown and a wide brim, longest over the neck, that sags."""
    around = body.pick(36, 14, 8)
    sag = lambda t, a: 1.0 + 0.020 * math.cos(3 * a + 0.6) + 0.012 * math.cos(7 * a)
    crown = _tilted([ring(1.6480, 0.0925, 0.1150, 0.1200, -0.010), ring(1.6800, 0.0925, 0.1150, 0.1200, -0.010),
                     ring(1.7120, 0.0850, 0.1060, 0.1110, -0.009),
                     ring(1.7400, 0.0690, 0.0850, 0.0890, -0.007), ring(1.7560, 0.0420, 0.0520, 0.0540, -0.004)], 0.16)
    brim = _tilted([ring(1.6040, 0.2050, 0.1720, 0.2700, -0.010), ring(1.6090, 0.2090, 0.1760, 0.2740, -0.010),
                    ring(1.6290, 0.1640, 0.1560, 0.2140, -0.010),
                    ring(1.6440, 0.1240, 0.1390, 0.1580, -0.010), ring(1.6560, 0.0955, 0.1190, 0.1230, -0.010)], 0.20)
    under = _tilted([ring(1.6500, 0.0880, 0.1100, 0.1150, -0.010), ring(1.6385, 0.1230, 0.1390, 0.1580, -0.010),
                     ring(1.6240, 0.1640, 0.1560, 0.2140, -0.010),
                     ring(1.6040, 0.2050, 0.1720, 0.2700, -0.010)], 0.20)
    if not body.is_close:
        crown, brim, under = crown[0::2], [brim[1], brim[3], brim[4]], [under[0], under[3]]
    if body.is_far:
        crown, brim, under = [crown[0], crown[2]], [brim[0], brim[2]], [under[0], under[1]]
    body.loft(crown, around, "coat", only("head"), color, start=False)
    body.loft(brim, around, "coat", only("head"), tuple(0.95 * c for c in color), start=False, end=False, shape=sag)
    body.loft(under, around, "coat", only("head"), tuple(0.50 * c for c in color), start=False, end=False, shape=sag)


def add_flap_cap(body, *, color=(0.70, 0.62, 0.52), fur=(0.36, 0.31, 0.25)):
    """A winter cap that is too large, with a strip of fur above the brow and two ear flaps. Nobody has
    tied them: one hangs beside the cheek and the other one stands off, and that is seen from afar."""
    around = body.pick(36, 14, 8)
    ragged = (lambda t, a: 1.0 + 0.020 * math.cos(17 * a + 9 * t) + 0.016 * math.cos(29 * a - 14 * t)) if body.is_close else None
    sunk = lambda t, a: 1.0 - 0.05 * t * max(0.0, math.cos(a - 0.7)) + 0.020 * math.cos(4 * a + 0.5) * t
    crown = [ring(1.6500, 0.0880, 0.1140, 0.1170, -0.008), ring(1.6900, 0.0930, 0.1190, 0.1210, -0.006),
             ring(1.7250, 0.0880, 0.1120, 0.1150, -0.002), ring(1.7480, 0.0700, 0.0880, 0.0920, 0.004),
             ring(1.7580, 0.0360, 0.0440, 0.0480, 0.008)]
    strip = [ring(1.6250, 0.0815, 0.1080, 0.1110, -0.010), ring(1.6220, 0.0920, 0.1190, 0.1210, -0.010),
             ring(1.6420, 0.0980, 0.1270, 0.1270, -0.010), ring(1.6640, 0.0970, 0.1250, 0.1260, -0.010),
             ring(1.6780, 0.0890, 0.1140, 0.1180, -0.008)]
    # Pushed back from the forehead.
    crown, strip = _tilted(crown, 0.15), _tilted(strip, 0.15)
    if body.is_far:
        body.loft([strip[1], crown[1], crown[3]], around, "coat", only("head"), color, start=False)
    else:
        if not body.is_close:
            crown, strip = crown[0::2], strip[1:4]
        body.loft(crown, around, "coat", only("head"), color, start=False, shape=sunk)
        body.loft(strip, around, "laundry", only("head"), lambda p: tuple(c * (0.70 + 0.30 * step(1.622, 1.650, p.y)) for c in fur),
                  start=False, end=False, shape=ragged)
    _add_ear_flap(body, -1, 58.0, color, fur)
    _add_ear_flap(body, 1, 6.0, color, fur)


def _add_ear_flap(body, side, down, color, fur):
    """One flap from the temple outwards, down by so many degrees. It is cloth above and fur below."""
    rows, columns = body.pick((8, 7), (4, 3), (3, 2))
    long, turn = 0.135, math.radians(down)
    along = np.array((side * math.cos(turn), -math.sin(turn), 0.0))
    up = np.array((side * math.sin(turn), math.cos(turn), 0.0))
    foot = np.array((side * 0.086, 1.652, 0.006))
    points = {1: [], -1: []}
    for t in np.linspace(0, 1, rows):
        # Broad where it is sewn on and round at its end, which hangs a little.
        half = 0.056 * (1.0 - 0.30 * t) * math.sqrt(max(1.0 - max(t - 0.62, 0.0) ** 2 / 0.146, 0.02))
        for u in np.linspace(-1, 1, columns):
            middle = foot + along * long * t + np.array((0.0, -0.030 * t * t - 0.008 * u * u, u * half + 0.012 * t))
            thick = 0.0075 * math.sqrt(max(1.0 - abs(u) ** 4, 0.05)) * (1.0 if t < 0.98 else 0.4)
            for face in points:
                points[face].append(middle + up * thick * face)
    grid = grid_faces(rows, columns)
    for face, slot, tone in ((1, "coat", color), (-1, "laundry", fur)):
        turned_round = (face * side) < 0
        rim = [0.72 if abs(u) > 0.9 or t > 0.95 else 1.0 for t in np.linspace(0, 1, rows) for u in np.linspace(-1, 1, columns)]
        body.add(points[face], [f[::-1] for f in grid] if turned_round else grid, slot, only("head"),
                 np.array(tone)[None, :] * np.array(rim)[:, None])
    if body.is_close:
        # The string with which it would be tied.
        end = foot + along * long * 0.97 + np.array((0.0, -0.030, 0.012))
        body.loft([limb_ring(end, (0, -1, 0), 0.0022), limb_ring(end + np.array((0.004 * side, -0.045, 0.004)), (0, -1, 0), 0.0020),
                   limb_ring(end + np.array((0.001 * side, -0.090, 0.001)), (0, -1, 0), 0.0024)], 5, "laundry", only("head"), fur)
