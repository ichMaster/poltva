"""Things that stand in the level: the bell and the stoves."""

import numpy as np

from synth import (
    RATE, Track, filtered, hiss, high, joined, knock, low, moving_band, ringing, samples, shape, times, unit,
    varied, vault, wander,
)

# The partials of an old church bell of nearly two tonnes. For each one: its frequency next to
# the nominal; the time in which it falls by 60 dB; its strength right after the blow; the
# number of wave crests around the rim; how far apart the two halves are, in hertz. A bell is
# never quite round, so each partial is a close pair that beats slowly.
NOMINAL = 590.0
BELL = [
    (0.262, 30.0, 0.24, 2, 0.17),  # hum
    (0.492, 20.0, 0.36, 2, 0.31),  # prime, a little flat, as in old bells
    (0.598, 22.0, 0.62, 3, 0.43),  # minor third
    (0.746, 8.0, 0.16, 3, 0.60),  # fifth
    (1.000, 15.0, 1.00, 4, 0.52),  # nominal
    (1.258, 4.5, 0.10, 4, 0.90),
    (1.336, 4.5, 0.14, 2, 0.70),
    (1.502, 10.0, 0.80, 5, 0.75),
    (2.060, 7.0, 0.62, 6, 1.10),
    (2.670, 4.6, 0.42, 7, 1.30),
    (3.330, 3.0, 0.30, 8, 1.70),
    (4.050, 1.7, 0.21, 9, 2.10),
    (4.810, 1.2, 0.15, 10, 2.60),
    (5.600, 0.9, 0.11, 11, 3.10),
    (6.430, 0.7, 0.08, 12, 3.60),
    (7.300, 0.5, 0.06, 13, 4.20),
]
# The clapper hits one side and the other in turn: time and strength.
BLOWS = [(0.0, 1.0), (1.50, 0.96), (3.04, 1.0), (4.62, 0.94)]


def bell(rng, _variant):
    """One pull at the cable: four blows. It stays loud for bell_mask_s and then dies away."""
    length = 12.5
    t = times(length)
    out = np.zeros(len(t))
    crown = [(f, rng.uniform(0.07, 0.24), rng.uniform(0.3, 1.0)) for f in rng.uniform(2600.0, 8800.0, 34)]
    # The second half of a pair is weaker, and in step with the first at the blow.
    halves = [(rng.uniform(0.12, 0.32), rng.uniform(-0.6, 0.6), rng.uniform(0.85, 1.0)) for _ in BELL]
    for number, (at, strength) in enumerate(BLOWS):
        blow = np.zeros(len(t))
        since = t[: len(t) - samples(at)]
        for (ratio, decay, weight, crests, apart), (second, turn, faster) in zip(BELL, halves):
            f = NOMINAL * ratio
            # A softer blow has fewer high partials.
            weight *= strength ** (0.6 + 0.5 * ratio) * rng.uniform(0.85, 1.15)
            # Seen from the other side, a wave with an odd number of crests is upside down.
            side = -1.0 if number % 2 == 1 and crests % 2 == 1 else 1.0
            wave = np.sin(2.0 * np.pi * f * since) * np.exp(-6.91 * since / decay)
            wave += second * (np.sin(2.0 * np.pi * (f + apart) * since + turn) - np.sin(turn) * np.exp(-since * f)) * np.exp(-6.91 * since / (decay * faster))
            blow[samples(at):] += side * weight * wave
        clank = ringing(knock(0.0005), varied(rng, crown, 0.004), 0.5)
        thud = ringing(knock(0.004), varied(rng, [(118.0, 0.10, 1.0), (196.0, 0.08, 0.7), (330.0, 0.06, 0.4)], 0.03), 0.5)
        blow += Track(length).add(unit(clank), at, 0.40 * strength).add(unit(thud), at, 0.4 * strength).data
        out += blow
    # The metal needs a moment to swing in, so the blow is not a step.
    out = filtered(out, low(9000.0))
    out = vault(out, 0.14, length, size=6.0, decay=1.5)
    return out * shape(length, (0.0, 1.0), (7.5, 1.0), (length, 0.0))


def stove(rng, _variant):
    """Wood burns behind an iron door: the draught, crackling, now and then the sheet ticks."""
    length = 5.0
    draught = filtered(hiss(rng, length), joined(high(70.0), low(220.0), low(480.0)), loop=True)
    draught *= np.maximum(1.0 + 0.32 * wander(rng, length, 2.5, loop=True) + 0.18 * wander(rng, length, 9.0, loop=True), 0.2)
    flame = moving_band(rng, length, 720.0 * 2.0 ** (0.3 * wander(rng, length, 3.0, loop=True)), 1.6, loop=True)
    flame *= np.maximum(0.6 + 0.4 * wander(rng, length, 5.0, loop=True), 0.05)
    iron = [(310.0, 0.05, 0.5), (720.0, 0.04, 0.7), (1240.0, 0.03, 0.6), (2050.0, 0.022, 0.5), (3300.0, 0.015, 0.4)]
    sparks = Track(length, loop=True)
    # Sparks come in small bursts, and nearly all of them are weak.
    lively = np.maximum(0.5 + 0.9 * wander(rng, length, 2.0, loop=True), 0.06)
    for place in np.flatnonzero(rng.random(samples(length)) < 26.0 * lively / RATE):
        strength = min(rng.exponential() ** 2.2, 9.0)
        width = rng.uniform(0.00015, 0.0009)
        crack = unit(filtered(hiss(rng, 0.012), joined(high(900.0), low(0.5 / width))) * np.exp(-times(0.012) / (3.0 * width)))
        body = unit(ringing(knock(width), varied(rng, iron, 0.05), 0.08))
        sparks.add(Track(0.08).add(crack).add(body, 0.0, 0.45).data, place / RATE, strength)
    ticks = Track(length, loop=True)
    for at in (1.37, 3.92):
        ticks.add(unit(ringing(knock(0.0004), [(1720.0, 0.06, 1.0), (2890.0, 0.05, 0.7), (4400.0, 0.03, 0.4)], 0.12)), at, rng.uniform(0.6, 1.0))
    return 0.55 * unit(draught) + 0.16 * unit(flame) + 0.9 * unit(sparks.data) + 0.09 * ticks.data
