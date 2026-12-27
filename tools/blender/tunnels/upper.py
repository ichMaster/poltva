"""What is in the rooms above the floods: the room of the first keepers, the pipe gallery, the lamp room, the
valve gallery, the tank room with the outlet, and the porch before the room of the last keeper."""

import math

from props import cloth
from props import furniture as fu
from props.geo import Frame, Part, lathe, lerp, shade, sub, tint, tube
from sluice.shapes import turned as cast
from sluice_hall.masonry import Wall, flat, mottled, noise, patch, rubble, segment, steps, turned
from . import things as t
from .lower import lime, silt_along
from .place import high, low, streak
from .shell import NICHE
from .things import X, Y, Z, Rusting, beam, box, stone

FLOOR, UPPER = 3.0, 5.3
DUST = (0.95, 0.93, 0.9)


def streaks():
    for x, y, z, wide, long in ((-14.6, 6.4, -86.6, 0.45, 2.6), (-17.4, 5.2, -92.6, 0.5, 2.0), (-16.0, 5.2, -94.2, 0.5, 1.8), (-17.4, 5.2, -89.4, 0.5, 1.6),
                                (-19.6, 7.2, -80.0, 0.5, 1.7), (-10.5, 7.2, -80.4, 0.5, 1.6), (-10.5, 5.0, -96.6, 0.4, 1.5)):
        streak((x, y, z), wide, long)


def flattened(part, wall, make, thick=0.055):
    """Adds what make(part) builds, pressed flat onto a wall, as cloth lies there."""
    own = Part()
    make(own)
    axis = 2 if wall.axis == "x" else 0
    away = [(p[axis] - wall.place) * wall.facing for p in own.vertices]
    least, most = min(away), max(away)
    moved = []
    for p, d in zip(own.vertices, away):
        q = list(p)
        q[axis] = wall.place + wall.facing * (0.005 + (thick - 0.005) * (d - least) / (most - least))
        moved.append(tuple(q))
    part.add(moved, own.faces, own.colours, True)


def plate(part, ink, wall, a, b, words, rng, height=0.075, out=0.0):
    """A small tin plate with a number."""
    wide = t.text_width(words, height)
    stone(part, wall, (a - wide / 2 - 0.03, a + wide / 2 + 0.03), (b - height * 0.85, b + height * 0.85), (out - 0.005, out + 0.021), tint(rng, (1.0, 0.94, 0.8), 0.06), 0.002)
    right = -1 if (wall.axis == "z") == (wall.facing > 0) else 1
    t.text(ink, wall, words, a - right * wide / 2, b - height / 2, height, (0, 0, 0), rng, height * 0.16, out=out + 0.0225)


# --- The first keepers -------------------------------------------------------------------

def build_keepers(model, rng):
    part = model.of("Keepers")
    kit = fu.Kit(model.batch, "Keepers")
    south, north, east, west = Wall("x", -101.0, 1), Wall("x", -95.4, -1), Wall("z", -15.2, -1), Wall("z", -20.9, 1)
    wood, rust, white, black = part("wood_dark"), part("rust"), part("paint"), part("darkness")
    # The bunk: posts, two beds of slats, no straw any more. One slat has fallen.
    (x0, y0, z0), (x1, y1, z1) = low("Props/KeepersBunk"), high("Props/KeepersBunk")
    tone = (0.72, 0.63, 0.53)
    for z in (z0 + 0.035, z1 - 0.035):
        for x in (x0 + 0.035, x1 - 0.035):
            box(wood, Frame((x, (y0 + y1) / 2, z)), (0, 0, 0), (0.07, y1 - y0, 0.07), tint(rng, tone, 0.1), hide=("-y",))
        for y in (0.42, 1.38):
            beam(wood, (x0 + 0.05, y0 + y + 0.1, z), (x1 - 0.05, y0 + y + 0.1, z), 0.03, 0.34, tint(rng, tone, 0.1), ends=False)
    for y in (0.42, 1.38):
        for x in (x0 + 0.02, x1 - 0.02):
            beam(wood, (x, y0 + y, z0 + 0.03), (x, y0 + y, z1 - 0.03), 0.028, 0.13, tint(rng, tone, 0.1), ends=False)
        for k, z in enumerate(steps(z0 + 0.13, z1 - 0.13, 0.17)):
            if y > 1 and k in (3, 4):
                continue
            beam(wood, (x0 + 0.03, y0 + y + 0.055, z), (x1 - 0.03, y0 + y + 0.055, z), 0.1, 0.018, tint(rng, tone, 0.16), ends=False)
    beam(wood, (x0 + 0.1, y0 + 1.36, z0 + 0.65), (x1 - 0.12, y0 + 0.5, z0 + 0.72), 0.1, 0.018, tint(rng, tone, 0.16))
    for z in (z0 + 0.62, z0 + 0.86):
        tube(rust, [(x1 - 0.015, y0 + 0.36, z), (x1 + 0.012, y0 + 0.4, z), (x1 + 0.012, y0 + 1.5, z)], 0.011, 4, (0.8, 0.7, 0.6), False)
    # The table with what the last of them has left.
    (x0, y0, z0), (x1, y1, z1) = low("Props/KeepersTable"), high("Props/KeepersTable")
    fu.table(kit, Frame(((x0 + x1) / 2, y0, (z0 + z1) / 2)), rng, x1 - x0 - 0.02, z1 - z0 - 0.02, y1 - y0, "wood_dark")
    on = Frame(((x0 + x1) / 2, y1, (z0 + z1) / 2))
    metal = part("lamp_metal")
    for x, z in ((-0.32, 0.18), (0.12, -0.26)):
        lathe(metal, on.moved(x, 0, z), [(0.036, 0.0), (0.04, 0.085), (0.034, 0.083), (0.031, 0.012), (0.0, 0.012)], 8, (0.6, 0.55, 0.48))
        tube(metal, [on(x + 0.038, 0.07, z), on(x + 0.066, 0.05, z), on(x + 0.036, 0.02, z)], 0.004, 3, (0.5, 0.46, 0.4), False)
    lathe(white, on.moved(-0.05, 0, 0.1), [(0.1, 0.004), (0.115, 0.018), (0.07, 0.008), (0.0, 0.008)], 10, (0.5, 0.47, 0.4))
    t.lantern(kit, on.moved(0.36, 0, 0.22, 0.6), rng, False)
    lathe(part("paint"), on.moved(-0.42, 0, -0.27), [(0.036, 0.0), (0.038, 0.14), (0.014, 0.2), (0.014, 0.25), (0.0, 0.25)], 8, (0.2, 0.24, 0.19))
    for k in range(7):
        # Dominoes, in the middle of a game.
        box(black if k == 6 else white, on.moved(0.02 + 0.052 * k, 0.005, 0.32 - 0.012 * (k % 3), 0.0 if k % 3 else 1.57), (0, 0, 0), (0.046, 0.01, 0.023), (0.55, 0.52, 0.44), hide=("-y",))
    # Boards around the room up to the height of a chair.
    for wall, a0, a1 in ((east, -101.0, -97.95), (east, -96.55, -95.4), (north, -20.9, -17.75), (north, -15.65, -15.2), (south, -20.9, -15.2)):
        cuts = steps(a0, a1, 0.24)
        for a, b in zip(cuts, cuts[1:]):
            if rng.random() < 0.09:
                continue
            up = FLOOR + 1.02 - (rng.uniform(0.1, 0.5) if rng.random() < 0.1 else 0.0)
            c = tint(rng, (0.6, 0.55, 0.47), 0.17)
            rows = [[wall(a + 0.004, y, 0.014), wall(b - 0.004, y, 0.014)] for y in (FLOOR - 0.02, FLOOR + 0.3, up)]
            patch(wood, rows, wall.normal, lambda p, c=c: shade(c, 0.6 if p[1] < 3.1 else 1.0), False)
        stone(wood, wall, (a0, a1), (FLOOR + 1.0, FLOOR + 1.06), (-0.005, 0.034), (0.55, 0.49, 0.41), 0.006)
    # Whitewash, and on it in tar the names of those who kept the sluice, and their years.
    t.crust(white, south, -17.55, 4.62, 3.9, 1.0, rng, (0.5, 0.465, 0.39), 0.014, 34, 0.16)
    lines = (("Я. МАЗУР 1889-1907", "J. WILK 1889-1914"), ("П. СЕНИК 1907-1921", "S. BARAN 1914-1926"), ("М. ЛУЦИК 1921-1939", "K. ZIMA 1926-1939"))
    for row, pair in enumerate(lines):
        for a, words in zip((-19.25, -17.45), pair):
            t.text(black, south, words, a + rng.uniform(-0.03, 0.03), 4.9 - 0.27 * row, 0.115, (0, 0, 0), rng, 0.017, out=0.021, step=0.12)
    # The clock has stopped.
    clock = east(-98.35, 4.72, 0.0)
    cast(wood, clock, (-1, 0, 0), [(0.2, 0.0), (0.2, 0.04), (0.165, 0.052), (0.165, 0.04)], 16, (0.55, 0.46, 0.38))
    cast(white, clock, (-1, 0, 0), [(0.167, 0.04), (0.0, 0.041)], 16, (0.55, 0.51, 0.42))
    for k in range(12):
        s, c = math.sin(k * math.tau / 12), math.cos(k * math.tau / 12)
        t.stroke(black, east, [(-98.35 + 0.125 * s, 4.72 + 0.125 * c), (-98.35 + 0.15 * s, 4.72 + 0.15 * c)], 0.012, (0, 0, 0), rng, 0.0435, 0.2, 0.0)
    for turn, long, wide in ((5.03, 0.085, 0.014), (2.2, 0.13, 0.009)):
        t.stroke(black, east, [(-98.35, 4.72), (-98.35 + long * math.sin(turn), 4.72 + long * math.cos(turn))], wide, (0, 0, 0), rng, 0.0445, 0.3, 0.0)
    # The calendar of tin: one pushed the numbers on by hand.
    stone(metal, east, (-99.12, -98.78), (4.4, 4.86), (-0.005, 0.012), (0.5, 0.46, 0.4), 0.006)
    stone(white, east, (-99.08, -98.82), (4.46, 4.7), (0.0, 0.016), (0.62, 0.57, 0.46), 0.002)
    t.text(black, east, "17", -99.05, 4.49, 0.17, (0, 0, 0), rng, 0.026, out=0.018, step=0.2)
    t.text(part("rust"), east, "1939", -99.06, 4.74, 0.075, (0.9, 0.6, 0.5), rng, 0.013, out=0.0145, step=0.2)
    # The coat rack: a board, four hooks, and one coat of oilcloth that is stiff by now.
    stone(wood, east, (-96.5, -95.5), (4.72, 4.86), (-0.005, 0.022), (0.6, 0.52, 0.43), 0.005)
    for a in steps(-96.38, -95.62, 0.26):
        tube(rust, [east(a, 4.83, 0.02), east(a, 4.8, 0.045), east(a, 4.74, 0.05), east(a, 4.73, 0.062)], 0.006, 4, (0.8, 0.7, 0.62))
    flattened(part("laundry"), east, lambda p: cloth.coat(p, Frame((-15.3, 4.74, -95.95), -math.pi / 2), rng, (0.2, 0.19, 0.16)), 0.06)
    # The niche of the lamp: a sill and jambs of stone. Its lintel is black with soot.
    (nx0, ny0, _), (nx1, ny1, _) = NICHE
    stone(part("zone_6_slab"), south, (nx0 - 0.07, nx1 + 0.07), (ny0 - 0.09, ny0 + 0.004), (-0.24, 0.055), mottled(rng, 1.15), 0.014)
    for side, a in ((-1, nx0), (1, nx1)):
        stone(part("zone_6_slab"), south, tuple(sorted((a, a + side * 0.1))), (ny0, ny1), (-0.1, 0.03), mottled(rng, 1.05), 0.01)
    stone(part("zone_6_slab"), south, (nx0 - 0.1, nx1 + 0.1), (ny1 - 0.005, ny1 + 0.12), (-0.1, 0.035), mottled(rng, 0.28), 0.012)
    # On the floor: dust in the corners, a fallen board, a rag, the leg of a chair.
    dust = part("silt")
    silt_along(dust, (-19.6, -15.2), -101.0, 1, rng, FLOOR, "x", 0.32, 0.03)
    silt_along(dust, (-101.0, -99.0), -15.2, -1, rng, FLOOR, "z", 0.35, 0.03)
    silt_along(dust, (-96.7, -95.4), -15.2, -1, rng, FLOOR, "z", 0.35, 0.03)
    for a, b, c in (((-18.9, 3.017, -100.75), (-17.3, 3.017, -100.62), 0.15), ((-15.5, 3.017, -100.6), (-15.75, 3.017, -99.4), 0.2), ((-20.75, 3.017, -98.2), (-20.2, 3.017, -97.9), 0.09)):
        t.plank(wood, a, b, c, 0.026, rng)
    for x, z in ((-19.2, -95.62), (-18.7, -95.6), (-15.6, -99.1)):
        rubble(part("brick_wall"), x, FLOOR, z, rng, 0.7)


# --- The pipe gallery ----------------------------------------------------------------------

def build_pipes(model, rng):
    part = model.of("Pipes")
    rust = part("rust")
    x0, x1, z0, z1 = -17.4, -16.0, -95.4, -88.6
    west, east = Wall("z", x0, 1), Wall("z", x1, -1)
    # Under the vault, above everybody's head.
    for x, y, r, joints in ((-17.31, 5.325, 0.07, (0.24, 0.7)), (-17.1, 5.38, 0.058, (0.52,)), (-16.27, 5.375, 0.062, (0.35, 0.86)), (-16.085, 5.32, 0.068, (0.12, 0.6))):
        points = [(x, y, z0 + 0.012), (x, y - 0.012, lerp(z0, z1, 0.45)), (x, y, z1 - 0.012)]
        t.pipe(rust, points, r, 7, rng.uniform(0.85, 1.1), 0.01, joints, True)
    for z in (-94.6, -92.4, -90.1):
        for a, b in ((x0, -16.98), (x1, -16.4)):
            beam(rust, (a, 5.225, z), (b, 5.29, z), 0.045, 0.012, (0.75, 0.66, 0.6))
    # Thin ones, flat on the walls. Some lead nowhere.
    for wall, b, r, a0, a1, ends in ((west, 3.62, 0.022, z0, z1, 0), (west, 3.74, 0.017, z0, -91.2, 1), (east, 3.5, 0.024, z0, -90.98, -1), (east, 4.35, 0.018, -94.7, -92.9, 1)):
        points = [wall(a0 - 0.02, b, r + 0.006), wall(lerp(a0, a1, 0.5), b - 0.008, r + 0.006), wall(a1, b, r + 0.006)]
        if ends == 1:
            points += [wall(a1 + 0.0, b + 0.75, r + 0.006), wall(a1, b + 0.8, -0.03)]
        if ends == -1:
            points += [wall(a1, b - 0.55, r + 0.006)]
        with Rusting(rust, 1.0, b) as here:
            tube(here, t.bent(points, 0.08, 2), r, 5, (0.95, 0.88, 0.8), False)
        for a in steps(a0 + 0.35, a1 - 0.3, 1.45):
            t.clip(rust, wall, a, b, r)
    for a, b in ((-93.4, 4.3), (-92.2, 4.62)):
        plate(part("lamp_metal"), part("darkness"), west, a, b, str(rng.randint(3, 9)), rng, 0.08)
    silt = part("silt")
    silt_along(silt, (z0, z1), x0, 1, rng, FLOOR, "z", 0.36, 0.035)
    silt_along(silt, (z0, -91.0), x1, -1, rng, FLOOR, "z", 0.36, 0.035)
    for _ in range(5):
        rubble(part("brick_wall"), rng.choice((x0 + 0.1, x1 - 0.1)), FLOOR, rng.uniform(z0 + 0.4, -91.2), rng, 0.7)


# --- The lamp room -------------------------------------------------------------------------

def build_lamp_room(model, rng):
    part = model.of("LampRoom")
    kit = fu.Kit(model.batch, "LampRoom")
    wood, rust, metal, black = part("wood"), part("rust"), part("lamp_metal"), part("darkness")
    south, north, far = Wall("x", -91.7, 1), Wall("x", -89.0, -1), Wall("z", -11.0, -1)
    (x0, y0, z0), (x1, y1, z1) = low("Props/LampRoomShelf"), high("Props/LampRoomShelf")
    decks = (0.08, 0.6, 1.1, y1 - y0)
    for x in (x0 + 0.03, (x0 + x1) / 2, x1 - 0.03):
        for z in (z0 + 0.03, z1 - 0.03):
            box(wood, Frame((x, (y0 + y1) / 2, z)), (0, 0, 0), (0.055, y1 - y0, 0.05), tint(rng, (0.55, 0.49, 0.42), 0.1), hide=("-y",))
    for y in decks:
        for z in (z0 + 0.1, z1 - 0.095):
            beam(wood, (x0, y0 + y - 0.014, z), (x1, y0 + y - 0.014, z), 0.185, 0.026, tint(rng, (0.66, 0.59, 0.5), 0.14), up=Y)
    # The lamps of the keepers stand in rows, as they left them. Many have no glass.
    for k, (y, places) in enumerate(((decks[1], (0.2, 0.46, 0.73, 1.33, 1.6, 1.95)), (decks[2], (0.16, 0.45, 0.72, 0.95, 1.3, 1.85)), (decks[3], (0.6, 0.9, 1.7)))):
        for a in places:
            if k == 1 and a == 0.72:
                # It has fallen over.
                own = Part()
                t.lantern(lambda _: own, Frame((0, 0, 0)), rng, True, None, 6, False)
                lathe(own, Frame((0, 0, 0)), [(0.0, 0.0), (0.07, 0.0)], 6, (0.4, 0.36, 0.32))
                foot = (x0 + a, y0 + y + 0.076, z1 - 0.16)
                metal.add([(foot[0] + p[1], foot[1] + p[0], foot[2] + p[2]) for p in own.vertices], [f[::-1] for f in own.faces], own.colours, True)
                continue
            t.lantern(kit, Frame((x0 + a, y0 + y, z0 + rng.uniform(0.15, 0.27)), rng.uniform(0, 6)), rng, rng.random() < 0.45, None, 6, False)
    # Cans for the oil, a funnel, a box with wicks.
    for a, y, size in ((0.4, decks[0], 1.55), (0.85, decks[0], 1.3), (0.28, decks[3], 0.9), (2.05, decks[3], 0.8)):
        t.can(kit, Frame((x0 + a, y0 + y, (z0 + z1) / 2), rng.uniform(-0.5, 0.5)), rng, size)
    lathe(metal, Frame((x0 + 1.95, y0 + decks[0], (z0 + z1) / 2)), [(0.14, 0.0), (0.145, 0.33), (0.05, 0.4), (0.05, 0.43), (0.0, 0.43)], 10, (0.5, 0.44, 0.37))
    fu.crate(kit, Frame((x0 + 1.4, y0 + decks[0], (z0 + z1) / 2)), rng, 0.42, 0.22, 0.32, lid=False)
    # A peg for the lamp of each man, with his number. All are empty but one.
    stone(wood, north, (-14.9, -12.1), (4.5, 4.68), (-0.005, 0.022), (0.58, 0.52, 0.44), 0.005)
    for k, a in enumerate(steps(-14.72, -12.28, 0.31)):
        tube(rust, [north(a, 4.56, 0.015), north(a, 4.555, 0.05), north(a, 4.585, 0.058)], 0.006, 4, (0.8, 0.7, 0.62))
        plate(metal, black, north, a, 4.79, str(9 - k), rng, 0.065)
    # The cupboard in the wall at the end. One of its doors has no hinge any more.
    stone(wood, far, (-91.1, -89.6), (3.55, 4.95), (-0.01, 0.018), (0.4, 0.35, 0.3), 0.004)
    for a0, a1, drop in ((-91.04, -90.37, 0.0), (-90.33, -89.66, 0.05)):
        stone(wood, far, (a0, a1), (3.61 - drop, 4.89 - drop), (0.0, 0.034), tint(rng, (0.62, 0.55, 0.46), 0.08), 0.004)
        for b0, b1 in ((3.7, 4.2), (4.29, 4.8)):
            stone(wood, far, (a0 + 0.09, a1 - 0.09), (b0 - drop, b1 - drop), (0.02, 0.043), tint(rng, (0.5, 0.44, 0.37), 0.08), 0.02)
    for a in (-90.43, -90.27):
        t.rivet(rust, far(a, 4.24, 0.034), (-1, 0, 0), 0.02)
    # Oil has soaked into the floor, and glass lies there.
    for x, z, r in ((-13.6, -90.75, 0.42), (-12.9, -90.3, 0.24)):
        t.crust(part("paint"), _Ground(FLOOR + 0.0065), x, z, 2 * r, 1.3 * r, rng, (0.045, 0.04, 0.035), 0.0, 14, 0.3)
    for _ in range(16):
        x, z, s, a = -13.4 + rng.gauss(0, 0.5), -90.8 + rng.gauss(0, 0.22), rng.uniform(0.012, 0.035), rng.uniform(0, 6)
        points = [(x + s * math.cos(a + q), FLOOR + 0.008 + rng.uniform(0, 0.006), z + s * math.sin(a + q)) for q in (0, 2.0, 4.1)]
        metal.add(points, turned(points, [(0, 1, 2)], Y), (1.0, 1.0, 1.0))
    silt = part("silt")
    silt_along(silt, (-15.5, -11.0), -89.0, -1, rng, FLOOR, "x", 0.3, 0.03)
    silt_along(silt, (-91.7, -89.0), -11.0, -1, rng, FLOOR, "z", 0.35, 0.03)
    t.plank(part("wood_dark"), (-11.6, FLOOR + 0.017, -91.5), (-11.3, FLOOR + 0.017, -89.9), 0.17, 0.026, rng)


class _Ground:
    """A floor taken as a wall that faces up: along x, `up` along z."""
    normal = Y

    def __init__(self, y):
        self.y = y

    def __call__(self, a, b, out=0.0):
        return a, self.y + out, b


# --- The valve gallery -----------------------------------------------------------------------

def build_valves(model, rng):
    part = model.of("Valve")
    rust, iron, metal, black = part("rust"), part("iron"), part("lamp_metal"), part("darkness")
    (x0, y0, z0), (x1, y1, z1) = low("Props/ValvePipe"), high("Props/ValvePipe")
    axis_x, axis_y, r = -14.98, 3.42, 0.2
    east, south, north = Wall("z", -14.6, -1), Wall("x", -88.6, 1), Wall("x", -84.2, -1)
    # The main pipe on blocks of stone.
    for z in (z0 + 0.28, (z0 + z1) / 2, z1 - 0.28):
        box(part("zone_6_slab"), Frame((axis_x, y0 + 0.12, z)), (0, 0, 0), (0.56, 0.24, 0.3), mottled(rng, 0.8), 0.02)
    t.pipe(rust, [(axis_x, axis_y, z0 + 0.03), (axis_x, axis_y, z1 + 0.03)], r, 12, 1.0, None, (0.012, 0.36, 0.67))
    cast(rust, (axis_x, axis_y, z0 + 0.09), (0, 0, -1), [(r * 1.5, 0.0), (r * 1.5, 0.035), (0.0, 0.045)], 12, (0.8, 0.72, 0.66))
    for k, z in enumerate((-86.42, -85.9, -85.28, -84.62)):
        # A stub with a cover toward the room, and the valve on top.
        with Rusting(rust, 1.05, k + 2) as here:
            cast(here, (axis_x - r * 0.8, axis_y, z), (-1, 0, 0), [(0.1, 0.0), (0.1, 0.13), (0.165, 0.13), (0.165, 0.165), (0.155, 0.172), (0.155, 0.205), (0.0, 0.212)], 9, (0.95, 0.9, 0.85))
            for n in range(6):
                a = math.tau * n / 6
                t.rivet(here, (axis_x - r * 0.8 - 0.207, axis_y + 0.125 * math.sin(a), z + 0.125 * math.cos(a)), (-1, 0, 0), 0.02)
            cast(here, (axis_x, axis_y + r * 0.8, z), Y, [(0.09, 0.0), (0.09, 0.09), (0.135, 0.09), (0.135, 0.13), (0.06, 0.15), (0.045, 0.24), (0.0, 0.245)], 7, (0.95, 0.9, 0.85))
        lean = (-0.42, 0.9, 0.0)
        tube(iron, [(axis_x, axis_y + 0.36, z), (axis_x - 0.03, axis_y + 0.62, z)], 0.016, 5, (0.85, 0.78, 0.7), False)
        if k != 2:
            t.handwheel(rust if k else iron, (axis_x - 0.03, axis_y + 0.62, z), lean, 0.2, rng, 4, 0.017, (1.0, 0.95, 0.88), 4, 13)
        plate(metal, black, east, z, 4.42, str(4 - k), rng, 0.11)
    # The wheel of the third one lies on the floor.
    t.handwheel(rust, (-15.75, FLOOR + 0.03, -85.0), (0.02, 1, 0.05), 0.2, rng, 4, 0.017, (1.0, 0.95, 0.88), 4, 13)
    # Pipes that rise from it into the walls, and one that crosses the room high up.
    t.pipe(rust, [(-14.8, axis_y, -86.68), (-14.8, 6.35, -86.68), (-14.58, 6.35, -86.68)], 0.075, 8, 1.0, 0.16, (0.2, 0.62))
    t.pipe(rust, [(-14.82, axis_y, -84.42), (-14.82, 5.9, -84.42), (-14.82, 5.9, -84.18)], 0.06, 7, 0.9, 0.14, (0.5,))
    t.pipe(rust, [(-17.3, 6.3, -84.18), (-17.3, 6.28, -88.62)], 0.15, 10, 0.95, None, (0.03, 0.42, 0.97))
    for z in (-85.3, -87.4):
        tube(rust, [(-17.3 + 0.16 * math.cos(a), 6.29 + 0.16 * math.sin(a), z) for a in steps(math.pi, math.tau, 0.6)], 0.011, 4, (0.75, 0.65, 0.58), False)
        for side in (-1, 1):
            tube(rust, [(-17.3 + side * 0.16, 6.29, z), (-17.3 + side * 0.16, 7.8, z)], 0.011, 4, (0.75, 0.65, 0.58), False)
    # A plate of tin with the scheme of the pipes.
    stone(metal, south, (-15.62, -14.72), (4.1, 4.78), (-0.005, 0.01), (0.42, 0.39, 0.33), 0.004)
    ink = (0.75, 0.7, 0.58)
    for points in ([(-15.54, 4.42), (-14.8, 4.42)], [(-15.4, 4.42), (-15.4, 4.68), (-15.1, 4.68)], [(-15.18, 4.42), (-15.18, 4.2)], [(-14.95, 4.42), (-14.95, 4.62)]):
        t.stroke(part("paint"), south, points, 0.014, ink, rng, 0.0125, 0.3, 0.1)
    for a, b in ((-15.4, 4.42), (-15.18, 4.42), (-14.95, 4.42), (-15.1, 4.68)):
        t.stroke(part("paint"), south, [(a + 0.035 * math.sin(q), b + 0.035 * math.cos(q)) for q in steps(0, math.tau, math.tau / 7)], 0.012, ink, rng, 0.014, 0.3, 0.1)
    # Dirt on the floor.
    silt = part("silt")
    silt_along(silt, (-88.6, -87.0), -14.6, -1, rng, FLOOR, "z", 0.4, 0.035)
    silt_along(silt, (-16.0, -14.6), -88.6, 1, rng, FLOOR, "x", 0.4, 0.035)
    silt_along(silt, (-18.4, -15.5), -84.2, -1, rng, FLOOR, "x", 0.32, 0.03)
    t.plank(part("wood_dark"), (-18.15, FLOOR + 0.017, -86.9), (-17.75, FLOOR + 0.017, -84.7), 0.2, 0.026, rng)
    for _ in range(5):
        lime(part("paint"), (rng.uniform(-18.5, -15.0), 7.8, rng.uniform(-87.2, -85.6)), rng, rng.uniform(0.1, 0.25))


# --- The tank room -------------------------------------------------------------------------

def build_tank(model, rng):
    part = model.batch.part
    rust, dark, metal, black = (part("Tank_Vessel", name) for name in ("rust", "wood_dark", "lamp_metal", "darkness"))
    (x0, y0, z0), (x1, y1, z1) = low("Props/WaterTank"), high("Props/WaterTank")
    foot = y0 + 0.14
    for x in steps(x0 + 0.12, x1 - 0.12, 0.85):
        beam(dark, (x, y0 + 0.07, z0 - 0.03), (x, y0 + 0.07, z1 + 0.03), 0.17, 0.15, tint(rng, (0.55, 0.48, 0.4), 0.1), 0.01)
    faces = ((Wall("z", x0, -1), (z0, z1)), (Wall("z", x1, 1), (z0, z1)), (Wall("x", z0, -1), (x0, x1)), (Wall("x", z1, 1), (x0, x1)))
    with Rusting(rust, 1.0, 14.0) as here:
        for wall, (a0, a1) in faces:
            # It has bulged a little between its bands.
            rows = [[wall(a, b, 0.022 * math.sin(math.pi * (a - a0) / (a1 - a0)) * bulge) for a in steps(a0, a1, 0.48)] for b, bulge in ((foot, 0), (foot + 0.32, 1), (6.16, 0.2), (6.5, 1), (y1, 0))]
            patch(here, rows, wall.normal, lambda p: shade((0.92, 0.84, 0.76), 1 - 0.35 * max(0.0, noise(p[0] * 3, p[1] * 0.4, p[2] * 3, 0.9))))
            for b0, b1 in ((foot, foot + 0.08), (6.12, 6.2), (y1 - 0.08, y1)):
                stone(here, wall, (a0 - 0.012, a1 + 0.012), (b0, b1), (-0.01, 0.026), (0.85, 0.77, 0.7), 0.004)
                for a in steps(a0 + 0.1, a1 - 0.1, 0.235):
                    t.rivet(here, wall(a, (b0 + b1) / 2, 0.026), wall.normal, 0.02)
            for a, way in ((a0, 1), (a1, -1)):
                stone(here, wall, tuple(sorted((a - way * 0.012, a + way * 0.075))), (foot, y1), (-0.01, 0.03), (0.82, 0.74, 0.67), 0.004)
                for b in steps(foot + 0.18, y1 - 0.17, 0.2):
                    t.rivet(here, wall(a + way * 0.036, b, 0.03), wall.normal, 0.018)
    flat(black, [(x0 + 0.01, y1 - 0.05, z0 + 0.01), (x1 - 0.01, y1 - 0.05, z0 + 0.01), (x1 - 0.01, y1 - 0.05, z1 - 0.01), (x0 + 0.01, y1 - 0.05, z1 - 0.01)], Y)
    # From the ramp to the long tunnel one looks over its edge at the inner side of the plates.
    for wall, (a0, a1) in faces:
        flat(rust, [wall(a, b, -0.01) for a, b in ((a0, y1 - 0.05), (a1, y1 - 0.05), (a1, y1), (a0, y1))], [-n for n in wall.normal], (0.5, 0.45, 0.4))
    # Rust has eaten holes into its lower plates.
    for wall, a, b, wide, tall in ((faces[0][0], -81.35, 5.74, 0.5, 0.34), (faces[3][0], -16.7, 5.7, 0.62, 0.3), (faces[3][0], -15.35, 5.86, 0.24, 0.2)):
        t.crust(rust, wall, a, b, wide * 1.35, tall * 1.5, rng, (1.0, 0.72, 0.5), 0.0275, 13, 0.4)
        t.crust(black, wall, a, b, wide, tall, rng, (0, 0, 0), 0.031, 13, 0.4)
        for _ in range(5):
            q = a + rng.uniform(-0.4, 0.4) * wide
            t.stroke(rust, wall, [(q, b - tall * 0.42), (q + rng.uniform(-0.02, 0.02), foot + 0.09)], rng.uniform(0.02, 0.05), (1.0, 0.68, 0.45), rng, 0.029, 0.4, 0.4)
    # The board for the level of the water, whose float lies at the bottom.
    level = faces[3][0]
    stone(part("Tank_Vessel", "paint"), level, (-14.98, -14.88), (5.5, 6.84), (0.0, 0.034), (0.55, 0.51, 0.42), 0.003)
    for k, b in enumerate(steps(5.56, 6.76, 0.12)):
        long = 0.08 if k % 5 == 0 else 0.045
        flat(black, [level(-14.97, b, 0.0355), level(-14.97 + long, b, 0.0355), level(-14.97 + long, b + 0.016, 0.0355), level(-14.97, b + 0.016, 0.0355)], Z)
    stone(rust, level, (-15.01, -14.85), (5.6, 5.635), (0.0, 0.046), (0.95, 0.7, 0.5), 0.004)
    tube(rust, [level(-14.93, 5.63, 0.042), level(-14.93, y1 + 0.01, 0.042), level(-14.93, y1 + 0.04, -0.03)], 0.004, 3, (0.7, 0.62, 0.55), False)
    # The pipe of the pump comes up beside it and goes over its edge, one goes on into the ceiling.
    t.pipe(rust, [(-17.1, y1 - 0.1, -82.7), (-17.1, 7.9, -82.7)], 0.09, 9, 1.0, None, (0.12,))
    t.pipe(rust, [(-15.0, y1 - 0.1, -80.5), (-15.0, 7.9, -80.5)], 0.055, 7, 0.9, None, (0.2,))
    # Below the holes it has run over the boards.
    rusty = (0.62, 0.42, 0.32)
    silt1 = part("Tank_1", "silt")
    for x, z, r, long in ((-17.72, -81.4, 0.42, 1.2), (-16.7, -79.85, 0.5, 0.7), (-15.4, -79.98, 0.3, 0.7)):
        t.heap(silt1, x, z, UPPER, r, 0.018, rng, rusty, 11, long, lambda a, b: (a, b))
    # Walls: a ladder, a window with boards across it, two thin pipes.
    south, north, east = Wall("x", -83.6, 1), Wall("x", -77.0, -1), Wall("z", -10.5, -1)
    wood = part("Tank_1", "wood")
    for b in (5.98, 6.34):
        beam(wood, south(-18.1, b, 0.034), south(-14.75, b + 0.03, 0.034), 0.055, 0.04, tint(rng, (0.66, 0.58, 0.48), 0.1), up=Y)
    for a in steps(-17.9, -14.95, 0.33):
        tube(wood, [south(a, 5.98, 0.036), south(a, 6.36, 0.036)], 0.014, 4, tint(rng, (0.7, 0.62, 0.52), 0.12), False)
    for a in (-17.4, -15.5):
        t.nail_out(rust, south, a, 5.93, 0.06)
        t.nail_out(rust, south, a, 6.29, 0.06)
    thin = part("Tank_1", "rust")
    for b, r in ((5.72, 0.024), (5.84, 0.017)):
        with Rusting(thin, 1.0, b) as here:
            tube(here, [north(-19.62, b, r + 0.006), north(-17.0, b - 0.012, r + 0.006), north(-14.7, b, r + 0.006)], r, 5, (0.95, 0.88, 0.8), False)
        for a in (-18.9, -17.4, -15.6):
            t.clip(thin, north, a, b, r)
    window(model.of("Tank_2"), rng, north, -12.7, 0.62, 5.72, 6.42, 0.3)
    # A black board: they wrote down how high the water stood each day. The chalk has never been wiped off.
    board, chalk = part("Tank_2", "wood_dark"), part("Tank_2", "paint")
    stone(board, east, (-81.6, -80.3), (6.08, 6.88), (-0.005, 0.026), (0.14, 0.14, 0.14), 0.004)
    for b0, b1, a0, a1 in ((6.05, 6.095, -81.63, -80.27), (6.865, 6.91, -81.63, -80.27), (6.05, 6.91, -81.63, -81.585), (6.05, 6.91, -80.315, -80.27)):
        stone(part("Tank_2", "wood"), east, (a0, a1), (b0, b1), (-0.005, 0.036), (0.5, 0.44, 0.37), 0.004)
    for row in range(4):
        a = -81.5
        for _ in range(rng.randint(3, 5)):
            for k in range(4):
                t.stroke(chalk, east, [(a + 0.028 * k, 6.72 - 0.16 * row), (a + 0.028 * k + 0.01, 6.82 - 0.16 * row)], 0.007, (0.5, 0.5, 0.46), rng, 0.0275, 0.3, 0.3)
            t.stroke(chalk, east, [(a - 0.02, 6.74 - 0.16 * row), (a + 0.11, 6.80 - 0.16 * row)], 0.007, (0.5, 0.5, 0.46), rng, 0.028, 0.3, 0.3)
            a += 0.2
    # The floor: dust along the walls, boards over a place that has rotted, a coil of rope.
    silt2 = part("Tank_2", "silt")
    silt_along(silt1, (-19.6, -14.6), -77.0, -1, rng, UPPER, "x", 0.4, 0.03)
    silt_along(silt1, (-18.2, -14.6), -83.6, 1, rng, UPPER, "x", 0.32, 0.03)
    silt_along(silt2, (-14.6, -10.5), -77.0, -1, rng, UPPER, "x", 0.4, 0.03)
    silt_along(silt2, (-83.0, -77.0), -10.5, -1, rng, UPPER, "z", 0.32, 0.03)
    silt_along(silt2, (-14.6, -12.0), -83.6, 1, rng, UPPER, "x", 0.4, 0.03)
    for a, b in (((-13.3, 5.322, -82.9), (-12.4, 5.322, -81.2)), ((-13.05, 5.322, -83.0), (-12.15, 5.322, -81.35)), ((-13.6, 5.35, -82.0), (-12.0, 5.35, -82.25)), ((-13.9, 5.322, -77.5), (-11.7, 5.322, -77.28))):
        t.plank(board, a, b, 0.2, 0.026, rng)
    for k in range(3):
        r = 0.15 + 0.03 * k
        tube(part("Tank_2", "rope"), [(-11.15 + r * math.cos(a), 5.315 + 0.01 * (k % 2), -78.0 + r * math.sin(a)) for a in steps(0, math.tau, math.tau / 12)], 0.014, 3, tint(rng, (0.36, 0.32, 0.27), 0.12), False)
    stave = part("Tank_1", "wood_dark")
    for a, b in (((-19.3, 5.322, -78.4), (-18.9, 5.322, -77.3)), ((-14.35, 5.322, -83.3), (-13.9, 5.322, -83.2))):
        t.plank(stave, a, b, 0.16, 0.024, rng)


def window(part, rng, wall, middle, half, sill, spring, rise):
    """A window that nobody needs any more: its sill and its arch, and boards nailed across it."""
    slab = part("zone_6_slab")
    curve = segment(half, rise, 9)
    outline = [(middle - half, sill), (middle + half, sill)] + [(middle + a, spring + b) for a, b in reversed(curve)]
    flat(part("darkness"), [wall(a, b, 0.012) for a, b in outline], wall.normal)
    stone(slab, wall, (middle - half - 0.16, middle + half + 0.16), (sill - 0.13, sill), (-0.02, 0.06), mottled(rng, 1.0), 0.014)
    radius = (half ** 2 + rise ** 2) / (2 * rise)
    reach = math.asin(half / radius)
    for k in range(7):
        a0, a1 = -reach + 2 * reach * k / 7, -reach + 2 * reach * (k + 1) / 7
        stone(slab, lambda a, r, c: wall(middle + r * math.sin(a), spring + rise - radius + r * math.cos(a), c), (a0 + 0.005, a1 - 0.005), (radius, radius + 0.2 + (0.06 if k == 3 else 0)), (-0.02, 0.045),
              mottled(rng, 0.95, 0.14), 0.012)
    for side in (-1, 1):
        for b0, b1, wide in ((sill, (sill + spring) / 2, 0.26), ((sill + spring) / 2, spring, 0.17)):
            stone(slab, wall, tuple(sorted((middle + side * half, middle + side * (half + wide)))), (b0 + 0.004, b1 - 0.004), (-0.02, 0.04), mottled(rng, 0.95, 0.14), 0.012)
    for b, lean in ((sill + 0.12, 0.02), (sill + 0.36, -0.05), (sill + 0.59, 0.03), (sill + 0.8, -0.02)):
        beam(part("wood_dark"), wall(middle - half - 0.1, b - lean, 0.05), wall(middle + half + 0.1, b + lean, 0.05), 0.17, 0.018, tint(rng, (0.62, 0.55, 0.46), 0.15), up=wall.normal)


def build_outlet(model, rng):
    part = model.of("Outlet")
    west = Wall("z", -11.7, 1)
    with Rusting(part("rust"), 1.0, 3.0) as here:
        for b, r in ((5.75, 0.026), (5.9, 0.018)):
            tube(here, [west(-83.62, b, r + 0.006), west(-85.4, b - 0.01, r + 0.006), west(-87.22, b, r + 0.006)], r, 5, (0.95, 0.88, 0.8), False)
            for a in (-84.0, -85.9):
                t.clip(here, west, a, b, r)
    silt_along(part("silt"), (-87.2, -83.7), -11.7, 1, rng, UPPER, "z", 0.3, 0.03)
    silt_along(part("silt"), (-86.0, -83.7), -10.5, -1, rng, UPPER, "z", 0.26, 0.03)


# --- Before the room of the last keeper ------------------------------------------------------------

def his_boot(part, foot, yaw, rng, tone=(0.26, 0.24, 0.22)):
    """A rubber boot that dries upside down on a stake. foot is where its opening is."""
    f = Frame(foot, yaw)
    tube(part, [f(0, 0, 0), f(0.005, 0.14, 0), f(-0.005, 0.27, 0.0), f(0.0, 0.33, 0.02)], [0.068, 0.062, 0.055, 0.05], 8, tone)
    tube(part, [f(0, 0.31, -0.045), f(0, 0.325, 0.05), f(0, 0.33, 0.15), f(0, 0.335, 0.21)], [0.04, 0.05, 0.05, 0.03], 7, shade(tone, 0.9))
    box(part, f, (0, 0.375, 0.08), (0.085, 0.016, 0.27), shade(tone, 0.6), 0.004)


def build_barricade(model, rng):
    """What Ostap has piled up in the middle of the porch: a door, the end of a bed, boards, stakes and wire."""
    part = model.of("Porch")
    wood, old, rust = part("wood"), part("wood_dark"), part("rust")
    (x0, y0, z0), (x1, y1, z1) = low("Props/Barricade"), high("Props/Barricade")
    middle = (z0 + z1) / 2
    # The door stands on its end, and leans.
    f = Frame((x0 + 0.42, y0, middle + 0.03))
    for k in range(4):
        tone = tint(rng, (0.5, 0.46, 0.4), 0.14)
        box(wood, f, (-0.3 + 0.2 * k, 0.62, 0), (0.192, 1.2 + 0.03 * (k % 2), 0.03), tone, 0.004, roll=-0.03)
    for y in (0.24, 0.98):
        box(wood, f, (0, y, -0.03), (0.8, 0.11, 0.03), (0.5, 0.45, 0.38), roll=-0.03)
    beam(wood, f(-0.34, 0.3, -0.03), f(0.34, 0.92, -0.03), 0.026, 0.1, (0.52, 0.47, 0.4), up=(0.6, -0.7, 0))
    t.handwheel(rust, f(0.27, 0.66, 0.03), Z, 0.045, rng, 2, 0.007, sides=3, count=8)
    # The end of an iron bed before it.
    g = Frame((x0 + 0.56, y0, z0 + 0.035), 0.04)
    with Rusting(rust, 1.05, 3.0) as here:
        hoop = [(-0.42, 0.0), (-0.41, 0.85), (-0.3, 1.06), (0.3, 1.1), (0.41, 0.9), (0.42, 0.0)]
        tube(here, [g(x, y, 0) for x, y in hoop], 0.017, 6, (1.0, 0.94, 0.86), False)
        for y in (0.32, 0.84):
            tube(here, [g(-0.41, y, 0), g(0.41, y + 0.01, 0)], 0.012, 5, (0.95, 0.88, 0.8), False)
        for x in steps(-0.27, 0.27, 0.14):
            tube(here, [g(x, 0.32, 0), g(x + rng.uniform(-0.01, 0.02), 0.84, 0)], 0.008, 4, (0.95, 0.88, 0.8), False)
    # Boards nailed across, to both sides, and the stakes that hold all of it.
    for a, b, z, wide in ((0.5, 0.72, z0 - 0.012, 0.15), (1.12, 0.98, z0 - 0.008, 0.13), (0.3, 0.42, z1 + 0.012, 0.17), (0.84, 0.7, z1 + 0.014, 0.15), (1.18, 1.22, z1 + 0.012, 0.12)):
        beam(old, (x0 - 0.0, y0 + a, z), (x1 + 0.03, y0 + b, z), 0.026, wide, tint(rng, (0.5, 0.45, 0.38), 0.16))
        for x, s in ((x0 + 0.1, 0.1), (x1 - 0.08, 0.92)):
            t.rivet(rust, (x, y0 + lerp(a, b, s), z + math.copysign(0.013, z - middle)), (0, 0, math.copysign(1, z - middle)), 0.013)
    for x, lean, top in ((x0 + 0.09, 0.03, 1.5), (x1 - 0.1, -0.02, 1.52), (x1 - 0.22, 0.02, 1.47)):
        tube(old, [(x, y0, middle - 0.02), (x + lean, y0 + top, middle + (-0.08 if x > x1 - 0.15 else 0.07 if x > x0 + 0.5 else 0.0))], [0.035, 0.024], 6, tint(rng, (0.72, 0.64, 0.52), 0.1))
    # His boots dry on two of them.
    his_boot(part("rust"), (x1 - 0.12, y0 + 1.33, middle - 0.08), -1.45, rng)
    his_boot(part("rust"), (x1 - 0.2, y0 + 1.29, middle + 0.07), -1.7, rng)
    # Wire, wound around it.
    for k, y in enumerate((0.58, 0.95, 1.24)):
        points = []
        for n in range(10):
            s = n / 9
            points.append((lerp(x0 + 0.02, x1 - 0.02, s), y0 + y + 0.1 * math.sin(5 * s + 2 * k) + rng.uniform(-0.03, 0.03), z0 - 0.034 + 0.012 * math.sin(9 * s + k)))
        tube(rust, points, 0.0032, 3, (0.95, 0.85, 0.75), False)
        for p in points[1:-1]:
            tube(rust, [(p[0] - 0.013, p[1] - 0.017, p[2] - 0.006), (p[0] + 0.013, p[1] + 0.017, p[2] + 0.004)], 0.0024, 3, (0.95, 0.85, 0.75), False)
    # A tin with the bones of his supper on the edge of the door.
    tin = Frame((x0 + 0.3, y0 + 1.262, middle + 0.02), 0.4)
    stone(old, lambda a, b, c: (x0 + 0.3 + a, y0 + 1.235 + c, middle + 0.02 + b), (-0.19, 0.19), (-0.11, 0.11), (0.0, 0.026), (0.7, 0.62, 0.5), 0.003, True)
    lathe(part("lamp_metal"), tin, [(0.09, 0.0), (0.1, 0.05), (0.092, 0.048), (0.085, 0.01), (0.0, 0.01)], 10, (0.85, 0.8, 0.72))
    for yaw, up in ((0.4, 0.02), (1.7, 0.034)):
        t.fish_bones(part("paint"), Frame(tin(0, up, 0), yaw), 0.17, rng, (0.9, 0.86, 0.75), 5)
    for x, z in ((x0 + 0.1, z0 + 0.03), (x1 - 0.12, z0 + 0.04), (x0 + 0.5, z1 - 0.05), (x1 - 0.05, z1 - 0.08)):
        rubble(part("brick_wall"), x, y0, z, rng, 1.2)


def build_porch(model, rng):
    porch, stair = model.of("Porch"), model.of("Stair")
    south, inner, east, west = Wall("x", -97.7, 1), Wall("z", -12.4, 1), Wall("z", -10.5, -1), Wall("z", -13.9, 1)
    # The net dries on nails along the wall.
    cord = porch("rope")
    a0, a1, top = -12.55, -10.65, 4.72
    def hang(s):
        return top - 0.16 * math.sin(math.pi * ((s * 3) % 1.0)) * 0.8 - 0.05 * s
    def net(s, v):
        """s along the net, v down it."""
        return lerp(a0, a1, s) + 0.03 * math.sin(9 * v + 4 * s), hang(s) - v * (0.92 + 0.1 * math.sin(5 * s))
    for k in range(-5, 13):
        for way in (1, -1):
            line = []
            for n in range(6):
                v = n / 5
                s = k / 12 + way * v * 0.42 + (0 if way > 0 else 0.0)
                if 0 <= s <= 1:
                    line.append(net(s, v))
            if len(line) > 1:
                t.stroke(cord, south, line, 0.0065, (0.66, 0.62, 0.54), rng, 0.02 + 0.004 * way, 1.0, 0.2)
    tube(cord, [south(*net(s, 0.0), 0.03) for s in steps(0, 1, 0.085)], 0.008, 4, (0.55, 0.51, 0.43), False)
    for s in (0.0, 1 / 3, 2 / 3, 0.995):
        a, b = net(s, 0.0)
        t.nail_out(porch("rust"), south, a, b, 0.05)
    for s in (0.09, 0.25, 0.42, 0.58, 0.76, 0.92):
        a, b = net(s, 0.0)
        cast(porch("wood"), south(a, b - 0.012, 0.032), X, [(0.0, -0.035), (0.024, -0.03), (0.024, 0.03), (0.0, 0.035)], 6, (0.8, 0.68, 0.5))
    # His shirt on the inner wall, on a string.
    tube(cord, [inner(-96.55, 4.86, 0.02), inner(-95.6, 4.8, 0.03), inner(-94.5, 4.88, 0.02)], 0.005, 3, (0.8, 0.74, 0.62), False)
    for a in (-96.55, -94.5):
        t.nail_out(porch("rust"), inner, a, 4.86, 0.045)
    flattened(porch("laundry"), inner, lambda p: cloth.shirt(p, Frame((-12.35, 4.8, -95.65), math.pi / 2), rng, (0.4, 0.39, 0.35)), 0.062)
    # Dried mud, from which his feet have cleared a way. He comes from the stair, passes the barricade and goes in.
    silt = porch("silt")
    silt_along(silt, (-12.7, -10.5), -97.7, 1, rng, FLOOR, "x", 0.32, 0.035)
    silt_along(silt, (-96.8, -93.7), -12.4, 1, rng, FLOOR, "z", 0.42, 0.04)
    silt_along(silt, (-97.7, -95.5), -10.5, -1, rng, FLOOR, "z", 0.24, 0.03)
    silt_along(silt, (-12.4, -10.5), -93.4, -1, rng, FLOOR, "x", 0.5, 0.045)
    silt_along(stair("silt"), (-13.9, -10.8), -92.2, -1, rng, UPPER, "x", 0.24, 0.03)
    for x, z, yaw, long in ((-12.05, -94.2, 0.5, 0.24), (-12.15, -95.0, 2.0, 0.2), (-11.6, -93.8, 1.1, 0.22)):
        t.fish_bones(porch("paint"), Frame((x, FLOOR + 0.004, z), yaw), long, rng)
    for x, z in ((-11.95, -93.75), (-12.2, -94.6), (-11.0, -93.65)):
        rubble(porch("brick_wall"), x, FLOOR, z, rng, 0.8)


def build(model, rng_of):
    for number, make in enumerate((build_keepers, build_pipes, build_lamp_room, build_valves, build_tank, build_outlet, build_barricade, build_porch)):
        make(model, rng_of(60 + number))
