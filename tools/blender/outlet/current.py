"""How the water of the canal runs to the outlet and into it, as a table for shaders/water.gdshader.

The water flows like a liquid without friction between the walls: evenly down the canal, then
aside, faster and faster, through the mouth and along the drain. For every corner of the mesh of
the water the table says on which line along the canal the water that is there now has come, and
how far it would be along the canal if it had gone straight on in the same time. The shader takes
its ripples, foam and rubbish from there, so they follow the bend."""

import numpy as np

CELL = 0.1                   # of the grid on which the flow is worked out
STILL = 0.5                  # nowhere slower than this share of the current of the canal
FASTEST = 2.0                # the drain is narrow, but its water is not shown faster than this
LATEST = 6.0                 # what comes later than so many metres comes from the still corners
CALM = (0.55, 0.2)           # shares of the current between which the water comes to rest
STRIDE = 0.04                # metres of one step back along a line of the flow
NEAR = 0.55                  # a corner in a wall goes on from the water so near to it


def flow(inside, spacing, inflow, outflow):
    """The velocity in every cell of a grid (x, z) of water, by its potential. `inflow` and
    `outflow` are the cells with a fixed potential."""
    index = -np.ones(inside.shape, dtype=int)
    index[inside] = np.arange(inside.sum())
    pairs = []
    for axis in (0, 1):
        a = np.moveaxis(index, axis, 0)
        low, high = a[:-1].ravel(), a[1:].ravel()
        joined = (low >= 0) & (high >= 0)
        pairs.append((low[joined], high[joined]))
    low = np.concatenate([p[0] for p in pairs])
    high = np.concatenate([p[1] for p in pairs])
    count = int(inside.sum())
    fixed = np.zeros(count, dtype=bool)
    potential = np.zeros(count)
    fixed[index[inflow & inside]] = fixed[index[outflow & inside]] = True
    potential[index[outflow & inside]] = 1.0

    def spread(values):
        """What flows out of each cell to its neighbours."""
        difference = values[low] - values[high]
        return np.bincount(low, difference, count) - np.bincount(high, difference, count)

    # Conjugate gradients on the cells whose potential is free.
    rest = np.where(fixed, 0.0, -spread(potential))
    way, change = rest.copy(), np.zeros(count)
    size = rest @ rest
    for _ in range(4000):
        if size < 1e-18:
            break
        spreading = np.where(fixed, 0.0, spread(way))
        step = size / (way @ spreading)
        change += step * way
        rest -= step * spreading
        size, before = rest @ rest, size
        way = rest + way * (size / before)
    potential += change

    field = np.full(inside.shape, np.nan)
    field[inside] = potential
    velocity = np.zeros((*inside.shape, 2))
    for axis in (0, 1):
        f = np.moveaxis(field, axis, 0)
        ahead = np.zeros_like(f)
        ahead[:-1] = np.nan_to_num(f[1:] - f[:-1]) / spacing
        behind = np.zeros_like(f)
        behind[1:] = ahead[:-1]
        # Nothing flows through a wall, so there the mean of both sides is half as much.
        velocity[..., axis] = np.moveaxis((ahead + behind) / 2, 0, axis)
    return velocity


class Current:
    """The canal from `start_z` to its end wall, x from -half to half, and a drain whose middle runs
    through `path`, rows of (x, z), from the wall at x = -half on. `drain_half` is half its width."""

    def __init__(self, half, start_z, end_z, path, drain_half):
        self.half, self.start_z = half, start_z
        self.path, self.drain_half = np.asarray(path, dtype=float), drain_half
        self.corner = np.array([self.path[:, 0].min() - drain_half - 0.5, start_z])
        far = np.array([half, max(end_z, self.path[:, 1].max() + drain_half) + 0.5])
        shape = np.round((far - self.corner) / CELL).astype(int)
        self.x = self.corner[0] + (np.arange(shape[0]) + 0.5) * CELL
        self.z = self.corner[1] + (np.arange(shape[1]) + 0.5) * CELL
        x, z = np.meshgrid(self.x, self.z, indexing="ij")
        canal = (abs(x) < half) & (z < end_z)
        along, aside = self.on_path(np.stack([x, z], axis=-1))
        drain = (x < -half) & (aside < drain_half) & (along < self.length)
        self.inside = canal | drain
        velocity = flow(self.inside, CELL, canal & (z < start_z + CELL), drain & (along > self.length - CELL))
        speed = np.linalg.norm(velocity, axis=-1)
        middle = speed[(abs(x) < half * 0.8) & (abs(z - start_z - 1.0) < CELL)].mean()
        self.way = velocity / np.maximum(speed, 1e-12)[..., None]
        self.speed = np.clip(speed / middle, STILL, FASTEST)
        self.places = np.stack([x, z], axis=-1)[self.inside]
        self.lines = self._trace(self.places)
        self.ways = self.way[self.inside]
        rest = np.clip((CALM[0] - speed / middle) / (CALM[0] - CALM[1]), 0.0, 1.0)
        self.calm = (rest * rest * (3 - 2 * rest))[self.inside]

    @property
    def length(self):
        return float(np.linalg.norm(np.diff(self.path, axis=0), axis=1).sum())

    def on_path(self, places):
        """How far along the middle of the drain places lie, and how far aside of it."""
        best = np.full(places.shape[:-1], np.inf)
        along = np.zeros(places.shape[:-1])
        done = 0.0
        for a, b in zip(self.path, self.path[1:]):
            length = float(np.linalg.norm(b - a))
            t = np.clip((places - a) @ (b - a) / length ** 2, 0.0, 1.0)
            away = np.linalg.norm(places - a - t[..., None] * (b - a), axis=-1)
            nearer = away < best
            along = np.where(nearer, done + t * length, along)
            best = np.minimum(best, away)
            done += length
        return along, best

    def _at(self, places):
        """Direction and speed at places, from the cells around them."""
        q = (places - self.corner) / CELL - 0.5
        low = np.floor(q).astype(int)
        part = q - low
        way, speed, weight = np.zeros_like(places), np.zeros(len(places)), np.zeros(len(places))
        for i in (0, 1):
            for j in (0, 1):
                cell = np.clip(low + (i, j), 0, np.array(self.inside.shape) - 1)
                w = abs(1 - i - part[:, 0]) * abs(1 - j - part[:, 1]) * self.inside[cell[:, 0], cell[:, 1]]
                way += self.way[cell[:, 0], cell[:, 1]] * w[:, None]
                speed += self.speed[cell[:, 0], cell[:, 1]] * w
                weight += w
        weight = np.maximum(weight, 1e-9)
        return way / np.maximum(np.linalg.norm(way, axis=1, keepdims=True), 1e-9), np.maximum(speed / weight, STILL)

    def _trace(self, places):
        """Goes back from places to the beginning of the canal. Rows of x there, and z at which the
        water would be had it not turned aside."""
        at, late = places.copy(), np.zeros(len(places))
        for _ in range(int(40.0 / STRIDE)):
            going = at[:, 1] > self.start_z + CELL
            if not going.any():
                break
            way, speed = self._at(at)
            middle, speed = self._at(at - way * STRIDE / 2)
            step = STRIDE * going
            at -= middle * step[:, None]
            late += step / speed
        behind = at[:, 1] + late - places[:, 1]
        # Along the walls of a still corner the water takes for ever.
        behind = np.where(behind > 0, LATEST * (1 - np.exp(-behind / LATEST)), behind)
        return np.stack([at[:, 0], places[:, 1] + behind], axis=1)

    def at_corner(self, place):
        """The line of a corner of the mesh, the direction of its water, and how calm it is, 0 to 1. In
        a wall it is what the water beside the wall would have there."""
        away = np.linalg.norm(self.places - place, axis=1)
        nearest = self.places[np.argmin(away)]
        close = np.linalg.norm(self.places - nearest, axis=1) < NEAR
        near, lines = self.places[close] - place, self.lines[close]
        # A plane through the lines of the cells close by, those at the corner before the others.
        weight = np.exp(-(np.linalg.norm(near, axis=1) - away.min()) / 0.15)[:, None]
        system = np.concatenate([np.ones((len(near), 1)), near], axis=1)
        fitted = np.linalg.lstsq(system * weight, lines * weight, rcond=None)[0]
        way = (self.ways[close] * weight).sum(axis=0)
        calm = float((self.calm[close] * weight[:, 0]).sum() / weight.sum())
        return fitted[0], way / max(np.linalg.norm(way), 1e-9), calm
