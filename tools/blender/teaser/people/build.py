"""Builds the people of the teaser:
  blender --background --python-exit-code 1 --python tools/blender/teaser/people/build.py -- [name ...]
Names are those of PEOPLE, "moves" and "things"; without names it builds everything. Each person is a model of its
own in teaser/models/, on the skeleton of rig.py."""

import pathlib
import sys
import time

import bpy

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[2]))
import common  # noqa: E402

common.MODELS = common.ROOT / "teaser" / "models"
from teaser.people import heroine, moves, things  # noqa: E402
from teaser.people.film_body import build_armature  # noqa: E402
from teaser.people.people import PEOPLE  # noqa: E402
from teaser.people.slim import slim  # noqa: E402

HEROINE = "myroslava"


def build_person(name):
    common.reset()
    if name == HEROINE:
        heroine.build(build_armature(heroine.MEASURES, heroine.BONES))
        export(f"person_{name}.glb")
        return
    dress = PEOPLE[name]
    body = dress()
    armature = build_armature(body.measures, body.bones)
    body.build(name, armature)
    export(f"person_{name}.glb")


def export(filename):
    bones = {bone.name for data in bpy.data.armatures for bone in data.bones}
    if clash := [obj.name for obj in bpy.data.objects if obj.type == "MESH" and obj.name in bones]:
        sys.exit(f"Godot would rename the bones of the same name: {clash}")
    bpy.ops.export_scene.gltf(
        filepath=str(common.MODELS / filename), export_format="GLB", export_yup=True, export_apply=False, export_animations=False,
        export_vertex_color="ACTIVE", export_cameras=False, export_lights=False, export_morph=True, export_morph_normal=False,
        export_try_sparse_sk=True,
        export_def_bones=False)
    slim(common.MODELS / filename)
    size = (common.MODELS / filename).stat().st_size / 1e6
    print(f"[poltva] wrote teaser/models/{filename}, {size:.1f} MB")


def main():
    names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    known = ["moves", "things", HEROINE, *PEOPLE]
    if unknown := [name for name in names if name not in known]:
        sys.exit(f"There is nothing called {unknown}")
    common.MODELS.mkdir(parents=True, exist_ok=True)
    for name in names or known:
        start = time.time()
        if name == "moves":
            moves.write(common.MODELS / "people_moves.bin")
        elif name == "things":
            common.reset()
            things.build()
            export("people_things.glb")
        else:
            build_person(name)
        print(f"[poltva] {name} took {time.time() - start:.0f} s")


main()
