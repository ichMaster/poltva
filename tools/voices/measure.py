"""Measures finished recordings: resonances of the vowels, strength and colour of the noises."""

import numpy as np

import letters
import phones

# The vowels need no higher frequencies than this, for a man.
VOWEL_BAND = 5200.0


def lowered(sound, rate, wanted):
    """The sound at a lower rate, without what does not fit in it."""
    size = len(sound)
    spectrum = np.fft.rfft(sound)
    small = int(round(size * wanted / rate))
    return np.fft.irfft(spectrum[: small // 2 + 1], small) * small / size


def resonances(piece, rate, order):
    """Frequencies and widths of the resonances in a short piece: linear prediction."""
    piece = np.append(piece[0], piece[1:] - 0.9 * piece[:-1]) * np.hamming(len(piece))
    lags = np.correlate(piece, piece, mode="full")[len(piece) - 1:len(piece) + order]
    lags[0] *= 1.0 + 1e-5
    error = lags[0]
    rule = np.zeros(order + 1)
    rule[0] = 1.0
    for n in range(1, order + 1):
        reflect = -np.dot(rule[:n], lags[n:0:-1]) / error
        rule[: n + 1] += reflect * rule[: n + 1][::-1]
        error *= 1.0 - reflect ** 2
    roots = np.roots(rule)
    roots = roots[np.imag(roots) > 0.01]
    found = np.angle(roots) * rate / (2.0 * np.pi)
    widths = -np.log(np.abs(roots)) * rate / np.pi
    order_ = np.argsort(found)
    return found[order_], widths[order_]


def first_two(sound, rate, middle, tract):
    """F1 and F2 at a time, as those of a man: the median of some pieces around it, or None."""
    small_rate = 2.0 * VOWEL_BAND * tract
    place = int(middle * small_rate)
    half = int(0.016 * small_rate)
    found = []
    for step in (-0.010, -0.005, 0.0, 0.005, 0.010):
        first = place + int(step * small_rate) - half
        piece = sound[max(first, 0):first + 2 * half]
        if len(piece) < half:
            continue
        centres, widths = resonances(piece, small_rate, 12)
        good = centres[(centres > 160.0 * tract) & (widths < 700.0)]
        if len(good) >= 2:
            found.append(good[:2] / tract)
    return np.median(found, axis=0) if found else None


def spectrum(piece, rate):
    """Power at each frequency, the mean of short windows."""
    size = 1024
    if len(piece) < size:
        piece = np.concatenate((piece, np.zeros(size - len(piece))))
    starts = range(0, len(piece) - size + 1, size // 4)
    power = np.mean([np.abs(np.fft.rfft(piece[s:s + size] * np.hanning(size))) ** 2 for s in starts], axis=0)
    return np.fft.rfftfreq(size, 1.0 / rate), power


def heard_as(f1, f2):
    """The vowel whose usual resonances are nearest, on the scale of the ear."""

    def ear(f):
        return 26.81 * f / (1960.0 + f) - 0.53

    return min(
        phones.VOWELS,
        key=lambda name: (ear(f1) - ear(phones.VOWELS[name][0])) ** 2
        + (0.7 * (ear(f2) - ear(phones.VOWELS[name][1]))) ** 2,
    )


def vowels(sound, rate, plan, tract, lead):
    """(name, stressed, F1, F2) for every vowel of a line that is long enough."""
    small = lowered(sound, rate, 2.0 * VOWEL_BAND * tract)
    found = []
    for piece in plan.spoken:
        if piece.sound.name in letters.VOWELS and piece.end - piece.start > 0.045:
            pair = first_two(small, rate, lead + 0.5 * (piece.start + piece.end), tract)
            if pair is not None:
                found.append((piece.sound.name, piece.sound.stressed, pair[0], pair[1]))
    return found
