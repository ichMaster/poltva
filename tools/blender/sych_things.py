"""What Sych has with him in his dark corner: sacking on the ground, a crate to sit on, an upturned
crate with his maps, more rolled maps, and an oil lamp that is out. Every object is a thing of its
own around its own origin on the ground; he and the buyer look at each other along z, and the buyer
stands at -z. actors/characters/sych.tscn and level/trade/map_crate.tscn put them together."""

import math
import pathlib
import random
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402
from props import furniture as fu  # noqa: E402
from props.geo import Batch, Frame, box, grid, lathe, lerp, mix, shade, smoothstep, spread, tint, tube  # noqa: E402

HERE = Frame((0.0, 0.0, 0.0))
TAU = math.tau

PAPER = (0.98, 0.94, 0.84)
SACK = (0.66, 0.54, 0.40)
CORD = (0.86, 0.78, 0.62)
THREAD = (0.62, 0.20, 0.14)
TIN = (0.62, 0.58, 0.50)
SOOT = (0.075, 0.068, 0.062)

SEAT_Y = 0.42  # the clip huddle sits this high
CRATE = (0.62, 0.34, 0.42)


def rolled_map(batch, name, a, b, r, tone, rng, layers=True):
    """A roll of paper between the middles of its ends, tied with thread."""
    paper = batch.part(name, "paper")
    colour = shade(PAPER, tone)
    tube(paper, [a, b], r, 12, colour, caps=False)
    tube(paper, [b, a], r * 0.93, 12, shade(colour, 0.42), caps=False)
    if layers:
        # The inner layers of the roll, seen from its ends.
        for start, end in ((a, b), (b, a)):
            tube(paper, [mix(start, end, 0.004), mix(start, end, 0.10)], [r * 0.70, r * 0.62], 10, shade(colour, 0.85), caps=False)
            tube(paper, [mix(start, end, 0.03), mix(start, end, 0.06)], [r * 0.95, 0.001], 10, shade(colour, 0.25), caps=False)
    at = rng.uniform(0.38, 0.62)
    tube(batch.part(name, "rope"), [mix(a, b, at - 0.008), mix(a, b, at + 0.008)], r * 1.05, 10, THREAD, caps=False)


def sacking(batch, name, rng, wide, deep, thick=0.012, folds=0.016):
    """A piece of sacking on the ground, with folds and a ragged edge."""
    ph = [rng.uniform(0, TAU) for _ in range(5)]

    def lies(u, v):
        x, z = (u - 0.5) * wide, (v - 0.5) * deep
        ragged = 0.022 * math.sin(9 * u + ph[0]) * math.sin(7 * v + ph[1])
        edge = min(u, 1 - u, v, 1 - v)
        up = smoothstep(0.0, 0.10, edge)
        fold = max(0.0, math.sin(5.5 * u + 2.2 * v + ph[2])) ** 3 + 0.6 * max(0.0, math.sin(4.0 * v - 3.0 * u + ph[3])) ** 4
        y = (thick + folds * fold) * up - 0.004 * (1 - up)
        tone = 0.72 + 0.22 * math.sin(4 * u + ph[4]) * math.sin(3 * v + ph[0]) - 0.20 * (1 - up) + 0.16 * fold
        return (x + ragged, y, z + 0.8 * ragged), shade(SACK, tone)
    grid(batch.part(name, "sluice_works_sacking"), lies, spread(0, 1, 18), spread(0, 1, 14))


def seat(batch):
    """The crate that he sits on, with a folded sack for a cushion."""
    name, rng = "SychSeat", random.Random(211)
    kit = fu.Kit(batch, name)
    fu.crate(kit, HERE, rng, 0.46, 0.355, 0.33)
    ph = rng.uniform(0, TAU)
    for layer, (wide, deep, low, high) in enumerate(((0.44, 0.32, 0.372, 0.402), (0.39, 0.29, 0.400, SEAT_Y + 0.004))):
        def folded(u, v, wide=wide, deep=deep, low=low, high=high, layer=layer):
            # Over the edge on all sides, so that it has a thickness.
            du, dv = min(u, 1 - u), min(v, 1 - v)
            rim = min(smoothstep(0.0, 0.08, du), smoothstep(0.0, 0.10, dv))
            x, z = (u - 0.5) * wide, (v - 0.5) * deep
            dent = 0.012 * math.exp(-((x / 0.13) ** 2 + (z / 0.11) ** 2))
            y = lerp(low - 0.006, high - dent + 0.004 * math.sin(9 * u + 7 * v + ph + layer), rim)
            return (x, y, z), shade(SACK, (0.62 + 0.30 * rim) * (0.94 + 0.10 * math.sin(6 * u + 3 * layer)))
        grid(batch.part(name, "sluice_works_sacking"), folded, spread(0, 1, 12), spread(0, 1, 10))


def crate(batch):
    """The upturned crate on which he sells, with a cloth over it, a tin for the matches and a stone. The
    sheets of paper lie in the scene, because they show the picture of the map."""
    name, rng = "SychCrate", random.Random(223)
    kit = fu.Kit(batch, name)
    top = fu.crate(kit, HERE, rng, *CRATE)
    ph = rng.uniform(0, TAU)

    def draped(u, v):
        # The cloth hangs down over the side of the buyer and a little over the others.
        x, z = lerp(-0.355, 0.350, u), lerp(-0.40, 0.235, v)
        over = max(0.0, -z - CRATE[2] / 2 - 0.004)
        beside = max(0.0, abs(x) - CRATE[0] / 2 - 0.006)
        ripple = 0.010 * math.sin(17 * u + ph) * smoothstep(0.0, 0.12, over)
        y = top + 0.004 - over * 0.98 - beside * 1.6
        px = math.copysign(min(abs(x), CRATE[0] / 2 + 0.012 + 0.12 * beside), x)
        pz = max(z, -CRATE[2] / 2 - 0.012 - 0.04 * over) - ripple
        hem = 0.012 * math.sin(11 * u + ph) if v < 0.01 else 0.0
        return (px, y + hem, pz), shade(SACK, 0.70 + 0.16 * math.sin(5 * u + ph) * math.sin(4 * v) - 0.9 * over * (0.5 + 0.5 * math.sin(17 * u + ph)))
    grid(batch.part(name, "sluice_works_sacking"), draped, spread(0, 1, 26), spread(0, 1, 18))
    tin = Frame((0.235, top + 0.004, 0.115), 0.3)
    lathe(batch.part(name, "small_things_tin"), tin, [(0.034, 0.0), (0.035, 0.052), (0.037, 0.054), (0.033, 0.054), (0.032, 0.006), (0.0, 0.006)],
          14, TIN)
    stone = Frame((0.165, top + 0.006, -0.125), 0.7)
    lathe(batch.part(name, "paint"), stone, [(0.022, 0.0), (0.031, 0.008), (0.027, 0.020), (0.012, 0.027), (0.0, 0.028)], 9, (0.33, 0.31, 0.28),
          squash=(1.0, 0.72))


def maps(batch):
    """The rolls on the crate and beside it. He takes them along when the water comes."""
    name, rng = "SychMaps", random.Random(227)
    top = CRATE[1] + 0.018 + 0.006
    for x, z, turn, r, length, up, tone in ((-0.20, 0.135, 0.10, 0.026, 0.40, 0.0, 0.86), (-0.17, 0.082, -0.06, 0.023, 0.36, 0.0, 0.74),
                                            (-0.185, 0.108, 0.03, 0.021, 0.42, 0.043, 0.92)):
        half = (length / 2 * math.cos(turn), length / 2 * math.sin(turn))
        rolled_map(batch, name, (x + 0.10 - half[0], top + r + up, z - half[1]), (x + 0.10 + half[0], top + r + up, z + half[1]), r, tone, rng)
    # These lean against the side of the crate.
    for x, z, lean, r, length, tone in ((-0.385, 0.06, 0.055, 0.028, 0.56, 0.80), (-0.392, -0.01, 0.062, 0.024, 0.62, 0.92),
                                        (-0.378, -0.075, 0.048, 0.026, 0.50, 0.70)):
        rolled_map(batch, name, (x, 0.012, z), (x + lean, length, z + 0.02), r, tone, rng)


def lamp(batch):
    """A small oil lamp: a tin tank, a burner and a glass that is black with soot. It does not burn."""
    name = "SychLamp"
    tin = batch.part(name, "small_things_tin")
    lathe(tin, HERE, [(0.052, 0.0), (0.055, 0.006), (0.055, 0.046), (0.046, 0.058), (0.020, 0.064), (0.020, 0.076), (0.028, 0.080),
                      (0.028, 0.090), (0.024, 0.094), (0.0, 0.094)], 18, lambda i, j: shade(TIN, 0.62 + 0.10 * math.sin(2.1 * j + i)))
    lathe(batch.part(name, "paint"), HERE, [(0.023, 0.092), (0.036, 0.112), (0.038, 0.130), (0.027, 0.158), (0.021, 0.186), (0.022, 0.212),
                                            (0.019, 0.212), (0.018, 0.186), (0.0, 0.150)], 16,
          lambda i, j: shade(SOOT, 1.0 + 0.8 * (i < 3)))
    handle = [(0.054 + 0.030 * math.sin(math.pi * t), 0.016 + 0.030 * t, 0.0) for t in spread(0, 1, 8)]
    tube(tin, handle, 0.0035, 5, shade(TIN, 0.55))
    # The knob that turns the wick.
    tube(tin, [(0.0, 0.084, -0.026), (0.0, 0.084, -0.046)], 0.0020, 5, shade(TIN, 0.6))
    tube(tin, [(0.0, 0.084, -0.046), (0.0, 0.084, -0.050)], 0.0085, 10, shade(TIN, 0.8))


def build():
    batch = Batch()
    sacking(batch, "SychRag", random.Random(229), 1.25, 0.95)
    for part in (seat, crate, maps, lamp):
        part(batch)
    batch.build()
    for name, count in sorted(batch.triangles().items()):
        print(f"[poltva] {name}: {count}")
    common.export("sych_things.glb")


common.run(build)
