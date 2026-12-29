"""Computes drafts for lines that have no recording of their present text, without asking anybody:
    tools/make_voices.sh --draft [id ...]
A recording that says the present text of its line is never replaced. A draft can be understood and has the
right words, but sounds like a machine. It fails tests/test_lines.gd until the line is recorded. The same text
always gives the same file.
"""

import multiprocessing
import os
import pathlib
import sys
import zlib

FOLDER = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(FOLDER))
# Each process does its own sums. This must be set before numpy is loaded.
for name in ("OPENBLAS_NUM_THREADS", "VECLIB_MAXIMUM_THREADS", "OMP_NUM_THREADS"):
    os.environ[name] = "1"
import letters  # noqa: E402
import ogg  # noqa: E402
import record  # noqa: E402
import speak  # noqa: E402
import speakers  # noqa: E402

PROCESSES = 4


def seed_of(line):
    return zlib.crc32(line["id"].encode())


def made(line):
    """Runs in a process of its own."""
    sound, _ = speak.say(line["spoken_uk"], speakers.SPEAKERS[line["speaker"]], seed_of(line))
    return line["id"], sound


def main(names):
    if any(name.startswith("-") for name in names):
        sys.exit(__doc__)
    lines, built = record.read_lines(), record.read_built()
    for unknown in set(names) - set(lines):
        sys.exit(f"there is no line {unknown}")
    for name in names:
        why = record.why_old(lines[name], built)
        if why not in (record.MISSING, record.NEW_TEXT, record.ONLY_DRAFT):
            sys.exit(f"{name}: no draft, because {why or 'its recording is up to date'}. The recording stays")
    waiting = []
    # A recording that says the present text stays, also if its voice or direction has changed.
    old = [name for name, why in record.out_of_date(lines, built).items() if why in (record.MISSING, record.NEW_TEXT)]
    for name in names or old:
        line = lines[name]
        try:
            guessed = letters.read(line["spoken_uk"])[1]
        except letters.Unreadable as error:
            sys.exit(f"{name}: {error}. Write it in words in spoken_uk")
        if guessed:
            print(f"[poltva] {name}: warning, the stress is guessed in: {', '.join(guessed)}. Mark it in spoken_uk")
        waiting.append(line)
    if waiting:
        with multiprocessing.get_context("spawn").Pool(min(PROCESSES, len(waiting))) as pool:
            for name, sound in pool.imap(made, waiting):
                path = record.ROOT / lines[name]["audio"]
                path.parent.mkdir(parents=True, exist_ok=True)
                ogg.write(path, sound, speak.RATE, seed_of(lines[name]))
                built[name] = {
                    "made_by": record.DRAFT, "text": lines[name]["spoken_uk"],
                    "file": record.checksum(path.read_bytes()),
                }
                print(f"[poltva] {name}: {len(sound) / speak.RATE:.2f} s, a draft")
        record.write_built(built)
    print(f"[poltva] {len(waiting)} drafts made")


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
