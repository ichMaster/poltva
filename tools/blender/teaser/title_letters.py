"""The title of the teaser: six letters cut from old sheet iron by hand and riveted, none of them straight.
Writes teaser/film/title_rust.png (colour, alpha is where iron is) and teaser/film/title_relief.png (red and
green are the slope, blue is how much it shines, alpha is the shadow behind it). teaser/film/title.gdshader
lights them. No font is used: every letter is a list of strips."""

import pathlib
import sys

import numpy as np

HERE = pathlib.Path(__file__).resolve()
sys.path.insert(0, str(HERE.parent.parent / "figures"))
from cloth_texture import save_png  # noqa: E402

SIZE = (2400, 800)
TARGET = HERE.parents[3] / "teaser" / "film"
random = np.random.default_rng(1889)
X, Y = np.meshgrid(np.arange(SIZE[0], dtype=np.float32), np.arange(SIZE[1], dtype=np.float32))


def noise(low, high, steep, tall=1.0):
    """Random waves of low to high turns over the width, about -2 to 2. tall: how much longer its spots are
    than wide."""
    fx = np.fft.fftfreq(SIZE[0]) * SIZE[0]
    fy = np.fft.fftfreq(SIZE[1]) * SIZE[0] * tall
    turns = np.hypot(*np.meshgrid(fx, fy))
    power = np.where((turns >= low) & (turns <= high), np.maximum(turns, 1.0) ** -steep, 0.0)
    field = np.fft.ifft2(np.fft.fft2(random.standard_normal((SIZE[1], SIZE[0]))) * power).real
    return (field / field.std()).astype(np.float32)


def blurred(picture, points):
    fx = np.fft.fftfreq(SIZE[0])
    fy = np.fft.fftfreq(SIZE[1])
    weight = np.exp(-2.0 * (np.pi * points) ** 2 * (fx[None, :] ** 2 + fy[:, None] ** 2))
    return np.fft.ifft2(np.fft.fft2(picture) * weight).real.astype(np.float32)


def smooth(low, high, value):
    t = np.clip((value - low) / (high - low), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def distance(corners, x, y):
    """How far a point is from the edge of the shape, below zero inside."""
    least = np.full(x.shape, 1e9, np.float32)
    inside = np.zeros(x.shape, bool)
    for (ax, ay), (bx, by) in zip(corners, corners[1:] + corners[:1]):
        ex, ey = bx - ax, by - ay
        px, py = x - ax, y - ay
        t = np.clip((px * ex + py * ey) / (ex * ex + ey * ey), 0.0, 1.0)
        least = np.minimum(least, (px - t * ex) ** 2 + (py - t * ey) ** 2)
        crosses = (ay > y) != (by > y)
        if ay != by:
            inside ^= crosses & (x < (bx - ax) * (y - ay) / (by - ay) + ax)
    return np.where(inside, -1.0, 1.0) * np.sqrt(least)


def strip(ax, ay, bx, by, wide, wide_end=None):
    """A strip of iron from a to b, cut by hand: no corner is quite where it should be."""
    wide_end = wide if wide_end is None else wide_end
    along = np.array([bx - ax, by - ay], float)
    along /= np.hypot(*along)
    side = np.array([-along[1], along[0]])
    corners = []
    for at, w, s in (((ax, ay), wide, -1), ((bx, by), wide_end, -1), ((bx, by), wide_end, 1), ((ax, ay), wide, 1)):
        corners.append(np.array(at) + side * s * w * 0.5 + random.uniform(-0.018, 0.018, 2))
    return [corners]


def loop(points, wide):
    """A strip bent round: the points of its middle, closed."""
    middle = np.mean(points, axis=0)
    outer, inner = [], []
    for p in np.array(points, float):
        way = (p - middle) / np.hypot(*(p - middle))
        w = wide * random.uniform(0.9, 1.1)
        outer.append(p + way * w * 0.5 + random.uniform(-0.012, 0.012, 2))
        inner.append(p - way * w * 0.5 + random.uniform(-0.012, 0.012, 2))
    return [outer, inner]


# Every letter in a box one high, y downwards: its width, its strips from the lowest layer up, its rivets.
W = 0.185
LETTERS = [
    (0.74, [strip(0.10, 0.03, 0.12, 1.03, W), strip(0.63, 0.06, 0.61, 0.98, W * 1.05), strip(-0.03, 0.12, 0.79, 0.07, W * 1.02)],
     [(0.09, 0.09), (0.63, 0.10), (0.13, 0.96)]),
    (0.80, [loop([(0.40, 0.09), (0.60, 0.15), (0.715, 0.34), (0.72, 0.64), (0.60, 0.86), (0.39, 0.92), (0.20, 0.85), (0.085, 0.63), (0.10, 0.33), (0.21, 0.15)], W)],
     [(0.52, 0.115), (0.62, 0.17)]),
    (0.80, [strip(0.29, 0.06, 0.24, 0.62, W * 0.95), strip(0.25, 0.53, -0.03, 0.99, W * 0.95, W * 0.8), strip(0.67, 0.04, 0.70, 1.02, W), strip(0.16, 0.09, 0.80, 0.13, W)],
     [(0.26, 0.09), (0.68, 0.12), (0.235, 0.575)]),
    (0.80, [strip(0.39, 0.07, 0.36, 1.03, W * 1.08), strip(-0.03, 0.06, 0.78, 0.14, W * 1.05)],
     [(0.34, 0.08), (0.44, 0.115)]),
    (0.70, [loop([(0.12, 0.10), (0.40, 0.10), (0.53, 0.19), (0.53, 0.35), (0.40, 0.46), (0.12, 0.47)], W * 0.92),
            loop([(0.12, 0.50), (0.44, 0.50), (0.60, 0.61), (0.59, 0.80), (0.45, 0.92), (0.12, 0.92)], W * 0.95),
            strip(0.11, -0.01, 0.09, 1.02, W)],
     [(0.105, 0.09), (0.10, 0.485), (0.095, 0.93)]),
    (0.86, [strip(0.43, 0.02, 0.08, 1.02, W * 0.95, W), strip(0.40, 0.03, 0.80, 0.99, W, W * 1.05), strip(0.14, 0.70, 0.74, 0.66, W * 0.8)],
     [(0.42, 0.10), (0.20, 0.695), (0.68, 0.665)]),
]
# How each hangs: its turn in degrees, how far it has sunk, how large it is.
HANGS = [(-2.6, 6, 1.0), (4.0, -10, 0.97), (-1.4, 14, 1.02), (3.2, -14, 1.05), (-4.6, 10, 0.98), (5.4, 22, 1.03)]
HIGH = 520.0
# How wide they are drawn against the boxes above.
NARROW = 0.86
GAP = 34.0


def build():
    # The edges have been eaten: slow waves, and small bites.
    aside = 3.4 * noise(4, 30, 1.0), 3.4 * noise(4, 30, 1.0)
    bites = 1.5 * noise(30, 260, 1.2)
    pits = noise(20, 420, 1.15)
    spots = noise(6, 90, 1.1)
    large = noise(2, 14, 0.8)
    streaks = noise(20, 400, 0.9, 14.0)

    iron = np.zeros(X.shape, np.float32)
    height = np.zeros(X.shape, np.float32)
    shade = np.ones(X.shape, np.float32)
    edge = np.zeros(X.shape, np.float32)
    total = sum(w * NARROW * HIGH * h[2] for (w, _, _), h in zip(LETTERS, HANGS)) + GAP * (len(LETTERS) - 1)
    left = (SIZE[0] - total) / 2
    layer = 0
    for (wide, strips, rivets), (turn, down, large_by) in zip(LETTERS, HANGS):
        size = HIGH * large_by
        angle = np.radians(turn)
        centre = np.array([left + wide * NARROW * size / 2, SIZE[1] / 2 + down])

        def put(p):
            q = (np.array(p, float) - (wide / 2, 0.5)) * (size * NARROW, size)
            return centre + (q[0] * np.cos(angle) - q[1] * np.sin(angle), q[0] * np.sin(angle) + q[1] * np.cos(angle))

        x0, x1 = int(max(centre[0] - size * 0.8, 0)), int(min(centre[0] + size * 0.8, SIZE[0]))
        part = (slice(None), slice(x0, x1))
        x, y = X[part] + aside[0][part], Y[part] + aside[1][part]
        for shape in strips:
            layer += 1
            far = distance([tuple(put(p)) for p in shape[0]], x, y)
            if len(shape) > 1:
                far = np.maximum(far, -distance([tuple(put(p)) for p in shape[1]], x, y))
            far = far + bites[part] * 1.4 + 9.0 * smooth(1.6, 2.8, spots[part])
            on = smooth(0.8, -0.8, far)
            # What lies below gets no light close to the edge of what lies above.
            under = 1.0 - 0.72 * np.exp(-np.maximum(far, 0.0) / 9.0)
            shade[part] = shade[part] * under * (1 - on) + on
            tilt = random.uniform(-0.02, 0.02, 2)
            face = 14.0 + 5.0 * (layer % 3) + tilt[0] * (x - centre[0]) + tilt[1] * (y - centre[1]) + 7.0 * smooth(0, 9, -far)
            height[part] = height[part] * (1 - on) + face * on
            edge[part] = edge[part] * (1 - on) + np.exp(np.minimum(far, 0.0) / 8.0) * on
            iron[part] = np.maximum(iron[part], on)
        for rivet in rivets:
            at = put(rivet)
            far = np.hypot(X[part] - at[0], Y[part] - at[1]) + 0.8 * bites[part]
            on = smooth(17.5, 15.5, far)
            shade[part] *= 1.0 - 0.6 * np.exp(-np.maximum(far - 16.0, 0.0) / 6.0) * (1 - on)
            height[part] += 14.0 * np.sqrt(np.clip(1.0 - (far / 17.0) ** 2, 0.0, 1.0)) * on
            edge[part] = edge[part] * (1 - 0.7 * on)
        left += wide * NARROW * size + GAP

    # Holes that the rust has eaten through, most of them near an edge.
    holes = smooth(2.45, 2.75, spots + 0.25 * pits + 0.6 * edge)
    iron *= 1.0 - holes
    edge = np.maximum(edge, blurred(holes, 5.0) * 1.4 * (iron > 0))

    rust = 0.40 + 0.20 * large + 0.17 * spots + 0.09 * pits + 0.07 * streaks + 0.42 * np.clip(edge, 0, 1)
    colours = np.array([[0.045, 0.036, 0.034], [0.15, 0.050, 0.022], [0.42, 0.125, 0.032], [0.66, 0.27, 0.075], [0.80, 0.47, 0.20]])
    steps = [-0.05, 0.25, 0.60, 0.98, 1.45]
    colour = np.stack([np.interp(rust, steps, colours[:, k]) for k in range(3)], -1)
    colour *= (0.85 + 0.08 * pits + 0.05 * streaks)[..., None]
    colour *= shade[..., None]
    colour = np.clip(colour, 0.0, 1.0)
    colour = np.where(colour <= 0.0031308, colour * 12.92, 1.055 * np.maximum(colour, 1e-6) ** (1 / 2.4) - 0.055)
    # Behind its edge the picture keeps the colour of the rust, or a dark seam would show.
    paint = np.concatenate([colour, iron[..., None]], -1)

    # Flakes stand up, pits go in.
    height += 1.5 * pits + 3.2 * smooth(0.2, 1.4, spots) + 2.2 * large
    across = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / 2
    down = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / 2
    shine = np.clip(0.75 - 0.9 * smooth(0.1, 0.6, rust), 0.05, 1.0)
    behind = np.roll(iron, (16, -10), (0, 1))
    shadow = np.clip(1.0 * blurred(behind, 13.0) + 0.7 * blurred(behind, 55.0), 0.0, 1.0)
    relief = np.stack([0.5 + np.clip(across / 6.0, -1, 1) * 0.5, 0.5 + np.clip(down / 6.0, -1, 1) * 0.5, shine, shadow], -1)
    for name, picture in (("title_rust", paint), ("title_relief", relief)):
        save_png(TARGET / f"{name}.png", np.round(np.clip(picture, 0, 1) * 255).astype(np.uint8))
        print(f"[teaser] {name}.png")


if __name__ == "__main__":
    build()
