"""The sluice hall: where its parts lie, and how its masonry has aged. All sizes come from the solid blocks
of the scene."""

import math
import re

import common
import zone_blocks
from props.geo import smoothstep

from . import masonry
from .masonry import noise

ZONE = zone_blocks.read("zone_6_sluice")
# The solid parts of the hut of the keeper, seen from the middle of its floor.
HUT = zone_blocks.read("../keeper_hut")
# The rooms beyond this plane belong to zone_6_tunnels.py. The openings in the wall before it are here.
BEHIND_X = float(ZONE.blocks["Walls/WallFarBankSide1"].low[0])
BLOCKS = {path: block for path, block in ZONE.blocks.items() if block.high[0] > BEHIND_X + 0.01}


def low(path):
    return tuple(float(n) for n in BLOCKS[path].low)


def high(path):
    return tuple(float(n) for n in BLOCKS[path].high)


def marker(path):
    return tuple(float(n) for n in ZONE.nodes[path][1])


def hut_low(name):
    return tuple(float(n) for n in HUT.blocks[f"Solids/{name}"].low + ZONE.nodes["Props/KeeperHut"][1])


def hut_high(name):
    return tuple(float(n) for n in HUT.blocks[f"Solids/{name}"].high + ZONE.nodes["Props/KeeperHut"][1])


BANK_X, BANK_Y = high("Floor/FarBankNear")[:2]          # the edge of the far bank and its floor
EDGE_X, PLATFORM_Y = low("Floor/Platform")[0], high("Floor/Platform")[1]
LEFT_X, RIGHT_X = high("Walls/WallFarBankSide1")[0], low("Walls/WallPlatformSide")[0]
NEAR_Z, END_Z = low("Walls/WallNearMiddle")[2], high("Walls/WallEnd")[2]
START_Z = high("Floor/BedNear")[2]                      # where the floors begin
CEILING_Y = low("Walls/CeilingNear")[1]
BED_Y, DEEP_Y = high("Floor/BedNear")[1], high("Floor/PoolBottom")[1]
POOL_X = low("Floor/PoolBottom")[0]                     # between the dry way and the pool
POOL_NEAR, POOL_FAR = high("Floor/PoolSlopeNear")[2], low("Floor/PoolSlopeFar")[2]
SLOPE_M = high("Floor/PoolSlopeNear")[2] - low("Floor/PoolSlopeNear")[2]
GATES_Z = low("Floor/BedAtGates")[2]                    # behind it the bed is deep
PASSAGE = (low("Walls/WallNearOverPassage")[0], high("Walls/WallNearOverPassage")[0],
           low("Walls/WallNearOverPassage")[1])
DOOR = (low("Walls/WallNearOverDoorway")[0], high("Walls/WallNearOverDoorway")[0],
        low("Walls/WallNearOverDoorway")[1])
FLOOD_Y = float(re.search(r"water_level_surge_m = ([\d.]+)", (common.ROOT / "data" / "balance.tres").read_text())[1])

# The low vault over the entry basin, the wall on arches between the basins and the gates, the wall that
# parts the platform, the arch across it, and the hut of the keeper with its room.
VAULT_LOW, VAULT_HIGH = low("Walls/EntryVault"), high("Walls/EntryVault")
CROSS_FAR, CROSS_NEAR = low("Walls/CrossWall1")[2], high("Walls/CrossWall1")[2]
PART_LEFT, PART_RIGHT = low("Walls/PlatformWall1")[0], high("Walls/PlatformWall1")[0]
KEEPER_LOW, KEEPER_HIGH = (*hut_low("Crib")[:2], hut_low("Roof")[2]), hut_high("Roof")
ROOM_LOW = (LEFT_X, hut_high("Crib")[1], hut_high("WallFar")[2])
ROOM_HIGH = (hut_low("WallChannel1")[0], hut_low("Roof")[1], hut_low("WallNear")[2])
GALLERY_X, GALLERY_Y = high("Floor/GalleryNear")[:2]

UNDER = masonry.UNDER
OVERHEAD = 2.2      # above a floor; higher up things may stand out
BAYS = 6            # of the walls, between the main girders
BAY = (NEAR_Z - END_Z) / BAYS
THIRDS = 3          # parts of the hall along its length, so that not all of it is always drawn

HIDEOUT = "Props/Hideout/"
PIPE_X, _, PIPE_Z = (float(n) for n in BLOCKS[HIDEOUT + "StovePipe"].center)
STOVE_TOP = high(HIDEOUT + "Stove")[1]
# The arch in the wall behind the gates, through which the water of a surge runs off.
OVERFLOW = marker("Props/OverflowFar")
OVERFLOW_HALF = 1.3

# Rust runs down from here: x, y, z, half width, length.
STREAKS = []


def streak(point, width, length):
    STREAKS.append((*point, width, length))


def third(z):
    """The part of the hall in which a place lies: 1 at the entrance to 3 at the dam."""
    return min(THIRDS, max(1, 1 + int((NEAR_Z - z) / (NEAR_Z - END_Z) * THIRDS)))


def third_cuts():
    return [NEAR_Z - (NEAR_Z - END_Z) * i / THIRDS for i in range(1, THIRDS)]


def cuts_at_thirds(start, stop):
    """Cuts a way along z where one part of the hall ends and the next begins."""
    return [start] + [z for z in third_cuts() if stop + 0.3 < z < start - 0.3] + [stop]


def slime(x, y, z):
    """How much of the slime of the overflow lies on a place of the bank wall, 0 to 1: it hangs in
    streaks from its lip, where the last water of every surge drips off."""
    _, lip_y, lip_z = OVERFLOW
    beside = abs(z - lip_z) - OVERFLOW_HALF
    if abs(x - LEFT_X) < 0.12 and beside < 0.25 and y < lip_y + 0.02:
        long = 1.15 + 0.95 * noise(3, lip_z, z * 3.1, 1.0)
        return smoothstep(0.25, -0.1, beside) * smoothstep(lip_y - long - 0.5, lip_y - long * 0.35, y) * (0.72 + 0.5 * noise(z * 5.5, y * 0.4, 8, 1.0))
    return 0.0


def weather(p):
    """Tint of masonry: blotches, the film and the pale lines that the surges have left up to
    FLOOD_Y, rust below iron, soot above the stove. Damp, moss and salts are in the materials."""
    x, y, z = p
    k = 0.93 + 0.13 * noise(x, y, z, 0.24) + 0.10 * noise(x, y, z, 0.95)
    red, blue = 1.0, 1.0
    if y < FLOOD_Y + 0.03:
        k *= 0.83 + 0.05 * smoothstep(FLOOD_Y, BANK_Y, y)
        red, blue = 0.95, 0.88
    for height, strength in ((FLOOD_Y, 0.55), (FLOOD_Y - 0.42, 0.18), (FLOOD_Y - 1.1, 0.12)):
        line = max(0.0, 1 - abs(y - height) / 0.055)
        k *= 1 + strength * line * max(0.0, 0.75 + 1.1 * noise(x, height, z, 0.6))
    k *= 1 - 0.28 * smoothstep(CEILING_Y - 1.3, CEILING_Y - 0.4, y)
    if x > PART_LEFT - 0.01 and y > PLATFORM_Y:
        # Nobody airs the back passage of the platform: damp climbs up from its floor, and the soot of old
        # lamps hangs below its ceiling.
        damp = smoothstep(1.3, 0.1, y - PLATFORM_Y + 0.7 * noise(x, 2, z, 0.7))
        soot = smoothstep(1.9, 0.5, CEILING_Y - y + 0.9 * noise(x, 7, z, 0.5))
        k *= (1 - 0.42 * damp) * (1 - 0.5 * soot)
        red, blue = red * (1 - 0.1 * damp), blue * (1 - 0.16 * damp)
    colour = (k * red, k, k * blue)
    for sx, sy, sz, width, length in STREAKS:
        away = math.hypot(x - sx, z - sz)
        if away < width and sy - length < y < sy + 0.08:
            wander = 0.75 + 0.5 * noise(x * 6, y, z * 6, 0.8)
            strength = min(1.0, smoothstep(width, width * 0.2, away) * smoothstep(sy - length, sy, y) * wander)
            colour = tuple(c * (1 - s * strength) for c, s in zip(colour, (0.42, 0.64, 0.78)))
    green = min(1.0, slime(x, y, z))
    colour = tuple(c * (1 - s * green) for c, s in zip(colour, (0.78, 0.62, 0.80)))
    # The smoke of the stove comes out at its door and at the joints of the pipe.
    reach = 0.5 + 0.17 * max(y - STOVE_TOP, 0.0)
    away = math.hypot(x - PIPE_X, (z - PIPE_Z) * (1.0 + 0.3 * noise(3, y, z, 0.8)))
    soot = smoothstep(reach * 1.5, reach * 0.45, away) * smoothstep(PLATFORM_Y + 0.2, PLATFORM_Y + 1.3, y) * (1 - 0.45 * smoothstep(5.5, 7.5, y))
    return tuple(c * (1 - 0.72 * soot) for c in colour)


def use_weather():
    """Every model calls this before it makes anything: another one may have been built before it."""
    masonry.use_weather(weather, FLOOD_Y)
