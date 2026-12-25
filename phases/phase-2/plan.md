# Phase 2 plan: danger

Read this together with the Phase 2 section of [Roadmap.md](../../specification/Roadmap.md), [Design.md](../../specification/Design.md#mechanics), [UX.md](../../specification/UX.md#information-without-a-hud-proposed) and [Architecture.md](../../specification/Architecture.md). The coordinates of the level are in the [plan of Phase 1](../phase-1/plan.md#coordinates-of-the-level).

## Contracts

### Who talks to whom

No module holds a reference to another one. There are four ways to reach others:

| Way | What it is for |
| --- | --- |
| Autoloads WaterSystem, NoiseBus, QuestState | Anybody may call their methods and listen to their signals |
| `Target` (`actors/target.gd`) | Somebody who can be noticed and hit. The player and every enemy carry one. The owner keeps its values up to date and listens to `was_hit`; others read the values and call only `hit()`. Physics layer 6 |
| `Interactable` (`level/blocks/interactable.gd`) | A thing to use with E. Its owner listens to `used`. What the player gets is in `gives`, and the player emits `Player.used(thing)` after each use. `&"harpoon"`: one harpoon. `&"dry_gun"`: the gun is dry again |
| Node groups | `player_target`, `enemy_targets`, `enemies`, `shadow_lights` (lights outside LightGrid that cast a shadow while they are visible in the tree; LightGrid gives up one of its places for each) |

### Signals

| Signal | Sender | Listeners |
| --- | --- | --- |
| `noise_emitted(position, radius, source)` | NoiseBus | Feeler |
| `bell_rang(duration)` | QuestState | NoiseBus, Feeler, Bell |
| `checkpoint_reached(stage)` | QuestState | PlayerCondition: all hits are restored |
| `checkpoint_restored(stage, place)` | QuestState | Player goes to the place, PlayerCondition begins anew, enemies go back to where they began |
| `weapon_drawn(is_drawn)` | Player | nobody before Phase 3 |
| `player_failed(cause)` | Player | QuestState.report_failure() |

A failure goes like this. PlayerCondition counts the third hit, or `air_s` under water. It holds the player (`set_held(true)`, `Target.is_active = false`), darkens the picture, and then emits `player_failed` on the player. QuestState puts the water back to the state it had at the checkpoint and emits `checkpoint_restored`. The player stands at the checkpoint, PlayerCondition restores hits and air, lets go of her and lights the picture again.

### Noises

`NoiseBus.emit_noise(position, radius, source)` with these sources and radii from `balance.tres`:

| Source | Radius | Who sends it |
| --- | --- | --- |
| `&"player_step"` | `step_noise_radius_m`, crouched `crouch_noise_radius_m` | PlayerSteps, once per `step_length_m` of the way |
| `&"player_run"` | `run_noise_radius_m` | PlayerSteps, once per `run_step_length_m` |
| `&"player_water"` | `wade_noise_radius_m` | PlayerSteps while she moves in water deeper than `wade_from_m`, wading or swimming, once per `step_length_m` |
| `&"player_crank"` | `crank_noise_radius_m` | PlayerLamp, twice a second while she cranks |
| `&"player_shot"` | `shot_noise_radius_m` | PlayerWeapons |

Position: the feet of the player. Whoever keeps still makes no noise.

### Enemies

`actors/enemy.gd` is the base of both kinds: states, times, the way over the navigation mesh, the blow, hits. A kind overrides the functions below "What a kind decides". `Feeler` (`actors/feeler.*`) and `MasonGuard` (`actors/mason_guard.*`) extend it. Every enemy scene has a child `Target`.

| | Feeler | Guard |
| --- | --- | --- |
| Notices | A noise, if it is within its radius | The player in its line of sight, by the distances `guard_sees_*` and the angle `guard_view_deg`; a wall hides her |
| Moves on | `LevelNavigation.DEEP` | `WALK`; out of rising water also `CLIMB` |
| Strikes | Whoever is within `feeler_reach_m` in plan, no more than `feeler_reach_up_m` above the water, with no wall between | Whoever is within `guard_reach_m` and on the same floor, with no wall between |
| Hit | The second one kills it | The first one sends it into the retreat, for good |
| Bell | Retreats to its refuge while the bell rings | Nothing |
| Water | Goes back to its refuge as soon as the water begins to fall. Never on dry ground | Leaves the floors that will be under water as soon as it begins to rise |

### The parts of the player

`player/player.tscn` holds four scenes of the same module: `Camera/Lamp`, `Camera/Weapons`, `Steps`, `Condition`. Each belongs to one package. They use what is public in `player.gd`: `get_motion()`, `is_crouching()`, `is_on_ground()`, `get_ground()`, `get_depth()`, `get_eyes()`, `is_under_water()`, `velocity`, `takes_keys()`, `takes_clicks()`, `set_held()`, `get_target_body()`, `used`, `weapon_drawn`, `player_failed`. Input actions: `lamp` F, `crank` R, `shoot` left button, `strike` right button, `holster` Q.

### Sounds

- Files: `audio/effects/<name>.wav`, or `<name>_1.wav`, `<name>_2.wav` … for variants. `Sounds.of(&"name")` returns the stream, or null while the file does not exist, so everybody can work before the sounds are there. All sounds are generated by a script in `tools/sounds/`.
- Buses: `World` for everything around her; its effect 0 is a low-pass filter that PlayerCondition switches on under water. `Own` for her own body: breath, pain.
- Names: `step_stone`, `step_wood`, `step_metal`, `step_soft`, `step_water`, `swim`, `land`; `lamp_click`, `crank` (loop); `gun_draw`, `gun_holster`, `gun_shot`, `gun_reload`, `gun_empty`, `gun_misfire`, `gun_drip`, `harpoon_wall`, `harpoon_body`, `wrench_swing`, `wrench_wall`, `wrench_body`; `pickup`; `hurt`, `breath_strained` (loop), `breath_gasp`; `bell`; `feeler_idle` (loop), `feeler_alert`, `feeler_strike`, `feeler_hurt`, `feeler_die`; `guard_alert`, `guard_strike`, `guard_hurt`; `stove` (loop).

### Zones

`Zone.number_at(tree, place)` tells the zone. `Zone.STATION` are the zones in which no weapon fires.

## Packages

| Package | Owns | Criteria and items | Status |
| --- | --- | --- | --- |
| contracts | `project.godot`, `data/`, `player/player.gd`, `player/player.tscn`, `actors/target.gd`, `level/dry_ford.tscn`, `level/zones/zone.gd`, `level/blocks/interactable.gd`, `tests/test_balance.gd`, `tests/level_walk_test.gd` | – | Done |
| bell | `autoload/noise_bus.gd`, `autoload/quest_state.gd`, `level/bell.*`, `level/checkpoint*`, `level/debug_keys.*` and their tests | 2.3, checkpoints | Merged |
| sounds | `tools/sounds/`, `tools/make_sounds.sh`, `audio/`, `default_bus_layout.tres`, `tests/test_sounds.gd` | all sounds | Merged |
| lamp | `player/player_lamp.*`, `level/light_grid.*`, `tests/test_player_lamp.gd`, `tests/test_light_grid.gd` | 2.1 | Merged |
| steps | `player/player_steps.*`, `level/blocks/block.gd`, `level/hall_ground.gd`, `tests/test_player_steps.gd` | 2.2, the sending half; footsteps by surface | Merged |
| weapons | `player/player_weapons.*`, `player/harpoon.*`, `player/weapons/`, `tests/test_player_weapons.gd` | 2.6 the gun, 2.7 the misfire, 2.9 | Merged |
| supplies | `level/pickups.tscn`, `level/harpoon_pickup.*`, `level/stove.*`, `level/stoves.tscn` and their tests | 2.6 the pickups, 2.7 the stoves | Merged |
| condition | `player/player_condition.*`, `shaders/player_view.gdshader`, `tests/test_player_condition.gd` | 2.8, darkened edge, muffled sound | Merged |
| feeler | `actors/enemy.gd`, `actors/feeler.*`, `tests/test_enemy.gd`, `tests/test_feeler.gd` | 2.2 the hearing half, 2.4, 2.5 for feelers | Merged |
| guard | `actors/mason_guard.*`, `actors/guard_*`, `tests/test_mason_guard.gd` | 2.4, 2.5 for guards | Merged |
| deep-water | `tools/navigation/`, `level/level_navigation.gd`, `level/navigation/`, `tests/test_navigation.gd` | mesh for feelers | Merged |
| water-lamp | `shaders/water.gdshader`, `level/water_surface.*`, `tests/test_water_surface.gd` | the light of the lamp on the water | Merged |
| placement | `actors/enemies.tscn`, `tests/test_level_enemies.gd`, `tests/test_level_sneaking*.gd`, `tests/sneaking_*.gd` | 2.2, 2.5, 2.10 in the real level | Merged |
