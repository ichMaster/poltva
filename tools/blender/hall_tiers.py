"""Three tiers of salvaged decking on chains, with bridges, rails, ladders and hand winches.

Every board, link and rope is a separate piece with its own tone, kept in the vertex colour.
Pieces are gathered into one mesh per tier, side and stretch of the hall, so that the engine
can skip what it does not see.

In a surge the lowest tier rises between chains that stay. Everything that rises with it lies
below the empty node LowestTier; the ropes of its winches are meshes that Godot shortens."""

import math
import pathlib
import random
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402

HALL = common.LAYOUT["hall"]
TIERS = common.LAYOUT["tiers"]
FOOTBRIDGE = common.LAYOUT["end_bridge"]
LANDINGS = common.LAYOUT["landings"]
LONG_LADDERS = common.LAYOUT["long_ladders"]
QUAY_LADDERS = common.LAYOUT["quay_ladders"]

DECK_Y = TIERS["deck_y"]
INNER_X = TIERS["inner_x"]
OUTER_X = TIERS["outer_x"]
END_Z = TIERS["end_z"]
BRIDGE_Z = TIERS["bridge_z"]
BRIDGE_HALF = TIERS["bridge_width"] / 2
QUAY_Y = HALL["quay_y"]

X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))

CHUNK_EDGES = (-10.0, 0.0, 10.0)
# Planks lie on the frame at this depth, so a thicker plank stands higher.
PLANK_BED = 0.045
PLANK_THICKNESS = (0.034, 0.050)
RAIL_X = 1.545
# The rail across the end of a gallery stands this far outside of the deck.
END_RAIL_GAP = 0.06
# The free way between the posts beside a long ladder.
LADDER_GAP = 0.75
INNER_CHAIN_X = 1.47
OUTER_CHAIN_X = 6.6
# Cross beams hang here. The values keep clear of every lamp and of the openings.
STATIONS = {
    1: (-20.6, -16.8, -12.0, -10.0, -6.4, -0.9, 4.6, 10.0, 12.0, 15.3, 20.6),
    -1: (-20.6, -17.0, -12.0, -10.0, -6.1, 0.0, 4.3, 10.0, 12.0, 15.0, 20.6),
}
JOISTS_X = (1.62, 2.55, 3.45, 4.35, 5.40, 6.38)
# Openings lie between two joists, so no joist is cut.
OPENING_X = (4.42, 5.33)
# (tier, side): z from the foot of each stair to its head. The opening is in the tier above.
STAIRS = {}
for entry in common.LAYOUT["stairs"]:
    if abs(abs(entry["x"]) - sum(OPENING_X) / 2) > 0.001:
        raise ValueError(f"the stair at x {entry['x']} does not lead through its opening")
    STAIRS.setdefault((entry["from_tier"], 1 if entry["x"] > 0 else -1), []).append(
        (entry["foot_z"], entry["head_z"]))
WINCH_X = 4.9
WINCH_Z = 20.62
# Links are rounded up to here and plain frames above, where nobody comes close.
CHAIN_DETAIL_TOP = DECK_Y[2] + 2.9

LINK = {"length": 0.30, "width": 0.158, "wire": 0.0205}

FRESH_WOOD = (1.0, 0.92, 0.80)
WOOD_TONES = ((0.76, 0.74, 0.71), (0.64, 0.60, 0.56), (0.78, 0.71, 0.63), (0.54, 0.52, 0.51),
              (0.68, 0.61, 0.53), (0.86, 0.82, 0.77))
RUST_TONES = ((1.0, 0.88, 0.78), (0.80, 0.70, 0.64), (0.66, 0.62, 0.62), (0.92, 0.74, 0.60))


def tint(tone, light=1.0):
    return tuple(min(1.0, max(0.0, c * light)) for c in tone)


def vault_y(x):
    """Height of the vault, a half ellipse, above the point x."""
    rise = HALL["vault_apex_y"] - HALL["vault_spring_y"]
    return HALL["vault_spring_y"] + rise * math.sqrt(1 - (x / (HALL["width"] / 2)) ** 2)


def chunk(z):
    return sum(z > edge for edge in CHUNK_EDGES)


def region(side, z):
    return f"{'R' if side > 0 else 'L'}{chunk(z)}"


def deck_name(tier, side, z):
    """Tier1, Tier2 and Tier3 are the right galleries at the arrival end."""
    place = region(side, z)
    return f"Tier{tier}" if place == "R3" else f"Tier{tier}_{place}"


def frame_name(tier, side, z):
    """Tier 0 is the end bridge, which is one mesh."""
    return f"Frame{tier}_{region(side, z)}" if tier else "EndBridge"


def part_name(kind, side, z, tier=0):
    """Iron and ropes of all tiers share a mesh in each stretch of the hall. Only those of the
    lowest tier have meshes of their own, because they rise with it."""
    return f"{kind}{1 if tier == 1 else ''}_{region(side, z)}"


def rises(name):
    """Whether a mesh belongs to the lowest tier and rises with it in a surge."""
    return name == "Tier1" or name.startswith(("Tier1_", "Frame1_", "Iron1_", "Ropes1_"))


class Pieces:
    """Gathers solids by object and material, then makes the meshes."""

    def __init__(self):
        self.objects = {}
        # Where the origin of an object lies, if not at the origin of the hall.
        self.origins = {}

    def loft(self, name, material, rings, tints, closed=False, caps=(True, True), smooth=False):
        """A skin over rings of points. A ring runs counter-clockwise around the direction
        from the first ring to the last. A tint belongs to a ring or to each of its points.
        Caps close the first and the last ring."""
        n, sides, ends = len(rings[0]), [], []
        for r in range(len(rings) if closed else len(rings) - 1):
            a, b = r * n, (r + 1) % len(rings) * n
            sides += [(a + i, a + (i + 1) % n, b + (i + 1) % n, b + i) for i in range(n)]
        if caps[0] and not closed:
            ends.append(tuple(range(n - 1, -1, -1)))
        if caps[1] and not closed:
            ends.append(tuple(range((len(rings) - 1) * n, len(rings) * n)))
        colors = [c for tone in tints for c in (tone if isinstance(tone[0], tuple) else [tone] * n)]
        self.add(name, material, [v for ring in rings for v in ring], colors, sides, smooth)
        self.add(name, material, [], [], ends, False, back=len(rings) * n)

    def add(self, name, material, verts, colors, faces, smooth=False, back=0):
        """Adds faces over new points, or over the points added last, counted back."""
        data = self.objects.setdefault(name, {
            "verts": [], "colors": [], "faces": [], "smooth": [], "slots": [], "materials": []})
        if material not in data["materials"]:
            data["materials"].append(material)
        base = len(data["verts"]) - back
        data["verts"] += verts
        data["colors"] += colors
        data["faces"] += [tuple(base + i for i in face) for face in faces]
        data["smooth"] += [smooth] * len(faces)
        data["slots"] += [data["materials"].index(material)] * len(faces)

    def build(self):
        for name, data in sorted(self.objects.items()):
            mesh = bpy.data.meshes.new(name)
            origin = Vector(self.origins.get(name, (0, 0, 0)))
            mesh.from_pydata([common.to_blender(*(Vector(v) - origin)) for v in data["verts"]], [], data["faces"])
            for material in data["materials"]:
                mesh.materials.append(common.material(material))
            mesh.polygons.foreach_set("material_index", data["slots"])
            mesh.polygons.foreach_set("use_smooth", data["smooth"])
            colors = mesh.color_attributes.new("Color", "BYTE_COLOR", "POINT")
            colors.data.foreach_set("color", [c for tone in data["colors"] for c in (*tone, 1.0)])
            mesh.color_attributes.active_color = colors
            mesh.color_attributes.render_color_index = 0
            if mesh.validate():
                raise ValueError(f"{name} has broken faces")
            mesh.update()
            obj = bpy.data.objects.new(name, mesh)
            obj.location = common.to_blender(*origin)
            bpy.context.scene.collection.objects.link(obj)
        return self.count()

    def count(self):
        totals = {}
        for data in self.objects.values():
            for face, slot in zip(data["faces"], data["slots"]):
                material = data["materials"][slot]
                totals[material] = totals.get(material, 0) + len(face) - 2
        return totals


# --- Shapes -------------------------------------------------------------------------------


def axes(direction, up):
    """Unit vectors across a direction: to the side and upwards."""
    t = direction.normalized()
    side = up.cross(t).normalized()
    return side, t.cross(side)


def ring_at(point, side, up, profile):
    return [point + side * a + up * b for a, b in profile]


def rectangle(w, h):
    return [(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)]


def chamfered(w, h, c):
    a, b = w / 2, h / 2
    return [(-a + c, -b), (a - c, -b), (a, -b + c), (a, b - c),
            (a - c, b), (-a + c, b), (-a, b - c), (-a, -b + c)]


def circle(radius, sides, turn=0.0):
    return [(radius * math.cos(turn + math.tau * i / sides),
             radius * math.sin(turn + math.tau * i / sides)) for i in range(sides)]


def bar(pieces, name, material, p0, p1, w, h, tone, up=Y, cuts=1):
    """A plain rectangular bar between the centres of its ends. With more than one cut its
    length consists of several faces, so that the mesh can be divided along it."""
    p0, p1 = Vector(p0), Vector(p1)
    side, top = axes(p1 - p0, up)
    profile = rectangle(w, h)
    rings = [ring_at(p0.lerp(p1, i / cuts), side, top, profile) for i in range(cuts + 1)]
    pieces.loft(name, material, rings, [tone] * len(rings))


def timber(pieces, name, p0, p1, w, h, tone, rng, up=Y, cuts=3, chamfer=0.018):
    """A hewn beam: chamfered, with a section that wanders a little along its length."""
    p0, p1 = Vector(p0), Vector(p1)
    side, top = axes(p1 - p0, up)
    rings, tints = [], []
    for i in range(cuts + 1):
        k = rng.uniform(0.95, 1.0)
        profile = chamfered(w * k, h * rng.uniform(0.96, 1.0), chamfer * rng.uniform(0.7, 1.4))
        rings.append(ring_at(p0.lerp(p1, i / cuts), side, top, profile))
        tints.append(tint(tone, rng.uniform(0.88, 1.0) * (0.8 if i in (0, cuts) else 1.0)))
    pieces.loft(name, "wood_dark", rings, tints)


def tube(pieces, name, material, points, radii, sides, tone, up=Y, caps=False):
    """A round bar along a line that does not turn sharply."""
    points = [Vector(p) for p in points]
    if not isinstance(radii, (list, tuple)):
        radii = [radii] * len(points)
    rings = []
    for i, point in enumerate(points):
        along = points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]
        side, top = axes(along, up)
        rings.append(ring_at(point, side, top, circle(radii[i], sides, math.pi / sides)))
    pieces.loft(name, material, rings, [tone] * len(rings), caps=(caps, caps), smooth=True)


def hoop(pieces, name, material, points, profile, tone, normal, smooth=False):
    """A closed band through points that lie in one plane, counter-clockwise around normal."""
    n = len(points)
    rings = []
    for i in range(n):
        before = (points[i] - points[i - 1]).normalized()
        after = (points[(i + 1) % n] - points[i]).normalized()
        travel = (before + after).normalized()
        outward = travel.cross(normal)
        miter = 1.0 / max(0.5, travel.dot(after))
        # (outward, travel x outward) keeps the ring counter-clockwise around the travel.
        across = travel.cross(outward)
        rings.append([points[i] + outward * a * miter + across * b for a, b in profile])
    pieces.loft(name, material, rings, [tone] * n, closed=True, smooth=smooth)


def link(pieces, name, center, along, side, tone, corners, wire_sides, size=LINK, material="chain"):
    """One link. Four corners make a frame, six or eight a rounded link."""
    wire = size["wire"]
    a, b = size["length"] / 2 - wire, size["width"] / 2 - wire
    if corners == 4:
        outline = [(a, -b), (a, b), (-a, b), (-a, -b)]
    else:
        half = corners // 2
        arc = [(-math.pi / 2 + math.pi * i / (half - 1)) for i in range(half)]
        outline = [(a - b + b * math.cos(t), b * math.sin(t)) for t in arc]
        outline += [(-u, -v) for u, v in outline]
    points = [center + along * u + side * v for u, v in outline]
    hoop(pieces, name, material, points, circle(wire, wire_sides, math.pi / wire_sides), tone,
         along.cross(side), smooth=True)


def chain(pieces, name, x, z, low, high, corners, wire_sides, rng, size=LINK, material="chain"):
    """Links from low to high, each through the next."""
    pitch = size["length"] - 4 * size["wire"]
    count = max(2, round((high - low - size["length"]) / pitch) + 1)
    pitch = (high - low - size["length"]) / (count - 1)
    turn = rng.uniform(0.5, 1.0)
    tone = rng.choice(RUST_TONES)
    for i in range(count):
        angle = turn + (i % 2) * math.pi / 2 + rng.uniform(-0.2, 0.2)
        center = Vector((x, low + size["length"] / 2 + i * pitch, z))
        link(pieces, name, center, Y, Vector((math.cos(angle), 0, math.sin(angle))),
             tint(tone, rng.uniform(0.75, 1.0)), corners, wire_sides, size, material)


# --- Decks --------------------------------------------------------------------------------


def plank(pieces, name, p0, p1, width, thickness, tone, rng, rounded=True, roll=0.012,
          caps=(True, True)):
    """A board lying on its bed: p0 and p1 are the middles of the ends of its underside."""
    p0, p1 = Vector(p0), Vector(p1)
    side, _ = axes(p1 - p0, Y)
    along = (p1 - p0).normalized()
    edge = rng.uniform(0.004, 0.009)
    rings, tints = [], []
    for point in (p0, p1):
        lean, skew = rng.uniform(-roll, roll), rng.uniform(-0.05, 0.05)
        w, t = width / 2, thickness
        if rounded:
            profile = [(-w, 0), (w, 0), (w, t - edge), (w - edge, t), (-w + edge, t), (-w, t - edge)]
            shades = (0.5, 0.5, 0.72, 1.0, 1.0, 0.72)
        else:
            profile, shades = rectangle(width, t), (0.5, 0.5, 1.0, 1.0)
            profile = [(a, b + t / 2) for a, b in profile]
        rings.append([point + side * a + Y * (b + (a * lean if b > 0 else 0)) + along * a * skew
                      for a, b in profile])
        light = rng.uniform(0.9, 1.0)
        tints.append([tint(tone, light * s) for s in shades])
    pieces.loft(name, "wood", rings, tints, caps=caps)


def board_tone(rng, tier):
    """The boards of the lowest tier are dark with damp, those of the top one are the best."""
    age = (0.78, 0.90, 1.0)[tier - 1]
    if rng.random() < (0.07, 0.06, 0.05)[tier - 1]:
        return tint(FRESH_WOOD, rng.uniform(0.85, 1.0) * age)
    tone = tint(rng.choice(WOOD_TONES), rng.uniform(0.65, 1.0) * age)
    if tier == 1 and rng.random() < 0.3:
        tone = (tone[0] * 0.82, tone[1] * 0.90, tone[2] * 0.78)
    return tone


def split(start, end, low, high, rng):
    """Cuts a length into random parts that fill it exactly. Yields start and end of each."""
    parts, total = [], 0.0
    while total < end - start:
        parts.append(rng.uniform(low, high))
        total += parts[-1]
    if len(parts) > 1 and total - (end - start) > parts[-1] / 2:
        total -= parts.pop()
    scale = (end - start) / total
    at = start
    for part in parts:
        yield at, at + part * scale
        at += part * scale


def openings(tier, side):
    """The z ranges of the holes in this deck, above the stairs of the tier below."""
    result = []
    for foot, head in STAIRS.get((tier - 1, side), ()):
        toward = math.copysign(1, head - foot)
        result.append(tuple(sorted((foot - toward * 0.14, head + toward * 0.05))))
    return result


COLUMNS = ((3.45,), (4.35,), (2.55, 5.40), (3.45, 5.40), (), (3.45,), (2.55, 4.35))


def deck(pieces, tier, side):
    rng = random.Random(f"deck {tier} {side}")
    bed = DECK_Y[tier - 1] - PLANK_BED
    widths = ((0.16, 0.32), (0.17, 0.34), (0.19, 0.33))[tier - 1]
    gaps = ((0.006, 0.022), (0.005, 0.017), (0.004, 0.012))[tier - 1]
    holes = openings(tier, side)
    fixed = sorted({-END_Z, END_Z, *(z for hole in holes for z in hole)})
    for start, end in zip(fixed, fixed[1:]):
        in_hole = (start, end) in holes
        for z0, z1 in ([(start, end)] if in_hole else split(start, end, 1.8, 4.2, rng)):
            if in_hole:
                columns = [(INNER_X, 3.45), (3.45, OPENING_X[0]), (OPENING_X[1], OUTER_X)]
            else:
                cuts = (INNER_X, *rng.choice(COLUMNS), OUTER_X)
                columns = list(zip(cuts, cuts[1:]))
            for x0, x1 in columns:
                # Under the homes the boards are wider.
                k = 1.2 if x0 > 3.0 else 1.0
                for a, b in split(z0, z1, widths[0] * k, widths[1] * k, rng):
                    gap = rng.uniform(*gaps) + (rng.uniform(0.01, 0.03) if rng.random() < 0.05 else 0.0)
                    lay_board(pieces, tier, side, bed, (x0, x1), (a, b), gap, rng)
    patches(pieces, tier, side, holes, rng)


def lay_board(pieces, tier, side, bed, across, z_range, gap, rng):
    x0, x1 = across
    left = x0 + (rng.uniform(0.006, 0.05) if x0 == INNER_X else rng.uniform(0.001, 0.007))
    right = x1 - (rng.uniform(0.0, 0.06) if x1 == OUTER_X else rng.uniform(0.001, 0.007))
    z = (z_range[0] + z_range[1]) / 2
    width = z_range[1] - z_range[0] - gap
    thickness = rng.uniform(*PLANK_THICKNESS)
    # No board lies quite square, so the gaps are wedges.
    z0, z1 = (z + rng.uniform(-0.4, 0.4) * gap for _ in range(2))
    plank(pieces, deck_name(tier, side, z), (side * left, bed, z0), (side * right, bed, z1),
          width, thickness, board_tone(rng, tier), rng, rounded=x0 < 3.0,
          # Ends that butt against another board are never seen.
          caps=(x0 in (INNER_X, OPENING_X[1]), x1 in (OUTER_X, OPENING_X[0])))
    if x0 < 3.0 and rng.random() < (1.0, 0.0, 0.5)[tier - 1]:
        for x in (left + 0.05, right - 0.05):
            for offset in (-0.3, 0.3):
                nail(pieces, tier, side, x, bed + thickness, z + offset * width, rng)


def nail(pieces, tier, side, x, y, z, rng):
    """A nail head, only its upper face."""
    r, y = rng.uniform(0.006, 0.009), y + 0.002
    ring = [Vector((side * x + a * r, y, z - b * r)) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    tone = tint((0.5, 0.42, 0.38), rng.uniform(0.7, 1.0))
    pieces.add(part_name("Iron", side, z, tier), "iron", ring, [tone] * 4, [(0, 1, 2, 3)])


def patches(pieces, tier, side, holes, rng):
    """Short boards and rusty sheets nailed over worn places."""
    top = DECK_Y[tier - 1] + 0.006
    for _ in range((9, 6, 3)[tier - 1]):
        x, z = rng.uniform(1.9, 5.8), rng.uniform(-18.5, 18.5)
        if any(a - 0.6 < z < b + 0.6 for a, b in holes):
            continue
        if rng.random() < 0.6:
            length, width = rng.uniform(0.5, 1.1), rng.uniform(0.16, 0.26)
            angle = rng.uniform(-0.12, 0.12) + rng.choice((0, math.pi / 2))
            along = Vector((math.cos(angle), 0, math.sin(angle))) * length / 2
            center = Vector((side * x, top - 0.004, z))
            plank(pieces, deck_name(tier, side, z), center - along, center + along, width, 0.022,
                  tint(rng.choice(WOOD_TONES + (FRESH_WOOD,)), rng.uniform(0.8, 1.0)), rng, roll=0.0)
        else:
            w, d, turn = rng.uniform(0.35, 0.7), rng.uniform(0.3, 0.6), rng.uniform(-0.15, 0.15)
            along = Vector((math.cos(turn), 0, math.sin(turn))) * w / 2
            center = Vector((side * x, top, z))
            bar(pieces, part_name("Iron", side, z, tier), "iron", center - along, center + along, d, 0.008,
                tint(rng.choice(RUST_TONES), rng.uniform(0.7, 1.0)))


# --- Frame under the decks ----------------------------------------------------------------


def frame(pieces, tier, side):
    rng = random.Random(f"frame {tier} {side}")
    y = DECK_Y[tier - 1] - PLANK_BED - 0.002
    depth = 0.215 if tier == 1 else 0.26
    stations = STATIONS[side]
    for z in stations:
        w, h = rng.uniform(0.17, 0.21), depth * rng.uniform(0.94, 1.0)
        tone = tint(rng.choice(WOOD_TONES), rng.uniform(0.7, 1.0))
        timber(pieces, frame_name(tier, side, z), (side * (INNER_CHAIN_X - 0.07), y - h / 2, z),
               (side * (OUTER_CHAIN_X + 0.09), y - h / 2, z), w, h, tone, rng, cuts=4)
        hanger(pieces, tier, side, z, w, h, y, rng)
        # A strap holds the place where the beam was spliced from two timbers.
        if rng.random() < 0.45:
            x = side * rng.uniform(2.9, 5.2)
            if all(abs(x - lamp[0]) > 0.35 or abs(z - lamp[2]) > 0.35 for lamp in lamps_under(tier)):
                for dx in (-0.16, 0.16):
                    strap(pieces, tier, x + dx, y, z, w, h, side, rng)
    ends = (-END_Z + 0.06, *stations, END_Z - 0.06)
    for z0, z1 in zip(ends, ends[1:]):
        for index, x in enumerate(JOISTS_X):
            joist(pieces, tier, side, x, y, z0, z1, index in (0, len(JOISTS_X) - 1), rng)
        noggins(pieces, tier, side, y, z0, z1, rng)
    for z in (-END_Z + 0.04, END_Z - 0.04):
        timber(pieces, frame_name(tier, side, z), (side * (INNER_X + 0.03), y - 0.09, z),
               (side * (OUTER_X - 0.03), y - 0.09, z), 0.06, 0.18, tint(WOOD_TONES[2], 0.8), rng, cuts=1)
    for z0, z1 in openings(tier, side):
        for z in (z0 - 0.03, z1 + 0.03):
            bar(pieces, frame_name(tier, side, z), "wood_dark", (side * 4.38, y - 0.08, z),
                (side * 5.37, y - 0.08, z), 0.05, 0.155, tint(FRESH_WOOD, 0.8))


def joist(pieces, tier, side, x, y, z0, z1, at_edge, rng):
    name = frame_name(tier, side, (z0 + z1) / 2)
    tone = tint(rng.choice(WOOD_TONES), rng.uniform(0.65, 1.0))
    a, b = z0 + 0.07, z1 - 0.07
    if b - a < 0.05:
        return
    # More lamps hang around the upper tiers, so their long joists have to be divisible.
    cuts = 2 if tier > 1 and b - a > 3.5 else 1
    if at_edge:
        h = rng.uniform(0.17, 0.195)
        timber(pieces, name, (side * x, y - h / 2, a), (side * x, y - h / 2, b), 0.095, h, tone, rng,
               cuts=cuts, chamfer=0.01)
    elif rng.random() < 0.25:
        r = rng.uniform(0.058, 0.07)
        tube(pieces, name, "wood_dark", [(side * x, y - r, a), (side * (x + rng.uniform(-0.03, 0.03)),
             y - r, (a + b) / 2), (side * x, y - r, b)], [r, r * 0.95, r * 0.86], 6, tone)
    else:
        w, h = rng.uniform(0.065, 0.10), rng.uniform(0.12, 0.165)
        bar(pieces, name, "wood_dark", (side * x, y - h / 2, a), (side * x, y - h / 2, b), w, h, tone,
            cuts=cuts)
        if b - a > 2 and rng.random() < 0.16:
            # A cracked joist gets a second one beside it.
            c = rng.uniform(a, (a + b) / 2)
            offset = side * (x - (w + 0.06) / 2)
            bar(pieces, name, "wood_dark", (offset, y - 0.075, c),
                (offset, y - 0.075, c + rng.uniform(0.9, (b - a) / 2)), 0.05, 0.145,
                tint(FRESH_WOOD, rng.uniform(0.6, 0.95)))


def noggins(pieces, tier, side, y, z0, z1, rng):
    """Short boards between the joists."""
    if z1 - z0 < 3:
        return
    middle = (z0 + z1) / 2
    for x0, x1 in zip(JOISTS_X, JOISTS_X[1:]):
        z = middle + rng.uniform(-0.25, 0.25)
        blocked = any(a - 0.1 < z < b + 0.1 for a, b in openings(tier, side))
        near_lamp = any(abs(z - lamp[2]) < 0.4 for lamp in lamps_under(tier))
        if blocked or near_lamp or rng.random() < 0.35:
            continue
        bar(pieces, frame_name(tier, side, z), "wood_dark", (side * (x0 + 0.03), y - 0.065, z),
            (side * (x1 - 0.03), y - 0.065, z), 0.04, 0.12, tint(rng.choice(WOOD_TONES), 0.85))


def lamps_under(tier):
    return common.LAYOUT["lamps"].get(f"under_tier_{tier}", [])


def lamp_hooks(pieces):
    """A hook from the deck down to each lamp."""
    tone = tint(RUST_TONES[2], 0.7)
    for tier in (2, 3):
        for x, y, z in lamps_under(tier):
            name = part_name("Iron", x, z)
            tube(pieces, name, "iron", [(x, DECK_Y[tier - 1] - PLANK_BED + 0.01, z), (x, y + 0.03, z)],
                 0.006, 5, tone, up=X)
            bar(pieces, name, "iron", (x - 0.04, DECK_Y[tier - 1] - PLANK_BED - 0.003, z),
                (x + 0.04, DECK_Y[tier - 1] - PLANK_BED - 0.003, z), 0.05, 0.006, tone)
            link(pieces, name, Vector((x, y + 0.012, z)), Y, X, tone, 6, 4,
                 {"length": 0.05, "width": 0.042, "wire": 0.005}, "iron")


# --- Chains -------------------------------------------------------------------------------


def strap(pieces, tier, x, y, z, w, h, side, rng, peak=None):
    """An iron band around a beam. With a peak it rises to an eye that carries the beam."""
    t = 0.007
    a = w / 2 + t
    corners = [(-a, 0.004 + t), (a, 0.004 + t), (a, -h - t), (-a, -h - t)]
    if peak:
        corners = [(0, peak), (a, 0.03), (a, -h - t), (-a, -h - t), (-a, 0.03)]
    # Listed clockwise in (z, y), which is counter-clockwise around the x axis.
    points = [Vector((x, y + v, z + u)) for u, v in corners]
    name = part_name("Iron", side, z, tier)
    hoop(pieces, name, "iron", points, rectangle(2 * t, 0.06),
         tint(rng.choice(RUST_TONES), rng.uniform(0.6, 0.95)), X)


def hanger(pieces, tier, side, z, w, h, y, rng):
    """What carries one beam: the inner end hangs on a chain, the outer end on a chain or,
    at two beams of three, on an iron rod. The straps belong to the beam. Chains and rods stay
    when the lowest tier rises, and their lower ends then hang below its beams."""
    index = STATIONS[side].index(z)
    name = part_name("Chains", side, z)
    peak = 0.16
    low = y + peak - 0.05
    for x, inner in ((INNER_CHAIN_X, True), (OUTER_CHAIN_X, False)):
        strap(pieces, tier, side * x, y, z, w, h, side, rng, peak)
        # From below, the chain ends in a staple under the next beam.
        high = DECK_Y[tier] - 0.29 if tier < 3 else vault_y(x) - 0.05
        if not inner and index % 3:
            rod(pieces, side, x, z, low, high, rng)
        elif tier == 3:
            chain(pieces, name, side * x, z, low, CHAIN_DETAIL_TOP if inner else high,
                  6 if inner else 4, 3, rng)
            if inner:
                chain(pieces, name, side * x, z, CHAIN_DETAIL_TOP - 0.07, high, 4, 3, rng)
        elif inner:
            chain(pieces, name, side * x, z, low, high, 8 if tier == 1 else 6, 3, rng)
        else:
            chain(pieces, name, side * x, z, low, high, 6 if tier == 1 else 4, 3, rng)
        if tier == 3:
            anchor(pieces, side, x, z, rng)


def rod(pieces, side, x, z, low, high, rng):
    tone = tint(rng.choice(RUST_TONES), rng.uniform(0.6, 0.9))
    name = part_name("Iron", side, z)
    tube(pieces, name, "iron", [(side * x, low + 0.03, z), (side * x, high + 0.12, z)], 0.014, 6, tone, up=X)
    middle = low + (high - low) * rng.uniform(0.35, 0.6)
    tube(pieces, name, "iron", [(side * x, middle, z), (side * x, middle + 0.24, z)], 0.030, 6,
         tint(tone, 0.8), up=X, caps=True)


def anchor(pieces, side, x, z, rng):
    """An iron plate in the vault with a staple for the chain."""
    half, rise = HALL["width"] / 2, HALL["vault_apex_y"] - HALL["vault_spring_y"]
    y = vault_y(x)
    normal = Vector((side * x / half ** 2, (y - HALL["vault_spring_y"]) / rise ** 2, 0)).normalized()
    center = Vector((side * x, y, z))
    tone = tint(rng.choice(RUST_TONES), 0.7)
    side_axis, top = axes(normal, Z)
    pieces.loft(part_name("Iron", side, z), "iron",
                [ring_at(center + normal * d, side_axis, top, chamfered(0.30, 0.30, 0.07))
                 for d in (-0.025, 0.05)], [tone] * 2)
    link(pieces, part_name("Iron", side, z), center - Y * 0.06, Y, Z, tone, 4, 3,
         {"length": 0.24, "width": 0.16, "wire": 0.018}, "iron")


# --- Rails --------------------------------------------------------------------------------


def post(pieces, name, x, z, low, high, rng, size=0.075):
    """A rough post with a slanted top, squared or left round. Returns its width at a height."""
    s = size * rng.uniform(0.88, 1.08)
    squared = rng.random() < 0.35
    tone = tint(rng.choice(WOOD_TONES), rng.uniform(0.65, 0.95))
    lean = Vector((0, 0, rng.uniform(-0.015, 0.015)))
    rings = []
    narrow = rng.uniform(0.84, 0.96)
    turn = rng.uniform(0, 1)
    for y, k, offset in ((low, 1.0, Vector()), (high, narrow, lean)):
        profile = chamfered(s * k, s * k, 0.012) if squared else circle(s * k * 0.53, 6, turn)
        rings.append(ring_at(Vector((x, y, z)) + offset, X, -Z, profile))
    slope = rng.uniform(-0.35, 0.35)
    rings[1] = [p + Y * (p.z - z) * slope for p in rings[1]]
    pieces.loft(name, "wood_dark", rings, [tint(tone, 0.7), tone], smooth=not squared)
    return lambda y: s * (1 + (narrow - 1) * (y - low) / (high - low))


def rope(pieces, name, a, b, rng, radius=0.011, sag=None, segments=3):
    sag = rng.uniform(0.02, 0.07) if sag is None else sag
    a, b = Vector(a), Vector(b)
    sag *= min(1.0, (b - a).length)
    points = [a.lerp(b, i / segments) - Y * sag * 4 * (i / segments) * (1 - i / segments)
              for i in range(segments + 1)]
    tube(pieces, name, "rope", points, radius, 3, tint((1.0, 0.94, 0.84), rng.uniform(0.6, 1.0)))


def rail(pieces, places, floor, base, tier, side, rng, posts=None):
    """Posts at the places (x, z) with two ropes, or a rope over a thin iron bar."""
    tops = []
    for index, (x, z) in enumerate(places):
        if posts is None or index in posts:
            height = rng.uniform(1.00, 1.12)
            width_at = post(pieces, frame_name(tier, side, z), x, z, base, floor + height, rng)
        else:
            width_at = None
        levels = (rng.uniform(0.90, 0.95), rng.uniform(0.44, 0.52))
        for y in (floor + level for level in levels if width_at):
            # The turns of the rope around the post.
            r, slope = width_at(y) * 0.53 + 0.009, rng.uniform(-0.25, 0.25)
            turns = [[p + Y * (p.x - x) * slope for p in ring_at(Vector((x, y + d, z)), X, -Z, circle(r, 6))]
                     for d in (-0.021, 0.021)]
            pieces.loft(part_name("Ropes", side, z, tier), "rope", turns,
                        [tint((0.8, 0.74, 0.65), rng.uniform(0.6, 1.0))] * 2, caps=(False, False), smooth=True)
        tops.append((x, z, levels))
    for (x0, z0, l0), (x1, z1, l1) in zip(tops, tops[1:]):
        ropes = part_name("Ropes", side, (z0 + z1) / 2, tier)
        rope(pieces, ropes, (x0, floor + l0[0], z0), (x1, floor + l1[0], z1), rng)
        if rng.random() < 0.3:
            tube(pieces, part_name("Iron", side, (z0 + z1) / 2, tier), "iron",
                 [(x0, floor + l0[1], z0), (x1, floor + l1[1], z1)], 0.009, 5, tint(rng.choice(RUST_TONES), 0.8))
        else:
            rope(pieces, ropes, (x0, floor + l0[1], z0), (x1, floor + l1[1], z1), rng)


def rails(pieces, tier, side):
    rng = random.Random(f"rails {tier} {side}")
    floor = DECK_Y[tier - 1]
    base = floor - 0.21
    gate = BRIDGE_HALF + 0.05
    spans = ((-END_Z + 0.05, BRIDGE_Z[0] - gate), (BRIDGE_Z[0] + gate, BRIDGE_Z[1] - gate),
             (BRIDGE_Z[1] + gate, END_Z - 0.05))
    for z0, z1 in spans:
        count = round((z1 - z0) / 1.6)
        places = []
        for i in range(count + 1):
            z = z0 + (z1 - z0) * i / count
            if 0 < i < count:
                z += rng.uniform(-0.2, 0.2)
                near = min(STATIONS[side], key=lambda s: abs(s - z))
                if abs(near - z) < 0.17:
                    z = near + math.copysign(0.17, z - near)
            places.append((side * RAIL_X, z))
        rail(pieces, places, floor, base, tier, side, rng)
        if rng.random() < 0.8:
            coil(pieces, tier, side, places[rng.randrange(1, count)], floor, rng)
    for end in (-1, 1):
        for places in end_rail(tier, side, end):
            rail(pieces, places, floor, base, tier, side, rng)


def end_rail(tier, side, end):
    """The posts across the end of a gallery, as one list of places (x, z) for each unbroken
    piece of the rail. Where a landing begins, the rail turns and goes on beside it to the wall."""
    z = end * (END_Z + END_RAIL_GAP)

    def across(*xs):
        return [(side * x, z) for x in xs]

    ladder = next((abs(x) for x, at in LONG_LADDERS["places"] if x * side > 0 and at * end > 0), None)
    if tier == 2 and side > 0:
        low, high = LANDINGS["x"][0] + 0.03, LANDINGS["x"][1] - 0.03
        # The last posts keep clear of the string course on the wall, and at the other end of the boards
        # that slide along the wall before the upper walkway.
        begin, wall = LANDINGS["z"]
        last = wall - (0.26 if end > 0 else 0.64)
        middle, last = end * (begin + 0.532 * (last - begin)), end * last
        return [across(1.58, low) + [(low, middle), (low, last)],
                [(high, last), (high, middle)] + across(high, 4.95, 6.42)]
    if tier == 2 and ladder:
        reach = LADDER_GAP / 2 + 0.05
        return [across(1.58, ladder - reach), across(ladder + reach, 5.1, 6.42)]
    if tier == 1 and ladder:
        # The long ladder passes close outside of this rail, so no post stands behind it.
        return [across(1.58, ladder - 0.45, 4.65, 6.42)]
    return [across(1.58, 3.2, 4.85, 6.42)]


def coil(pieces, tier, side, place, floor, rng):
    """A spare rope hung on a post, on the side of the canal."""
    x, z = place
    for turn in range(3):
        r = 0.13 + 0.012 * turn
        center = Vector((x - side * (0.052 + 0.016 * turn), floor + 0.76 - 0.02 * turn, z))
        # Its own weight pulls the coil long and wide at the bottom.
        points = [center + Vector((0, 1.3 * r * math.sin(t), -r * math.cos(t) * (0.8 - 0.25 * math.sin(t))))
                  for t in (math.tau * i / 12 for i in range(12))]
        hoop(pieces, part_name("Ropes", side, z, tier), "rope", points, circle(0.012, 3),
             tint((1.0, 0.92, 0.8), rng.uniform(0.7, 1.0)), X, smooth=True)


# --- Bridges ------------------------------------------------------------------------------


def bridge(pieces, tier, z):
    """A cross bridge over the canal. It belongs to the chunk of the left gallery."""
    rng = random.Random(f"bridge {tier} {z}")
    floor = DECK_Y[tier - 1]
    bed = floor - PLANK_BED
    for dz in (-0.6, 0.0, 0.6):
        timber(pieces, frame_name(tier, -1, z), (-INNER_X - 0.08, bed - 0.095, z + dz),
               (INNER_X + 0.08, bed - 0.095, z + dz), 0.12, 0.185,
               tint(rng.choice(WOOD_TONES), 0.85), rng)
    for x0, x1 in split(-INNER_X, INNER_X, 0.15, 0.27, rng):
        x, width = (x0 + x1) / 2, x1 - x0 - rng.uniform(0.006, 0.018)
        thickness = rng.uniform(*PLANK_THICKNESS)
        reach = [BRIDGE_HALF + rng.uniform(-0.02, 0.05) for _ in range(2)]
        plank(pieces, deck_name(tier, -1, z), (x, bed, z - reach[0]), (x, bed, z + reach[1]),
              width, thickness, board_tone(rng, tier), rng)
        for dz in (-0.6, 0.6):
            nail(pieces, tier, -1, -x, bed + thickness, z + dz, rng)
    for end in (-1, 1):
        edge = z + end * (BRIDGE_HALF + 0.05)
        # The posts at both ends are the last posts of the gallery rails.
        rail(pieces, [(x, edge) for x in (-RAIL_X, -0.02, RAIL_X)], floor, floor - 0.21, tier, -1,
             rng, posts=(1,))


def footbridge(pieces):
    """The plank footbridge over the canal at the arrival end, level with the quays."""
    rng = random.Random("footbridge")
    z, floor, half = FOOTBRIDGE["z"], FOOTBRIDGE["y"], FOOTBRIDGE["width"] / 2
    reach = HALL["canal_half_width"]
    bed = floor - PLANK_BED
    for dz in (-0.72, 0.0, 0.72):
        timber(pieces, "EndBridge", (-reach - 0.02, bed - 0.1, z + dz), (reach + 0.02, bed - 0.1, z + dz),
               0.16, 0.19, tint(rng.choice(WOOD_TONES), 0.75), rng, cuts=5)
    for x0, x1 in split(-reach, reach, 0.16, 0.30, rng):
        x, width = (x0 + x1) / 2, x1 - x0 - rng.uniform(0.006, 0.02)
        ends = [half + rng.uniform(-0.03, 0.04) for _ in range(2)]
        plank(pieces, "EndBridge", (x, bed, z - ends[0]), (x, bed, z + ends[1]), width,
              rng.uniform(*PLANK_THICKNESS), board_tone(rng, 1), rng)
    for x in (-reach - 0.02, reach + 0.02):
        plank(pieces, "EndBridge", (x, floor + 0.002, z - half - 0.05), (x, floor + 0.002, z + half + 0.05),
              0.24, 0.024, tint(FRESH_WOOD, 0.8), rng, roll=0.0)
    xs = (-2.85, -1.45, 0.0, 1.45, 2.85)
    low = floor - 0.22
    rail(pieces, [(x, z - half + 0.05) for x in xs], floor, low, 0, 1, rng)
    # Boats land in the middle of the outer side, so its rail is open there.
    for part in (xs[:2], xs[3:]):
        rail(pieces, [(x, z + half - 0.05) for x in part], floor, low, 0, 1, rng)


def landing(pieces, end):
    """Boards from the end of the middle tier to the door in the end wall. Their beams hang in
    iron stirrups at the tier and are let into the wall above a ledger on brackets. The rail is
    part of the end rail of the tier."""
    rng = random.Random(f"landing {end}")
    (x0, x1), (z0, z1) = LANDINGS["x"], LANDINGS["z"]
    bed = LANDINGS["y"] - PLANK_BED
    boards, wood, iron = deck_name(2, 1, end * z1), frame_name(2, 1, end * z1), part_name("Iron", 1, end * z1)
    for a, b in split(z0, z1, 0.17, 0.34, rng):
        z, width = end * (a + b) / 2, b - a - rng.uniform(0.005, 0.014)
        plank(pieces, boards, (x0 - rng.uniform(0.0, 0.03), bed, z), (x1 + rng.uniform(0.0, 0.03), bed, z), width,
              rng.uniform(*PLANK_THICKNESS), board_tone(rng, 2), rng)
    top, w, h = bed - 0.002, 0.11, 0.18
    rust = tint(RUST_TONES[2], 0.8)
    for x in (x0 + 0.15, (x0 + x1) / 2, x1 - 0.15):
        timber(pieces, wood, (x, top - h / 2, end * (z0 - 0.005)), (x, top - h / 2, end * (z1 + 0.05)), w, h,
               tint(rng.choice(WOOD_TONES), 0.8), rng, cuts=1)
        z = end * (z0 + 0.03)
        for side in (-1, 1):
            across = x + side * (w / 2 + 0.004)
            bar(pieces, iron, "iron", (across, top - h - 0.008, z), (across, top - 0.02, z), 0.05, 0.007, rust, up=X)
        bar(pieces, iron, "iron", (x - w / 2, top - h - 0.004, z), (x + w / 2, top - h - 0.004, z), 0.05, 0.007, rust)
    ledger = Vector(((x0 + x1) / 2, top - h - 0.06, end * (z1 - 0.10)))
    timber(pieces, wood, ledger - X * 0.80, ledger + X * 0.80, 0.12, 0.12, tint(WOOD_TONES[1], 0.8), rng, cuts=1)
    for x in (-0.62, 0.62):
        foot = ledger + Vector((x, -0.42, end * 0.12))
        bar(pieces, iron, "iron", foot, ledger + Vector((x, -0.066, -end * 0.05)), 0.05, 0.016, rust, up=X)


# --- Ways up ------------------------------------------------------------------------------


def stair(pieces, tier, side, foot, head):
    """A steep stair along z through the opening in the next deck."""
    rng = random.Random(f"stair {tier} {side} {foot}")
    low, high = DECK_Y[tier - 1], DECK_Y[tier]
    # It hangs from the upper tier, so the stairs from the lowest tier do not rise with it.
    middle_z = (foot + head) / 2
    name = part_name("Stairs1", side, middle_z) if tier == 1 else frame_name(tier, side, middle_z)
    middle = side * sum(OPENING_X) / 2
    a, b = Vector((middle, low, foot)), Vector((middle, high - 0.03, head))
    along = (b - a).normalized()
    outward = Vector((0, along.z, -along.y)) * math.copysign(1, along.z)
    tone = tint(rng.choice(WOOD_TONES), 0.85)
    for x in (-0.36, 0.36):
        bar(pieces, name, "wood_dark", a + X * x, b + X * x, 0.045, 0.17, tone, up=outward)
    steps = 12
    for i in range(1, steps):
        center = a.lerp(b, i / steps)
        bar(pieces, name, "wood", center + X * -0.337, center + X * 0.337, rng.uniform(0.15, 0.18), 0.032,
            tint(rng.choice(WOOD_TONES), rng.uniform(0.7, 1.0)))
    opening = next(o for o in openings(tier + 1, side) if o[0] <= (foot + head) / 2 <= o[1])
    z_foot, z_head = (opening if foot < head else opening[::-1])
    sign = math.copysign(1, head - foot)
    x0, x1 = side * (OPENING_X[0] - 0.045), side * (OPENING_X[1] + 0.045)
    places = [(x0, z_head - sign * 0.03), (x0, z_foot - sign * 0.045), (x1, z_foot - sign * 0.045),
              (x1, z_head - sign * 0.03)]
    rail(pieces, places, high, high - 0.05, tier + 1, side, rng)


def quay_ladder(pieces, side, z):
    """A ladder from the quay to the outer edge of the lowest tier. Its poles rise above the
    deck as handholds. It stands on the quay and stays there when the tier rises."""
    rng = random.Random(f"ladder {side} {z}")
    name = part_name("Ladders", side, z)
    foot = Vector((side * QUAY_LADDERS["foot_x"], QUAY_Y, z))
    edge = Vector((side * QUAY_LADDERS["edge_x"], DECK_Y[0], z))
    along = (edge - foot).normalized()
    top = edge + along * 0.95
    for dz in (-0.27, 0.27):
        tube(pieces, name, "wood_dark", [foot + Z * dz, edge + Z * dz * 0.94, top + Z * dz * 0.92],
             [0.042, 0.036, 0.030], 7, tint(rng.choice(WOOD_TONES), 0.9), up=Z, caps=True)
    length = (edge - foot).length
    for i in range(1, 8):
        center = foot + along * (length * i / 7.4)
        tube(pieces, name, "wood_dark", [center - Z * 0.29, center + Z * 0.29], 0.019, 6,
             tint(rng.choice(WOOD_TONES), rng.uniform(0.8, 1.0)), caps=True)
    for dz in (-0.27, 0.27):
        # The rope that ties the ladder to the edge of the deck.
        for lift in (-0.03, 0.0, 0.03):
            center = edge + Z * dz * 0.94 + along * lift
            ring = [center + Vector((a, 0, -b)) for a, b in circle(0.046, 6)]
            # Part of the ladder: if the lowest tier is lost, nothing of it may stay in the air.
            hoop(pieces, name, "rope", ring, circle(0.011, 3),
                 tint((0.95, 0.88, 0.76), 0.8), Y, smooth=True)


def long_ladder(pieces, x, z):
    """An upright iron ladder from the quay past the lowest tier to a gap in the end rail of
    the middle tier. One climbs it on the side of the end wall. Above the deck its poles
    stand further apart and are handholds."""
    rng = random.Random(f"long ladder {x} {z}")
    name, end = part_name("Ladders", x, z), math.copysign(1, z)
    bottom, top, half = LONG_LADDERS["bottom_y"], LONG_LADDERS["top_y"], LONG_LADDERS["width"] / 2
    tone = tint(RUST_TONES[2], 0.9)
    wide, low, high = half + 0.08, top - 0.30, top - 0.02

    def reach(y):
        return half + (wide - half) * max(0.0, y - low) / (high - low)

    for side in (-1, 1):
        points = [(x + side * out, y, z) for out, y in (
            (half, bottom), (half, low), (wide, high), (wide, top + 0.98))]
        tube(pieces, name, "iron", points, 0.02, 7, tone, up=X, caps=True)
        foot = Vector((x + side * half, bottom + 0.005, z))
        bar(pieces, name, "iron", foot - X * 0.05, foot + X * 0.05, 0.1, 0.01, tint(tone, 0.8))
        # A flat iron ties the pole to the end of the frame.
        tie = Vector((x + side * reach(top - 0.16), top - 0.16, z))
        bar(pieces, name, "iron", tie, tie - Z * end * (abs(z) - END_Z + 0.02), 0.045, 0.008, tint(tone, 0.8), up=X)
    count, radius = 19, 0.012
    for i in range(1, count + 1):
        y = bottom + (top - radius - bottom) * i / count
        tube(pieces, name, "iron", [(x - reach(y), y, z), (x + reach(y), y, z)], radius, 6,
             tint(RUST_TONES[0], rng.uniform(0.7, 0.95)))
    # A narrow board closes the slit between the deck and the ladder.
    gap = abs(z) - 0.022 - END_Z
    middle, bed = z - end * (0.022 + gap / 2), DECK_Y[1] - PLANK_BED
    plank(pieces, deck_name(2, x, z), (x - half - 0.08, bed, middle), (x + half + 0.08, bed, middle), gap - 0.008,
          0.04, tint(WOOD_TONES[0], 0.8), rng, roll=0.0)


# --- Winches ------------------------------------------------------------------------------


def disc(pieces, name, material, center, radius, thickness, sides, tone, teeth=0.0):
    """A wheel on an axle along x. Each tooth takes two points of the rim, each gap two more."""
    outer = 1.0 + teeth / radius
    profile = [(a * outer, b * outer) if i % 4 < 2 else (a, b)
               for i, (a, b) in enumerate(circle(radius, sides))]
    side, up = axes(X, Y)
    pieces.loft(name, material, [ring_at(center + X * d, side, up, profile)
                                 for d in (-thickness / 2, thickness / 2)], [tone] * 2)


def winch(pieces, side, end):
    """A hand winch on the end beam of the lowest tier, with which it rises. Its rope runs over
    a sheave under the second tier and back down to the beam."""
    rng = random.Random(f"winch {side} {end}")
    floor = DECK_Y[0]
    axle = Vector((side * WINCH_X, floor + 0.72, end * WINCH_Z))
    iron, ropes = part_name("Iron", side, axle.z, 1), part_name("Ropes", side, axle.z, 1)
    wood = frame_name(1, side, axle.z)
    dark, rust = tint(RUST_TONES[2], 0.7), tint(RUST_TONES[0], 0.85)
    for dz in (-0.19, 0.19):
        timber(pieces, wood, axle + Vector((-0.72, -0.67, dz)), axle + Vector((0.72, -0.67, dz)),
               0.11, 0.10, tint(WOOD_TONES[2], 0.8), rng, cuts=1)
    for x in (-0.46, 0.46):
        # Cheeks: iron plates, wide at the foot, narrow at the axle.
        outline = [(-0.26, -0.62), (0.26, -0.62), (0.10, 0.09), (0.05, 0.13), (-0.05, 0.13), (-0.10, 0.09)]
        across, up = axes(X, Y)
        pieces.loft(iron, "iron", [ring_at(axle + X * (x + d), across, up, outline)
                                   for d in (-0.008, 0.008)], [rust] * 2)
    drum = 0.085
    tube(pieces, wood, "wood_dark", [axle - X * 0.44, axle + X * 0.44], drum, 10, tint(WOOD_TONES[1], 0.9))
    for x in (-0.40, 0.40):
        disc(pieces, iron, "iron", axle + X * x, 0.16, 0.014, 14, dark)
    turns, wound = 7, 8
    helix = []
    for i in range(turns * wound + 1):
        t = math.tau * i / wound
        helix.append(axle + Vector((-0.30 + 0.034 * i / wound, (drum + 0.014) * math.sin(t),
                                    (drum + 0.014) * math.cos(t) * -end)))
    tube(pieces, ropes, "rope", helix, 0.017, 4, tint((1.0, 0.92, 0.78), 0.8), up=X)
    disc(pieces, iron, "iron", axle + X * 0.51, 0.235, 0.03, 48, rust, teeth=0.018)
    shaft = axle + Vector((0, 0.06, -end * 0.293))
    tube(pieces, iron, "iron", [shaft - X * 0.62, shaft + X * 0.62], 0.016, 6, dark, caps=True)
    disc(pieces, iron, "iron", shaft + X * 0.51, 0.052, 0.036, 20, dark, teeth=0.016)
    for hand, turn in ((-1, 0.7), (1, 0.7 + math.pi)):
        start = shaft + X * hand * 0.61
        arm = Vector((0, math.sin(turn), math.cos(turn))) * 0.30
        bar(pieces, iron, "iron", start, start + arm, 0.018, 0.034, dark, up=X)
        tube(pieces, wood, "wood_dark", [start + arm - X * hand * 0.01, start + arm + X * hand * 0.17],
             0.019, 7, FRESH_WOOD, caps=True)
    falls(pieces, side, end, axle, drum, rng)


def falls(pieces, side, end, axle, drum, rng):
    """The rope from the drum over the sheave down to a rod on the deck. The sheave stays when
    the tier rises, so both hanging parts of the rope are a mesh of their own. They are equally
    long and its origin lies between them on the axle of the sheave, so one scale along y
    shortens both by what the tier has risen."""
    iron, rising = part_name("Iron", side, axle.z), part_name("Iron", side, axle.z, 1)
    dark = tint(RUST_TONES[2], 0.7)
    beam = DECK_Y[1] - PLANK_BED - 0.26
    radius = 0.13
    near = axle.z - end * (drum + 0.014)
    wheel = Vector((axle.x - 0.06, beam - 0.27, near + end * radius))
    disc(pieces, iron, "iron", wheel, radius - 0.012, 0.03, 14, dark)
    for x in (-0.03, 0.03):
        bar(pieces, iron, "iron", wheel + X * x - Y * 0.05, wheel + X * x + Y * 0.30, 0.012, 0.07, dark, up=Z)
    arc = [wheel + Vector((0, radius * math.sin(t), -end * radius * math.cos(t)))
           for t in (math.pi * i / 6 for i in range(7))]
    tone = tint((1.0, 0.92, 0.78), 0.85)
    tube(pieces, part_name("Ropes", side, axle.z), "rope", [arc[0] - Y * 0.02, *arc, arc[-1] - Y * 0.02],
         0.017, 6, tone, up=X)
    hanging = f"WinchRope_{region(side, axle.z)}"
    pieces.origins[hanging] = wheel
    for top in (arc[0], arc[-1]):
        tube(pieces, hanging, "rope", [top, Vector((top.x, axle.y, top.z))], 0.017, 6, tone, up=X, caps=True)
    # The rod reaches up from the eye in the deck to the height of the drum.
    eye = Vector((wheel.x, DECK_Y[0] + 0.17, arc[-1].z))
    ring = Vector((wheel.x, axle.y - 0.045, arc[-1].z))
    size = {"length": 0.16, "width": 0.1, "wire": 0.012}
    link(pieces, rising, eye, Y, X, dark, 6, 4, size, "iron")
    link(pieces, rising, ring, Y, X, dark, 6, 4, size, "iron")
    tube(pieces, rising, "iron", [eye + Y * 0.07, ring - Y * 0.07], 0.011, 6, dark, up=X)


# ------------------------------------------------------------------------------------------


def build():
    pieces = Pieces()
    for tier in range(1, len(DECK_Y) + 1):
        for side in (-1, 1):
            deck(pieces, tier, side)
            frame(pieces, tier, side)
            rails(pieces, tier, side)
        for z in BRIDGE_Z:
            bridge(pieces, tier, z)
    footbridge(pieces)
    for end in (-1, 1):
        landing(pieces, end)
    lamp_hooks(pieces)
    for (tier, side), flights in STAIRS.items():
        for foot, head in flights:
            stair(pieces, tier, side, foot, head)
    for side, z in QUAY_LADDERS["places"]:
        quay_ladder(pieces, side, z)
    for x, z in LONG_LADDERS["places"]:
        long_ladder(pieces, x, z)
    for side in (-1, 1):
        for end in (-1, 1):
            winch(pieces, side, end)
    totals = pieces.build()
    print(f"[poltva] tiers: {sum(totals.values())} triangles, {len(pieces.objects)} objects, {totals}")
    common.split_for_lamps()
    common.gather_under("LowestTier", rises)
    common.export("hall_tiers.glb")


common.run(build)
