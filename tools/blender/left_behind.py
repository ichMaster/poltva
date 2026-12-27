"""What is left where the hut of Ostap stood, for the final shot after the silence.

  RainHat   his hat on the water. It is the one of figures/hats.py, but soaked and out of shape. Its origin is
            where the water meets it at rest
  Rafters   the ends of the rafters that are still nailed to the wall of the bank, with shreds of the roof on
            them. The origin is on the wall, at the height of the rafters. The roof met the wall just above the
            water of the flood, so this is all of the hut that stands out of it; the rest of the stumps, in
            sluice_hall/hut.py, lies below. The boards that float are in keeper_hut_remains.glb."""

import math
import pathlib
import random
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402
from props.geo import Batch, lathe, lerp, shade  # noqa: E402
from sluice.shapes import timber  # noqa: E402
from sluice_hall import hut  # noqa: E402

HAT, RAFTERS = "RainHat", "Rafters"
SIDES = 40
# The hat on his head is seen in the colour of his clothes, CLOTHES in actors/figure_model.gd, with the
# share that figure.gdshader takes of it for him, times that of the hat in figures/hats.py. Water makes it
# darker and greyer. It is drawn with coat.tres, which is matt, so the colour here makes up for the one of that.
CLOTHES, SHARE, HAT_SHARE = (0.27, 0.25, 0.15), (0.96, 0.925, 0.88), (0.66, 0.64, 0.60)
COAT = (0.30, 0.28, 0.25)
WET, GREYER = 0.30, 0.45


def soaked():
    dry = [((c + 0.055) / 1.055) ** 2.4 * s * h for c, s, h in zip(CLOTHES, SHARE, HAT_SHARE)]
    grey = 0.2126 * dry[0] + 0.7152 * dry[1] + 0.0722 * dry[2]
    return tuple((lerp(c, grey, GREYER) * WET / ((r + 0.055) / 1.055) ** 2.4) ** (1 / 1.35)
                 for c, r in zip(dry, COAT))  # The exponent is that of every material without one of its own, see Batch.build().


FELT = soaked()
# The brim is longer over the neck, by this share of its width. The neck is at +x.
LONGER_BEHIND = 0.24
# Radius and height over the water of the brim from below, over its edge and up the crown.
HAT_ROWS = [(0.092, 0.030), (0.150, 0.016), (0.205, 0.000), (0.213, 0.004), (0.208, 0.010), (0.185, 0.019), (0.155, 0.029), (0.128, 0.037),
            (0.106, 0.045), (0.100, 0.053), (0.101, 0.072), (0.099, 0.094), (0.093, 0.114), (0.083, 0.129), (0.068, 0.140), (0.048, 0.146),
            (0.024, 0.148), (0.0, 0.148)]
UNDER_ROWS = 3
EDGE_ROWS = (2, 6)
FOOT_OF_CROWN = 9


def out_of_shape(x, y, z):
    """The soaked felt: the brim hangs, here more and there less, and the crown has a dent along its top, is
    pinched in front and leans to one side."""
    out, angle = math.hypot(x, z / 0.88), math.atan2(z, x)
    brim = min(max((out - 0.105) / 0.11, 0.0), 1.0) ** 1.5
    y += brim * (0.008 * math.cos(2 * angle + 2.2) + 0.009 * math.cos(3 * angle - 1.1) + 0.005 * math.cos(5 * angle + 0.4) - 0.007)
    tall = min(max((y - 0.060) / 0.085, 0.0), 1.0) if out < 0.104 else 0.0
    y -= 0.032 * tall ** 1.5 * math.exp(-((z + 0.004) / 0.034) ** 2) * math.exp(-((x + 0.012) / 0.085) ** 4)
    pinch = 0.012 * tall * math.exp(-((x + 0.062) / 0.030) ** 2)
    z -= math.copysign(min(pinch, abs(z)), z)
    return x - 0.010 * tall, y - 0.05 * tall * z, z + 0.016 * tall


def rain_hat(batch):
    def wide(i, j):
        angle = math.tau * j / SIDES
        brim = 1.0 if EDGE_ROWS[0] <= i <= EDGE_ROWS[1] else 0.5 if i in (EDGE_ROWS[0] - 1, EDGE_ROWS[1] + 1) else 0.0
        sags = 0.025 * math.cos(3 * angle + 0.6) + 0.015 * math.cos(7 * angle) + 0.008 * math.cos(11 * angle + 2.0)
        return 1.0 + brim * (LONGER_BEHIND * max(0.0, math.cos(angle)) + sags)

    def colour(i, j):
        if i < UNDER_ROWS:
            return shade(FELT, 0.5)
        # What lies in the water and the foot of the crown are the darkest.
        rows = {3: 0.72, 4: 0.80, 5: 0.90, FOOT_OF_CROWN - 1: 0.80, FOOT_OF_CROWN: 0.62, FOOT_OF_CROWN + 1: 0.78}
        return shade(FELT, rows.get(i, 1.0) + 0.07 * math.sin(2.3 * j + i) + 0.05 * math.sin(0.9 * j - 1.7 * i))
    lathe(batch.part(HAT, "coat"), out_of_shape, HAT_ROWS, SIDES, colour, squash=(1.0, 0.88), wobble=wide)


# The rafters: the place along the wall, how long the stump is, and how far its broken end has been bent up and
# aside, in metres. They stand where build_roof() of the hut has put them.
STUMPS = [(-96.24, 0.70, 0.30, -0.14), (-95.42, 1.05, 0.74, -0.30), (-94.75, 0.42, 0.10, 0.05), (-94.16, 0.90, 0.52, 0.22), (-93.62, 0.50, 0.12, 0.10)]
# What is left of the roof boards on them: from and to along the wall, the distance from it, and the width.
SHREDS = [(-96.42, -95.32, 0.10, 0.19), (-96.30, -95.62, 0.31, 0.17), (-95.50, -94.02, 0.13, 0.20), (-94.52, -93.95, 0.35, 0.16), (-94.3, -93.5, 0.12, 0.15)]


def rafters(batch, rng):
    x, y, z = hut.X0, hut.roof_y(hut.X0) - hut.RAFTER / 2, -94.8
    batch.set_origin(RAFTERS, (x, y, z))
    for at, reach, up, aside in STUMPS:
        end = (x + reach, y + up, at + aside)
        timber(batch.part(RAFTERS, "wood"), (x - 0.04, y, at), end, 0.075, 0.095, hut.worn(hut.PALE, rng.uniform(0, 40)), hut.Y, 0.01, 4)
        along = tuple((b - a) / reach for a, b in zip((x, y, at), end))
        hut.splinters(batch.part(RAFTERS, "wood"), end, along, (0.065, 0.085), rng, 0.34, 9)

    def height(place, out):
        """Of the upper side of the rafters, between the two that lie next to a place."""
        rows = sorted((at, up * out / reach) for at, reach, up, _ in STUMPS)
        for (a, low), (b, high) in zip(rows, rows[1:]):
            if a <= place <= b:
                return y + 0.05 + lerp(low, high, (place - a) / (b - a))
        return y + 0.05 + (rows[0][1] if place < rows[0][0] else rows[-1][1])
    for number, (a, b, out, wide) in enumerate(SHREDS):
        first, last = (x + out, height(a, out) + 0.014, a), (x + out + rng.uniform(-0.03, 0.03), height(b, out) + 0.016, b)
        hut.plank(batch, RAFTERS, first, last, wide, hut.Y, rng, 0.026, painted=number == 2, cuts=5, ages=(hut.PALE, hut.BROWN))
        for end, way in ((first, -1.0), (last, 1.0)):
            hut.splinters(batch.part(RAFTERS, "wood"), end, (0.0, 0.0, way), (wide * 0.85, 0.024), rng, 0.2, 7)


def build():
    batch = Batch()
    rain_hat(batch)
    rafters(batch, random.Random(690))
    batch.build()
    for name, count in batch.triangles().items():
        print(f"[poltva] {name}: {count} triangles")
    common.export("left_behind.glb")


common.run(build)
