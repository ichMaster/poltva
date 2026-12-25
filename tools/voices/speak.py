"""Says a line: from the plan of sounds, pitch and loudness to samples."""

import functools

import numpy as np

import letters
import melody
import phones
import tract
from tract import HOP, RATE

LEAD, TAIL = 0.05, 0.15  # silence before and after a line, in seconds
LOUDNESS = -18.0  # of the parts with a voice, in decibels below full scale
HIGHEST_PEAK = -3.2  # the packing into Vorbis adds a little
HIGHEST_TONE = 8.0  # semitones over the middle of the voice
REST = 0.10  # room after the last sound for its end


def decibels(value):
    return 10.0 ** (value / 20.0)


def say(text, speaker, seed):
    """The samples of a line and its plan."""
    phrases, _ = letters.read(text)
    rng = np.random.default_rng(seed)
    plan = melody.planned(phrases, speaker, rng)
    sound = _Mouth(plan, speaker, rng).sound()
    return finished(sound), plan


def is_vowel(sound):
    return sound.name in letters.VOWELS


def vowel_target(piece):
    """F1 to F4 that a vowel aims at, for a man."""
    sound = piece.sound
    target = np.array(phones.VOWELS[sound.name])
    if sound.toward:
        share = phones.TOWARD[sound.name]
        target = (1.0 - share) * target + share * np.array(phones.VOWELS[sound.toward])
    if not sound.stressed:
        target = (1.0 - phones.SLACK) * target + phones.SLACK * np.array(phones.NEUTRAL)
    fronted = phones.FRONTED[sound.name]
    soft = [n for n in (piece.before, piece.after) if n and (n.sound.soft or n.sound.name == "j")]
    target[1] += fronted * (0.65 * len(soft) if piece.before in soft else 0.35 * len(soft))
    if soft and sound.name in "ae":
        target[0] -= 25.0 * len(soft)
    return target


def _nearest_vowel(piece, forward):
    """The vowel whose shape the mouth already has, or still has, during a consonant."""
    found = piece
    while found is not None:
        found = found.after if forward else found.before
        if found is not None and is_vowel(found.sound):
            return vowel_target(found)
    return None


def edge(piece, forward):
    """F1 to F4 where a consonant meets its neighbour after it (forward) or before it."""
    sound = piece.sound
    near = _nearest_vowel(piece, forward)
    if near is None:
        near = _nearest_vowel(piece, not forward)
    if near is None:
        near = np.array(phones.NEUTRAL)
    if sound.name == "h":
        return near * (0.92, 1.0, 1.0, 1.0)
    place = phones.PLACES[sound.name][sound.soft]
    return np.array((
        phones.EDGE_F1.get(sound.name, phones.CLOSED_F1),
        place.aim2 + place.share2 * (near[1] - place.aim2),
        place.aim3 + place.share3 * (near[2] - place.aim3),
        3500.0 + 0.5 * (near[3] - 3500.0),
    ))


def move_time(piece):
    if is_vowel(piece.sound):
        return 0.045
    return 0.02 if piece.sound.name == "h" else phones.PLACES[piece.sound.name][piece.sound.soft].time


@functools.cache
def _reference(speaker):
    """How strong a steady [a] of this voice is. All levels are next to it."""
    size = RATE // 2
    source, _ = tract.voice_source(
        np.full(size, speaker.pitch), np.full(size, speaker.openness),
        speaker._replace(jitter=0.0, shimmer=0.0, rough=0.0), np.random.default_rng(1),
    )
    centres = np.array([[*phones.VOWELS["a"], phones.F5]]) * speaker.tract
    answers = np.repeat(tract.mouth(centres, np.array([phones.WIDTHS]), speaker.tract), size // HOP + 1, axis=0)
    return np.sqrt(np.mean(tract.through(source, answers)[size // 4:] ** 2))


class _Mouth:
    """All that moves while a line is said, as curves with one value every HOP samples."""

    def __init__(self, plan, speaker, rng):
        self.plan, self.speaker, self.rng = plan, speaker, rng
        self.rows = int(np.ceil((plan.length + REST) * RATE / HOP)) + 1
        self.size = (self.rows - 1) * HOP
        self.t = np.arange(self.rows) * HOP / RATE
        self.voice = np.zeros(self.rows)  # strength of the pulses
        self.breath = np.zeros(self.rows)  # strength of the breath that goes through the mouth
        self.airy = np.zeros(self.rows)  # how much further the vocal folds are open than usual
        self.closed = np.zeros(self.rows)  # share of the hum through a closed mouth
        self.nose = {name: np.zeros(self.rows) for name in phones.NOSE}
        self.centres = [[], [], [], []]  # points (time, hertz) of F1 to F4
        self.bursts = []
        self.reference = _reference(speaker)

    def sound(self):
        for piece in self.plan.spoken:
            if is_vowel(piece.sound):
                self._vowel(piece)
            else:
                self._consonant(piece)
            if piece.last and piece.sound.name not in phones.NOISY:
                self._fade(piece)
        source, opened = self._source()
        answers = self._answers()
        rng = self.rng
        # The breath is strongest while the folds are open.
        air = tract.coloured_noise(rng, self.size, tract.noise_colour(((1800.0, 1.6, 1.0),)))
        strength = _at_samples(_soft(self.breath, 1.6), self.size)
        voiced = _at_samples(_soft(self.voice, 1.6), self.size)
        air *= strength * np.where(voiced > 0.05, 0.35 + 1.3 * opened, 1.0)
        # The mouth makes the breath louder or quieter. 0.5 is its mean for the open vowels.
        out = tract.through(source / self.reference + 0.5 * air, answers)
        return self._levelled(out) + self._noises(opened)

    def _levelled(self, sound):
        """Whether a tone of the voice happens to meet a resonance changes the strength of a
        vowel by many decibels. Most of that is taken back, so that no syllable gets lost."""
        at, gains = [], []
        for piece in self.plan.spoken:
            if is_vowel(piece.sound):
                size = piece.end - piece.start
                part = sound[int((piece.start + 0.2 * size) * RATE):int((piece.end - 0.35 * size) * RATE)]
                strength = 10.0 * np.log10(np.mean(part ** 2) + 1e-9)
                at.append(0.5 * (piece.start + piece.end))
                gains.append(np.clip(0.75 * (piece.level + phones.STRENGTH[piece.sound.name] - strength), -8.0, 8.0))
        if not at:
            return sound
        return sound * _at_samples(decibels(_soft(np.interp(self.t, at, gains), 4.0)), self.size)

    # Curves.

    def _fill(self, curve, start, end, value):
        """Sets a curve between two times. The steps are made soft later."""
        curve[(self.t >= start - 1e-9) & (self.t < end - 1e-9)] = value

    def _fade(self, piece):
        """At the end of a phrase the voice dies away and does not stop at once."""
        size = min(0.13, 0.6 * (piece.end - piece.start))
        fading = (self.t >= piece.end - size) & (self.t < piece.end + 0.035)
        way = (self.t[fading] - piece.end + size) / (size + 0.035)
        before = np.flatnonzero(fading)[0] - 1
        self.voice[fading] = self.voice[before] * np.cos(0.5 * np.pi * way) ** 1.3
        # The folds open for the next breath, so the voice ends airy.
        self.breath[fading] = self.breath[before] * (1.0 + 0.8 * np.sin(np.pi * way)) * (1.0 - way ** 4)
        self.airy[fading] = 0.5 * way

    def _aim(self, at, target):
        for points, value in zip(self.centres, target):
            points.append((at, value))

    def _vowel(self, piece):
        start, end = piece.start, piece.end
        size = end - start
        target = vowel_target(piece)
        before, after = piece.before, piece.after
        first = self._meeting(piece, before, target)
        last = self._meeting(piece, after, target)
        into = move_time(before) if before else 0.0
        out = 0.85 * move_time(after) if after else 0.0
        # In a short vowel the mouth turns back before it has got to the target.
        hurry = np.clip(((into + out) / size - 1.0) * 0.45, 0.0, 0.30)
        reached = target + hurry * (0.5 * (first + last) - target)
        squeeze = min(1.0, 0.92 * size / max(into + out, 1e-6))
        into, out = into * squeeze, out * squeeze
        for n, points in enumerate(self.centres):
            # F1 moves faster than the others: the mouth opens at once.
            quick = 0.6 if n == 0 else 1.0
            points.append((start, first[n]))
            points.append((start + 0.45 * quick * into, first[n] + 0.62 * (reached[n] - first[n])))
            points.append((start + quick * into, reached[n]))
            points.append((end - quick * out, reached[n]))
            points.append((end - 0.45 * quick * out, last[n] + 0.62 * (reached[n] - last[n])))
            points.append((end, last[n]))
        level = decibels(piece.level)
        self._fill(self.voice, start, end, level)
        self._fill(self.breath, start, end, level * decibels(self.speaker.breath))
        if piece.last:
            self._aim(end + REST, reached)

    def _meeting(self, piece, other, target):
        if other is None:
            return target
        if is_vowel(other.sound):
            return 0.5 * (target + vowel_target(other))
        return edge(other, forward=other is piece.before)

    def _consonant(self, piece):
        sound, start, end = piece.sound, piece.start, piece.end
        name = sound.name
        entry, leave = edge(piece, False), edge(piece, True)
        self._aim(start, entry)
        if name in phones.OWN:
            own = np.array(phones.OWN[name][sound.soft])
            if name == "l" and not sound.soft and piece.after and piece.after.sound.name in "ey":
                own[1] = phones.L_BEFORE_FRONT
            rim = min(0.012, 0.25 * (end - start))
            self._aim(start + rim, own)
            self._aim(end - rim, own)
        self._aim(end, leave)
        if piece.last:
            self._aim(end + REST, leave)
        level = decibels(piece.level)
        if name in phones.STOPS:
            self._stop(piece, level, leave)
        elif name in phones.AFFRICATES:
            noise, strength, hum, share = phones.AFFRICATES[name]
            opens = start + share * (end - start)
            if hum is not None:
                self._hum(start, end, level * decibels(hum), 0.75)
            self._hiss(opens, end, noise + ("'" if sound.soft else ""), level * decibels(strength), 0.004, 0.022, hum)
        elif name in phones.HISSES:
            strength, hum = phones.HISSES[name]
            if hum is not None:
                self._hum(start, end, level * decibels(hum), 0.35)
            if name == "kh":
                self._back_hiss(piece, entry, leave, level * decibels(strength))
            else:
                self._hiss(start, end, name + ("'" if sound.soft and name in ("s", "z", "sh", "zh") else ""),
                    level * decibels(strength), 0.025, 0.022, hum)
        elif name == "r":
            self._rolled(piece, level * decibels(phones.HUMS["r"]))
        else:
            self._fill(self.voice, start, end, level * decibels(phones.HUMS[name]))
            self._fill(self.breath, start, end, level * decibels(self.speaker.breath + phones.HUMS[name]))
            if name in ("m", "n"):
                self._fill(self.nose["n'" if name == "n" and sound.soft else name], start, end, 1.0)
            elif name == "h":
                self._fill(self.breath, start, end, level * decibels(phones.BREATH_OF_H))
                self._fill(self.airy, start, end, 0.7)

    def _hum(self, start, end, strength, closed):
        self._fill(self.voice, start, end, strength)
        self._fill(self.closed, start, end, closed)

    def _stop(self, piece, level, leave):
        sound, start, end = piece.sound, piece.start, piece.end
        stop = (phones.STOPS_SOFT if sound.soft else phones.STOPS)[sound.name]
        voiced = sound.name not in phones.VOICELESS
        after = piece.after.sound if piece.after else None
        if voiced:
            self._hum(start, end - stop.burst, level * decibels(phones.VOICED_CLOSURE), 1.0)
            self._hum(end - stop.burst, end, level * decibels(phones.VOICED_CLOSURE + 1.0), 0.3)
        # Before a consonant of the same place the mouth does not open.
        same_place = after and not is_vowel(after) and phones.PLACES.get(after.name) == phones.PLACES[sound.name]
        if same_place and after.name != "s":
            return
        strength = stop.level - (4.0 if after and not is_vowel(after) else 0.0)
        colour = stop.noise
        if colour:
            bumps = phones.NOISES[colour]
        else:
            bumps = _back_bumps(leave[1])
        fall = 0.6 * stop.burst
        self._noise(end - stop.burst, end + 0.004, bumps, level * decibels(strength), 0.0008, fall)
        if after is None:
            # At the end of a phrase the breath runs out through the open mouth.
            self._fill(self.breath, end, end + 0.035, level * decibels(-24.0))
        elif not voiced and is_vowel(after):
            # The voice comes a moment after the burst.
            self._fill(self.breath, end - 0.6 * stop.burst, end, level * decibels(-15.0))

    def _hiss(self, start, end, name, strength, rise, fall, voiced):
        name = {"z": "s", "z'": "s'", "zh": "sh", "zh'": "sh'"}.get(name, name)
        self._noise(start, end, phones.NOISES[name], strength, rise, fall, voiced is not None)

    def _back_hiss(self, piece, entry, leave, strength):
        """х: its noise glides from the vowel before to the vowel after."""
        middle = 0.5 * (piece.start + piece.end)
        half = 0.5 * (piece.end - piece.start)
        self._noise(piece.start, middle + 0.5 * half, _back_bumps(entry[1]), strength, 0.02, half)
        self._noise(middle - 0.5 * half, piece.end, _back_bumps(leave[1]), strength, half, 0.02)
        self._fill(self.breath, piece.start, piece.end, 0.4 * strength)

    def _rolled(self, piece, strength):
        """р: the tip of the tongue shuts the mouth for a moment, once or twice."""
        start, end = piece.start, piece.end
        self._fill(self.voice, start, end, strength)
        beat = (end - start) / piece.taps
        for tap in range(piece.taps):
            shut = start + (tap + 0.5) * beat - 0.010
            self._fill(self.voice, shut, shut + 0.020, 0.10 * strength)
            self._fill(self.closed, shut, shut + 0.020, 0.6)
            self._noise(shut + 0.018, shut + 0.028, phones.NOISES["t"], 0.02 * strength, 0.001, 0.006)

    def _noise(self, start, end, bumps, strength, rise, fall, voiced=False):
        self.bursts.append((start, end, bumps, strength, rise, fall, voiced))

    def _noises(self, opened):
        """All hisses and bursts together."""
        out = np.zeros(self.size)
        for start, end, bumps, strength, rise, fall, voiced in self.bursts:
            first, last = int(max(start, 0.0) * RATE), min(int(end * RATE), self.size)
            size = last - first
            if size < 8:
                continue
            colour = tract.noise_colour(bumps, self.speaker.tract ** 0.6)
            piece = tract.coloured_noise(self.rng, size, colour)
            up, down = max(min(int(rise * RATE), size // 2), 4), max(min(int(fall * RATE), size - 4), 4)
            piece[:up] *= np.sin(0.5 * np.pi * (np.arange(up) + 0.5) / up) ** 2
            piece[-down:] *= np.cos(0.5 * np.pi * (np.arange(down) + 0.5) / down) ** 2
            if voiced:
                piece *= 0.45 + 1.1 * opened[first:last]
            out[first:last] += strength * piece
        return out

    def _source(self):
        speaker, rng = self.speaker, self.rng
        at, semitones = zip(*self.plan.pitch)
        curve = np.interp(self.t, at, semitones)
        curve = _soft(curve, 9.0)
        # Nobody holds a tone exactly.
        curve += 0.22 * _soft(rng.standard_normal(self.rows), 18.0) * 8.0
        if speaker.tremble:
            way = 2.0 * np.pi * speaker.tremble_rate * self.t + rng.uniform(0.0, 6.28)
            curve += speaker.tremble * np.sin(way + 0.6 * np.sin(0.37 * way))
        # Behind a closed mouth the folds get less air, and the pitch sinks a little.
        curve -= 0.8 * _soft(self.closed, 4.0)
        pitch = speaker.pitch * 2.0 ** (np.minimum(curve, HIGHEST_TONE) / 12.0)
        self.pitch = pitch
        loud = _soft(self.voice, 1.6)
        # A quiet voice is a softer one: the folds shut less sharply.
        openness = speaker.openness * (1.0 + 0.35 * np.clip(1.0 - loud, 0.0, 1.0)) - 0.02 * np.clip(curve, -4.0, 6.0)
        openness += _soft(self.airy, 3.0)
        openness = np.clip(openness, tract.OPENNESS[0], tract.OPENNESS[-1])
        size = self.size
        wave, opened = tract.voice_source(_at_samples(pitch, size), _at_samples(openness, size), speaker, rng)
        strength = _at_samples(loud, size)
        if speaker.tremble:
            strength = strength * (1.0 + 0.08 * _at_samples(np.sin(way + 1.0), size))
        return wave * strength, opened

    def _answers(self):
        speaker = self.speaker
        centres = np.empty((self.rows, 5))
        for n, points in enumerate(self.centres):
            points.sort(key=lambda point: point[0])
            at, values = zip(*points)
            centres[:, n] = _soft(np.interp(self.t, at, values), 1.6)
            centres[:, n] *= 1.0 + 0.012 * _soft(self.rng.standard_normal(self.rows), 14.0) * 7.0
        centres[:, 4] = np.maximum(phones.F5, centres[:, 3] + 500.0)
        centres *= speaker.tract
        # On a high tone the mouth opens more, so that F1 does not get under the pitch.
        centres[:, 0] = np.maximum(centres[:, 0], 1.08 * self.pitch)
        centres[:, 1] = np.maximum(centres[:, 1], centres[:, 0] + 200.0)
        widths = np.repeat(np.array([phones.WIDTHS]), self.rows, axis=0)
        noses = {name: _soft(curve, 1.4) for name, curve in self.nose.items()}
        nasal = sum(noses.values())
        # Near м and н the nose is open in the vowel too.
        # A high voice has few tones; wide resonances catch them more evenly.
        widths *= (1.0 + 0.5 * np.clip(self.pitch / 200.0 - 0.6, 0.0, 1.2))[:, None]
        widths[:, 0] += 60.0 * _soft(nasal, 8.0) + 25.0 * max(speaker.openness - 1.0, 0.0)
        closed = _soft(self.closed, 1.4)[:, None]
        answers = tract.mouth(centres, widths, speaker.tract)
        answers *= (1.0 - closed) * (1.0 - np.minimum(nasal, 1.0)[:, None])
        answers += closed * tract.closed_mouth()[None, :]
        for name, curve in noses.items():
            answers += curve[:, None] * tract.nose(phones.NOSE[name], speaker.tract)[None, :]
        return answers


def _back_bumps(centre):
    front = np.clip((centre - 1300.0) / 700.0, 0.0, 1.0)
    bumps = [(centre * ratio, octaves, strength * (1.0 - front)) for ratio, octaves, strength in phones.BACK_NOISE]
    return bumps + [(centre * ratio, octaves, strength * front) for ratio, octaves, strength in phones.BACK_NOISE_FRONT]


def _soft(curve, width):
    """A curve without corners; width in steps of the mouth."""
    reach = int(np.ceil(3.0 * width))
    bell = np.exp(-0.5 * (np.arange(-reach, reach + 1) / width) ** 2)
    padded = np.concatenate((np.full(reach, curve[0]), curve, np.full(reach, curve[-1])))
    return np.convolve(padded, bell / np.sum(bell), mode="valid")


def _at_samples(curve, size):
    return np.interp(np.arange(size) / HOP, np.arange(len(curve)), curve)


def finished(sound):
    """At the wanted loudness, without deep rumble, with silence around it."""
    size = len(sound)
    wide = 1 << int(size + RATE // 2).bit_length()
    f = np.fft.rfftfreq(wide, 1.0 / RATE)
    spectrum = np.fft.rfft(sound, wide) * (f ** 4 / (f ** 4 + 65.0 ** 4))
    sound = np.fft.irfft(spectrum, wide)[:size]
    ends = int(0.004 * RATE)
    sound[:ends] *= np.linspace(0.0, 1.0, ends)
    down = int(0.03 * RATE)
    sound[-down:] *= np.cos(0.5 * np.pi * np.arange(down) / down) ** 2
    # What is 50 dB under the peak at the end is silence already.
    heard = np.flatnonzero(np.abs(sound) > decibels(-50.0) * np.max(np.abs(sound)))
    sound = sound[: min(heard[-1] + down, size)]
    sound = np.concatenate((np.zeros(int(LEAD * RATE)), sound, np.zeros(int(TAIL * RATE))))
    for _ in range(4):
        sound = limited(sound * decibels(LOUDNESS - loudness(sound)), decibels(HIGHEST_PEAK))
    return sound


def loudness(sound):
    """The mean strength of the parts with a voice, in decibels: of all pieces of 20 ms that are
    not more than 20 dB under the strong ones."""
    step = RATE // 50
    power = np.mean(sound[: len(sound) // step * step].reshape(-1, step) ** 2, axis=1)
    strong = np.sort(power)[int(0.95 * len(power))]
    return 10.0 * np.log10(np.mean(power[power > 0.01 * strong]) + 1e-12)


def limited(sound, highest):
    """Makes the few peaks over the highest value lower, for some milliseconds around them."""
    over = np.maximum(np.abs(sound) / highest, 1.0)
    reach = int(0.004 * RATE)
    need = over.copy()
    # The largest need within the reach, found by doubling.
    done = 1
    while done < reach:
        step = min(done, reach - done)
        need[step:] = np.maximum(need[step:], need[:-step])
        done += step
    bell = np.hanning(reach + 2)[1:-1]
    gain = np.convolve(1.0 / need, bell / np.sum(bell), mode="full")
    # The window looks back by its reach; the curve is moved so that it is ready before the peak.
    return sound * gain[reach - 1:reach - 1 + len(sound)] if np.max(over) > 1.0 else sound
