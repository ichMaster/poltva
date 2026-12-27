"""The door between the room of the sluice keeper and the gangway, for level/keeper_door.tscn: a leaf of old
planks that is lifted in two guides by a counterweight, as the gates of the sluice are.

Each part is a file of its own, in the coordinates of the node that holds or moves it:
  keeper_door_frame.glb   the guides, the beam above the roof and its two pulleys; the origin of the door
  keeper_door_leaf.glb    the leaf, from its middle
  keeper_door_bolt.glb    the bolt on the inner side
  keeper_door_weight.glb  the counterweight, from its middle
  keeper_door_rope.glb    one metre of rope that hangs down from its origin; the script gives it its length"""

import math
import pathlib
import random
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402
import zone_blocks  # noqa: E402
from props import furniture as fu  # noqa: E402
from props.geo import Batch, Frame, beam, box, lathe, shade, tint, tube  # noqa: E402

SCENE = zone_blocks.read("../keeper_door")
WIDE, HIGH, THICK = (float(SCENE.blocks["Leaf"].size[k]) for k in (2, 1, 0))
WEIGHT = tuple(float(n) for n in SCENE.nodes["Weight"][1])
PULLEY = tuple(float(n) for n in SCENE.nodes["Pulleys"][1])
IRON, HERE = (0.58, 0.5, 0.45), Frame((0.0, 0.0, 0.0))


def build_frame(batch, rng):
    """The guides stand between the posts of the hut and reach out over its roof."""
    rust, wood = batch.part("Frame", "rust"), batch.part("Frame", "wood_dark")
    foot, roof, top = -0.06, 2.06, PULLEY[1] + 0.02
    for side in (-1, 1):
        z = side * (WIDE / 2 + 0.035)
        box(rust, HERE, (0, (foot + top) / 2, z), (THICK + 0.042, top - foot, 0.014), IRON)
        for x in (-1, 1):
            box(rust, HERE, (x * (THICK / 2 + 0.014), (foot + top) / 2, z - side * 0.028), (0.014, top - foot, 0.056), shade(IRON, 0.9))
        # Straps to the post beside it, and an arm from there above the roof.
        for y in (0.35, 1.0, 1.65):
            box(rust, HERE, (THICK / 2 + 0.024, y, z + side * 0.05), (0.006, 0.05, 0.2), IRON)
        beam(rust, (0.0, roof - 0.1, z + side * 0.13), (0.0, roof + 0.7, z + side * 0.015), 0.035, 0.012, IRON, ends=False)
    # The beam reaches out over the wall, where the weight hangs.
    beam(wood, (0.0, top + 0.07, WIDE / 2 + 0.2), (0.0, top + 0.07, -WIDE / 2 - 0.35), 0.1, 0.12, (0.62, 0.54, 0.46), 0.012)
    beam(wood, (-0.12, top + 0.175, WEIGHT[2]), (WEIGHT[0] + 0.14, top + 0.175, WEIGHT[2]), 0.09, 0.09, (0.6, 0.52, 0.44), 0.012)
    for x, z in ((0.0, 0.0), (WEIGHT[0], WEIGHT[2])):
        # A wheel in a fork, across the beam.
        tube(rust, [(x - 0.028, PULLEY[1], z), (x + 0.028, PULLEY[1], z)], 0.075, 16, shade(IRON, 1.15), smooth=False)
        for side in (-1, 1):
            box(rust, HERE, (x + side * 0.04, PULLEY[1] + 0.04, z), (0.01, 0.16, 0.05), IRON)
        tube(rust, [(x - 0.055, PULLEY[1], z), (x + 0.055, PULLEY[1], z)], 0.012, 6, shade(IRON, 0.8))
    beam(batch.part("Frame", "rope"), (0.0, PULLEY[1] + 0.078, 0.0), (WEIGHT[0], PULLEY[1] + 0.078, WEIGHT[2]), 0.02, 0.02, (0.6, 0.52, 0.4), ends=False)


def build_leaf(batch, rng):
    """Planks from an old gate, each of another age. The outer side is grey from the damp."""
    cuts = [-WIDE / 2, -0.29, -0.11, 0.1, 0.27, WIDE / 2]
    for i, (z0, z1) in enumerate(zip(cuts, cuts[1:])):
        tone = shade(fu.wood(rng), (0.72, 0.9, 0.62, 0.84, 0.76)[i])
        lift = rng.uniform(0.0, 0.025)
        box(batch.part("Leaf", "wood_dark" if i % 2 else "wood"), HERE, (0, lift / 2, (z0 + z1) / 2), (THICK - 0.03, HIGH - lift, z1 - z0 - 0.007), tone, 0.006)
    iron = batch.part("Leaf", "rust")
    for y in (-0.66, 0.02, 0.7):
        for side in (-1, 1):
            box(iron, HERE, (side * (THICK / 2 - 0.009), y, 0), (0.012, 0.07, WIDE - 0.03), tint(rng, IRON, 0.1), 0.002)
            for z in (-0.4, -0.2, 0.0, 0.18, 0.38):
                lathe_head(iron, (side * (THICK / 2 - 0.002), y, z), side)
    # A tin sheet over a hole, and the bar by which it is lifted.
    box(batch.part("Leaf", "lamp_metal"), HERE, (THICK / 2 - 0.012, -0.32, 0.17), (0.006, 0.26, 0.2), (0.62, 0.6, 0.56), roll=0.0)
    box(iron, HERE, (0, HIGH / 2 - 0.03, 0), (THICK - 0.012, 0.06, 0.36), IRON, 0.004)
    tube(iron, [(0.0, HIGH / 2 + 0.035 * math.sin(t), 0.035 * math.cos(t)) for t in (0.0, 0.8, 1.6, 2.4, math.pi)], 0.008, 5, IRON, False)
    # The two staples through which the bolt goes, on the side of the room.
    bolt = SCENE.nodes["Leaf/Bolt"][1] - SCENE.nodes["Leaf"][1]
    for z in (-0.33, -0.08):
        for y in (-0.03, 0.03):
            box(iron, HERE, (-THICK / 2 - 0.02, float(bolt[1]) + y, z), (0.045, 0.012, 0.03), shade(IRON, 0.9))
        box(iron, HERE, (-THICK / 2 - 0.044, float(bolt[1]), z), (0.008, 0.072, 0.03), shade(IRON, 0.9))


def lathe_head(part, at, side):
    x, y, z = at
    tube(part, [(x, y, z), (x + side * 0.006, y, z)], 0.011, 6, shade(IRON, 1.2), smooth=False)


def build_bolt(batch, rng):
    """It reaches into the wall. Its bright side is worn by his hand."""
    at = float(SCENE.nodes["Leaf/Bolt"][1][2])
    part = batch.part("Bolt", "iron")
    beam(part, (0.012, 0.0, -WIDE / 2 - 0.06 - at), (0.012, 0.0, 0.02 - at), 0.026, 0.034, (0.8, 0.76, 0.7), 0.004)
    tube(part, [(0.012, 0.0, -0.05 - at), (-0.035, 0.0, -0.05 - at)], 0.012, 7, (0.95, 0.9, 0.82))
    tube(part, [(-0.035, 0.0, -0.05 - at), (-0.05, 0.0, -0.05 - at)], 0.02, 8, (1.0, 0.95, 0.86))


def build_weight(batch, rng):
    """A stone from the wall in a cross of flat iron."""
    box(batch.part("Weight", "zone_6_slab"), HERE, (0, 0, 0), (0.2, 0.34, 0.24), (0.86, 0.85, 0.8), 0.02)
    iron = batch.part("Weight", "rust")
    for x, z in ((0.206, 0.045), (0.045, 0.246)):
        box(iron, HERE, (0, 0, 0), (x, 0.35, z), IRON)
    tube(iron, [(0.0, 0.175 + 0.045 * math.sin(t), 0.045 * math.cos(t)) for t in (0.0, 0.8, 1.6, 2.4, math.pi)], 0.009, 5, IRON, False)


def build_rope(batch, rng):
    tube(batch.part("Rope", "rope"), [(0, 0, 0), (0, -1, 0)], 0.0125, 6, (0.6, 0.52, 0.4), False)


def build():
    for number, (name, make) in enumerate((("frame", build_frame), ("leaf", build_leaf), ("bolt", build_bolt), ("weight", build_weight), ("rope", build_rope))):
        common.reset()
        batch = Batch()
        make(batch, random.Random(760 + number))
        batch.build()
        print(f"[poltva] keeper_door_{name}: {sum(batch.triangles().values())} triangles")
        common.export(f"keeper_door_{name}.glb")


common.run(build)
