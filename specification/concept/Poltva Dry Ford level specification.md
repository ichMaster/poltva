# Poltva: Dry Ford level specification

Dec 24, 2026 · @Vitalii

Dry Ford is the first level of an original first-person 3D shooter: one inhabited underground settlement, 15–20 minutes of play, built for Mac in Godot 4.

## Station description

Dry Ford is the brick hall of an old storm drain beneath Lviv, where about two hundred people live above a canal.

**Arrival.** First a bell carries out of the darkness, then comes the smell of soap and smoke, and around the bend the first yellow light appears. On the footbridge a guard stops the heroine and asks for today’s water mark. A stranger would not know it, so the answer has to be read off the tunnel wall.

**The hall.** A 14-metre vault rests on brick dark with damp. The canal runs down the middle, and three tiers of wooden decking hang above it on chains. When the water rises, residents winch the lowest tier up.

**Close quarters.** Homes are divided by curtains of sailcloth and old raincoats, so silhouettes show through and every quarrel is heard. Debtors live at the bottom and those with power at the top. Laundry dries on ropes, boards creak underfoot, and the vault never stops dripping.

**Economy.** People farm fish in cages, grow watercress under lamps and boil soap. They pay with dry matches in sealed tubes.

**Light.** A water wheel powers the lamps. They burn bright at high water and barely glow in a drought, when the settlement sinks into darkness.

**Two communities.** The Counters record the surges and believe the water has a language of its own. The Masons want to wall up the canal for good.

**Landmark.** On one wall children mark their height beside the water marks. The highest water mark is above every child’s.

## Level layout

The level has seven zones that form a loop: the player leaves the hall by the lower route and returns to it through the sluice.

| Zone | Size, m | What is here | What it does for the player |
| --- | --- | --- | --- |
| 1. Entrance tunnel | 60 × 4 | Darkness, water marks on the wall | Teaches movement, light and listening |
| 2. Guard footbridge | 10 × 6 | Gate, guard, lantern | First conversation and a test of attention |
| 3. Main hall | 45 × 18 | Canal, three tiers, market | Trade, rumours, quests |
| 4. Bell room | 6 × 6 | Bell, surge ledger | Start of the investigation |
| 5. Walled-up passage | 50 × 3 | Fresh brickwork, tracks, fish cages | Stealth and the first fight |
| 6. Sluice hall | 25 × 20 | Three gates, the keeper’s hideout | Water control, main fight |
| 7. Upper walkway | 40 × 2 | Narrow ledge above the canal | The way back during the surge |

The water has three states, and each one changes the available routes.

| State | Level relative to the footbridge | Open | Closed | Light |
| --- | --- | --- | --- | --- |
| Drought | −1.5 m | Canal bed, entrance to zone 5 | Boat | Barely glowing |
| Working | 0 m | Market, boat, all tiers | Canal bed | Normal |
| Surge | +2.5 m | Upper walkway | Footbridge, lowest tier | Bright, then fails |

## Residents

The level has five named characters and 30 residents who follow a simple schedule.

| Character | Who they are | What they want | What they hide |
| --- | --- | --- | --- |
| Myroslava | The heroine, a storm-drain walker | To find the source of the strange surges | She fears deep water |
| Teofila | Old bell-ringer, a Counter | To preserve the surge ledger | She is going deaf and carries food behind the wall |
| Hnat Tseholka | Head of the Masons | To wall up the canal | He knows the wall will not hold |
| Yurchyk | A boy who sells maps | To earn a place higher up | Half his maps are out of date |
| Ostap | The sluice keeper | To warn people | He is alive, though recorded as “taken by the water” |

**Crowd schedule.** Residents work, eat, trade and sleep, and a full cycle lasts 8 minutes.

**Reactions.** When the player draws a weapon, people fall silent and back away. When the bell rings, everyone looks at the water. During an alarm they climb to the upper tiers and help those who fall behind.

**Rumours.** There are 20 short lines that depend on the water level and on what the player has already learned.

## Walkthrough

The player finds out who rings the bell at night and decides whether the community will learn of it.

1. **Entrance, 2 minutes.** Myroslava follows the sound of the bell, finds the water mark and gets past the guard.
2. **Station, 5 minutes.** She trades, listens to rumours and sees the bell ring by itself. Teofila asks her not to look for the cause, while Hnat offers payment for the answer.
3. **Drought, 4 minutes.** The water recedes, the lamps dim and the canal bed is exposed. Behind the fish cages the player finds fresh brickwork and a passage.
4. **Sluice, 4 minutes.** Ostap lives behind the wall. He pulls the bell cable because the pressure is growing and the wall will soon fall. Hnat walled up the passage to hide this.
5. **The great surge, 3 minutes.** The wall cracks. The player switches the gates and returns to the hall by the upper walkway.

**The choice.** Before the finale the player can ring the bell and tell the truth, or silently close the gates.

- **Truth.** People manage to climb up, but the lowest tier is lost and the community removes Hnat.
- **Silence.** The tier survives, but Ostap is left behind the water and Hnat keeps his power.

The final shot shows the wall with the children’s marks and a new water line on it.

## Mechanics

Every mechanic rests on water: it controls routes, light, sound and combat.

- **Water.** The level changes with the story and through the gates in zone 6. A transition between states takes 40 seconds, so the player has time to react.
- **Light.** The lamp holds 4 minutes of charge and can be recharged by hand crank. Cranking is audible at 8 metres.
- **Sound.** A footstep is heard at 4 metres, running at 10 and moving through water at 14. The bell drowns out everything for 6 seconds.
- **Damp.** After a dunking the harpoon gun misfires one shot in four until it is dried by a stove.

**Weapons.** The pneumatic harpoon gun holds one shot and takes 3 seconds to reload, and 8 harpoons can be found on the level. The adjustable wrench serves for close combat and opens the gates.

| Enemy | Count | How it finds the player | Weakness |
| --- | --- | --- | --- |
| Feeler, a blind creature with long whiskers | 4 | By sound and ripples | Loses the trail when the bell rings |
| Mason guard | 3 | By light and movement | Retreats once wounded |

**Combat rule.** Every fight can be avoided. In the station weapons do not fire; they only change how people behave.

**Failure.** The player survives three hits or 20 seconds under water, then returns to the last checkpoint. Checkpoints sit at the boundaries of the five stages.

## Technical design

The game is built in Godot 4 and GDScript, targeting 60 frames per second on a MacBook M1 at 1920 × 1080.

| Module | Responsibility |
| --- | --- |
| WaterSystem | Single source of truth for the water level, signals state changes |
| LightGrid | Lamp brightness driven by the water |
| NoiseBus | Sound events with a radius that enemies and people react to |
| CrowdDirector | Schedule and reactions of 30 residents |
| EnemyAI | States: idle, search, attack, retreat |
| QuestState | Stages, the choice, checkpoints |
| Player | Movement, lamp, weapons, damp |

**Water.** It is a plane with a shader whose height is set by WaterSystem. There is no fluid simulation.

**Light.** At most 6 lights cast shadows at once. The remaining lamps are shadowless.

**Crowd.** Beyond 20 metres residents become silhouettes with simplified animation.

**Graphics.** Models are built by Python scripts in Blender and exported to glTF, while materials, water and light are set up in Godot. The scripts live in the repository, so every model can be rebuilt. The palette is dark brick, rust, greenish water and yellow light.

**Tuning.** Every number from the Mechanics section lives in one resource file, so balance can change without touching code.

## Implementation details

### Environment

| Parameter | Value |
| --- | --- |
| Repository | `poltva` |
| Engine | Godot 4.7, Forward+ renderer |
| Language | GDScript with strict typing |
| Platform | macOS on Apple Silicon, arm64 |
| Physics | 60 ticks per second |
| Memory | Up to 2 GB in play |
| Level load | Up to 10 seconds on a MacBook M1 |

### Project structure

```
poltva/
  project.godot
  autoload/     WaterSystem, NoiseBus, QuestState, VoicePlayer
  player/       movement, lamp, weapons, damp
  actors/       residents, enemies, CrowdDirector
  level/        seven zones as separate scenes, LightGrid
  data/         balance.tres, lines.json
  audio/voice/  recorded lines
  shaders/      water, wet brick
  tests/        automated checks
```

### Communication between modules

Modules talk through signals and never call each other directly.

| Signal | Sender | Listeners |
| --- | --- | --- |
| `water_state_changed(state)` | WaterSystem | LightGrid, CrowdDirector, QuestState |
| `water_level_changed(height)` | WaterSystem | Water shader, Player, EnemyAI |
| `noise_emitted(position, radius, source)` | NoiseBus | EnemyAI, CrowdDirector |
| `bell_rang(duration)` | QuestState | EnemyAI, CrowdDirector, VoicePlayer |
| `stage_changed(stage)` | QuestState | WaterSystem, CrowdDirector |

### Controls

| Action | Key |
| --- | --- |
| Move and look | WASD and mouse |
| Run, crouch | Shift, C |
| Interact | E |
| Lamp, crank | F, hold R |
| Shoot, wrench strike | Left button, right button |
| Holster weapon | Q |

All keys can be remapped in the settings.

### Enemy behaviour

1. **Idle.** The enemy walks its route and checks its senses 10 times per second.
2. **Search.** It goes to the last known position and searches for 12 seconds.
3. **Attack.** It pursues the player until it loses them for 5 seconds.
4. **Retreat.** A guard falls back once wounded, and a feeler swims away from the bell.

Paths are built through NavigationServer3D. Each water state has its own navigation mesh, baked in advance.

### Line data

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

The sample line means “The bell is old. Old things talk by themselves.” Recordings are OGG Vorbis, mono, 48 kHz.

### Saving

The game writes JSON to `user://save.json` at every checkpoint. The file holds the format version, stage, water state, equipment, lines heard and the player’s choice. A corrupted file does not stop the game: it offers to restart the level.

### Frame budget

A frame has 16.6 ms, and these limits leave about 3 ms spare.

| Part | Limit |
| --- | --- |
| Graphics | 9 ms |
| Crowd and enemies | 2.5 ms |
| Physics and navigation | 1.5 ms |
| Other logic | 0.6 ms |

### Tests and build

- Tests run without a window through `godot --headless`.
- One test checks that every zone has an exit in every water state.
- One test checks `lines.json` against the recordings present.
- The build is exported as an `.app`. Local signing is enough for one’s own Mac, while distribution needs Apple notarization.

## Voice-over

Every line on the level is voiced in Ukrainian: the conversations of the five named characters and 20 resident rumours.

- **Voices.** Each of the five characters has their own voice, and the rumours are shared among four resident voices.
- **Space.** A voice comes from where the character stands and echoes more in the hall than in the narrow passages.
- **Bell.** While it rings, residents fall silent and resume the line afterwards.
- **Subtitles.** They are on by default and can be turned off in the settings.
- **VoicePlayer module.** It plays a line by its identifier, shows the subtitle and never lets two story lines sound at once. If a recording does not exist yet, the game shows text only.

## Development order and definition of done

Each stage ends with a build that can be launched and played through.

**Stage 0, technical probe.** One hall with water, six shadow-casting lamps and 30 moving figures must run at 60 frames per second on a MacBook M1. The agent captures the scene from five fixed viewpoints, compares the shots with the station description and fixes the differences. If the probe misses the required speed or mood, the engine choice is reviewed.

1. **Grey box.** Seven zones of simple blocks, the heroine’s movement and three water states.
2. **Danger.** Lamp, sound, harpoon gun, feelers and guards.
3. **Station life.** Residents, schedule, conversations with draft voice-over, trade.
4. **Story.** Five stages, the choice and two endings.
5. **Atmosphere.** Materials, light, sound, final voice-over, optimisation.

The level is done when every condition is met:

- [ ] A new player finishes the level in 15–20 minutes without outside help.
- [ ] Both endings are reachable, and their consequences are visible in the hall.
- [ ] The level can be completed without a single kill.
- [ ] A water change never traps the player without an exit.
- [ ] The frame rate stays at 60 or above with 30 residents in the hall.
- [ ] An automated test passes through every stage without errors.
- [ ] Every line has a recording and a subtitle that match.

## Decisions made

- All lines are voiced.
- This version runs on Mac only.
- Engine: Godot 4 with GDScript. Models: Blender scripts. Development: Claude Code with Opus 5.6.
