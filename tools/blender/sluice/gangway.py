"""The gangway from the door of the keeper to the platform, in the pieces in which it breaks, its ladder
down to the far bank, and the cable of the bell beside it. The origin of a piece is the middle of the top of
its planks."""

import math
import random

from props.geo import Frame, add, beam, box, lashing, lerp, rope, shade, smoothstep, tint, tube

from . import numbers
from .shapes import CAST, OAK, RUSTY, X, Y, Z, rivet, rough, timber, turned

HERE = Frame((0.0, 0.0, 0.0))
N = numbers.GANGWAY
HALF = N["CHANNEL_HALF_M"]
WIDTH, DECK, RAIL = N["WIDTH_M"], N["DECK_M"], N["RAIL_M"]
LOW_RAIL, TOP_RAIL = N["LOW_RAIL_Y"], N["TOP_RAIL_Y"]
CABLE_Y, CABLE_Z, CABLE_R = N["CABLE_Y"], N["CABLE_Z"], 0.017
LADDER_X, GAP_HALF, LADDER_DOWN, LADDER_Z = N["LADDER_X"], N["LADDER_GAP_HALF_M"], N["LADDER_DOWN_M"], N["LADDER_Z"]
PLANK = 0.05
# Arms from the back of the two piers of the gates carry the part over the channel.
FOOT_Y = -0.95
ROPE = (0.84, 0.76, 0.62)
WIRE = (0.62, 0.60, 0.57)
# The rungs of the ladder are as far apart as those of level/blocks/rungs.gd, and its poles rise so far over the
# planks: over the heads of those who walk there.
RUNG_STEP = 0.3
LADDER_TOP = 2.0
# Beams and posts are older than the planks, and darker.
BEAM = (0.72, 0.66, 0.59)


def build(batch, rng):
    count = round(N["PIECES"])
    length = 2 * HALF / count
    _part(batch, rng, "FarBank", N["DOOR_X"], -HALF, False)
    for index in range(count):
        a = -HALF + index * length
        _part(batch, rng, f"Channel{index + 1}", a, a + length, True)
    _cable(batch, rng)
    _torn_deck(batch, rng)


def _part(batch, rng, name, from_x, to_x, over_channel):
    length, middle = to_x - from_x, (from_x + to_x) / 2
    x0, x1 = -length / 2, length / 2
    wood, iron, cord = (batch.part(name, m) for m in ("wood", "rust", "rope"))
    base = (0.88, 0.80, 0.70)
    # Planks of any width, some lying a little askew. Their tops keep to the solid.
    x = x0
    while x < x1 - 0.01:
        w = min(rng.uniform(0.16, 0.27), x1 - x)
        if x1 - x - w < 0.12:
            w = x1 - x
        reach = WIDTH / 2 + rng.uniform(-0.03, 0.035)
        far = WIDTH / 2 + rng.uniform(-0.03, 0.035)
        yaw = rng.uniform(-0.02, 0.02)
        drop = rng.uniform(0.0, 0.008)
        colour = tint(rng, rng.choice([base, OAK, (0.72, 0.68, 0.62)]), 0.14)
        middle_x = x + w / 2
        worn = lambda p, c=colour: shade(c, 1.0 + 0.18 * rough(p, 3.0) - 0.12 * (abs(p[2]) > 0.3))
        timber(wood, (middle_x - yaw * far, -PLANK / 2 - drop, -far), (middle_x + yaw * reach, -PLANK / 2 - drop, reach), w - rng.uniform(0.008, 0.02),
               PLANK, worn, Y, 0.007, 2)
        for z in (-0.36, 0.36):
            rivet(iron, (middle_x + rng.uniform(-0.03, 0.03), -drop, z + rng.uniform(-0.02, 0.02)), Y, 0.008, tint(rng, CAST, 0.1), 0.003)
        x += w
    # Two beams below.
    for z in (-0.36, 0.36):
        timber(wood, (x0, -(DECK + PLANK) / 2, z), (x1, -(DECK + PLANK) / 2, z), 0.10, DECK - PLANK, tint(rng, BEAM, 0.08), Y, 0.008, 2)
    for side in (-1, 1):
        if side > 0 and not over_channel:
            # The rail is open at the ladder, whose poles are its posts there.
            _rail(batch, rng, name, side, x0, LADDER_X - GAP_HALF - middle)
            _rail(batch, rng, name, side, LADDER_X + GAP_HALF - middle, x1)
            _ladder(batch, random.Random(632), name, LADDER_X - middle)
        else:
            _rail(batch, rng, name, side, x0, x1)
    for name_ in ("PierLeft", "PierRight"):
        pier = numbers.works(f"Gates/{name_}")
        if over_channel and from_x < pier.center[0] < to_x:
            _brace(batch, rng, name, pier.center[0] - middle, pier.low[2] - numbers.ZONE.nodes["Props/Gangway"][1][2])
    if not over_channel:
        _far_bank_end(batch, rng, name, middle, x1)


def _rail(batch, rng, name, side, x0, x1):
    """The posts, the pole and the rope on one side between two places."""
    wood, iron, cord = (batch.part(name, m) for m in ("wood", "rust", "rope"))
    length, z = x1 - x0, side * (WIDTH + RAIL) / 2
    posts = max(1, math.ceil(length / 1.1))
    spots = [x0 + (i + 0.5) * length / posts for i in range(posts)]
    for x in spots:
        lean = rng.uniform(-0.012, 0.012)
        timber(wood, (x, -DECK, z), (x + lean, TOP_RAIL + 0.055, z + rng.uniform(-0.006, 0.006)), 0.058, 0.062, tint(rng, BEAM, 0.1), X, 0.007)
        rivet(iron, (x, -0.12, z + side * 0.03), (0, 0, side), 0.018, tint(rng, CAST, 0.1))
        # The rail is tied to the post.
        lashing(cord, (x - 0.035, TOP_RAIL, z), (x + 0.035, TOP_RAIL, z), 0.040, tint(rng, ROPE, 0.1), 0.07)
    # A rail of rough poles, whose ends overlap at the joints between the pieces.
    n = max(2, round(length / 0.5))
    seed = rng.uniform(0, 50)
    ring = [tint(rng, (0.96, 0.88, 0.76), 0.08) for _ in range(n + 1)]
    tube(wood, [(lerp(x0, x1, i / n), TOP_RAIL + 0.010 * rough((i, seed, 0), 0.7), z + 0.010 * rough((i, 0, seed), 0.7)) for i in range(n + 1)],
         [0.031 + 0.003 * rough((i, 1, seed), 0.8) for i in range(n + 1)], 7, [c for c in ring for _ in range(7)])
    # A rope at the height of the knees, slack between the posts.
    knots = [x0] + spots + [x1]
    for a, b in zip(knots, knots[1:]):
        half = a == x0 or b == x1
        sag = 0.025 if not half else 0.012
        ay = LOW_RAIL - (0.012 if a == x0 else 0.0)
        by = LOW_RAIL - (0.012 if b == x1 else 0.0)
        rope(cord, (a, ay, z), (b, by, z), sag, 0.017, 5, 6, tint(rng, ROPE, 0.06))
    for x in spots:
        lashing(cord, (x - 0.045, LOW_RAIL, z), (x + 0.045, LOW_RAIL, z), 0.043, tint(rng, ROPE, 0.08), 0.045)
    if side < 0:
        # An eye on every post guides the cable.
        for x in spots:
            beam(iron, (x, CABLE_Y, z - 0.02), (x, CABLE_Y, CABLE_Z + 0.022), 0.022, 0.012, tint(rng, RUSTY, 0.1))
            _ring(iron, (x, CABLE_Y, CABLE_Z), 0.026, 0.006, tint(rng, RUSTY, 0.1))


def _ladder(batch, rng, name, x):
    """The way down to the far bank. Its two poles rise higher than the rail and carry a bar, so that somebody
    who walks toward the door sees the opening from far, and hands have polished them. The rungs are paler than
    the planks, and trodden in the middle."""
    wood, iron, cord = (batch.part(name, m) for m in ("wood", "rust", "rope"))
    pale, top = (1.0, 0.94, 0.82), LADDER_TOP
    for side in (-1, 1):
        px = x + side * (GAP_HALF - 0.02)
        grey = tint(rng, (0.80, 0.73, 0.64), 0.06)

        def aged(p, c=grey):
            handled = smoothstep(0.35, 0.9, p[1])
            damp = smoothstep(-LADDER_DOWN + 0.55, -LADDER_DOWN, p[1])
            return tuple(lerp(a, b, handled) * (1 - 0.45 * damp) * (1 + 0.1 * rough(p, 4.0)) for a, b in zip(c, pale))
        timber(wood, (px, -LADDER_DOWN - 0.04, LADDER_Z), (px + side * 0.012, top, LADDER_Z - 0.01), 0.066, 0.08, aged, X, 0.012, 5)
        # An iron strap holds it to the beam below the planks, and the ends of the rail are tied to it.
        beam(iron, (px, -DECK * 0.6, WIDTH / 2 - 0.1), (px, -DECK * 0.6, LADDER_Z + 0.046), 0.05, 0.012, tint(rng, RUSTY, 0.1))
        box(iron, HERE, (px, -DECK * 0.6, LADDER_Z + 0.044), (0.078, 0.06, 0.012), tint(rng, RUSTY, 0.1), 0.003)
        for y, turns in ((TOP_RAIL, 3), (LOW_RAIL, 2)):
            for k in range(turns):
                at = y + (k - (turns - 1) / 2) * 0.034
                lashing(cord, (px, at - 0.017, LADDER_Z - 0.006), (px, at + 0.017, LADDER_Z - 0.006), 0.056, tint(rng, ROPE, 0.08), 0.02)
        # The bar lies on two notches and is lashed crosswise.
        for tilt in (-0.05, 0.05):
            lashing(cord, (px - 0.03, top - 0.075 - tilt, LADDER_Z - 0.01), (px + 0.03, top - 0.075 + tilt, LADDER_Z - 0.01), 0.062, tint(rng, ROPE, 0.08), 0.05)
    n = 3
    tube(wood, [(lerp(x - GAP_HALF - 0.13, x + GAP_HALF + 0.15, i / n), top - 0.075 + 0.012 * rough((i, 5, 2), 0.7), LADDER_Z - 0.052) for i in range(n + 1)],
         [0.034 + 0.004 * rough((i, 1, 9), 0.8) for i in range(n + 1)], 7, shade(pale, 0.96))
    # A knotted rope hangs from it to hold on to.
    grip, end = x - GAP_HALF + 0.13, top - 1.0
    tube(cord, [(grip + 0.01 * math.sin(i * 1.1), lerp(top - 0.1, end, i / 5), LADDER_Z - 0.05) for i in range(6)], 0.014, 5, tint(rng, ROPE, 0.05))
    for y in (end + 0.04, end + 0.36, end + 0.68):
        turned(cord, (grip, y - 0.03, LADDER_Z - 0.05), Y, [(0.0, 0.0), (0.034, 0.02), (0.034, 0.04), (0.0, 0.06)], 6, tint(rng, ROPE, 0.05))
    count = int(LADDER_DOWN / RUNG_STEP)
    for i in range(count):
        y = -LADDER_DOWN + RUNG_STEP / 2 + RUNG_STEP * i
        shift, reach = rng.uniform(-0.006, 0.006), GAP_HALF + 0.03
        level = rng.uniform(0.93, 1.0)

        def trodden(p, k=level):
            away = smoothstep(0.12, 0.3, abs(p[0] - x))
            return tuple(min(1.0, c * k * lerp(1.0, 0.72, away)) for c in pale)
        timber(wood, (x - reach, y + shift, LADDER_Z), (x + reach, y - shift, LADDER_Z), 0.05, 0.042, trodden, Y, 0.012, 3,
               lambda t: (0.0, -0.008 * math.sin(math.pi * t), 0.0))


def _ring(part, centre, radius, thick, colour):
    """An eye that a cable along x runs through."""
    n = 7
    points = [add(centre, (0.0, radius * math.sin(k * math.tau / n), radius * math.cos(k * math.tau / n))) for k in range(n + 1)]
    tube(part, points, thick, 4, colour, False)


def _brace(batch, rng, name, x, pier_z):
    """An arm from the back of a pier below the beams, and a strut from farther down that carries it."""
    wood, iron = batch.part(name, "wood"), batch.part(name, "rust")
    end = -WIDTH / 2
    timber(wood, (x, -DECK - 0.06, pier_z), (x, -DECK - 0.06, end), 0.13, 0.12, tint(rng, BEAM, 0.08), Y, 0.01, 3)
    timber(wood, (x, FOOT_Y, pier_z), (x, -DECK - 0.11, end + 0.25), 0.11, 0.12, tint(rng, BEAM, 0.08), Y, 0.01, 3)
    for y in (-DECK - 0.06, FOOT_Y):
        box(iron, HERE, (x, y, pier_z - 0.012), (0.24, 0.17, 0.02), tint(rng, RUSTY, 0.1), 0.004)
        for dx in (-0.09, 0.09):
            for dy in (-0.05, 0.05):
                rivet(iron, (x + dx, y + dy, pier_z - 0.022), (0, 0, -1), 0.014, tint(rng, CAST, 0.1))


def _far_bank_end(batch, rng, name, middle, x1):
    """The end of the cable with a handle at the door, and splintered ends at the channel, which the
    next piece hides as long as it hangs there."""
    wood, cable, iron, cord = (batch.part(name, m) for m in ("wood", "cable", "rust", "rope"))
    for z in (-0.36, 0.36):
        for i in range(5):
            dy, dz = rng.uniform(-0.05, 0.05), rng.uniform(-0.032, 0.032)
            y = -(DECK + PLANK) / 2 + dy
            v = [(x1 - 0.01, y - 0.016, z + dz - 0.012), (x1 - 0.01, y - 0.016, z + dz + 0.012), (x1 - 0.01, y + 0.016, z + dz), (x1 + rng.uniform(0.07, 0.19), y, z + dz)]
            wood.add(v, [(0, 3, 1), (1, 3, 2), (2, 3, 0)], tint(rng, BEAM, 0.08))
    end = N["CABLE_END_X"] - middle
    points = [(lerp(end, x1, i / 12), CABLE_Y - 0.010 * abs(math.sin(i * 0.8)), CABLE_Z) for i in range(13)]
    tube(cable, points, CABLE_R, 7, WIRE)
    # The handle of Ostap: a piece of a broom, tied in with two turns.
    turned(wood, (end, CABLE_Y, CABLE_Z - 0.19), Z, [(0.0, 0.0), (0.020, 0.0), (0.026, 0.03), (0.024, 0.19), (0.026, 0.35), (0.020, 0.38), (0.0, 0.38)], 10,
           (1.0, 0.86, 0.68))
    lashing(cable, (end, CABLE_Y, CABLE_Z - 0.03), (end, CABLE_Y, CABLE_Z + 0.03), 0.034, WIRE, 0.05)
    # A post of its own at the door holds the last eye.
    timber(wood, (end + 0.32, -DECK, CABLE_Z), (end + 0.32, CABLE_Y + 0.05, CABLE_Z), 0.07, 0.07, BEAM, X, 0.008, 2)


def _cable(batch, rng):
    """The cable over the channel, whole, and the end that hangs down after it has torn."""
    n = 24
    tube(batch.part("Cable", "cable"), [(lerp(-HALF, HALF, i / n), CABLE_Y - 0.012 * abs(math.sin(math.pi * 6 * i / n)), CABLE_Z) for i in range(n + 1)],
         CABLE_R, 7, WIRE)
    part = batch.part("TornEnd", "cable")
    top, bottom = CABLE_Y + 0.017, CABLE_Y - 1.18
    points = []
    for i in range(15):
        t = i / 14
        points.append((-HALF - 0.045 + 0.10 * min(1.0, t * 6) - 0.03 * t + 0.02 * math.sin(t * 7), lerp(top - 0.017, bottom, t ** 1.15), CABLE_Z - 0.02 * math.sin(t * 5)))
    tube(part, points, CABLE_R, 7, WIRE)
    # Its wires have sprung apart.
    for k in range(6):
        a = k * math.tau / 6
        tip = add(points[-1], (0.035 * math.cos(a), -0.09 + 0.03 * math.sin(3 * a), 0.035 * math.sin(a)))
        tube(part, [points[-1], add(points[-1], (0.012 * math.cos(a), -0.05, 0.012 * math.sin(a))), tip], [0.005, 0.004, 0.002], 4, WIRE)


def _torn_deck(batch, rng):
    """What hangs from the part over the far bank once the rest has gone: the ends of the rails and
    of the ropes, and a plank on its last nail. All of it is beyond the end of the solid planks."""
    wood, cord = batch.part("TornDeck", "wood"), batch.part("TornDeck", "rope")
    pole = tint(rng, (0.96, 0.88, 0.76), 0.08)
    for side in (-1, 1):
        z = side * (WIDTH + RAIL) / 2
        # The rail has broken a little before the edge.
        reach = 0.24 if side < 0 else 0.13
        tip = (-HALF + reach, TOP_RAIL - 0.02 - reach * 0.12, z)
        tube(wood, [(-HALF - 0.02, TOP_RAIL, z), tip], [0.031, 0.026], 8, pole)
        for i in range(6):
            a = i * math.tau / 6 + 0.3
            foot = add(tip, (-0.03, 0.017 * math.sin(a), 0.017 * math.cos(a)))
            tube(wood, [foot, add(foot, (rng.uniform(0.05, 0.16), 0.006 * math.sin(a), 0.006 * math.cos(a)))], [0.010, 0.002], 4, shade(pole, 1.1))
        # The rope of the lower rail hangs down over the edge.
        length = 1.05 if side < 0 else 0.7
        points = [(-HALF - 0.02, LOW_RAIL - 0.012, z), (-HALF + 0.03, LOW_RAIL - 0.03, z)]
        points += [(-HALF + 0.055 + 0.012 * math.sin(i * 1.3), LOW_RAIL - 0.03 - length * i / 7, z + 0.02 * math.sin(i * 0.9 + side)) for i in range(1, 8)]
        colour = tint(rng, ROPE, 0.06)
        tube(cord, points, 0.017, 6, colour)
        for i in range(5):
            a = i * math.tau / 5
            tube(cord, [points[-1], add(points[-1], (0.022 * math.cos(a), -0.08, 0.022 * math.sin(a)))], [0.007, 0.003], 4, colour, False)
    # A piece of the pole still hangs in its lashing.
    z = -(WIDTH + RAIL) / 2
    tube(wood, [(-HALF + 0.08, TOP_RAIL - 0.07, z - 0.05), (-HALF + 0.17, TOP_RAIL - 0.45, z - 0.045), (-HALF + 0.24, TOP_RAIL - 0.86, z - 0.05)], [0.027, 0.029, 0.026], 8, shade(pole, 0.9))
    lashing(cord, (-HALF + 0.10, TOP_RAIL - 0.02, z - 0.02), (-HALF + 0.10, TOP_RAIL - 0.13, z - 0.03), 0.050, tint(rng, ROPE, 0.08), 0.10)
    # The plank on its last nail, turned downward, and what is left of another.
    grey = tint(rng, (0.78, 0.72, 0.64), 0.08)
    timber(wood, (-HALF + 0.13, -0.05, 0.36), (-HALF + 0.17, -0.86, 0.17), PLANK * 0.9, 0.19, lambda p: shade(grey, 1.0 + 0.2 * rough(p, 3.0)), Z, 0.007, 4)
    for i in range(7):
        z = -0.42 + i * 0.055
        reach = 0.05 + 0.14 * abs(rough((i, 0, 0), 0.9, 7.0)) + 0.02 * (i % 2)
        v = [(-HALF - 0.01, -PLANK, z), (-HALF - 0.01, -PLANK, z + 0.055), (-HALF - 0.01, -0.008, z + 0.055), (-HALF - 0.01, -0.008, z), (-HALF + reach, -0.03, z + 0.03)]
        wood.add(v, [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], tint(rng, OAK, 0.1))
