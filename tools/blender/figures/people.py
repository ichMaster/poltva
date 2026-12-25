"""Who the figures are: four builds of residents and the named characters. Each function dresses
one body, near or far."""

import math

from mathutils import Matrix, Vector

from figures.body import (add_apron, add_arms, add_basket, add_belt, add_cape, add_collar, add_flat_cap, add_hair,
                          add_hammer, add_head, add_headwrap, add_knit_hat, add_lantern, add_leather_apron, add_ledger,
                          add_legs, add_maps, add_mason_cap, add_moustache, add_plait, add_rain_hat, add_shawl, add_trunk, folds,
                          hem_shade, scaled)
from figures.skeleton import NECK

GREY = (0.62, 0.60, 0.57)
WHITE = (0.95, 0.94, 0.90)
LEATHER = (0.86, 0.62, 0.38)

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


def greatcoat(body):
    """An old man in a belted coat below the knee, with a flat cap and a grey beard."""
    add_trunk(body, GREATCOAT, folds(5, 0.055, 0.4, 0.62), hem_shade(0.33, 0.85))
    add_legs(body, 0.62)
    add_arms(body, 1.05)
    add_head(body)
    add_hair(body, True, GREY)
    add_flat_cap(body)
    if body.near:
        add_belt(body, GREATCOAT, 1.06)
        add_collar(body, "coat", 0.040, 0.012, 0.8)


def apron(body):
    """A woman in a headscarf, a long dress and an apron."""
    pleats = folds(6, 0.060, 0.9, 0.62)
    add_trunk(body, DRESS, pleats, hem_shade(0.13, 0.75))
    add_legs(body, 0.36)
    add_arms(body, 0.90)
    add_head(body, ears=False, jaw=0.93, lips=0.7)
    add_headwrap(body, "laundry", 0.004, 0.0, 0.82)
    add_apron(body, DRESS, 0.30, 1.27, pleats)
    if body.near:
        add_collar(body, "laundry", 0.010, 0.030, 0.74)


def porter(body):
    """A man in a short jacket and trousers with a basket on his back."""
    add_trunk(body, JACKET, folds(4, 0.03, 0.2, 0.4), hem_shade(0.70, 0.95, 0.7))
    add_legs(body, 0.92, 1.05, 0.34)
    add_arms(body, 1.10)
    add_head(body)
    add_hair(body, False)
    add_knit_hat(body)
    add_basket(body)
    if body.near:
        add_collar(body, "laundry", 0.022, 0.006, 0.6)


def cloak(body):
    """A young woman in a wide hooded cloak, with a plait."""
    add_trunk(body, CLOAK, folds(5, 0.050, 1.7, 0.75), hem_shade(0.42, 0.95))
    add_legs(body, 0.62, 0.92, 0.36)
    add_arms(body, 1.05, slim=0.88)
    add_head(body, ears=False, jaw=0.90, lips=1.0)
    add_headwrap(body, "coat", 0.016, 0.035, 0.7)
    add_plait(body)
    if body.near:
        add_collar(body, "coat", 0.004, 0.044, 0.78)


# --- Named characters -------------------------------------------------------------------

def head_moved(ahead=0.0, down=0.0, nod=0.0, size=1.0):
    """The head at another place: bent forward by nod degrees, or larger, around the neck."""
    return (Matrix.Translation(NECK + Vector((0, -down, -ahead))) @ Matrix.Rotation(math.radians(-nod), 4, "X")
            @ Matrix.Scale(size, 4) @ Matrix.Translation(-NECK))


def teofila(body):
    """Old and bent: a big shawl over the shoulders, a scarf and a ledger in her left hand."""
    body.head_pose = head_moved(0.055, 0.045, 9)
    pleats = folds(6, 0.055, 0.3, 0.62)
    add_trunk(body, scaled(DRESS, 1.06, 1.10), pleats, hem_shade(0.13, 0.75))
    add_legs(body, 0.36)
    add_arms(body, 0.92)
    add_head(body, ears=False, jaw=0.94)
    add_headwrap(body, "laundry", 0.008, 0.016, (0.86, 0.80, 0.70), tail=True)
    add_shawl(body, (0.62, 0.30, 0.24))
    add_ledger(body)


def hnat(body):
    """The head of the Masons: broad, in their coat and cap, with a cape over the shoulders."""
    add_trunk(body, scaled(GREATCOAT, 1.28, 1.30), folds(5, 0.045, 0.4, 0.62), hem_shade(0.33, 0.85))
    add_legs(body, 0.62, 1.12)
    add_arms(body, 1.36, out=0.050)
    add_head(body, jaw=1.10)
    add_hair(body, False, (0.34, 0.31, 0.28))
    add_moustache(body, (0.40, 0.37, 0.33))
    add_mason_cap(body)
    add_cape(body)
    if body.near:
        add_belt(body, scaled(GREATCOAT, 1.28, 1.30), 1.04)
        add_collar(body, "coat", 0.030, 0.026, 0.7)


def yurchyk(body):
    """A boy: a large head under a cap too large for him, and a bag with rolled maps."""
    body.head_pose = head_moved(size=1.20)
    jacket = scaled(JACKET, 0.88, 0.90)
    add_trunk(body, jacket, folds(4, 0.03, 0.2, 0.4), hem_shade(0.70, 0.95, 0.7))
    add_legs(body, 0.92, 0.90, 0.26, boots=1.12)
    add_arms(body, 0.90, slim=0.90)
    add_head(body, jaw=0.95)
    add_hair(body, False, (0.44, 0.33, 0.22))
    add_flat_cap(body, 1.24)
    add_maps(body)
    if body.near:
        add_collar(body, "laundry", 0.018, 0.012, (0.72, 0.36, 0.28))


def ostap(body):
    """The sluice keeper: thin, a long oilskin coat that widens to the ground, a wide rain hat
    and a long grey beard."""
    add_trunk(body, scaled(OILSKIN, 0.96, 1.0), folds(4, 0.045, 1.1, 0.8), hem_shade(0.15, 0.70, 0.5))
    add_legs(body, 0.40, 0.95, 0.34)
    add_arms(body, 1.0, out=-0.012)
    add_head(body, jaw=0.96)
    add_hair(body, True, WHITE, length=0.15)
    add_rain_hat(body)
    if body.near:
        add_collar(body, "coat", 0.048, 0.022, 0.75)


def guard(body):
    """A Mason: a dark jacket under a leather apron, the cap with the disc, a hammer at the
    belt and a lantern in the left hand, as actors/mason_guard.tscn."""
    add_trunk(body, JACKET, folds(4, 0.03, 0.2, 0.4), hem_shade(0.70, 0.95, 0.7))
    add_legs(body, 0.92, 1.05, 0.34)
    add_arms(body, 1.12)
    add_head(body)
    add_hair(body, False)
    add_mason_cap(body)
    add_leather_apron(body)
    add_hammer(body)
    add_lantern(body)
    if body.near:
        # Over the apron.
        add_belt(body, scaled(JACKET, 1.04, 1.13), 1.045)
        add_collar(body, "coat", 0.034, 0.010, 0.75)


RESIDENTS = {"Greatcoat": greatcoat, "Apron": apron, "Porter": porter, "Cloak": cloak}
NAMED = {"Teofila": teofila, "Hnat": hnat, "Yurchyk": yurchyk, "Ostap": ostap, "Guard": guard}
