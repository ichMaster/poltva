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
| Platform | macOS 14 or newer on Apple Silicon, arm64, with Metal. Also exported for 64-bit Windows 10 or newer, x86_64, with Vulkan |
| Target | 60 frames per second at 1920 × 1080 on a MacBook M1 |
| Physics | 60 ticks per second |
| Memory | Up to 2 GB in play |
| Level load | Up to 10 seconds on a MacBook M1 |

Strict typing is enforced by setting `debug/gdscript/warnings/untyped_declaration` to Error in `project.godot`.

## Principles

1. **One owner for the water.** WaterSystem alone holds the water level. Every other module learns about it from WaterSystem's signals.
2. **Signals between modules.** Modules talk through signals and never call each other directly.
3. **Numbers and texts in data.** Every gameplay number lives in `data/balance.tres`, every line that somebody says in `data/lines.json`, how lines form conversations in `data/talks.json`, and every text of the screen in `texts/`, each in Ukrainian and in English.
4. **Everything can be rebuilt.** Every model is produced by a Blender Python script kept in the repository.

How principle 2 applies to autoloads: the autoloads WaterSystem, NoiseBus, QuestState, VoicePlayer, MusicPlayer and Settings are shared channels. Any module may call an autoload's request method, such as `NoiseBus.emit_noise()`, `WaterSystem.request_state()` or `VoicePlayer.play()`, and connect to its signals. The same holds for the static functions of helpers that belong to nobody, such as `Sounds`, `MaterialLibrary`, `Lines` and `MousePointer`, which holds the mouse for the game and frees it for the menus. No module holds a reference to another non-autoload module such as Player, EnemyAI or CrowdDirector. Thirteen exceptions: a scene may start the modules that are its own children, as Hall does with Ferry and LowestTier; the debug keys may call the player's `place_at()`; Ambience finds CrowdDirector by its group, reads the moods of the residents and asks whether they whisper, and reads how the water wheel turns; Ambience and Asides find ThinBrickwork and read how much of it is gone; Story finds the named characters by their group, asks whether one of them talks and where they are, and passes them to VoicePlayer as the speakers of its lines; MusicPlayer finds the enemies by their group, listens to them and reads where they are and whether they live; Captions finds the sound players of the enemies, the zones, LevelSounds and the player, and reads what they play; LevelSounds asks whether a thing that has been used belongs to a OneWayDoor or the Ferry; the loading screen asks PauseMenu whether it is open before it lets the level go on; Rescue finds the player, Hnat and LevelNavigation by their groups and reads where they are and how long her way to him is; PlayerRescue finds Rescue by its group and listens to it; and SignReader finds the lamps by their groups and reads how much light falls on a sign.

## Project structure

```
poltva/
  project.godot
  autoload/       Settings, WaterSystem, NoiseBus, QuestState, VoicePlayer, MusicPlayer
  player/         movement, lamp, weapons, damp, matches and rags, the map
  actors/         figures, enemies
  actors/crowd/   the 30 residents: schedule, ways, reactions, rumours, the quarrel
  actors/characters/  the named characters and the guard of the footbridge
  level/          the level and its parts: water surface, LightGrid, HallAtmosphere, ferry, gates
  level/trade/    the two offers: rag and map
  level/footbridge_gate/  materials of the gate, the water marks on the tunnel wall
  level/story/    the events of the five stages
  level/asides/   what Myroslava says to herself
  level/signs/    what the signs of the station mean, for the other language
  level/intro/    the introduction of a new game
  level/ending/   the final shots
  level/zones/    seven zones as separate scenes
  level/blocks/   what zones are built of: blocks, rungs, links, things to use
  level/navigation/  baked navigation meshes, one per water state
  menu/           main menu, pause menu, settings, quick settings, credits and the ways between them
  data/           balance.tres, lines.json, talks.json, crowd.json, the saved game as a class
  texts/          uk.po and en.po: every text of the screen in both languages
  audio/          the script that finds sounds by name
  audio/effects/  generated sounds
  audio/voice/    recorded lines; the English ones are in audio/voice/en/
  audio/music/    the pieces of music; the recordings themselves are not in the repository
  shaders/        water, surfaces, atmosphere, figures, the edge of the player's view
  materials/      one material per surface name, with generated textures
  tests/          automated checks
  models/         glTF exported from Blender
  teaser/         the teaser: its places, people, film and models; not in the app
  tools/          build, test, capture and measurement scripts, the baker of the navigation
  tools/blender/  Blender Python scripts, with a .gdignore file
  tools/sounds/   Python scripts that compute the sounds
  tools/voices/   Python scripts that record the lines with ElevenLabs, check them and compute drafts
  tools/music/    what the music was asked for, and the scripts that finish and measure it; the song of the title screen
  tools/poster/   the description of the poster
  phases/         plan, decisions and validation of each phase
  addons/gut/     test framework
```

## Modules

| Module | Kind, folder | Responsibility | Emits | Listens to |
| --- | --- | --- | --- | --- |
| WaterSystem | autoload, `autoload/` | Single source of truth for the water level and state. After the choice the sluice hall fills further. After the silence it has a height of its own, so whoever can be there asks `get_height_at(place)`; after the truth the whole level fills with it, and `let_flood_rush()` makes it fast. Whoever needs the height at which the water will come to rest asks `get_goal()`, not `level_of(state)` | `water_state_changed`, `water_level_changed`, `sluice_level_changed` | `stage_changed`, `choice_made` |
| NoiseBus | autoload, `autoload/` | Sound events with a radius; masks them while the bell rings | `noise_emitted` | `bell_rang` |
| Settings | autoload, `autoload/` | Language, keys, mouse, volumes, subtitles, display, and their file | `changed` | none |
| QuestState | autoload, `autoload/` | Stages, the choice and its time, checkpoints, known facts, lines heard, the bell's timing (`end_ringing()` lets the rings that are still to come fall silent), saving and loading | `stage_changed`, `choice_made`, `choice_missed`, `level_ended`, `bell_rang`, `fact_learned`, `intro_began`, `intro_ended`, `checkpoint_reached`, `checkpoint_restored`, `saving`, `loaded` | `water_state_changed`, `player_failed` |
| VoicePlayer | autoload, `autoload/` | Plays lines with subtitles, one at a time except for two whispers, and asks for answers | `line_began`, `line_ended`, `answered` | `bell_rang`, `changed` |
| LightGrid | `level/` | Lamp brightness driven by the water, choice of the lamps that cast shadows. Shows lamps that a harpoon has broken, with sparks, splinters and a sound | none | `water_state_changed`, `water_level_changed`, `sluice_level_changed`, `glass_changed` |
| Hall | `level/` | Materials of the hall's models and the wheel that turns | none | `water_level_changed` |
| Ferry | `level/` | The boat: it floats, crosses the canal and carries the player | none | `water_state_changed`, `water_level_changed` |
| LowestTier | `level/` | Raises the lowest tier in a surge and shuts the lids over its stairs and the ladders from the quay. After the truth it breaks away | `lost` | `water_state_changed`, `water_level_changed`, `choice_made`, `checkpoint_restored` |
| Story | `level/story/` | The events of the five stages: when stages 3 and 5 begin (`FloorsVisited` keeps on which floors she has been before the drought), the bell in the tunnel and the one that rings by itself, the hum of the dam, lines of events, what Ostap says when he leaves after the truth | none | `bell_rang`, `choice_made`, `checkpoint_restored`, `line_ended`, `saving`, `loaded` |
| OstapCalls | `level/story/` | After the silence: Ostap calls for help from the flood, what she answers, and that she gives him up. It stands where his hut was and is the place of his voice | none | `checkpoint_restored`, `line_ended`, `saw_her` |
| Intro | `level/intro/` | The introduction of a new game: its own camera, six shots that follow the recordings, skipping. It takes all input until it is over; only the debug keys that lead to another place end it and go on | none | `intro_ended`, `checkpoint_restored`, `changed` |
| Rescue | `level/ending/` | The end of the story in the hall, and the only one who ends the level. After the truth Hnat meets her behind the door of the upper walkway and tells how it has ended; while she is on the walkway it asks WaterSystem to let the flood rush. After the silence he calls her, takes her out of the water and asks | `saw_her`, `spared_her`, `took_her` | `bell_rang`, `checkpoint_restored` |
| PlayerRescue | `player/` | Part of the player: leads her body and her view when Hnat takes her out or meets her, lets water run off her if she was in it, and spares her from everything before that | none | `spared_her`, `took_her`, `checkpoint_restored` |
| Ending | `level/ending/` | The final shots and the way to the credits | none | `level_ended`, `line_began`, `changed` |
| Captions | `level/` | Texts for important sounds while `Settings.captions_on`, from the sound players of the enemies, the zones, `LevelSounds`, LightGrid, the hanging loads and the player | none | `noise_emitted`, `checkpoint_restored`, `intro_began`, `intro_ended`, `level_ended`, `changed` |
| SignReader | `level/signs/` | The English meaning of ten signs of the station. A text appears while she is near, in front, looks at the sign, nothing stands between and enough light of a lamp falls on it. In Ukrainian it does nothing | none | `changed`, `intro_began`, `intro_ended`, `level_ended` |
| MusicPlayer | autoload, `autoload/` | Chooses the music by scene, water, stage, choice and zone; steps back for voices, the bell, hunting enemies and the pause | none | `bell_rang`, `checkpoint_restored`, `intro_ended`, `level_ended`, `line_began`, `line_ended`, `state_changed` |
| GateControl | `level/` | The red wheel in zone 6, which is jammed: it jerks when it is used or struck, and asks for no water | none | `stage_changed`, `checkpoint_restored`, `struck` |
| OldSluice | `level/` | The old sluice in the settling chamber and its wheel on the balcony, the choice of the silence | none | `stage_changed`, `choice_made`, `choice_missed`, `checkpoint_restored`, `sluice_level_changed`, `level_ended` |
| Overflow, GateLeaks | `level/` | Water that leaves the sluice hall above a lip, and water at the edges of the jammed gates | none | Overflow: `sluice_level_changed`, `checkpoint_restored`, `level_ended` |
| SluiceRooms | `level/` | Tells WaterSystem where the sluice hall is | none | none |
| BellPull | `level/` | The handle of the bell cable on the platform, the choice of the truth | none | `bell_rang`, `stage_changed`, `choice_made`, `choice_missed`, `checkpoint_restored` |
| Gangway | `level/` | The way from Ostap's hut to the platform, with a ladder down to the left bank. It breaks when the dam tears further open; the part over the bank stays, and the cable of the bell goes with the hut. The scene of zone 6 joins the signals | `cable_torn` | `tore_open`, `washed_away`, `checkpoint_restored` |
| KeeperHut | `level/` | The wooden hut of Ostap beside the dam, which breaks when the dam tears further open, but after the truth only some seconds later; whatever belongs to it goes with it. The scene of zone 6 joins the signals | `washed_away`, `gone_changed` | `tore_open`, `checkpoint_restored` |
| KeeperHutRemains | `level/` | Seven floating boards of the hut, after it has broken and in the last shot | none | none |
| WalkwayCollapse | `level/` | The vault that comes down over the end of the landing before the upper walkway once the old sluice is open: the solid heap, the broken vault, dust and sound. It waits while somebody is below it. After a failure or in a loaded game it lies there at once | `closed_changed` | `choice_made`, `checkpoint_restored` |
| GoesWithHut | `level/` | Lets a thing of another scene fall with the hut, so far Ostap's stool | none | `washed_away`, `gone_changed` |
| Dam | `level/` | The dam of the Masons: cracks, lets the water through and tears further open after the choice | `tore_open` | `stage_changed`, `choice_made`, `checkpoint_restored`, `sluice_level_changed`, `level_ended` |
| OneWayDoor | `level/` | The door from zone 7 to the hall, boarded over and barred from inside on the side of the hall. It opens from the walkway side only | `opened` | `saving`, `loaded` |
| ThinBrickwork | `level/` | The brickwork at the end of the corridor behind zone 5: it loses a part with every blow of the wrench and stays open | `fell`, `opened` | `struck`, `saving`, `loaded` |
| HiddenParts | `level/` | Does not draw parts of the sluice hall, of its rooms, of the tower with the balcony, of the long tunnel and of the passages to them from rooms from which walls hide them | none | none |
| BackDoor | `level/` | The door between the room of the first keepers and Ostap's porch, bolted on his side, and again after a failure or in a loaded game | `opened` | `checkpoint_restored` |
| WayBack | `level/` | The long tunnel between zones 6 and 3. Gives its places the number 8 and the corridor of zone 5 the number 5, for ZoneEcho, Ambience, ZoneAir and PlayerWeapons; PlayerLamp finds it by its group. It is no zone of its own: story, music and what Myroslava says to herself keep the zone in which she was last | none | none |
| KeeperDoor | `level/` | The door between Ostap's hut and the gangway: bolted, also for her from inside, and open once Ostap has told her that the dam will break | `opened` | `fact_learned`, `stage_changed`, `checkpoint_restored` |
| LevelNavigation | `level/` | Holds the three baked navigation meshes and puts the right one on the map; lets paths through a door once it is open, and none through a space that something has filled during the game | none | `water_state_changed`, `water_level_changed`, `opened`, `closed_changed` |
| Bell | `level/` | The bell in zone 4: its model, its sound and its swing | none | `bell_rang` |
| ZoneEcho | `level/` | Gives the sounds around the player the echo of her zone, and names the bus of a zone for VoicePlayer | none | none |
| Ambience | `level/` | The sounds that never stop: water, drops, wind and rain, the wheel, the crowd and its work, and the hall behind the thin brickwork. Follows the current camera | none | `water_state_changed`, `bell_rang` |
| LevelSounds | `level/` | Sounds of things that move or are used and have no player of their own: winches and lids, ferry, door, gangway, crawl hole, failing lamps. Only listens and looks | none | `used`, `water_state_changed`, `checkpoint_restored` |
| OutletSound | `level/` | The water in the bars of the outlet; steps back while somebody speaks | none | `water_level_changed` |
| Checkpoint | `level/` | A place on the route that tells QuestState when the player gets there while the water stands still. `after_choice` names the choice after which this is the place to come back to, through `QuestState.set_place_after_choice()`; those with a `step` lie on the way through a stage | none | `water_level_changed` |
| FootbridgeGate | `level/` | The gate behind the guard of the footbridge. It asks QuestState whether the guard has been answered | none | `checkpoint_restored` |
| Matches, RagOffer, MapOffer | `level/`, `level/trade/` | Matches to find, and the two goods to buy. MapOffer has two scenes: `map_offer.tscn`, the board of Yurchyk, gives `free_map` for nothing, and `map_crate.tscn`, the crate of Sych, gives `true_map` for `map_price_matches` | MapOffer: `sold`; RagOffer: `spoke` | RagOffer: `line_began`, `line_ended`, `checkpoint_restored`; Matches: `saving`, `loaded` |
| Stove, HarpoonPickup | `level/` | Things that dry the harpoon gun and that hold one to three harpoons | none | Stove: `water_state_changed`, `water_level_changed`; HarpoonPickup: `saving`, `loaded` |
| HangingLoad | `level/` | A load on a rope that a harpoon brings down | none | `was_struck`, `checkpoint_restored` and, through `LevelChange`, `saving`, `loaded`, `checkpoint_reached` |
| Asides | `level/asides/` | What Myroslava says to herself: the list of the moments, when each has come, what it waits for. It teaches one fact itself, `maps_differ`, when she says that her two maps differ | none | `bell_rang`, `fact_learned`, `loaded`, `checkpoint_restored`, `water_state_changed`, `line_ended`, `was_hit`, `used`, `sounded` |
| WaterSurface | `level/` | The plane of the water, its shader and its glints, the current, foam and wakes, and the view under water. Near the outlet in zone 2 the current follows `level/outlet_current.json`, which `tools/blender/zone_2.py` writes | none | `water_level_changed`, `sluice_level_changed` |
| WetWalls | `level/` | Tells the surface shaders where the water stands and what it has left wet | none | `water_level_changed` |
| HallAtmosphere | `level/` | Haze, mist, dust, dripping and the grading of the picture, by the height of the water, and the brightness of the settings | none | `water_level_changed`, `changed` |
| CrowdDirector | `actors/crowd/` | Schedule, ways, reactions, rumours, whispers and the quarrel of 30 residents, and the call that sends her to Hnat | none | `water_state_changed`, `bell_rang`, `choice_made`, `checkpoint_restored`, `line_began`, `line_ended`, `fell` |
| Character | `actors/characters/` | One named character: talks from `talks.json`, what they do meanwhile, their way to a dry place. `MapSeller` is a character with a MapOffer who sells maps or hands them out, and `Sych` a MapSeller who calls her | none | `water_state_changed`, `bell_rang`, `choice_made`, `level_ended`, `checkpoint_restored`, `line_began`, `line_ended`, `answered`, `changed` |
| EnemyAI | `actors/` | States idle, search, attack, retreat; navigation. `Enemy` is the base of `Feeler` and `MasonGuard` | `state_changed` | `water_state_changed`, `water_level_changed`, `noise_emitted`, `bell_rang`, `stage_changed`, `level_ended`, `checkpoint_restored` |
| Player | `player/` | Movement, lamp, weapons, damp, steps, hits and air, matches, rags and the map | `weapon_drawn`, `player_failed` (noise goes through NoiseBus) | `water_state_changed`, `water_level_changed`, `checkpoint_reached`, `checkpoint_restored`, `stage_changed`, `choice_missed`, `intro_began`, `intro_ended`, `level_ended`, `saving`, `loaded`, `changed` |
| App, MainMenu, PauseMenu, SettingsMenu, Credits | `menu/` | The ways between the menus and the game, loading, the pause | SettingsMenu: `closed` | SettingsMenu, PauseMenu, MainMenu, Credits and the loading curtain: `changed`. PauseMenu asks QuestState whether the level has ended and whether there is a saved game, and begins again from the checkpoint with `QuestState.report_failure()` |
| DebugKeys | `level/` | Keys for whoever checks the level: the water, the zones, stage 5, the bell. Only in an app started with `--debug-keys` | none | `level_ended` |
| QuickSettings | `menu/` | Keys that change settings during the game, their display, the list of keys and the line about it. Asks QuestState about the introduction, the end and the time played | none | `changed`, `level_ended`, `names_changed` |
| KeyList | `menu/` | All keys with their present names, for QuickSettings and PauseMenu | `names_changed` | `changed` |

## Signal contract

| Signal | Sender | Listeners |
| --- | --- | --- |
| `water_state_changed(state)` | WaterSystem | LightGrid, Ferry, LowestTier, LevelNavigation, Stove, EnemyAI, CrowdDirector, Character, QuestState, Player, Ambience, LevelSounds, Asides |
| `water_level_changed(height)` | WaterSystem | WaterSurface, WetWalls, LightGrid, Hall, HallAtmosphere, Ferry, LowestTier, LevelNavigation, Stove, Checkpoint, Player, EnemyAI, OutletSound, SideWater |
| `sluice_level_changed(height)` | WaterSystem | OldSluice, ZoneAir, Dam, Overflow, LightGrid, WaterSurface, SideWater, Stove |
| `opened` | a door around a `RouteLink` | LevelNavigation |
| `struck` | a `Block` that has been hit | GateControl and ThinBrickwork, for their own blocks |
| `was_struck(from)` | a `Shootable` that a harpoon has hit | HangingLoad, ZoneLamp, each for its own parts |
| `glass_changed(is_broken, is_new)` | ZoneLamp | LightGrid |
| `fell(place)` | a node of the group `falls`, so far ThinBrickwork | CrowdDirector |
| `noise_emitted(position, radius, source)` | NoiseBus | EnemyAI, Captions |
| `bell_rang(duration)` | QuestState | NoiseBus, Bell, Ambience, BellPull, EnemyAI, CrowdDirector, Character, VoicePlayer, Story, MusicPlayer, Asides, Rescue |
| `stage_changed(stage)` | QuestState | WaterSystem, Dam, GateControl, BellPull, EnemyAI, Player, OldSluice, KeeperDoor |
| `choice_made(choice)` | QuestState | Story, BellPull, LowestTier, CrowdDirector, Character, WaterSystem, Dam, OldSluice, WalkwayCollapse |
| `choice_missed` | QuestState | Player, BellPull, OldSluice |
| `intro_began`, `intro_ended` | QuestState | Player, Captions, SignReader; Intro and MusicPlayer only `intro_ended` |
| `level_ended(choice)` | QuestState | Ending, Dam, OldSluice, Player, EnemyAI, Character, DebugKeys, Captions, SignReader, MusicPlayer, Overflow, QuickSettings |
| `saving(save)`, `loaded(save)` | QuestState | Player, HarpoonPickup, Matches, OneWayDoor, Story, ThinBrickwork, HangingLoad, ZoneLamp; Asides only `loaded` |
| `changed` | Settings | Player, VoicePlayer, HallAtmosphere, SettingsMenu, Captions, SignReader, QuickSettings, KeyList, PauseMenu, MainMenu, Credits, LoadingCurtain, Intro, Ending, Character |
| `names_changed` | KeyList | QuickSettings |
| `fact_learned(fact)` | QuestState | Asides, KeeperDoor; others ask `QuestState.knows()` |
| `checkpoint_reached(stage)` | QuestState | Player, HangingLoad, ZoneLamp |
| `checkpoint_restored(stage, place)` | QuestState | Player, EnemyAI, CrowdDirector, Character, FootbridgeGate, RagOffer, Story, Dam, GateControl, BellPull, Gangway, KeeperHut, KeeperDoor, BackDoor, LowestTier, LevelSounds, Captions, Intro, MusicPlayer, OldSluice, Overflow, HangingLoad, ZoneLamp, Asides, OstapCalls, Rescue, PlayerRescue, WalkwayCollapse |
| `weapon_drawn(is_drawn)` | Player | parts of the player; others read `Target.holds_weapon` |
| `player_failed(cause)` | Player | QuestState |
| `cable_torn` | Gangway | BellPull, joined in the scene of zone 6 |
| `tore_open` | Dam | Gangway and KeeperHut, joined in the scene of zone 6 |
| `washed_away` | KeeperHut | Gangway, for the cable of the bell, joined in the scene of zone 6; Ostap and GoesWithHut, joined in `level/dry_ford.tscn`. It comes after both choices. Whoever is still in the hut goes with it: Ostap after the silence, and after the truth only if she has kept him there |
| `saw_her` | Rescue | Hnat and OstapCalls, joined in `level/dry_ford.tscn` |
| `spared_her` | Rescue | PlayerRescue |
| `took_her(how, to)` | Rescue | PlayerRescue, and Hnat, joined in `level/dry_ford.tscn` |
| `gone_changed(is_gone)` | KeeperHut | the stove of the hut and GoesWithHut, joined in `level/dry_ford.tscn`. Also after a failure and in a loaded game |
| `closed_changed(space, is_closed)` | WalkwayCollapse | LevelNavigation, joined in `level/dry_ford.tscn` |
| `lost` | LowestTier | none so far |
| `line_began(id)`, `line_ended(id)` | VoicePlayer | Character, CrowdDirector, RagOffer, MusicPlayer; Ending `line_began`, Story and Asides `line_ended` |
| `state_changed(state)` | EnemyAI | MusicPlayer |
| `answered(option)` | VoicePlayer | Character |

The autoloads outlive the level. While it is being replaced its nodes have left the tree but are still connected, so a handler of an autoload's signal that uses places, the camera or sounds first asks `is_inside_tree()`.

While the bell rings, NoiseBus drops every sound event for the duration given in `bell_rang`. No other module implements the masking.

Argument types:

- `state`: the enum `WaterSystem.State` with values `DROUGHT`, `WORKING`, `SURGE`.
- `height`: `float`, metres above the working water level.
- `position`: `Vector3` in world space. `radius`: `float`, metres. `source`: `StringName`, such as `&"player_step"`, `&"harpoon_strike"` or `&"load_fall"`.
- `duration`: `float`, seconds.
- `stage`: `int`, from 1 to 5. `place`: `Transform3D`, where the player stands and looks.
- `fact`: `StringName`. `is_drawn`: `bool`. `cause`: `StringName`, `&"hits"`, `&"drowned"`, `&"too_late"` or `&"restart"`.
- `choice`: `StringName`, `QuestState.TRUTH` or `QuestState.SILENCE`. `save`: `SaveGame`.

Timing: `water_state_changed` fires when a transition starts and carries the target state, so listeners have the full 40 seconds to react. `water_level_changed` fires on every physics tick while the height moves. `set_state_immediately()` puts the water at a level without a transition, for loading a save and for tools: it sends `water_state_changed` if the state is another one or the water was still moving, and `water_level_changed` once. `sluice_level_changed` fires in the same way for the sluice hall, and after the choice `set_state_immediately()` puts that hall at its full height. A module that starts later asks `get_state()` and `get_height()`. `get_time_left()` tells how long the transition still takes.

After the truth the transition to the surge goes on to the full height of the flood, 5.25 metres, and takes longer than any other. `let_flood_rush()` lets it rise much faster, but still without a jump, because the water is seen beside the upper walkway. It begins late enough to leave Ostap the time to get out of his hut (`flood_over_deck_from_s`). When it comes to rest, `water_state_changed` is sent once more with `is_moving()` false: whoever was still on the way then is put in place, as in a loaded game. `let_fall_from(height)` is for the final shots.

After `player_failed` QuestState puts the water back to the state of the last checkpoint and sends `checkpoint_restored`. The player goes to the place, and the enemies go back to where they began.

What the choice has changed must also stand there at once, without a movement or a sound, in a loaded game and after a failure: after `loaded` or `checkpoint_restored` each module asks `QuestState.get_choice()`. Nothing has to be changed back, because a new game loads the level again.

### Stages

Stages 2 and 4 begin at a checkpoint on the way, stages 3 and 5 with an event of the story, `QuestState.begin_stage()`. Story decides when: it watches where the player is and what she knows. Every beginning is a checkpoint with a place, the state of the water and a saved game. Stage 4 is long and has two more on the way, steps 1 and 2: `QuestState.reach_checkpoint_on_the_way()` counts them only in their stage and in their order. They send `checkpoint_reached` and save the game, but no stage begins.

`stage_changed(5)` means that the dam cracks. From then on QuestState counts the time for the choice; `choose()` accepts the first one and refuses the other. If the time runs out or the player fails before the choice, she goes back to the place of stage 5 and `stage_changed(5)` is sent again. After the choice the surge is the state to return to, and the place is the one that belongs to the choice.

## Level

- `level/dry_ford.tscn` holds the whole level: the seven zones, the long tunnel `way_back.tscn`, the hall with its models, the water, the lamps, the people and the navigation. `level/game.tscn` adds the player, the debug keys, the captions, the signs, the introduction, the quick settings and the pause menu, in this order: QuickSettings stands after the introduction, so that it gets a key first; `level/probe.tscn` holds the level with a free camera for pictures and measurements. The app starts with `level/start.tscn`, which goes on to the main menu, to a new game that is not saved if it was started with `--game`, or to the probe if it was started with `--probe`, `--capture` or `--measure`.
- All zones are drawn in the coordinates of the hall and stand at the origin: x across the canal, y up from the working water level, z along the canal, with the route toward −z. Numbers of connections are in the [plan of Phase 1](../phases/phase-1/plan.md).
- Every zone has the script `level/zones/zone.gd` and the same children: `Floor`, `Walls`, `Props`, `Lights`, `Connections` and `Markers`. The outline of `Floor` is the size of the zone in Design.md. Markers say where the route enters, also per water state, and where the exits lead.
- The solid ground of the zones except the hall consists of `Block` nodes, boxes and ramps with a size. They have the kind `HIDDEN`, so they are not drawn, and `heard_as` says what they sound like under a step. What is drawn is the node `Model` of the zone, a glTF scene from `tools/blender/zone_<number>.py` with the script `ZoneModel`, which gives the surfaces their materials. The Blender scripts read the blocks from the scene of the zone, so whoever moves a block builds the model again and bakes the navigation, which is made from the blocks. `test_final_look` fails if a block or a grey material is seen. The hall has its models, and its solid ground is built by `level/hall_ground.gd` from `level/hall_layout.json`. Some sizes in that script and the solids of single things in `zone_3_hall.tscn` repeat numbers of the Blender scripts, so a change there needs one here too; `test_hall_body` compares the models with the solids.
- Five things connect or serve modules without a reference between them:
  - `Rungs` are rungs or a ladder that the player climbs.
  - `RouteLink` is a way that a navigation mesh cannot show: a hole, a door, a drop. The baker reads it, and LevelNavigation finds a door again by its path in the tree. `only_player` marks a way that nobody else takes. A door sets `one_way` of its link to false and emits `opened`; a door with another signal would not change the paths.
  - `Interactable` is something to use with E. The player calls its `use()`, or `refuse()` if she cannot pay; the owner of the node listens to its signals `used` and `refused`. `price` is what it costs in matches, `amount` how much of a thing she gets. With `only_tells` it only shows a text, without the key. `gives` names what the player gets, such as `&"harpoon"` or `&"dry_gun"`; the player's own parts take it from the signal `Player.used(thing)`, and tell with `Player.set_need()` whether she needs it now. If not, the thing shows its `prompt_without_need`, without the key. Its prompts are keys of `texts/`, and `PlayerReach` translates them.
  - `Target`, in `actors/`, is somebody who can be noticed and hit. The player, every enemy, the named characters and the residents carry one. The owner keeps its values up to date (speed, crouching, lamp, depth, eyes, whether it stands on ground, whether it stands in the dark of a broken lamp) and listens to `was_hit`; others find it by its group or by physics layer 6, read the values and call only `hit()`.
  - Ground that moves is an `AnimatableBody3D` moved in `_physics_process`, so that it carries the player.
- Node groups are part of the contracts between scripts:
  - `player`, `zones`, `interactables`, `rungs` and `route_links` hold what their names say.
  - `station_lamps` are the lamps of the hall, and after the silence also the lantern that Hnat holds up. `wheel_lamps` are the lights of all lamps on the current of the water wheel, in the hall and in the other zones.
  - `lowest_tier_body` is the body of the lowest tier. LowestTier moves it, and its height is the lift of the tier for everybody who stands or walks there.
  - `surge_lids` are the lids and the quay ladders. LowestTier calls `set_shut()` on them.
  - `not_in_navigation` are bodies that the baker leaves out.
  - `player_target` holds the `Target` of the player, `enemy_targets` those of everybody else, also of the characters and residents, who hear of no blow. `enemies` holds the enemies themselves.
  - `level_sounds` is LevelSounds, whose players Captions watches, and `crowd` is CrowdDirector, whose moods Ambience reads.
  - `falls` are nodes with the signal `fell(place)`, at which residents look up. `hanging_loads` and `light_grid` hold what their names say.
  - `way_back` is the long tunnel and `thin_brickwork` the masonry at its end. `opens_to_station` marks a wall with a hole into the station, before which the gun stays lowered.
  - `characters` are the named characters, and `water_marks` the marks on the tunnel wall that the guard of the footbridge asks for.
  - `shadow_lights` are lights outside LightGrid that cast a shadow, so far the player's lamp. LightGrid gives up one of its places for each that is lit.
- Physics layers: 1 ground, 2 moving ground, 3 player, 4 things to use, 5 rungs, 6 targets, 7 things that a harpoon strikes. Navigation layer 5 is for links that only the player takes.
- Enemies, characters and residents have no body in the physics. The player does not walk through them, because her script stops at an active `Target`. That of a dead enemy is not active, nor that of a resident on a ladder or stair or behind a curtain, nor any resident's while the water rises. She is never pushed, and between an enemy and a wall she can squeeze past.

## Player

- The body is moved by the player's own script and not by `move_and_slide()`, because steps, water, rungs and moving decks need their own rules. Ask `is_on_ground()`, not `is_on_floor()`.
- It moves in physics ticks only, so equal input gives an equal way. The scripted walker of the tests depends on that.
- `place_at()` puts the player somewhere at once: for checkpoints, debug keys and tests.
- Lamp, weapons, steps and condition (hits, air, failure) are scenes of their own below the player. They belong to the module and may use what is public in `player.gd`.

## Water

- The water is a plane with a shader, and WaterSystem sets its height. There is no fluid simulation. The shader lifts the plane by waves of at most 4.5 cm, which are only drawn: every rule of the game uses the height of WaterSystem. In the outlet it is drawn up to 13 cm lower. Foam at edges and wakes come from the depth buffer. The child Below of WaterSurface draws the view under water.
- WaterSystem moves the height between the levels in `balance.tres` over `water_transition_s`, at a steady speed. A new request during a transition turns the water around from its current height and takes the full time again.
- The water shader lights itself: it mirrors the scene through the depth buffer and draws the glints of the lamps in the node group `station_lamps`. Outside the hall it shows the glints of the 8 nearest zone lamps only. Of all other lights it shows one: the spot light from the group `shadow_lights`, which is the lamp of the player, or, while that is out, one from the group `water_lights`: the lamp over the hat of Ostap, or the camera light of the final shots over a flood. Both are without a shadow in the water.
- New states are requested by QuestState through `stage_changed` and by the debug keys. The main menu puts the water at the working level at once, and so does Ending behind the shots after the silence. After the truth Ending uses `let_fall_from()`: the water still falls while she speaks.
- Player compares its camera height with the water height to run the air timer and to make the harpoon gun damp. The gun gets damp as soon as she swims, not only when her head is under water.

## Light

- At most 6 lights cast shadows at once. The remaining lamps are shadowless.
- Render layer 4 is the walls and the vault of the hall, on which no `ZoneLamp` shines.
- LightGrid sets the station lamps from the water state: barely glowing in drought, normal in the working state, bright and then failing in the surge.
- Every station lamp is an `OmniLight3D` in the group `station_lamps`. LightGrid gives shadows to the 6 lit lamps nearest the camera and re-picks them a few times per second. The lamps of the hall cast none while the nearest of them is more than 20 metres away, and a lamp of another zone casts none that is itself further away.
- The lights of the other zones are `ZoneLamp`s in the node `Lights` of each zone. Their source is the wheel, oil or the street, and only the wheel follows the water. `survives` marks those that keep glowing after a surge; those without it in zones 5 and 7 can be shot out. In zone 6 none can: its lanterns burn oil, and the lamp at the landing survives. In the scene `light_energy` is the strength compared with a hall lamp. The Blender scripts read it, so after a change of place, range or strength the zone models are rebuilt. A lamp with `casts_shadow` off never takes a shadow, and `put_out()` puts a lamp out together with what it hangs on.
- `SideWater` is a second plane with the material of WaterSurface, for rooms that lie beside its plane. WaterSystem moves both.
- `ZoneLook` can name dark places of a zone (`dark_areas`). There ZoneAir leaves only `dark_share` of the light without lamps, of the haze and of the light in the water, so one needs a lamp of one's own.
- `ZoneAir`, a part of HallAtmosphere, gives each zone its share of ambient light, haze and mist, and draws halos, drips, dust and the spray at the gates only near the camera.
- In a surge the lamps burn brighter as the water rises. They start to fail `surge_bright_s` after it stands at the surge level and take `surge_failing_s` for it, except for a few that keep glowing weakly. Lamps under water are out.
- The Mobile renderer lights a mesh with at most 8 omni lights. Of the lamps whose range overlaps the bounding box of the mesh it takes those with the least distance from the centre of the box, divided by range and energy. The range counts as a box too, so lights must not be turned. A long mesh can therefore lose a lamp that hangs right beside its end. The Blender scripts divide the meshes of the hall until every part gets all lamps that visibly reach it among the first 7; one place stays free for a lamp that somebody carries, such as a guard's lantern. The player's lamp is a spot light, and the engine counts those apart from the omni lights, also up to 8 per mesh. Positions, ranges and strengths of the lamps are in `level/hall_layout.json`; after a change the models must be rebuilt.
- For the same reason a lamp dims through the colour of its light, and its energy stays constant. Otherwise a flickering lamp would push others on and off. The player's lamp dims through its energy, because it is the only spot light.
- Only people within 4.5 metres of the camera cast shadows, because a moving body makes the engine draw the shadow map of every lamp around it again. The water wheel casts none.
- The brightness of the lamps changes slowly, so not everything about them is done in every frame: LightGrid moves every third lamp in one frame and the others in the next two. Of every three frames, the lit air reads the lamps of the hall in one and those of the other zones in another, and the water reads its lamps in the third. The light of the player's lamp is taken in every frame, because it moves with her eyes.
- Two settings of the project save GPU time, 0.25 ms together on the M1 Pro: the edges of the shadows of lamps are filtered with the lowest of the soft qualities, and a model takes its next simpler version as soon as that is no more than 4 pixels away from its shape (`mesh_lod/lod_change/threshold_pixels`). The player's hands, what she holds and the feelers have no simpler versions.
- Walls do not keep the renderer from drawing what lies behind them. So a zone can name the zones from which it cannot be seen, and the height below which that is true (`hidden_from` and `hidden_below_y` of `Zone`), and ZoneAir hides it while the camera is there. The sluice hall is not drawn from the tunnel, the footbridge, the quays and the lowest tier of the hall, which saves about 0.3 ms of GPU time, and zones 1 to 4 are not drawn from the sluice hall, except from the stairs, their landing and the flooded platform (`seen_from`): from there one looks along the walkway and through its open door. From the long tunnel zones 1 to 4 are drawn only at its mouth, and zone 7 never. From the middle tier the sluice hall shows through the open door of the upper walkway, and it is drawn there and on the top tier. A new opening between zones needs a look at this. Inside the sluice hall and its rooms `level/hidden_parts.tscn` does the same for parts of the models, with a list of rooms from which each part is not seen. It works only when the camera comes into another room, so nothing else may show or hide these nodes. `without_shadow` of `ZoneModel` names the meshes that cast no shadow, because nobody could see it: floors, vaults and girders. `tests/test_hidden_parts.gd` draws lines from every room to every part that is hidden from it, and a wall has to stand in the way of all but a few that go through a chink. `tests/test_hidden_zones.gd` does the same for whole zones.
- Bright things have no glow of their own in the picture. The lit air around a lamp is a halo that ZoneAir and HallAtmosphere draw.
- HallAtmosphere fades its mist out within 3 metres of the ends of the hall.
- The player's lamp belongs to Player and counts toward the 6: while it is on, only the 5 nearest station lamps cast shadows. LightGrid finds it through the node group `shadow_lights`.

## Crowd

- CrowdDirector runs 30 residents on an 8-minute schedule and their reactions to the weapon, the bell and alarms. An alarm goes before the weapon, the weapon before the bell, the bell before water that runs away, and that before the schedule.
- Each figure has three meshes: a close one (residents within 5.5 metres, named characters within 9), a near one up to 20 metres, and beyond that a silhouette with simplified animation. The instance uniform `face` turns the head and moves the mouth and the eyes; `Figure.watch()` and `Figure.speak()` set it. The silhouette, which also casts the shadow, turns its head with it; the shared code is in `shaders/figure_pose.gdshaderinc`.
- One script updates all residents. Their movement is baked from Blender clips into a texture, and a shader poses the bodies, so that equal bodies are drawn together and no work per bone falls on the processor.
- The parts of the module, all in `actors/crowd/`: `CrowdSchedule` answers who does what where at a moment of the cycle; `CrowdWays` is a graph of the hall, built once from `level/hall_layout.json`, the constants of `hall_ground.gd` and every `Block` and `Rungs` of `zone_3_hall.tscn`, so that a moved block changes the ways, and `ResidentWalker` leads one person over it without the physics or the NavigationServer; `Resident` is what one person does now; `Rumours` lets somebody near the player speak; `CrowdRail` holds the places at the rails and quay edges; `Whispers` lets the residents whisper when the water leaves; `Summons` sends her to Hnat; `Quarrel` lets one who tends the fish scold her once.
- In an alarm everybody goes to the two upper tiers. The ladder or stair is chosen by the time the whole way takes, with the queue before it. A blocked person moves away from the nearest one, but not onto the foot of a stair or ladder, and swaps turns with whoever stands in the way before a ladder.
- `Figure.act()` shows a clip on the spot, `Figure.animate_as()` one whose steps follow the speed. The names of the clips are the keys of `FigureModel.clips`; `FigureModel.shared()` bakes them once for everybody. The scripts of the bodies and clips are in `tools/blender/figures/`.
- The named characters in `actors/characters/` use the same figures, but each moves by itself on a way of a few markers. They are in the node group `characters`, and the residents walk round them. A solid thing that belongs to a character, such as the crate of Sych, counts as a bystander at its own position.
- `CharacterTalk.call_out()` says a line to somebody who is too far away for a conversation.
- `PlayerPurse.set_map(state, kind)` is the only place where the player gets a map. She keeps one of each kind, `true_map` and `free_map`. Only `true_map` teaches the fact `tunnels_are_on_the_map`, also in a loaded game. `map_changed(kind)` and `map_taken(kind)` tell PlayerMap.
- The words on both maps are keys of `texts/` with `MAP_` in front. `MapLetters` draws every letter of both alphabets that they need. An English word that would touch something at the place of the Ukrainian one has a place of its own beside it. `PlayerMap` draws the sheet anew when the language changes.
- The sheet is drawn by `MapSheet` with `MapPlaces` and `MapWays`. The tunnels are in `MapTunnels` (places) and `MapTunnelsDrawing` (drawing), and `MapPen` holds the strokes that all of them share. A test holds `MapTunnels` against the walls of the level.

## Enemy AI

- States: idle, search, attack, retreat. Durations come from `balance.tres`.
- Each enemy checks its senses 10 times per second.
- Feelers react to `noise_emitted` and to ripples. Guards react to the player's lamp and to movement in their line of sight, less in the dark of a lamp that she has shot out.
- On `bell_rang` feelers lose the trail for the given duration and swim away.
- A blow begins if the player is within reach, or will be `enemy_windup_s` later on the way of this moment. It counts if she is within reach when it falls. So whoever runs past an attacking enemy is hit, and whoever stops, turns or steps back is not.
- When the dam has cracked, the guards of the Masons leave for good: on `stage_changed(5)` each runs for his way out, hunts nobody any more and is removed once she cannot see him.
- Two enemies of one kind that hunt keep a distance, and the one nearer to the player goes first.
- An enemy that notices something searches first. It attacks if it notices the player again after `enemy_notice_s`.
- A feeler moves only where `enemy.gd` leads it over the mesh for feelers, and also checks the depth itself, because that mesh changes before the water does. A guard remembers his way out of the lower floors from before a rise: the mesh of the surge no longer holds them. When the water has come to rest, he has the map updated before he looks for his way, because it takes over the new mesh only after the tick.
- `GuardBody` works out the posture of a guard who is more than 40 m from the camera in every sixth tick only. He walks, thinks and is heard in every one.
- The enemies of the level, their routes, refuges and high grounds are in `actors/enemies.tscn`. A guard hunts only in the zones of his field `hunts_in` and in the places that belong to no zone, of which he can reach only the stairs from the platform up to the walkway.
- Enemies know the player only as a `Target`. Feelers do not look at it to find her; they use the noises, and the `Target` only to see whether a blow reaches her.
- Feelers ask `WaterSystem.get_height_at(place)`. Ashore they also collide with walkable ground. Saved games do not hold enemies.
- `FeelerInDrain` is a feeler that waits in a drain until she comes. `FeelerBounds` are boxes in the level that keep feelers out, make them spare her or wake those that wait. `FeelerSwarm` draws many small bodies in the water for show, which are no enemies. One of them is only seen, in the final shot after the silence: it is silent and hears nothing. `FeelerTraces` draws the wet trails of those that crawl.
- What is seen of a feeler is in `actors/feeler_body.gd`. It works out the points of the spine and four places of each whisker, and `shaders/feeler.gdshader` bends the model along them; the model has no bones. No whisker reaches farther than `feeler_reach_m`, plus `feeler_leap_m` during a leap, and they come down when the blow falls.
- Paths are built through NavigationServer3D. Each water state has its own navigation mesh, baked in advance by `tools/bake_navigation.sh`. After any change of colliders, rungs, links or markers all three must be baked again; a test fails if they are older than the level.
- Navigation layers: 1 for ground, 2 for deep water, 3 for links over rungs, holes, doors and drops, 4 for the water of zones 5 and 6 in which feelers swim. A character asks only for the layers it can use. Water shallower than `swim_from_m` counts as ground. Ground under more than `wade_from_m` of water is a region of its own in which a way counts as many times as long as running is faster than wading, so everybody goes round a pool if that is quicker.
- What fills a space during the game and closes a way is not in the baked meshes. `LevelNavigation.set_blocked(space, is_blocked)` cuts the space out of them and switches off the links that begin or end in it, and gives all of it back for a new try. The files stay as they are.
- Links between floor and water lead both ways where the floor is at most `climb_out_m` above the water, and only into the water from floors up to 1.0 metre. Parts of the mesh that nothing reaches are left out.
- When the water rises, characters switch to the mesh of the new state at the start of the transition; when it falls, at its end. A guard who is below when the water begins to rise goes to the high ground that the level gives him. A feeler goes to its refuge, a pool that stays deep, when the water begins to fall.

## Data formats

### balance.tres

A custom `Resource` class, `data/balance.gd`, declares one typed `@export` field per value. `data/balance.tres` holds the values, and modules load it with `preload`. The field list is in [Design.md, Balance values](Design.md#balance-values).

### lines.json

```
{
  "id": "teofila_bell_01",
  "speaker": "teofila",
  "kind": "talk",
  "text_uk": "Дзвін старий. Старі речі розмовляють самі.",
  "spoken_uk": "Дзвін стари́й. Старі́ ре́чі розмовля́ють самі́.",
  "text_en": "The bell is old. Old things talk to themselves.",
  "audio": "audio/voice/teofila_bell_01.ogg",
  "audio_en": "audio/voice/en/teofila_bell_01.ogg",
  "stage": 2,
  "water": "any",
  "requires": []
}
```

| Field | Meaning |
| --- | --- |
| `id` | Unique line id, in the form `<speaker>_<topic>_<nn>` |
| `speaker` | Lowercase character id: `myroslava`, `teofila`, `hnat`, `yurchyk`, `ostap`, `sych`, `guard` for the guard of the footbridge, or `resident_1` to `resident_4` for the shared resident voices |
| `kind` | `talk` for a line of a conversation, `rumour` for one that a resident tells near the player, `event` for one that Story, Intro, Ending, Summons or the quarrel plays, `whisper` for one that a resident whispers when the water falls in stage 3, `aside` for what Myroslava says to herself: the id names the moment |
| `text_uk`, `text_en` | The text in both languages, also shown as the subtitle |
| `spoken_uk`, `spoken_en` | Optional: what is sent to the voice when it differs from the subtitle. The same words in both languages: in Ukrainian with stress marks, and a star before the strongest word. Stress marks in English have no effect, because the sounds of the words are in `tools/voices/sounds_en.txt` |
| `audio`, `audio_en` | Paths of the two recordings |
| `stage` | The first story stage in which the line can be heard. A note for whoever records it: the game does not look at it, because the water and the facts decide. A test checks that they agree |
| `water` | `any` or a water state name |
| `requires`, `unless` | Facts the player must know, and facts she must not know because they have made the line untrue, for rumours. For a conversation the conditions are in `talks.json` |

Recordings are OGG Vorbis, mono, 48 kHz. `tools/make_voices.sh` records every line whose text, direction or voice has changed and compares the recording with the text. A file recorded by a person is noted with `--by-hand` and is then never replaced unless its line is named. `--draft` computes a draft without a key; a draft fails the test of criterion 5.2.

The English recordings are made by the same tool with `--english` and have their own lists, `tools/voices/built_en.json` and `recordings_check_en.tsv`. The speakers named in `WITHOUT_ACCENT` of `english.py` have no accent and get English letters. All others get the sounds of the words instead, as a Ukrainian says them. `tools/voices/sounds_en.txt` holds these sounds, so a new English word of theirs needs a row there; `--check` names the words that have none. A recording may be at most 40 % longer than the Ukrainian one, or 1 second for a short line, because the scenes were cut for these lengths, and all whispers together at most 5 %, because half of them are true only for a while. How the accent is made and how it gets weaker or stronger is in [tools/voices/README.md](../tools/voices/README.md#the-english-voices).

### talks.json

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
| `answers` | Optional: up to three answers of the player, each with `text_uk` and `text_en` for the option, the `line` she says then, and the talk that follows, `then` |
| `leads_to` | Optional: the talk that goes on by itself when this one has ended, if it is allowed then |
| `only_after` | The talk can be reached only through an answer, or because another one leads to it |
| `turns` | Talks with the same conditions take turns |

### texts/uk.po and texts/en.po

- Two gettext files with the same keys, such as `MENU_CONTINUE`, in the same order. The engine reads them itself: they are listed in `project.godot` under `internationalization`, with Ukrainian as the language that stands in for a missing text.
- A `Label` or `Button` whose whole text is a key translates it by itself, also when the language changes. Whoever puts a text together with a key name or a number calls `tr()`, in static functions `TranslationServer.translate()`, and does it again on `Settings.changed`. Numbers with a noun use `tr_n()`, in static functions `TranslationServer.translate_plural()`, with the plural forms of each language.
- In code and scenes stands the key, never the text. The help of `--debug-keys` and `--probe` is the exception, because no player sees it. «Українська» in the choice of the language is written in itself on purpose.
- A new text is added to both files. Tests compare the keys and the places for numbers and names, and look for Cyrillic letters on the English screen.
- `python3 tools/voices/side_by_side.py` writes all lines and texts of both languages beside each other, to be read by a person.

### crowd.json

The places of the hall and the day of the 30 residents. `CrowdSchedule` reads it and names every entry that does not fit; the comments in the file explain each field.

- A place has an activity (`do`), the clip shown there, where the feet stand (`on`, `at`), what the person looks at, and the water states in which it can be used.
- A resident has a home and a list of moments of the cycle with a place for each, `at`, and others for the surge and the drought where they differ, `in_surge` and `in_drought`. `voice` and `sells` tie a person to rumours and goods.

### Save file

The game writes JSON to `user://save.json` at every checkpoint, after Hnat's offer, when the game is paused or closed between the offer and the drought, after the whispers about the water and after the choice, and deletes it after the final shot. The file holds the format version, stage, step, water state, equipment, whether the harpoon gun is damp, lines heard, facts known, the player's choice, what she has taken, broken or brought down in the level, whether the door of the upper walkway is open, and the time played. A corrupted file does not stop the game: it offers to restart the level.

QuestState writes and reads the file. It sends `saving` with an empty `SaveGame`, and every module enters what it keeps; after loading it sends `loaded` with the filled one, right before `checkpoint_restored`. Only the app itself sets the names of the files of the player: tests, tools and `--game` run without saving.

Example:

```
{
  "version": 1,
  "stage": 3,
  "step": 0,
  "water": "drought",
  "equipment": {
    "harpoons": 5, "wrench": true, "lamp_charge_s": 180.0, "gun_damp": false,
    "matches": 4, "rags": 0, "map": null, "free_map": null
  },
  "lines_heard": ["teofila_bell_01"],
  "facts_known": ["bell_rings_by_itself"],
  "things_taken": ["Pickups/Tunnel"],
  "door_is_open": false,
  "choice": null,
  "since_offer_s": 0.0,
  "floors_visited": ["quay", "tier_1"],
  "since_floors_s": 0.0,
  "played_s": 512.4
}
```

`map` is null or the name of the water for which her map from Sych was drawn, and `free_map` the same for the one from Yurchyk. The file holds at least as many harpoons as she had at the last checkpoint; what sticks in walls is not in it. `things_taken` also holds the brickwork once the way is open, lamps shot out and loads that have come down. `step` is the last checkpoint on the way through the stage, and 0 is its beginning. `since_offer_s` is the seconds since Hnat's offer. `floors_visited` holds the floors on which she has been before the drought, and `since_floors_s` the seconds since the last of all five. All four may be missing in older files; then the numbers count as 0, and she has been on no floor. `free_map` may be missing too; then she has none from Yurchyk. The file is written under a second name first and renamed when it is complete, so a crash cannot leave half a file.

A file with an unknown `version` is treated as corrupted.

## VoicePlayer

- Plays a line by its id and shows the subtitle, both in the language of the settings. `Lines` gives `text` and `audio` in that language, and `Talks` the answers. VoicePlayer asks which language it is only for the length of the rows.
- Never lets two story lines sound at once; a new story line waits until the current one ends.
- If a recording does not exist yet, shows the text only.
- Plays each voice from the speaker's position through `AudioStreamPlayer3D`. The zone in which the speaker stands when a line begins chooses the reverb bus (`ZoneEcho.bus_at()`). What Myroslava tells in the introduction and at the end goes to `Voice` without an echo. Lines of Myroslava have no direction.
- How far a voice is heard and has subtitles are `voice_heard_m` and `rumour_heard_m` in the balance. A speaker in `Lines.KNOWN_BY` is «Незнайомець», in English "Stranger", in the subtitle until its fact is known.
- On `bell_rang` residents' lines pause and resume after the bell.
- `play()` takes `can_be_skipped`. The player asks `can_skip()` and calls `skip()`: the line then ends in the next physics tick with `line_ended`, as if its time was over, so whoever waits for it goes on without knowing. `was_skipped()` tells the difference to whoever wants to shorten the pause after it. The player also tells with `offer_skip()` whether E is free for it, and the hint is shown only then.
- Three kinds of lines: `play()` for a conversation, in which each line waits for the one before it; `play_rumour()` for a resident and for what Myroslava says to herself, which is refused while anybody speaks, while an answer is awaited and while the bell rings; and `play_whisper()`, which is refused like a rumour but lets two different residents sound at once. A conversation breaks off rumours and whispers.
- `ask()` shows up to three short answers, chosen with the keys 1 to 3.
- The subtitle shows only as long as the speaker can be heard: 25 metres for a conversation and a whisper that is called out, 14 metres for a rumour and the other whispers.
- With larger subtitles a line that no longer fits in two rows is shown in parts, each for its share of the time.
- A row holds up to 51 letters in Ukrainian and 55 in English, which are narrower.
- A line that sounds while the language changes is said to its end as it began. The next one is in the new language. Names, answers and hints change at once.

## Settings

- `user://settings.cfg` holds what differs from the project: values in `[values]`, keys in `[keys]` as physical key codes, so that they work with every layout. A wrong value in the file is left out without a message; only lines of a strict form are read at all, because a `ConfigFile` can contain objects.
- `language` is `uk` or `en`. At the first start the game is Ukrainian if the system is, and English otherwise, and the file is written. Whoever has played version 1.0.0 goes on in Ukrainian: their file names no language, or they have a saved game and no file. The button for the default values keeps the language. `--english` starts in English for one run and leaves the language in the file as it was; tests and `--game` begin in Ukrainian.
- Whoever changes a value calls `Settings.save()` afterwards, which writes the file and sends `changed`. Texts that name a key ask `Settings.key_name()`.
- `Settings.apply()` applies a value and sends `changed` without writing the file. It serves a held key; `save()` follows when the key is let go.
- `PLAY_ACTIONS` are the actions of the game, `QUICK_ACTIONS` those that change settings, and `ACTIONS` is both. If a file does not know a quick action and has given its key away, the action gets the first free key of `SPARE_KEYS`.
- `sound_on` mutes the bus `Master` and is not written to the file.
- Settings alone sets the volume of the buses `Master`, `World`, `Own`, `Voice` and `Music`. Fades use their own players.

## Menus

- `App` in `menu/app.gd` is the only script that knows the ways between the main menu, the game and the credits. The level is loaded in a thread behind a moving picture (`LoadingCurtain`). `LevelPreparation` in `menu/level_preparation.gd` does slow work ahead in portions of 12 ms, and `FirstDraw` in `menu/first_draw.gd` draws every material of the level once before the game is seen. The level stands paused until then. `LoadingScreen` serves the reading thread many times in each picture, because that thread waits for the main thread with every mesh and texture; once per picture would make each start several times as long. The first start of a build on a Mac finishes all shaders, which takes about 7 seconds more. FirstDraw waits for that without a picture of the level, so that the loading screen goes on moving.
- **Loading.** A script of the level must not `preload` a scene or resource that brings a script of its own; it takes it through an `@export` variable that its scene sets. The engine compiles scripts on worker threads behind the loading picture. A preload there hands the scene to another thread, that thread waits for the compiler, and now and then the loading never ended (9 of 146 starts in Phase 5). Only what the autoloads have read before, such as `data/balance.tres`, may be preloaded. `test_project` checks it.
- The pause menu is a part of `level/game.tscn` and stops the scene tree. Whoever ends a pause does it in `_process()`, because the engine reports errors if bodies that move with the water go on in a physics tick.
- `App.is_new_game` tells the loading screen whether a new game begins. Only then, and only in English, `LoadingCurtain` shows the text about the accent, and the game waits at least `reading_s` for whoever reads it.
- `--game` starts the level without a menu, without saving and without the settings of the player.

## Asset pipeline

- Models are built by Python scripts in Blender and exported to glTF. Materials, water and light are set up in Godot.
- The scripts live in the repository, so every model can be rebuilt. Exported files are not edited by hand.
- All models are rebuilt with `tools/build_models.sh`, one alone with `tools/build_models.sh <name>`. Two builds in a row give identical files.
- The rooms of the old waterworks beside the sluice hall are `zone_6_tunnels.glb`, with at most 65,000 triangles. The tower over the settling chamber, with the balcony and the steps from the tank room, is a model of its own, `zone_6_tower.glb` from `tools/blender/zone_6_tower.py`, with at most 7,000. The long tunnel is `way_back.glb`, with at most 90,000 in all and 80,000 in view. The two iron plates in it are cast by `tools/blender/tunnels/valve_plate.py` with the shapes of the inscription on the sluice; their words are `WayBack.PLATE_TEXT`.
- Positions that models and scenes share, such as tiers, lamps and viewpoints, are in `level/hall_layout.json`. Both the Blender scripts and Godot read it.
- A Blender script names each material slot, and `MaterialLibrary` gives it the material of the same name from `materials/`. The figures of the crowd and the guards of the Masons have materials of their own in `actors/materials/`; a guard is one mesh with one material, `mason_guard.tres`. Materials are drawn from world position, or from the position in the model for things that move, and need no texture coordinates. Vertex colour is a tint; its alpha belongs to `MaterialLibrary` and stays 1 in the scripts. The figures are the exception: alpha below 1 makes a surface of theirs glow, such as the glass of the guard's lantern.
- Textures are generated by `tools/make_textures.sh` from `tools/textures/make_textures.gd` and `shaders/water_textures.gd`. Every block of masonry takes a random block of the relief texture. The stain textures and `left_wet` are global shader parameters. Alpha below 0.6 marks a single brick and carries its tone. The skin of the feelers is written by `tools/blender/feeler.py` together with their model. The pictures of the hands in `player/weapons/textures/` come from `player_hands.py` and `player_map_hands.py` in the same way.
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

The crowd, with its rumours, reports the time that it has used so far as the monitor `poltva/crowd_usec`, all enemies together as `poltva/enemies_usec`, the named characters as `poltva/characters_usec`. All three work in the frames and in the physics ticks, so `tools/measure.sh` reads the monitors at the end of both and adds up the differences as "Crowd and enemies"; everything else that the scripts take is "Other logic". With `--lamp` it measures with the player's lamp on, for a closer look. With `--zones` it judges every zone in the states of the water in which a player is there, and with `--walk` the camera runs through all zones and the report names the longest frames and their places. The viewpoints, the zones with the lamp and the way are in `level/zone_viewpoints.json`.

## Tests

- Tests use GUT, kept in `addons/gut`, and run without a window through `godot --headless`.
- One test checks that every zone has an exit in every water state. For each state it asks NavigationServer3D for a path from each zone's entry point to at least one exit marker.
- The scripted walker, `tests/scripted_walker.gd`, walks the real player along a route with simulated keys. Tests of the whole level use it, with physics running faster than the clock.
- Tests of sneaking use a careful form of that walker, `tests/sneaking_walker.gd`: it stops while one more step would give the player away, and knows only what she can see or hear. They begin at different moments of the patrols, because a way may be free by chance.
- One test counts the omni lights that reach each wall and floor behind the brickwork while the guards carry their lanterns around.
- Three tests watch over the two languages. `test_texts.gd` compares the files of `texts/` with each other and with what scripts and scenes use. `test_english.gd` opens every screen in English, looks for Ukrainian letters and measures whether a text is cut off or covered; a new text needs a screen in `tests/game_screens.gd`. `test_first_release.gd` compares the Ukrainian version with release 1.0.0, whose texts and checksums are in `tests/data/`. `tools/capture_texts.sh` takes pictures of all these screens for a person to look at.
- One test checks `lines.json` against the recordings present, in both languages. Tests begin in Ukrainian, and one that changes the language puts it back.
- Automated playthroughs walk the whole level with real keys, once for each ending and once without an attack. Others begin with games saved at several places, also after the silence at the beginning of the long tunnel, or go unusual ways.
- Phase 0 captures the scene from five fixed viewpoints. Headless mode does not render, so this runs in a normal window: `tools/capture.sh` moves the camera through the five viewpoints of `level/hall_layout.json` and saves a PNG from each.

## Build

- The build is exported as an `.app` for macOS arm64. The official template holds both architectures; `tools/build.sh` keeps only arm64 and checks the signature at the end.
- Local signing is enough for one's own Mac, while distribution without a warning needs Apple notarization. `README.md` tells how to open the app on another Mac.
- `tools/make_installers.sh` makes what others install the game with, in `build/installers/`: a disk image with the app for macOS, and for Windows an installer built with NSIS from `tools/installer/poltva.nsi`. It exports the preset `Windows` of `export_presets.cfg`, which takes the same files as the one for macOS and holds the shaders compiled for Vulkan. The installer needs no administrator, puts the game into the folder of the user and leaves the saved games when it removes it. Neither file is signed by a known author. Both stay out of git, because they hold the music, and are offered on GitHub as files of a release. `tools/installer/release.md` is the text of the release and the README beside them.
- The owner has tried the installer for Windows on Dec 28, 2026, and it works. The frame times there are unknown: the budgets above are measured only on the Mac.
- `tools/make_icon.sh` cuts the icon out of the poster, `tools/make_menu_picture.sh` takes the picture of the hall behind the menu, the loading screen and the credits. The second one is run again whenever the look of the hall changes.
- `tools/make_teaser.sh` renders the teaser, a film of about one minute, from `teaser/`. This folder has its own places, people and models, uses the materials of the game and is not exported into the app. The game uses nothing from it. See [teaser/README.md](../teaser/README.md).

## Sound

- Sounds are generated by a script in `tools/sounds/` and lie in `audio/effects/`. `Sounds.of()` finds one by its name and picks among its variants. No file has an echo of its own, except distant noises of the station, because the bus `World` gives everything the echo of the zone. The bell sounds at 590 Hz, and the music is written round that D.
- Buses: `Ears` with a low-pass filter that is on while her eyes are under water; below it `World` for everything around the player, with one reverb, and `Voice` for all speech, with a reverb bus for each zone below it (`EchoTunnel`, `EchoSmall`, `EchoHall`, `EchoBellRoom`, `EchoPassage`, `EchoSluice`, `EchoWalkway`, and `EchoWayBack` for the long tunnel), chosen by where the speaker stands, also if the voice is heard from nearer; `Own` for her breath and pain, and `Music`, both without echo and never muffled. `ZoneEcho` gives the reverb of `World` the values of the zone in which the camera is, over 1.5 s. `tools/measure_echo.sh` measures all echoes.
- What a player hears from the loudspeakers and what an enemy hears are separate things: only `NoiseBus.emit_noise()` reaches enemies.

## Open questions

None at the moment.
