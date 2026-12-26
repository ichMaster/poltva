"""Simple household things. Each function takes a kit, a frame standing on the floor and a random source."""

import math

from . import cloth
from .geo import Frame, beam, box, disc, grid, lathe, lerp, rope, shade, spread, tint, tube

SOFT = ("sailcloth", "raincoat", "laundry")
OLD_WOOD = [(0.92, 0.86, 0.78), (0.78, 0.72, 0.66), (0.66, 0.60, 0.54), (0.84, 0.74, 0.60), (0.72, 0.70, 0.68)]
IRON = [(0.80, 0.76, 0.72), (0.62, 0.60, 0.60), (0.72, 0.60, 0.50)]
ROPE = [(0.86, 0.78, 0.62), (0.70, 0.62, 0.50), (0.58, 0.52, 0.44)]


class Kit:
    """Gives the mesh part for a material. Cloth goes to its own object."""

    def __init__(self, batch, hard, soft=None):
        self.batch, self.hard, self.soft = batch, hard, soft or hard

    def __call__(self, material):
        return self.batch.part(self.soft if material in SOFT else self.hard, material)


def wood(rng):
    return tint(rng, rng.choice(OLD_WOOD), 0.10)


def iron(rng):
    return tint(rng, rng.choice(IRON), 0.08)


def cord(rng):
    return tint(rng, rng.choice(ROPE), 0.08)


def crate(kit, frame, rng, sx=0.5, sy=0.32, sz=0.36, lid=True):
    """A crate of slats. An open one shows its corner posts."""
    part, base, t = kit("wood"), wood(rng), 0.018
    if not lid:
        for x in (-1, 1):
            for z in (-1, 1):
                box(part, frame, (x * (sx / 2 - 0.036), sy / 2, z * (sz / 2 - 0.036)), (0.035, sy, 0.035), shade(base, 0.8))
    rows = max(2, round(sy / 0.15))
    h, gap = sy / rows, 0.005 if lid else 0.018
    for r in range(rows):
        y = (r + 0.5) * h
        for z in (-1, 1):
            box(part, frame, (0, y, z * (sz / 2 - t / 2)), (sx, h - gap, t), tint(rng, base, 0.08), hide=() if not lid else ("-z",) if z > 0 else ("+z",))
        for x in (-1, 1):
            box(part, frame, (x * (sx / 2 - t / 2), y, 0), (t, h - gap, sz - 2 * t - 0.002), tint(rng, base, 0.08),
                hide=("-z", "+z") if not lid else ("-z", "+z", "-x" if x > 0 else "+x"))
    top = sy + 0.009 if lid else 0.012
    n = max(2, round(sz / 0.13))
    for i in range(n):
        box(part, frame, (0, top, (i + 0.5) * sz / n - sz / 2), (sx + 0.01 if lid else sx - 0.05, 0.018, sz / n - 0.008),
            tint(rng, base, 0.10), hide=("-y",))
    return sy + 0.018


def stool(kit, frame, rng, h=0.44):
    part, c = kit("wood"), wood(rng)
    box(part, frame, (0, h - 0.018, 0), (0.34, 0.036, 0.28), c)
    for x in (-1, 1):
        for z in (-1, 1):
            beam(part, frame(x * 0.16, 0, z * 0.13), frame(x * 0.12, h - 0.036, z * 0.09), 0.034, 0.034, shade(c, 0.85), ends=False)
    for z in (-1, 1):
        beam(part, frame(-0.14, 0.17, z * 0.11), frame(0.14, 0.17, z * 0.11), 0.022, 0.03, shade(c, 0.8), ends=False)
    return h


def bench(kit, frame, rng, length=1.2, h=0.42):
    part, c = kit("wood"), wood(rng)
    box(part, frame, (0, h - 0.02, 0), (length, 0.04, 0.26), c, 0.008)
    for x in (-1, 1):
        box(part, frame, (x * (length / 2 - 0.12), (h - 0.04) / 2, 0), (0.04, h - 0.04, 0.22), shade(c, 0.85))
    beam(part, frame(-length / 2 + 0.14, 0.2, 0), frame(length / 2 - 0.14, 0.2, 0), 0.03, 0.06, shade(c, 0.8))
    return h


def table(kit, frame, rng, sx=0.9, sz=0.55, h=0.74, material="wood", chamfer=0.0):
    part, c = kit(material), wood(rng)
    n = max(3, round(sz / 0.16))
    for i in range(n):
        box(part, frame, (rng.uniform(-0.012, 0.012), h - 0.014, (i + 0.5) * sz / n - sz / 2), (sx, 0.028, sz / n - 0.006),
            tint(rng, c, 0.09), chamfer)
    for x in (-1, 1):
        for z in (-1, 1):
            box(part, frame, (x * (sx / 2 - 0.07), (h - 0.028) / 2, z * (sz / 2 - 0.06)), (0.05, h - 0.028, 0.05), shade(c, 0.85), hide=("-y", "+y"))
        box(part, frame, (x * (sx / 2 - 0.07), h - 0.075, 0), (0.024, 0.09, sz - 0.17), shade(c, 0.8), hide=("-z", "+z", "+y"))
    for z in (-1, 1):
        box(part, frame, (0, h - 0.075, z * (sz / 2 - 0.06)), (sx - 0.19, 0.09, 0.024), shade(c, 0.8), hide=("-x", "+x", "+y"))
    return h


def chair(kit, frame, rng):
    part, c, h = kit("wood"), wood(rng), 0.45
    box(part, frame, (0, h - 0.015, 0), (0.4, 0.03, 0.38), c)
    for x in (-1, 1):
        beam(part, frame(x * 0.17, 0, 0.16), frame(x * 0.16, h - 0.03, 0.15), 0.034, 0.034, shade(c, 0.85), ends=False)
        beam(part, frame(x * 0.18, 0, -0.19), frame(x * 0.17, 0.92, -0.24), 0.034, 0.034, shade(c, 0.85))
    for y in (0.62, 0.84):
        beam(part, frame(-0.17, y, -0.215), frame(0.17, y, -0.215), 0.018, 0.08, shade(c, 0.95), ends=False)
    return h


def bunk(kit, frame, rng, length, decks=(0.34,), bedding=True, depth=0.72, above=0.62):
    """A bed or a bunk along x; the frame lies at the middle of its back edge, z points out of it.
    Without bedding it is only the frame that shows under a closed curtain. The posts of a bunk
    reach this much above its upper bed."""
    part, c = kit("wood"), wood(rng)
    top = decks[-1] + (above if len(decks) > 1 else 0.28)
    for x in (-1, 1):
        for z in (0.03, depth - 0.03):
            box(part, frame, (x * (length / 2 - 0.03), top / 2, z), (0.055, top, 0.055), shade(c, 0.85), hide=("-y",))
        if bedding:
            box(part, frame, (x * (length / 2 - 0.03), decks[-1] + 0.17, depth / 2), (0.02, 0.12, depth - 0.12), c, hide=("-z", "+z"))
    for y in decks:
        if bedding:
            box(part, frame, (0, y - 0.05, depth - 0.02), (length - 0.115, 0.1, 0.024), tint(rng, c, 0.06), hide=("-x", "+x"))
        box(part, frame, (0, y - 0.02, depth / 2 - 0.015), (length - 0.115, 0.03, depth - 0.07), shade(c, 0.6), hide=("-x", "+x", "-z"))
        if not bedding:
            continue
        soft = kit("laundry")
        mattress = tint(rng, (0.74, 0.70, 0.62), 0.1)
        box(kit("sailcloth"), frame, (0, y + 0.045, depth / 2 - 0.02), (length - 0.13, 0.10, depth - 0.09), mattress, hide=("-y", "-z"))
        x0 = rng.choice((-1, 1))
        cloth.cushion(soft, frame.moved(x0 * (length / 2 - 0.28), y + 0.09, depth / 2 - 0.02, rng.uniform(-0.15, 0.15)),
                      0.40, 0.13, 0.46, cloth.pick(rng, cloth.LINEN))
        cover = length * rng.uniform(0.55, 0.70)
        left = -length / 2 + 0.07 if x0 > 0 else length / 2 - 0.07 - cover
        cloth.blanket(soft, frame.moved(left, y + 0.096, 0.03), rng, cover, depth - 0.045, rng.uniform(0.08, 0.26),
                      cloth.pick(rng, cloth.BLANKET))
    return top


def pot(kit, frame, rng, r=0.13, lid=False, sides=8):
    part, c = kit("iron"), iron(rng)
    h = r * rng.uniform(1.1, 1.4)
    if lid:
        lathe(part, frame, [(r * 0.82, 0), (r, h * 0.25), (r * 0.98, h), (r * 1.05, h + 0.004), (r * 0.6, h + 0.03), (0.0, h + 0.04)], sides, c)
        box(part, frame, (0, h + 0.05, 0), (0.05, 0.03, 0.014), shade(c, 0.8), hide=("-y",))
    else:
        lathe(part, frame, [(r * 0.82, 0), (r, h * 0.25), (r * 0.98, h), (r * 0.92, h), (r * 0.9, h * 0.3), (0, h * 0.25)], sides,
              lambda i, j: c if i < 4 else shade(c, 0.5))
    for x in (-1, 1):
        tube(part, [frame(x * r * 0.95, h * 0.78, -0.03), frame(x * (r + 0.035), h * 0.8, -0.025),
                    frame(x * (r + 0.035), h * 0.8, 0.025), frame(x * r * 0.95, h * 0.78, 0.03)], 0.007, 3, shade(c, 0.8), False)
    return h


def kettle(kit, frame, rng):
    part, c = kit("iron"), iron(rng)
    lathe(part, frame, [(0.09, 0), (0.11, 0.04), (0.10, 0.12), (0.05, 0.16), (0.018, 0.165), (0.0, 0.19)], 8, c)
    tube(part, [frame(0.09, 0.07, 0), frame(0.15, 0.11, 0), frame(0.18, 0.16, 0)], [0.022, 0.016, 0.011], 5, c)
    tube(part, [frame(-0.08, 0.14, 0), frame(-0.06, 0.24, 0), frame(0.05, 0.24, 0), frame(0.07, 0.14, 0)], 0.007, 3, shade(c, 0.7), False)


def bucket(kit, frame, rng, r=0.15, h=0.27, material="iron"):
    part = kit(material)
    c = iron(rng) if material == "iron" else wood(rng)
    lathe(part, frame, [(r * 0.75, 0), (r, h), (r * 0.94, h), (r * 0.72, 0.03), (0, 0.03)], 12,
          lambda i, j: c if i < 3 else shade(c, 0.45))
    handle = [frame(r * math.cos(a), h - 0.02 + 0.055 * math.sin(a), 0.75 * r * math.sin(a) + 0.01) for a in spread(0, math.pi, 6)]
    tube(kit("iron"), handle, 0.005, 4, iron(rng), False)


# Sacks are of coarser and browner cloth than the curtains.
HESSIAN = (0.50, 0.46, 0.42)


def sack(kit, frame, rng, r=0.21, h=0.52, tied=True):
    """A filled sack: heavy at the bottom, folded where it is tied."""
    c = tuple(a * b for a, b in zip(tint(rng, rng.choice(cloth.SAILCLOTH[1:6]), 0.1), HESSIAN))
    bumps = [[rng.uniform(0.93, 1.07) for _ in range(9)] for _ in range(8)]
    neck = [(0.07, h * 0.9), (0.045, h * 0.93), (0.09, h * 1.05), (0.0, h * 1.0)] if tied else [(0.75 * r, h), (0.66 * r, h * 0.97), (0, h * 0.9)]
    profile = [(r * 0.8, 0), (r * 1.06, h * 0.14), (r * 1.08, h * 0.4), (r * 0.9, h * 0.7)] + neck
    lathe(kit("sailcloth"), frame, profile, 9, lambda i, j: shade(c, lerp(0.75, 1.0, min(1, i / 3)) * bumps[i % 8][j]),
          squash=(1.0, rng.uniform(0.78, 0.95)), wobble=lambda i, j: bumps[i % 8][j])
    if tied:
        lathe(kit("rope"), frame, [(0.052, h * 0.905), (0.056, h * 0.93), (0.05, h * 0.955)], 8, cord(rng))


def barrel(kit, frame, rng, r=0.28, h=0.78, material="wood_dark", water=None):
    part, c = kit(material), wood(rng)
    n = 12
    staves = [rng.uniform(0.85, 1.1) for _ in range(n)]

    def colour(i, j):
        return shade(c, staves[j] * (1.0 if i < 5 else 0.5))
    lathe(part, frame, [(r * 0.86, 0), (r * 0.97, h * 0.25), (r, h * 0.5), (r * 0.97, h * 0.75), (r * 0.87, h), (r * 0.79, h),
                        (r * 0.82, h * 0.88), (0, h * 0.88)], n, colour)
    for y, k in ((0.10, 0.915), (0.33, 0.985), (0.67, 0.985), (0.90, 0.915)):
        lathe(kit("iron"), frame, [(r * k + 0.007, h * y - 0.018), (r * k + 0.007, h * y + 0.018)], n, iron(rng))
    if water:
        disc(kit(water[0]), frame, r * 0.80, h * 0.9, n, water[1])


def basket(kit, frame, rng, r=0.2, h=0.2):
    c = cord(rng)
    lathe(kit("rope"), frame, [(r * 0.75, 0), (r * 0.95, h * 0.5), (r, h), (r * 1.04, h + 0.012), (r * 0.94, h + 0.012),
                               (r * 0.7, 0.03), (0, 0.03)], 12, lambda i, j: shade(c, (0.85 if (i + j) % 2 else 1.05) * (1 if i < 5 else 0.55)))
    return h


def lumps(kit, material, frame, rng, radius, count, size, colours, rise=0.5, sides=6):
    """A heap of round goods, such as turnips or loaves."""
    part = kit(material)
    for i in range(count):
        a, d = i * 2.4, radius * math.sqrt((i + 0.4) / count)
        s = size * rng.uniform(0.8, 1.15)
        y = max(0.0, (1 - d / radius)) * size * rise * 2
        f = frame.moved(d * math.cos(a), y, d * math.sin(a), rng.uniform(0, 6))
        c = tint(rng, rng.choice(colours), 0.12)
        lathe(part, f, [(s * 0.35, 0.0), (s * 0.55, s * 0.4), (s * 0.4, s * 0.85), (0.0, s)], sides, c, squash=(1.0, 0.85))


def jars(kit, frame, rng, length, count, depth=0.0):
    """Pots and stoneware along a shelf."""
    part = kit("paint")
    for i in range(count):
        s = rng.uniform(0.75, 1.2)
        c = tint(rng, rng.choice(((0.62, 0.52, 0.40), (0.40, 0.42, 0.38), (0.72, 0.68, 0.60), (0.45, 0.28, 0.20))), 0.12)
        f = frame.moved((i + 0.5) * length / count - length / 2, 0, rng.uniform(-depth, depth))
        lathe(part, f, [(0.04 * s, 0), (0.055 * s, 0.05 * s), (0.05 * s, 0.11 * s), (0.034 * s, 0.135 * s), (0.038 * s, 0.155 * s), (0, 0.15 * s)], 7, c)


def trunk(kit, frame, rng, sx=0.75, sz=0.4, h=0.4):
    part, c = kit("wood_dark"), wood(rng)
    box(part, frame, (0, h * 0.36, 0), (sx, h * 0.72, sz), c, 0.01)
    box(part, frame, (0, h * 0.87, 0), (sx + 0.02, h * 0.26, sz + 0.02), shade(c, 1.08), 0.03)
    for x in (-0.3, 0.3):
        box(kit("iron"), frame, (x * sx, h * 0.5, 0), (0.035, h + 0.008, sz + 0.03), iron(rng), 0.006)
    return h


def boots(kit, frame, rng):
    c = tint(rng, rng.choice(((0.30, 0.26, 0.22), (0.24, 0.26, 0.24), (0.42, 0.34, 0.24))), 0.1)
    for x in (-0.07, 0.07):
        f = frame.moved(x, 0, rng.uniform(-0.03, 0.03), rng.uniform(-0.25, 0.25))
        tube(kit("raincoat"), [f(0, 0.045, 0.17), f(0, 0.05, 0.10), f(0, 0.055, 0.02), f(0, 0.12, -0.02), f(0, 0.24, -0.02), f(0, 0.30, -0.02)],
             [0.028, 0.044, 0.05, 0.05, 0.054, 0.058], 6, c)


def broom(kit, a, b, rng):
    tube(kit("wood"), [a, b], 0.013, 5, wood(rng))
    head = Frame(a)
    lathe(kit("rope"), head, [(0.085, 0), (0.06, 0.16), (0.02, 0.26), (0, 0.27)], 7, cord(rng), squash=(1.0, 0.5))


def rug(kit, frame, rng, sx, sz):
    c = cloth.pick(rng, cloth.BLANKET)
    ph = rng.uniform(0, 6)

    def surface(u, v):
        stripe = 0.7 if int(v * 7) % 2 else 1.0
        return frame((u - 0.5) * sx, 0.010 + 0.006 * math.sin(9 * u + ph) * math.sin(5 * v + ph), (v - 0.5) * sz), shade(c, stripe)
    grid(kit("laundry"), surface, spread(0, 1, 6), spread(0, 1, 7))


def plank_wall(kit, a, b, height, rng, base_y, material="wood", board=0.16, thickness=0.022, ragged=0.05, skip=0.03):
    """Upright boards between two points of the floor, with gaps, uneven tops and two cross rails."""
    part, c = kit(material), wood(rng)
    dx, dz = b[0] - a[0], b[1] - a[1]
    length = math.hypot(dx, dz)
    yaw = math.atan2(-dz, dx)
    f = Frame((a[0], base_y, a[1]), yaw)
    x = 0.0
    while x < length - 0.05:
        w = min(board * rng.uniform(0.75, 1.25), length - x)
        if rng.random() > skip:
            h = height + rng.uniform(-ragged, ragged)
            box(part, f, (x + w / 2, h / 2 + 0.01, rng.uniform(-0.003, 0.003)), (w - rng.uniform(0.004, 0.014), h, thickness),
                tint(rng, c, 0.14), roll=rng.uniform(-0.006, 0.006), hide=("-y",))
        x += w
    for y in (0.35, height - 0.28):
        box(part, f, (length / 2, y, -thickness - 0.012), (length - 0.02, 0.09, 0.026), shade(c, 0.75), hide=("+z",))
    return f, length


def hanging_line(kit, a, b, rng, sag=0.05, radius=0.007, steps=5):
    return rope(kit("rope"), a, b, sag, radius, steps, 3, cord(rng))

