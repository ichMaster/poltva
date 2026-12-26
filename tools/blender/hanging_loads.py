"""What the Masons have hung from the vaults of the zones 5 and 6: stones in a net and sacks of sand
in a sling, each on a rope with a small lantern. level/hanging_load.gd shows the objects by their
names and lets the load fall when a harpoon has struck it. The origins:

  LoadHook      plate with a ring, at the brickwork above
  LoadRope      1 m of rope upwards, stretched to the length it needs
  LoadRopeEnd   what is left on the ring when the rope has torn, downwards
  LoadLantern   lantern that is tied to the rope, at the rope
  LoadLight     its glass
  NetLoad       the load, downwards from the knot that the rope holds
  SackLoad
  NetHeap       the same on the ground, lower than a step, upwards from the ground
  SackHeap
"""

import math
import pathlib
import random
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402
from props.geo import Batch, Frame, add, box, lathe, lerp, mix, shade, spread, tint, tube  # noqa: E402
from sluice.shapes import sandbag, stone  # noqa: E402

HERE = Frame((0.0, 0.0, 0.0))
TAU = math.tau

HEMP = (0.90, 0.80, 0.62)
TARRED = (0.52, 0.45, 0.36)
FORGED = (0.72, 0.64, 0.58)
SACKING = (0.98, 0.94, 0.86)
STONES = [(0.92, 0.90, 0.86), (0.76, 0.74, 0.70), (0.84, 0.78, 0.68), (0.62, 0.62, 0.60)]
SAND = (0.80, 0.68, 0.48)

# The body of stones in the net: the middle below the knot, half the width, half the height.
NET = (-0.47, 0.37, 0.25)
# How high a heap may be. The player steps over it: step_height_m in data/balance.tres is 0.35.
HEAP = 0.33


def twisted(part, points, radius, colour, strands=3, sides=5):
    """A rope of strands that run around each other. points lie close enough to be a line."""
    length = 0.0
    turns = []
    for k, p in enumerate(points):
        if k:
            length += math.dist(points[k - 1], p)
        turns.append(length)
    for s in range(strands):
        path = []
        for p, way in zip(points, turns):
            a = TAU * (s / strands + way / (radius * 13))
            path.append(add(p, (math.cos(a) * radius * 0.5, 0.0, math.sin(a) * radius * 0.5)))
        tube(part, path, radius * 0.62, sides, shade(colour, 0.86 + 0.09 * s), caps=False)


def hook(batch):
    iron = batch.part("LoadHook", "iron")
    lathe(iron, HERE, [(0.0, -0.022), (0.052, -0.022), (0.06, -0.012), (0.06, 0.03)], 8, FORGED, smooth=False)
    for k in range(4):
        a = TAU * (k + 0.5) / 4
        lathe(iron, Frame((0.04 * math.cos(a), -0.020, 0.04 * math.sin(a))), [(0.0, -0.010), (0.008, -0.008), (0.010, 0.0)], 6, shade(FORGED, 0.8))
    ring = [(0.033 * math.cos(a), -0.058 + 0.038 * math.sin(a), 0.0) for a in spread(0.0, TAU, 14)]
    tube(iron, ring, 0.0075, 6, FORGED, caps=False)


def rope(batch):
    part = batch.part("LoadRope", "rope")
    twisted(part, [(0.0, y, 0.0) for y in spread(0.0, 1.0, 22)], 0.017, HEMP)
    end = batch.part("LoadRopeEnd", "rope")
    rng = random.Random(5)
    twisted(end, [(0.0, -0.07 - y, 0.0) for y in spread(0.0, 0.26, 7)], 0.017, HEMP)
    for k in range(9):
        # The strands stand apart where the rope has torn.
        a, far = TAU * k / 9 + rng.uniform(-0.2, 0.2), rng.uniform(0.02, 0.055)
        low = -0.33 - rng.uniform(0.05, 0.14)
        tube(end, [(0.006 * math.cos(a), -0.32, 0.006 * math.sin(a)),
                   (0.6 * far * math.cos(a), lerp(-0.33, low, 0.5), 0.6 * far * math.sin(a)),
                   (far * math.cos(a), low, far * math.sin(a))], [0.0045, 0.0035, 0.0012], 4, shade(HEMP, rng.uniform(0.8, 1.1)), caps=False)


def lantern(batch):
    """A closed miner's lantern, as high as a hand. It hangs a little beside the rope."""
    iron, cord = batch.part("LoadLantern", "lamp_metal"), batch.part("LoadLantern", "rope")
    x = 0.075
    for y in (0.012, -0.006):
        tube(cord, [(0.022 * math.cos(a), y, 0.022 * math.sin(a)) for a in spread(0.0, TAU, 8)], 0.006, 4, TARRED, caps=False)
    tube(cord, [(0.018, 0.0, 0.0), (x, 0.014, 0.0), (x, -0.028, 0.0)], 0.0045, 4, TARRED, caps=False)
    frame = Frame((x, 0.0, 0.0))
    lathe(iron, frame, [(0.028, -0.060), (0.034, -0.060), (0.030, -0.052), (0.012, -0.034), (0.0, -0.030)], 10, (0.8, 0.8, 0.8))
    lathe(iron, frame, [(0.0, -0.152), (0.033, -0.152), (0.034, -0.132), (0.027, -0.130)], 10, (0.7, 0.7, 0.7))
    for k in range(4):
        a = TAU * (k + 0.5) / 4
        tube(iron, [(x + 0.031 * math.cos(a), -0.056, 0.031 * math.sin(a)), (x + 0.031 * math.cos(a), -0.136, 0.031 * math.sin(a))], 0.0028, 4, (0.7, 0.7, 0.7), caps=False)
    lathe(batch.part("LoadLight", "lamp_glass"), frame, [(0.022, -0.132), (0.025, -0.110), (0.025, -0.080), (0.020, -0.058)], 10, (1.0, 0.9, 0.7))


def stones_in(part, rng, places, sizes, lowest=None):
    for number, (place, size) in enumerate(zip(places, sizes)):
        measures = (size * rng.uniform(0.9, 1.25), size * rng.uniform(0.7, 0.95), size * rng.uniform(0.85, 1.15))
        if lowest is not None:
            place = (place[0], lowest + measures[1] * 0.46, place[2])
        stone(part, place, measures, tint(rng, rng.choice(STONES)), rng.uniform(0.0, 50.0) + number)


def net_load(batch):
    rng = random.Random(41)
    rock, cord = batch.part("NetLoad", "sluice_works_rubble"), batch.part("NetLoad", "rope")
    middle, wide, high = NET
    places, sizes = [(0.0, middle + 0.02, 0.0)], [0.34]
    for ring, (y, r, count) in enumerate(((-0.60, 0.42, 5), (-0.05, 0.70, 7), (0.62, 0.45, 4))):
        for k in range(count):
            a = TAU * (k + 0.37 * ring) / count + rng.uniform(-0.12, 0.12)
            places.append((r * wide * math.cos(a), middle + y * high, r * wide * math.sin(a)))
            sizes.append(rng.uniform(0.20, 0.27))
    stones_in(rock, rng, places, sizes)

    # The net follows the body and is gathered at the knot. Cords run both ways around it.
    def on_net(turn, t):
        """t runs from the lowest point, 0, to the knot, 1."""
        if t < 0.74:
            a = math.pi * (t / 0.74) * 0.80
            r, y = math.sin(a) ** 0.8 * wide * 1.05, middle - math.cos(a) * high * 1.08
        else:
            k = (t - 0.74) / 0.26
            a = math.pi * 0.80
            r0, y0 = math.sin(a) ** 0.8 * wide * 1.05, middle - math.cos(a) * high * 1.08
            r, y = lerp(r0, 0.012, k ** 0.85), lerp(y0, -0.035, k)
        bulge = 1.0 + 0.05 * math.sin(5 * turn + 9 * t)
        return (r * bulge * math.cos(turn), y, r * bulge * math.sin(turn))

    count = 9
    for k in range(count):
        for way in (-1, 1):
            start = TAU * (k + (0.5 if way < 0 else 0.0)) / count
            tube(cord, [on_net(start + way * 1.55 * min(t / 0.74, 1.0), t) for t in spread(0.03, 1.0, 13)], 0.0085, 4, tint(rng, TARRED, 0.12), caps=False)
    # The knot, with the eye that the rope goes through.
    lathe(cord, HERE, [(0.0, -0.075), (0.026, -0.066), (0.036, -0.040), (0.030, -0.012), (0.020, 0.004)], 8, HEMP)
    tube(cord, [(0.028 * math.cos(a), 0.012 + 0.030 * math.sin(a), 0.004) for a in spread(0.0, TAU, 9)], 0.012, 5, HEMP, caps=False)


def net_heap(batch):
    rng = random.Random(42)
    rock, cord = batch.part("NetHeap", "sluice_works_rubble"), batch.part("NetHeap", "rope")
    places, sizes = [(0.02, 0.0, -0.01)], [0.32]
    for r, count, small, large in ((0.27, 5, 0.22, 0.27), (0.47, 7, 0.15, 0.22)):
        for k in range(count):
            a = TAU * k / count + rng.uniform(-0.25, 0.25) + r
            places.append((r * rng.uniform(0.9, 1.15) * math.cos(a), 0.0, r * rng.uniform(0.9, 1.15) * math.sin(a)))
            sizes.append(rng.uniform(small, large))
    # A stone lies a little in the silt.
    stones_in(rock, rng, places, sizes, lowest=-0.02)

    def lies(r, a):
        """The torn net hangs over the stones and lies flat around them."""
        y = 0.018 + max(0.0, 0.25 * (1.0 - (r / 0.46) ** 2)) + 0.018 * math.sin(7 * a + 11 * r)
        return (r * math.cos(a), min(y, HEAP - 0.02), r * math.sin(a))

    for k in range(10):
        for way in (-1, 1):
            start = TAU * (k + (0.5 if way < 0 else 0.0)) / 10
            far = rng.uniform(0.42, 0.68)
            if rng.random() < 0.2:
                continue
            tube(cord, [lies(lerp(0.04, far, t), start + way * 1.1 * t) for t in spread(0.0, 1.0, 9)], 0.0085, 4, tint(rng, TARRED, 0.12), caps=False)
    slack = [(0.10 + 0.06 * k * math.cos(k * 0.9), 0.02 + 0.24 * max(0.0, 1 - k / 6), 0.05 + 0.055 * k * math.sin(k * 0.9)) for k in spread(0.0, 11.0, 26)]
    twisted(cord, slack, 0.015, HEMP, 2, 4)


def sack_load(batch):
    rng = random.Random(43)
    cloth, cord = batch.part("SackLoad", "sluice_works_sacking"), batch.part("SackLoad", "rope")
    size, y = (0.60, 0.165, 0.29), -0.325
    for row in range(3):
        for side in (-1, 1):
            yaw = (math.pi / 2 if row % 2 else 0.0) + rng.uniform(-0.05, 0.05)
            off = (0.0, 0.145 * side) if row % 2 == 0 else (0.145 * side, 0.0)
            sandbag(cloth, (off[0], y, off[1]), size, yaw, tint(rng, SACKING, 0.10), rng.uniform(0, 40), rings=(6, 9))
        y -= 0.150
    low = y + 0.150 - 0.080
    # Two slings go under the sacks, one across the other, and come together at the knot.
    for across in (False, True):
        for off in (-0.13, 0.13):
            for side in (-1, 1):
                def at(u, v):
                    return (v, u) if across else (u, v)
                points = [(0.0, -0.03, 0.0)]
                for u, py in ((0.29, -0.245), (0.318, -0.33), (0.318, -0.62), (0.29, low - 0.004), (0.0, low - 0.012)):
                    x, z = at(side * u, off)
                    points.append((x, py, z))
                fine = []
                for a, b in zip(points, points[1:]):
                    fine += [mix(a, b, t) for t in (0.0, 0.5)]
                tube(cord, fine + [points[-1]], 0.0105, 5, tint(rng, TARRED, 0.12), caps=False)
    for h in (-0.33, -0.60):
        square = [(0.325, -0.325), (0.325, 0.325), (-0.325, 0.325), (-0.325, -0.325), (0.325, -0.325)]
        tube(cord, [(x, h, z) for x, z in square], 0.0095, 5, TARRED, caps=False)
    lathe(cord, HERE, [(0.0, -0.075), (0.026, -0.066), (0.036, -0.040), (0.030, -0.012), (0.020, 0.004)], 8, HEMP)
    tube(cord, [(0.028 * math.cos(a), 0.012 + 0.030 * math.sin(a), 0.004) for a in spread(0.0, TAU, 9)], 0.012, 5, HEMP, caps=False)


def sack_heap(batch):
    rng = random.Random(44)
    cloth, cord, sand = (batch.part("SackHeap", m) for m in ("sluice_works_sacking", "rope", "sluice_works_mortar"))
    lying = [((-0.20, 0.078, -0.16), 0.35, 0.0), ((0.27, 0.076, 0.10), 1.25, 0.0), ((-0.14, 0.076, 0.27), -0.45, 0.0),
             ((0.16, 0.074, -0.36), 2.75, 0.0), ((0.02, 0.205, 0.02), 0.95, 0.16)]
    for place, yaw, tilt in lying:
        sandbag(cloth, place, (0.58, 0.155, 0.29), yaw, tint(rng, SACKING, 0.10), rng.uniform(0, 40), tilt, rings=(6, 9))
    # One has burst, and its sand has run out.
    lathe(sand, Frame((0.40, 0.0, 0.33)), [(0.22, -0.004), (0.16, 0.026), (0.09, 0.066), (0.03, 0.096), (0.0, 0.102)], 13, SAND, squash=(1.2, 0.85),
          wobble=lambda i, j: 1.0 + 0.09 * math.sin(2.3 * j + i))
    slack = [(-0.32 + 0.055 * k, 0.17 * max(0.0, math.sin(k * 0.42)) + 0.015, 0.30 * math.sin(k * 0.62)) for k in spread(0.0, 13.0, 30)]
    twisted(cord, slack, 0.015, HEMP, 2, 4)
    tube(cord, [(0.45 * math.cos(a) - 0.05, 0.014 + 0.10 * max(0.0, math.sin(2 * a)), 0.36 * math.sin(a)) for a in spread(0.3, 5.0, 22)], 0.010, 5, TARRED, caps=False)


def build():
    batch = Batch()
    for part in (hook, rope, lantern, net_load, net_heap, sack_load, sack_heap):
        part(batch)
    batch.build()
    for name, count in sorted(batch.triangles().items()):
        print(f"[poltva] {name}: {count}")
    common.export("hanging_loads.glb")


common.run(build)
