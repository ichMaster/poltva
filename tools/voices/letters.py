"""Ukrainian spelling to sounds.

read(text) gives a list of phrases. A phrase is what is said without a pause; it holds words,
and a word holds sounds. The stress is the sign U+0301 after the vowel. Where it is missing the
stress is guessed, and the word is reported.

Names of the sounds:
    vowels      a e y i o u          (а е и і о у)
    stops       p b t d k g          (g is ґ)
    fricatives  f s z sh zh kh h     (h is г)
    affricates  ts dz ch dzh
    others      m n l r j v w        (v and w are both в: before a vowel, and elsewhere)
"""

import dataclasses
import re
import unicodedata

STRESS = "\u0301"
VOWEL_LETTERS = {"а": "a", "е": "e", "и": "y", "і": "i", "о": "o", "у": "u"}
# A vowel letter that softens the consonant before it, or begins with [j].
SOFT_LETTERS = {"я": "a", "ю": "u", "є": "e", "ї": "i"}
CONSONANT_LETTERS = {
    "б": "b", "в": "v", "г": "h", "ґ": "g", "д": "d", "ж": "zh", "з": "z", "й": "j", "к": "k",
    "л": "l", "м": "m", "н": "n", "п": "p", "р": "r", "с": "s", "т": "t", "ф": "f", "х": "kh",
    "ц": "ts", "ч": "ch", "ш": "sh",
}
ALPHABET = set(VOWEL_LETTERS) | set(SOFT_LETTERS) | set(CONSONANT_LETTERS) | set("щь")
APOSTROPHES = "'\u2019\u02bc\u2018`"

VOWELS = set(VOWEL_LETTERS.values())
VOICED_PAIR = {
    "p": "b", "t": "d", "k": "g", "s": "z", "sh": "zh", "ts": "dz", "ch": "dzh", "kh": "h", "f": "v",
}
VOICELESS = set(VOICED_PAIR)
VOICED_NOISY = {"b", "d", "g", "z", "zh", "dz", "dzh", "h"}
DENTAL = {"t", "d", "s", "z", "ts", "dz", "n", "l"}

# свято, сміх, спів, цвіт: these become soft before a soft sound of the lips too.
SOFTENING_LIPS = {"s": "vmp", "z": "vmb", "ts": "v", "dz": "v", "t": "v", "d": "v"}

# Words without a stress of their own. They are said together with the word after them...
LEAN_FORWARD = set(
    "в у з із зі зо і й та а до на за по від од під над о об при про без для через між перед не ні "
    "що як бо чи хай щоб".split()
)
# ...or with the word before them.
LEAN_BACK = set("б би ж же ся".split())
QUESTION_WORDS = set(
    "хто що чого чому де куди звідки коли як який яка яке які яку якого скільки чий чия чиє чиї кого "
    "кому ким чим навіщо".split()
)
# For words without a sign of stress.
COMMON = {
    word.replace(STRESS, ""): word.index(STRESS) - 1
    for word in (
        "вода́ стіна́ вона́ воно́ вони́ його́ її́ йому́ мене́ тебе́ себе́ мені́ тобі́ собі́ цього́ того́ цьому́ тому́ чому́ "
        "ніхто́ нічого́ моя́ моє́ мої́ твоя́ твоє́ твої́ своя́ своє́ свої́ яка́ яке́ які́ одна́ одне́ одні́ сама́ само́ самі́ "
        "була́ було́ були́ жива́ живе́ іде́ несе́ росте́ лише́ щодня́ вночі́ уночі́ нагорі́ внизу́ сюди́ туди́ куди́ коли́ "
        "сього́дні за́раз за́вжди мо́жна тре́ба"
    ).split()
}
LAST_SYLLABLE = ("ий", "ій", "ай", "уй", "их", "ів", "ав", "яв", "ив", "ець", "як", "ар", "ач", "ла", "ло", "ли")
# Verbs that a question is about: "Ти чуєш дзвін?", "Бачив кладку?"
VERB_ENDINGS = ("єш", "еш", "иш", "їш", "ете", "єте", "ите", "їте")
PAST_ENDINGS = ("в", "ла", "ли")
# г is said [х] in these few roots.
VOICELESS_H = re.compile("(ле|во|ні|кі|дьо)г(?=[кт])")
# дз and дж are two sounds where a prefix ends in д. Words that only look so are listed.
PREFIX_BEFORE_Z = re.compile("^(від|під|над|перед)(?=[зж])")
ONE_SOUND_AFTER_ALL = ("піджак", "підзен")

ENDS = {".": "statement", "!": "exclamation", "?": "question", "…": "trailing"}
GOES_ON = {",": "comma", ";": "semicolon", ":": "colon", "—": "dash"}


@dataclasses.dataclass
class Sound:
    name: str
    soft: bool = False
    long: bool = False
    stressed: bool = False  # only vowels
    group: int = 0  # words that are said as one have the same number
    word: int = 0
    toward: str = ""  # an unstressed vowel comes close to this one


@dataclasses.dataclass
class Word:
    text: str  # without stress signs
    sounds: list
    accented: bool  # has a stressed vowel that carries the melody
    asked: bool = False  # the melody has its peak here


@dataclasses.dataclass
class Phrase:
    words: list
    end: str  # one of the values of ENDS and GOES_ON
    asks_with_word: bool = False  # "Хто йде?" has another melody than "Ти йдеш?"

    @property
    def sounds(self):
        return [sound for word in self.words for sound in word.sounds]


class Unreadable(ValueError):
    pass


def plain(text):
    """The text without signs of stress. й and ї keep their marks."""
    return unicodedata.normalize("NFC", text).replace(STRESS, "")


def letters_of(text):
    """Only the letters, to compare a spoken text with its subtitle."""
    return re.sub("[^а-щьюяєіїґ]", "", plain(text).lower())


def read(text):
    """The phrases of a text, and the words whose stress was guessed."""
    text = unicodedata.normalize("NFC", text)
    for sign in APOSTROPHES:
        text = text.replace(sign, "'")
    text = text.replace("...", "…").replace("–", "—").replace("?!", "?").replace("!?", "?")
    # A hyphen joins two words that each have a stress: "як-небудь".
    text = re.sub(r"(?<=\w)-(?=\w)", " ", text).replace(" - ", " — ")
    phrases, guessed = [], []
    for part, marks in re.findall(r"([^.!?…,;:—]*)([.!?…,;:—]*)", text):
        words = re.findall(rf"\*?[\w'{STRESS}]+", part)
        if not words:
            if marks and phrases and marks[0] in ENDS:
                phrases[-1].end = ENDS[marks[0]]
            continue
        phrases.append(Phrase(_words(words, guessed), _end(marks)))
    if not phrases:
        raise Unreadable("there are no words in it")
    _choose_asked(phrases)
    return phrases, guessed


def _end(marks):
    for sign in marks:
        if sign in ENDS:
            return ENDS[sign]
    # "—" after a comma is the longer pause.
    for sign in "—:;,":
        if sign in marks:
            return GOES_ON[sign]
    return "statement"


def _words(spellings, guessed):
    words = []
    group = 0
    for number, spelling in enumerate(spellings):
        asked = spelling.startswith("*")
        spelling = spelling.lstrip("*").lower()
        text = plain(spelling).strip("'")
        unknown = set(text) - ALPHABET - {"'"}
        if unknown:
            raise Unreadable(f'"{text}" has signs that cannot be read aloud: {" ".join(sorted(unknown))}')
        vowels = [i for i, letter in enumerate(text) if letter in VOWEL_LETTERS or letter in SOFT_LETTERS]
        marked = _marked(spelling)
        leans_forward = marked is None and text in LEAN_FORWARD and number + 1 < len(spellings)
        leans_back = marked is None and text in LEAN_BACK and number > 0
        accented = bool(vowels) and not leans_forward and not leans_back
        stressed = marked
        if accented and stressed is None:
            stressed = vowels[0] if len(vowels) == 1 else _guess(text, vowels)
            if len(vowels) > 1:
                guessed.append(text)
        if number and not leans_back and not words[-1][3]:
            group += 1
        sounds = _raw(text, stressed)
        for sound in sounds:
            sound.group, sound.word = group, number
        words.append((text, sounds, accented, leans_forward, asked))
    sounds = _joined([sound for word in words for sound in word[1]], [word[0] for word in words])
    return [
        Word(text, [sound for sound in sounds if sound.word == number], accented, asked)
        for number, (text, _, accented, _, asked) in enumerate(words)
    ]


def _marked(spelling):
    """The place of the stressed vowel in the spelling without signs, or None."""
    place = spelling.find(STRESS)
    return place - 1 if place > 0 else None


def _guess(text, vowels):
    """The stress of a word nobody has marked. Ukrainian has no rule for it: these are the
    commonest words and endings, and the last syllable but one for the rest."""
    if text in COMMON:
        return COMMON[text]
    if text.startswith("ви") and len(vowels) > 2:
        return vowels[0]
    body = text[:-2] if text.endswith(("ся", "сь")) else text
    inside = [i for i in vowels if i < len(body)] or vowels
    if len(inside) == 1 or len(inside) == 2 and body.endswith(LAST_SYLLABLE):
        return inside[-1]
    return inside[-2]


def _raw(text, stressed):
    """Letter by letter, with softness but without any influence between neighbours."""
    text = VOICELESS_H.sub(r"\1х", text)
    parted = None
    if not text.startswith(ONE_SOUND_AFTER_ALL):
        prefix = PREFIX_BEFORE_Z.match(text)
        parted = prefix.end() if prefix else None
    sounds = []
    i = 0
    while i < len(text):
        letter = text[i]
        after_consonant = i > 0 and (text[i - 1] in CONSONANT_LETTERS or text[i - 1] == "щ") and text[i - 1] != "й"
        if letter == "д" and text[i + 1:i + 2] in ("з", "ж") and i + 1 != parted:
            sounds.append(Sound("dz" if text[i + 1] == "з" else "dzh"))
            i += 2
            continue
        if letter == "щ":
            sounds += [Sound("sh"), Sound("ch")]
        elif letter in CONSONANT_LETTERS:
            sounds.append(Sound(CONSONANT_LETTERS[letter]))
        elif letter == "ь":
            if sounds:
                sounds[-1].soft = True
        elif letter in VOWEL_LETTERS:
            if letter == "і" and after_consonant:
                sounds[-1].soft = True
            sounds.append(Sound(VOWEL_LETTERS[letter], stressed=i == stressed))
        elif letter in SOFT_LETTERS:
            if after_consonant and letter != "ї":
                sounds[-1].soft = True
            else:
                sounds.append(Sound("j"))
            sounds.append(Sound(SOFT_LETTERS[letter], stressed=i == stressed))
        i += 1
    return sounds


def _joined(sounds, texts):
    """What neighbours do to each other inside a group."""
    sounds = _simplified(sounds)
    _voiced(sounds, texts)
    _softened(sounds)
    _v(sounds)
    sounds = _lengthened(sounds)
    _reduced(sounds)
    return sounds


def _matches(sounds, i, names):
    part = sounds[i:i + len(names)]
    return len(part) == len(names) and all(
        s.name in name.split("|") and s.group == part[0].group for s, name in zip(part, names)
    )


# What is said instead of a run of consonants: "=" keeps the sound, "-" drops it, a name replaces
# it. The first rule that fits is taken.
RUNS = (
    (("n", "t", "s", "t"), ("=", "-", "=", "=")),  # студентство
    (("n", "t", "s", "k"), ("=", "-", "=", "=")),  # студентський
    (("s", "t", "s", "k"), ("-", "-", "ts", "=")),  # туристський
    (("s", "t", "s"), ("=", "-", "=")),  # шістсот
    (("s", "t", "d"), ("z", "-", "=")),  # шістдесят
    (("s", "t", "n"), ("=", "-", "=")),  # шістнадцять
    (("z", "d", "n"), ("=", "-", "=")),
    (("zh", "d", "n"), ("=", "-", "=")),
    (("t|d", "s", "t|k"), ("-", "ts", "=")),  # багатство, людський
    (("t", "ts"), ("ts", "=")),
    (("d", "ts"), ("ts", "=")),  # двадцять
    (("t", "ch"), ("ch", "=")),
    (("t", "sh"), ("ch", "=")),  # коротший
    (("s", "sh"), ("sh", "=")),
    (("z", "sh"), ("sh", "=")),
    (("z", "zh"), ("zh", "=")),
    (("s", "ch"), ("sh", "=")),
    (("z", "ch"), ("zh", "=")),
    (("z", "dzh"), ("zh", "=")),
)
# The same before a soft sound: смієшся, книжці, дочці.
SOFT_RUNS = {
    ("sh", "s"): "s", ("zh", "s"): "z", ("ch", "s"): "ts",
    ("sh", "ts"): "s", ("zh", "ts"): "z", ("ch", "ts"): "ts",
}


def _simplified(sounds):
    out = []
    i = 0
    while i < len(sounds):
        # -ться and -тся at the end of a verb are one long soft sound.
        if (
            _matches(sounds, i, ("t", "s", "a")) and sounds[i + 1].soft
            and (i + 3 == len(sounds) or sounds[i + 3].word != sounds[i].word)
        ):
            first = dataclasses.replace(sounds[i], name="ts", soft=True)
            out += [first, dataclasses.replace(first)]
            i += 2
            continue
        # "відстань", "підскочити": the prefix keeps its д. "сусідський" has no prefix.
        prefix = (
            i >= 2 and _matches(sounds, i - 2, ("v|p", "i", "d", "s"))
            and (i == 2 or sounds[i - 3].word != sounds[i].word)
        )
        rule = None if prefix else next((rule for rule in RUNS if _matches(sounds, i, rule[0])), None)
        if rule:
            for sound, change in zip(sounds[i:], rule[1]):
                if change != "-":
                    out.append(sound if change == "=" else dataclasses.replace(sound, name=change))
            # The last sound may begin the next run.
            sounds[i + len(rule[1]) - 1] = out.pop()
            i += len(rule[1]) - 1
            continue
        out.append(sounds[i])
        i += 1
    for left, right in zip(out, out[1:]):
        if right.soft and left.group == right.group and (left.name, right.name) in SOFT_RUNS:
            left.name, left.soft = SOFT_RUNS[left.name, right.name], True
    return out


def _voiced(sounds, texts):
    for i in range(len(sounds) - 2, -1, -1):
        left, right = sounds[i], sounds[i + 1]
        if left.group != right.group:
            continue
        if right.name in VOICED_NOISY and left.name in VOICED_PAIR:
            left.name = VOICED_PAIR[left.name]
        # Only з alone loses its voice: "з хати", "зсунути". Other voiced sounds keep it.
        starts = i == 0 or sounds[i - 1].word != left.word
        if left.name == "z" and right.name in VOICELESS and starts and texts[left.word].startswith("з"):
            left.name = "s"


def _softened(sounds):
    for i in range(len(sounds) - 2, -1, -1):
        left, right = sounds[i], sounds[i + 1]
        if left.group != right.group or not right.soft or left.name not in DENTAL:
            continue
        if right.name in DENTAL and not (left.name == "l" and right.name != "l"):
            left.soft = True
        elif left.word == right.word and right.name in SOFTENING_LIPS.get(left.name, ()):
            left.soft = True


def _v(sounds):
    for i, sound in enumerate(sounds):
        if sound.name == "v":
            before_vowel = i + 1 < len(sounds) and sounds[i + 1].name in VOWELS
            if not before_vowel or sounds[i + 1].word != sound.word and sounds[i + 1].group != sound.group:
                sound.name, sound.soft = "w", False


def _lengthened(sounds):
    out = []
    for sound in sounds:
        last = out[-1] if out else None
        if last and last.name == sound.name and last.group == sound.group and sound.name not in VOWELS:
            last.long = True
            last.soft = last.soft or sound.soft
            last.word = sound.word
        else:
            out.append(sound)
    return out


def _reduced(sounds):
    vowels = [sound for sound in sounds if sound.name in VOWELS]
    for i, sound in enumerate(vowels):
        if sound.stressed:
            continue
        following = vowels[i + 1] if i + 1 < len(vowels) and vowels[i + 1].word == sound.word else None
        if sound.name == "e":
            sound.toward = "y"
        elif sound.name == "y":
            sound.toward = "e"
        elif sound.name == "o" and following and following.stressed and following.name == "u":
            sound.toward = "u"  # зозуля


def _choose_asked(phrases):
    """Finds in every phrase the word that carries its main movement, if no star marks it. In a
    question it is the word that asks, or the verb, or else the last one."""
    new_sentence = True
    for phrase in phrases:
        voiced = [word for word in phrase.words if any(sound.name in VOWELS for sound in word.sounds)]
        chosen = next((word for word in phrase.words if word.asked), None)
        if phrase.end == "question":
            # After a comma "що" and "хто" mostly join two clauses and ask nothing.
            opening = [word for word in phrase.words[:2] if new_sentence and word.text in QUESTION_WORDS]
            if chosen is None and opening:
                chosen = opening[0]
            phrase.asks_with_word = chosen is not None and chosen.text in QUESTION_WORDS
            if chosen is None:
                chosen = next((word for word in voiced if word.accented and word.text.endswith(VERB_ENDINGS)), None)
            if chosen is None and voiced and voiced[0].text.endswith(PAST_ENDINGS):
                chosen = voiced[0]
        if chosen is None:
            chosen = next((word for word in reversed(voiced) if word.accented), voiced[-1] if voiced else None)
        if chosen is not None:
            chosen.asked = True
            if not chosen.accented:
                chosen.accented = True
                next(sound for sound in reversed(chosen.sounds) if sound.name in VOWELS).stressed = True
        new_sentence = phrase.end in ENDS.values()


def written(phrases):
    """The sounds as a line of text, to look at."""
    out = []
    for phrase in phrases:
        words = []
        for word in phrase.words:
            text = "".join(
                ("\u02c8" if s.stressed else "") + s.name + ("'" if s.soft else "") + (":" if s.long else "")
                + ("~" + s.toward if s.toward else "") + " "
                for s in word.sounds
            )
            words.append(("*" if word.asked else "") + text.strip())
        out.append(" | ".join(words) + f"  <{phrase.end}>")
    return "\n".join(out)
