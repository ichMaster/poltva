"""Helpers shared by the model scripts. Each script defines build() and ends with
common.run(build). Positions are given in Godot axes: x across, y up, z along the canal."""

import json
import pathlib
import sys

import bpy
import numpy as np

ROOT = pathlib.Path(__file__).resolve().parents[2]
MODELS = ROOT / "models"
LAYOUT = json.loads((ROOT / "level" / "hall_layout.json").read_text())


def to_blender(x, y, z):
    """Godot axes to Blender axes. The glTF export converts them back."""
    return (x, -z, y)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name):
    """An empty material. Godot replaces it with res://materials/<name>.tres."""
    return bpy.data.materials.get(name) or bpy.data.materials.new(name)


def mesh_object(name, vertices, faces, material_name, smooth=False):
    """A mesh object from vertices in Godot axes. Faces wind counter-clockwise seen from outside."""
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([to_blender(*v) for v in vertices], [], faces)
    mesh.materials.append(material(material_name))
    if smooth:
        mesh.shade_smooth()
    mesh.validate()
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def box(name, center, size, material_name):
    """An axis-aligned box given by its centre and size in Godot axes."""
    cx, cy, cz = center
    hx, hy, hz = (s / 2 for s in size)
    v = [(cx + sx * hx, cy + sy * hy, cz + sz * hz)
         for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
    f = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    return mesh_object(name, v, f, material_name)


def join(name, objects):
    """Joins objects into one, keeping their material slots, to save draw calls."""
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    objects[0].name = name
    objects[0].data.name = name
    return objects[0]


# The Mobile renderer lights a mesh with 8 omni lights. Of all lamps whose range overlaps the
# mesh it takes those with the least distance from the centre of the mesh, divided by range
# and strength. So a long mesh can lose a lamp that hangs right beside its end. One place
# stays free for the lamp of the player.
STATION_LAMPS_PER_MESH = 7
# At this share of its range a lamp gives 2 % of the light it gives at 1 m, and further away
# still less, so nobody sees if it is missing there.
VISIBLE_SHARE = 0.85
# The light hangs this much below the position of its lamp.
LAMP_DROP = 0.43


def station_lamps():
    """The lights of the station as rows of x, y, z, range and strength, in Godot axes."""
    return np.array([(x, y - LAMP_DROP, z, LAYOUT["lamp_range_m"][group], LAYOUT["lamp_strength"][group])
                     for group, places in LAYOUT["lamps"].items() for x, y, z in places])


def lamps_missing(low, high, lamps):
    """How many lamps visibly reach a mesh with these bounds but do not light it."""
    place, reach = lamps[:, :3], lamps[:, 3]
    visible = np.linalg.norm(place - np.clip(place, low, high), axis=1) < reach * VISIBLE_SHARE
    overlaps = ((place + reach[:, None] > low) & (place - reach[:, None] < high)).all(axis=1)
    rank = np.linalg.norm(place - (low + high) / 2, axis=1) / (reach * lamps[:, 4])
    chosen = np.argsort(np.where(overlaps, rank, np.inf), kind="stable")[:STATION_LAMPS_PER_MESH]
    lit = np.zeros(len(lamps), dtype=bool)
    lit[chosen] = True
    return int((visible & ~lit).sum())


def lamp_groups(low, high, lamps):
    """Divides faces, given by their bounds, into groups that all their lamps light. Stops where
    the faces are too long for a cut to make the group shorter."""
    done, waiting = [], [np.arange(len(low))]
    while waiting:
        faces = waiting.pop()
        from_, to = low[faces].min(0), high[faces].max(0)
        if lamps_missing(from_, to, lamps) == 0:
            done.append(faces)
            continue
        centers = (low[faces] + high[faces]) / 2
        for axis in np.argsort(from_ - to):
            first = centers[:, axis] < (from_[axis] + to[axis]) / 2
            if first.all() or not first.any():
                continue
            halves = faces[first], faces[~first]
            longest = max(high[h, axis].max() - low[h, axis].min() for h in halves)
            if longest < 0.95 * (to[axis] - from_[axis]):
                waiting.extend(halves)
                break
        else:
            done.append(faces)
    return done


def part_of_mesh(mesh, faces, name):
    """A new mesh with some faces of another. Normals, colours and UVs stay exactly the same."""
    corners = np.concatenate([np.arange(p.loop_start, p.loop_start + p.loop_total)
                              for p in (mesh.polygons[int(f)] for f in faces)])
    vertex_of_corner = np.empty(len(mesh.loops), dtype=np.int32)
    mesh.loops.foreach_get("vertex_index", vertex_of_corner)
    used, index = np.unique(vertex_of_corner[corners], return_inverse=True)
    sizes = [mesh.polygons[int(f)].loop_total for f in faces]
    ends = np.cumsum(sizes)
    part = bpy.data.meshes.new(name)
    part.from_pydata([mesh.vertices[int(v)].co[:] for v in used], [],
                     [index[end - size:end].tolist() for end, size in zip(ends, sizes)])
    for slot in mesh.materials:
        part.materials.append(slot)
    part.polygons.foreach_set("material_index", [mesh.polygons[int(f)].material_index for f in faces])
    part.polygons.foreach_set("use_smooth", [mesh.polygons[int(f)].use_smooth for f in faces])
    for source in mesh.uv_layers:
        values = np.empty(len(mesh.loops) * 2, dtype=np.float32)
        source.uv.foreach_get("vector", values)
        part.uv_layers.new(name=source.name).uv.foreach_set(
            "vector", values.reshape(-1, 2)[corners].ravel())
    for source in mesh.color_attributes:
        values = np.empty(len(source.data) * 4, dtype=np.float32)
        source.data.foreach_get("color", values)
        chosen = used if source.domain == "POINT" else corners
        target = part.color_attributes.new(source.name, source.data_type, source.domain)
        target.data.foreach_set("color", values.reshape(-1, 4)[chosen].ravel())
    if mesh.color_attributes.active_color is not None:
        part.color_attributes.active_color = part.color_attributes[mesh.color_attributes.active_color.name]
    normals = np.empty(len(mesh.loops) * 3, dtype=np.float32)
    mesh.corner_normals.foreach_get("vector", normals)
    part.normals_split_custom_set(normals.reshape(-1, 3)[corners].tolist())
    part.update()
    return part


def split_for_lamps(lamps=None):
    """Cuts every mesh of the scene that too many lamps reach into parts between its faces.
    The first part keeps the name, the others are called <name>_part2 and so on. Without
    lamps it takes those of the hall; for a zone see zone_blocks.Zone.lamps()."""
    lamps = station_lamps() if lamps is None else lamps
    # Blender works out matrix_world only when it is asked to.
    bpy.context.view_layer.update()
    for obj in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
        mesh = obj.data
        points = np.empty(len(mesh.vertices) * 3, dtype=np.float32)
        mesh.vertices.foreach_get("co", points)
        world = np.array(obj.matrix_world)
        points = points.reshape(-1, 3) @ world[:3, :3].T + world[:3, 3]
        points = np.stack([points[:, 0], points[:, 2], -points[:, 1]], axis=1)
        if lamps_missing(points.min(0), points.max(0), lamps) == 0:
            continue
        low = np.array([points[list(p.vertices)].min(0) for p in mesh.polygons])
        high = np.array([points[list(p.vertices)].max(0) for p in mesh.polygons])
        groups = lamp_groups(low, high, lamps)
        name = obj.name
        for number, faces in enumerate(sorted(groups, key=lambda g: g.min()), 1):
            part_name = name if number == 1 else f"{name}_part{number}"
            part = part_of_mesh(mesh, np.sort(faces), part_name)
            if number == 1:
                obj.data = part
            else:
                copy = bpy.data.objects.new(part_name, part)
                copy.matrix_world = obj.matrix_world
                bpy.context.scene.collection.objects.link(copy)
        bpy.data.meshes.remove(mesh)
        obj.data.name = name
        missing = sum(lamps_missing(low[g].min(0), high[g].max(0), lamps) for g in groups)
        note = f", {missing} lamps still missing" if missing else ""
        print(f"[poltva] {name}: {len(groups)} parts{note}")


def lay_no_pattern(material_name):
    """Tells the masonry shader by the alpha of the vertex colours that these are single bricks.
    For the materials that the library knows MaterialLibrary does it."""
    for obj in (o for o in bpy.context.scene.objects if o.type == "MESH"):
        slot = obj.data.materials.find(material_name)
        colours = obj.data.color_attributes.active_color
        for i in {i for p in obj.data.polygons if p.material_index == slot for i in p.vertices}:
            colours.data[i].color = (*colours.data[i].color[:3], 0.0)


def gather_under(parent_name, belongs):
    """Puts every mesh for whose name belongs(name) is true under one empty node at the origin,
    so that Godot can move them together. Call it after split_for_lamps()."""
    parent = bpy.data.objects.new(parent_name, None)
    bpy.context.scene.collection.objects.link(parent)
    for obj in [o for o in bpy.context.scene.objects if o.type == "MESH" and belongs(o.name)]:
        obj.parent = parent


def export(filename, animations=False):
    MODELS.mkdir(exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(MODELS / filename), export_format="GLB", export_yup=True,
        export_apply=True, export_animations=animations, export_vertex_color="ACTIVE",
        export_cameras=False, export_lights=False)
    print(f"[poltva] wrote models/{filename}")


def run(build):
    """Builds the model when its script is started directly."""
    if sys.modules["__main__"].__dict__.get("build") is build:
        reset()
        build()
