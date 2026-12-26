"""Things that stand in the level: the bell and the stoves."""

import numpy as np

from synth import (
    RATE, Track, filtered, hiss, high, joined, knock, low, modes, moving_band, ringing, samples, shape, times, unit,
    varied, wander,
)

# The partials of an old bronze bell of 1.2 m across, about a tonne, with a crack that runs up from
# its rim. For each one: its frequency next to the nominal; the time in which it falls by 60 dB; its
# strength right after the blow; the number of wave crests around the rim; how far apart the two
# halves are, in hertz; how strong the second half is. No bell is quite round, so each partial is a
# close pair that beats slowly. The crack makes the pairs of this one uneven and wider, and it
# eats the ringing: a whole bell of this size would hum for a minute.
# The music rests on the same D (tools/music/pieces.py), so this number is not free.
NOMINAL = 590.0
BELL = [
    (0.262, 28.0, 0.34, 2, 0.45, 0.55),  # hum
    (0.489, 13.0, 0.30, 2, 0.83, 0.70),  # prime, a little flat, as in old bells
    (0.597, 18.0, 0.62, 3, 1.18, 0.60),  # minor third
    (0.748, 7.5, 0.17, 3, 1.70, 0.60),  # fifth
    (1.000, 11.0, 0.95, 4, 1.45, 0.50),  # nominal
    (1.183, 2.6, 0.13, 3, 3.10, 0.80),
    (1.258, 2.8, 0.20, 4, 2.60, 0.70),
    (1.336, 2.8, 0.17, 2, 2.20, 0.80),
    (1.502, 6.5, 0.96, 5, 2.30, 0.55),
    (1.735, 1.9, 0.24, 5, 4.10, 0.80),
    (2.060, 4.5, 0.86, 6, 3.10, 0.50),
    (2.340, 1.3, 0.15, 6, 5.20, 0.80),
    (2.670, 2.4, 0.64, 7, 4.20, 0.55),
    (3.015, 1.0, 0.16, 7, 6.10, 0.80),
    (3.330, 1.6, 0.56, 8, 5.30, 0.55),
    (3.690, 0.8, 0.15, 8, 7.00, 0.80),
    (4.050, 1.1, 0.42, 9, 6.40, 0.60),
    (4.810, 0.8, 0.26, 10, 7.90, 0.60),
    (5.600, 0.6, 0.14, 11, 9.20, 0.60),
    (6.430, 0.45, 0.11, 12, 11.0, 0.60),
    (7.300, 0.36, 0.08, 13, 13.0, 0.60),
]
# The clapper hits one side and the other in turn: time and strength.
BLOWS = [(0.0, 1.20), (1.50, 0.92), (3.04, 0.98), (4.62, 0.92)]
# Up to this partial the rim swings far enough to close the crack.
CLOSES_CRACK = 1.0


def bell(rng, _variant):
    """One pull at the cable: four blows. It stays loud for bell_mask_s and then dies away."""
    length = 12.5
    t = times(length)
    out = np.zeros(len(t))
    crown = modes(rng, 1700.0, 9500.0, 70, 900.0, 0.25, 0.7, 0.55)
    lips = modes(rng, 900.0, 8200.0, 60, 90.0, 0.35, 0.5)
    turns = [(rng.uniform(-0.6, 0.6), rng.uniform(0.8, 1.0)) for _ in BELL]
    for number, (at, strength) in enumerate(BLOWS):
        blow, swing = np.zeros(len(t)), np.zeros(len(t))
        since = t[: len(t) - samples(at)]
        for (ratio, decay, weight, crests, apart, second), (turn, faster) in zip(BELL, turns):
            f = NOMINAL * ratio
            # A softer blow has fewer high partials.
            weight *= strength ** (0.6 + 0.5 * ratio) * rng.uniform(0.8, 1.2)
            # Seen from the other side, a wave with an odd number of crests is upside down.
            side = -1.0 if number % 2 == 1 and crests % 2 == 1 else 1.0
            # The clapper never meets the same spot, so the halves of a pair get other shares.
            share = second * rng.uniform(0.75, 1.25)
            wave = np.sin(2.0 * np.pi * f * since) * np.exp(-6.91 * since / decay)
            wave += share * (np.sin(2.0 * np.pi * (f + apart) * since + turn) - np.sin(turn) * np.exp(-since * f)) * np.exp(-6.91 * since / (decay * faster))
            blow[samples(at):] += side * weight * wave
            if ratio <= CLOSES_CRACK:
                swing[samples(at):] += side * weight * wave
        # While the rim swings far, the lips of the crack knock and rub against each other in the
        # rhythm of the lowest partials: the dry jar by which a cracked bell is known.
        near = np.maximum(swing / np.max(np.abs(swing)) - 0.30, 0.0) ** 1.5
        rub = near * (0.55 + 0.75 * np.abs(hiss(rng, length)))
        jar = ringing(np.diff(rub, prepend=0.0), lips, length)
        clang = ringing(knock(0.00055), varied(rng, crown, 0.004), 1.0)
        thud = ringing(knock(0.004), modes(rng, 85.0, 900.0, 26, 9.0, 0.6), 0.5)
        out += blow
        out += Track(length).add(unit(clang), at, 1.1 * strength).add(unit(thud), at, 0.30 * strength).add(unit(jar), 0.0, 0.85 * strength).data
    # The metal needs a moment to swing in, so the blow is not a step.
    out = filtered(out, low(9000.0))
    return out * shape(length, (0.0, 1.0), (7.5, 1.0), (length, 0.0))


def stove(rng, _variant):
    """Wood burns behind an iron door: the draught, crackling, now and then the sheet ticks."""
    length = 5.0
    draught = filtered(hiss(rng, length), joined(high(70.0), low(220.0), low(480.0)), loop=True)
    draught *= np.maximum(1.0 + 0.32 * wander(rng, length, 2.5, loop=True) + 0.18 * wander(rng, length, 9.0, loop=True), 0.2)
    flame = moving_band(rng, length, 720.0 * 2.0 ** (0.3 * wander(rng, length, 3.0, loop=True)), 1.6, loop=True)
    flame *= np.maximum(0.6 + 0.4 * wander(rng, length, 5.0, loop=True), 0.05)
    iron = modes(rng, 260.0, 5200.0, 36, 28.0, 0.15, 0.35, 0.06)
    sparks = Track(length, loop=True)
    # Sparks come in small bursts, and nearly all of them are weak.
    lively = np.maximum(0.5 + 0.9 * wander(rng, length, 2.0, loop=True), 0.06)
    for place in np.flatnonzero(rng.random(samples(length)) < 26.0 * lively / RATE):
        strength = min(rng.exponential() ** 2.2, 9.0)
        width = rng.uniform(0.00015, 0.0009)
        crack = unit(filtered(hiss(rng, 0.012), joined(high(900.0), low(0.5 / width))) * np.exp(-times(0.012) / (3.0 * width)))
        body = unit(ringing(knock(width), varied(rng, iron, 0.05, 0.7), 0.08))
        sparks.add(Track(0.08).add(crack).add(body, 0.0, 0.45).data, place / RATE, strength)
    ticks = Track(length, loop=True)
    for at in (1.37, 3.92):
        ticks.add(unit(ringing(knock(0.0004), modes(rng, 1300.0, 6500.0, 16, 70.0, 0.2, 0.4, 0.09), 0.12)), at, rng.uniform(0.6, 1.0))
    return 0.42 * unit(draught) + 0.18 * unit(flame) + 0.9 * unit(sparks.data) + 0.09 * ticks.data
