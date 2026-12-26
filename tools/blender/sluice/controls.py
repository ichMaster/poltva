"""What gate_control.gd moves or repeats: the three leaves, the two wheels of the gears, and the stand with
its hand wheel, which an iron bar and wire hold fast. Each part has its origin where the script puts it,
not in the level. The wedge has that of the stand."""

import math

from props.geo import Frame, add, beam, box, cross, lerp, mix, mul, norm, shade, sub, tint, tube

from . import numbers
from .gates import spur_place
from .shapes import CAST, OAK, RUSTY, SLIME, X, Y, Z, bolt, gear, rivet, rough, timber, turned, windings

HERE = Frame((0.0, 0.0, 0.0))
# The hand wheel: its middle on the stand, as in gate_control.tscn, the radius of the middle line of its
# rim, and how thick the rim is.
HUB = tuple(float(n) for n in numbers.CONTROL.nodes["Wheel"][1])
RIM, THICK = 0.252, 0.021
RIM_Z = 0.92 * THICK
SPOKES = 5
SPOKE_RADII = (0.021, 0.0175, 0.0145, 0.014, 0.0155, 0.02)
# The bar leans on the front of the column behind the wheel, comes through between two spokes, and passes
# before the hub to the upper right. The rows are its place across and its depth at a height over the floor.
BAR_LOW, BAR_HIGH, BAR_R = 0.62, 1.38, 0.0165
BAR_ACROSS, BAR_OUT = 0.182, 0.38
# Between the bar and the spoke that stops at it remains this much at the end of the jerk.
CLEAR = 0.0015
WIRE = 0.0024


def build(batch, rng):
    for gate in numbers.GATES:
        _leaf(batch, rng, gate)
    radius, teeth = numbers.GATE["PINION_RADIUS_M"], round(numbers.GATE["PINION_TEETH"])
    gear(batch.part("Pinion", "iron"), teeth, radius, 0.14, (0.68, 0.65, 0.62))
    spur = round(numbers.GATE["SPUR_TEETH"])
    batch.set_origin("Spur", spur_place())
    # A tooth of the small wheel points at the big one, so there a gap of the big one has to be.
    gear(batch.part("Spur", "iron"), spur, radius * spur / teeth, 0.09, (0.64, 0.61, 0.58), 5,
         math.radians(-40) + math.pi / spur, spur_place())
    _stand(batch, rng)
    turn = _turn_of_spokes()
    _hand_wheel(batch, rng, turn)
    _wedge(batch, rng)


def _leaf(batch, rng, gate):
    """Seven upright oak planks under iron bands, with a rack on the back that goes on above the top.
    The origin is the middle of the solid leaf."""
    block = numbers.works(f"Gates/Leaf{gate}")
    width, height, depth = block.size
    down_y = block.center[1]
    lift = numbers.LIFT_M
    name = f"Leaf{gate}"
    wood, iron = batch.part(name, "wood_dark"), batch.part(name, "iron")
    x0, x1, y0, y1 = -width / 2, width / 2, -height / 2, height / 2
    front, back = depth / 2, -depth / 2

    def weathered(base):
        def colour(p):
            # Slime below the working level of the leaf that is down, pale salts above it.
            y = p[1] + down_y + 0.25 * rough(p, 2.1, 5)
            k = min(1.0, max(0.0, (y + 0.1) / 0.9))
            c = mix(tuple(a * b for a, b in zip(SLIME, base)), base, k)
            return shade(c, 0.92 + 0.22 * rough(p, 1.3, 8))
        return colour

    cuts = [x0]
    while cuts[-1] < x1 - 0.32:
        cuts.append(cuts[-1] + rng.uniform(0.2, 0.28))
    cuts.append(x1)
    for a, b in zip(cuts, cuts[1:]):
        face = front - rng.uniform(0.012, 0.022)
        rear = back + 0.05
        base = tint(rng, rng.choice([OAK, (1.0, 0.94, 0.86), (0.82, 0.76, 0.68)]), 0.10)
        top = y1 - rng.uniform(0.0, 0.05)
        x, z = (a + b) / 2, (face + rear) / 2
        timber(wood, (x, y0 + rng.uniform(0.0, 0.02), z), (x, top, z), face - rear, b - a - 0.007, weathered(base), X, 0.010, 6)
    # Bands across, each bolted to every plank.
    for y, h in ((y0 + 0.08, 0.15), (y0 + 0.75, 0.10), (y0 + 1.5, 0.10), (y0 + 2.25, 0.10), (y0 + 3.0, 0.10),
                 (y0 + 3.75, 0.10), (y0 + 4.6, 0.10), (y1 - 0.075, 0.09)):
        c = tint(rng, RUSTY, 0.12)
        timber(iron, (x0 + 0.004, y, front - 0.008), (x1 - 0.004, y, front - 0.008), 0.016, h,
               lambda p, c=c: shade(c, 0.85 + 0.4 * rough(p, 2.6, 2)), Y, 0.004, 3)
        # On the back in two halves, so that the rack has room between them.
        for a, b in ((x0 + 0.004, -0.09), (0.09, x1 - 0.004)):
            beam(iron, (a, y, back + 0.044), (b, y, back + 0.044), 0.014, h, shade(c, 0.8), 0.0)
        for a, b in zip(cuts, cuts[1:]):
            for dy in ((-0.045, 0.045) if h > 0.12 else (0.0,)):
                rivet(iron, ((a + b) / 2 + rng.uniform(-0.02, 0.02), y + dy, front), Z, 0.023, tint(rng, CAST, 0.12))
    # Two straps from the top that take the weight.
    for x in (-0.52, 0.52):
        beam(iron, (x, y1 - 1.55, front - 0.006), (x, y1 + 0.0, front - 0.006), 0.07, 0.014, tint(rng, RUSTY, 0.08), 0.003, Z)
        for y in (y1 - 1.45, y1 - 1.0, y1 - 0.5):
            rivet(iron, (x, y, front + 0.001), Z, 0.019, tint(rng, CAST, 0.12))
    # The rack. Its teeth meet those of the small wheel, whose axle is above the leaf at rest.
    axle = numbers.works(f"Gates/Gear{gate}").center
    radius, teeth = numbers.GATE["PINION_RADIUS_M"], numbers.GATE["PINION_TEETH"]
    pitch = 2 * math.pi * radius / teeth
    gear_y = axle[1] - down_y
    contact = axle[2] + radius - block.center[2]
    module = 2 * radius / teeth
    low, high = gear_y - lift - 0.3, gear_y + 0.32
    part = batch.part(name, "iron")
    timber(part, (0.0, low, contact + module * 1.05 + 0.022), (0.0, high, contact + module * 1.05 + 0.022), 0.046, 0.13, (0.85, 0.82, 0.78), X, 0.005, 4)
    count = math.floor((high - low) / pitch)
    first = math.ceil((low - gear_y) / pitch - 0.5)
    for k in range(first, first + count):
        y = gear_y + (k + 0.5) * pitch
        _rack_tooth(part, y, contact, module, pitch, tint(rng, (0.98, 0.94, 0.9), 0.05))
    # The forged head that ties the rack to the leaf.
    box(iron, HERE, (0.0, y1 + 0.02, 0.004), (0.30, 0.09, depth - 0.06), tint(rng, RUSTY, 0.08), 0.012)
    beam(iron, (0.0, y1 - 0.02, 0.01), (0.0, y1 + 0.42, contact + 0.09), 0.11, 0.028, tint(rng, RUSTY, 0.08), 0.004, Z)


def _rack_tooth(part, y, contact, module, pitch, colour):
    """One tooth across the rack, pointing to the back."""
    root, tip, half = contact + module * 1.1, contact - module * 0.85, 0.062
    rows = [(root, 0.30 * pitch), (tip, 0.14 * pitch)]
    v = [(x, y + s * h, z) for z, h in rows for x in (-half, half) for s in (-1, 1)]
    # 0..3 at the root: (-x,-y) (-x,+y) (+x,-y) (+x,+y); 4..7 at the tip.
    faces = [(4, 5, 7, 6), (1, 3, 7, 5), (0, 4, 6, 2), (0, 1, 5, 4), (2, 6, 7, 3)]
    dark = shade(colour, 0.65)
    part.add(v, faces, [dark] * 4 + [colour] * 4)


def _stand(batch, rng):
    """A cast column bolted to the floor, with the bearing of the hand wheel."""
    part = batch.part("Stand", "sluice_works_cast")
    c = (0.95, 0.95, 0.92)
    box(part, HERE, (0, 0.012, 0), (0.23, 0.024, 0.23), shade(c, 0.85), 0.006)
    for x in (-0.09, 0.09):
        for z in (-0.09, 0.09):
            rivet(part, (x, 0.024, z), Y, 0.016, tint(rng, CAST, 0.1), 0.014)
    turned(part, (0, 0, 0), Y, [(0.10, 0.024), (0.095, 0.06), (0.074, 0.10), (0.070, 0.13), (0.078, 0.14), (0.078, 0.165), (0.062, 0.18),
                                (0.050, 0.78), (0.062, 0.80), (0.075, 0.84), (0.082, 0.95), (0.075, 1.06), (0.062, 1.10),
                                (0.046, 1.12), (0.046, 1.16), (0.055, 1.17), (0.055, 1.19), (0.042, 1.215), (0.018, 1.232), (0.0, 1.235)], 12, c)
    # Ribs between foot and column.
    for k in range(4):
        a = k * math.pi / 2
        d = (math.cos(a), 0, math.sin(a))
        beam(part, (d[0] * 0.10, 0.02, d[2] * 0.10), (d[0] * 0.05, 0.34, d[2] * 0.05), 0.03, 0.016, shade(c, 0.9), 0.0, (-d[2], 0, d[0]))
    # The bearing, through which the axle of the hand wheel comes out.
    turned(part, (0, 0.95, 0.03), Z, [(0.074, 0.0), (0.070, 0.045), (0.055, 0.05), (0.050, 0.075), (0.0, 0.075)], 12, shade(c, 1.05))
    turned(part, (0, 0.95, 0.09), Z, [(0.022, 0.0), (0.022, 0.09), (0.0, 0.09)], 10, tint(rng, CAST, 0.05))


def _bar_at(y):
    """The middle line of the bar at a height over the floor, in the coordinates of the stand."""
    up = y - BAR_LOW
    # It has given way a little where the spokes press on it.
    bow = 0.006 * math.sin(math.pi * up / (BAR_HIGH - BAR_LOW))
    return -0.004 + BAR_ACROSS * up + bow, y, _column_radius(BAR_LOW) + BAR_R + BAR_OUT * up


def _column_radius(y):
    """The stand between its foot and its head."""
    return lerp(0.062, 0.050, (y - 0.18) / 0.60)


# Somebody has tried to open the gates by force. One spoke has been bent when the wheel was turned against
# the bar, and the next one when the bar was levered against it. The numbers are the turn of the dent in
# radians and its depth to the front.
STOPS, LEVERED = 3, 4
DENTS = {STOPS: (-0.13, 0.010), LEVERED: (0.20, -0.030)}


def _spoke(index, turn, steps=len(SPOKE_RADII)):
    """The middle line of a spoke, bent in its own way. The turn is that of the first one."""
    points = []
    twist, out = DENTS.get(index, (0.0, 0.0))
    for i in range(steps):
        t = i / (steps - 1)
        r = lerp(0.03, RIM - 0.008, t)
        dent = math.exp(-((t - 0.58) / 0.17) ** 2)
        a = turn + 2 * math.pi * index / SPOKES + 0.32 * math.sin(math.pi * t) * (1 - 0.2 * t) + twist * dent
        points.append((r * math.cos(a), r * math.sin(a), -0.0132 * math.sin(math.pi * t) + 0.004 + out * dent))
    return points


def _spoke_radius(t):
    """How thick a spoke is at a share of the way from the hub to the rim."""
    t *= len(SPOKE_RADII) - 1
    k = min(int(t), len(SPOKE_RADII) - 2)
    return lerp(SPOKE_RADII[k], SPOKE_RADII[k + 1], t - k)


def _room(index, turn):
    """How much air is between the bar and a spoke, if the wheel is turned so."""
    bar = [sub(_bar_at(lerp(BAR_LOW, BAR_HIGH, i / 160)), HUB) for i in range(161)]
    room = math.inf
    for i, p in enumerate(_spoke(index, turn, 25)):
        room = min(room, min(math.dist(p, q) for q in bar) - _spoke_radius(i / 24) - BAR_R)
    return room


def _turn_of_spokes():
    """The wheel stands so that at the end of the jerk of gate_control.gd a spoke meets the bar. That way
    round the gates open. The other way they are down already."""
    jerk = math.radians(numbers.GATE["jerk_deg"])
    # The further it is turned, the nearer comes the spoke.
    low, high = math.radians(0.0), math.radians(40.0)
    for _ in range(30):
        middle = (low + high) / 2
        low, high = (middle, high) if _room(STOPS, middle + jerk) > CLEAR else (low, middle)
    for share in (0.0, 0.25, 0.5, 0.75, 1.0):
        for index in range(SPOKES):
            room = _room(index, low + jerk * share)
            assert room > CLEAR * 0.5, f"spoke {index} goes through the bar at {share:.2f} of the jerk: {room:.4f}"
    return low


def _hand_wheel(batch, rng, turn):
    """A big cast wheel with five bent spokes and a handle, painted red where hands have left it.
    The origin is its middle, the axle runs along z."""
    red, wood = batch.part("HandWheel", "sluice_works_red"), batch.part("HandWheel", "wood")
    n, m = 32, 7
    vertices, faces, colours = [], [], []
    for i in range(n):
        a = 2 * math.pi * i / n
        for j in range(m):
            b = 2 * math.pi * j / m
            r = RIM + THICK * math.cos(b)
            vertices.append((r * math.cos(a), r * math.sin(a), RIM_Z * math.sin(b)))
            # Polished by hands on the outside.
            colours.append(shade((1, 1, 1), 0.9 + 0.18 * rough(vertices[-1], 9.0)))
        k = (i + 1) % n
        faces += [(i * m + j, k * m + j, k * m + (j + 1) % m, i * m + (j + 1) % m) for j in range(m)]
    red.add(vertices, faces, colours, True)
    for index in range(SPOKES):
        if index not in DENTS:
            tube(red, _spoke(index, turn), list(SPOKE_RADII), 6, shade((1, 1, 1), 0.92), False)
            continue
        # More steps, because the dent is short.
        line = _spoke(index, turn, 13)
        radii = [_spoke_radius(i / 12) for i in range(13)]
        tube(red, line, radii, 7, shade((1, 1, 1), 0.92), False)
        _scrape(batch.part("HandWheel", "small_things_steel"), rng, line, radii, 0.42, 0.86)
    turned(red, (0, 0, -0.035), Z, [(0.046, 0.0), (0.052, 0.012), (0.052, 0.05), (0.040, 0.066), (0.0, 0.066)], 14, (0.95, 0.95, 0.95))
    # The nut and the key of the axle.
    bolt(red, (0, 0, 0.031), Z, 0.026, 0.026, (0.45, 0.45, 0.45))
    # A handle that turns on its pin.
    y = 0.235
    turned(red, (0, y, 0.012), Z, [(0.017, 0.0), (0.017, 0.022), (0.010, 0.024), (0.010, 0.034)], 8, (0.6, 0.6, 0.6))
    turned(wood, (0, y, 0.036), Z, [(0.0, 0.0), (0.015, 0.0), (0.021, 0.018), (0.0225, 0.05), (0.019, 0.085), (0.0175, 0.093), (0.012, 0.102), (0.0, 0.104)],
           12, (0.95, 0.82, 0.66))


def _scrape(part, rng, line, radii, first, last):
    """Bare metal where the paint of a round bar has gone, between two shares of its length: a skin on
    the front and on the side of the bar, with an uneven edge."""
    sides, steps = 5, 14
    vertices, colours = [], []
    n = len(line) - 1
    for i in range(steps + 1):
        t = lerp(first, last, i / steps) * n
        k = min(int(t), n - 1)
        p = tuple(lerp(a, b, t - k) for a, b in zip(line[k], line[k + 1]))
        r = lerp(radii[k], radii[k + 1], t - k) * 1.05
        along = norm(sub(line[k + 1], line[k]))
        side = norm(cross(along, Z))
        front = cross(side, along)
        # Widest in the middle, a point at both ends.
        wide = 1.7 * math.sin(math.pi * (0.04 + 0.92 * i / steps)) ** 0.8 * rng.uniform(0.55, 1.15)
        for j in range(sides):
            a = (2 * j / (sides - 1) - 1) * wide
            vertices.append(add(p, add(mul(front, r * math.cos(a)), mul(side, r * math.sin(a)))))
            colours.append(tint(rng, (0.72, 0.70, 0.66), 0.35))
    faces = [(i * sides + j, i * sides + j + 1, (i + 1) * sides + j + 1, (i + 1) * sides + j) for i in range(steps) for j in range(sides - 1)]
    part.add(vertices, faces, colours, True)


def _wedge(batch, rng):
    """The iron bar through the wheel, and the wire that ties it to the rim and to the column and the rim to
    the head of the column. The rim can slip through the loops as far as the jerk needs."""
    iron, wire = batch.part("Wedge", "iron"), batch.part("Wedge", "small_things_steel")
    steps = 14
    line = [_bar_at(lerp(BAR_LOW, BAR_HIGH - 0.05, i / steps)) for i in range(steps + 1)]
    tube(iron, line, BAR_R, 8, [tint(rng, (0.62, 0.6, 0.58), 0.2) for _ in range((steps + 1) * 8)])
    # The upper end is forged flat, like that of a crowbar.
    along = norm(sub(line[-1], line[-2]))
    beam(iron, sub(line[-1], mul(along, 0.004)), add(line[-1], mul(along, 0.055)), 0.040, 0.014, (0.66, 0.64, 0.62), 0.004, Z)
    grey = (0.62, 0.58, 0.52)

    # Round the rim and the bar where the bar passes behind the rim.
    low = min((_bar_at(BAR_LOW + 0.001 * i) for i in range(200)), key=lambda p: abs(math.dist(p[:2], HUB[:2]) - RIM))
    out = norm((low[0] - HUB[0], low[1] - HUB[1], 0.0))
    windings(wire, rng, (low[0], low[1], HUB[2]), out, Z, [(0.0, 0.0, THICK), (0.0, low[2] - HUB[2], BAR_R)], 13, WIRE, 0.0050, grey)
    # Round the bar and the column, above the end of the bar.
    y = BAR_LOW + 0.035
    p = _bar_at(y)
    windings(wire, rng, (0.0, y, 0.0), Z, X, [(0.0, 0.0, _column_radius(y)), (p[2], p[0], BAR_R)], 13, WIRE, 0.0050, grey)
    # From the rim on both sides to the neck of the column.
    neck_y, neck = 1.138, 0.046
    windings(wire, rng, (0.0, neck_y, 0.0), Z, X, [(0.0, 0.0, neck)], 8, WIRE, 0.0050, grey)
    for turn in (math.radians(151), math.radians(22)):
        out = (math.cos(turn), math.sin(turn), 0.0)
        at = add(HUB, mul(out, RIM))
        windings(wire, rng, at, out, Z, [(0.0, 0.0, THICK)], 9, WIRE, 0.0050, grey)
        start = add(at, (-0.012 * out[0], -0.012 * out[1], -RIM_Z - 0.001))
        end = (math.copysign(neck * 0.92, out[0]), neck_y, neck * 0.4)
        _twisted(wire, start, end, WIRE, rng, grey)


def _twisted(part, start, end, wire, rng, colour):
    """Two wires twisted round each other and drawn tight."""
    way = sub(end, start)
    long = math.sqrt(sum(c * c for c in way))
    u = norm(cross(way, Y))
    v = norm(cross(way, u))
    steps = max(8, round(long / 0.012))
    for phase in (0.0, math.pi):
        points = []
        for i in range(steps + 1):
            t = i / steps
            a = phase + t * long / 0.05 * math.tau
            r = wire * (1.05 + 2.2 * (2 * t - 1) ** 6)
            points.append(add(add(start, mul(way, t)), add(mul(u, r * math.cos(a)), mul(v, r * math.sin(a)))))
        tube(part, points, wire, 3, [tint(rng, colour, 0.2) for _ in range(len(points) * 3)])
