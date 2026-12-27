"""Records the lines of data/lines.json with the voices of cast.py:
    tools/make_voices.sh                      every line whose recording is missing or out of date
    tools/make_voices.sh teofila_bell_01      these once more, also if nothing has changed
    tools/make_voices.sh --by-hand id ...     notes that a file copied there by hand says its line
    tools/make_voices.sh --check              tells which recordings are out of date; asks nobody
Every recording is written down by ElevenLabs and compared with the line. If it says something
else or has a fault that can be measured, it is made again. Of three takes without a fault the one
in which the voice moves most is kept, and of four takes of a calm line the one in which it moves least.
Of a line that is whispered there are six, and of those without any voice the slowest is kept.
"""

import concurrent.futures
import csv
import hashlib
import io
import json
import os
import pathlib
import re
import signal
import sys
import zlib

FOLDER = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(FOLDER))
import numpy as np  # noqa: E402

import cast  # noqa: E402
import eleven  # noqa: E402
import hearing  # noqa: E402
import ogg  # noqa: E402

ROOT = FOLDER.parents[1]
LINES = ROOT / "data" / "lines.json"
TALKS = ROOT / "data" / "talks.json"
# How each recording was made, the text it says and its checksum. tests/test_lines.gd compares it
# with the lines. It is committed with the recordings.
BUILT = FOLDER / "built.json"
# With tabs, because Godot takes every .csv for a table of translations.
CHECKED = FOLDER / "recordings_check.tsv"
COLUMNS = ("id", "agreement", "tries", "liveliness", "seconds", "letters_a_second", "remarks", "text", "transcript")
VOICE, BY_HAND, DRAFT = "voice", "by hand", "draft"
NOT_OURS = "the file is not the one that was recorded"
ONLY_DRAFT = "there is only a draft"
MISSING, NEW_TEXT = "the recording is missing", "the text has changed"
TAKES = 3  # of each line at least, to choose from
CALM_TAKES = 4  # of a calm line
CALM_PACE = 8.5  # letters a second. A calm take that is one faster or slower has to move one semitone less
WHISPERED_TAKES = 6  # of a whispered line
TRIES = 8
FAULT = 0.05  # a take with a fault is only better than one without if this much more of it agrees
AT_ONCE = 10
ACT_LETTERS = 15  # a laugh or a sigh takes as long as that many letters
BITRATE = 112000


def read_lines():
    return {line["id"]: line for line in json.loads(LINES.read_text(encoding="utf-8"))}


def read_built():
    return json.loads(BUILT.read_text(encoding="utf-8")) if BUILT.exists() else {}


def replace(path, text):
    """In one step: whoever breaks off in the middle leaves the old file or the new one."""
    fresh = path.with_name(path.name + ".new")
    fresh.write_text(text, encoding="utf-8", newline="")
    os.replace(fresh, path)


def write_built(built):
    replace(BUILT, json.dumps(dict(sorted(built.items())), indent=1, ensure_ascii=False) + "\n")


def checksum(data):
    return hashlib.sha256(data).hexdigest()[:20]


def script(line):
    """What the voice gets: the direction and the text, with a starred word in capitals and with a new
    direction wherever the feeling changes."""
    text, done = line["spoken_uk"], 0
    for words, how in cast.TURNS.get(line["id"], ()):
        # The stress signs lie between the letters of the text and not between those of cast.py.
        found = re.search("\u0301?".join(map(re.escape, words)), text[done:])
        if not found:
            sys.exit(f"{line['id']}: cast.py puts \"{how}\" before \"{words}\", which the line does not hold")
        text = f"{text[:done + found.start()]}[{how}] {text[done + found.start():]}"
        done += found.start() + len(how) + 4
    text = re.sub(r"\*(\S+)", lambda word: word.group(1).upper(), text)
    for word, sounds in cast.SOUNDS.get(line["id"], {}).items():
        text = text.replace(word, sounds)
    return f"{cast.direction(line)} {text}"


def settings_of(line):
    return eleven.CALM_SETTINGS if cast.is_calm(line) else eleven.SETTINGS


def source_of(line):
    """Changes when the text, the direction, the voice, the model or its settings change."""
    parts = [script(line), cast.VOICES[line["speaker"]].id, eleven.SPEECH, settings_of(line)]
    return checksum(json.dumps(parts, ensure_ascii=False).encode())


def why_old(line, built):
    """Why the line needs a recording, or an empty text."""
    known, path = built.get(line["id"], {}), ROOT / line["audio"]
    if not path.exists():
        return MISSING
    if checksum(path.read_bytes()) != known.get("file"):
        return NOT_OURS
    if known["text"] != line["spoken_uk"]:
        return NEW_TEXT
    if known["made_by"] == DRAFT:
        return ONLY_DRAFT
    if known["made_by"] == VOICE and known["source"] != source_of(line):
        return "the direction or the voice has changed"
    return ""


def out_of_date(lines, built):
    """The lines that a run without names makes, and why. A file that did not come from here may be
    the recording of an actor, so it is only named."""
    waiting = {}
    for name, line in lines.items():
        reason = why_old(line, built)
        if reason == NOT_OURS or reason and built.get(name, {}).get("made_by") == BY_HAND:
            print(f"[poltva] {name}: kept, {reason}. Note it with --by-hand, or name the line to replace it")
        elif reason:
            waiting[name] = reason
    return waiting


def lines_before(lines):
    """For each line the text that is said before it, in its first talk or in its row of events. A
    line that nothing comes before gets another one of its speaker: without any, the first word is
    sometimes misread. It is a calm one for a calm line, because its mood would be heard."""
    rows = [talk["lines"] for talk in json.loads(TALKS.read_text(encoding="utf-8"))]
    events = {}
    for name in lines:
        if lines[name]["kind"] == "event":
            events.setdefault(name[:-3], []).append(name)
    before = {}
    for row in rows + list(events.values()):
        for earlier, name in zip([""] + row, row):
            if earlier:
                before.setdefault(name, lines[earlier]["text_uk"])
    last = {}
    for name, line in list(lines.items()) * 2:
        voice = (line["speaker"], cast.is_calm(line))
        if name not in before and last.get(voice, name) != name:
            before[name] = lines[last[voice]]["text_uk"]
        last[voice] = name
    return before


def recorded(line, before, first):
    """Runs beside others. The liveliest of the best among TAKES recordings, or the calmest among
    CALM_TAKES, or the slowest among WHISPERED_TAKES, or more while none is without a fault, with what
    there is to say about it. If a later one fails, the best so far has been paid for and counts."""
    text, best, is_calm = line["text_uk"], None, cast.is_calm(line)
    is_whispered = cast.is_whispered(line)
    takes = WHISPERED_TAKES if is_whispered else CALM_TAKES if is_calm else TAKES
    voice, credits = cast.VOICES[line["speaker"]].id, 0
    for tries in range(1, TRIES + 1):
        seed = (zlib.crc32(line["id"].encode()) + first + tries - 1) % 2 ** 32
        # The line before sometimes costs the first sound, so every second take goes without it. A whisper
        # follows nothing that was spoken aloud.
        context = before if tries % 2 and not is_whispered else ""
        try:
            raw, cost = eleven.speak(voice, script(line), seed, context, settings_of(line))
            credits += cost
            sound = hearing.finished(raw, cast.level(line))
            transcript = eleven.heard(sound)
        except eleven.Unanswered as error:
            if best is None:
                raise
            best["remarks"].append(f"take {tries}: {error}")
            break
        agrees = hearing.agreement(text, transcript)
        besides = cast.sounds_besides(line)
        remarks = list(hearing.faults(raw, sound, len(text) + ACT_LETTERS * besides))
        if not besides:
            remarks += [f"besides speech: {noise}" for noise in hearing.noises(transcript)]
        lively = hearing.liveliness(sound, with_creaks=not is_calm)
        pace = len(text) * hearing.RATE / len(sound)
        likes = -pace if is_whispered else -lively - abs(pace - CALM_PACE) if is_calm else lively
        if is_whispered and hearing.voice_in(sound) > hearing.WHISPERED:
            remarks.append(f"no whisper, {hearing.voice_in(sound):.0%} of it has a voice")
        worth = (agrees - FAULT * len(remarks), likes)
        if best is None or worth > best["worth"]:
            best = {"sound": sound, "transcript": transcript, "agreement": agrees, "remarks": remarks,
                    "take": first + tries - 1, "worth": worth, "liveliness": lively}
        if tries >= takes and best["agreement"] == 1.0 and not best["remarks"]:
            break
    return best | {"tries": tries, "tried": first + tries - 1, "credits": credits}


def write_checked(rows):
    """Keeps the rows of the other lines."""
    old = {}
    if CHECKED.exists():
        with CHECKED.open(encoding="utf-8", newline="") as file:
            old = {row["id"]: row for row in csv.DictReader(file, delimiter="\t")}
    lines, text = read_lines(), io.StringIO(newline="")
    writer = csv.DictWriter(text, COLUMNS, delimiter="\t", lineterminator="\n")
    writer.writeheader()
    writer.writerows(row for name, row in sorted((old | rows).items()) if name in lines)
    replace(CHECKED, text.getvalue())


def record(names, lines, built):
    """Every line is noted as soon as it is there: it has been paid for, whatever happens to the others."""
    if not eleven.key():
        sys.exit("there is no key for ElevenLabs, see tools/voices/README.md. Without one: --draft")
    before, rows, credits, failed, left = lines_before(lines), {}, 0, [], []
    pool = concurrent.futures.ThreadPoolExecutor(AT_ONCE)
    jobs = {pool.submit(recorded, lines[name], before[name], next_take(built.get(name, {}))): name for name in names}

    def stop(*_):
        """The lines that are being spoken now have been paid for, so they are still finished."""
        signal.signal(signal.SIGINT, signal.default_int_handler)
        for job in jobs:
            job.cancel()

    # Blender keeps the first Ctrl-C to itself, and the requests would go on.
    signal.signal(signal.SIGINT, stop)
    for job in concurrent.futures.as_completed(jobs):
        name = jobs[job]
        if job.cancelled():
            left.append(name)
            continue
        try:
            found = job.result()
        except Exception as error:
            failed.append(name)
            print(f"[poltva] {name}: NOT RECORDED, {error}", flush=True)
            continue
        rows[name] = keep(lines[name], found, built)
        write_built(built)
        write_checked(rows)
        credits += found["credits"]
        print(f"[poltva] {name}: {rows[name]['seconds']} s, {found['tries']} tries"
              + "".join(f", {remark}" for remark in found["remarks"])
              + ("" if found["agreement"] == 1.0 else f"; DIFFERS: {found['transcript']}"), flush=True)
    print(f"[poltva] {len(rows)} recorded for {credits} credits")
    if failed or left:
        sys.exit(f"[poltva] not recorded: {len(failed)} failed, {len(left)} not begun. Run it again for the rest")


def next_take(known):
    """Seeds that were tried before are not asked for again."""
    return known.get("tried", known.get("take", -1)) + 1


def keep(line, found, built):
    """Writes the recording and notes it. Returns its row for the table."""
    path = ROOT / line["audio"]
    ogg.write(path, found["sound"], hearing.RATE, zlib.crc32(line["id"].encode()), BITRATE)
    built[line["id"]] = {
        "made_by": VOICE, "text": line["spoken_uk"], "file": checksum(path.read_bytes()),
        "source": source_of(line), "take": found["take"], "tried": found["tried"],
    }
    seconds = len(found["sound"]) / hearing.RATE
    return {
        "id": line["id"], "agreement": f"{found['agreement']:.2f}", "tries": found["tries"],
        "liveliness": f"{found['liveliness']:.1f}",
        "seconds": f"{seconds:.2f}", "letters_a_second": f"{len(line['text_uk']) / seconds:.1f}",
        "remarks": "; ".join(found["remarks"]), "text": line["text_uk"], "transcript": found["transcript"],
    }


def check(names, lines, built):
    old = 0
    for name in names:
        reason = why_old(lines[name], built)
        path = ROOT / lines[name]["audio"]
        if path.exists():
            sound, rate = ogg.read(path)
            loud, peak = hearing.loudness(sound), 20.0 * np.log10(np.max(np.abs(sound)))
            wanted = hearing.LOUDNESS + cast.level(lines[name])
            if rate != hearing.RATE or abs(loud - wanted) > 1.0 or peak > -0.5:
                reason = "; ".join(filter(None, (reason, f"{rate} Hz, {loud:.1f} dB, peak {peak:.1f} dB")))
        old += reason != ""
        if reason:
            print(f"[poltva] {name}: {reason}")
    print(f"[poltva] {old} of {len(names)} lines need attention")
    return old


def main(arguments):
    names = [name for name in arguments if not name.startswith("-")]
    options = [name for name in arguments if name.startswith("-")]
    # A mistyped option must not begin a recording that is paid for.
    if options not in ([], ["--check"], ["--by-hand"]) or options == ["--by-hand"] and not names:
        sys.exit(__doc__)
    lines, built = read_lines(), read_built()
    for unknown in sorted(set(names) - set(lines)):
        sys.exit(f"there is no line {unknown}")
    if options == ["--check"]:
        sys.exit(1 if check(names or list(lines), lines, built) else 0)
    if options == ["--by-hand"]:
        for name in names:
            path = ROOT / lines[name]["audio"]
            built[name] = {"made_by": BY_HAND, "text": lines[name]["spoken_uk"], "file": checksum(path.read_bytes())}
            print(f"[poltva] {name}: noted as recorded by hand")
        write_built(built)
        return
    for name in set(built) - set(lines):
        # The line is gone, and its recording goes with it.
        for ending in (".ogg", ".ogg.import"):
            (ROOT / "audio" / "voice" / (name + ending)).unlink(missing_ok=True)
        del built[name]
    waiting = names or list(out_of_date(lines, built))
    if waiting:
        record(waiting, lines, built)
    else:
        write_built(built)
        print("[poltva] every recording is up to date")


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
