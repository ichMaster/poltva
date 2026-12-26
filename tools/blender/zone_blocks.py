"""Reads the solid blocks and the lights of a zone from its scene, so that the script of its model
repeats no numbers. All values are in Godot axes: x across, y up, z along the canal.

    import zone_blocks
    zone = zone_blocks.read("zone_4_bell_room")
    zone.blocks["Walls/WallLeft"].center, .size, .form, .kind, .basis
    common.split_for_lamps(zone.lamps())
"""

import dataclasses
import re

import numpy as np

import common

ZONES = common.ROOT / "level" / "zones"
KINDS = ("STONE", "BRICK", "FRESH_BRICK", "WOOD", "METAL", "SOFT", "HIDDEN")


@dataclasses.dataclass
class Block:
    path: str
    center: np.ndarray
    size: np.ndarray
    # Rows of the 3 x 3 matrix, as in Transform3D(...). For most blocks the unit matrix.
    basis: np.ndarray
    kind: str
    # What it is made of if the block itself is hidden: the kind that steps on it sound like.
    heard_as: str
    # "BOX", or "RAMP": the top rises along -z of the block from its bottom to its full height.
    form: str

    @property
    def low(self):
        return self.center - np.abs(self.basis) @ (self.size / 2)

    @property
    def high(self):
        return self.center + np.abs(self.basis) @ (self.size / 2)


@dataclasses.dataclass
class Light:
    path: str
    place: np.ndarray
    range_m: float
    energy: float


@dataclasses.dataclass
class Zone:
    blocks: dict
    lights: dict
    # The places of all other nodes, such as doors, rungs and markers: path to (basis, place).
    nodes: dict

    def lamps(self, *others):
        """Rows for common.split_for_lamps(): this zone, other zones, and the lamps of the hall."""
        rows = [(*light.place, light.range_m, light.energy)
                for zone in (self, *others) for light in zone.lights.values()]
        return np.vstack([common.station_lamps(), np.array(rows)]) if rows else common.station_lamps()


def _numbers(text):
    return np.array([float(n) for n in text.split(",")])


def read(name):
    """The zone whose scene is level/zones/<name>.tscn. Parents that are moved count."""
    text = (ZONES / f"{name}.tscn").read_text()
    zone = Zone({}, {}, {})
    places = {"": (np.eye(3), np.zeros(3))}
    for part in re.split(r"\n(?=\[node )", text)[1:]:
        head = re.match(r'\[node name="([^"]+)"(?: type="(\w+)")?(?: parent="([^"]*)")?', part)
        title, type_, parent = head[1], head[2], head[3]
        if parent is None:
            continue
        path = title if parent == "." else f"{parent}/{title}"
        found = re.search(r"\ntransform = Transform3D\(([^)]*)\)", part)
        values = _numbers(found[1]) if found else np.array([1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0.0])
        parent_basis, parent_place = places.get("" if parent == "." else parent, places[""])
        basis = parent_basis @ values[:9].reshape(3, 3)
        place = parent_basis @ values[9:] + parent_place
        places[path] = zone.nodes[path] = (basis, place)

        def field(key, default):
            match = re.search(rf"\n{key} = (.+)", part)
            return match[1] if match else default

        if type_ == "StaticBody3D":
            size = re.search(r"\nsize = Vector3\(([^)]*)\)", part)
            zone.blocks[path] = Block(
                path, place, _numbers(size[1]) if size else np.ones(3), basis,
                KINDS[int(field("kind", 0))], KINDS[int(field("heard_as", 6))],
                "RAMP" if field("form", "0") == "1" else "BOX")
        elif type_ == "OmniLight3D":
            zone.lights[path] = Light(
                path, place, float(field("omni_range", 5.0)), float(field("light_energy", 1.0)))
    return zone
