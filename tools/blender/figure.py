"""All people: four builds of residents and the named characters on one skeleton. The origin is
between the feet and a figure faces -Z. Each has three meshes: <Name>_close for whoever stands before
the camera, <Name>_near for a few metres away and <Name>_far, the silhouette and the shadow. Every
clip is a looping action. The parts are in tools/blender/figures/."""

import pathlib
import sys

import bpy
from mathutils import Matrix

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402
from figures.body import CLOSE, FAR, NEAR, Body  # noqa: E402
from figures import cloth_texture, map_texture  # noqa: E402
from figures.clips import CLIPS  # noqa: E402
from figures.people import NAMED, RESIDENTS  # noqa: E402
from figures.skeleton import BONES, HIDDEN  # noqa: E402

FPS = 30
# Triangles at each level of detail. Residents carry what some of them wear and others do not.
RESIDENT_TRIANGLES = {CLOSE: 17000, NEAR: 2400, FAR: 500}
NAMED_TRIANGLES = {CLOSE: 21000, NEAR: 2400, FAR: 500}


def build_armature():
    data = bpy.data.armatures.new("Skeleton")
    armature = bpy.data.objects.new("Skeleton", data)
    bpy.context.scene.collection.objects.link(armature)
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (parent, head, tail) in BONES.items():
        bone = data.edit_bones.new(name)
        bone.head, bone.tail = common.to_blender(*head), common.to_blender(*tail)
        if parent:
            bone.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    return armature


def animate(armature):
    to_blender = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
    from_blender = to_blender.inverted()
    armature.animation_data_create()
    for clip, (frames, movement) in CLIPS.items():
        action = bpy.data.actions.new(f"{clip}-loop")
        armature.animation_data.action = action
        previous = {}
        for frame in range(frames + 1):
            moves = movement((frame / frames) % 1.0)
            moves = {name: to_blender @ move @ from_blender for name, move in moves.items()}
            for name, (parent, _, _) in BONES.items():
                rest = armature.data.bones[name].matrix_local
                bone = armature.pose.bones[name]
                above = moves[parent].inverted() if parent else Matrix.Identity(4)
                place, turn, size = (rest.inverted() @ above @ moves[name] @ rest).decompose()
                if name in previous:
                    turn.make_compatible(previous[name])
                previous[name] = turn
                bone.location, bone.rotation_quaternion = place, turn
                bone.keyframe_insert("location", frame=frame)
                bone.keyframe_insert("rotation_quaternion", frame=frame)
                if name in HIDDEN:
                    bone.scale = size
                    bone.keyframe_insert("scale", frame=frame)
        track = armature.animation_data.nla_tracks.new()
        track.name = action.name
        track.strips.new(action.name, 0, action)
        armature.animation_data.action = None
    for bone in armature.pose.bones:
        bone.matrix_basis = Matrix.Identity(4)


def build():
    bpy.context.scene.render.fps = FPS
    armature = build_armature()
    for people, limits in ((RESIDENTS, RESIDENT_TRIANGLES), (NAMED, NAMED_TRIANGLES)):
        for name, dress in people.items():
            for level, limit in limits.items():
                body = Body(level, limit, fine=name in NAMED)
                dress(body)
                body.build(f"{name}_{level}", armature)
    cloth_texture.write(common.ROOT / "actors" / "materials" / "figure_cloth.png")
    map_texture.write(common.ROOT / "actors" / "materials" / "figure_map.png")
    animate(armature)
    common.export("figure.glb", animations=True)


common.run(build)
