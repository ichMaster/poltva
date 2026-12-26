"""The railing along the edge of the platform: pipes and flat bars that have rusted through and been
mended, but still stand between the solid posts."""

import math

from props.geo import add, beam, lashing, lerp, shade, tint, tube

from . import numbers
from .shapes import CAST, RUSTY, X, Y, Z, rivet, rough, turned

SPACING = 1.15


def build(batch, rng):
    floor = numbers.ZONE.blocks["Floor/Platform"].high[1]
    pier = numbers.works("Gates/PierPlatform")
    posts = [numbers.works(n).center[2] for n in ("RailPostPool", "RailPostGapNear", "RailPostGapFar")]
    for number, (top, middle) in enumerate((("RailTopNear", "RailMiddleNear"), ("RailTop", "RailMiddle"), ("RailTopPool", "RailMiddlePool"))):
        top, middle = numbers.works(top), numbers.works(middle)
        z0, z1 = top.low[2], top.high[2]
        # Not inside the pier.
        spans = [(z0, pier.low[2]), (pier.high[2], z1)] if z0 < pier.low[2] < z1 else [(z0, z1)]
        for a, b in spans:
            _span(batch, rng, floor, top, middle, a, b, posts)


def _span(batch, rng, floor, top, middle, a, b, solid):
    part, cast = batch.part("Rails", "rust"), batch.part("Rails", "iron")
    x = top.center[0]
    places = [z for z in solid if a - 0.01 <= z <= b + 0.01]
    ends = sorted(places + [z for z in (a + 0.06, b - 0.06) if all(abs(z - p) > 0.3 for p in places)])
    posts = []
    for low, high in zip(ends, ends[1:]):
        n = max(1, round((high - low) / SPACING))
        posts += [lerp(low, high, i / n) for i in range(n)]
    posts.append(ends[-1])

    def wobble(z, seed, size=0.016):
        return size * rough((seed, 0, z), 0.9), size * rough((seed + 5, 3, z), 0.8)

    # The pipe on top, a little out of line everywhere.
    n = max(4, round((b - a) / 0.35))
    line = []
    for i in range(n + 1):
        z = lerp(a, b, i / n)
        dx, dy = wobble(z, 1)
        line.append((x + dx, top.center[1] + 0.008 + dy, z))
    tube(part, line, 0.029, 8, [tint(rng, RUSTY, 0.16) for _ in range((n + 1) * 8)])
    # The flat bar in the middle, bent where somebody has leaned on it.
    steps = max(4, round((b - a) / 0.3))
    bar = [(x + 1.3 * dx, middle.center[1] + 1.3 * dy, z) for z in (lerp(a, b, i / steps) for i in range(steps + 1)) for dx, dy in (wobble(z, 7),)]
    for p, q in zip(bar, bar[1:]):
        beam(part, p, q, 0.012, 0.055, shade(RUSTY, 0.9 + 0.35 * rough(p, 2.4, 3)), 0.0, Y, ends=q is bar[-1] or p is bar[0])
    for z in posts:
        dx, dy = wobble(z, 1)
        lean = rng.uniform(-0.012, 0.012)
        head = (x + dx, top.center[1] - 0.01 + dy, z)
        foot = (x + lean, floor - 0.02, z + rng.uniform(-0.02, 0.02))
        tube(part, [foot, tuple((p + q) / 2 + rng.uniform(-0.004, 0.004) for p, q in zip(foot, head)), head], 0.023, 6, tint(rng, RUSTY, 0.14), False)
        # The sleeve at the top, the flange on the floor and its bolts, of which some are gone.
        turned(cast, add(head, (0, 0, -0.045)), Z, [(0.037, 0.0), (0.037, 0.09)], 7, tint(rng, CAST, 0.12))
        turned(cast, (foot[0], floor, foot[2]), Y, [(0.058, 0.0), (0.056, 0.012), (0.034, 0.016), (0.031, 0.05), (0.023, 0.052)], 7, tint(rng, CAST, 0.12))
        for k in range(3):
            if rng.random() < 0.75:
                t = 0.5 + k * math.tau / 3
                rivet(cast, (foot[0] + 0.045 * math.cos(t), floor + 0.011, foot[2] + 0.045 * math.sin(t)), Y, 0.010, tint(rng, CAST, 0.1), 0.009)
        rivet(cast, (x + 0.02 + lean * 0.5, middle.center[1], z), X, 0.014, tint(rng, CAST, 0.1), 0.011)
    # A joint that holds only by turns of wire.
    if b - a > 3:
        z = lerp(a, b, 0.58)
        dx, dy = wobble(z, 1)
        for k in range(3):
            lashing(cast, (x + dx, top.center[1] + 0.008 + dy, z - 0.05 + k * 0.03),
                    (x + dx, top.center[1] + 0.008 + dy, z - 0.02 + k * 0.03), 0.036, tint(rng, (0.9, 0.85, 0.8), 0.1), 0.024)
