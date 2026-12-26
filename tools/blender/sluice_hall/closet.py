"""The room of Ostap, the last keeper: 2.4 m by 2.2 m, once the chamber of the keeper of the sluice, and
crammed with everything he owns. What stands out from its walls stands on or over his furniture."""

import math

from props import cloth, furniture as fu
from props.geo import Frame, beam, box, grid, lathe, lerp, norm, shade, smoothstep, tint, tube

from .masonry import Wall, flat, mottled, noise, patch, solid, steps, stone, turned
from .place import CEILING_Y, HIDEOUT, KEEPER_HIGH, LEFT_X, PIPE_X, PIPE_Z, PLATFORM_Y, high, low, marker
from .shell import IRON, WEST_DOOR

# Inside of the walls.
X0, X1 = LEFT_X, low("Walls/KeeperWallChannel1")[0]
Z0, Z1 = high("Walls/KeeperWallFar")[2], low("Walls/KeeperWallNear")[2]
LID = low("Walls/KeeperRoof")[1]


def candle(kit, frame, rng):
    """A stub on a lid. It does not burn."""
    lathe(kit("lamp_metal"), frame, [(0.045, 0.0), (0.055, 0.012), (0.045, 0.006), (0, 0.006)], 10, (0.7, 0.66, 0.6))
    tall = rng.uniform(0.035, 0.08)
    lathe(kit("paint"), frame, [(0.026, 0.004), (0.019, 0.015), (0.017, tall), (0.012, tall - 0.003), (0, tall - 0.004)], 8, (0.95, 0.88, 0.68))
    tube(kit("darkness"), [frame(0, tall - 0.004, 0), frame(0.003, tall + 0.012, 0)], 0.0015, 3)


def tin(kit, frame, rng, r=0.045, h=0.11):
    tone = tint(rng, rng.choice(((0.75, 0.7, 0.62), (0.6, 0.46, 0.38), (0.66, 0.66, 0.6))), 0.1)
    lathe(kit("lamp_metal"), frame, [(r, 0.0), (r, h), (r * 0.93, h), (r * 0.92, 0.02), (0, 0.02)], 12, lambda i, j: shade(tone, 1.0 if i < 3 else 0.35))
    for y in (h * 0.33, h * 0.66):
        lathe(kit("lamp_metal"), frame, [(r, y - 0.004), (r + 0.002, y), (r, y + 0.004)], 12, shade(tone, 0.8))


def book(part_paper, part_cover, frame, size, cover, thick=0.03):
    wide, tall = size
    box(part_cover, frame, (0, thick / 2, 0), (wide, thick, tall), cover, 0.003)
    box(part_paper, frame, (0.006, thick / 2, 0), (wide - 0.006, thick - 0.008, tall - 0.012), (0.8, 0.74, 0.6))


def tally(part, wall, a0, a1, b0, b1, count, rng, level=1.0, tall=0.1):
    """Chalk strokes, a day each, crossed out by fives. They end in the middle of a row."""
    a, b = a0, b1
    for group in range(count):
        level_here = level * rng.uniform(0.7, 1.0)
        for i in range(5):
            if i < 4:
                x = a + 0.019 * i + rng.uniform(-0.003, 0.003)
                start, stop = (x + rng.uniform(-0.006, 0.006), b - tall * rng.uniform(0.9, 1.08)), (x, b + rng.uniform(-0.01, 0.01))
            else:
                start, stop = (a - 0.014, b - tall * 0.78), (a + 0.071, b - tall * 0.2)
            along = norm((stop[0] - start[0], stop[1] - start[1], 0))
            wide = rng.uniform(0.0028, 0.0048)
            side = (-along[1] * wide, along[0] * wide)
            points = [wall(start[0] - side[0], start[1] - side[1], 0.004), wall(stop[0] - side[0] * 0.6, stop[1] - side[1] * 0.6, 0.004),
                      wall(stop[0] + side[0] * 0.6, stop[1] + side[1] * 0.6, 0.004), wall(start[0] + side[0], start[1] + side[1], 0.004)]
            flat(part, points, wall.normal, lambda p, k=level_here: (0.95 * k, 0.94 * k, 0.88 * k))
        a += rng.uniform(0.118, 0.132)
        if a > a1 - 0.08:
            a, b = a0 + rng.uniform(-0.01, 0.02), b - tall - rng.uniform(0.035, 0.05)
            if b - tall < b0:
                return


def long_coat(kit, f, rng):
    """An old watchman's coat on a nail: the shoulders have sunk, the front stands open."""
    colour, phase = (0.72, 0.62, 0.45), rng.uniform(0, 6)
    # Rings from the collar down: height, half width, half depth.
    rings = ((0.03, 0.055, 0.035), (-0.03, 0.09, 0.05), (-0.09, 0.15, 0.062), (-0.17, 0.195, 0.072), (-0.34, 0.19, 0.08), (-0.55, 0.182, 0.078),
             (-0.6, 0.18, 0.076), (-0.75, 0.2, 0.082), (-0.95, 0.225, 0.088), (-1.14, 0.24, 0.092))
    # Around the body from one edge of the front to the other. The gap between them widens downward.
    count = 26

    def cloth_at(u, i):
        y, half, deep = rings[i]
        gap = 0.06 + 0.2 * smoothstep(0.0, -1.1, y)
        a = math.pi / 2 + gap + u * (math.tau - 2 * gap)
        fold = 0.016 * math.sin(7 * a + phase) * smoothstep(-0.2, -1.1, y) + 0.007 * math.sin(11 * a + 6 * y)
        x, z = (half + fold) * math.cos(a), (deep + fold) * math.sin(a)
        lit = 0.86 + 9 * fold - (0.16 if i in (5, 6) else 0.0) - 0.12 * smoothstep(-0.8, -1.14, y)
        return f(x, y - 0.35 * abs(x) * smoothstep(-0.2, 0.0, y), z), shade(colour, lit)
    grid(kit("coat"), cloth_at, steps(0, 1, 1 / count), range(len(rings)))
    # The dark lining seen through the open front.
    rows = [[f(s * half * 0.6, y, deep * 0.35) for s in (-1, 0, 1)] for y, half, deep in rings[1:]]
    points = [p for row in rows for p in row]
    faces = [(r * 3 + c, r * 3 + c + 1, r * 3 + c + 4, r * 3 + c + 3) for r in range(len(rows) - 1) for c in (0, 1)]
    kit("coat").add(points, turned(points, faces, (1, 0, 0)), (0.46, 0.37, 0.28))
    # Lapels, a collar, the flaps of two pockets and the buttons that are left.
    for side in (-1, 1):
        lapel = [f(side * 0.02, -0.02, 0.066), f(side * 0.105, -0.05, 0.062), f(side * 0.13, -0.2, 0.088), f(side * 0.05, -0.36, 0.096)]
        kit("coat").add(lapel, turned(lapel, [(0, 1, 2, 3)], (1, 0, 0)), shade(colour, 1.06))
        flap = [f(side * 0.075, -0.72, 0.105), f(side * 0.185, -0.7, 0.078), f(side * 0.19, -0.76, 0.082), f(side * 0.078, -0.785, 0.11)]
        kit("coat").add(flap, turned(flap, [(0, 1, 2, 3)], (1, 0, 0)), shade(colour, 1.08))
        # The sleeves hang down before the sides, a little bent.
        arm = [(side * 0.165, -0.1, 0.0, 0.05, 0.05), (side * 0.205, -0.2, 0.012, 0.062, 0.058), (side * 0.222, -0.42, 0.03, 0.058, 0.054),
               (side * 0.215, -0.6, 0.05, 0.052, 0.05), (side * 0.2, -0.73, 0.07, 0.056, 0.048)]
        cloth.hung_tube(kit("coat"), f, arm, 9, shade(colour, 0.94), 0.005, phase + side, 2)
    collar = [(0.0, 0.055, 0.0, 0.075, 0.052), (0.0, 0.0, 0.006, 0.105, 0.07)]
    cloth.hung_tube(kit("coat"), f, collar, 10, shade(colour, 0.8))
    for y in (-0.42, -0.66, -0.84):
        lathe(kit("lamp_metal"), Frame(f(0.075, y, 0.1)), [(0.011, -0.004), (0.011, 0.004), (0, 0.006)], 6, (0.8, 0.72, 0.5))

def build_floor(kit, rng):
    """Boards over the stones of the pier, laid from wall to wall."""
    z = Z0
    while z < Z1 - 0.02:
        wide = min(rng.uniform(0.15, 0.24), Z1 - z)
        wide = Z1 - z if Z1 - z - wide < 0.07 else wide
        cut = rng.uniform(X0 + 0.7, X1 - 0.7)
        for a, b in ((X0 - 0.02, cut), (cut, X1 + 0.02)):
            tone = tuple(c * (0.72 + 0.2 * noise(a, 0, z, 1.0)) for c in fu.wood(rng))
            box(kit("wood_dark"), Frame(((a + b) / 2, PLATFORM_Y - 0.012 + rng.uniform(-0.003, 0.002), z + wide / 2)), (0, 0, 0), (b - a - 0.006, 0.024, wide - 0.007), tone, hide=("-y",))
        z += wide
    # The threshold under the door, as deep as the wall.
    door_z, wall_x = marker("Props/KeeperDoor")[2], high("Walls/KeeperWallChannel1")[0]
    box(kit("wood_dark"), Frame(((X1 + wall_x) / 2, PLATFORM_Y - 0.02, door_z)), (0, 0, 0), (wall_x - X1 + 0.04, 0.045, 1.0), (0.5, 0.42, 0.34), 0.004, hide=("-y",))
    flat(kit("darkness"), [(X0, PLATFORM_Y - 0.02, Z0), (X1, PLATFORM_Y - 0.02, Z0), (X1, PLATFORM_Y - 0.02, Z1), (X0, PLATFORM_Y - 0.02, Z1)], (0, 1, 0), lambda p: (1.0, 1.0, 1.0))


def build_bunk(kit, rng):
    """It fills the far end of the room from wall to wall, and he lies with his knees drawn up."""
    start, stop = low(HIDEOUT + "Bunk"), high(HIDEOUT + "Bunk")
    # x runs from his head at the wall of the bank toward the door, z out of the wall.
    f = Frame((start[0], PLATFORM_Y, start[2]))
    length, depth, top = stop[0] - start[0], stop[2] - start[2], stop[1] - PLATFORM_Y - 0.16
    for x in (0.1, length - 0.12):
        for z in (0.1, depth - 0.1):
            for row in range(3):
                g = f.moved(x, 0.0, z, rng.uniform(-0.08, 0.08) + (row % 2) * math.pi / 2)
                stone(kit("brick_wall"), lambda a, b, c, g=g: g(a, c, b), (-0.1, 0.1), (-0.06, 0.06), (0.066 * row, 0.066 * row + 0.063), mottled(rng, 0.9, 0.18), 0.006)
    z = 0.0
    while z < depth - 0.03:
        wide = min(rng.uniform(0.12, 0.19), depth - z)
        box(kit("wood"), f, (length / 2, top - 0.02, z + wide / 2), (length, 0.035, wide - 0.008), fu.wood(rng))
        z += wide
    box(kit("wood"), f, (length / 2, top - 0.05, depth - 0.015), (length, 0.14, 0.03), fu.wood(rng), 0.006)
    phase = [rng.uniform(0, 6) for _ in range(5)]

    def straw(x, z):
        edge = min(x, length - x, z, depth - z)
        lump = 0.012 * math.sin(11 * x / length + phase[0]) * math.sin(5 * z / depth + 1)
        return 0.02 + (0.1 + lump) * smoothstep(0.0, 0.07, edge), lump

    def ticking(u, v):
        x, z = 0.02 + u * (length - 0.04), 0.02 + v * (depth - 0.05)
        up, lump = straw(x, z)
        return f(x, top + up, z), shade((0.6, 0.52, 0.4), 0.85 + 5 * lump)
    grid(kit("sailcloth"), ticking, steps(0, 1, 1 / 14), steps(0, 1, 1 / 7))
    cloth.cushion(kit("laundry"), f.moved(0.22, top + 0.11, depth / 2 - 0.02, 0.1), 0.36, 0.13, 0.54, (0.56, 0.5, 0.42), 10)

    def blanket(x0, x1, z0, over, lift, colour, skew=0.0):
        """It lies in low folds on the straw and hangs over the front by `over`."""
        rows = steps(z0, depth - 0.045, 0.11)
        hang = [over * t for t in (0.06, 0.35, 0.7, 1.0)]

        def fold(x, z):
            ridge = math.sin(9 * x + 5 * z + phase[1]) + 0.7 * math.sin(17 * x - 6 * z + phase[2]) + 0.5 * math.sin(4 * x + 13 * z + phase[3])
            return 0.02 * max(0.0, ridge * 0.55) ** 1.5

        def surface(u, row):
            x = lerp(x0, x1, u)
            if row < len(rows):
                z = rows[row]
                x += skew * z / depth
                y = max(straw(x, z)[0], 0.1) + lift + fold(x, z)
            else:
                d = hang[row - len(rows)]
                x += skew
                z = depth + 0.004 + lift * 0.5 + 0.008 * (1 + math.sin(8 * x + phase[4])) * smoothstep(0.0, 0.12, d)
                y = 0.1 + lift + fold(x, depth) - d * (1 + 0.08 * math.sin(3 * x + phase[1]))
            hem = 0.75 if row in (0, len(rows) + 3) or u in (0.0, 1.0) else 1.0
            return f(x, top + y, z), shade(colour, hem * (0.82 + 14 * fold(x, z)))
        grid(kit("sailcloth"), surface, steps(0, 1, 0.09 / (x1 - x0)), range(len(rows) + 4))
    blanket(0.5, length - 0.02, 0.0, 0.22, 0.016, (0.4, 0.34, 0.27))
    blanket(0.95, 1.75, 0.1, 0.16, 0.034, (0.5, 0.26, 0.2), 0.06)
    # Under it: a trunk, boots, wood for the stove.
    fu.trunk(kit, f.moved(1.55, 0.0, 0.34), rng, 0.6, 0.4, 0.22)
    fu.boots(kit, f.moved(0.98, 0.0, 0.5, 0.1), rng)
    for i in range(6):
        g = f.moved(0.52, 0.05 + 0.085 * (i // 3), 0.26 + 0.1 * (i % 3) + 0.05 * (i // 3))
        tube(kit("wood"), [g(-0.18, 0, 0), g(0.16, 0, 0.01)], rng.uniform(0.036, 0.048), 6, tint(rng, (0.7, 0.6, 0.48), 0.18), smooth=False)


def build_above_bunk(kit, rng):
    """A shelf at the head of the bunk, his washing at its foot, his coat between them."""
    wall = Wall("x", Z0, 1)
    wood = kit("wood_dark")
    covers = [(0.42, 0.24, 0.18), (0.25, 0.3, 0.28), (0.5, 0.42, 0.28), (0.24, 0.22, 0.26), (0.4, 0.3, 0.2)]
    for y, x0, x1 in ((4.02, X0 + 0.02, X0 + 1.0), (4.42, X0 + 0.02, X0 + 1.0)):
        box(wood, Frame((x0, y - 0.012, Z0)), ((x1 - x0) / 2, 0, 0.1), (x1 - x0, 0.024, 0.2), fu.wood(rng), 0.0)
        for x in (x0 + 0.12, x1 - 0.12):
            beam(kit("rust"), wall(x, y - 0.17, 0.01), wall(x, y - 0.02, 0.16), 0.016, 0.012, IRON, ends=False)
    f = Frame((X0 + 0.02, 4.02, Z0 + 0.02))
    x = 0.03
    while x < 0.5:
        thick, tall, wide = rng.uniform(0.022, 0.05), rng.uniform(0.18, 0.25), rng.uniform(0.12, 0.16)
        box(kit("paint"), f, (x + thick / 2, tall / 2, wide / 2), (thick, tall, wide), tint(rng, rng.choice(covers), 0.15))
        box(kit("paper"), f, (x + thick / 2, tall - 0.003, wide / 2), (thick - 0.008, 0.008, wide - 0.008), (0.75, 0.68, 0.52))
        x += thick + 0.003
    fu.jars(kit, f.moved(0.76, 0, 0.09), rng, 0.4, 3, 0.02)
    g = Frame((X0 + 0.02, 4.42, Z0 + 0.02))
    for i in range(5):
        tin(kit, g.moved(0.08 + 0.1 * i, 0, 0.08 + 0.03 * (i % 2)), rng, 0.042, rng.uniform(0.08, 0.13))
    for i in range(3):
        book(kit("paper"), kit("paint"), g.moved(0.75, 0.034 * i, 0.09, rng.uniform(-0.25, 0.25)), (0.22, 0.15), tint(rng, rng.choice(covers), 0.15))
    # The strokes of his days begin where the shelf ends.
    tally(kit("paint"), wall, X0 + 1.08, X1 - 0.08, 3.62, 4.5, 62, rng, 0.95)
    # The line from the coat to the wall of the door, with two foot-cloths, a shirt and one sock.
    line_z, y = Z0 + 0.5, 4.86
    a, b = (X0 + 0.02, y, line_z), (X1 - 0.02, y - 0.02, line_z + 0.03)
    fu.hanging_line(kit, a, b, rng, 0.04, 0.004, 8)
    cloth.shirt(kit("laundry"), Frame((X1 - 0.62, y - 0.06, line_z + 0.02), 0.1), rng, (0.62, 0.58, 0.5), 0.72)
    for off, wide, long, colour in ((1.32, 0.2, 0.36, (0.52, 0.49, 0.42)), (1.08, 0.17, 0.42, (0.46, 0.42, 0.36))):
        rag(kit, (X0 + off, y - 0.035, line_z), wide, long, colour, rng)
    long_coat(kit, Frame((X0 + 0.1, 3.98 + 0.82, Z0 + 0.42), math.pi / 2), rng)


def rag(kit, top, wide, long, colour, rng):
    """A cloth over a line."""
    x, y, z = top
    phase = rng.uniform(0, 6)
    for side in (-1, 1):
        def at(u, v, s=side):
            fold = math.sin(8 * u + phase)
            return (x + (u - 0.5) * wide * (1 - 0.12 * v), y + 0.03 - v * long * (0.8 if s < 0 else 1.0) - 0.01 * fold * v, z + s * (0.008 + 0.012 * v * (1 + fold))), shade(colour, 0.85 + 0.15 * fold)
        grid(kit("laundry"), at, steps(0, 1, 0.2), steps(0, 1, 0.25))


def build_table(kit, rng):
    """A board under the window, as wide as a plate. The bowl is Teofila's: glazed clay, with a cloth over the bread."""
    start, stop = low(HIDEOUT + "Table"), high(HIDEOUT + "Table")
    f = Frame(((start[0] + stop[0]) / 2, PLATFORM_Y, (start[2] + stop[2]) / 2), math.pi / 2)
    length, depth, top = stop[2] - start[2], stop[0] - start[0], stop[1] - PLATFORM_Y
    box(kit("wood_dark"), f, (0, top - 0.018, 0), (length, 0.036, depth), (0.62, 0.52, 0.42), 0.006)
    for x in (-length / 2 + 0.06, length / 2 - 0.06):
        beam(kit("wood_dark"), f(x, 0, -depth / 2 + 0.05), f(x, top - 0.03, -depth / 2 + 0.05), 0.05, 0.05, (0.56, 0.47, 0.38))
        beam(kit("wood_dark"), f(x, 0, depth / 2 - 0.05), f(x, top - 0.03, depth / 2 - 0.05), 0.05, 0.05, (0.56, 0.47, 0.38))
    fu.crate(kit, f.moved(-0.12, 0, 0.0), rng, 0.46, 0.3, 0.26, False)
    fu.lumps(kit, "clay", f.moved(-0.12, 0.14, 0.0), rng, 0.14, 8, 0.1, [(0.8, 0.7, 0.5), (0.66, 0.56, 0.42)])
    on = f.moved(0, top, 0)
    glaze = (0.5, 0.3, 0.17)
    bowl = [(0.045, 0.0), (0.05, 0.012), (0.105, 0.06), (0.118, 0.085), (0.11, 0.084), (0.085, 0.045), (0, 0.03)]
    lathe(kit("clay"), on.moved(0.24, 0, 0.01), bowl, 16, lambda i, j: (0.86, 0.72, 0.42) if i in (2, 3) and j % 2 else shade(glaze, 1.0 - 0.06 * i))
    lathe(kit("paint"), on.moved(0.24, 0.05, 0.01), [(0.088, 0.0), (0, 0.004)], 14, (0.62, 0.5, 0.28))
    tube(kit("wood"), [on(0.2, 0.07, 0.05), on(0.31, 0.105, 0.1)], 0.006, 5, (0.72, 0.58, 0.4))
    tin(kit, on.moved(0.02, 0, -0.06), rng, 0.04, 0.085)
    candle(kit, on.moved(0.03, 0, 0.09), rng)
    # The book in which he counts the pressure.
    g = on.moved(-0.24, 0.0, 0.0, 0.1)
    box(kit("wood_dark"), g, (0, 0.006, 0), (0.33, 0.01, 0.23), (0.42, 0.3, 0.24))
    for side in (-1, 1):
        box(kit("paper"), g, (side * 0.078, 0.018, 0), (0.15, 0.014, 0.21), (0.86, 0.8, 0.64))
        for row in range(8):
            if not (side > 0 and row > 4):
                beam(kit("paint"), g(side * 0.078 - 0.06, 0.0258, -0.085 + 0.022 * row), g(side * 0.078 + rng.uniform(0.02, 0.06), 0.0258, -0.085 + 0.022 * row), 0.004, 0.001, (0.2, 0.2, 0.24), ends=False)
    tube(kit("wood"), [on(-0.1, 0.006, 0.12), on(0.02, 0.006, 0.13)], 0.0045, 5, (0.8, 0.5, 0.3))


def build_stove(kit, rng):
    """A hearth of old bricks with an iron top, knee-high. The door with the fire is stoves.tscn, in the middle
    of the side toward the room; nothing here stands out there."""
    start, stop = low(HIDEOUT + "Stove"), high(HIDEOUT + "Stove")
    middle, front = (start[2] + stop[2]) / 2, stop[0] - 0.02
    top = stop[1] - 0.045

    def burnt(p):
        """Black around the door and below the plate."""
        door = math.hypot((p[2] - middle) * 0.9, (p[1] - PLATFORM_Y - 0.66) * 1.2) if p[0] > front - 0.01 else 1.0
        k = (0.95 + 0.2 * noise(*p, 1.6)) * (1 - 0.6 * smoothstep(0.5, 0.2, door)) * (1 - 0.35 * smoothstep(top - 0.2, top, p[1]))
        return tuple(c * k for c in (0.86, 0.8, 0.76))
    solid(kit("zone_6_hearth"), (start[0] - 0.05, PLATFORM_Y - 0.05, start[2]), (front, top, stop[2]), ["+x", "-z", "+z"], burnt, 0.12)
    rust, tone = kit("rust"), (0.52, 0.45, 0.42)
    for z in (start[2], stop[2]):
        side = 1 if z > middle else -1
        box(rust, Frame((front, 0, z)), (0.004, (PLATFORM_Y + top) / 2, -side * 0.024), (0.01, top - PLATFORM_Y, 0.05), tone, hide=("-x", "-y", "+y"))
    plate = kit("iron")
    f = Frame(((start[0] + stop[0]) / 2, stop[1], middle), math.pi / 2)
    box(plate, f, (0, -0.0225, 0.0), (stop[2] - start[2] + 0.02, 0.045, stop[0] - start[0] + 0.02), (0.42, 0.38, 0.36), 0.008)
    lathe(plate, f.moved(0.14, 0.0, 0.14), [(0.12, 0.0), (0.116, 0.005), (0.106, 0.005), (0.102, 0.0)], 14, (0.6, 0.52, 0.46))
    fu.kettle(kit, f.moved(0.14, 0.004, 0.14, 2.2), rng)
    fu.pot(kit, f.moved(-0.2, 0.0, 0.16, 0.4), rng, 0.095, True, 10)

    # The pipe goes up through the roof of the room and through the vault of the hall. Its joints leak smoke.
    foot, ends = stop[1] - 0.02, CEILING_Y + 0.05
    joints = [foot, 4.62, LID + 0.36, 6.7, ends]
    lean = [0.0, 0.01, -0.008, 0.012, 0.0]
    radius = 0.075
    for i in range(4):
        a, b = joints[i], joints[i + 1]
        dark = 0.6 if i < 2 else 0.8
        tube(rust, [(PIPE_X + lean[i], a, PIPE_Z), (PIPE_X + lean[i + 1], b, PIPE_Z)], radius, 12, (0.66 * dark, 0.55 * dark, 0.5 * dark), False)
        if i:
            tube(rust, [(PIPE_X + lean[i], a - 0.045, PIPE_Z), (PIPE_X + lean[i], a + 0.045, PIPE_Z)], radius + 0.01, 12, (0.5, 0.42, 0.38), smooth=False)
    for y in (LID - 0.01, KEEPER_HIGH[1] + 0.01):
        tube(rust, [(PIPE_X, y - 0.015, PIPE_Z), (PIPE_X, y + 0.015, PIPE_Z)], 0.14, 12, (0.45, 0.38, 0.35), smooth=False)
    beam(rust, (LEFT_X - 0.02, 6.9, PIPE_Z), (PIPE_X - 0.08, 6.9, PIPE_Z), 0.03, 0.012, tone, ends=False)
    # Her gun or anybody's socks can dry on this rail before the stove; it stands out as far as the plate.
    for z in (start[2] + 0.02, stop[2] - 0.02):
        beam(rust, (front - 0.02, top - 0.03, z), (stop[0] + 0.045, top - 0.03, z), 0.012, 0.012, tone, ends=False)
    tube(rust, [(stop[0] + 0.045, top - 0.03, start[2] + 0.01), (stop[0] + 0.045, top - 0.03, stop[2] - 0.01)], 0.007, 5, tone)


def build_map(kit, rng):
    """The drains as he knows them, drawn by himself on two sheets, on the wall beside his stool."""
    wall = Wall("x", Z1, -1)
    centre = X0 + 1.42

    def at(u, v, out=0.0):
        """u to the right as the reader sees it, v up."""
        return wall(centre - u, 4.2 + v, out + 0.014 + 0.004 * math.sin(3 * u + 5 * v))
    rows = [[at(u, v) for u in steps(-0.56, 0.56, 0.16)] for v in steps(-0.38, 0.38, 0.19)]

    def aged(p):
        k = 0.8 + 0.18 * noise(p[0] * 2, p[1] * 2, p[2], 1.4)
        return k, k * 0.95, k * 0.8
    patch(kit("paper"), rows, wall.normal, aged)

    def line(points, wide, red=False):
        part, wide = kit("paint"), wide * 1.5
        for (u0, v0), (u1, v1) in zip(points, points[1:]):
            along = norm((u1 - u0, v1 - v0, 0))
            side = (-along[1] * wide / 2, along[0] * wide / 2)
            quad = [at(u0 - side[0], v0 - side[1], 0.003), at(u1 - side[0], v1 - side[1], 0.003),
                    at(u1 + side[0], v1 + side[1], 0.003), at(u0 + side[0], v0 + side[1], 0.003)]
            flat(part, quad, wall.normal, lambda p: (1.0, 0.16, 0.1) if red else (0.2, 0.2, 0.24))

    def room(u, v, wide, tall):
        # Rooms are shaded with a thin brown wash.
        flat(kit("paper"), [at(u, v, 0.0015), at(u + wide, v, 0.0015), at(u + wide, v + tall, 0.0015), at(u, v + tall, 0.0015)], wall.normal,
             lambda p: (0.6, 0.47, 0.33))
        line([(u, v), (u + wide, v), (u + wide, v + tall), (u, v + tall), (u, v)], 0.007)
    room(-0.12, -0.1, 0.36, 0.17)
    line([(0.24, -0.01), (0.4, 0.0), (0.46, 0.06), (0.53, 0.05)], 0.011)
    line([(0.24, -0.03), (0.41, -0.02), (0.47, 0.04), (0.53, 0.03)], 0.005)
    line([(-0.12, -0.02), (-0.3, -0.015), (-0.34, -0.02)], 0.011)
    line([(-0.12, 0.04), (-0.2, 0.09), (-0.31, 0.085), (-0.34, 0.04)], 0.006)
    room(-0.51, -0.1, 0.18, 0.15)
    line([(-0.5, -0.03), (-0.54, -0.05)], 0.02, True)
    line([(-0.1, 0.27), (0.02, 0.16), (0.06, 0.07)], 0.005)
    line([(0.3, 0.33), (0.24, 0.2), (0.17, 0.07)], 0.005)
    line([(0.1, -0.1), (0.13, -0.22), (0.05, -0.34)], 0.005)
    line([(-0.45, -0.1), (-0.42, -0.24), (-0.3, -0.33)], 0.005)
    for t in steps(0, math.tau, math.tau / 14)[:-1]:
        line([(-0.42 + 0.12 * math.cos(t), -0.025 + 0.12 * math.sin(t)), (-0.42 + 0.12 * math.cos(t + 0.4), -0.025 + 0.12 * math.sin(t + 0.4))], 0.007, True)
    for u, v in ((-0.54, 0.36), (0.54, 0.36), (0.0, 0.365), (-0.53, -0.36), (0.54, -0.35)):
        tube(kit("rust"), [at(u, v, -0.01), at(u, v, 0.012)], 0.007, 5, (0.7, 0.6, 0.5))
    # Below it small notes on nails: figures of the pressure.
    for i in range(4):
        u, v = -0.4 + 0.27 * i + rng.uniform(-0.04, 0.04), -0.52 + rng.uniform(-0.04, 0.03)
        tilt = rng.uniform(-0.012, 0.012)
        flat(kit("paper"), [at(u, v - 0.06), at(u + 0.1, v - 0.06 + tilt), at(u + 0.1, v + 0.07 + tilt), at(u, v + 0.07)], wall.normal, lambda p, k=rng.uniform(0.7, 0.95): (k, k * 0.95, k * 0.82))
        for row in range(4):
            line([(u + 0.015, v + 0.045 - 0.026 * row), (u + rng.uniform(0.05, 0.085), v + 0.045 - 0.026 * row)], 0.0025)


def build_curtain(kit, rng):
    """Sacking on a rod in the doorway to the porch, drawn aside against the reveal."""
    z0, z1, lintel = WEST_DOOR
    rod = lintel - 0.07
    x = LEFT_X - 0.12
    tube(kit("rust"), [(x, rod, z0 - 0.02), (x, rod, z1 + 0.02)], 0.009, 6, IRON)
    phase = rng.uniform(0, 6)

    def fold(u, v):
        """u runs along the reveal, v down."""
        wave = math.sin(26 * u + phase) + 0.4 * math.sin(41 * u + 2 * v + phase)
        reach = 0.32 * (1 + 0.12 * v)
        return (x + 0.08 - u * reach, rod + 0.02 - v * (rod - PLATFORM_Y - 0.06 + 0.03 * math.sin(7 * u)), z0 + 0.034 + 0.018 * wave * (0.6 + 0.4 * v)), shade((0.5, 0.42, 0.3), 0.8 + 0.16 * wave)
    # It is seen from both sides.
    for turn in (lambda u: u, lambda u: 1 - u):
        grid(kit("sluice_works_sacking"), lambda u, v, t=turn: fold(t(u), v), steps(0, 1, 1 / 22), steps(0, 1, 0.16))


def build(batch, rng_of):
    kit = fu.Kit(batch, "Closet", "ClosetCloth")
    for number, make in enumerate((build_floor, build_bunk, build_above_bunk, build_table, build_stove, build_map, build_curtain)):
        make(kit, rng_of(number))
