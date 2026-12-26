"""Rebuilds every model, or only those named: blender --background --python-exit-code 1
--python tools/blender/build_all.py -- [name ...]"""

import importlib
import pathlib
import sys

FOLDER = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(FOLDER))
import common  # noqa: E402

NAMES = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
SCRIPTS = [s.stem for s in FOLDER.glob("*.py")]
if unknown := [name for name in NAMES if name not in SCRIPTS]:
    sys.exit(f"There is no model script {unknown}")
for script in sorted(FOLDER.glob("*.py")):
    if script.stem in ("common", "build_all", "zone_blocks") or NAMES and script.stem not in NAMES:
        continue
    common.reset()
    importlib.import_module(script.stem).build()
