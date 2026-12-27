"""The walls that divide the sluice hall, over their solid blocks: the wall of the bank, the low vault over
the entry basin, the wall on arches before the gates, the wall and the arch on the platform, and the gallery
with its landing. The hut of the keeper on the wall of the bank is in hut.py."""

import math

from hall_structure import pieces
from props.geo import Frame, add, beam, box, lerp, mix, mul, rope, shade, smoothstep, sub, tint, tube
from sluice.shapes import timber

from . import place
from .masonry import (Face, Skin, Wall, arc, arched, band, brickwork, dyed, flat, mottled, noise, patch, quoins, rubble, steps,
                      stone, turned)
from .place import (BANK_X, BANK_Y, BEHIND_X, BLOCKS, CEILING_Y, CROSS_FAR, CROSS_NEAR, EDGE_X, END_Z, GALLERY_X, GALLERY_Y,
                    KEEPER_LOW, LEFT_X, NEAR_Z, OVERFLOW, PART_LEFT, PART_RIGHT, PLATFORM_Y, ROOM_HIGH, ROOM_LOW,
                    VAULT_HIGH, VAULT_LOW, high, low, streak, third, third_cuts)

IRON = (0.6, 0.52, 0.47)
ROPE = (0.84, 0.76, 0.62)
OLD = [(0.92, 0.86, 0.78), (0.76, 0.72, 0.68), (0.66, 0.6, 0.53), (0.82, 0.76, 0.7)]
# From here to the end wall the wall of the bank has the arch of the overflow, see zone_6.py.
CORNER_Z = KEEPER_LOW[2]
# The openings with an arch below their straight lintel: how high it springs.
SPRING = {"channel": 0.95, "bank": 2.62, "platform": 5.26, "across": 5.24, "window": 5.2, "service": 2.56}


def hole(blocks, axis):
    """The opening between the blocks to its left and right and the one above it: from, to, foot, lintel."""
    left, right, above = (f"Walls/{name}" for name in blocks)
    return high(left)[axis], low(right)[axis], low(above)[1]


# Along x in the wall before the gates, and along z in the others. From the left end to the right one.
CHANNEL = (high("Walls/CrossWall5")[0], EDGE_X, low("Walls/CrossWall7")[1])
BANK_DOOR = hole(("CrossWall3", "CrossWall5", "CrossWall4"), 0)
BROKEN = (high("Walls/CrossWall6")[0], low("Walls/CrossWall9")[0], high("Walls/CrossWall7")[1], low("Walls/CrossWall8")[1])
FAR_DOOR = hole(("PlatformWall1", "PlatformWall3", "PlatformWall2"), 2)
NEAR_DOOR = hole(("PlatformWall3", "PlatformWall5", "PlatformWall4"), 2)
WINDOW = hole(("PlatformWall5", "PlatformWall8", "PlatformWall7"), 2)
ACROSS = hole(("PlatformArch1", "PlatformArch3", "PlatformArch2"), 0)
SERVICE = hole(("WallFarBankSide10", "WallFarBankSide13", "WallFarBankSide12"), 2)
GALLERY_DOORS = [hole(names, 2) for names in (("WallFarBankSide7", "WallFarBankSide10", "WallFarBankSide9"),
                                              ("WallFarBankSide4", "WallFarBankSide7", "WallFarBankSide6"))]
WEST_DOOR = hole(("WallFarBankSide1", "WallFarBankSide4", "WallFarBankSide3"), 2)


def owner_of(path, p):
    """The object of the model to which a place on a block belongs."""
    name = path.split("/")[1]
    if name.startswith("Keeper"):
        return "BankWall_3"
    if name.startswith("Gallery"):
        return "Gallery"
    if name.startswith("EntryVault"):
        return "Entry"
    if name.startswith("Cross"):
        return "Cross_L" if p[0] < -3.0 else "Cross_R"
    if name.startswith(("PlatformWall", "PlatformArch", "EdgePier", "WallPier")):
        return f"Partition_{third(p[2])}"
    if name.startswith("Service") or LEFT_X - 0.6 < p[0] < LEFT_X + 0.01:
        return f"BankWall_{third(p[2])}"
    return f"Bank_{third(p[2])}"


def make_skin():
    x0, x1 = BEHIND_X - 0.1, BEHIND_X
    # What is of timber is built elsewhere.
    timbers = ("Floor/GalleryLanding", "Walls/KeeperPost")
    blocks = {path: b for path, b in BLOCKS.items() if path.startswith(("Floor/", "Walls/")) and not path.startswith(timbers) or path == "Props/WallPier"}
    plugs = [((-1.6, -1.6, -76.6), (1.6, 1.7, -75.9)), ((3.2, 2.6, -76.6), (5.0, 5.7, -75.9))]
    plugs += [((x0, foot, z0), (x1, lintel, z1)) for (z0, z1, lintel), foot in
              ((SERVICE, BANK_Y), (WEST_DOOR, PLATFORM_Y), *((door, GALLERY_Y) for door in GALLERY_DOORS))]
    return Skin(blocks, [(0.0, 0.0, -79.0), (0.0, 5.0, -91.0), (8.0, 4.5, -95.0), (-8.5, 4.0, -94.4)], plugs)


# What zone_6.py makes in another way.
ELSEWHERE = ("Walls/WallNear", "Walls/WallEnd", "Walls/WallPlatformSide", "Walls/Ceiling", "Walls/WallBehind", "Walls/WallBelow",
             "Floor/Bed", "Floor/DryWay", "Floor/Pool", "Floor/Platform")


def is_mine(face):
    middle = face.middle
    up = face.axis == 1 and face.side > 0
    if face.path.startswith(ELSEWHERE) or face.path == "Walls/EntryVault" and face.axis == 1:
        return False
    if up and face.path.startswith(("Floor/Bank", "Floor/FarBank")) and middle[0] > LEFT_X:
        return False
    if face.axis == 0 and face.path.startswith("Floor/") and abs(abs(face.at) - EDGE_X) < 0.01:
        return False
    # Above an opening with an arch.
    if face.axis == 1 and face.side < 0 and face.path.split("/")[1] in (
            "CrossWall4", "CrossWall7", "PlatformWall2", "PlatformWall4", "PlatformWall7", "PlatformArch2", "WallFarBankSide12"):
        return False
    return True


def cut_along_z(face, places):
    if face.axis == 2:
        return [face]
    result, (start, stop) = [], face.v
    ends = [start] + [z for z in sorted(places) if start + 0.05 < z < stop - 0.05] + [stop]
    for z0, z1 in zip(ends, ends[1:]):
        result.append(Face(face.path, face.axis, face.side, face.at, face.u, (z0, z1)))
    return result


def build_skin(batch, rng):
    skin = make_skin()
    walked = 1.0
    for whole in skin.faces():
        if not is_mine(whole):
            continue
        for face in cut_along_z(whole, third_cuts() + [CORNER_Z, ROOM_HIGH[2] + 0.4]):
            on_side = face.axis == 0 and face.side > 0 and abs(face.at - LEFT_X) < 0.01
            if on_side and face.middle[2] < CORNER_Z:
                continue
            up = face.axis == 1 and face.side > 0
            owner = owner_of(face.path, face.point(sum(face.u) / 2, sum(face.v) / 2, 0.03))
            if on_side and face.middle[2] < ROOM_HIGH[2] + 0.4:
                skin.cover(batch.part(owner, "brick_wall"), face, behind_hut, 0.2)
            elif up or face.path.startswith(("Floor/Gallery", "Walls/Keeper")):
                skin.cover(batch.part(owner, "stone"), face, walked)
            else:
                skin.cover(batch.part(owner, "brick_wall"), face, 1.0, 0.7)
    return skin


def behind_hut(p):
    """The wall of the bank at the hut. Inside of his room Ostap has whitewashed it once, long ago. Around that
    it is black from the smoke that leaves the hut through its joints, and below the floor green."""
    x, y, z = p
    inside = min(y - ROOM_LOW[1], ROOM_HIGH[1] + 0.2 - y, z - ROOM_LOW[2], ROOM_HIGH[2] - z)
    lime = smoothstep(-0.35, 0.3, noise(*p, 0.9) + 0.35 * noise(*p, 3.1))
    k = 1.0 + 0.32 * lime
    colour = place.weather(p)
    white = tuple(c * f for c, f in zip(colour, (k, k * 0.985, k * 0.94)))
    around = 1.0 - 0.4 * smoothstep(-0.45, -0.05, inside) * smoothstep(ROOM_LOW[1] - 0.1, ROOM_LOW[1] + 0.6, y)
    return mix(shade(colour, around), white, smoothstep(-0.03, 0.06, inside))


# --- Openings ----------------------------------------------------------------------------

def opening(batch, name, wall, depth, a0, a1, foot, lintel, spring, rng, of_stone=True, sides=(True, True), faces=(True, True), widths=(0.42, 0.27)):
    """A flat arch below the lintel, and stones up the sides on both faces."""
    bricks, slab = batch.part(name, "brick_wall"), batch.part(name, "zone_6_slab")
    middle, half = (a0 + a1) / 2, (a1 - a0) / 2
    arched(bricks, slab if of_stone else None, wall, depth, middle, half, spring, lintel, rng, faces=faces, out=0.03)
    back = Wall(wall.axis, wall.place - wall.facing * depth, -wall.facing)
    for face, is_seen in zip((wall, back), faces):
        if not is_seen:
            continue
        for edge, side, is_there in ((a0, -1, sides[0]), (a1, 1, sides[1])):
            if is_there:
                quoins(slab, face, [(edge, side)], foot, spring, rng, 0.022, widths, (depth / 2, depth / 2))
                stone(slab, face, tuple(sorted((edge - side * 0.02, edge + side * 0.44))), (spring - 0.15, spring), (-depth / 2, 0.05), mottled(rng, 1.0), 0.014)


def lintelled(batch, name, wall, depth, a0, a1, foot, lintel, rng, back=False):
    """A doorway with one long stone over it."""
    slab = batch.part(name, "zone_6_slab")
    stone(slab, wall, (a0 - 0.26, a1 + 0.3), (lintel - 0.003, lintel + 0.27), (-depth, 0.04), mottled(rng, 1.0), 0.016, back)
    for edge, side in ((a0, -1), (a1, 1)):
        quoins(slab, wall, [(edge, side)], foot, lintel, rng, 0.022, (0.34, 0.2), (depth * 0.6, depth * 0.6))


def build_openings(batch, rng):
    cross, depth = Wall("x", CROSS_NEAR, 1), CROSS_NEAR - CROSS_FAR
    a0, a1, lintel = CHANNEL
    opening(batch, "Cross_R", cross, depth, a0, a1, BANK_Y, lintel, SPRING["channel"], rng, sides=(True, False), widths=(0.5, 0.34))
    a0, a1, lintel = BANK_DOOR
    opening(batch, "Cross_L", cross, depth, a0, a1, BANK_Y, lintel, SPRING["bank"], rng)
    ragged(batch, cross, depth, rng)
    # Along z the wall of the platform is seen from the channel, its left end is the far one.
    parting, thick = Wall("z", PART_LEFT, -1), PART_RIGHT - PART_LEFT
    for (a0, a1, lintel), foot, spring in ((FAR_DOOR, PLATFORM_Y, SPRING["platform"]), (NEAR_DOOR, PLATFORM_Y, SPRING["platform"]),
                                           (WINDOW, high("Walls/PlatformWall6")[1], SPRING["window"])):
        opening(batch, f"Partition_{third(a0)}", parting, thick, a0, a1, foot, lintel, spring, rng)
    sill = high("Walls/PlatformWall6")[1]
    stone(batch.part("Partition_2", "zone_6_slab"), parting, (WINDOW[0] - 0.2, WINDOW[1] + 0.2), (sill - 0.13, sill + 0.004), (-thick - 0.05, 0.055), mottled(rng, 1.0), 0.016, True)
    far, near = low("Walls/PlatformArch2")[2], high("Walls/PlatformArch2")[2]
    a0, a1, lintel = ACROSS
    opening(batch, "Partition_3", Wall("x", near, 1), near - far, a0, a1, PLATFORM_Y, lintel, SPRING["across"], rng)
    bank = Wall("z", LEFT_X, 1)
    a0, a1, lintel = SERVICE
    opening(batch, "BankWall_1", bank, LEFT_X - BEHIND_X, a0, a1, BANK_Y, lintel, SPRING["service"], rng, faces=(True, False), widths=(0.36, 0.22))
    for a0, a1, lintel in GALLERY_DOORS:
        lintelled(batch, f"BankWall_{third(a0)}", bank, LEFT_X - BEHIND_X, a0, a1, GALLERY_Y, lintel, rng)


def ragged(batch, wall, depth, rng):
    """The opening over the channel. A stretch of the wall has fallen, so the bricks end in steps all around
    it, and what has fallen on its foot still lies there."""
    bricks = batch.part("Cross_R", "brick_wall")
    x0, x1, foot, lintel = BROKEN
    course = 0.155
    ends = steps(foot, lintel, course)
    for side, edge in ((1, x0), (-1, x1)):
        for y0, y1 in zip(ends, ends[1:]):
            up = (y0 - foot) / (lintel - foot)
            # Less is left in the middle of its height.
            most = 0.12 + 0.5 * abs(2 * up - 1) ** 2.2
            for d0, d1 in ((0.0, depth * 0.5), (depth * 0.5, depth)):
                out = most * rng.uniform(0.25, 1.0)
                stone(bricks, lambda a, b, c, e=edge, s=side: wall(e + s * c, b, -a), (d0 + rng.uniform(-0.02, 0.0), d1 + rng.uniform(0.0, 0.02)),
                      (y0 + 0.004, y1 - 0.004), (-0.05, out), mottled(rng, 0.82, 0.18), 0.01, True)
    # The arch of bricks that is left under the ceiling, thicker at its ends.
    for a in pieces(x0, x1, 0.2, 0.34, rng)[:-1]:
        away = abs(a - (x0 + x1) / 2) / ((x1 - x0) / 2)
        for d0, d1 in ((0.0, depth * 0.5), (depth * 0.5, depth)):
            down = 0.04 + 0.42 * away ** 3 + rng.uniform(0.0, 0.14)
            stone(bricks, lambda p, q, c: wall(p, lintel - c, -q), (a, a + rng.uniform(0.2, 0.3)), (d0 - 0.015, d1 + 0.015), (-0.05, down), mottled(rng, 0.8, 0.18), 0.01, True)
    for a in pieces(x0, x1, 0.13, 0.3, rng)[:-1]:
        for d0, d1 in ((0.0, depth * 0.5), (depth * 0.5, depth)):
            high_ = rng.uniform(0.0, 0.12) + 0.14 * abs(a) / 2.6 * rng.uniform(0.4, 1.0)
            if high_ > 0.03:
                stone(bricks, lambda p, q, c: wall(p, foot + c, -q), (a, a + rng.uniform(0.13, 0.25)), (d0 + (0.02 if d0 == 0.0 else -0.01), d1 - 0.01 * (d1 == depth)), (-0.05, high_), mottled(rng, 0.8, 0.2), 0.012, True)
    # Two iron bars that held the wall together.
    for y in (4.05, 5.55):
        for edge, side in ((x0, 1), (x1, -1)):
            long, droop = rng.uniform(0.5, 1.1), rng.uniform(0.02, 0.3)
            tube(batch.part("Cross_R", "rust"), [wall(edge - side * 0.05, y, -depth / 2), wall(edge + side * long * 0.5, y - droop * 0.2, -depth / 2 + 0.03),
                                                 wall(edge + side * long, y - droop, -depth / 2 + 0.1)], 0.014, 5, IRON)


# --- The low vault over the entry basin --------------------------------------------------

def build_entry(batch, vaults, rng):
    """Small brick arches between iron girders, which carry the street. The foremost girder is
    riveted, and above it the wall goes on up to the ceiling."""
    x0, x1, y = VAULT_LOW[0], VAULT_HIGH[0], VAULT_LOW[1]
    z0, z1 = VAULT_LOW[2], VAULT_HIGH[2]
    bays = 10
    wide, rise = (x1 - x0) / bays, 0.24
    lines = [x0 + wide * i for i in range(bays + 1)]
    for a, b in zip(lines, lines[1:]):
        profile = arc(b - a, rise, 6)
        zs = steps(z1, z0 + 0.1, 0.8)
        rows = [[(a + across, y + up - 0.01, z) for z in zs] for across, up, _ in profile]
        metres = [[(z, along) for z in zs] for _, _, along in profile]

        def colour(p, left=a, right=b):
            foot = smoothstep(0.3, 0.0, min(p[0] - left, right - p[0]))
            wet = max(0.0, noise(p[0], 6, p[2], 0.5))
            k = (0.8 + 0.16 * noise(*p, 0.7)) * (1 - 0.4 * foot) * (1 - 0.2 * wet)
            return k, k * (1 - 0.1 * foot), k * (1 - 0.2 * foot)
        vaults.add("Entry_Vault_L" if a < -3.5 else "Entry_Vault_R", rows, metres, (0, -1, 0), colour)
        for z in (z1, z0 + 0.1):
            # The end of the arch.
            half = [(a + across, y + up - 0.01) for across, up, _ in profile]
            flat(batch.part("Entry", "brick_wall"), [(p, q, z) for p, q in half], (0, 0, -1 if z == z1 else 1), 0.6)
    rust = batch.part("Entry", "rust")
    for x in lines[1:-1]:
        middle, tone = Frame((x, 0.0, (z0 + z1) / 2)), tint(rng, IRON, 0.1)
        box(rust, middle, (0, y - 0.012, 0), (0.13, 0.024, z1 - z0), tone, hide=("-z", "+z"))
        box(rust, middle, (0, y + 0.02, 0), (0.05, 0.05, z1 - z0), shade(tone, 0.7), hide=("-z", "+z", "-y", "+y"))
    # The girder in front, on two brackets of stone.
    front = Wall("x", z0, -1)
    middle = Frame(((x0 + x1) / 2, 0.0, z0))
    long = x1 - x0
    # The iron ends short of the platform, so that no edge of it stands out over the way to the stairs.
    short = 0.07
    box(rust, middle, (-short / 2, y - 0.02, 0.09), (long - short, 0.04, 0.3), IRON)
    box(rust, middle, (-short / 2, y + 0.15, -0.012), (long - short, 0.34, 0.03), shade(IRON, 0.92), hide=("-x", "+z"))
    box(rust, middle, (-short / 2, y + 0.33, -0.03), (long - short, 0.03, 0.11), IRON, hide=("-x", "+z"))
    # A row of stones where the wall over the vault meets the edge of the platform.
    plinth = Wall("z", x1, 1)
    for start, stop in zip(*(lambda c: (c, c[1:]))(pieces(z0, z1, 0.6, 1.1, rng))):
        stone(batch.part("Entry", "zone_6_slab"), plinth, (start + 0.003, stop - 0.003), (PLATFORM_Y - 0.08, PLATFORM_Y + 0.14), (-0.05, 0.035), mottled(rng, 0.95), 0.014)
    for x in steps(x0 + 0.12, x1 - 0.12, 0.3):
        for up in (0.03, 0.27):
            rivet(rust, (x, y + up, z0 - 0.027), (0, 0, -1), 0.02)
    for x in steps(x0 + 0.7, x1 - 0.7, 1.45):
        box(rust, Frame((x, 0.0, z0)), (0, y + 0.15, -0.035), (0.03, 0.3, 0.05), IRON, hide=("+z",))
        streak((x, y + 0.9, z0), 0.12, 0.6)
    band(lambda a: batch.part("Entry", "zone_6_slab"), front, x0, x1, 3.42, 3.6, 0.06, rng)
    band(lambda a: batch.part("Entry", "zone_6_slab"), front, x0, x1, 6.9, 7.08, 0.07, rng)
    # Between the two bands: piers and shallow arches that have been closed from the beginning.
    bricks, slab = batch.part("Entry", "brick_wall"), batch.part("Entry", "zone_6_slab")
    for i in range(6):
        a = x0 + long * (i + 0.5) / 6
        ring(bricks, front, a, 5.45, 0.8, rng)
        stone(slab, front, (a - 1.0, a + 1.0), (3.86, 3.98), (-0.02, 0.05), mottled(rng, 1.0), 0.014)
    for i in range(1, 6):
        a = x0 + long * i / 6
        solid_pier(bricks, front, a, 0.17, 3.6, 6.9)


def solid_pier(part, wall, a, half, foot, top, out=0.055):
    rows = [[wall(a + s * half, y, o) for s, o in ((-1, -0.03), (-1, out), (0, out), (1, out), (1, -0.03))] for y in steps(foot, top, 0.6)]
    patch(part, rows, lambda p: sub(p, wall(a, p[1], -0.1)), 0.97, False)


def ring(bricks, wall, a, spring, radius, rng, foot=3.98):
    """The courses of a blind arch that stand out a little from the wall."""
    count = 27
    for i in range(count):
        t0, t1 = math.pi * i / count + 0.004, math.pi * (i + 1) / count - 0.004
        stone(bricks, lambda t, r, out: wall(a + r * math.cos(t), spring + r * math.sin(t), out), (t0, t1), (radius, radius + 0.2),
              (-0.05, 0.03 + rng.uniform(-0.006, 0.006)), mottled(rng, 0.94, 0.18), 0.006)
    for side in (-1, 1):
        solid_pier(bricks, wall, a + side * (radius + 0.1), 0.1, foot, spring, 0.03)


def rivet(part, at, out, size, tone=(0.7, 0.62, 0.56)):
    """A head of four faces, enough for its size."""
    from props.geo import cross, norm
    side = norm(cross(out, (0.31, 0.2, 0.93)))
    up = cross(side, out)
    around = [add(at, add(mul(side, size * math.cos(t)), mul(up, size * math.sin(t)))) for t in (0, math.pi / 2, math.pi, 1.5 * math.pi)]
    points = around + [add(at, mul(out, size * 0.6))]
    part.add(points, turned(points, [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], out), shade(tone, 0.9), True)


# --- The gallery -------------------------------------------------------------------------

def build_gallery(batch, rng):
    """Slabs on iron brackets high in the wall of the bank. In the middle its outer half has fallen, and the
    joists that carried it are bare."""
    rust, slab = batch.part("Gallery", "rust"), batch.part("Gallery", "zone_6_slab")
    under = low("Floor/GalleryNear")[1]
    whole = [("GalleryNear", GALLERY_X), ("GalleryBroken", high("Floor/GalleryBroken")[0]), ("GalleryFar", GALLERY_X)]
    for z in (-86.3, -87.6, -88.75, -90.6, -91.6, -92.6):
        beam(rust, (LEFT_X - 0.05, under - 0.05, z), (GALLERY_X - 0.05, under - 0.05, z), 0.09, 0.1, IRON)
        beam(rust, (LEFT_X, under - 1.0, z), (GALLERY_X - 0.3, under - 0.09, z), 0.05, 0.07, shade(IRON, 0.9), ends=False)
        streak((LEFT_X, under - 0.1, z), 0.16, 1.6)
    broken = "Floor/GalleryBroken"
    for x in (-8.86, -8.42):
        sag = 0.05 if x > -8.6 else 0.02
        ends = low(broken)[2] - 0.25, high(broken)[2] + 0.25
        for z0, z1 in zip(steps(*ends, 0.5), steps(*ends, 0.5)[1:]):
            def y(z):
                return under + 0.05 - sag * math.sin(math.pi * (z - ends[0]) / (ends[1] - ends[0]))
            beam(rust, (x, y(z0), z0), (x, y(z1), z1), 0.07, 0.1, shade(IRON, 0.85), ends=False)
    # The edge: worn slabs, and broken ones around the hole.
    for name, x in whole:
        start, stop = high(f"Floor/{name}")[2], low(f"Floor/{name}")[2]
        wall = Wall("z", x, 1)
        cuts = pieces(-start, -stop, 0.5, 0.95, rng)
        for a, b in zip(cuts, cuts[1:]):
            out = rng.uniform(0.0, 0.03) if name != "GalleryBroken" else rng.uniform(-0.02, 0.05)
            stone(slab, wall, (-b + 0.004, -a - 0.004), (under - 0.012, GALLERY_Y + 0.004), (-0.3, out), mottled(rng, 1.0, 0.13), 0.02)
    for z, side in ((high(broken)[2], -1), (low(broken)[2], 1)):
        x = high(broken)[0]
        while x < GALLERY_X - 0.05:
            wide = min(rng.uniform(0.14, 0.26), GALLERY_X - x)
            stone(slab, lambda a, b, c, s=side: (a, b, z + s * c), (x, x + wide - 0.004), (under + rng.uniform(-0.01, 0.07), GALLERY_Y - rng.uniform(0.0, 0.03)),
                  (-0.05, rng.uniform(0.0, 0.2) if x > high(broken)[0] + 0.1 else 0.02), mottled(rng, 0.85, 0.16), 0.016)
            x += wide


def build_landing(batch, rng):
    """Boards that Ostap has laid before the southern half of the doorway to the stair, and the rail along the
    outer end of the gallery. Both are fixed to the wall and to the slabs, not to his hut."""
    wood, rust = batch.part("Gallery", "wood"), batch.part("Gallery", "rust")
    start, stop = low("Floor/GalleryLanding"), high("Floor/GalleryLanding")
    thick = 0.045
    x = start[0] + 0.004
    while x < stop[0] - 0.02:
        wide = min(rng.uniform(0.15, 0.23), stop[0] - x)
        wide = stop[0] - x if stop[0] - x - wide < 0.09 else wide
        tone, out = tint(rng, rng.choice(OLD), 0.1), rng.uniform(0.0, 0.05)
        timber(wood, (x + wide / 2, GALLERY_Y - thick / 2, stop[2] - 0.004), (x + wide / 2, GALLERY_Y - thick / 2, start[2] - out), wide - 0.008, thick,
               lambda p, c=tone: shade(c, 0.95 + 0.2 * noise(p[0] * 3, p[1], p[2], 1.1)), chamfer=0.005, cuts=2)
        x += wide
    for z in (start[2] + 0.05, stop[2] - 0.035):
        beam(rust, (LEFT_X - 0.06, start[1] + 0.024, z), (stop[0] - 0.01, start[1] + 0.024, z), 0.05, 0.05, IRON)
    streak((LEFT_X, start[1], start[2] + 0.05), 0.12, 1.1)
    # The rail: thin posts, a pole on top and a rope at the height of the knees, like those of the gangway.
    cord = batch.part("Gallery", "rope")
    for name in ("Landing", "Corner", "End", "Edge"):
        for level in ("Middle", "Top"):
            path = f"Props/GalleryRail{name}{level}"
            a, b = low(path), high(path)
            along = 0 if b[0] - a[0] > b[2] - a[2] else 2
            ends = [tuple(c[k] if k == along else (a[k] + b[k]) / 2 for k in range(3)) for c in (a, b)]
            count = max(3, round((b[along] - a[along]) / 0.3))
            seed = rng.uniform(0, 50)
            if level == "Middle":
                if name == "Edge":
                    # Its end is hidden in the lashing at the last post.
                    ends[1] = add(ends[1], (0.0, 0.0, -0.05))
                rope(cord, ends[0], ends[1], 0.02, 0.013, 8, 5, tint(rng, ROPE, 0.08))
                continue
            line = [add(tuple(lerp(p, q, i / count) for p, q in zip(*ends)), (0.0, 0.012 * noise(i, seed, 0, 0.7), 0.0)) for i in range(count + 1)]
            tube(wood, line, [0.022 + 0.003 * noise(i, 1, seed, 0.8) for i in range(count + 1)], 7, tint(rng, (0.96, 0.88, 0.76), 0.1))
    knees, top = (high(f"Props/GalleryRailEdge{level}")[1] - 0.03 for level in ("Middle", "Top"))
    edge = low("Props/GalleryRailEdgeTop"), high("Props/GalleryRailEdgeTop")
    places = [(LEFT_X + 0.05, start[2] + 0.03), (stop[0] - 0.03, start[2] + 0.03), (stop[0] - 0.03, stop[2] + 0.03), (edge[1][0] - 0.03, stop[2] + 0.03),
              (edge[1][0] - 0.03, (edge[0][2] + edge[1][2]) / 2 + 0.1), (edge[1][0] - 0.03, edge[1][2] - 0.05)]
    for x, z in places:
        head = (x + rng.uniform(-0.01, 0.01), top + rng.uniform(0.03, 0.06), z + rng.uniform(-0.01, 0.01))
        timber(wood, (x, GALLERY_Y - 0.02, z), head, 0.044, 0.042, shade(tint(rng, rng.choice(OLD), 0.1), 0.86), chamfer=0.006)
        for y, thick in ((knees, 0.034), (top, 0.037)):
            tube(cord, [(x, y - 0.025, z), (x, y + 0.025, z)], thick, 7, tint(rng, ROPE, 0.1))
        box(rust, Frame((x, GALLERY_Y, z)), (0.0, 0.01, 0.0), (0.11, 0.02, 0.1), IRON)


def build(batch, vaults, rng_of):
    build_openings(batch, rng_of(0))
    build_entry(batch, vaults, rng_of(1))
    build_gallery(batch, rng_of(2))
    build_landing(batch, rng_of(3))
    build_skin(batch, rng_of(4))
