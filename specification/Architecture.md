# Poltva: Architecture

Dec 24, 2026

This document describes how the game is built: the engine setup, the modules and the signals between them, data formats, performance budgets, tests and the build. What the modules implement is in [Design.md](Design.md) and [UX.md](UX.md).

Items marked *(proposed)* are new in these documents and await approval. Everything else comes from the original [level specification](concept/Poltva%20Dry%20Ford%20level%20specification.md) or was approved after it. Where they differ, this document wins.

## Environment

| Parameter | Value |
| --- | --- |
| Repository | `poltva` |
| Engine | Godot 4.7, Forward+ renderer |
| Language | GDScript with strict typing |
| Platform | macOS on Apple Silicon, arm64 |
| Target | 60 frames per second at 1920 × 1080 on a MacBook M1 |
| Physics | 60 ticks per second |
| Memory | Up to 2 GB in play |
| Level load | Up to 10 seconds on a MacBook M1 |

Strict typing is enforced by setting `debug/gdscript/warnings/untyped_declaration` to Error in `project.godot` *(proposed)*.

## Principles

1. **One owner for the water.** WaterSystem alone holds the water level. Every other module learns about it from WaterSystem's signals.
2. **Signals between modules.** Modules talk through signals and never call each other directly.
3. **Numbers and lines in data.** Every gameplay number lives in `data/balance.tres`, every line in `data/lines.json`.
4. **Everything can be rebuilt.** Every model is produced by a Blender Python script kept in the repository.

How principle 2 applies to autoloads *(proposed)*: the autoloads WaterSystem, NoiseBus, QuestState and VoicePlayer are shared channels. Any module may call an autoload's request method, such as `NoiseBus.emit_noise()`, `WaterSystem.request_state()` or `VoicePlayer.play()`, and connect to its signals. No module holds a reference to another non-autoload module such as Player, EnemyAI or CrowdDirector.

## Project structure

```
poltva/
  project.godot
  autoload/       WaterSystem, NoiseBus, QuestState, VoicePlayer
  player/         movement, lamp, weapons, damp
  actors/         residents, enemies, CrowdDirector
  level/          seven zones as separate scenes, LightGrid
  data/           balance.tres, lines.json
  audio/voice/    recorded lines
  shaders/        water, wet brick
  tests/          automated checks
  models/         glTF exported from Blender (proposed)
  tools/blender/  Blender Python scripts, with a .gdignore file (proposed)
```

## Modules

| Module | Kind, folder | Responsibility | Emits | Listens to |
| --- | --- | --- | --- | --- |
| WaterSystem | autoload, `autoload/` | Single source of truth for the water level and state | `water_state_changed`, `water_level_changed` | `stage_changed` |
| NoiseBus | autoload, `autoload/` | Sound events with a radius; masks them while the bell rings | `noise_emitted` | `bell_rang` |
| QuestState | autoload, `autoload/` | Stages, the choice, checkpoints, known facts, the bell's timing, saving *(proposed)* | `stage_changed`, `bell_rang`, `fact_learned`, `checkpoint_reached` | `water_state_changed`, `player_failed` |
| VoicePlayer | autoload, `autoload/` | Plays lines with subtitles | none | `bell_rang` |
| LightGrid | `level/` | Lamp brightness driven by the water | none | `water_state_changed` |
| CrowdDirector | `actors/` | Schedule and reactions of 30 residents | none | `water_state_changed`, `noise_emitted`, `bell_rang`, `stage_changed`, `weapon_drawn`, `fact_learned` |
| EnemyAI | `actors/` | States idle, search, attack, retreat; navigation | none | `water_level_changed`, `noise_emitted`, `bell_rang` |
| Player | `player/` | Movement, lamp, weapons, damp | `weapon_drawn`, `player_failed` (noise goes through NoiseBus) | `water_level_changed`, `checkpoint_reached` |

## Signal contract

| Signal | Sender | Listeners |
| --- | --- | --- |
| `water_state_changed(state)` | WaterSystem | LightGrid, CrowdDirector, QuestState |
| `water_level_changed(height)` | WaterSystem | Water shader, Player, EnemyAI |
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
- `height`: `float`, metres relative to the guard footbridge.
- `position`: `Vector3` in world space. `radius`: `float`, metres. `source`: `StringName`, such as `&"player_step"`.
- `duration`: `float`, seconds.
- `stage`: `int`, from 1 to 5.
- `fact`: `StringName`. `is_drawn`: `bool`. `cause`: `StringName`, `&"hits"` or `&"drowned"`.

Timing *(proposed)*: `water_state_changed` fires when a transition starts and carries the target state, so listeners have the full 40 seconds to react. `water_level_changed` fires on every physics tick while the height moves.

Signal likely needed later *(proposed)*: `choice_made(choice)` from QuestState.

## Water

- The water is a plane with a shader, and WaterSystem sets its height. There is no fluid simulation.
- WaterSystem moves the height between the levels in `balance.tres` over `water_transition_s`.
- New states are requested by QuestState through `stage_changed` and by the gates in zone 6 *(proposed)*.
- Player compares its camera height with the water height to run the air timer and to make the harpoon gun damp after a dunking *(proposed)*.

## Light

- At most 6 lights cast shadows at once. The remaining lamps are shadowless.
- LightGrid sets the station lamps from the water state: barely glowing in drought, normal in the working state, bright and then failing in the surge.
- LightGrid gives shadows to the 6 lamps nearest the camera and re-picks them a few times per second *(proposed)*.
- The player's lamp belongs to Player and counts toward the 6 *(proposed)*.

## Crowd

- CrowdDirector runs 30 residents on an 8-minute schedule and their reactions to the weapon, the bell and alarms.
- Beyond 20 metres residents become silhouettes with simplified animation.
- Resident updates are spread across frames to stay inside the crowd-and-enemies budget *(proposed)*.

## Enemy AI

- States: idle, search, attack, retreat. Durations come from `balance.tres`.
- Each enemy checks its senses 10 times per second.
- Feelers react to `noise_emitted` and to ripples. Guards react to the player's lamp and to movement in their line of sight.
- On `bell_rang` feelers lose the trail for the given duration and swim away.
- Paths are built through NavigationServer3D. Each water state has its own navigation mesh, baked in advance, so a change to level geometry means rebaking all three.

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
- The palette is dark brick, rust, greenish water and yellow light. The shaders are water and wet brick.

## Performance budget

A frame has 16.6 ms, and these limits leave about 3 ms spare.

| Part | Limit |
| --- | --- |
| Graphics | 9 ms |
| Crowd and enemies | 2.5 ms |
| Physics and navigation | 1.5 ms |
| Other logic | 0.6 ms |

## Tests

- Tests run without a window through `godot --headless`.
- One test checks that every zone has an exit in every water state. For each state it asks NavigationServer3D for a path from each zone's entry point to at least one exit marker *(proposed method)*.
- One test checks `lines.json` against the recordings present.
- One automated test passes through every stage without errors.
- Phase 0 captures the scene from five fixed viewpoints. Headless mode does not render, so this runs in a normal window: the probe scene holds five `Marker3D` cameras, and a script saves a PNG from each *(proposed)*.

## Build

- The build is exported as an `.app` for macOS arm64.
- Local signing is enough for one's own Mac, while distribution needs Apple notarization.

## Open questions

1. Test framework: GUT or gdUnit4 (both support Godot 4).
2. When EnemyAI and residents switch to the next navigation mesh during a 40-second transition.
3. Whether the player's lamp counts toward the 6 shadow-casting lights.
