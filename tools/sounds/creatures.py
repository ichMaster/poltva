"""The feeler, which lives in the water, and the mason guard."""

import numpy as np

from body import grunt
from synth import (
    RATE, Track, bubble, bubbles, contacts, fall, filtered, hiss, high, joined, knock, low, modes, moving_band,
    ringing, rough, rustle, shape, spoken, spread, throat, unit, varied, wander,
)

# The feeler has no lungs to roar with and no throat to growl with. It hears, and what it gives off
# comes from what it hears with: hard ridges at the roots of its whiskers that snap, wet skin that
# sticks and comes loose, and air that it presses out through narrow slits under the water. Nothing
# in it is an even rattle, and nothing is a cry.
RIDGES = np.random.default_rng(1611)
# A ridge as long as a finger with a hollow below it.
HOLLOW = modes(RIDGES, 820.0, 7800.0, 22, 11.0, 0.25, 0.35)


def _wet_click(rng, pitch):
    """A ridge snaps over another one: a tick that is really two, the hollow behind it rings very
    shortly, the skin comes loose, and a small bubble goes up."""
    length = 0.06
    # pitch 1 is the usual size.
    hollow = [(f * pitch, d / pitch, w) for f, d, w in varied(rng, HOLLOW, 0.05, 0.8)]
    force = Track(length).add(rough(rng, 0.00022)).add(knock(0.0003), rng.uniform(0.0012, 0.0055), rng.uniform(0.2, 0.9))
    click = unit(ringing(force.data, hollow, length))
    skin = shape(length, (0.0, 0.0), (0.004, 0.3), (rng.uniform(0.010, 0.022), 1.0), (0.034, 0.0), (length, 0.0))
    smack = unit(ringing(contacts(rng, length, 2600.0 * skin, 0.0005), modes(rng, 500.0, 3200.0, 14, 3.5, 0.2), length))
    out = Track(length).add(click).add(smack, 0.0, rng.uniform(0.15, 0.40))
    return out.add(bubble(rng.uniform(1.5, 3.4) / pitch, 0.3), rng.uniform(0.006, 0.018), rng.uniform(0.15, 0.45)).data


def _hiss(rng, strength, colour):
    """Air through narrow wet slits: it hisses and spits, because water runs back into them.
    colour is a curve in hertz."""
    length = len(strength) / RATE
    spits = np.exp(0.55 * wander(rng, length, 34.0) + 0.35 * wander(rng, length, 120.0))
    air = moving_band(rng, length, colour, 0.75) + 0.55 * moving_band(rng, length, 0.42 * colour, 0.8)
    foam = bubbles(rng, length, 700.0 * np.maximum(strength, 0.0), 0.4, 1.7, 0.4, rise=0.25)
    return unit(unit(air * spits * strength) + 0.35 * unit(foam * np.maximum(strength, 0.0)))


def _surge(rng, length, peak, end, lowest, highest):
    """A body pushes water in front of it."""
    way = moving_band(rng, length, shape(length, (0.0, lowest), (peak, highest), (length, lowest)), 2.2)
    way *= shape(length, (0.0, 0.0), (peak, 1.0), (0.5 * (peak + end), 0.4), (end, 0.0), (length, 0.0)) * np.maximum(0.8 + 0.35 * wander(rng, length, 16.0), 0.1)
    cloud = bubbles(rng, length, shape(length, (0.0, 0.0), (peak, 620.0), (end, 60.0), (length, 0.0)), 0.8, 7.0, 0.7, rise=0.2)
    return unit(way) + 0.8 * unit(cloud)


def feeler_idle(rng, _variant):
    """Single quiet clicks and small groups, without a beat; a breath of air through the slits; the
    ripples around the whiskers."""
    length = 6.0
    out = Track(length, loop=True)
    at = 0.25
    while at < length - 0.5:
        pitch = rng.uniform(0.75, 1.35)
        strength = rng.uniform(0.45, 1.0)
        for _ in range(rng.integers(1, 6)):
            out.add(_wet_click(rng, spread(rng, pitch, 0.10)), at, strength * rng.uniform(0.35, 1.0))
            at += 0.045 + rng.exponential(0.075)
        at += rng.uniform(0.35, 1.05)
    for at, part, gain in ((1.15, 0.75, 1.0), (4.05, 0.95, 0.75)):
        strength = shape(part, (0.0, 0.0), (0.3 * part, 0.8), (0.55 * part, 1.0), (part, 0.0))
        out.add(_hiss(rng, strength, shape(part, (0.0, 2600.0), (0.5 * part, 3700.0), (part, 2300.0))), at, 0.17 * gain)
    lapping = moving_band(rng, length, 430.0 * 2.0 ** (0.35 * wander(rng, length, 0.9, loop=True)), 1.5, loop=True)
    lapping *= np.maximum(0.45 + 0.5 * wander(rng, length, 1.1, loop=True), 0.05)
    ripple = bubbles(rng, length, 16.0 * np.maximum(0.5 + wander(rng, length, 1.0, loop=True), 0.05), 1.4, 7.0, 0.5, loop=True, rise=0.25)
    return unit(out.data) + 0.18 * unit(lapping) + 0.34 * unit(ripple)


def swarm(rng, _variant):
    """Very many of them in one water: wet skin slides over wet skin, backs roll over in the water,
    ridges snap here and there and never all at once, and air escapes in bubbles."""
    length = 6.0
    slides = Track(length, loop=True)
    for _ in range(23):
        part = rng.uniform(0.35, 0.9)
        pull = shape(part, (0.0, 0.0), (rng.uniform(0.3, 0.6) * part, 1.0), (part, 0.0))
        skin = moving_band(rng, part, shape(part, (0.0, spread(rng, 620.0, 0.3)), (part, spread(rng, 900.0, 0.3))), 1.3) * pull
        squeak = ringing(contacts(rng, part, 900.0 * pull, 0.0006), modes(rng, 420.0, 2600.0, 12, 4.0, 0.3), part)
        slides.add(unit(skin) + 0.45 * unit(squeak), rng.uniform(0.0, length), rng.uniform(0.3, 1.0))
    rolls = Track(length, loop=True)
    for _ in range(9):
        rolls.add(unit(_surge(rng, 0.8, 0.3, 0.75, 210.0, spread(rng, 760.0, 0.25))), rng.uniform(0.0, length), rng.uniform(0.25, 0.9))
    clicks = Track(length, loop=True)
    for _ in range(80):
        clicks.add(_wet_click(rng, rng.uniform(0.65, 1.5)), rng.uniform(0.0, length), rng.uniform(0.1, 1.0) ** 1.6)
    air = Track(length, loop=True)
    for _ in range(4):
        air.add(_gurgle(rng, 0.9, 0.0, 0.6, 0.07, 8.0), rng.uniform(0.0, length), rng.uniform(0.4, 1.0))
    return unit(slides.data) + 0.8 * unit(rolls.data) + 0.7 * unit(clicks.data) + 0.35 * unit(air.data)


def feeler_alert(rng, variant):
    """It has heard something: it stops, a few hard clicks search the place, air breaks out, and
    the water moves towards the player."""
    length = 1.2
    out = Track(length)
    moments = ((0.004, 0.075, 0.24, 0.40, 0.455), (0.004, 0.19, 0.25, 0.43, 0.61))[variant - 1]
    for at, gain, pitch in zip(moments, (0.9, 0.55, 1.0, 0.7, 0.5), (0.80, 1.10, 0.72, 1.0, 1.25)):
        at += rng.uniform(0.0, 0.012)
        out.add(_wet_click(rng, pitch), at, gain)
        # A ridge that snaps so hard takes its neighbours along.
        for _ in range(rng.integers(1, 4)):
            out.add(_wet_click(rng, pitch * rng.uniform(1.1, 1.6)), at + rng.uniform(0.008, 0.045), gain * rng.uniform(0.12, 0.4))
    strength = shape(length, (0.0, 0.0), (0.10, 0.15), (0.34, 0.55), (0.62, 1.0), (0.80, 0.35), (1.0, 0.0), (length, 0.0))
    air = _hiss(rng, strength, shape(length, (0.0, 2300.0), (0.62, 4600.0), (1.0, 2900.0), (length, 2500.0)))
    water = _surge(rng, length, 0.62, 1.15, 230.0, 820.0)
    return unit(out.data) + 0.55 * air + 0.50 * unit(water)


def feeler_hiss(rng, variant):
    """The warning before the blow, as long as the wind-up: it presses its air out ever harder
    through ever narrower slits, and its ridges snap faster and faster."""
    length = 0.78
    highest = (5600.0, 4700.0)[variant - 1]
    strength = shape(length, (0.0, 0.0), (0.04, 0.45), (0.30, 0.6), (0.62, 1.0), (0.70, 0.8), (0.76, 0.0), (length, 0.0))
    air = _hiss(rng, strength, shape(length, (0.0, 1900.0), (0.25, 2700.0), (0.68, highest), (length, highest)))
    clicks = Track(length)
    at, gap = 0.01, 0.105
    while at < 0.68:
        clicks.add(_wet_click(rng, spread(rng, 0.8 + 0.8 * at, 0.08)), at, 0.45 + 0.7 * at)
        at += gap * rng.uniform(0.85, 1.15)
        gap *= 0.87
    # What drips from the head that rises.
    drops = bubbles(rng, length, shape(length, (0.0, 260.0), (0.18, 120.0), (0.6, 30.0), (length, 0.0)), 0.4, 1.8, 0.35, rise=0.3)
    return air + 0.62 * unit(clicks.data) + 0.16 * unit(drops)


def _slap(rng, length, weight):
    """A wet side of the body comes down on stone: the skin claps, the weight behind it follows."""
    skin = filtered(hiss(rng, length), joined(high(330.0), low(3000.0), low(4600.0))) * fall(length, 0.0015, 0.045)
    skin *= np.maximum(0.8 + 0.5 * wander(rng, length, 170.0), 0.05)
    body = ringing(knock(0.005), modes(rng, 70.0, 360.0, 10, 4.0, 0.5), length)
    suck = bubbles(rng, length, shape(length, (0.0, 0.0), (0.05, 260.0), (length, 0.0)), 0.5, 3.0, 0.5, rise=0.3)
    return unit(skin) + weight * unit(body) + 0.35 * unit(suck)


def feeler_crawl(rng, _variant):
    """It drags itself over wet stone: with every wave of its body one side scrapes and then slaps
    down, four times a second and not quite evenly; the whiskers tick on the ground ahead."""
    length = 3.0
    out = Track(length, loop=True)
    beats = 12
    for beat in range(beats):
        at = (beat + rng.uniform(-0.12, 0.12)) * length / beats
        gain = rng.uniform(0.6, 1.0) * (1.0 if beat % 2 == 0 else 0.8)
        part = 0.24
        pull = shape(part, (0.0, 0.0), (0.09, 1.0), (0.17, 0.6), (part, 0.0))
        grit = ringing(contacts(rng, part, 2100.0 * pull, 0.0004), modes(rng, 700.0, 4200.0, 16, 3.0, 0.2), part)
        drag = moving_band(rng, part, shape(part, (0.0, 520.0), (0.12, spread(rng, 1250.0, 0.2)), (part, 600.0)), 1.6) * pull
        out.add(0.75 * unit(grit) + unit(drag), at % length, 0.7 * gain)
        out.add(_slap(rng, 0.22, spread(rng, 0.8, 0.2)), (at + 0.15) % length, 0.55 * gain)
        for _ in range(rng.integers(0, 4)):
            out.add(_wet_click(rng, rng.uniform(1.1, 1.8)), (at + rng.uniform(0.0, 0.25)) % length, 0.25 * rng.uniform(0.4, 1.0))
    return out.data


def feeler_burst(rng, variant):
    """It throws itself out: air and water break out before it, its weight comes down on the stone,
    slides and slaps, and the water that came with it runs off."""
    length = 1.3
    lands = (0.27, 0.32)[variant - 1]
    strength = shape(length, (0.0, 0.0), (0.015, 1.0), (0.16, 0.75), (lands + 0.1, 0.2), (0.7, 0.0), (length, 0.0))
    air = _hiss(rng, strength, shape(length, (0.0, 3000.0), (0.1, 5200.0), (0.5, 2600.0), (length, 2200.0)))
    out = Track(length).add(unit(_surge(rng, 0.5, 0.10, 0.42, 300.0, 1700.0)), 0.0, 0.9)
    out.add(_thrash(rng, 0.8, [(0.0, 1.0), (0.13, 0.5)]), 0.02, 0.9)
    out.add(_slap(rng, 0.4, 1.3), lands, 1.5)
    for at, gain in ((0.17, 0.7), (0.35, 0.45), (0.56, 0.25)):
        out.add(_slap(rng, 0.25, 0.7), lands + at * rng.uniform(0.9, 1.1), gain)
    clicks = Track(length)
    for _ in range(14):
        clicks.add(_wet_click(rng, rng.uniform(0.7, 1.5)), rng.uniform(0.0, 0.6), rng.uniform(0.2, 1.0))
    runs_off = bubbles(rng, length, shape(length, (0.0, 0.0), (lands, 500.0), (0.8, 160.0), (length, 0.0)), 0.5, 4.0, 0.5, rise=0.25)
    return unit(out.data) + 0.5 * air + 0.3 * unit(clicks.data) + 0.3 * unit(runs_off)


def feeler_strike(rng, _variant):
    """It leaps, and a long whisker whips through the air and comes down when the leap ends."""
    length = 0.74
    peak = rng.uniform(0.205, 0.225)
    speed = shape(length, (0.0, 0.0), (peak, 1.0), (peak + 0.09, 0.05), (length, 0.0)) ** 2
    whip = moving_band(rng, length, shape(length, (0.0, 420.0), (peak, spread(rng, 2700.0, 0.1)), (peak + 0.09, 900.0), (length, 600.0)), 0.7) * speed
    rush = moving_band(rng, length, 900.0 + 4200.0 * speed, 1.6) * speed ** 1.5
    # Drops fly off the whisker before it comes down.
    sprayed = bubbles(rng, length, shape(length, (0.0, 90.0), (peak, 420.0), (peak + 0.05, 0.0), (length, 0.0)), 0.35, 1.2, 0.3, rise=0.3)
    lash = Track(length)
    slap = filtered(hiss(rng, 0.2), joined(high(420.0), low(3600.0), low(5200.0))) * fall(0.2, 0.0015, 0.11) * np.maximum(0.8 + 0.5 * wander(rng, 0.2, 190.0), 0.05)
    lash.add(unit(slap), peak + 0.012, 1.0)
    lash.add(unit(ringing(knock(0.0035), modes(rng, 105.0, 520.0, 12, 4.0, 0.5), 0.2)), peak + 0.012, 0.6)
    start = peak + 0.02
    cloud = bubbles(rng, length, shape(length, (0.0, 30.0), (start, 60.0), (start + 0.05, 820.0), (0.53, 170.0), (length, 0.0)), 0.6, 6.0, 0.6, rise=0.2)
    drops = bubbles(rng, length, shape(length, (0.0, 0.0), (0.36, 0.0), (0.47, 170.0), (length, 40.0)), 0.4, 1.4, 0.3, rise=0.3)
    return 0.52 * unit(whip) + 0.24 * unit(rush) + 0.12 * unit(sprayed) + lash.data + 0.62 * unit(cloud) + 0.15 * unit(drops)


def _thrash(rng, length, places):
    """The body beats the water at these times, each time more weakly or strongly as given."""
    out = Track(length)
    for at, gain in places:
        part = 0.34
        slap = moving_band(rng, part, shape(part, (0.0, 480.0), (0.05, spread(rng, 1300.0, 0.2)), (part, 420.0)), 2.2)
        slap *= shape(part, (0.0, 0.0), (0.02, 1.0), (0.13, 0.35), (part, 0.0)) * np.maximum(0.8 + 0.45 * wander(rng, part, 70.0), 0.05)
        cloud = bubbles(rng, part, shape(part, (0.0, 160.0), (0.06, 850.0), (part, 40.0)), 0.7, 6.5, 0.65, rise=0.2)
        body = ringing(knock(0.005), modes(rng, 85.0, 420.0, 10, 3.5, 0.5), part)
        out.add(0.8 * unit(slap) + unit(cloud) + 0.35 * unit(body), at, gain)
    return unit(out.data)


def _gurgle(rng, length, start, end, gap, largest):
    """Air leaves its body in large bubbles, one after another; each drags small ones along."""
    out = Track(length)
    at = start
    while at < end:
        rest = 1.0 - (at - start) / (end - start)
        gain = (0.35 + 0.65 * rest) * rng.uniform(0.4, 1.0)
        radius = largest * rng.uniform(0.3, 1.0)
        out.add(bubble(radius, rng.uniform(0.25, 0.7)), at, gain)
        for _ in range(rng.integers(1, 5)):
            out.add(bubble(radius * rng.uniform(0.12, 0.4), 0.4), at + rng.uniform(0.0, 0.05), 0.35 * gain * rng.random())
        at += gap * rng.uniform(0.5, 1.7) * (1.6 - 0.6 * rest)
    return unit(out.data)


def feeler_hurt(rng, variant):
    """A torn burst of clicks, air that is driven out of the slits, one beat on the water."""
    length = 0.7
    clicks = Track(length)
    at = 0.002
    while at < 0.24:
        clicks.add(_wet_click(rng, spread(rng, 1.45 - 2.2 * at, 0.16)), at, rng.uniform(0.25, 1.0) * (1.0 - 2.8 * at))
        at += 0.006 + rng.exponential(0.013)
    strength = shape(length, (0.0, 0.0), (0.02, 1.0), (0.12, 0.7), (0.30 + 0.06 * variant, 0.0), (length, 0.0))
    air = _hiss(rng, strength, shape(length, (0.0, 5200.0), (0.3, 2600.0), (length, 2200.0)))
    beats = _thrash(rng, length, [(0.05, 1.0), (rng.uniform(0.27, 0.32), 0.5)])
    return 0.8 * unit(clicks.data) + 0.60 * air + 0.70 * beats + 0.42 * _gurgle(rng, length, 0.04, 0.5, 0.030, 9.0)


def feeler_die(rng, _variant):
    """It beats the water ever more weakly, the clicks come apart, the last air rises."""
    length = 2.2
    clicks = Track(length)
    at, gap = 0.01, 0.022
    while at < 1.55:
        clicks.add(_wet_click(rng, spread(rng, 1.25 - 0.38 * at, 0.12)), at, rng.uniform(0.3, 1.0) * np.exp(-1.1 * at))
        at += gap * rng.uniform(0.35, 1.7)
        gap *= 1.13
    beats = _thrash(rng, length, [(0.02, 1.0), (0.30, 0.75), (0.66, 0.5), (1.05, 0.24)])
    strength = shape(length, (0.0, 0.0), (0.05, 1.0), (0.4, 0.55), (0.9, 0.28), (1.5, 0.0), (length, 0.0))
    breath = _hiss(rng, strength, shape(length, (0.0, 4600.0), (0.8, 2500.0), (length, 1700.0)))
    air = _gurgle(rng, length, 0.15, 1.95, 0.050, 10.0)
    sinking = moving_band(rng, length, shape(length, (0.0, 420.0), (length, 210.0)), 1.6) * shape(length, (0.0, 0.0), (0.4, 1.0), (1.3, 0.4), (length, 0.0))
    return 0.6 * unit(clicks.data) + 0.9 * beats + 0.38 * breath + 0.50 * air + 0.22 * unit(sinking)


# The guard: a man in a wet coat with a hammer. He says no word.


# A shout: how long it lasts, the points of its pitch as shares of the length and in hertz, and the
# mouth: share of the length, first and second resonance.
SHOUTS = (
    # From an open sound to a narrow one: he calls to the others.
    (0.46, ((0.0, 178.0), (0.16, 262.0), (0.55, 296.0), (1.0, 214.0)), ((0.0, 640.0, 1450.0), (0.35, 800.0, 1720.0), (1.0, 480.0, 1980.0))),
    # Short and low: something is there.
    (0.28, ((0.0, 158.0), (0.22, 232.0), (1.0, 172.0)), ((0.0, 560.0, 1000.0), (0.4, 760.0, 1180.0), (1.0, 520.0, 920.0))),
    # Two pushes of one breath.
    (0.58, ((0.0, 190.0), (0.14, 248.0), (0.36, 214.0), (0.52, 288.0), (0.7, 304.0), (1.0, 206.0)), ((0.0, 680.0, 1300.0), (0.36, 600.0, 1180.0), (0.6, 860.0, 1380.0), (1.0, 620.0, 1120.0))),
)


def guard_alert(rng, variant):
    """He has noticed something and shouts, without a word. The breath comes first, and his things
    move: the coat, the wire of the lantern."""
    length = 1.0
    lasting, pitches, mouth = SHOUTS[variant - 1]
    start = 0.055
    voiced = length - start
    strength = [(0.0, 0.0), (0.035, 0.85), (0.35 * lasting, 1.0), (0.75 * lasting, 0.75), (lasting, 0.0), (voiced, 0.0)]
    if variant == 3:
        strength[2:4] = [(0.30 * lasting, 0.80), (0.42 * lasting, 0.25), (0.55 * lasting, 1.0), (0.82 * lasting, 0.7)]
    strength = shape(voiced, *strength)
    pitch = shape(voiced, *[(share * lasting, hertz) for share, hertz in pitches], (voiced, pitches[-1][1]))
    # The harder he shouts, the harder the folds close.
    effort = np.clip(0.35 + 0.65 * strength, 0.0, 1.0)
    voice = throat(rng, pitch, effort, 0.024) * strength
    air = filtered(hiss(rng, voiced), joined(high(500.0), low(5200.0))) * strength
    voice = spoken(unit(voice) + 0.07 * unit(air), *[(share * lasting, first, second, 2520.0, 1.25) for share, first, second in mouth])
    breath = filtered(hiss(rng, 0.12), joined(high(700.0), low(3600.0))) * shape(0.12, (0.0, 0.0), (0.045, 1.0), (0.12, 0.0))
    coat = rustle(rng, length, shape(length, (0.0, 0.2), (0.12, 1.0), (0.34, 0.2), (0.55, 0.4), (length, 0.0)), 380.0, 2800.0)
    out = Track(length).add(unit(voice), start, 1.0).add(unit(breath), 0.0, 0.09).add(unit(coat), 0.0, 0.05)
    out.add(_lantern(rng, 0.75, 0.05, 0.62), 0.12, 0.10)
    return out.data


def _lantern(rng, length, start, end):
    """The lantern swings on its wire: tin, glass, and the handle that knocks at both sides."""
    tin = modes(rng, 560.0, 6800.0, 34, 34.0, 0.15, 0.45, 0.07)
    out = Track(length)
    at = start
    while at < end:
        rest = 1.0 - (at - start) / (end - start)
        swing = 0.35 + 0.65 * np.abs(np.sin(np.pi * (at - start) / 0.21))
        out.add(ringing(rough(rng, 0.0004), varied(rng, tin, 0.02, 0.8), 0.09), at, rest ** 0.8 * swing * rng.uniform(0.2, 1.0))
        at += rng.uniform(0.018, 0.075)
    return unit(out.data)


def guard_strike(rng, variant):
    """A mason's hammer on a long handle, heavier and slower than the wrench, and the breath that he
    presses out with it."""
    length = 0.55
    peak = rng.uniform(0.21, 0.25)
    speed = shape(length, (0.0, 0.0), (peak, 1.0), (peak + 0.13, 0.15), (length, 0.0))
    air = moving_band(rng, length, 140.0 + spread(rng, 350.0, 0.1) * speed * (1.0 + 0.10 * wander(rng, length, 24.0)), 1.0) * speed ** 1.4
    handle = moving_band(rng, length, 450.0 + 1000.0 * speed, 1.5) * speed ** 2.6
    coat = rustle(rng, length, shape(length, (0.0, 0.5), (0.12, 1.0), (0.28, 0.3), (length, 0.0)), 400.0, 2800.0)
    low_at, vowel = ((128.0, 560.0), (142.0, 480.0), (118.0, 640.0))[variant - 1]
    push = grunt(rng, 0.30, low_at, vowel, 0.17)
    return unit(air) + 0.30 * unit(handle) + 0.18 * unit(coat) + Track(length).add(push, peak - 0.055, 0.42).data
