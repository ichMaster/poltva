"""Heads: the skin over the field of face.py, eyelids, eyes and ears, hair and beards."""

import math

import numpy as np

from figures import face as shape
from figures.body import grid_faces, only
from figures.skeleton import smooth

# The rays of the head start on this line, in metres ahead of the middle of the body.
AXIS = -0.010
# Height of the start of a row of rays, and how steep they are in front and behind.
NECK_ROWS = [(1.405, 0.0, 0.0), (1.428, 0.0, 0.0), (1.448, 0.0, 0.0), (1.474, -0.36, -0.10), (1.500, -0.86, -0.35),
             (1.518, -1.05, -0.52),
             (1.520, -0.78, -0.44), (1.520, -0.57, -0.36), (1.520, -0.44, -0.29), (1.520, -0.35, -0.23), (1.520, -0.28, -0.18),
             (1.520, -0.225, -0.13), (1.520, -0.170, -0.09), (1.520, -0.120, -0.06), (1.5195, -0.070, -0.03), (1.5180, -0.025, 0.0)]
FACE_ROWS = [1.5180, 1.5205, 1.5225, 1.5245, 1.5270, 1.5295, 1.5328, 1.5365, 1.5402, 1.5435, 1.5462, 1.5485, 1.5510, 1.5540, 1.5575,
             1.5615, 1.5660, 1.5710, 1.5760, 1.5810, 1.5860, 1.5912, 1.5968, 1.6022, 1.6070, 1.6115, 1.6155]
BROW_ROWS = [1.6192, 1.6226, 1.6258, 1.6290, 1.6322, 1.6354, 1.6386, 1.6418, 1.6450, 1.6482, 1.6520, 1.6570]
CROWN_ROWS = [(1.6570, 0.10, 0.10), (1.6590, 0.24, 0.22), (1.6600, 0.44, 0.40), (1.6600, 0.72, 0.66), (1.6600, 1.15, 1.05),
              (1.6600, 2.10, 1.95), (1.6600, 6.0, 5.6)]
COLUMNS = [0, 1.6, 3.4, 5.6, 8.2, 11.2, 14.6, 18.4, 22.6, 27.2, 32.2, 38, 44.5, 52, 60, 70, 81, 94, 110, 130, 154, 180]
# For the "near" body.
FEW_NECK = [(1.405, 0.0, 0.0), (1.518, -1.05, -0.52), (1.520, -0.30, -0.20), (1.520, -0.120, -0.06)]
FEW_FACE = [1.5180, 1.5240, 1.5330, 1.5500, 1.5710, 1.5930, 1.6130]
FEW_BROW = [1.6400]
FEW_CROWN = [(1.6600, 0.30, 0.30), (1.6600, 1.20, 1.10), (1.6600, 6.0, 5.6)]
FEW_COLUMNS = [0, 10, 24, 44, 75, 122, 180]

SKIN, HAIR = "skin", "hair"
# The alpha of the skin tells the shader what it is.
IS_EYE, IS_PAINTED = 0.0, 0.5


def turned(points):
    """Between x, y, forward and Godot axes."""
    return points * np.array((1.0, 1.0, -1.0))


def angles(columns):
    """The columns of both halves, from the back over the left side to the front and on."""
    half = [math.radians(c) for c in columns]
    return np.array([-a for a in half[:0:-1]] + half[:-1])


def rays(rows, turns):
    """Starts and directions for every row and column. A row is a height, or a height and the
    slopes in front and behind."""
    starts, directions = [], []
    for row in rows:
        y, front, back = row if isinstance(row, tuple) else (row, 0.0, 0.0)
        ahead = 0.5 + 0.5 * np.cos(turns)
        slope = back + (front - back) * ahead
        way = np.stack([np.sin(turns), slope, np.cos(turns)], axis=1)
        directions.append(way / np.linalg.norm(way, axis=1)[:, None])
        starts.append(np.tile((0.0, y, AXIS), (len(turns), 1)))
    return np.concatenate(starts), np.concatenate(directions)


def neck_weight(p):
    t = smooth(1.42, 1.485, p.y)
    return {"chest": 1.0 - t, "head": t}


def _within(value, low, high, soft):
    return np.clip((value - low) / soft + 0.5, 0.0, 1.0) * np.clip((high - value) / soft + 0.5, 0.0, 1.0)


def skin_colors(p, face, stubble):
    """Tints for points of a face: lips, warm cheeks and nose, tired eyes and the shadow of a beard."""
    x, y, f = np.abs(p[:, 0]), p[:, 1], p[:, 2]
    colors = np.ones((len(p), 3)) * np.array((1.0, 0.93, 0.90))
    ahead = np.clip((f - 0.03) / 0.03, 0.0, 1.0)

    def mix(share, color):
        colors[:] = colors + (np.array(color) - colors) * np.clip(share, 0.0, 1.0)[:, None]

    side = np.stack([x, y, f], axis=1)
    flush = shape.bump(side, (0.042, 1.560, 0.075), (0.020, 0.017, 0.04))
    nose = shape.bump(side, (0.0, 1.555, 0.118), (0.014, 0.013, 0.020))
    mix(0.55 * flush + 0.75 * nose, (0.98, 0.72, 0.66))
    tired = shape.bump(side, (0.031, 1.590, 0.085), (0.017, 0.0085, 0.03))
    mix((0.30 + 0.45 * max(face.bags, face.wrinkles)) * tired, (0.66, 0.52, 0.52))
    if stubble > 0.0:
        beard = _within(y, 1.480, 1.548, 0.012) * ahead
        beard = np.maximum(beard * _within(x, -1.0, 0.052, 0.02), _within(y, 1.52, 1.60, 0.02) * _within(f, 0.0, 0.03, 0.02))
        mix(stubble * beard * (1.0 - 0.8 * shape.bump(side, (0.0, 1.5205, 0.10), (0.022, 0.0065, 0.03))), (0.62, 0.57, 0.55))
    line = shape.MOUTH_Y - 0.0008 * x / 0.0245 - face.corners * (x / 0.0245) ** 2
    half = 0.0062 * face.lips * np.clip(1.0 - (x / (0.0262 * face.mouth)) ** 2, 0.0, 1.0)
    lips = np.clip((half + 0.0006 - np.abs(y + 0.0004 - line)) / 0.0014, 0.0, 1.0) * ahead
    mix(0.85 * lips, (0.80, 0.50, 0.46))
    mix(0.85 * np.exp(-((y - line) / 0.0013) ** 2) * (x < 0.0255 * face.mouth) * ahead, (0.22, 0.12, 0.11))
    return colors


def _add_brow(body, field, side, color, bushy):
    """An eyebrow: a strip of hair that thins out to the temple."""
    along = np.linspace(0.0, 1.0, 8)
    x = 0.0095 + 0.0405 * along
    y = 1.6125 + 0.0062 * np.sin(np.clip(along * 1.12, 0.0, 1.0) * math.pi * 0.80) - 0.0040 * np.maximum(along - 0.6, 0.0) / 0.4
    half = (0.0034 + 0.0010 * bushy) * np.sin(np.clip(along * 0.93 + 0.09, 0.0, 1.0) * math.pi) ** 0.6
    points, normals = [], []
    for across, out in ((-1.0, -0.0006), (-0.35, 0.0010 + 0.0016 * bushy), (0.45, 0.0008 + 0.0009 * bushy), (1.0, -0.0006)):
        flat = np.stack([x, y + half * across, np.full(len(x), 0.050)], axis=1)
        found = shape.meet(field, flat, np.tile((0.0, 0.0, 1.0), (len(x), 1)), 0.07)
        normal = shape.outward(field, found)
        points.append(found + normal * out)
        normals.append(normal + np.array((0.0, 0.5 * across, 0.0)))
    normals = np.concatenate(normals)
    body.add(turned(np.concatenate(points)), _used(grid_faces(4, len(x)))[::1], HAIR, only("head"), color,
             normals=turned(normals / np.linalg.norm(normals, axis=1)[:, None]), mirror=side)


def _eye_hole(p):
    """Below 1 for points of the face where the ring of the eyelids lies instead."""
    away = np.hypot((np.abs(p[:, 0]) - shape.EYE[0]) / 0.0150, (p[:, 1] - shape.EYE[1] - 0.0005) / 0.0076)
    return np.where(p[:, 2] > 0.0, away, 9.0)


def add_head(body, face, *, brows=(0.30, 0.24, 0.20), bushy=0.3, stubble=0.0, ears=True, bare=1.674):
    """bare: the height up to which skin can be seen. Above it is a hat, a scarf or hair."""
    if body.is_far:
        _add_far_head(body, face)
        return
    close = body.is_close
    if not close:
        columns, rows = FEW_COLUMNS, FEW_NECK + FEW_FACE + FEW_BROW + FEW_CROWN
    elif body.fine:
        columns, rows = COLUMNS, NECK_ROWS + FACE_ROWS + BROW_ROWS + CROWN_ROWS
    else:
        columns = COLUMNS[:1] + COLUMNS[2:13] + COLUMNS[14::2]
        rows = NECK_ROWS[:7:2] + NECK_ROWS[8::2] + FACE_ROWS + BROW_ROWS[1::3] + CROWN_ROWS[::2]
    turns = angles(columns)
    field = lambda p: shape.skin(p, face)
    starts, directions = rays(rows, turns)
    points = shape.meet(field, starts, directions)
    normals = shape.outward(field, points)
    covered = points[:, 1] > (bare if close else 9.0)
    eyes = _eye_hole(points) < (1.0 if close else 0.0)
    columns = len(turns)

    def keep(r, c):
        corners = (r * columns + c, r * columns + (c + 1) % columns, (r + 1) * columns + (c + 1) % columns, (r + 1) * columns + c)
        return not all(covered[i] for i in corners) and not any(eyes[i] for i in corners)

    colors = np.ones((len(points), 4))
    colors[:, :3] = skin_colors(points, face, stubble)
    if not close:
        # The shader draws the eyes and the brows.
        colors[:, 3] = IS_PAINTED
    body.add(turned(points), _used(grid_faces(len(rows), columns, True, keep)), SKIN, neck_weight, colors, normals=turned(normals))
    if close:
        for side in (1, -1):
            _add_eye(body, face, side, stubble)
            _add_brow(body, field, side, brows, bushy)
    if ears:
        for side in (1, -1):
            add_ear(body, face, side)


def _used(faces):
    # Rows run upwards and columns to the right hand, so the faces look outwards when turned round.
    return [face[::-1] for face in faces]


def _add_far_head(body, face):
    turns = angles([0, 60, 120, 180])
    starts, directions = rays([(1.44, 0.0, 0.0), (1.520, -0.35, -0.23), 1.5970, (1.66, 0.35, 0.35), (1.66, 6.0, 5.6)], turns)
    points = shape.meet(lambda p: shape.skin(p, face, False), starts, directions)
    body.add(turned(points), _used(grid_faces(5, len(turns), True)), SKIN, only("head"))


def _lid_edge(face, turns):
    """The opening of the right eye for angles from the outer corner over the upper lid."""
    c, s = np.cos(turns), np.sin(turns)
    high = np.where(s >= 0, 0.0047 * face.eyes - 0.0008 * face.hooded, 0.0037 * min(face.eyes, 1.1))
    x = 0.0134 * c
    y = high * np.sign(s) * np.abs(s) ** 1.25 - 0.0004 * c + 0.0008 * face.eyes * (s > 0) * s * -c
    return x, y


def _add_eye(body, face, side, stubble):
    """The lids of one eye: a ring of skin from the edge of the lids to the cheek and the brow, whose
    normals are those of the face, so that no seam is seen. The ball behind it."""
    around = 20
    turns = np.arange(around) * 2 * math.pi / around
    field = lambda p: shape.skin(p, face)
    edge_x, edge_y = _lid_edge(face, turns)
    out_x, out_y = 0.0215 * np.cos(turns), 0.0146 * np.sin(turns) + 0.0005
    rows = [(0.0, "ball"), (0.02, "skin"), (0.12, "skin"), (0.30, "skin"), (0.52, "skin"), (0.76, "skin"), (1.0, "under")]
    points, normals = [], []
    for share, on in rows:
        flat = np.stack([shape.EYE[0] + edge_x + (out_x - edge_x) * share, shape.EYE[1] + edge_y + (out_y - edge_y) * share,
                         np.full(around, 0.060)], axis=1)
        if on == "ball":
            off = np.maximum(shape.EYEBALL_R ** 2 - edge_x ** 2 - edge_y ** 2, 0.0025 ** 2)
            flat[:, 2] = shape.EYE[2] + np.sqrt(off) - 0.0004
            points.append(flat)
            normals.append(None)
            continue
        found = shape.meet(field, flat, np.tile((0.0, 0.0, 1.0), (around, 1)), 0.06)
        normal = shape.outward(field, found)
        if on == "under":
            found = found - normal * 0.0005
        points.append(found)
        normals.append(normal)
    # The rim of the lid looks half ahead and half at the eye.
    normals[0] = normals[1]
    points, normals = np.concatenate(points), np.concatenate(normals)
    colors = skin_colors(points, face, stubble)
    # Moist rims, and lashes that darken the upper one.
    upper = np.sin(turns) > 0.1
    colors[:around] = np.where(upper[:, None], (0.12, 0.08, 0.07), (0.62, 0.36, 0.33))
    colors[around:2 * around] = np.where(upper[:, None], (0.30, 0.21, 0.19), (0.78, 0.55, 0.50))
    body.add(turned(points), grid_faces(len(rows), around, True), SKIN, only("head"), colors, normals=turned(normals), mirror=side)
    columns, lines = 9, 7
    ball = np.array([(math.sin(a) * math.cos(b), math.sin(b), math.cos(a) * math.cos(b))
                     for b in np.linspace(-0.85, 0.85, lines) for a in np.linspace(-1.25, 1.25, columns)])
    body.add(turned(shape.EYE + ball * shape.EYEBALL_R), _used(grid_faces(lines, columns)), SKIN, only("head"),
             (1.0, 1.0, 1.0, IS_EYE), normals=turned(ball), mirror=side)


def add_ear(body, face, side):
    """An ear: from its root over the outer rim into the hollow."""
    around = body.pick(12, 6, 0)
    big = face.ears * (1.0 - 0.08 * face.child)
    # Half of the length and width, metres out from the head, and the tint.
    rows = [(0.0225, 0.0110, -0.004, 0.75), (0.0285, 0.0172, 0.0070, 0.95), (0.0275, 0.0163, 0.0120, 1.0),
            (0.0225, 0.0118, 0.0110, 0.80),
            (0.0165, 0.0085, 0.0070, 0.55), (0.0050, 0.0030, 0.0040, 0.42)]
    if not body.is_close:
        rows = [rows[0], rows[2], rows[5]]
    lean, away = math.radians(12), math.radians(24)
    points, colors = [], []
    for long, wide, out, shade in rows:
        for i in range(around):
            a = 2 * math.pi * i / around
            # An egg with the lobe below, tilted back.
            up, back = long * math.sin(a), wide * math.cos(a) * (1.0 + 0.28 * math.sin(a))
            up, back = up * math.cos(lean) - back * math.sin(lean), back * math.cos(lean) + up * math.sin(lean)
            z = back * math.cos(away) * big + 0.006
            points.append((0.0715 + (0.85 * out + max(back, -0.004) * math.sin(away)) * big, 1.5850 + up * big, z))
            colors.append((shade, shade * 0.80, shade * 0.76))
    faces = grid_faces(len(rows), around, True)
    last = (len(rows) - 1) * around
    faces.append(tuple(range(last, last + around)))
    body.add(points, _used(faces), SKIN, only("head"), colors, mirror=side)
