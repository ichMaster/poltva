# Phase 3 plan: station life

Read this together with the Phase 3 section of [Roadmap.md](../../specification/Roadmap.md), [Design.md](../../specification/Design.md#characters), [UX.md](../../specification/UX.md#interaction-and-conversation-proposed) and [Architecture.md](../../specification/Architecture.md). The coordinates of the level are in the [plan of Phase 1](../phase-1/plan.md#coordinates-of-the-level), the places of the hall in `level/hall_layout.json`.

## Contracts

### What is said

- `data/lines.json` holds every line, `data/talks.json` how lines form conversations. `Lines` (`data/lines.gd`) and `Talks` (`data/talks.gd`) are the only ones who read the files. The fields are described in [Architecture.md, lines.json](../../specification/Architecture.md#linesjson).
- A line has `kind` `talk` or `rumour`, and may have `spoken_uk`: the same text with stress marks for the draft voices.
- Speakers: `myroslava`, `teofila`, `hnat`, `yurchyk`, `ostap`, `guard`, `resident_1` … `resident_4`.
- Facts are names in `QuestState`: `learn(fact)`, `knows(fact)`, signal `fact_learned(fact)`. A talk teaches its facts when it has ended. A failure takes no fact away; `start_level()` does.
- `stage` of a line counts from Phase 4 on. Until then only the water and the facts decide.

### VoicePlayer

An autoload, so every module may call it.

| Method, signal | Meaning |
| --- | --- |
| `play(id, speaker)` | A line of a conversation. It sounds from the node `speaker` and waits for the one before it |
| `play_rumour(id, speaker) -> bool` | A line of a resident. False while anybody speaks or the bell rings |
| `break_off()`, `break_off_rumour()` | Ends the conversation, or the rumour, at once |
| `is_talking()`, `is_busy()` | A conversation is going on; anybody speaks |
| `ask(options)`, `answered(option)`, `is_asking()`, `choose(option)` | Short answers on the screen, with the keys 1 to 3 |
| `line_began(id)`, `line_ended(id)` | Also for a line that is broken off |

The bell stops only rumours: they pause and go on where they were.

### Characters

- `actors/characters/` holds the five named characters and the guard. Each has a `Figure` with a build of its own, stands at a place of the level that is dry in every water state, and carries an `Interactable` with the prompt «Поговорити».
- With E the first allowed talk of `Talks.allowed_with(who)` begins. The character turns to the player. The talk ends when she is farther away than `talk_ends_at_m` or draws a weapon; the facts of a broken talk are not learned.

### The gate of the footbridge

It opens when the fact `water_mark_answered` is learned, and is open from the start if it is known. The tests of the level know it from the beginning (`LevelWalkTest.has_passed_the_guard()`), and so does whoever jumps to zone 3 to 7 with the debug keys.

The water marks on the wall of zone 1 are in the group `water_marks`. After a wrong answer the guard asks again only when the player has been within 3 m of them.

### Trade

- `Interactable.gives` names a gift, `amount` how many of it, `price` what it costs in matches.
- Gifts: `&"matches"`, `&"map"`, `&"rag"`, besides `&"harpoon"` and `&"dry_gun"`.
- The player pays when she uses the thing. With too few matches the text shows the price without the key, and E does nothing.
- `PlayerPurse`, a part of the player below `player.tscn`, keeps matches, map and rag: `get_matches()`, `add_matches(count)`, `has_map()`, `get_rags()`.

- `Interactable.refused(user)`: E was pressed with too few matches. Nothing else happens.
- `level/trade/rag_offer.tscn` (`RagOffer`, an `Interactable` with `is_open`) stands at the feet of the resident `CrowdSchedule.seller_of(&"rag")`; the director adds it and opens it while this person is at work. `level/trade/map_offer.tscn` (`MapOffer`, with the signals `sold` and `refused`) stands beside Yurchyk; the package Characters places it. Both are loaded only if they exist until all packages are merged.
- A map shows the ways of the water state in which it was bought, and does not follow the water.

### The crowd

`actors/crowd/`:

| Class | Answers |
| --- | --- |
| `Resident` | What one person does now: `activity`, `mood`, `is_there`, `is_hidden`, `voice`, `figure`, `can_speak()`, `is_speaking` |
| `CrowdSchedule` | Which activity and which `Place` a resident has at a moment of the cycle and in a water state. Data in `data/crowd.json` |
| `ResidentWalker` | The way of one resident to any place of the hall: galleries, bridges, quays, stairs, ladders, round other people |
| `CrowdDirector` | Keeps the time, moves all residents, and lets them react. Replaces `WalkingCrowd` in `level/dry_ford.tscn` |
| `Rumours` | Who tells which rumour when. A child of the director |

- The player's drawn weapon is read from `Target.find_player().holds_weapon`, the bell from `QuestState.bell_rang`, the alarm from `WaterSystem.water_state_changed` with the state SURGE.
- `Figure.animate(speed, delta)` walks, `Figure.act(clip, delta)` shows a clip on the spot. Clips besides `idle`, `stroll` and `walk`: `sit`, `eat` (sitting), `work_table` (hands at the height of a table), `work_low` (crouching, hands near the ground), `trade` (standing, shows something in the hand), `talk` (standing, moves the hands), `look` (leans on a rail or stretches the neck, eyes down on the water), `back_away` (steps back with raised hands; moved by `animate_as(clip, speed, delta)`), `hurry` (a fast walk), `climb` (stairs and ladders), `help` (one arm stretched out to somebody).
- Builds of the residents are in `FigureModel.builds`, those of the named characters in `FigureModel.named`: `Teofila`, `Hnat`, `Yurchyk`, `Ostap`, `Guard`.
- The crowd reports its time as `poltva/crowd_usec`. Crowd and enemies together have 2.5 ms per frame.

### Rules for all packages

- A new number of the game goes to `data/balance.tres`, `data/balance.gd` and the table in Design.md. Report the row for Design.md; the plan's owner writes it.
- After a new solid thing on physics layers 1 or 2, or a changed link or marker: `tools/bake_navigation.sh`. The baked files are not merged but baked again after the merge.
- Nothing here may trap the player when the water changes.

## Packages

| Package | Builds | Owns | Criteria | Needs | Branch | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Lines | All lines, talks, draft voices and their tool | `data/lines.json`, `data/talks.json`, `tools/voices/`, `tools/make_voices.sh`, `audio/voice/`, `tests/test_lines.gd` | 3.8, half of 3.6 | – | `phase-3/lines` | Merged |
| Voice player | Sound, subtitles, answers, reverb by zone | `autoload/voice_player.*`, `default_bus_layout.tres`, `tests/test_voice_player.gd` | 3.7 | – | `phase-3/voice` | Merged |
| Figures | New clips and the builds of the named characters | `tools/blender/figure*.py`, `models/figure.glb`, `actors/figure.gd`, `actors/figure_model.gd`, `actors/materials/`, `shaders/figure*`, `tests/test_figures.gd` | 3.5 | – | `phase-3/figures` | Merged |
| Ways | `ResidentWalker` and the graph of the hall | `actors/crowd/resident_walker.gd`, `actors/crowd/crowd_ways.gd`, `tests/test_resident_walker.gd`, `tests/test_crowd_ways.gd`; removes `actors/deck_plan.gd` and `actors/crowd_walker.gd` | part of 3.1, 3.3 | – | `phase-3/ways` | Merged |
| Schedule | Homes, places and the plan of the day | `actors/crowd/crowd_schedule.gd`, `data/crowd.json`, `tests/test_crowd_schedule.gd` | part of 3.1 | – | `phase-3/schedule` | Merged |
| Director | Routine and reactions, in the level | `actors/crowd/crowd_director.*`, `actors/crowd/resident.gd`, `actors/walking_crowd.*`, `tests/test_crowd_director.gd`, `tests/test_walking_crowd.gd` | 3.1, 3.2, 3.3 | Ways, Schedule, Figures by their contracts | `phase-3/director` | Merged |
| Rumours | Who tells which rumour when | `actors/crowd/rumours.gd`, `tests/test_rumours.gd` | 3.6 | Contracts of Director and Voice player | `phase-3/rumours` | Merged |
| Characters | The named characters and their talks | `actors/characters/`, `tests/test_characters.gd` | part of 3.9 | Contracts of Figures and Voice player | `phase-3/characters` | Merged |
| Gate | The gate of the footbridge, the question and the water marks | `level/footbridge_gate.*`, `level/zones/zone_1_tunnel.tscn`, `level/zones/zone_2_footbridge.tscn`, `level/debug_keys.gd`, `tests/scripted_walker.gd`, `tests/walk_step.gd`, `tests/test_footbridge_gate.gd` | 3.9 | Contract of Characters | `phase-3/gate` | Merged |
| Trade | Matches, map, rag, stalls | `player/player_purse.*`, `player/player_map.*`, `player/player.gd`, `player/player.tscn`, `player/player_reach.gd`, `level/blocks/interactable.gd`, `level/trade/`, `level/matches*`, `tests/test_trade.gd` | 3.10 | – | `phase-3/trade` | Merged |
| Integration | Merging, `level/dry_ford.tscn`, balance and documents, measuring | the rest | 3.4, C-1 … C-6 | all | `phase-3/contracts` | Done, except the measurement of 3.4 |
