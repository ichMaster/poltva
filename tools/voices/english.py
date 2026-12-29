"""How the voices speak English, and how what was heard is compared with the text.

They have a Ukrainian accent, at the owner's wish of Dec 29, 2026. The voices were designed from Ukrainian
speech, but the model speaks English with them like somebody who was born to it, and a direction that asks for
an accent changes little (see README.md). So the words are not sent in English letters but in those of the
International Phonetic Alphabet, as a Ukrainian says them: sounds_en.txt holds the sounds of every word, and
ACCENT what becomes of those that Ukrainian does not have. Besides, every direction names the accent.
"""

import difflib
import functools
import importlib
import pathlib
import re
import sys
import unicodedata

FOLDER = pathlib.Path(__file__).resolve().parent
# In each row a word and its sounds, with a tab between them. The vowels stand there as a Ukrainian says them,
# none of them swallowed, and so does every r. The sounds of ACCENT stand there as in English.
WORDS = FOLDER / "sounds_en.txt"
# With fewer rows the accent is weaker. A change makes every recording out of date that holds one of the sounds.
ACCENT = (("ŋk", "nk"), ("ŋɡ", "nɡ"), ("ŋ", "nɡ"), ("w", "v"), ("æ", "ɛ"), ("ð", "z"), ("θ", "t"), ("h", "ɦ"))
NAMED = "strong Ukrainian accent"
# But the story before the game and the one after it have none, at the owner's wish of the same day. Their words
# are sent in English letters, and no direction says a word about an accent: in a trial with six lines
# "native English speaker" did not help, and "no accent" brought some of it back. Only the names keep their
# sounds, because nobody can read "Hnat" or "Mlyny" from English letters.
WITHOUT_ACCENT = ("myroslava_intro_", "myroslava_epilogue_", "myroslava_end_")
# Words that have other sounds in one line than in all others, such as "wind" for what one does with a clock:
# "id": {"wind": "waɪnd"}. In these lines the listener took a word for another one, "eat" for "it" or "hut" for
# "hat", because the accent makes them alike. Here such a word is said more as in English.
SOUNDS = {
    "guard_short_02": {"feet": "fiːt"},
    "hnat_canal_01": {"canal": "kaˈnal"},
    "myroslava_aside_bed_01": {"puddles": "ˈpʌdəlz"},
    "myroslava_aside_hnat_01": {"sleeps": "sliːps"},
    "myroslava_aside_idle_01": {"nothing": "ˈnʌsɪŋ"},
    "myroslava_aside_lost_01": {"been": "biːn"},
    "myroslava_aside_miss_01": {"wall": "wɔːl"},
    "myroslava_aside_weapon_01": {"shoot": "ʃuːt"},
    "myroslava_food_01": {"soup": "suːp"},
    "myroslava_ostap_02": {"eat": "iːt", "soup": "suːp"},
    "myroslava_ostap_03": {"the": "ðə"},
    "myroslava_secret_01": {"soup": "suːp"},
    "myroslava_story_01": {"tunnel": "ˈtanl"},
    "ostap_water_01": {"feelers": "ˈfiːlərz"},
    "resident_1_ladders_01": {"ladder": "ˈlaːdɛr"},
    "resident_4_wheel_01": {"wheel’s": "wiːlz"},
    "teofila_alone_01": {"here": "hiːr"},
    "yurchyk_sold_02": {"feet": "fiːt"},
    "yurchyk_tunnels_02": {"nothing": "ˈnʌsɪŋ"},
}
TURNS_FILES = ("turns_en_talks", "turns_en_others")
# In the whispers, for which the game leaves hardly more time than in Ukrainian, and after a take that was too long.
HURRIED = "speaking fast"
# Letters a second, see PACE in hearing.py. In the trial with 12 lines English had 1.2 times as many as Ukrainian.
# tests/test_lines.gd allows 18 at most.
PACES = ((7.8, 17.5), (4.0, 17.5))
CALM_PACE = 10.2
ROLLED = 5.0  # decibels, see hearing.rolled. Most takes without an accent lie below it, those with one above
SURELY_ROLLED = 8.0  # of twelve takes without an accent one lay above it
FEWEST_R = 2  # one alone says little

# A word of a line, also "I’m" and "masons’".
WORD = r"[^\W_]+(?:’[^\W_]+)*’?"
HISS, VOICELESS = ("s", "z", "ʃ", "ʒ"), ("p", "t", "k", "f", "θ")

# How the listener may write the names and the cries, in small letters and without spaces: it does not know them,
# and spells them by their sound. Such a word counts only where the line has the name.
SPELLED = {
    "myroslava": r"m[iyeaou]*r+[aeiou]+s+l+[aeo]+[vw]+[aeu]h?",
    "teofila": r"(th?|d)[aeiouy]*h?[aeiouy]*(ph|f|v)+[aeiouy]+l+i?[aeou]+h?",
    "hnat": r"(h|g|k)?[aeu]?n+[aou]+t+",
    "tseholka": r"(ts|tz|c|s|z|ch|t)h?[aeiy]+(h|g|k|ch)?[aeou]+l+[kg]+[aeou]+h?",
    "yurchyk": r"[yj][aeiou]+r*(ch|tch|cz)[iey]+(ck?|k|g)",
    "ostap": r"[aou]+h?s+t+[aou]+[pb]+",
    "sych": r"(s|c|z)[iye]+(tch|ch|cz|tsch|tsh|sh)",
    "petro": r"p+[eiy]+[aeiou]*[td]+r+[oaue]+h?",
    "poltva": r"p[aou]+l+t+[ao]?[vwuf]+[aeou]+h?",
    "lviv": r"[ae]*l+[aeiou]*[vwuf]+[iye]+[vfw]+",
    "stari": r"s+t+[ae]+r+[iye]+",
    "mlyny": r"[ae]*m+[aeiou]*l+[iyea]+n+[iyea]+",
    "shluza": r"(sh|sch|s)+l+[ou]+[sz]+[aeou]+h?",
    "shlu": r"(sh|sch|s)+l+[oue]+[hw]*",
    "yoi": r"[yj]o+[iy]+|[yj]oi+|o+[iy]+",
    "oy": r"o+[iy]+",
    "heh": r"h?[eau]+h+|hey|ha",
    "hey": r"h?ey+|he+h*",
    "eh": r"[ae]+[hy]*",
    "ha": r"h[aeu]+h*",
    "huh": r"h[aeu]+h*",
    "ah": r"[au]+h*",
    "uh": r"[aue]+[hr]*m?",
    "aha": r"[au]+h+[aeu]+h*",
    "oh": r"o+h*",
    "ooh": r"[ou]+h*",
    "ow": r"o+w+|a+[uo]w*|ouch",
    "hm": r"h*[ue]*m+",
    "shh": r"s+h+",
    "bah": r"[bp]+[ae]+h*",
    "tfu": r"p*[tp]*[hf]+[uoe]+[uoeyw]*h?|p+f+t*",
    "poof": r"p+[ou]+f+",
    "whoosh": r"w*h*[ou]+s+h+",
    "whoa": r"w+h*o+[ah]*",
    "nah": r"n+[ae]+h*",
    "yeah": r"y+[aeu]+h*",
    "oops": r"[ou]+p+s+",
}
NAMES = ("myroslava teofila hnat tseholka yurchyk ostap sych petro poltva lviv stari mlyny").split()
# A groan or a sigh that the listener writes as if it were a word.
GROANS = ("ugh", "argh", "pfft", "phew", "hmph")
# The spelling of the listener is American, and a drawn-out "I…" it takes for an "Aye".
BRITISH = {"aye": "i", "color": "colour", "neighbor": "neighbour", "meter": "metre", "draft": "draught", "gray": "grey"}
LONG = {"s": ("is", "has", "us"), "re": ("are",), "ll": ("will",), "ve": ("have",), "m": ("am",), "d": ("would", "had")}
IRREGULAR = {"can’t": (("cannot",), ("can", "not")), "won’t": (("will", "not"),), "shan’t": (("shall", "not"),)}
ONES = ("zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen "
        "seventeen eighteen nineteen").split()
TENS = "twenty thirty forty fifty sixty seventy eighty ninety".split()


def read_words():
    rows = (row.split("\t") for row in WORDS.read_text(encoding="utf-8").splitlines() if row)
    return {word: sounds for word, sounds in rows}


KNOWN = read_words()


def _small(word):
    return word.lower().replace("'", "’").rstrip("’")


def sounds_of(word):
    """The sounds of a word in small letters, before the accent, or an empty text if nobody has written them down.
    The ending of "lamps", "Ostap’s" and "cages" follows from the sound before it."""
    if word in KNOWN:
        return KNOWN[word]
    stem = word.removesuffix("s").removesuffix("’")
    if stem == word or stem not in KNOWN:
        return ""
    sounds = KNOWN[stem]
    return sounds + ("ɪz" if sounds.endswith(HISS) else "s" if sounds.endswith(VOICELESS) else "z")


def _unmarked(text):
    """Without the signs for the stress, as in "Ostáp": sounds_en.txt says where it lies."""
    return text.replace("\u0301", "")


def has_accent(line):
    return not line["id"].startswith(WITHOUT_ACCENT)


def is_name(word):
    """Of a person, a place or the river."""
    return word.removesuffix("’s") in NAMES


def unknown_words(line):
    """The words of a line that are sent in their sounds and have none. A number in digits is one too."""
    own, words = SOUNDS.get(line["id"], {}), map(_small, re.findall(WORD, _unmarked(line["spoken"])))
    return [word for word in words if (has_accent(line) or is_name(word)) and not (own.get(word) or sounds_of(word))]


def script(directed, line, hurried=False):
    """What the voice gets, from the text with its directions in square brackets: the accent stands first in
    every direction, if the line has one. A starred word is sent in capitals."""
    named = [NAMED] * has_accent(line) + [HURRIED] * (hurried or line["kind"] == "whisper")
    directed = directed.replace("[", "".join(["["] + [f"{how}, " for how in named]))
    own = SOUNDS.get(line["id"], {})

    def said(found):
        star, word = found.groups()
        if not word:
            return found.group()
        if has_accent(line) or is_name(_small(word)):
            sounds = own.get(_small(word)) or sounds_of(_small(word))
            for english, ukrainian in ACCENT:
                sounds = sounds.replace(english, ukrainian)
        else:
            sounds = word
        return sounds.upper() if star else sounds

    return re.sub(rf"\[[^\]]*\]|(\*?)({WORD})", said, _unmarked(directed))


@functools.cache
def turns():
    """Where the feeling changes in the English lines, from both files."""
    found = {}
    for name in TURNS_FILES:
        try:
            more = importlib.import_module(name).TURNS
        except ModuleNotFoundError:
            sys.exit(f"tools/voices/{name}.py is missing. It holds where the feeling changes in the English lines")
        for line in found.keys() & more.keys():
            sys.exit(f"{line}: both files with English turns have it")
        found |= more
    return found


def wrong_accent(line, rolled, count):
    """What there is to say about the r of a take, of which there are that many."""
    if count < FEWEST_R:
        return []
    if has_accent(line):
        return [f"hardly rolls its r, {rolled:.1f} dB"] if rolled < ROLLED else []
    return [f"rolls its r, {rolled:.1f} dB"] if rolled >= SURELY_ROLLED else []


def agreement(text, transcript):
    """1 if the recording says the text, less for each letter that differs. Words are the same if they sound the
    same. The listener may write "it is" for "it’s" and the other way round, and the names as SPELLED allows."""
    wanted, said = _words(text), _words(re.sub(r"\([^)]*\)|\[[^\]]*\]", " ", transcript))
    # The least that differs between the first words of both, in letters.
    least = {(0, 0): 0.0}

    def reach(at, cost):
        if cost < least.get(at, float("inf")):
            least[at] = cost

    for i in range(len(wanted) + 1):
        for j in range(len(said) + 1):
            if (i, j) not in least:
                continue
            cost = least[i, j]
            if i < len(wanted):
                reach((i + 1, j), cost + len(wanted[i]))
                for form in _forms(wanted[i]):
                    for end in _ends(form, said, j):
                        reach((i + 1, end), cost)
            if j < len(said):
                reach((i, j + 1), cost + (0 if said[j] in GROANS else len(said[j])))
                for count in _spoken_at_once(wanted, i, said[j]):
                    reach((i + count, j + 1), cost)
            if i < len(wanted) and j < len(said):
                same = difflib.SequenceMatcher(None, wanted[i], said[j], autojunk=False).ratio()
                # Two words that are written alike and are not the same differ in something.
                reach((i + 1, j + 1), cost + max(1.0, (1.0 - same) * (len(wanted[i]) + len(said[j]))))
    letters = sum(map(len, wanted)) + sum(map(len, said))
    return 1.0 - least[len(wanted), len(said)] / letters if letters else 0.0


def _words(text):
    """In small letters and without marks on them, which the listener gives to names. A drawn-out "Nooo" is a "No"."""
    text = "".join(letter for letter in unicodedata.normalize("NFD", text) if not unicodedata.combining(letter))
    text = re.sub(r"([^\W\d_])\1{2,}", r"\1", text.lower().replace("'", "’"))
    return [word.rstrip("’") for word in re.findall(WORD, text)]


def _sound(word):
    """By what words are compared: the sounds, or the letters of a word that no line has."""
    stem = word.removesuffix("s")
    word = BRITISH.get(word) or (BRITISH[stem] + "s" if stem in BRITISH else word)
    return sounds_of(word) or f"?{word}"


def _forms(word):
    """The word, and what it is short for."""
    yield (word,)
    yield from IRREGULAR.get(word, ())
    stem, _, ending = word.rpartition("’")
    if word.endswith("n’t") and word not in IRREGULAR:
        yield (word[:-3], "not")
    for long in LONG.get(ending, ()) if stem else ():
        yield (stem, long)


def _ends(form, said, at):
    """Behind which words of what was said these words are over, if they stand there."""
    if not form:
        yield at
        return
    word, rest = form[0], form[1:]
    name = word.removesuffix("’s")
    pattern = SPELLED.get(name) if name in SPELLED else None
    for count in (1, 2, 3):
        run = said[at:at + count]
        if len(run) < count:
            return
        together = "".join(run).replace("’", "")
        if pattern:
            fits = re.fullmatch(f"(?:{pattern}){'(?:e|i)?[sz]' if name != word else ''}", together)
        else:
            fits = _sound(word) == (_sound(run[0]) if count == 1 else _sound(together))
        if fits:
            yield from _ends(rest, said, at + count)


def _spoken_at_once(wanted, at, said):
    """How many of the words of the line the listener has written as this one: "it is" as "it’s", "water mark" as
    "watermark", and "sixty-three" as "63"."""
    for count in (2, 3, 4):
        run = tuple(wanted[at:at + count])
        if len(run) == count:
            if run in _forms(said) or "".join(run) == said or run in _readings(said):
                yield count


def _readings(digits):
    """How a number is read, also as a year."""
    if not digits.isdecimal() or len(digits) > 4:
        return []
    number = int(digits)
    readings = [tuple(_in_words(number))]
    if len(digits) == 4 and number % 100 > 9:
        readings.append(tuple(_in_words(number // 100) + _in_words(number % 100)))
    return readings


def _in_words(number):
    if number >= 1000:
        return _in_words(number // 1000) + ["thousand"] + (_in_words(number % 1000) if number % 1000 else [])
    if number >= 100:
        return _in_words(number // 100) + ["hundred"] + (_in_words(number % 100) if number % 100 else [])
    if number >= 20:
        return [TENS[number // 10 - 2]] + ([ONES[number % 10]] if number % 10 else [])
    return [ONES[number]]
