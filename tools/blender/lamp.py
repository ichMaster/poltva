"""The lights of the station: lamp.glb, oil_lantern.glb and street_slot.glb.

A station lamp is a glass jar in a wire cage under an enamel bowl, hung on a short chain.

The origin is the top of the hanger and the glass centre lies 0.4 m below it. The parts are
separate objects, because a lamp shows only some of them:
  Lamp            ring, chain, socket, cable and cage; always shown
  LampShade       the enamel bowl
  LampGlass       the glowing jar
  LampHook        eye bolt that reaches up into a deck 0.15 m above the origin
  LampBracket     wall arm that reaches 0.4 m back, along -Z
  LampSuspension  wire rope that reaches 1.75 m up, into the vault
  LampEye         eye and clamp for a rope of another length
  LampRope        1 m of wire rope and cable upwards; stretched to the length it needs
  LampRose        cap where that rope enters the ceiling, at the origin
  LampNail        hook on a small plate, for a lamp close to a wall 0.12 m back, along -Z

The oil lantern of the footbridge is an iron street lantern with four panes under a small roof
of sheet metal, which a wall 0.2 m behind it carries. The origin is the middle of its panes.
  LanternBody, LanternPanes

The street slot is a small iron grating in a ceiling, through which some light of the street
falls into the shaft of the water marks. The origin is the middle of its hole, in the ceiling.
  SlotBars, SlotSky"""

import math
import pathlib
import random
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402

GLASS_Y = -0.4
SHARP_ANGLE = math.radians(50)

WHITE = (1.0, 1.0, 1.0)
CABLE = (0.22, 0.2, 0.19)
ENAMEL_OUTSIDE = (0.34, 0.47, 0.41)
ENAMEL_INSIDE = (1.0, 0.98, 0.92)
CHIP = (0.24, 0.13, 0.08)


def add(a, b):
    return tuple(x + y for x, y in zip(a, b))


def sub(a, b):
    return tuple(x - y for x, y in zip(a, b))


def scale(a, factor):
    return tuple(x * factor for x in a)


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def dot(a, b):
    return sum(x * y for x, y in zip(a, b))


def unit(a):
    length = math.sqrt(dot(a, a))
    return scale(a, 1.0 / length)


def surface(name, vertices, faces, material_name, colours):
    """A smooth mesh with a colour per vertex and hard edges where the angle is sharp."""
    obj = common.mesh_object(name, vertices, faces, material_name)
    attribute = obj.data.color_attributes.new(name="Color", type="FLOAT_COLOR", domain="POINT")
    for index, colour in enumerate(colours):
        attribute.data[index].color = (*colour, 1.0)
    obj.data.color_attributes.active_color = attribute
    obj.data.shade_smooth()
    obj.data.set_sharp_from_angle(angle=SHARP_ANGLE)
    return obj


def tube(name, path, radius, sides, material_name="iron", closed=False, colour=WHITE):
    """A round bar along a path. An open bar gets flat ends."""
    count = len(path)
    tangents = []
    for i in range(count):
        before = path[i - 1] if closed or i > 0 else path[i]
        after = path[(i + 1) % count] if closed or i < count - 1 else path[i]
        tangents.append(unit(sub(after, before)))
    helper = (0.0, 1.0, 0.0) if abs(tangents[0][1]) < 0.9 else (1.0, 0.0, 0.0)
    normal = unit(cross(helper, tangents[0]))
    vertices = []
    for point, tangent in zip(path, tangents):
        normal = unit(sub(normal, scale(tangent, dot(normal, tangent))))
        side = cross(tangent, normal)
        for s in range(sides):
            angle = math.tau * s / sides
            offset = add(scale(normal, math.cos(angle) * radius), scale(side, math.sin(angle) * radius))
            vertices.append(add(point, offset))
    faces = []
    for i in range(count if closed else count - 1):
        lower, upper = i * sides, ((i + 1) % count) * sides
        for s in range(sides):
            t = (s + 1) % sides
            faces.append((upper + s, lower + s, lower + t, upper + t))
    if not closed:
        faces.append(tuple(reversed(range(sides))))
        faces.append(tuple(range((count - 1) * sides, count * sides)))
    return surface(name, vertices, faces, material_name, [colour] * len(vertices))


def lathe(name, profile, segments, material_name, colour_at=None, shape=None):
    """Turns a profile of (radius, y) around the Y axis. The profile runs down the outside
    and, for a hollow part, back up the inside. A radius of zero closes the end."""
    vertices, rings, colours = [], [], []
    for index, (radius, y) in enumerate(profile):
        ring = []
        for s in range(segments if radius > 0 else 1):
            angle = math.tau * s / segments
            r, height = shape(index, angle, radius, y) if shape else (radius, y)
            ring.append(len(vertices))
            vertices.append((r * math.cos(angle), height, r * math.sin(angle)))
            colours.append(colour_at(index, angle) if colour_at else WHITE)
        rings.append(ring)
    faces = []
    for a, b in zip(rings, rings[1:]):
        for s in range(segments):
            t = (s + 1) % segments
            if len(a) == 1:
                faces.append((a[0], b[t], b[s]))
            elif len(b) == 1:
                faces.append((a[t], b[0], a[s]))
            else:
                faces.append((a[t], b[t], b[s], a[s]))
    return surface(name, vertices, faces, material_name, colours)


def circle(center, radius, count, axis_a, axis_b):
    return [add(center, add(scale(axis_a, math.cos(math.tau * i / count) * radius),
                            scale(axis_b, math.sin(math.tau * i / count) * radius)))
            for i in range(count)]


def chain_link(name, y, half_height, turned):
    """An oval link centred at height y."""
    across = (0.0, 0.0, 1.0) if turned else (1.0, 0.0, 0.0)
    path = []
    for i in range(8):
        angle = math.tau * i / 8
        path.append(add(scale(across, math.sin(angle) * 0.012),
                        (0.0, y + math.cos(angle) * half_height, 0.0)))
    return tube(name, path, 0.0035, 4, closed=True)


def body():
    parts = [tube("ring", circle((0, -0.018, 0), 0.018, 12, (1, 0, 0), (0, 1, 0)), 0.0045, 5, closed=True)]
    for i in range(3):
        parts.append(chain_link(f"link{i}", -0.058 - i * 0.036, 0.022, turned=i % 2 == 0))
    # Hook between the chain and the socket.
    parts.append(tube("hook", [(0.0, -0.205, 0.0), (0.0, -0.182, 0.0), (0.012, -0.172, 0.0),
                               (0.014, -0.158, 0.0), (0.0, -0.148, 0.0), (-0.012, -0.156, 0.0)], 0.004, 5))
    parts.append(lathe("socket", [(0.0, -0.196), (0.02, -0.196), (0.026, -0.206), (0.03, -0.236),
                                  (0.052, -0.244), (0.062, -0.262), (0.062, -0.298), (0.0, -0.298)],
                       12, "lamp_metal"))
    parts.append(tube("cable", [(0.004, 0.0, -0.012), (0.018, -0.05, -0.018), (-0.012, -0.1, -0.02),
                                (0.014, -0.15, -0.024), (0.03, -0.19, -0.02), (0.022, -0.225, -0.006)],
                      0.0045, 4, colour=CABLE))
    # Cage: bent wires from a collar on the socket to a ring under the glass.
    collar_y, belt_y, foot_y = -0.29, -0.4, -0.512
    parts.append(tube("collar", circle((0, collar_y, 0), 0.068, 12, (1, 0, 0), (0, 0, 1)), 0.004, 4, closed=True))
    parts.append(tube("belt", circle((0, belt_y, 0), 0.079, 12, (1, 0, 0), (0, 0, 1)), 0.0028, 3, closed=True))
    parts.append(tube("foot", circle((0, foot_y, 0), 0.026, 6, (1, 0, 0), (0, 0, 1)), 0.0032, 3, closed=True))
    rng = random.Random(7)
    for i in range(6):
        angle = math.tau * (i + 0.5) / 6 + rng.uniform(-0.09, 0.09)
        bow = rng.uniform(-0.003, 0.004)
        path = [(r * math.cos(angle), y, r * math.sin(angle)) for r, y in
                ((0.068, collar_y), (0.076 + bow, belt_y), (0.071 + bow, -0.46), (0.052, -0.499), (0.026, foot_y))]
        parts.append(tube(f"wire{i}", path, 0.0028, 3))
    return common.join("Lamp", parts)


def shade():
    """An old enamel bowl with a hole for the socket: dented, chipped at the rim."""
    rng = random.Random(3)
    segments = 18
    dents = [rng.uniform(-0.004, 0.004) for _ in range(segments)]
    chips = {rng.randrange(segments) for _ in range(5)}
    profile = [(0.031, -0.238), (0.09, -0.244), (0.143, -0.27), (0.176, -0.309), (0.184, -0.311),
               (0.183, -0.317), (0.172, -0.315), (0.139, -0.276), (0.088, -0.25), (0.031, -0.244)]
    outside = 4

    def shape(index, angle, radius, y):
        weight = max(0.0, radius - 0.09) / 0.09
        dent = dents[round(angle / math.tau * segments) % segments] * weight
        return radius + dent, y + dent * 1.4 + 0.006 * weight * math.sin(angle * 2.0 + 0.6)

    def colour_at(index, angle):
        if index in (3, 4, 5) and round(angle / math.tau * segments) % segments in chips:
            return CHIP
        return ENAMEL_OUTSIDE if index <= outside else ENAMEL_INSIDE

    return lathe("LampShade", profile, segments, "lamp_metal", colour_at, shape)


def glass():
    profile = [(0.052, -0.297), (0.058, -0.33), (0.06, GLASS_Y), (0.056, -0.45), (0.042, -0.483),
               (0.02, -0.499), (0.0, -0.503)]
    return lathe("LampGlass", profile, 12, "lamp_glass")


def hook():
    return tube("LampHook", [(0.0, 0.17, 0.0), (0.0, 0.03, 0.0), (0.014, 0.012, 0.0), (0.012, -0.012, 0.0),
                             (-0.004, -0.017, 0.0), (-0.014, -0.004, 0.0)], 0.0055, 6)


def bracket():
    """A flat arm with a brace, screwed to a wall 0.4 m behind the lamp."""
    parts = [
        common.box("plate", (0, -0.06, -0.385), (0.09, 0.26, 0.034), "iron"),
        common.box("arm", (0, 0.006, -0.19), (0.012, 0.03, 0.4), "iron"),
        tube("brace", [(0, -0.16, -0.39), (0, -0.13, -0.3), (0, -0.07, -0.2), (0, -0.008, -0.12)], 0.007, 6),
        tube("bolt_top", [(0, 0.046, -0.375), (0, 0.046, -0.358)], 0.012, 6),
        tube("bolt_bottom", [(0, -0.166, -0.375), (0, -0.166, -0.356)], 0.012, 6),
    ]
    for part in parts[:2]:
        attribute = part.data.color_attributes.new(name="Color", type="FLOAT_COLOR", domain="POINT")
        for item in attribute.data:
            item.color = (1.0, 1.0, 1.0, 1.0)
        part.data.color_attributes.active_color = attribute
    return common.join("LampBracket", parts)


def eye():
    return [
        tube("eye", circle((0, 0.008, 0), 0.02, 10, (0, 0, 1), (0, 1, 0)), 0.005, 4, closed=True),
        tube("clamp", [(0.0, 0.03, 0.0), (0.0, 0.085, 0.0)], 0.011, 6),
    ]


def suspension():
    parts = [
        tube("rope", [(0.0, 1.75, 0.0), (0.004, 1.1, 0.002), (-0.003, 0.5, 0.004), (0.0, 0.03, 0.0)], 0.006, 5),
        *eye(),
        tube("slack_cable", [(0.012, 1.75, 0.004), (0.03, 1.2, 0.01), (0.012, 0.7, -0.012), (0.026, 0.3, -0.016),
                             (0.004, 0.0, -0.012)], 0.0045, 4, colour=CABLE),
    ]
    return common.join("LampSuspension", parts)


def rope():
    """Goes straight up and has nothing across it, so that it can be stretched."""
    parts = [
        tube("rope", [(0.0, 1.0, 0.0), (0.004, 0.62, 0.002), (-0.003, 0.28, 0.004), (0.0, 0.0, 0.0)], 0.006, 5),
        tube("slack_cable", [(0.012, 1.0, 0.004), (0.026, 0.72, 0.01), (0.012, 0.46, -0.012), (0.024, 0.2, -0.016),
                             (0.004, 0.0, -0.012)], 0.0045, 4, colour=CABLE),
    ]
    return common.join("LampRope", parts)


def rose():
    return lathe("LampRose", [(0.0, 0.0), (0.045, 0.0), (0.043, -0.012), (0.02, -0.022), (0.012, -0.04),
                              (0.0, -0.04)][::-1], 10, "iron")


def nail():
    """A plate on two bolts with a bent hook that carries the ring of the lamp."""
    plate = common.box("plate", (0, 0.01, -0.113), (0.07, 0.13, 0.014), "iron")
    attribute = plate.data.color_attributes.new(name="Color", type="FLOAT_COLOR", domain="POINT")
    for item in attribute.data:
        item.color = (1.0, 1.0, 1.0, 1.0)
    plate.data.color_attributes.active_color = attribute
    parts = [
        plate,
        tube("peg", [(0, 0.03, -0.108), (0, 0.022, -0.05), (0, 0.0, -0.012), (0, -0.006, 0.004), (0, 0.012, 0.016)],
             0.006, 6),
        tube("bolt_top", [(0, 0.056, -0.108), (0, 0.056, -0.096)], 0.009, 6),
        tube("bolt_bottom", [(0, -0.036, -0.108), (0, -0.036, -0.096)], 0.009, 6),
    ]
    return common.join("LampNail", parts)


# Half the width of the panes at their top and bottom edge, and the height of these edges.
PANE_TOP, PANE_BOTTOM = (0.145, 0.15), (0.1, -0.17)


def square(half, y):
    return [(half, y, half), (-half, y, half), (-half, y, -half), (half, y, -half)]


def panes():
    """Four panes, each with its own piece of the UV map: the flame is painted on the glass."""
    top, bottom = square(*PANE_TOP), square(*PANE_BOTTOM)
    vertices, faces, uvs = [], [], []
    for i in range(4):
        j = (i + 1) % 4
        first = len(vertices)
        vertices += [bottom[i], bottom[j], top[j], top[i]]
        faces.append((first + 3, first + 2, first + 1, first))
        narrow = 0.5 * PANE_BOTTOM[0] / PANE_TOP[0]
        uvs += [(0.5 - narrow, 0.0), (0.5 + narrow, 0.0), (1.0, 1.0), (0.0, 1.0)]
    obj = common.mesh_object("LanternPanes", vertices, faces, "oil_lantern_glass")
    layer = obj.data.uv_layers.new(name="UVMap")
    for loop in obj.data.loops:
        layer.data[loop.index].uv = uvs[loop.vertex_index]
    return obj


def plates(name, rings, material_name, colour=WHITE):
    """Sheet metal between squares of (half width, height), seen from outside and from below."""
    vertices, faces = [], []
    for half, y in rings:
        vertices += square(half, y)
    for ring in range(len(rings) - 1):
        for i in range(4):
            j = (i + 1) % 4
            a, b = ring * 4, ring * 4 + 4
            faces.append((a + i, a + j, b + j, b + i))
    return surface(name, vertices, faces, material_name, [colour] * len(vertices))


def oil_lantern():
    top, bottom = square(*PANE_TOP), square(*PANE_BOTTOM)
    parts = []
    for i in range(4):
        j = (i + 1) % 4
        parts.append(tube(f"corner{i}", [bottom[i], top[i]], 0.0085, 5))
        parts.append(tube(f"sill{i}", [bottom[i], bottom[j]], 0.0085, 5))
        parts.append(tube(f"head{i}", [top[i], top[j]], 0.0095, 5))
        middle_low = scale(add(bottom[i], bottom[j]), 0.5)
        middle_high = scale(add(top[i], top[j]), 0.5)
        parts.append(tube(f"bar{i}", [scale(middle_low, 1.0), middle_high], 0.0045, 4))
    # The roof of the lantern with its chimney, and the tray for the oil below.
    parts.append(plates("roof", [(0.168, 0.145), (0.172, 0.152), (0.07, 0.212), (0.066, 0.214)], "iron_painted"))
    parts.append(lathe("chimney", [(0.0, 0.262), (0.062, 0.25), (0.066, 0.243), (0.034, 0.24), (0.034, 0.205)],
                       10, "iron"))
    parts.append(plates("tray", [(0.1, -0.172), (0.104, -0.184), (0.05, -0.215), (0.0, -0.218)][::-1], "iron_painted"))
    parts.append(lathe("knob", [(0.0, -0.212), (0.016, -0.218), (0.02, -0.232), (0.012, -0.246), (0.0, -0.25)],
                       8, "brass"))
    # The arm that holds it: a bent bar with a scroll below, on a plate on the wall.
    parts.append(tube("arm", [(0.0, 0.31, -0.2), (0.0, 0.318, -0.08), (0.0, 0.306, 0.0), (0.0, 0.262, 0.0)], 0.011, 6))
    parts.append(tube("scroll", [(0.0, 0.14, -0.198), (0.0, 0.2, -0.19), (0.0, 0.262, -0.165), (0.0, 0.3, -0.115),
                                 (0.0, 0.312, -0.06)], 0.0075, 5))
    plate = common.box("plate", (0, 0.225, -0.196), (0.07, 0.25, 0.012), "iron")
    attribute = plate.data.color_attributes.new(name="Color", type="FLOAT_COLOR", domain="POINT")
    for item in attribute.data:
        item.color = (1.0, 1.0, 1.0, 1.0)
    plate.data.color_attributes.active_color = attribute
    parts.append(plate)
    return common.join("LanternBody", parts)


# Half the hole of the street slot along x and z, and how far its frame stands out below.
SLOT_X, SLOT_Z, SLOT_OUT = 0.15, 0.34, 0.03


def slot_bars():
    """The frame is fixed below the ceiling. The bars run the short way and sag a little."""
    rng = random.Random(23)
    parts, colour = [], (0.55, 0.52, 0.5)
    for name, x, z in (("side", SLOT_X + 0.02, 0.0), ("end", 0.0, SLOT_Z + 0.02)):
        for sign in (-1, 1):
            size = (0.04, SLOT_OUT, 2 * SLOT_Z + 0.08) if x else (2 * SLOT_X, SLOT_OUT, 0.04)
            parts.append(common.box(f"{name}{sign}", (sign * x, -SLOT_OUT / 2, sign * z), size, "rust"))
    for obj in parts:
        attribute = obj.data.color_attributes.new(name="Color", type="FLOAT_COLOR", domain="POINT")
        for item in attribute.data:
            item.color = (*colour, 1.0)
        obj.data.color_attributes.active_color = attribute
    for i in range(1, 10):
        z = -SLOT_Z + 2 * SLOT_Z * i / 10 + rng.uniform(-0.008, 0.008)
        sag = rng.uniform(0.0, 0.006)
        parts.append(tube(f"bar{i}", [(-SLOT_X, -0.014, z), (0.0, -0.014 - sag, z), (SLOT_X, -0.014, z)], 0.009, 5,
                          "rust", colour=colour))
    return common.join("SlotBars", parts)


def slot_sky():
    """What is seen between the bars: the grey of the street, and leaves that lie on them."""
    rng = random.Random(29)
    vertices, faces, colours = [], [], []
    rows, columns = 12, 5
    for i in range(rows):
        for k in range(columns):
            x, z = -SLOT_X + 2 * SLOT_X * k / columns, -SLOT_Z + 2 * SLOT_Z * i / rows
            wide, long = 2 * SLOT_X / columns, 2 * SLOT_Z / rows
            first = len(vertices)
            vertices += [(x, -0.004, z), (x + wide, -0.004, z), (x + wide, -0.004, z + long), (x, -0.004, z + long)]
            faces.append((first, first + 1, first + 2, first + 3))
            shade_of = 0.06 if rng.random() < 0.4 else rng.uniform(0.6, 1.0)
            colours += [(shade_of, shade_of, shade_of)] * 4
    return surface("SlotSky", vertices, faces, "street_slot_sky", colours)


def report(objects):
    for obj in objects:
        obj.data.calc_loop_triangles()
        print(f"[poltva] {obj.name}: {len(obj.data.loop_triangles)} triangles")


def build():
    report([body(), shade(), glass(), hook(), bracket(), suspension(),
            common.join("LampEye", eye()), rope(), rose(), nail()])
    common.export("lamp.glb")
    common.reset()
    report([oil_lantern(), panes()])
    common.export("oil_lantern.glb")
    common.reset()
    report([slot_bars(), slot_sky()])
    common.export("street_slot.glb")


common.run(build)
