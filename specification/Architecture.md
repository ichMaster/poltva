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
3. **Numbers and lines in data.** Every gameplay number lives in `data/balance.tres`, every line in `data/lines.json`, and how lines form conversations in `data/talks.json`.
4. **Everything can be rebuilt.** Every model is produced by a Blender Python script kept in the repository.

How principle 2 applies to autoloads: the autoloads WaterSystem, NoiseBus, QuestState, VoicePlayer and Settings are shared channels. Any module may call an autoload's request method, such as `NoiseBus.emit_noise()`, `WaterSystem.request_state()` or `VoicePlayer.play()`, and connect to its signals. The same holds for the static functions of helpers that belong to nobody, such as `Sounds`, `MaterialLibrary`, `Lines` and `MousePointer`, which holds the mouse for the game and frees it for the menus. No module holds a reference to another non-autoload module such as Player, EnemyAI or CrowdDirector. Three exceptions *(proposed)*: a scene may start the modules that are its own children, as Hall does with Ferry and LowestTier; the debug keys may call the player's `place_at()`; and Story finds the named characters by their group, asks whether one of them talks and where they are, and passes them to VoicePlayer as the speakers of its lines.

## Project structure

```
poltva/
  project.godot
  autoload/       Settings, WaterSystem, NoiseBus, QuestState, VoicePlayer
  player/         movement, lamp, weapons, damp, matches and rags, the map
  actors/         figures, enemies
  actors/crowd/   the 30 residents: schedule, ways, reactions, rumours
  actors/characters/  the named characters and the guard of the footbridge
  level/          the level and its parts: water surface, LightGrid, HallAtmosphere, ferry, gates
  level/trade/    the two offers: rag and map
  level/footbridge_gate/  materials of the gate, the water marks on the tunnel wall
  level/story/    the events of the five stages
  level/ending/   the final shots
  level/zones/    seven zones as separate scenes
  level/blocks/   what zones are built of: blocks, rungs, links, things to use
  level/navigation/  baked navigation meshes, one per water state
  menu/           main menu, pause menu, settings, credits and the ways between them
  data/           balance.tres, lines.json, talks.json, crowd.json, the saved game as a class
  audio/          the script that finds sounds by name
  audio/effects/  generated sounds
  audio/voice/    recorded lines, so far computed drafts
  shaders/        water, surfaces, atmosphere, figures, the edge of the player's view
  materials/      one material per surface name, with generated textures
  tests/          automated checks
  models/         glTF exported from Blender (proposed)
  tools/          build, test, capture and measurement scripts, the baker of the navigation
  tools/blender/  Blender Python scripts, with a .gdignore file (proposed)
  tools/sounds/   Python scripts that compute the sounds
  tools/voices/   Python scripts that compute the draft voices
  phases/         plan, decisions and validation of each phase
  addons/gut/     test framework
```

## Modules

| Module | Kind, folder | Responsibility | Emits | Listens to |
| --- | --- | --- | --- | --- |
| WaterSystem | autoload, `autoload/` | Single source of truth for the water level and state | `water_state_changed`, `water_level_changed` | `stage_changed` |
| NoiseBus | autoload, `autoload/` | Sound events with a radius; masks them while the bell rings | `noise_emitted` | `bell_rang` |
| Settings | autoload, `autoload/` | Keys, mouse, volumes, subtitles, display, and their file *(proposed)* | `changed` | none |
| QuestState | autoload, `autoload/` | Stages, the choice and its time, checkpoints, known facts, lines heard, the bell's timing, saving and loading | `stage_changed`, `choice_made`, `choice_missed`, `level_ended`, `bell_rang`, `fact_learned`, `checkpoint_reached`, `checkpoint_restored`, `saving`, `loaded` | `water_state_changed`, `player_failed` |
| VoicePlayer | autoload, `autoload/` | Plays lines with subtitles, one at a time, and asks for answers | `line_began`, `line_ended`, `answered` | `bell_rang`, `changed` |
| LightGrid | `level/` | Lamp brightness driven by the water, choice of the lamps that cast shadows | none | `water_state_changed`, `water_level_changed` |
| Hall | `level/` | Materials of the hall's models and the wheel that turns | none | `water_level_changed` |
| Ferry | `level/` | The boat: it floats, crosses the canal and carries the player | none | `water_state_changed`, `water_level_changed` |
| LowestTier | `level/` | Raises the lowest tier in a surge and shuts the lids over its stairs and the ladders from the quay. After the truth it breaks away | `lost` | `water_state_changed`, `water_level_changed`, `choice_made`, `checkpoint_restored` |
| Story | `level/story/` | The events of the five stages: when stages 3 and 5 begin, the bell in the tunnel and the one that rings by itself, the drought that comes back, lines of events, the end | none | `bell_rang`, `choice_made`, `checkpoint_restored`, `line_ended` |
| Ending | `level/ending/` | The final shots and the way to the credits | none | `level_ended`, `line_began` |
| GateControl | `level/` | A hand wheel in zone 6: requests a water state and moves one gate leaf. In stage 5 it closes all gates, which is the choice of the silence | none | `water_state_changed`, `stage_changed`, `choice_made`, `choice_missed`, `checkpoint_restored` |
| BellPull | `level/` | The handle of the bell cable on the platform, the choice of the truth | none | `bell_rang`, `stage_changed`, `choice_made`, `choice_missed`, `checkpoint_restored` |
| Gangway | `level/` | The way from Ostap's loft to the platform, which breaks when the gates are closed. The scene of zone 6 joins its signal to the handle | `cable_torn` | `choice_made`, `checkpoint_restored` |
| Dam | `level/` | The dam of the Masons: cracks, and lets the water through | none | `stage_changed`, `checkpoint_restored`, `water_level_changed`, `level_ended` |
| OneWayDoor | `level/` | The door from zone 7 to the hall, which opens from one side only | `opened` | `saving`, `loaded` |
| LevelNavigation | `level/` | Holds the three baked navigation meshes and puts the right one on the map; lets paths through a door once it is open | none | `water_state_changed`, `water_level_changed`, `opened` |
| Bell | `level/` | The sound of the bell in zone 4 | none | `bell_rang` |
| Checkpoint | `level/` | A place on the route that tells QuestState when the player gets there while the water stands still | none | `water_level_changed` |
| FootbridgeGate | `level/` | The gate behind the guard of the footbridge. It asks QuestState whether the guard has been answered | none | `checkpoint_restored` |
| Matches, RagOffer, MapOffer | `level/`, `level/trade/` | Matches to find, and the two goods to buy | MapOffer: `sold`; RagOffer: `spoke` | RagOffer: `line_began`, `line_ended`, `checkpoint_restored`; Matches: `saving`, `loaded` |
| Stove, HarpoonPickup | `level/` | Things that dry the harpoon gun and that hold a harpoon | none | Stove: `water_state_changed`, `water_level_changed`; HarpoonPickup: `saving`, `loaded` |
| WaterSurface | `level/` | The plane of the water, its shader and its glints | none | `water_level_changed` |
| HallAtmosphere | `level/` | Haze, mist, dust, dripping and the grading of the picture, by the height of the water, and the brightness of the settings | none | `water_level_changed`, `changed` |
| CrowdDirector | `actors/crowd/` | Schedule, ways, reactions and rumours of 30 residents | none | `water_state_changed`, `bell_rang`, `choice_made`, `checkpoint_restored`, `line_began`, `line_ended` |
| Character | `actors/characters/` | One named character: talks from `talks.json`, what they do meanwhile, their way to a dry place | none | `water_state_changed`, `bell_rang`, `choice_made`, `level_ended`, `checkpoint_restored`, `line_began`, `line_ended`, `answered` |
| EnemyAI | `actors/` | States idle, search, attack, retreat; navigation. `Enemy` is the base of `Feeler` and `MasonGuard` | none | `water_state_changed`, `water_level_changed`, `noise_emitted`, `bell_rang`, `stage_changed`, `level_ended`, `checkpoint_restored` |
| Player | `player/` | Movement, lamp, weapons, damp, steps, hits and air, matches, rags and the map | `weapon_drawn`, `player_failed` (noise goes through NoiseBus) | `water_state_changed`, `water_level_changed`, `checkpoint_reached`, `checkpoint_restored`, `stage_changed`, `choice_missed`, `level_ended`, `saving`, `loaded`, `changed` |
| App, MainMenu, PauseMenu, SettingsMenu, Credits | `menu/` | The ways between the menus and the game, loading, the pause | SettingsMenu: `closed` | SettingsMenu: `changed`. PauseMenu asks QuestState whether the level has ended and whether there is a saved game, and begins again from the checkpoint with `QuestState.report_failure()` |
| DebugKeys | `level/` | Keys for whoever checks the level: the water, the zones, stage 5, the bell. Also in the release build | none | `level_ended` |

## Signal contract

| Signal | Sender | Listeners |
| --- | --- | --- |
| `water_state_changed(state)` | WaterSystem | LightGrid, Ferry, LowestTier, GateControl, LevelNavigation, Stove, EnemyAI, CrowdDirector, Character, QuestState, Player |
| `water_level_changed(height)` | WaterSystem | WaterSurface, LightGrid, Hall, HallAtmosphere, Ferry, LowestTier, LevelNavigation, Stove, Checkpoint, Dam, Player, EnemyAI |
| `opened` | a door around a `RouteLink` | LevelNavigation |
| `noise_emitted(position, radius, source)` | NoiseBus | EnemyAI |
| `bell_rang(duration)` | QuestState | NoiseBus, Bell, BellPull, EnemyAI, CrowdDirector, Character, VoicePlayer, Story |
| `stage_changed(stage)` | QuestState | WaterSystem, Dam, GateControl, BellPull, EnemyAI, Player |
| `choice_made(choice)` | QuestState | Story, Gangway, GateControl, BellPull, LowestTier, CrowdDirector, Character |
| `choice_missed` | QuestState | Player, GateControl, BellPull |
| `level_ended(choice)` | QuestState | Ending, Dam, Player, EnemyAI, Character, DebugKeys |
| `saving(save)`, `loaded(save)` | QuestState | Player, HarpoonPickup, Matches, OneWayDoor |
| `changed` | Settings | Player, VoicePlayer, HallAtmosphere, SettingsMenu |
| `fact_learned(fact)` | QuestState | none so far: who needs a fact asks `QuestState.knows()` |
| `checkpoint_reached(stage)` | QuestState | Player |
| `checkpoint_restored(stage, place)` *(proposed)* | QuestState | Player, EnemyAI, CrowdDirector, Character, FootbridgeGate, RagOffer, Story, Dam, GateControl, BellPull, Gangway, LowestTier |
| `weapon_drawn(is_drawn)` | Player | parts of the player; others read `Target.holds_weapon` |
| `player_failed(cause)` | Player | QuestState |
| `cable_torn` | Gangway | BellPull, joined in the scene of zone 6 |
| `lost` | LowestTier | none so far: whoever needs to know asks QuestState for the fact `tier_is_lost` |
| `line_began(id)`, `line_ended(id)` *(proposed)* | VoicePlayer | Character, CrowdDirector, RagOffer; Ending `line_began`, Story `line_ended` |
| `answered(option)` *(proposed)* | VoicePlayer | Character |

The autoloads outlive the level. While it is being replaced its nodes have left the tree but are still connected, so a handler of an autoload's signal that uses places, the camera or sounds first asks `is_inside_tree()` *(proposed)*.

While the bell rings, NoiseBus drops every sound event for the duration given in `bell_rang`. No other module implements the masking.

Argument types *(proposed)*:

- `state`: the enum `WaterSystem.State` with values `DROUGHT`, `WORKING`, `SURGE`.
- `height`: `float`, metres above the working water level.
- `position`: `Vector3` in world space. `radius`: `float`, metres. `source`: `StringName`, such as `&"player_step"`.
- `duration`: `float`, seconds.
- `stage`: `int`, from 1 to 5. `place`: `Transform3D`, where the player stands and looks.
- `fact`: `StringName`. `is_drawn`: `bool`. `cause`: `StringName`, `&"hits"`, `&"drowned"`, `&"too_late"` or `&"restart"`.
- `choice`: `StringName`, `QuestState.TRUTH` or `QuestState.SILENCE`. `save`: `SaveGame`.

Timing: `water_state_changed` fires when a transition starts and carries the target state, so listeners have the full 40 seconds to react. `water_level_changed` fires on every physics tick while the height moves. `set_state_immediately()` puts the water at a level without a transition, for loading a save and for tools: it sends `water_state_changed` if the state is another one or the water was still moving, and `water_level_changed` once. A module that starts later asks `get_state()` and `get_height()`. `get_time_left()` tells how long the transition still takes.

After `player_failed` QuestState puts the water back to the state of the last checkpoint and sends `checkpoint_restored`. The player goes to the place, and the enemies go back to where they began *(proposed)*.

What the choice has changed must also stand there at once, without a movement or a sound, in a loaded game and after a failure: after `loaded` or `checkpoint_restored` each module asks `QuestState.get_choice()` *(proposed)*. Nothing has to be changed back, because a new game loads the level again.

### Stages

Stages 2 and 4 begin at a checkpoint on the way, stages 3 and 5 with an event of the story, `QuestState.begin_stage()`. Story decides when: it watches where the player is and what she knows. Every beginning is a checkpoint with a place, the state of the water and a saved game *(proposed)*.

`stage_changed(5)` means that the dam cracks. From then on QuestState counts the time for the choice; `choose()` accepts the first one and refuses the other. If the time runs out or the player fails before the choice, she goes back to the place of stage 5 and `stage_changed(5)` is sent again. After the choice the surge is the state to return to *(proposed)*.

## Level

- `level/dry_ford.tscn` holds the whole level: the seven zones, the hall with its models, the water, the lamps, the people and the navigation. `level/game.tscn` adds the player, the debug keys and the pause menu; `level/probe.tscn` holds the level with a free camera for pictures and measurements. The app starts with `level/start.tscn`, which goes on to the main menu, to a new game that is not saved if it was started with `--game`, or to the probe if it was started with `--probe`, `--capture` or `--measure`.
- All zones are drawn in the coordinates of the hall and stand at the origin: x across the canal, y up from the working water level, z along the canal, with the route toward −z. Numbers of connections are in the [plan of Phase 1](../phases/phase-1/plan.md).
- Every zone has the script `level/zones/zone.gd` and the same children: `Floor`, `Walls`, `Props`, `Lights`, `Connections` and `Markers`. The outline of `Floor` is the size of the zone in Design.md. Markers say where the route enters, also per water state, and where the exits lead.
- Until Phase 5 the zones except the hall consist of `Block` nodes, boxes and ramps with a size and a kind of surface *(proposed)*. The hall has its models, and its solid ground is built by `level/hall_ground.gd` from `level/hall_layout.json`. Some sizes in that script and the solids of single things in `zone_3_hall.tscn` repeat numbers of the Blender scripts, so a change there needs one here too; `test_hall_body` compares the models with the solids.
- Five things connect or serve modules without a reference between them:
  - `Rungs` are rungs or a ladder that the player climbs.
  - `RouteLink` is a way that a navigation mesh cannot show: a hole, a door, a drop. The baker reads it, and LevelNavigation finds a door again by its path in the tree. A door sets `one_way` of its link to false and emits `opened`; a door with another signal would not change the paths.
  - `Interactable` is something to use with E. The player calls its `use()`, or `refuse()` if she cannot pay; Ostap calls the `use()` of the door when he leaves; the owner of the node listens to its signals `used` and `refused`. `price` is what it costs in matches, `amount` how much of a thing she gets. With `only_tells` it only shows a text, without the key. `gives` names what the player gets, such as `&"harpoon"` or `&"dry_gun"`; the player's own parts take it from the signal `Player.used(thing)`, and tell with `Player.set_need()` whether she needs it now. If not, the thing shows its `prompt_without_need`, without the key *(proposed)*.
  - `Target`, in `actors/`, is somebody who can be noticed and hit. The player, every enemy, the named characters and the residents carry one. The owner keeps its values up to date (speed, crouching, lamp, depth, eyes) and listens to `was_hit`; others find it by its group or by physics layer 6, read the values and call only `hit()` *(proposed)*.
  - Ground that moves is an `AnimatableBody3D` moved in `_physics_process`, so that it carries the player.
- Node groups are part of the contracts between scripts:
  - `player`, `zones`, `station_lamps`, `interactables`, `rungs` and `route_links` hold what their names say.
  - `lowest_tier_body` is the body of the lowest tier. LowestTier moves it, and its height is the lift of the tier for everybody who stands or walks there.
  - `surge_lids` are the lids and the quay ladders. LowestTier calls `set_shut()` on them.
  - `not_in_navigation` are bodies that the baker leaves out.
  - `player_target` holds the `Target` of the player, `enemy_targets` those of everybody else, also of the characters and residents, who hear of no blow. `enemies` holds the enemies themselves.
  - `characters` are the named characters, and `water_marks` the marks on the tunnel wall that the guard of the footbridge asks for.
  - `shadow_lights` are lights outside LightGrid that cast a shadow, so far the player's lamp. LightGrid gives up one of its places for each that is lit.
- Physics layers: 1 ground, 2 moving ground, 3 player, 4 things to use, 5 rungs, 6 targets.
- Enemies, characters and residents have no body in the physics. The player does not walk through them, because her script stops at an active `Target`. That of a dead enemy is not active, nor that of a resident on a ladder or stair or behind a curtain, nor any resident's while the water rises. She is never pushed, and between an enemy and a wall she can squeeze past *(proposed)*.

## Player

- The body is moved by the player's own script and not by `move_and_slide()`, because steps, water, rungs and moving decks need their own rules. Ask `is_on_ground()`, not `is_on_floor()`.
- It moves in physics ticks only, so equal input gives an equal way. The scripted walker of the tests depends on that.
- `place_at()` puts the player somewhere at once: for checkpoints, debug keys and tests.
- Lamp, weapons, steps and condition (hits, air, failure) are scenes of their own below the player. They belong to the module and may use what is public in `player.gd` *(proposed)*.

## Water

- The water is a plane with a shader, and WaterSystem sets its height. There is no fluid simulation.
- WaterSystem moves the height between the levels in `balance.tres` over `water_transition_s`, at a steady speed. A new request during a transition turns the water around from its current height and takes the full time again.
- The water shader lights itself: it mirrors the scene through the depth buffer and draws the glints of the lamps in the node group `station_lamps`. Outside the hall it shows the glints of the 8 nearest zone lamps only. Of all other lights it shows one: the spot light from the group `shadow_lights`, which is the lamp of the player, and without its shadow *(proposed)*.
- New states are requested by QuestState through `stage_changed`, by the gates in zone 6, and by Story, which asks for the drought again when the player comes back to the station in stages 3 and 4. Ending and the main menu put the water at the working level at once *(proposed)*.
- Player compares its camera height with the water height to run the air timer and to make the harpoon gun damp. The gun gets damp as soon as she swims, not only when her head is under water *(proposed)*.

## Light

- At most 6 lights cast shadows at once. The remaining lamps are shadowless.
- LightGrid sets the station lamps from the water state: barely glowing in drought, normal in the working state, bright and then failing in the surge.
- Every station lamp is an `OmniLight3D` in the group `station_lamps`. LightGrid gives shadows to the 6 lit lamps nearest the camera and re-picks them a few times per second. If the nearest one is more than 20 metres away, as in the other zones, no lamp casts a shadow.
- In a surge the lamps burn brighter as the water rises. They start to fail `surge_bright_s` after it stands at the surge level and take `surge_failing_s` for it, except for a few that keep glowing weakly. Lamps under water are out.
- The Mobile renderer lights a mesh with at most 8 omni lights. Of the lamps whose range overlaps the bounding box of the mesh it takes those with the least distance from the centre of the box, divided by range and energy. The range counts as a box too, so lights must not be turned. A long mesh can therefore lose a lamp that hangs right beside its end. The Blender scripts divide the meshes of the hall until every part gets all lamps that visibly reach it among the first 7; one place stays free for a lamp that somebody carries, such as a guard's lantern. The player's lamp is a spot light, and the engine counts those apart from the omni lights, also up to 8 per mesh. Positions, ranges and strengths of the lamps are in `level/hall_layout.json`; after a change the models must be rebuilt.
- For the same reason a lamp dims through the colour of its light, and its energy stays constant. Otherwise a flickering lamp would push others on and off. The player's lamp dims through its energy, because it is the only spot light.
- Only people within 4.5 metres of the camera cast shadows, because a moving body makes the engine draw the shadow map of every lamp around it again. The water wheel casts none.
- HallAtmosphere fades its mist out within 3 metres of the ends of the hall.
- The player's lamp belongs to Player and counts toward the 6: while it is on, only the 5 nearest station lamps cast shadows. LightGrid finds it through the node group `shadow_lights`.

## Crowd

- CrowdDirector runs 30 residents on an 8-minute schedule and their reactions to the weapon, the bell and alarms. An alarm goes before the weapon, the weapon before the bell, the bell before the schedule *(proposed)*.
- Beyond 20 metres residents become silhouettes with simplified animation.
- One script updates all residents. Their movement is baked from Blender clips into a texture, and a shader poses the bodies, so that equal bodies are drawn together and no work per bone falls on the processor.
- The parts of the module, all in `actors/crowd/` *(proposed)*: `CrowdSchedule` answers who does what where at a moment of the cycle; `CrowdWays` is a graph of the hall, built once from `level/hall_layout.json`, the constants of `hall_ground.gd` and every `Block` and `Rungs` of `zone_3_hall.tscn`, so that a moved block changes the ways, and `ResidentWalker` leads one person over it without the physics or the NavigationServer; `Resident` is what one person does now; `Rumours` lets somebody near the player speak.
- In an alarm everybody goes to the two upper tiers. The ladder or stair is chosen by the time the whole way takes, with the queue before it.
- `Figure.act()` shows a clip on the spot, `Figure.animate_as()` one whose steps follow the speed. The names of the clips are the keys of `FigureModel.clips`; `FigureModel.shared()` bakes them once for everybody. The scripts of the bodies and clips are in `tools/blender/figures/` *(proposed)*.
- The named characters in `actors/characters/` use the same figures, but each moves by itself on a way of a few markers. They are in the node group `characters`, and the residents walk round them.

## Enemy AI

- States: idle, search, attack, retreat. Durations come from `balance.tres`.
- Each enemy checks its senses 10 times per second.
- Feelers react to `noise_emitted` and to ripples. Guards react to the player's lamp and to movement in their line of sight.
- On `bell_rang` feelers lose the trail for the given duration and swim away.
- A blow begins if the player is within reach, or will be `enemy_windup_s` later on the way of this moment. It counts if she is within reach when it falls. So whoever runs past an attacking enemy is hit, and whoever stops, turns or steps back is not *(proposed)*.
- When the dam has cracked, the guards of the Masons leave for good: on `stage_changed(5)` each runs for his way out, hunts nobody any more and is removed once she cannot see him *(proposed)*.
- Two enemies of one kind that hunt keep a distance, and the one nearer to the player goes first.
- An enemy that notices something searches first. It attacks if it notices the player again after `enemy_notice_s` *(proposed)*.
- A feeler moves only where `enemy.gd` leads it over the mesh for feelers, and also checks the depth itself, because that mesh changes before the water does. A guard remembers his way out of the lower floors from before a rise: the mesh of the surge no longer holds them. When the water has come to rest, he has the map updated before he looks for his way, because it takes over the new mesh only after the tick *(proposed)*.
- The enemies of the level, their routes, refuges and high grounds are in `actors/enemies.tscn`. A guard hunts only in the zones of his field `hunts_in` and in the places that belong to no zone, of which he can reach only the stairs from the platform up to the walkway *(proposed)*.
- Enemies know the player only as a `Target`. Feelers do not look at it to find her; they use the noises, and the `Target` only to see whether a blow reaches her.
- Paths are built through NavigationServer3D. Each water state has its own navigation mesh, baked in advance by `tools/bake_navigation.sh`. After any change of colliders, rungs, links or markers all three must be baked again; a test fails if they are older than the level.
- Navigation layers: 1 for ground, 2 for deep water, 3 for links over rungs, holes, doors and drops, 4 for the water of zones 5 and 6 in which feelers swim. A character asks only for the layers it can use. Water shallower than `swim_from_m` counts as ground.
- Links between floor and water lead both ways where the floor is at most `climb_out_m` above the water, and only into the water from floors up to 1.0 metre. Parts of the mesh that nothing reaches are left out.
- When the water rises, characters switch to the mesh of the new state at the start of the transition; when it falls, at its end. A guard who is below when the water begins to rise goes to the high ground that the level gives him. A feeler goes to its refuge, a pool that stays deep, when the water begins to fall.

## Data formats

### balance.tres

A custom `Resource` class, `data/balance.gd`, declares one typed `@export` field per value. `data/balance.tres` holds the values, and modules load it with `preload` *(proposed)*. The field list is in [Design.md, Balance values](Design.md#balance-values).

### lines.json

```
{
  "id": "teofila_bell_01",
  "speaker": "teofila",
  "kind": "talk",
  "text_uk": "Дзвін старий. Старі речі розмовляють самі.",
  "spoken_uk": "Дзвін стари́й. Старі́ ре́чі розмовля́ють самі́.",
  "audio": "audio/voice/teofila_bell_01.ogg",
  "stage": 2,
  "water": "any",
  "requires": []
}
```

The sample line means "The bell is old. Old things talk by themselves."

| Field | Meaning |
| --- | --- |
| `id` | Unique line id, in the form `<speaker>_<topic>_<nn>` *(proposed)* |
| `speaker` | Lowercase character id: `myroslava`, `teofila`, `hnat`, `yurchyk`, `ostap`, `guard` for the guard of the footbridge, or `resident_1` to `resident_4` for the shared resident voices *(proposed ids)* |
| `kind` | `talk` for a line of a conversation, `rumour` for one that a resident tells near the player, `event` for one that Story or Ending plays *(proposed)* |
| `text_uk` | Ukrainian text, also shown as the subtitle |
| `spoken_uk` | Optional: the same text with stress marks, for the draft voices and for whoever records the line *(proposed)* |
| `audio` | Path of the recording |
| `stage` | The first story stage in which the line can be heard. A note for whoever records it: the game does not look at it, because the water and the facts decide. A test checks that they agree *(proposed)* |
| `water` | `any` or a water state name |
| `requires`, `unless` | Facts the player must know, and facts she must not know because they have made the line untrue, for rumours *(proposed)*. For a conversation the conditions are in `talks.json` |

Recordings are OGG Vorbis, mono, 48 kHz. Until the final recordings exist, `tools/make_voices.sh` computes a draft for every line. It never overwrites a file that it has not made itself, so a real recording simply replaces the draft *(proposed)*.

### talks.json *(proposed)*

How lines form conversations. For each character the first talk in the file that is allowed now is the one to play.

| Field | Meaning |
| --- | --- |
| `id` | Unique id of the talk |
| `with` | The character, as `speaker` in `lines.json` |
| `water` | `any` or a water state name. A talk for the drought or the working level waits until the water stands still, one for the surge is allowed from the start of the rise |
| `requires`, `unless` | Facts the player must know, and facts she must not know yet |
| `lines` | Ids of the lines in order, also those of Myroslava |
| `teaches` | Facts the player knows once the talk has ended. One that was broken off teaches only what came with the lines that were over |
| `teaches_with` | Optional: facts she knows as soon as a certain line is over, also if the talk is broken off afterwards. An object of line ids, each with a list of facts |
| `answers` | Optional: up to three answers of the player, each with `text_uk` for the option, the `line` she says then, and the talk that follows, `then` |
| `leads_to` | Optional: the talk that goes on by itself when this one has ended, if it is allowed then |
| `only_after` | The talk can be reached only through an answer, or because another one leads to it |
| `turns` | Talks with the same conditions take turns |

### crowd.json *(proposed)*

The places of the hall and the day of the 30 residents. `CrowdSchedule` reads it and names every entry that does not fit; the comments in the file explain each field.

- A place has an activity (`do`), the clip shown there, where the feet stand (`on`, `at`), what the person looks at, and the water states in which it can be used.
- A resident has a home and a list of moments of the cycle with a place for each, `at`, and others for the surge and the drought where they differ, `in_surge` and `in_drought`. `voice` and `sells` tie a person to rumours and goods.

### Save file

The game writes JSON to `user://save.json` at every checkpoint and after the choice, and deletes it after the final shot *(proposed)*. The file holds the format version, stage, water state, equipment, whether the harpoon gun is damp, lines heard, facts known, the player's choice, what she has taken in the level, whether the door of the upper walkway is open, and the time played. A corrupted file does not stop the game: it offers to restart the level.

QuestState writes and reads the file. It sends `saving` with an empty `SaveGame`, and every module enters what it keeps; after loading it sends `loaded` with the filled one, right before `checkpoint_restored`. Only the app itself sets the names of the files of the player: tests, tools and `--game` run without saving *(proposed)*.

Example *(proposed)*:

```
{
  "version": 1,
  "stage": 3,
  "water": "drought",
  "equipment": {
    "harpoons": 5, "wrench": true, "lamp_charge_s": 180.0, "gun_damp": false,
    "matches": 4, "rags": 0, "map": null
  },
  "lines_heard": ["teofila_bell_01"],
  "facts_known": ["bell_rings_by_itself"],
  "things_taken": ["Pickups/Tunnel"],
  "door_is_open": false,
  "choice": null,
  "played_s": 512.4
}
```

`map` is null or the name of the water for which her map was drawn. Harpoons that she has shot count as lost. The file is written under a second name first and renamed when it is complete, so a crash cannot leave half a file *(proposed)*.

A file with an unknown `version` is treated as corrupted *(proposed)*.

## VoicePlayer

- Plays a line by its id and shows the subtitle.
- Never lets two story lines sound at once; a new story line waits until the current one ends *(proposed)*.
- If a recording does not exist yet, shows the text only.
- Plays each voice from the speaker's position through `AudioStreamPlayer3D`. The zone in which the speaker stands when a line begins chooses the reverb bus: `EchoHall` in zones 3 and 6, `EchoSmall` elsewhere *(proposed)*. Lines of Myroslava have no direction.
- How far a voice is heard and has subtitles are `voice_heard_m` and `rumour_heard_m` in the balance. A speaker in `Lines.KNOWN_BY` is «Незнайомець» in the subtitle until its fact is known *(proposed)*.
- On `bell_rang` residents' lines pause and resume after the bell.
- Two kinds of lines: `play()` for a conversation, in which each line waits for the one before it, and `play_rumour()` for a resident, which is refused while anybody speaks, while an answer is awaited and while the bell rings. A conversation breaks off a rumour *(proposed)*.
- `ask()` shows up to three short answers, chosen with the keys 1 to 3 *(proposed)*.
- The subtitle shows only as long as the speaker can be heard: 25 metres for a conversation, 14 metres for a rumour *(proposed)*.
- With larger subtitles a line that no longer fits in two rows is shown in parts, each for its share of the time *(proposed)*.

## Settings

- `user://settings.cfg` holds what differs from the project: values in `[values]`, keys in `[keys]` as physical key codes, so that they work with every layout. A wrong value in the file is left out without a message; only lines of a strict form are read at all, because a `ConfigFile` can contain objects *(proposed)*.
- Whoever changes a value calls `Settings.save()` afterwards, which writes the file and sends `changed`. Texts that name a key ask `Settings.key_name()`.
- Settings alone sets the volume of the buses `Master`, `World`, `Own` and `Voice`. Fades use their own players *(proposed)*.

## Menus

- `App` in `menu/app.gd` is the only script that knows the ways between the main menu, the game and the credits. The level is loaded in a thread behind a dark screen *(proposed)*.
- The pause menu is a part of `level/game.tscn` and stops the scene tree. Whoever ends a pause does it in `_process()`, because the engine reports errors if bodies that move with the water go on in a physics tick *(proposed)*.
- `--game` starts the level without a menu, without saving and without the settings of the player.

## Asset pipeline

- Models are built by Python scripts in Blender and exported to glTF. Materials, water and light are set up in Godot.
- The scripts live in the repository, so every model can be rebuilt. Exported files are not edited by hand.
- A model is rebuilt with `blender --background --python tools/blender/<model>.py` *(proposed)*.
- All models are rebuilt with `tools/build_models.sh`. Two builds in a row give identical files.
- Positions that models and scenes share, such as tiers, lamps and viewpoints, are in `level/hall_layout.json`. Both the Blender scripts and Godot read it.
- A Blender script names each material slot, and `MaterialLibrary` gives it the material of the same name from `materials/`. The figures of the crowd have materials of their own in `actors/materials/`. Materials are drawn from world position, or from the position in the model for things that move, and need no texture coordinates. Vertex colour is a tint; its alpha belongs to `MaterialLibrary` and stays 1 in the scripts. The figures are the exception: alpha below 1 makes a surface of theirs glow, such as the glass of the guard's lantern.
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

The crowd, with its rumours, reports its time as the monitor `poltva/crowd_usec`, all enemies together as `poltva/enemies_usec`, the named characters as `poltva/characters_usec`, and `tools/measure.sh` adds them up as "Crowd and enemies". With `--lamp` it measures with the player's lamp on, for a closer look.

## Tests

- Tests use GUT, kept in `addons/gut`, and run without a window through `godot --headless`.
- One test checks that every zone has an exit in every water state. For each state it asks NavigationServer3D for a path from each zone's entry point to at least one exit marker *(proposed method)*.
- The scripted walker, `tests/scripted_walker.gd`, walks the real player along a route with simulated keys. Tests of the whole level use it, with physics running faster than the clock.
- Tests of sneaking use a careful form of that walker, `tests/sneaking_walker.gd`: it stops while one more step would give the player away, and knows only what she can see or hear. They begin at different moments of the patrols, because a way may be free by chance.
- One test counts the omni lights that reach each wall and floor behind the brickwork while the guards carry their lanterns around.
- One test checks `lines.json` against the recordings present.
- Automated playthroughs walk the whole level with real keys, once for each ending and once without an attack.
- Phase 0 captures the scene from five fixed viewpoints. Headless mode does not render, so this runs in a normal window: `tools/capture.sh` moves the camera through the five viewpoints of `level/hall_layout.json` and saves a PNG from each.

## Build

- The build is exported as an `.app` for macOS arm64.
- Local signing is enough for one's own Mac, while distribution needs Apple notarization.

## Sound

- Sounds are generated by a script in `tools/sounds/` and lie in `audio/effects/`. `Sounds.of()` finds one by its name and picks among its variants *(proposed)*.
- Seven buses with Master: `Ears` with a low-pass filter that is on while her eyes are under water; below it `World` for everything around the player and `Voice` for all speech, with the reverbs `EchoHall` and `EchoSmall` below `Voice`; and `Own` for her breath and pain, which is never muffled *(proposed)*.
- What a player hears from the loudspeakers and what an enemy hears are separate things: only `NoiseBus.emit_noise()` reaches enemies.

## Open questions

None at the moment.
