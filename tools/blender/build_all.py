"""Rebuilds every model: blender --background --python-exit-code 1 --python tools/blender/build_all.py"""

import importlib
import pathlib
import sys

FOLDER = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(FOLDER))
import common  # noqa: E402

for script in sorted(FOLDER.glob("*.py")):
    if script.stem in ("common", "build_all"):
        continue
    common.reset()
    importlib.import_module(script.stem).build()
