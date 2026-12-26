"""The three guards of the Masons behind the brickwork, on one skeleton: Bearded, Stout and Gaunt,
and the hammer alone as it falls from a wounded hand. The origin is between the feet and a guard
faces -Z. The parts are in tools/blender/masons/, and actors/guard_body.gd plays the clips."""

import pathlib
import sys

import bpy
from mathutils import Matrix

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402
from masons.clips import CLIPS  # noqa: E402
from masons.dress import add_hammer  # noqa: E402
from masons.men import MEN  # noqa: E402
from masons.sculpt import Sculpture  # noqa: E402
from masons.skeleton import BONES, MOVING  # noqa: E402

FPS = 30
TRIANGLES = 12000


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
    """Every clip gives the movement of every bone from its rest place, in Godot axes."""
    to_blender = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
    from_blender = to_blender.inverted()
    armature.animation_data_create()
    for clip, (frames, is_loop, movement) in CLIPS.items():
        action = bpy.data.actions.new(f"{clip}-loop" if is_loop else clip)
        armature.animation_data.action = action
        previous = {}
        for frame in range(frames + 1):
            phase = frame / frames
            moves = movement(phase % 1.0 if is_loop else phase)
            moves = {name: to_blender @ moves[name] @ from_blender for name in BONES}
            for name, (parent, _, _) in BONES.items():
                rest = armature.data.bones[name].matrix_local
                bone = armature.pose.bones[name]
                above = moves[parent].inverted() if parent else Matrix.Identity(4)
                place, turn, _ = (rest.inverted() @ above @ moves[name] @ rest).decompose()
                if name in previous:
                    turn.make_compatible(previous[name])
                previous[name] = turn
                bone.rotation_quaternion = turn
                bone.keyframe_insert("rotation_quaternion", frame=frame)
                if name in MOVING:
                    bone.location = place
                    bone.keyframe_insert("location", frame=frame)
        track = armature.animation_data.nla_tracks.new()
        track.name = action.name
        track.strips.new(action.name, 0, action)
        armature.animation_data.action = None
    for bone in armature.pose.bones:
        bone.matrix_basis = Matrix.Identity(4)


def build():
    bpy.context.scene.render.fps = FPS
    armature = build_armature()
    for name, dress in MEN.items():
        body = Sculpture()
        dress(body)
        body.build(name, armature, TRIANGLES)
    animate(armature)
    alone = Sculpture()
    add_hammer(alone)
    alone.build("Hammer", None, 400)
    common.export("mason_guard.glb", animations=True)


common.run(build)
