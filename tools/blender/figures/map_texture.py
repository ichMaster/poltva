"""The sheet on which Yurchyk draws the plan of the drains in ordinary water:
actors/materials/figure_map.png. The plan is the one on his board, see plan() in
tools/blender/small_things.py, and on the map that she gets, player/player_map_sheet.gd."""

import math

import numpy as np

from figures.cloth_texture import save_png
from figures.noise import noise

WIDTH, HEIGHT = 420, 300
# The plan is 1200 wide and 720 high; it leaves a margin.
SCALE, LEFT, TOP = WIDTH * 0.92 / 1200, WIDTH * 0.04, HEIGHT * 0.07
PLACES = [(55, 290, 270, 362), (270, 268, 382, 384), (430, 172, 750, 508), (268, 520, 394, 632),
          (792, 290, 940, 362), (940, 220, 1130, 508), (750, 432, 940, 472)]
CANAL = (270, 306, 1130, 346)
WAYS = [
    [(72, 326), (270, 326), (444, 326)],
    [(446, 340), (456, 392), (552, 394)],
    [(600, 378), (600, 276)],
    [(466, 452), (724, 452)],
]
# The paper is dark enough not to shine in the light of her lamp.
PAPER = np.array((0.56, 0.49, 0.36))
PENCIL, WATER, RED = (0.11, 0.09, 0.075), (0.16, 0.25, 0.31), (0.44, 0.07, 0.04)


def _line(picture, points, wide, color, grain):
    """Draws a line through points of the plan, which takes on the grain of the paper."""
    y, x = np.mgrid[0:HEIGHT, 0:WIDTH] + 0.5
    away = np.full((HEIGHT, WIDTH), np.inf)
    spots = [np.array((LEFT + px * SCALE, TOP + py * SCALE)) for px, py in points]
    for a, b in zip(spots, spots[1:]):
        along = b - a
        t = np.clip(((x - a[0]) * along[0] + (y - a[1]) * along[1]) / max(along @ along, 1e-9), 0.0, 1.0)
        away = np.minimum(away, np.hypot(x - a[0] - t * along[0], y - a[1] - t * along[1]))
    share = np.clip(wide / 2 + 0.7 - away, 0.0, 1.0) * grain
    picture[:] = picture + (np.array(color) - picture) * share[:, :, None]


def write(path):
    y, x = np.mgrid[0:HEIGHT, 0:WIDTH] + 0.5
    flat = np.stack([x.ravel(), y.ravel(), np.zeros(x.size)], axis=1)
    stains = noise(flat / 70, 3).reshape(x.shape)
    fine = noise(flat / 2.3, 4).reshape(x.shape)
    edge = np.minimum(np.minimum(x, WIDTH - x), np.minimum(y, HEIGHT - y))
    light = 0.96 + 0.10 * stains + 0.04 * fine - 0.22 * np.exp(-edge / 9.0)
    # It was folded in four.
    for fold in (np.abs(x - WIDTH / 2), np.abs(y - HEIGHT / 2)):
        light = light - 0.20 * np.exp(-(fold / 1.3) ** 2) + 0.07 * np.exp(-((fold - 3.0) / 2.0) ** 2)
    picture = PAPER * light[:, :, None]
    grain = np.clip(0.78 + 0.45 * fine, 0.0, 1.0)
    for row in range(CANAL[1] + 5, CANAL[3], 9):
        _line(picture, [(CANAL[0], row), (CANAL[2], row)], 2.2, WATER, 0.75 * grain)
    for x0, y0, x1, y1 in PLACES:
        _line(picture, [(x0, y0), (x1, y0), (x1, y1), (x0, y1), (x0, y0)], 2.4, PENCIL, grain)
    for way in WAYS:
        _line(picture, way, 3.8, RED, grain)
        (ax, ay), (bx, by) = way[-2:]
        turn = math.atan2(by - ay, bx - ax)
        for side in (2.6, -2.6):
            _line(picture, [(bx, by), (bx + 26 * math.cos(turn + side), by + 26 * math.sin(turn + side))], 3.2, RED, grain)
    # What he has not finished: a few lines of writing.
    for line, end in ((560, 700), (590, 640), (620, 668)):
        waves = [(470 + k * 9, line + 7 * math.sin(k * 2.4) * math.sin(k * 0.7)) for k in range((end - 470) // 9)]
        _line(picture, waves, 1.5, PENCIL, 0.8 * grain)
    save_png(path, np.clip(np.rint(picture * 255), 0, 255).astype(np.uint8))
