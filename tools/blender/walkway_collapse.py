"""What the opening of the old sluice brings down between the stairs of the sluice hall and the upper walkway:
level/walkway_collapse.tscn. Everything is in the coordinates of the level.

Heap is the load of earth, bricks, blocks of stone and broken timber that fills the end of the landing from
wall to wall and up into the hole. On the other side it slopes down through the opening to the edge of the
walkway. Its solid parts are the blocks of the scene, and its slopes follow them. Vault takes the place of the
LandingVault of zone_6.py once it has fallen: the same vault with a ragged hole. Cavity is what is seen
through the hole: the ends of the broken courses, and the earth above them.
"""

import math
import pathlib
import random
import sys

import bpy

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402
import zone_6  # noqa: E402
import zone_blocks  # noqa: E402
from hall_structure import inside, triangulate  # noqa: E402
from props.geo import Batch, add, beam, cross, grid, lerp, mul, norm, shade, smoothstep, spread, sub, tint  # noqa: E402
from sluice import shapes  # noqa: E402
from sluice_hall import masonry  # noqa: E402
from sluice_hall.place import BLOCKS, CEILING_Y, ZONE  # noqa: E402

SOLID = {path.split("/")[-1]: block for path, block in zone_blocks.read("../walkway_collapse").blocks.items()}
FRONT, BACK = SOLID["Front"], SOLID["Back"]

FLOOR_Y = float(BLOCKS["Connections/LandingFloor"].high[1])
LEFT_X, RIGHT_X = float(BLOCKS["Connections/LandingWallRight"].high[0]), float(BLOCKS["Connections/StairWallLeft"].low[0])
# The opening to the walkway: from the wall on the left to this edge, and where the vault ends over it.
OPENING_X = float(BLOCKS["Connections/LandingWallEnd"].low[0])
WALL_END_Z = float(BLOCKS["Connections/LandingWallEnd"].high[2])
VAULT_START_Z = float(BLOCKS["Connections/StairRamp"].high[2]) + 0.12

# The vault, as zone_6.py builds it.
SPRING_Y = zone_6.VAULT_SPRING_Y + 0.02
WIDTH, RISE = RIGHT_X - LEFT_X, zone_6.VAULT_CROWN_Y - zone_6.VAULT_SPRING_Y - 0.02
RADIUS = ((WIDTH / 2) ** 2 + RISE ** 2) / (2 * RISE)
HALF_TURN = math.asin(WIDTH / 2 / RADIUS)
ARC_M = 2 * HALF_TURN * RADIUS
COURSE, BRICK = 2.0 / 28, 0.25
# How thick it is: two layers of bricks.
THICK = 0.25
# The middle of the hole, along the arc and along z, and half its size.
HOLE_AT, HOLE_HALF = (ARC_M * 0.47, -68.05), (1.22, 1.28)
# The highest place of the cavity above the hole.
CAVITY_TOP_Y = 9.35

# The material of the loose bricks is that of new ones, so these make them as dark and as grey as the walls are.
OLD_BRICK = [(0.42, 0.48, 0.51), (0.33, 0.40, 0.44), (0.22, 0.29, 0.34), (0.50, 0.50, 0.46), (0.31, 0.32, 0.32), (0.39, 0.53, 0.58)]
EARTH = (0.86, 0.80, 0.74)
MORTAR = (0.52, 0.50, 0.45)
STONE = (0.58, 0.56, 0.52)
RUBBLE = (0.56, 0.53, 0.48)
OAK = (0.72, 0.66, 0.58)
BRICKS, EARTHY, BLOCK, WOOD, LIME = "sluice_works_loose_brick", "silt", "zone_6_slab", "wood_dark", "sluice_works_mortar"


# --- The heap --------------------------------------------------------------------------------


def slope(block, z):
    """The height of the slope of a solid ramp at z, also beyond its two ends."""
    foot, head = (block.low[2], block.high[2]) if block is FRONT else (block.high[2], block.low[2])
    return FLOOR_Y + (float(block.high[1]) - FLOOR_Y) * (z - float(foot)) / float(head - foot)


def front_y(x, z):
    """The surface toward the landing. It goes up through the hole, less steeply there."""
    y = slope(FRONT, z)
    top = SPRING_Y + 0.35
    if y > top:
        y = top + (y - top) * 0.45
    swell = 0.17 * shapes.rough((x, 0.0, z), 1.1, 4.0) + 0.07 * shapes.rough((x, 0.0, z), 3.1, 9.0)
    # It lies higher against the walls, where it cannot roll away, and runs out thin on the floor.
    aside = smoothstep(0.7, 0.0, min(x - LEFT_X, RIGHT_X - x)) * 0.14
    foot = smoothstep(FLOOR_Y - 0.15, FLOOR_Y + 0.5, y)
    return y + (swell + aside) * foot - 0.03


def back_y(x, z):
    """The surface toward the walkway. It ends above the vault."""
    y = slope(BACK, z)
    swell = 0.15 * shapes.rough((x, 3.0, z), 1.2, 14.0) + 0.06 * shapes.rough((x, 3.0, z), 3.3, 2.0)
    return y + swell * smoothstep(FLOOR_Y - 0.15, FLOOR_Y + 0.5, y) - 0.03


def earth(p):
    k = 0.80 + 0.36 * shapes.rough(p, 1.9, 5.0) + 0.18 * shapes.rough(p, 6.0, 1.0)
    return tuple(min(1.0, max(0.05, a * k)) for a in EARTH)


def normal_of(height, x, z):
    d = 0.08
    return norm((height(x - d, z) - height(x + d, z), 2 * d, height(x, z - d) - height(x, z + d)))


def lying(part, at, up, size, colour, rng, sunk=0.4, chamfer=0.0, lean=0.35):
    """A brick, a block or a timber thrown on the slope: size is its length, width and height."""
    up = norm(add(up, tuple(rng.gauss(0, lean) for _ in range(3))))
    turn = rng.uniform(0, math.tau)
    side = norm(cross(up, (math.cos(turn), 0.3 * math.sin(3 * turn), math.sin(turn))))
    middle = add(at, mul(up, size[2] * (0.5 - sunk)))
    beam(part, sub(middle, mul(side, size[0] / 2)), add(middle, mul(side, size[0] / 2)), size[1], size[2], colour, chamfer, up)


def chunk(batch, at, up, turn, courses, rng):
    """A piece of the vault that still holds together: bricks in courses on a bed of mortar."""
    w = norm(up)
    u = norm(cross(w, (math.cos(turn), 0.0, math.sin(turn))))
    v = cross(w, u)
    bricks, mortar = batch.part("Heap", BRICKS), batch.part("Heap", LIME)
    longest = 3
    beam(mortar, sub(at, mul(u, 0.30)), add(at, mul(u, 0.30)), courses * 0.076 - 0.05, 0.20, tint(rng, MORTAR, 0.1), 0.02, w)
    for layer in range(2):
        for course in range(courses):
            for k in range(longest):
                if rng.random() < 0.16 + 0.34 * (course in (0, courses - 1)) * (k in (0, longest - 1)):
                    continue
                a = (k - (longest - 1) / 2) * 0.262 + (0.0 if (course + layer) % 2 else 0.13) - 0.065
                b, c = (course - (courses - 1) / 2) * 0.076, (layer - 0.5) * 0.128
                middle = add(at, add(add(mul(u, a), mul(v, b)), mul(w, c)))
                half = mul(u, rng.choice((0.125, 0.125, 0.125, 0.08)))
                beam(bricks, sub(middle, half), add(middle, half), 0.064, 0.118, tint(rng, rng.choice(OLD_BRICK), 0.12), 0.0, w)


def splintered(part, a, b, width, height, colour, rng, up=(0.0, 1.0, 0.0)):
    """A beam that has broken off at b: its fibres end at different places."""
    shapes.timber(part, a, b, width, height, lambda p: shade(colour, 0.9 + 0.25 * shapes.rough(p, 2.0)), up, 0.012, 4,
                  lambda t, k=rng.uniform(-0.04, 0.04): (0.0, k * math.sin(math.pi * t), 0.0))
    along = norm(sub(b, a))
    u, v, _ = shapes.basis(along, up)
    for i in range(3):
        for j in range(2):
            root = add(b, add(mul(u, ((i + 0.5) / 3 - 0.5) * width * 0.92), mul(v, ((j + 0.5) / 2 - 0.5) * height * 0.9)))
            tip = add(root, add(mul(along, rng.uniform(0.05, 0.32)), mul(u, rng.uniform(-0.02, 0.02))))
            beam(part, sub(root, mul(along, 0.05)), tip, width / 3 * 0.8, height / 2 * 0.7, shade(colour, rng.uniform(1.05, 1.35)), 0.0, up)


def heap(batch, rng):
    under = masonry.UNDER
    ground = batch.part("Heap", EARTHY)
    zs = spread(-69.75, -66.55, 32)
    grid(ground, lambda x, z: ((x, front_y(x, z), z), earth((x, front_y(x, z), z))), spread(LEFT_X - under, RIGHT_X + under, 24), zs)
    # The other way round, so that its front is above.
    grid(ground, lambda x, z: ((x, back_y(x, z), z), earth((x, back_y(x, z), z))), spread(LEFT_X - under, RIGHT_X, 20), spread(-63.95, -66.45, 20)[::-1])

    for height, count, (x0, x1), (z0, z1) in ((front_y, 280, (LEFT_X, RIGHT_X), (-69.9, -67.0)), (back_y, 130, (LEFT_X, OPENING_X + 0.2), (-66.0, -63.95))):
        for _ in range(count):
            x, z = rng.uniform(x0 + 0.1, x1 - 0.1), rng.uniform(z0, z1)
            whole = rng.random() < 0.6
            y = max(height(x, z), FLOOR_Y)
            is_flat = y < FLOOR_Y + 0.05
            lying(batch.part("Heap", BRICKS), (x, y, z), (0.0, 1.0, 0.0) if is_flat else normal_of(height, x, z),
                  (0.25 if whole else rng.uniform(0.09, 0.17), 0.12, 0.065), tint(rng, rng.choice(OLD_BRICK), 0.14), rng,
                  0.02 if is_flat else rng.uniform(0.0, 0.4), 0.0, 0.02 if is_flat else 0.45)
        # What has broken into small pieces lies between them, so that little of the earth is bare.
        for _ in range(count * 4 // 5):
            x, z = rng.uniform(x0 + 0.03, x1 - 0.03), rng.uniform(z0, z1)
            y = max(height(x, z), FLOOR_Y)
            is_mortar = rng.random() < 0.3
            lying(batch.part("Heap", LIME if is_mortar else BRICKS), (x, y, z), normal_of(height, x, z), tuple(rng.uniform(0.03, 0.10) for _ in range(3)),
                  tint(rng, MORTAR if is_mortar else rng.choice(OLD_BRICK), 0.18), rng, 0.15, 0.0, 0.8)
        for _ in range(count // 8):
            x, z = rng.uniform(x0 + 0.05, x1 - 0.05), rng.uniform(z0 + 0.1, z1)
            size = rng.uniform(0.05, 0.16)
            shapes.stone(batch.part("Heap", "sluice_works_rubble"), (x, max(height(x, z), FLOOR_Y) + size * 0.15, z), (size * 1.2, size * 0.8, size),
                         tint(rng, RUBBLE, 0.2), rng.uniform(0, 60))
    # What has rolled on to the head of the stairs is the first of it that she sees from the water. It lies flat,
    # because nothing here is solid.
    for k in range(48):
        x, z = rng.uniform(LEFT_X + 0.15, RIGHT_X - 0.15), lerp(-69.7, -72.1, rng.random() ** 1.5)
        size = (rng.choice((0.25, 0.25, 0.14)), 0.12, 0.065) if k % 2 else tuple(rng.uniform(0.03, 0.09) for _ in range(3))
        lying(batch.part("Heap", BRICKS), (x, FLOOR_Y, z), (0.0, 1.0, 0.0), size, tint(rng, rng.choice(OLD_BRICK), 0.14), rng, 0.02, 0.0, 0.03)
    # Dressed stones out of the wall and the ribs, the larger ones below.
    for x, z, long, wide, high in ((2.10, -69.10, 0.62, 0.42, 0.30), (3.02, -69.28, 0.48, 0.36, 0.26), (4.42, -69.05, 0.70, 0.40, 0.32), (3.72, -68.72, 0.55, 0.40, 0.28),
                                   (2.55, -68.42, 0.50, 0.34, 0.30), (4.60, -68.28, 0.44, 0.34, 0.26), (3.25, -68.10, 0.58, 0.36, 0.30), (1.98, -67.95, 0.46, 0.34, 0.28),
                                   (4.02, -67.72, 0.42, 0.32, 0.26), (2.85, -67.55, 0.40, 0.30, 0.24)):
        lying(batch.part("Heap", BLOCK), (x, front_y(x, z), z), normal_of(front_y, x, z), (long, wide, high), tint(rng, STONE, 0.12), rng, 0.32, 0.03, 0.4)
    for x, z, long, wide, high in ((2.25, -64.55, 0.55, 0.38, 0.28), (3.15, -64.75, 0.50, 0.34, 0.28), (2.60, -65.35, 0.44, 0.34, 0.24)):
        lying(batch.part("Heap", BLOCK), (x, back_y(x, z), z), normal_of(back_y, x, z), (long, wide, high), tint(rng, STONE, 0.12), rng, 0.32, 0.03, 0.4)
    for x, z, turn, courses in ((2.62, -68.92, 0.4, 6), (4.05, -68.35, 2.1, 7), (3.10, -67.75, 1.2, 6), (2.20, -68.35, 2.8, 5), (4.45, -67.75, 0.9, 5)):
        up = norm(add(normal_of(front_y, x, z), (rng.gauss(0, 0.35), 0.0, rng.gauss(0, 0.25))))
        chunk(batch, add((x, front_y(x, z), z), mul(up, 0.05)), up, turn, courses, rng)
    chunk(batch, (2.95, back_y(2.95, -65.1) + 0.05, -65.1), normal_of(back_y, 2.95, -65.1), 1.0, 5, rng)
    # Timber from the floor above: one leans out of the hole, others stick out of the heap.
    wood = batch.part("Heap", WOOD)
    for a, b, width, high in (((3.55, 9.0, -67.05), (2.55, 6.35, -69.35), 0.17, 0.20), ((4.35, 5.9, -67.8), (4.50, 7.05, -69.45), 0.15, 0.17),
                              ((2.9, 6.3, -67.6), (1.98, 7.15, -68.85), 0.13, 0.16), ((3.2, 5.75, -68.2), (4.10, 5.80, -69.85), 0.16, 0.13),
                              ((2.1, 6.2, -65.9), (2.75, 7.0, -64.75), 0.15, 0.17), ((3.15, 5.66, -70.35), (4.45, 5.65, -71.75), 0.17, 0.07)):
        splintered(wood, a, b, width, high, tint(rng, OAK, 0.1), rng)


# --- The vault and the hole ------------------------------------------------------------------


def on_vault(along, z, out=0.0):
    """A place on the underside of the vault, or so far above it."""
    turn = along / RADIUS - HALF_TURN
    r = RADIUS + out
    return (LEFT_X + WIDTH / 2 + r * math.sin(turn), SPRING_Y + RISE - RADIUS + r * math.cos(turn), z)


def hole_ends(rng):
    """For each course that is broken: where it ends along the arc and on both sides along z."""
    first = round((HOLE_AT[0] - HOLE_HALF[0]) / COURSE)
    last = round((HOLE_AT[0] + HOLE_HALF[0]) / COURSE)
    ends = []
    for course in range(first, last):
        across = ((course + 0.5) * COURSE - HOLE_AT[0]) / HOLE_HALF[0]
        half = HOLE_HALF[1] * max(0.0, 1 - abs(across) ** 2.4) ** 0.55
        z = []
        for side in (-1, 1):
            torn = half * (1 + 0.22 * shapes.rough((across * 1.5, side * 2.0, 0.0), 1.0, 7.0)) + rng.choice((-0.125, 0.0, 0.0, 0.125))
            shift = 0.0 if course % 2 else BRICK / 2
            z.append(round((HOLE_AT[1] + side * max(torn, 0.2) - shift) / BRICK) * BRICK + shift)
        ends.append((course * COURSE, z[0], z[1]))
    return ends


def broken_vault(batch, vaults, ends, rng):
    outline = [(0.0, VAULT_START_Z)]
    zs = masonry.steps(VAULT_START_Z, WALL_END_Z, 0.6)
    alongs = [ARC_M * k / 9 for k in range(10)]
    outline = ([(a, VAULT_START_Z) for a in alongs] + [(ARC_M, z) for z in zs[1:]] + [(a, WALL_END_Z) for a in alongs[-2::-1]] + [(0.0, z) for z in zs[-2:0:-1]])
    hole = []
    for along, near, _ in ends:
        hole += [(along, near), (along + COURSE, near)]
    for along, _, far in reversed(ends):
        hole += [(along + COURSE, far), (along, far)]
    hole = [q for k, q in enumerate(hole) if math.dist(q, hole[k - 1]) > 1e-6]
    inner = [(a, z) for a in alongs[1:-1] for z in zs[1:-1] if not inside(hole, a, z)]
    flat, triangles = triangulate(outline, [hole], inner)
    points = [on_vault(a, z) for a, z in flat]

    def colour(p):
        foot = smoothstep(0.35, 0.0, min(p[0] - LEFT_X, RIGHT_X - p[0]))
        k = (0.92 + 0.16 * masonry.noise(*p, 0.7)) * (1 - 0.35 * foot)
        near = min(math.hypot((p[0] - on_vault(a, z)[0]), p[2] - z) for a, z in hole[::3])
        k *= 1 - 0.3 * smoothstep(0.45, 0.0, near)
        return k, k * 0.98, k * 0.95
    batch.part("Vault", "brick_arch").add(points, masonry.turned(points, triangles, (0, -1, 0)), [colour(p) for p in points], True)
    vaults.metres["Vault"] = [(z, a) for a, z in flat]

    bricks, mortar = batch.part("Cavity", BRICKS), batch.part("Cavity", LIME)
    # The thickness of the vault around the hole, behind the broken bricks.
    middle = on_vault(*HOLE_AT)
    for k, q in enumerate(hole):
        previous = hole[k - 1]
        face = [on_vault(*previous), on_vault(*q), on_vault(*q, THICK), on_vault(*previous, THICK)]
        mortar.add(face, masonry.turned(face, [(0, 1, 2, 3)], lambda p: sub(middle, p)), [shade(MORTAR, 0.62)] * 4)
    for along, near, far in ends:
        for z, side in ((near, 1), (far, -1)):
            for layer in range(2):
                if rng.random() < 0.2:
                    continue
                out, reach = 0.066 + 0.125 * layer, rng.choice((0.03, 0.05, 0.07, 0.125, 0.125, 0.19))
                a, b = on_vault(along + COURSE / 2, z - side * 0.10, out), on_vault(along + COURSE / 2, z + side * reach, out - rng.uniform(0.0, 0.03))
                up = norm(sub(on_vault(along + COURSE / 2, z, 1.0), on_vault(along + COURSE / 2, z)))
                beam(bricks, a, b, 0.062, 0.115, tint(rng, rng.choice(OLD_BRICK), 0.12), 0.0, up)
    # At the two ends of the hole the courses run along its edge.
    for along, near, far, side in ((*ends[0], 1), (*ends[-1], -1)):
        z = near
        while z < far:
            edge = along + (COURSE if side < 0 else 0.0) + side * rng.choice((0.0, 0.02, 0.035))
            beam(bricks, on_vault(edge, z + 0.01, 0.066), on_vault(edge, min(z + 0.24, far), 0.066 - rng.uniform(0, 0.02)), 0.062, 0.115,
                 tint(rng, rng.choice(OLD_BRICK), 0.12), 0.0, (0.0, 1.0, 0.0))
            z += BRICK
    return hole


def cavity(batch, hole, rng):
    """The space from which it has come: earth and rubble that hangs over the vault, wider than the hole at first."""
    count, rings = 26, 7
    middle = on_vault(*HOLE_AT, THICK)
    base = middle[1] - 0.05

    def reach(turn):
        """How far the hole reaches from its middle in this direction."""
        far = 0.0
        while inside(hole, HOLE_AT[0] + far * math.cos(turn), HOLE_AT[1] + far * math.sin(turn)):
            far += 0.03
        return far

    def surface(u, v):
        turn = u * math.tau
        wide = (reach(turn % math.tau) + 0.16) * (1.0 + 0.10 * math.sin(math.pi * min(v * 2.2, 1.0))) * math.cos(min(v, 1.0) * math.pi / 2) ** 0.62
        x, z = middle[0] + wide * math.cos(turn), middle[2] + wide * math.sin(turn)
        low = on_vault(HOLE_AT[0] + (x - middle[0]), z, THICK - 0.04)[1]
        y = lerp(low, CAVITY_TOP_Y, math.sin(v * math.pi / 2))
        n = shapes.rough((x, y, z), 1.6, 31.0) + 0.5 * shapes.rough((x, y, z), 4.0, 8.0)
        inward = 0.14 * n * min(1.0, 4 * v)
        x, z = x - inward * math.cos(turn), z - inward * math.sin(turn)
        k = lerp(0.75, 0.42, v) * (0.9 + 0.35 * n)
        return (x, y - 0.12 * n * v, z), shade(EARTH, max(0.1, k))
    part = batch.part("Cavity", EARTHY)
    vertices, colours = [], []
    for j in range(rings + 1):
        for i in range(count):
            p, c = surface(i / count, j / rings)
            vertices.append(p)
            colours.append(c)
    faces = [(j * count + i, j * count + (i + 1) % count, (j + 1) * count + (i + 1) % count, (j + 1) * count + i) for j in range(rings) for i in range(count)]
    inside_of = (middle[0], base + 0.5, middle[2])
    part.add(vertices, masonry.turned(vertices, faces, lambda p: sub(inside_of, p)), colours, True)
    # Stones and bricks that are still held by the earth.
    for _ in range(60):
        p, _ = surface(rng.random(), rng.uniform(0.12, 0.85))
        towards = norm(sub(inside_of, p))
        if rng.random() < 0.55:
            lying(batch.part("Cavity", BRICKS), p, towards, (rng.uniform(0.12, 0.25), 0.12, 0.065), shade(tint(rng, rng.choice(OLD_BRICK), 0.12), 0.8), rng, 0.45, 0.0, 0.5)
        else:
            size = rng.uniform(0.10, 0.24)
            shapes.stone(batch.part("Cavity", "sluice_works_rubble"), p, (size * 1.2, size * 0.85, size), shade(RUBBLE, rng.uniform(0.6, 0.85)), rng.uniform(0, 60))
    # The stump of the beam whose other half lies in the heap.
    splintered(batch.part("Cavity", WOOD), (4.35, 8.72, -68.45), (3.62, 8.62, -68.38), 0.17, 0.20, shade(OAK, 0.8), rng)


def build():
    zone_6.use_weather()
    batch = Batch()
    vaults = masonry.Vaults(batch)
    heap(batch, random.Random(901))
    rng = random.Random(902)
    ends = hole_ends(rng)
    cavity(batch, broken_vault(batch, vaults, ends, rng), random.Random(903))
    batch.build()
    vaults.lay()
    triangles = batch.triangles()
    print(f"[poltva] walkway_collapse: {sum(triangles.values())} triangles, {triangles}")
    common.split_for_lamps(ZONE.lamps(zone_blocks.read("zone_7_walkway")))
    common.export("walkway_collapse.glb")


common.run(build)
