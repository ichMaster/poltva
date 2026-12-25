# Phase 4 plan: story

Read this together with the Phase 4 section of [Roadmap.md](../../specification/Roadmap.md), [Design.md](../../specification/Design.md#story-and-walkthrough), [UX.md](../../specification/UX.md) and [Architecture.md](../../specification/Architecture.md). The coordinates of the level are in the [plan of Phase 1](../phase-1/plan.md#coordinates-of-the-level).

## The story, step by step

| Stage | Begins | Water | What happens | Ends |
| --- | --- | --- | --- | --- |
| 1. Entrance | With the level | Working | The bell rings `arrival_bell_first_s` after the start and then every `arrival_bell_every_s`, as long as she is in zone 1 or 2. The guard asks for the mark | Checkpoint behind the gate of the footbridge |
| 2. Station | At that checkpoint | Working | When she has been in the bell room for `bell_alone_after_s`, the bell rings by itself, once. Teofila asks her not to look for the cause (`bell_rings_by_itself`), Hnat offers payment (`hnat_pays_for_the_answer`) | `drought_after_s` after she has seen and heard all three, at the latest `drought_latest_s` after the beginning of the stage; never in the middle of a conversation |
| 3. Drought | By Story, `QuestState.begin_stage(3)` | Falls to the drought | Lamps dim, the bed is open, behind the fish cages is the brickwork. Ostap rings in his rhythm | Checkpoint behind the brickwork |
| 4. Sluice | At that checkpoint | Drought | Ostap says who he is, that he rings, why the dam will break, who walled up the passage, and what each choice costs (`dam_will_break`) | `dam_cracks_after_s` after that |
| 5. Great surge | By Story, `QuestState.begin_stage(5)` | Rises to the surge | The dam cracks. She has `choice_time_s` to ring the bell or to close the gates. Then she goes back to the hall by the upper walkway and sees what has changed | `ending_after_talk_s` after somebody in the hall has told her how it ended (`told_how_it_ended`), at the latest `ending_latest_s` after she has come into the hall: `QuestState.end_level()` |

In stages 3 and 4 the drought comes back by itself: as soon as she is in one of the zones 1 to 4 while the water is in another state, Story asks for the drought again.

After `end_level()` the scene Ending goes dark, puts the water to the working level, shows the hall and then the wall with the marks, and opens the credits, which lead to the main menu.

## Contracts

### QuestState

| Method, signal | Meaning |
| --- | --- |
| `get_stage()`, `stage_changed(stage)` | The stage of the story. The signal is sent again when stage 5 begins anew after a failure before the choice |
| `reach_checkpoint(stage, place)`, `begin_stage(stage)`, `set_place(stage, place)` | A stage begins at a checkpoint on the way, or by an event; the checkpoints of the level tell the places |
| `choose(choice) -> bool`, `can_choose()`, `get_choice()`, `choice_made(choice)` | `QuestState.TRUTH` or `QuestState.SILENCE`. The first one counts, the other is refused afterwards |
| `get_choice_left_s()`, `choice_missed` | The time from the crack on. When it is over the player fails with `&"too_late"` |
| `end_level()`, `is_ended()`, `level_ended(choice)` | The final shot begins |
| `saving(save)`, `loaded(save)` | Each module writes its part of a `SaveGame` and takes it out again |
| `save_file`, `has_save()`, `prepare_new_game()`, `prepare_saved_game()`, `delete_save()` | The file. `save_file` is empty in tests and tools: then nothing is written. Tests that need a file set one of their own with the number of the process in its name, and delete it |
| `hear(line)`, `has_heard(line)` | Lines heard. VoicePlayer calls `hear()` |
| `get_played_s()` | Seconds in the level |

WaterSystem listens to `stage_changed` and asks for the drought in stage 3 and for the surge in stage 5.

What the choice changes must also be right at once, without a movement, after `checkpoint_restored` and in a loaded game: ask `QuestState.get_choice()` there. Nothing has to be changed back: a new game loads the level again.

### Facts

| Fact | Learned from |
| --- | --- |
| `bell_was_seen_ringing` | Story, when the bell has rung by itself before her eyes |
| `bell_rings_by_itself`, `hnat_pays_for_the_answer` | Talks with Teofila and Hnat, as in Phase 3 |
| `dam_will_break` | The last talk of Ostap in stage 4, `ostap_dam` |
| `bell_was_rung`, `gates_were_closed` | `QuestState.choose()` |
| `tier_is_lost` | LowestTier, when the tier has broken away after the truth |
| `told_how_it_ended` | A talk in the hall after the choice |

### Lines that belong to events

`kind` is `event` for a line that no talk holds. Story and Ending play them with `VoicePlayer.play(id, speaker)`. Each may be missing in the data for a while: then it is left out without an error (`Lines.find(id) == null`).

| Id | When | Played by |
| --- | --- | --- |
| `myroslava_arrival_01` | After the first ring in the tunnel | Story |
| `myroslava_alone_01`, `teofila_alone_01` | After the bell has rung by itself; Teofila's only if Teofila is in the room | Story |
| `myroslava_drought_01` | The water begins to fall in stage 3 | Story |
| `myroslava_bricks_01` | She stands before the brickwork for the first time | Story |
| `ostap_wait_01` | In stage 4 she goes away from Ostap before the end of the story | Story |
| `ostap_crack_01`, `myroslava_crack_01` | The dam cracks | Story |
| `ostap_hurry_01`, `ostap_hurry_02` | `hurry_first_s` and `hurry_second_s` after the crack, without a choice | Story |
| `ostap_truth_01`, `myroslava_truth_01` | After she has rung the bell | Story |
| `ostap_silence_01`, `myroslava_silence_01` | After she has closed the gates | Story |
| `myroslava_end_truth_01`, `myroslava_end_truth_02` | During the final shot | Ending |
| `myroslava_end_silence_01`, `myroslava_end_silence_02` | During the final shot | Ending |

`talks.json` gets one new field, `leads_to`: the talk that goes on by itself when this one has ended, without E. `Talks.Talk.leads_to` holds it, CharacterTalk follows it if that talk is allowed then. A rumour can have `unless`, like a talk: `Lines.Line.unless`.

### The sluice hall

- The gangway: top at y 3.0, 0.9 m wide, its middle at z −94.85, from the platform (x 3.0) over the channel and the far bank to the loft (x −7.3). It is a way for the player and for Ostap, but not for enemies: its bodies are in the group `not_in_navigation`. The rail of the platform has a gap there, and the wall behind the gates lets it through. If the gates are closed (`SILENCE`), its part over the channel, x −3.0 to 3.0, breaks away, and the bell cable that runs along it tears.
- Whoever comes from the hideout is on the platform within seconds: up the ladder to the loft, over the gangway.
- The bell cable: the handle on the platform at (4.2, 4.4, −84) rings the bell in stage 5: `QuestState.choose(QuestState.TRUTH)`. Before the crack it only tells what it is.
- The three hand wheels: until stage 5 as before. From the crack on each of them closes all gates: `QuestState.choose(QuestState.SILENCE)`. After the other choice they are jammed and only tell so.
- The way of Ostap after `TRUTH`: from the loft over the gangway, along the platform at x 5.2 to (4.1, 3.0, −77.6), up the ramp to (4.1, 5.6, −71.0), (2.7, 5.6, −67.5), along the walkway to the door at z −23, which he opens with `Interactable.use()` if it is shut, into the hall to the middle tier.

### Settings and menus

`Settings` is a new autoload with the values of the settings menu; whoever needs one reads it and listens to `Settings.changed`. Keys in texts come from `Settings.key_name(action)`. `App` (`menu/app.gd`) knows the ways between menu, game and credits. The pause menu is a part of `level/game.tscn` and stops the scene tree; the action `pause` is Esc.

The mouse: the player captures it when the level begins. The pause menu frees it while it is open and captures it again; the main menu, the settings and the credits need it free. The player does not listen to Esc any more.

The buses of the sounds: the new bus `Ears` holds the filter for ears under water. `World` (all sounds around her) and `Voice` lie below it, `Own` beside it. The volume of effects sets `World` and `Own`, the volume of voices `Voice`.

### Sounds of this phase

`dam_crack`, `dam_flood` (loop), `gates_jam`, `gates_shut`, `gangway_break`, `tier_break`, `cable_pull`, `menu_move`, `menu_choose`, `chalk_line`. The package Sounds makes them; the others play them by name with `Sounds.play` or `Sounds.play_at`, which do nothing while a file is missing.

### Rules for all packages

- A new number of the game goes to `data/balance.tres`, `data/balance.gd` and the table in Design.md. The numbers of the story are there already. Report others; the coordinator writes them.
- Nothing may trap the player: what the choice breaks or shuts never takes away her last way out.
- `level/navigation/` is baked again only by the package Sluice; others report if they move something solid.

## Packages

| Package | Builds | Owns | Criteria | Branch | Status |
| --- | --- | --- | --- | --- | --- |
| Quest | Stages, choice, failure, the saved game; pickups and the door in it | `autoload/quest_state.gd`, `autoload/water_system.gd`, `data/save_game.gd`, `level/harpoon_pickup.*`, `level/matches.*`, `level/one_way_door.*`, `tests/test_quest_state.gd`, `tests/test_save_game.gd`, `tests/test_water_system.gd`, `tests/test_pickups.gd` | 4.6, part of 4.5 | `phase-4/quest` | Merged |
| Story | Events of the stages, checkpoints, debug keys | `level/story/`, `level/checkpoint.gd`, `level/checkpoints.tscn`, `level/debug_keys.*`, `tests/test_story.gd`, `tests/test_checkpoints.gd`, `tests/test_debug_keys.gd` | part of 4.1 | `phase-4/story` | Merged |
| Sluice | Gangway, cable, gates and dam in the sluice hall | `level/zones/zone_6_sluice.tscn`, `level/gate_control.*`, `level/gangway.*`, `level/bell_pull.*`, `level/dam.*`, `level/pickups.tscn`, `level/navigation/`, `tests/test_zone_6.gd`, `tests/test_choice.gd`, tests of ways through zone 6 | part of 4.2 | `phase-4/sluice` | Merged |
| Tier | The lowest tier breaks away | `level/lowest_tier.*`, `tests/test_lowest_tier.gd`, `tests/test_tier_breaks.gd` | part of 4.3 | `phase-4/tier` | Merged |
| Crowd | Life without the lowest tier, rumours after the choice | `actors/crowd/`, `data/crowd.json`, `tests/test_crowd_*.gd`, `tests/test_rumours.gd`, `tests/test_resident_walker.gd` | part of 4.3 | `phase-4/crowd` | Merged |
| Characters | Where the named characters are after the choice, Ostap's way out, talks that lead on | `actors/characters/`, `tests/test_characters.gd`, `tests/test_characters_in_level.gd` | part of 4.3 | `phase-4/characters` | Merged |
| Guards | What enemies do from the crack on | `actors/mason_guard.*`, `actors/guard_way.gd`, `actors/enemy.gd`, `actors/enemies.tscn`, `tests/test_mason_guard.gd`, `tests/test_level_enemies.gd` | part of 4.4 | `phase-4/guards` | Merged |
| Lines | All new lines and talks with their draft voices | `data/lines.json`, `data/talks.json`, `data/lines.gd`, `data/talks.gd`, `audio/voice/`, `tools/voices/`, `tests/test_lines.gd` | lines of 4.8 | `phase-4/lines` | Merged |
| Sounds | The crack, the gates, the gangway, the tier, the cable, the menu | `tools/sounds/`, `audio/effects/`, `tests/test_sounds.gd` | – | `phase-4/sounds` | Merged |
| Settings | Settings, their file and their menu; size of the subtitles, brightness, volume | `autoload/settings.gd`, `menu/settings_menu.*`, `menu/theme*`, `autoload/voice_player.*`, `level/hall_atmosphere.*`, `tests/test_settings.gd`, `tests/test_settings_menu.gd`, `tests/test_voice_player.gd`, `tests/test_hall_atmosphere.gd` | 4.7 | `phase-4/settings` | Merged |
| Menus | Main menu, loading, pause, credits, the start of the app | the rest of `menu/`, `level/start.*`, `tests/test_menus.gd`, `tests/test_start.gd`, `tests/test_game_keys.gd` | menus of 4.5, 4.6 | `phase-4/menus` | Merged |
| Player | Settings of keys and mouse, head bob, equipment in the saved game, no hands during the final shot | `player/`, `tests/test_player_*.gd`, `tests/player_test.gd`, `tests/test_trade.gd` | part of 4.5 and 4.7 | `phase-4/player` | Merged |
| Ending | Final shots, the new water line, the way to the credits | `level/ending/`, `tests/test_ending.gd` | part of 4.3 | `phase-4/ending` | Merged |
| Playthrough | The whole level played by the walker: once per ending, once without an attack, and the times of the stages | `tests/test_playthrough_*.gd`, `tests/story_walker.gd` | 4.1, 4.2, 4.4, 4.5 | `phase-4/playthrough` | Merged |
| Integration | Merging, contracts, documents, pacing, pictures, measuring | the rest | C-1 … C-6 | – | Done |
