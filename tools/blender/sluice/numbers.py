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
CONTROL = zone_blocks.read("../gate_control")
GATE = constants("gate_control.gd")
GANGWAY = constants("gangway.gd")

_BALANCE = (common.ROOT / "data" / "balance.tres").read_text()
# Heights of the water, in the order of WaterSystem.State.
LEVELS = {state: float(re.search(rf"^water_level_{state.lower()}_m = (-?[\d.]+)$", _BALANCE, re.M)[1])
          for state in ("Drought", "Working", "Surge")}

GATES = ("Drought", "Working", "Surge")
# The leaves could be raised by this much before they jammed. Racks and guides are as long as that needs.
LIFT_M = 1.7
# The foot of the stand of the hand wheel. Its user looks from +x to -x.
STAND = tuple(float(n) for n in ZONE.nodes["Props/Controls/ControlGates"][1])


def works(name):
    """A block of the machinery."""
    return ZONE.blocks[f"Props/{name}"]
