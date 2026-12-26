"""The parts that all sounds are made of: filters, ringing bodies, voices, bubbles, a brick vault.

A sound is an array of floats at RATE samples a second. Lengths are in seconds, frequencies in
hertz. Every random number comes from a generator with a fixed seed, so two runs give the same
files. A sound that is played as a loop is built on a ring: what runs over its end goes on at
its start. So its ends fit without a cross-fade.
"""

import struct

import numpy as np

RATE = 44100


def samples(length):
    return int(round(length * RATE))


def times(length):
    return np.arange(samples(length)) / RATE


def unit(sound):
    """The same sound with a peak of 1, so that layers can be mixed by plain numbers."""
    peak = np.max(np.abs(sound))
    return sound / peak if peak > 0.0 else sound


def spread(rng, value, part):
    """The value, up to this part of it higher or lower."""
    return value * (1.0 + part * rng.uniform(-1.0, 1.0))


def decibels(value):
    return 10.0 ** (value / 20.0)


class Track:
    """A stretch of time that layers are put into. A loop wraps around at its end."""

    def __init__(self, length, loop=False):
        self.data = np.zeros(samples(length))
        self.loop = loop

    def add(self, sound, at=0.0, gain=1.0):
        start = samples(at)
        size = len(self.data)
        if self.loop:
            places = (start + np.arange(len(sound))) % size
            np.add.at(self.data, places, gain * sound)
            return self
        sound = sound[max(-start, 0):]
        start = max(start, 0)
        part = sound[: max(size - start, 0)]
        self.data[start:start + len(part)] += gain * part
        return self


# Filters. Each is a function of the frequency, so filters are joined by joined().


def low(corner, q=0.707):
    return lambda f: 1.0 / (1.0 - (f / corner) ** 2 + 1j * f / corner / q)


def high(corner, q=0.707):
    return lambda f: -((f / corner) ** 2) / (1.0 - (f / corner) ** 2 + 1j * f / corner / q)


def band(centre, q=1.0):
    return lambda f: (1j * f / centre / q) / (1.0 - (f / centre) ** 2 + 1j * f / centre / q)


def joined(*filters):
    return lambda f: np.prod([part(f) for part in filters], axis=0)


def beside(*weighted):
    """Filters side by side, given as pairs of a weight and a filter."""
    return lambda f: np.sum([weight * part(f) for weight, part in weighted], axis=0)


def filtered(sound, response, loop=False):
    size = len(sound) if loop else len(sound) + samples(0.5)
    spectrum = np.fft.rfft(sound, size) * response(np.fft.rfftfreq(size, 1.0 / RATE))
    return np.fft.irfft(spectrum, size)[: len(sound)]


def convolved(sound, answer, length=None):
    size = len(sound) + len(answer)
    wide = 1 << (size - 1).bit_length()
    result = np.fft.irfft(np.fft.rfft(sound, wide) * np.fft.rfft(answer, wide), wide)[:size]
    return result if length is None else result[: samples(length)]


# Shapes over time.


def shape(length, *points):
    """A curve through points (time, value) with soft corners."""
    at, values = zip(*points)
    t = times(length)
    place = np.clip(np.searchsorted(at, t, side="right") - 1, 0, len(at) - 2)
    at = np.array(at, dtype=float)
    values = np.array(values, dtype=float)
    way = np.clip((t - at[place]) / np.maximum(at[place + 1] - at[place], 1e-9), 0.0, 1.0)
    way = way * way * (3.0 - 2.0 * way)
    return values[place] * (1.0 - way) + values[place + 1] * way


def fall(length, rise, decay):
    """Rises within "rise" seconds and then falls by 60 dB within "decay" seconds."""
    t = times(length)
    start = np.minimum(t / max(rise, 1.0 / RATE), 1.0)
    return np.sin(0.5 * np.pi * start) ** 2 * np.exp(-6.91 * np.maximum(t - rise, 0.0) / decay)


def wander(rng, length, rate, loop=False):
    """A slow random curve, mean 0 and spread 1, that changes about "rate" times a second."""
    size = samples(length)
    full = size if loop else size + samples(4.0 / rate)
    f = np.fft.rfftfreq(full, 1.0 / RATE)
    spectrum = np.fft.rfft(rng.standard_normal(full)) * np.exp(-((f / rate) ** 2))
    spectrum[0] = 0.0
    curve = np.fft.irfft(spectrum, full)
    return (curve / np.std(curve))[:size]


# Noises.


def hiss(rng, length):
    return rng.standard_normal(samples(length))


def moving_band(rng, length, centre, octaves, loop=False):
    """Noise around a frequency that changes: centre is a curve in hertz of the same length."""
    frame, hop = 1024, 256
    size = samples(length)
    window = np.sqrt(0.5 - 0.5 * np.cos(2.0 * np.pi * np.arange(frame) / frame))
    f = np.maximum(np.fft.rfftfreq(frame, 1.0 / RATE), 1.0)
    # On a ring the frames must fit a whole number of times.
    steps = size // hop if loop else size // hop + 6
    starts = np.round(np.arange(steps) * (size / steps if loop else hop)).astype(int)
    if not loop:
        starts -= frame
    out = np.zeros(size)
    source = rng.standard_normal(size + 4 * frame)
    for start in starts:
        middle = (start + frame // 2) % size if loop else min(max(start + frame // 2, 0), size - 1)
        gain = np.exp(-0.5 * (np.log2(f / centre[middle]) / (0.5 * octaves)) ** 2)
        places = start + np.arange(frame)
        taken = source[places % size] if loop else source[places + frame]
        piece = np.fft.irfft(np.fft.rfft(window * taken) * gain, frame) * window
        if loop:
            np.add.at(out, places % size, piece)
        else:
            inside = (places >= 0) & (places < size)
            out[places[inside]] += piece[inside]
    return out


def grains(rng, length, density, lowest, highest, ring_time, loop=False):
    """Many tiny knocks of sand or splinters. density is a curve of knocks per second."""
    track = Track(length, loop)
    size = len(track.data)
    for place in np.flatnonzero(rng.random(size) < density / RATE):
        frequency = lowest * (highest / lowest) ** rng.random()
        decay = spread(rng, ring_time, 0.5)
        t = times(decay)
        # Few are strong and most are weak.
        strength = rng.exponential() ** 1.6
        track.add(strength * np.sin(2.0 * np.pi * frequency * t) * np.exp(-6.91 * t / decay), place / RATE)
    return track.data


def contacts(rng, length, density, width, uneven=2.5):
    """The force between two rough things that press on each other: many small knocks that follow
    each other by chance. density is a curve of knocks per second, width how long one of them
    lasts; some are shorter or longer by the factor uneven. A body that gets this force through
    ringing() sounds like itself and not like a noise beside it."""
    size = samples(length)
    out = np.zeros(size)
    for share, factor in ((0.5, 1.0), (0.3, 1.0 / uneven), (0.2, uneven)):
        hits = (rng.random(size) < share * density / RATE) * rng.exponential(1.0, size) ** 1.4
        out += convolved(hits, knock(width * factor))[:size]
    return out


def rustle(rng, length, strength, lowest=700.0, highest=4500.0):
    """Cloth or leather that moves: noise in irregular bursts."""
    noise = filtered(hiss(rng, length), joined(high(lowest), low(highest), low(highest * 1.6)))
    bursts = np.exp(0.55 * wander(rng, length, 14.0) + 0.45 * wander(rng, length, 60.0))
    return noise * bursts * strength


# Bodies that ring.


def knock(width):
    """The force between two things that meet for this long. The shorter, the brighter."""
    size = max(samples(width), 3)
    pulse = 0.5 - 0.5 * np.cos(2.0 * np.pi * (np.arange(size) + 0.5) / size)
    return pulse / np.sum(pulse)


def rough(rng, width):
    """A short scrape instead of a clean knock, as between two edges of metal."""
    return knock(width) * (1.0 + 1.6 * rng.standard_normal(len(knock(width))))


def ringing(force, partials, length):
    """What a body sounds like under a force. partials: (frequency, time to fall by 60 dB, weight)."""
    t = times(length)
    answer = np.zeros(len(t))
    for frequency, decay, weight in partials:
        if frequency < 0.45 * RATE:
            answer += weight * np.sin(2.0 * np.pi * frequency * t) * np.exp(-6.91 * t / decay)
    return convolved(force, answer, length)


def varied(rng, partials, pitch=0.03, weight=0.35, decay=0.2):
    """The same body, hit at another place."""
    return [
        (spread(rng, f, pitch), spread(rng, d, decay), spread(rng, w, weight) * rng.choice((-1.0, 1.0)))
        for f, d, w in partials
    ]


def plate(rng, lowest, count, long_side, decay, loss):
    """Partials of a flat sheet with the sides 1 and long_side, hit at a random place.
    The higher a partial, the faster it dies: loss is in 1/s for each kilohertz."""
    x, y = rng.uniform(0.15, 0.85, 2)
    found = []
    for m in range(1, 14):
        for n in range(1, 14):
            f = lowest * (m * m + (n / long_side) ** 2) / (1.0 + 1.0 / long_side ** 2)
            weight = np.sin(np.pi * m * x) * np.sin(np.pi * n * y)
            found.append((spread(rng, f, 0.03), 1.0 / (1.0 / decay + loss * f / 1000.0), weight))
    return sorted(found)[:count]


def rod(lowest, decay, loss, tilt=0.2):
    """Partials of a free steel rod that bends, up to 11 kHz."""
    found = []
    for number in range(1, 24):
        f = lowest * ((2 * number + 1) / 3.0112) ** 2
        if f < 11000.0:
            found.append((f, 1.0 / (1.0 / decay + loss * f / 1000.0), (f / lowest) ** -tilt))
    return found


def modes(rng, lowest, highest, number, q, tilt=0.4, crowded=0.4, longest=1.0):
    """Partials of a thing without a simple form: a floor of old planks, a wall, an iron frame.
    A few clean partials sound like an instrument, some dozens like a thing. q says how long it
    rings: a partial falls by 60 dB in 2.2 q / f seconds, so high ones are gone first. Loaded wood
    and brick have about 8 to 20, iron that is bolted somewhere 30 to 150. crowded 0 puts as many
    partials into each octave, 1 as many into each hertz, as in a plate."""
    place = (np.arange(number) + rng.uniform(0.05, 0.95, number)) / number
    f = (lowest * (highest / lowest) ** place) ** (1.0 - crowded) * (lowest + (highest - lowest) * place) ** crowded
    decay = np.minimum(2.2 * q / f, longest) * rng.uniform(0.7, 1.3, number)
    weight = (f / lowest) ** -tilt * rng.lognormal(0.0, 0.45, number) * rng.choice((-1.0, 1.0), number)
    return list(zip(f, decay, weight))


def thin(partials, sounds_from):
    """A thin rod or a narrow bar moves little air below this frequency, however much it swings."""
    return [(f, d, w * (f / sounds_from) ** 2 / (1.0 + (f / sounds_from) ** 2)) for f, d, w in partials]


# A human voice: what the vocal folds send, and the mouth that it goes through.


def throat(rng, pitch, effort, rough=0.012):
    """The pulses of air between the vocal folds. pitch is a curve in hertz. effort is a curve
    from 0, a soft sound, to 1, a shout: the folds then close harder, and the sound is brighter.
    rough is how much each pulse differs from the one before."""
    finer = 4
    size = len(pitch)
    at = np.arange(size * finer) / finer
    unsteady = 1.0 + rough * wander(rng, size / RATE, 60.0) + rough * wander(rng, size / RATE, 11.0)
    phase = np.cumsum(np.interp(at, np.arange(size), pitch * unsteady)) / (RATE * finer)
    turn = np.floor(phase).astype(int)
    phase -= turn
    # Every second pulse of a rough voice is a little weaker.
    strength = 1.0 + 4.0 * rough * rng.standard_normal(turn[-1] + 2) - 5.0 * rough * (np.arange(turn[-1] + 2) % 2)
    opened = 0.74 - 0.30 * np.interp(at, np.arange(size), effort)
    opens, closes = 0.68 * opened, 0.32 * opened
    flow = np.where(phase < opens, 0.5 - 0.5 * np.cos(np.pi * phase / opens), 0.0)
    flow = np.where((phase >= opens) & (phase < opened), np.cos(0.5 * np.pi * (phase - opens) / closes), flow)
    flow *= strength[turn]
    pulses = np.diff(flow, prepend=flow[0])
    spectrum = np.fft.rfft(pulses)[: size // 2 + 1]
    pulses = np.fft.irfft(spectrum, size)
    soft = filtered(pulses, low(1100.0))
    # In a shout everything above 1.5 kHz grows faster than the rest.
    sharp = pulses + 2.6 * filtered(pulses, high(1500.0))
    return unit(soft * (1.0 - effort) + pulses * effort * (1.0 - effort) + sharp * effort ** 2)


def spoken(sound, *shapes):
    """A sound through a mouth that moves. shapes: (time, first, second, third resonance in hertz,
    how wide they are as a factor). More resonances lie above them, as in every mouth."""
    frame, hop = 1024, 256
    size = len(sound)
    window = 0.5 - 0.5 * np.cos(2.0 * np.pi * np.arange(frame) / frame)
    f = np.fft.rfftfreq(4 * frame, 1.0 / RATE)
    table = np.array(shapes, dtype=float)
    source = np.concatenate((np.zeros(frame), sound, np.zeros(frame)))
    out = np.zeros(size + 6 * frame)
    for start in range(0, size + frame, hop):
        middle = (start - frame / 2) / RATE
        first, second, third, wide = (np.interp(middle, table[:, 0], table[:, column]) for column in range(1, 5))
        answer = np.ones(len(f), dtype=complex)
        above = [(ratio * third, 180.0 * ratio) for ratio in (1.33, 1.72, 2.12, 2.52, 2.92, 3.32)]
        for centre, width in ((first, 75.0), (second, 100.0), (third, 150.0), *above):
            answer *= 1.0 / (1.0 - (f / centre) ** 2 + 1j * f * width * wide / centre ** 2)
        piece = np.fft.irfft(np.fft.rfft(source[start:start + frame] * window, 4 * frame) * answer)
        out[start:start + 4 * frame] += 0.5 * piece
    return out[frame:frame + size]


# Water.


def bubble(radius, rise=0.12):
    """A bubble of air in water, radius in millimetres: it rings at about 3000 / radius hertz,
    and its pitch climbs by the part "rise" while it comes up to the surface."""
    r = radius / 1000.0
    # The last part is what the open surface takes away.
    damping = 0.13 / r + 0.0072 * r ** -1.5 + 16.0
    t = times(min(6.0 / damping, 0.4))
    frequency = 3.0 / r * (1.0 + rise * (1.0 - np.exp(-0.7 * damping * t)))
    phase = 2.0 * np.pi * np.cumsum(frequency) / RATE
    start = np.minimum(t / (0.35 * r / 3.0), 1.0)
    return start * np.sin(phase) * np.exp(-damping * t)


def bubbles(rng, length, density, smallest, largest, tilt=1.0, loop=False, rise=0.12):
    """A cloud of bubbles. density is a curve of bubbles per second; radii in millimetres.
    With a higher tilt the large bubbles are louder than the small ones."""
    track = Track(length, loop)
    for place in np.flatnonzero(rng.random(len(track.data)) < density / RATE):
        # Small bubbles are more frequent than large ones.
        radius = smallest * (largest / smallest) ** (rng.random() ** 1.4)
        strength = (radius / largest) ** tilt * rng.uniform(0.15, 1.0) ** 1.5
        track.add(strength * bubble(radius, rise * rng.uniform(0.3, 2.0)), place / RATE)
    return track.data


# The place.


def vault(sound, wet, length=None, size=4.0, decay=0.55, seed=7):
    """Adds the short answer of a brick vault. wet is its strength next to the sound, size the
    width in metres. Bricks swallow the high tones first. Only for noises that come from a place
    where the player is not: the echo of the place where the player is comes from the bus World."""
    rng = np.random.default_rng(seed)
    t = times(decay * 1.1)
    tail = np.zeros(len(t))
    for centre, share, lasting in ((190.0, 0.5, 1.0), (430.0, 0.8, 1.0), (950.0, 1.0, 0.9), (2100.0, 0.8, 0.7), (4300.0, 0.45, 0.45)):
        noise = filtered(rng.standard_normal(len(t)), band(centre, 1.1))
        tail += share * unit(noise) * np.exp(-6.91 * t / (decay * lasting))
    # The tail begins when the sound has been to the walls and back.
    tail *= np.minimum(t / (2.5 * size / 343.0), 1.0) ** 1.5
    tail = tail / np.sqrt(np.sum(tail ** 2))
    for bounce in range(1, 6):
        place = samples(size * spread(rng, 0.55 + 0.5 * bounce, 0.15) / 343.0)
        if place + 60 < len(tail):
            tail[place:place + 60] += 0.35 / bounce * rng.choice((-1.0, 1.0)) * rng.uniform(0.25, 0.5) * unit(knock(60 / RATE))
    answer = np.zeros(len(tail))
    answer[0] = 1.0
    answer += wet * tail
    return convolved(sound, answer, length if length is not None else len(sound) / RATE)


# Finishing.


def loudness(sound, loop):
    """How loud the loudest tenth of a second is, in decibels below full scale. For a loop: the
    whole of it. The weights are those of ITU-R BS.1770, but with less bass: small speakers do
    not play it, and at a low volume the ear does not hear it."""
    ear = joined(high(130.0, 0.6), beside((1.0, lambda f: np.ones(len(f))), (0.585, high(1680.0))))
    power = filtered(sound, ear, loop) ** 2
    if not loop:
        wide = min(samples(0.1), len(power))
        total = np.concatenate(([0.0], np.cumsum(np.concatenate((power, np.zeros(wide))))))
        power = np.max(total[wide:] - total[:-wide]) / wide
    return 10.0 * np.log10(np.mean(power) + 1e-12)


def finished(sound, target, highest_peak, loop):
    """Without an offset, with quiet ends and at the wanted loudness."""
    sound = filtered(sound, high(28.0), loop)
    if not loop:
        # What is 55 dB below the peak at the end is not worth its place in the file.
        heard = np.flatnonzero(np.abs(sound) > decibels(-55.0) * np.max(np.abs(sound)))
        sound = sound[: heard[-1] + samples(0.01)]
        start, end = samples(0.0004), min(samples(0.03), len(sound) // 4)
        sound[:start] *= np.linspace(0.0, 1.0, start)
        sound[-end:] *= 0.5 + 0.5 * np.cos(np.pi * (np.arange(end) + 1) / end)
        sound[0] = 0.0
    else:
        # Begin where the wave passes zero, so that the start of the loop does not click.
        passes = np.flatnonzero((sound[:-1] <= 0.0) & (sound[1:] > 0.0))
        sound = np.roll(sound, -passes[np.argmin(np.abs(sound[passes]) + np.abs(sound[passes + 1]))])
    gain = decibels(target - loudness(sound, loop))
    return sound * min(gain, decibels(highest_peak) / np.max(np.abs(sound)))


def write(path, sound, loop):
    """A WAV file: 16 bit, one channel. A loop carries its loop points (chunk "smpl"), and Godot
    goes back to the start when it comes to the last one. So the first sample stands once more
    at the end, and none is left out."""
    if loop:
        sound = np.append(sound, sound[0])
    data = np.round(np.clip(sound, -1.0, 1.0) * 32767.0).astype("<i2").tobytes()
    chunks = b"fmt " + struct.pack("<IHHIIHH", 16, 1, 1, RATE, RATE * 2, 2, 16)
    chunks += b"data" + struct.pack("<I", len(data)) + data
    if loop:
        chunks += b"smpl" + struct.pack(
            "<I9I6I", 60, 0, 0, 10 ** 9 // RATE, 60, 0, 0, 0, 1, 0, 0, 0, 0, len(sound) - 1, 0, 0
        )
    path.write_bytes(b"RIFF" + struct.pack("<I", 4 + len(chunks)) + b"WAVE" + chunks)
