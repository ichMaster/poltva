"""The numbers of the sluice that the scenes and scripts of the level hold, so that the models repeat none."""

import re

import common
import zone_blocks

LEVEL = common.ROOT / "level"


def constants(script):
    """The plain numbers among the constants and the exported variables of a script."""
    text = (LEVEL / script).read_text()
    found = re.findall(r"^(?:const|@export var) (\w+): (?:float|int) = (-?[\d.]+)$", text, re.M)
    return {name: float(value) for name, value in found}


ZONE = zone_blocks.read("zone_6_sluice")
DAM = zone_blocks.read("../dam")
PULL = zone_blocks.read("../bell_pull")
GATE = constants("gate_control.gd")
GANGWAY = constants("gangway.gd")

_BALANCE = (common.ROOT / "data" / "balance.tres").read_text()
# Heights of the water, in the order of WaterSystem.State.
LEVELS = {state: float(re.search(rf"^water_level_{state.lower()}_m = (-?[\d.]+)$", _BALANCE, re.M)[1])
          for state in ("Drought", "Working", "Surge")}

GATES = ("Drought", "Working", "Surge")


def works(name):
    """A block of the machinery."""
    return ZONE.blocks[f"Props/{name}"]
