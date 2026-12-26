"""Renders the icon of the app: the bell of the station in a brick arch, above the water.

Run by tools/make_icon.sh inside Blender, which passes the size and the path of the picture. The
picture has the form that macOS expects of an icon: a plate with round corners that leaves a
margin on all sides. With "small" before the size the bell is larger and brighter and there are
fewer bricks, so that it can be recognised at 16 to 64 pixels.
"""

import math
import random
import sys

import bpy
import numpy
from mathutils import Matrix, Vector

# The plate within the picture, as shares of its size, from the template of Apple: 824 of 1024
# pixels, and corners of 185.4 pixels.
PLATE = 824.0 / 1024.0
CORNER = 185.4 / 1024.0
# Seen this far to each side of the middle of the plate, in metres.
VIEW = 1.42

ARCH_RADIUS = 0.98
# The arch begins to bend at this height; the middle of the picture is at 0.
SPRING_Y = 0.06
WATER_Y = -0.86
BRICK = (0.25, 0.115, 0.3)
JOINT = 0.022
SEED = 1893


def material(name, color, roughness, metallic=0.0, bump=0.0, bump_scale=30.0):
    """A plain surface, uneven where bump is above zero."""
    result = bpy.data.materials.new(name)
    result.use_nodes = True
    nodes, links = result.node_tree.nodes, result.node_tree.links
    shader = nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = (*color, 1.0)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    if bump > 0.0:
        noise = nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = bump_scale
        noise.inputs["Detail"].default_value = 6.0
        place = nodes.new("ShaderNodeNewGeometry")
        links.new(place.outputs["Position"], noise.inputs["Vector"])
        bumps = nodes.new("ShaderNodeBump")
        bumps.inputs["Strength"].default_value = bump
        bumps.inputs["Distance"].default_value = 0.02
        links.new(noise.outputs["Fac"], bumps.inputs["Height"])
        links.new(bumps.outputs["Normal"], shader.inputs["Normal"])
    return result


def glow(name, color, strength):
    """Shines by itself: strongest in the middle, dark at the edge of a disc of radius 1."""
    result = bpy.data.materials.new(name)
    result.use_nodes = True
    nodes, links = result.node_tree.nodes, result.node_tree.links
    nodes.clear()
    place = nodes.new("ShaderNodeTexCoord")
    length = nodes.new("ShaderNodeVectorMath")
    length.operation = "LENGTH"
    links.new(place.outputs["Object"], length.inputs[0])
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "EASE"
    ramp.color_ramp.elements[0].color = (*color, 1.0)
    ramp.color_ramp.elements[1].color = (0.004, 0.006, 0.004, 1.0)
    links.new(length.outputs["Value"], ramp.inputs["Fac"])
    light = nodes.new("ShaderNodeEmission")
    light.inputs["Strength"].default_value = strength
    links.new(ramp.outputs["Color"], light.inputs["Color"])
    links.new(light.outputs["Emission"], nodes.new("ShaderNodeOutputMaterial").inputs["Surface"])
    return result


def add_mesh(name, points, faces, surface, smooth=False):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(points, [], faces)
    mesh.materials.append(surface)
    for polygon in mesh.polygons:
        polygon.use_smooth = smooth
    thing = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(thing)
    return thing


def add_box(name, size, at, surface, edge=0.0):
    """A box with rounded edges. "at" is a matrix."""
    x, y, z = (side * 0.5 for side in size)
    corners = [(sx * x, sy * y, sz * z) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    box = add_mesh(name, corners, faces, surface)
    box.matrix_world = at
    if edge > 0.0:
        bevel = box.modifiers.new("Edge", "BEVEL")
        bevel.width = edge
        bevel.segments = 2
    return box


def add_turned(name, outline, surface, sides=96):
    """A body turned on a lathe around the y axis. The outline is a list of (radius, y)."""
    points, faces = [], []
    for radius, y in outline:
        for side in range(sides):
            angle = math.tau * side / sides
            points.append((radius * math.cos(angle), y, radius * math.sin(angle)))
    for ring in range(len(outline) - 1):
        for side in range(sides):
            after = (side + 1) % sides
            faces.append((ring * sides + side, (ring + 1) * sides + side, (ring + 1) * sides + after, ring * sides + after))
    return add_mesh(name, points, faces, surface, smooth=True)


def smooth_outline(points, steps=10):
    """A curve through the points (Catmull-Rom)."""
    result = []
    padded = [points[0]] + points + [points[-1]]
    for index in range(1, len(padded) - 2):
        p0, p1, p2, p3 = (numpy.array(p) for p in padded[index - 1:index + 3])
        for step in range(steps):
            t = step / steps
            result.append(tuple(0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t ** 2
                                       + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3)))
    return result + [points[-1]]


def build_bricks(rings):
    """Rings of bricks around the opening, and the wall in which they are."""
    dice = random.Random(SEED)
    bricks = [
        material("Brick %d" % index, color, 0.75, bump=0.9)
        for index, color in enumerate([
            (0.165, 0.044, 0.021), (0.130, 0.037, 0.020), (0.200, 0.062, 0.029), (0.100, 0.034, 0.023), (0.150, 0.054, 0.032)])
    ]
    mortar = material("Mortar", (0.032, 0.027, 0.022), 0.95, bump=1.0)
    across, high, deep = BRICK

    def lay(size, at):
        shift = Matrix.Translation((0.0, 0.0, dice.uniform(-0.025, 0.02)))
        turn = Matrix.Rotation(dice.uniform(-0.02, 0.02), 4, "Z")
        add_box("Brick", size, at @ shift @ turn, dice.choice(bricks), edge=0.012)

    outer = ARCH_RADIUS
    for ring in range(rings):
        # The bricks of the arch stand on their short side.
        count = round(math.pi * (outer + high) / (high + JOINT))
        for index in range(count):
            angle = math.pi * (index + 0.5) / count
            middle = outer + across * 0.5
            at = Matrix.Translation((math.cos(angle) * middle, SPRING_Y + math.sin(angle) * middle, 0.06 - ring * 0.05))
            lay((across, math.pi * (outer + 0.02) / count - JOINT, deep), at @ Matrix.Rotation(angle, 4, "Z"))
        outer += across + JOINT
    course = high + JOINT
    for row in range(-15, 15):
        y = SPRING_Y - 0.5 * course + row * course
        for column in range(-9, 10):
            x = (column + (0.5 if row % 2 else 0.0)) * (across + JOINT)
            if y < SPRING_Y:
                edge = ARCH_RADIUS + across * 0.5
                is_free = abs(x) > edge - 0.001
            else:
                is_free = math.hypot(abs(x) - across * 0.3, y - SPRING_Y) > outer
            if is_free:
                depth = 0.0 if y >= SPRING_Y or abs(x) > ARCH_RADIUS + across * 1.2 else 0.05
                lay((across, high, deep), Matrix.Translation((x, y, depth)))
    # Mortar behind the joints: the wall with the same opening.
    points, faces = [], []
    steps = 48
    inside = [(ARCH_RADIUS + 0.05, -2.0)] + [
        ((ARCH_RADIUS + 0.05) * math.cos(math.pi * i / steps), SPRING_Y + (ARCH_RADIUS + 0.05) * math.sin(math.pi * i / steps))
        for i in range(steps + 1)] + [(-ARCH_RADIUS - 0.05, -2.0)]
    for x, y in inside:
        far = 3.0 / max(abs(x), abs(y), 0.01)
        points += [(x, y, 0.1), (x * far, y * far, 0.1), (x, y, -1.2)]
    for index in range(len(inside) - 1):
        a, b = index * 3, index * 3 + 3
        faces += [(a, a + 1, b + 1, b), (a, b, b + 2, a + 2)]
    add_mesh("Mortar", points, faces, mortar)


def build_bell(size):
    """The bell on its beam. The middle of its body stays where it is at every size."""
    brass = material("Brass", (0.80, 0.47, 0.17), 0.34, metallic=1.0, bump=0.12, bump_scale=9.0)
    iron = material("Iron", (0.03, 0.028, 0.025), 0.55, metallic=0.6, bump=0.5)
    outline = smooth_outline([
        (0.02, 0.98), (0.17, 0.965), (0.265, 0.89), (0.30, 0.76), (0.325, 0.56), (0.37, 0.36),
        (0.46, 0.18), (0.575, 0.06), (0.60, 0.0)])
    inner = [(radius * 0.88, y - 0.01) for radius, y in reversed(outline)]
    bell = add_turned("Bell", outline + [(0.585, -0.035), (0.54, -0.03)] + inner, brass)
    # Raised rings around the body.
    for y, thickness in ((0.80, 0.018), (0.74, 0.011), (0.19, 0.018), (0.125, 0.012)):
        radius = min((abs(py - y), r) for r, py in outline)[1]
        ring = [(radius - 0.01 + thickness * math.cos(a), y + thickness * math.sin(a))
                for a in (math.tau * i / 12 for i in range(13))]
        add_turned("Ring", ring, brass).parent = bell
    clapper = add_turned("Clapper", smooth_outline([
        (0.0, 0.05), (0.03, 0.04), (0.035, -0.02), (0.1, -0.08), (0.115, -0.13), (0.08, -0.19), (0.0, -0.205)]), iron, 48)
    clapper.parent = bell
    crown = add_box("Crown", (0.13, 0.17, 0.09), Matrix.Translation((0.0, 1.03, 0.0)), brass, edge=0.03)
    crown.parent = bell
    bell.matrix_world = (Matrix.Translation((0.0, 0.05 - 0.49 * size, -0.1)) @ Matrix.Rotation(math.radians(-7.0), 4, "X")
                         @ Matrix.Scale(size, 4))
    add_box("Beam", (2.4, 0.13, 0.16), Matrix.Translation((0.0, 0.05 + 0.64 * size, -0.12)), iron, edge=0.02)


def build_water():
    water = material("Water", (0.012, 0.03, 0.02), 0.05)
    nodes, links = water.node_tree.nodes, water.node_tree.links
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 5.0
    noise.inputs["Detail"].default_value = 2.0
    stretch = nodes.new("ShaderNodeMapping")
    stretch.inputs["Scale"].default_value = (0.45, 1.0, 1.6)
    place = nodes.new("ShaderNodeNewGeometry")
    links.new(place.outputs["Position"], stretch.inputs["Vector"])
    links.new(stretch.outputs["Vector"], noise.inputs["Vector"])
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.5
    bump.inputs["Distance"].default_value = 0.06
    links.new(noise.outputs["Fac"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], nodes["Principled BSDF"].inputs["Normal"])
    add_mesh("Water", [(-4, WATER_Y, -9), (4, WATER_Y, -9), (4, WATER_Y, 3), (-4, WATER_Y, 3)], [(0, 3, 2, 1)], water)


def add_light(at, target, color, power, size):
    data = bpy.data.lights.new("Light", "AREA")
    data.color = color
    data.energy = power
    data.size = size
    light = bpy.data.objects.new("Light", data)
    light.matrix_world = Matrix.Translation(at) @ (Vector(target) - Vector(at)).to_track_quat("-Z", "Y").to_matrix().to_4x4()
    bpy.context.collection.objects.link(light)


def render(size, path):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 64
    scene.cycles.use_denoising = True
    scene.cycles.seed = SEED
    scene.render.resolution_x = scene.render.resolution_y = size
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    scene.view_settings.exposure = 0.35
    scene.world = bpy.data.worlds.new("Dark")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.012, 0.016, 0.016, 1.0)
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    camera.data.sensor_width = 36.0
    distance = 7.0
    camera.data.lens = 18.0 * distance / (VIEW / PLATE)
    camera.matrix_world = Matrix.Translation((0.0, 0.22, distance)) @ Matrix.Rotation(math.radians(-1.8), 4, "X")
    bpy.context.collection.objects.link(camera)
    scene.camera = camera
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def cut_plate(size, path):
    """Rounds the corners and leaves the margin free, with a faint light on the upper edge."""
    picture = bpy.data.images.load(path)
    pixels = numpy.empty(size * size * 4, dtype=numpy.float32)
    picture.pixels.foreach_get(pixels)
    pixels = pixels.reshape((size, size, 4))
    middle = (numpy.arange(size) + 0.5) / size - 0.5
    x, y = numpy.meshgrid(numpy.abs(middle), middle)
    inner = PLATE * 0.5 - CORNER
    # The corners of macOS go over into the sides without a kink: a curve of a higher order.
    over = numpy.stack([numpy.maximum(x - inner, 0.0), numpy.maximum(numpy.abs(y) - inner, 0.0)])
    beyond = (over ** 2.35).sum(axis=0) ** (1.0 / 2.35) - CORNER
    pixels[..., 3] = numpy.clip(0.5 - beyond * size, 0.0, 1.0)
    rim = numpy.exp(-(numpy.minimum(beyond, 0.0) * 1024.0 / 3.0) ** 2) * numpy.clip(y * 2.2, 0.0, 1.0)
    pixels[..., :3] += rim[..., None] * numpy.array([0.16, 0.12, 0.08])
    pixels[..., :3] = numpy.clip(pixels[..., :3], 0.0, 1.0) * (pixels[..., 3:] > 0.0)
    picture.pixels.foreach_set(pixels.reshape(-1))
    picture.filepath_raw = path
    picture.save()


def main():
    is_small = "small" in sys.argv
    size, path = int(sys.argv[-2]), sys.argv[-1]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    build_bricks(rings=1 if is_small else 2)
    build_bell(1.3 if is_small else 1.08)
    build_water()
    # The light of the station, behind the bell. It is darker than the bell, which would be lost in
    # it otherwise.
    disc = add_mesh("Glow", [(-1.6, -1.6, 0), (1.6, -1.6, 0), (1.6, 1.6, 0), (-1.6, 1.6, 0)], [(0, 1, 2, 3)],
                    glow("Station", (1.0, 0.30, 0.04), 0.2 if is_small else 0.62))
    disc.matrix_world = Matrix.Translation((0.0, 0.1, -3.0)) @ Matrix.Scale(1.35, 4)
    add_light((-2.6, 2.6, 3.4), (0.0, 0.1, 0.0), (1.0, 0.76, 0.48), 520.0 if is_small else 330.0, 1.6)
    add_light((2.8, 0.6, 2.4), (0.1, 0.0, 0.0), (0.45, 0.62, 0.62), 60.0, 1.5)
    add_light((0.0, 0.4, -2.4), (0.0, 0.2, 0.0), (1.0, 0.46, 0.12), 60.0, 1.4)
    render(size, path)
    cut_plate(size, path)


main()
