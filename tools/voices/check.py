"""Measures the voices and the finished recordings, because nobody listens to every build:
    tools/make_voices.sh --check [id ...]
Prints the values and ends with an error if one is out of its limits. Writes a picture of each
recording to build/voices/.
"""

import json
import pathlib
import sys

FOLDER = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(FOLDER))
import numpy as np  # noqa: E402

import build_all  # noqa: E402
import letters  # noqa: E402
import measure  # noqa: E402
import melody  # noqa: E402
import ogg  # noqa: E402
import phones  # noqa: E402
import picture  # noqa: E402
import speak  # noqa: E402
import speakers  # noqa: E402

PICTURES = build_all.ROOT / "build" / "voices"
A = letters.STRESS

# Spelling and sounds, "'" for soft and ":" for long.
SPELLING = {
    f"життя{A}": "zh y t': a", f"про{A}сьба": "p r o z' b a", f"боротьба{A}": "b o r o d' b a",
    f"смія{A}ться": "s' m' i j a ts': a", f"смі{A}єшся": "s' m' i j e s': a", f"книжці{A}": "k n y z' ts' i",
    f"дочці{A}": "d o ts': i", f"шістдеся{A}т": "sh' i z d e s' a t", f"шістсо{A}т": "sh' i s: o t",
    f"шістна{A}дцять": "sh' i s n a ts': a t'", f"свя{A}то": "s' v' a t o", f"дзвін{A}": "dz' v' i n",
    f"відзна{A}ка": "v' i d z n a k a", f"джерело{A}": "dzh e r e l o", f"щу{A}ка": "sh ch u k a",
    f"м'я{A}со": "m j a s o", f"об'ї{A}зд": "o b j i z d", f"ле{A}гко": "l e kh k o", f"вокза{A}л": "v o g z a l",
    f"отже{A}": "o d zh e", f"зши{A}ти": "sh: y t y", f"бага{A}тство": "b a h a ts t v o",
    f"студе{A}нтський": "s t u d e n' s' k y j", f"во{A}вк": "v o w k", f"ґа{A}нок": "g a n o k",
    f"сього{A}дні": "s' o h o d' n' i", f"ї{A}жа": "j i zh a", f"льо{A}ду": "l' o d u",
    f"коро{A}тший": "k o r o ch sh y j", f"з ха{A}ти": "s kh a t y", f"була{A} в воді{A}": "b u l a w v o d' i",
    f"сусі{A}дський": "s u s' i ts' k y j", f"ві{A}дстань": "v' i d s t a n'", f"спі{A}в": "s' p' i w",
    f"дуб{A}": "d u b", f"піджа{A}к": "p' i dzh a k",
}

FRAMES = (("п", "п"), ("т", "т"), ("с", "к"), ("м", "н"), ("к", "т"))
UNLIKE = (("с", "ш"), ("ц", "ч"), ("т", "к"), ("т", "п"), ("п", "к"), ("м", "н"), ("с", "х"), ("ф", "с"), ("л", "р"))

problems = []


def told(good, text):
    if not good:
        problems.append(text)
        print(f"[poltva] WRONG: {text}")


def check_spelling():
    for text, wanted in SPELLING.items():
        phrases, _ = letters.read(text.replace("н" + A, "н").replace("б" + A, "б"))
        got = " ".join(
            s.name + ("'" if s.soft else "") + (":" if s.long else "") for phrase in phrases for s in phrase.sounds
        )
        told(got == wanted, f"{letters.plain(text)} is read as {got}, not as {wanted}")
    print(f"[poltva] spelling: {len(SPELLING)} words")


def check_vowels():
    print("[poltva] F1/F2 of the stressed vowels, as those of a man (the voice divided by its tract)")
    print("[poltva] target      " + "  ".join(f"{n} {t[0]:4.0f}/{t[1]:4.0f}" for n, t in phones.VOWELS.items()))
    for name, speaker in speakers.SPEAKERS.items():
        values = {}
        total = right = 0
        for letter in "іиеаоу":
            for before, after in FRAMES:
                sound, plan = speak.say(f"{before}{letter}{A}{after}а.", speaker, 3)
                for vowel, stressed, f1, f2 in measure.vowels(sound, speak.RATE, plan, speaker.tract, speak.LEAD):
                    if stressed:
                        values.setdefault(vowel, []).append((f1, f2))
                        total += 1
                        right += measure.heard_as(f1, f2) == vowel
        middle = {vowel: np.median(pairs, axis=0) for vowel, pairs in values.items()}
        print(
            f"[poltva] {name:11s} " + "  ".join(f"{v} {middle[v][0]:4.0f}/{middle[v][1]:4.0f}" for v in phones.VOWELS)
            + f"  nearest to their own target: {right} of {total}"
        )
        for vowel, (f1, f2) in middle.items():
            aim1, aim2 = phones.VOWELS[vowel][:2]
            # Between two harmonics of a high voice F1 cannot be found more exactly.
            good1 = abs(f1 - aim1) < max(0.18 * aim1, 60.0, 0.45 * speaker.pitch / speaker.tract)
            good2 = abs(f2 - aim2) < 0.12 * aim2
            told(good1 and good2, f"{name}: vowel {vowel} is at {f1:.0f}/{f2:.0f}")


def _colour(letter, speaker):
    """What tells a consonant from others: the strength in bands of a third of an octave, in the
    consonant and in the start of the vowel after it."""
    sound, plan = speak.say(f"а{A}{letter}а.", speaker, 3)
    piece = plan.spoken[1]
    rate = speak.RATE
    first, last = int((piece.start + speak.LEAD) * rate), int((piece.end + speak.LEAD) * rate)
    bands = []
    for part in (sound[first:last], sound[last:last + int(0.03 * rate)]):
        f, power = measure.spectrum(part, rate)
        edges = 200.0 * 2.0 ** (np.arange(18) / 3.0)
        strength = [np.sum(power[(f >= low) & (f < high)]) for low, high in zip(edges, edges[1:])]
        bands.append(10.0 * np.log10(np.array(strength) + 1e-7))
    return np.concatenate(bands)


def check_consonants():
    print("[poltva] difference between consonants, mean over the bands in decibels")
    for name, speaker in speakers.SPEAKERS.items():
        colours = {letter: _colour(letter, speaker) for letter in {x for pair in UNLIKE for x in pair}}
        found = {pair: np.mean(np.abs(colours[pair[0]] - colours[pair[1]])) for pair in UNLIKE}
        print(f"[poltva] {name:11s} " + "  ".join(f"{a}-{b} {value:4.1f}" for (a, b), value in found.items()))
        for (a, b), value in found.items():
            told(value > 3.0, f"{name}: {a} and {b} differ by only {value:.1f} dB")


def check_recording(line):
    path = build_all.ROOT / line["audio"]
    sound, rate = ogg.read(path)
    name = line["id"]
    speaker = speakers.SPEAKERS[line["speaker"]]
    phrases, _ = letters.read(build_all.text_of(line))
    plan = melody.planned(phrases, speaker, np.random.default_rng(build_all.seed_of(line)))
    told(rate == speak.RATE, f"{name}: {rate} samples a second")
    peak = 20.0 * np.log10(np.max(np.abs(sound)))
    # The lower limit is wide: a line of one or two words may be even without being quiet, and how
    # loud it is comes next.
    told(-8.5 < peak < -2.4, f"{name}: the peak is {peak:.1f} dB")
    loud = speak.loudness(sound)
    told(abs(loud - speak.LOUDNESS) < 0.7, f"{name}: the loudness is {loud:.1f} dB")

    def strength(start, end):
        part = sound[int(start * rate):int(end * rate)]
        return 10.0 * np.log10(np.mean(part ** 2) + 1e-12)

    # The packing into Vorbis spreads the start of a sound some milliseconds back, at about -55 dB.
    quiet = [strength(0.0, speak.LEAD - 0.02), strength(len(sound) / rate - speak.TAIL + 0.005, len(sound) / rate)]
    for left, right in zip(plan.spoken, plan.spoken[1:]):
        if left.last:
            # A sound begins softly, up to 0.02 s before its place in the plan.
            quiet.append(strength(left.end + speak.LEAD + 0.06, right.start + speak.LEAD - 0.02))
    told(max(quiet) < -60.0, f"{name}: the silence has {max(quiet):.0f} dB")
    clicks = _clicks(sound, rate, plan)
    told(not clicks, f"{name}: clicks at {', '.join(f'{at:.2f}' for at in clicks)} s")
    pace = plan.pace()
    # In a line of one word its lengthened end decides alone.
    told(7.5 < pace < 15.0 or len(plan.spoken) < 6, f"{name}: {pace:.1f} sounds a second")
    heard = measure.vowels(sound, rate, plan, speaker.tract, speak.LEAD)
    stressed = [item for item in heard if item[1]]
    right = sum(measure.heard_as(f1, f2) == vowel for vowel, _, f1, f2 in stressed)
    print(
        f"[poltva] {name:21s} {len(sound) / rate:5.2f} s  {pace:4.1f} sounds/s  {loud:5.1f} dB  peak {peak:4.1f}  "
        f"silence {max(quiet):4.0f} dB  stressed vowels {right} of {len(stressed)}"
    )
    marks = [(p.start + speak.LEAD, p.sound.name + ("'" if p.sound.soft else "")) for p in plan.spoken]
    picture.spectrogram(PICTURES / f"{name}.png", sound, rate, marks)
    return line["speaker"], pace, right, len(stressed)


def _clicks(sound, rate, plan):
    """Times of sudden steps: strong high tones for a moment, where no noise belongs."""
    size = len(sound)
    spectrum = np.fft.rfft(sound)
    spectrum[np.fft.rfftfreq(size, 1.0 / rate) < 9000.0] = 0.0
    high = np.fft.irfft(spectrum, size)
    step = rate // 500
    power = np.sqrt(np.mean(high[: size // step * step].reshape(-1, step) ** 2, axis=1))
    noisy = np.zeros(len(power), dtype=bool)
    for piece in plan.spoken:
        if piece.sound.name in phones.VOICELESS | letters.VOICED_NOISY | {"r"}:
            noisy[max(int((piece.start + speak.LEAD - 0.012) * 500), 0):int((piece.end + speak.LEAD + 0.055) * 500)] = True
    return [place / 500 for place in np.flatnonzero((power > 0.006) & ~noisy)]


def main(names):
    lines = json.loads(build_all.LINES.read_text(encoding="utf-8"))
    PICTURES.mkdir(parents=True, exist_ok=True)
    if not names:
        check_spelling()
        check_vowels()
        check_consonants()
    paces, right, total = {}, 0, 0
    for line in lines:
        if (not names or line["id"] in names) and (build_all.ROOT / line["audio"]).exists():
            if names:
                for phrase in letters.written(letters.read(build_all.text_of(line))[0]).split("\n"):
                    print(f"[poltva] {phrase}")
            speaker, pace, good, count = check_recording(line)
            paces.setdefault(speaker, []).append(pace)
            right, total = right + good, total + count
    if paces:
        print("[poltva] pace, sounds a second: " + ", ".join(f"{who} {np.mean(p):.1f}" for who, p in paces.items()))
        print(f"[poltva] stressed vowels in the recordings that are nearest to their own target: {right} of {total}")
    print(f"[poltva] {len(problems)} problems; the pictures are in {PICTURES.relative_to(build_all.ROOT)}/")
    if problems:
        sys.exit(1)


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
