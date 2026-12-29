"""Tests of what the English recordings need, run by tests/test_voice_tools.gd:
    blender --background --factory-startup --python-exit-code 1 --python tools/voices/test_english.py
They ask nobody, cost nothing and write no file."""

import contextlib
import csv
import io
import math
import pathlib
import sys
import tempfile
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
sys.dont_write_bytecode = True
import numpy as np  # noqa: E402

import cast  # noqa: E402
import eleven  # noqa: E402
import english  # noqa: E402
import hearing  # noqa: E402
import record  # noqa: E402

TEXT = "The river runs under the road."

# What the listener wrote or may write for a line that was said rightly.
SAME = (
    ("Stop! Tell me the colour!", "stop, tell me the color."),
    ("Eight metres.", "Eight meters"),
    ("It’s Sych’s map.", "It is Sitch's map."),
    ("Yurchyk’s are for nothing.", "Your chicks are for nothing."),
    ("Teofila’s taken it again!", "The Filah's taken it again."),
    ("Hnat Tseholka, head of the Masons.", "Nat Seholka, head of the masons."),
    ("Shlu… Shluza.", "Shloo. Schluza."),
    ("From Stari Mlyny.", "From Staré Mlyny."),
    ("Mlyny…? Isn’t that where?", "Mline? Isn't that where?"),
    ("Bah! What a job.", "Pah. What a job."),
    ("It’s been dark for sixty-three years.", "It has been dark for 63 years."),
    ("In twenty twenty-eight, a war began.", "In 2028, a war began."),
    ("What’s the water mark?", "What is the watermark?"),
    ("You can’t. I won’t.", "You cannot. I will not."),
    ("I’d have gone.", "I would have gone."),
    ("Four fish!", "For fish."),
    ("Bell’s up on the right.", "Belle's up on the right."),
    ("Nooo! Don’t!", "No! Do not."),
    ("Petro would get lost.", "Pfft, Petro [laughs] would get lost."),
)
# One word is another.
DIFFERENT = (
    ("It is dark.", "It was dark."), ("It is Sych.", "It has Sych."), ("The man.", "The men."),
    ("The bell.", "The ball."), ("Three matches.", "Tree matches."), ("Four fish.", "Five fish."),
    ("Sixty-three years.", "62 years."), ("I can’t go.", "I can go."), ("He will come.", "He would come."),
    ("Go to Lviv.", "Go to love."), ("Hnat knows.", "He knows."), ("Ostap.", "Stop."), ("A map.", "Map."),
    ("Go home.", "Go home now."), ("Petro went.", "Peter went."),
)


def nobody(*_):
    raise AssertionError("a test asks ElevenLabs")


eleven._ask = nobody


def line_of(name, text, language=record.ENGLISH, kind="talk"):
    speaker = name.split("_")[0]
    return {"id": name, "speaker": speaker, "kind": kind, "text": text, "spoken": text, "language": language}


def voice(seconds, dips=()):
    """A humming voice between two silences, in which the mouth is closed for 0.02 s at each of the dips. The longer
    it is, the livelier."""
    at = np.arange(int(seconds * hearing.RATE)) / hearing.RATE
    phase = 2.0 * math.pi * np.cumsum(260.0 + 15.0 * seconds * np.sin(5.0 * at)) / hearing.RATE
    low, high = (sum(np.sin(count * phase) / count for count in part) for part in (range(1, 2), range(2, 20)))
    for dip in dips:
        high = high * (1.0 - 0.97 * np.exp(-(((at - dip) / 0.012) ** 4)))
    still = np.zeros(int(0.2 * hearing.RATE))
    return np.concatenate((still, 0.1 * (low + high), still))


class Service:
    """Answers instead of ElevenLabs: with a take of each of these lengths in turn, the last one for good."""

    def __init__(self, *seconds, dips=(), text=TEXT):
        self.seconds, self.dips, self.text, self.asked = list(seconds), dips, text, []

    def speak(self, voice_id, text, seed, before, settings, language):
        self.asked.append((text, language))
        return voice(self.seconds.pop(0) if len(self.seconds) > 1 else self.seconds[0], self.dips), 10

    def heard(self, _sound):
        return self.text

    def heard_english(self, _sound):
        # Each r where a dip is, or would be. The silence before the speech has been cut to LEAD.
        places = self.dips or (0.5, 1.0)
        return self.text, [("r", place + hearing.LEAD - 0.02, place + hearing.LEAD + 0.02) for place in places]

    def record(self, line, most=math.inf):
        usual = eleven.speak, eleven.heard, eleven.heard_english
        eleven.speak, eleven.heard, eleven.heard_english = self.speak, self.heard, self.heard_english
        try:
            return record.recorded(line, "", 0, most)
        finally:
            eleven.speak, eleven.heard, eleven.heard_english = usual


class Comparing(unittest.TestCase):
    def test_other_spellings_of_the_same_words(self):
        for text, transcript in SAME:
            with self.subTest(text):
                self.assertEqual(english.agreement(text, transcript), 1.0)

    def test_the_tables_hold_what_the_comparison_finds_now(self):
        # Else a change of the comparison would leave old numbers in the table, which tests/test_lines.gd trusts.
        for name, compare in (("recordings_check.tsv", hearing), ("recordings_check_en.tsv", english)):
            with open(pathlib.Path(__file__).with_name(name), encoding="utf-8", newline="") as table:
                rows = list(csv.DictReader(table, delimiter="\t", quoting=csv.QUOTE_NONE))
            self.assertGreater(len(rows), 100, name)
            for row in rows:
                with self.subTest(row["id"], table=name):
                    self.assertEqual(row["agreement"], f"{compare.agreement(row['text'], row['transcript']):.2f}")

    def test_a_wrong_word_is_found(self):
        for text, transcript in DIFFERENT:
            with self.subTest(text):
                self.assertLess(english.agreement(text, transcript), 1.0)


class Writing(unittest.TestCase):
    def setUp(self):
        self.turns = english.turns

    def tearDown(self):
        english.turns = self.turns

    def test_every_word_of_the_lines_has_sounds(self):
        for name, line in record.read_lines(record.ENGLISH).items():
            with self.subTest(name):
                self.assertEqual(english.unknown_words(line), [], f"write them into {english.WORDS.name}")

    def test_the_sounds_that_ukrainian_does_not_have_are_replaced(self):
        for word in english.KNOWN:
            said = english.script(word, line_of("yurchyk_test_01", word))
            self.assertFalse(set(said) & set("ŋwæðθh"), f"{word}: {said}")

    def test_the_accent_stands_in_every_direction(self):
        line = line_of("yurchyk_test_01", "Stop! This is *Dry Ford.")
        said = english.script("[gruff] Stop! [proud] This is *Dry Ford.", line)
        accent, strongest = english.NAMED, "draɪ".upper()
        self.assertEqual(said, f"[{accent}, gruff] stɔp! [{accent}, proud] zɪs ɪz {strongest} fɔrd.")

    def test_the_signs_for_the_stress_are_left_out(self):
        english.turns = dict
        plain, marked = (line_of("yurchyk_test_01", text) for text in ("Ostap’s hut.", "Osta\u0301p’s hut."))
        self.assertEqual(english.unknown_words(marked), [])
        self.assertEqual(record.script(marked), record.script(plain))

    def test_those_who_talk_at_length_have_no_accent(self):
        for speaker in ("myroslava", "hnat", "ostap", "teofila", "guard"):
            line = line_of(f"{speaker}_test_01", "The water took Ostap.")
            self.assertEqual(english.script("[sad] The water took Ostap.", line), "[sad] The water took ɔsˈtap.")

    def test_all_others_have_one(self):
        speakers = {line["speaker"] for line in record.read_lines(record.ENGLISH).values()}
        self.assertLess(set(english.WITHOUT_ACCENT), speakers)
        for speaker in speakers - set(english.WITHOUT_ACCENT):
            line = line_of("yurchyk_test_01", "") | {"speaker": speaker}
            self.assertIn(english.NAMED, english.script("[sad] It is dark.", line), speaker)

    def test_there_only_ukrainian_words_need_sounds(self):
        line = line_of("myroslava_test_01", "The xylophone is Hnat’s.")
        self.assertEqual(english.unknown_words(line), [])
        self.assertEqual(english.script("[sad] Shluza. Yoi, a xylophone!", line), "[sad] ˈʃluza. jɔɪ, a xylophone!")
        for word in (*english.NAMES, *english.UKRAINIAN):
            self.assertTrue(english.sounds_of(word), word)

    def test_a_whisper_is_said_fast(self):
        line = line_of("yurchyk_test_01", "", kind="whisper")
        self.assertIn(f"[{english.NAMED}, {english.HURRIED}, afraid]", english.script("[afraid] Stop!", line))

    def test_the_turns_fit_the_lines(self):
        # The files come with the texts. Without them no English line can be recorded, and the tool says so.
        if all((english.FOLDER / f"{name}.py").exists() for name in english.TURNS_FILES):
            for line in record.read_lines(record.ENGLISH).values():
                if line["text"]:
                    record.script(line)

    def test_ukrainian_lines_are_sent_as_before(self):
        line = line_of("yurchyk_surge_01", "Ма́пи сухі́! Я мо́крий, як щур, а *ма́пи сухі́!", record.UKRAINIAN)
        turns = [how for _, how in cast.TURNS["yurchyk_surge_01"]]
        self.assertEqual(
            record.script(line),
            f"{cast.direction(line)} Ма́пи сухі́! [{turns[0]}] Я мо́крий, як щур, [{turns[1]}] а МА́ПИ сухі́!",
        )


class Refusing(unittest.TestCase):
    """Before anything is paid for."""

    def refused(self, *lines):
        with self.assertRaises(SystemExit) as stopped:
            record.refuse_what_cannot_be_said(lines)
        return str(stopped.exception)

    def setUp(self):
        self.turns = english.turns
        english.turns = lambda: {"yurchyk_test_02": (("the lamp", "sad"),)}

    def tearDown(self):
        english.turns = self.turns

    def test_a_word_without_sounds(self):
        self.assertIn("xylophone", self.refused(line_of("yurchyk_test_01", "The xylophone.")))

    def test_a_line_without_a_text(self):
        self.assertIn(record.NO_TEXT, self.refused(line_of("yurchyk_test_01", "")))

    def test_a_turn_before_words_that_the_line_does_not_hold(self):
        self.assertIn("the lamp", self.refused(line_of("yurchyk_test_02", "The bell.")))

    def test_a_line_without_a_turn_is_fine(self):
        record.refuse_what_cannot_be_said([line_of("yurchyk_test_01", "The bell.")])

    def test_a_mistyped_option(self):
        for options in (["--englisch"], ["--english", "--chek"], ["--english", "--by-hand"]):
            with self.subTest(options), self.assertRaises(SystemExit):
                record.main(options)


class Choosing(unittest.TestCase):
    def setUp(self):
        self.turns = english.turns
        english.turns = dict

    def tearDown(self):
        english.turns = self.turns

    def test_each_language_is_named_to_the_service(self):
        for language in (record.UKRAINIAN, record.ENGLISH):
            service = Service(2.4, dips=(0.5, 1.0))
            service.record(line_of("yurchyk_test_01", TEXT, language))
            self.assertEqual({asked for _, asked in service.asked}, {language.code})

    def test_a_take_that_is_too_long_is_made_again(self):
        service = Service(3.0, 3.0, 3.0, 2.2, dips=(0.5, 1.0))
        found = service.record(line_of("yurchyk_test_01", TEXT), 2.5)
        self.assertEqual((found["tries"], found["take"], found["remarks"]), (4, 3, []))

    def test_after_a_take_that_is_too_long_the_voice_is_asked_to_speak_fast(self):
        service = Service(3.0, 3.0, 2.2, dips=(0.5, 1.0))
        service.record(line_of("yurchyk_test_01", TEXT), 2.5)
        service.record(line_of("yurchyk_test_01", TEXT), 2.5)
        self.assertEqual([english.HURRIED in text for text, _ in service.asked], [False, True, True] + 3 * [False])

    def test_if_all_are_too_long_the_shortest_is_kept(self):
        service = Service(3.4, 2.7, 3.2, 3.3, dips=(0.5, 1.0))
        found = service.record(line_of("yurchyk_test_01", TEXT), 2.5)
        self.assertEqual((found["tries"], found["take"]), (record.TRIES, 1))
        self.assertIn("the game leaves it 2.50 s", found["remarks"][0])

    def test_an_r_that_is_not_rolled_is_a_fault(self):
        found = Service(2.4).record(line_of("yurchyk_test_01", TEXT))
        self.assertIn("hardly rolls its r", " ".join(found["remarks"]))
        self.assertEqual(Service(2.4, dips=(0.5, 1.0)).record(line_of("yurchyk_test_01", TEXT))["remarks"], [])

    def test_without_an_accent_a_rolled_r_is_one(self):
        line = line_of("myroslava_end_truth_01", TEXT)
        self.assertIn("rolls its r", " ".join(Service(2.4, dips=(0.5, 1.0)).record(line)["remarks"]))
        self.assertEqual(Service(2.4).record(line)["remarks"], [])

    def test_in_a_ukrainian_name_it_is_none(self):
        line = line_of("myroslava_test_01", "From Stari Mlyny to the river.")
        found = Service(2.4, dips=(0.5, 1.0), text=line["text"]).record(line)
        self.assertEqual(found["remarks"], [])

    def test_no_line_gets_more_time_than_the_game_leaves_it(self):
        lines = record.read_lines(record.ENGLISH)
        most, ukrainian = record.longest(lines, list(lines)), record.read_lines()
        whispers = 0.0, 0.0
        for name, line in lines.items():
            sound, rate = record.ogg.read(record.ROOT / ukrainian[name]["audio"])
            seconds = len(sound) / rate
            if line["kind"] == "whisper":
                whispers = whispers[0] + (most[name] if line["text"] else 0.0), whispers[1] + seconds
            else:
                self.assertLess(most[name], seconds + max(0.4 * seconds, 1.0), name)
        self.assertLess(whispers[0], 1.05 * whispers[1])
        # Asked for alone, each has the same time.
        for name in ("teofila_bell_01", next(name for name in lines if lines[name]["kind"] == "whisper")):
            self.assertEqual(record.longest(lines, [name]), {name: most[name]})

    def test_a_missing_ukrainian_recording_matters_only_to_its_own_line(self):
        lines, usual = record.read_lines(record.ENGLISH), record.read_lines
        other = next(name for name in lines if lines[name]["kind"] == "talk")
        without = usual()
        without[other]["audio"] = "audio/voice/none.ogg"
        record.read_lines = lambda *_: without
        try:
            self.assertIn("teofila_bell_01", record.longest(lines, ["teofila_bell_01"]))
            with self.assertRaises(SystemExit) as stopped:
                record.longest(lines, [other])
        finally:
            record.read_lines = usual
        self.assertIn(f"{other}: there is no Ukrainian recording", str(stopped.exception))


class Keeping(unittest.TestCase):
    """What has been paid for."""

    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.path = pathlib.Path(self.folder.name)
        self.language = record.ENGLISH._replace(folder=self.path, built=self.path / "built.json")
        self.built = {name: {"made_by": how, "text": TEXT, "file": "", "source": ""} for name, how in
                      (("hnat_here_01", record.VOICE), ("hnat_gone_01", record.VOICE), ("hnat_gone_02", record.BY_HAND))}
        for name in self.built:
            (self.path / f"{name}.ogg").write_bytes(b"sound")

    def tearDown(self):
        self.folder.cleanup()

    def files(self):
        return sorted(path.stem for path in self.path.glob("*.ogg"))

    def test_only_a_line_that_is_gone_loses_its_recording_and_it_is_said(self):
        said = io.StringIO()
        with contextlib.redirect_stdout(said):
            record.remove_gone({"hnat_here_01": {}}, self.built, self.language)
        self.assertEqual(self.files(), ["hnat_gone_02", "hnat_here_01"])
        self.assertEqual(sorted(self.built), ["hnat_gone_02", "hnat_here_01"])
        self.assertIn("hnat_gone_01: removed", said.getvalue())
        self.assertIn("hnat_gone_02: kept", said.getvalue())

    def test_a_run_for_some_lines_removes_nothing(self):
        lines = {"hnat_here_01": line_of("hnat_here_01", TEXT) | {"audio": "none.ogg"}}
        usual = record.read_lines, record.read_built, record.record, record.refuse_what_cannot_be_said, record.ENGLISH
        record.read_lines, record.read_built = lambda *_: lines, lambda *_: self.built
        record.record = record.refuse_what_cannot_be_said = lambda *_: None
        record.ENGLISH = self.language
        try:
            record.main(["--english", "hnat_here_01"])
            self.assertEqual(self.files(), ["hnat_gone_01", "hnat_gone_02", "hnat_here_01"])
            with contextlib.redirect_stdout(io.StringIO()):
                record.main(["--english"])
            self.assertEqual(self.files(), ["hnat_gone_02", "hnat_here_01"])
        finally:
            (record.read_lines, record.read_built, record.record, record.refuse_what_cannot_be_said,
             record.ENGLISH) = usual

    def test_a_draft_does_not_replace_a_recording(self):
        import draft

        with self.assertRaises(SystemExit) as stopped:
            draft.main(["teofila_bell_01"])
        self.assertIn("The recording stays", str(stopped.exception))


if __name__ == "__main__":
    said = io.StringIO()
    with contextlib.redirect_stderr(said):
        done = unittest.main(argv=["test_english"], exit=False).result
    print(said.getvalue())
    print(f"[poltva] {done.testsRun} tests of the English voices, {len(done.failures) + len(done.errors)} failed")
    sys.exit(0 if done.wasSuccessful() else 1)
