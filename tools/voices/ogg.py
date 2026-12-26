"""Reads and writes OGG Vorbis with the module "aud" of Blender."""

import struct

import numpy as np

BITRATE = 80000  # enough for the drafts


def write(path, sound, rate, serial, bitrate=BITRATE):
    """One channel. The packer gives every file a random serial number; here it gets a fixed one,
    so that equal sounds give equal files."""
    import aud

    draft = path.with_suffix(".part.ogg")
    data = np.ascontiguousarray(sound, dtype=np.float32).reshape(-1, 1)
    aud.Sound.buffer(data, rate).write(
        str(draft), rate, aud.CHANNELS_MONO, aud.FORMAT_S16, aud.CONTAINER_OGG, aud.CODEC_VORBIS, bitrate
    )
    path.write_bytes(with_serial(draft.read_bytes(), serial))
    draft.unlink()


def read(path):
    """The samples and their rate."""
    import aud

    sound = aud.Sound.file(str(path))
    rate, channels = sound.specs
    return sound.data().reshape(-1, channels)[:, 0].astype(float), int(rate)


def _checksums():
    table = []
    for value in range(256):
        value <<= 24
        for _ in range(8):
            value = (value << 1) ^ 0x04C11DB7 if value & 0x80000000 else value << 1
        table.append(value & 0xFFFFFFFF)
    return table


def with_serial(data, serial):
    """The same file with this serial number in every page, and the checksums that belong to it."""
    table = _checksums()
    out = bytearray(data)
    at = 0
    while at < len(out):
        if out[at:at + 4] != b"OggS":
            raise ValueError("this is not an OGG file")
        count = out[at + 26]
        end = at + 27 + count + sum(out[at + 27:at + 27 + count])
        struct.pack_into("<II", out, at + 14, serial, struct.unpack_from("<I", out, at + 18)[0])
        struct.pack_into("<I", out, at + 22, 0)
        checksum = 0
        for byte in out[at:end]:
            checksum = (checksum << 8 & 0xFFFFFFFF) ^ table[checksum >> 24 ^ byte]
        struct.pack_into("<I", out, at + 22, checksum)
        at = end
    return bytes(out)
