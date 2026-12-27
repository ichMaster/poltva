"""Walls, floors, ceilings and openings of the old waterworks, over the solid blocks of the scene."""

import math

from props.geo import Frame, add, lerp, mul, shade, smoothstep, sub, tint
from sluice_hall.masonry import (Face, Skin, Wall, arc, arched, dyed, flat, mottled, noise, patch, quoins, ramp, segment,
                                 steps, turned)
from . import place
from .things import beam, box, stone
from .place import BLOCKS, HALL_X, SETTLING_CUTS, TANK_CUT, high, low, marker, room_at

# Where people have walked for years, room by room: the line of their way over the floor.
WAY = ((-10.6, -77.9), (-15.0, -77.9), (-15.4, -82.7), (-18.9, -82.6), (-19.0, -80.4), (-21.5, -80.4), (-24.0, -81.2), (-24.2, -85.2))
WAY_ABOVE = ((-20.6, -99.8), (-18.0, -98.8), (-16.7, -96.0), (-16.7, -88.4), (-19.0, -88.4), (-19.0, -83.0), (-17.9, -79.0), (-13.0, -79.0),
             (-11.1, -83.0), (-11.1, -86.6), (-10.6, -86.6))
WAY_TO_HIM = ((-10.6, -92.8), (-13.3, -92.8), (-13.3, -97.25), (-11.0, -97.0), (-10.95, -94.85), (-10.6, -94.85))
WAY_TO_WHEEL = ((-19.0, -79.0), (-23.9, -79.0), (-23.9, -91.5))

# The plane of the wall, the box of the opening in the wall: name, axis, faces, opening, spring, crown.
SETTLING_SPRING, SETTLING_CROWN = 5.3, 5.87
# The third rib carries the edge of the balcony. Beyond it is the tower.
RIBS_Z, RIB_HALF = (-83.6, -88.1, -92.725), 0.26
RIB_SPRING, RIB_CROWN = 3.42, 5.3
KEEPERS_SPRING, KEEPERS_CROWN = 5.52, 5.87
# The oil lantern of the first keepers stands in this niche.
NICHE = ((-20.56, 4.42, -101.24), (-20.04, 5.14, -101.0))


def to_way(p, ways=(WAY, WAY_ABOVE, WAY_TO_HIM, WAY_TO_WHEEL)):
    """How far a place is from the line on which people walk."""
    x, y, z = p
    best = 9.0
    for way in ways:
        if (way is WAY) != (y < 2.0):
            continue
        for (ax, az), (bx, bz) in zip(way, way[1:]):
            dx, dz = bx - ax, bz - az
            t = min(1.0, max(0.0, ((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz)))
            best = min(best, math.hypot(x - ax - dx * t, z - az - dz * t))
    return best


def floor_tint(p):
    """Dirty, and paler where people have walked."""
    x, _, z = p
    k = 0.84 + 0.13 * noise(x, 0, z, 0.33) + 0.08 * noise(x, 0, z, 1.2)
    k *= 1 + 0.34 * smoothstep(0.75, 0.15, to_way(p) + 0.2 * noise(x, 3, z, 0.8))
    return k, k * 0.98, k * 0.93


def make_skin(holes, closed):
    blocks = {path: b for path, b in BLOCKS.items() if path.startswith(("Floor/", "Walls/"))}
    door = marker_door()
    return Skin(blocks, [(-12.0, 1.0, -78.0), (-15.6, 1.0, -78.6), (-24.0, 1.0, -79.0), (-18.0, 4.0, -98.0), (-13.0, 6.0, -92.8)],
                plugs=[((HALL_X, 0.3, -78.5), (HALL_X + 0.5, 2.9, -77.3)), ((HALL_X, 5.3, -87.2), (HALL_X + 0.5, 7.4, -86.0)),
                       ((HALL_X, 5.3, -93.4), (HALL_X + 0.5, 7.4, -92.2)), door, *closed],
                openings=[NICHE, *holes])


def marker_door():
    """The opening of Ostap's door in the wall of the hall."""
    side = "Walls/WallFarBankSide"
    return (HALL_X, high(side + "2")[1], low(side + "2")[2]), (HALL_X + 0.5, low(side + "3")[1], high(side + "2")[2])


def rows_between(start, stop, longest, line=None):
    """The rows of a face: some close to its ends, where the corners are dark, and at the line of the surges."""
    span = stop - start
    near = min(0.28, span * 0.25)
    rows = [start] + ([start + near] if span > 0.5 else [])
    end = [stop - near, stop] if span > 0.5 else [stop]
    rows += steps(rows[-1], end[0], longest)[1:-1]
    rows += [r for r in end if r > rows[-1] + 1e-6]
    if line is not None and start + 0.1 < line < stop - 0.1:
        rows = [r for r in rows if r in (start, stop) or abs(r - line) > 0.17] + [line - 0.06, line, line + 0.06]
    return sorted(rows)


def cover(skin, part, face, colour, longest, uneven=0.012):
    """Lays a face of the skin, darker in its corners. Inside of its edges it is a little uneven."""
    lines = [place.FLOOD_Y if axis == 1 else None for axis in face.others]
    us, vs = rows_between(*face.u, longest, lines[0]), rows_between(*face.v, longest, lines[1])
    points = [face.point(u, v) for v in vs for u in us]
    shades = [shade(c, 1 - 0.55 * float(k)) for c, k in zip(dyed(points, colour), skin.shadow(points, face.normal, 0.2, 0.7))]
    moved = []
    for index, p in enumerate(points):
        v, u = divmod(index, len(us))
        inner = 0 < u < len(us) - 1 and 0 < v < len(vs) - 1
        out = uneven * (noise(*p, 0.45) * 0.7 + noise(*p, 1.4) * 0.3) - (uneven * 0.3 if face.axis == 1 and face.side > 0 else 0) if inner else 0.0
        moved.append(add(p, mul(face.normal, out)))
    wide = len(us)
    quads = [(r * wide + c, r * wide + c + 1, (r + 1) * wide + c + 1, (r + 1) * wide + c) for r in range(len(vs) - 1) for c in range(wide - 1)]
    part.add(moved, turned(moved, quads, face.normal), shades, True)


# These surfaces are made in another way: boards, vaults, girders.
OTHER_FLOORS = ("Floor/KeepersFloor", "Floor/LampRoomFloor", "Floor/TankFloor")
VAULTED = ("Walls/ServiceCeiling", "Walls/SettlingCeiling", "Walls/KeepersCeiling", "Walls/PipeCeiling", "Walls/LampRoomCeiling",
           "Walls/ValveCeiling", "Walls/TankCeiling", "Walls/OutletCeiling", "Walls/PorchCeiling", "Walls/PorchCeilingNear",
           "Walls/PorchMass", "Floor/ValveFloor", "Walls/TowerCeiling", "Walls/LoggiaCeiling", "Walls/LoggiaLintel", "Walls/MachineWallWest7")


def pieces_of(face):
    """Cuts a face where one object of the model ends and the next begins."""
    cuts = {2: SETTLING_CUTS if face.middle[0] < -21.3 else (), 0: (TANK_CUT,) if face.middle[1] > 5.25 and face.middle[2] > -84 else ()}
    result = [face]
    for axis, places in cuts.items():
        if axis == face.axis:
            continue
        for cut in places:
            following = []
            for f in result:
                span = f.u if f.others[0] == axis else f.v
                if span[0] + 0.05 < cut < span[1] - 0.05:
                    for part in ((span[0], cut), (cut, span[1])):
                        u, v = (part, f.v) if f.others[0] == axis else (f.u, part)
                        following.append(Face(f.path, f.axis, f.side, f.at, u, v))
                else:
                    following.append(f)
            result = following
    return result


def build_skin(model, holes, closed):
    skin = make_skin(holes, closed)
    for whole in skin.faces():
        for face in pieces_of(whole):
            up = face.axis == 1 and face.side > 0
            down = face.axis == 1 and face.side < 0
            if up and face.path in OTHER_FLOORS or down and face.path in VAULTED + ("Floor/TankFloor",):
                continue
            # Under the ramps nobody sees anything.
            if face.path in ("Floor/SettlingLanding", "Floor/ValveStairHead") and face.axis == 2 or up and face.path == "Walls/MachineWallWest4":
                continue
            middle = face.point(sum(face.u) / 2, sum(face.v) / 2, 0.03)
            room = room_at(middle)
            wide = 1.6
            if up and face.path == "Floor/SettlingFloor":
                cover(skin, model.batch.part(room + "_Ground", "silt"), face, 1.15, 0.6, 0.03)
            elif up and face.path.startswith("Floor/"):
                cover(skin, model.batch.part(room, "stone"), face, floor_tint, 0.6)
            else:
                material = "zone_6_slab" if up else "brick_wall"
                cover(skin, model.batch.part(room, material), face, 1.0, wide)
    return skin


def raise_walls(model, room, x, z, y0, y1, near_y1=None):
    """Walls go on above the solid ceiling up to where the vault or the boards are. near_y1 is another height
    for the wall at the greater z."""
    bricks = model.of(room)("brick_wall")
    for axis, at, facing, span in (("z", x[0], 1, z), ("z", x[1], -1, z), ("x", z[0], 1, x), ("x", z[1], -1, x)):
        wall = Wall(axis, at, facing)
        rows = [[wall(a, b) for a in steps(span[0], span[1], 0.9)] for b in (y0 - 0.02, near_y1 if near_y1 and at == z[1] and axis == "x" else y1)]
        patch(bricks, rows, wall.normal, 0.8)


def vault_tint(level=1.0, soot=None):
    def colour(p):
        k = level * (0.95 + 0.15 * noise(*p, 0.7) + 0.08 * noise(*p, 2.1))
        wet = max(0.0, noise(p[0], 6, p[2], 0.35) - 0.1) * 1.3
        k *= 1 + 0.35 * wet
        return k, k * 0.98, k * 0.94
    return colour


def barrel(model, name, axis, along, across, spring, crown, level=1.0, count=8, longest=0.7):
    """A flat vault. axis is the direction in which it runs, x or z."""
    (a0, a1), (b0, b1) = along, across
    profile = arc(b1 - b0, crown - spring, count)
    rows, metres = [], []
    dark = vault_tint(level)

    def colour(p):
        foot = smoothstep(0.35, 0.0, min(abs((p[2] if axis == "x" else p[0]) - b) for b in (b0, b1)))
        return tuple(c * (1 - 0.35 * foot) for c in dark(p))
    lines = steps(a0, a1, longest)
    for b, up, metre in profile:
        sag = 0.008 * noise(b, 3, 0, 1.1)
        rows.append([(a, spring + up + sag, b0 + b) if axis == "x" else (b0 + b, spring + up + sag, a) for a in lines])
        metres.append([(a, metre) for a in lines])
    model.vaults.add(name, rows, metres, (0, -1, 0), colour)


def vault_y(half, spring, crown, off):
    """The height of a flat vault so far from its middle."""
    rise = crown - spring
    radius = (half ** 2 + rise ** 2) / (2 * rise)
    return crown - radius + math.sqrt(max(0.0, radius ** 2 - off ** 2))


def opening(model, rng, room, wall, depth, a, foot, spring, crown, lintel, ring=0.12, slab=False, faces=(True, True), quoin=None, out=0.022, count=None):
    """An arch in an opening of the solid wall, with what fills the wall between it and the lintel, and
    dressed stones up its sides."""
    part = model.of(room)
    bricks, stones = part("brick_wall"), part("zone_6_slab")
    middle, half = (a[0] + a[1]) / 2, (a[1] - a[0]) / 2
    count = count or (None if slab else max(5, int(2.1 * half / 0.115) | 1))
    arched(bricks, stones if slab else None, wall, depth, middle, half, spring, crown, rng, ring, count, faces, out)
    for face, seen in zip((0.0, -depth), faces):
        if seen and lintel > crown + 0.01:
            facing = wall.normal if face == 0.0 else mul(wall.normal, -1)
            patch(bricks, [[wall(x, b, face) for x in steps(a[0], a[1], 0.5)] for b in (crown, lintel + 0.01)], facing, 0.9)
    if quoin:
        for face, seen in zip((0.0, -depth), faces):
            if seen:
                side = wall if face == 0.0 else Wall(wall.axis, wall.place - wall.facing * depth, -wall.facing)
                quoins(stones, side, [(a[0], -1), (a[1], 1)], foot - 0.02, spring, rng, out, *quoin)


def build_openings(model, rng):
    # From the service passage into the machine chamber. The vault of the passage ends in it.
    x = low("Walls/MachineWallEast1")[0]
    opening(model, rng, "Machine", Wall("z", x, -1), 0.5, (-78.5, -77.3), 0.3, 2.3, 2.88, 2.9, 0.24, True, (True, False), ((0.36, 0.22), (0.3, 0.3)))
    # The stones of its ring stand a little lower than the vault, so one sees their backs from the passage.
    patch(model.of("Machine")("zone_6_slab"), [[(x + 0.118, 2.3 + b * k, -77.9 + a * k) for a, b in segment(0.6, 0.58, 14)] for k in (0.97, 1.04)], (1, 0, 0), 0.7)
    # Machine chamber and store.
    z = high("Walls/MachineWallFar4")[2]
    opening(model, rng, "Machine", Wall("x", z, 1), 0.6, (-16.2, -15.1), 0.3, 2.44, 2.78, 2.8, 0.12, False, (True, True), ((0.3, 0.2), (0.3, 0.3)))
    # The window of the valve gallery: only its head is an arch.
    opening(model, rng, "Machine", Wall("x", z, 1), 0.6, (-17.4, -16.0), 2.9, 4.45, 4.68, 4.7, 0.12, False, (True, True))
    # The drain through both walls.
    z0, z1 = low("Floor/DrainFloor")[2], high("Floor/DrainFloor")[2]
    opening(model, rng, "Drain", Wall("z", high("Walls/MachineWallWest3")[0], 1), 1.8, (z0, z1), 0.3, 1.14, 1.48, 1.5, 0.24, False, (True, True), count=17)
    # From the rungs into the room of the first keepers. Pale stones, which one sees from far away.
    x, z0, z1 = low("Walls/SettlingWallEast2")[0], low("Walls/SettlingWallEast2")[2], high("Walls/SettlingWallEast2")[2]
    opening(model, rng, "Keepers", Wall("z", x, -1), 0.5, (z0, z1), 3.0, 5.14, 5.4, 5.6, 0.24, True, (True, True), ((0.38, 0.27), (0.25, 0.25)), 0.045)
    # The pipe gallery at both ends, and the lamp room beside it.
    opening(model, rng, "Pipes", Wall("x", -95.4, -1), 0.4, (-17.4, -16.0), 3.0, 5.2, 5.5, 5.6, 0.12, False, (True, False), ((0.3, 0.2), (0.2, 0.2)))
    opening(model, rng, "Pipes", Wall("x", -88.6, 1), 0.4, (-17.4, -16.0), 3.0, 5.2, 5.5, 5.6, 0.24, False, (True, False), ((0.3, 0.2), (0.2, 0.2)))
    opening(model, rng, "LampRoom", Wall("z", -15.5, 1), 0.5, (-90.9, -89.9), 3.0, 5.2, 5.4, 5.6, 0.12, False, (True, True), ((0.3, 0.2), (0.25, 0.25)))
    # The doors at both ends of the tank room have a lintel of one stone.
    stones = model.of("Tank_1")("zone_6_slab")
    for name, x0, x1, room in (("Walls/MachineWallFar2", -19.6, -18.4, "Tank_1"), ("Walls/TankWallFar3", -11.7, -10.5, "Tank_2")):
        y, z0, z1 = low(name)[1], low(name)[2], high(name)[2]
        reach = (x0 - 0.0, x1 + 0.28) if room == "Tank_1" else (x0 - 0.28, x1)
        stones = model.of(room)("zone_6_slab")
        stone(stones, Wall("x", z1, 1), reach, (y - 0.004, y + 0.19), (-0.6, 0.035), mottled(rng, 1.0), 0.016)
        stone(stones, Wall("x", z0, -1), reach, (y - 0.004, y + 0.19), (-0.3, 0.035), mottled(rng, 1.0), 0.016)
        edge = (x1, 1) if room == "Tank_1" else (x0, -1)
        quoins(stones, Wall("x", z1, 1), [edge], 5.28, y, rng, 0.022, (0.28, 0.19), (0.3, 0.3))
        quoins(stones, Wall("x", z0, -1), [edge], 5.28, y, rng, 0.022, (0.28, 0.19), (0.3, 0.3))


def build_vaults(model, rng):
    barrel(model, "Service_Vault", "x", (-14.6, HALL_X + 0.02), (-78.5, -77.3), 2.3, 2.88, 0.95)
    barrel(model, "Drain_Vault", "x", (-21.38, -19.62), (-80.9, -79.9), 1.145, 1.475, 0.75, 8, 0.45)
    # The settling chamber: a flat vault, and ribs below it. It ends at the balcony.
    for number, (z0, z1) in enumerate(((-85.4, -77.6), (SETTLING_CUTS[1], -85.4)), 1):
        barrel(model, f"Settling_{number}_Vault", "z", (z0, z1), (-26.4, -21.4), SETTLING_SPRING, SETTLING_CROWN, 0.9, 10, 0.8)
        for x, facing in ((-26.4, 1), (-21.4, -1)):
            wall = Wall("z", x, facing)
            patch(model.of(f"Settling_{number}")("brick_wall"), [[wall(z, y) for z in steps(z0, z1, 0.9)] for y in (5.58, 5.6)], wall.normal, 0.7)
    wall = Wall("x", -77.6, -1)
    patch(model.of("Settling_1")("brick_wall"), [[wall(x, y) for x in steps(-26.4, -21.4, 0.6)] for y in (5.58, 5.9)], wall.normal, 0.85)
    for z in RIBS_Z:
        build_rib(model, rng, z)
    barrel(model, "Keepers_Vault", "x", (-20.9, -15.2), (-101.0, -95.4), KEEPERS_SPRING, KEEPERS_CROWN, 1.05, 10, 0.8)
    raise_walls(model, "Keepers", (-20.9, -15.2), (-101.0, -95.4), 5.6, 5.88)
    barrel(model, "Pipes_Vault", "z", (-95.38, -88.62), (-17.4, -16.0), 5.22, 5.5, 1.0, 7)
    barrel(model, "LampRoom_Vault", "x", (-15.5, -11.0), (-91.7, -89.0), 5.42, 5.87, 1.0, 8)
    raise_walls(model, "LampRoom", (-15.5, -11.0), (-91.7, -89.0), 5.6, 5.88)
    barrel(model, "Valve_Vault", "x", (-19.6, -14.6), (-88.6, -84.2), 7.44, 7.86, 1.0, 9)
    raise_walls(model, "Valve", (-19.6, -14.6), (-88.6, -84.2), 7.5, 7.87)
    barrel(model, "Outlet_Vault", "z", (-87.2, -84.2), (-11.7, -10.5), 7.42, 7.72, 1.0, 7)
    raise_walls(model, "Outlet", (-11.7, -10.5), (-87.2, -84.2), 7.5, 7.74)
    barrel(model, "Porch_Vault", "z", (-97.7, -93.7), (-12.7, -10.5), 5.25, 5.59, 0.95, 8)
    # Between the wall of the stair and the vault of the porch.
    wall = Wall("z", -12.7, -1)
    patch(model.of("Stair")("brick_wall"), [[wall(z, y) for z in steps(-97.7, -93.4, 0.9)] for y in (5.249, 5.62)], wall.normal, 0.8)
    # Above the opening of the lamp room, behind the foot of the vault of the pipe gallery.
    wall = Wall("z", -16.0, 1)
    patch(model.of("LampRoom")("brick_wall"), [[wall(z, y, 0.0) for z in (-90.92, -89.88)] for y in (5.225, 5.45)], wall.normal, 0.6)
    for wall, span in ((Wall("z", -13.9, 1), (-97.7, -92.2)), (Wall("x", -92.2, -1), (-13.9, -10.5)), (Wall("x", -97.7, 1), (-13.9, -12.7)), (Wall("z", -12.7, -1), (-97.7, -93.4)),
                       (Wall("x", -93.4, 1), (-12.7, -10.5)), (Wall("z", -10.5, -1), (-93.4, -92.2))):
        patch(model.of("Stair")("brick_wall"), [[wall(a, y) for a in steps(*span, 1.5)] for y in (7.47, 7.56)], wall.normal, 0.6)
    # Slabs lie across the stair and its landing. Above the joints between them it is dark.
    for x0, x1, z0, z1 in ((-13.92, -12.68, -97.72, -92.18), (-12.7, -10.48, -93.42, -92.18)):
        flat(model.of("Stair")("darkness"), [(x0, 7.525, z0), (x1, 7.525, z0), (x1, 7.525, z1), (x0, 7.525, z1)], (0, -1, 0))
    for along, across, axis in (((-12.7, -10.5), (-93.4, -92.2), "x"), ((-97.7, -92.2), (-13.9, -12.7), "z")):
        part = model.of("Stair")("zone_6_slab")
        cuts = steps(*along, 0.62)
        for a0, a1 in zip(cuts, cuts[1:]):
            def lay(a, b, c, ax=axis):
                return (a, 7.52 - c, b) if ax == "x" else (b, 7.52 - c, a)
            stone(part, lay, (a0 + 0.005, a1 - 0.005), across, (-0.06, 0.02 + rng.uniform(-0.008, 0.008)), mottled(rng, 0.9, 0.15), 0.012)
    build_girders(model, rng)


def build_rib(model, rng, z):
    """A rib of the settling chamber. Its feet stand on stones that are higher than a surge."""
    room = room_at((-24.0, 0.0, z))
    middle, half = -23.9, 2.5
    curve = segment(half, RIB_CROWN - RIB_SPRING, 16)
    metres, total = [0.0], 0.0
    for p, q in zip(curve, curve[1:]):
        total += math.dist(p, q)
        metres.append(total)
    points = [(middle + a, RIB_SPRING + b) for a, b in curve]

    def colour(p):
        k = 0.95 + 0.2 * noise(*p, 0.8)
        return k, k * 0.97, k * 0.9
    name = f"Settling_Rib_{RIBS_Z.index(z) + 1}"
    rows = [[(x, y, z + s) for s in (-RIB_HALF - 0.004, 0.0, RIB_HALF + 0.004)] for x, y in points]
    model.vaults.add(name, rows, [[(s, m) for s in (-RIB_HALF, 0.0, RIB_HALF)] for m in metres], lambda p: (middle - p[0], RIB_SPRING - p[1], 0), colour)
    # The ring of bricks on both sides: they stand on end.
    radius = (half ** 2 + (RIB_CROWN - RIB_SPRING) ** 2) / (2 * (RIB_CROWN - RIB_SPRING))
    centre = (middle, RIB_CROWN - radius)
    for side in (-1, 1):
        rows, laid = [], []
        for wide in (0.0, 0.25):
            row = []
            for x, y in points:
                k = (radius + wide) / radius
                row.append((min(-21.4, max(-26.4, centre[0] + (x - centre[0]) * k)), centre[1] + (y - centre[1]) * k, z + side * (RIB_HALF + 0.004)))
            rows.append(row)
            laid.append([(wide, m) for m in metres])
        model.vaults.add(name, rows, laid, (0, 0, side), colour)
        # The front of the balcony goes on over the last one.
        ends = [vault_y(half, SETTLING_SPRING, SETTLING_CROWN, x - middle) + 0.03 if z != RIBS_Z[-1] or side > 0 else 5.61 for x, _ in points]
        above = [[(x, y + 0.1, z + side * RIB_HALF) for x, y in points], [(x, y, z + side * RIB_HALF) for (x, _), y in zip(points, ends)]]
        patch(model.of(room)("brick_wall"), above, (0, 0, side), 0.85)
    for x, facing in ((-26.4, 1), (-21.4, -1)):
        wall = Wall("z", x, facing)
        for y0, y1, out, wide in ((RIB_SPRING - 0.3, RIB_SPRING - 0.15, 0.09, 0.2), (RIB_SPRING - 0.15, RIB_SPRING + 0.02, 0.17, 0.32)):
            stone(model.of(room)("zone_6_slab"), wall, (z - wide, z + wide), (y0, y1), (-0.05, out), mottled(rng, 0.95), 0.018)


def girder(part, a, b, y, rng, half=0.09, level=1.0, web=0.12):
    """The lower flange of a girder and a part of its web, from a to b, each (x, z)."""
    tone = shade(tint(rng, (0.62, 0.55, 0.5), 0.08), level)
    up = (0.0, 1.0, 0.0)
    beam(part, (a[0], y + 0.012, a[1]), (b[0], y + 0.012, b[1]), 2 * half, 0.024, tone, up=up, ends=False)
    beam(part, (a[0], y + web / 2 + 0.02, a[1]), (b[0], y + web / 2 + 0.02, b[1]), 0.03, web, shade(tone, 0.75), up=up, ends=False)


def build_girders(model, rng):
    """Flat vaults between iron girders: the ceilings of the store and of the tank room."""
    z = steps(-88.6, -84.2, 1.12)
    raise_walls(model, "Store", (-19.6, -14.6), (-88.6, -84.2), 2.8, 2.99, 2.89)
    for i, (z0, z1) in enumerate(zip(z, z[1:])):
        barrel(model, "Store_Vault", "x", (-19.6, -14.6), (z0, z1), 2.79, 2.965, 0.85, 6, 0.9)
    for one in z[1:-1]:
        girder(model.of("Store")("rust"), (-19.62, one), (-14.58, one), 2.7, rng, 0.07)
    x = steps(-19.6, -10.5, 1.31)
    for room, x0, x1 in (("Tank_1", -19.6, TANK_CUT), ("Tank_2", TANK_CUT, -10.5)):
        bricks = model.of(room)("brick_wall")
        for wall, span in ((Wall("x", -77.0, -1), (x0, x1)), (Wall("x", -83.6, 1), (x0, x1))) + (((Wall("z", x0, 1), (-83.6, -77.0)),) if room == "Tank_1" else ((Wall("z", x1, -1), (-83.6, -77.0)),)):
            patch(bricks, [[wall(a, b) for a in steps(*span, 0.9)] for b in (7.48, 7.88)], wall.normal, 0.8)
    for x0, x1 in zip(x, x[1:]):
        room = "Tank_1" if (x0 + x1) / 2 < TANK_CUT else "Tank_2"
        barrel(model, f"{room}_Vault", "z", (-83.6, -77.0), (x0, x1), 7.57, 7.86, 0.95, 6, 1.1)
    for one in x[1:-1]:
        girder(model.of("Tank_1" if one < TANK_CUT else "Tank_2")("rust"), (one, -83.62), (one, -76.98), 7.5, rng, 0.08)


def boards(part, x, z, y, axis, rng, wide=0.21, longest=3.4, level=1.0, thick=0.028):
    """A floor of planks along x or z. They lie a little uneven, and gaps are between them."""
    along, across = (x, z) if axis == "x" else (z, x)
    rows = steps(*across, wide)
    for b0, b1 in zip(rows, rows[1:]):
        cuts = [along[0]]
        while cuts[-1] < along[1] - 0.01:
            cuts.append(along[1] if along[1] - cuts[-1] < longest * 1.15 else cuts[-1] + rng.uniform(0.45, 1.0) * longest)
        for a0, a1 in zip(cuts, cuts[1:]):
            middle = ((a0 + a1) / 2, (b0 + b1) / 2) if axis == "x" else ((b0 + b1) / 2, (a0 + a1) / 2)
            top = y + rng.uniform(-0.01, 0.004)
            walked = smoothstep(0.9, 0.2, to_way((middle[0], y, middle[1])))
            tone = shade(tint(rng, (0.62, 0.55, 0.47), 0.16), level * (1 + 0.28 * walked))
            size = (a1 - a0 - 0.006, thick, b1 - b0 - rng.uniform(0.004, 0.014))
            if axis == "z":
                size = size[::-1]
            box(part, Frame((middle[0], top - thick / 2, middle[1])), (0, 0, 0), size, tone, hide=("-y",))


def build_board_floors(model, rng):
    # Below the gaps between the planks it is dark.
    for room, path, x, z, axis in (("Keepers", "Floor/KeepersFloor", (-20.9, -15.2), (-101.0, -95.4), "x"),
                                   ("LampRoom", "Floor/LampRoomFloor", (-15.5, -11.0), (-91.7, -89.0), "x"),
                                   ("Tank_1", "Floor/TankFloor", (-19.6, TANK_CUT), (-83.6, -77.0), "z"),
                                   ("Tank_2", "Floor/TankFloor", (TANK_CUT, -10.5), (-83.6, -77.0), "z")):
        y = high(path)[1]
        flat(model.of(room)("darkness"), [(a, y - 0.026, b) for a, b in ((x[0], z[0]), (x[1], z[0]), (x[1], z[1]), (x[0], z[1]))], (0, 1, 0))
        # The walls go down to it.
        for wall, span in ((Wall("z", x[0], 1), z), (Wall("z", x[1], -1), z), (Wall("x", z[0], 1), x), (Wall("x", z[1], -1), x)):
            if wall.place != TANK_CUT:
                patch(model.of(room)("brick_wall"), [[wall(a, b) for a in steps(*span, 1.6)] for b in (y - 0.04, y)], wall.normal, 0.4)
        boards(model.of(room)("wood_dark"), x, z, y, axis, rng, 0.24 if room != "LampRoom" else 0.2, 2.6)
    # The sill of the lamp room.
    skin_floor = [(-16.0, 3.0, -90.9), (-15.5, 3.0, -90.9), (-15.5, 3.0, -89.9), (-16.0, 3.0, -89.9)]
    flat(model.of("LampRoom")("zone_6_slab"), skin_floor, (0, 1, 0), 0.9)


def build_stairs(model, rng):
    """Steps of stone over the two ramps. Their edges stand a little above the ramp."""
    for path, room, count in (("Floor/ValveStair", "Valve", 15), ("Floor/StairDown", "Stair", 14), ):
        block = BLOCKS[path]
        half = block.size / 2
        part = model.of(room)("zone_6_slab")

        def at(x, y, z):
            return tuple(float(c) for c in block.center + block.basis @ (x, y, z))
        rise, run = 2 * half[1] / count, 2 * half[2] / count
        for i in range(count):
            y = -half[1] + rise * (i + 0.5) + rise * 0.0
            top, front = y + rise * 0.5, half[2] - run * i - run * 0.5 + 0.02
            back = max(front - run - 0.06, -half[2] - 0.0)
            level = mottled(rng, 1.0, 0.12)
            rows = []
            for x in steps(-half[0] - 0.005, half[0] + 0.005, 0.25):
                worn = 0.024 * max(0.0, math.sin(math.pi * (x + half[0]) / (2 * half[0]))) ** 2 + 0.004 * noise(x, i, 0, 2.0)
                t = top - worn + 0.006
                rows.append([at(x, t, back), at(x, t, front - 0.05), at(x, t - 0.006, front - 0.02), at(x, t - 0.028, front), at(x, top - rise - 0.03, front - 0.006)])
            centre = at(0, top - 0.3, front - 0.3)
            patch(part, rows, lambda p, c=centre: (0.0, p[1] - c[1], p[2] - c[2]),
                  lambda p, k=level, t=top: tuple(c * f * (0.5 if p[1] < block.center[1] + t - rise * 0.75 else 1.0) for c, f in zip(place.weather(p), k)))
    # The free side of the stair in the valve gallery: a wall of bricks under the ends of the steps.
    start, stop = low("Floor/ValveStair"), high("Floor/ValveStair")
    x = stop[0]
    rows = []
    zs = steps(stop[2], start[2], 0.4)
    wall = Wall("z", x, 1)
    for share in (0.0, 0.5, 1.0):
        rows.append([wall(z, lerp(3.0 - 0.02, lerp(3.0, 5.3, (z - start[2]) / (stop[2] - start[2])) - 0.02, share)) for z in zs])
    patch(model.of("Valve")("brick_wall"), rows, wall.normal, 0.95)
    # Where the last step meets the floor above.
    flat(model.of("Valve")("zone_6_slab"), [(p, q, stop[2] + 0.001) for p, q in ((start[0], 5.2), (stop[0], 5.2), (stop[0], 5.301), (start[0], 5.301))], (0, 0, -1), 0.7)
    head_z0, head_z1 = low("Floor/ValveStairHead")[2], high("Floor/ValveStairHead")[2]
    patch(model.of("Valve")("brick_wall"), [[wall(z, y) for z in (head_z1, head_z0)] for y in (2.98, 4.1, 5.29)], wall.normal, 0.9)
    count = 15
    for i in range(count):
        z0, y1 = lerp(start[2], stop[2], (i + 0.5) / count) - 0.02, 3.0 + 2.3 / count * (i + 1)
        z1 = min(stop[2], z0 + 3.8 / count)
        flat(model.of("Valve")("zone_6_slab"), [(x + 0.004, q, z) for q, z in ((y1 - 0.24, z1), (y1 + 0.004, z1), (y1 + 0.004, z0), (y1 - 0.24, z0))], (1, 0, 0), 0.95)


def build_settling_slope(model, rng):
    """The slope into the water: rows of stones set on edge, so that a foot finds a hold."""
    block = BLOCKS["Floor/SettlingSlope"]
    ramp(model.of("Settling_1")("stone"), block, lambda p: tuple(c * f for c, f in zip(floor_tint(p), (1, 1, 1) if p[1] > 0.0 else (0.55, 0.72, 0.42))), 0.5, sides=False)


def build(model, rng_of, holes=(), closed=()):
    """holes are boxes in the walls in which nothing is solid for the model, and closed are such that shut the
    ways to other models."""
    skin = build_skin(model, holes, closed)
    for number, make in enumerate((build_openings, build_vaults, build_board_floors, build_stairs, build_settling_slope), 2):
        make(model, rng_of(number))
    return skin
