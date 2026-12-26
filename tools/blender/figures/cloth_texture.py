"""The texture of all cloth, leather, skin and hair of the figures: actors/materials/figure_cloth.png.
Red and green are the slope of small creases, blue is stains and wear, and alpha is the weave with
its slubs. It repeats without a seam in both directions."""

import struct
import zlib

import numpy as np

SIZE = 256
THREADS = 44


def _waves(random, low, high, steep, long=1.0):
    """Noise that repeats: random waves of low to high turns across the picture. long: how many times
    longer than wide its spots are."""
    turns = np.fft.fftfreq(SIZE, 1.0 / SIZE)
    x, y = np.meshgrid(turns, turns)
    far = np.hypot(x, y * long)
    size = np.where((far >= low) & (far <= high), 1.0 / np.maximum(far, 1.0) ** steep, 0.0)
    field = np.fft.ifft2(np.fft.fft2(random.standard_normal((SIZE, SIZE))) * size).real
    return field / field.std()


def _slope(height):
    return (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / 2, (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / 2


def save_png(path, picture):
    """Writes rows of points with three or four numbers up to 255."""
    height, width, layers = picture.shape
    rows = b"".join(b"\0" + row.tobytes() for row in picture)

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    header = struct.pack(">IIBBBBB", width, height, 8, 6 if layers == 4 else 2, 0, 0, 0)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b""))


def write(path):
    random = np.random.default_rng(1889)
    # Soft and longer than they are wide, as cloth falls.
    creases = _waves(random, 2, 10, 1.9, 1.8) + 0.10 * _waves(random, 10, 44, 1.2, 1.3)
    across, up = _slope(creases)
    most = 3.2 * np.hypot(across, up).std()
    stains = np.tanh(0.75 * _waves(random, 1, 40, 1.7)) * 0.5 + 0.5
    y, x = np.mgrid[0:SIZE, 0:SIZE] / SIZE
    uneven = 0.35 * _waves(random, 2, 30, 1.0)
    warp = np.cos(2 * np.pi * THREADS * x + uneven)
    weft = np.cos(2 * np.pi * THREADS * y + np.roll(uneven, 40, 0))
    over = np.where(warp * weft > 0, warp ** 2, weft ** 2)
    weave = 0.5 + 0.20 * (over - 0.5) * 2 + 0.12 * _waves(random, 20, 110, 0.6)
    layers = [across / most * 0.5 + 0.5, up / most * 0.5 + 0.5, stains, weave]
    picture = np.clip(np.rint(np.stack(layers, axis=2) * 255), 0, 255).astype(np.uint8)
    save_png(path, picture)
