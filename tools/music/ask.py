"""Asks ElevenLabs Music for takes of the pieces in pieces.py. Needs nothing but Python.

    python3 tools/music/ask.py <folder> <piece> [<piece> ...] [--seed <number>] [--again]

Each take is written to <folder>/<piece>-<seed>.wav, 48 kHz, stereo, and noted in
<folder>/takes.jsonl. Every take costs as many seconds of the monthly allowance as it is long.
The same seed gives a similar take and not the same one, so a take that is there already is only
replaced with --again.

The key of the account comes from the variable ELEVENLABS_API_KEY, or from the file that
ELEVENLABS_KEY_FILE names. It is sent to ElevenLabs and goes nowhere else: it is not printed,
and what the server answers to a wrong request is shown without the request.
"""

import datetime
import json
import os
import pathlib
import random
import re
import sys
import urllib.error
import urllib.request
import wave

from pieces import MODEL, PIECES

ADDRESS = "https://api.elevenlabs.io/v1/music?output_format=pcm_48000"
RATE = 48000
CHANNELS = 2
LONGEST_WAIT_S = 900


def read_key():
    key = os.environ.get("ELEVENLABS_API_KEY", "").strip()
    path = os.environ.get("ELEVENLABS_KEY_FILE", "")
    if key and not re.fullmatch(r"\w+", key):
        # Python would show the whole value in its message about a wrong header.
        sys.exit("ask.py: ELEVENLABS_API_KEY holds something else than a key")
    if key or not path:
        return key or sys.exit("ask.py: set ELEVENLABS_API_KEY or ELEVENLABS_KEY_FILE")
    with open(os.path.expanduser(path), encoding="utf-8") as file:
        lines = [line.strip() for line in file if line.strip()]
    # Either the file holds the key alone, or it names it as "elevenlabs_api_key: ...".
    for line in lines:
        found = re.match(r"elevenlabs_api_key\s*[:=]\s*[\"']?(\w+)", line, re.IGNORECASE)
        if found:
            return found.group(1)
    if len(lines) == 1 and re.fullmatch(r"\w+", lines[0]):
        return lines[0]
    sys.exit("ask.py: there is no key in the file that ELEVENLABS_KEY_FILE names")


def plan_of(piece):
    """What the server calls a composition plan. The styles of the first chunk set the tone."""
    frame = piece["frame"]
    chunks = []
    for chunk in piece["chunks"]:
        chunks.append({
            "text": "[%s]\n{instrumental, %s}" % (chunk["name"], chunk["cue"]),
            "duration_ms": chunk["seconds"] * 1000,
            "positive_styles": chunk["styles"] + frame["styles"],
            "negative_styles": chunk["without"] + frame["without"],
            "context_adherence": chunk["adherence"],
        })
    return {"chunks": chunks}


def ask(key, plan, seed):
    body = {"composition_plan": plan, "model_id": MODEL, "seed": seed}
    request = urllib.request.Request(ADDRESS, data=json.dumps(body).encode(), headers={
        "xi-api-key": key, "Content-Type": "application/json", "User-Agent": "music-script"})
    try:
        with urllib.request.urlopen(request, timeout=LONGEST_WAIT_S) as answer:
            return answer.read()
    except urllib.error.HTTPError as error:
        sys.exit("ask.py: the server answered %d: %s" % (error.code, error.read().decode(errors="replace")[:2000]))
    except urllib.error.URLError as error:
        sys.exit("ask.py: %s" % error.reason)


def note(folder, entry):
    """One line per take, so that two runs side by side do not lose each other's."""
    with open(folder / "takes.jsonl", "a", encoding="utf-8") as file:
        file.write(json.dumps(entry) + "\n")


def main(arguments):
    seed = None
    again = "--again" in arguments
    if again:
        arguments.remove("--again")
    if "--seed" in arguments:
        at = arguments.index("--seed")
        seed = int(arguments[at + 1])
        del arguments[at:at + 2]
    if len(arguments) < 2:
        sys.exit(__doc__)
    folder = pathlib.Path(arguments[0])
    unknown = [name for name in arguments[1:] if name not in PIECES]
    if unknown:
        sys.exit("ask.py: pieces.py has no " + ", ".join(unknown))
    if foreign := [name for name in arguments[1:] if "chunks" not in PIECES[name]]:
        sys.exit("ask.py: ElevenLabs is not asked for " + ", ".join(foreign))
    takes = [(name, random.randrange(1, 2**31) if seed is None else seed) for name in arguments[1:]]
    paths = [folder / ("%s-%d.wav" % take) for take in takes]
    if len(set(paths)) < len(paths):
        sys.exit("ask.py: the same piece with the same seed is named twice")
    there = [path.name for path in paths if path.exists()]
    if there and not again:
        sys.exit("ask.py: %s is there already; --again asks for it once more and replaces it" % ", ".join(there))
    key = read_key()
    folder.mkdir(parents=True, exist_ok=True)
    for (name, number), path in zip(takes, paths):
        plan = plan_of(PIECES[name])
        sound = ask(key, plan, number)
        with wave.open(str(path), "wb") as file:
            file.setnchannels(CHANNELS)
            file.setsampwidth(2)
            file.setframerate(RATE)
            file.writeframes(sound)
        seconds = len(sound) / (2 * CHANNELS * RATE)
        note(folder, {"piece": name, "seed": number, "seconds": round(seconds, 1), "model": MODEL,
            "made": datetime.date.today().isoformat(), "plan": plan})
        print("[music] %s, %.1f s" % (path.name, seconds), flush=True)


if __name__ == "__main__":
    main(sys.argv[1:])
