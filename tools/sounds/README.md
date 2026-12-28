# Sounds

Every sound in `audio/effects/` is computed by the Python scripts in this folder. There is no material from others, and no recordings but one exception: the murmur of the whispers is made from the voices of the game, see `whispers.py`. To change a sound, change its function and build it again; the WAV files are never edited by hand.

```
tools/make_sounds.sh              # all sounds, under a minute, and their import
tools/make_sounds.sh bell stove   # only these
```

The scripts run in the Python of Blender, which has numpy. The random numbers have fixed seeds, one per file, so two runs give identical files.

| File | Holds |
| --- | --- |
| `build_all.py` | The table of all sounds: function, number of variants, loudness. Writes the files |
| `synth.py` | The parts: filters, ringing bodies, rough contacts, voices, bubbles, noises, the answer of a vault far away, loudness, WAV |
| `body.py` | Steps, swimming, landing, creaking boards, breath and pain of the heroine and of the guards |
| `equipment.py` | Lamp, harpoon gun, wrench, pickup |
| `creatures.py` | Feeler and guard |
| `places.py` | Bell and stove |
| `story.py` | What breaks, shuts and is pulled in the story, the last line on the wall, the menu |
| `ambience.py` | What is heard all the time: water, drops, rain, wind, the crowd, wood and chains |
| `whispers.py` | The murmur of many whispering people, from the rumours in `audio/voice/`. Build it again after these have been recorded anew |
| `works.py` | What slides, turns, is wound and lands in the level: gates, doors, winches, lids, the ferry. Lamps that fail, the map, matches |
| `echo_meter.gd`, `measure_echo.gd` | Measure the echo of each zone; run by `tools/measure_echo.sh` |

The game gets a sound with `Sounds.of(&"name")` from `audio/sounds.gd`. The things of the level that have no player of their own are played by `level/level_sounds.gd`.

## How a sound is made

- **Something hits something.** A force, `knock()` or `rough()`, goes through a ringing body, `ringing()`. How long the two touch decides how bright the sound is.
- **A body** is a list of partials. Things with a simple form have `rod()` and `plate()`. A floor, a wall or a frame has `modes()`, some dozens of partials by chance: a few clean ones would sound like an instrument. What always stands in the level gets its partials once, at the top of the file, so all its sounds belong together.
- **Something rubs, rolls or drags.** The force is `contacts()`, thousands of small knocks a second that follow the movement, and it goes through the same body. Noise beside a ringing body sounds like two things.
- **Wood that creaks** sticks and slips: `creak()` in `body.py`.
- **A person** has pulses from the throat, `throat()`, that go through a mouth that moves, `spoken()`. Nobody says a word in these sounds.
- **Water** is made of bubbles.
- **No sound has a room in it**, except what `ambience.py` sends from far away: calls, hammers, chains, pots. The bus `World` gives everything the echo of the zone in which the player is (`level/zone_echo.gd`), and an echo in the file would be heard as a second one. A sound ends when the thing itself is silent.

## Names

A number is the count of variants: files `<name>_1.wav`, `<name>_2.wav` and so on. Names without one have a single file. "Loop" goes on until it is stopped.

- **Steps:** `step_stone` 5, `step_wood` 5, `step_metal` 5, `step_soft` 5, `step_water` 5, `swim` 3, `land` 3
- **Lamp:** `lamp_click` 2, `crank` loop
- **Gun:** `gun_draw`, `gun_holster`, `gun_shot` 2, `gun_reload`, `gun_empty` 2, `gun_misfire` 2, `gun_drip` 4, `gun_dry`, `harpoon_wall` 3, `harpoon_iron` 2, `harpoon_water` 2, `harpoon_body` 2, `harpoon_out`, `pickup` 2
- **Wrench:** `wrench_swing` 3, `wrench_wall` 3, `wrench_body` 2
- **Her body:** `hurt` 3, `breath_strained` loop, `breath_gasp` 2
- **Level:** `bell`, `stove` loop, `outlet_draw` loop (the canal in the bars of its outlet; `level/outlet_sound.tscn` plays it at half its speed)
- **Doors:** `bars_slide`, `bars_stop`, `door_open`
- **Lowest tier:** `winch` loop, `tier_lifts`, `tier_land`, `lid_shut` 2, `lid_open` 2
- **Ferry:** `ferry_start`, `ferry_run` loop, `ferry_land`
- **Ways and lamps:** `crawl` 2, `gangway_creak` 3, `lamp_crackle` 3, `lamp_out` 2
- **What a harpoon breaks:** `lamp_break` 2, `rope_creak` 2, `load_falls`, `load_splash`
- **In her hands:** `map_unfold`, `map_fold`, `matches_take`, `matches_pay`
- **Story:** `dam_crack`, `dam_flood` loop, `gates_jam`, `overflow` loop, `wheel_rusted`, `sluice_turn`, `sluice_groan`, `wheel_rattle`, `gangway_break`, `tier_break`, `hut_break`, `walkway_collapse`, `brickwork_break` 3, `bricks_land` 3, `bricks_sink` 2, `cable_pull`, `chalk_line`
- **Menu:** `menu_move`, `menu_choose`
- **Feeler:** `feeler_idle` loop, `feeler_alert` 2, `feeler_hiss` 2, `feeler_strike` 3, `feeler_burst` 2, `feeler_crawl` loop, `feeler_hurt` 2, `feeler_die`
- **Swarm of feelers:** `swarm` loop
- **Guard:** `guard_alert` 3, `guard_strike` 3, `guard_hurt` 3

Moments inside a sound that a movement can follow, in seconds:

- `bell`: the clapper hits at 0, 1.50, 3.04 and 4.62. It is loud for 6 seconds and gone after 11.6, but the level fades it out when the ring ends for the game, after `bell_mask_s`.
- `gun_reload`: the harpoon slides in from 0.17 to 0.52, the pump goes from 0.71 to 0.98 and from 1.09 to 1.36, the valve closes at 1.55.
- `harpoon_out`: the tip grinds from 0 and comes free at 0.24.
- `lamp_break`: the glass bursts at 0, sparks until 0.24, splinters meet the ground from 0.26. `load_falls` and `load_splash` begin with the blow.
- `wrench_swing`: fastest at about 0.21. `guard_strike`: at about 0.23. `feeler_hiss`: ends at 0.70, with the wind-up. `feeler_strike`: begins with the leap, and the whisker comes down at about 0.23. `feeler_burst`: the body falls on the stone at 0.27 or 0.32.
- `dam_crack`: the crack at 0, smaller ones until 1.0. Stones fall into the water at 1.12, 1.55, 2.02 and 2.38.
- `gates_jam`: the wheel gives a little from 0.07 and stops dead at 0.49.
- `sluice_turn`: three jerks of a second each. In each the iron holds until 0.45, gives way, and the wheel stops at 0.96. The pawl falls at 3.05. `old_wheel_turn_s` sets how fast it is played.
- `gangway_break`: creaks from 0, the wood breaks from 0.34 to 1.3 and most of all at 0.63, the cable snaps at 1.16, planks fall into the water at 1.42, 1.63, 1.94 and 2.22.
- `tier_break`: creaks from 0, the chains go from 1.38 to 1.70, the floor hits the water at 2.05, its other end at 2.32.
- `hut_break`: the water strikes at 0, timber breaks from 0.10 to 1.7, the roof comes down at 1.0, boards knock together from 2.0 on.
- `walkway_collapse`: the vault cracks at 0 and 0.21, the masses come down at 0.42, 0.59, 0.78, 1.04 and 1.37, single bricks and stones roll until 3.0.
- `bars_slide`: the lock at 0, then the leaf moves as long as `door_open_s`, fastest in the middle. `bars_stop` begins with the blow.
- `door_open`: the bolt from 0 to 0.1, the leaf slides from 0 to 1.5 (`door_open_s`) and meets the post at 1.5.
- `lid_shut`: begins with the blow. `lid_open`: is lifted from 0 and leans against the rail at 0.80.
- `tier_lifts`: the ropes tighten at 0.03, 0.31 and 0.52. `tier_land` begins with the blow, the other end follows at 0.13.
- `ferry_start`: the rope falls into the boat at 0.44, the push follows at 0.45. `ferry_land` begins with the bump.
- `map_unfold`: the creases open at 0.07, 0.21 and 0.33. `map_fold`: they close at 0.05 and 0.19, then it goes under the coat.
- `cable_pull`: the rope runs from 0.04, tightens from 0.34 and is tight at 0.62.
- `chalk_line`: the chalk touches the wall at 0.04, runs evenly from 0.2 to 1.6 and is taken off at 1.88.

## Sounds and voices

People speak while the dam breaks, the water runs and the old sluice opens. A voice has -18 dB in its loud parts. What is louder than that in `story.py` is short, and what lasts lies mostly below 700 Hz, where a voice needs little. `tests/test_sounds.gd` compares the sounds with the recordings of Ostap.

## Sounds that never stop

The files `ambience_*` belong to `level/ambience.tscn`, which plays them, and are checked by `tests/test_ambience.gd`.

- **Loops:** `ambience_canal`, `ambience_trickle`, `ambience_rush`, `ambience_rain`, `ambience_wind`, `ambience_crowd`, `ambience_whispers`
- **Single sounds:** `ambience_gurgle` 3, `ambience_drop_water` 5, `ambience_drop_stone` 4, `ambience_call` 4, `ambience_cough` 3, `ambience_shuffle` 3, `ambience_creak` 4, `ambience_chain` 3, `ambience_hammer` 2, `ambience_pot` 3, `ambience_paddle` 3

The loops of water, rain, wind and whispers sound too fast and too high in an ordinary player: they are stored that way to take less room, and the scene plays them at 0.28 to 0.71 of their speed. A round then lasts 15 seconds or longer. Several players share one file at different speeds, so what is heard together does not come back.

## Adding a sound

1. Write a function that gets a random generator and the number of the variant and returns samples, and add it to the table in `build_all.py`.
2. Run `tools/make_sounds.sh <name>`. It also writes the `.import` file, which is committed with the WAV. It turns off the compression, which would add noise.
3. Add the name to the list here and in `tests/test_sounds.gd`.

A loop is built on a ring (`Track(length, loop=True)`, `filtered(..., loop=True)`), so its ends fit. The loop points are in the WAV file itself.
