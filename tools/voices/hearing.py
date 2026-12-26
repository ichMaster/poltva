"""Cuts and levels a recording, and tells what is wrong with it."""

import difflib
import re

import numpy as np

from speak import LOUDNESS, RATE, decibels, limited, loudness

LEAD, TAIL = 0.06, 0.09  # silence that is left before and after the speech, in seconds
HIGHEST_PEAK = -3.2  # the packing into Vorbis adds a little
QUIET = -42.0  # what is this far below the loud parts, in decibels, is no speech
STEP = RATE // 100
RUMBLE = 50.0  # hertz
# Letters a second, pauses included. A few words are said slowly.
PACE = (6.5, 16.5)
PACE_SHORT = (3.3, 16.5)
SHORT_LETTERS = 25
LONGEST_PAUSE = 1.2
NOISE = -45.0  # in the pauses, below the loud parts
OPEN = -45.0  # a raw recording that is louder than this at an end was cut there
CLIPPED = 0.0005  # the part of the samples at the limit


def _strength(sound):
    """In decibels, for each hundredth of a second."""
    power = np.mean(sound[: len(sound) // STEP * STEP].reshape(-1, STEP) ** 2, axis=1)
    return 10.0 * np.log10(power + 1e-12)


def loud_of(strength):
    return np.percentile(strength, 95)


def finished(raw):
    """Without rumble and without the silence at its ends, as loud as all others."""
    wide = 1 << int(len(raw) + RATE // 2).bit_length()
    f = np.fft.rfftfreq(wide, 1.0 / RATE)
    sound = np.fft.irfft(np.fft.rfft(raw, wide) * (f ** 4 / (f ** 4 + RUMBLE ** 4)), wide)[: len(raw)]
    strength = _strength(sound)
    speech = np.flatnonzero(strength > loud_of(strength) + QUIET)
    lead, tail = int(LEAD * RATE), int(TAIL * RATE)
    sound = np.concatenate((np.zeros(lead), sound, np.zeros(tail)))
    # The places have moved by the lead, so the cut begins that much before the speech.
    sound = sound[speech[0] * STEP:(speech[-1] + 1) * STEP + lead + tail].copy()
    sound[:lead] *= np.linspace(0.0, 1.0, lead) ** 2
    sound[-tail:] *= np.linspace(1.0, 0.0, tail) ** 2
    for _ in range(4):
        sound = limited(sound * decibels(LOUDNESS - loudness(sound)), decibels(HIGHEST_PEAK))
    return sound


def faults(raw, sound, letters):
    """What can be measured: length, pauses, noise, cut ends, a level over the limit."""
    pace = letters / (len(sound) / RATE)
    slowest, fastest = PACE if letters > SHORT_LETTERS else PACE_SHORT
    if not slowest < pace < fastest:
        yield f"{pace:.1f} letters a second"
    strength = _strength(sound)
    loud = loud_of(strength)
    still = "".join("." if value < loud + QUIET + 5.0 else "#" for value in strength)
    pause = max((len(part) for part in re.findall(r"\.+", still)), default=0) * STEP / RATE
    if pause > LONGEST_PAUSE:
        yield f"a pause of {pause:.1f} s"
    margin = int(LEAD * RATE) // STEP
    stillest = np.percentile(strength[margin:-margin], 2)
    if pause > 0.15 and stillest > loud + NOISE:
        yield f"noise of {stillest - loud:.0f} dB in the pauses"
    ends = _strength(raw)
    if max(ends[:2]) > loud_of(ends) + OPEN:
        yield "the start is cut off"
    if max(ends[-2:]) > loud_of(ends) + OPEN:
        yield "the end is cut off"
    if np.mean(np.abs(raw) > 0.999) > CLIPPED:
        yield "the level is over the limit"


def _plain(text):
    """Only what can be heard: no case, stress, punctuation or spaces. The words й and і are one
    word, written by what stands around it, and a drawn-out "Еее" is an "Е"."""
    text = re.sub(r"\([^)]*\)|\[[^\]]*\]", " ", text.lower())
    words = re.findall(r"[а-яґєії0-9a-z]+", re.sub("[\u0301'’ʼ`]", "", text))
    return re.sub(r"(.)\1{2,}", r"\1", "".join("і" if word == "й" else word for word in words))


def agreement(text, transcript):
    """1 if the recording says the text, less for each letter that differs."""
    wanted, said = _plain(text), _plain(transcript)
    return difflib.SequenceMatcher(None, wanted, said, autojunk=False).ratio()


def noises(transcript):
    """What the listener heard besides speech."""
    return re.findall(r"[(\[]([^)\]]*)[)\]]", transcript)
