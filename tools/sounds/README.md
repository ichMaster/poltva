# Sounds

Every sound in `audio/effects/` is computed by the Python scripts in this folder. There are no recordings and no material from others. To change a sound, change its function and build it again; the WAV files are never edited by hand.

```
tools/make_sounds.sh              # all sounds, under a minute, and their import
tools/make_sounds.sh bell stove   # only these
```

The scripts run in the Python of Blender, which has numpy. The random numbers have fixed seeds, one per file, so two runs give identical files.

| File | Holds |
| --- | --- |
| `build_all.py` | The table of all sounds: function, number of variants, loudness. Writes the files |
| `synth.py` | The parts: filters, ringing bodies, bubbles, noises, the answer of a brick vault, loudness, WAV |
| `body.py` | Steps, swimming, landing, breath, pain |
| `equipment.py` | Lamp, harpoon gun, wrench, pickup |
| `creatures.py` | Feeler and guard |
| `places.py` | Bell and stove |
| `story.py` | What breaks, shuts and is pulled in the story, the last line on the wall, the menu |

The game gets a sound with `Sounds.of(&"name")` from `audio/sounds.gd`.

## Names

A number is the count of variants: files `<name>_1.wav`, `<name>_2.wav` and so on. Names without one have a single file. "Loop" goes on until it is stopped.

- **Steps:** `step_stone` 5, `step_wood` 5, `step_metal` 5, `step_soft` 5, `step_water` 5, `swim` 3, `land` 3
- **Lamp:** `lamp_click` 2, `crank` loop
- **Gun:** `gun_draw`, `gun_holster`, `gun_shot` 2, `gun_reload`, `gun_empty` 2, `gun_misfire` 2, `gun_drip` 4, `gun_dry`, `harpoon_wall` 3, `harpoon_body` 2, `pickup` 2
- **Wrench:** `wrench_swing` 3, `wrench_wall` 3, `wrench_body` 2
- **Her body:** `hurt` 3, `breath_strained` loop, `breath_gasp` 2
- **Level:** `bell`, `stove` loop
- **Story:** `dam_crack`, `dam_flood` loop, `gates_jam`, `gates_shut`, `gangway_break`, `tier_break`, `cable_pull`, `chalk_line`
- **Menu:** `menu_move`, `menu_choose`
- **Feeler:** `feeler_idle` loop, `feeler_alert` 2, `feeler_strike` 3, `feeler_hurt` 2, `feeler_die`
- **Guard:** `guard_alert` 3, `guard_strike` 3, `guard_hurt` 3

Moments inside a sound that a movement can follow, in seconds:

- `bell`: the clapper hits at 0, 1.50, 3.04 and 4.62. It is loud for 6 seconds and gone after 12, but the level fades it out when the ring ends for the game, after `bell_mask_s`.
- `gun_reload`: the harpoon slides in from 0.24 to 0.77, the pump goes from 1.06 to 1.46 and from 1.62 to 2.02, the valve closes at 2.31.
- `wrench_swing`: fastest at about 0.21. `guard_strike`: at about 0.23. `feeler_strike`: the whisker hits the water at about 0.13.
- `dam_crack`: the crack at 0, smaller ones until 1.0. Stones fall into the water at 1.12, 1.55, 2.02 and 2.38.
- `gates_jam`: the wheel gives a little from 0.07 and stops dead at 0.49.
- `gates_shut`: the leaves are down at 0.72, 1.27 and 1.88, each after 0.6 seconds of running.
- `gangway_break`: creaks from 0, the wood breaks from 0.34 to 1.3 and most of all at 0.63, the cable snaps at 1.16, planks fall into the water at 1.42, 1.63, 1.94 and 2.22.
- `tier_break`: creaks from 0, the chains go from 1.38 to 1.70, the floor hits the water at 2.05, its other end at 2.32.
- `cable_pull`: the rope runs from 0.04, tightens from 0.34 and is tight at 0.62.
- `chalk_line`: the chalk touches the wall at 0.04, runs evenly from 0.2 to 1.6 and is taken off at 1.88.

## Sounds and voices

People speak while the dam breaks, the water runs and the gates shut. A voice has -18 dB in its loud parts. What is louder than that in `story.py` is short, and what lasts lies mostly below 700 Hz, where a voice needs little. `tests/test_sounds.gd` compares the sounds with the recordings of Ostap.

## Adding a sound

1. Write a function that gets a random generator and the number of the variant and returns samples, and add it to the table in `build_all.py`.
2. Run `tools/make_sounds.sh <name>`. It also writes the `.import` file, which is committed with the WAV. It turns off the compression, which would add noise.
3. Add the name to the list here and in `tests/test_sounds.gd`.

A loop is built on a ring (`Track(length, loop=True)`, `filtered(..., loop=True)`), so its ends fit. The loop points are in the WAV file itself.
