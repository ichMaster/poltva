"""Builds the models and scenes of the teaser. Names after -- choose scripts, for example 02 or shared."""

import pathlib
import sys
import time

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import kit

names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
scripts = ["shared"] + sorted(p.stem for p in HERE.glob("set_*.py"))
for script in scripts:
    if names and not any(n == script or script.startswith(f"set_{n}") for n in names):
        continue
    started = time.time()
    kit.reset()
    __import__(script).build()
    print(f"[teaser] {script}: {time.time() - started:.1f} s")
