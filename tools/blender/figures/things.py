"""What people carry: baskets, books, maps, tools, lanterns, bread and bowls."""

import math

import numpy as np
from mathutils import Matrix, Vector

from figures.body import grid_faces, limb_ring, only, ring
from figures.clothes import add_strip, trunk_weight
from figures.noise import noise
from figures.skeleton import GRIP, WARE, smooth

# The alpha of a colour below 0.92 makes a thing shine by itself, see shaders/figure.gdshader.
FLAME_GLOW = 0.0


def box(body, center, size, slot, weight, color, turn=None, *, round_=0.0):
    """A box; turn is a matrix around its centre. round_ takes that much off its edges."""
    x, y, z = (s / 2 for s in size)
    points, faces = [], []
    if round_ > 0.0 and body.is_close:
        # Three rings: the edges at both ends are cut.
        outline = [(x - round_, y), (x, y - round_), (x, -y + round_), (x - round_, -y), (-x + round_, -y), (-x, -y + round_),
                   (-x, y - round_), (-x + round_, y)]
        for depth, share in ((-z, round_), (-z + round_, 0.0), (z - round_, 0.0), (z, round_)):
            points += [Vector((px - math.copysign(share, px), py - math.copysign(share, py), depth)) for px, py in outline]
        faces = grid_faces(4, 8, True) + [tuple(range(7, -1, -1)), tuple(range(24, 32))]
        # The outline runs with the clock.
        faces = [f[::-1] for f in faces]
    else:
        points = [Vector((sx * x, sy * y, sz * z)) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
        faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    points = [Vector(center) + (turn @ p if turn else p) for p in points]
    body.add(points, faces, slot, weight, color)


def on_trunk(trunk, knots, count, gap=0.004):
    """A line on the clothes for strap() through knots of an angle and a height."""
    at = np.linspace(0, len(knots) - 1, count)
    angles, heights = (np.interp(at, range(len(knots)), [k[i] for k in knots]) for i in (0, 1))
    return list(zip(trunk.at(angles, heights, gap, True), trunk.normals(angles, heights)))


def strap(body, line, wide, slot, color, weight, *, thick=0.005):
    """A band through points with a normal at each: ((x, y, z), (nx, ny, nz))."""
    if body.is_far:
        return
    points = []
    for index, (p, n) in enumerate(line):
        p, n = Vector(p), Vector(n).normalized()
        before, after = Vector(line[max(index - 1, 0)][0]), Vector(line[min(index + 1, len(line) - 1)][0])
        across = (after - before).cross(n).normalized() * wide / 2
        points += [p - across, p - across * 0.9 + n * thick, p + across * 0.9 + n * thick, p + across]
    body.add(points, grid_faces(len(line), 4), slot, weight, color)


def add_basket(body, trunk):
    """A wicker basket on the back with a bundle in it, whose straps go over the trunk."""
    def level(y, w, d, power=2.8):
        return ring(y, w, d, d, 0.285, power)

    around = body.pick(28, 10, 5)
    rows = body.pick(15, 3, 2)
    levels = []
    for i in range(rows):
        t = i / (rows - 1)
        levels.append(level(0.98 + 0.42 * t, 0.112 + 0.068 * t ** 0.8, 0.078 + 0.046 * t ** 0.8))
    weave = (lambda t, a: 1.0 + 0.022 * math.cos(14 * a + math.pi * round(t * (rows - 1)))) if body.is_close else None
    shade = lambda p: tuple(c * (0.62 + 0.38 * smooth(0.98, 1.3, p.y)) for c in (1.0, 0.92, 0.74))
    body.loft(levels, around, "wood_dark", only("chest"), shade, end=False, shape=weave)
    if not body.is_far:
        rim = [level(1.385, 0.182, 0.126), level(1.398, 0.194, 0.138), level(1.414, 0.182, 0.126), level(1.36, 0.160, 0.104)]
        body.loft(rim, around, "wood_dark", only("chest"), (0.95, 0.85, 0.66), start=False, end=False)
        for side in (1, -1):
            # From the basket over the shoulder and under the arm back to it.
            knots = [(2.55, 1.375), (1.75, 1.428), (1.05, 1.415), (0.72, 1.350), (0.80, 1.255), (1.15, 1.180), (1.75, 1.130),
                     (2.45, 1.100)]
            line = on_trunk(trunk, [(side * angle, y) for angle, y in knots], body.pick(16, 8, 0))
            strap(body, line, 0.034, "wood_dark", (0.85, 0.72, 0.60), trunk_weight)
    bundle = [level(1.36, 0.150, 0.098, 2.0), level(1.42, 0.168, 0.114, 2.0), level(1.49, 0.150, 0.104, 2.0),
              level(1.54, 0.095, 0.066, 2.0), level(1.565, 0.030, 0.022, 2.0)]
    lumps = lambda t, a: 1.0 + 0.07 * math.sin(3 * a + 5 * t) + 0.04 * math.cos(9 * a + 3 * t) * (1 - t)
    body.loft(bundle if not body.is_far else bundle[1::2], body.pick(24, 8, 4), "laundry", only("chest"),
              lambda p: (0.80 * (0.5 + 0.5 * smooth(1.36, 1.5, p.y)),) * 3, start=False, shape=lumps)


def add_ledger(body):
    """A thick book in the left hand, with its back down along the leg."""
    tilt = Matrix.Rotation(math.radians(-8), 4, "X")
    hand = only("hand_l")
    center = Vector((-0.276, 0.790, -0.030))
    if body.is_far:
        box(body, center, (0.052, 0.250, 0.330), "wood_dark", hand, 1.0, tilt)
        return
    leather = (1.15, 0.72, 0.55)
    for x in (-0.0235, 0.0235):
        box(body, center + Vector((x, 0, 0)), (0.006, 0.262, 0.336), "wood_dark", hand, leather, tilt, round_=0.002)
    box(body, center + tilt @ Vector((0, 0.004, -0.006)), (0.041, 0.246, 0.316), "laundry", hand, (0.95, 0.88, 0.70), tilt)
    # The back of the book with its cords, and the corners of brass.
    points = []
    for y in (-0.131, 0.131):
        points += [center + tilt @ Vector((x, y, z))
                   for x, z in ((-0.0265, 0.150), (-0.020, 0.172), (0.0, 0.180), (0.020, 0.172), (0.0265, 0.150))]
    body.add(points, grid_faces(2, 5), "wood_dark", hand, leather)
    if not body.is_close:
        return
    for y in (-0.085, -0.030, 0.030, 0.085):
        cord = [limb_ring(center + tilt @ Vector((x, y, z)), (1, 0, 0), 0.0045)
                for x, z in ((-0.0265, 0.158), (-0.018, 0.175), (0.018, 0.175), (0.0265, 0.158))]
        body.loft(cord, 6, "wood_dark", hand, leather)
    for x in (-0.0275, 0.0275):
        for y in (-0.118, 0.118):
            box(body, center + tilt @ Vector((x, y, -0.152)), (0.004, 0.034, 0.034), "wood_dark", hand, (3.2, 2.7, 1.5), tilt,
                round_=0.001)


def add_maps(body, trunk):
    """A bag on the back whose strap goes round the trunk over the right shoulder, with rolled maps that stick
    out over the left one."""
    along = Vector((-0.42, 1.0, 0.10)).normalized()
    turn = Vector((0, 1, 0)).rotation_difference(along).to_matrix().to_4x4()
    center = Vector((0.030, 1.060, 0.200))
    back = only("chest")
    box(body, center, (0.235, 0.330, 0.105), "wood_dark", back, (1.25, 1.0, 0.80), turn, round_=0.018)
    if body.is_close:
        # The flap with its two straps.
        box(body, center + turn @ Vector((0, 0.095, 0.058)), (0.228, 0.150, 0.010), "wood_dark", back, (1.05, 0.82, 0.64), turn,
            round_=0.003)
        for x in (-0.062, 0.062):
            box(body, center + turn @ Vector((x, 0.020, 0.065)), (0.022, 0.110, 0.006), "wood_dark", back, (0.75, 0.60, 0.48), turn,
                round_=0.001)
            box(body, center + turn @ Vector((x, -0.010, 0.069)), (0.028, 0.022, 0.006), "wood_dark", back, (3.0, 2.6, 1.6), turn,
                round_=0.001)
    rolls = ((-0.035, 0.018, 0.60, 0.030, 0.98), (0.030, -0.014, 0.66, 0.026, 0.86), (0.075, 0.022, 0.52, 0.028, 0.92),
             (-0.078, -0.012, 0.48, 0.020, 0.80))
    for x, z, length, radius, shade in rolls if body.is_close else rolls[:3] if not body.is_far else rolls[:2]:
        start = center + turn @ Vector((x, 0.10, z))
        lean = (along + Vector((0.10 * x, 0, 0.6 * z))).normalized()
        end = length - 0.10
        paper = (shade, shade * 0.92, shade * 0.74)
        rings = [limb_ring(start, lean, radius), limb_ring(start + lean * end, lean, radius),
                 limb_ring(start + lean * end, lean, radius * 0.82), limb_ring(start + lean * (end - 0.004), lean, radius * 0.80)]
        spiral = lambda t, a: 1.0 + (0.06 * a / (2 * math.pi) if t > 0 else 0.0)
        body.loft(rings if body.is_close else rings[:2], body.pick(14, 7, 4), "laundry", back, paper, start=False, end=False,
                  shape=spiral)
        if body.is_close:
            # The next layer of the roll, dark between them.
            body.loft([limb_ring(start + lean * (end - 0.004), lean, radius * 0.86),
                       limb_ring(start + lean * (end - 0.030), lean, radius * 0.72)], 14, "laundry", back, (0.20, 0.18, 0.14),
                       start=False)
            body.loft([limb_ring(start + lean * (end - 0.030), lean, radius * 0.55),
                       limb_ring(start + lean * (end - 0.002), lean, radius * 0.55),
                       limb_ring(start + lean * (end - 0.012), lean, radius * 0.38)], 12, "laundry", back,
                       tuple(0.85 * c for c in paper), start=False)
            band = start + lean * (0.10 + 0.4 * end)
            body.loft([limb_ring(band - lean * 0.006, lean, radius * 1.02), limb_ring(band, lean, radius * 1.10),
                       limb_ring(band + lean * 0.006, lean, radius * 1.02)], 14, "laundry", back, (0.62, 0.30, 0.24), start=False,
                       end=False)
    if not body.is_far:
        knots = [(2.40, 0.930), (1.55, 1.020), (0.80, 1.120), (0.15, 1.225), (-0.55, 1.335), (-1.20, 1.410), (-2.00, 1.415),
                 (-2.75, 1.270)]
        strap(body, on_trunk(trunk, knots, body.pick(20, 9, 0)), 0.036, "wood_dark", (1.1, 0.86, 0.66), trunk_weight)


def add_sticking_maps(body, trunk):
    """More rolled maps: two in the pockets on the chest, two in the belt."""
    if not body.is_close:
        return
    for angle, y, length, radius, lean, shade in ((0.52, 1.265, 0.150, 0.0125, 0.16, 0.94), (-0.60, 1.275, 0.125, 0.0105, -0.10, 0.84),
                                                  (0.95, 1.010, 0.230, 0.0150, 0.30, 0.90), (1.16, 1.000, 0.190, 0.0125, 0.42, 0.80)):
        (place,), (weight,) = trunk.on_net(angle, y)
        out = Vector(trunk.normals(angle, y)[0])
        along = (Vector((0, 1, 0)) + Vector((math.cos(angle), 0, math.sin(angle))) * lean + out * 0.10).normalized()
        start = Vector(place) + out * (radius + 0.004) - along * 0.03
        end = start + along * length
        paper = (shade, shade * 0.92, shade * 0.74)
        body.loft([limb_ring(start, along, radius), limb_ring(end, along, radius * 1.04), limb_ring(end, along, radius * 0.70),
                   limb_ring(end - along * 0.012, along, radius * 0.62)], 10, "laundry", lambda p, w=weight: w, paper, start=False)


def add_leather_apron(body, trunk, *, hem=0.45, bib=1.335):
    """The apron of the Masons from the chest to the knees, with a strap over the neck and a pocket."""
    color = (0.60, 0.41, 0.27)
    worn = lambda p: 0.55 + 0.45 * smooth(hem, hem + 0.30, p[1]) - 0.10 * float(noise(np.array([p[:3]]) * 9.0, 3)[0])
    if body.is_far:
        skirt = [ring(y, 0.200, f, 0.0) for y, f in ((hem, 0.190), (0.9, 0.172), (bib, 0.158))]
        points = [(x, r["c"].y, -r["front"] * (1.0 if x == 0 else 0.72)) for r in skirt for x in (-0.17, 0.0, 0.17)]
        body.add(points, [f[::-1] for f in grid_faces(3, 3)], "laundry", trunk_weight)
        return
    slot = "laundry"
    # Between the few points of the "near" body the jacket comes closer.
    gap = 0.014 if body.is_close else 0.020
    add_strip(body, trunk, slot, color, ((-1.02, 1.02), (-0.98, 0.98), 0.735, 1.045), gap=gap, columns=body.pick(14, 7, 0),
              rows=body.pick(9, 4, 0), shade=worn)
    # The lower half is sewn on and hangs before the legs.
    columns, rows = body.pick((16, 9), (7, 4), (0, 0))
    points, normals = [], []
    for v in np.linspace(0, 1, rows):
        y = hem + (0.790 - hem) * v
        for u in np.linspace(-1, 1, columns):
            wave = 0.010 * math.cos(6 * u + 0.8) * (1 - v)
            angle = u * (0.98 + 0.04 * (1 - v))
            top = trunk.at(angle, max(y, trunk.low + 0.005), gap + 0.0035)[0]
            points.append((top[0] * (1.0 - 0.03 * (1 - v)), y - 0.012 * math.cos(2 * u) * (1 - v), top[2] - 0.004 * (1 - v) - wave))
            normals.append((math.sin(angle), 0.0, -math.cos(angle)))
    shades = [[c * worn(p) for c in color] for p in points]
    body.add(points, [f[::-1] for f in grid_faces(rows, columns)], slot, trunk_weight, np.array(shades), normals=normals,
             places=[(p[0], p[1]) for p in points])
    body.add([(x, y, z + 0.004) for x, y, z in points], grid_faces(rows, columns), slot, trunk_weight,
             tuple(0.4 * c for c in color))
    add_strip(body, trunk, slot, color, ((-0.74, 0.74), (-0.52, 0.52), 1.035, bib), gap=gap, columns=body.pick(9, 4, 0),
              rows=body.pick(8, 3, 0), shade=worn)
    if body.is_close:
        add_strip(body, trunk, slot, tuple(0.85 * c for c in color), ((-0.36, 0.36), (-0.36, 0.36), 0.80, 0.965), gap=0.020,
                  columns=6, rows=5, shade=worn)
        for side in (1, -1):
            add_strip(body, trunk, "wood_dark", (1.0, 0.72, 0.5),
                      ((side * 0.44 - 0.09, side * 0.44 + 0.09), (side * 0.86 - 0.12, side * 0.86 + 0.12), bib - 0.03, 1.444),
                      gap=0.012, columns=2, rows=6)


def add_hammer(body):
    """A mason's hammer that hangs in a loop at the belt behind the right hip."""
    hangs = only("pelvis")
    handle = [limb_ring((0.222, y, 0.085), (0, -1, 0), r, r * 0.8)
              for y, r in ((1.09, 0.013), (0.95, 0.0125), (0.80, 0.015), (0.68, 0.018), (0.64, 0.016))]
    body.loft(handle if body.is_close else handle[::4], body.pick(10, 5, 3), "wood_dark", hangs, (2.6, 1.9, 1.25))
    iron = (1.25, 1.35, 1.5)
    box(body, (0.222, 1.105, 0.060), (0.046, 0.046, 0.11), "wood_dark", hangs, iron, round_=0.007)
    if body.is_far:
        return
    # The other end is a chisel.
    points = [(0.222 + sx * w, 1.105 + sy * h, z) for z, w, h in ((0.112, 0.021, 0.021), (0.205, 0.023, 0.004))
              for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    body.add(points, grid_faces(2, 4, True) + [(4, 5, 6, 7)], "wood_dark", hangs, iron)
    body.loft([limb_ring((0.222, 1.045, 0.085), (0, 1, 0), 0.020), limb_ring((0.222, 1.070, 0.085), (0, 1, 0), 0.021)],
              body.pick(10, 6, 0), "wood_dark", hangs, (0.9, 0.7, 0.5), start=False, end=False)


def add_lantern(body):
    """An iron lantern with a flame behind glass, which hangs from the left hand."""
    x, z = GRIP.x, GRIP.z
    hangs = only("lantern")

    def level(y, r, power=2.0):
        section = ring(y, r, r, r, z, power)
        section["c"].x = x
        return section

    sides = body.pick(16, 8, 4)
    top = GRIP.y - 0.085
    iron = (1.1, 1.1, 1.15)
    roof = [level(top, 0.070), level(top + 0.004, 0.072), level(top + 0.028, 0.052), level(top + 0.034, 0.036),
            level(top + 0.052, 0.034), level(top + 0.058, 0.040), level(top + 0.068, 0.014)]
    body.loft(roof if body.is_close else roof[0::3], sides, "wood_dark", hangs, iron)
    body.loft([level(top - 0.180, 0.068), level(top - 0.176, 0.072), level(top - 0.160, 0.072),
               level(top - 0.155, 0.066)][::1 if body.is_close else 3], sides, "wood_dark", hangs, iron)
    glow = lambda p: (1.0, 0.72 + 0.12 * smooth(top - 0.02, top - 0.12, p.y), 0.36, FLAME_GLOW + 0.5 * smooth(top - 0.05, top, p.y))
    body.loft([level(top - 0.155, 0.048), level(top - 0.110, 0.056), level(top - 0.060, 0.055),
               level(top, 0.044)][::1 if body.is_close else 3], sides, "laundry", hangs, glow, start=False, end=False)
    if body.is_far:
        return
    for turn in range(4):
        a = math.pi * (0.25 + 0.5 * turn)
        px, pz = x + 0.064 * math.cos(a), z + 0.064 * math.sin(a)
        body.loft([limb_ring((px, top - 0.16, pz), (0, 1, 0), 0.0045), limb_ring((px, top + 0.004, pz), (0, 1, 0), 0.0045)],
                  body.pick(6, 3, 0), "wood_dark", hangs, iron, start=False, end=False)
    if body.is_close:
        wire = [limb_ring((x + 0.062 * math.cos(a), top - 0.080, z + 0.062 * math.sin(a)), (-math.sin(a), 0, math.cos(a)),
                          0.0025) for a in (2 * math.pi * i / 16 for i in range(17))]
        body.loft(wire, 5, "wood_dark", hangs, iron, start=False, end=False)
    handle = [(x + 0.045 * math.cos(a), top + 0.040 + 0.050 * math.sin(a), z) for a in (math.pi * i / 8 for i in range(9))]
    body.loft([limb_ring(c, (-math.sin(math.pi * i / 8), math.cos(math.pi * i / 8), 0), 0.004, up=Vector((0, 0, 1)))
               for i, c in enumerate(handle)], body.pick(6, 3, 0), "wood_dark", hangs, iron, start=False, end=False)


def add_food(body):
    """What the right palm carries, bread or goods in a cloth, and a bowl for the left hand. Clips that
    do not need them make them as small as a point."""
    if body.is_far:
        return
    around, rows = body.pick((16, 7), (6, 3), (0, 0))
    points, shades = [], []
    for i in range(rows):
        b = math.pi * (i / (rows - 1) - 0.5)
        for k in range(around):
            a = 2 * math.pi * k / around
            lump = 1.0 + 0.05 * math.cos(3 * a + 2 * b) + 0.03 * math.cos(5 * a)
            points.append(WARE + Vector((0.055 * math.cos(b) * math.cos(a) * lump, 0.034 * math.sin(b) * (1.0 if b > 0 else 0.6),
                                         0.083 * math.cos(b) * math.sin(a) * lump)))
            cut = 0.75 + 0.35 * max(0.0, math.cos(4 * a)) * smooth(0.2, 0.9, math.sin(b))
            shades.append((0.98 * cut, 0.70 * cut, 0.42 * cut))
    body.add(points, [f[::-1] for f in grid_faces(rows, around, True)], "laundry", only("ware"), np.array(shades), group="ware")

    def level(y, r):
        section = ring(GRIP.y + y, r, r, r, GRIP.z, 2.0)
        section["c"].x = GRIP.x
        return section

    clay = (0.95, 0.62, 0.42)
    outside = [level(-0.030, 0.034), level(-0.026, 0.042), level(-0.005, 0.066), level(0.022, 0.078), level(0.028, 0.079),
               level(0.026, 0.074), level(0.004, 0.062)]
    body.loft(outside if body.is_close else [outside[0], outside[3], outside[6]], body.pick(20, 8, 0), "laundry", only("bowl"),
              clay, end=False, group="bowl")
    body.loft([level(0.006, 0.066), level(0.008, 0.030)], body.pick(20, 8, 0), "laundry", only("bowl"), (0.62, 0.44, 0.24),
              start=False, group="bowl")


def add_map_in_hand(body):
    """A rolled map across the right palm, for clips that offer something."""
    if body.is_far:
        return
    center, along, radius, half = WARE + Vector((0.024, 0.0, 0.0)), Vector((0.0, 0.12, -1.0)).normalized(), 0.021, 0.155
    paper = (0.96, 0.88, 0.71)
    ends = [limb_ring(center - along * half, along, radius), limb_ring(center + along * half, along, radius)]
    body.loft(ends, body.pick(14, 7, 0), "laundry", only("ware"), paper, start=not body.is_close, end=not body.is_close, group="ware",
              shape=lambda t, a: 1.0 + 0.06 * a / (2 * math.pi))
    if not body.is_close:
        return
    for way in (-1, 1):
        # The next layer of the roll, dark between the two.
        edge = center + along * half * way
        inwards = -along * way
        for rings, color in ((((0.0, 1.00), (0.003, 0.84), (0.026, 0.72)), (0.20, 0.18, 0.14)),
                             (((0.026, 0.55), (0.002, 0.55), (0.012, 0.38)), tuple(0.85 * c for c in paper))):
            loops = [limb_ring(edge + inwards * deep, along * way, radius * share) for deep, share in rings]
            body.loft(loops, 14, "laundry", only("ware"), color, start=False, end=color[0] > 0.5, group="ware")
    body.loft([limb_ring(center + along * z, along, radius * r) for z, r in ((-0.006, 1.04), (0.0, 1.11), (0.006, 1.04))],
              14, "laundry", only("ware"), (0.62, 0.30, 0.24), start=False, end=False, group="ware")
