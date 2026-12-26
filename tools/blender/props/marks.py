"""The wall of marks: past water levels with their dates, and children's heights beside them."""

import math
import random

import common

from .geo import lerp, tint

WALL = common.LAYOUT["marks_wall"]
QUAY = common.LAYOUT["hall"]["quay_y"]
WHITE_PAINT = (0.96, 0.94, 0.88)
CHALK = (0.74, 0.77, 0.80)
RUST = (0.68, 0.27, 0.17)
DISTANCE = 0.013

# Strokes of the letters in a box 1 high and about 0.6 wide, y up. Each stroke is a polyline.
GLYPHS = {
    "0": [[(0.1, 0.2), (0.02, 0.5), (0.1, 0.85), (0.3, 1), (0.5, 0.85), (0.56, 0.5), (0.48, 0.15), (0.28, 0), (0.1, 0.2)]],
    "1": [[(0.08, 0.72), (0.3, 1), (0.3, 0)]],
    "2": [[(0.04, 0.78), (0.2, 1), (0.45, 0.95), (0.5, 0.7), (0.3, 0.38), (0.02, 0), (0.56, 0.02)]],
    "3": [[(0.05, 0.92), (0.34, 1), (0.5, 0.78), (0.24, 0.54), (0.54, 0.34), (0.4, 0.03), (0.03, 0.06)]],
    "4": [[(0.4, 0), (0.42, 1), (0.02, 0.32), (0.58, 0.32)]],
    "5": [[(0.52, 1), (0.12, 0.98), (0.08, 0.58), (0.4, 0.62), (0.54, 0.34), (0.38, 0.02), (0.04, 0.05)]],
    "6": [[(0.46, 0.98), (0.14, 0.6), (0.06, 0.25), (0.28, 0), (0.52, 0.2), (0.4, 0.48), (0.1, 0.36)]],
    "7": [[(0.03, 1), (0.55, 0.98), (0.2, 0)]],
    "8": [[(0.3, 0.54), (0.08, 0.76), (0.28, 1), (0.48, 0.78), (0.3, 0.54), (0.05, 0.24), (0.28, 0), (0.54, 0.24), (0.3, 0.54)]],
    "9": [[(0.48, 0.66), (0.2, 0.54), (0.08, 0.8), (0.3, 1), (0.5, 0.8), (0.46, 0.35), (0.2, 0)]],
    ".": [[(0.1, 0.0), (0.16, 0.05)]],
    "I": [[(0.12, 0), (0.12, 1)]],
    "V": [[(0, 1), (0.26, 0), (0.52, 1)]],
    "X": [[(0, 0), (0.5, 1)], [(0.02, 1), (0.54, 0)]],
    "А": [[(0, 0), (0.28, 1), (0.56, 0)], [(0.12, 0.36), (0.45, 0.36)]],
    "В": [[(0.05, 0), (0.05, 1), (0.38, 0.92), (0.38, 0.6), (0.06, 0.53), (0.48, 0.42), (0.46, 0.08), (0.05, 0)]],
    "Д": [[(0, -0.14), (0.02, 0.06), (0.58, 0.06), (0.6, -0.14)], [(0.12, 0.08), (0.24, 1), (0.48, 1), (0.48, 0.08)]],
    "Е": [[(0.5, 0.98), (0.05, 1), (0.05, 0), (0.52, 0.03)], [(0.06, 0.5), (0.42, 0.52)]],
    "З": [[(0.03, 0.84), (0.26, 1), (0.48, 0.8), (0.22, 0.54), (0.52, 0.28), (0.26, 0), (0.02, 0.14)]],
    "И": [[(0.04, 1), (0.04, 0), (0.5, 1), (0.5, 0)]],
    "Й": [[(0.04, 1), (0.04, 0), (0.5, 1), (0.5, 0)], [(0.12, 1.16), (0.26, 1.09), (0.42, 1.17)]],
    "К": [[(0.05, 0), (0.05, 1)], [(0.48, 1), (0.07, 0.48), (0.52, 0)]],
    "Л": [[(0, 0), (0.12, 0.12), (0.22, 1), (0.5, 1), (0.5, 0)]],
    "М": [[(0, 0), (0.08, 1), (0.32, 0.35), (0.56, 1), (0.64, 0)]],
    "Н": [[(0.04, 0), (0.04, 1)], [(0.5, 1), (0.5, 0)], [(0.05, 0.5), (0.49, 0.52)]],
    "О": [[(0.28, 1), (0.05, 0.78), (0.03, 0.3), (0.28, 0), (0.54, 0.28), (0.53, 0.75), (0.28, 1)]],
    "П": [[(0.04, 0), (0.04, 1), (0.5, 1), (0.5, 0)]],
    "Р": [[(0.05, 0), (0.05, 1), (0.4, 0.95), (0.44, 0.65), (0.06, 0.48)]],
    "С": [[(0.5, 0.86), (0.28, 1), (0.05, 0.75), (0.04, 0.28), (0.26, 0), (0.5, 0.12)]],
    "Т": [[(0, 1), (0.56, 1)], [(0.28, 0.99), (0.28, 0)]],
    "У": [[(0.02, 1), (0.28, 0.45)], [(0.54, 1), (0.2, 0.05), (0.04, 0.02)]],
    "Ч": [[(0.04, 1), (0.06, 0.6), (0.24, 0.48), (0.48, 0.56)], [(0.5, 1), (0.5, 0)]],
    "Ш": [[(0.02, 1), (0.02, 0.04), (0.62, 0.04), (0.62, 1)], [(0.32, 1), (0.32, 0.05)]],
    "Щ": [[(0.02, 1), (0.02, 0.05), (0.62, 0.05), (0.66, -0.14)], [(0.3, 1), (0.3, 0.06)], [(0.58, 1), (0.58, 0.06)]],
    "Ь": [[(0.05, 1), (0.05, 0), (0.42, 0.06), (0.46, 0.4), (0.06, 0.52)]],
    "Ю": [[(0.02, 0), (0.02, 1)], [(0.03, 0.5), (0.2, 0.5)], [(0.42, 1), (0.22, 0.75), (0.22, 0.25), (0.42, 0), (0.62, 0.25), (0.62, 0.75), (0.42, 1)]],
    "Я": [[(0.48, 0), (0.48, 1), (0.14, 0.95), (0.08, 0.65), (0.46, 0.48)], [(0.3, 0.5), (0.02, 0)]],
    "І": [[(0.12, 0), (0.12, 1)]],
}
WIDTH = {".": 0.3, "I": 0.36, "І": 0.36, "1": 0.55, "М": 0.86, "Ю": 0.86, "Ш": 0.84, "Щ": 0.88}

# Water marks: height, date, colour, length of the stroke.
LEVELS = [(0.52, "7.II", CHALK, 0.62), (0.68, "19.XI", WHITE_PAINT, 0.80), (0.84, "3.X", RUST, 0.70), (0.99, "28.VI", CHALK, 0.55),
          (1.14, "14.III", WHITE_PAINT, 0.92), (1.29, "2.V", RUST, 0.76), (1.43, "11.IV", CHALK, 0.66), (1.58, "30.VII", WHITE_PAINT, 0.84),
          (1.74, "9.VI", RUST, 1.0), (1.92, "21.III", WHITE_PAINT, 0.88), (2.13, "6.IV", CHALK, 1.05)]
# Children: name or drawing, position along the wall from its centre, heights above the quay over the years.
CHILDREN = [("ОЛЯ", 0.06, (0.86, 0.97), WHITE_PAINT), ("sun", 0.08, (1.19,), WHITE_PAINT), ("ТАРАС", 0.05, (1.38,), CHALK),
            ("cat", 0.55, (0.95,), CHALK), ("ІВАН", 0.53, (1.12, 1.23), CHALK), ("МАРКО", 0.54, (1.395,), WHITE_PAINT),
            ("girl", 1.03, (0.83,), CHALK), ("ЮРЧИК", 1.01, (1.02, 1.13, 1.34), WHITE_PAINT),
            ("СОНЯ", 1.49, (0.82, 0.93), CHALK), ("fish", 1.50, (1.15,), RUST), ("МАРТА", 1.48, (1.32,), WHITE_PAINT)]


class Brush:
    """Paints strokes on the wall as flat strips with uneven edges."""

    def __init__(self, part, rng):
        self.part, self.rng, self.layer = part, rng, 0

    def stroke(self, points, width, colour, step=0.03, rough=0.18):
        """points are (z, y) on the wall. Crossing strokes lie on their own thin layers."""
        rng, dense = self.rng, []
        for (z0, y0), (z1, y1) in zip(points, points[1:]):
            n = max(1, round(math.hypot(z1 - z0, y1 - y0) / step))
            dense += [(lerp(z0, z1, i / n), lerp(y0, y1, i / n)) for i in range(n)]
        dense.append(points[-1])
        x = WALL["x"] - DISTANCE - 0.0004 * (self.layer % 8)
        self.layer += 1
        vertices, colours = [], []
        for i, (z, y) in enumerate(dense):
            a, b = dense[max(i - 1, 0)], dense[min(i + 1, len(dense) - 1)]
            dz, dy = b[0] - a[0], b[1] - a[1]
            n = math.hypot(dz, dy) or 1.0
            taper = 0.7 if i in (0, len(dense) - 1) else 1.0
            for s in (-1, 1):
                w = s * width / 2 * taper * (1 + rng.uniform(-rough, rough))
                vertices.append((x, y + dz / n * w, z - dy / n * w))
                colours.append(tint(rng, colour, 0.10))
        faces = []
        for i in range(len(dense) - 1):
            for a, b, c in ((2 * i + 1, 2 * i, 2 * i + 2), (2 * i + 1, 2 * i + 2, 2 * i + 3)):
                (_, ya, za), (_, yb, zb), (_, yc, zc) = vertices[a], vertices[b], vertices[c]
                # In a sharp corner a piece of the strip folds over; it still has to face the hall.
                faces.append((a, b, c) if (yb - ya) * (zc - za) - (zb - za) * (yc - ya) < 0 else (a, c, b))
        self.part.add(vertices, faces, colours)

    def text(self, text, z, y, height, colour, width=None):
        """Letters run toward +z, which is left to right for someone facing the wall."""
        for letter in text:
            tilt = self.rng.uniform(-0.05, 0.05)
            dy = self.rng.uniform(-0.05, 0.05) * height
            for line in GLYPHS.get(letter, []):
                self.stroke([(z + (px + tilt * py) * height, y + dy + py * height) for px, py in line], width or height * 0.15, colour)
            z += WIDTH.get(letter, 0.74) * height
        return z


def text_length(text, height):
    return sum(WIDTH.get(letter, 0.74) for letter in text) * height


def build(batch):
    rng = random.Random(9)
    centre, half, top = WALL["z"], WALL["width"] / 2, WALL["highest_water_mark_y"]

    # The highest mark: one bold line across the wall, over the marks of all the children.
    brush = Brush(batch.part("MarksWallHighest", "paint"), rng)
    n = 40
    line = [(lerp(centre - half + 0.03, centre + half - 0.03, i / n), top + 0.006 * math.sin(i * 0.9)) for i in range(n + 1)]
    brush.stroke(line, 0.085, RUST, 0.05, 0.10)
    brush = Brush(batch.part("MarksWall", "paint"), rng)
    brush.text("НАЙВИЩА ВОДА", centre - half + 0.12, top + 0.10, 0.19, RUST, 0.030)
    brush.text("9.IV", centre + half - 0.72, top + 0.10, 0.26, RUST, 0.036)

    # Water marks around an upright scale.
    scale = centre - half + 0.16
    brush.stroke([(scale, QUAY + 0.06), (scale + 0.004, 1.4), (scale, top - 0.05)], 0.024, WHITE_PAINT, 0.08)
    y, i = QUAY + 0.1, 1
    while y < top - 0.06:
        brush.stroke([(scale, y), (scale + (0.11 if i % 5 == 0 else 0.06), y)], 0.015, WHITE_PAINT)
        y, i = y + 0.1, i + 1
    for i, (y, date, colour, length) in enumerate(LEVELS):
        z = scale + 0.18 + 0.04 * (i % 3)
        brush.stroke([(z, y), (z + length, y + rng.uniform(-0.008, 0.008))], 0.032, colour)
        brush.text(date, z + length + 0.05, y - 0.05, 0.112, colour, 0.018)

    # Children stand with their backs to the wall, so each mark is a short level stroke.
    brush = Brush(batch.part("MarksWallChildren", "paint"), rng)
    for name, offset, heights, colour in CHILDREN:
        z = centre + offset
        for height in heights:
            brush.stroke([(z, QUAY + height), (z + 0.36, QUAY + height + rng.uniform(-0.006, 0.006))], 0.024, colour)
        y = QUAY + heights[0]
        if name in DRAWINGS:
            for line in DRAWINGS[name]:
                brush.stroke([(z + 0.08 + a * 0.18, y - 0.215 + b * 0.18) for a, b in line], 0.015, colour, 0.03)
        else:
            size = min(0.11, 0.40 / text_length(name, 1.0))
            brush.text(name, z, y - 0.035 - size, size, colour, 0.017)


DRAWINGS = {
    "cat": [[(0.1, 0.0), (0.1, 0.55), (0.15, 0.95), (0.35, 0.75), (0.6, 0.75), (0.8, 0.95), (0.85, 0.55), (0.8, 0.0), (0.1, 0.0)],
            [(0.3, 0.45), (0.36, 0.5)], [(0.6, 0.5), (0.66, 0.45)], [(-0.1, 0.3), (0.3, 0.26)], [(0.62, 0.26), (1.02, 0.3)]],
    "sun": [[(0.5 + 0.24 * math.cos(k * math.pi / 5), 0.5 + 0.24 * math.sin(k * math.pi / 5)) for k in range(11)]]
           + [[(0.5 + 0.34 * math.cos(k * math.pi / 4), 0.5 + 0.34 * math.sin(k * math.pi / 4)),
               (0.5 + 0.5 * math.cos(k * math.pi / 4), 0.5 + 0.5 * math.sin(k * math.pi / 4))] for k in range(8)],
    "fish": [[(1.1, 0.75), (0.8, 0.5), (0.45, 0.25), (0.1, 0.35), (-0.05, 0.5), (0.1, 0.65), (0.45, 0.75), (0.8, 0.5), (1.1, 0.25), (1.1, 0.75)],
             [(0.12, 0.54), (0.16, 0.5)]],
    "girl": [[(0.5 + 0.15 * math.cos(k * math.pi / 4), 0.82 + 0.15 * math.sin(k * math.pi / 4)) for k in range(9)],
             [(0.5, 0.66), (0.2, 0.2), (0.8, 0.2), (0.5, 0.66)], [(0.15, 0.55), (0.85, 0.55)], [(0.4, 0.2), (0.4, 0.0)], [(0.6, 0.2), (0.6, 0.0)]],
}
