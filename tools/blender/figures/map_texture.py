"""The sheet on which Yurchyk draws the plan of the drains in ordinary water:
actors/materials/figure_map.png. The plan is the one on his board and on the map that she gets, see
props/map_plan.py."""

import math

import numpy as np

from figures.cloth_texture import save_png
from figures.noise import noise
from props import map_plan

WIDTH, HEIGHT = 420, 300
# The plan leaves a margin.
SCALE, LEFT, TOP = WIDTH * 0.94 / map_plan.WIDTH, WIDTH * 0.03, HEIGHT * 0.07
CANAL = map_plan.CANAL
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
    for row in range(CANAL[1] + 9, CANAL[3], 17):
        _line(picture, [(CANAL[0], row), (CANAL[2], row)], 2.2, WATER, 0.75 * grain)
    for x0, y0, x1, y1 in map_plan.PLACES:
        _line(picture, [(x0, y0), (x1, y0), (x1, y1), (x0, y1), (x0, y0)], 1.9, PENCIL, grain)
    for line in map_plan.UNKNOWN + map_plan.BOARDS:
        _line(picture, line, 1.7, PENCIL, grain)
    for way in map_plan.WAYS["working"]:
        _line(picture, way, 2.6, RED, grain)
        if way not in map_plan.WITH_ARROW:
            continue
        (ax, ay), (bx, by) = way[-2:]
        turn = math.atan2(by - ay, bx - ax)
        for side in (2.6, -2.6):
            _line(picture, [(bx, by), (bx + 34 * math.cos(turn + side), by + 34 * math.sin(turn + side))], 2.4, RED, grain)
    # What he has not finished: a few lines of writing.
    for line, end in ((880, 760), (918, 640), (956, 700)):
        waves = [(360 + k * 12, line + 9 * math.sin(k * 2.4) * math.sin(k * 0.7)) for k in range((end - 360) // 12)]
        _line(picture, waves, 1.5, PENCIL, 0.8 * grain)
    save_png(path, np.clip(np.rint(picture * 255), 0, 255).astype(np.uint8))
