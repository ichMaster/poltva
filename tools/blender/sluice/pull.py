"""The handle at the platform that hangs on the cable of the bell, the cable from there over two pulleys
to the gangway, and what is left of both after it has torn. The names say where bell_pull.gd puts a
part, and its origin is that node. What stays goes with the fixed parts into the level."""

import math

import old_sluice
import zone_6
from props.geo import Frame, add, beam, box, lerp, sub, tint, tube

from . import numbers
from .letters import cast_text, raised
from .shapes import CAST, RUSTY, X, Y, Z, bolt, turned

HERE = Frame((0.0, 0.0, 0.0))
WIRE = (0.62, 0.60, 0.57)
R = 0.017
SHEAVE = 0.10
NODES = numbers.PULL.nodes
ORIGIN = tuple(numbers.ZONE.nodes["Props/BellPull"][1])
CEILING = tuple(NODES["Hanging"][1])[1]
FAR = tuple(NODES["Pulley"][1])
# The cable from the gangway arrives below the near pulley and goes up close beside the one of the
# handle, so that both go through the hole in the vault that zone_6.py makes for them.
NEAR = (0.0, FAR[1] + 2 * SHEAVE, -0.042 - SHEAVE)


def build(batch, rng):
    _hanging(batch, rng)
    _run(batch)
    _torn(batch, rng)


def _handle(batch, name, rng):
    """A turned grip in an iron stirrup, red at both ends."""
    wood, red, iron = (batch.part(name, m) for m in ("wood", "sluice_works_red", "rust"))
    half = 0.19
    turned(wood, (0, 0, -0.105), Z, [(0.027, 0.0), (0.031, 0.05), (0.032, 0.105), (0.031, 0.16), (0.027, 0.21)], 12, (1.0, 0.86, 0.68))
    for side in (-1, 1):
        turned(red, (0, 0, side * 0.10), (0, 0, side), [(0.031, 0.0), (0.033, 0.03), (0.026, 0.055), (0.026, 0.075), (0.036, 0.088), (0.030, 0.112), (0.0, 0.118)], 12)
        tube(iron, [(0, 0, side * half), (0.0, 0.05, side * (half - 0.005)), (0, 0.17, side * 0.06), (0, 0.20, side * 0.018)], 0.0085, 6, tint(rng, RUSTY, 0.08))
        turned(iron, (0, 0, side * (half + 0.004)), (0, 0, side), [(0.017, -0.02), (0.017, 0.0), (0.0, 0.004)], 8, tint(rng, CAST, 0.08))
    turned(iron, (0, 0.185, 0), Y, [(0.0, 0.0), (0.021, 0.004), (0.024, 0.03), (0.018, 0.05), (0.0, 0.052)], 10, tint(rng, CAST, 0.06))
    # The end of the cable, bent back and clamped.
    tube(iron, [(0, 0.22, 0), (0.012, 0.27, 0), (0.024, 0.33, 0), (0.026, 0.40, 0)], 0.010, 6, WIRE)
    for y in (0.29, 0.36):
        box(iron, HERE, (0.010, y, 0), (0.058, 0.022, 0.044), tint(rng, CAST, 0.08), 0.004)


def _hanging(batch, rng):
    _handle(batch, "Handle", rng)
    _plate(batch)
    drop = -tuple(NODES["Hanging/Handle"][1] - NODES["Hanging"][1])[1]
    tube(batch.part("HandleCable", "cable"), [(0, -drop + 0.22, 0), (0, -drop * 0.5, 0), (0, 0.0, 0)], R, 7, WIRE)


def _plate(batch):
    """An enamel plate on the cable above the grip, so that one finds the grip from afar: one face to the
    channel and the keeper beyond it, the other to the platform."""
    white, red, rust = (batch.part("Handle", m) for m in ("sluice_works_enamel", "sluice_works_red", "rust"))
    wide, high, middle, thick = 0.50, 0.25, 0.60, 0.012
    for side in (-1, 1):
        face = Frame((0.0, 0.0, 0.0), side * math.pi / 2)
        a0, a1, b0, b1, cut = -wide / 2, wide / 2, middle - high / 2, middle + high / 2, 0.03
        outline = [(a0 + cut, b0), (a1 - cut, b0), (a1, b0 + cut), (a1, b1 - cut), (a1 - cut, b1), (a0 + cut, b1), (a0, b1 - cut), (a0, b0 + cut)]
        old_sluice.prism(white, face, outline, R, R + thick, (1.0, 1.0, 1.0), 0.004)
        raised(red, red, face, old_sluice.inset(outline, 0.022), True, 0.014, R + thick, 0.002, (1.0, 1.0, 1.0))
        cast_text(red, red, face, "ДЗВІН", 0.0, middle - 0.055, 0.115, R + thick, 0.004, _Even())
    for y in (middle - high / 2, middle + high / 2):
        box(rust, HERE, (0, y, 0), (2 * R + 2 * thick + 0.008, 0.024, 0.05), CAST, 0.003)


class _Even:
    """Paint is as bright on every letter."""

    @staticmethod
    def uniform(low, high):
        return (low + high) / 2


def _run(batch):
    """From the gangway up, over the far pulley, along to the near one and up through the vault."""
    part = batch.part("Run", "cable")
    gangway_y = numbers.ZONE.nodes["Props/Gangway"][1][1] + numbers.GANGWAY["CABLE_Y"] - ORIGIN[1]
    x, _, z = FAR
    points = [(x, gangway_y, z), (x, gangway_y + 0.3, z), (x, FAR[1], z)]
    for i in range(1, 6):
        a = math.pi / 2 * i / 5
        points.append((x, FAR[1] + SHEAVE * math.sin(a), z + SHEAVE - SHEAVE * math.cos(a)))
    start, end = (x, FAR[1] + SHEAVE, z + SHEAVE), (NEAR[0], NEAR[1] - SHEAVE, NEAR[2])
    for i in range(1, 16):
        t = i / 16
        points.append((lerp(start[0], end[0], t), lerp(start[1], end[1], t) - 0.16 * 4 * t * (1 - t), lerp(start[2], end[2], t)))
    for i in range(6):
        a = math.pi / 2 * i / 5
        points.append((NEAR[0], NEAR[1] - SHEAVE * math.cos(a), NEAR[2] + SHEAVE * math.sin(a)))
    points.append((NEAR[0], CEILING - 0.02, NEAR[2] + SHEAVE))
    tube(part, points, R, 7, WIRE)


def _frayed(part, points, rng):
    """A loose piece of cable whose wires have sprung apart at the end."""
    tube(part, points, R, 7, WIRE)
    way = sub(points[-1], points[-2])
    size = math.sqrt(sum(k * k for k in way))
    way = tuple(k / size for k in way)
    for k in range(6):
        a = k * math.tau / 6
        side = (math.cos(a), 0.0, math.sin(a)) if abs(way[1]) > 0.7 else (0.0, abs(math.cos(a)), math.sin(a))
        tip = add(points[-1], add(tuple(0.09 * w for w in way), tuple(0.035 * s for s in side)))
        tube(part, [points[-1], tip], [0.005, 0.002], 4, WIRE)


def _torn(batch, rng):
    ends = batch.part("TornEnds", "cable")
    _frayed(ends, [(0.0, CEILING - 0.02, 0.0), (0.01, CEILING - 0.6, 0.0), (0.05, CEILING - 1.1, 0.02), (0.14, CEILING - 1.5, 0.03)], rng)
    x, y, z = FAR
    over = [(x, y + SHEAVE * math.sin(a), z + SHEAVE - SHEAVE * math.cos(a)) for a in (math.pi * k / 10 for k in range(1, 8))]
    _frayed(ends, over[::-1] + [(x, y - 0.1, z), (x - 0.01, y - 0.6, z + 0.01), (x + 0.03, y - 1.05, z - 0.02)], rng)
    _handle(batch, "FloorHandle", rng)
    # It lies on its side with the stirrup along x. The node is 5 cm above the floor.
    for material in ("wood", "sluice_works_red", "rust"):
        part = batch.part("FloorHandle", material)
        part.vertices = [(y, -x - 0.014, z) for x, y, z in part.vertices]
    # The cable runs on from the clamps and curls up in loops that get narrower.
    steps, step = 40, 0.07
    heading, x, z = 0.0, 0.39, 0.0
    points = [(0.30, -0.025, 0.0), (x, -0.032, z)]
    for i in range(1, steps + 1):
        x, z = x + step * math.cos(heading), z - step * math.sin(heading)
        heading -= step * (0.4 + 3.6 * min(1.0, i / 14) + 0.9 * math.sin(i * 0.31))
        # Each loop lies on the one before.
        points.append((x, -0.032 + 0.022 * i / steps, z))
    _frayed(batch.part("FloorCable", "cable"), points, rng)


class Fixed:
    """The pulleys with their irons, and the roller at the railing. Everything above the brick vaults
    of the hall, up to the bell, belongs to the building and to the bell."""

    @staticmethod
    def build(batch, rng):
        rust = batch.part("BellCable", "rust")

        def at(p):
            return add(ORIGIN, p)

        for x, y, z, axis_z in ((*FAR, FAR[2] + SHEAVE), (*NEAR, NEAR[2])):
            place = at((x, y, axis_z))
            groove = [(0.0, -0.022), (SHEAVE + 0.012, -0.022), (SHEAVE + 0.012, -0.018), (SHEAVE - R, -0.006), (SHEAVE - R, 0.006),
                      (SHEAVE + 0.012, 0.018), (SHEAVE + 0.012, 0.022), (0.0, 0.022)]
            turned(rust, place, X, groove, 16, tint(rng, (0.95, 0.92, 0.88), 0.05))
            turned(rust, add(place, (-0.045, 0, 0)), X, [(0.0, 0.0), (0.016, 0.0), (0.016, 0.09), (0.0, 0.09)], 8, tint(rng, CAST, 0.08))
            # Two cheeks go up to the hook on the rod.
            for side in (-1, 1):
                beam(rust, add(place, (side * 0.033, -0.03, 0)), add(place, (side * 0.033, 0.17, 0)), 0.034, 0.007, tint(rng, RUSTY, 0.08), 0.0, X)
            box(rust, HERE, add(place, (0, 0.18, 0)), (0.078, 0.024, 0.04), tint(rng, RUSTY, 0.08), 0.004)
            top = (place[0], zone_6.vault_y(place[2]), place[2])
            tube(rust, [add(place, (0, 0.19, 0)), (place[0] + 0.006, (place[1] + top[1]) / 2, place[2]), top], 0.014, 7, tint(rng, RUSTY, 0.1))
            if z == NEAR[2]:
                # Its rod is screwed into the plate through which the cable goes up.
                bolt(rust, add(top, (0, -0.012, 0)), (0, -1, 0), 0.026, 0.020, tint(rng, CAST, 0.1))
                continue
            box(rust, HERE, add(top, (0, 0.02, 0)), (0.15, 0.06, 0.15), tint(rng, RUSTY, 0.1), 0.004)
            for dx in (-0.055, 0.055):
                for dz in (-0.055, 0.055):
                    bolt(rust, add(top, (dx, -0.010, dz)), (0, -1, 0), 0.010, 0.010, tint(rng, CAST, 0.1))
        # The roller at the post of the railing, around which the cable from the gangway turns up.
        gangway_y = numbers.ZONE.nodes["Props/Gangway"][1][1] + numbers.GANGWAY["CABLE_Y"]
        post = numbers.works("RailPostGapFar")
        spot = (ORIGIN[0] + FAR[0] - 0.045, gangway_y + 0.045, ORIGIN[2] + FAR[2])
        turned(rust, add(spot, (0, 0, -0.02)), Z, [(0.0, 0.0), (0.040, 0.0), (0.026, 0.014), (0.026, 0.026), (0.040, 0.04), (0.0, 0.04)], 12, tint(rng, CAST, 0.08))
        beam(rust, add(spot, (0, 0, -0.03)), (post.center[0], spot[1], post.center[2] - 0.03), 0.012, 0.03, tint(rng, RUSTY, 0.1))
