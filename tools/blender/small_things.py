"""The small things that the player looks at from half a metre: sealed tubes of matches, a spare
harpoon, the board of maps, rungs, ladders and the lids over the stairs, and what glows in the
stoves. Every object is a thing of its own around its own origin; level/small_thing.gd shows one
of them by its name."""

import math
import pathlib
import random
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import bpy  # noqa: E402
import common  # noqa: E402
from props import cloth, furniture as fu  # noqa: E402
from props.geo import Batch, Frame, add, beam, box, grid, lathe, lerp, mix, shade, smoothstep, spread, tint, tube  # noqa: E402
from props.marks import GLYPHS, WIDTH  # noqa: E402

HERE = Frame((0.0, 0.0, 0.0))
TAU = math.tau

TIN = (0.96, 0.90, 0.78)
PAPER = (0.98, 0.94, 0.84)
WAX = (0.95, 0.90, 0.88)
CORD = (0.86, 0.78, 0.62)
STEEL = (0.92, 0.93, 0.96)
FORGED = (0.74, 0.62, 0.54)
RAG = (0.60, 0.47, 0.34)
PENCIL = (0.24, 0.20, 0.18)
RED = (0.74, 0.16, 0.10)
BLUE = (0.20, 0.38, 0.62)
WASH = (0.56, 0.70, 0.78)
BRICK = (0.66, 0.36, 0.22)


def ring_points(axis_x, radius, count, start=0.0, turns=1.0, cy=0.0, cz=0.0):
    """Points of a circle around the x axis."""
    return [(axis_x, cy + radius * math.cos(start + TAU * turns * i / count),
             cz + radius * math.sin(start + TAU * turns * i / count)) for i in range(count + 1)]


# --- Matches ------------------------------------------------------------------------------


def match_tube(batch):
    """A tin tube along x with a paper label, a cork and red wax over it. It lies on the ground."""
    name, r, rng = "MatchTube", 0.0215, random.Random(11)
    tin, paper = batch.part(name, "small_things_tin"), batch.part(name, "paper")
    wax, paint, cord = (batch.part(name, m) for m in ("small_things_wax", "paint", "rope"))
    y = r + 0.0012
    sides = 18

    def round_bar(part, stations, colour, smooth=True, count=sides):
        tube(part, [(x, y, 0.0) for x, _ in stations], [k for _, k in stations], count, colour, smooth=smooth)
    # A dent on one side: somebody has stepped on it.
    round_bar(tin, [(-0.0635, r), (-0.02, r), (0.02, r * 0.985), (0.050, r)], TIN)
    for x in (-0.0635, 0.050):
        # The rolled rims.
        round_bar(tin, [(x - 0.0022, r * 0.97), (x - 0.0012, r + 0.0011), (x + 0.0012, r + 0.0011), (x + 0.0022, r * 0.97)], shade(TIN, 0.9))
    round_bar(tin, [(-0.0640, r * 0.55), (-0.0632, r * 0.6)], shade(TIN, 0.8))
    # The soldered seam runs along the back.
    beam(tin, (-0.061, y + r * 0.55, -r * 0.84), (0.048, y + r * 0.55, -r * 0.84), 0.0036, 0.0011, shade(TIN, 0.62), up=(0.0, 0.55, -0.84))

    # The label is glued around, one corner has come off.
    low, high = -0.047, 0.022
    around = 20
    loose = random.Random(5)

    def label(u, v):
        a = -0.35 + v * (TAU * 0.97)
        lift = 0.0006 + 0.0065 * smoothstep(0.90, 1.0, v) * smoothstep(0.35, 1.0, u)
        x = lerp(low, high, u) + 0.0005 * math.sin(5 * a)
        stain = 0.80 + 0.20 * math.sin(3 * a + 4 * u) * math.sin(2 * a)
        colour = shade(PAPER, stain * loose.uniform(0.94, 1.0))
        if u in (0.0, 1.0):
            colour = shade(colour, 0.72)
        return (x, y + (r + lift) * math.sin(a), (r + lift) * math.cos(a)), colour
    grid(paper, label, spread(0.0, 1.0, 5), spread(1.0, 0.0, around))

    def ink(points, width, colour, turn=1.15):
        """Printed on the label: points are metres along the tube and around it."""
        k, vertices, faces = r + 0.0010, [], []
        dense = []
        for (x0, s0), (x1, s1) in zip(points, points[1:]):
            n = max(1, round(abs(s1 - s0) / 0.004))
            dense += [(lerp(x0, x1, i / n), lerp(s0, s1, i / n)) for i in range(n)]
        dense.append(points[-1])
        for i, (x, s) in enumerate(dense):
            a, b = dense[max(0, i - 1)], dense[min(len(dense) - 1, i + 1)]
            dx, ds = b[0] - a[0], b[1] - a[1]
            n = math.hypot(dx, ds) or 1.0
            for side in (-1, 1):
                px, ps = x - ds / n * side * width / 2, s + dx / n * side * width / 2
                angle = turn + ps / k
                vertices.append((px, y + k * math.sin(angle), k * math.cos(angle)))
        for i in range(len(dense) - 1):
            faces.append((2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1))
        paint.add(vertices, [face_out(vertices, f, (0.0, y, 0.0), (1.0, 0.0, 0.0)) for f in faces], colour)
    for x in (-0.043, 0.018):
        ink([(x, -0.045), (x, 0.045)], 0.0030, (0.50, 0.16, 0.10))
    # A match with its flame, and the number of matches inside.
    ink([(-0.030, 0.0), (-0.008, 0.0)], 0.0022, (0.42, 0.32, 0.20))
    ink([(-0.008, 0.0), (-0.0035, 0.0)], 0.0046, (0.50, 0.10, 0.07))
    ink([(-0.0005, 0.0), (0.0015, -0.0040), (0.0055, -0.0040), (0.0130, 0.0), (0.0055, 0.0040), (0.0015, 0.0040), (-0.0005, 0.0)], 0.0015, (0.70, 0.24, 0.08))
    for s in (-0.0115, -0.0145):
        ink([(-0.024, s), (-0.002, s)], 0.0008, PENCIL)

    # A cork, a turn of thread around its neck and the wax that somebody has dipped it into.
    round_bar(batch.part(name, "wood"), [(0.050, r * 0.80), (0.056, r * 0.82)], (0.86, 0.68, 0.48))
    drips = [0.55 + 0.45 * max(0.0, math.sin(2.1 * j + 0.6)) ** 3 for j in range(sides)]
    stations = [(0.0445, 1.035), (0.0500, 1.10), (0.0580, 1.06), (0.0650, 1.0), (0.0690, 0.82), (0.0702, 0.55)]
    vertices, colours, faces = [], [], []
    for i, (x, k) in enumerate(stations):
        for j in range(sides):
            a = TAU * j / sides
            back = 0.0135 * drips[j] if i == 0 else 0.004 * drips[j] if i == 1 else 0.0
            wobble = 1.0 + 0.030 * math.sin(3 * a + 1.3 * i) + rng.uniform(-0.012, 0.012)
            vertices.append((x - back, y + r * k * wobble * math.cos(a), r * k * wobble * math.sin(a)))
            colours.append(shade(WAX, 0.72 if i == 0 else rng.uniform(0.9, 1.0)))
    for i in range(len(stations) - 1):
        for j in range(sides):
            k = (j + 1) % sides
            faces.append((i * sides + j, i * sides + k, (i + 1) * sides + k, (i + 1) * sides + j))
    wax.add(vertices, faces, colours, True)
    # The seal pressed into the end: a rim around a hollow with a drop in it.
    seal = [(0.0702, 0.55), (0.0715, 0.50), (0.0715, 0.44), (0.0698, 0.38), (0.0698, 0.0)]
    end = len(wax.vertices)
    v = [(x, y + r * k * math.cos(TAU * j / sides), r * k * math.sin(TAU * j / sides)) for x, k in seal[:-1] for j in range(sides)]
    v.append((seal[-1][0], y, 0.0))
    f = [(i * sides + j, i * sides + (j + 1) % sides, (i + 1) * sides + (j + 1) % sides, (i + 1) * sides + j)
         for i in range(len(seal) - 2) for j in range(sides)]
    f += [((len(seal) - 2) * sides + j, (len(seal) - 2) * sides + (j + 1) % sides, len(v) - 1) for j in range(sides)]
    wax.add(v, f, [shade(WAX, 0.78 if i // sides >= 2 else 1.0) for i in range(len(v))], True)
    assert end > 0
    drop = [(0.0040, 0.0), (0.0022, 0.0042), (0.0, 0.0072), (-0.0022, 0.0042), (-0.0040, 0.0), (-0.0028, -0.0032), (0.0, -0.0044), (0.0028, -0.0032)]
    wax.add([(0.0711, y + b, a) for a, b in drop], [tuple(range(len(drop)))], shade(WAX, 1.0))
    turns = [(0.0425 + 0.0011 * i / 14, y + (r + 0.0019) * math.cos(TAU * i / 14), (r + 0.0019) * math.sin(TAU * i / 14)) for i in range(29)]
    tube(cord, turns, 0.0011, 4, shade(CORD, 0.7), caps=False)
    tube(cord, [turns[-1], (0.040, y + r + 0.004, 0.006), (0.030, y + r + 0.0015, 0.013), (0.016, y + r * 0.82, 0.0165)], 0.0009, 4, shade(CORD, 0.8))


def face_out(vertices, face, centre, axis):
    """The face, turned so that it looks away from a line through centre along axis."""
    a, b, c = (vertices[i] for i in face[:3])
    u, w = [b[k] - a[k] for k in range(3)], [c[k] - a[k] for k in range(3)]
    n = (u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0])
    away = [a[k] - centre[k] for k in range(3)]
    along = sum(away[k] * axis[k] for k in range(3))
    away = [away[k] - along * axis[k] for k in range(3)]
    return face if sum(n[k] * away[k] for k in range(3)) >= 0 else tuple(reversed(face))


# --- The spare harpoon --------------------------------------------------------------------


def harpoon(batch):
    """A forged harpoon along z with its point at -z. A strip of cloth is tied to it, so that whoever
    has lost it finds it again."""
    name, rng = "Harpoon", random.Random(23)
    steel, brass, cord = (batch.part(name, m) for m in ("small_things_steel", "brass", "rope"))
    shaft = [-0.205, -0.16, -0.08, 0.0, 0.08, 0.16, 0.262]
    tube(steel, [(0.0003 * math.sin(9 * z), 0.0003 * math.cos(7 * z), z) for z in shaft],
         [0.0100, 0.0092, 0.0090, 0.0092, 0.0089, 0.0091, 0.0090], 10,
         [shade(STEEL, rng.uniform(0.80, 0.98)) for z in shaft for _ in range(10)])
    # The head: a blade with a ridge on both sides, thick where the barbs turn in it.
    rows = [(-0.300, 0.0, 0.0), (-0.284, 0.0055, 0.0040), (-0.258, 0.0125, 0.0066), (-0.232, 0.0165, 0.0084), (-0.214, 0.0130, 0.0098), (-0.196, 0.0100, 0.0100)]
    v = [(0.0, 0.0, rows[0][0])]
    for z, w, t in rows[1:]:
        v += [(w, 0.0, z), (0.0, t, z), (-w, 0.0, z), (0.0, -t, z)]
    faces = [(0, 1 + (j + 1) % 4, 1 + j) for j in range(4)]
    for i in range(len(rows) - 2):
        for j in range(4):
            a, b = 1 + 4 * i + j, 1 + 4 * i + (j + 1) % 4
            faces.append((a, b, b + 4, a + 4))
    flat(steel, v, faces, lambda k: shade(STEEL, 1.0 if k < 8 else 0.86), (0.0, 0.0, 1.0))
    # Two barbs on a pin. They fold in when it goes in, and stand out when it is pulled.
    for side in (-1, 1):
        hinge, tip = (side * 0.0095, 0.0, -0.214), (side * 0.0405, 0.0015 * side, -0.136)
        middle = mix(hinge, tip, 0.45)
        for a, b, w0, w1 in ((hinge, middle, 0.0110, 0.0100), (middle, tip, 0.0100, 0.0012)):
            wedge(steel, a, b, w0, w1, 0.0042, shade(STEEL, 0.9))
        tube(steel, [(side * 0.0095, -0.0092, -0.214), (side * 0.0095, 0.0092, -0.214)], 0.0032, 7, shade(STEEL, 0.6), smooth=False)
    # The collar at the end with an eye for the line.
    for z0, z1, r in ((0.246, 0.292, 0.0142), (0.243, 0.249, 0.0162), (0.289, 0.296, 0.0162)):
        tube(brass, [(0.0, 0.0, z0), (0.0, 0.0, z1)], r, 14, (0.95, 0.84, 0.62), smooth=True)
    eye = [(0.0, 0.0158 + 0.0085 + 0.0085 * math.sin(k), 0.270 + 0.0085 * math.cos(k)) for k in spread(0.0, TAU, 10)]
    tube(brass, eye, 0.0021, 5, (0.9, 0.78, 0.56), caps=False)
    # The end of the torn line is whipped around the shaft.
    turns = [(0.0112 * math.cos(k), 0.0112 * math.sin(k), 0.196 + 0.0036 * k / TAU) for k in spread(0.0, 11 * TAU, 88)]
    tube(cord, turns, 0.0021, 4, shade(CORD, 0.78), caps=False)
    frayed = [(0.0, 0.0245, 0.2705), (0.004, 0.020, 0.262), (0.010, 0.013, 0.250), (0.0135, 0.004, 0.238)]
    tube(cord, frayed, 0.0024, 4, shade(CORD, 0.85))
    for k in range(4):
        a = 1.5 * k
        tube(cord, [frayed[0], (0.007 * math.cos(a), 0.0270 + 0.004 * math.sin(a), 0.284 + 0.004 * (k % 2))], [0.0013, 0.0005], 3, CORD)
    # The cloth: a knot and two torn ends.
    rag = batch.part(name, "laundry")
    lathe_z(rag, [(0.168, 0.0104), (0.1715, 0.0168), (0.178, 0.0205), (0.186, 0.0190), (0.1925, 0.0110)], 12, lambda i, j: shade(RAG, 0.70 + 0.3 * ((i + j) % 2)), rng)
    for (dx, dz), length, width, phase in (((-0.225, -0.974), 0.205, 0.052, 0.4), ((-0.80, -0.60), 0.115, 0.046, 2.0)):
        def strip(u, w, dx=dx, dz=dz, length=length, width=width, phase=phase):
            along = 0.008 + u * length
            half = width * (0.30 + 0.70 * smoothstep(0.0, 0.35, u)) * (w - 0.5)
            torn = 0.012 * math.sin(23 * w + phase) * u if u > 0.9 else 0.0
            wave = 0.0055 * math.sin(5.5 * u + phase) + 0.0040 * math.sin(9 * w + 4 * u + phase)
            y = lerp(-0.006, -0.0085, u) + wave * smoothstep(0.0, 0.3, u)
            x, z = -dx * (along + torn) + dz * half, -dz * (along + torn) - dx * half
            return (x, y, 0.180 - z), shade(RAG, 0.72 + 0.28 * math.sin(3 + 7 * w + 3 * u) ** 2)
        grid(rag, strip, spread(0.0, 1.0, 9), spread(0.0, 1.0, 5))


def flat(part, vertices, faces, colour_of, axis):
    """Adds faces with an edge between any two of them, all looking away from the line along axis."""
    for face in faces:
        corners = [vertices[i] for i in face]
        part.add(corners, [face_out(corners, tuple(range(len(face))), (0.0, 0.0, 0.0), axis)], [colour_of(i) for i in face])


def wedge(part, a, b, w0, w1, thick, colour):
    """A flat piece in the xz plane that gets narrower from a to b."""
    dx, dz = b[0] - a[0], b[2] - a[2]
    n = math.hypot(dx, dz)
    sx, sz = -dz / n, dx / n
    v = [(p[0] + s * sx * w / 2, p[1] + t * thick / 2, p[2] + s * sz * w / 2)
         for p, w in ((a, w0), (b, w1)) for s, t in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    centre = tuple(sum(p[k] for p in v) / 8 for k in range(3))
    for face in ((0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
        corners = [v[i] for i in face]
        e, g = [[corners[i][k] - corners[0][k] for k in range(3)] for i in (1, 2)]
        n = (e[1] * g[2] - e[2] * g[1], e[2] * g[0] - e[0] * g[2], e[0] * g[1] - e[1] * g[0])
        out = sum(n[k] * (sum(c[k] for c in corners) / 4 - centre[k]) for k in range(3)) >= 0
        part.add(corners, [(0, 1, 2, 3) if out else (3, 2, 1, 0)], colour)


def lathe_z(part, profile, sides, colour, rng):
    """A lumpy body of rotation around the z axis. profile lists (z, radius)."""
    vertices, colours, faces = [], [], []
    for i, (z, r) in enumerate(profile):
        for j in range(sides):
            k = r * rng.uniform(0.88, 1.10)
            vertices.append((k * math.cos(TAU * j / sides), k * math.sin(TAU * j / sides), z))
            colours.append(colour(i, j))
    for i in range(len(profile) - 1):
        for j in range(sides):
            k = (j + 1) % sides
            faces.append((i * sides + j, i * sides + k, (i + 1) * sides + k, (i + 1) * sides + j))
    part.add(vertices, faces, colours, True)


# --- Rungs and ladders --------------------------------------------------------------------

# Width of the rungs in the model, and how far their middle stands from the wall. The solid form is
# in level/blocks/rungs.gd.
RUNG_WIDTH = 0.5
RUNG_FROM_WALL = 0.1


def rungs(batch):
    """Four iron rungs, each bent and eaten in its own way. The wall is at z = 0 and the middle of
    the bar at y = 0. About a hundred rungs are joined into sets without simpler forms for the
    distance, so every triangle here counts a hundred times."""
    for number in range(4):
        rng = random.Random(40 + number)
        iron = batch.part(f"Rung_{number + 1}", "iron")
        half, bent = RUNG_WIDTH / 2, (0.002, 0.007, 0.013, 0.004)[number]
        skew = (0.0, 0.006, -0.004, -0.009)[number]
        path, radii, tones = [], [], []

        def point(x, y, z, r, light, path=path, radii=radii, tones=tones):
            path.append((x, y, z))
            radii.append(r)
            tones.append(shade(FORGED, light))
        for side in (-1, 1):
            leg = [(0.012, 0.0168, 0.55), (0.070, 0.0135, 0.85), (0.090, 0.0136, 0.95)]
            for z, r, light in (leg if side < 0 else leg[::-1]):
                point(side * (half - (0.008 if z > 0.08 else 0.0)), side * skew, z, r * rng.uniform(0.96, 1.05), light)
            if side < 0:
                for x in (-0.222, -0.085, 0.085, 0.222):
                    dip = bent * (1 - (x / half) ** 2)
                    worn = 1.35 if abs(x) < 0.15 else 1.1
                    point(x, side * -skew * x / half - dip + rng.uniform(-0.0012, 0.0012), RUNG_FROM_WALL + rng.uniform(-0.0015, 0.0015),
                          0.0132 * rng.uniform(0.92, 1.06), worn)
        sides = 6
        tube(iron, path, radii, sides, [tones[i] for i in range(len(path)) for _ in range(sides)], caps=False)
        for side in (-1, 1):
            # Rust has pushed the mortar out around the leg.
            f = Frame((side * half, side * skew, 0.0))
            n = 7
            rim = [(0.034 * rng.uniform(0.75, 1.25), TAU * j / n) for j in range(n)]
            v = [f(r * math.cos(a), r * math.sin(a), 0.0) for r, a in rim]
            v.append(f(0.0, 0.0, 0.020))
            iron.add(v, [(j, (j + 1) % n, n) for j in range(n)], [shade((0.62, 0.44, 0.34), 0.7)] * n + [(0.72, 0.46, 0.34)], True)


def rust_streaks():
    """What runs down the wall below one rung, in two forms. The colour carries how much of it is
    seen, so this is a mesh with an alpha and not a part of a Batch."""
    for number in range(2):
        rng = random.Random(61 + number)
        vertices, faces, alphas = [], [], []

        def strip(x, top, length, width, strength):
            # The strength changes evenly from the middle to the edge, so two columns are enough.
            columns, downward = 2, (0.0, 0.10, 0.36, 0.68, 1.0)
            start = len(vertices)
            lean, ph = rng.uniform(-0.02, 0.02), rng.uniform(0, 6)
            for t in downward:
                w = width * (1.0 - 0.55 * t) * (1 + 0.16 * math.sin(7 * t + ph))
                middle = x + lean * t + 0.006 * math.sin(9 * t + ph)
                for j in range(columns + 1):
                    s = 2 * j / columns - 1
                    vertices.append((middle + s * w / 2, top - length * t, 0.0))
                    fade = (1 - abs(s)) * smoothstep(0.0, 0.10, t) * (1 - smoothstep(0.35, 1.0, t))
                    alphas.append(strength * fade)
            for i in range(len(downward) - 1):
                for j in range(columns):
                    a = start + i * (columns + 1) + j
                    faces.append((a, a + columns + 1, a + columns + 2, a + 1))
        for side in (-1, 1):
            x = side * RUNG_WIDTH / 2
            strip(x, 0.045, rng.uniform(0.34, 0.60), 0.085, 1.0)
            strip(x + rng.uniform(-0.035, 0.035), 0.0, rng.uniform(0.18, 0.75), 0.034, 0.9)
        strip(rng.uniform(-0.12, 0.12), -0.02, 0.30, 0.05, 0.30)
        coloured(f"RustStreaks_{number + 1}", vertices, faces, "small_things_streaks", [(1.0, 1.0, 1.0, a) for a in alphas])


def coloured(name, vertices, faces, material_name, colours, smooth=True):
    """A mesh whose colours are numbers for a shader, with an alpha."""
    obj = common.mesh_object(name, vertices, faces, material_name, smooth)
    assert len(obj.data.vertices) == len(colours), f"{name}: Blender has dropped vertices"
    attribute = obj.data.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    attribute.data.foreach_set("color", [c for colour in colours for c in colour])
    obj.data.color_attributes.active_color = attribute


def ladder(batch):
    """Pieces of a wooden ladder: one metre of a pole, which level/blocks/rungs.gd stretches to its
    height, and two rungs."""
    rng = random.Random(83)
    wood = batch.part("LadderPole", "wood")
    c = (0.80, 0.72, 0.62)
    rows = spread(0.0, 1.0, 6)
    rings, colours, faces = [], [], []
    for i, t in enumerate(rows):
        w, d = 0.021 * rng.uniform(0.92, 1.05), 0.034 * rng.uniform(0.94, 1.05)
        x, z, cut = rng.uniform(-0.002, 0.002), rng.uniform(-0.003, 0.003), 0.007
        for a, b in ((-w, -d + cut), (-w + cut, -d), (w - cut, -d), (w, -d + cut), (w, d - cut), (w - cut, d), (-w + cut, d), (-w, d - cut)):
            rings.append((x + a, t, z + b))
            colours.append(shade(c, rng.uniform(0.82, 1.0)))
    n = 8
    for i in range(len(rows) - 1):
        for j in range(n):
            k = (j + 1) % n
            faces.append((i * n + j, (i + 1) * n + j, (i + 1) * n + k, i * n + k))
    faces += [tuple(range(n)), tuple(reversed(range((len(rows) - 1) * n, len(rows) * n)))]
    wood.add(rings, faces, colours)
    for number in (1, 2):
        part = batch.part(f"LadderRung_{number}", "wood")
        half, tone = RUNG_WIDTH / 2, shade((0.86, 0.80, 0.72), rng.uniform(0.85, 1.05))
        xs = (-half - 0.03, -half + 0.03, -0.09, 0.09, half - 0.03, half + 0.03)
        # Worn thin in the middle by the feet.
        radii = [0.015, 0.0195, 0.0175, 0.0168, 0.0195, 0.015]
        tube(part, [(x, 0.003 * math.sin(4 * x + number), 0.0) for x in xs], radii, 7, tone)
        nails = batch.part(f"LadderRung_{number}", "iron")
        for side in (-1, 1):
            tube(nails, [(side * (half - 0.002), 0.004, 0.033), (side * (half - 0.002), 0.004, 0.0372)], 0.0055, 6, shade(FORGED, 0.8), smooth=False)


# --- Lids over the stairs -----------------------------------------------------------------

LID_WIDTH, LID_LENGTH, LID_THICKNESS = 0.91, 1.21, 0.08


def lid(batch):
    """A lid of planks with iron hinges. The hinges are at z = 0, the free edge at +z, and the upper
    side at y = 0. level/lid.gd stretches it a little to its opening and turns it."""
    name, rng = "Lid", random.Random(97)
    wood, iron, cord = (batch.part(name, m) for m in ("wood", "iron", "rope"))
    width, thick = LID_WIDTH - 0.02, 0.040
    edges = [0.012]
    while edges[-1] < LID_LENGTH - 0.25:
        edges.append(edges[-1] + rng.uniform(0.155, 0.205))
    edges.append(LID_LENGTH - 0.010)
    for a, b in zip(edges, edges[1:]):
        c, top = tint(rng, rng.choice(fu.OLD_WOOD), 0.10), -rng.uniform(0.0, 0.003)
        ends = [width / 2 - rng.uniform(0.0, 0.008) for _ in range(2)]
        gap = rng.uniform(0.002, 0.004)
        box(wood, HERE, ((ends[1] - ends[0]) / 2, top - thick / 2, (a + b) / 2), (ends[0] + ends[1], thick, b - a - 2 * gap), c, 0.006)
        for x in (-0.29, 0.29):
            for z in (a + 0.045, b - 0.045):
                nail(iron, (x + rng.uniform(-0.05, 0.05), 0.0, z), rng)
    # Battens below, with a brace between them.
    under = -thick - 0.017
    c = tint(rng, fu.OLD_WOOD[3], 0.05)
    for x in (-0.29, 0.29):
        box(wood, HERE, (x, under, LID_LENGTH / 2), (0.105, 0.034, LID_LENGTH - 0.13), shade(c, rng.uniform(0.8, 0.95)), 0.006)
    beam(wood, (-0.225, under - 0.001, 0.17), (0.225, under - 0.001, LID_LENGTH - 0.17), 0.085, 0.030, shade(c, 0.85))
    for x in (-0.29, 0.29):
        # A strap across all planks, thinner and rounded toward its end, and the knuckles of the hinge.
        outline = [(-0.028, 0.0), (0.028, 0.0), (0.024, 0.55), (0.019, 0.92), (0.034, 0.965), (0.022, 1.005), (0.0, 1.030),
                   (-0.022, 1.005), (-0.034, 0.965), (-0.019, 0.92), (-0.024, 0.55)]
        n, tone = len(outline), tint(rng, FORGED, 0.06)
        v = [(x + a, y, z) for y in (0.0002, 0.0062) for a, z in outline]
        iron.add(v[n:], [tuple(reversed(range(n)))], tone)
        for j in range(n):
            k = (j + 1) % n
            iron.add([v[j], v[k], v[n + k], v[n + j]], [(3, 2, 1, 0)], shade(tone, 0.7))
        for z in (0.09, 0.33, 0.57, 0.81):
            lathe(iron, Frame((x, 0.0062, z)), [(0.0125, 0.0), (0.0095, 0.0042), (0.0, 0.0062)], 7, shade(tone, 1.15))
        for a, b in ((-0.030, -0.011), (-0.009, 0.009), (0.011, 0.030)):
            tube(iron, [(x + a, -0.004, 0.0), (x + b, -0.004, 0.0)], 0.0105, 8, shade(tone, 0.9))
    # A ring to pull it, in a plate, and the end of the rope that lets it down.
    ring_z = LID_LENGTH - 0.115
    box(iron, HERE, (0.0, 0.0015, ring_z), (0.075, 0.005, 0.105), shade(FORGED, 0.9), 0.0015)
    ring = [(0.042 * math.cos(k), 0.009 + 0.004 * math.sin(k / 2) ** 2, ring_z + 0.012 + 0.042 * math.sin(k)) for k in spread(0.0, TAU, 14)]
    tube(iron, ring, 0.0062, 6, shade(FORGED, 1.2), caps=False)
    tube(iron, [(-0.014, 0.004, ring_z - 0.028), (-0.009, 0.017, ring_z - 0.030), (0.009, 0.017, ring_z - 0.030), (0.014, 0.004, ring_z - 0.028)], 0.0045, 5, FORGED)
    knot = [(0.0, -0.036 - 0.016 * k, LID_LENGTH - 0.07 + 0.004 * math.sin(3 * k)) for k in range(4)]
    tube(cord, knot, [0.009, 0.009, 0.0165, 0.012], 6, shade(CORD, 0.75))


def nail(part, place, rng, size=0.0068):
    """The head of a forged nail on a floor."""
    r = size * rng.uniform(0.85, 1.15)
    lathe(part, Frame(place, rng.uniform(0, 1.5)), [(r, 0.0), (r * 0.72, 0.0024), (0.0, 0.0032)], 5, shade(FORGED, rng.uniform(0.55, 0.85)), False)


# --- The board of maps --------------------------------------------------------------------

BOARD_TILT, BOARD_Y = math.radians(24.0), 0.9
BOARD = (0.76, 0.48)


def on_board(x, y, z):
    """A place on the board, x to the right, y out of it and z toward the buyer, who stands at +z."""
    c, s = math.cos(BOARD_TILT), math.sin(BOARD_TILT)
    return (x, BOARD_Y + y * c - z * s, z * c + y * s)


class Sheet:
    """A sheet of paper on the board that can be drawn on. Its own coordinates go from the middle:
    x to the right and z toward the buyer, in metres."""

    COLUMNS, ROWS = 8, 6

    def __init__(self, batch, rng, place, turn, size, height, tone=1.0, curl=0.012):
        self.batch, self.rng, self.size = batch, rng, size
        self.place, self.height = place, height
        self.cos, self.sin = math.cos(turn), math.sin(turn)
        self.curls = [curl * rng.uniform(0.2, 1.0) for _ in range(4)]
        self.ph = rng.uniform(0, 6)
        w, d = size

        def paper(u, v):
            x, z = (u - 0.5) * w, (v - 0.5) * d
            ragged = 0.0014 * math.sin(31 * (u + v) + self.ph) if u in (0, 1) or v in (0, 1) else 0.0
            edge = min(u, 1 - u, v, 1 - v)
            stain = 0.90 + 0.10 * math.sin(4 * u + self.ph) * math.sin(5 * v + 2 * self.ph)
            fold = 0.90 if abs(u - 0.5) < 0.01 or abs(v - 0.5) < 0.01 else 1.0
            return self.at(x + ragged, z + ragged), shade(PAPER, tone * stain * fold * (0.80 if edge < 0.01 else 1.0))
        grid(batch.part("MapStand", "paper"), paper, spread(0.0, 1.0, self.COLUMNS), spread(0.0, 1.0, self.ROWS))

    def lift(self, x, z):
        """How high the paper is above the board here. Between the corners of its faces it is flat, and
        what is drawn has to follow the faces."""
        u, v = min(max(x / self.size[0] + 0.5, 0.0), 1.0) * self.COLUMNS, min(max(z / self.size[1] + 0.5, 0.0), 1.0) * self.ROWS
        i, j = min(int(u), self.COLUMNS - 1), min(int(v), self.ROWS - 1)
        a, b = ((lerp(self.wave(i / self.COLUMNS, k / self.ROWS), self.wave((i + 1) / self.COLUMNS, k / self.ROWS), u - i)) for k in (j, j + 1))
        return lerp(a, b, v - j)

    def wave(self, u, v):
        y = 0.0012 * math.sin(6 * u + self.ph) * math.sin(5 * v)
        for k, (a, b) in enumerate(((u, v), (1 - u, v), (u, 1 - v), (1 - u, 1 - v))):
            y += self.curls[k] * max(0.0, 1.0 - (a + b) / 0.38) ** 2
        return y + 0.0012

    def at(self, x, z, y=0.0):
        px, pz = self.place
        return on_board(px + x * self.cos + z * self.sin, self.height + self.lift(x, z) + y, pz - x * self.sin + z * self.cos)

    def draw(self, points, width, colour, closed=False):
        """A line by hand: a strip that follows the sheet."""
        part, rng = self.batch.part("MapStand", "paint"), self.rng
        if closed:
            points = [*points, points[0]]
        dense = []
        for (x0, z0), (x1, z1) in zip(points, points[1:]):
            n = max(1, round(math.hypot(x1 - x0, z1 - z0) / 0.016))
            dense += [(lerp(x0, x1, i / n) + rng.uniform(-0.0004, 0.0004), lerp(z0, z1, i / n) + rng.uniform(-0.0004, 0.0004)) for i in range(n)]
        dense.append(points[-1])
        vertices, faces = [], []
        for i, (x, z) in enumerate(dense):
            a, b = dense[max(0, i - 1)], dense[min(len(dense) - 1, i + 1)]
            dx, dz = b[0] - a[0], b[1] - a[1]
            n = math.hypot(dx, dz) or 1.0
            w = width / 2 * rng.uniform(0.75, 1.2)
            vertices += [self.at(x - dz / n * w, z + dx / n * w, 0.0011), self.at(x + dz / n * w, z - dx / n * w, 0.0011)]
        for i in range(len(dense) - 1):
            faces.append((2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1))
        part.add(vertices, faces, colour)

    def patch(self, x0, z0, x1, z1, colour, height):
        """A flat tone, such as the water."""
        def surface(u, v):
            return self.at(lerp(x0, x1, u), lerp(z0, z1, v), height), shade(colour, 0.92 + 0.08 * math.sin(9 * u + 5 * v))
        grid(self.batch.part("MapStand", "paint"), surface, spread(0.0, 1.0, 6), spread(0.0, 1.0, 2))

    def write(self, text, x, z, height, colour):
        """Capitals whose feet stand on z, from x to the right."""
        for letter in text:
            for line in GLYPHS.get(letter, []):
                self.draw([(x + px * height, z - py * height) for px, py in line], height * 0.15, colour)
            x += WIDTH.get(letter, 0.74) * height * (1.08 if letter != " " else 0.7)
        return x


# The plan that Yurchyk draws, as on the map that she gets: player/player_map_sheet.gd, 1200 x 720.
PLACES = {"tunnel": (55, 290, 270, 362), "footbridge": (270, 268, 382, 384), "hall": (430, 172, 750, 508), "bell": (268, 520, 394, 632),
          "passage": (792, 290, 940, 362), "sluice": (940, 220, 1130, 508), "walkway": (750, 432, 940, 472)}
CANAL = (270, 300, 1130, 352)
RED_WAYS = {
    "working": [[(72, 326), (270, 326), (444, 326)], [(446, 340), (456, 392), (552, 394)], [(600, 378), (600, 276)], [(466, 452), (724, 452)]],
    "drought": [[(72, 326), (444, 326)], [(566, 398), (578, 340), (784, 326)], [(800, 326), (960, 328), (1024, 428)], [(1072, 452), (740, 452)]],
    "surge": [[(1072, 452), (954, 452), (740, 452)], [(466, 452), (724, 452)], [(446, 464), (414, 502), (366, 556)]],
}


def plan(sheet, water, detail=True):
    """Draws the seven zones, the canal and the ways that are open in this water."""
    w, d = sheet.size[0] * 0.94, sheet.size[1] * 0.92

    def spot(x, y):
        return ((x / 1200 - 0.5) * w, (y / 720 - 0.5) * d)

    def rectangle(x0, y0, x1, y1):
        return [spot(x0, y0), spot(x1, y0), spot(x1, y1), spot(x0, y1)]
    (x0, z0), (x1, z1) = spot(*CANAL[:2]), spot(*CANAL[2:])
    if water == "surge":
        (hx0, hz0), (hx1, hz1) = spot(436, 180), spot(744, 500)
        sheet.patch(hx0, hz0, hx1, hz1, WASH, 0.0006)
    deep = {"drought": 0.35, "working": 0.8, "surge": 1.0}[water]
    middle = (z0 + z1) / 2
    sheet.patch(x0, lerp(middle, z0, deep), x1, lerp(middle, z1, deep), WASH, 0.0008)
    for place in PLACES.values():
        sheet.draw(rectangle(*place), 0.0013, PENCIL, closed=True)
    for z in (z0, z1):
        sheet.draw([(x0, z), (x1, z)], 0.0011, BLUE)
    for way in RED_WAYS[water]:
        sheet.draw([spot(*p) for p in way], 0.0022, RED)
        (ax, az), (bx, bz) = spot(*way[-2]), spot(*way[-1])
        a = math.atan2(bz - az, bx - ax)
        for turn in (2.6, -2.6):
            sheet.draw([(bx, bz), (bx + 0.008 * math.cos(a + turn), bz + 0.008 * math.sin(a + turn))], 0.0018, RED)
    if not detail:
        return
    # The bricks of the Masons, stairs, and the pools that a drought leaves.
    for k in range(4):
        y = 262 + 34 * k
        sheet.draw([spot(764, y), spot(792, y)], 0.0030, BRICK)
    for k in range(6):
        sheet.draw([spot(1040 + 12 * k, 430), spot(1040 + 12 * k, 474)], 0.0008, PENCIL)
    for x, y in ((834, 344), (898, 306), (1000, 326)):
        cx, cz = spot(x, y)
        sheet.draw([(cx + 0.006 * math.cos(k), cz + 0.0035 * math.sin(k)) for k in spread(0.0, TAU, 7)], 0.0010, BLUE)
    title = {"drought": "МАЛА ВОДА", "working": "ЗВИЧАЙНА ВОДА", "surge": "ВЕЛИКА ВОДА"}[water]
    sheet.write(title, *spot(130, 118), 0.0175, BLUE)
    for text, x, y, height in (("ЗАЛА", 500, 246, 0.0140), ("РИНОК", 462, 432, 0.0070), ("ШЛЮЗ", 984, 204, 0.0090), ("ДЗВІН", 270, 512, 0.0070)):
        sheet.write(text, *spot(x, y), height, PENCIL)


def map_stand(batch):
    """Yurchyk's board: a sloping top on four legs with maps for every water, and what he draws them
    with. The buyer stands at +z."""
    name, rng = "MapStand", random.Random(131)
    wood, iron, cord = (batch.part(name, m) for m in ("wood", "iron", "rope"))
    dark = wood
    c = fu.OLD_WOOD[3]
    kit = fu.Kit(batch, name)

    def board(center, size, colour, part=wood, chamfer=0.004):
        """A box whose sides follow the sloping top."""
        hx, hy, hz = (k / 2 for k in size)
        v, f = box_shape(center, (hx, hy, hz), chamfer)
        part.add([on_board(*p) for p in v], f, colour)
    # The top: three boards with gaps, a frame, a ledge for the pencils, so that nothing slides down.
    for k in range(3):
        d = BOARD[1] / 3
        board((rng.uniform(-0.004, 0.004), -0.011, (k - 1) * d), (BOARD[0], 0.022, d - 0.005), tint(rng, c, 0.09))
    board((0.0, 0.009, BOARD[1] / 2 + 0.010), (BOARD[0] + 0.02, 0.048, 0.020), shade(c, 0.8))
    for x in (-1, 1):
        board((x * 0.26, -0.034, 0.0), (0.050, 0.026, BOARD[1] - 0.05), shade(c, 0.7))
    # The legs, spread a little, with rails and a shelf.
    for x in (-1, 1):
        for z, top in ((0.155, on_board(0.0, -0.045, 0.165)[1]), (-0.155, on_board(0.0, -0.045, -0.165)[1])):
            beam(dark, (x * 0.315, 0.0, z * 1.12), (x * 0.285, top, z), 0.044, 0.044, tint(rng, (0.52, 0.42, 0.33), 0.08), 0.005)
        beam(dark, (x * 0.305, 0.27, -0.16), (x * 0.305, 0.27, 0.16), 0.022, 0.050, (0.46, 0.38, 0.30))
        nail_out(iron, (x * 0.329, 0.27, 0.165), x, rng)
        nail_out(iron, (x * 0.329, 0.27, -0.165), x, rng)
    for z in (-0.165, 0.165):
        beam(dark, (-0.32, 0.66, z), (0.32, 0.66, z), 0.022, 0.055, (0.48, 0.40, 0.31))
    for k in range(3):
        box(wood, HERE, (0.0, 0.303, -0.11 + 0.11 * k), (0.66, 0.018, 0.102), tint(rng, c, 0.1), 0.003)
    # Rolled maps on the shelf, tied with thread.
    paper, places = batch.part(name, "paper"), [(-0.13, 0.0), (-0.055, 0.0), (0.02, 0.0), (-0.092, 0.058), (-0.018, 0.058), (0.10, 0.0)]
    for k, (z, y) in enumerate(places):
        r, length, x = rng.uniform(0.026, 0.032), rng.uniform(0.40, 0.52), rng.uniform(-0.04, 0.04)
        turn = rng.uniform(-0.05, 0.05)
        ends = [(x + s * length / 2, 0.313 + y + r, z + s * turn * length / 2) for s in (-1, 1)]
        tone = shade(PAPER, rng.uniform(0.62, 0.82))
        tube(paper, ends, r, 12, tone, caps=False)
        tube(paper, ends[::-1], r * 0.93, 12, shade(tone, 0.45), caps=False)
        for s in (-1, 1):
            e = ends[(s + 1) // 2]
            spiral = [(e[0] + s * 0.0005, e[1] + r * (1 - 0.10 * i / 12) * math.cos(TAU * i / 12), e[2] + r * (1 - 0.10 * i / 12) * math.sin(TAU * i / 12)) for i in range(25)]
            tube(paper, [(p[0], e[1] + (p[1] - e[1]) * (1 - i / 30), e[2] + (p[2] - e[2]) * (1 - i / 30)) for i, p in enumerate(spiral)], 0.0011, 3, tone, caps=False)
        m = mix(ends[0], ends[1], 0.5)
        tube(cord, [(m[0] + 0.004 * math.sin(j), m[1] + (r + 0.0015) * math.cos(TAU * j / 10), m[2] + (r + 0.0015) * math.sin(TAU * j / 10)) for j in range(11)],
             0.0018, 4, shade(CORD, 0.8), caps=False)
    # The maps: older ones below, the one for today's water on top.
    for place, turn, size, height, water, tone in (
            ((-0.215, -0.045), 0.12, (0.270, 0.200), 0.0, "drought", 0.86),
            ((0.225, -0.055), -0.09, (0.270, 0.200), 0.0014, "surge", 0.90),
            ((0.015, 0.035), -0.03, (0.340, 0.250), 0.0040, "working", 1.0)):
        sheet = Sheet(batch, random.Random(int(1000 * size[0] + 100 * height)), place, turn, size, height, tone)
        plan(sheet, water)
        for x, z in ((-0.47, -0.45), (0.47, -0.45)):
            tack(batch.part(name, "small_things_tin"), sheet.at(x * size[0], z * size[1], 0.0006))
    # A stone and a knife hold the lower corners, a pencil lies in the ledge, another hangs on a string.
    stone = Frame(on_board(-0.125, 0.003, 0.145), 0.5)
    lathe(batch.part(name, "paint"), stone, [(0.024, 0.0), (0.033, 0.008), (0.029, 0.022), (0.012, 0.030), (0.0, 0.031)], 9, (0.34, 0.32, 0.29), squash=(1.0, 0.72))
    a, b, d = on_board(0.118, 0.010, 0.172), on_board(0.205, 0.010, 0.120), on_board(0.300, 0.008, 0.063)
    beam(batch.part(name, "small_things_tin"), b, d, 0.017, 0.0022, STEEL)
    tube(dark, [a, b], [0.0095, 0.0080], 7, (0.36, 0.22, 0.15))
    tube(batch.part(name, "small_things_tin"), [mix(a, b, 0.94), mix(a, b, 1.04)], 0.0098, 8, (0.9, 0.8, 0.6))
    for x0, x1, tone in ((-0.33, -0.215, (0.70, 0.20, 0.12)), (0.02, 0.15, (0.80, 0.66, 0.40)), (0.21, 0.29, (0.20, 0.34, 0.56))):
        z = BOARD[1] / 2 - 0.0065
        pencil(batch, on_board(x0, 0.0045, z), on_board(x1, 0.0045, z - 0.002), tone)
    string = [on_board(0.372, 0.004, -0.10), (0.402, BOARD_Y - 0.05, 0.02), (0.405, BOARD_Y - 0.20, 0.05), (0.398, BOARD_Y - 0.27, 0.055)]
    tube(cord, string, 0.0014, 4, shade(CORD, 0.9), caps=False)
    pencil(batch, string[-1], (0.395, BOARD_Y - 0.375, 0.058), (0.70, 0.20, 0.12))
    # Ink in a jar, and the bill at the front: a map costs matches.
    jar = Frame(on_board(0.335, 0.0, -0.175))
    lathe(batch.part(name, "paint"), jar, [(0.022, -0.012), (0.024, 0.020), (0.022, 0.034), (0.013, 0.042), (0.015, 0.050), (0.011, 0.050), (0.010, 0.040), (0.0, 0.040)], 12, (0.44, 0.27, 0.19))
    sign(batch, rng)
    # A tin where the buyers leave their matches.
    tin = Frame(on_board(-0.335, 0.0, -0.165), 0.3)
    lathe(batch.part(name, "small_things_tin"), tin, [(0.036, -0.016), (0.036, 0.040), (0.038, 0.042), (0.035, 0.042), (0.034, 0.0), (0.0, 0.0)], 14, TIN)
    for k in range(5):
        root = tin(0.016 * math.cos(2.3 * k), 0.004, 0.016 * math.sin(2.3 * k))
        head = tin(0.030 * math.cos(2.3 * k + 0.4), 0.056 + 0.003 * (k % 3), 0.030 * math.sin(2.3 * k + 0.4))
        beam(wood, root, head, 0.0022, 0.0022, (1.0, 0.92, 0.78))
        beam(batch.part(name, "paint"), mix(root, head, 0.93), mix(root, head, 1.04), 0.0034, 0.0034, (0.52, 0.12, 0.08))
    assert kit is not None


def box_shape(center, half, chamfer):
    """Corners and faces of a box in its own coordinates, with its long edges cut."""
    (cx, cy, cz), (hx, hy, hz), c = center, half, chamfer
    outline = [(-hz + c, -hy), (hz - c, -hy), (hz, -hy + c), (hz, hy - c), (hz - c, hy), (-hz + c, hy), (-hz, hy - c), (-hz, -hy + c)]
    n = len(outline)
    v = [(cx + s * hx, cy + y, cz + z) for s in (-1, 1) for z, y in outline]
    faces = [(j, (j + 1) % n, n + (j + 1) % n, n + j) for j in range(n)] + [tuple(reversed(range(n))), tuple(range(n, 2 * n))]
    # Which way round they look depends on nothing but the outline, so one test does for all.
    return v, [tuple(reversed(f)) for f in faces]


def nail_out(part, place, side, rng):
    """The head of a nail in the outer side of a leg."""
    x, y, z = place
    tube(part, [(x, y, z), (x + side * 0.003, y, z)], [0.006 * rng.uniform(0.9, 1.1), 0.0045], 6, shade(FORGED, 0.7), smooth=False)


def tack(part, place):
    lathe(part, Frame(place), [(0.0048, 0.0), (0.0040, 0.0020), (0.0, 0.0030)], 8, (0.95, 0.85, 0.6))


def pencil(batch, a, b, colour):
    """A pencil from its end a to its point b."""
    paint, wood = batch.part("MapStand", "paint"), batch.part("MapStand", "wood")
    neck, lead = mix(a, b, 0.86), mix(a, b, 0.96)
    tube(paint, [a, neck], 0.0036, 6, colour, smooth=False)
    tube(wood, [neck, lead], [0.0035, 0.0012], 6, (1.0, 0.88, 0.70), smooth=False)
    tube(paint, [lead, b], [0.0012, 0.0003], 5, PENCIL, smooth=False)


def sign(batch, rng):
    """A little board under the front edge: МАПИ."""
    part, paint = batch.part("MapStand", "wood"), batch.part("MapStand", "paint")
    y, z, w, h = 0.655, 0.196, 0.30, 0.095
    box(part, HERE, (0.0, y, z), (w, h, 0.014), (0.70, 0.58, 0.46), 0.004)
    for x in (-0.12, 0.12):
        tube(batch.part("MapStand", "iron"), [(x, y + 0.032, z + 0.006), (x, y + 0.032, z + 0.0095)], 0.0045, 6, shade(FORGED, 0.8), smooth=False)
    x, height = -0.112, 0.058
    for letter in "МАПИ":
        for line in GLYPHS[letter]:
            for (ax, ay), (bx, by) in zip(line, line[1:]):
                p, q = (x + ax * height, y - height / 2 + ay * height), (x + bx * height, y - height / 2 + by * height)
                n = math.hypot(q[0] - p[0], q[1] - p[1])
                sx, sy, k = -(q[1] - p[1]) / n, (q[0] - p[0]) / n, 0.0042
                v = [(p[0] - sx * k, p[1] - sy * k), (q[0] - sx * k, q[1] - sy * k), (q[0] + sx * k, q[1] + sy * k), (p[0] + sx * k, p[1] + sy * k)]
                paint.add([(a, b, z + 0.0076) for a, b in v], [(0, 1, 2, 3)], tint(rng, (0.94, 0.90, 0.80), 0.06))
        x += WIDTH.get(letter, 0.74) * height * 1.1


# --- What glows in the stoves -------------------------------------------------------------

# In the coordinates of a stove: the floor below its middle is the origin, and the fire looks to +z.
# The origins are where level/stoves.tscn puts the node Embers of each stove. The iron of the hall's
# stove is in props/market.py and leaves the opening DOOR free.
HALL_EMBERS, HIDEOUT_EMBERS = (0.0, 0.475, 0.34), (0.0, 0.42, 0.47)
DOOR = {"half": 0.102, "low": 0.60, "high": 0.86}
GRILLE = {"half": 0.22, "low": 0.28, "high": 0.56, "front": 0.45, "deep": 0.055}
WHITE_HOT, ORANGE, DULL, ASH = (1.0, 0.72, 0.30), (1.0, 0.36, 0.07), (0.50, 0.08, 0.015), (0.10, 0.045, 0.030)


def coal(part, rng, place, size):
    """A lump that glows from below and between, and is grey on top."""
    lathe(part, Frame(place, rng.uniform(0, 6)), [(size * 0.75, -0.2 * size), (size, 0.25 * size), (size * 0.72, 0.75 * size), (0.0, 0.98 * size)], 6,
          lambda i, j: (mix(ORANGE, WHITE_HOT, rng.uniform(0, 0.8)), mix(DULL, ORANGE, rng.uniform(0.2, 1.0)), mix(ASH, DULL, rng.uniform(0.0, 0.8)), ASH)[i],
          smooth=True, squash=(1.0, rng.uniform(0.7, 0.95)), wobble=lambda i, j: rng.uniform(0.82, 1.15))


def fire_hall(batch):
    """The firebox behind the open door of the stove in the hall, and the slot of the ash pan."""
    name, rng = "EmbersHall", random.Random(151)
    batch.set_origin(name, HALL_EMBERS)
    glow = batch.part(name, "small_things_glow")
    half, low, high, front, back = 0.150, DOOR["low"] - 0.02, DOOR["high"] + 0.03, 0.285, -0.06
    walls = [((-half, front), (-half, back)), ((-half, back), (half, back)), ((half, back), (half, front))]
    for (x0, z0), (x1, z1) in walls:
        def wall(u, v, x0=x0, z0=z0, x1=x1, z1=z1):
            hot = (1 - v) ** 1.6 * (0.75 + 0.25 * math.sin(11 * u + 3 * v))
            return (lerp(x0, x1, u), lerp(low, high, v), lerp(z0, z1, u)), mix((0.050, 0.012, 0.004), (0.80, 0.22, 0.04), hot)
        grid(glow, wall, spread(0.0, 1.0, 6), spread(1.0, 0.0, 5))
    glow.add([(-half, high, front), (half, high, front), (half, high, back), (-half, high, back)], [(3, 2, 1, 0)], (0.10, 0.024, 0.006))
    glow.add([(-half, low, front), (half, low, front), (half, low, back), (-half, low, back)], [(0, 1, 2, 3)], (0.62, 0.15, 0.02))
    for k in range(46):
        x, z = rng.uniform(-half + 0.02, half - 0.02), rng.uniform(back + 0.02, front - 0.015)
        heap = 0.050 * (1 - (x / half) ** 2) * (1 - ((z - 0.10) / 0.22) ** 2)
        coal(glow, rng, (x, low + max(0.0, heap) + rng.uniform(-0.004, 0.012), z), rng.uniform(0.015, 0.026))
    for a, b, r in (((-0.115, low + 0.075, 0.02), (0.095, low + 0.095, 0.20), 0.030), ((0.12, low + 0.070, 0.00), (-0.05, low + 0.150, 0.13), 0.026)):
        log(glow, rng, a, b, r)
    # The ash pan glows behind its bars.
    glow.add([(-0.105, 0.440, 0.3385), (0.105, 0.440, 0.3385), (0.105, 0.510, 0.3385), (-0.105, 0.510, 0.3385)], [(0, 1, 2, 3)],
             [mix(ORANGE, WHITE_HOT, 0.5)] * 2 + [mix(DULL, ORANGE, 0.6)] * 2)
    flames("FlamesHall", HALL_EMBERS, [((-0.055, 0.12), 0.15, 0.15, 0.5), ((0.050, 0.09), 0.15, 0.19, 2.2), ((0.0, 0.17), 0.19, 0.21, 4.1)], low + 0.03)
    spill("SpillHall", HALL_EMBERS, 0.144, 0.56, 0.34, 1.25, 0.0045, 0.05)


def log(part, rng, a, b, radius):
    """Half burnt wood: black along its upper side, glowing cracks, white-hot at its end."""
    sides, rows = 8, 7
    points = [mix(a, b, t) for t in spread(0.0, 1.0, rows)]
    colours = []
    for i in range(rows + 1):
        for j in range(sides):
            crack = rng.random() < 0.35
            colours.append(mix(DULL, WHITE_HOT, rng.uniform(0.3, 0.9)) if crack or i in (0, rows) else mix(ASH, DULL, rng.uniform(0.0, 0.5)))
    tube(part, points, [radius * rng.uniform(0.85, 1.1) for _ in points], sides, colours)


def flames(name, origin, sheets, low):
    """Upright sheets that a shader fills with flames. The colour of a corner tells the shader where
    it is: across 0 to 1, up 0 to 1, and which flame it is. Each entry is place, width, height, number."""
    vertices, faces, colours = [], [], []
    columns, rows = 4, 6
    for (x, z), width, height, number in sheets:
        start = len(vertices)
        for i in range(rows + 1):
            for j in range(columns + 1):
                u, v = j / columns, i / rows
                bow = 0.03 * math.sin(math.pi * u)
                vertices.append((x + (u - 0.5) * width - origin[0], low + v * height - origin[1], z + bow - origin[2]))
                colours.append((u, v, number / TAU, 1.0))
        for i in range(rows):
            for j in range(columns):
                a = start + i * (columns + 1) + j
                faces.append((a, a + 1, a + columns + 2, a + columns + 1))
    coloured(name, vertices, faces, "small_things_flames", colours)
    bpy.data.objects[name].location = common.to_blender(*origin)


def spill(name, origin, hearth_y, hearth_z, near, far, lift, strength):
    """The light of the fire on the hearth and on the floor before it, added to what is there."""
    vertices, faces, colours = [], [], []
    columns = 12

    def row(z, y):
        t = (z - near) / (far - near)
        half = lerp(0.20, 0.74, t)
        for j in range(columns + 1):
            s = 2 * j / columns - 1
            light = strength * (1 - s * s) ** 2 * (1 - t) ** 1.3 * smoothstep(0.0, 0.40, t)
            vertices.append((s * half - origin[0], y + lift - origin[1], z - origin[2]))
            colours.append((light, light * 0.33, light * 0.06, 1.0))

    def join():
        a = len(vertices) - 2 * (columns + 1)
        for j in range(columns):
            faces.append((a + j, a + columns + 1 + j, a + columns + 2 + j, a + j + 1))
    zs = spread(near, hearth_z, 3)
    for z in zs:
        row(z, hearth_y)
        if z != zs[0]:
            join()
    if far > hearth_z:
        for k, z in enumerate(spread(hearth_z + 0.012, far, 5)):
            row(z, 0.0)
            if k:
                join()
    coloured(name, vertices, faces, "small_things_spill", colours)
    bpy.data.objects[name].location = common.to_blender(*origin)


def stove_front(batch):
    """The front of the stove in the hideout, in front of the block of the stove: an iron frame with
    a door of bars, and behind it the fire. It is only as deep as a hand, because the block is solid."""
    name, rng = "StoveFront", random.Random(171)
    iron = batch.part(name, "iron")
    half, low, high, front, deep = (GRILLE[k] for k in ("half", "low", "high", "front", "deep"))
    tone = (0.62, 0.56, 0.52)
    out = front + deep

    def bar(x0, y0, x1, y1, z0, z1, light=1.0, chamfer=0.004):
        box(iron, HERE, ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0), shade(tone, light), chamfer)
    # The plate around the opening, thick at its outer edge.
    for y0, y1 in ((low - 0.075, low), (high, high + 0.075)):
        bar(-half - 0.075, y0, half + 0.075, y1, front - 0.01, front + 0.030)
    for x in (-1, 1):
        a, b = sorted((x * half, x * (half + 0.075)))
        bar(a, low, b, high, front - 0.01, front + 0.030)
        bar(*sorted((x * (half + 0.060), x * (half + 0.082)))[:1], low - 0.082, sorted((x * (half + 0.060), x * (half + 0.082)))[1], high + 0.082, front, front + 0.038, 1.1)
    for y in (low - 0.071, high + 0.071):
        bar(-half - 0.080, y - 0.011, half + 0.080, y + 0.011, front, front + 0.038, 1.1)
    for x in (-half - 0.040, half + 0.040):
        for y in (low - 0.040, high + 0.040):
            tube(iron, [(x, y, front + 0.028), (x, y, front + 0.036), (x, y, front + 0.040)], [0.013, 0.011, 0.004], 7, shade(tone, 1.2))
    # The door: a frame with bars, two hinges on the left and a latch on the right.
    for x in (-1, 1):
        bar(*sorted((x * (half - 0.026), x * (half + 0.012)))[:1], low - 0.012, sorted((x * (half - 0.026), x * (half + 0.012)))[1], high + 0.012, front + 0.032, out, 0.9)
    for y in (low + 0.002, high - 0.002):
        bar(-half - 0.012, y - 0.016, half + 0.012, y + 0.016, front + 0.032, out, 0.9)
    for k in range(6):
        x = -half + (k + 1) * 2 * half / 7
        path = [(x + 0.002 * math.sin(k), y, out - 0.010 + 0.003 * math.sin(3 * y * 9 + k)) for y in spread(low, high, 4)]
        tube(iron, path, 0.0088 * rng.uniform(0.92, 1.08), 7, shade(tone, 0.8))
    for y in (low + 0.055, high - 0.055):
        tube(iron, [(-half - 0.022, y - 0.026, out - 0.006), (-half - 0.022, y + 0.026, out - 0.006)], 0.0105, 8, shade(tone, 1.2))
        bar(-half - 0.018, y - 0.013, -half + 0.055, y + 0.013, out - 0.004, out + 0.005, 1.1, 0.002)
    middle = (low + high) / 2
    bar(half - 0.030, middle - 0.011, half + 0.052, middle + 0.011, out - 0.002, out + 0.009, 1.3, 0.003)
    grip = [(half - 0.006, middle, out + 0.006), (half - 0.006, middle, out + 0.034), (half - 0.006, middle - 0.030, out + 0.040), (half - 0.006, middle - 0.070, out + 0.036)]
    tube(iron, grip, [0.007, 0.007, 0.0085, 0.0095], 7, shade(tone, 1.4))
    # What is seen of the inside when it is cold.
    batch.part(name, "darkness").add([(-half, low, front + 0.004), (half, low, front + 0.004), (half, high, front + 0.004), (-half, high, front + 0.004)], [(0, 1, 2, 3)])

    embers = "EmbersHideout"
    batch.set_origin(embers, HIDEOUT_EMBERS)
    glow = batch.part(embers, "small_things_glow")

    def back(u, v):
        hot = (1 - v) ** 1.5 * (0.7 + 0.3 * math.sin(13 * u) * math.sin(5 * u + 4 * v))
        return (lerp(-half, half, u), lerp(low, high, v), front + 0.006), mix((0.10, 0.022, 0.006), (0.95, 0.30, 0.06), hot)
    grid(glow, back, spread(0.0, 1.0, 10), spread(1.0, 0.0, 6))
    for k in range(54):
        x = rng.uniform(-half + 0.012, half - 0.012)
        top = 0.075 * (1 - 0.75 * (x / half) ** 2)
        y = low + top * rng.random() ** 0.8
        coal(glow, rng, (x, y, front + 0.014 + 0.012 * (1 - (y - low) / 0.08)), rng.uniform(0.013, 0.021))
    flames("FlamesHideout", HIDEOUT_EMBERS, [((-0.11, front + 0.004), 0.18, 0.17, 0.9), ((0.09, front + 0.004), 0.20, 0.20, 3.0), ((-0.01, front + 0.008), 0.22, 0.24, 5.2)], low + 0.045)
    spill("SpillHideout", HIDEOUT_EMBERS, 0.0, 0.50, 0.49, 1.35, 0.008, 0.15)


# ------------------------------------------------------------------------------------------


def build():
    batch = Batch()
    for part in (match_tube, harpoon, rungs, ladder, lid, map_stand, fire_hall, stove_front):
        part(batch)
    batch.build()
    rust_streaks()
    for name, count in sorted(batch.triangles().items()):
        print(f"[poltva] {name}: {count}")
    common.export("small_things.glb")


common.run(build)
