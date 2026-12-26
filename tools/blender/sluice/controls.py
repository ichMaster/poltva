"""What gate_control.gd moves or repeats: the three leaves, the two wheels of the gears, the stand with
its hand wheel, and the plates. Each has its origin where the script puts it, not in the level."""

import math

from props.geo import Frame, add, beam, box, lerp, mix, shade, tint, tube

from . import numbers
from .gates import spur_place
from .shapes import CAST, OAK, RUSTY, SLIME, X, Y, Z, bolt, gear, rivet, rough, timber, turned

HERE = Frame((0.0, 0.0, 0.0))
PLATE_W, PLATE_H = 0.34, 0.5     # PLATE_SIZE in gate_control.gd
MARGIN = numbers.GATE["PLATE_MARGIN_M"]
MARK = (0.17, 0.16, 0.15)        # black paint


def build(batch, rng):
    for gate in numbers.GATES:
        _leaf(batch, rng, gate)
        _plate(batch, rng, gate)
    radius, teeth = numbers.GATE["PINION_RADIUS_M"], round(numbers.GATE["PINION_TEETH"])
    gear(batch.part("Pinion", "iron"), teeth, radius, 0.14, (0.68, 0.65, 0.62))
    spur = round(numbers.GATE["SPUR_TEETH"])
    batch.set_origin("Spur", spur_place())
    # A tooth of the small wheel points at the big one, so there a gap of the big one has to be.
    gear(batch.part("Spur", "iron"), spur, radius * spur / teeth, 0.09, (0.64, 0.61, 0.58), 5,
         math.radians(-40) + math.pi / spur, spur_place())
    _stand(batch, rng)
    _hand_wheel(batch, rng)


def _leaf(batch, rng, gate):
    """Seven upright oak planks under iron bands, with a rack on the back that goes on above the top.
    The origin is the middle of the solid leaf."""
    block = numbers.works(f"Gates/Leaf{gate}")
    width, height, depth = block.size
    down_y = block.center[1]
    lift = numbers.GATE["leaf_lift_m"]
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
    # Bands across, clear of the plate, each bolted to every plank.
    plate_low, plate_high = y1 - 0.65 - PLATE_H * 1.08, y1 - 0.65 + PLATE_H * 1.08
    for y, h in ((y0 + 0.08, 0.15), (y0 + 0.75, 0.10), (y0 + 1.5, 0.10), (y0 + 2.25, 0.10), (y0 + 3.0, 0.10),
                 (y0 + 3.7, 0.10), (y1 - 0.075, 0.09)):
        assert not plate_low < y < plate_high, "a band would show through the plate"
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
    """A cast column bolted to the floor, with the bearing of the hand wheel and an arm for the plate."""
    part = batch.part("Stand", "sluice_works_cast")
    c = (0.95, 0.95, 0.92)
    box(part, HERE, (0, 0.012, 0), (0.23, 0.024, 0.23), shade(c, 0.85), 0.006)
    for x in (-0.09, 0.09):
        for z in (-0.09, 0.09):
            rivet(part, (x, 0.024, z), Y, 0.016, tint(rng, CAST, 0.1), 0.014)
    turned(part, (0, 0, 0), Y, [(0.10, 0.024), (0.095, 0.06), (0.074, 0.10), (0.070, 0.13), (0.078, 0.14), (0.078, 0.165), (0.062, 0.18),
                                (0.050, 0.78), (0.062, 0.80), (0.075, 0.84), (0.082, 0.95), (0.075, 1.06), (0.062, 1.10),
                                (0.046, 1.12), (0.040, 1.22), (0.0, 1.22)], 12, c)
    # Ribs between foot and column.
    for k in range(4):
        a = k * math.pi / 2
        d = (math.cos(a), 0, math.sin(a))
        beam(part, (d[0] * 0.10, 0.02, d[2] * 0.10), (d[0] * 0.05, 0.34, d[2] * 0.05), 0.03, 0.016, shade(c, 0.9), 0.0, (-d[2], 0, d[0]))
    # The bearing, through which the axle of the hand wheel comes out.
    turned(part, (0, 0.95, 0.03), Z, [(0.074, 0.0), (0.070, 0.045), (0.055, 0.05), (0.050, 0.075), (0.0, 0.075)], 12, shade(c, 1.05))
    turned(part, (0, 0.95, 0.09), Z, [(0.022, 0.0), (0.022, 0.09), (0.0, 0.09)], 10, tint(rng, CAST, 0.05))
    # An arm that carries the plate.
    beam(part, (0, 1.18, 0.0), (0, 1.70, 0.045), 0.05, 0.026, shade(c, 0.9), 0.005, Z)
    for y in (1.36, 1.64):
        beam(part, (-0.13, y, 0.053), (0.13, y, 0.053), 0.022, 0.034, shade(c, 0.85), 0.003)


def _hand_wheel(batch, rng):
    """A big cast wheel with five bent spokes and a handle, painted red where hands have left it.
    The origin is its middle, the axle runs along z."""
    red, wood = batch.part("HandWheel", "sluice_works_red"), batch.part("HandWheel", "wood")
    radius, thick = 0.252, 0.021
    n, m = 32, 7
    vertices, faces, colours = [], [], []
    for i in range(n):
        a = 2 * math.pi * i / n
        for j in range(m):
            b = 2 * math.pi * j / m
            r = radius + thick * math.cos(b)
            vertices.append((r * math.cos(a), r * math.sin(a), 0.92 * thick * math.sin(b)))
            # Polished by hands on the outside.
            colours.append(shade((1, 1, 1), 0.9 + 0.18 * rough(vertices[-1], 9.0)))
        k = (i + 1) % n
        faces += [(i * m + j, k * m + j, k * m + (j + 1) % m, i * m + (j + 1) % m) for j in range(m)]
    red.add(vertices, faces, colours, True)
    spokes = 5
    for s in range(spokes):
        a = 2 * math.pi * s / spokes + math.pi / 2 + math.pi / spokes
        points = []
        for i in range(6):
            t = i / 5
            r = lerp(0.03, radius - 0.008, t)
            turn = a + 0.32 * math.sin(math.pi * t) * (1 - 0.2 * t)
            points.append((r * math.cos(turn), r * math.sin(turn), -0.022 * math.sin(math.pi * t) * 0.6 + 0.004))
        tube(red, points, [0.021, 0.0175, 0.0145, 0.014, 0.0155, 0.02], 6, shade((1, 1, 1), 0.92), False)
    turned(red, (0, 0, -0.035), Z, [(0.046, 0.0), (0.052, 0.012), (0.052, 0.05), (0.040, 0.066), (0.0, 0.066)], 14, (0.95, 0.95, 0.95))
    # The nut and the key of the axle.
    bolt(red, (0, 0, 0.031), Z, 0.026, 0.026, (0.45, 0.45, 0.45))
    # A handle that turns on its pin.
    y = 0.235
    turned(red, (0, y, 0.012), Z, [(0.017, 0.0), (0.017, 0.022), (0.010, 0.024), (0.010, 0.034)], 8, (0.6, 0.6, 0.6))
    turned(wood, (0, y, 0.036), Z, [(0.0, 0.0), (0.015, 0.0), (0.021, 0.018), (0.0225, 0.05), (0.019, 0.085), (0.0175, 0.093), (0.012, 0.102), (0.0, 0.104)],
           12, (0.95, 0.82, 0.66))


def on_plate(height):
    """The height on the plate that stands for a height of the water, as in gate_control.gd."""
    low, high = numbers.LEVELS["Drought"] - MARGIN, numbers.LEVELS["Surge"] + MARGIN
    return ((height - low) / (high - low) - 0.5) * PLATE_H


def _plate(batch, rng, gate):
    """An enamel gauge in an iron frame: a white board with marks at the three levels of the water. The
    script lays the blue of the water on it, up to the level of this gate; the waves lie above that.
    The origin is the middle of the back."""
    name = f"Gauge{gate}"
    # Frame, marks and rust are one surface in three tints, because six of these plates are in view.
    board, dark = batch.part(name, "sluice_works_enamel"), batch.part(name, "rust")
    paint = rust = dark
    w, h = PLATE_W, PLATE_H
    box(dark, HERE, (0, 0, 0.006), (w, h, 0.012), (0.5, 0.48, 0.46))
    box(board, HERE, (0, 0, 0.0155), (w - 0.03, h - 0.03, 0.009), (1, 1, 1), 0.003)
    # A rolled iron edge.
    for a, b in (((-w / 2, -h / 2), (w / 2, -h / 2)), ((w / 2, -h / 2), (w / 2, h / 2)), ((w / 2, h / 2), (-w / 2, h / 2)),
                 ((-w / 2, h / 2), (-w / 2, -h / 2))):
        inset = 0.008
        p, q = ((k[0] - math.copysign(inset, k[0]), k[1] - math.copysign(inset, k[1]), 0.018) for k in (a, b))
        beam(dark, p, q, 0.017, 0.016, (0.55, 0.52, 0.5))
    inner = w - 0.04
    left = -inner / 2
    for state, level in numbers.LEVELS.items():
        y = on_plate(level)
        own = state == gate
        # The level of this gate goes across the whole plate and has a pointer.
        length = inner if own else inner * 0.30
        _mark(paint, y, left, length, 0.018 if own else 0.014)
        if own:
            v = [(left + 0.002, y - 0.026, 0.0345), (left + 0.05, y, 0.0345), (left + 0.002, y + 0.026, 0.0345)]
            paint.add(v, [(0, 1, 2)], MARK)
    # Finer marks between them, as on a gauge.
    for i in range(1, 12):
        y = lerp(-h / 2 + 0.02, h / 2 - 0.02, i / 12)
        if all(abs(y - on_plate(level)) > 0.014 for level in numbers.LEVELS.values()):
            _mark(paint, y, left, inner * 0.10, 0.006)
    # Waves in the blue.
    top = on_plate(numbers.LEVELS[gate])
    waves = batch.part(name, "sluice_works_enamel")
    y, row = top - 0.034, 0
    while y > -h / 2 + 0.028 and row < 5:
        count = 3
        for k in range(count):
            x = left + inner * 0.40 + (inner * 0.56) * (k + 0.5 + (0.28 if row % 2 else -0.05)) / count - 0.01
            points = [(x + dx, y + 0.0075 * math.cos(dx / 0.034 * math.pi)) for dx in (-0.034, -0.017, 0.0, 0.017, 0.034)]
            for (ax, ay), (bx, by) in zip(points, points[1:]):
                waves.add([(ax, ay - 0.0032, 0.0312), (bx, by - 0.0032, 0.0312), (bx, by + 0.0032, 0.0312), (ax, ay + 0.0032, 0.0312)],
                          [(0, 1, 2, 3)], (1, 1, 1))
        y -= 0.062
        row += 1
    # Screws, chipped enamel around them and rust that has run from there.
    for sx in (-1, 1):
        for sy in (-1, 1):
            x, y = sx * (w / 2 - 0.026), sy * (h / 2 - 0.026)
            rivet(dark, (x, y, 0.0335), Z, 0.0085, (0.8, 0.76, 0.7), 0.004)
            _chip(rust, rng, x, y, 0.017)
            if sy > 0:
                length = rng.uniform(0.03, 0.10)
                rust.add([(x - 0.004, y, 0.0333), (x + rng.uniform(-0.002, 0.002), y - length, 0.0333), (x + 0.004, y, 0.0333)], [(0, 1, 2)], (0.8, 0.62, 0.5))
    for i in range(4):
        edge = rng.random() < 0.5
        x = rng.choice((-1, 1)) * (w / 2 - 0.018) if edge else rng.uniform(-0.12, 0.12)
        y = rng.uniform(-0.2, 0.2) if edge else rng.choice((-1, 1)) * (h / 2 - 0.018)
        _chip(rust, rng, x, y, rng.uniform(0.007, 0.014))


def _mark(part, y, left, length, height):
    """A stroke of black paint on the board, before the blue that the script lays on it."""
    part.add([(left, y - height / 2, 0.034), (left + length, y - height / 2, 0.034), (left + length, y + height / 2, 0.034), (left, y + height / 2, 0.034)],
             [(0, 1, 2, 3)], MARK)


def _chip(part, rng, x, y, radius):
    n = 9
    ring = []
    for k in range(n):
        r = radius * rng.uniform(0.6, 1.2)
        px = min(max(x + r * math.cos(k * math.tau / n), -PLATE_W / 2 + 0.012), PLATE_W / 2 - 0.012)
        py = min(max(y + r * math.sin(k * math.tau / n), -PLATE_H / 2 + 0.012), PLATE_H / 2 - 0.012)
        ring.append((px, py, 0.0332))
    part.add(ring, [tuple(range(n))], tint(rng, (0.62, 0.5, 0.42), 0.2))
