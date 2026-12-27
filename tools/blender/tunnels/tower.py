"""The far end of the settling chamber, where the ceiling is open up to the vault of a tower: the balcony with
the wheel of the sluice, the iron walkway from which one reads the name on its leaf, and the way there from the
tank room with its sign. The sluice itself with its drive and its wheel is old_sluice.py.

The tunnel behind the balcony and beyond the ramp from the tank room is a model of its own, way_back.py. It
begins at TUNNEL_Z and at TUNNEL_X."""

import math

from props.geo import lerp, shade, tint, tube
from sluice.shapes import turned as cast
from sluice_hall.masonry import Wall, arc, flat, mottled, noise, patch, rubble, steps
from . import things as t
from .lower import lime, silt_along
from .place import high, low, marker, streak
from .shell import barrel, opening, vault_y
from .things import X, Y, Z, Rusting, beam, stone

SIDES = (low("Floor/LoggiaFloor")[0], high("Floor/LoggiaFloor")[0])
MIDDLE_X = sum(SIDES) / 2
FAR_Z = high("Walls/TowerWallFar")[2]
# The edge of the balcony, and the wall behind it with the opening to the tunnel.
EDGE_Z, BACK_Z, FLOOR_Y = low("Floor/LoggiaFloor")[2], low("Walls/LoggiaWallNear3")[2], high("Floor/LoggiaFloor")[1]
TUNNEL = (low("Walls/LoggiaWallNear3")[0], high("Walls/LoggiaWallNear3")[0])
TUNNEL_Z, TUNNEL_X = high("Walls/LoggiaWallNear3")[2], low("Walls/MachineWallWest4")[0]
# The vault is so high because the racks of the leaf go up under it.
TOWER_SPRING, TOWER_CROWN = 12.1, 12.75
# The opening from the tank room.
TANK_X, TANK_Y = high("Walls/MachineWallWest4")[0], high("Walls/MachineWallWest4")[1]
WAY_Z = (high("Walls/MachineWallWest5")[2], low("Walls/MachineWallWest6")[2])
LINTEL_X = low("Walls/MachineWallWest7")[0]
WAY_SPRING, WAY_CROWN = 7.75, 8.15
# The wall of the tank room to the left of the opening, for whoever stands before it.
HEAD_Z = low("Walls/MachineWallNear")[2]
# The ramp behind it is a stair of so many steps. It ends in the tunnel.
STEPS, RISE, RUN = 6, 0.15, 0.3
# The arms of the shaft along the side wall and the brackets of the drive on the far wall: their distance from the far
# wall and from the middle, and their lower edge, see build_gears() in old_sluice.py.
ARMS, ARMS_Y, BRACKETS = (2.7, 5.5), 6.58, ((2.3, 6.45), (2.3, 8.1), (-2.36, 8.1))
WEST, EAST, FAR = Wall("z", SIDES[0], 1), Wall("z", SIDES[1], -1), Wall("x", FAR_Z, 1)
EDGE = Wall("x", EDGE_Z, -1)
# The walkway lies across the chamber, and a branch of it leads along the wall to the room of the first keepers.
WALKWAY, BRANCH = "Props/Walkway", "Props/WalkwayBranch"
# Stones that nobody comes closer to than 5 m have sharp edges.
FAR_EDGE = 0.0


def openings():
    """The holes in the solid walls that the skin shows: the opening of the sluice, a little wider than
    the stones of its portal, which cover the edges."""
    return [((MIDDLE_X - 2.02, -2.0, FAR_Z - 0.4), (MIDDLE_X + 2.02, 2.33, FAR_Z))]


def plugs():
    """Boxes that close the ways out of these rooms."""
    z0, z1 = WAY_Z
    slot = (low("Walls/BackDoorJambFar")[0], high("Walls/BackDoorJambFar")[0], high("Walls/BackDoorJambFar")[2], low("Walls/BackDoorJambNear")[2])
    sill = low("Floor/BackDoorSill")[2], high("Floor/BackDoorSill")[2]
    return [((MIDDLE_X - 2.02, -2.0, FAR_Z - 0.9), (MIDDLE_X + 2.02, 2.33, FAR_Z - 0.4)),
            ((TUNNEL[0], FLOOR_Y, TUNNEL_Z), (TUNNEL[1], 8.5, TUNNEL_Z + 0.5)),
            ((TUNNEL_X - 0.5, TANK_Y, z0), (TUNNEL_X, 8.6, z1)),
            # Over the walls and the vault of the way from the tank room.
            ((TUNNEL_X, 7.9, z0 - 0.3), (LINTEL_X, 8.6, z0)), ((TUNNEL_X, 7.9, z1), (LINTEL_X, 8.6, z1 + 0.3)), ((TUNNEL_X, 8.2, z0), (LINTEL_X, 8.6, z1)),
            # The slot into which the leaf of the back door goes up, and what is beside its sill.
            ((slot[0], 4.97, slot[2]), (slot[1], 8.2, slot[3])), ((slot[0], 2.4, slot[2]), (slot[1], 3.0, sill[0])), ((slot[0], 2.4, sill[1]), (slot[1], 3.0, slot[3]))]


def streaks():
    # Below the irons on the walls.
    for off, y in BRACKETS:
        streak((MIDDLE_X + off, y, FAR_Z), 0.3, 2.2)
    for off in ARMS:
        streak((SIDES[1], ARMS_Y, FAR_Z + off), 0.3, 2.4)
    for z in (low(WALKWAY)[2], high(WALKWAY)[2]):
        for x in SIDES:
            streak((x, 2.8, z), 0.3, 2.4)
    streak((SIDES[1], 2.8, low(BRANCH)[2] + 0.2), 0.3, 2.2)
    for x in SIDES:
        streak((x, FLOOR_Y - 0.1, EDGE_Z - 0.15), 0.25, 2.2)
        streak((x, 7.2, -92.9), 0.2, 1.0)


# --- The tower -----------------------------------------------------------------------------

def build_tower(model, rng):
    part = model.of("Tower")
    slab, pale = part("zone_6_slab"), part("paint")
    barrel(model, "Tower_Vault", "z", (FAR_Z, EDGE_Z), SIDES, TOWER_SPRING, TOWER_CROWN, 0.9, 10, 0.8)
    for wall in (WEST, EAST):
        # Three courses of stone: where the vault of the chamber ends, over the arch of the balcony, and where the
        # vault of the tower begins.
        for y0, y1, out in ((5.62, 5.86, 0.055), (9.02, 9.24, 0.05), (TOWER_SPRING - 0.2, TOWER_SPRING + 0.02, 0.06)):
            cuts = steps(FAR_Z + 0.02, EDGE_Z - 0.02, 1.65)
            for a, b in zip(cuts, cuts[1:]):
                slip = rng.uniform(-0.006, 0.006)
                stone(slab, wall, (a + 0.004, b - 0.004), (y0 + slip, y1 + slip), (-0.05, out + slip), mottled(rng, 1.0, 0.13), FAR_EDGE)
    for _ in range(7):
        x, z = MIDDLE_X + rng.uniform(-2.2, 2.2), rng.uniform(FAR_Z + 0.6, EDGE_Z - 0.4)
        lime(pale, (x, vault_y(2.5, TOWER_SPRING, TOWER_CROWN, x - MIDDLE_X), z), rng, rng.uniform(0.08, 0.35))


# --- The balcony ----------------------------------------------------------------------------

def build_balcony(model, rng):
    part = model.of("Loggia")
    slab, moss = part("zone_6_slab"), model.of("Tower")("moss")
    # An arch of dressed stones across the whole opening, and a vault behind it.
    opening(model, rng, "Loggia", EDGE, 0.4, SIDES, FLOOR_Y, 8.3, 8.88, 9.0, 0.24, True, (True, True), None, 0.045)
    barrel(model, "Loggia_Vault", "z", (EDGE_Z + 0.38, BACK_Z), SIDES, 8.45, 8.97, 0.95, 10, 0.8)
    opening(model, rng, "Loggia", Wall("x", BACK_Z, -1), TUNNEL_Z - BACK_Z, TUNNEL, FLOOR_Y, 8.05, 8.45, 8.5, 0.24, True, (True, True), ((0.42, 0.28), (0.29, 0.29)), 0.035)
    # The edge: slabs worn round, on a course that stands out, on corbels.
    cuts = steps(*SIDES, 1.0)
    front = model.of("Tower")("zone_6_slab")
    for a, b in zip(cuts, cuts[1:]):
        stone(slab, lambda p, q, c: (p, FLOOR_Y + c, q), (a + 0.005, b - 0.005), (EDGE_Z - 0.05, EDGE_Z + 0.36), (-0.1, 0.014 + rng.uniform(-0.006, 0.004)), mottled(rng, 1.1, 0.1), 0.02)
        stone(front, EDGE, (a + 0.004, b - 0.004), (FLOOR_Y - 0.27, FLOOR_Y - 0.004), (-0.05, 0.04 + rng.uniform(-0.006, 0.006)), mottled(rng, 1.05, 0.12), FAR_EDGE)
    for x in [lerp(*SIDES, k / 6) for k in range(7)]:
        a, b = max(SIDES[0], x - 0.13), min(SIDES[1], x + 0.13)
        stone(front, EDGE, (a, b), (FLOOR_Y - 0.46, FLOOR_Y - 0.27), (-0.05, 0.05), mottled(rng, 0.98, 0.12), FAR_EDGE)
        stone(front, EDGE, (a + 0.02 * (a > SIDES[0]), b - 0.02 * (b < SIDES[1])), (FLOOR_Y - 0.6, FLOOR_Y - 0.46), (-0.05, 0.028), mottled(rng, 0.94, 0.12), FAR_EDGE)
    for _ in range(20):
        t.thread(moss, (rng.uniform(SIDES[0] + 0.1, SIDES[1] - 0.1), FLOOR_Y - 0.25, EDGE_Z - 0.03), rng.uniform(0.06, 0.34), rng, 0.008)
    silt = part("silt")
    silt_along(silt, (EDGE_Z + 0.4, BACK_Z), SIDES[0], 1, rng, FLOOR_Y, "z", 0.4, 0.035)
    silt_along(silt, (EDGE_Z + 0.4, BACK_Z), SIDES[1], -1, rng, FLOOR_Y, "z", 0.4, 0.035)
    for x, z in ((-26.1, -89.3), (-21.8, -89.25), (-21.7, -91.9)):
        rubble(part("brick_wall"), x, FLOOR_Y, z, rng, 1.0)
    # No post in the middle: it would stand before the sluice for whoever is at the wheel.
    rail(part, "Props/LoggiaRailTop", "Props/LoggiaRailMiddle", FLOOR_Y, rng, 6)


def rail(part, top, middle, floor, rng, count, longest=0.65, sides=7):
    """A railing of iron along x or z, as its blocks lie: a pipe, posts with a flange, and a flat bar at half height
    where middle is given."""
    (x0, _, z0), (x1, _, z1) = low(top), high(top)
    up = (low(top)[1] + high(top)[1]) / 2
    along_x = x1 - x0 > z1 - z0
    start, stop, line = (x0, x1, (z0 + z1) / 2) if along_x else (z0, z1, (x0 + x1) / 2)

    def at(along, y, beside=0.0):
        return (along, y, line + beside) if along_x else (line + beside, y, along)

    def lean(along, seed, size=0.012):
        return size * noise(along, seed, 0.0, 0.9)
    places = steps(start, stop, longest)
    with Rusting(part("rust"), 1.05, up) as here:
        tube(here, [at(a, up + lean(a, 2), lean(a, 5)) for a in places], 0.027, sides, (1.0, 0.93, 0.85), False)
        for a, b in zip(places, places[1:]) if middle else ():
            half_up = (low(middle)[1] + high(middle)[1]) / 2
            beam(here, at(a, half_up + lean(a, 8, 0.02), lean(a, 9, 0.02)), at(b, half_up + lean(b, 8, 0.02), lean(b, 9, 0.02)), 0.012, 0.055, (0.95, 0.88, 0.8), ends=False)
        for k in range(count):
            a = lerp(start + 0.05, stop - 0.05, k / (count - 1))
            tube(here, [at(a + rng.uniform(-0.01, 0.01), floor - 0.02), at(a, up, lean(a, 5))], 0.022, sides - 1, (0.95, 0.88, 0.8), False)
            cast(here, at(a, floor), Y, [(0.058, 0.0), (0.05, 0.02), (0.022, 0.03)] if sides > 6 else [(0.058, 0.0), (0.022, 0.03)], sides - 1, (0.85, 0.78, 0.7))
            cast(here, at(a, up + lean(a, 2) + 0.02, lean(a, 5)), Y, [(0.033, 0.0), (0.0, 0.045)], sides - 1, (0.95, 0.88, 0.8))


# --- The walkway before the sluice ------------------------------------------------------------

def build_walkway(model, rng):
    """Across the chamber, far enough before the leaf of the sluice that one reads its name, and then along the wall
    to the opening of the first keepers. One climbs to it on a ladder, with the sluice before one's eyes."""
    part = model.of("Tower_Walkway")
    deck(part, WALKWAY, True, rng)
    deck(part, BRANCH, False, rng)
    floor = high(WALKWAY)[1]
    # One pipe on each side, and the one toward the chamber only knee-high: from the water, from the ladder and from
    # the balcony as little as possible is before the name on the leaf.
    for name, count in (("Walkway", 5), ("WalkwayBranch", 3), ("WalkwayWest", 3), ("WalkwayEast", 3)):
        rail(part, f"Props/{name}Rail", None, floor, rng, count, 1.0, 6)
    ladder(part, rng)
    hanging_steps(part, rng)
    (x0, y0, z0), (x1, _, z1) = low(WALKWAY), high(WALKWAY)
    for x in (-25.9, -25.2, -24.6, -23.2, -22.9):
        t.thread(part("moss"), (x + rng.uniform(-0.1, 0.1), y0, rng.choice((z0, z1))), rng.uniform(0.12, 0.45), rng, 0.008)


def deck(part, path, along_x, rng):
    """Two girders with a grating between them. The water is seen through it. along_x says how the girders lie: from
    wall to wall, or beside the wall that carries one of them."""
    (x0, y0, z0), (x1, y1, z1) = low(path), high(path)
    (a0, a1), (b0, b1) = ((x0, x1), (z0, z1)) if along_x else ((z0, z1), (x0, x1))

    def at(a, y, b):
        return (a, y, b) if along_x else (b, y, a)
    with Rusting(part("rust"), 1.0, 5.0) as here:
        for b, out in ((b0 + 0.012, 1), (b1 - 0.012, -1)):
            places = steps(a0, a1, 1.7)
            for p, q in zip(places, places[1:]):
                beam(here, at(p, (y0 + y1) / 2, b), at(q, (y0 + y1) / 2, b), 0.016, y1 - y0, (0.86, 0.8, 0.74), ends=False)
            for y in (y0 + 0.008, y1 - 0.008):
                beam(here, at(a0, y, b + out * 0.03), at(a1, y, b + out * 0.03), 0.06, 0.014, (0.95, 0.88, 0.8), ends=False)
        for a in steps(a0 + 0.05, a1 - 0.05, 0.125):
            tone = shade((0.98, 0.92, 0.85), rng.uniform(0.75, 1.05))
            beam(here, at(a, y1 - 0.018, b0 + 0.05), at(a, y1 - 0.018 - rng.uniform(0, 0.004), b1 - 0.05), 0.012, 0.034, tone, ends=False)
        for share in (0.33, 0.66):
            b = lerp(b0, b1, share)
            beam(here, at(a0, y1 - 0.02, b), at(a1, y1 - 0.02, b), 0.012, 0.026, (0.8, 0.74, 0.68), ends=False)
        if not along_x:
            # It ends before the sluice with a third girder.
            beam(here, (x0, (y0 + y1) / 2, z0 + 0.008), (x1, (y0 + y1) / 2, z0 + 0.008), 0.016, y1 - y0, (0.86, 0.8, 0.74), ends=False)
        # The plates that hold it on the walls, and a stay below each.
        holds = [(Wall("z", x, way), z) for x, way in ((x0, 1), (x1, -1)) for z in (z0 + 0.1, z1 - 0.1)] if along_x else [(Wall("z", x1, -1), z) for z in (z0 + 0.14,)]
        for wall, z in holds:
            stone(here, wall, (z - 0.12, z + 0.12), (y0 - 0.70, y1 - 0.05), (-0.01, 0.03), (0.85, 0.78, 0.72), 0.004)
            beam(here, wall(z, y0 - 0.62, 0.0), wall(z, y0, 0.62), 0.05, 0.05, (0.85, 0.78, 0.72))
            for y in (y0 - 0.55, y0 - 0.12):
                t.rivet(here, wall(z + 0.07, y, 0.03), wall.normal, 0.03)


def ladder(part, rng):
    """The way out of the water. It stands free before the edge of the walkway. Its rungs and the two bars at its head
    are bright, because hands and boots have kept them so."""
    x, foot, edge = marker("Connections/RungsSettling")
    top, z, half = high(WALKWAY)[1], edge + 0.1, 0.21
    gap = (high("Props/WalkwayWestRail")[0], low("Props/WalkwayEastRail")[0])
    bright, rail_y, rail_z = (0.64, 0.68, 0.72), high("Props/WalkwayWestRail")[1] - 0.04, low("Props/WalkwayWestRail")[2] + 0.04
    with Rusting(part("rust"), 1.0, 7.0) as here:
        for side in (-1, 1):
            places = steps(foot - 0.02, top - 0.1, 1.7)
            for a, b in zip(places, places[1:]):
                beam(here, (x + side * half, a, z), (x + side * half, b, z), 0.016, 0.07, (0.95, 0.88, 0.8), up=X)
            for y in (top - 0.07, -0.2):
                # Up at the girder of the walkway, and down at the post behind it.
                beam(here, (x + side * half, y, z), (x + side * half, y, edge - 0.04), 0.05, 0.014, (0.85, 0.78, 0.72))
    metal = part("paint")
    y = foot + 0.15
    while y < top - 0.02:
        worn = shade(bright, rng.uniform(0.75, 1.05) if y > -0.3 else 0.5)
        tube(metal, [(x - half, y, z), (x + half, y + rng.uniform(-0.006, 0.006), z)], 0.0125, 5, worn, False)
        y += 0.3
    for side, end in zip((-1, 1), gap):
        tube(metal, [(x + side * half, top - 0.35, z + 0.012), (x + side * half, top + 0.3, z + 0.012), (lerp(x + side * half, end, 0.3), rail_y - 0.04, lerp(z, rail_z, 0.35)), (end, rail_y, rail_z)], 0.015, 6, bright, False)


def hanging_steps(part, rng):
    """Before the gap at the end of the rail, for whoever comes out of high water beside the sluice: two irons that hang
    from the girder, and bright rungs between them. They go down so far that a feeler swims around them in a surge and
    not below them."""
    (x0, y0, z0), (x1, y1, z1) = low("Props/WalkwaySteps"), high("Props/WalkwaySteps")
    x = (x0 + x1) / 2
    with Rusting(part("rust"), 1.0, 9.0) as here:
        for z in (z0 + 0.02, z1 - 0.02):
            beam(here, (x, y0, z), (x, y1 - 0.002, z), 0.05, 0.014, (0.95, 0.88, 0.8), up=X)
    for y in steps(y0 + 0.08, y1 - 0.2, 0.33):
        tube(part("paint"), [(x, y, z0 + 0.02), (x, y + rng.uniform(-0.004, 0.004), z1 - 0.02)], 0.0125, 5, shade((0.64, 0.68, 0.72), rng.uniform(0.8, 1.0)), False)


# --- The way from the tank room ----------------------------------------------------------------

def build_way(model, rng):
    part = model.of("Junction")
    slab, bricks = part("zone_6_slab"), part("brick_wall")
    z0, z1 = WAY_Z
    opening(model, rng, "Junction", Wall("z", TANK_X, 1), TANK_X - LINTEL_X, WAY_Z, TANK_Y, 7.32, 7.47, 7.5, 0.12, False, (True, True), ((0.24, 0.18), (0.4, 0.4)), 0.03)
    barrel(model, "Junction_Vault", "x", (TUNNEL_X, LINTEL_X), WAY_Z, WAY_SPRING, WAY_CROWN, 0.85, 8, 0.45)
    # Above it, toward the tunnel, whose vault is another one.
    curve = [(z0 + across, WAY_SPRING + up) for across, up, _ in arc(z1 - z0, WAY_CROWN - WAY_SPRING, 8)]
    patch(bricks, [[(TUNNEL_X, y, z) for z, y in curve], [(TUNNEL_X, 8.25, z) for z, _ in curve]], (-1, 0, 0), 0.8)
    # A sill before the first step.
    stone(slab, lambda p, q, c: (p, c, q), (TANK_X - RUN / 2 - 0.02, TANK_X), (z0, z1), (TANK_Y - 0.1, TANK_Y + 0.003), mottled(rng, 1.1, 0.1), FAR_EDGE)
    for n in range(STEPS):
        front = TANK_X - RUN * (n + 0.5) + 0.02
        back = max(front - RUN - 0.04, TUNNEL_X)
        if front < TUNNEL_X + 0.03:
            break
        top, cut = TANK_Y + RISE * (n + 1), lerp(z0, z1, rng.uniform(0.35, 0.65))
        for a, b in ((z0, cut), (cut, z1)):
            stone(slab, lambda p, q, c: (p, c, q), (back, front), (a + 0.003, b - 0.003), (top - RISE - 0.1, top + rng.uniform(-0.006, 0.004)), mottled(rng, 1.12, 0.1), 0.018)
    silt_along(part("silt"), (TUNNEL_X + 0.02, TANK_X), z0, 1, rng, TANK_Y + 0.1, "x", 0.16, 0.03)
    # Behind the opening the tunnel goes to the left. No sign tells of the wheel to the right.
    sign(model, rng, Wall("z", TANK_X, 1), lerp(z1, HEAD_Z, 0.57), 6.72)


def sign(model, rng, wall, a, b):
    """A plate of enamelled iron: the way to Dry Ford, with an arrow to the left."""
    part = model.of("Tank_1")
    plate, ink, rust = part("paint"), part("darkness"), part("rust")
    wide, tall, out = 1.0, 0.52, 0.034
    right = -1 if (wall.axis == "z") == (wall.facing > 0) else 1
    stone(rust, wall, (a - wide / 2 - 0.012, a + wide / 2 + 0.012), (b - tall / 2 - 0.012, b + tall / 2 + 0.012), (-0.01, out - 0.012), (0.62, 0.5, 0.42), 0.004)
    stone(plate, wall, (a - wide / 2, a + wide / 2), (b - tall / 2, b + tall / 2), (0.0, out), (0.72, 0.68, 0.56), 0.004)

    def place(u, v):
        """From the upper left corner for the reader."""
        return a + right * (u - wide / 2), b + tall / 2 - v

    def line(*points, broad=0.024):
        t.stroke(ink, wall, [place(*q) for q in points], broad, (0, 0, 0), rng, out + 0.005, 0.2, 0.1)

    line((0.03, 0.03), (wide - 0.03, 0.03), (wide - 0.03, tall - 0.03), (0.03, tall - 0.03), (0.03, 0.03), broad=0.012)
    for words, u, v, height in (("НА СУХИЙ", 0.09, 0.235, 0.132), ("БРІД", 0.47, 0.44, 0.138)):
        t.text(ink, wall, words, *place(u, v), height, (0, 0, 0), rng, height * 0.17, out=out + 0.005, step=0.12)
    line((0.37, 0.37), (0.09, 0.37))
    line((0.17, 0.315), (0.09, 0.37), (0.17, 0.425))
    # Rust has eaten its corners and runs down from the nails.
    for u, v, size in ((0.05, 0.05, 0.09), (wide - 0.05, tall - 0.04, 0.12), (wide - 0.04, 0.06, 0.06), (0.06, tall - 0.05, 0.07)):
        t.crust(rust, wall, *place(u, v), size, size * 1.1, rng, (0.95, 0.72, 0.52), out + 0.007, 9, 0.5)
    for u in (0.055, wide - 0.055):
        t.rivet(rust, wall(*place(u, 0.055), out), wall.normal, 0.016)


# --- The back door ---------------------------------------------------------------------------

def build_back_door(model, rng):
    """The frame of the opening between the room of the first keepers and the stair, on both sides, and the
    dark slot over it."""
    z0, z1 = low("Floor/BackDoorSill")[2], high("Floor/BackDoorSill")[2]
    x0, x1, lintel = low("Floor/BackDoorSill")[0], high("Floor/BackDoorSill")[0], low("Walls/KeepersWallEast2")[1]
    for room, wall, reach, edges in (("Keepers", Wall("z", x0, -1), (z0 - 0.2, z1 + 0.2), ((z0, -1), (z1, 1))), ("Stair", Wall("z", x1, 1), (z0 + 0.004, z1 + 0.2), ((z1, 1),))):
        slab = model.of(room)("zone_6_slab")
        stone(slab, wall, reach, (lintel - 0.004, lintel + 0.17), (-0.48, 0.018), mottled(rng, 1.0), 0.014)
        for edge, side in edges:
            cuts = steps(2.98, lintel, 0.4)
            for k, (b0, b1) in enumerate(zip(cuts, cuts[1:])):
                stone(slab, wall, tuple(sorted((edge - side * 0.006, edge + side * (0.24 if k % 2 else 0.17)))), (b0 + 0.004, b1 - 0.004), (-0.3, 0.02 + rng.uniform(-0.004, 0.004)), mottled(rng, 0.96, 0.12), 0.012)
    slot = [(x, 4.965, z) for x, z in ((-14.7, z0 - 0.06), (-14.4, z0 - 0.06), (-14.4, z1 + 0.06), (-14.7, z1 + 0.06))]
    dark = model.of("Keepers")("darkness")
    flat(dark, slot, (0, -1, 0))
    # And the two grooves of the leaf beside the sill.
    for a, b in ((z0 - 0.06, z0), (z1, z1 + 0.06)):
        flat(dark, [(-14.7, 2.995, a), (-14.4, 2.995, a), (-14.4, 2.995, b), (-14.7, 2.995, b)], (0, 1, 0))


def build(model, rng_of):
    for number, make in enumerate((build_tower, build_balcony, build_walkway, build_way, build_back_door)):
        make(model, rng_of(90 + number))
