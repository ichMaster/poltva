"""The mesh of the right hand with everything that is too fine for the game: each loop of the wool, the
folds of the skin. Pictures are made from it."""

import bpy
import numpy as np

import common
from player import field, hand

LOW, HIGH = (-0.085, -0.074, -0.200), (0.078, 0.074, hand.SLEEVE_TO + 0.006)
FINE_M = 0.0011


def mesh_of(name, vertices, faces):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([common.to_blender(*v) for v in vertices], [], faces.tolist())
    mesh.shade_smooth()
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def points_of(mesh):
    flat = np.empty(len(mesh.vertices) * 3, dtype=np.float32)
    mesh.vertices.foreach_get("co", flat)
    flat = flat.reshape(-1, 3).astype(float)
    return np.stack([flat[:, 0], flat[:, 2], -flat[:, 1]], axis=1)


def only(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def build_fine():
    """The hand at rest. Its colours are in "Paint", with the roughness as their alpha."""
    vertices, faces = field.surface(hand.body, LOW, HIGH, FINE_M)
    obj = mesh_of("Fine", vertices, faces)
    only(obj)
    modifier = obj.modifiers.new("Finer", "SUBSURF")
    modifier.subdivision_type, modifier.levels = "SIMPLE", 1
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    vertices = field.settle(hand.body, points_of(obj.data))
    normals = field.slope(hand.body, vertices)
    out, colour, rough, kind = hand.dress(vertices, normals)
    vertices = vertices + normals * out[:, None]
    obj.data.vertices.foreach_set("co", np.stack([vertices[:, 0], -vertices[:, 2], vertices[:, 1]], axis=1).ravel())
    obj.data.update()
    paint = obj.data.color_attributes.new("Paint", "FLOAT_COLOR", "POINT")
    paint.data.foreach_set("color", np.concatenate([np.clip(colour, 0.0, 1.0), rough[:, None]], axis=1).ravel())
    # What the shader asks for: 1 is skin, 0.5 is cloth, 0 is wool.
    share = np.array([1.0, 0.0, 0.5])[kind]
    made = obj.data.color_attributes.new("Made", "FLOAT_COLOR", "POINT")
    made.data.foreach_set("color", np.repeat(share[:, None], 4, axis=1).ravel())
    return obj
