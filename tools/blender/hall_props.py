"""Homes behind curtains, laundry, market, fish cages, the water wheel and the wall of marks.
The parts are in tools/blender/props/. Everything stands inside the hall in Godot axes."""

import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402
from props import canal, homes, laundry, market, marks  # noqa: E402
from props.geo import Batch  # noqa: E402


def build():
    batch = Batch()
    for part in (homes, laundry, market, canal, marks):
        part.build(batch)
    batch.build()
    triangles = batch.triangles()
    for name in sorted(triangles):
        print(f"[poltva] {name}: {triangles[name]}")
    print(f"[poltva] props: {sum(triangles.values())} triangles in {len(triangles)} objects")
    common.split_for_lamps()
    # What stands on the lowest tier rises with it in a surge. The laundry of that tier hangs from
    # the deck above and stays.
    common.gather_under("LowestTier", lambda name: name.startswith(("Homes_1_", "Curtains_1_")))
    common.export("hall_props.glb")


common.run(build)
