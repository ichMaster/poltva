"""The hut of Ostap at the dam, for level/keeper_hut.tscn, in the pieces in which the water takes it away, and
the boards that float afterwards, for level/keeper_hut_remains.tscn.

  keeper_hut.glb          from the origin of the hut, the middle of its floor; each piece turns around its middle
  keeper_hut_remains.glb  seven boards around the origin, which lies on the water

The parts are in tools/blender/sluice_hall/hut.py, what is in the room in closet.py."""

import pathlib
import random
import sys

import bpy

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402
from props.geo import Batch  # noqa: E402
from sluice_hall import closet, hut  # noqa: E402
from sluice_hall.place import marker, use_weather  # noqa: E402


def middle(batch, name):
    points = [p for part in batch._objects[name].values() for p in part.vertices]
    return tuple((min(p[k] for p in points) + max(p[k] for p in points)) / 2 for k in range(3))


def report(file, batch):
    triangles = batch.triangles()
    print(f"[poltva] {file}: {sum(triangles.values())} triangles in {len(triangles)} objects: "
          + ", ".join(f"{name} {count}" for name, count in sorted(triangles.items())))


def build():
    use_weather()
    common.reset()
    batch = Batch()
    # The things in the room keep the random numbers that they had when zone_6.py built them.
    closet.build(batch, lambda number: random.Random(630 + number))
    hut.build(batch, lambda number: random.Random(660 + number))
    for name in hut.PIECES:
        batch.set_origin(name, middle(batch, name))
    batch.build()
    origin = common.to_blender(*marker("Props/KeeperHut"))
    for obj in bpy.context.scene.objects:
        obj.location = tuple(a - b for a, b in zip(obj.location, origin))
    report("keeper_hut", batch)
    common.export("keeper_hut.glb")

    common.reset()
    batch = Batch()
    hut.build_remains(batch, random.Random(680))
    batch.build()
    for obj in bpy.context.scene.objects:
        obj.location.z = 0.0
    report("keeper_hut_remains", batch)
    common.export("keeper_hut_remains.glb")


common.run(build)
