"""When each sound begins and ends, how high the voice is and how loud."""

import dataclasses

import numpy as np

import letters
import phones

PAUSES = {
    "comma": 0.20, "semicolon": 0.32, "colon": 0.30, "dash": 0.34, "statement": 0.46, "exclamation": 0.42,
    "question": 0.48, "trailing": 0.70,
}
# How much longer the last vowel of a phrase is, and the consonants around it.
LAST = {
    "comma": (1.28, 1.12), "semicolon": (1.35, 1.15), "colon": (1.35, 1.15), "dash": (1.35, 1.15),
    "statement": (1.42, 1.20), "exclamation": (1.30, 1.15), "question": (1.35, 1.15), "trailing": (1.75, 1.25),
}


@dataclasses.dataclass
class Spoken:
    """A sound with its place in time."""

    sound: letters.Sound
    start: float
    end: float
    level: float = 0.0  # decibels next to a stressed vowel
    first: bool = False  # in its phrase
    last: bool = False
    taps: int = 0  # beats of the tongue in р
    before: "Spoken | None" = None  # neighbours without a pause between
    after: "Spoken | None" = None


@dataclasses.dataclass
class Plan:
    spoken: list
    pitch: list  # points (time, semitones from the middle of the voice)
    length: float

    def pace(self):
        """Sounds a second, without the pauses."""
        return len(self.spoken) / sum(piece.end - piece.start for piece in self.spoken)


def planned(phrases, speaker, rng):
    """The whole line. Every phrase varies a little, so that the lines do not sound alike."""
    spoken, pitch = [], []
    at = 0.0
    register = 0.0
    for number, phrase in enumerate(phrases):
        pace = speaker.pace * rng.uniform(0.96, 1.05)
        # A short phrase is said more slowly than a long one.
        pace *= np.interp(len(phrase.sounds), (3, 10, 40), (0.86, 0.97, 1.05))
        part = _timed(phrase, at, pace)
        _levels(phrase, part, rng)
        # The voice starts a new sentence higher and sinks within it from phrase to phrase.
        fresh = number == 0 or phrases[number - 1].end in letters.ENDS.values()
        register = rng.uniform(-0.3, 0.8) if fresh else register - 0.5
        pitch += _melody(phrase, part, speaker, register, rng)
        spoken += part
        at = part[-1].end
        if number + 1 < len(phrases):
            at += PAUSES[phrase.end] * speaker.pauses * rng.uniform(0.9, 1.15)
    return Plan(spoken, pitch, at)


def _is_vowel(sound):
    return sound.name in letters.VOWELS


def _timed(phrase, at, pace):
    sounds = phrase.sounds
    vowels = [i for i, sound in enumerate(sounds) if _is_vowel(sound)]
    last_vowel = vowels[-1] if vowels else len(sounds) - 1
    asked = next((number for number, word in enumerate(phrase.words) if word.asked), None)
    part = []
    for i, sound in enumerate(sounds):
        before = sounds[i - 1] if i else None
        after = sounds[i + 1] if i + 1 < len(sounds) else None
        taps = 0
        if _is_vowel(sound):
            length = (phones.STRESSED if sound.stressed else phones.UNSTRESSED)[sound.name]
            if sound.stressed and sound.word == asked:
                length *= 1.12
            # The syllable right before the stressed one is a little longer than the others.
            if not sound.stressed and _next_vowel_stressed(sounds, i):
                length *= 1.08
            if i == last_vowel:
                length *= LAST[phrase.end][0]
        else:
            if sound.name == "r":
                between = before and after and _is_vowel(before) and _is_vowel(after)
                taps = 1 if between and not after.stressed else 2
                length = taps * phones.TAP + 0.016
            else:
                length = phones.CONSONANTS[sound.name]
                if sound.long:
                    length *= 1.75
                elif before and not _is_vowel(before) or after and not _is_vowel(after):
                    length *= 0.90
            if after and _is_vowel(after) and after.stressed:
                length *= 1.10
            if i >= last_vowel - 1:
                length *= LAST[phrase.end][1]
        # A tap of the tongue has its own speed.
        length /= 1.0 if taps else pace
        part.append(Spoken(sound, at, at + length, taps=taps))
        at += length
    for left, right in zip(part, part[1:]):
        left.after, right.before = right, left
    part[0].first = part[-1].last = True
    return part


def _next_vowel_stressed(sounds, i):
    following = next((sound for sound in sounds[i + 1:] if _is_vowel(sound)), None)
    return following is not None and following.stressed and following.word == sounds[i].word


def _levels(phrase, part, rng):
    lively = {"exclamation": 1.5, "trailing": -1.5}.get(phrase.end, 0.0)
    size = part[-1].end - part[0].start
    for piece in part:
        way = (piece.start - part[0].start) / size
        sink = -2.5 * way if phrase.end in ("statement", "trailing", "exclamation") else -1.0 * way
        piece.level = lively + sink
        if _is_vowel(piece.sound):
            word = phrase.words[piece.sound.word]
            if not piece.sound.stressed:
                piece.level -= 2.5
            elif word.asked:
                piece.level += 1.5
            piece.level += rng.uniform(-0.5, 0.5)


def _melody(phrase, part, speaker, register, rng):
    """Points of the pitch in semitones. Every stressed syllable has a small rise; the asked word
    of the phrase has the movement that says how the phrase ends."""
    start, end = part[0].start, part[-1].end
    size = end - start
    span = speaker.span * rng.uniform(0.9, 1.12)
    kind = phrase.end
    wide = {"exclamation": 1.35, "question": 1.15, "trailing": 0.6}.get(kind, 1.0)
    points = [(start, register + rng.uniform(0.0, 0.8) + (0.25 * span if kind == "exclamation" else 0.0))]

    def base(at):
        """The low line between the accents. It sinks along the phrase."""
        return register - 0.2 * span - 0.30 * span * (at - start) / size

    accents = []
    for word in phrase.words:
        stressed = next((p for p in part if p.sound.stressed and any(p.sound is s for s in word.sounds)), None)
        if word.accented and stressed:
            accents.append((word, stressed))
    main = next((i for i, (word, _) in enumerate(accents) if word.asked), len(accents) - 1)
    for i, (word, vowel) in enumerate(accents):
        length = vowel.end - vowel.start
        onset = vowel.start - (0.04 if vowel.before else 0.0)
        if i < main:
            peak = register + span * (0.75 - 0.25 * i / max(main, 1)) * rng.uniform(0.7, 1.15)
            points += [(onset, base(onset)), (vowel.end - 0.1 * length, peak)]
            points.append((vowel.end + 0.10, 0.5 * (peak + base(vowel.end))))
        elif i > main:
            # After the peak of the phrase only traces of the accents are left.
            low = register - 0.55 * speaker.final_drop if kind != "comma" else base(onset) + 0.4 * span
            points += [(onset, low), (vowel.start + 0.5 * length, low + 0.18 * span)]
        else:
            points += _main_accent(kind, phrase.asks_with_word, vowel, onset, register, span * wide, base, speaker, end)
    last = points[-1][1]
    if kind == "statement" or kind == "exclamation":
        points.append((end, register - speaker.final_drop))
    elif kind == "question":
        points.append((end, last + 0.45 * span if phrase.asks_with_word else last - 0.5))
    elif kind in ("comma", "dash", "colon", "semicolon"):
        points.append((end, last - 0.12 * span))
    else:
        points.append((end, last - 0.15 * span))
    points.sort()
    return points


def _main_accent(kind, asking, vowel, onset, register, span, base, speaker, end):
    start, length = vowel.start, vowel.end - vowel.start
    closes = end - vowel.end < 0.09  # nothing follows in which the voice could fall
    if kind in ("statement", "exclamation"):
        high = register + span * (0.75 if kind == "statement" else 1.0)
        low = register - 0.8 * speaker.final_drop
        return [(onset - 0.03, base(onset) + 0.25 * span), (start + 0.22 * length, high),
                (start + (0.9 if closes else 1.0) * length, low if closes else 0.5 * (high + low)),
                (vowel.end + 0.09, low)]
    if kind == "question" and asking:
        high = register + 1.05 * span
        return [(onset - 0.02, register), (start + 0.35 * length, high), (vowel.end, register + 0.55 * span),
                (vowel.end + 0.16, register - 0.35 * span)]
    if kind == "question":
        high = register + 1.35 * span
        found = [(onset, base(onset)), (start + 0.15 * length, base(onset) + 0.1 * span),
                 (start + (0.85 if closes else 0.95) * length, high)]
        return found if closes else found + [(vowel.end + 0.14, register - 0.30 * span)]
    if kind == "trailing":
        return [(onset, base(onset)), (start + 0.4 * length, register + 0.4 * span), (vowel.end, register)]
    # A phrase that goes on ends high.
    return [(onset, base(onset) - 0.05 * span), (start + 0.95 * length, register + 0.85 * span)]
