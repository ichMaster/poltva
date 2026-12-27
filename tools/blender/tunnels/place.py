"""The rooms of the old waterworks beside the sluice hall: where they lie, to which object of the model a
place belongs, and how their masonry has aged. All sizes come from the solid blocks of the scene."""

import math
import re

import common
import zone_blocks
from props.geo import Batch, smoothstep
from sluice_hall import masonry
from sluice_hall.masonry import Vaults, noise

ZONE = zone_blocks.read("zone_6_sluice")
# The wall between these rooms and the hall. Its reveals belong to the model of the hall.
HALL_X = float(ZONE.blocks["Walls/WallFarBankSide1"].low[0])
BLOCKS = {path: block for path, block in ZONE.blocks.items() if block.low[0] < HALL_X + 0.1}
FLOOD_Y = float(re.search(r"water_level_surge_m = ([\d.]+)", (common.ROOT / "data" / "balance.tres").read_text())[1])
# Up to here water stands most of the year, and in a drought up to there.
WORKING_Y, DROUGHT_Y = 0.0, -1.5
# Above a floor. What hangs higher is in nobody's way.
OVERHEAD = 2.2


def low(path):
    return tuple(float(n) for n in BLOCKS[path].low)


def high(path):
    return tuple(float(n) for n in BLOCKS[path].high)


def marker(path):
    return tuple(float(n) for n in ZONE.nodes[path][1])


# The settling chamber is long, so it is three objects, and the tank room two. The third part of the chamber has
# no ceiling of its own: over it is the tower.
SETTLING_CUTS = (-85.4, -93.0)
TANK_CUT = -14.6
# Name, one corner and the other. The first one that holds a place has it.
ROOMS = (
    ("Service", (-14.6, -0.3, -78.6), (-10.4, 3.4, -77.2)),
    ("Drain", (-21.4, -0.3, -81.0), (-19.6, 1.6, -79.8)),
    ("Store", (-19.7, -0.3, -88.7), (-14.5, 2.98, -84.2)),
    ("Machine", (-19.7, -0.3, -84.2), (-14.5, 5.26, -76.9)),
    ("Valve", (-19.7, 2.98, -88.7), (-14.5, 8.0, -84.2)),
    ("Junction", (-20.95, 5.2, -79.62), (-19.62, 8.6, -78.38)),
    ("Tank_1", (-19.7, 5.2, -84.2), (TANK_CUT, 8.0, -76.9)),
    ("Tank_2", (TANK_CUT, 5.2, -83.7), (-10.4, 8.0, -76.9)),
    ("Outlet", (-11.8, 5.2, -87.3), (-10.4, 8.0, -83.6)),
    ("LampRoom", (-16.0, 2.9, -91.8), (-10.9, 6.0, -88.9)),
    ("Pipes", (-17.5, 2.9, -95.4), (-15.9, 6.0, -88.6)),
    ("Keepers", (-21.4, 2.98, -101.4), (-15.1, 6.0, -95.3)),
    # The opening of the back door between two rooms.
    ("Keepers", (-15.2, 2.9, -97.8), (-14.5, 5.0, -96.7)),
    ("Stair", (-14.5, 2.9, -97.8), (-13.9, 5.0, -96.7)),
    ("Stair", (-14.0, 5.2, -93.5), (-10.4, 8.0, -92.1)),
    ("Stair", (-14.0, 2.9, -97.8), (-12.55, 8.0, -93.4)),
    ("Porch", (-12.75, 2.9, -97.8), (-10.4, 5.7, -93.3)),
    ("Settling_1", (-26.9, -2.5, SETTLING_CUTS[0]), (-20.9, 6.0, -77.5)),
    ("Settling_2", (-26.9, -2.5, SETTLING_CUTS[1]), (-20.9, 6.0, SETTLING_CUTS[0])),
    ("Settling_3", (-26.9, -2.5, -101.5), (-20.9, 6.0, SETTLING_CUTS[1])),
    # The tower over the end of the settling chamber, and the balcony in it.
    ("Tower", (-26.9, 5.9, -101.5), (-20.9, 12.85, -92.95)),
    ("Loggia", (-26.9, 5.9, -92.95), (-20.9, 9.7, -88.6)),
)
# These rooms are a model of their own, zone_6_tower.py.
OF_TOWER = ("Tower", "Loggia", "Junction")


def room_at(p):
    for name, start, stop in ROOMS:
        if all(a - 1e-6 <= c <= b + 1e-6 for a, c, b in zip(start, p, stop)):
            return name
    raise ValueError("no room at %s" % (p,))


class Model:
    """All geometry. Things that one looks at from near are objects of their own beside the walls."""

    def __init__(self):
        self.batch = Batch()
        self.vaults = Vaults(self.batch)

    def at(self, p, material, suffix=""):
        return self.batch.part(room_at(p) + suffix, material)

    def of(self, room):
        """Gives the parts of one room: of("Store")("rust")."""
        return lambda material: self.batch.part(room, material)


# --- Age ---------------------------------------------------------------------------------

# Rust runs down from here: x, y, z, half width, length.
STREAKS = []


def streak(point, width, length):
    STREAKS.append((*point, width, length))


def weather(p):
    """Tint of masonry: blotches, the film and the pale lines of the surges in the lower rooms, slime where
    the water always stands, dust in the upper ones, and rust below iron. Damp and salts are in the
    materials."""
    x, y, z = p
    k = 0.95 + 0.14 * noise(x, y, z, 0.24) + 0.11 * noise(x, y, z, 0.95)
    red, blue = 1.0, 1.0
    if y < FLOOD_Y + 0.03:
        k *= 0.86
        red, blue = 0.96, 0.89
        for height, strength in ((FLOOD_Y, 0.55), (FLOOD_Y - 0.42, 0.18), (FLOOD_Y - 1.1, 0.12)):
            line = max(0.0, 1 - abs(y - height) / 0.055)
            k *= 1 + strength * line * max(0.0, 0.75 + 1.1 * noise(x, height, z, 0.6))
    elif y > 2.95:
        # Nobody has washed or painted here, and no water has come: grey dust.
        red, blue = 0.98, 0.95
        k *= 1.04
    if x > -20.0:
        # Damp climbs up from the floor of each room, and the soot of a hundred years of lamps lies under its
        # ceiling: thick in the machine chamber, where the engine smoked, thin in the others.
        foot, lid, smoke = next(((f, l, s) for f, l, s in ((0.3, 2.9 if x > -14.6 or z < -84.0 else 4.9, 0.62), (3.0, 5.6 if z < -88.6 else 7.5, 0.3), (5.3, 7.5, 0.3)) if y < l + 0.01), (5.3, 7.5, 0.3))
        damp = smoothstep(1.1, 0.05, y - foot + 0.6 * noise(x, 2, z, 0.7))
        soot = smoothstep(1.5, 0.2, lid - y + 0.8 * noise(x, 7, z, 0.5))
        k *= (1 - 0.4 * damp) * (1 - smoke * soot)
        red, blue = red * (1 - 0.1 * damp), blue * (1 - 0.18 * damp)
    if x < -21.3 and y < 0.35:
        slimy = smoothstep(0.32, -0.12, y + 0.16 * noise(x, 2, z, 1.6))
        red, blue = red * (1 - 0.06 * slimy), blue * (1 - 0.12 * slimy)
        k *= 1 - 0.34 * slimy
    colour = (k * red, k, k * blue)
    for sx, sy, sz, width, length in STREAKS:
        away = math.hypot(x - sx, z - sz)
        if away < width and sy - length < y < sy + 0.08:
            wander = 0.75 + 0.5 * noise(x * 6, y, z * 6, 0.8)
            strength = min(1.0, smoothstep(width, width * 0.2, away) * smoothstep(sy - length, sy, y) * wander)
            colour = tuple(c * (1 - s * strength) for c, s in zip(colour, (0.38, 0.62, 0.78)))
    return colour


def use_weather():
    """Every model calls this before it makes anything: another one may have been built before it."""
    masonry.use_weather(weather, FLOOD_Y)
