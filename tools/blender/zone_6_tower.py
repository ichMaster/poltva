"""The tower at the end of the old waterworks, with the balcony of the sluice, the iron walkway at its bolt, and the
opening from the tank room to the long tunnel. The rooms before it are zone_6_tunnels.py, the sluice itself is
old_sluice.py, and the tunnel way_back.py. What is seen here is made in tunnels/tower.py."""

import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402
import zone_6_tunnels  # noqa: E402


def build():
    zone_6_tunnels.make("zone_6_tower", True)


common.run(build)
