"""How each sound of Ukrainian is made: resonances, noises, lengths.

All frequencies are in hertz and are those of a grown man with a vocal tract of about 17 cm; a
voice multiplies them by its factor "tract". Levels are in decibels next to a stressed [a].
Lengths are in seconds at a normal pace.
"""

from typing import NamedTuple

# The resonances (formants) F1 to F4 of the vowels. F1 follows how open the mouth is, F2 how far
# to the front the tongue is: these two decide which vowel is heard.
VOWELS = {
    "i": (280.0, 2300.0, 3050.0, 3650.0),
    "y": (410.0, 1850.0, 2600.0, 3550.0),
    "e": (600.0, 1780.0, 2550.0, 3550.0),
    "a": (760.0, 1230.0, 2500.0, 3500.0),
    "o": (520.0, 900.0, 2450.0, 3400.0),
    "u": (310.0, 680.0, 2300.0, 3300.0),
}
STRENGTH = {"a": 0.0, "o": -0.5, "e": -0.5, "y": -1.5, "i": -2.5, "u": -2.0}  # decibels
NEUTRAL = (500.0, 1450.0, 2500.0, 3500.0)
# How far an unstressed vowel moves toward its neighbour (е to и, и to е, о to у), and how far
# any unstressed vowel moves toward the neutral one.
TOWARD = {"e": 0.42, "y": 0.22, "o": 0.35}
SLACK = 0.10
WIDTHS = (70.0, 95.0, 140.0, 210.0, 300.0)  # of the resonances F1 to F5
F5 = 4400.0
# After a soft consonant the back vowels begin and stay further to the front.
FRONTED = {"a": 170.0, "o": 190.0, "u": 230.0, "e": 110.0, "y": 0.0, "i": 0.0}


class Place(NamedTuple):
    """What a consonant does to the resonances of the vowels beside it. A resonance starts from
    a point between "aim" and the vowel: at the aim with share 0, at the vowel with share 1."""

    aim2: float
    share2: float
    aim3: float
    share3: float
    time: float  # how long the resonances move


LIPS = Place(850.0, 0.68, 2150.0, 0.55, 0.036)
LIPS_SOFT = Place(2050.0, 0.45, 2600.0, 0.5, 0.050)
TEETH = Place(1600.0, 0.42, 2650.0, 0.5, 0.046)
TEETH_SOFT = Place(2200.0, 0.18, 2950.0, 0.35, 0.068)
GUMS = Place(1750.0, 0.40, 2350.0, 0.4, 0.050)
GUMS_SOFT = Place(2050.0, 0.30, 2650.0, 0.4, 0.058)
BACK = Place(1350.0, 0.80, 2100.0, 0.45, 0.050)
BACK_SOFT = Place(2350.0, 0.35, 2850.0, 0.4, 0.055)
ROLLED = Place(1350.0, 0.50, 2200.0, 0.5, 0.032)
ROLLED_SOFT = Place(1950.0, 0.35, 2500.0, 0.5, 0.050)
SIDE = Place(1150.0, 0.45, 2650.0, 0.6, 0.034)
SIDE_SOFT = Place(2100.0, 0.25, 2850.0, 0.4, 0.058)
PLACES = {
    **dict.fromkeys(("p", "b", "m", "v", "f"), (LIPS, LIPS_SOFT)),
    **dict.fromkeys(("t", "d", "n", "s", "z", "ts", "dz"), (TEETH, TEETH_SOFT)),
    **dict.fromkeys(("sh", "zh", "ch", "dzh"), (GUMS, GUMS_SOFT)),
    **dict.fromkeys(("k", "g", "kh"), (BACK, BACK_SOFT)),
    "r": (ROLLED, ROLLED_SOFT),
    "l": (SIDE, SIDE_SOFT),
    "j": (Place(2300.0, 0.15, 3000.0, 0.25, 0.062),) * 2,
    "w": (Place(720.0, 0.20, 2250.0, 0.5, 0.050),) * 2,
}
# F1 at the edge of a consonant: low, because the mouth is nearly closed.
CLOSED_F1 = 260.0
EDGE_F1 = {"l": 370.0, "r": 430.0, "j": 290.0, "w": 330.0, "v": 330.0, "s": 330.0, "z": 330.0, "sh": 330.0,
    "zh": 330.0, "kh": 400.0, "f": 330.0}
# Resonances in the middle of the consonants that ring by themselves: hard and soft.
OWN = {
    "l": ((370.0, 980.0, 2650.0, 3400.0), (310.0, 1950.0, 2850.0, 3600.0)),
    "r": ((460.0, 1350.0, 2250.0, 3300.0), (400.0, 1800.0, 2550.0, 3450.0)),
    "j": ((270.0, 2300.0, 3050.0, 3650.0),) * 2,
    "w": ((320.0, 720.0, 2250.0, 3250.0),) * 2,
}
# Before е and и the hard л is a little lighter.
L_BEFORE_FRONT = 1250.0

# The hum of the nose: poles and zeros as (frequency, width). The zero is the tone that the
# closed mouth swallows, and it tells м from н.
NOSE = {
    "m": (((270.0, 70.0), (1000.0, 170.0), (1350.0, 200.0), (2200.0, 260.0), (3000.0, 350.0)), (1150.0, 140.0)),
    "n": (((270.0, 70.0), (1000.0, 200.0), (1500.0, 180.0), (2350.0, 260.0), (3100.0, 350.0)), (1850.0, 200.0)),
    "n'": (((260.0, 70.0), (1000.0, 200.0), (2050.0, 200.0), (2700.0, 260.0), (3300.0, 350.0)), (1500.0, 220.0)),
}

# Noises, as bumps of (centre, width in octaves, strength).
NOISES = {
    "s": ((5600.0, 0.42, 1.0), (8200.0, 0.45, 0.75), (3600.0, 0.35, 0.13)),
    "s'": ((4700.0, 0.42, 1.0), (7200.0, 0.45, 0.65), (3100.0, 0.30, 0.28)),
    "sh": ((2450.0, 0.26, 1.0), (3700.0, 0.38, 0.75), (5400.0, 0.5, 0.30)),
    "sh'": ((2850.0, 0.28, 1.0), (4200.0, 0.40, 0.75), (6000.0, 0.5, 0.30)),
    "ch": ((2800.0, 0.28, 1.0), (4200.0, 0.40, 0.85), (6200.0, 0.5, 0.40)),
    "ch'": ((3100.0, 0.28, 1.0), (4500.0, 0.40, 0.85), (6400.0, 0.5, 0.40)),
    "f": ((1400.0, 0.9, 0.35), (4200.0, 0.9, 0.7), (8000.0, 0.8, 1.0)),
    # Release of the stops.
    "p": ((800.0, 0.9, 1.0), (2300.0, 1.0, 0.45)),
    "p'": ((1200.0, 0.9, 0.9), (2600.0, 0.9, 0.7)),
    "t": ((4300.0, 0.55, 1.0), (6800.0, 0.5, 0.6), (2700.0, 0.4, 0.35)),
    "t'": ((3700.0, 0.45, 1.0), (5600.0, 0.5, 0.9), (2700.0, 0.3, 0.35)),
}
NOISES["ts"] = ((5200.0, 0.45, 1.0), (7800.0, 0.45, 0.75), (3500.0, 0.35, 0.18))
NOISES["ts'"] = NOISES["s'"]
# к, ґ and х ring in front of the tongue, near F2 of the vowel beside them. Other bumps relative
# to that centre.
BACK_NOISE = ((1.0, 0.24, 1.0), (2.6, 0.40, 0.32), (4.2, 0.4, 0.12))
BACK_NOISE_FRONT = ((1.0, 0.26, 1.0), (1.6, 0.35, 0.45), (2.6, 0.4, 0.15))


class Stop(NamedTuple):
    level: float  # of the burst
    burst: float  # its length
    noise: str  # "" for the noise of the back of the mouth


STOPS = {
    "p": Stop(-13.0, 0.013, "p"), "b": Stop(-17.0, 0.008, "p"),
    "t": Stop(-11.0, 0.019, "t"), "d": Stop(-16.0, 0.011, "t"),
    "k": Stop(-10.0, 0.029, ""), "g": Stop(-14.0, 0.016, ""),
}
STOPS_SOFT = {
    "p": Stop(-13.0, 0.020, "p'"), "b": Stop(-17.0, 0.012, "p'"),
    "t": Stop(-10.0, 0.038, "t'"), "d": Stop(-14.0, 0.024, "t'"),
    "k": Stop(-10.0, 0.036, ""), "g": Stop(-14.0, 0.022, ""),
}
HISSES = {  # level of the noise, level of the voice under it
    "f": (-19.0, None), "s": (-12.5, None), "sh": (-10.0, None), "kh": (-13.0, None),
    "z": (-17.0, -9.0), "zh": (-14.0, -8.0),
}
AFFRICATES = {  # noise, its level, level of the voice, share of the closure
    "ts": ("ts", -11.0, None, 0.42), "ch": ("ch", -9.0, None, 0.42),
    "dz": ("ts", -15.0, -10.0, 0.48), "dzh": ("ch", -13.0, -10.0, 0.48),
}
VOICELESS = {"p", "t", "k", "f", "s", "sh", "kh", "ts", "ch"}
NOISY = VOICELESS | {"b", "d", "g", "z", "zh", "dz", "dzh"}
VOICED_CLOSURE = -9.0  # the hum behind a closed mouth
HUMS = {"m": -4.0, "n": -4.0, "l": -4.0, "j": -3.0, "w": -3.0, "v": -8.0, "h": -7.0, "r": -2.0}
BREATH_OF_H = -15.0

# Lengths.
STRESSED = {"a": 0.122, "e": 0.114, "o": 0.116, "y": 0.102, "i": 0.102, "u": 0.104}
UNSTRESSED = {"a": 0.080, "e": 0.072, "o": 0.074, "y": 0.066, "i": 0.066, "u": 0.066}
CONSONANTS = {
    "p": 0.086, "t": 0.082, "k": 0.090, "b": 0.070, "d": 0.064, "g": 0.074,
    "f": 0.086, "s": 0.100, "sh": 0.104, "kh": 0.088, "z": 0.078, "zh": 0.082, "h": 0.062,
    "ts": 0.112, "ch": 0.112, "dz": 0.100, "dzh": 0.100,
    "m": 0.068, "n": 0.062, "l": 0.060, "j": 0.056, "v": 0.058, "w": 0.062,
}
TAP = 0.040  # one beat of the tongue in р
