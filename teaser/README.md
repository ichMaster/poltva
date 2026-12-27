# The teaser

A film of about one minute, made with the engine and the scripts of the game. The sound is the first verse and the chorus of «Тихо, Полтво». It shows another underground world than the level of the game: Myroslava wanders through long tunnels, people live there, and then they flee from a flood, and so does she.

What it must not show: any place, prop arrangement or scene of the game, the name «Сухий Брід», the feelers or any other sign of what lives in the water. The only text in the pictures themselves is the title «ПОЛТВА» at the end; the English texts lie over them, see [The texts](#the-texts). The face of Myroslava is never seen, in no shot and in no picture: not from the front, not in profile, not in a reflection. The one exception is the last shot: there the owner wants their own poster, on which she turns her head. The faces of others may be seen. No match is lit anywhere: the lamp of Myroslava has a crank. No daylight, no plants, nothing of the surface: nobody has gone up for 63 years.

## Time

The sound is `audio/music/song.ogg` from 23.95 s (film time 0) to 88.7 s (film time 64.8), with a short fade at both ends: 6.7 s of music alone, the first verse, the chorus, and 6.4 s of music alone again (the owner asked for music before and after the words). The film is 68.4 s long: in its last three and a half seconds the song is over, because its second verse would begin there, and only drops fall. Its half bars are 1.67 s long. The singing begins at film time 6.6, the chorus at 33.3, and the last word ends at 57.7. Cuts lie on this grid.

| Shot | From | To | What one sees |
| --- | --- | --- | --- |
| 01_crank | 0.0 | 6.6 | Black, drops fall. One hears the ratchet of a crank: her lamp is a dynamo lamp, charged by hand. The filament begins to glow, flickers with each turn and grows brighter. Out of the dark come only her hands in the knitted gloves turning the crank, her sleeves and the lamp, then the first brick. When she lifts the lamp we are behind her: her back and her hair against the light. She goes into the dark |
| 02_long_tunnel | 6.6 | 13.3 | A very long brick tunnel, she from behind, small, ankle-deep in water, the light of her lamp ahead of her on the vault and in the water |
| 03_cistern | 13.3 | 20.0 | A huge half-flooded cistern with rows of columns, as large as a church. She crosses it on a line of planks, so far away that no face can be made out. The camera moves slowly |
| 04_shaft | 20.0 | 23.3 | Straight down a deep round shaft with a spiral stair. Her light goes round and down |
| 05_shadow | 23.3 | 26.7 | A narrow passage with pipes. The lamp stands or is held low, and her shadow goes huge over the wall and the pipes while her gloved hand slides along a pipe. At the end she passes the camera, and one sees her back going away |
| 06_tram | 26.7 | 33.3 | An old tram of Lviv stands in a tunnel since the war. People live in it: warm windows, laundry, a stove pipe. She walks past, seen from behind. Somebody who faces the camera nods to her |
| 07_town | 33.3 | 40.0 | A town around a round reservoir: terraces, stairs, plank bridges, boats with lanterns, dozens of people at their work. Peaceful |
| 08_rings | 40.0 | 43.4 | An old woman and a child at the edge of the water. Rings run over it, dust falls, the lanterns begin to swing. All look the same way |
| 09_wave | 43.4 | 46.7 | A dark tunnel. Water comes round the bend, fills it and rushes toward the camera |
| 10_flight | 46.7 | 50.0 | People run over bridges and stairs with lanterns in their hands, while the water breaks into the town below them |
| 11_run | 50.0 | 53.4 | The camera runs behind Myroslava, who has a child at her hand. The water overtakes the camera from behind and reaches for their heels. The child may look back, she does not |
| 12_bridge | 53.4 | 56.4 | From behind and a little above: a plank bridge breaks under the water behind them. She pushes the child ahead and leaps away from the camera |
| 13_black | 56.4 | 56.9 | Black, for half a second. Only the voice |
| 14_title | 56.9 | 68.4 | The poster of the game, `menu/poster.jpg`, as high as the screen and without black bars, stands at the right side. It rules the picture up to an old sluice at its left and passes softly into it. The leaf of the sluice carries the title «ПОЛТВА» in straight cast letters of rusty iron. A lantern hangs over it. The picture stands still. The lamps flicker twice and go out at 63.2, and in the dark the names of the authors stand alone |

## The upright film

`tools/make_teaser.sh --upright` renders the same film for TikTok and Instagram: 1080 × 1920, `build/teaser/Poltva-teaser-upright.mp4`, one file for both. It has no black bars, and its sound is the same. The file stays below 70 MB, because TikTok on Android has taken no more than 72.

It is not cut out of the wide film, where a third of the width would be left and the rest enlarged, but rendered from the same places. In `teaser/film/film.plan` every shot has `upright`: `wider` says how much wider the camera looks than in the wide film, `middle` what is in the middle at which time (the place in the wide picture, from -0.5 at its left edge to 0.5 at its right one; where a shot has a cut, it changes exactly there), and `lower` by which share of the height it looks down. The camera stands where it stands in the wide film, so her face is not seen here either. In shot 14 the sluice with the title is over the poster instead of beside it. The title and her face stay clear of the upper 220 pixels and the lower 450, where the apps put their own signs.

## The texts

The owner wants short texts in English over both films: what the game is, what the Poltva is, in which world it is set, how it was made, and the two authors at the end. The owner approved the wording line by line.

1. `teaser/film/texts.plan` holds them with their times in the film. `large` and `small` are the two lines of a text, `|` is where an upright picture breaks a line. A text stands for about four to five and a half seconds: with three seconds the owner could not read them. So they go on over the cuts, and nearly the whole film has one. `place` is only for the last two: `title` stands beside the title on the sluice, `middle` alone in the dark.
2. `teaser/film/texts.gd` writes them as a film with a transparent ground, and `tools/make_teaser.sh` lays it over the finished shots. So a new text needs no shot again: with the shots in `TEASER_WORK` it takes a few minutes for each film.
3. The face is Futura, which comes with macOS and is not in the repository. The large line is ivory, the small one has the brass of the lamps. The ground under a text gets dark softly, so that it can be read before bright walls. A text grows by 2 % while it stands, except in the last shot, where nothing moves.
4. In the wide film all texts begin 170 pixels from the left edge, above the black bar, on one line with the title on the sluice. In the upright one they stand in the middle, above the lower 450 pixels. «POLTVA, the underground river» explains the Ukrainian title in English while the lamp burns: under the title in the wide film, beside the figure in the upright one. The two authors come when the light has gone out, in the wide film at the same place, in the upright one in the middle of the black picture.
5. «145,000 lines of code» are the lines that are not empty in the scripts, shaders and tools of the repository without `addons/`, counted on Dec 27, 2026. The four days are Dec 24 to 27.

## Parts and who builds them

Everything is in `teaser/`, which is not exported into the app. Models come from Blender scripts in `tools/blender/teaser/`, exported to `teaser/models/`. Materials of the game may be used, its places may not.

1. **Sets**, `teaser/sets/<shot>.tscn`: the place of a shot with its lamps, without people. The root is a Node3D. Inside it are
   - `Cameras/From` and `Cameras/To`, Marker3D: a proposal for the way of the camera (looking along -Z of the marker);
   - `Ways/<Name>`, Path3D: where people walk or run, with the floor as the height;
   - `Places/<Name>`, Marker3D: where somebody stands, sits or works;
   - `Water`, Node3D: the height and the middle of the surface, with the metadata `size` (Vector2). The set brings the still water; the flood is not its business.
   Shot 10 uses the set of shot 07, shot 11 the one of 02 or its own, shot 12 its own.
2. **People**, `teaser/people/`: `TeaserFigure` (class, `teaser_figure.gd`), one person with
   - `var who: StringName` — `myroslava`, `child_1` to `child_3`, `resident_1` to `resident_12`, `old_woman`;
   - `func play(clip: StringName, speed: float = 1.0, from: float = 0.0) -> void`;
   - `func walk_along(way: Path3D, clip: StringName, from_m: float, metres_per_s: float) -> void`: goes along the way, the feet do not slide;
   - `func look_at_point(place: Vector3, weight: float) -> void`: head only;
   - `func carry(thing: StringName) -> void` — `lamp`, `lantern`, `bundle`, `none`.
   `teaser/people/figure.tscn` is the scene. Clips are those of the game (`walk`, `stroll`, `idle`, `sit`, `talk`, `look`, `work_table`, `work_low`, `climb`, `eat` …) and new ones: `run`, `run_scared`, `run_holding_hand` (she) and `run_led` (the child), `leap`, `wade`, `crank_lamp`, `start_up` (jumps up from sitting), `look_up`.
3. **Flood and film**, `teaser/film/`: `flood.gd` with the moving water, foam, spray and mist; `shots/<shot>.tscn` with camera, people and flood of each shot; `film.gd`, `film.tscn` and `film.plan` play them in the order of the table; `tools/make_teaser.sh` renders the film and puts sound and picture together in `build/teaser/Poltva-teaser.mp4`.

## The title

The title is part of the set of shot 14, `tools/blender/teaser/set_14_title.py`: a plate on the leaf of a sluice with cast letters on it, made in the way of the plate of the old sluice in the game (`tools/blender/old_sluice.py`). It uses no font; the letters are lines in a table of that script. The iron is `teaser/materials/gate.tres`, and that of the letters, which is a little paler, `gate_letters.tres`.

The poster lies flat over the picture, so that its colours stay as they are. `teaser/film/poster.gdshader` lets it pass into the sluice over a wide way. For that the left side of the poster, where only the tunnel is, is drawn out a little.

## The flood

The water of shots 09 to 12 is simulated once in Blender and kept as one file for each picture in `build/teaser/flood/<place>/`, which is not in the repository. `tools/make_teaser.sh` makes what is missing, `tools/make_teaser.sh --flood 10_flight` makes one place again.

| Place | Shot | Time on a MacBook M1 Pro | Size |
| --- | --- | --- | --- |
| `09_wave` | 09, first half: round the bend | 45 min | 150 MB |
| `09_front` | 09, second half: to the camera | 25 min | 240 MB |
| `10_flight` | 10: out of the tunnel into the reservoir | 25 min | 260 MB |
| `11_run` | 11: past the camera | 35 min | 220 MB |
| `12_bridge` | 12: out of the mouth, against the wall of the gate | 20 min | 270 MB |

1. `tools/blender/teaser/flood.py` begins, `flood_places.py` holds the shapes of the places, `flood_solver.py` runs the solver of Blender and writes the frames, `flood_air.py` smooths the surface once (the solver leaves it rough by about a cell, which looks like crumpled paper), counts thin arms of water as foam, and adds drops and mist. Only `flood_air.py` can be run again on frames that are there, in one to two minutes. While the solver works it needs up to 1 GB more for a place; it deletes that itself.
2. `teaser/film/flood.gd` shows a moment between two frames: all corners go on with their velocity. The time of the water comes from the time of the film, so every run gives the same picture. `flood_water.gdshader` draws one dark mass with dull foam. What is white in the picture are the drops and the clouds, `flood_drops.gdshader` and `flood_mist.gdshader`. Where the foam is dense, the exposures of a picture leave out other points of the surface, so torn crests are half transparent.
3. The film prints for each shot from which side one sees Myroslava: 180 degrees are from behind. Below about 130 degrees her cheek comes into sight, which must not be; the poster in shot 14 is a picture and is not counted. In shot 04 the angle is smaller because the camera looks down on her head.
4. With `--heads` the film writes for every picture where her head is, so that one can cut it out and look at it.
5. Godot may lose the GPU (`timeout waiting for fence`): when other programs keep it busy, and in the town when more than about sixty bodies are drawn at once, which gives a page fault of the GPU. So the town shots draw only people in or near the picture. Every shot is written in pieces of a second, and `tools/make_teaser.sh` starts the engine again behind the last whole piece. A picture that is much darker or brighter than the one before is rendered a second time, and the log says so (`again:`).
6. `teaser/film/film.plan` is JSON with another ending, because `tests/test_project.gd` wants every `.json` outside `tools/` in the app.
