"""The old waterworks in the bank beside the sluice hall: eleven dark, tight rooms of 1889 through which one
looks for Ostap, the last keeper. The hall itself is zone_6.py. The tower with the balcony of the sluice at the end
of these rooms is zone_6_tower.py: it is built here together with them, because their walls are one skin.

All sizes come from the solid blocks of the scene, and what is seen lies on their faces. What stands out
more than 6 cm is carried by a block of its own or hangs above people's heads. The parts are in tunnels/."""

import pathlib
import random
import sys

import bpy

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402
import zone_blocks  # noqa: E402
from tunnels import cable, lower, place, settling, shell, tower, upper  # noqa: E402
from tunnels.things import SharpEdges  # noqa: E402


def make(name, of_tower):
    """Builds all rooms and exports those of the tower or the others."""
    place.use_weather()
    place.STREAKS.clear()
    model = place.Model()
    # Each part has random numbers of its own, so that a change in one does not move the others.
    def rng_of(number):
        return random.Random(6100 + number)
    lower.streaks()
    settling.streaks()
    upper.streaks()
    tower.streaks()
    with SharpEdges():
        shell.build(model, rng_of, settling.mouth_boxes() + tower.openings(), tower.plugs())
        lower.build(model, rng_of)
        settling.build(model, rng_of)
        upper.build(model, rng_of)
        tower.build(model, rng_of)
        cable.build(model, rng_of)
    model.batch.build()
    model.vaults.lay()
    for obj in list(bpy.context.scene.objects):
        if obj.name.startswith(place.OF_TOWER) != of_tower:
            bpy.data.objects.remove(obj)
    triangles = {part: count for part, count in model.batch.triangles().items() if part.startswith(place.OF_TOWER) == of_tower}
    print(f"[poltva] {name}: {sum(triangles.values())} triangles in {len(triangles)} objects")
    for part, count in sorted(triangles.items()):
        print(f"[poltva]   {part} {count}")
    common.split_for_lamps(place.ZONE.lamps(zone_blocks.read("zone_5_passage"), zone_blocks.read("zone_7_walkway")))
    common.export(name + ".glb")


def build():
    make("zone_6_tunnels", False)


common.run(build)
