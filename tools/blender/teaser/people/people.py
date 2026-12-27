"""Who the people of the teaser are, besides Myroslava: twelve residents, three children and an old woman. Nobody of them is a
named character of the game. Clothes, hats, hair and heads come from tools/blender/figures/; the cut, the cloth and
the measures of everybody are given here."""

import math

import numpy as np

from figures.body import grid_faces, limb_ring
from figures.clothes import (Trunk, add_apron, add_belt, add_coat_collar, add_coat_front, add_legs, add_mantle, add_neck_scarf, add_patch, add_pocket,
                             add_shirt, add_sleeves, add_trunk, hem_shade, trunk_weight)
from figures.face import Face
from figures.hair import RECEDED, add_beard, add_bun, add_hair, add_moustache, add_plait
from figures import hats
from figures.hats import add_flap_cap, add_flat_cap, add_headscarf, add_hood, add_knit_hat, add_rain_hat
from figures.hands import add_hand
from figures.head import add_ear, add_head
from figures.people import (BLACK, BROWN, CLOAK, DRESS, FAIR, GREATCOAT, GREY, IRON_GREY, JACKET, MOUSY, OILSKIN, SHOULDERS, WHITE, head_moved)
from figures.skeleton import ELBOW, HIP, KNUCKLES, SIDES, WRIST, smooth
from teaser.people.film_body import FilmBody
from teaser.people.rig import Measures
from teaser.people.scarf import Scarf

RED_BROWN = (0.088, 0.036, 0.017)
# Skirts and coats that leave the boots free, so that one sees somebody run.
SKIRT = [row for row in DRESS if row[0] >= 0.28]
SHORT_SKIRT = [(0.400, 0.232, 0.202, 0.216), (0.520, 0.222, 0.192, 0.206), (0.640, 0.210, 0.178, 0.192)] + [row for row in DRESS if row[0] >= 0.80]
SHORT_COAT = [(0.560, 0.226, 0.194, 0.204), (0.660, 0.218, 0.186, 0.196), (0.780, 0.206, 0.172, 0.182), (0.900, 0.192, 0.156, 0.168), (1.000, 0.178, 0.142, 0.148),
              (1.070, 0.170, 0.136, 0.138), (1.170, 0.178, 0.143, 0.145), (1.270, 0.188, 0.146, 0.154)] + SHOULDERS
PULLOVER = [(0.830, 0.170, 0.142, 0.152), (0.880, 0.176, 0.146, 0.156), (0.960, 0.172, 0.142, 0.146), (1.060, 0.168, 0.138, 0.134), (1.170, 0.176, 0.143, 0.140),
            (1.270, 0.184, 0.145, 0.148), (1.352, 0.178, 0.130, 0.142), (1.396, 0.160, 0.112, 0.128), (1.434, 0.116, 0.088, 0.102), (1.470, 0.064, 0.058, 0.070)]
# The jacket of the game, wider at the hem: a thigh comes up below it when somebody runs.
WIDE_JACKET = [(0.720, 0.214, 0.186, 0.190), (0.800, 0.208, 0.176, 0.182), (0.900, 0.196, 0.162, 0.170)] + JACKET[3:]
SHAWL = [(1.140, 0.274, 0.182, 0.200), (1.235, 0.264, 0.184, 0.192), (1.325, 0.238, 0.164, 0.178), (1.398, 0.182, 0.128, 0.148), (1.446, 0.108, 0.092, 0.108),
         (1.474, 0.078, 0.074, 0.084)]
BIG_SHAWL = [(1.020, 0.292, 0.186, 0.216)] + SHAWL


def mantle(body, sections, slot, color, **keys):
    """A shawl, whose edge lags behind when its owner runs."""
    low = sections[0][0]
    body.hangs = lambda p: 0.8 * smooth(1.40, low - 0.05, p.y)
    body.pattern = around_body
    add_mantle(body, sections, slot, color, **keys)
    body.hangs = body.pattern = None


def beside(side):
    """A pattern by the place seen from the side, so that dirt goes on from the hand to the fingers and the forearm."""
    return lambda points: (np.stack([points[:, 2] + 0.4 * side, points[:, 1]], axis=1), 0.0)


def add_hands(body, size=1.0, **measures):
    """Loosely closed. The bone of the fingers closes them to a fist, see TeaserFigure._close(). The palm and the fingers, which
    begin inside of it, have one colour, a little redder at the knuckles."""
    way = (KNUCKLES - WRIST).normalized()
    loft = body.loft

    def skin(p):
        along = (p - WRIST).dot(way) / size
        red = 0.45 * math.exp(-((along - 0.088) / 0.020) ** 2) + 0.30 * smooth(0.13, 0.17, along)
        return (1.0 - 0.05 * red, 0.93 - 0.20 * red, 0.90 - 0.22 * red)

    def one_colour(rings, segments, slot, weight, color=1.0, **keys):
        loft(rings, segments, slot, weight, skin if callable(color) else color, **keys)

    body.loft = one_colour
    for key, side in SIDES.items():
        body.pattern = beside(side)
        add_hand(body, side, group=f"arm_{key}", bent=(20.0, 38.0, 28.0), size=size, **measures)
    del body.loft
    body.pattern = None


def legs(body, hem, top, *args, inside=1.0, **keys):
    """Trousers and boots below a coat or a skirt with the given hem. The shader keeps what is above it below the cloth.
    inside: how wide the trousers of a jacket are at its waist, so that a thigh that comes up stays below it."""
    add = body.add

    def narrow(points, *others, **named):
        points = np.array(points, dtype=float)
        hip = np.where(points[:, 0] > 0, HIP.x, -HIP.x)
        size = 1.0 - (1.0 - inside) * np.clip((points[:, 1] - hem - 0.005) / 0.09, 0.0, 1.0)
        points[:, 0] = hip + (points[:, 0] - hip) * size
        points[:, 2] *= size
        add(points, *others, **named)

    body.add, body.below = narrow, lambda p: 0.060 * smooth(hem - 0.13, hem + 0.01, p.y)
    add_legs(body, top, *args, **keys)
    del body.add
    body.below = None


def lower_trunk(body, *args, **keys):
    """A dress below an apron, or a shirt below a waistcoat."""
    body.below = lambda p: 0.015
    add_trunk(body, *args, **keys)
    body.below = None


def forearms(body, up_to=0.17):
    """Bare forearms below a sleeve that is rolled up."""
    way = (WRIST - ELBOW).normalized()
    for key, side in SIDES.items():
        rings = [limb_ring(WRIST - way * up, way, wide, thin) for up, wide, thin in
                 ((up_to, 0.0375, 0.0365), (0.75 * up_to, 0.0365, 0.0345), (0.5 * up_to, 0.0335, 0.0305), (0.25 * up_to, 0.0290, 0.0250), (0.022, 0.0268, 0.0218))]
        body.pattern = beside(side)
        body.loft(rings, 16, "skin", lambda p: {f"forearm_{key}": 1.0}, (1.0, 0.93, 0.90), mirror=side, group=f"arm_{key}", start=False, end=False)
    body.pattern = None


def around_body(points):
    """A pattern that runs around the body and from the neck outwards, for cloth that lies on the shoulders."""
    out = np.hypot(points[:, 0], points[:, 2])
    return np.stack([np.arctan2(points[:, 0], points[:, 2]) * 0.19, points[:, 1] - 0.8 * out], axis=1), 0.38 * math.pi


def flap_cap(body, **keys):
    """The winter cap of the game with both flaps down over the ears."""
    flap = hats._add_ear_flap
    hats._add_ear_flap = lambda body, side, down, color, fur: flap(body, side, 84.0 if side > 0 else 79.0, color, fur)
    try:
        add_flap_cap(body, **keys)
    finally:
        hats._add_ear_flap = flap


def rain_hat(body, color):
    """The rain hat of the game in oilcloth."""
    body.instead = {"coat": "oilcloth"}
    add_rain_hat(body, color)
    body.instead = {}


def scarf(body, face, color, *, slot="laundry", border=None, **keys):
    """A headscarf tied under the chin."""
    cloth = Scarf(face, **keys)
    body.cover(cloth.covers)
    cloth.add(body, color, slot, border)


def larger(sections, by):
    return [(y, wide * by, front * by, back * by) for y, wide, front, back in sections]


def ears(body, face):
    for side in (1, -1):
        add_ear(body, face, side)


def rope(body, trunk, y, color=(0.52, 0.42, 0.27)):
    """A rope instead of a belt, with a knot and two ends."""
    around, across = 72, 6
    turns = np.arange(around) * 2 * math.pi / around
    for shift, twist in ((0.0, 0.0), (0.011, 1.4)):
        middle = trunk.at(turns, y + shift + 0.004 * np.sin(3 * turns), 0.008, True)
        points, places = [], []
        for i, center in enumerate(middle):
            out = np.array((math.sin(turns[i]), 0.0, -math.cos(turns[i])))
            for k in range(across):
                a = 2 * math.pi * k / across
                r = 0.0062 * (1.0 + 0.18 * math.cos(2 * a + i * 0.9 + twist))
                points.append(center + out * math.cos(a) * r + np.array((0, math.sin(a) * r, 0)))
                places.append((k * 0.006, i * 0.015))
        shade = [0.72 + 0.28 * math.cos(2 * (2 * math.pi * k / across) + i * 0.9 + twist) for i in range(around) for k in range(across)]
        body.add(points, grid_faces(around, across, True) + [((around - 1) * across + k, (around - 1) * across + (k + 1) % across, (k + 1) % across, k) for k in range(across)],
                 "laundry", trunk_weight, np.outer(shade, color), places=places)
    for side, long in ((0.035, 0.16), (-0.012, 0.12)):
        start = trunk.at(0.22 + side * 3, y, 0.018, True)[0]
        rings = [limb_ring(start + np.array((side * t, -long * t, -0.004 * math.sin(3 * t))), (side, -long, 0.0), r) for t, r in ((0.0, 0.011), (0.12, 0.0062), (0.5, 0.0060), (0.92, 0.0065), (1.0, 0.0085))]
        body.hangs = lambda p: 0.6
        body.loft(rings, 7, "laundry", lambda p: {"pelvis": 1.0}, color)
        body.hangs = None


def braces(body, trunk, color=(0.36, 0.27, 0.20)):
    """Two straps over a pullover."""
    for side in (1, -1):
        for start, end in ((0.42, 0.36), (math.pi - 0.42, math.pi - 0.30)):
            levels = np.linspace(0.90, 1.425, 24)
            middle = np.interp(levels, [0.90, 1.425], [start, end]) * side
            half = 0.017 / 0.16
            points = np.concatenate([trunk.at(middle + shift, levels, gap, True) for shift, gap in ((-half, 0.003), (-half * 0.9, 0.0100), (half * 0.9, 0.0100), (half, 0.003))])
            faces = grid_faces(4, 24)
            normal = np.cross(points[faces[24][1]] - points[faces[24][0]], points[faces[24][3]] - points[faces[24][0]])
            if normal @ (points[faces[24][0]] * np.array((1, 0, 1))) < 0:
                faces = [f[::-1] for f in faces]
            body.add(points, faces, "wood_dark", trunk_weight, color)


# --- Twelve residents --------------------------------------------------------------------------

def stout_woman(body):
    """Fifty, stout, in a long dress and an apron, a woollen shawl over the shoulders and a scarf under the chin."""
    body.head_pose = head_moved()
    dress = Trunk(SKIRT, seed=15, pleats=12, pleat_depth=0.020, waist=1.035, creases=1.2)
    lower_trunk(body, dress, hem_shade(0.26, 0.60, 0.45))
    add_apron(body, dress, hem=0.40, bib=1.24, color=(0.70, 0.66, 0.58))
    add_patch(body, dress, 1.7, 0.60, color=(0.60, 0.62, 0.74), wide=0.34)
    legs(body, 0.28, 0.48, boot_top=0.26, boots=0.95)
    add_sleeves(body, 0.98, shoulders=0.88, hidden=0.74, seed=15, cuff=0.045, cuff_color=(0.80, 0.80, 0.80), short=0.03)
    add_hands(body, size=0.95, old=0.2)
    face = Face(jaw=0.98, chin=0.88, brow=0.64, nose=0.98, nose_wide=1.10, lips=0.95, wrinkles=0.42, bags=0.5, plump=0.85, hooded=0.35, neck=1.0, cheekbones=1.04, eyes=0.95)
    add_head(body, face, brows=(0.075, 0.055, 0.040), bushy=0.25, ears=False)
    scarf(body, face, (0.40, 0.13, 0.10), seed=12, border=(0.52, 0.42, 0.28))
    mantle(body, larger(SHAWL, 1.03), "wool", (0.40, 0.36, 0.31), folds=9, back=0.15, depth=0.024, sides=0.03, border=(0.26, 0.22, 0.19), crossed=True, seed=15)


def tall_porter(body):
    """Thirty-five, tall, in a short canvas jacket, with a flat cap and a scarf. He has not shaved for days."""
    body.head_pose = head_moved()
    jacket = Trunk(WIDE_JACKET, seed=17, waist=1.00, open_front=1.0, creases=1.3).scaled(0.95, 0.97)
    add_trunk(body, jacket, hem_shade(0.70, 0.90, 0.75))
    add_coat_front(body, jacket, low=0.735, high=1.40, buttons=4)
    add_pocket(body, jacket, 0.80, 0.93, wide=0.55)
    add_pocket(body, jacket, -0.80, 0.93, wide=0.55)
    add_patch(body, jacket, 2.45, 1.10, color=(0.62, 0.66, 0.76), wide=0.36, tall=0.11)
    legs(body, 0.72, 0.86, 1.0, inside=0.7, boot_top=0.32, color=(0.48, 0.47, 0.50))
    add_sleeves(body, 1.02, seed=17, cuff=0.050, short=0.02, creases=1.3)
    add_hands(body, size=1.03)
    face = Face(jaw=1.04, brow=1.10, hump=0.7, nose=1.12, chin=1.05, gaunt=0.45, long=0.004, bags=0.35, wrinkles=0.22, ears=1.10, lips=0.85, eyes=0.95)
    add_head(body, face, brows=(0.040, 0.026, 0.018), bushy=0.6, stubble=0.95)
    add_hair(body, face, BROWN, below=1.645, thick=0.010)
    add_flat_cap(body, color=0.60)
    add_shirt(body, (0.62, 0.58, 0.52))
    add_neck_scarf(body, jacket, (0.34, 0.33, 0.24), size=0.98, up=0.010, slot="wool")
    add_coat_collar(body, jacket, (0.86, 0.86, 0.86), lapels=0.10, tall=0.042)


def old_man(body):
    """Seventy-five, thin, in a greatcoat that has become too wide, with a knitted hat and a white beard."""
    body.head_pose = head_moved(0.022, 0.012, 4)
    coat = Trunk(GREATCOAT[1:], seed=23, pleats=7, pleat_depth=0.019, waist=1.06, open_front=1.0, creases=1.3)
    add_trunk(body, coat, hem_shade(0.42, 0.72))
    add_coat_front(body, coat, low=0.46, high=1.40)
    add_belt(body, coat, 1.06)
    add_pocket(body, coat, 0.95, 0.96)
    add_pocket(body, coat, -0.95, 0.96)
    add_patch(body, coat, 0.70, 0.72, color=(1.0, 0.80, 0.58))
    add_patch(body, coat, -2.50, 1.24, color=(0.62, 0.66, 0.74), lean=-0.04)
    legs(body, 0.43, 0.62, 0.90, boot_top=0.32)
    add_sleeves(body, 1.0, seed=23, cuff=0.055, creases=1.3)
    add_hands(body, old=0.55, size=0.98)
    face = Face(wrinkles=0.95, gaunt=0.75, bags=0.65, hooded=0.65, nose=1.20, nose_wide=1.12, nose_drop=0.003, ears=1.20, brow=1.05, lips=0.65, corners=0.0015, jaw=0.95, eyes=0.90)
    add_head(body, face, brows=(0.26, 0.25, 0.23), bushy=0.9, stubble=0.3)
    add_hair(body, face, WHITE, line=RECEDED, below=1.645)
    add_beard(body, face, WHITE, length=0.045, thick=0.014)
    add_moustache(body, face, WHITE, size=1.15, droop=0.012)
    add_knit_hat(body, (0.27, 0.23, 0.20), slot="wool")
    add_shirt(body, (0.62, 0.57, 0.48))
    add_coat_collar(body, coat, (0.90, 0.90, 0.90), lapels=0.12)


def young_worker(body):
    """Twenty-five, a woman in trousers and a quilted jacket, with fair hair in a knot under a scarf tied at the nape."""
    body.head_pose = head_moved(size=1.03)
    jacket = Trunk(WIDE_JACKET, seed=27, waist=1.02, open_front=1.0).scaled(0.90, 0.92)
    add_trunk(body, jacket, hem_shade(0.70, 0.90, 0.75), slot="quilt")
    add_coat_front(body, jacket, low=0.735, high=1.40, buttons=5, slot="quilt")
    add_belt(body, jacket, 1.02, wide=0.036)
    add_patch(body, jacket, -0.55, 1.20, color=(1.0, 0.72, 0.50), wide=0.30)
    legs(body, 0.72, 0.86, 0.94, inside=0.7, boot_top=0.34, boots=0.92, color=(0.52, 0.50, 0.46))
    add_sleeves(body, 0.96, slim=0.92, seed=27, slot="quilt", cuff=0.0, short=0.01)
    add_hands(body, size=0.90)
    face = Face(jaw=0.92, chin=0.86, brow=0.62, nose=0.86, nose_wide=0.90, lips=1.2, eyes=1.05, neck=0.86, plump=0.25, cheekbones=1.08)
    add_head(body, face, brows=(0.075, 0.048, 0.026), bushy=0.1, ears=False)
    add_headscarf(body, face, (0.36, 0.40, 0.46), tied="nape", seed=9)
    add_hair(body, face, FAIR, below=1.632, thick=0.010, line=[(0, 1.660), (20, 1.656), (36, 1.642), (52, 1.622), (64, 1.600), (72, 1.566), (79, 1.572), (88, 1.606), (104, 1.600), (116, 1.545), (135, 1.508), (180, 1.500)])
    add_bun(body, FAIR)
    ears(body, face)
    add_neck_scarf(body, jacket, (0.50, 0.44, 0.33), size=0.88, thick=0.019, slot="wool", end=0.14)


def oilcloth_woman(body):
    """Forty, thin, in a long coat of oilcloth and a rain hat, dark hair with grey in it."""
    body.head_pose = head_moved(size=1.04)
    coat = Trunk([row for row in OILSKIN if row[0] >= 0.42], seed=31, pleats=6, pleat_depth=0.020, waist=1.03, creases=1.2, open_front=1.0).scaled(0.90, 0.90)
    add_trunk(body, coat, hem_shade(0.40, 0.75, 0.5), slot="oilcloth")
    add_coat_front(body, coat, low=0.46, high=1.40, buttons=6, slot="oilcloth", button_color=(1.4, 1.2, 0.9))
    add_pocket(body, coat, 0.90, 0.92, wide=0.46, slot="oilcloth")
    add_pocket(body, coat, -0.90, 0.92, wide=0.46, slot="oilcloth")
    rope(body, coat, 1.03)
    legs(body, 0.42, 0.60, 0.92, boot_top=0.36, boots=0.93)
    add_sleeves(body, 0.95, seed=31, cuff=0.050, slot="oilcloth")
    add_hands(body, size=0.92, old=0.35)
    face = Face(jaw=0.94, chin=0.95, brow=0.80, nose=1.08, nose_wide=0.90, hump=0.4, lips=0.85, wrinkles=0.38, bags=0.45, gaunt=0.55, neck=0.86, cheekbones=1.10, long=0.004)
    add_head(body, face, brows=(0.032, 0.024, 0.020), bushy=0.3, ears=False)
    add_hair(body, face, (0.052, 0.042, 0.035), thick=0.010, strands=34, below=1.655)
    add_bun(body, (0.052, 0.042, 0.035))
    ears(body, face)
    rain_hat(body, (0.86, 0.84, 0.80))
    add_coat_collar(body, coat, (0.92, 0.92, 0.92), lapels=0.10, slot="oilcloth")
    add_shirt(body, (0.50, 0.46, 0.40), tall=0.026)


def heavy_man(body):
    """Fifty, broad and heavy, in a thick pullover with braces, with a knitted hat and a full brown beard."""
    body.head_pose = head_moved()
    pullover = Trunk(PULLOVER, seed=35, waist=1.0, creases=1.1, belly=0.020)
    add_trunk(body, pullover, hem_shade(0.80, 0.92, 0.85), slot="wool", color=(0.34, 0.33, 0.34))
    braces(body, pullover)
    add_patch(body, pullover, 1.35, 1.10, color=(0.36, 0.22, 0.15), slot="wool", wide=0.30)
    legs(body, 0.83, 0.95, 1.10, inside=0.72, boot_top=0.34, boots=1.05)
    add_sleeves(body, 1.06, seed=35, slot="wool", color=(0.34, 0.33, 0.34), cuff=0.055, cuff_color=(0.30, 0.29, 0.30), short=0.03)
    add_hands(body, size=1.10, old=0.3)
    face = Face(jaw=1.14, chin=1.08, plump=0.45, brow=1.22, nose=1.10, nose_wide=1.25, wrinkles=0.50, bags=0.5, hooded=0.4, neck=1.15, cheekbones=1.06, eyes=0.92)
    add_head(body, face, brows=(0.050, 0.034, 0.024), bushy=1.0, stubble=0.7)
    add_hair(body, face, (0.060, 0.038, 0.024), below=1.645, thick=0.010)
    add_beard(body, face, (0.066, 0.040, 0.024), length=0.028, thick=0.015, wide=1.1)
    add_moustache(body, face, (0.066, 0.040, 0.024), size=1.25)
    add_knit_hat(body, (0.36, 0.17, 0.10), slot="wool")
    add_neck_scarf(body, pullover, (0.34, 0.33, 0.34), slot="wool", size=0.94, thick=0.017, end=0.0001)


def oilcloth_man(body):
    """Sixty, in a short coat of oilcloth, a winter cap and a grey moustache."""
    body.head_pose = head_moved()
    coat = Trunk(SHORT_COAT, seed=39, pleats=5, pleat_depth=0.014, waist=1.05, creases=1.2, open_front=1.0)
    add_trunk(body, coat, hem_shade(0.55, 0.80, 0.6), slot="oilcloth")
    add_coat_front(body, coat, low=0.60, high=1.40, buttons=5, slot="oilcloth", button_color=(1.4, 1.2, 0.9))
    add_belt(body, coat, 1.05, wide=0.048)
    add_pocket(body, coat, 0.90, 0.93, slot="oilcloth")
    add_pocket(body, coat, -0.90, 0.93, slot="oilcloth")
    legs(body, 0.56, 0.74, 1.02, boot_top=0.35, color=(0.45, 0.42, 0.40))
    add_sleeves(body, 1.06, seed=39, cuff=0.055, slot="oilcloth")
    add_hands(body, size=1.04, old=0.6)
    face = Face(wrinkles=0.72, gaunt=0.30, bags=0.7, hooded=0.55, nose=1.18, nose_wide=1.22, ears=1.12, brow=1.15, lips=0.75, corners=0.0012, jaw=1.05, plump=0.25, eyes=0.90)
    add_head(body, face, brows=(0.15, 0.14, 0.125), bushy=1.0, stubble=0.7)
    add_hair(body, face, IRON_GREY, line=RECEDED, below=1.645)
    add_moustache(body, face, GREY, droop=0.018, size=1.45, wide=1.15)
    flap_cap(body)
    add_neck_scarf(body, coat, (0.24, 0.27, 0.31), up=0.010, slot="wool")
    add_coat_collar(body, coat, (0.92, 0.92, 0.92), lapels=0.08, slot="oilcloth")


def young_man(body):
    """Twenty, slim, with red hair under a flat cap that is too large, a waistcoat over a linen shirt."""
    body.head_pose = head_moved(size=1.04)
    shirt = Trunk(PULLOVER, seed=43, waist=1.0, creases=0.8).scaled(0.86, 0.84)
    lower_trunk(body, shirt, slot="laundry", color=(0.60, 0.56, 0.47))
    vest = Trunk([(0.850, 0.178, 0.148, 0.156)] + PULLOVER[2:], seed=44, waist=1.0, creases=0.9, open_front=1.0).scaled(0.93, 0.95)
    add_trunk(body, vest, slot="coat", top=1.415)
    add_coat_front(body, vest, low=0.87, high=1.36, buttons=5)
    add_patch(body, vest, 0.60, 1.18, color=(0.80, 0.80, 0.90), wide=0.26)
    legs(body, 0.83, 0.95, 0.94, inside=0.72, boot_top=0.26, color=(0.55, 0.50, 0.44), wraps=True)
    add_sleeves(body, 0.90, seed=43, slot="laundry", color=(0.60, 0.56, 0.47), cuff=0.060, cuff_color=(0.54, 0.50, 0.42), short=0.10, creases=1.5)
    forearms(body)
    add_hands(body, size=1.0)
    face = Face(jaw=0.98, brow=0.92, nose=1.02, nose_wide=0.92, chin=0.98, gaunt=0.25, lips=1.05, ears=1.15, neck=0.92, eyes=1.05, long=0.003)
    add_head(body, face, brows=(0.095, 0.045, 0.022), bushy=0.3, stubble=0.25)
    add_flat_cap(body, size=1.04, color=0.72)
    add_hair(body, face, RED_BROWN, thick=0.012, strands=20, seed=8, below=1.648,
             line=[(0, 1.646), (18, 1.640), (36, 1.640), (52, 1.622), (64, 1.606), (72, 1.578), (79, 1.578), (86, 1.606), (104, 1.600), (116, 1.535), (135, 1.500), (180, 1.490)])
    add_neck_scarf(body, vest, (0.44, 0.13, 0.09), size=0.90, thick=0.016, end=0.10)


def thin_old_woman(body):
    """Seventy, thin, in a long coat over a skirt, a dark scarf and a grey shawl crossed on the breast."""
    body.head_pose = head_moved(0.030, 0.022, 6)
    dress = Trunk(SKIRT, seed=47, pleats=11, pleat_depth=0.019, waist=1.035)
    lower_trunk(body, dress, hem_shade(0.26, 0.60, 0.42), color=(0.80, 0.80, 0.86))
    add_apron(body, dress, hem=0.38, bib=1.20, color=(0.34, 0.33, 0.36), spread=0.95)
    legs(body, 0.28, 0.48, boot_top=0.25, boots=0.90)
    add_sleeves(body, 0.88, shoulders=0.82, hidden=0.74, seed=47, cuff=0.030, short=0.02)
    add_hands(body, size=0.88, old=0.55)
    face = Face(jaw=0.90, chin=1.05, chin_ahead=0.003, gaunt=0.70, wrinkles=0.90, bags=0.6, hooded=0.7, nose=1.05, nose_drop=0.002, nose_wide=0.95, lips=0.55, corners=0.0012, eyes=0.90, neck=0.84, brow=0.72)
    add_head(body, face, brows=(0.20, 0.19, 0.175), bushy=0.15, ears=False)
    add_hair(body, face, GREY, line=[(0, 1.648), (30, 1.642), (50, 1.632), (70, 1.70), (180, 1.75)], thick=0.005, below=1.672)
    scarf(body, face, (0.15, 0.16, 0.20), seed=16, border=(0.30, 0.28, 0.24), up=1.662)
    mantle(body, BIG_SHAWL, "wool", (0.31, 0.32, 0.33), folds=10, depth=0.028, back=0.16, front=0.02, sides=0.04, border=(0.22, 0.22, 0.24), crossed=True, seed=47)


def hooded_woman(body):
    """Thirty, in a hooded cloak of heavy wool to the knee, with a dark plait."""
    body.head_pose = head_moved(size=1.04)
    wide = Trunk([row for row in CLOAK if row[0] >= 0.52], seed=51, pleats=8, pleat_depth=0.024, waist=1.22, creases=0.9, open_front=1.0)
    add_trunk(body, wide, hem_shade(0.50, 0.80))
    add_coat_front(body, wide, low=0.55, high=1.40, buttons=3)
    add_patch(body, wide, 0.9, 0.78, color=(1.0, 0.86, 0.66), wide=0.36)
    add_patch(body, wide, -2.2, 0.80, color=(0.66, 0.70, 0.84), wide=0.40, tall=0.12)
    legs(body, 0.52, 0.66, 0.92, boot_top=0.34, boots=0.92, wraps=True)
    add_sleeves(body, 1.02, slim=0.88, seed=51, cuff=0.070, cuff_color=(0.72, 0.70, 0.68))
    add_hands(body, size=0.90)
    face = Face(jaw=0.94, chin=0.92, brow=0.66, nose=0.94, nose_wide=0.92, lips=1.1, eyes=1.0, neck=0.86, plump=0.35, cheekbones=1.0, wrinkles=0.12, bags=0.2)
    add_head(body, face, brows=(0.022, 0.015, 0.011), bushy=0.2, ears=False)
    add_hood(body, face, (0.90, 0.90, 0.90))
    add_hair(body, face, BLACK, below=1.66, thick=0.007)
    add_plait(body, wide, BLACK)


def bearded_man(body):
    """Forty, in a long canvas coat tied with a rope, bald in front, with a short black beard."""
    body.head_pose = head_moved()
    coat = Trunk(GREATCOAT[1:], seed=55, pleats=6, pleat_depth=0.017, waist=1.05, open_front=1.0, creases=1.3).scaled(1.0, 0.98)
    add_trunk(body, coat, hem_shade(0.42, 0.72))
    add_coat_front(body, coat, low=0.46, high=1.40, buttons=4)
    rope(body, coat, 1.05)
    add_pocket(body, coat, 0.95, 0.95, wide=0.50)
    add_patch(body, coat, -0.72, 0.66, color=(0.66, 0.58, 0.46), wide=0.40, tall=0.13)
    legs(body, 0.43, 0.62, 1.0, boot_top=0.30, wraps=True)
    add_sleeves(body, 1.06, seed=55, cuff=0.070, cuff_color=(0.66, 0.60, 0.52), creases=1.3)
    add_hands(body, size=1.04)
    face = Face(jaw=1.05, chin=1.05, brow=1.18, nose=1.10, nose_wide=1.08, hump=0.3, gaunt=0.35, wrinkles=0.35, bags=0.45, hooded=0.25, ears=1.08, eyes=0.96)
    add_head(body, face, brows=(0.022, 0.017, 0.014), bushy=0.9, stubble=0.8, bare=1.76)
    add_hair(body, face, BLACK, line=[(0, 1.730), (22, 1.722), (38, 1.694), (52, 1.650), (64, 1.616), (72, 1.576), (79, 1.576), (86, 1.610), (104, 1.604), (116, 1.545), (135, 1.505), (180, 1.497)], thick=0.007)
    add_beard(body, face, BLACK, length=0.014, thick=0.010)
    add_moustache(body, face, BLACK, size=0.95)
    add_shirt(body, (0.55, 0.50, 0.42))
    add_coat_collar(body, coat, (0.84, 0.82, 0.78), lapels=0.13)


def quilted_woman(body):
    """Fifty-five, short, in a quilted jacket over a skirt, with a woollen shawl over the head."""
    body.head_pose = head_moved()
    skirt = Trunk(SHORT_SKIRT, seed=59, pleats=10, pleat_depth=0.021, waist=1.03)
    add_trunk(body, skirt, hem_shade(0.38, 0.66, 0.5), color=(0.74, 0.66, 0.62), top=1.10)
    jacket = Trunk([(0.800, 0.214, 0.180, 0.194)] + JACKET[2:], seed=60, waist=1.0, open_front=1.0)
    add_trunk(body, jacket, hem_shade(0.76, 0.92, 0.75), slot="quilt")
    add_coat_front(body, jacket, low=0.82, high=1.40, buttons=4, slot="quilt")
    add_pocket(body, jacket, 0.80, 0.98, wide=0.44, slot="quilt")
    add_patch(body, jacket, -0.70, 1.02, color=(1.0, 0.70, 0.48), wide=0.36)
    legs(body, 0.4, 0.62, 1.0, boot_top=0.32, boots=0.95)
    add_sleeves(body, 1.06, seed=59, slot="quilt", short=0.01)
    add_hands(body, size=0.93, old=0.5)
    face = Face(jaw=1.0, chin=0.95, brow=0.80, nose=1.06, nose_wide=1.16, lips=0.80, wrinkles=0.58, bags=0.65, plump=0.55, hooded=0.5, cheekbones=1.06, eyes=0.92, corners=0.0008)
    add_head(body, face, brows=(0.090, 0.075, 0.062), bushy=0.35, ears=False)
    scarf(body, face, (0.44, 0.40, 0.34), slot="wool", folds=0.010, seed=21, up=1.655, heavy=0.003)
    mantle(body, larger(SHAWL[1:], 1.07), "wool", (0.44, 0.40, 0.34), folds=8, back=0.10, depth=0.020, sides=0.02, border=(0.30, 0.26, 0.21), crossed=True, seed=59)


# --- Three children and an old woman -------------------------------------------------------------

CHILD_HAIR = [(0, 1.640), (16, 1.632), (34, 1.636), (52, 1.622), (64, 1.606), (72, 1.578), (79, 1.578), (86, 1.606), (104, 1.600), (116, 1.535), (135, 1.500), (180, 1.490)]


def small_girl(body):
    """Six: a coat that was made for somebody bigger, tied with a rope, and a big shawl over head and breast."""
    body.head_pose = head_moved(size=1.06)
    body.child = 1.0
    coat = Trunk(SHORT_COAT, seed=63, pleats=6, pleat_depth=0.022, waist=1.03, creases=1.4, open_front=1.0).scaled(1.12, 1.10)
    add_trunk(body, coat, hem_shade(0.54, 0.80, 0.6))
    add_coat_front(body, coat, low=0.60, high=1.38, buttons=4, button_color=(1.4, 1.2, 0.9))
    add_patch(body, coat, 0.75, 0.80, color=(1.0, 0.52, 0.40), wide=0.44, tall=0.13)
    add_patch(body, coat, -2.4, 0.86, color=(0.60, 0.72, 0.90), wide=0.42, tall=0.12)
    rope(body, coat, 1.04)
    legs(body, 0.56, 0.74, 1.05, boot_top=0.36, boots=1.12, color=(0.60, 0.55, 0.50))
    add_sleeves(body, 1.12, seed=63, cuff=0.110, cuff_color=(0.92, 0.80, 0.62), creases=1.4)
    add_hands(body, size=1.0)
    face = Face(child=1.0, jaw=0.90, chin=0.78, brow=0.30, nose=0.74, nose_wide=0.92, eyes=1.22, neck=0.80, plump=0.60, cheekbones=0.90, lips=1.15, mouth=0.90)
    add_head(body, face, brows=(0.190, 0.125, 0.075), bushy=0.0, ears=False)
    scarf(body, face, (0.46, 0.20, 0.13), slot="wool", folds=0.009, seed=13, up=1.668, heavy=0.003)
    mantle(body, larger(SHAWL[1:], 1.17), "wool", (0.46, 0.20, 0.13), folds=7, back=0.12, depth=0.022, border=(0.34, 0.15, 0.10), crossed=True, seed=63)


def boy(body):
    """Nine: a jacket with rolled sleeves, a winter cap that is too large, a scarf, and patches on both knees."""
    body.head_pose = head_moved(size=1.05)
    body.child = 0.8
    jacket = Trunk([(0.700, 0.216, 0.190, 0.194)] + WIDE_JACKET[1:], seed=67, waist=0.98, creases=1.4, open_front=1.0).scaled(1.04, 1.04)
    add_trunk(body, jacket, hem_shade(0.68, 0.88, 0.75), slot="quilt")
    add_coat_front(body, jacket, low=0.735, high=1.38, buttons=4, slot="quilt")
    add_pocket(body, jacket, 0.85, 0.93, wide=0.60, slot="quilt")
    add_pocket(body, jacket, -0.85, 0.93, wide=0.60, slot="quilt")
    add_patch(body, jacket, 2.5, 1.14, color=(1.0, 0.60, 0.40), wide=0.34, tall=0.10)
    legs(body, 0.70, 0.86, 1.0, inside=0.7, boot_top=0.30, boots=1.14, color=(0.66, 0.58, 0.50))
    add_sleeves(body, 1.04, seed=67, slot="quilt", cuff=0.095, cuff_color=(0.95, 0.86, 0.72), creases=1.3)
    add_hands(body, size=1.0)
    face = Face(child=0.9, jaw=0.94, chin=0.85, brow=0.45, nose=0.82, nose_wide=0.98, eyes=1.14, neck=0.80, ears=1.15, plump=0.25, cheekbones=0.95, lips=1.0)
    add_head(body, face, brows=(0.050, 0.032, 0.020), bushy=0.1)
    add_hair(body, face, MOUSY, line=CHILD_HAIR, thick=0.012, below=1.650, strands=20, seed=6)
    flap_cap(body, color=(0.62, 0.52, 0.42), fur=(0.44, 0.38, 0.30))
    add_neck_scarf(body, jacket, (0.26, 0.33, 0.24), size=0.92, thick=0.022, end=0.19, slot="wool")


def big_girl(body):
    """Twelve: a long pullover over a skirt, a knitted hat, two plaits and a grey shawl round the neck."""
    body.head_pose = head_moved(size=1.04)
    body.child = 0.5
    skirt = Trunk(SHORT_SKIRT, seed=71, pleats=9, pleat_depth=0.022, waist=1.03)
    add_trunk(body, skirt, hem_shade(0.38, 0.66, 0.55), top=0.95)
    pullover = Trunk([(0.760, 0.226, 0.190, 0.204), (0.840, 0.214, 0.178, 0.192), (0.930, 0.194, 0.160, 0.172), (1.010, 0.172, 0.140, 0.140)] + PULLOVER[3:], seed=72, waist=0.99, creases=1.1).scaled(1.04, 1.04)
    add_trunk(body, pullover, slot="wool", color=(0.46, 0.38, 0.24))
    add_patch(body, pullover, 0.75, 1.06, color=(0.24, 0.27, 0.36), slot="wool", wide=0.34, tall=0.11)
    add_belt(body, pullover, 1.00, wide=0.034)
    legs(body, 0.4, 0.62, 0.95, boot_top=0.34, boots=1.06, wraps=True)
    add_sleeves(body, 0.98, seed=71, slot="wool", color=(0.46, 0.38, 0.24), cuff=0.080, cuff_color=(0.40, 0.33, 0.21), creases=1.3)
    add_hands(body, size=0.98)
    face = Face(child=0.65, jaw=0.90, chin=0.84, brow=0.45, nose=0.86, nose_wide=0.90, eyes=1.12, neck=0.80, plump=0.20, cheekbones=1.0, lips=1.12)
    add_head(body, face, brows=(0.045, 0.026, 0.016), bushy=0.0, ears=False)
    add_hair(body, face, BROWN, line=[(0, 1.652), (18, 1.646), (34, 1.640), (52, 1.622), (66, 1.600), (74, 1.572), (84, 1.572), (104, 1.560), (116, 1.525), (135, 1.505), (180, 1.500)], thick=0.011, below=1.655, strands=30)
    add_plait(body, pullover, BROWN)
    add_knit_hat(body, (0.40, 0.15, 0.12), slot="wool")
    add_neck_scarf(body, pullover, (0.38, 0.38, 0.38), size=0.94, thick=0.022, slot="wool", end=0.12)


def old_woman(body):
    """Eighty, bent and small, in many layers: a pale headscarf with a border, a blue-grey shawl to the hips, and an apron."""
    body.head_pose = head_moved(0.048, 0.038, 8)
    dress = Trunk(SKIRT, seed=75, pleats=12, pleat_depth=0.020, waist=1.035).scaled(1.04, 1.08)
    lower_trunk(body, dress, hem_shade(0.26, 0.62, 0.42), color=(0.92, 0.88, 0.86))
    add_apron(body, dress, hem=0.38, bib=1.20, color=(0.56, 0.50, 0.42), spread=0.98)
    add_patch(body, dress, 1.5, 0.58, color=(0.66, 0.50, 0.44), wide=0.36)
    legs(body, 0.28, 0.48, boot_top=0.25, boots=0.92)
    add_sleeves(body, 0.94, shoulders=0.80, hidden=0.74, seed=75, cuff=0.034, short=0.02)
    add_hands(body, size=0.90, old=0.55)
    face = Face(jaw=0.90, chin=0.90, chin_ahead=0.002, gaunt=0.30, wrinkles=1.0, bags=0.70, hooded=0.65, nose=0.98, nose_drop=0.002, nose_wide=1.02, lips=0.66, corners=-0.0004, eyes=0.95, neck=0.86, brow=0.60, plump=0.40, cheekbones=1.10)
    add_head(body, face, brows=(0.30, 0.29, 0.27), bushy=0.25, ears=False)
    add_hair(body, face, WHITE, line=[(0, 1.646), (30, 1.640), (50, 1.630), (70, 1.70), (180, 1.75)], thick=0.005, below=1.672)
    scarf(body, face, (0.62, 0.58, 0.48), seed=26, border=(0.26, 0.10, 0.10), up=1.660)
    mantle(body, BIG_SHAWL, "wool", (0.24, 0.29, 0.36), folds=11, depth=0.032, back=0.20, front=0.04, sides=0.05, border=(0.42, 0.38, 0.32), crossed=True, seed=75)


CHILD_6 = Measures(legs=0.585, trunk=0.70, girth=0.74, depth=0.86, shoulders=0.66, arms=0.63, arm_girth=0.72, leg_girth=0.72, hips=0.72, foot=0.70, hand=0.72,
                   head=0.90, neck=0.6)
CHILD_9 = Measures(legs=0.736, trunk=0.78, girth=0.78, depth=0.84, shoulders=0.72, arms=0.75, arm_girth=0.74, leg_girth=0.76, hips=0.76, foot=0.80, hand=0.80,
                   head=0.93, neck=0.75)
CHILD_12 = Measures(legs=0.86, trunk=0.86, girth=0.84, depth=0.85, shoulders=0.80, arms=0.87, arm_girth=0.78, leg_girth=0.80, hips=0.84, foot=0.92, hand=0.90,
                    head=0.96, neck=0.9)
WHO = {
    "resident_1": (stout_woman, Measures(legs=0.95, trunk=0.97, girth=1.14, depth=1.08, shoulders=1.04, arms=0.95, arm_girth=1.12, hips=1.08)),
    "resident_2": (tall_porter, Measures(legs=1.07, trunk=1.05, girth=1.0, arms=1.06)),
    "resident_3": (old_man, Measures(legs=0.97, trunk=0.95, girth=0.96, shoulders=0.95, arms=0.98, arm_girth=0.92, leg_girth=0.92)),
    "resident_4": (young_worker, Measures(legs=0.97, trunk=0.96, girth=0.94, shoulders=0.90, arms=0.95, arm_girth=0.90, head=0.96)),
    "resident_5": (oilcloth_woman, Measures(legs=0.99, trunk=0.98, girth=0.94, shoulders=0.90, arms=0.97, arm_girth=0.90, head=0.97)),
    "resident_6": (heavy_man, Measures(legs=1.02, trunk=1.04, girth=1.17, depth=1.12, shoulders=1.12, arms=1.04, arm_girth=1.20, leg_girth=1.08, head=1.03)),
    "resident_7": (oilcloth_man, Measures(legs=0.99, trunk=1.0, girth=1.06, depth=1.06, shoulders=1.03, arm_girth=1.05)),
    "resident_8": (young_man, Measures(legs=1.03, trunk=1.0, girth=0.95, shoulders=0.96, arms=1.02, arm_girth=0.95, leg_girth=0.95)),
    "resident_9": (thin_old_woman, Measures(legs=0.91, trunk=0.90, girth=0.90, shoulders=0.86, arms=0.92, arm_girth=0.88, head=0.95)),
    "resident_10": (hooded_woman, Measures(legs=0.98, trunk=0.97, girth=0.94, shoulders=0.90, arms=0.96, arm_girth=0.92, head=0.96)),
    "resident_11": (bearded_man, Measures(legs=1.0, trunk=1.02, girth=1.02, shoulders=1.02, arms=1.01)),
    "resident_12": (quilted_woman, Measures(legs=0.90, trunk=0.94, girth=1.06, depth=1.06, shoulders=0.98, arms=0.92, arm_girth=1.05, head=0.98)),
    "child_1": (small_girl, CHILD_6), "child_2": (boy, CHILD_9), "child_3": (big_girl, CHILD_12),
    "old_woman": (old_woman, Measures(legs=0.88, trunk=0.89, girth=0.95, shoulders=0.88, arms=0.91, arm_girth=0.92, head=0.95)),
}


def _dressed(name, dress, measures):
    def build():
        # Children and the old woman come nearest to the camera.
        body = FilmBody(measures, finer=1.42 if name.startswith("resident") else 1.6)
        dress(body)
        body.express()
        return body
    return build


PEOPLE = {name: _dressed(name, *of) for name, of in WHO.items()}
