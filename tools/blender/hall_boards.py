"""Old boards over bad places of the end walls of the hall, and the things that hang before them. The
parts are in tools/blender/props/boarding.py. The boards that move with the door to the upper
walkway are in zone_7.py."""

import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402
from props import boarding  # noqa: E402
from props.geo import Batch  # noqa: E402


def build():
    batch = Batch()
    boarding.build(batch)
    batch.build()
    triangles = batch.triangles()
    print(f"[poltva] boards: {sum(triangles.values())} triangles in {len(triangles)} objects")
    common.split_for_lamps()
    common.export("hall_boards.glb")


common.run(build)
