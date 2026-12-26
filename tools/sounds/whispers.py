"""The murmur of many people who whisper in the hall when the water runs away.

It is made from recordings that the game has already: the rumours of the residents. Their voices are
taken out and breath is put in their place, so that normal speech becomes a whisper. Then the
recordings are cut into pieces that are shorter than a word, and each whisperer gets pieces of many
sentences in a random order. So it has the sound of the language, but nobody can understand anything.

The lines that the residents whisper themselves are not used: a word of them would be recognised.
"""

import json
import pathlib

import aud
import numpy as np

from ambience import _echoing, _level, _packed
from synth import RATE, Track, filtered, high, hiss, joined, low, samples, wander

LINES = pathlib.Path(__file__).resolve().parents[2] / "data" / "lines.json"
FRAME, HOP = 1024, 256
# What is finer than this in a spectrum is the pitch of the voice, in samples of the cepstrum.
ENVELOPE = 60
# A piece of speech in seconds. Most syllables take 0.15 to 0.25 s, so a word is never whole.
SHORTEST, LONGEST = 0.10, 0.24
# The pieces overlap by this much.
JOINT = 0.03
WINDOW = np.sqrt(0.5 - 0.5 * np.cos(2.0 * np.pi * np.arange(FRAME) / FRAME))


def _recordings():
    """The rumours by their voices, as they are in data/lines.json."""
    voices = {}
    for line in json.loads(LINES.read_text(encoding="utf-8")):
        if line["kind"] == "rumour":
            sound = aud.Sound(str(LINES.parents[1] / line["audio"])).rechannel(1).resample(RATE, False)
            voices.setdefault(line["speaker"], []).append(sound.data()[:, 0].astype(float))
    return [voices[name] for name in sorted(voices)]


def _spectra(sound):
    padded = np.concatenate((np.zeros(FRAME), sound, np.zeros(2 * FRAME)))
    count = (len(padded) - FRAME) // HOP
    places = np.arange(count)[:, None] * HOP + np.arange(FRAME)[None, :]
    return np.fft.rfft(padded[places] * WINDOW, axis=1)


def _whispered(rng, speech):
    """The same words without a voice: noise with the resonances of the mouth at each moment."""
    spectra = _spectra(speech)
    strength = np.log(np.abs(spectra) + 1e-5)
    cepstrum = np.fft.irfft(strength, axis=1)
    cepstrum[:, ENVELOPE:FRAME - ENVELOPE + 1] = 0.0
    mouth = np.exp(np.fft.rfft(cepstrum, axis=1).real)
    # A whisper has little of the low tones of a voice, and more of the high ones.
    f = np.fft.rfftfreq(FRAME, 1.0 / RATE)
    mouth *= (f / 700.0) ** 2 / (1.0 + (f / 700.0) ** 2) * (1.0 + (f / 1500.0) ** 2) ** 0.35
    breath = _spectra(hiss(rng, len(speech) / RATE)[: len(speech)])
    breath /= np.sqrt(np.mean(np.abs(breath) ** 2))
    pieces = np.fft.irfft(breath * mouth, FRAME, axis=1) * WINDOW
    out = np.zeros(len(pieces) * HOP + FRAME)
    np.add.at(out, np.arange(len(pieces))[:, None] * HOP + np.arange(FRAME)[None, :], pieces)
    return out[FRAME:FRAME + len(speech)]


def _piece(rng, sentences):
    """A moment in which something is said, from a random sentence, sometimes backwards."""
    size = samples(rng.uniform(SHORTEST, LONGEST))
    while True:
        sentence = sentences[rng.integers(len(sentences))]
        start = rng.integers(len(sentence) - size)
        piece = sentence[start:start + size]
        if np.std(piece) > 0.5 * np.std(sentence):
            break
    if rng.random() < 0.4:
        piece = piece[::-1]
    ends = np.minimum(np.minimum(np.arange(size), np.arange(size)[::-1]) / samples(JOINT), 1.0)
    return piece / np.std(piece) * np.sin(0.5 * np.pi * ends)


def _whisperer(rng, sentences, length):
    """One person: some syllables in a breath, then a pause in which somebody else answers."""
    out = Track(length, loop=True)
    at = began = rng.uniform(0.0, 3.0)
    while at < began + length - 1.5:
        syllables = rng.integers(4, 13)
        loud = rng.uniform(0.5, 1.0)
        for number in range(syllables):
            piece = _piece(rng, sentences)
            # A sentence dies away.
            out.add(piece, at % length, loud * rng.uniform(0.45, 1.0) * (1.0 - 0.45 * number / syllables))
            at += len(piece) / RATE - JOINT
        at += rng.uniform(0.4, 0.9) + rng.exponential(0.9)
    return out.data


def murmur(rng, _variant):
    """Two dozen people along the rails. A few are near, the most are far across the water."""
    length = 21.0
    voices = [[_whispered(rng, speech) for speech in sentences] for sentences in _recordings()]
    out = Track(length, loop=True)
    for number in range(24):
        near = number < 5
        way = joined(high(500.0), low(rng.uniform(5000.0, 7500.0) if near else rng.uniform(2200.0, 4000.0)))
        person = filtered(_whisperer(rng, voices[number % len(voices)], length), way, loop=True)
        out.add(_level(person), 0.0, rng.uniform(0.6, 0.8) if near else rng.uniform(0.25, 0.55))
    # The whole of it swells and sinks a little, as people fall silent and begin again.
    out.data *= np.exp(0.22 * wander(rng, length, 0.35, loop=True))
    return _packed(_echoing(_level(out.data), 0.45, 12.0, 1.4), 1.5)
