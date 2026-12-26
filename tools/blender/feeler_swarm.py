"""One of the many feelers of the swarm: the same animal as in feeler.py with few triangles, because
about thirty of them are drawn at once. shaders/feeler_swarm.gdshader bends it.

The body lies along z with the snout at 0, y is up. Its UV is the place in the picture of the skin
that feeler.py writes. Colour: red nothing, green how thin it is. A whisker stands straight: x and y
are its cross-section and z runs from 0 at the root to 1 at the tip. Its UV2 is (number from 1, z of
the root) and its UV the x and y of the root. The mesh Rings is the one of feeler.py."""

import math
import pathlib
import sys

import numpy as np

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402
import feeler  # noqa: E402

TAU = math.tau
STATIONS = [0.0, 0.03, 0.1, 0.2, 0.32, 0.46, 0.66, 0.9, 1.14, 1.38, 1.62, 1.82, 1.96]
SIDES = 10
WHISKER_SIDES = 3
WHISKER_STEPS = 8
WHISKER_RADIUS = (0.012, 0.005)


def trunk(part):
    rows = []
    for z in STATIONS:
        row = []
        for j in range(SIDES + 1):
            # From the belly round to the belly, where the picture of the skin has its edge.
            angle = -math.pi / 2 + TAU * j / SIDES
            u, v = feeler.skin_uv(angle, z)
            u = 0.0 if j == 0 else 1.0 if j == SIDES else u
            thin = 0.1 + 0.55 * feeler.smooth(1.3, 1.9, z)
            row.append(part.add(feeler.skin_point(angle, z), feeler.skin_normal(angle, z), (0.0, thin, 0.0, 0.0),
                                (u, v), (0.0, 1.0)))
        rows.append(row)
    part.sheet(rows)


def whiskers(part):
    """Six of the eight, from the outermost on the left to the outermost on the right."""
    places = [(math.pi - a, z) for a, z in reversed(feeler.ROOTS[1:])] + feeler.ROOTS[1:]
    for number, (angle, z) in enumerate(places, 1):
        x, y, z = feeler.skin_point(angle, z, -0.022)
        rows = []
        for i in range(WHISKER_STEPS + 1):
            t = i / WHISKER_STEPS
            r = WHISKER_RADIUS[0] + (WHISKER_RADIUS[1] - WHISKER_RADIUS[0]) * t
            row = []
            for j in range(WHISKER_SIDES + 1):
                a = TAU * j / WHISKER_SIDES
                n = np.array((math.cos(a), math.sin(a), 0.0))
                row.append(part.add((r * n[0], r * n[1], t), n, (0.0, 0.45 + 0.55 * t, 0.0, 0.0), (x, y), (number, z)))
            rows.append(row)
        part.sheet([list(reversed(row)) for row in rows])


def build():
    animal = feeler.Part()
    trunk(animal)
    whiskers(animal)
    animal.build("Animal")
    feeler.rings()
    common.export("feeler_swarm.glb")


common.run(build)
