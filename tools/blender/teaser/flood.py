"""blender -b --factory-startup -P tools/blender/teaser/flood.py -- <place> <folder> [voxel in m] [frames] [--keep | --again]
Simulates the flood of one shot and writes its frames to <folder>/<place>. What the solver leaves is large and is
deleted, but with --keep it stays in <folder>/<place>_cache, and with --again the frames are written from there
without a new simulation. --again needs the same voxel and frames."""

import os
import shutil
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import flood_air  # noqa: E402
import flood_places  # noqa: E402
import flood_solver as fs  # noqa: E402

words = sys.argv[sys.argv.index("--") + 1:]
keep, again = "--keep" in words, "--again" in words
name, folder, *rest = [w for w in words if not w.startswith("--")]
place, voxel, frames = flood_places.PLACES[name]
voxel = float(rest[0]) if rest else voxel
frames = int(rest[1]) if len(rest) > 1 else frames
cache = os.path.join(os.path.abspath(folder), name + "_cache")
fs.begin(frames)
low, high, solver, boards, air = place()
if again:
    domain = fs.add_domain(low, high, voxel, cache + "_none", frames, **solver)
    fs.replay(domain, cache)
else:
    shutil.rmtree(cache, ignore_errors=True)
    domain = fs.add_domain(low, high, voxel, cache, frames, **solver)
    fs.bake(domain)
fs.export(domain, cache, os.path.join(folder, name), frames, low, high, boards, keep=keep or again)
flood_air.fill(os.path.join(folder, name), **air)
if not keep and not again:
    shutil.rmtree(cache, ignore_errors=True)
