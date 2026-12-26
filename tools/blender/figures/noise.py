"""Even noise in three dimensions for folds, strands and worn edges, the same in every build."""

import numpy as np


def _hash(cell, seed):
    x, y, z = (cell[:, i].astype(np.int64) for i in range(3))
    n = (x * 374761393 + y * 668265263 + z * 2147483647 + seed * 1274126177) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1103515245) & 0xFFFFFFFF
    n = ((n ^ (n >> 16)) * 1597334677) & 0xFFFFFFFF
    return ((n ^ (n >> 15)) & 0xFFFFFF) / 0xFFFFFF


def noise(p, seed=0):
    """From -1 to 1 with features about one unit wide. p are rows of three numbers."""
    p = np.asarray(p, dtype=float)
    cell = np.floor(p)
    t = p - cell
    t = t * t * t * (t * (t * 6 - 15) + 10)
    result = np.zeros(len(p))
    for corner in np.ndindex(2, 2, 2):
        corner = np.array(corner)
        weight = np.prod(np.where(corner, t, 1.0 - t), axis=1)
        result += weight * _hash(cell + corner, seed)
    return result * 2.0 - 1.0


def ridged(p, seed=0):
    """From 0 to 1: sharp crests with wide hollows between them, as folds of heavy cloth."""
    return (1.0 - np.abs(noise(p, seed))) ** 2


def step(low, high, value):
    """From 0 to 1, soft at both ends."""
    t = np.clip((value - low) / (high - low), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)
