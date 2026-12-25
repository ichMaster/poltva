"""The voice as physics: pulses of air from the vocal folds, and the mouth and nose that colour them.

The pulses follow the model of Liljencrants and Fant. The mouth is a row of resonances that
changes all the time: the pulses are cut into short overlapping pieces, and each piece goes
through the resonances of its moment. So the pieces add up without steps.
"""

import numpy as np

RATE = 48000
HOP = 120  # samples between two states of the mouth, 2.5 ms
SIZE = 2048  # of the transforms. The slowest resonance is 50 dB down after that time.
FREQUENCIES = np.fft.rfftfreq(SIZE, 1.0 / RATE)

# People who want to be understood speak with stronger high tones than the plain model gives:
# over this frequency the voice is raised by this factor. The mean spectrum of the sample lines is
# then within 3 dB of the usual one of speech (Byrne et al. 1994) between 250 Hz and 8 kHz.
BRIGHT_FROM = 1500.0
BRIGHT = 2.4

PHASES = 1024
OPENNESS = np.linspace(0.4, 2.7, 24)


def _pulse(openness):
    """One period of the flow of air through the vocal folds, as its rate of change: the
    LF model with the single parameter Rd (Fant 1995). The strongest point is -1."""
    ra = (-1.0 + 4.8 * openness) / 100.0
    rk = (22.4 + 11.8 * openness) / 100.0
    rg = 1.0 / (4.0 * ((0.11 * openness / (0.5 + 1.2 * rk)) - ra) / rk)
    top = 1.0 / (2.0 * rg)
    closing = top * (1.0 + rk)
    back = max(ra, 1e-3)
    omega = np.pi / top
    # The way back to zero after the folds have met.
    epsilon = 1.0 / back
    for _ in range(60):
        epsilon = (1.0 - np.exp(-epsilon * (1.0 - closing))) / back
    t = np.arange(PHASES) / PHASES

    def wave(alpha):
        strongest = -1.0 / (np.exp(alpha * closing) * np.sin(omega * closing))
        opening = strongest * np.exp(alpha * t) * np.sin(omega * t)
        closed = (np.exp(-epsilon * (t - closing)) - np.exp(-epsilon * (1.0 - closing))) / (epsilon * back)
        return np.where(t < closing, opening, -closed)

    # The growth alpha is right when as much air speeds up as slows down.
    low, high = -20.0, 200.0
    for _ in range(80):
        middle = 0.5 * (low + high)
        if np.sum(wave(middle)) > 0.0:
            low = middle
        else:
            high = middle
    return wave(0.5 * (low + high))


_PULSES = None


def pulses():
    global _PULSES
    if _PULSES is None:
        _PULSES = np.array([_pulse(value) for value in OPENNESS])
    return _PULSES


def voice_source(pitch, openness, speaker, rng):
    """The pulses for a curve of the pitch in hertz, one value per sample. Gives also how far the
    folds are open at each sample, from 0 to 1, for the noise of the breath."""
    size = len(pitch)
    starts, periods, strengths = [], [], []
    at = 0.0
    number = 0
    while at < size:
        period = RATE / pitch[int(at)] * (1.0 + speaker.jitter * np.clip(rng.standard_normal(), -2.5, 2.5))
        strength = 1.0 + speaker.shimmer * np.clip(rng.standard_normal(), -2.5, 2.5)
        if number % 2:
            strength *= 1.0 - speaker.rough
        starts.append(at)
        periods.append(period)
        strengths.append(strength)
        at += period
        number += 1
    starts, periods, strengths = np.array(starts), np.array(periods), np.array(strengths)
    t = np.arange(size)
    which = np.searchsorted(starts, t, side="right") - 1
    phase = np.clip((t - starts[which]) / periods[which], 0.0, 1.0 - 1e-9)
    row = np.interp(openness, OPENNESS, np.arange(len(OPENNESS)))
    row0 = np.minimum(row.astype(int), len(OPENNESS) - 2)
    column = phase * PHASES
    column0 = column.astype(int)
    column1 = (column0 + 1) % PHASES
    down, right = row - row0, column - column0
    table = pulses()
    wave = (
        (1.0 - down) * ((1.0 - right) * table[row0, column0] + right * table[row0, column1])
        + down * ((1.0 - right) * table[row0 + 1, column0] + right * table[row0 + 1, column1])
    )
    # The folds open slowly and shut fast.
    opened = np.where(phase < 0.6, np.sin(0.5 * np.pi * phase / 0.6) ** 2, np.clip(1.0 - (phase - 0.6) / 0.12, 0.0, 1.0))
    return wave * strengths[which], opened


def resonance(centre, width, f=FREQUENCIES):
    """One resonance: 1 at the frequency 0, a peak at the centre, falling above."""
    return centre ** 2 / (centre ** 2 - f ** 2 + 1j * f * width)


def mouth(centres, widths, tract):
    """What the mouth does to each frequency, for rows of resonances (one row per moment)."""
    f = FREQUENCIES[None, :]
    answer = np.ones((len(centres), len(FREQUENCIES)), dtype=complex)
    for n in range(centres.shape[1]):
        answer *= resonance(centres[:, n:n + 1], widths[:, n:n + 1], f)
    return answer * _above(tract)[None, :]


def _above(tract):
    """What does not move: the many resonances over the fifth, and the brightness of the voice."""
    step = (FREQUENCIES / BRIGHT_FROM) ** 2
    answer = (1.0 + BRIGHT * step) / (1.0 + step) + 0.0j
    for n in range(6, 14):
        centre = tract * 1000.0 * (n - 0.5)
        answer *= resonance(centre, 120.0 + 0.06 * centre)
    return answer


def nose(shape, tract):
    poles, (zero, width) = shape
    answer = 1.0 / resonance(tract * zero, width)
    for centre, own in poles:
        answer = answer * resonance(tract * centre, own)
    return answer * _above(tract)


def closed_mouth():
    """The hum of б, д, ґ through the walls of a closed mouth."""
    return resonance(190.0, 130.0) * resonance(600.0, 700.0)


def through(sound, answers):
    """Sends a sound through a filter that changes: one row of answers every HOP samples."""
    rows = len(answers)
    padded = np.concatenate((np.zeros(HOP), sound, np.zeros((rows + 1) * HOP - len(sound))))
    window = 0.5 - 0.5 * np.cos(np.pi * (np.arange(2 * HOP) + 0.5) / HOP)
    out = np.zeros((rows + 1) * HOP + SIZE)
    # In parts, because a long line would need much memory.
    for first in range(0, rows, 256):
        part = answers[first:first + 256]
        places = np.arange(first, first + len(part))[:, None] * HOP + np.arange(2 * HOP)[None, :]
        pieces = np.fft.irfft(np.fft.rfft(padded[places] * window, SIZE, axis=1) * part, SIZE, axis=1)
        for row, piece in enumerate(pieces, first):
            out[row * HOP:row * HOP + SIZE] += piece
    return out[HOP:HOP + len(sound)]


def noise_colour(bumps, stretch=1.0):
    """The strength of a noise at each frequency. Its power over all frequencies is 1."""
    f = np.maximum(FREQUENCIES, 1.0)
    colour = np.zeros(len(f))
    for centre, octaves, strength in bumps:
        colour += strength * np.exp(-0.5 * (np.log2(f / (centre * stretch)) / octaves) ** 2)
    return colour / np.sqrt(np.mean(colour ** 2))


def coloured_noise(rng, size, colour):
    """Noise with a strength of 1 and the given colour."""
    wide = 1 << int(size + 2 * SIZE - 1).bit_length()
    spectrum = np.fft.rfft(rng.standard_normal(wide))
    spectrum *= np.interp(np.fft.rfftfreq(wide, 1.0 / RATE), FREQUENCIES, colour)
    return np.fft.irfft(spectrum, wide)[SIZE:SIZE + size]
