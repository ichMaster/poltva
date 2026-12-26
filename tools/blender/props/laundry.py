"""Washing on ropes across the opening over the canal and between the tiers and the walls."""

import math
import random

import common

from . import cloth, furniture as fu
from .geo import Frame, lerp, norm, shade, sub, tube
from .homes import chunk_of

TIERS = common.LAYOUT["tiers"]
INNER = TIERS["inner_x"]
WALL = common.LAYOUT["hall"]["width"] / 2

# Ropes over the canal: tier whose people hung it, z on the left, z on the right.
# None of them comes near the bridges at z = -11 and 11.
CANAL = [(1, 16.6, 17.3), (1, 7.6, 7.1), (1, 3.3, 3.9), (1, -2.2, -2.8), (1, -6.9, -6.3), (1, -14.6, -14.2), (1, -17.8, -17.8),
         (2, 8.6, 9.2), (2, 5.1, 5.1), (2, 0.4, -0.3), (2, -4.8, -4.2), (2, -8.8, -8.4), (2, -16.4, -17.0),
         (3, 17.6, 17.2), (3, 6.2, 6.9), (3, 1.9, 1.3), (3, -7.3, -7.9), (3, -13.4, -13.9)]
# Ropes from the outer edge of a tier to the wall: side, height, z at the tier, z at the wall.
QUAY = [(1, 5.15, 11.6, 12.6), (1, 5.2, -5.6, -4.8), (1, 8.3, 1.4, 2.2), (-1, 5.15, 3.6, 4.4), (-1, 5.2, -9.6, -10.4), (-1, 8.3, -14.2, -13.4)]


def build(batch):
    rng = random.Random(77)
    for tier, z0, z1 in CANAL:
        deck = TIERS["deck_y"][tier - 1]
        if tier < 3:
            under = TIERS["deck_y"][tier] - TIERS["deck_thickness"]
            ya, yb = under - rng.uniform(0.06, 0.3), under - rng.uniform(0.06, 0.3)
        else:
            ya, yb = deck + rng.uniform(2.1, 2.5), deck + rng.uniform(2.1, 2.5)
        kit = fu.Kit(batch, f"Laundry_{tier}_{chunk_of(z0)}")
        a, b = (-INNER - 0.03, ya, z0), (INNER + 0.03, yb, z1)
        for p, side in ((a, -1), (b, 1)):
            _support(kit, rng, p, side, deck if tier == 3 else TIERS["deck_y"][tier], tier == 3)
        line(kit, rng, a, b, 0.10, 0.90)
    for side, y, z0, z1 in QUAY:
        kit = fu.Kit(batch, f"Laundry_{1 if y < 6 else 2}_{chunk_of(z0)}")
        a, b = (side * (TIERS["outer_x"] + 0.03), y, z0), (side * (WALL + 0.02), y + 0.25, z1)
        deck = TIERS["deck_y"][1 if y < 6 else 2]
        _support(kit, rng, a, -side, deck, False)
        tube(kit("iron"), [(side * (WALL + 0.03), y + 0.25, z1), (side * (WALL - 0.05), y + 0.25, z1), (side * (WALL - 0.05), y + 0.29, z1)], 0.008, 4, fu.iron(rng))
        line(kit, rng, a, (side * (WALL - 0.05), y + 0.25, z1), 0.08, 0.90)


def _support(kit, rng, p, side, deck, standing):
    """A pole standing at the edge of the deck, or a peg nailed to the edge of the deck above."""
    c = fu.wood(rng)
    if standing:
        tube(kit("wood"), [(p[0], deck - 0.13, p[2]), (p[0], p[1] + 0.12, p[2])], 0.026, 6, c)
    else:
        tube(kit("wood"), [(p[0], p[1] - 0.05, p[2]), (p[0], deck - 0.04, p[2])], 0.018, 5, c)


def line(kit, rng, a, b, t0, t1):
    """A rope between two places with washing on it, from the share t0 of its length to t1."""
    at = fu.hanging_line(kit, a, b, rng, rng.uniform(0.08, 0.16), 0.008, 10)
    length = sum((x - y) ** 2 for x, y in zip(a, b)) ** 0.5
    along = norm(sub(b, a))
    normal = norm((-along[2], 0.0, along[0]))
    yaw = math.atan2(-along[2], along[0])
    x, end = t0 * length + rng.uniform(0, 0.25), t1 * length
    wooden = []
    while True:
        kind = rng.choices(("sheet", "shirt", "trousers", "coat", "towel", "small"), (3, 4, 3, 1, 2, 2))[0]
        width = {"sheet": rng.uniform(1.0, 1.35), "shirt": 0.62, "trousers": 0.46, "coat": 0.72, "towel": rng.uniform(0.35, 0.5), "small": 0.42}[kind]
        if x + width > end:
            if x + 0.45 > end:
                break
            kind, width = "small", 0.42
        s0, s1 = x / length, (x + width) / length
        colour = cloth.pick(rng, cloth.LINEN)
        p = at((s0 + s1) / 2)
        f = Frame(p, yaw + rng.uniform(-0.12, 0.12) + (math.pi if rng.random() < 0.5 else 0))
        if kind == "sheet":
            drop = rng.uniform(0.75, 1.1)
            cloth.sheet(kit("laundry"), rng, at, s0, s1, normal, drop, drop * rng.uniform(0.35, 0.95), colour)
        elif kind == "towel":
            cloth.sheet(kit("laundry"), rng, at, s0, s1, normal, rng.uniform(0.4, 0.6), rng.uniform(0.2, 0.4), colour, 8, 3)
        elif kind == "shirt":
            cloth.shirt(kit("laundry"), f, rng, colour, rng.uniform(0.85, 1.1), rng.random() < 0.5)
        elif kind == "small":
            cloth.shirt(kit("laundry"), f, rng, colour, rng.uniform(0.5, 0.65), rng.random() < 0.5)
        elif kind == "trousers":
            cloth.trousers(kit("laundry"), f, rng, shade(colour, rng.uniform(0.45, 0.8)), rng.uniform(0.85, 1.05))
        else:
            cloth.coat(kit("raincoat"), Frame((p[0], p[1] - 0.05, p[2]), f.yaw), rng, cloth.pick(rng, cloth.RAINCOAT), 0.95)
        if kind not in ("sheet", "towel"):
            reach = {"shirt": 0.2, "small": 0.11, "trousers": 0.13, "coat": 0.07}[kind] / length
            wooden += [at((s0 + s1) / 2 - reach), at((s0 + s1) / 2 + reach)]
        else:
            wooden += [at(lerp(s0, s1, 0.08)), at(lerp(s0, s1, 0.92))]
        x += width + rng.uniform(0.04, 0.35)
    cloth.pegs(kit("wood"), wooden, fu.wood(rng))

