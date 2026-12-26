"""Her own body and the ground under it: steps, swimming, landing, breath and pain. The guard has
the same body and the same pain, only larger."""

import numpy as np

from synth import (
    Track, band, beside, bubble, bubbles, contacts, fall, filtered, grains, hiss, high, joined, knock, low, modes,
    moving_band, plate, ringing, rustle, samples, shape, spoken, spread, throat, unit, varied, wander,
)

# What the feet stand on is the same for all steps, and each step meets it at another place.
FLOORS = np.random.default_rng(1853)
# Slabs of stone on brick: dull, and gone at once.
SLAB = modes(FLOORS, 130.0, 7500.0, 60, 8.0, -0.22, 0.4)
# Planks on chains with air under them. The lowest ones are the deck, the others single planks.
DECK = modes(FLOORS, 104.0, 4600.0, 64, 11.0, -0.12, 0.35, 0.13)
# A boot: a sole of leather in layers, and a heel with nails.
BOOT = modes(FLOORS, 260.0, 6800.0, 38, 5.0, -0.35, 0.35)
NAILS = modes(FLOORS, 2600.0, 9800.0, 26, 34.0, 0.2, 0.5)


def _tread(rng, length, hard, toe_at):
    """The force of a foot. The heel does not hit like a hammer: its edge touches, the rest follows
    within some thousandths of a second. Then the sole rolls over the ground, and the ball of the
    foot comes down more softly. hard is how long the hardest contact lasts."""
    force = Track(length)
    edge = rng.uniform(0.003, 0.007)
    force.add(knock(spread(rng, hard, 0.25)), 0.001, rng.uniform(0.35, 0.6))
    force.add(knock(spread(rng, 1.6 * hard, 0.25)), 0.001 + edge, 1.0)
    force.add(knock(2.2 * hard), 0.001 + edge + rng.uniform(0.006, 0.013), rng.uniform(0.15, 0.4))
    force.add(knock(spread(rng, 3.0 * hard, 0.3)), toe_at, rng.uniform(0.35, 0.65))
    force.add(knock(spread(rng, 2.4 * hard, 0.3)), toe_at + rng.uniform(0.006, 0.018), rng.uniform(0.15, 0.4))
    return force.data


def _roll(rng, length, toe_at, hard):
    """The sole rubs the ground while it rolls: strongest at the heel and at the ball, and once
    more when the toe pushes off."""
    off = min(toe_at + rng.uniform(0.10, 0.13), length - 0.05)
    press = shape(length, (0.0, 0.0), (0.006, 1.0), (0.035, 0.25), (toe_at, 0.9), (toe_at + 0.04, 0.3), (off, rng.uniform(0.25, 0.6)), (off + 0.035, 0.0), (length, 0.0))
    return press, contacts(rng, length, 5200.0 * press, hard)


def _weight(rng, length, lowest=62.0):
    """The dull part: the ground takes the weight of a person."""
    body = modes(rng, lowest, 4.2 * lowest, 7, 3.6, 0.7)
    return unit(ringing(knock(0.012), body, length))


def step_stone(rng, _variant):
    length = 0.32
    toe_at = rng.uniform(0.075, 0.110)
    force = _tread(rng, length, 0.00030, toe_at)
    press, rubbing = _roll(rng, length, toe_at, 0.00020)
    slab = unit(ringing(force, varied(rng, SLAB, 0.05, 0.7), length))
    boot = unit(ringing(force, varied(rng, BOOT, 0.04, 0.5), length))
    nails = unit(ringing(force + 0.0010 * rubbing, varied(rng, NAILS, 0.03, 0.8), length))
    scuff = unit(ringing(rubbing, varied(rng, SLAB + BOOT, 0.05, 0.5), length))
    # Sand and crumbs of mortar between the sole and the stone.
    grit = unit(grains(rng, length, 1500.0 * press ** 1.5, 1700.0, 8500.0, 0.0045))
    damp = unit(bubbles(rng, length, 120.0 * press, 0.6, 1.8))
    step = 0.65 * slab + 0.75 * boot + 0.14 * nails + 0.13 * scuff + 0.11 * grit + 0.04 * damp + 0.15 * _weight(rng, length)
    return step


def step_wood(rng, variant):
    length = 0.35
    toe_at = rng.uniform(0.08, 0.115)
    force = _tread(rng, length, 0.0006, toe_at)
    press, rubbing = _roll(rng, length, toe_at, 0.0005)
    # A loose plank comes back to its beam.
    loose = Track(length)
    for at in (0.022, toe_at + 0.028):
        loose.add(knock(0.0018), at + rng.uniform(-0.006, 0.010), rng.uniform(0.04, 0.22))
    deck = varied(rng, DECK, 0.04, 0.7)
    boards = unit(ringing(force + loose.data, deck, length))
    boot = unit(ringing(force, varied(rng, BOOT, 0.04, 0.5), length))
    scuff = unit(ringing(rubbing, deck[len(deck) // 3:] + BOOT, length))
    # The whole deck hangs in chains and gives way under her.
    hollow = unit(ringing(knock(0.007), varied(rng, [(71.0, 0.17, 0.5), (96.0, 0.15, 0.8), (133.0, 0.13, 1.0), (178.0, 0.10, 0.8), (241.0, 0.08, 0.5)], 0.07), length))
    step = boards + 0.42 * boot + 0.09 * scuff + 0.17 * hollow
    if variant in (2, 5):
        step += 0.13 * creak(rng, length, toe_at, 0.14)
    links = Track(length)
    for _ in range(rng.integers(2, 6)):
        links.add(knock(0.0004), rng.uniform(0.03, 0.2), rng.uniform(0.2, 1.0) ** 2)
    step += 0.025 * unit(ringing(links.data, modes(rng, 1700.0, 7000.0, 16, 40.0, 0.2), length))
    return step


# A plank that rubs along its nail. The nail makes it stick, and the plank makes it loud.
CREAKS = modes(FLOORS, 340.0, 4800.0, 34, 24.0, -0.05, 0.25)


def creak(rng, length, start, lasting, slow=70.0, fast=135.0):
    """Wood that sticks to a nail and slips, again and again. The faster it slips, the more it
    is a tone; it is slowest where the load turns."""
    slips = Track(length)
    at, end = start, min(start + lasting, length - 0.03)
    bow = rng.uniform(0.35, 0.65)
    while at < end:
        way = (at - start) / (end - start)
        slips.add(knock(rng.uniform(0.0003, 0.0009)), at, rng.uniform(0.35, 1.0) * np.sin(np.pi * way) ** 0.6)
        rate = slow + (fast - slow) * np.exp(-((way - bow) / 0.33) ** 2)
        at += rng.uniform(0.82, 1.18) / rate
    return unit(ringing(slips.data, varied(rng, CREAKS, 0.05, 0.6), length))


def step_metal(rng, _variant):
    length = 0.35
    toe_at = rng.uniform(0.08, 0.11)
    force = _tread(rng, length, 0.0004, toe_at)
    press, rubbing = _roll(rng, length, toe_at, 0.0003)
    # An iron plate that lies on its frame: the frame and the foot swallow most of the ringing, and
    # more while the whole sole stands on it.
    sheet = [(f, 0.45 * d, w * min(f / 420.0, 1.0) ** 0.8) for f, d, w in plate(rng, 112.0, 130, 1.7, 0.32, 3.2)]
    iron = unit(ringing(force + 0.0008 * rubbing, sheet, length))
    # The plate jumps on its frame.
    chatter = Track(length)
    at = 0.010
    while at < 0.13:
        chatter.add(knock(rng.uniform(0.0002, 0.0006)), at, np.exp(-at / 0.045) * rng.uniform(0.3, 1.0))
        at += rng.uniform(0.006, 0.024)
    rattle = unit(ringing(chatter.data, modes(rng, 620.0, 8200.0, 34, 45.0, 0.1, 0.4), length))
    boot = unit(ringing(force, varied(rng, BOOT + NAILS, 0.04, 0.5), length))
    grit = unit(grains(rng, length, 700.0 * press ** 1.5, 2200.0, 8500.0, 0.005))
    step = iron + 0.34 * rattle + 0.42 * boot + 0.05 * grit + 0.12 * _weight(rng, length)
    return step


def step_soft(rng, _variant):
    """Damp silt or a mat: no heel is heard, only weight, cloth and a little water. The silt holds
    the sole and lets it go with a small suck."""
    length = 0.30
    off = rng.uniform(0.185, 0.215)
    press = shape(length, (0.0, 0.0), (0.014, 1.0), (0.06, 0.4), (0.10, 0.62), (0.165, 0.10), (length, 0.0))
    mud = modes(rng, 95.0, 1500.0, 26, 2.6, 0.55)
    dull = unit(ringing(contacts(rng, length, 2600.0 * press, 0.0016), mud, length))
    slip = filtered(hiss(rng, length), joined(high(450.0), low(1500.0))) * press ** 2 * np.maximum(0.55 + 0.6 * wander(rng, length, 70.0), 0.0)
    suck = moving_band(rng, length, shape(length, (0.0, 380.0), (off, 420.0), (off + 0.05, 1150.0), (length, 1300.0)), 0.8)
    suck *= shape(length, (0.0, 0.0), (off - 0.02, 0.0), (off + 0.022, 1.0), (off + 0.055, 0.0), (length, 0.0))
    wet = bubbles(rng, length, 170.0 * press, 0.9, 5.0, 0.6, rise=0.25)
    weight = unit(ringing(knock(0.022), modes(rng, 52.0, 230.0, 7, 3.0, 0.6), length))
    return 0.50 * weight + 0.85 * dull + 0.14 * unit(slip) + 0.10 * unit(suck) + 0.13 * unit(wet)


def step_water(rng, _variant):
    """A foot goes into the water: a slap, the hole that closes behind it, bubbles, drops. Then the
    leg pushes the water aside."""
    length = 0.35
    slap = filtered(hiss(rng, length), joined(high(420.0), low(3400.0), low(5500.0))) * fall(length, 0.004, 0.13)
    slap *= np.maximum(0.8 + 0.5 * wander(rng, length, 170.0), 0.1)
    closes = rng.uniform(0.07, 0.11)
    wash = moving_band(rng, length, shape(length, (0.0, 420.0), (closes, 1250.0), (0.22, 820.0), (length, 600.0)), 2.0)
    wash *= shape(length, (0.0, 0.1), (closes, 1.0), (0.2, 0.55), (length, 0.0)) * np.maximum(0.75 + 0.45 * wander(rng, length, 40.0), 0.1)
    # The hole closes in many pieces and not as one large bubble.
    hole = Track(length)
    for _ in range(9):
        hole.add(bubble(rng.uniform(3.5, 11.0), rng.uniform(0.15, 0.5)), closes + rng.normal(0.0, 0.028) + 0.02, rng.uniform(0.2, 1.0))
    cloud = bubbles(rng, length, shape(length, (0.0, 60.0), (0.03, 420.0), (closes, 900.0), (0.2, 420.0), (length, 90.0)), 0.6, 4.2, 0.55, rise=0.2)
    drops = bubbles(rng, length, shape(length, (0.0, 0.0), (0.12, 60.0), (0.22, 190.0), (length, 90.0)), 0.4, 1.3, 0.4, rise=0.3)
    step = 0.62 * unit(slap) + 0.60 * unit(wash) + 0.30 * unit(hole.data) + 0.75 * unit(cloud) + 0.18 * unit(drops) + 0.16 * _weight(rng, length, 74.0)
    return step


def swim(rng, _variant):
    """One stroke: the arm pushes the water away, the water closes behind it. A little foam runs
    along her sleeve."""
    length = 0.9
    peak = rng.uniform(0.22, 0.32)
    push = moving_band(rng, length, shape(length, (0.0, 230.0), (peak, spread(rng, 720.0, 0.12)), (0.6, 380.0), (length, 270.0)), 2.0)
    push *= shape(length, (0.0, 0.0), (peak, 1.0), (0.55, 0.35), (length, 0.0)) * np.maximum(0.8 + 0.35 * wander(rng, length, 18.0), 0.1)
    foam = moving_band(rng, length, shape(length, (0.0, 1500.0), (peak + 0.05, 2700.0), (length, 1500.0)), 1.6)
    foam *= shape(length, (0.0, 0.0), (peak + 0.05, 1.0), (0.6, 0.2), (length, 0.0)) * np.maximum(0.5 + 0.6 * wander(rng, length, 30.0), 0.0)
    cloud = bubbles(rng, length, shape(length, (0.0, 0.0), (0.05, 10.0), (peak, 520.0), (0.5, 330.0), (length, 0.0)), 0.7, 6.0, 0.6, rise=0.2)
    lap = bubbles(rng, length, shape(length, (0.0, 0.0), (peak, 8.0), (0.5, 26.0), (length, 0.0)), 5.0, 12.0, 0.6, rise=0.3)
    drops = bubbles(rng, length, shape(length, (0.0, 0.0), (0.4, 16.0), (0.62, 55.0), (length, 12.0)), 0.5, 1.9, 0.3, rise=0.35)
    return 0.75 * unit(push) + 0.18 * unit(foam) + 0.60 * unit(cloud) + 0.16 * unit(lap) + 0.15 * unit(drops)


def land(rng, _variant):
    """Both feet after a fall, the knees and the clothes give way."""
    length = 0.38
    second = rng.uniform(0.018, 0.036)
    force = Track(length).add(knock(0.0005), 0.001).add(knock(0.0011), 0.006, 0.7)
    force.add(knock(0.0006), second, rng.uniform(0.6, 0.9)).add(knock(0.0015), second + 0.007, 0.5)
    ground = unit(ringing(force.data, varied(rng, SLAB, 0.06, 0.6), length))
    boots = unit(ringing(force.data, varied(rng, BOOT + NAILS[::3], 0.05, 0.5), length))
    weight = Track(length).add(_weight(rng, length, 47.0)).add(_weight(rng, length, 55.0), second, 0.8).data
    clothes = rustle(rng, length, shape(length, (0.0, 0.1), (0.07, 1.0), (0.2, 0.4), (length, 0.0)), 500.0, 3800.0)
    sliding = shape(length, (0.0, 0.0), (0.012, 1.0), (0.05, 0.4), (0.12, 0.5), (0.22, 0.0), (length, 0.0))
    scuff = unit(ringing(contacts(rng, length, 5000.0 * sliding, 0.0003), varied(rng, SLAB + BOOT, 0.05), length))
    grit = grains(rng, length, 900.0 * sliding, 1700.0, 7500.0, 0.006)
    return 0.42 * unit(weight) + 0.55 * ground + 0.75 * boots + 0.16 * unit(clothes) + 0.16 * scuff + 0.11 * unit(grit)


# Breath. The mouth is a row of resonances. Where only air rushes through it there is no voice.


def _mouth(openness, size=1.0):
    """Openness 0: the teeth nearly closed, 1: a wide open mouth. A larger size sounds lower."""
    first, second, third = 380.0 + 330.0 * openness, 1450.0 - 150.0 * openness, 2550.0
    return joined(
        beside((1.0, band(first / size, 3.5)), (0.75, band(second / size, 5.0)), (0.45, band(third / size, 6.0)), (0.22, band(3900.0 / size, 4.0)), (0.10, band(6100.0 / size, 2.5))),
        low(7200.0),
    )


def _breath(rng, length, openness, strength, size=1.0, flutter=0.0):
    air = filtered(hiss(rng, length), _mouth(openness, size))
    # Air that rushes is never even: whirls come and go within hundredths of a second.
    unrest = np.maximum(1.0 + flutter * wander(rng, length, 13.0) + 0.22 * wander(rng, length, 90.0), 0.1)
    return unit(air * unrest * strength)


def _groan(rng, length, pitches, effort, strength, mouth, rough, size=1.0):
    """The voice in a sound of pain, without a word. pitches: points of (time, hertz)."""
    voice = throat(rng, shape(length, *pitches), effort * np.ones(samples(length)), rough) * strength
    return unit(spoken(voice, *[(at, first / size, second / size, third / size, 1.5) for at, first, second, third in mouth]))


def _grunt(rng, length, size, openness, clothes):
    """Air pressed out by a blow: the throat opens at once and closes slowly."""
    strength = shape(length, (0.0, 0.0), (0.014, 1.0), (0.07, 0.65), (0.18, 0.16), (min(0.32, 0.95 * length), 0.0), (length, 0.0))
    air = _breath(rng, length, openness, strength, size, 0.15)
    # The chest: a dull push without a pitch.
    chest = filtered(hiss(rng, length), joined(high(95.0), low(260.0 / size), low(420.0 / size))) * strength ** 1.5
    cloth = rustle(rng, length, shape(length, (0.0, 0.4), (0.05, 1.0), (0.2, 0.3), (length, 0.0)))
    return air + 0.4 * unit(chest) + clothes * unit(cloth)


def grunt(rng, length, pitch, opened, lasting):
    """The short push of voice and air of a man who swings something heavy with a shut mouth.
    pitch and opened, the first resonance, are in hertz."""
    strength = shape(length, (0.0, 0.0), (0.022, 1.0), (0.5 * lasting, 0.7), (lasting, 0.0), (length, 0.0))
    curve = ((0.0, 1.12 * pitch), (0.05, pitch), (lasting, 0.78 * pitch), (length, 0.75 * pitch))
    mouth = ((0.0, 0.7 * opened, 1050.0, 2350.0), (0.05, opened, 1150.0, 2400.0), (length, 0.6 * opened, 950.0, 2300.0))
    voice = _groan(rng, length, curve, 0.45, strength, mouth, 0.035)
    out = shape(length, (0.0, 0.0), (0.03, 0.5), (lasting, 0.9), (min(1.55 * lasting, 0.97 * length), 0.0), (length, 0.0))
    return unit(voice + 0.40 * _breath(rng, length, 0.25, out, 1.14, 0.2))


def hurt(rng, variant):
    """The blow takes her breath: a short voice that breaks off, and then she draws in air."""
    length = 0.62
    high_at = (318.0, 352.0, 296.0)[variant - 1]
    lasting = (0.17, 0.13, 0.21)[variant - 1]
    strength = shape(length, (0.0, 0.0), (0.012, 0.8), (0.035, 1.0), (0.6 * lasting, 0.6), (lasting, 0.0), (length, 0.0))
    pitch = ((0.0, 0.80 * high_at), (0.03, high_at), (lasting, 0.66 * high_at), (length, 0.6 * high_at))
    mouth = ((0.0, 620.0, 1500.0, 2850.0), (0.05, 820.0, 1420.0, 2900.0), (lasting, 560.0, 1250.0, 2800.0))
    voice = _groan(rng, length, pitch, 0.75, strength, mouth, 0.022)
    grunt = _grunt(rng, length, spread(rng, 0.92, 0.04), rng.uniform(0.5, 0.8), 0.12)
    drawn = shape(length, (0.0, 0.0), (0.33, 0.0), (0.42, 0.8), (0.52, 1.0), (0.60, 0.0), (length, 0.0))
    return 0.62 * voice + 0.55 * grunt + 0.16 * _breath(rng, length, 0.35, drawn, 0.90, 0.2)


def guard_hurt(rng, variant):
    """A man who is hit through a coat: the voice is pressed out of him and gives way."""
    length = 0.55
    top = (178.0, 156.0, 205.0)[variant - 1]
    lasting = (0.30, 0.38, 0.24)[variant - 1]
    strength = shape(length, (0.0, 0.0), (0.016, 0.9), (0.05, 1.0), (0.55 * lasting, 0.55), (lasting, 0.0), (length, 0.0))
    pitch = ((0.0, 0.78 * top), (0.04, top), (0.5 * lasting, 0.84 * top), (lasting, 0.55 * top), (length, 0.5 * top))
    vowel = ((700.0, 1150.0), (560.0, 980.0), (650.0, 1450.0))[variant - 1]
    mouth = ((0.0, 0.75 * vowel[0], vowel[1], 2450.0), (0.06, vowel[0], vowel[1], 2500.0), (lasting, 0.62 * vowel[0], 0.85 * vowel[1], 2350.0))
    voice = _groan(rng, length, pitch, 0.80, strength, mouth, 0.040)
    grunt = _grunt(rng, length, spread(rng, 1.14, 0.04), rng.uniform(0.3, 0.6), 0.30)
    return 0.80 * voice + 0.52 * grunt


def breath_strained(rng, _variant):
    """Two breaths of somebody who holds the air back: short, narrow, not steady. A trace of voice
    is in what she lets go, because the throat is nearly shut."""
    track = Track(4.0, loop=True)
    for start in (0.0, 2.0 + rng.uniform(-0.06, 0.06)):
        part = spread(rng, 0.62, 0.06)
        drawn = shape(part, (0.0, 0.0), (0.4 * part, 0.8), (0.75 * part, 1.0), (part, 0.0))
        track.add(_breath(rng, part, 0.15, drawn, 0.90, 0.30), start + 0.05, 0.62)
        # Between the teeth the air hisses.
        teeth = moving_band(rng, part, shape(part, (0.0, 3600.0), (0.7 * part, 5200.0), (part, 4300.0)), 0.8) * drawn
        track.add(unit(teeth), start + 0.05, 0.10)
        # The throat closes and lets the air go in a tremble.
        part = spread(rng, 0.85, 0.06)
        pressed = shape(part, (0.0, 0.0), (0.05, 1.0), (0.3 * part, 0.55), (0.6 * part, 0.42), (part, 0.0))
        tremble = np.maximum(0.72 + 0.4 * wander(rng, part, 9.0), 0.05)
        track.add(_breath(rng, part, 0.45, pressed * tremble, 0.95, 0.30), start + 0.88, 1.0)
        pitch = ((0.0, 246.0), (0.12, 262.0), (part, 214.0))
        whimper = _groan(rng, part, pitch, 0.10, pressed ** 2 * tremble ** 2, ((0.0, 330.0, 1250.0, 2800.0), (part, 300.0, 1150.0, 2750.0)), 0.030)
        track.add(whimper, start + 0.88, 0.13)
    return track.data


def breath_gasp(rng, _variant):
    """She comes up: a sharp breath in through the open mouth, then a short one out."""
    length = 0.95
    track = Track(length)
    part = 0.46
    drawn = shape(part, (0.0, 0.0), (0.04, 0.7), (0.24, 1.0), (0.40, 0.4), (part, 0.0))
    air = moving_band(rng, part, shape(part, (0.0, 1100.0), (0.25, 2300.0), (part, 1600.0)), 1.5) * drawn
    track.add(_breath(rng, part, 0.95, drawn, spread(rng, 0.92, 0.03), 0.1), 0.0, 0.8)
    track.add(unit(air), 0.0, 0.5)
    # Who draws in air so fast sometimes draws a voice with it.
    pitch = ((0.0, 300.0), (0.18, spread(rng, 520.0, 0.08)), (part, 380.0))
    voice = _groan(rng, part, pitch, 0.08, shape(part, (0.0, 0.0), (0.09, 0.4), (0.22, 1.0), (0.33, 0.0), (part, 0.0)), ((0.0, 600.0, 1500.0, 2900.0), (part, 780.0, 1450.0, 2900.0)), 0.035)
    track.add(voice, 0.0, 0.15)
    out = shape(0.36, (0.0, 0.0), (0.04, 1.0), (0.15, 0.5), (0.36, 0.0))
    track.add(_breath(rng, 0.36, 0.7, out, 0.95, 0.15), 0.53, 0.40)
    # Water runs off her face.
    wet = bubbles(rng, length, shape(length, (0.0, 160.0), (0.2, 80.0), (length, 14.0)), 0.5, 2.2, 0.4, rise=0.3)
    return track.data + 0.11 * unit(wet)
