"""The things that she holds: the harpoon gun with its moving parts, a harpoon and a spare one, the wrench and the lamp.
Each object lies at its own origin, and its place in the hands is in the scenes of the player."""

import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402
from player import gun, lamp, wrench  # noqa: E402


def build():
    body = gun.build_gun()
    things = [(body, ()), (gun.build_pump(), (body,)), (gun.build_trigger(), ()), (gun.build_valve(), ()), (gun.build_needle(), ()),
              (gun.build_harpoon(), ()), (gun.build_spare(), ()), (wrench.build_wrench(), ()), (lamp.build_lamp(), ()), (lamp.build_crank(), ())]
    for thing, around in things:
        thing.build(around)
        print(f"[poltva] {thing.name}: {thing.triangles()} triangles")
    common.export("player_things.glb")


common.run(build)
