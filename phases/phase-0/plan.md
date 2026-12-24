# Phase 0 plan

Contracts: `project.godot`, `data/`, `autoload/water_system.gd`, `level/hall_layout.json` and `.gd`, `level/hall.*`, `level/probe.tscn`, `tools/blender/common.py` and `build_all.py`, `tests/test_probe_scene.gd`. They belong to the integrator; packages read them.

| Package | Owns | Criteria | Depends on | Status |
| --- | --- | --- | --- | --- |
| contracts | the files above, `tools/*.sh`, export preset, balance and water tests | 0.4 | none | Done |
| structure | `tools/blender/hall_structure.py`, `models/hall_structure.glb`, `tests/test_hall_structure.gd` | 0.1 hall, 0.6 | contracts | Merged |
| tiers | `tools/blender/hall_tiers.py`, `models/hall_tiers.glb`, `tests/test_hall_tiers.gd` | 0.1 tiers, 0.6 | contracts | Merged |
| props | `tools/blender/hall_props.py`, `models/hall_props.glb`, `tests/test_hall_props.gd` | 0.7 curtains and life, 0.6 | contracts | Merged |
| materials | `materials/`, `shaders/surface_*`, `level/material_library.gd`, `tests/test_materials.gd` | 0.7 brick, wood, rust, cloth | contracts | Merged |
| water | `shaders/water*`, `level/water_surface.*`, `tests/test_water_surface.gd` | 0.1 water, 0.7 canal | contracts | Merged |
| lights | `level/light_grid.*`, `level/station_lamp.*`, `tools/blender/lamp.py`, `models/lamp.glb`, `tests/test_light_grid.gd` | 0.1 lamps | contracts | Merged |
| crowd | `actors/`, `tools/blender/figure.py`, `models/figure.glb`, `shaders/figure*`, `tests/test_walking_crowd.gd` | 0.1 figures, 0.3 figures | contracts | Merged |
| atmosphere | `level/hall_atmosphere.*`, `shaders/atmosphere*`, `tests/test_hall_atmosphere.gd` | 0.7, 0.8 | contracts | Merged |
| camera | `level/probe_camera.*`, `tools/probe/capture_tool.*`, `tools/capture.sh`, `tests/test_probe_camera.gd` | 0.7 shots | contracts | Merged |
| recorder | `tools/probe/frame_recorder.*`, `tools/measure.sh`, `tests/test_frame_recorder.gd` | 0.2, 0.3, 0.5 | contracts | Merged |
| air | `level/hall_atmosphere.*`, `shaders/atmosphere_*`: dust, drops and rings for the Mobile renderer | 0.2, 0.7 | atmosphere, change of renderer | Merged |
| meter | `tools/probe/frame_*`, `tools/measure.sh`: GPU times on Metal, run without presenting | 0.2, 0.3 | recorder | Merged |
| water2 | `shaders/water.gdshader`: review finding, foam at outlines of submerged things | 0.7 | first review | Merged |
| props2 | `tools/blender/props/canal.py`, `tests/test_hall_props.gd`: review findings, mooring and wheel | 0.7 | first review | Merged |
| meter2 | `tools/probe/frame_*`, `tools/measure.sh`, `tests/test_frame_recorder.gd`: review findings, judged time and runs that do not count | 0.2, 0.3, 0.5 | first review | Merged |
