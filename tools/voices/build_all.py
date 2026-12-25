"""Makes the draft recordings of the lines in data/lines.json, always the same from fixed seeds:
    tools/make_voices.sh [id ...]
A line whose text and voice have not changed is skipped. A recording that did not come from this
tool, such as one of an actor, is never replaced.
"""

import hashlib
import json
import multiprocessing
import os
import pathlib
import re
import sys
import zlib

FOLDER = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(FOLDER))
# Each process does its own sums. This must be set before numpy is loaded.
for name in ("OPENBLAS_NUM_THREADS", "VECLIB_MAXIMUM_THREADS", "OMP_NUM_THREADS"):
    os.environ[name] = "1"
import numpy as np  # noqa: E402

import letters  # noqa: E402
import ogg  # noqa: E402
import speak  # noqa: E402
import speakers  # noqa: E402

ROOT = FOLDER.parents[1]
LINES = ROOT / "data" / "lines.json"
# What each recording was made from, its checksum, and the text it says, which
# tests/test_lines.gd compares with the lines. It is committed with the recordings.
BUILT = FOLDER / "built.json"
PROCESSES = 4
# A change of these files changes every line.
CODE = ("letters.py", "phones.py", "melody.py", "tract.py", "speak.py", "ogg.py")


def seed_of(line):
    return zlib.crc32(line["id"].encode())


def text_of(line):
    return line.get("spoken_uk") or line["text_uk"]


def checksum(data):
    return hashlib.sha256(data).hexdigest()[:20]


def source_of(line, code):
    """Changes when the text, the voice or the tool changes."""
    parts = [text_of(line), seed_of(line), list(speakers.SPEAKERS[line["speaker"]]), code]
    return checksum(json.dumps(parts, ensure_ascii=False).encode())


def made(line):
    """Runs in a process of its own. Gives the samples and what there is to say about them."""
    sound, plan = speak.say(text_of(line), speakers.SPEAKERS[line["speaker"]], seed_of(line))
    peak = 20.0 * np.log10(np.max(np.abs(sound)))
    report = (
        f"{len(sound) / speak.RATE:.2f} s, {plan.pace():.1f} sounds/s, "
        f"{speak.loudness(sound):.1f} dB, peak {peak:.1f} dB"
    )
    return line["id"], sound, report


def warnings_of(line):
    guessed = letters.read(text_of(line))[1]
    if guessed:
        yield f"the stress is guessed in: {', '.join(guessed)}. Mark it in spoken_uk"
    spoken = line.get("spoken_uk")
    # Numbers and abbreviations may differ, so only a text without them is compared.
    if spoken and not re.search(r"\d|[А-ЯҐЄІЇ]{2}", line["text_uk"]):
        if letters.letters_of(spoken) != letters.letters_of(line["text_uk"]):
            yield "spoken_uk has other words than text_uk"


def main(names):
    lines = {line["id"]: line for line in json.loads(LINES.read_text(encoding="utf-8"))}
    for unknown in set(names) - set(lines):
        sys.exit(f"there is no line {unknown}")
    for line in lines.values():
        if line["speaker"] not in speakers.SPEAKERS:
            sys.exit(f"{line['id']}: there is no voice {line['speaker']}")
    built = json.loads(BUILT.read_text(encoding="utf-8")) if BUILT.exists() else {}
    code = checksum(b"".join((FOLDER / name).read_bytes() for name in CODE))
    waiting, same, unreadable = [], 0, 0
    for line in (lines[name] for name in names or lines):
        path, known = ROOT / line["audio"], built.get(line["id"], {})
        if path.exists() and checksum(path.read_bytes()) != known.get("file"):
            print(f"[poltva] {line['id']}: kept, the recording is not from this tool. Delete it to get a draft")
            continue
        try:
            for warning in warnings_of(line):
                print(f"[poltva] {line['id']}: warning, {warning}")
        except letters.Unreadable as error:
            print(f"[poltva] {line['id']}: ERROR, {error}. Write it in words in spoken_uk")
            unreadable += 1
            continue
        if path.exists() and known["source"] == source_of(line, code):
            known["text"] = text_of(line)
            same += 1
        else:
            waiting.append(line)
    if waiting:
        # The long lines first, so that the processes end together.
        waiting.sort(key=lambda line: -len(text_of(line)))
        workers = min(PROCESSES, len(waiting))
        with multiprocessing.get_context("spawn").Pool(workers) as pool:
            for name, sound, report in pool.imap(made, waiting):
                path = ROOT / lines[name]["audio"]
                path.parent.mkdir(parents=True, exist_ok=True)
                ogg.write(path, sound, speak.RATE, seed_of(lines[name]))
                built[name] = {
                    "source": source_of(lines[name], code),
                    "file": checksum(path.read_bytes()),
                    "text": text_of(lines[name]),
                }
                print(f"[poltva] {name}: {report}")
    for name in set(built) - set(lines):
        # The line is gone, and its draft goes with it.
        old = ROOT / "audio" / "voice" / f"{name}.ogg"
        if old.exists() and checksum(old.read_bytes()) == built[name]["file"]:
            old.unlink()
            old.with_name(old.name + ".import").unlink(missing_ok=True)
        del built[name]
    BUILT.write_text(json.dumps(dict(sorted(built.items())), indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"[poltva] {len(waiting)} made, {same} unchanged")
    if unreadable:
        sys.exit(1)


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
