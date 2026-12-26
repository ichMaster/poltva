"""Who the figures are: four builds of residents and the named characters. Each function dresses
one body at one of three levels of detail. A build of the residents has parts that only some of its
people wear, see Body.option."""

import math

import numpy as np
from mathutils import Matrix, Vector

from figures.body import ALWAYS
from figures.clothes import (Trunk, add_apron, add_belt, add_coat_collar, add_coat_front, add_legs, add_mantle, add_neck_scarf,
                             add_patch,
                             add_pocket, add_shirt, add_sleeves, add_trunk, hem_shade)
from figures.face import Face
from figures.hair import RECEDED, add_beard, add_bun, add_hair, add_moustache, add_plait
from figures.hands import BENT, HOLDS, add_hand
from figures.hats import add_flap_cap, add_flat_cap, add_headscarf, add_hood, add_knit_hat, add_mason_cap, add_rain_hat
from figures.head import add_ear, add_head
from figures.skeleton import NECK, SIDES
from figures.things import add_basket, add_food, add_hammer, add_lantern, add_leather_apron, add_ledger, add_map_in_hand, add_maps, add_sticking_maps

# Colours of hair as light comes back from it.
GREY, WHITE, IRON_GREY = (0.235, 0.225, 0.205), (0.36, 0.35, 0.32), (0.105, 0.096, 0.085)
MOUSY = (0.082, 0.066, 0.048)
BROWN, BLACK, FAIR = (0.050, 0.030, 0.018), (0.020, 0.015, 0.012), (0.135, 0.084, 0.042)
# The alpha of cloth that has the second colour of a person, see shaders/figure.gdshader.
DYED = 0.96
# The head of head.py is a little small for these bodies in their thick clothes.
HEAD_SIZE = 1.06

# Clothes on the trunk from the hem to the neck: height, half width, front, back.
SHOULDERS = [(1.352, 0.182, 0.130, 0.144), (1.396, 0.164, 0.114, 0.130), (1.432, 0.122, 0.090, 0.106), (1.470, 0.064, 0.058, 0.070)]
GREATCOAT = [(0.330, 0.238, 0.212, 0.218), (0.430, 0.230, 0.202, 0.208), (0.515, 0.222, 0.192, 0.200), (0.600, 0.214, 0.184, 0.192),
             (0.760, 0.200, 0.168, 0.178), (0.900, 0.188, 0.152, 0.164), (1.000, 0.172, 0.138, 0.144),
             (1.070, 0.164, 0.132, 0.134), (1.170, 0.174, 0.140, 0.142), (1.270, 0.186, 0.144, 0.152)] + SHOULDERS
DRESS = [(0.130, 0.262, 0.240, 0.252), (0.280, 0.250, 0.224, 0.238), (0.420, 0.238, 0.209, 0.223), (0.520, 0.228, 0.197, 0.211),
         (0.640, 0.214, 0.182, 0.196), (0.800, 0.196, 0.160, 0.176), (0.920, 0.178, 0.142, 0.158),
         (1.040, 0.146, 0.118, 0.120), (1.150, 0.156, 0.134, 0.126), (1.260, 0.166, 0.148, 0.136),
         (1.345, 0.168, 0.126, 0.134), (1.392, 0.150, 0.106, 0.120), (1.430, 0.112, 0.082, 0.098), (1.470, 0.060, 0.054, 0.066)]
JACKET = [(0.720, 0.196, 0.160, 0.170), (0.800, 0.196, 0.160, 0.170), (0.900, 0.192, 0.156, 0.166),
          (1.000, 0.182, 0.150, 0.150), (1.080, 0.180, 0.150, 0.146), (1.180, 0.190, 0.154, 0.152),
          (1.270, 0.198, 0.154, 0.160), (1.352, 0.192, 0.138, 0.152), (1.396, 0.172, 0.120, 0.136),
          (1.434, 0.126, 0.092, 0.108), (1.470, 0.064, 0.058, 0.070)]
OILSKIN = [(0.150, 0.288, 0.268, 0.280), (0.300, 0.270, 0.246, 0.258), (0.420, 0.254, 0.228, 0.238),
           (0.520, 0.242, 0.212, 0.224), (0.700, 0.220, 0.188, 0.198), (0.860, 0.200, 0.166, 0.176),
           (1.000, 0.182, 0.148, 0.156), (1.150, 0.180, 0.142, 0.148), (1.270, 0.184, 0.142, 0.152)] + SHOULDERS
CLOAK = [(0.420, 0.292, 0.256, 0.276), (0.520, 0.282, 0.244, 0.262), (0.680, 0.264, 0.224, 0.240),
         (0.820, 0.244, 0.202, 0.218), (0.940, 0.226, 0.184, 0.198), (1.060, 0.208, 0.168, 0.180),
         (1.170, 0.200, 0.160, 0.172), (1.270, 0.196, 0.152, 0.166), (1.352, 0.188, 0.136, 0.154),
         (1.396, 0.170, 0.118, 0.136), (1.434, 0.126, 0.092, 0.108), (1.470, 0.066, 0.060, 0.072)]


# Of somebody thin whose back is bent.
BENT_COAT = [(0.430, 0.230, 0.196, 0.206), (0.515, 0.219, 0.184, 0.194), (0.600, 0.207, 0.172, 0.182),
             (0.760, 0.188, 0.154, 0.166), (0.900, 0.174, 0.140, 0.156), (1.000, 0.159, 0.128, 0.144),
             (1.070, 0.152, 0.121, 0.142), (1.170, 0.159, 0.120, 0.158), (1.270, 0.169, 0.120, 0.178),
             (1.352, 0.167, 0.110, 0.182), (1.396, 0.151, 0.099, 0.170), (1.432, 0.117, 0.082, 0.140), (1.470, 0.064, 0.058, 0.084)]


def add_hands(body, left_holds=False, **measures):
    for key, side in SIDES.items():
        add_hand(body, side, group=f"arm_{key}", bent=HOLDS if left_holds and key == "l" else BENT, **measures)


def dyed(color):
    return (*color, DYED)


def head_moved(ahead=0.0, down=0.0, nod=0.0, size=HEAD_SIZE):
    """The head at another place: bent forward by nod degrees, or larger, around the neck."""
    return (Matrix.Translation(NECK + Vector((0, -down, -ahead))) @ Matrix.Rotation(math.radians(-nod), 4, "X")
            @ Matrix.Scale(size, 4) @ Matrix.Translation(-NECK))


# --- Residents ---------------------------------------------------------------------------

def greatcoat(body):
    """An old man in a belted coat below the knee: with a flat cap and a grey beard, or with a knitted
    hat, a drooping moustache and a scarf."""
    body.head_pose = head_moved()
    coat = Trunk(GREATCOAT, seed=3, pleats=7, pleat_depth=0.017, waist=1.06, open_front=1.0)
    add_trunk(body, coat, hem_shade(0.33, 0.62))
    add_coat_front(body, coat, low=0.36, high=1.40)
    add_belt(body, coat, 1.06)
    add_pocket(body, coat, 0.95, 0.96)
    add_pocket(body, coat, -0.95, 0.96)
    add_patch(body, coat, -0.62, 0.62, color=(1.0, 0.80, 0.58))
    add_patch(body, coat, 2.30, 1.22, color=(0.62, 0.66, 0.74), lean=-0.04)
    add_legs(body, 0.62, boot_top=0.33)
    add_sleeves(body, 1.05, seed=3, cuff=0.060)
    add_hands(body, old=0.8)
    face = Face(wrinkles=0.75, gaunt=0.55, bags=0.5, hooded=0.5, nose=1.15, nose_wide=1.1, ears=1.12, brow=1.1, lips=0.75,
                corners=0.001)
    add_head(body, face, brows=(0.13, 0.12, 0.11), bushy=0.9, stubble=0.35)
    body.option = (0.0, 0.5)
    add_flat_cap(body)
    add_hair(body, face, GREY, line=RECEDED, below=1.655)
    add_beard(body, face, GREY, length=0.055, thick=0.015)
    add_moustache(body, face, GREY, size=1.1)
    add_shirt(body, (0.72, 0.66, 0.56))
    body.option = (0.5, 1.0)
    add_knit_hat(body, dyed((0.55, 0.52, 0.50)))
    add_hair(body, face, WHITE, line=RECEDED, below=1.645)
    add_moustache(body, face, WHITE, droop=0.022, size=1.35, wide=1.1)
    add_neck_scarf(body, coat, dyed((0.80, 0.80, 0.80)), up=0.010)
    body.option = ALWAYS
    add_coat_collar(body, coat, (0.92, 0.92, 0.92), lapels=0.13)
    add_food(body)


def apron(body):
    """A woman of forty in a long dress and an apron: with a scarf under the chin and a shawl, or with a
    scarf that is tied at the nape."""
    body.head_pose = head_moved()
    dress = Trunk(DRESS, seed=5, pleats=11, pleat_depth=0.018, waist=1.035)
    add_trunk(body, dress, hem_shade(0.13, 0.55, 0.45))
    add_apron(body, dress, hem=0.32, bib=1.27, color=(0.86, 0.82, 0.74))
    add_legs(body, 0.36, boot_top=0.24, boots=0.92)
    # Thinner shoulders for whoever wears the shawl.
    for body.option, hidden in ((ALWAYS, 1.0),) if body.is_far else (((0.0, 0.55), 0.74), ((0.55, 1.0), 1.0)):
        add_sleeves(body, 0.90, shoulders=0.88, hidden=hidden, seed=5, cuff=0.035, cuff_color=(0.80, 0.80, 0.80), short=0.03)
    body.option = ALWAYS
    add_hands(body, size=0.92)
    face = Face(jaw=0.92, chin=0.85, brow=0.72, nose=0.90, nose_wide=0.95, lips=1.15, wrinkles=0.28, bags=0.3, plump=0.35,
                neck=0.88)
    add_head(body, face, brows=(0.07, 0.045, 0.03), bushy=0.1, ears=False)
    body.option = (0.0, 0.55)
    add_headscarf(body, face, dyed((0.95, 0.95, 0.95)))
    add_mantle(body, [(1.140, 0.274, 0.182, 0.200), (1.235, 0.264, 0.184, 0.192), (1.325, 0.238, 0.164, 0.178),
                      (1.398, 0.182, 0.128, 0.148), (1.446, 0.108, 0.092, 0.108), (1.474, 0.078, 0.074, 0.084)],
               "laundry", (0.55, 0.50, 0.44), folds=9, back=0.13, depth=0.022, sides=0.03, border=(0.40, 0.33, 0.28), crossed=True)
    body.option = (0.55, 1.0)
    add_headscarf(body, face, dyed((0.95, 0.95, 0.95)), tied="nape")
    add_hair(body, face, BROWN, below=1.625, thick=0.008)
    add_ears(body, face)
    add_shirt(body, (0.90, 0.86, 0.78), tall=0.024)
    body.option = ALWAYS
    add_food(body)


def porter(body):
    """A man of thirty in a short jacket and trousers: with a beard and a basket on his back, or
    unshaven, with a cap and a scarf."""
    body.head_pose = head_moved()
    jacket = Trunk(JACKET, seed=7, waist=1.00, open_front=1.0)
    add_trunk(body, jacket, hem_shade(0.70, 0.90, 0.75))
    add_coat_front(body, jacket, low=0.735, high=1.40, buttons=4)
    add_pocket(body, jacket, 0.80, 0.93, wide=0.55)
    add_pocket(body, jacket, -0.80, 0.93, wide=0.55)
    add_patch(body, jacket, 0.62, 1.20, color=(0.70, 0.72, 0.80))
    add_legs(body, 0.92, 1.05, boot_top=0.34)
    add_sleeves(body, 1.10, seed=7, cuff=0.045, short=0.025)
    add_hands(body, size=1.04)
    face = Face(jaw=1.06, brow=1.12, hump=0.4, nose=1.05, chin=1.05)
    add_head(body, face, brows=(0.045, 0.030, 0.020), bushy=0.5, stubble=0.75)
    add_hair(body, face, BROWN, below=1.645, thick=0.009)
    body.option = (0.0, 0.5)
    add_basket(body, jacket)
    add_beard(body, face, BROWN, length=0.012, thick=0.009)
    add_moustache(body, face, BROWN, size=0.85)
    add_knit_hat(body, dyed((0.55, 0.55, 0.55)))
    add_shirt(body, (0.62, 0.58, 0.52))
    body.option = (0.5, 1.0)
    add_flat_cap(body, color=0.62)
    add_neck_scarf(body, jacket, dyed((0.80, 0.80, 0.80)), size=0.98, up=0.010)
    body.option = ALWAYS
    add_coat_collar(body, jacket, (0.88, 0.88, 0.88), lapels=0.10, tall=0.042)
    add_food(body)


def cloak(body):
    """A young woman in a wide hooded cloak: with the hood over her head and a plait, or with the hood
    down and her hair in a knot."""
    body.head_pose = head_moved()
    wide = Trunk(CLOAK, seed=9, pleats=8, pleat_depth=0.022, waist=1.22, creases=0.8, open_front=1.0)
    add_trunk(body, wide, hem_shade(0.42, 0.75))
    add_coat_front(body, wide, low=0.45, high=1.40, buttons=3)
    add_patch(body, wide, 0.9, 0.70, color=(1.0, 0.86, 0.66), wide=0.36)
    add_legs(body, 0.62, 0.92, boot_top=0.36, boots=0.92, wraps=True)
    add_sleeves(body, 1.05, slim=0.88, seed=9, cuff=0.075, cuff_color=(0.72, 0.70, 0.68))
    add_hands(body, size=0.90)
    face = Face(jaw=0.90, chin=0.82, brow=0.62, nose=0.82, nose_wide=0.86, lips=1.2, eyes=1.12, neck=0.86, plump=0.2,
                cheekbones=1.04)
    add_head(body, face, brows=(0.040, 0.025, 0.016), bushy=0.0, ears=False)
    body.option = (0.0, 0.55)
    add_hood(body, face, (0.92, 0.92, 0.92))
    add_hair(body, face, BROWN, below=1.66, thick=0.006)
    add_plait(body, wide, BROWN)
    body.option = (0.55, 1.0)
    add_hood(body, face, (0.92, 0.92, 0.92), up=False)
    add_hair(body, face, FAIR, thick=0.013, strands=34)
    add_bun(body, FAIR)
    add_ears(body, face)
    body.option = ALWAYS
    add_food(body)


def add_ears(body, face):
    if not body.is_far:
        for side in (1, -1):
            add_ear(body, face, side)


# --- Named characters --------------------------------------------------------------------

def teofila(body):
    """The old bell-ringer: bent, thin, in many layers, with a pale scarf, a big dark red shawl whose
    ends cross in front, and the surge ledger in her left hand."""
    body.head_pose = head_moved(0.055, 0.045, 9)
    dress = Trunk(DRESS, seed=2, pleats=12, pleat_depth=0.019, waist=1.035).scaled(1.06, 1.10)
    add_trunk(body, dress, hem_shade(0.13, 0.60, 0.42), color=(1.0, 0.92, 0.88))
    add_apron(body, dress, hem=0.30, bib=1.22, color=(0.42, 0.40, 0.40), spread=0.95)
    add_patch(body, dress, 1.45, 0.52, color=(0.55, 0.50, 0.62), wide=0.34)
    add_legs(body, 0.36, boot_top=0.24, boots=0.90)
    add_sleeves(body, 0.92, shoulders=0.80, seed=2, cuff=0.030, short=0.02)
    add_hands(body, left_holds=True, size=0.90, old=1.0)
    face = Face(jaw=0.93, chin=0.95, gaunt=0.60, wrinkles=1.0, bags=0.7, hooded=0.8, nose=1.12, nose_drop=0.003, lips=0.6,
                corners=0.0018, eyes=0.88, neck=0.86, brow=0.8)
    add_head(body, face, brows=(0.26, 0.25, 0.23), bushy=0.2, ears=False)
    add_headscarf(body, face, (0.90, 0.83, 0.70), loose=0.007, folds=0.015, seed=6, border=(0.62, 0.30, 0.26))
    if body.is_close:
        add_hair(body, face, WHITE, line=[(0, 1.646), (30, 1.640), (50, 1.630), (70, 1.70), (180, 1.75)], thick=0.006, below=1.672)
    add_mantle(body, [(1.050, 0.304, 0.178, 0.222), (1.160, 0.290, 0.180, 0.208), (1.260, 0.268, 0.176, 0.194),
                      (1.340, 0.236, 0.158, 0.180),
                      (1.405, 0.178, 0.126, 0.150), (1.450, 0.114, 0.097, 0.114), (1.484, 0.080, 0.084, 0.086)],
               "laundry", (0.60, 0.225, 0.165), folds=11, depth=0.034, back=0.20, front=0.05, sides=0.05, border=(0.34, 0.12, 0.10),
               crossed=True)
    add_ledger(body)


def hnat(body):
    """The head of the Masons: broad and heavy, in their long coat and cap, with a cape over the
    shoulders and a grey moustache."""
    body.head_pose = head_moved()
    # Longer than those of the guards.
    coat = Trunk([(0.255, 0.244, 0.219, 0.225)] + GREATCOAT, seed=4, pleats=7, pleat_depth=0.015, waist=1.045, belly=0.018,
                 open_front=1.0).scaled(1.28, 1.28)
    # Thinner where the cape hides it: raised arms draw the cape in at the armpits.
    coat.profile[:, 1:] *= np.interp(coat.profile[:, 0], (1.18, 1.27, 1.40, 1.47), (1.0, 0.86, 0.86, 1.0))[:, None]
    add_trunk(body, coat, hem_shade(0.23, 0.55, 0.6))
    # The upper buttons are under the cape.
    add_coat_front(body, coat, low=0.29, high=1.12, buttons=3, button_color=(3.0, 2.5, 1.3))
    add_belt(body, coat, 1.045, color=(1.3, 0.95, 0.70), wide=0.056)
    add_pocket(body, coat, 0.85, 0.94, wide=0.40)
    add_pocket(body, coat, -0.85, 0.94, wide=0.40)
    add_legs(body, 0.62, 1.12, boot_top=0.36, boots=1.06)
    add_sleeves(body, 1.34, out=0.042, shoulders=0.86, hidden=0.74, seed=4, cuff=0.070, cuff_color=(0.70, 0.70, 0.72))
    add_hands(body, size=1.10, old=0.3)
    face = Face(jaw=1.15, chin=1.12, plump=0.45, brow=1.25, nose=1.18, nose_wide=1.2, wrinkles=0.50, bags=0.5, hooded=0.35,
                neck=1.18, cheekbones=1.08, corners=0.0010)
    add_head(body, face, brows=(0.060, 0.054, 0.048), bushy=1.0, stubble=0.55)
    add_hair(body, face, IRON_GREY, below=1.645, thick=0.009)
    add_moustache(body, face, (0.150, 0.138, 0.120), size=1.65, droop=0.012, wide=1.25)
    add_mason_cap(body)
    add_mantle(body, [(1.130, 0.374, 0.254, 0.262), (1.230, 0.354, 0.240, 0.248), (1.330, 0.310, 0.214, 0.226),
                      (1.398, 0.242, 0.168, 0.186), (1.444, 0.134, 0.110, 0.122), (1.470, 0.090, 0.084, 0.090)],
               "coat", (0.82, 0.82, 0.86), folds=9, depth=0.024, border=(0.55, 0.53, 0.52))
    add_coat_collar(body, coat, (0.86, 0.86, 0.88), lapels=0.0, tall=0.056, spread=0.012)
    add_shirt(body, (0.80, 0.76, 0.68))


def yurchyk(body):
    """A boy: a large head under a cap too large for him, a jacket that was somebody else's, a red scarf
    a bag with rolled maps and one of them in his hand when he trades."""
    body.head_pose = head_moved(down=0.030, size=1.20)
    jacket = Trunk(JACKET, seed=6, waist=0.98, creases=1.25, open_front=1.0).scaled(0.90, 0.92)
    add_trunk(body, jacket, hem_shade(0.70, 0.90, 0.75))
    add_coat_front(body, jacket, low=0.735, high=1.38, buttons=4)
    add_pocket(body, jacket, 0.85, 0.93, wide=0.60)
    add_pocket(body, jacket, -0.85, 0.93, wide=0.60)
    add_patch(body, jacket, -0.60, 1.17, color=(1.0, 0.62, 0.40))
    add_legs(body, 0.92, 0.90, boot_top=0.26, boots=1.10, color=(0.70, 0.62, 0.55))
    add_sleeves(body, 0.92, slim=0.90, seed=6, cuff=0.085, cuff_color=(0.95, 0.86, 0.72), short=0.0, creases=1.3)
    add_hands(body, size=0.92)
    face = Face(child=1.0, jaw=0.92, chin=0.80, brow=0.40, nose=0.80, nose_wide=0.95, eyes=1.22, neck=0.80, ears=1.15, plump=0.35,
                cheekbones=0.92)
    add_head(body, face, brows=(0.095, 0.058, 0.030), bushy=0.1)
    add_hair(body, face, FAIR, line=[(0, 1.640), (16, 1.632), (34, 1.636), (52, 1.622), (64, 1.606), (72, 1.578), (79, 1.578),
                                     (86, 1.606), (104, 1.600), (116, 1.535), (135, 1.500), (180, 1.490)],
             thick=0.013, below=1.660, strands=20)
    add_flat_cap(body, size=1.20, color=0.66)
    add_maps(body, jacket)
    add_map_in_hand(body)
    add_neck_scarf(body, jacket, (0.66, 0.17, 0.11), size=0.88, thick=0.019, end=0.17)
    add_coat_collar(body, jacket, (0.90, 0.90, 0.90), lapels=0.09, tall=0.036, spread=-0.004)


def ostap(body):
    """The sluice keeper: tall and thin, a long oilskin coat that widens to the ground, a wide rain hat
    and a long grey beard."""
    body.head_pose = head_moved()
    coat = Trunk(OILSKIN, seed=8, pleats=6, pleat_depth=0.020, waist=1.03, creases=1.1, open_front=1.0).scaled(0.93, 0.91)
    add_trunk(body, coat, hem_shade(0.15, 0.75, 0.45))
    add_coat_front(body, coat, low=0.20, high=1.40, buttons=6, button_color=(1.6, 1.3, 0.9))
    add_pocket(body, coat, 0.90, 0.92, wide=0.46)
    add_pocket(body, coat, -0.90, 0.92, wide=0.46)
    add_patch(body, coat, -0.55, 0.50, color=(0.60, 0.60, 0.62), wide=0.40, tall=0.11)
    add_patch(body, coat, 1.0, 1.24, color=(0.62, 0.62, 0.60), wide=0.32)
    if not body.is_far:
        # He has tied a rope round it.
        add_belt(body, coat, 1.030, color=(2.6, 2.7, 2.5), wide=0.022, buckle=False)
    add_legs(body, 0.40, 0.95, boot_top=0.34)
    add_sleeves(body, 1.0, out=-0.012, seed=8, cuff=0.050)
    add_hands(body, old=1.0)
    face = Face(long=0.005, gaunt=0.65, wrinkles=0.85, bags=0.7, hooded=0.55, nose=1.2, hump=0.8, jaw=0.92, cheekbones=1.0,
                eyes=0.98)
    add_head(body, face, brows=(0.30, 0.29, 0.26), bushy=1.1, stubble=0.2)
    add_hair(body, face, WHITE, below=1.642, thick=0.010,
             line=[(0, 1.70), (22, 1.69), (38, 1.668), (52, 1.636), (64, 1.612), (72, 1.560), (79, 1.560), (86, 1.60), (104, 1.590),
                   (116, 1.500), (135, 1.480), (180, 1.470)])
    add_beard(body, face, WHITE, length=0.150, thick=0.017, wide=1.15)
    add_moustache(body, face, WHITE, size=1.35, droop=0.020, wide=1.1)
    add_rain_hat(body)
    add_coat_collar(body, coat, (0.90, 0.90, 0.88), lapels=0.0, tall=0.050, raised=1.0, spread=0.010)


def guard(body):
    """A Mason: a dark jacket under a leather apron, the cap with the disc, a hammer at the belt and a
    lantern in the left hand, as actors/mason_guard.tscn."""
    body.head_pose = head_moved()
    jacket = Trunk(JACKET, seed=10, waist=1.045, open_front=1.0).scaled(1.03, 1.03)
    add_trunk(body, jacket, hem_shade(0.70, 0.90, 0.75))
    add_coat_front(body, jacket, low=1.15, high=1.40, buttons=2)
    add_legs(body, 0.92, 1.08, boot_top=0.36)
    add_sleeves(body, 1.14, seed=10, cuff=0.0)
    add_hands(body, left_holds=True, size=1.05)
    face = Face(jaw=1.10, chin=1.08, brow=1.18, nose=1.06, nose_wide=1.12, hump=0.8, wrinkles=0.22, bags=0.3, neck=1.08,
                cheekbones=1.05)
    add_head(body, face, brows=(0.030, 0.021, 0.015), bushy=0.7, stubble=1.0)
    add_hair(body, face, BLACK, below=1.645, thick=0.007)
    add_moustache(body, face, BLACK, size=0.95, droop=0.004)
    add_mason_cap(body)
    add_leather_apron(body, jacket)
    add_belt(body, jacket, 1.045, color=(1.1, 0.85, 0.65), wide=0.050, gap=0.018)
    add_hammer(body)
    add_lantern(body)
    add_coat_collar(body, jacket, (0.88, 0.88, 0.88), lapels=0.0, tall=0.046)
    add_shirt(body, (0.55, 0.52, 0.48))


def sych(body):
    """A loner of fifty who sells maps in the dark: thin, with a bent back and a head that is stretched
    forward, large eyes, a cap whose ear flaps stand off, a coat full of pockets of every colour, and more
    rolled maps than his bag can hold."""
    body.head_pose = head_moved(0.070, 0.050, 10)
    coat = Trunk(BENT_COAT, seed=11, pleats=6, pleat_depth=0.015, waist=1.05, creases=1.35, open_front=1.0)
    add_trunk(body, coat, hem_shade(0.42, 0.75))
    add_coat_front(body, coat, low=1.04, high=1.38, buttons=4, button_color=(1.4, 1.2, 0.8))
    # Each pocket is of another cloth.
    for angle, y, wide, tall, color in (
            (0.52, 1.300, 0.50, 0.105, (1.70, 0.95, 0.60)), (-0.62, 1.310, 0.46, 0.100, (0.62, 0.86, 1.30)),
            (0.60, 1.150, 0.50, 0.090, (0.80, 1.10, 0.62)), (-0.66, 1.160, 0.52, 0.095, (1.75, 1.60, 1.25)),
            (0.72, 0.965, 0.62, 0.150, (1.45, 1.45, 1.40)), (-0.74, 0.965, 0.62, 0.150, (1.60, 0.90, 0.62)),
            (0.66, 0.760, 0.52, 0.130, (0.58, 0.80, 1.15)), (-0.62, 0.770, 0.50, 0.120, (0.95, 1.10, 0.60))):
        add_pocket(body, coat, angle, y, wide=wide, tall=tall, slot="laundry", color=color)
    add_patch(body, coat, 2.45, 1.20, color=(1.10, 0.84, 0.58), wide=0.50, tall=0.12)
    if not body.is_far:
        # He has tied a rope round it.
        add_belt(body, coat, 1.050, color=(2.2, 2.0, 1.5), wide=0.018, buckle=False)
    add_legs(body, 0.62, 0.84, boot_top=0.26, boots=1.04, color=(0.52, 0.50, 0.46), wraps=True)
    add_sleeves(body, 0.88, slim=0.94, shoulders=0.92, seed=11, cuff=0.032, cuff_color=(1.10, 0.84, 0.62), short=0.040, creases=1.3)
    add_hands(body, size=1.02, old=0.6)
    face = Face(jaw=0.88, chin=0.86, chin_ahead=0.003, long=0.004, gaunt=0.95, wrinkles=0.62, bags=0.85, brow=0.72, nose=1.30,
                nose_wide=0.86, hump=0.9, nose_drop=0.004, eyes=1.32, hooded=0.0, lips=0.62, mouth=1.10, corners=-0.0010,
                neck=0.80, cheekbones=1.08)
    add_head(body, face, brows=(0.110, 0.095, 0.075), bushy=1.0, stubble=0.85)
    add_hair(body, face, MOUSY, below=1.640, thick=0.012, strands=17,
             line=[(0, 1.700), (22, 1.690), (38, 1.668), (52, 1.630), (64, 1.590), (72, 1.548), (79, 1.540), (86, 1.548), (104, 1.535),
                   (116, 1.500), (135, 1.480), (180, 1.475)])
    add_flap_cap(body)
    add_maps(body, coat)
    add_sticking_maps(body, coat)
    add_neck_scarf(body, coat, (0.50, 0.45, 0.17), size=0.90, thick=0.019, end=0.13)
    add_coat_collar(body, coat, (0.86, 0.86, 0.84), lapels=0.0, tall=0.052, raised=1.0, spread=0.010)


RESIDENTS = {"Greatcoat": greatcoat, "Apron": apron, "Porter": porter, "Cloak": cloak}
NAMED = {"Teofila": teofila, "Hnat": hnat, "Yurchyk": yurchyk, "Ostap": ostap, "Guard": guard, "Sych": sych}
