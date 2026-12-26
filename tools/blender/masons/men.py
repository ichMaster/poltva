"""The three guards behind the brickwork: the same dress, but not the same men."""

from masons.dress import APRON, Coat, add_apron, add_arms, add_belt, add_coat, add_collar, add_fist, add_hammer, add_lantern, add_legs, add_scarf
from masons.head import Face, add_beard, add_cap, add_eyebrows, add_hair, add_head, add_moustache

DARK = (0.038, 0.027, 0.020)
GREY = (0.170, 0.158, 0.145)
FAIR = (0.120, 0.078, 0.044)
PALE = (0.320, 0.203, 0.147)
RUDDY = (0.330, 0.186, 0.130)
SALLOW = (0.285, 0.193, 0.132)


def dress(body, coat, cloth, trousers, skin, arms=1.0, wide=0.0, legs=1.0):
    """What all three wear and carry."""
    add_coat(body, coat, cloth)
    add_apron(body, coat, APRON)
    add_belt(body, coat)
    add_arms(body, cloth, arms, wide)
    for side in (1, -1):
        add_fist(body, side, skin)
    add_legs(body, trousers, legs)
    add_hammer(body)
    add_lantern(body)


def bearded(body):
    """A full dark beard under an upright cap."""
    cloth = (0.036, 0.038, 0.045)
    face = Face(jaw=1.04, nose=1.05, brow=1.2)
    dress(body, Coat(1.04, 0.004, 0.0), cloth, (0.030, 0.028, 0.028), PALE, 1.05, 0.004)
    add_head(body, face, PALE)
    add_eyebrows(body, face, DARK, 1.25)
    add_hair(body, face, DARK)
    add_beard(body, face, DARK, 0.072)
    add_moustache(body, face, DARK, 0.012, 1.1, 0.036)
    add_collar(body, cloth, 0.070, 34)
    add_cap(body, face)


def stout(body):
    """Broad and older, with a grey moustache and a wide soft cap that hangs to one side."""
    cloth = (0.056, 0.047, 0.038)
    face = Face(jaw=1.13, nose=1.18, cheeks=1.25)
    dress(body, Coat(1.13, 0.030, 1.9), cloth, (0.036, 0.034, 0.036), RUDDY, 1.15, 0.018, 1.08)
    add_head(body, face, RUDDY, 0.25)
    add_eyebrows(body, face, GREY, 1.35)
    add_hair(body, face, GREY)
    add_moustache(body, face, GREY, 0.020, 1.45, 0.044)
    add_collar(body, cloth, 0.060, 40, 1.10)
    add_cap(body, face, (0.034, 0.030, 0.026), 1.12, 0.018, tilt=0.05)


def gaunt(body):
    """Thin and tall, unshaven, with a scarf round his neck and the peak low over the eyes."""
    cloth = (0.034, 0.041, 0.040)
    face = Face(jaw=0.95, nose=1.10, cheeks=1.15, gaunt=1.0, brow=1.3)
    dress(body, Coat(0.96, 0.0, 4.1), cloth, (0.034, 0.030, 0.026), SALLOW, 0.97, -0.004, 0.96)
    add_head(body, face, SALLOW, 0.42)
    add_eyebrows(body, face, FAIR, 1.0)
    add_hair(body, face, FAIR)
    add_collar(body, cloth, 0.086, 46, 1.12)
    add_scarf(body, (0.105, 0.034, 0.024))
    add_cap(body, face, (0.026, 0.030, 0.032), 1.03, 0.006, tilt=-0.03, peak=1.10, droop=0.30)


MEN = {"Bearded": bearded, "Stout": stout, "Gaunt": gaunt}
