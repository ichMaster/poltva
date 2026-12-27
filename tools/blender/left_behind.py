"""What floats before the old sluice after Ostap has drowned there: his rain hat. Its origin is where the
water meets it at rest, and its look is that of the hat in figures/hats.py."""

import math
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402
from props.geo import DEPTH_OF_COLOUR, Batch, Frame, lathe, shade  # noqa: E402

HAT = "RainHat"
SIDES = 28
# The hat on his head is seen in the colour of his clothes, CLOTHES in actors/figure_model.gd, with the
# share that figure.gdshader takes of it for him, times that of the hat in figures/hats.py. This one is
# drawn with raincoat.tres, whose cloth is much paler, so its colour here makes up for that. It is wet.
CLOTHES, SHARE, HAT_SHARE = (0.27, 0.25, 0.15), (0.96, 0.925, 0.88), (0.66, 0.64, 0.60)
RAINCOAT = (0.72, 0.70, 0.64)
WET = 0.8
OILCLOTH = tuple((((c + 0.055) / (r + 0.055)) ** 2.4 * s * h * WET) ** (1 / DEPTH_OF_COLOUR["raincoat"])
                 for c, r, s, h in zip(CLOTHES, RAINCOAT, SHARE, HAT_SHARE))
# The brim is longer over the neck, by this share of its width.
LONGER_BEHIND = 0.24
# Radius and height over the water of the brim from below, over its edge and up the crown.
HAT_ROWS = [(0.092, 0.030), (0.150, 0.014), (0.205, -0.006), (0.212, 0.000), (0.170, 0.022), (0.130, 0.036), (0.102, 0.048),
            (0.100, 0.075), (0.092, 0.107), (0.074, 0.134), (0.044, 0.150), (0.0, 0.154)]
UNDER_ROWS = 3


def rain_hat(batch):
    def wide(i, j):
        angle = math.tau * j / SIDES
        brim = 1.0 if 2 <= i <= 4 else 0.5 if i in (1, 5) else 0.0
        sags = 0.02 * math.cos(3 * angle + 0.6) + 0.012 * math.cos(7 * angle)
        return 1.0 + brim * (LONGER_BEHIND * max(0.0, math.cos(angle)) + sags)

    def colour(i, j):
        if i < UNDER_ROWS:
            return shade(OILCLOTH, 0.5)
        # The band at the foot of the crown is darker, and the cloth is worn at the edge and on the top.
        return shade(OILCLOTH, {3: 1.12, 6: 0.72, 7: 0.80, 10: 1.08, 11: 1.10}.get(i, 0.98) + 0.05 * math.sin(2.3 * j + i))
    lathe(batch.part(HAT, "raincoat"), Frame((0.0, 0.0, 0.0)), HAT_ROWS, SIDES, colour, squash=(1.0, 0.88), wobble=wide)


def build():
    batch = Batch()
    rain_hat(batch)
    batch.build()
    for name, count in batch.triangles().items():
        print(f"[poltva] {name}: {count} triangles")
    common.export("left_behind.glb")


common.run(build)
