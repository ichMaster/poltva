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
VOICE = (60.0, 500.0)  # hertz: the lowest and the highest note of a voice
VOICED = 0.6  # how much a piece of sound with a note is like itself one period later
# A whisper is noise and has no notes. With these two instead of 900 Hz and VOICED its noise is no longer
# taken for a note, and at most this part of it may be on one.
WHISPER_BELOW, WHISPER_VOICED = 2500.0, 0.75
WHISPERED = 0.07
# Nor may one syllable be spoken half aloud: a note as long as this, in seconds, is heard as a voice.
WHISPERED_NOTE = 0.07
# What tells these letters from those is the voice, which a whisper has not: nobody hears whether "буди" or
# "бути" was whispered.
ALIKE_IN_WHISPER = str.maketrans("бдзжгґ", "птсшхк")
CREAK = 8.0  # a note that lies so many semitones below the middle one is a creak


def _strength(sound):
    """In decibels, for each hundredth of a second."""
    power = np.mean(sound[: len(sound) // STEP * STEP].reshape(-1, STEP) ** 2, axis=1)
    return 10.0 * np.log10(power + 1e-12)


def loud_of(strength):
    return np.percentile(strength, 95)


def finished(raw, level=0.0):
    """Without rumble and without the silence at its ends, that many decibels louder than usual."""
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
        sound = limited(sound * decibels(LOUDNESS + level - loudness(sound)), decibels(HIGHEST_PEAK))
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


def _notes(sound, below=900.0, voice_from=VOICED):
    """For each hundredth of a second with a voice the note, in semitones, and the strength, in decibels, and
    for every hundredth whether it has a voice: from how much the sound is like itself a little later,
    without what lies above a frequency."""
    wide, slower = 1 << int(len(sound)).bit_length(), 6
    f = np.fft.rfftfreq(wide, 1.0 / RATE)
    low = np.fft.irfft(np.fft.rfft(sound, wide) * (f < below), wide)[: len(sound)][::slower]
    rate, piece = RATE // slower, RATE // slower // 25
    window = np.hanning(piece)
    pieces = np.lib.stride_tricks.sliding_window_view(low, piece)[:: rate // 100] * window

    def alike(of):
        return np.fft.irfft(np.abs(np.fft.rfft(of, 2 * piece)) ** 2)[..., :piece]

    first, last = int(rate / VOICE[1]), int(rate / VOICE[0])
    usual = alike(window)
    same = alike(pieces)
    same = (same / (same[:, :1] + 1e-12) / (usual / usual[0] + 1e-3))[:, first:last]
    best = same.max(axis=1)
    # The first top that is nearly as high as the highest: a later one is the note an octave below.
    tops = (same[:, 1:-1] >= same[:, :-2]) & (same[:, 1:-1] >= same[:, 2:]) & (same[:, 1:-1] > 0.88 * best[:, None])
    period = np.where(tops.any(axis=1), tops.argmax(axis=1) + 1, same.argmax(axis=1)) + first
    strength = 10.0 * np.log10(np.mean(pieces ** 2, axis=1) + 1e-12)
    voiced = (best > voice_from) & (strength > loud_of(strength) - 28.0)
    return 12.0 * np.log2(rate / period[voiced]), strength[voiced], voiced


def voice_in(sound):
    """The part of the sound that has a voice in it: near 0 for a whisper, 0.5 to 0.9 when she speaks."""
    strength = _strength(sound)
    loud = np.sum(strength > loud_of(strength) - 28.0)
    return min(len(_notes(sound, WHISPER_BELOW, WHISPER_VOICED)[0]) / max(loud, 1), 1.0)


def longest_note(sound):
    """How long the voice stays on without a break, in seconds. In a whisper that is a spoken syllable, which
    the part of the whole does not show."""
    voiced = _notes(sound, WHISPER_BELOW, WHISPER_VOICED)[2]
    return max(map(len, "".join("#" if on else "." for on in voiced).split("."))) * STEP / RATE


def spoken(sound):
    """What is wrong with a whisper."""
    if voice_in(sound) > WHISPERED:
        yield f"no whisper, {voice_in(sound):.0%} of it has a voice"
    if longest_note(sound) > WHISPERED_NOTE:
        yield f"no whisper, a note of {longest_note(sound):.2f} s"


def liveliness(sound, with_creaks=True):
    """How far the voice moves: the range of its notes in semitones and half that of its strength in
    decibels, each without the highest and the lowest tenth. For a whisper, which has no notes, only
    the strength counts. A quiet voice creaks at the end of a sentence, and a creak is read as a note an
    octave too low. Without creaks these notes are put back, so that they do not count as movement."""
    notes, strength, _ = _notes(sound)
    if len(notes) < 20:
        strength = _strength(sound)
        return 0.5 * float(np.ptp(np.percentile(strength[strength > loud_of(strength) - 28.0], (10, 90))))
    if not with_creaks:
        notes = np.where(notes < np.median(notes) - CREAK, notes + 12.0, notes)
    return float(np.ptp(np.percentile(notes, (10, 90))) + 0.5 * np.ptp(np.percentile(strength, (10, 90))))


def _plain(text):
    """Only what can be heard: no case, stress, punctuation or spaces. The words й and і are one
    word, written by what stands around it, and a drawn-out "Еее" is an "Е". Before a soft л an с is soft
    as well, so the old spelling "сьлюза" sounds like "слюза"."""
    text = re.sub(r"\([^)]*\)|\[[^\]]*\]", " ", text.lower())
    text = re.sub("сьл(?=[юяєіь])", "сл", text)
    words = re.findall(r"[а-яґєії0-9a-z]+", re.sub("[\u0301'’ʼ`]", "", text))
    return re.sub(r"(.)\1{2,}", r"\1", "".join("і" if word == "й" else word for word in words))


def agreement(text, transcript, is_whispered=False):
    """1 if the recording says the text, less for each letter that differs."""
    wanted, said = _plain(text), _plain(transcript)
    if is_whispered:
        wanted, said = wanted.translate(ALIKE_IN_WHISPER), said.translate(ALIKE_IN_WHISPER)
    return difflib.SequenceMatcher(None, wanted, said, autojunk=False).ratio()


def noises(transcript):
    """What the listener heard besides speech."""
    return re.findall(r"[(\[]([^)\]]*)[)\]]", transcript)
