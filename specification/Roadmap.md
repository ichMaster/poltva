# Poltva: Roadmap

Dec 24, 2026

This document sets the order of work on Dry Ford and says when the level is done. Each stage ends with a build that can be launched and played through. The content of each stage is described in [Design.md](Design.md), [UX.md](UX.md) and [Architecture.md](Architecture.md).

Items marked *(proposed)* are new in these documents and await approval. Everything else comes from the original [level specification](../concept/Poltva%20Dry%20Ford%20level%20specification.md).

## Status

| Stage | Status |
| --- | --- |
| 0. Technical probe | Not started |
| 1. Grey box | Not started |
| 2. Danger | Not started |
| 3. Station life | Not started |
| 4. Story | Not started |
| 5. Atmosphere | Not started |

## Before Stage 0 *(proposed)*

- Install Blender on the development machine; it is not there yet.
- Choose the test framework.
- Create `project.godot` with strict typing and a macOS export preset.

## Stage 0: technical probe

**Goal.** Prove that Godot on a MacBook M1 gives the speed and the mood the level needs.

**Scope.** One hall with water, six shadow-casting lamps and 30 moving figures.

**Exit criteria.**

- The scene runs at 60 frames per second on a MacBook M1.
- The agent captures the scene from five fixed viewpoints, compares the shots with the station description in [Design.md](Design.md#the-station) and fixes the differences.

**Gate.** If the probe misses the required speed or mood, the engine choice is reviewed before any later stage starts.

**Contents** *(proposed)*: WaterSystem with three states and the water shader, the hall built by a Blender script, LightGrid with the six-shadow limit, simple moving figures that simplify beyond 20 metres, frame time measured against each line of the budget, the viewpoint capture script.

## Stage 1: grey box

**Scope.** Seven zones of simple blocks, the heroine's movement and three water states.

**Exit criteria** *(proposed)*:

- The whole loop of zones can be walked.
- A navigation mesh is baked for each water state.
- The test that every zone has an exit in every water state passes.
- A debug key switches the water state.

## Stage 2: danger

**Scope.** Lamp, sound, harpoon gun, feelers and guards.

**Exit criteria** *(proposed)*:

- NoiseBus emits sound events with radii from `balance.tres`.
- EnemyAI runs all four states for both enemy types.
- Damp and misfire work.
- Failure returns the player to the last checkpoint.
- Every fight in the grey box can be avoided.

## Stage 3: station life

**Scope.** Residents, schedule, conversations with draft voice-over, trade.

**Exit criteria** *(proposed)*:

- 30 residents follow the schedule and react to the weapon, the bell and alarms.
- Crowd and enemies together stay within 2.5 ms per frame.
- VoicePlayer shows subtitles and falls back to text when a recording is missing.
- The test of `lines.json` against the recordings passes on the draft recordings.

## Stage 4: story

**Scope.** Five stages, the choice and two endings.

**Exit criteria** *(proposed)*:

- QuestState drives the water through the five stages.
- The game saves at checkpoints and handles a corrupted save.
- Both endings are reachable, and their consequences are visible in the hall.
- The automated test passes through every stage without errors.

## Stage 5: atmosphere

**Scope.** Materials, light, sound, final voice-over, optimisation.

**Exit criteria.** Every condition of the definition of done below is met.

## Definition of done

The level is done when every condition is met:

- [ ] A new player finishes the level in 15–20 minutes without outside help.
- [ ] Both endings are reachable, and their consequences are visible in the hall.
- [ ] The level can be completed without a single kill.
- [ ] A water change never traps the player without an exit.
- [ ] The frame rate stays at 60 or above with 30 residents in the hall.
- [ ] An automated test passes through every stage without errors.
- [ ] Every line has a recording and a subtitle that match.

## Risks *(proposed)*

| Risk | Effect | Response |
| --- | --- | --- |
| Stage 0 misses 60 fps or the mood | The engine choice is reviewed | Run the probe before building content |
| Recording five character voices and four resident voices takes longer than planned | Final voice-over arrives late | Draft voice-over in Stage 3 and the text-only fallback in VoicePlayer |
| Level geometry changes often | Three navigation meshes must be rebaked each time, and exits can break | Rebake as part of the build and run the exits test on every change |
| Distribution outside one's own Mac | Notarization needs an Apple Developer account | Local signing until the game is distributed |
