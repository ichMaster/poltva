"""What stands in the canal: fish cages on posts, the ferry with its two berths and the water wheel."""

import math
import random

import common

from . import furniture as fu
from .geo import Frame, add, beam, box, grid, lashing, lerp, mix, shade, spread, tint, tube

HALL = common.LAYOUT["hall"]
BED = HALL["canal_bed_y"]
QUAY = HALL["quay_y"]
WHEEL = common.LAYOUT["water_wheel"]
MOSS = (0.42, 0.50, 0.30)
# The middle of the struts of the wheel. Their underside leaves 1.8 m above the bed of the canal.
STRUT_Y = BED + 1.8 + 0.08

CAGES = [(2.15, -14.6), (2.2, -12.4), (2.1, -9.3), (2.2, -7.1), (2.15, 12.6),
         (-2.2, -15.4), (-2.15, -13.2), (-2.2, 10.2), (-2.15, 12.3)]
FERRY = common.LAYOUT["ferry"]
# The places of the boat at the water line. They and the way between them lie in the strip between
# the tiers, so nothing hangs over the boat while it rises to the level of the surge.
BERTHS = [(x, 0.0, z) for x, z in FERRY["berths"]]
SURGE = common.LAYOUT["marks_wall"]["highest_water_mark_y"]
# Above the boat's ropes in the surge.
MOORING_TOP = SURGE + 0.6
# How far beside the middle of the boat the mooring posts stand. The boat narrows toward its ends, so
# it passes them when it leaves in a straight line to the other berth. Further out, the ropes would
# touch the ends of the beams under the tiers when the water rises.
MOORING_X = 0.58
JETTY_END = FERRY["jetty_end_x"]
# Another boat can tie up between these two posts on the left quay.
FREE_BERTH = (0.0, 5.1)


def build(batch):
    rng = random.Random(404)
    for x, z in CAGES:
        _cage(batch, rng, x, z)
    _boat(batch, rng)
    for number, berth in enumerate(BERTHS, 1):
        _mooring(batch, random.Random(410 + number), number, berth)
        _jetty(batch, random.Random(404 + number), number, berth)
    _free_berth(batch, rng)
    _wheel(batch, rng)
    _wheel_frame(batch, rng)


def _wet(rng, y):
    """Timber is dark and mossy near the water line."""
    k = min(1.0, max(0.0, (y + 0.1) / 0.45))
    return mix(mix(MOSS, fu.wood(rng), 0.45), fu.wood(rng), k)


def _cage(batch, rng, x, z):
    kit = fu.Kit(batch, f"FishCages_{0 if z < 0 else 1}")
    sx, sz, low, high = 1.25, 1.75, -0.72, 0.34
    f = Frame((x, 0.0, z), rng.uniform(-0.05, 0.05))
    corners = [(-sx / 2, -sz / 2), (sx / 2, -sz / 2), (sx / 2, sz / 2), (-sx / 2, sz / 2)]
    for cx, cz in corners:
        top = high + rng.uniform(0.12, 0.45)
        tube(kit("wood_dark"), [f(cx, BED - 0.1, cz), f(cx, -0.1, cz), f(cx, 0.15, cz), f(cx, top, cz)],
             [0.05, 0.047, 0.045, 0.042], 6, [shade(_wet(rng, y), 0.9) for y in (-1, -0.2, 0.15, 0.6) for _ in range(6)])
        lashing(kit("rope"), f(cx, high - 0.04, cz), f(cx, high + 0.04, cz), 0.055, fu.cord(rng), 0.07)
    for y in (low, high):
        for i in range(4):
            a, b = corners[i], corners[(i + 1) % 4]
            beam(kit("wood_dark"), f(a[0], y, a[1]), f(b[0], y, b[1]), 0.05, 0.05, _wet(rng, y), ends=False)
    net, c = kit("rope"), mix(fu.cord(rng), MOSS, 0.35)
    step = 0.175

    def panel(p, q, r, columns, rows):
        """Netting across the parallelogram p, q (along), r (up)."""
        def at(u, v):
            k = add(p, add(tuple(u * (q[j] - p[j]) for j in range(3)), tuple(v * (r[j] - p[j]) for j in range(3))))
            return k
        for i in range(1, columns):
            tube(net, [at(i / columns, 0), at(i / columns, 1)], 0.0045, 3, c, False)
        for i in range(1, rows):
            tube(net, [at(0, i / rows), at(1, i / rows)], 0.0045, 3, c, False)
    for i in range(4):
        a, b = corners[i], corners[(i + 1) % 4]
        width = math.hypot(b[0] - a[0], b[1] - a[1])
        panel(f(a[0], low, a[1]), f(b[0], low, b[1]), f(a[0], high, a[1]), round(width / step), round((high - low) / step))
    # A lid of boards over half of the cage, the rest covered with netting.
    split = rng.choice((0.0, 0.12))
    n = 5
    for i in range(n):
        d = (sz / 2 - split) / n
        box(kit("wood_dark"), f, (0, high + 0.036, split + (i + 0.5) * d), (sx - 0.04, 0.022, d - 0.012), tint(rng, (0.8, 0.76, 0.68), 0.14))
    panel(f(-sx / 2, high, -sz / 2), f(sx / 2, high, -sz / 2), f(-sx / 2, high, split), round(sx / step), 5)
    if rng.random() < 0.6:
        fu.basket(kit, f.moved(rng.uniform(-0.25, 0.25), high + 0.047, 0.45), rng, 0.17, 0.2)


STATIONS = spread(-1, 1, 10)
PLANK = 0.024
FLOOR = FERRY["floor_above_water"]
HALF_LENGTH = FERRY["boat_length"] / 2
RAIL_TOP = 0.026
ROPE = 0.009


def _section(s):
    """The boat at s, from -1 at one end to 1 at the other: half width at the bottom and at the
    gunwale, height of the bottom and of the gunwale."""
    k = 1 - abs(s) ** 3.2
    return (lerp(0.20, 0.42, k), lerp(0.28, FERRY["boat_half_width"], k), -0.16 + 0.20 * abs(s) ** 2.6,
            FERRY["gunwale_above_water"] - RAIL_TOP + 0.13 * s * s)


def _half_width(s, y):
    low, wide, y0, y1 = _section(s)
    return lerp(low, wide, min(1.0, max(0.0, (y - y0) / (y1 - y0))))


def _boat(batch, rng):
    """A flat-bottomed boat, the same at both ends and on both sides, so it lies at either berth
    without turning. Its origin lies at the water line, so it can follow the water. Between the two
    thwarts the floor is free for the people it carries."""
    batch.set_origin("Boat", BERTHS[0])
    kit, own = fu.Kit(batch, "Boat"), random.Random(77)
    f = Frame(BERTHS[0])
    hull, base = kit("wood_dark"), (0.80, 0.72, 0.62)

    # Three planks on each side, each with a dark seam below it.
    planks = [[own.uniform(0.86, 1.10) for _ in range(3)] for _ in range(4)]

    def plank(row, side, u, v):
        k = 3 * min(max(v, 0.0), 0.999)
        return planks[row + (side > 0)][int(k)] * (0.45 if k - int(k) < 0.07 and k > 0.5 else 1.0) * (1 + 0.06 * math.sin(7 * u + 5 * int(k)))

    def outside(side):
        def surface(u, v):
            _, _, y0, y1 = _section(u)
            y = lerp(y0, y1, v)
            wet = mix(shade(base, 0.50), MOSS, 0.35) if y < 0.045 else base
            return f(side * _half_width(u, y), y, u * HALF_LENGTH), shade(wet, plank(0, side, u, v))
        return surface

    # The floorboards lie above the water line, so the water plane never shows inside the boat.
    def inside(side):
        def surface(u, v):
            y = lerp(max(FLOOR, _section(u)[2] + PLANK), _section(u)[3], v)
            return f(side * (_half_width(u, y) - PLANK), y, u * HALF_LENGTH), shade(base, plank(2, side, u, v) * lerp(0.62, 1.05, v))
        return surface

    def bottom(u, v):
        return f(v * _section(u)[0], _section(u)[2], u * HALF_LENGTH), shade(base, 0.5)

    # Five floorboards, worn pale along the middle where people stand.
    tones = [own.uniform(0.88, 1.08) for _ in range(5)]
    edges = sorted(e for k in range(5) for e in (-1 + 0.4 * k + 0.014, -1 + 0.4 * (k + 1) - 0.014))

    def boards(u, v):
        y = max(FLOOR, _section(u)[2] + PLANK)
        k = min(range(10), key=lambda i: abs(edges[i] - v))
        worn = (1 - u * u) * (0.75 if abs(v) < 0.65 else 0.35)
        return f(v * (_half_width(u, y) - PLANK), y, u * HALF_LENGTH), shade(mix(base, (0.98, 0.90, 0.78), worn), 0.85 * tones[k // 2])
    rows = [1.0, 0.69, 0.665, 0.355, 0.33, 0.0]
    back = STATIONS[::-1]
    grid(hull, outside(1), back, rows, False)
    grid(hull, outside(-1), STATIONS, rows, False)
    grid(hull, inside(1), STATIONS, rows, False)
    grid(hull, inside(-1), back, rows, False)
    grid(hull, bottom, STATIONS, [-1, 1], False)
    # Each board is a strip of its own, and the gaps between them are dark strips.
    for a, b in zip(edges[::2], edges[1::2]):
        grid(hull, boards, back, [a, b], False)
    for a, b in zip(edges[1::2], edges[2::2]):
        grid(hull, lambda u, v: (boards(u, v)[0], shade(base, 0.12)), back, [a, b], False)
    for s in (-1, 1):
        low, wide, y0, y1 = _section(s)
        z = s * HALF_LENGTH
        for t, order in ((0.0, 1), (-s * PLANK, -1)):
            v = [f(-low, y0, z + t), f(low, y0, z + t), f(wide, y1, z + t), f(-wide, y1, z + t)]
            face = (0, 1, 2, 3) if s * order > 0 else (3, 2, 1, 0)
            hull.add(v, [face], shade(base, 0.9))
    for side in (-1, 1):
        rail = [f(side * (_section(u)[1] - 0.005), _section(u)[3] + RAIL_TOP - 0.014, u * HALF_LENGTH) for u in STATIONS]
        for a, b in zip(rail, rail[1:]):
            beam(kit("wood"), a, b, 0.055, 0.028, (0.86, 0.76, 0.62))
    # Ribs hold the planks together. The middle, where people stand, has them, too: they are flat.
    for u in (-0.76, -0.34, -0.02, 0.30, 0.72):
        for side in (-1, 1):
            y0, y1 = max(FLOOR, _section(u)[2] + PLANK), _section(u)[3]
            a, b = ((side * (_half_width(u, y) - PLANK - 0.007), y, u * HALF_LENGTH) for y in (y0, y1 - 0.004))
            beam(kit("wood"), f(*a), f(*b), 0.042, 0.018, tint(own, (0.62, 0.50, 0.38), 0.1), up=(side, 0.0, 0.0), ends=False)
    # Iron keeps the ends together: a band around each corner, and a plate where the boat runs aground.
    for s in (-1, 1):
        low, wide, y0, y1 = _section(s)
        z = s * (HALF_LENGTH - 0.004)
        for t in (0.30, 0.72):
            x, y = lerp(low, wide, t), lerp(y0, y1, t)
            box(kit("iron"), f, (0, y, z), (2 * x - 0.01, 0.030, 0.014), (0.50, 0.42, 0.36))
    for u in (-0.55, 0.55):
        y = _section(u)[3] - 0.07
        box(kit("wood"), f, (0, y, u * HALF_LENGTH), (2 * _half_width(u, y) - 0.06, 0.03, 0.24), fu.wood(rng))
    # The pole lies on the thwarts along the side, below the gunwale.
    tube(kit("wood"), [f(0.395, 0.278, -1.60), f(0.395, 0.278, 1.60)], 0.021, 6, fu.wood(rng))
    fu.basket(kit, f.moved(-0.04, FLOOR, 1.49), rng, 0.16, 0.2)
    for end in (-1, 1):
        for side in (-1, 1):
            g = _cleat(f, side, end)
            box(kit("wood"), g, (0, 0.016, 0), (0.030, 0.034, 0.075), (0.80, 0.70, 0.56))
            box(kit("wood"), g, (0, 0.043, 0), (0.026, 0.022, 0.165), (0.86, 0.76, 0.62), 0.006)
        tube(kit("rope"), [f(*_coil(end, t)) for t in spread(0.0, 1.0, 24)], ROPE, 4, fu.cord(random.Random(406 + end)))


def _cleat(f, side, end):
    """The frame of a cleat on the gunwale of the boat f, with z along the gunwale. side is the
    sign of x in the boat, end that of z."""
    a, b = ((side * (_section(u)[1] - 0.005), _section(u)[3] + RAIL_TOP, u * HALF_LENGTH)
            for u in (STATIONS[:2] if end < 0 else STATIONS[-2:]))
    return f.moved(*mix(a, b, 0.5), math.atan2(b[0] - a[0], b[2] - a[2]))


def _coil(end, t):
    """The mooring rope of one end of the boat, coiled on the floorboards, from its outer turn at
    t = 0 inward. In the boat's own coordinates."""
    k, r = lerp(0.9 * math.pi, 6.2 * math.pi, t), 0.115 - 0.053 * t
    return r * math.cos(k), FLOOR + ROPE + 0.026 * t, end * (1.80 + r * math.sin(k))


def _mooring(batch, rng, number, berth):
    """Two posts in the canal, and from the boat a rope with an eye around each of them.

    The eyes slide along the posts, so the boat stays moored from a drought to the surge. The posts
    are upright and stand on the side of the quay. The ropes of a berth are a mesh of their own with
    the origin of the boat that lies there: Godot moves it with the water and shows it only while
    the boat lies at this berth."""
    name = f"MooringRopes_{number}"
    batch.set_origin(name, berth)
    ropes, still = batch.part(name, "rope"), fu.Kit(batch, "Mooring")
    f, side = Frame(berth), math.copysign(1, berth[0])
    radius, eye, reach = 0.062, 0.080, 0.135
    for end in (-1, 1):
        g = _cleat(f, side, end)
        x, y, z = abs(g.origin[0] - berth[0]), g.origin[1], g.origin[2] - berth[2]
        px, _, pz = f(side * MOORING_X, 0.0, z)
        levels = [BED - 0.12, -0.6, -0.05, 0.35, MOORING_TOP - 0.03, MOORING_TOP]
        tube(still("wood_dark"), [(px, k, pz) for k in levels], [radius] * 5 + [radius - 0.015], 10,
             [c for k in levels for c in [shade(_wet(rng, k), 0.72 if k < 0.1 else 0.95)] * 10])
        # The rope is wound around the cleat. The colour is that of the coil in the boat.
        cord = fu.cord(random.Random(406 + end))
        turns = [(0.027 * math.cos(k), 0.010 + 0.0026 * i, 0.049 * math.sin(k)) for i, k in enumerate(spread(0.0, 4 * math.pi, 12))]
        crossed = [(0.026, 0.044, 0.030), (0.0, 0.064, 0.0), (-0.026, 0.044, -0.030), (-0.020, 0.026, -0.052), (0.020, 0.026, -0.052),
                   (0.026, 0.044, -0.030), (0.0, 0.070, 0.0), (-0.026, 0.044, 0.030)]
        wound = [g(-side * a, b, c) for a, b, c in turns + crossed]
        # Out over the gunwale, around the post and back to the knot. q(a, ...) lies a metres from
        # the post toward the boat.
        knot = y + 0.012

        def q(a, b, c):
            return f(side * (MOORING_X - a), b, z + c)
        turn = math.acos(eye / reach)
        ring = [q(reach, knot, 0.0)]
        for k in spread(turn, 2 * math.pi - turn, 10):
            ring.append(q(eye * math.cos(k), knot - 0.22 * (reach - eye * math.cos(k)), eye * math.sin(k)))
        tube(ropes, wound + [q(reach + 0.03, knot + 0.004, 0.0)] + ring + [q(reach + 0.004, knot, 0.004)], ROPE, 4, cord)
        tube(ropes, [q(reach + d, knot, 0.0) for d in (-0.024, -0.012, 0.014, 0.026)], [0.013, 0.020, 0.020, 0.013], 6, shade(cord, 0.9))
        # The rest of the rope hangs over the gunwale into the boat and runs to the coil on the floorboards.
        lie, (cx, _, cz) = FLOOR + ROPE, _coil(end, 0.0)
        rest = [g(side * 0.004, 0.066, 0.0), g(-side * 0.030, 0.052, -end * 0.004), f(side * (x - 0.068), y - 0.05, z - end * 0.015),
                f(side * (x - 0.080), y - 0.19, z - end * 0.03), f(side * (x - 0.105), lie + 0.02, z - end * 0.045),
                f(side * (x - 0.16), lie, z - end * 0.07), f(side * abs(cx), lie, cz)]
        tube(ropes, rest, ROPE, 4, cord)


def _free_berth(batch, rng):
    """Posts on the left quay to tie up another boat, a rope wound around each and coiled beside it."""
    still = fu.Kit(batch, "Mooring")
    for z in FREE_BERTH:
        x, cord = -HALL["canal_half_width"] - 0.22, fu.cord(rng)
        tube(still("wood_dark"), [(x, QUAY - 0.05, z), (x, QUAY + 0.55, z)], [0.075, 0.068], 9, fu.wood(rng))
        turns = [(x + 0.083 * math.cos(k), QUAY + 0.40 - 0.0042 * i, z + 0.083 * math.sin(k)) for i, k in enumerate(spread(0.0, 7 * math.pi, 28))]
        turns += [(x - 0.105, QUAY + 0.16, z + 0.02), (x - 0.12, QUAY + 0.012, z + 0.06)]
        turns += [(x - 0.03 + (0.15 - 0.0022 * i) * math.cos(k), QUAY + 0.012 + 0.0012 * i, z + 0.27 + (0.15 - 0.0022 * i) * math.sin(k))
                  for i, k in enumerate(spread(-2.4, 5.2 * math.pi, 30))]
        tube(still("rope"), turns, 0.011, 4, cord)


def _jetty(batch, rng, number, berth):
    """A jetty from the quay to the side of the boat at a berth, as high as the quay. It ends beside
    the boat, not above it, so the boat passes it when the water rises or falls."""
    kit = fu.Kit(batch, f"Jetty_{number}")
    timber, z, side = kit("wood_dark"), berth[2], math.copysign(1, berth[0])
    wall, end = side * HALL["canal_half_width"], side * JETTY_END
    thick, high = 0.036, 0.12
    under = QUAY - thick
    post = end + side * 0.13
    for along in (-1, 1):
        # A post in the bed. One of the two is tall enough to hold on to.
        pz, top = z + along * 0.53, QUAY + (1.05 if along < 0 else 0.16)
        levels = [BED - 0.12, -0.6, -0.05, 0.2, top - 0.02, top]
        tube(timber, [(post, y, pz) for y in levels], [0.056] * 5 + [0.044], 9,
             [c for y in levels for c in [shade(_wet(rng, y), 0.72 if y < 0.1 else 0.95)] * 9])
        # Stringers from the wall of the canal to a beam across the posts.
        beam(timber, (wall + side * 0.06, under - high / 2, z + along * 0.36), (end + side * 0.03, under - high / 2, z + along * 0.36),
             0.085, high, _wet(rng, 0.2), 0.008)
        lashing(kit("rope"), (post, under - high - 0.09, pz), (post, under - high + 0.01, pz), 0.062, fu.cord(rng), 0.07)
    beam(timber, (post, under - high - 0.045, z - 0.66), (post, under - high - 0.045, z + 0.66),
         0.075, 0.09, _wet(rng, 0.1), 0.008)
    count = 9
    width = (HALL["canal_half_width"] - JETTY_END - 0.01) / count
    for i in range(count):
        half = FERRY["jetty_width"] / 2 - 0.03 + rng.uniform(-0.02, 0.03)
        box(kit("wood"), Frame((wall - side * (0.01 + (i + 0.5) * width), QUAY - thick / 2, z)), (0, 0, rng.uniform(-0.015, 0.015)),
            (width - rng.uniform(0.008, 0.016), thick, 2 * half), shade(fu.wood(rng), 0.9))


def _wheel_radius():
    """The layout gives 1.7 m, less where the wheel would come closer than 6 cm to the bed of the canal."""
    return min(WHEEL["radius"], WHEEL["position"][1] - BED - 0.06)


def _wheel(batch, rng):
    """The wheel alone, around its axle, so that it can turn about x."""
    cx, cy, cz = WHEEL["position"]
    batch.set_origin("WaterWheel", (cx, cy, cz))
    timber, iron = batch.part("WaterWheel", "wood_dark"), batch.part("WaterWheel", "iron")
    r, half, blades = _wheel_radius(), 0.72, 14
    own = random.Random(303)

    def at(x, radius, a):
        return (cx + x, cy + radius * math.cos(a), cz + radius * math.sin(a))
    for side in (-1, 1):
        for i in range(blades):
            a, b = 2 * math.pi * i / blades, 2 * math.pi * (i + 1) / blades
            c = tint(rng, (0.74, 0.70, 0.60), 0.12)
            _felloe(timber, at, side * (half - 0.04), 0.035, r - 0.36, r - 0.17, a, b, c)
            if i % 2 == 0:
                m = (a + b) / 2
                beam(timber, at(side * (half - 0.04), 0.12, m), at(side * (half - 0.04), r - 0.30, m), 0.05, 0.085,
                     tint(rng, (0.78, 0.72, 0.62), 0.1), 0.008, (1.0, 0.0, 0.0))
        tube(iron, [(cx + side * (half - 0.09), cy, cz), (cx + side * (half + 0.01), cy, cz)], 0.17, 12, fu.iron(rng), smooth=False)
    for i in range(blades):
        a = 2 * math.pi * i / blades
        c = mix(tint(rng, (0.72, 0.66, 0.56), 0.12), MOSS, rng.uniform(0.15, 0.5))
        lean = 0.10
        # Two boards make a paddle. The outer one is worn by the water, and one has been replaced.
        p, q = at(0, r - 0.40, a + lean), at(0, r - 0.012, a - 0.02)
        for t0, t1, wide in ((0.0, 0.48, 0.01), (0.51, 1.0, own.uniform(0.02, 0.07))):
            board = shade(c, own.uniform(0.80, 1.12) * (0.82 if t0 else 1.0))
            if i == 5 and t0:
                board = (1.0, 0.88, 0.70)
            beam(timber, mix(p, q, t0), mix(p, q, t1), 0.034, 2 * half - wide, board, 0.0, (1.0, 0.0, 0.0))
        for side in (-1, 1):
            box(iron, Frame(at(side * (half - 0.04), r - 0.265, a)), (0, 0, 0), (0.085, 0.05, 0.05), fu.iron(rng))
            # A flat iron across the joint of two pieces of the rim, bent a little to follow it.
            x = side * (half - 0.0005)
            for a0, a1 in ((a - 0.085, a), (a, a + 0.085)):
                beam(iron, at(x, r - 0.265, a0), at(x, r - 0.265, a1), 0.062, 0.008, shade(fu.iron(own), 0.85), up=(side, 0.0, 0.0), ends=False)
    axle = [(cx - 1.42, cy, cz), (cx + 1.42, cy, cz)]
    tube(iron, axle, 0.055, 10, (0.6, 0.58, 0.56), smooth=False)
    # The pulley that drives the belt sits on the axle and turns with it.
    x = cx + 1.36
    for k, w in ((0.30, 0.10), (0.33, 0.012)):
        for side in ((0,) if w > 0.05 else (-1, 1)):
            m = x + side * 0.055
            tube(iron, [(m - w / 2, cy, cz), (m + w / 2, cy, cz)], k, 18, (0.72, 0.68, 0.64), smooth=False)
    _pulley_face(iron, x + 0.061, 1, cy, cz, 0.33)


def _pulley_face(part, x, side, y, z, r):
    """The cast side of a pulley that looks along side: a hub on the axle and round holes around it."""
    tube(part, [(x, y, z), (x + side * 0.022, y, z)], r * 0.24, 9, (0.50, 0.46, 0.42), smooth=False)
    for k in range(5):
        a = 0.3 + math.tau * k / 5
        p = (y + 0.60 * r * math.cos(a), z + 0.60 * r * math.sin(a))
        tube(part, [(x - side * 0.004, *p), (x + side * 0.002, *p)], r * 0.17, 7, (0.05, 0.045, 0.04), smooth=False)


def _felloe(part, at, x, thick, r0, r1, a, b, colour):
    """One curved piece of the rim."""
    vertices, steps = [], 2
    for i in range(steps + 1):
        k = lerp(a + 0.004, b - 0.004, i / steps)
        vertices += [at(x - thick, r0, k), at(x + thick, r0, k), at(x + thick, r1, k), at(x - thick, r1, k)]
    faces = [(3, 2, 1, 0), tuple(4 * steps + i for i in (0, 1, 2, 3))]
    for i in range(steps):
        for j in range(4):
            p, q = 4 * i + j, 4 * i + (j + 1) % 4
            faces.append((p, q, q + 4, p + 4))
    part.add(vertices, faces, colour)


def _wheel_frame(batch, rng):
    """Trestles in the canal, bearings, and the belt to a line shaft that drives the dynamo by the wall."""
    kit = fu.Kit(batch, "WheelFrame")
    cx, cy, cz = WHEEL["position"]
    timber, iron = kit("wood_dark"), kit("iron")
    for side in (-1, 1):
        x = cx + side * 1.05
        c = fu.wood(rng)
        for dz in (-1, 1):
            beam(timber, (x, BED - 0.1, cz + dz * 1.05), (x, cy - 0.14, cz + dz * 0.10), 0.17, 0.17, tint(rng, c, 0.08), 0.015, (1, 0, 0))
        box(timber, Frame((x, cy - 0.16, cz)), (0, 0, 0), (0.22, 0.14, 0.62), c, 0.015)
        beam(timber, (x, -0.62, cz - 0.9), (x, -0.62, cz + 0.9), 0.10, 0.14, shade(c, 0.8), 0.01)
        box(iron, Frame((x, cy - 0.055, cz)), (0, 0, 0), (0.15, 0.075, 0.30), fu.iron(rng), 0.01)
        cap = [(x, cy + 0.075 * math.sin(k), cz + 0.10 * math.cos(k)) for k in spread(0, math.pi, 6)]
        for a, b in zip(cap, cap[1:]):
            beam(iron, a, b, 0.13, 0.03, fu.iron(rng), 0.0, (1, 0, 0))
        # A strut to the edge of the quay keeps the trestle upright. In a drought people walk below it,
        # so it lies above the quay, on a post that stands on one leg of the trestle. It passes
        # beside the pulley and on the side where the belt does not run.
        z, strut, edge = cz + 0.5, tint(rng, c, 0.1), HALL["canal_half_width"]
        beam(timber, (x, -0.62, z), (x, STRUT_Y + 0.08, z), 0.12, 0.12, strut)
        beam(timber, (x, STRUT_Y, z), (side * (edge + 0.11), STRUT_Y, z), 0.12, 0.12, strut, 0.012)
        box(timber, Frame((side * (edge + 0.05), (QUAY + STRUT_Y) / 2 - 0.035, z)), (0, 0, 0), (0.10, STRUT_Y - QUAY - 0.05, 0.20), shade(c, 0.85))
    # Line shaft beyond the end of the decks, driven by a belt from the axle.
    y, z, px = 3.35, -21.75, cx + 1.36
    wall = HALL["width"] / 2
    tube(iron, [(px - 0.25, y, z), (wall - 0.55, y, z)], 0.032, 8, (0.66, 0.62, 0.60), smooth=False)
    tube(iron, [(px - 0.05, y, z), (px + 0.05, y, z)], 0.22, 16, fu.iron(rng), smooth=False)
    _belt(kit("raincoat"), px, (cy, cz, 0.306), (y, z, 0.226), 0.075)
    for x in (px + 0.35, 4.9, wall - 0.9):
        c = fu.wood(rng)
        foot = QUAY if x > 3 else y - 0.75
        if x > 3:
            beam(timber, (x, foot - 0.02, z), (x, y - 0.09, z), 0.14, 0.14, c, 0.012, (1, 0, 0))
        else:
            # Over the canal the bearing sits on a beam from the end wall.
            beam(timber, (x, y - 0.15, -HALL["length"] / 2 - 0.05), (x, y - 0.15, z + 0.2), 0.14, 0.14, c, 0.012)
            beam(timber, (x, y - 0.75, -HALL["length"] / 2 - 0.02), (x, y - 0.2, z + 0.05), 0.09, 0.09, shade(c, 0.9), 0.01)
        box(iron, Frame((x, y - 0.045, z)), (0, 0, 0), (0.09, 0.09, 0.16), fu.iron(rng), 0.01)
    # The dynamo by the wall.
    dx, dy, dz = wall - 0.62, 1.12, z + 0.1
    f = Frame((dx, QUAY, dz))
    box(kit("wood_dark"), f, (0, 0.22, 0), (0.95, 0.44, 0.85), fu.wood(rng), 0.02)
    tube(iron, [(dx - 0.34, dy, dz), (dx + 0.34, dy, dz)], 0.30, 18, (0.55, 0.60, 0.52), smooth=False)
    for k in (-0.34, -0.12, 0.12, 0.34):
        tube(iron, [(dx + k - 0.02, dy, dz), (dx + k + 0.02, dy, dz)], 0.325, 18, (0.42, 0.44, 0.40), smooth=False)
    box(iron, f, (0, 0.50, 0), (0.62, 0.14, 0.6), (0.45, 0.46, 0.42), 0.02)
    # Bolts hold it to its base, and the cables leave it through a box with a lid.
    for bx in (-0.26, 0.26):
        tube(iron, [f(bx, 0.44, 0.335), f(bx, 0.475, 0.335)], 0.022, 6, (0.62, 0.52, 0.44), smooth=False)
    box(iron, f, (0.12, 0.86 + 0.26, 0.05), (0.20, 0.09, 0.14), (0.34, 0.35, 0.32), 0.008)
    _pulley_face(iron, dx - 0.52, -1, dy, dz, 0.15)
    tube(iron, [(dx - 0.52, dy, dz), (dx - 0.34, dy, dz)], 0.03, 8, (0.7, 0.68, 0.66))
    tube(iron, [(dx - 0.52, dy, dz), (dx - 0.44, dy, dz)], 0.15, 14, fu.iron(rng), smooth=False)
    tube(iron, [(dx - 0.52, y, z), (dx - 0.44, y, z)], 0.20, 14, fu.iron(rng), smooth=False)
    _belt(kit("raincoat"), dx - 0.48, (dy, dz, 0.154), (y, z, 0.204), 0.06)
    # Cables climb the wall from the dynamo toward the lamps.
    for k in range(3):
        x0 = wall - 0.035
        path = [(dx + 0.30, dy + 0.2, dz + 0.05 * k), (dx + 0.45, dy + 0.55, dz + 0.10 + 0.05 * k), (x0, dy + 0.8, dz + 0.2 + 0.06 * k),
                (x0, 3.9 + 0.06 * k, dz + 0.24 + 0.06 * k), (x0, 4.3 + 0.06 * k, dz + 0.6), (x0, 4.28 + 0.06 * k, dz + 2.4)]
        tube(iron, path, 0.011, 5, (0.25, 0.24, 0.23))


def _belt(part, x, low, high, width):
    """An open belt around two pulleys given as (y, z, radius), all in one plane across x."""
    (y0, z0, r0), (y1, z1, r1) = low, high
    d = math.hypot(y1 - y0, z1 - z0)
    direction = math.atan2(z1 - z0, y1 - y0)
    turn = math.acos((r0 - r1) / d)
    steps = 14
    path = [(y0 + r0 * math.cos(direction + a), z0 + r0 * math.sin(direction + a)) for a in spread(turn, 2 * math.pi - turn, steps)]
    path += [(y1 + r1 * math.cos(direction + a), z1 + r1 * math.sin(direction + a)) for a in spread(-turn, turn, steps)]
    n, c = len(path), (0.13, 0.092, 0.066)
    for lift, flip in ((0.0, True), (0.008, False)):
        vertices = []
        for i, (y, z) in enumerate(path):
            cy, cz, r = (y0, z0, r0) if i <= steps else (y1, z1, r1)
            ny, nz = (y - cy) / r, (z - cz) / r
            vertices += [(x - width / 2, y + ny * lift, z + nz * lift), (x + width / 2, y + ny * lift, z + nz * lift)]
        faces = []
        for i in range(n):
            a, b = 2 * i, 2 * ((i + 1) % n)
            faces.append((a, a + 1, b + 1, b) if flip else (b, b + 1, a + 1, a))
        part.add(vertices, faces, c, True)
