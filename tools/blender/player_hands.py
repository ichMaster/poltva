"""Her hands: one mesh for each with its bones, and each grip as a clip with one frame. What is too
fine for the mesh is in two pictures that both hands share."""

import pathlib
import sys

import bpy
import numpy as np
from mathutils import Matrix

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402
from player import field, hand  # noqa: E402
from player.grips import grips  # noqa: E402
from player.skin import HIGH, LOW, build_fine, mesh_of, only, points_of  # noqa: E402

COARSE_M = 0.0018
TRIANGLES = 4450
PICTURE = 1024
PICTURES = common.ROOT / "player" / "weapons" / "textures"
TO_BLENDER = np.array([[1, 0, 0, 0], [0, 0, -1, 0], [0, 1, 0, 0], [0, 0, 0, 1]], dtype=float)


def build_plain():
    """The mesh of the game: few triangles, and a place in the pictures for each of them."""
    vertices, faces = field.surface(hand.body, LOW, HIGH, COARSE_M)
    obj = mesh_of("Plain", field.settle(hand.body, vertices), faces)
    only(obj)
    modifier = obj.modifiers.new("Fewer", "DECIMATE")
    modifier.ratio = TRIANGLES / (2 * len(faces))
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.quads_convert_to_tris()
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.006, area_weight=0.0, correct_aspect=True, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    return obj


def bake(plain, fine):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.seed = 5
    scene.view_settings.view_transform = "Raw"
    settings = scene.render.bake
    settings.use_selected_to_active, settings.margin = True, 10
    settings.cage_extrusion, settings.max_ray_distance = 0.0030, 0.0065

    shown = bpy.data.materials.new("Shown")
    shown.use_nodes = True
    nodes, links = shown.node_tree.nodes, shown.node_tree.links
    nodes.clear()
    output, glow, paint = (nodes.new(f"ShaderNode{kind}") for kind in ("OutputMaterial", "Emission", "VertexColor"))
    paint.layer_name = "Paint"
    links.new(paint.outputs["Color"], glow.inputs["Color"])
    links.new(glow.outputs[0], output.inputs["Surface"])
    fine.data.materials.append(shown)
    target = bpy.data.materials.new("Target")
    target.use_nodes = True
    picture = target.node_tree.nodes.new("ShaderNodeTexImage")
    target.node_tree.nodes.active = picture
    plain.data.materials.append(target)
    only(plain)
    fine.select_set(True)

    def taken(kind, samples):
        image = bpy.data.images.new(kind, PICTURE, PICTURE, float_buffer=True, is_data=True)
        picture.image = image
        scene.cycles.samples = samples
        bpy.ops.object.bake(type=kind)
        pixels = np.empty(PICTURE * PICTURE * 4, dtype=np.float32)
        image.pixels.foreach_get(pixels)
        return pixels.reshape(PICTURE, PICTURE, 4)

    normal, colour = taken("NORMAL", 4), taken("EMIT", 4)
    bpy.context.scene.world = bpy.data.worlds.new("Air")
    bpy.context.scene.world.light_settings.distance = 0.035
    air = taken("AO", 48)
    links.new(paint.outputs["Alpha"], glow.inputs["Color"])
    rough = taken("EMIT", 4)
    paint.layer_name = "Made"
    made = taken("EMIT", 4)
    return normal, colour, air, rough, made


def to_srgb(x):
    x = np.clip(x, 0.0, 1.0)
    return np.where(x <= 0.0031308, 12.92 * x, 1.055 * x ** (1 / 2.4) - 0.055)


def save(name, pixels):
    PICTURES.mkdir(exist_ok=True)
    image = bpy.data.images.new(name, PICTURE, PICTURE, alpha=True, is_data=True)
    image.alpha_mode = "CHANNEL_PACKED"
    image.pixels.foreach_set((np.round(np.clip(pixels, 0.0, 1.0) * 255.0) / 255.0).astype(np.float32).ravel())
    image.filepath_raw = str(PICTURES / name)
    image.file_format = "PNG"
    image.save()
    print(f"[poltva] wrote player/weapons/textures/{name}")


def build_skeleton(name, mirrored):
    data = bpy.data.armatures.new(name)
    armature = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(armature)
    only(armature)
    bpy.ops.object.mode_set(mode="EDIT")
    side = np.array([-1.0 if mirrored else 1.0, 1.0, 1.0])
    for bone_name, (parent, head, tail) in hand.bones().items():
        bone = data.edit_bones.new(bone_name)
        bone.head, bone.tail = common.to_blender(*(head * side)), common.to_blender(*(tail * side))
        if parent:
            bone.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    return armature


def dress(name, plain, armature, mirrored):
    """The mesh for one side, with the share that each bone has in it."""
    mesh = plain.data.copy()
    points = points_of(mesh)
    if mirrored:
        flat = np.empty(len(mesh.vertices) * 3, dtype=np.float32)
        mesh.vertices.foreach_get("co", flat)
        flat[0::3] *= -1.0
        mesh.vertices.foreach_set("co", flat)
        mesh.flip_normals()
    mesh.materials.clear()
    mesh.materials.append(common.material("hands_skin"))
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    shares = hand.weights(points)
    names = list(shares)
    table = np.stack([shares[bone] for bone in names], axis=1)
    # The engine takes four bones for each point.
    table[table < np.sort(table, axis=1)[:, -4:-3]] = 0.0
    table /= table.sum(axis=1, keepdims=True)
    for column, bone in enumerate(names):
        group = obj.vertex_groups.new(name=bone)
        for index in np.flatnonzero(table[:, column] > 0.004):
            group.add([int(index)], float(table[index, column]), "REPLACE")
    obj.parent = armature
    obj.modifiers.new("Skeleton", "ARMATURE").object = armature
    return obj


def add_grips(armature, held):
    """Each grip is a clip that does not move. Bones that a grip leaves at rest are written as well."""
    armature.animation_data_create()
    bones = hand.bones()
    for name, moves in held.items():
        action = bpy.data.actions.new(name)
        armature.animation_data.action = action
        moves = {bone: Matrix(TO_BLENDER @ move @ TO_BLENDER.T) for bone, move in moves.items()}
        for bone_name, (parent, _, _) in bones.items():
            rest = armature.data.bones[bone_name].matrix_local
            above = moves[parent].inverted() if parent else Matrix.Identity(4)
            place, turn, _ = (rest.inverted() @ above @ moves[bone_name] @ rest).decompose()
            bone = armature.pose.bones[bone_name]
            bone.location, bone.rotation_quaternion = place, turn
            for frame in (0, 1):
                bone.keyframe_insert("location", frame=frame)
                bone.keyframe_insert("rotation_quaternion", frame=frame)
        track = armature.animation_data.nla_tracks.new()
        track.name = name
        track.strips.new(name, 0, action)
        armature.animation_data.action = None
    for bone in armature.pose.bones:
        bone.matrix_basis = Matrix.Identity(4)


def write_side(side, plain, held):
    armature = build_skeleton("Bones", side == "left")
    mesh = dress("Hand", plain, armature, side == "left")
    add_grips(armature, held)
    common.export(f"player_hand_{side}.glb", animations=True)
    bpy.data.objects.remove(mesh)
    bpy.data.objects.remove(armature)
    for action in list(bpy.data.actions):
        bpy.data.actions.remove(action)


def build():
    plain = build_plain()
    fine = build_fine()
    normal, colour, air, rough, made = bake(plain, fine)
    save("hand_colour.png", np.concatenate([to_srgb(colour[..., :3]), rough[..., :1]], axis=2))
    save("hand_relief.png", np.concatenate([normal[..., :2], air[..., :1], made[..., :1]], axis=2))
    bpy.data.objects.remove(fine)
    bpy.context.scene.collection.objects.unlink(plain)
    held = grips()
    print(f"[poltva] hand: {len(plain.data.polygons)} triangles")
    for side in ("right", "left"):
        write_side(side, plain, held[side])


common.run(build)
