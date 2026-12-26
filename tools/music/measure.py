"""Measures music: loudness as in ITU-R BS.1770, peaks, key, how many notes begin, where in the
spectrum it lies. Works on arrays with one row per channel. Needs only numpy."""

import numpy as np

NOTES = ["C", "C#", "D", "Eb", "E", "F", "F#", "G", "G#", "A", "Bb", "B"]
MODES = {
    "major": (0, 2, 4, 5, 7, 9, 11),
    "dorian": (0, 2, 3, 5, 7, 9, 10),
    "minor": (0, 2, 3, 5, 7, 8, 10),
    "phrygian": (0, 1, 3, 5, 7, 8, 10),
}
# How well each step above the tonic fits a key: the profiles of Krumhansl and Kessler.
MAJOR = np.array([6.35, 2.23, 3.48, 2.33, 4.38, 4.09, 2.52, 5.19, 2.39, 3.66, 2.29, 2.88])
MINOR = np.array([6.33, 2.68, 3.52, 5.38, 2.60, 3.53, 2.54, 4.75, 3.98, 2.69, 3.34, 3.17])
# Rate at which notes are looked for, and the length of a window for them.
NOTE_RATE = 12000
NOTE_WINDOW = 8192
BANDS = {"below 120 Hz": (20, 120), "120-300 Hz": (120, 300), "300-3000 Hz": (300, 3000), "above 3 kHz": (3000, 20000)}


def _weighting(f, rate):
    """The two filters of BS.1770 as one response, for any rate."""

    def biquad(b, a):
        z = np.exp(-2j * np.pi * f / rate)
        return (b[0] + b[1] * z + b[2] * z * z) / (a[0] + a[1] * z + a[2] * z * z)

    k = np.tan(np.pi * 1681.974450955533 / rate)
    q, high = 0.7071752369554196, 10.0 ** (3.999843853973347 / 20.0)
    middle = high ** 0.4996667741545416
    a0 = 1.0 + k / q + k * k
    shelf = biquad(
        ((high + middle * k / q + k * k) / a0, 2.0 * (k * k - high) / a0, (high - middle * k / q + k * k) / a0),
        (1.0, 2.0 * (k * k - 1.0) / a0, (1.0 - k / q + k * k) / a0))
    k = np.tan(np.pi * 38.13547087602444 / rate)
    q = 0.5003270373238773
    a0 = 1.0 + k / q + k * k
    return shelf * biquad((1.0, -2.0, 1.0), (1.0, 2.0 * (k * k - 1.0) / a0, (1.0 - k / q + k * k) / a0))


def _powers(sound, rate, window_s, step_s):
    """Weighted power of both channels in windows that follow each other."""
    size = sound.shape[1]
    response = _weighting(np.fft.rfftfreq(size, 1.0 / rate), rate)
    weighted = np.fft.irfft(np.fft.rfft(sound, axis=1) * response, size, axis=1)
    sums = np.concatenate(([0.0], np.cumsum(np.sum(weighted ** 2, axis=0))))
    window, step = int(window_s * rate), int(step_s * rate)
    starts = np.arange(0, max(size - window, 0) + 1, step)
    return (sums[np.minimum(starts + window, size)] - sums[starts]) / window


def _lufs(power):
    return -0.691 + 10.0 * np.log10(np.maximum(power, 1e-12))


def loudness(sound, rate):
    """Integrated loudness in LUFS: silence and what is far below the rest do not count."""
    powers = _powers(sound, rate, 0.4, 0.1)
    loud = powers[_lufs(powers) > -70.0]
    if len(loud) == 0:
        return -np.inf
    return float(_lufs(np.mean(loud[_lufs(loud) > _lufs(np.mean(loud)) - 10.0])))


def loudness_over_time(sound, rate, step_s=1.0):
    """Loudness of three seconds around each moment."""
    padded = np.pad(sound, ((0, 0), (int(1.5 * rate), int(1.5 * rate))))
    return _lufs(_powers(padded, rate, 3.0, step_s))


def highest_peak(sound):
    """In dB, also between the samples."""
    highest = 0.0
    part = 1 << 16
    for start in range(0, sound.shape[1], part):
        piece = sound[:, max(start - 256, 0):start + part + 256]
        size = piece.shape[1]
        fine = np.fft.irfft(np.fft.rfft(piece, axis=1), size * 4, axis=1) * 4.0
        highest = max(highest, float(np.max(np.abs(fine))))
    return 20.0 * np.log10(max(highest, 1e-9))


def _lowered(sound, rate, wanted):
    size = len(sound)
    small = int(round(size * wanted / rate))
    return np.fft.irfft(np.fft.rfft(sound)[: small // 2 + 1], small) * small / size


def notes_over_time(sound, rate):
    """Strength of the twelve notes, one row for each quarter of a second, and how far the
    tuning is from 440 Hz, in hundredths of a semitone."""
    mono = _lowered(np.mean(sound, axis=0), rate, NOTE_RATE)
    hop = NOTE_RATE // 4
    shape = np.hanning(NOTE_WINDOW)
    padded = np.pad(mono, NOTE_WINDOW // 2)
    frames = [np.abs(np.fft.rfft(padded[s:s + NOTE_WINDOW] * shape)) for s in range(0, len(padded) - NOTE_WINDOW, hop)]
    levels = np.array(frames)
    f = np.fft.rfftfreq(NOTE_WINDOW, 1.0 / NOTE_RATE)
    rows = np.zeros((len(levels), 12))
    aside = np.zeros(2)
    inner = levels[:, 1:-1]
    crests = (inner > levels[:, :-2]) & (inner > levels[:, 2:]) & (inner > 0.02 * np.max(levels, axis=1, keepdims=True))
    for row, column in zip(*np.nonzero(crests)):
        left, middle, right = np.log(levels[row, column:column + 3] + 1e-12)
        place = (column + 1 + 0.5 * (left - right) / (left - 2.0 * middle + right)) * f[1]
        if not 60.0 < place < 2200.0:
            continue
        note = 69.0 + 12.0 * np.log2(place / 440.0)
        strength = levels[row, column + 1]
        rows[row, int(round(note)) % 12] += strength
        turn = 2.0 * np.pi * (note - round(note))
        aside += strength * np.array([np.cos(turn), np.sin(turn)])
    return rows, float(np.arctan2(aside[1], aside[0]) / (2.0 * np.pi) * 100.0)


def key(rows):
    """The key that fits best, and the correlation. Loud moments count no more than quiet ones."""
    sums = np.sqrt(np.sum(rows ** 2, axis=1, keepdims=True))
    mean = np.mean((rows / np.maximum(sums, 1e-9))[sums[:, 0] > 0.01 * np.max(sums)], axis=0)
    found = []
    for tonic in range(12):
        for name, profile in (("major", MAJOR), ("minor", MINOR)):
            found.append((float(np.corrcoef(np.roll(profile, tonic), mean)[0, 1]), "%s %s" % (NOTES[tonic], name)))
    return sorted(found, reverse=True)[:3], mean / np.sum(mean)


def share_in(mean, tonic, mode):
    """How much of the notes belongs to a mode, from 0 to 1."""
    return float(sum(mean[(tonic + step) % 12] for step in MODES[mode]))


def beginnings(sound, rate):
    """Times at which notes begin: where the spectrum grows by a jump."""
    mono = _lowered(np.mean(sound, axis=0), rate, NOTE_RATE)
    size, hop = 1024, 240
    frames = np.lib.stride_tricks.sliding_window_view(np.pad(mono, size // 2), size)[::hop]
    levels = np.log1p(300.0 * np.abs(np.fft.rfft(frames * np.hanning(size), axis=1)) / size)
    growth = np.sum(np.maximum(levels[3:] - levels[:-3], 0.0), axis=1)
    around = np.convolve(growth, np.ones(75) / 75, mode="same")
    crests = (growth[1:-1] > growth[:-2]) & (growth[1:-1] >= growth[2:]) & (growth[1:-1] > 1.6 * around[1:-1] + 0.6)
    times = (np.flatnonzero(crests) + 3) * hop / NOTE_RATE
    kept = []
    for time in times:
        if not kept or time - kept[-1] > 0.12:
            kept.append(float(time))
    return kept


def shares(sound, rate):
    """Which part of the power lies in each of BANDS."""
    size = sound.shape[1]
    power = np.sum(np.abs(np.fft.rfft(sound, axis=1)) ** 2, axis=0)
    f = np.fft.rfftfreq(size, 1.0 / rate)
    whole = np.sum(power[(f > 20) & (f < 20000)])
    return {name: float(np.sum(power[(f >= low) & (f < high)]) / whole) for name, (low, high) in BANDS.items()}
