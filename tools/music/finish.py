"""Turns takes into the pieces of the game. Runs in the Python of Blender, which has numpy and the
module "aud".

    tools/make_music.sh --finish <folder with takes> [<piece> ...]

A take is trimmed, given a soft beginning and end, made a little more even, brought to the same
loudness as all others and written to audio/music/ as OGG Vorbis. A piece that goes on without
an end gets a joint instead: its last seconds are blended into an earlier moment that sounds
alike, and the game goes back to that moment. What the game has to know about the pieces is
written to audio/music/pieces.tres.
"""

import pathlib
import re
import struct
import sys
import wave

import numpy as np

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))

import measure  # noqa: E402
from pieces import PIECES  # noqa: E402

HERE = pathlib.Path(__file__).resolve().parent
MUSIC = HERE.parent.parent / "audio" / "music"
RATE = 48000
BITRATE = 112000
# All pieces get this loudness, before the volume of the player.
LOUDNESS = -23.0
HIGHEST_PEAK_DB = -4.0
# Nobody hears the lowest octave from small loudspeakers, and it takes the place of the rest.
RUMBLE_HZ = 38.0
BASS_HZ = 105.0
# How much of the difference between loud and quiet parts is taken away, and at most how much, dB.
EVENED = 0.4
MOST_EVENED = 6.0
# A rest between two phrases: a moment so much quieter than what is around it, dB.
REST_DEPTH = 5.0
TABLE = """[gd_resource type="Resource" script_class="MusicPieces" load_steps=2 format=3]

[ext_resource type="Script" path="res://audio/music/music_pieces.gd" id="1"]

[resource]
script = ExtResource("1")
seconds = Dictionary[StringName, float](%s)
goes_on_from = Dictionary[StringName, float](%s)
rests = Dictionary[StringName, PackedFloat32Array](%s)
"""


def times(count):
    return np.arange(count) / RATE


def read(path):
    with wave.open(str(path), "rb") as file:
        if file.getframerate() != RATE or file.getnchannels() != 2:
            sys.exit("%s is not 48 kHz stereo" % path)
        data = np.frombuffer(file.readframes(file.getnframes()), dtype="<i2")
    return data.reshape(-1, 2).T / 32768.0


def without_rumble(sound, bass_db):
    size = sound.shape[1]
    f = np.maximum(np.fft.rfftfreq(size, 1.0 / RATE), 1e-3)
    response = 1.0 / np.sqrt(1.0 + (RUMBLE_HZ / f) ** 8)
    # The middle of the step from "bass_db" below to nothing above.
    share = 1.0 / (1.0 + (f / BASS_HZ) ** 4)
    response *= 10.0 ** (bass_db * share / 20.0)
    return np.fft.irfft(np.fft.rfft(sound, axis=1) * response, size, axis=1)


def smooth(curve, seconds, step_s):
    """The mean around each moment, with a bell-shaped weight."""
    half = max(int(2.0 * seconds / step_s), 1)
    weight = np.exp(-0.5 * (np.arange(-half, half + 1) * step_s / (0.5 * seconds)) ** 2)
    padded = np.pad(curve, half, mode="edge")
    return np.convolve(padded, weight / np.sum(weight), mode="valid")


def evened(sound, share=EVENED):
    """Slow changes of the volume that bring loud and quiet parts nearer to each other."""
    step = 0.25
    levels = measure.loudness_over_time(sound, RATE, step)
    middle = measure.loudness(sound, RATE)
    # What is nearly silent stays so.
    away = np.where(levels > middle - 25.0, levels - middle, 0.0)
    gain = smooth(np.clip(-share * away, -MOST_EVENED, MOST_EVENED), 3.0, step)
    return sound * 10.0 ** (np.interp(times(sound.shape[1]), np.arange(len(gain)) * step, gain) / 20.0)


def limited(sound, highest):
    """Turns the volume down around every peak that is too high, for some hundredths of a second."""
    block = RATE // 200
    count = sound.shape[1] // block + 1
    padded = np.pad(np.max(np.abs(sound), axis=0), (0, count * block - sound.shape[1]))
    peaks = np.max(padded.reshape(count, block), axis=1)
    needed = np.minimum(highest / np.maximum(peaks, 1e-9), 1.0)
    # The lowest gain needed near each block, then smooth, so that it is reached in time.
    near = 8
    lowest = np.min(np.lib.stride_tricks.sliding_window_view(np.pad(needed, near, constant_values=1.0), 2 * near + 1), axis=1)
    weight = np.hanning(2 * near + 1)[1:-1]
    gain = np.convolve(np.pad(lowest, near - 1, constant_values=1.0), weight / np.sum(weight), mode="valid")
    return sound * np.interp(np.arange(sound.shape[1]), (np.arange(count) + 0.5) * block, gain)


def levels_of(sound, window_s, step_s):
    window, step = int(window_s * RATE), int(step_s * RATE)
    sums = np.concatenate(([0.0], np.cumsum(np.sum(sound ** 2, axis=0))))
    starts = np.arange(0, sound.shape[1] - window + 1, step)
    return 10.0 * np.log10((sums[starts + window] - sums[starts]) / window + 1e-12)


def trimmed(sound, ends_s, fades_s):
    """Without the silence around it. "ends_s" is where a take is cut, if it does not end well."""
    if ends_s:
        sound = sound[:, : int(ends_s * RATE)]
    levels = levels_of(sound, 0.05, 0.05)
    heard = np.flatnonzero(levels > np.max(levels) - 48.0)
    first = max(int((heard[0] * 0.05 - 0.05) * RATE), 0)
    last = min(int((heard[-1] * 0.05 + 0.6) * RATE), sound.shape[1])
    sound = sound[:, first:last].copy()
    rise = int(0.25 * RATE)
    sound[:, :rise] *= np.sin(np.linspace(0.0, np.pi / 2.0, rise)) ** 2
    fall = int(fades_s * RATE)
    sound[:, -fall:] *= np.cos(np.linspace(0.0, np.pi / 2.0, fall)) ** 2
    return sound


def colours(sound, step_s):
    """What each short piece of the sound consists of: 48 bands from 60 Hz to 6 kHz."""
    size = 8192
    step = int(step_s * RATE)
    mono = np.pad(np.mean(sound, axis=0), size // 2)
    edges = np.geomspace(60.0, 6000.0, 49) * size / RATE
    rows = []
    for start in range(0, len(mono) - size, step):
        power = np.abs(np.fft.rfft(mono[start:start + size] * np.hanning(size))) ** 2
        sums = np.concatenate(([0.0], np.cumsum(power)))
        at = np.interp(edges, np.arange(len(sums)), sums)
        rows.append(10.0 * np.log10(np.diff(at) + 1e-9))
    return np.array(rows)


def joined(sound, earliest_s, latest_s, blend_s):
    """Looks for two moments that sound alike, blends the later one into the earlier one, and
    returns the sound up to there and the second at which it goes on."""
    step = 0.1
    rows = colours(sound, step)
    span = int(blend_s / step)
    firsts = np.arange(int(earliest_s / step), int((earliest_s + 35.0) / step))
    lasts = np.arange(int((latest_s - 25.0) / step), int(latest_s / step) - span)
    # How much each moment differs from each other one, then the mean along the blend.
    apart = np.array([
        np.mean(np.abs(rows[lasts[0]:lasts[-1] + span] - rows[first]), axis=1)
        for first in range(firsts[0], firsts[-1] + span)])
    whole = sum(apart[at:at + len(firsts), at:at + len(lasts)] for at in range(span)) / span
    begin, end = np.unravel_index(np.argmin(whole), whole.shape)
    aside = whole[begin, end]
    begin, end = firsts[begin], lasts[end]
    count = int(blend_s * RATE)
    at, to = int(begin * step * RATE), int(end * step * RATE)
    # Within a twentieth of a second, where the waves fit best, so that no note cancels another.
    reach = RATE // 20
    pattern = np.mean(sound[:, at:at + count], axis=0)
    around = np.mean(sound[:, to - reach:to + count + reach], axis=0)
    size = len(around) + len(pattern)
    fits = np.fft.irfft(np.fft.rfft(around, size) * np.conj(np.fft.rfft(pattern, size)), size)[: 2 * reach]
    to += int(np.argmax(fits)) - reach
    early, late = sound[:, at:at + count], sound[:, to:to + count]
    alike = float(np.sum(early * late) / np.sqrt(np.sum(early ** 2) * np.sum(late ** 2)))
    # The powers of sounds that differ add up, the waves of equal ones do. "alike" lies between.
    grows = np.sin(np.linspace(0.0, np.pi / 2.0, count)) ** 2
    even = np.sqrt(grows ** 2 + (1.0 - grows) ** 2 + 2.0 * max(alike, 0.0) * grows * (1.0 - grows))
    result = sound[:, : to + count].copy()
    result[:, to:] = (late * (1.0 - grows) + early * grows) / even
    print("[music]   goes on at %.2f s after %.2f s; they differ by %.1f dB, alike %.2f" % (
        (at + count) / RATE, (to + count) / RATE, aside, alike))
    return result, (at + count) / RATE


def rests_of(sound):
    """Moments between two phrases, at least 4 s apart and not in the first 8 s."""
    step = 0.1
    levels = smooth(np.maximum(levels_of(sound, 0.4, step), -70.0), 0.6, step)
    found = []
    for at in range(80, len(levels) - 80):
        around = levels[at - 40:at + 41]
        if levels[at] <= np.min(around) + 1e-9 and np.max(around[:41]) - levels[at] > REST_DEPTH and np.max(around[40:]) - levels[at] > REST_DEPTH:
            if not found or at * step - found[-1] > 4.0:
                found.append(round(at * step + 0.2, 1))
    return found


def _checksums():
    table = []
    for value in range(256):
        value <<= 24
        for _ in range(8):
            value = (value << 1) ^ 0x04C11DB7 if value & 0x80000000 else value << 1
        table.append(value & 0xFFFFFFFF)
    return table


def with_serial(data, serial):
    """The packer gives every file a random serial number. This puts in a fixed one, with the
    checksums that belong to it, so that equal sounds give equal files."""
    table = _checksums()
    out = bytearray(data)
    at = 0
    while at < len(out):
        if out[at:at + 4] != b"OggS":
            raise ValueError("this is not an OGG file")
        count = out[at + 26]
        end = at + 27 + count + sum(out[at + 27:at + 27 + count])
        struct.pack_into("<I", out, at + 14, serial)
        struct.pack_into("<I", out, at + 22, 0)
        checksum = 0
        for byte in out[at:end]:
            checksum = (checksum << 8 & 0xFFFFFFFF) ^ table[checksum >> 24 ^ byte]
        struct.pack_into("<I", out, at + 22, checksum)
        at = end
    return bytes(out)


def write(path, sound, serial):
    import aud

    draft = path.with_suffix(".part.ogg")
    data = np.ascontiguousarray(sound.T, dtype=np.float32)
    aud.Sound.buffer(data, RATE).write(
        str(draft), RATE, aud.CHANNELS_STEREO, aud.FORMAT_S16, aud.CONTAINER_OGG, aud.CODEC_VORBIS, BITRATE)
    path.write_bytes(with_serial(draft.read_bytes(), serial))
    draft.unlink()


def read_finished(path):
    import aud

    sound = aud.Sound.file(str(path))
    rate, channels = sound.specs
    if rate != RATE or channels != 2:
        sys.exit("%s is not 48 kHz stereo" % path)
    return sound.data().reshape(-1, 2).T.astype(float)


def take_of(name):
    """The file of a take in the folder that is given."""
    piece = PIECES[name]
    return piece.get("take") or "%s-%d.wav" % (name, piece["seed"])


def finish(name, folder):
    """Makes one piece. Returns the second at which it goes on, or None if it has an end."""
    piece = PIECES[name]
    sound = read(folder / take_of(name))[:, int(piece.get("begins_s", 0.0) * RATE):]
    sound = without_rumble(sound, piece.get("bass_db", 0.0))
    goes_on = None
    if "joint" in piece:
        sound, goes_on = joined(evened(sound), *piece["joint"], 4.0)
        rise = int(1.0 * RATE)
        sound[:, :rise] *= np.sin(np.linspace(0.0, np.pi / 2.0, rise)) ** 2
    else:
        sound = evened(trimmed(sound, piece.get("ends_s"), piece.get("fades_s", 6.0)), piece.get("evened", EVENED))
    # The limiter takes a little of the loudness away, so this is done twice.
    for _ in range(2):
        sound *= 10.0 ** ((LOUDNESS - measure.loudness(sound, RATE)) / 20.0)
        sound = limited(sound, 10.0 ** (HIGHEST_PEAK_DB / 20.0))
    path = MUSIC / (name + ".ogg")
    write(path, sound, list(PIECES).index(name) + 1)
    print("[music] %s: %.1f s, %.2f MB" % (name, sound.shape[1] / RATE, path.stat().st_size / 1e6), flush=True)
    return goes_on


def note_down(joints):
    """Writes pieces.tres from the files that are there. "joints" says for the pieces that were
    just made at which second they go on; for the others the old file knows it."""
    path = MUSIC / "pieces.tres"
    if path.exists():
        old = path.read_text(encoding="utf-8").partition("goes_on_from = ")[2].partition("}")[0]
        for name, second in re.findall(r'&"(\w+)": ([\d.]+)', old):
            joints.setdefault(name, float(second))
    seconds, goes_on, rests = [], [], []
    for name in PIECES:
        if not (MUSIC / (name + ".ogg")).exists():
            continue
        sound = read_finished(MUSIC / (name + ".ogg"))
        seconds.append('&"%s": %.4f' % (name, sound.shape[1] / RATE))
        if joints.get(name):
            goes_on.append('&"%s": %.6f' % (name, joints[name]))
        else:
            rests.append('&"%s": PackedFloat32Array(%s)' % (name, ", ".join("%.1f" % at for at in rests_of(sound))))
    path.write_text(TABLE % tuple("{\n" + ",\n".join(rows) + "\n}" for rows in (seconds, goes_on, rests)), encoding="utf-8")


def main(arguments):
    if not arguments:
        sys.exit(__doc__)
    folder = pathlib.Path(arguments[0])
    unknown = [name for name in arguments[1:] if name not in PIECES]
    if unknown:
        sys.exit("pieces.py has no " + ", ".join(unknown))
    names = arguments[1:] or list(PIECES)
    missing = [path for path in map(take_of, names) if not (folder / path).is_file()]
    if missing:
        sys.exit("%s does not hold %s" % (folder, ", ".join(missing)))
    MUSIC.mkdir(parents=True, exist_ok=True)
    for name in names:
        # After each piece, so that the table never disagrees with the files.
        note_down({name: finish(name, folder)})


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])
