"""The machinery of the sluice hall: gates, gears, the red hand wheel, railing, the dam, the gangway and the
cable of the bell. The parts are in tools/blender/sluice/. What stands still goes into
sluice_works.glb in the coordinates of the level. What a script of the level moves, hides or breaks
goes into a file of its own, and the script puts the parts in their places."""

import pathlib
import random
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402
import zone_blocks  # noqa: E402
from props.geo import Batch  # noqa: E402
from sluice import controls, dam, gangway, gates, pull, rails  # noqa: E402

# Every file with the parts that go into it and a seed of its own, so that a change of one part does
# not change the others.
FILES = {
    "sluice_works.glb": ((gates, 601), (rails, 602), (pull.Fixed, 603)),
    "sluice_works_gates.glb": ((controls, 611),),
    "sluice_works_dam.glb": ((dam, 621),),
    "sluice_works_gangway.glb": ((gangway, 631),),
    "sluice_works_pull.glb": ((pull, 641),),
}


def build():
    for file, parts in FILES.items():
        common.reset()
        batch = Batch()
        for part, seed in parts:
            part.build(batch, random.Random(seed))
        batch.build()
        triangles = batch.triangles()
        print(f"[poltva] {file}: {sum(triangles.values())} triangles in {len(triangles)} objects")
        if file == "sluice_works.glb":
            neighbours = [zone_blocks.read(name) for name in ("zone_5_passage", "zone_7_walkway")]
            common.split_for_lamps(zone_blocks.read("zone_6_sluice").lamps(*neighbours))
        common.export(file)


common.run(build)
