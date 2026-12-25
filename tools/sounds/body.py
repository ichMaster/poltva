"""Her own body and the ground under it: steps, swimming, landing, breath and pain."""

import numpy as np

from synth import (
    Track, band, beside, bubble, bubbles, fall, filtered, grains, hiss, high, joined, knock, low, moving_band,
    plate, ringing, rustle, shape, spread, unit, varied, vault, wander,
)

# A leather sole with a nailed heel: frequency, time to fall by 60 dB, weight.
SOLE = [
    (165.0, 0.050, 0.35), (340.0, 0.040, 0.5), (640.0, 0.030, 0.8), (1080.0, 0.022, 1.0), (1750.0, 0.016, 1.1),
    (2700.0, 0.012, 1.0), (4100.0, 0.009, 0.8), (6200.0, 0.006, 0.5),
]
# Planks on chains, with air under them.
DECK = [
    (92.0, 0.16, 0.6), (141.0, 0.15, 0.8), (208.0, 0.13, 1.0), (296.0, 0.11, 0.9), (418.0, 0.09, 0.9),
    (566.0, 0.07, 0.8), (790.0, 0.055, 0.75), (1090.0, 0.042, 0.65), (1520.0, 0.030, 0.55), (2150.0, 0.020, 0.45),
]


def _tread(rng, length, heel, toe, toe_at):
    """The force of a foot: the heel, a small second contact right after it, then the ball."""
    force = Track(length)
    force.add(knock(spread(rng, heel, 0.2)), 0.001)
    force.add(knock(heel * 0.8), 0.001 + rng.uniform(0.006, 0.015), rng.uniform(0.15, 0.4))
    force.add(knock(spread(rng, toe, 0.2)), toe_at, rng.uniform(0.4, 0.7))
    return force.data


def _weight(rng, length, lowest=62.0):
    """The dull part: the ground takes the weight of a person."""
    body = [(lowest, 0.09, 1.0), (lowest * 1.62, 0.07, 0.8), (lowest * 2.5, 0.05, 0.4)]
    return unit(ringing(knock(0.012), varied(rng, body, 0.08), length))


def step_stone(rng, _variant):
    length = 0.32
    toe_at = rng.uniform(0.075, 0.105)
    clack = unit(ringing(_tread(rng, length, 0.0005, 0.0011, toe_at), varied(rng, SOLE, 0.07), length))
    rolling = shape(length, (0.0, 0.5), (0.03, 0.2), (toe_at, 0.7), (toe_at + 0.05, 0.35), (0.24, 0.0), (length, 0.0))
    grit = unit(grains(rng, length, 700.0 * rolling, 2200.0, 7500.0, 0.007))
    scuff = unit(filtered(hiss(rng, length), joined(band(2400.0, 0.8), low(5200.0))) * rolling ** 2)
    damp = unit(bubbles(rng, length, 90.0 * rolling, 0.7, 2.0))
    step = clack + 0.20 * _weight(rng, length) + 0.16 * grit + 0.07 * scuff + 0.05 * damp
    return vault(step, 0.10, length)


def step_wood(rng, variant):
    length = 0.35
    toe_at = rng.uniform(0.08, 0.11)
    deck = varied(rng, DECK, 0.05)
    force = _tread(rng, length, 0.0011, 0.0022, toe_at)
    # A loose plank touches its beam once more.
    force += Track(length).add(knock(0.0016), toe_at + rng.uniform(0.02, 0.04), 0.12).data
    boards = unit(ringing(force, deck, length))
    tap = unit(ringing(_tread(rng, length, 0.0005, 0.0012, toe_at), varied(rng, SOLE, 0.07), length))
    rolling = shape(length, (0.0, 0.4), (0.04, 0.15), (toe_at, 0.8), (toe_at + 0.09, 0.0), (length, 0.0))
    scuff = unit(filtered(hiss(rng, length), joined(high(900.0), low(2600.0), low(4200.0))) * rolling)
    step = boards + 0.8 * tap + 0.20 * _weight(rng, length, 55.0) + 0.06 * scuff
    if variant in (2, 5):
        step += 0.07 * _creak(rng, length, toe_at)
    # The chains take the weight and move a little.
    chain = [(f, 0.05, 1.0) for f in rng.uniform(1900.0, 5200.0, 5)]
    links = Track(length)
    for _ in range(3):
        links.add(knock(0.0004), rng.uniform(0.04, 0.2), rng.uniform(0.3, 1.0))
    step += 0.02 * unit(ringing(links.data, chain, length))
    return vault(step, 0.08, length)


def _creak(rng, length, start):
    """Wood that sticks and slips along a nail."""
    slips = Track(length)
    at = start
    gap = rng.uniform(0.0075, 0.0095)
    while at < start + 0.13:
        slips.add(knock(0.0007), at, rng.uniform(0.5, 1.0) * np.sin(np.pi * (at - start) / 0.13))
        gap *= rng.uniform(0.95, 1.03)
        at += gap
    return unit(ringing(slips.data, [(520.0, 0.03, 1.0), (930.0, 0.025, 0.8), (1480.0, 0.02, 0.6), (2300.0, 0.012, 0.3)], length))


def step_metal(rng, _variant):
    length = 0.35
    toe_at = rng.uniform(0.08, 0.11)
    # An iron plate that lies on its frame: the frame and the foot swallow most of the ringing.
    sheet = plate(rng, 118.0, 110, 1.7, 0.30, 3.0)
    force = _tread(rng, length, 0.0004, 0.0012, toe_at)
    iron = unit(ringing(force, sheet, length))
    # The plate jumps on its frame.
    chatter = Track(length)
    at = 0.012
    while at < 0.12:
        chatter.add(knock(0.0004), at, np.exp(-at / 0.04) * rng.uniform(0.4, 1.0))
        at += rng.uniform(0.009, 0.024)
    frame = [(spread(rng, f, 0.05), 0.06, w) for f, w in ((870.0, 0.8), (1630.0, 1.0), (2510.0, 0.8), (3720.0, 0.6), (5300.0, 0.3))]
    rattle = unit(ringing(chatter.data, frame, length))
    step = iron + 0.30 * rattle + 0.14 * _weight(rng, length)
    return vault(step, 0.08, length)


def step_soft(rng, _variant):
    """Damp silt or a mat: no heel is heard, only weight, cloth and a little water."""
    length = 0.30
    press = shape(length, (0.0, 0.0), (0.012, 1.0), (0.06, 0.4), (0.10, 0.6), (0.20, 0.08), (length, 0.0))
    dull = filtered(hiss(rng, length), joined(high(130.0), low(520.0), low(1000.0))) * press
    slip = filtered(hiss(rng, length), joined(high(500.0), low(1500.0))) * press ** 2 * np.maximum(0.6 + 0.5 * wander(rng, length, 60.0), 0.0)
    suck = bubbles(rng, length, 70.0 * press, 2.0, 6.5, rise=0.25)
    weight = unit(ringing(knock(0.022), varied(rng, [(58.0, 0.11, 1.0), (97.0, 0.08, 0.8), (150.0, 0.05, 0.4)], 0.08), length))
    return 0.7 * weight + 0.75 * unit(dull) + 0.16 * unit(slip) + 0.16 * unit(suck)


def step_water(rng, _variant):
    """A foot goes into the water: a slap, the hole that closes behind it, bubbles, drops."""
    length = 0.35
    slap = filtered(hiss(rng, length), joined(high(450.0), low(3600.0), low(5500.0))) * fall(length, 0.005, 0.16)
    wash = moving_band(rng, length, shape(length, (0.0, 500.0), (0.12, 1300.0), (length, 700.0)), 1.8)
    wash *= shape(length, (0.0, 0.1), (0.09, 1.0), (0.2, 0.55), (length, 0.0))
    hole = Track(length)
    for _ in range(3):
        hole.add(bubble(rng.uniform(9.0, 19.0), 0.2), rng.uniform(0.02, 0.11), rng.uniform(0.5, 1.0))
    cloud = bubbles(rng, length, shape(length, (0.0, 80.0), (0.05, 420.0), (0.16, 260.0), (length, 60.0)), 0.9, 6.0, 0.7)
    drops = bubbles(rng, length, shape(length, (0.0, 0.0), (0.12, 60.0), (0.25, 130.0), (length, 60.0)), 0.5, 1.5, 0.5)
    step = 0.65 * unit(slap) + 0.45 * unit(wash) + 0.36 * unit(hole.data) + 0.75 * unit(cloud) + 0.18 * unit(drops)
    return vault(step, 0.10, length)


def swim(rng, _variant):
    """One stroke: the arm pushes the water away, the water closes behind it."""
    length = 0.9
    peak = rng.uniform(0.24, 0.32)
    push = moving_band(rng, length, shape(length, (0.0, 260.0), (peak, 760.0), (0.6, 380.0), (length, 300.0)), 1.7)
    push *= shape(length, (0.0, 0.0), (peak, 1.0), (0.55, 0.35), (length, 0.0))
    foam = filtered(hiss(rng, length), joined(high(900.0), low(3200.0)))
    foam *= shape(length, (0.0, 0.0), (peak + 0.05, 1.0), (0.6, 0.2), (length, 0.0)) * np.maximum(0.6 + 0.4 * wander(rng, length, 25.0), 0.0)
    cloud = bubbles(rng, length, shape(length, (0.0, 0.0), (0.05, 4.0), (peak, 190.0), (0.5, 130.0), (length, 0.0)), 1.2, 9.0, 0.8, rise=0.18)
    drops = bubbles(rng, length, shape(length, (0.0, 0.0), (0.4, 12.0), (0.65, 34.0), (length, 8.0)), 0.7, 2.2, 0.4)
    return vault(0.7 * unit(push) + 0.16 * unit(foam) + 0.65 * unit(cloud) + 0.16 * unit(drops), 0.10, length)


def land(rng, _variant):
    """Both feet after a fall, the knees and the clothes give way."""
    length = 0.38
    second = rng.uniform(0.018, 0.034)
    force = Track(length).add(knock(0.0009), 0.001).add(knock(0.0013), second, rng.uniform(0.6, 0.9)).data
    soles = unit(ringing(force, varied(rng, SOLE, 0.07), length))
    weight = Track(length).add(_weight(rng, length, 48.0)).add(_weight(rng, length, 54.0), second, 0.8).data
    clothes = rustle(rng, length, shape(length, (0.0, 0.1), (0.07, 1.0), (0.2, 0.4), (length, 0.0)))
    grit = grains(rng, length, shape(length, (0.0, 420.0), (0.06, 200.0), (0.2, 30.0), (length, 0.0)), 2000.0, 6500.0, 0.007)
    return vault(0.5 * unit(weight) + 0.9 * soles + 0.16 * unit(clothes) + 0.12 * unit(grit), 0.12, length)


# Breath. The mouth is a row of resonances; the air that rushes through it is the only source,
# there is no voice in it.


def _mouth(openness, size=1.0):
    """Openness 0: the teeth nearly closed, 1: a wide open mouth. A larger size sounds lower."""
    first, second, third = 380.0 + 330.0 * openness, 1450.0 - 150.0 * openness, 2550.0
    return joined(
        beside((1.0, band(first / size, 3.5)), (0.75, band(second / size, 5.0)), (0.45, band(third / size, 6.0)), (0.16, band(3900.0 / size, 4.0))),
        low(5200.0),
    )


def _breath(rng, length, openness, strength, size=1.0, flutter=0.0):
    air = filtered(hiss(rng, length), _mouth(openness, size))
    unrest = np.maximum(1.0 + flutter * wander(rng, length, 13.0), 0.1)
    return unit(air * unrest * strength)


def _grunt(rng, length, size, openness, clothes):
    """Air pressed out by a blow: the throat opens at once and closes slowly."""
    strength = shape(length, (0.0, 0.0), (0.014, 1.0), (0.07, 0.65), (0.18, 0.16), (length, 0.0))
    air = _breath(rng, length, openness, strength, size, 0.15)
    # The chest: a dull push without a pitch.
    chest = filtered(hiss(rng, length), joined(high(95.0), low(260.0 / size), low(420.0 / size))) * strength ** 1.5
    cloth = rustle(rng, length, shape(length, (0.0, 0.4), (0.05, 1.0), (0.2, 0.3), (length, 0.0)))
    return air + 0.5 * unit(chest) + clothes * unit(cloth)


def hurt(rng, _variant):
    return _grunt(rng, 0.36, spread(rng, 1.0, 0.04), rng.uniform(0.45, 0.8), 0.14)


def guard_hurt(rng, _variant):
    length = 0.42
    grunt = _grunt(rng, length, spread(rng, 1.12, 0.04), rng.uniform(0.3, 0.6), 0.30)
    return vault(grunt, 0.14, length)


def breath_strained(rng, _variant):
    """Two breaths of somebody who holds the air back: short, narrow, not steady."""
    track = Track(4.0, loop=True)
    for start in (0.0, 2.0 + rng.uniform(-0.06, 0.06)):
        part = spread(rng, 0.62, 0.06)
        drawn = shape(part, (0.0, 0.0), (0.4 * part, 0.8), (0.75 * part, 1.0), (part, 0.0))
        track.add(_breath(rng, part, 0.15, drawn, 0.94, 0.30), start + 0.05, 0.62)
        # The throat closes and lets the air go in a tremble.
        part = spread(rng, 0.85, 0.06)
        pressed = shape(part, (0.0, 0.0), (0.05, 1.0), (0.3 * part, 0.55), (0.6 * part, 0.42), (part, 0.0))
        track.add(_breath(rng, part, 0.45, pressed, 1.0, 0.42), start + 0.88, 1.0)
    return track.data


def breath_gasp(rng, _variant):
    """She comes up: a sharp breath in through the open mouth, then a short one out."""
    length = 0.85
    track = Track(length)
    drawn = shape(0.46, (0.0, 0.0), (0.05, 0.75), (0.26, 1.0), (0.40, 0.35), (0.46, 0.0))
    air = moving_band(rng, 0.46, shape(0.46, (0.0, 1100.0), (0.25, 2100.0), (0.46, 1500.0)), 1.5) * drawn
    track.add(_breath(rng, 0.46, 0.95, drawn, spread(rng, 0.97, 0.03), 0.1), 0.0, 0.8)
    track.add(unit(air), 0.0, 0.5)
    out = shape(0.32, (0.0, 0.0), (0.05, 1.0), (0.15, 0.5), (0.32, 0.0))
    track.add(_breath(rng, 0.32, 0.7, out, 1.0, 0.15), 0.52, 0.38)
    # Water runs off her face.
    wet = bubbles(rng, length, shape(length, (0.0, 90.0), (0.2, 40.0), (length, 12.0)), 0.6, 2.4, 0.5)
    return track.data + 0.10 * unit(wet)
