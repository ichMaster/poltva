# The people of the teaser

`figure.tscn` is one person, with the class `TeaserFigure`. It faces -Z and stands with the feet on its origin. Models come from `tools/blender/teaser/people/`:

```
blender --background --python-exit-code 1 --python tools/blender/teaser/people/build.py            # everything
blender --background --python-exit-code 1 --python tools/blender/teaser/people/build.py -- moves   # only the clips; also "things" (lantern and bundles), or the name of a person
godot --headless --path . --import                                                                  # afterwards
```

## Use

```gdscript
var her: TeaserFigure = FIGURE.instantiate()
her.who = &"myroslava"          # or resident_1 … resident_12, child_1 (6 years) … child_3 (12 years), old_woman
her.number = 7                  # people with the same looks differ by it: coat, skin, eyes, hair, bundle; -1 is the usual look of this person
add_child(her)                  # from here on the functions below work
her.carry(&"lamp")              # lamp (only she: in the left hand, otherwise it hangs on her belt), lantern, bundle, none
her.has_gun = true              # only she: the harpoon gun on her back
her.set_light(0.6)              # the strength of the lamp or the lantern, 0 to 1
her.walk_along(way, &"walk", 0.0, 1.3)
```

| Function | What it does |
| --- | --- |
| `play(clip, speed, from)` | A clip on the spot, from this second of it on. The movement before fades out in 0.25 s |
| `walk_along(way, clip, from_m, metres_per_s)` | Goes along a Path3D. The clip runs as fast as the feet need to stand still, and feet find the ground on slopes and stairs. `aside_m` shifts somebody to the right of the way, so that a crowd can share it |
| `speed_of(clip)`, `length_of(clip)` | The speed at which the clip looks as it was made, and its seconds |
| `look_at_point(place, weight)` | Head and neck, and the chest a little if the place is far to the side |
| `hold_hand_of(other)` | The left hand of a child stays in the right hand of the other |
| `touch(place, normal, weight)` | The right hand lies on a surface, for `slide_hand`: give the place in every picture |
| `feel(what, share)` | The face: `fear`, `smile` or `none`. `run_scared` brings fear by itself |
| `open_mouth(share)`, `soak(share, up_to_m)` | Calling and hard breath; wet clothes up to a height |
| `nod()` | One nod, added to any clip |
| `place_of(bone)`, `get_lamp()` | Places in the world |
| `advance(delta)` | Lets time pass without the scene tree, after `set_process(false)` |

## Clips

Those of the game: `walk`, `stroll`, `idle`, `hurry`, `back_away`, `help`, `climb`, `climb_upright`, `sit`, `huddle`, `huddle_talk`, `eat`, `work_table`, `work_low`, `trade`, `talk`, `look`, `hold_off`, `reach_out`. The seat of `sit`, `eat` and `start_up` is 0.42 m high and its middle 0.42 m behind the origin.

| New clip | Seconds | Metres per second | What one sees |
| --- | --- | --- | --- |
| `run` | 0.64 | 3.75 | An even run |
| `run_scared` | 4.8 | 3.83 | Leaning ahead, a look back over the left shoulder from 1.2 to 2.3 s, a stumble at 3.2 s. Give everybody another `from` |
| `run_holding_hand`, `run_led` | 1.86 | 3.32 | She ahead with the child at her right hand; the child looks back over the right shoulder from 0.7 to 1.5 s |
| `leap` | 1.6 | 4.3 | Two steps, off at 0.56 s, down at 1.10 s, and on. It begins and ends as `run` begins |
| `wade` | 1.5 | 0.65 | Through water up to the knees |
| `slide_hand` | 4.05 | 0.68 | A slow walk, the right hand on a pipe or a wall |
| `crank_lamp` | 4.0 | – | She holds the lamp before her chest and turns the crank, two turns a second |
| `lift_lamp` | 1.6 | – | Once, after `crank_lamp`: lets go of the crank, lifts the lamp, looks ahead |
| `look_up` | 6.0 | – | Looks up and about |
| `start_up` | 1.5 | – | Once: jumps up from a seat |

A child that is led runs with the same time as she does, 0.38 m to her right and 0.42 m behind her:

```gdscript
her.walk_along(way, &"run_holding_hand", 2.0, 3.3)
child.aside_m = 0.38
child.walk_along(way, &"run_led", 2.0 - 0.42, 3.3)
child.hold_hand_of(her)
```

## Looks

- Myroslava is made to be seen from behind and from the side of the back. Her head has a face only so that it does not look broken when it is turned away: never show it. Nose and lips come into sight when the camera stands about 50 degrees or more beside the line straight behind her, or less if she turns her head to it. Her sleeves and gloves hold from half a metre on, her bare fingers from about 0.8 m.
- Hair, scarves, shawls, skirts and coats lag behind when somebody runs or turns. This comes from `sway` in `teaser_figure.gd` and from how loose each point hangs, which the scripts in Blender store in the second UV. Its other number says how much further away legs below a coat and a dress below an apron are drawn, so that a knee does not come through the cloth, see `figure_cloth.gdshader`.
- The left glove, fingers, forearm and boot of Myroslava are the right ones mirrored when the model is loaded.
- Faces have three other shapes: `mouth`, `fear` and `smile`, see `tools/blender/teaser/people/expressions.py`.

## Stills

```
godot --path . --rendering-method forward_plus --script res://teaser/people/stills/people_stills.gd -- plan.json
```

A plan is a JSON file with `folder`, `size` and `shots`. A shot has a `name`, `eye`, `to`, `fov`, `lamps`, `times` in seconds (several make a strip with `columns`), and `people` with `who`, `clip`, `at`, `turn`, `carry`, `light`, `look`, `touch`, `holds`. `crowd` with `who`, `count`, `wide` and `start` adds people who flee, and the tool prints how long all of them take in a picture.
