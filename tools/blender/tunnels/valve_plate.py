"""The iron plates in the long tunnel that point to the wheel of the old sluice: «DO ZAWORU ŚLUZY», to the valve of
the sluice, with an arrow that is larger than the letters. They come from the same foundry as the plate «ŚLUZA 1889»
on the leaf of that sluice, and rust has eaten them just as much. So they are made with the shapes, tints and
materials of old_sluice.py, in its own size, and only then hung on the wall, about five times as small. What rust and
lost bolts have made of each one is told by a Fate, so no two of them look alike.

The text stands in level/way_back.gd. Its last word is the lower line, beside the arrow. A place on a plate is
(x, y) from its middle, to the right and up as the reader sees it. Sizes are those of the plate on the wall unless
they are said to be in the size of the sluice."""

import dataclasses
import math
import random
import re

import common
import old_sluice as sluice
from old_sluice import LEAF_FRONT, LETTER_GAP, LIME, OCHRE, PLATE_OUT, RUST, STROKE, WALL, Stroke, divided, to_line
from props.geo import lerp, mix, shade, smoothstep, tint
from sluice.shapes import rough

TEXT = re.search(r'^const PLATE_TEXT: String = "([^"]+)"$', (common.ROOT / "level" / "way_back.gd").read_text(), re.M)[1]

WIDE, HIGH, THICK = 1.21, 0.55, 0.012
# Its back lies on the most uneven bricks. Nothing may stand out from the wall more than 6 cm where a body passes.
OFF_WALL = 0.010
LETTER_H = 0.164
# The feet of the two lines over the lower edge. Both are as wide as the upper one.
FEET = (0.323, 0.077)
# In heights of the letters: how far the arrow is from the last word, the breadth of its lines, and its head, along
# the shaft and to each side of it.
ARROW_GAP, ARROW_BREADTH, ARROW_HEAD = 0.38, 0.27, (0.66, 0.64)
BOLT_IN = 0.044

# How much larger the plate on the sluice is: its name, the height of the letters and how far they stand out.
_, _, SLUICE_LETTER_H, SLUICE_LETTER_HIGH = sluice.ROWS_OF_NAME[0]
LARGER = SLUICE_LETTER_H / LETTER_H

# The letters of the sluice, and those that its name does not need.
_A, _LO, _HI = STROKE / 2, STROKE / 2, 1 - STROKE / 2
_O = (sluice._bowl(0.555, _LO, _HI), True)
_ACCENT = sluice.LETTERS["Ś"][1][1]
LETTERS = dict(sluice.LETTERS)
LETTERS.update({
    " ": (0.10, []),
    "D": (0.62, [([(0.535, _HI - 0.16), (0.375, _HI), (_A, _HI), (_A, _LO), (0.375, _LO), (0.535, _LO + 0.16)], True)]),
    "O": (0.64, [_O]),
    "Ó": (0.64, [_O, _ACCENT]),
    "S": (0.60, sluice.LETTERS["Ś"][1][:1]),
    "R": (0.63, [([(_A, 0.0), (_A, _HI), (0.40, _HI), (0.535, _HI - 0.135), (0.535, 0.595), (0.40, 0.46), (_A, 0.46)], False), ([(0.31, 0.46), (0.55, 0.0)], False)]),
    "W": (0.94, [([(0.075, 1.0), (0.225, _LO), (0.315, _LO), (0.435, 0.80), (0.505, 0.80), (0.625, _LO), (0.715, _LO), (0.865, 1.0)], False)]),
    "Y": (0.68, [([(0.075, 1.0), (0.30, 0.45), (0.38, 0.45), (0.605, 1.0)], False), ([(0.34, 0.0), (0.34, 0.45)], False)]),
})


@dataclasses.dataclass
class Fate:
    """What has become of one plate."""

    seed: int
    # How far it has turned, in radians, counter-clockwise.
    turned: float
    # Bends that lift it off the wall: the corner, as signs of x and y, how far the bend reaches, and the lift.
    bent: tuple
    # The corner that is gone, as signs of x and y, with the lengths along x and y.
    broken: tuple
    # The corners whose bolt is gone.
    bolts_gone: tuple
    # What has broken off the letters: the line, the number of the letter, the place in its box, the radius.
    lost: dict


def text_width(text, height):
    unknown = [letter for letter in text if letter not in LETTERS]
    if unknown:
        raise ValueError(f"tunnels/valve_plate.py has no shape for the letters {unknown} of PLATE_TEXT")
    return height * (sum(LETTERS[c][0] for c in text) + LETTER_GAP * (len(text) - 1))


class ValvePlate:
    """One plate, built in the size of the sluice around a middle of its own, so that every plate gets other
    places of the same noise. on_wall(right, up, out) gives a place on the wall in the level."""

    def __init__(self, part_of, on_wall, fate):
        self.part_of, self.on_wall, self.fate = part_of, on_wall, fate
        self.rng = random.Random(fate.seed)
        self.middle = (17.0 * fate.seed, 3.0 * fate.seed)
        self.half_a, self.half_b = WIDE / 2 * LARGER, HIGH / 2 * LARGER
        self.letters, self.arrow = self._letters(), self._arrow()
        self.raised = self.letters + self.arrow

    def hang(self, p):
        """From the size of the sluice, with +X out of its wall, to the place on the wall."""
        x, y, out = (-p[2] - self.middle[0]) / LARGER, (p[1] - self.middle[1]) / LARGER, (p[0] - PLATE_OUT) / LARGER
        lift = 0.0
        for (sx, sy), reach, most in self.fate.bent:
            # The bend runs across the corner. Behind its line the plate still lies on the wall.
            deep = (sx * x / (WIDE / 2) + sy * y / (HIGH / 2)) / 2
            lift += most * max(0.0, (deep - 1 + reach) / reach) ** 1.6
        c, s = math.cos(self.fate.turned), math.sin(self.fate.turned)
        return self.on_wall(c * x - s * y, s * x + c * y, OFF_WALL + THICK + lift + out)

    def add(self, material, make):
        sluice.moved(self.part_of(material), make, self.hang)

    def large(self, x, y):
        """A place on the plate in the size of the sluice."""
        return self.middle[0] + x * LARGER, self.middle[1] + y * LARGER

    # --- What stands on it, in the size of the sluice ---

    def _letters(self):
        """Two lines that begin at the same place."""
        lines_of_text, result = TEXT.rsplit(" ", 1), []
        self.text_half = text_width(lines_of_text[0], LETTER_H) / 2
        for row, (text, foot) in enumerate(zip(lines_of_text, FEET)):
            left, low = self.large(-self.text_half, foot - HIGH / 2)
            for number, letter in enumerate(text):
                width, lines = LETTERS[letter]
                lost = self.fate.lost.get((row, number))
                if lost:
                    lost = (left + lost[0] * SLUICE_LETTER_H, low + lost[1] * SLUICE_LETTER_H, lost[2] * SLUICE_LETTER_H)
                for line, closed, *breadth in lines:
                    here = [(left + a * SLUICE_LETTER_H, low + b * SLUICE_LETTER_H) for a, b in line]
                    result.append(Stroke(here, closed, (breadth or [STROKE])[0] * SLUICE_LETTER_H, SLUICE_LETTER_HIGH, lost, 0.2 if breadth else 0.45))
                left += (width + LETTER_GAP) * SLUICE_LETTER_H
        self.arrow_from = (left - self.middle[0]) / LARGER + (ARROW_GAP - LETTER_GAP) * LETTER_H
        if self.text_half > WIDE / 2 - 0.04 or self.arrow_from > self.text_half - 1.5 * LETTER_H:
            raise ValueError("PLATE_TEXT is too long for the plates of tunnels/valve_plate.py")
        return result

    def _arrow(self):
        """It points to the right of the reader, beside the last word, and is higher than the letters."""
        y, tip = FEET[1] + LETTER_H / 2 - HIGH / 2, self.text_half - 0.25 * ARROW_BREADTH * LETTER_H
        back, half = (k * LETTER_H for k in ARROW_HEAD)
        head = [(tip - back, y + half), (tip, y + 0.007), (tip, y - 0.007), (tip - back, y - half)]
        return [Stroke([self.large(*q) for q in line], False, ARROW_BREADTH * SLUICE_LETTER_H, SLUICE_LETTER_HIGH, None, 0.2)
                for line in ([(self.arrow_from, y), (tip - 0.012, y)], head)]

    def beside(self, a, b, strokes=None):
        """How far a place is from the nearest edge of a letter or of the arrow."""
        return min(to_line(a, b, s.line, s.closed) - s.breadth / 2 for s in strokes or self.raised)

    def limits(self, b):
        """From where to where the plate goes at a height, as limits() in name_plate() of the sluice."""
        (a0, b0), cut, ends = self.middle, 0.18, []
        slope = max(0.0, cut - (b - b0 + self.half_b), cut - (b0 + self.half_b - b))
        for side, seed in ((-1, 41.0), (1, 42.0)):
            far = self.half_a - slope - 0.045 * max(0.0, rough((a0 + side, b, 0.0), 4.0, seed)) - 0.02 * max(0.0, rough((a0 + side, b, 0.0), 11.0, seed))
            (sx, sy), long, tall = self.fate.broken
            if sx == side:
                gone = self.half_a - long * LARGER * (1 - (self.half_b - sy * (b - b0)) / (tall * LARGER))
                far = min(far, gone + 0.05 * rough((a0 + side, b, 0.0), 14.0, 43.0))
            ends.append(a0 + side * far)
        return tuple(ends)

    def is_there(self, a, b, room=0.0):
        left, right = self.limits(b)
        return left + room < a < right - room and abs(b - self.middle[1]) < self.half_b - room

    def tone(self, a, b):
        """As tone() in name_plate(): dark scale, orange where it has come off, and dark again around the letters,
        where the wet stays. That reaches a little farther here, because one reads these from farther away than
        those of the sluice, for their size, and behind the arrow the plate is dark as a whole."""
        near, p = self.beside(a, b), WALL(a, b, PLATE_OUT)
        bare = smoothstep(0.12, 0.42, rough(p, 3.1, 44.0) + 0.6 * rough(p, 8.5, 45.0)) * smoothstep(0.12, 0.40, near) * smoothstep(0.3, 0.9, self.beside(a, b, self.arrow))
        drawn = smoothstep(0.15, 0.6, rough((a * 9.0, b * 1.1, 0.0), 1.0, 46.0))
        colour = mix(mix((0.40, 0.33, 0.30), (0.62, 0.43, 0.33), 0.7 * drawn), (0.98, 0.80, 0.62), 0.75 * bare)
        return shade(colour, lerp(0.50, 1.0, smoothstep(0.02, 0.16, near)))

    # --- Making ---

    def build(self):
        self._sheet()
        self._rim()
        for s in self.raised:
            self.add(RUST, lambda part, s=s: sluice.corroded(part, s.line, s.closed, s.breadth, s.high, 0.095, s.kept, dark=s.dark))
        self._bolts()
        self._blisters_and_chips(26, 46)
        self._runs()
        self._last_paint()

    def _sheet(self):
        """The plate in strips from its left to its right edge, as that of the sluice."""
        na, nb, (_, b0) = 48, 22, self.middle
        grid = []
        for j in range(nb + 1):
            b = lerp(b0 - self.half_b, b0 + self.half_b, j / nb)
            left, right = self.limits(b)
            row = []
            for i in range(na + 1):
                a = lerp(left, right, i / na)
                eaten = 0.05 * max(0.0, rough((a, b, 0.0), 5.0, 47.0)) if j in (0, nb) else 0.0
                row.append((a, b + (eaten if j == 0 else -eaten), PLATE_OUT + 0.0035 * rough((a, b, 0.0), 7.0, 48.0)))
            grid.append(row)
        flat, wide = [q for row in grid for q in row], na + 1
        faces = [(j * wide + i, j * wide + i + 1, (j + 1) * wide + i + 1, (j + 1) * wide + i) for j in range(nb) for i in range(na)]
        self.add(RUST, lambda part: part.add([WALL(*q) for q in flat], faces, [self.tone(a, b) for a, b, _ in flat], True))
        # Its thickness, with bright rust where it has broken.
        border = grid[0][:-1] + [row[-1] for row in grid[:-1]] + grid[-1][:0:-1] + [row[0] for row in grid[:0:-1]]
        n, back = len(border), PLATE_OUT - THICK * LARGER
        self.add(RUST, lambda part: part.add([WALL(a, b, back) for a, b, _ in border] + [WALL(*q) for q in border],
                                             [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], [(0.12, 0.10, 0.10)] * n + [(0.80, 0.58, 0.42)] * n))

    def _rim(self):
        """The raised rim ends on both sides of the broken corner."""
        near, cut, (a0, b0) = 0.066, 0.21, self.middle
        a, b = self.half_a - near, self.half_b - near
        corners = [(a, -b + cut - near), (a, b - cut + near), (a - cut + near, b), (-a + cut - near, b), (-a, b - cut + near), (-a, -b + cut - near), (-a + cut - near, -b), (a - cut + near, -b)]
        dense = divided([(a0 + x, b0 + y) for x, y in corners], True, 0.13)
        there = [self.is_there(x, y, 0.05) for x, y in dense]
        first = next(i for i in range(len(dense)) if there[i] and not there[i - 1])
        run = []
        for q, is_there in list(zip(dense, there))[first:] + list(zip(dense, there))[:first] + [(None, False)]:
            if is_there:
                run.append(q)
            elif run:
                if len(run) > 1:
                    self.add(RUST, lambda part, run=run: sluice.corroded(part, run, False, 0.075, 0.034, 0.13, level=0.72))
                run = []

    def _bolts(self):
        """The heads of the bolts, as large as those that hold the plate of the sluice, or the hole of a lost one."""
        for sx in (-1, 1):
            for sy in (-1, 1):
                a, b = self.large(sx * (WIDE / 2 - BOLT_IN), sy * (HIGH / 2 - BOLT_IN))
                if not self.is_there(a, b, 0.08):
                    continue
                if (sx, sy) in self.fate.bolts_gone:
                    self.add(RUST, lambda part, a=a, b=b: sluice.blister(part, a, b, 0.075, random.Random(5), True))
                else:
                    self.add(RUST, lambda part, a=a, b=b: sluice.dome(part, WALL(a, b, PLATE_OUT), WALL.z, 0.062, 0.85, 7))

    def _free_place(self, far):
        (a0, b0), rng = self.middle, self.rng
        while True:
            a, b = a0 + rng.uniform(-1, 1) * self.half_a, b0 + rng.uniform(-1, 1) * self.half_b
            if self.is_there(a, b, 0.12) and self.beside(a, b) > far:
                return a, b

    def _blisters_and_chips(self, blisters, chips):
        rng = self.rng
        for _ in range(blisters):
            radius = rng.uniform(0.016, 0.05) * rng.choice((0.7, 1.0, 1.0))
            a, b = self._free_place(radius * 1.1)
            self.add(RUST, lambda part: sluice.blister(part, a, b, radius, rng, rng.random() < 0.45))
        for _ in range(chips):
            a, b = self._free_place(0.02)
            self.add(RUST, lambda part: sluice.chip(part, WALL, a, b, PLATE_OUT + 0.002, rng.uniform(0.012, 0.04), rng, rng.uniform(0.6, 0.95)))

    def _runs(self):
        """The rust that the water washes out of the letters runs down over the plate, to what stands below."""
        rng, starts = self.rng, []
        for s in self.letters:
            spots = divided(s.line, s.closed, 0.05)
            low = min(b for _, b in spots)
            starts += [(rng.choice([q for q in spots if q[1] < low + 0.05]), s.breadth) for _ in range(2)]
        for (a, b), breadth in starts:
            a, b, long = a + rng.uniform(-0.3, 0.3) * breadth, b - breadth * 0.45, 0.0
            wanted = rng.uniform(0.12, 0.45)
            while long < wanted and self.is_there(a, b - long - 0.03, 0.09) and (long < 0.05 or self.beside(a, b - long - 0.03) > 0.0):
                long += 0.03
            if long > 0.08:
                self.add(OCHRE, lambda part: sluice.run(part, WALL, a, b, long, rng.uniform(0.010, 0.030), rng, lambda _p, _q: PLATE_OUT + 0.004, tint(rng, (0.62, 0.74, 0.80), 0.25)))

    def _last_paint(self):
        """The last flakes of the old light paint on the letters, no more than on the name of the sluice."""
        rng = self.rng
        for s in rng.sample(self.letters, 4):
            spots = [q for q in divided(s.line, s.closed, 0.03) if s.kept(*q) > 0.95]
            (a, b), wide = rng.choice(spots), rng.uniform(0.030, 0.050)
            self.add(LIME, lambda part: sluice.crust(part, WALL, a, b, wide, wide * rng.uniform(1.0, 1.7), rng, lambda _p, _q: PLATE_OUT + s.high, (0.72, 0.68, 0.60)))
