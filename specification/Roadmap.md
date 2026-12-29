# Poltva: Roadmap

Dec 24, 2026

This document sets the order of work on Dry Ford and says when each phase and the whole level are done. Each phase ends with a build that can be launched and played through. The content of each phase is described in [Design.md](Design.md), [UX.md](UX.md) and [Architecture.md](Architecture.md).

A **phase** is a step of development, from 0 to 6. A **stage** is a part of the story, from 1 to 5, as in `stage_changed(stage)`.

Items marked *(proposed)* are new in these documents and await approval. Everything else comes from the original [level specification](concept/Poltva%20Dry%20Ford%20level%20specification.md) or was approved after it. Where they differ, this document wins.

## Status

| Phase | Status | Started | Finished | Claude's working time |
| --- | --- | --- | --- | --- |
| 0. Technical probe | Validated | Dec 24, 2026, 15:29 | Dec 24, 2026, 22:34 | 5 h 36 min |
| 1. Grey box | Validated, with [exceptions](#accepted-without-a-check) | Dec 24, 2026, 22:34 | Dec 25, 2026, 02:02 | 3 h 28 min |
| 2. Danger | Validated, with [exceptions](#accepted-without-a-check) | Dec 25, 2026, 02:02 | Dec 25, 2026, 05:20 | 3 h 18 min |
| 3. Station life | Validated, with [exceptions](#accepted-without-a-check) | Dec 25, 2026, 05:20 | Dec 25, 2026, 10:08 | 4 h 26 min |
| 4. Story | Validated, with [exceptions](#accepted-without-a-check) | Dec 25, 2026, 11:01 | Dec 25, 2026, 22:13 | 7 h 57 min |
| 5. Atmosphere | Validated, with [exceptions](#accepted-without-a-check) | Dec 25, 2026, 22:13 | Dec 29, 2026, 00:12 | 40 h 18 min |
| 6. English adaptation | Validated, with [exceptions](#accepted-without-a-check) | Dec 29, 2026, 04:55 | Dec 29, 2026, 17:41 | 4 h 43 min |

Working time is by the clock: from the owner's message that starts the work until everything has stopped. Pauses in which the work waits for the owner do not count. The single stretches are in the decisions file of each phase, for example [Phase 0](../phases/phase-0/decisions.md#working-time).

A phase moves through four statuses: Not started, In progress, Awaiting validation, Validated. Only the owner's word makes a phase Validated, and a phase starts only when the one before it is Validated. The owner made an exception on Dec 25, 2026: Phases 2, 3 and 4 followed at once, before the phases before them were validated.

### Accepted without a check

The owner closed Phases 1 to 4 on Dec 25, 2026, Phase 5 on Dec 28, 2026 and Phase 6 on Dec 29, 2026, and decided to skip the checks that were still open. All Test and Agent criteria had passed. Not checked are:

- **The four Owner criteria** 1.9, 2.11, 3.11 and 4.8. Nobody has confirmed yet that the route is clear, that sneaking is fair, that the lines sound natural and that a playthrough takes 15 to 20 minutes. The trial with new players in Phase 5 was to answer the same questions, but it has not taken place either.
- **The recordings by ear** (5.3). Programs have recognised the words of all 358 recordings and checked their language, length and loudness. Nobody has listened to all of them with the subtitles on.
- **The trial with three new players** (5.8). How long people need who do not know the level, and whether they find their way without help, is unknown. A program that knows the way and stops nowhere needs 13 to 17 minutes.
- **The English by ear** (6.7). The owner said that everything done is good, but not whether they had listened to all of it. Programs have recognised every word of the 358 English recordings. Whether the five speakers without an accent really have none, only a listener can say.
- **The trial with a player who knows no Ukrainian** (6.8). It has not taken place.
- **Performance after Phase 6.** The frame time has not been measured since. The phase added a check, a few times a second, of whether the player looks at one of ten signs.
- **Version 1.1.0 on Windows.** The owner tried the installer of version 1.0.0. That of 1.1.0 was made in the same way, and nobody has started it.
- **Performance on a MacBook M1.** All measurements come from an M1 Pro with its stricter limit for graphics, which the owner accepted for 5.4.
- **Performance between Phase 3 and Phase 5.** The last measurement before Phase 5, on a GPU that other programs used at 61 %, missed two limits: graphics 4.55 ms of 4.5 ms, and late pictures 1.50 % of 1 % ([numbers](../phases/phase-3/evidence/measurements.md)). What Phase 4 added was never measured ([notes](../phases/phase-4/evidence/measurements.md)). Phase 5 began with this measurement, and on Dec 26 all limits were kept in every zone. The builds of the evenings of Dec 27 and Dec 28 kept them too, the last one in the second of two runs over all zones ([numbers](../phases/phase-5/evidence/measurements.md)). After it only the time at which the gangway falls after the bell and the icon have changed, and nothing was measured again.

## How a phase is described

Each phase has a goal, a scope in one line, a list of what gets built with links to the sections that describe it, a list of what is left for later, the questions to settle before starting, and its acceptance criteria. The linked sections hold the details and numbers. The division of work between phases below the scope line is *(proposed)*.

## How acceptance criteria work

Every criterion has an identifier, a result that can be observed or measured, and a way to check it. The last column says who checks it:

- **Test:** an automated test in `tests/` passes or fails.
- **Agent:** Claude Code runs the check and records the evidence: a measurement, a log or a screenshot.
- **Owner:** a person judges it, because it depends on feel, mood or language.

A phase is ready for validation when all its Test and Agent criteria pass. It is Validated when the owner accepts it, including the Owner criteria.

The criteria restate numbers from [Design.md](Design.md) and [Architecture.md](Architecture.md). If a number changes there, it changes here in the same commit. Thresholds that appear only in this document are *(proposed)*.

**How frame time is measured.** A release build at 1920 × 1080 with vertical sync on, as in the game, for 60 seconds after a 5-second warm-up. "Holds 60 fps" means two things: at each of the five viewpoints at most 1 % of the pictures stay on the screen longer than 1/60 s, and the graphics keep their limit. The times of the pictures come from macOS, and a picture counts as late above 17 ms, which leaves room for rounding. The target is a MacBook M1. The development machine is an M1 Pro, whose GPU is roughly twice as fast, so on it graphics must stay within 4.5 ms instead of 9 ms. CPU limits stay the same. A result from the M1 Pro is always reported as such. It is enough to pass the gate of Phase 0; for Phase 5 the owner accepted it as well.

The GPU time comes from a second run of the same length that presents nothing, because in a window macOS lowers the clock of a GPU that is partly idle and the same work then takes longer. The limit applies to the time from the start of a frame's first Metal command buffer to the end of its last, averaged over all frames of a viewpoint and then over the five viewpoints with equal weight. Frames overlap on the GPU in this run, so this time is slightly higher than the cost of a frame drawn alone. `tools/measure.sh` does both runs and compares every line with its limit. The screen must be unlocked, or macOS shows no pictures and the run does not count.

For criterion 5.4 `tools/measure.sh --zones` does the same two runs through viewpoints in all zones, each for 10 seconds, with the water of that part of the story. The limits of the late pictures and of the graphics apply to each zone in each state. A time of the graphics above the limit counts as not measured if the GPU had pauses, or if other programs used more than a quarter of it while it worked for the game no longer than the limit. `tools/measure.sh --walk` adds a run through all zones, in which at most 1 % of the pictures of a zone may be late.

Vertical sync stays on because without it an app on macOS draws faster than the screen takes its pictures and waits for a free buffer, so even an empty picture has long frames. Decision D23 of [Phase 0](../phases/phase-0/decisions.md) shows the measurements behind this rule.

### Criteria common to every phase

| ID | Criterion | How it is checked | By |
| --- | --- | --- | --- |
| C-1 | The `.app` exports without errors, launches and shows everything in the phase's scope | Export, launch, go through the scope | Agent |
| C-2 | All tests pass, including those of earlier phases | Full headless run with exit code 0 | Test |
| C-3 | A 5-minute run writes no errors to the log, and scripts have no untyped declarations | Log of the run, in the release build and in a debug build, which checks more; project warnings set to Error | Agent |
| C-4 | Code review is done, and no confirmed correctness finding is left unfixed | Review report in the phase's decisions file | Agent |
| C-5 | Code holds no gameplay numbers; they come from `balance.tres` | Code review | Agent |
| C-6 | The documents describe what was built | Compare the changed behaviour with `specification/` | Agent |

## Phase 0: technical probe

**Goal.** Prove that Godot gives the speed and the mood the level needs.

**Scope.** One hall with water, six shadow-casting lamps and 30 moving figures. It includes the project setup: `project.godot` with strict typing, the test framework and the macOS export preset.

**What gets built.**

- **Project setup.** `project.godot` with the renderer from [Architecture.md](Architecture.md) and strict typing, the folders from [Project structure](Architecture.md#project-structure), the test framework with a first passing test, the macOS export preset and `.gitignore`. The exact commands go into `CLAUDE.md`.
- **Balance file.** `data/balance.gd` and `data/balance.tres` with every field from [Balance values](Design.md#balance-values), including those that later phases use.
- **WaterSystem.** Three states, 40-second transitions and both water signals, as described in [Water](Architecture.md#water) and the [Signal contract](Architecture.md#signal-contract). Heights come from [Water states](Design.md#water-states).
- **Water surface.** A plane with the first version of the water shader: greenish, reflecting the lamps, moving with the level.
- **The hall.** Built by a Blender script through the [Asset pipeline](Architecture.md#asset-pipeline): brick vault, canal, three tiers of decking on chains, curtains and laundry, following [The station](Design.md#the-station). This is the hall's first look, not its final version.
- **LightGrid.** Six shadow-casting lamps and further shadowless ones, with brightness that follows the water, as in [Light](Architecture.md#light).
- **Moving figures.** 30 simple figures that walk along the tiers and turn into silhouettes beyond 20 metres, as in [Crowd](Architecture.md#crowd). They have no schedule or reactions.
- **Measuring tools.** A frame-time recorder that reports each line of the [Performance budget](Architecture.md#performance-budget), and the script that saves shots from five fixed viewpoints, described in [Tests](Architecture.md#tests).

**Not in this phase.** Player control, sound, enemies and any zone other than the hall. The camera moves only between the five viewpoints and in a simple free flight for looking around.

**Settle before starting.** Installing Blender and the Godot export templates if they are missing; the test framework; whether the player's lamp counts toward the six shadow-casting lights.

**Acceptance criteria.**

| ID | Criterion | How it is checked | By |
| --- | --- | --- | --- |
| 0.1 | The scene holds a hall of 45 × 18 m with a 14 m vault, water, six shadow-casting lamps and 30 moving figures | Count nodes and measure bounds | Test |
| 0.2 | The scene holds 60 fps | Frame-time measurement as defined above | Agent |
| 0.3 | Average cost per frame: figures up to 2.5 ms, physics and navigation up to 1.5 ms, other logic up to 0.6 ms | Profiler measurement in the same run | Agent |
| 0.4 | Water reaches −1.5 m, 0 m and +2.5 m within 0.01 m, and each transition takes 40 s within 0.5 s | Drive WaterSystem through all states | Test |
| 0.5 | Memory stays within 2 GB and the scene loads within 10 s | Measure in the release build | Agent |
| 0.6 | The hall model is rebuilt from its Blender script with one command, and the scene still loads | Delete the glTF, rebuild, run the tests | Agent |
| 0.7 | Shots from five fixed viewpoints match the station description: brick vault, canal, three tiers on chains, curtains, yellow light on dark brick | Compare each shot with [Design.md](Design.md#the-station) point by point and list what differs | Agent |
| 0.8 | The mood is right | Look at the five shots and the running scene | Owner |

**Gate.** If 0.2, 0.3 or 0.8 fails, the engine choice is reviewed before any later phase starts.

## Phase 1: grey box

**Goal.** Prove that the layout and the water routes work before anything is built on them.

**Scope.** Seven zones of simple blocks, the heroine's movement and three water states.

**What gets built.**

- **Seven zone scenes** from simple blocks, with sizes and contents from [Level layout](Design.md#level-layout). The hall from Phase 0 is fitted into the layout.
- **Connections between zones.** The gap in the brickwork, the stairs that are always open, the one-way door to the hall and the rungs at both ends of zone 5, all from [Walls, doors and exits](Design.md#walls-doors-and-exits).
- **Water routes.** The canal bed, the boat, the footbridge and the lowest tier open and close as the [Water states](Design.md#water-states) table says, and the lowest tier can be winched up.
- **Player.** First-person walking, running, crouching, looking and interacting with the keys from [Controls](UX.md#controls), plus wading, swimming and climbing rungs.
- **Navigation.** One baked navigation mesh per water state and the switch between them, as in [Enemy AI](Architecture.md#enemy-ai).
- **Gates.** Three gates in zone 6 that request a water state from WaterSystem. The choice they serve comes in Phase 4.
- **Scripted walker.** A test helper that walks the player along a route. Later phases use it for sneaking and for full playthroughs.
- **Debug key** that switches the water state.

**Not in this phase.** Enemies, residents, weapons, conversations and final materials.

**Settled before the start.** When characters switch to the next navigation mesh, what the boat is for, how the lowest tier rises, and that the heroine does not dive: see the [decisions of Phase 1](../phases/phase-1/decisions.md#answers-before-the-start).

**Acceptance criteria.**

| ID | Criterion | How it is checked | By |
| --- | --- | --- | --- |
| 1.1 | Seven zones exist as separate scenes, each within 5% of its size in Design.md | Measure bounds | Test |
| 1.2 | The loop 1 → 2 → 3 → 4 → 3 → 5 → 6 → 7 → 3 can be walked in drought | A scripted walker reaches each zone in order | Test |
| 1.3 | Every zone has an exit in every water state, and 6 → 7 → 3 works in all three | Path query for each zone and state | Test |
| 1.4 | From any point in zone 5 the player reaches a floor above the surge level within the 40 s of a transition | Scripted walker from the farthest points | Test |
| 1.5 | Every "Open" and "Closed" entry of the water states table holds | One check per table entry | Test |
| 1.6 | The door from zone 7 to the hall cannot be opened from the hall | Try it from both sides | Test |
| 1.7 | Each water state has its own baked navigation mesh, and the active one follows the state | Compare the active mesh after each transition | Test |
| 1.8 | Walking, running, crouching and looking work with the keys in UX.md, and a debug key switches the water state | Simulated input | Test |
| 1.9 | The route can be found without explanation, and movement feels right | Walk the loop | Owner |

## Phase 2: danger

**Goal.** Prove that sneaking, listening and fighting work, and that fighting is optional.

**Scope.** Lamp, sound, harpoon gun, wrench, feelers and guards.

**What gets built.**

- **Player's lamp.** Charge, dimming and the hand crank, from [Mechanics](Design.md#mechanics).
- **NoiseBus.** Sound events with a radius, and masking while the bell rings, as in the [Signal contract](Architecture.md#signal-contract). The player's steps, running, wading and cranking go through it.
- **Bell rhythm.** Ostap's rings at a fixed interval, so the player can move under them, as in [Moving past feelers](UX.md#moving-past-feelers). QuestState appears here in its first form: it sends `bell_rang` and keeps the last checkpoint in memory.
- **Weapons.** The harpoon gun with reload, pickups, damp and misfire, and the wrench for close combat, from [Weapons](Design.md#weapons). Two stoves dry the gun.
- **Feelers and guards.** Four feelers in the pools of zone 5 and in zone 6, and three Mason guards, with the senses, states and hit counts from [Enemies](Design.md#enemies) and [Enemy AI](Architecture.md#enemy-ai).
- **Failure.** Three hits or 20 seconds under water, the return to the checkpoint and the restored hits, from [Failure](Design.md#failure) and [Failure and checkpoints](UX.md#failure-and-checkpoints).
- **Feedback without a HUD.** Lamp flicker, the visible harpoon, dripping water, darkened screen edge, muffled sound and footsteps by surface, from [Information without a HUD](UX.md#information-without-a-hud).
- **Weapon rule in the station.** Weapons do not fire in zones 2, 3 and 4, from [Combat rules](Design.md#combat-rules).

**Not in this phase.** Residents' reactions to weapons, saving to a file and final enemy models. Enemies use simple shapes.

**Settle before starting.** How fast the crank recharges the lamp; the interval between Ostap's rings.

**Acceptance criteria.**

| ID | Criterion | How it is checked | By |
| --- | --- | --- | --- |
| 2.1 | A full lamp lasts 240 s within 1 s, and the crank recharges it at the rate in `balance.tres` | Timed run | Test |
| 2.2 | Enemies hear a step at 4 m, cranking at 8 m, running at 10 m and wading at 14 m | An enemy 0.5 m inside each radius reacts, one 0.5 m outside does not | Test |
| 2.3 | For 6 s after a ring no noise reaches enemies, and Ostap rings at the set interval | Emit noise during and after a ring | Test |
| 2.4 | Both enemy types go through idle, search, attack and retreat; search lasts 12 s, and an attack ends 5 s after contact is lost | Drive each transition | Test |
| 2.5 | A guard retreats after one hit, a feeler dies after two, and feelers never leave the water | Scripted hits and a 5-minute patrol | Test |
| 2.6 | The harpoon gun holds one shot and reloads in 3 s; the level holds 8 harpoons | Timed run, count of pickups | Test |
| 2.7 | A damp gun misfires in 25% of shots within 3 points, and each of the two stoves dries it | 2,000 shots with a fixed random seed | Test |
| 2.8 | The third hit or 20 s under water returns the player to the last checkpoint with all hits restored | Scripted failure of both kinds | Test |
| 2.9 | Weapons do not fire in the station | Press fire in zones 2, 3 and 4 | Test |
| 2.10 | Zones 5 and 6 can be passed without any enemy attacking and without a shot | Scripted route | Test |
| 2.11 | Sneaking is tense but fair, and moving under the bell can be learned without a hint | Play zones 5 and 6 | Owner |

The owner changed two of these on Dec 26, 2026, in Phase 5: in a drought feelers also crawl out of the water after her (2.5), and she begins with 5 harpoons, reloads in 2 s and finds 18 more (2.6). The tests check the new numbers.

## Phase 3: station life

**Goal.** Make the station feel inhabited.

**Scope.** Residents, schedule, conversations with draft voice-over, trade.

**What gets built.**

- **30 residents** with homes on the three tiers and the 8-minute schedule from [Residents](Design.md#residents). They replace the moving figures of Phase 0.
- **CrowdDirector.** The schedule, the reactions to a drawn weapon, the bell and an alarm, the climb to the upper tiers and help for those who fall behind, as in [How the station reacts](UX.md#how-the-station-reacts) and [Crowd](Architecture.md#crowd).
- **Named characters in place.** Teofila, Hnat, Yurchyk, Ostap and the footbridge guard, from [Characters](Design.md#characters).
- **Conversations.** They play in the world without pausing the game, with short answers where one is needed, as in [Interaction and conversation](UX.md#interaction-and-conversation).
- **The guard's question** and the water marks on the tunnel wall, from [Arrival as the tutorial](UX.md#arrival-as-the-tutorial).
- **Text of the lines in Ukrainian.** `data/lines.json` in the format from [lines.json](Architecture.md#linesjson): first versions of the conversations and all 20 rumours with their conditions, from [Voice-over content](Design.md#voice-over-content).
- **VoicePlayer** with draft recordings, subtitles, pauses for the bell and the text-only fallback, as in [VoicePlayer](Architecture.md#voiceplayer) and [Voice and subtitles](UX.md#voice-and-subtitles).
- **Known facts.** QuestState remembers what the player has learned. Rumours, talks and the gate ask it with `knows()`.
- **Trade.** Matches, Yurchyk's maps and the oiled rag, from [Trade](Design.md#trade).

**Not in this phase.** The order of story stages, the choice, the endings and final recordings.

**Settle before starting.** Where the draft voices come from; how many matches the level holds and what the two goods cost; whether the footbridge guard is a Mason; the language of subtitles.

**Acceptance criteria.**

| ID | Criterion | How it is checked | By |
| --- | --- | --- | --- |
| 3.1 | All 30 residents work, eat, trade and sleep within one cycle of 480 s | Accelerated run of a full cycle | Test |
| 3.2 | When a weapon is drawn, residents nearby fall silent and back away; when the bell rings, they look at the water | Trigger each and check their state within 2 s | Test |
| 3.3 | In an alarm every resident is above the water by the end of the 40 s transition | Run the surge | Test |
| 3.4 | Crowd and enemies together take up to 2.5 ms per frame on average, with 30 residents in the hall | Profiler measurement | Agent |
| 3.5 | Beyond 20 m residents are silhouettes with simplified animation | Check the detail level at 19 m and 21 m | Test |
| 3.6 | There are 20 rumours; each can be heard, and none plays when its conditions are not met | Go through the combinations of water state and known facts | Test |
| 3.7 | Two story lines never overlap, a missing recording leaves the subtitle, and residents' lines pause for the bell and resume | Drive VoicePlayer through each case | Test |
| 3.8 | Every line in `lines.json` has all fields and an existing draft recording: OGG Vorbis, mono, 48 kHz | Compare the file with the recordings | Test |
| 3.9 | The right water mark gets the player past the guard, and a wrong one sends them back without failure | Give both answers | Test |
| 3.10 | Both goods can be bought for matches, and nothing can be bought without enough of them | Scripted purchases | Test |
| 3.11 | The station feels alive, and the Ukrainian lines sound natural | Spend one cycle in the hall | Owner |

## Phase 4: story

**Goal.** Make the level playable from the first minute to either ending.

**Scope.** Five stages, the choice and two endings. It also includes saving, menus and settings.

**What gets built.**

- **QuestState in full.** The five stages, their start and end conditions and the water state of each, from [Story and walkthrough](Design.md#story-and-walkthrough).
- **Stage events.** The bell that is heard on arrival, the bell that rings by itself in front of the player, the requests of Teofila and Hnat, the drought, the meeting with Ostap and the cracking dam.
- **The choice.** The bell cable and the gates, each ruling out the other, with Ostap's warning beforehand, from [The choice](Design.md#the-choice) and [The choice and the ending](UX.md#the-choice-and-the-ending).
- **Two endings.** Their consequences in the hall and the final shot of the wall with the children's marks.
- **Saving.** A file at every checkpoint, loading, and the offer to restart when the file is broken, from [Save file](Architecture.md#save-file).
- **Menus and settings.** Main menu, pause menu, key remapping, sound, subtitles and display, from [Menus and settings](UX.md#menus-and-settings).
- **Remaining lines.** The text and draft recordings of the conversations that belong to story events.
- **Automated playthrough.** The scripted walker finishes the level once per ending, and once without a kill.
- **Pacing.** Stage lengths are adjusted toward the minutes in the [Emotional arc](UX.md#emotional-arc).

**Not in this phase.** Final materials, light, sound and voices.

**Settled before the start.** The set of menus and settings is the one in UX.md, without sound captions, which come in Phase 5. There is no journal and no gamepad support.

**Acceptance criteria.**

| ID | Criterion | How it is checked | By |
| --- | --- | --- | --- |
| 4.1 | The five stages run in order, each with the water state from the walkthrough table | Automated playthrough | Test |
| 4.2 | Both endings can be reached, and choosing one makes the other impossible | One automated playthrough per ending, trying the other action after the choice | Test |
| 4.3 | The hall shows the consequences from the endings table | Check the objects, take a shot of each ending | Agent |
| 4.4 | The level can be completed without a kill | Automated playthrough with no attacks | Test |
| 4.5 | A save at each checkpoint restores every field listed in Architecture.md | Save, load, compare | Test |
| 4.6 | A cut-off file, invalid JSON and an unknown version each lead to the offer to restart the level | Load the three broken files | Test |
| 4.7 | Every key can be remapped, subtitles can be turned off, and both settings survive a restart | Change, restart, compare | Test |
| 4.8 | One playthrough takes the owner 15–20 minutes, and the story and the price of each choice are clear | Play the level to the end | Owner |

## Phase 5: atmosphere

**Goal.** Bring the level to its final look and sound.

**Scope.** Materials, light, sound, final voice-over, optimisation.

**What gets built.**

- **Final models and materials** for all seven zones, residents, named characters, enemies and weapons, through the [Asset pipeline](Architecture.md#asset-pipeline). The look follows [The station](Design.md#the-station) and the palette in [Vision.md](Vision.md#pillars). It includes the wet-brick shader and the final water shader.
- **Final light.** Lamps of every zone in every water state, including the surge in which they burn bright and then fail, within the limit of six shadows from [Light](Architecture.md#light).
- **Final sound.** Water, dripping, boards, the crowd, the bell, weapons and enemies, and the reverb of each zone.
- **Final voice-over.** Recordings of five character voices and four resident voices replace the drafts, from [Voice-over content](Design.md#voice-over-content).
- **Sound captions** for important sounds, from [Voice and subtitles](UX.md#voice-and-subtitles).
- **A measurement at the start**, on an idle machine, because performance was not measured since Phase 3.
- **Optimisation** until every zone fits the [Performance budget](Architecture.md#performance-budget) on a MacBook M1.
- **Release build.** The signed `.app`, from [Build](Architecture.md#build).
- **Trial with new players** and the fixes that follow from it.

**Not in this phase.** New mechanics, zones, characters or story events. From Dec 26 to 28, 2026 the owner asked for some of them while validating: they are the answers 12 to 80 in the [decisions of Phase 5](../phases/phase-5/decisions.md#answers-before-the-start).

**Settled before the start.** The voices and the music are made with ElevenLabs, music plays on the whole level, and 60 fps are checked on the M1 Pro with its stricter limit for graphics: see the [decisions of Phase 5](../phases/phase-5/decisions.md#answers-before-the-start).

**Acceptance criteria.**

| ID | Criterion | How it is checked | By |
| --- | --- | --- | --- |
| 5.1 | No grey-box material is left in any zone | Scan the materials of all scenes | Test |
| 5.2 | Every line has a final recording and a subtitle | Compare `lines.json` with the recordings | Test |
| 5.3 | Each final recording says exactly what its subtitle says | Listen with subtitles on | Owner |
| 5.4 | The level holds 60 fps on a MacBook M1 in every zone, with 30 residents in the hall and during the surge | Frame-time measurement per zone | Agent |
| 5.5 | Station lamps barely glow in drought, are normal in the working state, and in the surge burn bright and then fail | Read lamp brightness in each state | Test |
| 5.6 | Voices echo more in the hall than in the passages | Compare the reverb of the zones, then listen | Agent |
| 5.7 | Shots from the five viewpoints match the station description | Same comparison as 0.7 | Agent |
| 5.8 | Three people who have not seen the level finish it in 25–40 minutes without help | Watch them play | Owner |

## Phase 6: English adaptation

The owner asked for this phase on Dec 29, 2026, and approved what it holds the same day.

**Goal.** Let somebody who knows no Ukrainian play the whole game, without changing the Ukrainian version.

**Scope.** All text and speech of the game in English, the choice of the language, and a new release.

**What gets built.**

- **A choice of the language.** Ukrainian and English in the settings, in the main menu and during the game, from [Menus and settings](UX.md#menus-and-settings). It is saved with the [settings](Architecture.md#settings). The game starts in Ukrainian, whatever the system speaks, until the player chooses English; the owner decided so on Dec 29, 2026, after the phase, in place of the language of the system. A saved game does not depend on the language.
- **Texts out of the code.** Menus, prompts, sound captions, lists of keys, prices, the credits and the texts of the map stand in some 40 scripts and scenes today. They move into one file for each language.
- **The 358 lines in English**, in [lines.json](Architecture.md#linesjson) beside the Ukrainian ones. They are not translated word by word but say what a native speaker would, with colloquial words, and everybody keeps a manner of speech of their own, as in [How people speak](Design.md#voice-over-content), with the humour, the swearing and the mistakes. A list of names and terms comes first and follows the English of `Design.md`: Dry Ford, the Counters, the Masons, feelers.
- **English speech**, without an accent for those with the long conversations (Myroslava, Hnat, Ostap, Teofila and the guard of the footbridge), and with a Ukrainian accent that leaves the words easy to understand for Yurchyk, Sych and the four residents: 358 recordings of the same eleven voices, made with ElevenLabs by `tools/make_voices.sh`, and the lengths of the conversations, the introduction and the final shots adjusted to them. The loading screen of a new game and the credits say in English that this accent is intentional.
- **What is written in the station.** The hand-drawn letters of the maps get a Latin alphabet. Painted signs, plates and the marks on the walls stay as they are, because this is Lviv, and a short text on the screen says in English what an important one means when the player comes near. Names on the walls have no translation. The Polish inscription on the old sluice has no text on the screen: Myroslava reads it aloud and guesses at it.
- **Room for longer texts.** Subtitles, menus and prompts are checked in both languages and in every size of the subtitles.
- **Release 1.1.0** with new installers. The help for the first start on a Mac gets an English text, and the READMEs no longer say that the adaptation is still to come.

**Not in this phase.** Other languages, a new song for the menu, and any change of the level, the story or the balance.

**Settled before the start** ([answers](../phases/phase-6/decisions.md#answers-before-the-start)). The lines are recorded in English by the same voices, with a noticeable Ukrainian accent; the introduction and the last monologue without one, as the owner asked while the work went on, and later all lines of the five who talk at length. The signs stay Ukrainian, with a translation on the screen. The owner reads the English texts after they are recorded, and what they change is recorded again. The song of the menu stays Ukrainian, without a translation. The help texts of `--debug-keys` and `--probe`, which no player sees, stay Ukrainian too.

**Acceptance criteria.**

| ID | Criterion | How it is checked | By |
| --- | --- | --- | --- |
| 6.1 | Every text of the game exists in both languages | Compare the two files and both texts of each line; look for text left in scripts and scenes | Test |
| 6.2 | With English chosen, no Ukrainian text appears on the screen, apart from the signs of the station | Go through all screens, prompts, captions and lines | Test |
| 6.3 | The language can be changed in the main menu and during the game, survives a restart, and a game saved in one language goes on in the other | Change, restart, load, compare | Test |
| 6.4 | No text is cut off or covers another one, in both languages and in every size of the subtitles | Pictures of all screens and of the longest lines | Agent |
| 6.5 | Every English line has a recording that says exactly what its subtitle says | Compare `lines.json` with the recordings, and let a program recognise the words | Test |
| 6.6 | The Ukrainian version is the same as in release 1.0.0 | Compare its texts and recordings with those of the release | Test |
| 6.7 | The English sounds natural, and one can tell the characters apart by how they speak | Read or listen to all conversations | Owner |
| 6.8 | Somebody who knows no Ukrainian finishes the level without help and can say afterwards how it has ended | Watch them play | Owner |

## Definition of done

The level is done when every condition is met. The criteria that prove each one are in brackets.

- [ ] A new player finishes the level in 25–40 minutes without outside help (5.8).
- [x] Both endings are reachable, and their consequences are visible in the hall (4.2, 4.3).
- [x] The level can be completed without a single kill (4.4).
- [x] A water change never traps the player without an exit (1.3, 1.4).
- [x] The frame rate stays at 60 or above with 30 residents in the hall (5.4). Measured on an M1 Pro with the stricter limit for graphics.
- [x] An automated test passes through every stage without errors (4.1).
- [ ] Every line has a recording and a subtitle that match (5.2, 5.3).

## Risks *(proposed)*

| Risk | Effect | Response |
| --- | --- | --- |
| Phase 0 misses 60 fps or the mood | The engine choice is reviewed | Run the probe before building content |
| No MacBook M1 is at hand, only an M1 Pro | The target speed stays unproven until late | Use the stricter graphics limit on the M1 Pro and measure on an M1 as early as possible |
| At the first start of a build the level comes 10 to 12 s after "New game" on the M1 Pro, and the limit is 10 s on an M1 | An M1 misses the loading limit of Architecture.md once after each new build. Every later start takes 2 to 3 s | The loading picture moves meanwhile. A Mac with Xcode could finish the shaders while it builds the app |
| Recording five character voices and four resident voices takes longer than planned | Final voice-over arrives late | Draft voice-over in Phase 3 and the text-only fallback in VoicePlayer |
| Level geometry changes often | Three navigation meshes must be rebaked each time, and exits can break | Rebake as part of the build and run the exits test on every change |
| Distribution outside one's own Mac | Notarization needs an Apple Developer account | Local signing until the game is distributed |
