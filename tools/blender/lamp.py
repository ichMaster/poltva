"""A station lamp: a glass jar in a wire cage under an enamel bowl, hung on a short chain.

The origin is the top of the hanger and the glass centre lies 0.4 m below it. The parts are
separate objects, because a lamp shows only some of them:
  Lamp            ring, chain, socket, cable and cage; always shown
  LampShade       the enamel bowl
  LampGlass       the glowing jar
  LampHook        eye bolt that reaches up into a deck 0.15 m above the origin
  LampBracket     wall arm that reaches 0.4 m back, along -Z
  LampSuspension  wire rope that reaches 1.75 m up, into the vault"""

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


def suspension():
    parts = [
        tube("rope", [(0.0, 1.75, 0.0), (0.004, 1.1, 0.002), (-0.003, 0.5, 0.004), (0.0, 0.03, 0.0)], 0.006, 5),
        tube("eye", circle((0, 0.008, 0), 0.02, 10, (0, 0, 1), (0, 1, 0)), 0.005, 4, closed=True),
        tube("clamp", [(0.0, 0.03, 0.0), (0.0, 0.085, 0.0)], 0.011, 6),
        tube("slack_cable", [(0.012, 1.75, 0.004), (0.03, 1.2, 0.01), (0.012, 0.7, -0.012), (0.026, 0.3, -0.016),
                             (0.004, 0.0, -0.012)], 0.0045, 4, colour=CABLE),
    ]
    return common.join("LampSuspension", parts)


def build():
    objects = [body(), shade(), glass(), hook(), bracket(), suspension()]
    for obj in objects:
        obj.data.calc_loop_triangles()
        print(f"[poltva] {obj.name}: {len(obj.data.loop_triangles)} triangles")
    common.export("lamp.glb")


common.run(build)
