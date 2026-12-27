"""Cast letters on a plate: lines of one breadth that stand out, as the handle of the bell carries them."""

import math

from props.geo import shade

STROKE = 0.17
LETTER_GAP = 0.16
WORN = (0.90, 0.88, 0.84)
_A, _LO, _HI, _C = STROKE / 2, STROKE / 2, 1 - STROKE / 2, 0.15

# In a box 1 high: the width, then the lines, (points, closed).
LETTERS = {
    "З": (0.60, [([(_A, 0.72), (_A, _HI - _C), (_A + _C, _HI), (0.515 - _C, _HI), (0.515, _HI - _C), (0.515, 0.64), (0.395, 0.52), (0.24, 0.52)], False),
                 ([(0.395, 0.52), (0.515, 0.40), (0.515, _LO + _C), (0.515 - _C, _LO), (_A + _C, _LO), (_A, _LO + _C), (_A, 0.28)], False)]),
    "Д": (0.80, [([(0.17, _LO + 0.09), (0.30, _HI), (0.645, _HI), (0.645, _LO + 0.09)], False), ([(_A, -0.10), (_A, _LO + 0.05), (0.715, _LO + 0.05), (0.715, -0.10)], False)]),
    "В": (0.62, [([(_A, _LO), (_A, _HI), (0.38, _HI), (0.51, _HI - 0.12), (0.51, 0.64), (0.40, 0.52), (0.535, 0.40), (0.535, _LO + _C), (0.385, _LO)], True), ([(_A, 0.52), (0.40, 0.52)], False)]),
    "І": (0.17, [([(_A, 1.0), (_A, 0.0)], False)]),
    "Н": (0.66, [([(_A, 1.0), (_A, 0.0)], False), ([(0.575, 1.0), (0.575, 0.0)], False), ([(_A, 0.5), (0.575, 0.5)], False)]),
}


def text_width(text, height):
    return height * (sum(LETTERS[c][0] for c in text) + LETTER_GAP * (len(text) - 1))


def raised(faces_part, sides_part, frame, line, closed, breadth, out, high, face):
    """A flat rail along a line, with slanting sides."""
    n = len(line)
    offsets = []
    for i, (x, y) in enumerate(line):
        before = line[i - 1] if i or closed else None
        after = line[(i + 1) % n] if i < n - 1 or closed else None
        normals = []
        for (px, py), (qx, qy) in ((pair for pair in ((before, (x, y)), ((x, y), after)) if None not in pair)):
            long = math.hypot(qx - px, qy - py)
            normals.append((-(qy - py) / long, (qx - px) / long))
        (ax, ay), (bx, by) = normals[0], normals[-1]
        k = 1 / (1 + ax * bx + ay * by)
        offsets.append(((ax + bx) * k, (ay + by) * k))
    base, top = breadth / 2, breadth * 0.36

    def rail(side, half, height):
        return [frame(x + side * half * ox, y + side * half * oy, out + height) for (x, y), (ox, oy) in zip(line, offsets)]
    left, left_top, right_top, right = rail(1, base, 0.0), rail(1, top, high), rail(-1, top, high), rail(-1, base, 0.0)
    pairs = [(i, (i + 1) % n) for i in range(n if closed else n - 1)]
    faces_part.add(right_top + left_top, [(i, j, n + j, n + i) for i, j in pairs], face)
    dark = (0.42, 0.36, 0.32)
    sides_part.add(right + right_top, [(i, j, n + j, n + i) for i, j in pairs], dark)
    sides_part.add(left_top + left, [(i, j, n + j, n + i) for i, j in pairs], dark)
    if not closed:
        for i, order in ((0, (3, 2, 1, 0)), (n - 1, (0, 1, 2, 3))):
            sides_part.add([left[i], left_top[i], right_top[i], right[i]], [order], dark)


def cast_text(faces_part, sides_part, frame, text, centre_a, foot_b, height, out, high, rng):
    """Raised letters. Their sides are rust, and their faces, which hands and water have worn, are pale."""
    a = centre_a - text_width(text, height) / 2
    for letter in text:
        width, lines = LETTERS[letter]
        face = shade(WORN, rng.uniform(0.92, 1.05))
        for line, closed in lines:
            raised(faces_part, sides_part, frame, [(a + x * height, foot_b + y * height) for x, y in line], closed, STROKE * height, out, high, face)
        a += (width + LETTER_GAP) * height
