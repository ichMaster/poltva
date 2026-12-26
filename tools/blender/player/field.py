"""Bodies described by their distance: a function gets points as an array (N, 3) in Godot axes and
gives the distance of each to the surface, below zero inside. Surfaces are taken out of it as
meshes. Lengths are in metres."""

import numpy as np

CHUNK = 400_000


def vec(*values):
    return np.array(values, dtype=np.float64)


def unit(v):
    v = np.asarray(v, dtype=np.float64)
    return v / np.linalg.norm(v, axis=-1, keepdims=True)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def join(a, b, k):
    """The union of two bodies with a rounded seam about k wide."""
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
    return b + (a - b) * h - k * h * (1.0 - h)


def cone(p, a, b, ra, rb):
    """A bar with round ends of the radii ra and rb. The slope of its side is left out of the
    account, which changes nothing at these sizes."""
    ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0.0, 1.0)
    return np.linalg.norm(p - a - t[:, None] * ab, axis=1) - (ra + (rb - ra) * t)


def ellipsoid(p, center, axes, radii):
    """axes holds three unit vectors as rows."""
    q = (p - center) @ np.asarray(axes).T
    k0 = np.linalg.norm(q / radii, axis=1)
    k1 = np.linalg.norm(q / np.square(radii), axis=1)
    return k0 * (k0 - 1.0) / np.maximum(k1, 1e-6)


def box(p, center, axes, half, rounded=0.0):
    q = np.abs((p - center) @ np.asarray(axes).T) - (np.asarray(half) - rounded)
    return np.linalg.norm(np.maximum(q, 0.0), axis=1) + np.minimum(q.max(axis=1), 0.0) - rounded


def oval_cone(p, a, b, side, ra, rb, flat):
    """Like cone(), but its section is an oval: flat is its thickness across "side"."""
    along = unit(b - a)
    side = unit(side - along * (side @ along))
    up = np.cross(along, side)
    length = np.linalg.norm(b - a)
    q = p - a
    t = np.clip((q @ along) / length, 0.0, 1.0)
    r = np.sqrt((q @ side) ** 2 + ((q @ up) / flat) ** 2)
    beyond = np.maximum(np.abs(q @ along - length / 2) - length / 2, 0.0)
    wall = (r - (ra + (rb - ra) * t)) * flat ** 0.5
    return np.where(beyond > 0.0, np.hypot(beyond, np.maximum(wall, 0.0)) + np.minimum(wall, 0.0) * 0.0, wall)


# Noise


_TABLE = np.random.default_rng(1201).permutation(256).astype(np.int64)
_TABLE = np.concatenate([_TABLE, _TABLE, _TABLE])
_VALUES = np.random.default_rng(77).uniform(-1.0, 1.0, 768)


def noise(p, size, seed=0):
    """Smooth noise from -1 to 1 with features of about this size. size may be one per axis."""
    q = np.asarray(p, dtype=np.float64) / size + 91.7 + seed * 13.37
    cell = np.floor(q).astype(np.int64)
    f = q - cell
    f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0)
    cell &= 255
    out = np.zeros(len(q))
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                key = _TABLE[_TABLE[(cell[:, 0] + dx) & 255] + ((cell[:, 1] + dy) & 255)] + ((cell[:, 2] + dz) & 255)
                out += (np.where(dx, f[:, 0], 1 - f[:, 0]) * np.where(dy, f[:, 1], 1 - f[:, 1])
                        * np.where(dz, f[:, 2], 1 - f[:, 2])) * _VALUES[_TABLE[key]]
    return out


def clouds(p, size, seed=0, octaves=3):
    out, strength = 0.0, 1.0
    for octave in range(octaves):
        out = out + strength * noise(p, np.asarray(size) / 2 ** octave, seed + octave * 7)
        strength *= 0.5
    return out / (2.0 - 2.0 ** (1 - octaves))


# Meshes


def sample(body, points):
    return np.concatenate([body(points[i:i + CHUNK]) for i in range(0, len(points), CHUNK)])


def slope(body, points, step=2e-4):
    """The direction away from the body at each point."""
    out = np.zeros_like(points)
    for corner in ((1, -1, -1), (-1, -1, 1), (-1, 1, -1), (1, 1, 1)):
        out += np.array(corner) * sample(body, points + np.array(corner) * step)[:, None]
    return unit(out + 1e-12)


def settle(body, points, rounds=4):
    """Moves points that lie near the surface onto it."""
    for _ in range(rounds):
        points = points - slope(body, points) * np.clip(sample(body, points), -1e-3, 1e-3)[:, None]
    return points


def _values(body, axes, step):
    """The distance at every point of a grid. Where a coarse grid says that the surface is far
    away, its value is good enough."""
    every = 4
    coarse = [axis[::every] for axis in axes]
    points = np.stack(np.meshgrid(*coarse, indexing="ij"), axis=-1).reshape(-1, 3)
    rough = sample(body, points).reshape([len(axis) for axis in coarse])
    places = [np.minimum((np.arange(len(axis)) + every // 2) // every, len(c) - 1) for axis, c in zip(axes, coarse)]
    values = rough[np.ix_(*places)]
    near = np.argwhere(np.abs(values) < every * step * 1.6)
    exact = sample(body, np.stack([axes[i][near[:, i]] for i in range(3)], axis=1))
    values[near[:, 0], near[:, 1], near[:, 2]] = exact
    return values


def surface(body, low, high, step):
    """The surface as vertices and squares, one vertex per cell of a grid ("surface nets")."""
    low = np.asarray(low, dtype=np.float64)
    counts = np.ceil((np.asarray(high) - low) / step).astype(int) + 1
    axes = [low[i] + np.arange(counts[i]) * step for i in range(3)]
    values = _values(body, axes, step)
    inside = values < 0.0
    cells = tuple(c - 1 for c in counts)
    total, crossings = np.zeros(cells + (3,)), np.zeros(cells)
    corners = [(x, y, z) for x in (0, 1) for y in (0, 1) for z in (0, 1)]

    def corner(array, c):
        return array[c[0]:counts[0] - 1 + c[0], c[1]:counts[1] - 1 + c[1], c[2]:counts[2] - 1 + c[2]]

    for a in corners:
        for axis in range(3):
            if a[axis]:
                continue
            b = tuple(1 if i == axis else a[i] for i in range(3))
            va, vb = corner(values, a), corner(values, b)
            cut = corner(inside, a) != corner(inside, b)
            at = np.where(cut, va / np.where(cut, va - vb, 1.0), 0.0)
            for i in range(3):
                total[..., i] += np.where(cut, a[i] + (at if i == axis else 0.0), 0.0)
            crossings += cut
    used = crossings > 0
    index = np.full(cells, -1)
    index[used] = np.arange(used.sum())
    where = np.argwhere(used)
    vertices = low + (where + total[used] / crossings[used][:, None]) * step
    faces = []
    for axis in range(3):
        u, w = (axis + 1) % 3, (axis + 2) % 3
        first = [slice(None)] * 3
        second = [slice(None)] * 3
        first[axis], second[axis] = slice(0, -1), slice(1, None)
        cut = inside[tuple(first)] != inside[tuple(second)]
        at = np.argwhere(cut)
        keep = (at[:, u] > 0) & (at[:, w] > 0) & (at[:, u] < counts[u] - 1) & (at[:, w] < counts[w] - 1)
        at = at[keep]
        quad = []
        for du, dw in ((-1, -1), (0, -1), (0, 0), (-1, 0)):
            c = at.copy()
            c[:, u] += du
            c[:, w] += dw
            quad.append(index[c[:, 0], c[:, 1], c[:, 2]])
        quad = np.stack(quad, axis=1)
        outward = inside[tuple(first)][at[:, 0], at[:, 1], at[:, 2]]
        quad[~outward] = quad[~outward][:, ::-1]
        faces.append(quad)
    return vertices, np.concatenate(faces)
