"""What is heard all the time: water, drops, wind, the people behind the curtains, wood and chains.

Water is made of what makes it sound: thousands of bubbles, slaps against brick and what runs back.
No sound here begins at regular times. The loops are long, and level/ambience.gd plays each of them
from several places at different speeds, so that the same moments never meet again.

The loops of water, rain and wind are not made to be played as they are. At the lower speeds of
level/ambience.tscn a brook becomes a canal, and a round lasts 15 seconds or longer. For the same
reason _packed() stores them faster still: that takes less room and loses only what lies above
what can be heard of them.

Above the station there has been no light and no traffic for sixty years: what comes down through
the grates is rain and wind.
"""

import numpy as np

from synth import (
    RATE, Track, bubble, bubbles, fall, filtered, grains, hiss, high, joined, knock, low, moving_band, ringing,
    rough, rustle, samples, shape, spread, times, unit, varied, vault, wander,
)

# Partials: frequency, time to fall by 60 dB, weight.
BOARD = [
    (118.0, 0.12, 0.8), (205.0, 0.11, 1.0), (331.0, 0.09, 0.95), (512.0, 0.07, 0.85), (790.0, 0.05, 0.6), (1230.0, 0.035, 0.4),
    (1890.0, 0.022, 0.25), (2900.0, 0.014, 0.12),
]
LINK = [
    (1130.0, 0.10, 0.5), (1870.0, 0.13, 0.9), (2640.0, 0.12, 1.0), (3710.0, 0.09, 0.8), (5230.0, 0.06, 0.55), (7100.0, 0.035, 0.3),
]
POT = [
    (430.0, 0.22, 0.6), (705.0, 0.30, 1.0), (1180.0, 0.26, 0.8), (1790.0, 0.20, 0.6), (2560.0, 0.14, 0.45), (3490.0, 0.09, 0.3),
]
# The resonances of the mouth for the vowels of the language, in hertz, of a man.
VOWELS = np.array([
    (740.0, 1230.0, 2480.0), (560.0, 1720.0, 2500.0), (400.0, 1850.0, 2520.0), (290.0, 2230.0, 2950.0),
    (510.0, 880.0, 2430.0), (320.0, 730.0, 2330.0),
])


def _level(sound):
    """The same sound at a mean strength of 1. For what goes on; unit() is for single hits."""
    return sound / np.sqrt(np.mean(sound ** 2))


def _echoing(sound, wet, size, decay):
    """The answer of a vault on a ring: the echo of the end is heard at the start."""
    length = len(sound) / RATE
    tail = np.concatenate((sound, np.zeros(samples(1.2 * decay))))
    return Track(length, loop=True).add(vault(tail, wet, size=size, decay=decay)).data


def _packed(sound, by):
    """The same round in a file that is shorter by this factor, and that has to be played slower by
    it. Nothing is lost below 22 kHz divided by the factor."""
    size = int(round(len(sound) / by))
    return np.fft.irfft(np.fft.rfft(sound)[: size // 2 + 1], size) * size / len(sound)


def _moments(rng, length, mean, evenness):
    """Times on a ring with irregular gaps. The higher the evenness, the more alike the gaps;
    1 is pure chance."""
    gaps = rng.gamma(evenness, 1.0, max(int(round(length / mean)), 1))
    return (np.cumsum(gaps) - rng.random() * gaps[0]) * length / np.sum(gaps) % length


def _some_bubbles(rng, length, count, smallest, largest, begin, spread_s, rise=0.2):
    """A few bubbles that come up after something has fallen in: many at first, then fewer."""
    out = Track(length)
    for _ in range(count):
        radius = smallest * (largest / smallest) ** rng.random()
        strength = (radius / largest) ** 0.8 * rng.uniform(0.2, 1.0)
        out.add(bubble(radius, rise * rng.uniform(0.3, 2.0)), begin + rng.exponential(spread_s), strength)
    return out.data


# Water that goes on.


def _lap(rng, size):
    """One small wave reaches the wall: it rises, slaps once or twice, and runs back."""
    length = 1.5
    out = Track(length)
    rises = rng.uniform(0.16, 0.34)
    lasts = rises + rng.uniform(0.25, 0.5)
    pitch = rng.uniform(470.0, 720.0) * size ** -0.4
    way = moving_band(rng, length, pitch * shape(length, (0.0, 0.7), (rises, 1.45), (lasts, 0.8), (length, 0.6)), 1.5)
    way *= shape(length, (0.0, 0.0), (rises, 1.0), (rises + 0.3 * (lasts - rises), 0.35), (lasts, 0.0), (length, 0.0))
    out.add(unit(way), 0.0, 0.42)
    at = rises
    for number in range(rng.integers(1, 4)):
        slap = filtered(hiss(rng, 0.25), joined(high(1.1 * pitch), low(4.0 * pitch), low(6.5 * pitch)))
        slap *= fall(0.25, rng.uniform(0.004, 0.014), rng.uniform(0.05, 0.13))
        out.add(unit(slap), at, 0.55 * 0.62 ** number * rng.uniform(0.6, 1.0))
        at += rng.uniform(0.05, 0.19)
    out.add(_some_bubbles(rng, length, rng.integers(4, 15), 1.5, 6.0 * size ** 0.5, 0.9 * rises, 0.11), 0.0, 0.85)
    out.add(_some_bubbles(rng, length, rng.integers(5, 16), 0.55, 1.4, lasts - 0.1, 0.16), 0.0, 0.24)
    return out.data


def canal(rng, _variant):
    """The canal at rest: lazy waves against brick, and now and then a bubble. Every lap is
    another one, and they come as they like, sometimes two at once."""
    length = 10.8
    out = Track(length, loop=True)
    for at in _moments(rng, length, 0.62, 1.7):
        size = rng.uniform(0.5, 1.5)
        out.add(_lap(rng, size), at, size * rng.uniform(0.25, 1.0) ** 1.3)
    lively = np.maximum(0.6 + 0.6 * wander(rng, length, 0.5, loop=True), 0.05)
    single = bubbles(rng, length, 5.0 * lively, 1.1, 5.5, 0.6, loop=True, rise=0.2)
    body = moving_band(rng, length, 360.0 * 2.0 ** (0.4 * wander(rng, length, 0.7, loop=True)), 1.7, loop=True)
    body *= np.maximum(0.7 + 0.45 * wander(rng, length, 0.8, loop=True), 0.1)
    mixed = _level(out.data) + 0.35 * _level(single) + 0.20 * _level(body)
    return _packed(_echoing(mixed, 0.42, 6.0, 1.0), 2.0)


def trickle(rng, _variant):
    """A thin stream over brick: a few rivulets, each with bubbles of its own size, that swell
    and nearly stop, each when it likes."""
    length = 14.4
    out = Track(length, loop=True)
    for middle, rate, strength in ((0.62, 70.0, 0.30), (0.95, 55.0, 0.55), (1.45, 38.0, 0.85), (2.3, 17.0, 1.0), (3.9, 4.0, 1.0)):
        swells = 0.75 * wander(rng, length, 0.55, loop=True) + 0.5 * wander(rng, length, 4.0, loop=True)
        density = rate * np.exp(swells - 0.4)
        for place in np.flatnonzero(rng.random(samples(length)) < density / RATE):
            radius = middle * np.exp(0.26 * rng.standard_normal())
            # Few bubbles are loud and most are weak, as in every real stream.
            loud = strength * np.exp(0.55 * rng.standard_normal())
            out.add(bubble(radius, 0.10 * rng.exponential()), place / RATE, loud * (radius / middle) ** 0.7)
    film = moving_band(rng, length, 2300.0 * 2.0 ** (0.3 * wander(rng, length, 1.0, loop=True)), 1.6, loop=True)
    film *= np.exp(0.35 * wander(rng, length, 0.9, loop=True) + 0.25 * wander(rng, length, 9.0, loop=True))
    return _packed(_echoing(_level(out.data) + 0.10 * _level(film), 0.40, 4.0, 0.9), 1.5)


def rush(rng, _variant):
    """A mass of water on its way: the weight below, waves that break over each other, air that
    is torn in. Something in it always swells while something else gives way."""
    length = 9.6
    mass = filtered(hiss(rng, length), joined(high(110.0), low(400.0), low(800.0)), loop=True)
    mass *= np.exp(0.22 * wander(rng, length, 1.1, loop=True))
    roar = moving_band(rng, length, 760.0 * 2.0 ** (0.22 * wander(rng, length, 1.4, loop=True)), 2.2, loop=True)
    roar *= np.exp(0.26 * wander(rng, length, 1.8, loop=True))
    out = 0.60 * _level(mass) + 0.80 * _level(roar)
    breaking = Track(length, loop=True)
    for at in _moments(rng, length, 0.24, 1.4):
        lasts = rng.uniform(0.35, 1.1)
        peak = lasts * rng.uniform(0.2, 0.45)
        pitch = rng.uniform(700.0, 1500.0)
        wave = moving_band(rng, lasts, pitch * shape(lasts, (0.0, 0.7), (peak, 1.4), (lasts, 0.75)), 1.7)
        wave *= shape(lasts, (0.0, 0.0), (peak, 1.0), (lasts, 0.0))
        air = shape(lasts, (0.0, 0.0), (peak, 330.0), (lasts, 30.0))
        breaking.add(_level(wave) + 1.1 * _level(bubbles(rng, lasts, air + 5.0, 1.6, 15.0, 0.9, rise=0.2)), at, rng.uniform(0.2, 1.0) ** 1.5)
    out += 0.95 * _level(breaking.data)
    cloud = bubbles(rng, length, 420.0 * np.exp(0.4 * wander(rng, length, 1.5, loop=True)), 1.8, 17.0, 0.8, loop=True, rise=0.2)
    out += 0.70 * _level(cloud)
    spray = moving_band(rng, length, 4300.0 * 2.0 ** (0.2 * wander(rng, length, 2.0, loop=True)), 1.6, loop=True)
    spray *= np.exp(0.5 * wander(rng, length, 1.6, loop=True))
    return _packed(_echoing(out + 0.07 * _level(spray), 0.45, 6.0, 1.3), 1.6)


def outlet_draw(rng, _variant):
    """The canal is drawn through the bars of its outlet: an even pull, threads of water that break
    behind the iron, and now and then a gulp of air that goes down with it. It lies low, below what a
    voice needs. The bus gives it the echo of its place."""
    length = 11.6
    pull = moving_band(rng, length, 250.0 * 2.0 ** (0.16 * wander(rng, length, 0.9, loop=True)), 1.7, loop=True)
    pull *= np.exp(0.16 * wander(rng, length, 1.3, loop=True))
    wash = moving_band(rng, length, 640.0 * 2.0 ** (0.25 * wander(rng, length, 1.7, loop=True)), 1.3, loop=True)
    wash *= np.exp(0.45 * wander(rng, length, 1.6, loop=True) + 0.2 * wander(rng, length, 7.0, loop=True))
    behind = bubbles(rng, length, 55.0 * np.exp(0.5 * wander(rng, length, 1.4, loop=True)), 2.4, 11.0, 0.8, loop=True, rise=0.2)
    gulps = Track(length, loop=True)
    for at in _moments(rng, length, 1.3, 1.6):
        radius, gap, own = rng.uniform(8.0, 14.0), rng.uniform(0.05, 0.11), rng.uniform(0.25, 1.0)
        for _ in range(rng.integers(2, 7)):
            # A bubble that is pulled down under the weight of the water sounds higher, not lower.
            gulps.add(unit(bubble(spread(rng, radius, 0.2), rng.uniform(0.2, 0.6))), at, own * rng.uniform(0.5, 1.0))
            at += spread(rng, gap, 0.4)
            radius *= 0.95
    out = 0.75 * _level(pull) + 0.38 * _level(wash) + 0.55 * _level(behind) + 0.50 * _level(gulps.data)
    return _packed(out, 2.0)


def gurgle(rng, _variant):
    """The canal runs empty: air is pulled into the drain in gulps, each larger than the last."""
    length = 1.25
    out = Track(length)
    at, gap = 0.02, rng.uniform(0.09, 0.14)
    radius = rng.uniform(9.0, 13.0)
    ends = rng.uniform(0.7, 0.95)
    while at < ends:
        out.add(unit(bubble(spread(rng, radius, 0.18), rng.uniform(0.25, 0.6))), at, rng.uniform(0.45, 1.0))
        out.add(_some_bubbles(rng, 0.5, 5, 2.0, 6.0, 0.0, 0.03), at, 0.3)
        at += spread(rng, gap, 0.35)
        gap *= 1.07
        radius *= 1.05
    pull = moving_band(rng, length, shape(length, (0.0, 420.0), (ends, 230.0), (length, 200.0)), 1.6)
    pull *= shape(length, (0.0, 0.0), (0.12, 1.0), (ends, 0.6), (length, 0.0))
    pull *= np.maximum(1.0 + 0.6 * wander(rng, length, 9.0), 0.1)
    return out.data + 0.30 * unit(pull)


# Drops.


def drop_water(rng, variant):
    """A drop falls into the canal: a tick that is hardly heard, and the bubble that it pulls down
    with it. The bubble sings, not the drop."""
    length = 0.6
    out = Track(length)
    tick = filtered(hiss(rng, 0.02), joined(high(1800.0), low(6500.0))) * fall(0.02, 0.0004, 0.006)
    out.add(unit(tick), 0.0, 0.10)
    radius = (1.25, 1.55, 1.95, 2.5, 3.3)[(variant - 1) % 5] * rng.uniform(0.94, 1.06)
    at = rng.uniform(0.012, 0.026)
    # The hole closes above the bubble, so its pitch climbs while it dies away.
    out.add(unit(bubble(radius, rng.uniform(0.18, 0.42))), at)
    if rng.random() < 0.6:
        out.add(unit(bubble(radius * rng.uniform(0.55, 1.5), rng.uniform(0.1, 0.4))), at + rng.uniform(0.03, 0.09), rng.uniform(0.2, 0.5))
    out.add(_some_bubbles(rng, 0.3, 4, 0.5, 1.1, 0.05, 0.05), 0.0, 0.16)
    return out.data * shape(length, (0.0, 1.0), (0.2, 1.0), (length, 0.0))


def drop_stone(rng, _variant):
    """A drop bursts on wet stone: a pat, and what sprays off it."""
    length = 0.4
    out = Track(length)
    pat = filtered(hiss(rng, 0.05), joined(high(420.0), low(2300.0), low(4500.0))) * fall(0.05, 0.0006, rng.uniform(0.012, 0.022))
    out.add(unit(pat), 0.0)
    out.add(unit(ringing(knock(0.0011), varied(rng, [(520.0, 0.02, 1.0), (910.0, 0.014, 0.8), (1700.0, 0.009, 0.5)], 0.15), 0.05)), 0.0, 0.5)
    for _ in range(rng.integers(3, 8)):
        bit = filtered(hiss(rng, 0.012), joined(high(2200.0), low(7000.0))) * fall(0.012, 0.0003, 0.004)
        out.add(unit(bit), rng.uniform(0.012, 0.075), rng.uniform(0.03, 0.14))
    return out.data * shape(length, (0.0, 1.0), (0.12, 1.0), (length, 0.0))


# Wind.


def wind(rng, _variant):
    """Air is pulled through the grate at the upper end of the tunnel. The gusts make it louder
    and, a little, higher; the bars and the tunnel hum with it when it is strong."""
    length = 8.8
    gust = np.exp(0.34 * wander(rng, length, 0.8, loop=True) + 0.12 * wander(rng, length, 2.6, loop=True))
    air = moving_band(rng, length, 260.0 * gust ** 0.5, 2.0, loop=True) * gust ** 1.5
    edges = moving_band(rng, length, 900.0 * gust ** 0.6, 1.8, loop=True) * gust ** 2.5
    out = _level(air) + 0.22 * _level(edges)
    for pitch, share in ((262.0, 0.34), (463.0, 0.34), (742.0, 0.22), (1210.0, 0.09)):
        own = np.exp(0.6 * wander(rng, length, 0.9, loop=True))
        tone = moving_band(rng, length, pitch * gust ** 0.28, 0.20, loop=True) * gust ** 3.0 * own
        out += share * _level(tone)
    return _packed(_echoing(out, 0.6, 4.0, 1.6), 2.0)


def rain(rng, _variant):
    """Rain on the street above and through the grate: far away it is one soft rush, near by single
    drops hit iron and wet brick, and what has gathered runs down in a thread."""
    length = 9.8
    shower = np.exp(0.30 * wander(rng, length, 0.6, loop=True) + 0.10 * wander(rng, length, 3.0, loop=True))
    far = moving_band(rng, length, 3300.0 * shower ** 0.3, 2.4, loop=True) * shower
    near = grains(rng, length, 230.0 * shower ** 1.5, 1300.0, 8500.0, 0.004, loop=True)
    pats = Track(length, loop=True)
    for place in np.flatnonzero(rng.random(samples(length)) < 26.0 * shower ** 1.5 / RATE):
        pat = filtered(hiss(rng, 0.03), joined(high(rng.uniform(500.0, 1100.0)), low(rng.uniform(2600.0, 5200.0))))
        pats.add(unit(pat * fall(0.03, 0.0005, rng.uniform(0.006, 0.016))), place / RATE, min(rng.exponential(), 2.5))
    puddle = bubbles(rng, length, 30.0 * shower, 0.45, 1.5, 0.5, loop=True, rise=0.2)
    thread = Track(length, loop=True)
    for place in np.flatnonzero(rng.random(samples(length)) < 15.0 * np.exp(0.6 * wander(rng, length, 0.8, loop=True)) / RATE):
        thread.add(bubble(1.5 * np.exp(0.3 * rng.standard_normal()), 0.15 * rng.exponential()), place / RATE, np.exp(0.5 * rng.standard_normal()))
    # A single drop that is much louder than the others would be recognised in the next round.
    near, falling = (np.tanh(0.4 * _level(part)) for part in (near, pats.data))
    out = 0.75 * _level(far) + 0.35 * _level(near) + 0.50 * _level(falling) + 0.30 * _level(puddle) + 0.35 * _level(thread.data)
    return _packed(_echoing(out, 0.40, 4.0, 1.2), 1.5)


# People.


def _pulses(tune, shut):
    """The air that the vocal folds let through, as its rate of change. tune is the pitch in hertz
    over time. The folds open slowly and shut fast, at this share of each round."""
    phase = np.cumsum(tune) / RATE % 1.0
    turn = 0.68 * shut
    flow = np.where(phase < turn, 0.5 - 0.5 * np.cos(np.pi * phase / turn), np.cos(0.5 * np.pi * (phase - turn) / (shut - turn)))
    rate = np.diff(np.where(phase < shut, flow, 0.0), prepend=0.0)
    return rate / np.std(rate)


def _formed(source, centres, widths, bright_from):
    """Sends a sound through a mouth that moves: centres holds the resonances over time, one row
    for each of them, at the rate of the frames. The resonances above the highest one are not
    computed; what they would add grows from the frequency bright_from on. With that the mean
    spectrum is within 5 dB of that of real speech up to 2 kHz (Byrne et al. 1994), and the cloth
    takes away most of what lies above."""
    frame, hop = 1024, 256
    steps = centres.shape[1]
    window = np.sqrt(0.5 - 0.5 * np.cos(2.0 * np.pi * np.arange(frame) / frame))
    places = np.arange(steps)[:, None] * hop + np.arange(frame)[None, :]
    padded = np.concatenate((source, np.zeros(steps * hop + frame - len(source))))
    f = np.fft.rfftfreq(frame, 1.0 / RATE)[None, :]
    answer = np.ones((steps, frame // 2 + 1), dtype=complex)
    for row, width in zip(centres, widths):
        c = row[:, None]
        answer *= c ** 2 / (c ** 2 - f ** 2 + 1j * f * width)
    answer *= (1.0 + (f / bright_from) ** 2) / (1.0 + (f / 6000.0) ** 4) ** 0.5
    pieces = np.fft.irfft(np.fft.rfft(padded[places] * window, axis=1) * answer, frame, axis=1) * window
    out = np.zeros(steps * hop + frame)
    np.add.at(out, places, pieces)
    return out[: len(source)]


def _phrase(rng, length, pitch, tract, effort, rate=5.0):
    """Somebody says something that nobody can understand: a melody that falls, syllables of
    different length, a vowel in each and a hiss or a stop between them."""
    hop = 256
    steps = samples(length) // hop + 1
    t = np.arange(steps) * hop / RATE
    loud = np.zeros(steps)
    hissing = np.zeros(steps)
    centres = np.zeros((4, steps))
    vowel = VOWELS[rng.integers(len(VOWELS))]
    at = 0.0
    while at < length - 0.05:
        lasts = rng.gamma(9.0, 1.0 / (9.0 * rate))
        stress = rng.uniform(0.35, 1.0)
        inside = (t >= at) & (t < at + lasts)
        way = (t[inside] - at) / lasts
        closed = rng.uniform(0.12, 0.35)
        opened = np.clip((way - closed) / 0.22, 0.0, 1.0) * np.clip((1.06 - way) / 0.22, 0.0, 1.0)
        loud[inside] = np.maximum(stress * np.sin(0.5 * np.pi * opened) ** 2, 0.07 * rng.random())
        if rng.random() < 0.35:
            hissing[inside] = stress * np.where(way < closed + 0.05, 1.0, 0.0)
        following = VOWELS[rng.integers(len(VOWELS))] * rng.uniform(0.92, 1.08, 3)
        turn = np.clip(way / 0.45, 0.0, 1.0)
        for number in range(3):
            centres[number, inside] = vowel[number] + (following[number] - vowel[number]) * turn
        vowel = following
        at += lasts
    centres[:, centres[0] == 0.0] = np.append(vowel, 0.0)[:, None]
    centres[3] = 3500.0
    centres *= tract
    smooth = np.hanning(7) / np.sum(np.hanning(7))
    loud = np.convolve(loud, smooth, "same")
    ends = np.minimum(t / 0.06, 1.0) * np.clip((length - t) / 0.15, 0.0, 1.0)
    size = samples(length)
    place = np.arange(size) / hop
    loud, hissing = np.interp(place, np.arange(steps), loud * ends), np.interp(place, np.arange(steps), hissing * ends)
    # The pitch falls through a phrase, moves with the stresses, and goes up in a question.
    share = np.arange(size) / size
    lift = rng.uniform(0.10, 0.35) * np.maximum(share - 0.8, 0.0) / 0.2 if rng.random() < 0.3 else 0.0
    tune = pitch * (1.10 - 0.22 * share + lift + 0.07 * wander(rng, length, 2.4) + 0.012 * wander(rng, length, 12.0))
    breath = hiss(rng, length)[:size]
    source = _pulses(np.maximum(tune, 50.0), 0.62) + 0.05 * breath
    voice = _formed(source * loud, centres, (90.0, 110.0, 170.0, 260.0), 1700.0 / effort)
    fricative = filtered(breath * hissing, joined(high(2600.0), low(6500.0)))
    return voice / (np.std(voice) + 1e-9) + 0.16 * fricative


def _speaker(rng):
    """Pitch in hertz, and how small the mouth is next to that of a man."""
    if rng.random() < 0.45:
        return rng.uniform(95.0, 145.0), rng.uniform(0.97, 1.06)
    if rng.random() < 0.8:
        return rng.uniform(170.0, 235.0), rng.uniform(1.12, 1.2)
    return rng.uniform(255.0, 320.0), rng.uniform(1.25, 1.36)


def crowd(rng, _variant):
    """Two hundred people behind curtains of sailcloth: they talk in pairs and small groups, so one
    answers when the other stops. A few are near, most are far, and nobody can be understood."""
    length = 15.6
    out = Track(length, loop=True)
    for group in range(11):
        # The nearer ones stand out a little. The cloth takes the high tones of all.
        near = rng.uniform(0.8, 1.1) if group < 4 else rng.uniform(0.2, 0.5)
        cloth = joined(high(150.0), low(rng.uniform(1200.0, 2000.0) if group >= 4 else rng.uniform(2000.0, 2900.0)), low(4500.0))
        talkers = [_speaker(rng) for _ in range(rng.integers(2, 4))]
        lively = rng.uniform(0.6, 1.0)
        talk = Track(length, loop=True)
        at, turn = rng.uniform(0.0, 3.0), 0
        began = at
        while at < began + length - 1.2:
            lasts = min(rng.uniform(0.5, 2.6), began + length - at - 0.2)
            pitch, tract = talkers[turn % len(talkers)]
            talk.add(_phrase(rng, lasts, pitch * rng.uniform(0.95, 1.08), tract, rng.uniform(0.8, 1.3), rng.uniform(4.2, 5.8)), at % length, rng.uniform(0.5, 1.0))
            at += lasts + rng.exponential(0.5) / lively + rng.uniform(-0.05, 0.2)
            turn += rng.integers(1, 3)
        out.add(filtered(talk.data, cloth, loop=True), 0.0, near)
    # The rest of the settlement: the same kind of talk from other corners and through more walls.
    far = np.zeros(samples(length))
    for _ in range(4):
        far += np.roll(out.data, rng.integers(len(far))) * rng.choice((-1.0, 1.0))
    far = filtered(far, joined(high(140.0), low(700.0), low(1100.0)), loop=True)
    return _echoing(_level(out.data) + 0.50 * _level(far), 0.42, 12.0, 1.4)


def call(rng, variant):
    """Somebody shouts over the whole hall, in the alarm: one or two long syllables."""
    pitch, tract = ((215.0, 1.02), (330.0, 1.17), (185.0, 1.0), (380.0, 1.2))[(variant - 1) % 4]
    first, second = ((1, 0), (4, 5), (0, 1), (0, 0))[(variant - 1) % 4]
    length = 0.85
    hop = 256
    steps = samples(length) // hop + 1
    t = np.arange(steps) * hop / RATE
    split = rng.uniform(0.17, 0.26)
    ends = rng.uniform(0.6, 0.72)
    turn = np.clip((t - split) / 0.07, 0.0, 1.0)
    centres = np.zeros((4, steps))
    centres[:3] = VOWELS[first][:, None] + (VOWELS[second] - VOWELS[first])[:, None] * turn
    centres[3] = 3500.0
    # A shout opens the mouth wide.
    centres[0] *= 1.15
    centres *= tract
    size = samples(length)
    loud = shape(length, (0.0, 0.0), (0.05, 0.75), (split - 0.03, 0.6), (split + 0.01, 0.2), (split + 0.09, 1.0), (ends - 0.15, 0.85), (ends, 0.0), (length, 0.0))
    tune = pitch * shape(length, (0.0, 0.78), (split, 0.92), (split + 0.13, 1.30), (ends, 0.76), (length, 0.7))
    tune *= 1.0 + 0.014 * wander(rng, length, 9.0)
    source = (_pulses(tune, 0.5) + 0.10 * hiss(rng, length)[:size]) * loud
    voice = _formed(source, centres, (110.0, 130.0, 190.0, 280.0), 1300.0)
    muffled = filtered(voice, joined(high(200.0), low(2600.0), low(3800.0)))
    return vault(unit(muffled), 0.75, length + 0.35, size=12.0, decay=1.3) * shape(length + 0.35, (0.0, 1.0), (0.7, 1.0), (length + 0.35, 0.0))


def cough(rng, variant):
    """Somebody coughs behind a curtain, twice or three times: a burst of air, then the voice for a
    moment."""
    length = 1.0
    pitch, tract = ((120.0, 1.0), (205.0, 1.15), (105.0, 0.98))[(variant - 1) % 3]
    out = Track(length)
    at = 0.0
    for number in range(2 + variant % 2):
        lasts = rng.uniform(0.17, 0.24)
        steps = samples(lasts) // 256 + 1
        centres = np.array([[620.0], [1350.0], [2500.0], [3500.0]]) * tract * np.ones((1, steps))
        breath = hiss(rng, lasts) * shape(lasts, (0.0, 0.0), (0.006, 1.0), (0.05, 0.35), (0.8 * lasts, 0.05), (lasts, 0.0))
        folds = _pulses(pitch * shape(lasts, (0.0, 1.5), (0.5 * lasts, 1.2), (lasts, 0.8)), 0.6)
        folds *= shape(lasts, (0.0, 0.1), (0.05, 0.3), (0.09, 1.0), (lasts, 0.0))
        hit = _formed(breath + 0.55 * folds, centres, (180.0, 220.0, 300.0, 400.0), 1700.0)
        out.add(unit(hit), at, 0.78 ** number * rng.uniform(0.8, 1.0))
        at += lasts + rng.uniform(0.05, 0.13)
    muffled = filtered(out.data, joined(high(180.0), low(1700.0), low(2800.0)))
    return vault(muffled, 0.4, length, size=9.0, decay=0.8) * shape(length, (0.0, 1.0), (0.75, 1.0), (length, 0.0))


def shuffle(rng, _variant):
    """People who have fallen silent step back: soles on boards, cloth, a board that takes a foot."""
    length = 0.75
    out = Track(length)
    at = 0.03
    for _ in range(rng.integers(2, 4)):
        lasts = rng.uniform(0.09, 0.18)
        sole = moving_band(rng, lasts, shape(lasts, (0.0, 700.0), (0.6 * lasts, 1150.0), (lasts, 800.0)), 1.9)
        sole *= shape(lasts, (0.0, 0.0), (0.35 * lasts, 1.0), (lasts, 0.0)) * np.maximum(1.0 + 0.6 * wander(rng, lasts, 45.0), 0.0)
        out.add(unit(sole), at, rng.uniform(0.3, 0.7))
        out.add(unit(ringing(knock(0.009), varied(rng, BOARD[:5], 0.08), 0.2)), at + lasts, rng.uniform(0.25, 0.6))
        at += lasts + rng.uniform(0.05, 0.16)
    cloth = rustle(rng, length, shape(length, (0.0, 0.0), (0.2, 1.0), (0.5, 0.5), (length, 0.0)), 500.0, 2600.0)
    return vault(out.data + 0.22 * unit(cloth), 0.5, length, size=8.0, decay=0.8) * shape(length, (0.0, 1.0), (0.55, 1.0), (length, 0.0))


# What they do and live on.


def _sticking(rng, length, rate, strength, width):
    """The force between two beams that stick to each other and slip, again and again."""
    track = Track(length)
    way = np.cumsum(rate) / RATE
    for number in range(1, int(way[-1]) + 1):
        place = np.searchsorted(way, number + 0.16 * rng.uniform(-1.0, 1.0))
        if place < len(way):
            track.add(rough(rng, width), place / RATE, strength[place] * rng.uniform(0.45, 1.0))
    return track.data


def creak(rng, variant):
    """A board or a beam gives way a little under a load that moves."""
    length = 0.95
    lasts = (0.34, 0.75, 0.5, 0.88, 0.62)[(variant - 1) % 5]
    slow, fast = rng.uniform(28.0, 46.0), rng.uniform(62.0, 118.0)
    climbs = rng.random() < 0.6
    ends = (slow, fast) if climbs else (fast, slow)
    rate = shape(length, (0.0, ends[0]), (lasts, ends[1]), (length, ends[1])) * (1.0 + 0.16 * wander(rng, length, 7.0))
    strength = shape(length, (0.0, 0.0), (0.25 * lasts, 0.7), (0.7 * lasts, 1.0), (lasts, 0.0), (length, 0.0))
    strength = strength * np.maximum(1.0 + 0.45 * wander(rng, length, 11.0), 0.0)
    force = _sticking(rng, length, np.maximum(rate, 8.0), strength, 0.0009)
    wood = varied(rng, [(f * rng.uniform(1.05, 1.5), 0.8 * d, w) for f, d, w in BOARD], 0.05)
    body = filtered(unit(ringing(force, wood, length)), joined(high(170.0), low(2600.0)))
    return vault(body, 0.55, length, size=9.0, decay=0.9) * shape(length, (0.0, 1.0), (0.78, 1.0), (length, 0.0))


def chain(rng, _variant):
    """The chains of a tier take a load: links turn over each other, one after another."""
    length = 0.8
    out = Track(length)
    at = 0.01
    while at < 0.5:
        clink = ringing(rough(rng, rng.uniform(0.0003, 0.0008)), varied(rng, LINK, 0.10, 0.5), 0.2)
        out.add(unit(clink), at, rng.uniform(0.15, 1.0) ** 1.5)
        at += rng.gamma(2.0, 0.035)
    load = ringing(knock(0.006), varied(rng, [(92.0, 0.25, 1.0), (151.0, 0.2, 0.9), (243.0, 0.16, 0.8), (390.0, 0.12, 0.5)], 0.08), 0.5)
    out.add(unit(load), 0.03, 0.55)
    heard = filtered(out.data, low(4200.0))
    return vault(heard, 0.5, length, size=9.0, decay=0.9) * shape(length, (0.0, 1.0), (0.55, 1.0), (length, 0.0))


def hammer(rng, _variant):
    """One blow of a hammer on a nail, some rooms away. The game sets the rhythm."""
    length = 0.42
    out = Track(length)
    out.add(unit(ringing(knock(0.0016), varied(rng, BOARD, 0.05), 0.3)), 0.0)
    out.add(unit(ringing(knock(0.0005), varied(rng, [(1480.0, 0.05, 1.0), (2390.0, 0.04, 0.8), (3820.0, 0.02, 0.4)], 0.03), 0.12)), 0.0, 0.32)
    heard = filtered(out.data, joined(high(160.0), low(1900.0), low(3000.0)))
    return vault(heard, 0.9, length, size=10.0, decay=0.9) * shape(length, (0.0, 1.0), (0.2, 1.0), (length, 0.0))


def pot(rng, _variant):
    """Something of iron is put down on a stove: the pot, and the lid that dances for a moment."""
    length = 0.6
    out = Track(length)
    out.add(unit(ringing(knock(0.0013), varied(rng, POT, 0.05), 0.5)), 0.0)
    at, gap, strength = 0.05, rng.uniform(0.06, 0.09), 0.5
    for _ in range(rng.integers(2, 6)):
        out.add(unit(ringing(knock(0.0007), varied(rng, [(1.34 * f, 0.5 * d, w) for f, d, w in POT], 0.04), 0.2)), at, strength * rng.uniform(0.5, 1.0))
        at += gap
        gap *= 0.78
        strength *= 0.72
    heard = filtered(out.data, joined(high(200.0), low(2300.0), low(3800.0)))
    return vault(heard, 0.8, length, size=10.0, decay=0.9) * shape(length, (0.0, 1.0), (0.3, 1.0), (length, 0.0))


def paddle(rng, _variant):
    """One blade of the water wheel: it goes into the canal, pushes, and comes up streaming."""
    length = 1.1
    out = Track(length)
    slap = filtered(hiss(rng, 0.35), joined(high(170.0), low(780.0), low(1700.0))) * fall(0.35, 0.012, rng.uniform(0.16, 0.24))
    out.add(unit(slap), 0.02, 0.75)
    out.add(unit(ringing(knock(0.007), varied(rng, BOARD[:6], 0.06), 0.3)), 0.02, 0.35)
    push = moving_band(rng, length, shape(length, (0.0, 260.0), (0.3, 520.0), (0.8, 300.0), (length, 260.0)), 1.8)
    push *= shape(length, (0.0, 0.0), (0.22, 1.0), (0.55, 0.35), (0.95, 0.0), (length, 0.0))
    out.add(unit(push), 0.0, 0.40)
    air = shape(length, (0.0, 10.0), (0.08, 150.0), (0.4, 55.0), (0.9, 5.0), (length, 0.0))
    out.add(unit(bubbles(rng, length, air, 2.5, 14.0, 0.8, rise=0.2)), 0.0, 0.70)
    falling = shape(length, (0.0, 0.0), (0.35, 20.0), (0.6, 130.0), (length, 25.0))
    out.add(unit(bubbles(rng, length, falling, 0.7, 2.6, 0.5)), 0.0, 0.26)
    return vault(out.data, 0.45, length, size=8.0, decay=0.9) * shape(length, (0.0, 1.0), (0.85, 1.0), (length, 0.0))
