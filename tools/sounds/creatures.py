"""The feeler, which lives in the water, and the mason guard."""

import numpy as np

from synth import (
    Track, bubble, bubbles, fall, filtered, hiss, high, joined, knock, low, moving_band, ringing, rustle,
    samples, shape, spread, times, unit, varied, vault, wander,
)


def _wet_click(rng, pitch):
    """Two wet skins come apart: a tick, the hollow behind it rings very shortly, a small bubble."""
    length = 0.045
    hollow = [(pitch, 0.016, 1.0), (pitch * 1.9, 0.010, 0.6), (pitch * 3.1, 0.006, 0.35)]
    click = unit(ringing(knock(0.00035), varied(rng, hollow, 0.06), length))
    return Track(length).add(click).add(bubble(3000.0 / pitch * rng.uniform(0.8, 1.6), 0.3), rng.uniform(0.004, 0.012), 0.45).data


def _surge(rng, length, peak, end, lowest, highest):
    """A body pushes water in front of it."""
    way = moving_band(rng, length, shape(length, (0.0, lowest), (peak, highest), (length, lowest)), 2.0)
    way *= shape(length, (0.0, 0.0), (peak, 1.0), (0.5 * (peak + end), 0.4), (end, 0.0), (length, 0.0))
    cloud = bubbles(rng, length, shape(length, (0.0, 0.0), (peak, 330.0), (end, 40.0), (length, 0.0)), 1.1, 10.0, 0.8, rise=0.18)
    return unit(way) + 0.9 * unit(cloud)


def feeler_idle(rng, _variant):
    """Groups of quiet clicks with pauses, and the ripples around the whiskers."""
    length = 6.0
    out = Track(length, loop=True)
    at = 0.25
    while at < length - 0.5:
        pitch = rng.uniform(950.0, 1700.0)
        gap = rng.uniform(0.075, 0.13)
        strength = rng.uniform(0.45, 1.0)
        for number in range(rng.integers(2, 7)):
            out.add(_wet_click(rng, spread(rng, pitch, 0.08)), at, strength * rng.uniform(0.6, 1.0))
            at += gap * rng.uniform(0.8, 1.25)
            gap *= 1.05
        at += rng.uniform(0.35, 0.95)
    lapping = moving_band(rng, length, 430.0 * 2.0 ** (0.35 * wander(rng, length, 0.9, loop=True)), 1.5, loop=True)
    lapping *= np.maximum(0.45 + 0.5 * wander(rng, length, 1.1, loop=True), 0.05)
    ripple = bubbles(rng, length, 9.0 * np.maximum(0.5 + wander(rng, length, 1.0, loop=True), 0.05), 2.0, 9.0, 0.5, loop=True, rise=0.2)
    return unit(out.data) + 0.20 * unit(lapping) + 0.36 * unit(ripple)


def feeler_alert(rng, _variant):
    """It has heard something: fast clicks, then the water moves towards the player."""
    length = 1.2
    out = Track(length)
    at, gap = 0.004, 0.036
    while at < 0.62:
        out.add(_wet_click(rng, spread(rng, 1500.0 + 900.0 * at, 0.10)), at, (0.45 + at) * rng.uniform(0.7, 1.0))
        at += gap * rng.uniform(0.8, 1.2)
        gap *= 0.975
    water = _surge(rng, length, 0.56, 1.15, 240.0, 820.0)
    return vault(unit(out.data) + 0.55 * unit(water), 0.16, length)


def feeler_strike(rng, _variant):
    """A long whisker whips out of the water and comes down on it."""
    length = 0.62
    peak = rng.uniform(0.10, 0.13)
    whip = moving_band(rng, length, shape(length, (0.0, 420.0), (peak, spread(rng, 2700.0, 0.1)), (peak + 0.09, 900.0), (length, 600.0)), 0.9)
    whip *= shape(length, (0.0, 0.0), (peak, 1.0), (peak + 0.09, 0.05), (length, 0.0)) ** 2
    lash = Track(length)
    slap = filtered(hiss(rng, 0.2), joined(high(420.0), low(3600.0), low(5200.0))) * fall(0.2, 0.002, 0.10)
    lash.add(unit(slap), peak + 0.012, 1.0)
    lash.add(unit(ringing(knock(0.004), [(120.0, 0.08, 1.0), (205.0, 0.06, 0.6)], 0.2)), peak + 0.012, 0.6)
    start = peak + 0.02
    cloud = bubbles(rng, length, shape(length, (0.0, 30.0), (start, 30.0), (start + 0.05, 420.0), (0.42, 90.0), (length, 0.0)), 0.9, 8.0, 0.7)
    drops = bubbles(rng, length, shape(length, (0.0, 0.0), (0.25, 0.0), (0.36, 90.0), (length, 20.0)), 0.5, 1.6, 0.4)
    return vault(0.62 * unit(whip) + lash.data + 0.62 * unit(cloud) + 0.14 * unit(drops), 0.16, length)


def _thrash(rng, length, places):
    """The body beats the water at these times, each time more weakly or strongly as given."""
    out = Track(length)
    for at, gain in places:
        part = 0.34
        slap = moving_band(rng, part, shape(part, (0.0, 500.0), (0.05, 1300.0), (part, 450.0)), 2.0)
        slap *= shape(part, (0.0, 0.0), (0.035, 1.0), (0.13, 0.35), (part, 0.0))
        cloud = bubbles(rng, part, shape(part, (0.0, 60.0), (0.06, 420.0), (part, 20.0)), 1.0, 9.0, 0.8)
        out.add(0.8 * unit(slap) + unit(cloud), at, gain)
    return unit(out.data)


def _gurgle(rng, length, start, end, gap, largest):
    """Air leaves its throat in large bubbles, one after another."""
    out = Track(length)
    at = start
    while at < end:
        rest = 1.0 - (at - start) / (end - start)
        out.add(bubble(largest * rng.uniform(0.45, 1.0), 0.35), at, (0.35 + 0.65 * rest) * rng.uniform(0.5, 1.0))
        at += gap * rng.uniform(0.6, 1.5) * (1.6 - 0.6 * rest)
    return unit(out.data)


def feeler_hurt(rng, _variant):
    """A torn burst of clicks, a gurgle, one beat on the water."""
    length = 0.7
    clicks = Track(length)
    at, gap = 0.002, 0.013
    while at < 0.26:
        clicks.add(_wet_click(rng, spread(rng, 2300.0 - 3600.0 * at, 0.12)), at, rng.uniform(0.4, 1.0) * (1.0 - 2.6 * at))
        at += gap * rng.uniform(0.7, 1.4)
        gap *= 1.07
    hurt = 0.8 * unit(clicks.data) + 0.75 * _thrash(rng, length, [(0.05, 1.0), (rng.uniform(0.27, 0.32), 0.5)])
    return vault(hurt + 0.55 * _gurgle(rng, length, 0.02, 0.45, 0.032, 17.0), 0.16, length)


def feeler_die(rng, _variant):
    """It beats the water ever more weakly, the clicks come apart, the last air rises."""
    length = 2.2
    clicks = Track(length)
    at, gap = 0.01, 0.022
    while at < 1.55:
        clicks.add(_wet_click(rng, spread(rng, 1900.0 - 650.0 * at, 0.10)), at, rng.uniform(0.5, 1.0) * np.exp(-1.1 * at))
        at += gap * rng.uniform(0.8, 1.25)
        gap *= 1.13
    beats = _thrash(rng, length, [(0.02, 1.0), (0.30, 0.75), (0.66, 0.5), (1.05, 0.24)])
    air = _gurgle(rng, length, 0.15, 1.95, 0.055, 15.0)
    sinking = moving_band(rng, length, shape(length, (0.0, 420.0), (length, 210.0)), 1.6) * shape(length, (0.0, 0.0), (0.4, 1.0), (1.3, 0.4), (length, 0.0))
    return vault(0.6 * unit(clicks.data) + 0.9 * beats + 0.6 * air + 0.22 * unit(sinking), 0.18, length)


# The guard. He has no voice yet.


def _iron_ring(rng):
    """Partials of the ring in the wall. It is not quite round, so each one is a close pair. It
    lies against the bricks, so it does not ring for long."""
    found = []
    for ratio, decay, weight in (
        (0.83, 0.30, 0.6), (1.0, 0.36, 0.7), (2.41, 0.22, 0.7), (2.83, 0.28, 1.0), (4.72, 0.14, 0.6), (5.42, 0.17, 0.7), (8.77, 0.09, 0.45),
    ):
        f = 880.0 * ratio
        apart = f * rng.uniform(0.002, 0.005)
        found += [(f, decay, weight), (f + apart, decay * 0.85, weight * rng.uniform(0.4, 0.8))]
    return found


def _hammer(rng, length, at, gain, ring):
    """A hammer on the iron ring, which beats against the bricks behind it."""
    force = Track(length).add(knock(0.0003), at, gain).add(knock(0.0003), at + rng.uniform(0.013, 0.024), 0.22 * gain).data
    wall = Track(length).add(knock(0.0030), at + 0.001, gain).data
    dull = [(150.0, 0.06, 1.0), (270.0, 0.045, 0.8), (480.0, 0.035, 0.6), (820.0, 0.022, 0.3)]
    return ringing(force, ring, length), ringing(wall, dull, length)


def _lantern(rng, length, start, end):
    """The lantern swings on its wire: tin, glass, and the handle that knocks at both sides."""
    tin = [(610.0, 0.050, 0.7), (1090.0, 0.045, 0.9), (1830.0, 0.040, 1.0), (2870.0, 0.030, 0.8), (4150.0, 0.028, 0.5), (5700.0, 0.020, 0.3)]
    out = Track(length)
    at = start
    while at < end:
        rest = 1.0 - (at - start) / (end - start)
        swing = 0.35 + 0.65 * np.abs(np.sin(np.pi * (at - start) / 0.21))
        out.add(ringing(knock(0.0004), varied(rng, tin, 0.02, 0.6), 0.09), at, rest ** 0.8 * swing * rng.uniform(0.4, 1.0))
        at += rng.uniform(0.022, 0.060)
    return unit(out.data)


def guard_alert(rng, variant):
    length = 1.0
    if variant == 3:
        return vault(_lantern(rng, length, 0.004, 0.75), 0.22, length)
    blows = [(0.001, 0.8), (0.27, 1.0)] if variant == 1 else [(0.001, 0.75), (0.17, 0.85), (0.35, 1.0)]
    ring = _iron_ring(rng)
    iron, wall = np.zeros(samples(length)), np.zeros(samples(length))
    for at, gain in blows:
        parts = _hammer(rng, length, at * rng.uniform(0.95, 1.05), gain, ring)
        iron, wall = iron + parts[0], wall + parts[1]
    return vault(unit(iron) + 0.6 * unit(wall), 0.24, length)


def guard_strike(rng, _variant):
    """A mason's hammer on a long handle, heavier and slower than the wrench."""
    length = 0.45
    peak = rng.uniform(0.21, 0.25)
    air = moving_band(rng, length, shape(length, (0.0, 150.0), (peak, spread(rng, 480.0, 0.1)), (length, 190.0)), 1.2)
    air *= shape(length, (0.0, 0.0), (peak, 1.0), (peak + 0.13, 0.15), (length, 0.0)) ** 1.4
    handle = moving_band(rng, length, shape(length, (0.0, 500.0), (peak, 1250.0), (length, 600.0)), 0.9)
    handle *= shape(length, (0.0, 0.0), (peak, 1.0), (peak + 0.08, 0.1), (length, 0.0)) ** 2
    coat = rustle(rng, length, shape(length, (0.0, 0.5), (0.12, 1.0), (0.28, 0.3), (length, 0.0)), 400.0, 2600.0)
    return unit(air) + 0.26 * unit(handle) + 0.18 * unit(coat)
