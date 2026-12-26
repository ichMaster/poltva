"""The old waterworks in the bank beside the sluice hall: eleven dark, tight rooms of 1889 through which one
looks for Ostap, the last keeper. The hall itself is zone_6.py.

All sizes come from the solid blocks of the scene, and what is seen lies on their faces. What stands out
more than 6 cm is carried by a block of its own or hangs above people's heads. The parts are in tunnels/."""

import pathlib
import random
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402
import zone_blocks  # noqa: E402
from tunnels import cable, lower, place, settling, shell, upper  # noqa: E402
from tunnels.things import SharpEdges  # noqa: E402


def build():
    place.STREAKS.clear()
    model = place.Model()
    # Each part has random numbers of its own, so that a change in one does not move the others.
    def rng_of(number):
        return random.Random(6100 + number)
    lower.streaks()
    settling.streaks()
    upper.streaks()
    with SharpEdges():
        shell.build(model, rng_of, settling.mouth_boxes())
        lower.build(model, rng_of)
        settling.build(model, rng_of)
        upper.build(model, rng_of)
        cable.build(model, rng_of)
    model.batch.build()
    model.vaults.lay()
    triangles = model.batch.triangles()
    print(f"[poltva] zone_6_tunnels: {sum(triangles.values())} triangles in {len(triangles)} objects")
    for name, count in sorted(triangles.items()):
        print(f"[poltva]   {name} {count}")
    common.split_for_lamps(place.ZONE.lamps(zone_blocks.read("zone_5_passage"), zone_blocks.read("zone_7_walkway")))
    common.export("zone_6_tunnels.glb")


common.run(build)
