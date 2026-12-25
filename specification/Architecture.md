# Poltva: Architecture

Dec 24, 2026

This document describes how the game is built: the engine setup, the modules and the signals between them, data formats, performance budgets, tests and the build. What the modules implement is in [Design.md](Design.md) and [UX.md](UX.md).

Items marked *(proposed)* are new in these documents and await approval. Everything else comes from the original [level specification](concept/Poltva%20Dry%20Ford%20level%20specification.md) or was approved after it. Where they differ, this document wins.

## Environment

| Parameter | Value |
| --- | --- |
| Repository | `poltva` |
| Engine | Godot 4.7, Mobile renderer (Forward+ took twice the graphics budget in Phase 0) |
| Language | GDScript with strict typing |
| Platform | macOS 14 or newer on Apple Silicon, arm64 |
| Target | 60 frames per second at 1920 × 1080 on a MacBook M1 |
| Physics | 60 ticks per second |
| Memory | Up to 2 GB in play |
| Level load | Up to 10 seconds on a MacBook M1 |

Strict typing is enforced by setting `debug/gdscript/warnings/untyped_declaration` to Error in `project.godot`.

## Principles

1. **One owner for the water.** WaterSystem alone holds the water level. Every other module learns about it from WaterSystem's signals.
2. **Signals between modules.** Modules talk through signals and never call each other directly.
3. **Numbers and lines in data.** Every gameplay number lives in `data/balance.tres`, every line in `data/lines.json`.
4. **Everything can be rebuilt.** Every model is produced by a Blender Python script kept in the repository.

How principle 2 applies to autoloads: the autoloads WaterSystem, NoiseBus, QuestState and VoicePlayer are shared channels. Any module may call an autoload's request method, such as `NoiseBus.emit_noise()`, `WaterSystem.request_state()` or `VoicePlayer.play()`, and connect to its signals. No module holds a reference to another non-autoload module such as Player, EnemyAI or CrowdDirector. Two exceptions *(proposed)*: a scene may start the modules that are its own children, as Hall does with Ferry and LowestTier, and the debug keys may call the player's `place_at()`.

## Project structure

```
poltva/
  project.godot
  autoload/       WaterSystem, NoiseBus, QuestState, VoicePlayer
  player/         movement, lamp, weapons, damp
  actors/         residents, enemies, CrowdDirector
  level/          the level and its parts: water surface, LightGrid, HallAtmosphere, ferry, gates
  level/zones/    seven zones as separate scenes
  level/blocks/   what zones are built of: blocks, rungs, links, things to use
  level/navigation/  baked navigation meshes, one per water state
  data/           balance.tres, lines.json
  audio/voice/    recorded lines
  shaders/        water, surfaces, atmosphere, figures
  materials/      one material per surface name, with generated textures
  tests/          automated checks
  models/         glTF exported from Blender (proposed)
  tools/          build, test, capture and measurement scripts, the baker of the navigation
  tools/blender/  Blender Python scripts, with a .gdignore file (proposed)
  phases/         plan, decisions and validation of each phase
  addons/gut/     test framework
```

## Modules

| Module | Kind, folder | Responsibility | Emits | Listens to |
| --- | --- | --- | --- | --- |
| WaterSystem | autoload, `autoload/` | Single source of truth for the water level and state | `water_state_changed`, `water_level_changed` | `stage_changed` |
| NoiseBus | autoload, `autoload/` | Sound events with a radius; masks them while the bell rings | `noise_emitted` | `bell_rang` |
| QuestState | autoload, `autoload/` | Stages, the choice, checkpoints, known facts, the bell's timing, saving *(proposed)* | `stage_changed`, `bell_rang`, `fact_learned`, `checkpoint_reached` | `water_state_changed`, `player_failed` |
| VoicePlayer | autoload, `autoload/` | Plays lines with subtitles | none | `bell_rang` |
| LightGrid | `level/` | Lamp brightness driven by the water, choice of the lamps that cast shadows | none | `water_state_changed`, `water_level_changed` |
| Hall | `level/` | Materials of the hall's models and the wheel that turns | none | `water_level_changed` |
| Ferry | `level/` | The boat: it floats, crosses the canal and carries the player | none | `water_state_changed`, `water_level_changed` |
| LowestTier | `level/` | Raises the lowest tier in a surge and shuts the lids over its stairs and the ladders from the quay | none | `water_state_changed`, `water_level_changed` |
| GateControl | `level/` | A hand wheel in zone 6: requests a water state and moves one gate leaf | none | `water_state_changed` |
| OneWayDoor | `level/` | The door from zone 7 to the hall, which opens from one side only | `opened` | none |
| LevelNavigation | `level/` | Holds the three baked navigation meshes and puts the right one on the map; lets paths through a door once it is open | none | `water_state_changed`, `water_level_changed`, `opened` |
| WaterSurface | `level/` | The plane of the water, its shader and its glints | none | `water_level_changed` |
| HallAtmosphere | `level/` | Haze, mist, dust, dripping and the grading of the picture, by the height of the water | none | `water_level_changed` |
| CrowdDirector | `actors/` | Schedule and reactions of 30 residents | none | `water_state_changed`, `noise_emitted`, `bell_rang`, `stage_changed`, `weapon_drawn`, `fact_learned` |
| EnemyAI | `actors/` | States idle, search, attack, retreat; navigation | none | `water_level_changed`, `noise_emitted`, `bell_rang` |
| Player | `player/` | Movement, lamp, weapons, damp | `weapon_drawn`, `player_failed` (noise goes through NoiseBus) | `water_level_changed`, `checkpoint_reached` |

## Signal contract

| Signal | Sender | Listeners |
| --- | --- | --- |
| `water_state_changed(state)` | WaterSystem | LightGrid, Ferry, LowestTier, GateControl, LevelNavigation, CrowdDirector, QuestState |
| `water_level_changed(height)` | WaterSystem | WaterSurface, LightGrid, Hall, HallAtmosphere, Ferry, LowestTier, LevelNavigation, Player, EnemyAI |
| `opened` | a door around a `RouteLink` | LevelNavigation |
| `noise_emitted(position, radius, source)` | NoiseBus | EnemyAI, CrowdDirector |
| `bell_rang(duration)` | QuestState | NoiseBus, EnemyAI, CrowdDirector, VoicePlayer |
| `stage_changed(stage)` | QuestState | WaterSystem, CrowdDirector |
| `fact_learned(fact)` | QuestState | CrowdDirector |
| `checkpoint_reached(stage)` | QuestState | Player |
| `weapon_drawn(is_drawn)` | Player | CrowdDirector |
| `player_failed(cause)` | Player | QuestState |

While the bell rings, NoiseBus drops every sound event for the duration given in `bell_rang`. No other module implements the masking.

Argument types *(proposed)*:

- `state`: the enum `WaterSystem.State` with values `DROUGHT`, `WORKING`, `SURGE`.
- `height`: `float`, metres above the working water level.
- `position`: `Vector3` in world space. `radius`: `float`, metres. `source`: `StringName`, such as `&"player_step"`.
- `duration`: `float`, seconds.
- `stage`: `int`, from 1 to 5.
- `fact`: `StringName`. `is_drawn`: `bool`. `cause`: `StringName`, `&"hits"` or `&"drowned"`.

Timing: `water_state_changed` fires when a transition starts and carries the target state, so listeners have the full 40 seconds to react. `water_level_changed` fires on every physics tick while the height moves. `set_state_immediately()` puts the water at a level without a transition, for loading a save and for tools: it sends `water_state_changed` if the state is another one or the water was still moving, and `water_level_changed` once. A module that starts later asks `get_state()` and `get_height()`. `get_time_left()` tells how long the transition still takes.

Signal likely needed later *(proposed)*: `choice_made(choice)` from QuestState.

## Level

- `level/dry_ford.tscn` holds the whole level: the seven zones, the hall with its models, the water, the lamps, the people and the navigation. `level/game.tscn` adds the player and the debug keys; `level/probe.tscn` holds the level with a free camera for pictures and measurements. The app starts with `level/start.tscn`, which goes on to the game, or to the probe if it was started with `--probe`, `--capture` or `--measure`.
- All zones are drawn in the coordinates of the hall and stand at the origin: x across the canal, y up from the working water level, z along the canal, with the route toward −z. Numbers of connections are in the [plan of Phase 1](../phases/phase-1/plan.md).
- Every zone has the script `level/zones/zone.gd` and the same children: `Floor`, `Walls`, `Props`, `Lights`, `Connections` and `Markers`. The outline of `Floor` is the size of the zone in Design.md. Markers say where the route enters, also per water state, and where the exits lead.
- Until Phase 5 the zones except the hall consist of `Block` nodes, boxes and ramps with a size and a kind of surface *(proposed)*. The hall has its models, and its solid ground is built by `level/hall_ground.gd` from `level/hall_layout.json`. Some sizes in that script and the solids of single things in `zone_3_hall.tscn` repeat numbers of the Blender scripts, so a change there needs one here too; `test_hall_body` compares the models with the solids.
- Four things connect or serve modules without a reference between them:
  - `Rungs` are rungs or a ladder that the player climbs.
  - `RouteLink` is a way that a navigation mesh cannot show: a hole, a door, a drop. The baker reads it, and LevelNavigation finds a door again by its path in the tree. A door sets `one_way` of its link to false and emits `opened`; a door with another signal would not change the paths.
  - `Interactable` is something to use with E. The player calls only its `use()`; the owner of the node listens to its signal `used`. With `only_tells` it only shows a text, without the key.
  - Ground that moves is an `AnimatableBody3D` moved in `_physics_process`, so that it carries the player.
- Node groups are part of the contracts between scripts:
  - `player`, `zones`, `station_lamps`, `interactables`, `rungs` and `route_links` hold what their names say.
  - `lowest_tier_body` is the body of the lowest tier. LowestTier moves it, and its height is the lift of the tier for everybody who stands or walks there.
  - `surge_lids` are the lids and the quay ladders. LowestTier calls `set_shut()` on them.
  - `not_in_navigation` are bodies that the baker leaves out.
- Physics layers: 1 ground, 2 moving ground, 3 player, 4 things to use, 5 rungs.

## Player

- The body is moved by the player's own script and not by `move_and_slide()`, because steps, water, rungs and moving decks need their own rules. Ask `is_on_ground()`, not `is_on_floor()`.
- It moves in physics ticks only, so equal input gives an equal way. The scripted walker of the tests depends on that.
- `place_at()` puts the player somewhere at once: for checkpoints, debug keys and tests.
- Until Phase 2 a plain light without shadow is always on *(proposed)*.

## Water

- The water is a plane with a shader, and WaterSystem sets its height. There is no fluid simulation.
- WaterSystem moves the height between the levels in `balance.tres` over `water_transition_s`, at a steady speed. A new request during a transition turns the water around from its current height and takes the full time again.
- The water shader lights itself: it mirrors the scene through the depth buffer and draws the glints of the lamps in the node group `station_lamps`. In the hall a light outside this group does not show on the water.
- Outside the hall the water shows the glints of the 8 nearest zone lamps only.
- New states are requested by QuestState through `stage_changed` and by the gates in zone 6 *(proposed)*.
- Player compares its camera height with the water height to run the air timer and to make the harpoon gun damp after a dunking *(proposed)*.

## Light

- At most 6 lights cast shadows at once. The remaining lamps are shadowless.
- LightGrid sets the station lamps from the water state: barely glowing in drought, normal in the working state, bright and then failing in the surge.
- Every station lamp is an `OmniLight3D` in the group `station_lamps`. LightGrid gives shadows to the 6 lit lamps nearest the camera and re-picks them a few times per second. If the nearest one is more than 20 metres away, as in the other zones, no lamp casts a shadow.
- In a surge the lamps burn brighter as the water rises. They start to fail `surge_bright_s` after it stands at the surge level and take `surge_failing_s` for it, except for a few that keep glowing weakly. Lamps under water are out.
- The Mobile renderer lights a mesh with at most 8 omni lights. Of the lamps whose range overlaps the bounding box of the mesh it takes those with the least distance from the centre of the box, divided by range and energy. The range counts as a box too, so lights must not be turned. A long mesh can therefore lose a lamp that hangs right beside its end. The Blender scripts divide the meshes of the hall until every part gets all lamps that visibly reach it among the first 7; one place stays free for the player's lamp. Positions, ranges and strengths of the lamps are in `level/hall_layout.json`; after a change the models must be rebuilt.
- For the same reason a lamp dims through the colour of its light, and its energy stays constant. Otherwise a flickering lamp would push others on and off.
- Only people within 4.5 metres of the camera cast shadows, because a moving body makes the engine draw the shadow map of every lamp around it again. The water wheel casts none.
- HallAtmosphere fades its mist out within 3 metres of the ends of the hall.
- The player's lamp belongs to Player and counts toward the 6: while it is on, only the 5 nearest station lamps cast shadows.

## Crowd

- CrowdDirector runs 30 residents on an 8-minute schedule and their reactions to the weapon, the bell and alarms.
- Beyond 20 metres residents become silhouettes with simplified animation.
- One script updates all residents. Their movement is baked from Blender clips into a texture, and a shader poses the bodies, so that equal bodies are drawn together and no work per bone falls on the processor.

## Enemy AI

- States: idle, search, attack, retreat. Durations come from `balance.tres`.
- Each enemy checks its senses 10 times per second.
- Feelers react to `noise_emitted` and to ripples. Guards react to the player's lamp and to movement in their line of sight.
- On `bell_rang` feelers lose the trail for the given duration and swim away.
- Paths are built through NavigationServer3D. Each water state has its own navigation mesh, baked in advance by `tools/bake_navigation.sh`. After any change of colliders, rungs, links or markers all three must be baked again; a test fails if they are older than the level.
- Navigation layers: 1 for ground, 2 for deep water, 3 for links over rungs, holes, doors and drops. A character asks only for the layers it can use. Water shallower than `swim_from_m` counts as ground.
- Links between floor and water lead both ways where the floor is at most `climb_out_m` above the water, and only into the water from floors up to 1.0 metre. Parts of the mesh that nothing reaches are left out.
- When the water rises, characters switch to the mesh of the new state at the start of the transition; when it falls, at its end. Whoever is below when the water begins to rise goes to the nearest exit.

## Data formats

### balance.tres

A custom `Resource` class, `data/balance.gd`, declares one typed `@export` field per value. `data/balance.tres` holds the values, and modules load it with `preload` *(proposed)*. The field list is in [Design.md, Balance values](Design.md#balance-values).

### lines.json

```
{
  "id": "teofila_bell_01",
  "speaker": "teofila",
  "text_uk": "Дзвін старий. Старі речі розмовляють самі.",
  "audio": "audio/voice/teofila_bell_01.ogg",
  "stage": 2,
  "water": "any"
}
```

The sample line means "The bell is old. Old things talk by themselves."

| Field | Meaning |
| --- | --- |
| `id` | Unique line id, in the form `<speaker>_<topic>_<nn>` *(proposed)* |
| `speaker` | Lowercase character id: `myroslava`, `teofila`, `hnat`, `yurchyk`, `ostap`, or `resident_1` to `resident_4` for the shared resident voices *(proposed ids)* |
| `text_uk` | Ukrainian text, also shown as the subtitle |
| `audio` | Path of the recording |
| `stage` | Story stage in which the line is available |
| `water` | `any` or a water state name |
| `requires` | List of facts the player must already know, for rumours *(proposed)* |

Recordings are OGG Vorbis, mono, 48 kHz.

### Save file

The game writes JSON to `user://save.json` at every checkpoint. The file holds the format version, stage, water state, equipment, whether the harpoon gun is damp, lines heard, facts known and the player's choice. A corrupted file does not stop the game: it offers to restart the level.

Example *(proposed)*:

```
{
  "version": 1,
  "stage": 3,
  "water": "drought",
  "equipment": { "harpoons": 5, "wrench": true, "lamp_charge_s": 180.0, "gun_damp": false, "matches": 4 },
  "lines_heard": ["teofila_bell_01"],
  "facts_known": ["bell_rings_by_itself"],
  "choice": null
}
```

A file with an unknown `version` is treated as corrupted *(proposed)*.

## VoicePlayer

- Plays a line by its id and shows the subtitle.
- Never lets two story lines sound at once; a new story line waits until the current one ends *(proposed)*.
- If a recording does not exist yet, shows the text only.
- Plays each voice from the speaker's position through `AudioStreamPlayer3D`. Each zone has an `Area3D` that sends voices to a reverb bus, with more reverb in the hall than in the passages *(proposed)*.
- On `bell_rang` residents' lines pause and resume after the bell.

## Asset pipeline

- Models are built by Python scripts in Blender and exported to glTF. Materials, water and light are set up in Godot.
- The scripts live in the repository, so every model can be rebuilt. Exported files are not edited by hand.
- A model is rebuilt with `blender --background --python tools/blender/<model>.py` *(proposed)*.
- All models are rebuilt with `tools/build_models.sh`. Two builds in a row give identical files.
- Positions that models and scenes share, such as tiers, lamps and viewpoints, are in `level/hall_layout.json`. Both the Blender scripts and Godot read it.
- A Blender script names each material slot, and `MaterialLibrary` gives it the material of the same name from `materials/`. The figures of the crowd have materials of their own in `actors/materials/`. Materials are drawn from world position, or from the position in the model for things that move, and need no texture coordinates. Vertex colour is a tint; its alpha belongs to `MaterialLibrary` and stays 1 in the scripts.
- Textures are generated by `tools/textures/make_textures.gd` and `shaders/water_textures.gd`.
- The curtains, the laundry and the timber of the hall have no gloss from lamps, because it costs GPU time for every lamp. What wet surfaces mirror of the dim hall comes from `mirrored_hall()` in `shaders/surface_common.gdshaderinc`, not from the engine's sky reflection. HallAtmosphere sets its strength through the global shader parameter `hall_sheen`.
- The palette is dark brick, rust, greenish water and yellow light.

## Performance budget

A frame has 16.6 ms, and these limits leave about 3 ms spare.

| Part | Limit |
| --- | --- |
| Graphics | 9 ms |
| Crowd and enemies | 2.5 ms |
| Physics and navigation | 1.5 ms |
| Other logic | 0.6 ms |

## Tests

- Tests use GUT, kept in `addons/gut`, and run without a window through `godot --headless`.
- One test checks that every zone has an exit in every water state. For each state it asks NavigationServer3D for a path from each zone's entry point to at least one exit marker *(proposed method)*.
- The scripted walker, `tests/scripted_walker.gd`, walks the real player along a route with simulated keys. Tests of the whole level use it, with physics running faster than the clock.
- One test checks `lines.json` against the recordings present.
- One automated test passes through every stage without errors.
- Phase 0 captures the scene from five fixed viewpoints. Headless mode does not render, so this runs in a normal window: `tools/capture.sh` moves the camera through the five viewpoints of `level/hall_layout.json` and saves a PNG from each.

## Build

- The build is exported as an `.app` for macOS arm64.
- Local signing is enough for one's own Mac, while distribution needs Apple notarization.

## Open questions

1. How the player's lamp takes one of the 6 places for shadow-casting lights. LightGrid can give one up (`shadow_lamp_limit`), but the signal contract has no signal that says when the lamp is on. To settle before Phase 2.
