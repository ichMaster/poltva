"""Measures the pieces in audio/music/. Runs in the Python of Blender.

    tools/make_music.sh --check [<piece> ...]

It ends with an error if a piece is too loud or too quiet, comes near full scale, ends with a cut,
or has a hole. The key and the rest are for whoever compares takes.
"""

import pathlib
import sys

import numpy as np

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))

import finish  # noqa: E402
import measure  # noqa: E402
from pieces import PIECES  # noqa: E402

# The strongest partials of the bell, from tools/sounds/places.py. Its strike note is a D.
BELL_HZ = (590.0 * 0.598, 590.0, 590.0 * 1.502)
LONGEST_HOLE_S = 5.0


def describe(name):
    """Prints what a piece is like and returns what is wrong with it."""
    path = finish.MUSIC / (name + ".ogg")
    sound = finish.read_finished(path)
    seconds = sound.shape[1] / finish.RATE
    loud = measure.loudness(sound, finish.RATE)
    peak = measure.highest_peak(sound)
    levels = finish.levels_of(sound, 0.4, 0.1)
    inner = levels[20:-60] < loud - 27.0
    hole, longest = 0, 0
    for is_low in inner:
        hole = hole + 1 if is_low else 0
        longest = max(longest, hole)
    rows, aside = measure.notes_over_time(sound, finish.RATE)
    best, mean = measure.key(rows)
    # The bell may ring at any time: which part of the music lies a semitone beside its partials.
    beside = [(int(round(69 + 12 * np.log2(f / 440.0))) + step) % 12 for f in BELL_HZ for step in (-1, 1)]
    own = [int(round(69 + 12 * np.log2(f / 440.0))) % 12 for f in BELL_HZ]
    rubs = sum(mean[note] for note in set(beside) - set(own))
    shares = measure.shares(sound, finish.RATE)
    print("[music] %-10s %5.1f s %6.1f LUFS, peak %5.1f dB, %5.2f MB, %3.0f notes a minute, longest rest %.1f s" % (
        name, seconds, loud, peak, path.stat().st_size / 1e6, len(measure.beginnings(sound, finish.RATE)) / seconds * 60.0, longest * 0.1))
    print("[music]            %s (%.2f), tuning %+.0f cents, beside the bell %.0f %%, %s" % (
        best[0][1], best[0][0], aside, 100.0 * rubs, " ".join(
            "%s %.0f" % (note, 100.0 * share) for note, share in zip(measure.NOTES, mean) if share > 0.03)))
    print("[music]            " + ", ".join("%s %.0f %%" % (band, 100.0 * share) for band, share in shares.items()))
    wrong = []
    if abs(loud - finish.LOUDNESS) > 0.7:
        wrong.append("%s has %.1f LUFS" % (name, loud))
    if peak > -2.0:
        wrong.append("%s has a peak of %.1f dB" % (name, peak))
    if longest * 0.1 > LONGEST_HOLE_S:
        wrong.append("%s is silent for %.1f s" % (name, longest * 0.1))
    if "joint" not in PIECES[name] and np.max(np.abs(sound[:, -480:])) > 0.003:
        wrong.append("%s ends with a cut" % name)
    return wrong


def main(names):
    wrong = []
    for name in names or PIECES:
        wrong += describe(name)
    if wrong:
        sys.exit("check.py: " + "; ".join(wrong))


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
