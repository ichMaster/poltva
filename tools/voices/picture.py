"""Pictures of sounds as PNG files: the strength of each frequency over time."""

import struct
import zlib

import numpy as np

# Digits and letters of 3 x 5 points, one number of 15 bits each, for the names of the sounds.
GLYPHS = {
    "a": 0b010101111101101, "b": 0b110101110101110, "c": 0b011100100100011, "d": 0b110101101101110,
    "e": 0b111100110100111, "f": 0b111100110100100, "g": 0b011100101101011, "h": 0b101101111101101,
    "i": 0b111010010010111, "j": 0b001001001101010, "k": 0b101101110101101, "l": 0b100100100100111,
    "m": 0b101111111101101, "n": 0b110101101101101, "o": 0b010101101101010, "p": 0b110101110100100,
    "r": 0b110101110101101, "s": 0b011100010001110, "t": 0b111010010010010, "u": 0b101101101101111,
    "v": 0b101101101101010, "w": 0b101101111111101, "y": 0b101101010010010, "z": 0b111001010100111,
    "'": 0b010010000000000, ":": 0b000010000010000,
}


def write_png(path, rows):
    """rows: an array of bytes, height x width, 0 is black."""
    height, width = rows.shape
    lines = b"".join(b"\0" + row.tobytes() for row in rows.astype(np.uint8))

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    path.write_bytes(
        b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 0, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(lines, 6)) + chunk(b"IEND", b"")
    )


def spectrogram(path, sound, rate, marks=(), highest=8000.0, wide=0.005, width=1600, height=480):
    """Dark is strong. marks: (time, name) of the sounds; a line stands where each begins. Over
    the picture runs the shape of the wave. "wide" is the length of the window in seconds: 0.005
    shows the resonances, 0.03 the single harmonics."""
    size = 2048
    window = np.hanning(int(4 * wide * rate) | 1)
    lifted = np.append(sound[0], sound[1:] - 0.95 * sound[:-1])
    padded = np.concatenate((np.zeros(len(window) // 2), lifted, np.zeros(len(window))))
    places = np.linspace(0, len(sound) - 1, width).astype(int)
    pieces = np.array([padded[place:place + len(window)] * window for place in places])
    size = max(size, 1 << int(len(window) - 1).bit_length())
    power = 20.0 * np.log10(np.abs(np.fft.rfft(pieces, size, axis=1)) + 1e-9)
    rows = np.linspace(highest, 0.0, height) / (rate / size)
    picture = power[:, rows.astype(int)].T
    top = np.max(picture)
    picture = np.clip((top - picture) / 55.0, 0.0, 1.0) * 255.0
    for kilo in range(1, int(highest / 1000.0) + 1):
        row = min(int((1.0 - kilo * 1000.0 / highest) * height), height - 1)
        picture[row, ::6] = 128.0
    wave = np.full((90, width), 255.0)
    for column in range(width):
        first = places[column]
        part = sound[first:first + max(len(sound) // width, 1)]
        if len(part):
            low, high = np.min(part), np.max(part)
            wave[int(45 - 44 * high):int(45 - 44 * low) + 1, column] = 60.0
    names = np.full((26, width), 255.0)
    for number, (at, name) in enumerate(marks):
        column = min(int(at * rate / len(sound) * width), width - 1)
        picture[::3, column] = 0.0
        _text(names, name, column + 2, 1 + 12 * (number % 2))
    write_png(path, np.vstack((wave, names, picture)))


def _text(rows, text, column, row):
    for sign in text:
        bits = GLYPHS.get(sign, 0)
        for point in range(15):
            if bits >> (14 - point) & 1:
                y, x = row + 2 * (point // 3), column + 2 * (point % 3)
                rows[y:y + 2, x:x + 2] = 0.0
        column += 8
