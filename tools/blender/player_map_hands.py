"""The picture of her right hand on the edge of the map: the thumb in front of the paper, with the shadow
that it throws on it, and the rest behind. PlayerMap shows it a second time as the left hand."""

import pathlib
import sys

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402
from player import hand  # noqa: E402
from player.grips import Grip, with_tips  # noqa: E402
from player.skin import build_fine, points_of  # noqa: E402

TARGET = common.ROOT / "player" / "weapons" / "textures" / "map_hand.png"
PICTURE = 640
SAMPLES = 96
# The paper lies in the plane z = 0 and ends at x = 0. Her eyes are on the side of +z. So much of it
# is in the picture, in metres from the point where the edge meets the hand: left, right, below, above.
AREA_M = (-0.095, 0.135, -0.150, 0.080)


def held():
    """The paper lies between the thumb and the other fingers. Its edge is in the bend between them, and the
    side of the little finger leans back, or the palm would come through the paper."""
    place = with_tips((0.003, 0.0, -0.001), (-0.80, 0.60, -0.27), (-0.50, -0.24, 1.0), (-0.030, -0.0145, -0.066))
    elbow = (0.16, -0.36, 0.10)
    usual = {"index": [0, 14, 14, 8], "middle": [0, 16, 16, 10], "ring": [0, 18, 18, 11], "little": [0, 20, 20, 12]}
    behind = Grip(place, lambda p: -p[:, 2] - 0.0045, elbow, None, usual, (), 0.6).solve()
    before = Grip(place, lambda p: np.where(p[:, 0] < 0.0, p[:, 2], 1.0), elbow, {"thumb": (-0.060, 0.026, 0.0010)}).solve()
    behind.angles["thumb"] = before.angles["thumb"]
    return behind.moves()


def pose(fine, moves):
    points = points_of(fine.data)
    shares = hand.weights(points)
    out = np.zeros_like(points)
    for name, share in shares.items():
        out += share[:, None] * (points @ moves[name][:3, :3].T + moves[name][:3, 3])
    fine.data.vertices.foreach_set("co", np.stack([out[:, 0], -out[:, 2], out[:, 1]], axis=1).ravel())
    fine.data.update()


def dress(fine):
    material = bpy.data.materials.new("Worn")
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    surface = nodes["Principled BSDF"]
    for name, sockets in (("Paint", (("Color", "Base Color"), ("Alpha", "Roughness"))), ("Made", ())):
        paint = nodes.new("ShaderNodeVertexColor")
        paint.layer_name = name
        for source, target in sockets:
            links.new(paint.outputs[source], surface.inputs[target])
    surface.inputs["Specular IOR Level"].default_value = 0.35
    fine.data.materials.append(material)


def light():
    """A lamp above and before her, and the light of the hall from all sides."""
    scene = bpy.context.scene
    scene.world = bpy.data.worlds.new("Air")
    scene.world.use_nodes = True
    air = scene.world.node_tree.nodes["Background"].inputs
    air["Color"].default_value, air["Strength"].default_value = (1.0, 0.93, 0.84, 1.0), 0.62
    lamp = bpy.data.objects.new("Lamp", bpy.data.lights.new("Lamp", "AREA"))
    lamp.data.energy, lamp.data.size, lamp.data.color = 5.2, 0.30, (1.0, 0.93, 0.82)
    lamp.location = common.to_blender(0.0, 0.62, 0.50)
    lamp.rotation_euler = (Vector((0.0, 0.0, 0.0)) - lamp.location).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(lamp)


def look():
    scene = bpy.context.scene
    left, right, below, above = AREA_M
    eye = bpy.data.objects.new("Eye", bpy.data.cameras.new("Eye"))
    eye.data.type, eye.data.ortho_scale = "ORTHO", right - left
    eye.data.clip_start = 0.01
    eye.location = common.to_blender((left + right) / 2, (below + above) / 2, 0.6)
    eye.rotation_euler = (1.5707963267948966, 0.0, 0.0)
    scene.collection.objects.link(eye)
    scene.camera = eye
    scene.render.engine = "CYCLES"
    scene.cycles.device, scene.cycles.samples, scene.cycles.seed = "CPU", SAMPLES, 3
    scene.cycles.use_denoising = False
    scene.render.resolution_x = scene.render.resolution_y = PICTURE
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "OPEN_EXR"
    scene.render.image_settings.color_depth = "32"


def taken():
    """The picture as light, in rows from below."""
    path = pathlib.Path(bpy.app.tempdir) / "map_hand.exr"
    bpy.context.scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
    image = bpy.data.images.load(str(path), check_existing=False)
    pixels = np.empty(PICTURE * PICTURE * 4, dtype=np.float32)
    image.pixels.foreach_get(pixels)
    bpy.data.images.remove(image)
    return pixels.reshape(PICTURE, PICTURE, 4)


def build():
    fine = build_fine()
    pose(fine, held())
    dress(fine)
    light()
    look()
    paper = common.mesh_object("Paper", [(-0.4, -0.4, 0.0), (0.0, -0.4, 0.0), (0.0, 0.4, 0.0), (-0.4, 0.4, 0.0)], [(0, 1, 2, 3)], "Paper")
    paper.is_holdout = True
    seen = taken()
    # The shadow: how much light the paper loses because of the hand.
    paper.is_holdout = False
    fine.visible_camera = False
    shaded = taken()
    fine.hide_render = True
    free = taken()
    on_paper = np.clip(free[..., 3], 0.0, 1.0)
    shadow = np.clip(1.0 - shaded[..., 1] / np.maximum(free[..., 1], 1e-4), 0.0, 1.0) * on_paper * 0.9
    cover = np.clip(seen[..., 3], 0.0, 1.0)
    alpha = cover + (1.0 - cover) * shadow
    light_seen = np.clip(seen[..., :3] / np.maximum(alpha, 1e-4)[..., None], 0.0, 1.0)
    colour = np.where(light_seen <= 0.0031308, 12.92 * light_seen, 1.055 * light_seen ** (1 / 2.4) - 0.055)
    pixels = np.concatenate([colour, alpha[..., None]], axis=2)
    pixels[alpha < 0.004] = 0.0
    image = bpy.data.images.new("map_hand", PICTURE, PICTURE, alpha=True, is_data=True)
    image.alpha_mode = "CHANNEL_PACKED"
    image.pixels.foreach_set((np.round(pixels * 255.0) / 255.0).astype(np.float32).ravel())
    image.filepath_raw, image.file_format = str(TARGET), "PNG"
    image.save()
    print(f"[poltva] wrote {TARGET.relative_to(common.ROOT)}")


common.run(build)
