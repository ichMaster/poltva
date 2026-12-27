"""The far end of the settling chamber, where the ceiling is open up to the vault of a tower: the balcony with
the wheel of the sluice, the iron walkway at which the bolt of the sluice is, and the way there from the
tank room with its sign. The sluice itself with its drive and its wheel is old_sluice.py.

The tunnel behind the balcony and beyond the ramp from the tank room is a model of its own, way_back.py. It
begins at TUNNEL_Z and at TUNNEL_X."""

import math

from props.geo import add, lerp, shade, tint, tube
from sluice.shapes import turned as cast
from sluice_hall.masonry import Wall, arc, flat, mottled, noise, patch, rubble, steps
from . import things as t
from .lower import lime, silt_along
from .place import high, low, streak
from .shell import barrel, opening, vault_y
from .things import X, Y, Z, Rusting, beam, stone

SIDES = (low("Floor/LoggiaFloor")[0], high("Floor/LoggiaFloor")[0])
MIDDLE_X = sum(SIDES) / 2
FAR_Z = high("Walls/TowerWallFar")[2]
# The edge of the balcony, and the wall behind it with the opening to the tunnel.
EDGE_Z, BACK_Z, FLOOR_Y = low("Floor/LoggiaFloor")[2], low("Walls/LoggiaWallNear3")[2], high("Floor/LoggiaFloor")[1]
TUNNEL = (low("Walls/LoggiaWallNear3")[0], high("Walls/LoggiaWallNear3")[0])
TUNNEL_Z, TUNNEL_X = high("Walls/LoggiaWallNear3")[2], low("Walls/MachineWallWest4")[0]
TOWER_SPRING, TOWER_CROWN = 8.95, 9.55
# The opening from the tank room.
TANK_X, TANK_Y = high("Walls/MachineWallWest4")[0], high("Walls/MachineWallWest4")[1]
WAY_Z = (high("Walls/MachineWallWest5")[2], low("Walls/MachineWallWest6")[2])
LINTEL_X = low("Walls/MachineWallWest7")[0]
WAY_SPRING, WAY_CROWN = 7.75, 8.15
# The wall of the tank room to the left of the opening, for whoever stands before it.
HEAD_Z = low("Walls/MachineWallNear")[2]
# The ramp behind it is a stair of so many steps. It ends in the tunnel.
STEPS, RISE, RUN = 6, 0.15, 0.3
# The girder that carries the shaft half way to the wheel ends in the side walls here, see BEARER_X in old_sluice.py.
BEARER_Z, BEARER_Y = FAR_Z + 4.3, 7.2
WEST, EAST, FAR = Wall("z", SIDES[0], 1), Wall("z", SIDES[1], -1), Wall("x", FAR_Z, 1)
EDGE = Wall("x", EDGE_Z, -1)
WALKWAY = "Props/BoltLedge"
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
    for x, y, long in ((MIDDLE_X, 7.4, 1.6), (MIDDLE_X - 0.27, 5.7, 2.4), (MIDDLE_X + 0.27, 5.7, 2.2), (MIDDLE_X - 1.7, 5.4, 2.2), (MIDDLE_X + 1.7, 5.4, 2.4)):
        streak((x, y, FAR_Z), 0.3, long)
    for x in SIDES:
        streak((x, BEARER_Y - 0.3, BEARER_Z), 0.35, 2.6)
        streak((x, 2.9, -100.35), 0.35, 2.4)
        streak((x, FLOOR_Y - 0.1, EDGE_Z - 0.15), 0.25, 2.2)
        streak((x, 7.2, -92.9), 0.2, 1.0)


# --- The tower -----------------------------------------------------------------------------

def build_tower(model, rng):
    part = model.of("Tower")
    slab, pale = part("zone_6_slab"), part("paint")
    barrel(model, "Tower_Vault", "z", (FAR_Z, EDGE_Z), SIDES, TOWER_SPRING, TOWER_CROWN, 0.9, 10, 0.8)
    for wall in (WEST, EAST):
        # Two courses of stone: where the vault of the chamber ends, and where that of the tower begins.
        for y0, y1, out in ((5.62, 5.86, 0.055), (TOWER_SPRING - 0.2, TOWER_SPRING + 0.02, 0.06)):
            cuts = steps(FAR_Z + 0.02, EDGE_Z - 0.02, 1.15)
            for a, b in zip(cuts, cuts[1:]):
                slip = rng.uniform(-0.006, 0.006)
                stone(slab, wall, (a + 0.004, b - 0.004), (y0 + slip, y1 + slip), (-0.05, out + slip), mottled(rng, 1.0, 0.13), FAR_EDGE)
        # The stones on which the girder of the shaft lies.
        for y0, y1, out, wide in ((BEARER_Y - 0.36, BEARER_Y - 0.18, 0.13, 0.24), (BEARER_Y - 0.18, BEARER_Y, 0.24, 0.32)):
            stone(slab, wall, (BEARER_Z - wide, BEARER_Z + wide), (y0, y1), (-0.05, out), mottled(rng, 1.05), FAR_EDGE)
    for _ in range(9):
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


def rail(part, top, middle, floor, rng, count):
    """A railing of iron along x: a pipe, a flat bar, and posts with a flange."""
    (x0, _, z0), (x1, _, z1) = low(top), high(top)
    z, up, half_up = (z0 + z1) / 2, (low(top)[1] + high(top)[1]) / 2, (low(middle)[1] + high(middle)[1]) / 2

    def lean(x, seed, size=0.012):
        return size * noise(x, seed, 0.0, 0.9)
    places = steps(x0, x1, 0.65)
    with Rusting(part("rust"), 1.05, up) as here:
        tube(here, [(x, up + lean(x, 2), z + lean(x, 5)) for x in places], 0.027, 7, (1.0, 0.93, 0.85), False)
        for a, b in zip(places, places[1:]):
            beam(here, (a, half_up + lean(a, 8, 0.02), z + lean(a, 9, 0.02)), (b, half_up + lean(b, 8, 0.02), z + lean(b, 9, 0.02)), 0.012, 0.055, (0.95, 0.88, 0.8), ends=False)
        for k in range(count):
            x = lerp(x0 + 0.05, x1 - 0.05, k / (count - 1))
            tube(here, [(x + rng.uniform(-0.01, 0.01), floor - 0.02, z), (x, up, z + lean(x, 5))], 0.022, 6, (0.95, 0.88, 0.8), False)
            cast(here, (x, floor, z), Y, [(0.058, 0.0), (0.056, 0.016), (0.022, 0.03)], 6, (0.85, 0.78, 0.7))
            cast(here, (x, up + lean(x, 2) + 0.02, z + lean(x, 5)), Y, [(0.032, 0.0), (0.03, 0.03), (0.0, 0.045)], 6, (0.95, 0.88, 0.8))


# --- The walkway at the bolt ------------------------------------------------------------------

def build_walkway(model, rng):
    """Two girders from wall to wall with a grating on them. The water is seen through it."""
    part = model.of("Tower_Walkway")
    (x0, y0, z0), (x1, y1, z1) = low(WALKWAY), high(WALKWAY)
    with Rusting(part("rust"), 1.0, 5.0) as here:
        for z, out in ((z0 + 0.012, 1), (z1 - 0.012, -1)):
            places = steps(x0, x1, 1.25)
            for a, b in zip(places, places[1:]):
                beam(here, (a, (y0 + y1) / 2, z), (b, (y0 + y1) / 2, z), 0.016, y1 - y0, (0.86, 0.8, 0.74), ends=False)
                for y in (y0 + 0.008, y1 - 0.008):
                    beam(here, (a, y, z + out * 0.03), (b, y, z + out * 0.03), 0.06, 0.014, (0.95, 0.88, 0.8), ends=False)
        for x in steps(x0 + 0.05, x1 - 0.05, 0.085):
            tone = shade((0.98, 0.92, 0.85), rng.uniform(0.75, 1.05))
            beam(here, (x, y1 - 0.018, z0 + 0.05), (x, y1 - 0.018 - rng.uniform(0, 0.004), z1 - 0.05), 0.012, 0.034, tone, ends=False)
        for z in (lerp(z0, z1, 0.33), lerp(z0, z1, 0.66)):
            beam(here, (x0, y1 - 0.02, z), (x1, y1 - 0.02, z), 0.012, 0.026, (0.8, 0.74, 0.68), ends=False)
        for x, way in ((x0, 1), (x1, -1)):
            # The plates that hold it on the walls, and a stay below.
            wall = Wall("z", x, way)
            stone(here, wall, (z0 - 0.04, z1 + 0.1), (y0 - 0.16, y1 - 0.045), (-0.01, 0.03), (0.85, 0.78, 0.72), 0.004)
            beam(here, wall(z1 - 0.03, y0 - 0.62, 0.0), add(wall(z1 - 0.03, y0, 0.0), (way * 0.62, 0.0, 0.0)), 0.05, 0.05, (0.85, 0.78, 0.72), ends=False)
            for z in (z0 + 0.04, z1 + 0.02):
                t.rivet(here, wall(z, y0 - 0.09, 0.03), wall.normal, 0.03)
    rail(part, "Props/BoltRailTop", "Props/BoltRailMiddle", y1, rng, 5)
    for x in (-25.9, -25.2, -24.4, -23.6, -22.2):
        t.thread(part("moss"), (x + rng.uniform(-0.1, 0.1), y0, rng.choice((z0, z1))), rng.uniform(0.12, 0.45), rng, 0.008)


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
