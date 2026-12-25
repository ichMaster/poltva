"""The covered basket in which Teofila carries the food: wicker with a handle, and a cloth over a
loaf whose end looks out. The origin is on the floor under its middle, and it is longest along x."""

import math
import pathlib
import random
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402
from props.geo import Batch, Frame, lathe, mix, shade, smoothstep, tube  # noqa: E402

NAME = "Basket"
TAU = 2 * math.pi
SIDES = 20
# Half of the length and of the width at the rim, and the height of the rim.
RIM = (0.235, 0.165)
HEIGHT = 0.25
# The share of the rim at which the wall stands, for each row of the weave from below.
WALL = [0.74, 0.83, 0.9, 0.95, 0.99, 1.0, 1.0]
HANDLE_TOP = 0.5
LOAF = (0.18, 0.105, 0.095)
LOAF_Y = HEIGHT + 0.005
# The cloth is folded back here, so that the crust can be seen.
OPEN_AT = 0.0
OPEN_WIDTH = 1.0

WICKER = (0.78, 0.62, 0.40)
CRUST = (0.62, 0.36, 0.16)
LINEN = (0.95, 0.93, 0.87)
STRIPE = (0.62, 0.24, 0.20)


def ellipse(share, y, angle):
    return (RIM[0] * share * math.cos(angle), y, RIM[1] * share * math.sin(angle))


def wicker(batch):
    """Rods that go in turns before and behind the stakes: every second field stands out."""
    part, frame = batch.part(NAME, "rope"), Frame((0.0, 0.0, 0.0))
    squash = (1.0, RIM[1] / RIM[0])
    rows = [(RIM[0] * share, HEIGHT * i / (len(WALL) - 1)) for i, share in enumerate(WALL)]
    lathe(part, frame, [(0.0, 0.0), *rows], SIDES,
          lambda i, j: shade(WICKER, 1.12 if (i + j) % 2 else 0.68), squash=squash,
          wobble=lambda i, j: 1.0 if i < 2 else 1.03 if (i + j) % 2 else 0.98)
    ring = [ellipse(1.02, HEIGHT, TAU * j / SIDES) for j in range(SIDES + 1)]
    tube(part, ring, 0.013, 5, [shade(WICKER, 1.1 if j % 2 else 0.8) for j in range(SIDES + 1) for _ in range(5)], caps=False)
    # The handle goes over the middle, across the length.
    arch = []
    for step in range(11):
        angle = math.pi * step / 10
        arch.append((0.0, HEIGHT - 0.03 + (HANDLE_TOP - HEIGHT + 0.03) * math.sin(angle) ** 0.8, -RIM[1] * 1.03 * math.cos(angle)))
    tube(part, arch, 0.012, 5, [shade(WICKER, 1.05 if step % 2 else 0.8) for step in range(11) for _ in range(5)])


def loaf(batch):
    part = batch.part(NAME, "skin")
    rings = [(math.sin(math.pi * i / 6), -math.cos(math.pi * i / 6)) for i in range(7)]
    frame = Frame((0.05, LOAF_Y, 0.0))
    lathe(part, frame, [(r * LOAF[0], y * LOAF[2]) for r, y in rings], 12,
          lambda i, j: shade(CRUST, 0.75 + 0.1 * i), squash=(1.0, LOAF[1] / LOAF[0]))


def cloth(batch, rng):
    """One layer from the top of the loaf over the rim, with folds in the part that hangs."""
    part = batch.part(NAME, "laundry")
    phases = [rng.uniform(0, TAU) for _ in range(3)]
    sides, shares = 24, (0.0, 0.3, 0.55, 0.8, 1.0, 1.09, 1.1)
    vertices, colours, faces = [], [], []
    for i, share in enumerate(shares):
        for j in range(sides):
            angle = TAU * j / sides
            from_open = abs((angle - OPEN_AT + math.pi) % TAU - math.pi)
            open_here = 1 - smoothstep(OPEN_WIDTH * 0.45, OPEN_WIDTH, from_open)
            fold = 0.6 * math.sin(5 * angle + phases[0]) + 0.4 * math.sin(9 * angle + phases[1])
            reach = share * (1 - 0.68 * open_here)
            # Over the loaf it lies higher, at the rim on the wicker, and outside it hangs.
            y = HEIGHT + 0.016 + (LOAF[2] - 0.004) * max(0.0, 1 - (reach / 0.86) ** 2) ** 0.5
            hang = max(0, i - 4) * (1 - open_here)
            y -= hang * (0.03 + 0.012 * fold)
            out = reach + 0.02 * hang * (1 + fold)
            # The edge that is folded back is thicker than one layer.
            y += 0.012 * open_here * (i == len(shares) - 1)
            vertices.append(ellipse(out, y, angle))
            base = STRIPE if i == 5 and not open_here > 0.5 else LINEN
            colours.append(shade(mix(base, shade(base, 0.55), 0.35 * (0.5 - 0.5 * fold) * min(1, i / 3)), 0.95))
    for i in range(len(shares) - 1):
        for j in range(sides):
            k = (j + 1) % sides
            if i == 0:
                faces.append((j, sides + j, sides + k))
            else:
                faces.append((i * sides + j, (i + 1) * sides + j, (i + 1) * sides + k, i * sides + k))
    faces = [tuple(reversed(f)) for f in faces]
    part.add(vertices, faces, colours, smooth=True)


def build():
    batch = Batch()
    wicker(batch)
    loaf(batch)
    cloth(batch, random.Random(4))
    batch.build()
    print(f"[poltva] {NAME}: {batch.triangles()[NAME]} triangles")
    common.export("basket.glb")


common.run(build)
