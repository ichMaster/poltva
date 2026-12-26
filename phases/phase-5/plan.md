# Phase 5 plan: atmosphere

Read this together with the Phase 5 section of [Roadmap.md](../../specification/Roadmap.md) and with [Design.md](../../specification/Design.md#the-station). The state before the work is in [measurements.md](evidence/measurements.md): every limit is kept, the graphics take 4.22 of 4.5 ms.

## How it is divided

The blocks of the grey box stay as the solid ground of the level, so routes, navigation and all walking tests keep their meaning. They become unseen (`Block.Kind.HIDDEN`) and say with `heard_as` what they are made of. What is seen comes from models built in Blender, below a node `Model` with the script `level/zones/zone_model.gd`.

## Contracts

| Contract | Meaning |
| --- | --- |
| `level/zone_viewpoints.json`, `HallLayout.zone_viewpoints()` | 17 viewpoints in the zones other than the hall, each with the water states in which a player can stand there |
| `tools/capture.sh --views z5,z6_dam <folder> [states]` | Pictures from them |
| `ZoneModel` in `level/zones/zone_model.gd` | Gives the models of a zone their materials |
| `tools/blender/zone_blocks.py` | Reads blocks, lights and places of a zone from its scene, so that model scripts repeat no numbers |
| `common.split_for_lamps(lamps)`, `tools/build_models.sh <name>` | Division of meshes by the lamps of a zone; one model alone |
| `laid_by_uv` in `surface_masonry.gdshader` | Vaults outside the hall give the metres along and across the courses as UV |
| New materials | `brick_wall`, `brick_arch`, `brick_fresh`, `iron_painted`, `rust`, `brass`, `bronze`, `cable`, `paper`, `clay`, `moss`, `plaster` |
| Bus `Music`, `Settings.volume_music`, `Settings.captions_on` | With their rows in the settings menu |
| `QuestState.intro_began`, `intro_ended`, `begin_intro()`, `end_intro()`, `is_in_intro()`, `prepare_new_game(true)` | The introduction of a new game. Whatever speaks, sounds or listens to keys waits for its end |
| `Ambience`, `LevelSounds`, `ZoneEcho` in `dry_ford.tscn`, `Captions` in `game.tscn`, autoload `MusicPlayer` | Empty scenes that the packages fill |

In the scenes of the zones the package `light` owns the node `Lights` and the bodies of the lamps, and the package of the zone everything else.

## Packages

| Package | What it builds | Files | Criteria |
| --- | --- | --- | --- |
| `zone-1` | Entrance tunnel, the shaft with the water marks | `zone_1.py`, `zone_1_tunnel.tscn`, `level/footbridge_gate/` | part of 5.1 |
| `zone-2` | Guard footbridge and its leaf of bars | `zone_2.py`, `zone_2_footbridge.tscn`, `footbridge_gate.*` | part of 5.1 |
| `zone-4` | Bell room, the bell, the ledger | `zone_4.py`, `zone_4_bell_room.tscn`, `bell.*` | part of 5.1 |
| `zone-5` | Walled-up passage, shaft and corridor | `zone_5.py`, `zone_5_passage.tscn` | part of 5.1 |
| `zone-6` | Sluice hall: ground, walls, ceiling, hideout, stairs | `zone_6.py`, `zone_6_sluice.tscn` | part of 5.1 |
| `sluice-works` | Gates, gears, controls, dam, gangway, bell cable, rails | `sluice_works.py`, `gate_control.*`, `dam.*`, `gangway.*`, `bell_pull.*` | part of 5.1 |
| `zone-7` | Upper walkway and the door to the hall | `zone_7.py`, `zone_7_walkway.tscn`, `one_way_door.*` | part of 5.1 |
| `hall-things` | What is still plain in the hall and everywhere: lids, rungs, matches, harpoon, stoves, goods, boat; the hall against its description | `hall_*.py`, `props/`, `small_things.py`, `lid.gd`, `rungs.gd`, `stove.*`, `matches.*`, `harpoon_pickup.*`, `trade/` | 5.7 |
| `people` | Residents and named characters, the figures of the final shots | `figures/`, `figure*`, `characters/` | |
| `mason-guards` | The three guards behind the brickwork | `guard_body.gd`, `mason_guard.*` | |
| `feelers` | The feelers | `feeler_body.gd`, `feeler.*` | |
| `hands` | Weapons, hands, lamp and map of the player | `player/weapons/`, `harpoon.*`, `player_lamp.*`, `player_map*` | |
| `surfaces` | Wet brick and all other surfaces, the line that the water leaves on walls | `shaders/surface_*`, `materials/`, `tools/textures/` | |
| `water` | Final water shader | `water.gdshader`, `water_textures.gd`, `water_surface.*` | |
| `light` | Lamps of every zone in every state, shadows, air of the zones | `light_grid.*`, `station_lamp.*`, `lamp.py`, `Lights` in all zones, `hall_atmosphere.*`, `environments/`, `atmosphere_*` | 5.5 |
| `ambience` | Water, dripping, boards, crowd, wheel | `ambience.*`, `tools/sounds/ambience.py` | |
| `effects` | Every single sound, also of doors, gates, winches, lids | `level_sounds.*`, the other `tools/sounds/` | |
| `echo` | Reverb of each zone for voices and sounds | `zone_echo.*`, `default_bus_layout.tres`, `voice_player.gd` | 5.6 |
| `voices` | Ten voices and all recordings | `tools/voices/`, `audio/voice/` | 5.2 |
| `music` | Music of the menu, the level by water and stage, the endings | `music_player.gd`, `audio/music/`, `tools/music/` | |
| `captions` | Captions for sounds, width of the key names | `captions.*` | |
| `measuring` | Measurement in every zone, with the surge | `tools/probe/`, `tools/measure.sh` | tool for 5.4 |
| `release` | Build, icon, version, debug keys only on request, still picture while loading | `export_presets.cfg`, `tools/build.sh`, `debug_keys.*`, `start.*`, `loading.*`, `app.gd` | |
| `intro` | The introduction of a new game (owner's request 5) | `level/intro/`, `test_intro.gd`, small places in `player.gd`, `story.gd`, `pause_menu.gd`, `game.tscn` | |
| `epilogue` | The explanation at the end (owner's request 7) | `level/ending/`, `test_ending.gd` | |
| `integration` | Test that no grey box is left, optimisation, measurements, shots, documents | `test_final_look.gd`, the documents | 5.1, 5.4, 5.7 |

5.3 and 5.8 are for the owner. The state of the packages is in the log below.

## Log

Dec 25, 2026, 22:13, to Dec 26. The base is `c1e1f7c`. Every package was built in its own worktree and tested there, then merged, looked at in pictures, and tested again together with the others.

| Package | Merged at |
| --- | --- |
| `measuring` | 23:42 |
| `echo` | 23:54 |
| `water` | 23:56 |
| `zone-6` | 23:59 |
| `zone-2` | 00:00 |
| `hall-things` | 00:07 |
| `zone-4` | 00:08 |
| `captions` | 00:10 |
| `music` | 00:17 |
| `zone-5` | 00:18 |
| `ambience` | 00:18 |
| `zone-1` | 00:20 |
| `feelers` | 00:20 |
| `zone-7` | 00:22 |
| `mason-guards` | 00:28 |
| `release` | 00:31 |
| `effects` | 00:36 |
| `epilogue` | 00:42 |
| `hands` | 00:51 |
| `sluice-works` | 01:06 |
| `light` | 01:09 |
| `surfaces` | 01:18 |
| `intro` | 01:34 |
| `people` | 01:51 |
| `voices` | 02:04 |

After the packages, all on Dec 26:

| Step | Time |
| --- | --- |
| Integration, both reviews, their fixes | 02:04 to 03:15 |
| Limits of the graphics in every zone, shorter loading | 03:15 to 07:15 |
| The clock of the measurements, review of the late changes | 07:15 to 07:35 |
| Final measurements, pictures, long runs, all tests | from 07:35 |
