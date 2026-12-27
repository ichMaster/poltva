"""Shot 14: an old sluice at the end of a tunnel, with the title of the film on its leaf. The plate and its cast
letters are made as those of the old sluice in the game, tools/blender/old_sluice.py: one and the same iron,
whose letters are read by their relief and because they are less dark. The poster covers the right side."""

import math

import numpy as np
from mathutils import Vector
from mathutils import noise as smooth_noise

import kit
import tunnels
from kit import WHITE, unit, vec
from stage import Stage
from tunnels import Spine, Tunnel

# The opening of the wall, whose face is z = 0, and the leaf in it.
HALF, OPENING_TOP, WALL_BACK = 1.66, 2.68, -0.26
LEAF_HALF, LEAF_LOW, LEAF_TOP = 1.62, -0.3, 2.16
LEAF_BACK, LEAF_FRONT = -0.15, -0.09
SHAFT_Y, SHAFT_Z, RACKS = 2.42, 0.10, (-1.22, 1.22)
# The plate with the title: its middle, its size, its face, the cut corners and the corner that has broken off.
PLATE_AT, PLATE_SIZE, PLATE_OUT = (0.0, 1.50), (3.06, 0.98), LEAF_FRONT + 0.045
CUT, BROKEN = 0.13, (0.36, 0.17)
TITLE, TITLE_HIGH, TITLE_PROUD = "ПОЛТВА", 0.57, 0.052

# Cast letters in a box one high: the width, then lines of one breadth, (points, closed). They are drawn as the
# letters on the sluice in the game.
S, GAP = 0.17, 0.16
A, LO, HI, C = S / 2, S / 2, 1 - S / 2, 0.15
LETTERS = {
    "П": (0.62, [([(A, 0.0), (A, HI), (0.535, HI), (0.535, 0.0)], False)]),
    "О": (0.62, [([(A, LO + C), (A, HI - C), (A + C, HI), (0.535 - C, HI), (0.535, HI - C), (0.535, LO + C), (0.535 - C, LO), (A + C, LO)], True)]),
    "Л": (0.68, [([(0.0, LO), (0.06, LO), (0.15, LO + 0.12), (0.195, HI), (0.595, HI), (0.595, 0.0)], False)]),
    "Т": (0.62, [([(0.0, HI), (0.62, HI)], False), ([(0.31, HI), (0.31, 0.0)], False)]),
    "В": (0.62, [([(A, LO), (A, HI), (0.38, HI), (0.50, HI - 0.12), (0.50, 0.64), (0.40, 0.53), (0.535, 0.41), (0.535, LO + C), (0.385, LO)], True), ([(A, 0.53), (0.40, 0.53)], False)]),
    "А": (0.72, [([(0.075, 0.0), (0.31, HI), (0.41, HI), (0.645, 0.0)], False), ([(0.17, 0.27), (0.55, 0.27)], False)]),
}


def rough(x, y, scale, seed=0.0):
    """Smooth noise between about -1 and 1."""
    return smooth_noise.noise(Vector((x * scale + seed + 3.7, y * scale + 11.9, 5.3 - seed)))


def ramp(low, high, x):
    t = min(1.0, max(0.0, (x - low) / (high - low)))
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return np.asarray(a, dtype=float) * (1 - t) + np.asarray(b, dtype=float) * t


# --- Iron that the rust has eaten ------------------------------------------------------------------------

def scaled(x, y, level=1.0):
    """Tint of iron that stands out of the plate and dries first: rust, dark scales and pits."""
    scale = 0.5 * ramp(0.22, 0.42, rough(x, y, 5.5, 21.0) + 0.5 * rough(x, y, 15.0, 22.0))
    pit = ramp(0.42, 0.56, rough(x, y, 24.0, 23.0))
    colour = mix(mix((1.0, 0.94, 0.84), (0.98, 0.74, 0.54), ramp(-0.2, 0.3, rough(x, y, 8.0, 24.0))), (0.46, 0.38, 0.35), scale)
    return mix(colour, (0.30, 0.25, 0.23), pit) * level


def divided(line, closed, step):
    result = []
    for p, q in zip(line, line[1:] + line[:1] if closed else line[1:]):
        count = max(1, round(math.dist(p, q) / step))
        result += [(p[0] + (q[0] - p[0]) * i / count, p[1] + (q[1] - p[1]) * i / count) for i in range(count)]
    return result if closed else result + [line[-1]]


def across(line, closed):
    """For every point of a line the way to its left side, longer at the corners."""
    n, result = len(line), []
    for i, (x, y) in enumerate(line):
        around = []
        if i or closed:
            around.append((line[i - 1], (x, y)))
        if i < n - 1 or closed:
            around.append(((x, y), line[(i + 1) % n]))
        normals = [vec(-(q[1] - p[1]), q[0] - p[0]) / math.dist(p, q) for p, q in around]
        result.append((normals[0] + normals[-1]) / (1 + normals[0] @ normals[-1]))
    return result


def corroded(b, obj, mat, line, closed, breadth, high, step, level=1.0):
    """A raised line of cast iron whose edges the rust has eaten. Its sides are dark at the foot."""
    dense = divided(line, closed, step)
    if closed:
        dense.append(dense[0])
    offsets = across(dense[:-1], True) if closed else across(dense, False)
    if closed:
        offsets.append(offsets[0])
    rows = {name: [] for name in ("foot_l", "top_l", "crest", "top_r", "foot_r")}
    tints = {name: [] for name in ("top_l", "crest", "top_r", "side")}
    for (x, y), (ox, oy) in zip(dense, offsets):
        for side, name in ((1, "l"), (-1, "r")):
            sx, sy = x + side * breadth * ox, y + side * breadth * oy
            eaten = 0.05 + 0.24 * ramp(0.05, 0.5, rough(sx, sy, 7.0, 31.0)) + 0.09 * rough(sx, sy, 26.0, 32.0)
            half = breadth * (0.45 - 0.5 * eaten)
            rows["foot_" + name].append((x + side * breadth * 0.5 * ox, y + side * breadth * 0.5 * oy, PLATE_OUT - 0.006))
            rows["top_" + name].append((x + side * half * ox, y + side * half * oy, PLATE_OUT + high * (0.92 - 0.45 * eaten)))
            tints["top_" + name].append(scaled(*rows["top_" + name][-1][:2], level))
        rows["crest"].append((x, y, PLATE_OUT + high * (1.0 - 0.07 * abs(rough(x, y, 11.0, 33.0)))))
        tints["crest"].append(scaled(x, y, level))
        tints["side"].append(np.array((0.62, 0.50, 0.42)) * level * (0.85 + 0.4 * rough(x, y, 6.0, 34.0)))
    deep = [np.array((0.16, 0.14, 0.13))] * len(dense)

    def strip(names, colours, toward):
        points = np.array([rows[name] for name in names])
        uv = points[..., :2] + points[..., 2:] * 0.8
        b.grid(obj, mat, points, uv, toward=toward, colour=np.array(colours))
    front = vec(0, 1.5, 50)
    strip(("top_r", "crest", "top_l"), [tints["top_r"], tints["crest"], tints["top_l"]], front)
    strip(("foot_r", "top_r"), [deep, tints["side"]], front)
    strip(("foot_l", "top_l"), [deep, tints["side"]], front)
    if not closed:
        for i, order in ((0, (0, 1, 3, 4)), (-1, (4, 3, 1, 0))):
            names = ("foot_l", "top_l", "crest", "top_r", "foot_r")
            corners = np.array([rows[names[k]][i] for k in order])
            normal = unit(np.cross(corners[1] - corners[0], corners[3] - corners[0]))
            shades = [deep[0] if k in (0, 4) else tints["side"][i] for k in order]
            b.add(obj, mat, corners, np.repeat(normal[None], 4, 0), corners[:, :2], [(0, 1, 2, 3)], np.array(shades))


def to_line(x, y, line, closed):
    """How far a place is from a line."""
    best = math.inf
    for (px, py), (qx, qy) in zip(line, line[1:] + line[:1] if closed else line[1:]):
        dx, dy = qx - px, qy - py
        t = min(1.0, max(0.0, ((x - px) * dx + (y - py) * dy) / (dx * dx + dy * dy)))
        best = min(best, math.hypot(x - px - t * dx, y - py - t * dy))
    return best


def strokes():
    wide = TITLE_HIGH * (sum(LETTERS[c][0] for c in TITLE) + GAP * (len(TITLE) - 1))
    left, low, result = PLATE_AT[0] - wide / 2, PLATE_AT[1] - TITLE_HIGH / 2 + 0.01, []
    for letter in TITLE:
        width, lines = LETTERS[letter]
        result += [([(left + x * TITLE_HIGH, low + y * TITLE_HIGH) for x, y in line], closed) for line, closed in lines]
        left += (width + GAP) * TITLE_HIGH
    print(f"[teaser] the title is {wide:.2f} m wide on a plate of {PLATE_SIZE[0]:.2f} m")
    return result


def title_plate(b, obj):
    (cx, cy), (w, h) = PLATE_AT, PLATE_SIZE
    x0, x1, y0, y1 = cx - w / 2, cx + w / 2, cy - h / 2, cy + h / 2
    lines, breadth, rng = strokes(), S * TITLE_HIGH, b.rng

    def limits(y):
        slope = max(0.0, CUT - (y - y0), CUT - (y1 - y))
        left = x0 + slope + 0.014 * max(0.0, rough(x0, y, 9.0, 41.0))
        right = x1 - slope - 0.014 * max(0.0, rough(x1, y, 9.0, 42.0))
        gone = x1 - BROKEN[0] * (1 - (y - y0) / BROKEN[1])
        return left, gone + 0.04 * rough(x1, y, 14.0, 43.0) if gone < right else right

    def off(x, y):
        """From a place on the plate to the nearest letter."""
        return min(to_line(x, y, *line) for line in lines) - breadth / 2

    def tone(x, y):
        """Dark scale, bright where it has come off, and dark again around the letters, where the wet stays."""
        near = off(x, y)
        bare = ramp(0.12, 0.42, rough(x, y, 3.1, 44.0) + 0.6 * rough(x, y, 8.5, 45.0)) * ramp(0.05, 0.17, near)
        drawn = ramp(0.15, 0.6, rough(x * 9.0, y * 1.1, 1.0, 46.0))
        colour = mix(mix((0.40, 0.33, 0.30), (0.62, 0.43, 0.33), 0.7 * drawn), (0.98, 0.80, 0.62), 0.75 * bare)
        return colour * 0.75 * (0.45 + 0.55 * ramp(0.0, 0.05, near))

    m, n = 40, 120
    points = np.empty((m + 1, n + 1, 3))
    for j in range(m + 1):
        y = y0 + h * j / m
        left, right = limits(y)
        for i in range(n + 1):
            x = left + (right - left) * i / n
            up = y + (0.010 * rough(x, y, 11.0, 47.0) if j in (0, m) else 0.0)
            points[j, i] = (x, up, PLATE_OUT + 0.0035 * rough(x, up, 7.0, 48.0))
    front = vec(0, 1.5, 50)
    b.grid(obj, "gate", points, points[..., :2], toward=front, colour=np.array([[tone(*p[:2]) for p in row] for row in points]))
    # Its thickness, with bright rust where it has broken.
    edge = np.concatenate([points[0, :-1], points[:-1, -1], points[-1, :0:-1], points[::-1, 0]])
    back = edge.copy()
    back[:, 2] = LEAF_FRONT - 0.02
    rim = np.stack([back, edge])
    way = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(edge, axis=0), axis=1))])
    b.grid(obj, "gate", rim, np.stack([np.stack([way, z[:, 2]], 1) for z in rim]), flip=True,
           colour=np.stack([np.tile((0.12, 0.10, 0.10), (len(edge), 1)), np.tile((0.80, 0.58, 0.42), (len(edge), 1))]))
    # The raised rim ends on both sides of the broken corner.
    near = 0.05
    corroded(b, obj, "gate", [(x1 - near, y0 + BROKEN[1] + 0.04), (x1 - near, y1 - CUT - 0.02), (x1 - CUT - 0.02, y1 - near), (x0 + CUT + 0.02, y1 - near),
                      (x0 + near, y1 - CUT - 0.02), (x0 + near, y0 + CUT + 0.02), (x0 + CUT + 0.02, y0 + near), (x1 - BROKEN[0] - 0.05, y0 + near)],
             False, 0.05, 0.024, 0.05, 0.72)
    for line, closed in lines:
        corroded(b, obj, "gate_letters", line, closed, breadth, TITLE_PROUD, 0.022)
    rivets(b, obj, [(x, y) for x in np.linspace(x0 + 0.2, x1 - 0.2, 7) for y in (y0 + 0.115, y1 - 0.115) if x < x1 - BROKEN[0] or y > cy], PLATE_OUT, 0.016)

    # Bubbles of rust, and what the water has washed out of the letters and down over the plate.
    done = 0
    while done < 46:
        radius = float(rng.uniform(0.007, 0.022))
        x, y = rng.uniform(x0 + 0.1, x1 - 0.1), rng.uniform(y0 + 0.08, y1 - 0.08)
        if off(x, y) > radius and limits(y)[0] + 0.06 < x < limits(y)[1] - 0.06:
            b.ball(obj, "gate", (x, y, PLATE_OUT), radius, 8, mix((0.58, 0.46, 0.40), (1.0, 0.86, 0.70), rng.random()) * rng.uniform(0.75, 1.0), (1, 1, 0.35))
            done += 1
    for line, closed in lines:
        spots = divided(line, closed, 0.03)
        low = min(y for _, y in spots)
        feet = [p for p in spots if p[1] < low + 0.03]
        for _ in range(3):
            x, y = feet[rng.integers(len(feet))]
            streak(b, obj, x + rng.uniform(-0.3, 0.3) * breadth, y - breadth * 0.45, rng.uniform(0.06, 0.16), rng.uniform(0.008, 0.022))


def streak(b, obj, x, y, long, width):
    rng, steps = b.rng, 8
    points, colours = np.empty((steps + 1, 2, 3)), np.empty((steps + 1, 2, 3))
    for k in range(steps + 1):
        t = k / steps
        half = width / 2 * min(1.0, 6 * t + 0.1, 5 * (1 - t) + 0.12) * rng.uniform(0.7, 1.2)
        x += rng.uniform(-0.0015, 0.0015)
        points[k] = ((x - half, y - long * t, PLATE_OUT + 0.0055), (x + half, y - long * t, PLATE_OUT + 0.0055))
        colours[k] = np.array((1.0, 0.72, 0.46)) * (1.0 - 0.5 * t)
    b.grid(obj, "gate", points, points[..., :2], toward=vec(0, 1.5, 50), colour=colours)


# --- The sluice ------------------------------------------------------------------------------------------

def rivets(b, obj, points, z, radius):
    for x, y in points:
        b.ball(obj, "gate", (x, y, z), radius, 8, kit.tint(b.rng, (0.95, 0.85, 0.78), 0.2), (1, 1, 0.65))


def leaf(b, obj):
    """Riveted plates on a frame. The beams lie across, the seams are upright."""
    rng, beams, seams = b.rng, (0.40, 0.93, 2.07), (-0.81, 0.0, 0.81)
    x0, x1, low, top = -LEAF_HALF, LEAF_HALF, LEAF_LOW, LEAF_TOP
    edges = [x0, *seams, x1]
    for a, c in zip(edges, edges[1:]):
        for y0, y1 in zip([low, *beams], [*beams, top]):
            b.box(obj, "gate", ((a + c) / 2, (y0 + y1) / 2, (LEAF_BACK + LEAF_FRONT) / 2 + rng.uniform(-0.002, 0.002)),
                  (c - a - 0.003, y1 - y0 - 0.003, LEAF_FRONT - LEAF_BACK), None, 0.003, kit.tint(rng, (0.62, 0.55, 0.50), 0.16))
    for x in seams:
        b.box(obj, "gate", (x, (low + top) / 2, LEAF_FRONT + 0.004), (0.085, top - low, 0.012), None, 0.003, kit.tint(rng, (0.62, 0.50, 0.42)), grain=1)
        rivets(b, obj, [(x + d, y) for y in np.arange(low + 0.05, 0.90, 0.085) for d in (-0.027, 0.027)], LEAF_FRONT + 0.010, 0.011)
    for y in (*beams, top - 0.03):
        # An iron beam with two flanges.
        b.box(obj, "gate", (0, y, LEAF_FRONT + 0.03), (x1 - x0 - 0.01, 0.022, 0.07), None, 0.003, kit.tint(rng, (0.6, 0.48, 0.42)))
        b.box(obj, "gate", (0, y, LEAF_FRONT + 0.07), (x1 - x0 - 0.01, 0.075, 0.014), None, 0.004, kit.tint(rng, (0.85, 0.68, 0.56)))
        rivets(b, obj, [(x, y + d) for x in np.arange(x0 + 0.06, x1 - 0.03, 0.12) for d in (-0.024, 0.024)], LEAF_FRONT + 0.078, 0.009)


def drive(b):
    """The racks of the leaf, and over it the shaft with the pinions that lift it."""
    for x in RACKS:
        b.box("Leaf", "gate", (x, 2.7, -0.02), (0.08, 1.2, 0.04), None, 0.004, (0.7, 0.58, 0.5), grain=1)
        for y in np.arange(LEAF_TOP + 0.02, 3.2, 0.055):
            b.box("Leaf", "gate", (x, y, 0.014), (0.08, 0.024, 0.034), None, 0.003, (0.9, 0.74, 0.62))
        for k in range(12):
            turn = kit.turn_x(30.0 * k)
            b.box("Shaft", "gate", vec(x, SHAFT_Y, SHAFT_Z) + turn @ vec(0, 0.078, 0), (0.085, 0.052, 0.022), turn, 0.003, (0.95, 0.78, 0.64))
        b.tube("Shaft", "gate", [(x - 0.04, SHAFT_Y, SHAFT_Z), (x + 0.04, SHAFT_Y, SHAFT_Z)], 0.064, 14, (0.7, 0.58, 0.5))
    b.tube("Shaft", "gate", [(-HALF - 0.12, SHAFT_Y, SHAFT_Z), (HALF + 0.12, SHAFT_Y, SHAFT_Z)], 0.034, 12, (0.85, 0.70, 0.58))
    for x in (-HALF - 0.08, 0.0, HALF + 0.08):
        b.box("Shaft", "gate", (x, SHAFT_Y, 0.06), (0.10, 0.18, 0.16), None, 0.012, (0.75, 0.62, 0.52))
        b.box("Shaft", "gate", (x, SHAFT_Y + 0.16, 0.02), (0.06, 0.36, 0.05), None, 0.006, (0.6, 0.5, 0.44))


def portal(b):
    rng, stone = b.rng, (0.8, 0.77, 0.72)
    for x0, x1, y0, y1 in ((-2.9, -HALF, -0.4, 4.2), (HALF, 2.9, -0.4, 4.2), (-HALF, HALF, OPENING_TOP + 0.26, 4.2)):
        b.box("Wall", "brick", ((x0 + x1) / 2, (y0 + y1) / 2, WALL_BACK / 2), (x1 - x0, y1 - y0, -WALL_BACK), None, 0.006)
    for side in (-1, 1):
        y, k = -0.35, 0
        while y < OPENING_TOP - 0.02:
            h = min(rng.uniform(0.27, 0.35), OPENING_TOP - y)
            w = 0.34 if k % 2 else 0.24
            b.box("Wall", "stone", (side * (HALF + w / 2), y + h / 2, WALL_BACK / 2 + 0.010), (w, h - 0.008, -WALL_BACK + 0.03), None, 0.014, kit.tint(rng, stone, 0.1))
            y, k = y + h, k + 1
        # The guide in which the leaf runs.
        b.box("Guides", "gate", (side * (HALF - 0.022), 1.1, -0.03), (0.044, 3.2, 0.05), None, 0.004, (0.7, 0.57, 0.48), grain=1)
    edges = np.linspace(-HALF - 0.28, HALF + 0.28, 10)
    for a, c in zip(edges, edges[1:]):
        b.box("Wall", "stone", ((a + c) / 2, OPENING_TOP + 0.14, WALL_BACK / 2 + 0.012), (c - a - 0.008, 0.28, -WALL_BACK + 0.034), None, 0.014, kit.tint(rng, stone, 0.1))
    # What one sees over the leaf is dark.
    b.box("Wall", "brick_dark", (0, 2.4, WALL_BACK - 0.5), (2 * HALF + 0.6, 1.2, 0.1))


def build():
    b = kit.Batch(14)
    spine = Spine([(0, 0, 14), (0, 0, 6), (0, 0, -0.2)])
    t = Tunnel(spine, 2.35, 1.05, rough=0.03)
    t.shell(b, "Shell", "brick_dark", 0, spine.length, 0.2)
    t.floor(b, "Shell", "mud", 0, spine.length, y=-0.35, bumps=0.03)
    t.rib(b, "Rib", "brick", 0.42, 0.12, steps=48)
    for k, z in enumerate((2.0, 4.4, 6.8, 9.2)):
        b.instance(f"Rib{k}", "Rib", kit.place_matrix((0, 0, z)))
    tunnels.pipe_run(b, "Pipes", t, -1, 0.17, 1.42, 0.055, 4.0, spine.length - 0.3)
    portal(b)
    leaf(b, "Leaf")
    title_plate(b, "Leaf")
    drive(b)
    b.build(only_sources=("Rib",))
    kit.export("title.glb")

    st = Stage("14_title", "Title")
    st.environment(ambient=(0.4, 0.5, 0.55), ambient_energy=0.035, fog_density=0.007, fog_length=20.0, anisotropy=0.3, fog_albedo=(0.75, 0.72, 0.68))
    st.model("Model", "title.glb")
    st.water((0, 0, 5.0), (5.6, 10.0), ripples=0.012, ripple_size_m=0.7, drops=0.5, blur=0.01, mirror_scale=1.0, body_color="Color(0.03, 0.035, 0.03, 1)", mirror_least=0.05)
    # Over the plate and a little before it, so that the letters throw shadows.
    st.lantern("Lantern", (0.62, 2.86, 0.42), energy=0.75, reach=5.0, swings=False, fog=0.6, size=0.03)
    # The lamps of the poster light the sluice from its side.
    st.omni("Poster", (2.3, 1.75, 1.5), (1.0, 0.60, 0.30), 0.55, 5.0, fog=0.4, specular=0.6)
    st.omni("Fill", (-1.7, 1.9, 1.9), (1.0, 0.66, 0.36), 0.22, 4.0, fog=0.0, specular=0.3)
    st.omni("Far", (0.9, 1.9, 4.4), (0.85, 0.75, 0.62), 0.22, 7.0, fog=0.0, specular=0.0)
    # The sluice stays at the same place of the picture, left of the poster.
    st.camera("From", (1.350, 1.200, 5.90), (1.350, 1.200, 0.0))
    st.camera("To", (0.974, 1.283, 4.25), (0.974, 1.283, 0.0))
    st.write()
