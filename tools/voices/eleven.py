"""Asks ElevenLabs to speak a text and to write down what a recording says.

The key comes from the environment variable ELEVENLABS_API_KEY, or from the YAML file named by
ELEVENLABS_KEY_FILE, there from the field named by ELEVENLABS_KEY_FIELD (elevenlabs_api_key if
that is not set). It is never printed, and no message holds what was sent.
"""

import http.client
import io
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request
import uuid
import wave

import numpy as np

SPEECH = "eleven_v4"
# The lower the stability, the freer the voice plays. In a trial with 16 lines and four ways 0.3 kept
# the words and the voice as well as 0.5; with 0.0 every fifth take said something else.
SETTINGS = {"stability": 0.3, "similarity_boost": 0.75}
CALM_SETTINGS = {"stability": 0.8, "similarity_boost": 0.75}  # for the lines under CALM in cast.py
LISTENER = "scribe_v3"
RATE = 48000
BUSY = (409, 429, 500, 502, 503)
TRIES = 6


class Unanswered(Exception):
    """What was asked for did not come."""


def key():
    """The key, or an empty text if there is none."""
    value = os.environ.get("ELEVENLABS_API_KEY", "").strip()
    if value and not re.fullmatch(r"\w+", value):
        # Python would show the whole value in its message about a wrong header.
        sys.exit("ELEVENLABS_API_KEY holds something else than a key")
    path = os.environ.get("ELEVENLABS_KEY_FILE", "")
    if value or not path:
        return value
    field = re.escape(os.environ.get("ELEVENLABS_KEY_FIELD", "elevenlabs_api_key"))
    with open(os.path.expanduser(path), encoding="utf-8") as file:
        for row in file:
            found = re.match(rf"\s*{field}\s*:\s*[\"']?(\w+)", row)
            if found:
                return found.group(1)
    return ""


def _ask(path, data, kind):
    """The answer and what it cost in credits."""
    request = urllib.request.Request(
        "https://api.elevenlabs.io/v1/" + path, data=data, headers={"xi-api-key": key(), "Content-Type": kind}
    )
    for at in range(TRIES):
        try:
            with urllib.request.urlopen(request, timeout=180) as answer:
                return answer.read(), int(answer.headers.get("character-cost") or 0)
        except urllib.error.HTTPError as error:
            if error.code not in BUSY or at == TRIES - 1:
                raise Unanswered(f"ElevenLabs answers {error.code}: {error.read()[:400].decode(errors='replace')}") from None
        except (urllib.error.URLError, http.client.HTTPException, TimeoutError, ConnectionError):
            if at == TRIES - 1:
                raise Unanswered("ElevenLabs does not answer") from None
        time.sleep(2.0 * 2 ** at)


def speak(voice, text, seed, before, settings, language):
    """The samples and the credits. The line before gives the melody its place in the talk. The line
    after it is not sent: with it the model leaves out the end of the last word."""
    body = {
        "text": text, "model_id": SPEECH, "language_code": language, "seed": seed, "voice_settings": settings,
        "previous_text": before,
    }
    sound, credits = _ask(
        f"text-to-speech/{voice}?output_format=pcm_{RATE}", json.dumps(body).encode(), "application/json"
    )
    return np.frombuffer(sound[: len(sound) // 2 * 2], np.dtype("<i2")) / 32768.0, credits


def heard(sound):
    """What the recording says. Noises that are not speech come in round brackets."""
    return _listened(sound, {"language_code": "ukr"})["text"].strip()


def heard_english(sound):
    """What the recording says, and each of its letters with the seconds where it begins and ends."""
    answer = _listened(sound, {"language_code": "eng", "timestamps_granularity": "character"})
    letters = [letter for word in answer["words"] if word["type"] == "word" for letter in word.get("characters") or ()]
    return answer["text"].strip(), [(letter["text"], letter["start"], letter["end"]) for letter in letters]


def _listened(sound, wishes):
    file = io.BytesIO()
    with wave.open(file, "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes((np.clip(sound, -1.0, 1.0) * 32767.0).astype("<i2").tobytes())
    line = uuid.uuid4().hex
    fields = {"model_id": LISTENER, "numbers_format": "words", "tag_audio_events": "true"} | wishes
    parts = [
        f'--{line}\r\nContent-Disposition: form-data; name="{name}"\r\n\r\n{value}\r\n'.encode()
        for name, value in fields.items()
    ]
    parts.append(
        f'--{line}\r\nContent-Disposition: form-data; name="file"; filename="line.wav"\r\n'
        "Content-Type: audio/wav\r\n\r\n".encode()
    )
    parts += [file.getvalue(), f"\r\n--{line}--\r\n".encode()]
    answer, _ = _ask("speech-to-text", b"".join(parts), f"multipart/form-data; boundary={line}")
    return json.loads(answer)
