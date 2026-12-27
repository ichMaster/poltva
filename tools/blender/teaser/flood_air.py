"""blender -b --factory-startup -P tools/blender/teaser/flood_air.py -- <folder of a flood> [drops in a frame] [clouds in a frame] [smooth]
Gives the frames of a flood (flood_solver.export) what flies over the water: drops and mist. The solver knows far
too few drops. Here they leave the water wherever it is torn and fast, with its speed and some of their own, and
then only fall: each keeps its size and its way from picture to picture. Can be run again with other numbers.
The last number says how much the surface of the water itself is smoothed; that is done only once."""

import glob
import math
import os
import struct
import sys
import zlib

import numpy as np

FPS = 30
SPEED_RANGE = 24.0
HEAD = struct.Struct("<6I6f")
UP = np.array([0.0, 1.0, 0.0])
# So many square metres of torn water throw the whole number of drops and clouds.
WHOLE_M2 = 40.0
CRUMB_M2 = 1.6
# So many small clouds for each large one.
SMALL_CLOUDS = 5
# What stands out so far is a whole crest.
CREST_M = 0.05
FINGER_M = 0.07
FRONT = 0.4


class Drops:
    def __init__(self, rate, seed, most=36000):
        self.rate, self.most = rate, most
        self.rng = np.random.default_rng(seed)
        self.at, self.move = np.zeros((0, 3)), np.zeros((0, 3))
        self.age, self.life, self.lot = np.zeros(0), np.zeros(0), np.zeros(0)

    def step(self, place, move, normals, weight, dt):
        self.move -= UP * 9.8 * dt
        self.move *= math.exp(-0.35 * dt)
        self.at = self.at + self.move * dt
        self.age = self.age + dt
        keep = self.age < self.life
        parts = [[a[keep] for a in (self.at, self.move, self.age, self.life, self.lot)]]
        total = weight.sum() if len(weight) else 0.0
        # A calm water throws nothing, a small torn piece little.
        count = int(self.rate * min(total / WHOLE_M2, 1.0))
        if count > 0:
            picked = np.searchsorted(np.cumsum(weight), self.rng.random(count) * total).clip(0, len(place) - 1)
            fast = np.linalg.norm(move[picked], axis=1)[:, None]
            # They come in bunches: neighbours fly alike.
            bunch = np.sin(place[picked] * 5.1 + 3.0) + np.sin(place[picked][:, [1, 2, 0]] * 3.3)
            own = self.rng.normal(0, 0.055, (count, 3)) * fast + bunch * 0.035 * fast
            own += normals[picked] * self.rng.random((count, 1)) ** 2 * (0.5 + 0.22 * fast)
            parts.append([place[picked] + self.rng.normal(0, 0.03, (count, 3)) + move[picked] * dt * self.rng.random((count, 1)),
                          move[picked] + own, np.zeros(count), self.rng.uniform(0.25, 1.1, count), self.rng.random(count)])
        self.at, self.move, self.age, self.life, self.lot = (np.concatenate([p[k] for p in parts])[-self.most:] for k in range(5))

    def rows(self):
        """A row of a MultiMesh: the lines of its transform, then the velocity and the lot of the drop."""
        out = np.zeros((len(self.at), 16), np.float32)
        out[:, [0, 5, 10]] = 1.0
        out[:, [3, 7, 11]] = np.round(self.at * 500.0) / 500.0
        out[:, 12:15] = np.round(self.move * 20.0) / 20.0
        out[:, 15] = np.round(self.lot * np.clip((self.life - self.age) / 0.25, 0.0, 1.0) * 200.0) / 200.0
        return out


class Mist:
    """Clouds of the finest drops. They leave the water with its speed, slow down in the air and grow. Most are
    small and gone at once, the torn edge of the water; a few are large and stay."""

    def __init__(self, rate, seed):
        self.rate = rate
        self.rng = np.random.default_rng(seed)
        self.at, self.move = np.zeros((0, 3)), np.zeros((0, 3))
        self.age, self.life, self.lot, self.size = (np.zeros(0) for _ in range(4))

    def step(self, place, move, normals, weight, dt):
        # The small ones fall like drops, the large ones hang in the air.
        falls = np.clip(1.0 - self.size, 0.0, 1.0)[:, None]
        self.move = self.move * np.exp(-(0.6 + 1.6 * (1.0 - falls)) * dt) - UP * 9.8 * 0.75 * falls * dt
        self.at = self.at + self.move * dt
        self.age = self.age + dt
        keep = self.age < self.life
        parts = [[a[keep] for a in (self.at, self.move, self.age, self.life, self.lot, self.size)]]
        total = weight.sum() if len(weight) else 0.0
        for rate, life_s, size in ((self.rate, 1.3, 1.0), (self.rate * SMALL_CLOUDS, 0.55, 0.3)):
            count = int(rate * min(total / WHOLE_M2, 1.0))
            if count > 0:
                picked = np.searchsorted(np.cumsum(weight), self.rng.random(count) * total).clip(0, len(place) - 1)
                fast = np.linalg.norm(move[picked], axis=1)[:, None]
                own = normals[picked] * (0.4 + 0.10 * fast) + self.rng.normal(0, 0.05, (count, 3)) * fast
                parts.append([place[picked] + self.rng.normal(0, 0.12 * size, (count, 3)) + normals[picked] * 0.08 * size, move[picked] * (1.0 - 0.15 * size) + own,
                              np.zeros(count), life_s * self.rng.uniform(0.6, 1.0, count), self.rng.random(count), np.full(count, size)])
        self.at, self.move, self.age, self.life, self.lot, self.size = (np.concatenate([p[k] for p in parts]) for k in range(6))

    def rows(self):
        """A row of a MultiMesh. The velocity lies in the first column of the transform, which the shader does not
        need, then come age from 0 to 1, chance, size and life."""
        out = np.zeros((len(self.at), 16), np.float32)
        out[:, [5, 10]] = 1.0
        out[:, [0, 4, 8]] = np.round(self.move * 20.0) / 20.0
        out[:, [3, 7, 11]] = np.round(self.at * 500.0) / 500.0
        out[:, 12] = self.age / self.life
        out[:, 13] = np.round(self.lot * 200.0) / 200.0
        out[:, 14] = self.size
        out[:, 15] = np.round(self.life * 200.0) / 200.0
        return out


class Smoothing:
    """Means over the neighbours in the mesh. The solver leaves the surface rough by about a cell, and rough
    water looks like crumpled paper."""

    def __init__(self, tris, corners):
        self.of, self.by = np.concatenate([tris[:, 0], tris[:, 1], tris[:, 2]]), np.concatenate([tris[:, 1], tris[:, 2], tris[:, 0]])
        self.many = np.maximum(np.bincount(self.of, minlength=corners), 1)[:, None]

    def mean(self, x):
        return np.stack([np.bincount(self.of, weights=x[self.by, k], minlength=len(x)) for k in range(x.shape[1])], 1) / self.many

    def rounds(self, x, rounds, share=0.5):
        for _ in range(rounds):
            x = x + (self.mean(x) - x) * share
        return x

    def shape(self, v, rounds):
        """Every second step goes back out, so that the water does not lose its size (Taubin)."""
        for _ in range(rounds):
            v = v + (self.mean(v) - v) * 0.6
            v = v - (self.mean(v) - v) * 0.63
        return v


def normals_of(v, tris):
    a, b, c = (v[tris[:, k]] for k in range(3))
    face = np.cross(b - a, c - a)
    out = np.stack([sum(np.bincount(tris[:, k], weights=face[:, q], minlength=len(v)) for k in range(3)) for q in range(3)], 1)
    return out / np.maximum(np.linalg.norm(out, axis=1), 1e-9)[:, None]


def smooth_water(v, turned, moved, tris, rounds):
    """The surface without its roughness, and the foam only where the water has a crest or an edge."""
    over = Smoothing(tris, len(v))
    v = over.shape(v.astype(np.float64), rounds)
    n = normals_of(v, tris)
    old = turned[:, :3] / 127.0
    if (n * old).sum(1).mean() < 0.0:
        n = -n
    n = over.rounds(n, 6)
    n /= np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]
    foam = turned[:, 3:] / 127.0
    foam = np.clip(over.rounds(foam * (0.30 + 0.70 * crests(stands_out(v, n, over))[:, None]), 5), 0.0, 1.0)
    turned = np.concatenate([np.round(n * 127.0), np.round(foam * 127.0)], 1).astype(np.int8)
    moved = np.round(over.rounds(moved.astype(np.float64), 4)).astype(np.int8)
    return (np.round(v * 512.0) / 512.0).astype(np.float32), turned, moved


def stands_out(v, n, over):
    """How many metres a corner stands out of the water around it."""
    return ((v - over.rounds(v, 24)) * n).sum(1)


def crests(out):
    return np.clip(out / CREST_M, 0.0, 1.0)


def fingers(out):
    """Thin arms of water. Air tears them, so they count as foam."""
    return np.clip((out - FINGER_M) / FINGER_M, 0.0, 1.0)


def without_crumbs(v, tris, least_m2):
    """Which corners belong to pieces of the surface that are larger than this. Single drops of the solver look
    like stones; the drops from here take their place."""
    label = np.arange(len(v))
    while True:
        # The corners of a triangle belong together, and so do all that carry their labels.
        found = label[tris]
        least = found.min(1)
        open_ = (found != least[:, None]).any(1)
        if not open_.any():
            break
        for k in range(3):
            np.minimum.at(label, found[open_, k], least[open_])
        while not np.array_equal(label, label[label]):
            label = label[label]
    a, b, c = (v[tris[:, k]] for k in range(3))
    area = np.bincount(label[tris[:, 0]], weights=0.5 * np.linalg.norm(np.cross(b - a, c - a), axis=1), minlength=len(v))
    return area[label] > least_m2


def spread(v, weight, cell_m=0.6):
    """The same weight in all, but less of it where it is dense: otherwise one splash gets most of the clouds."""
    cells = np.floor(v / cell_m).astype(np.int64)
    _, where = np.unique(cells @ np.array([1, 4096, 4096 * 4096]), return_inverse=True)
    dense = np.bincount(where, weights=weight)[where]
    out = weight / np.maximum(dense, 1e-6) ** 0.65
    return out * weight.sum() / max(out.sum(), 1e-9)


def fill(folder, drops=1500, mist=110, smooth=0, seed=9):
    # Smoothing cannot be taken back, so it is done once. This file remembers it.
    done = os.path.join(folder, "smooth")
    if smooth and os.path.exists(done):
        smooth = 0
    flying, clouds = Drops(drops, seed), Mist(mist, seed + 1)
    for path in sorted(glob.glob(os.path.join(folder, "*.flood"))):
        with open(path, "rb") as file:
            corners, triangles, had_drops, had_clouds, boards, _, *box = HEAD.unpack(file.read(HEAD.size))
            body = zlib.decompress(file.read())
        at = corners * 20 + triangles * 12
        carried = body[at + (had_drops + had_clouds) * 64:]
        v = np.frombuffer(body, np.float32, corners * 3).reshape(-1, 3)
        turned, moved = (np.frombuffer(body, np.int8, corners * 4, corners * q).reshape(-1, 4) for q in (12, 16))
        tris = np.frombuffer(body, np.int32, triangles * 3, corners * 20).reshape(-1, 3)
        if corners:
            keep = without_crumbs(v, tris, CRUMB_M2)
            place = np.cumsum(keep) - 1
            v, turned, moved, tris = v[keep], turned[keep], moved[keep], place[tris[keep[tris[:, 0]]]].astype(np.int32)
            corners, triangles = len(v), len(tris)
            if smooth:
                v, turned, moved = smooth_water(v, turned, moved, tris, smooth)
        out = np.zeros(0)
        if corners:
            out = stands_out(v.astype(np.float64), turned[:, :3] / 127.0, Smoothing(tris, corners))
            turned = turned.copy()
            turned[:, 3] = np.maximum(turned[:, 3], np.round(fingers(out) * 127.0))
        water = v.tobytes() + turned.tobytes() + moved.tobytes() + tris.tobytes()
        turned, speed = turned / 127.0, moved[:, :3] / 127.0 * SPEED_RANGE
        weight = np.clip((turned[:, 3] - 0.2) / 0.4, 0.0, 1.0) * np.clip(np.linalg.norm(speed, axis=1) / 6.0, 0.0, 1.0)
        if corners:
            a, b, c = (v[tris[:, k]] for k in range(3))
            area_m2 = 0.5 * np.linalg.norm(np.cross(b - a, c - a), axis=1).sum() / corners
            # Drops and clouds leave the crests, not the flat water.
            weight *= 0.08 + 0.92 * crests(out)
            weight *= area_m2
            # The front of the wave throws spray before itself, crest or not.
            pace = np.linalg.norm(speed, axis=1)
            ahead = (turned[:, :3] * speed).sum(1) / np.maximum(pace, 0.1)
            weight = np.maximum(weight, FRONT * np.clip(ahead, 0.0, 1.0) * np.clip((pace - 4.0) / 6.0, 0.0, 1.0) * area_m2)
            weight = spread(v, weight)
        flying.step(v, speed, turned[:, :3], weight, 1.0 / FPS)
        clouds.step(v, speed, turned[:, :3], weight, 1.0 / FPS)
        a, b = flying.rows(), clouds.rows()
        body = water + a.tobytes() + b.tobytes() + carried
        with open(path + ".part", "wb") as file:
            file.write(HEAD.pack(corners, triangles, len(a), len(b), boards, len(body), *box) + zlib.compress(body, 3))
        os.replace(path + ".part", path)
    if smooth:
        with open(done, "w") as file:
            file.write("%d\n" % smooth)
    print("%s: %d drops and %d clouds at the end" % (folder, len(a), len(b)), flush=True)


if __name__ == "__main__":
    words = sys.argv[sys.argv.index("--") + 1:]
    fill(words[0], *[int(w) for w in words[1:]])
