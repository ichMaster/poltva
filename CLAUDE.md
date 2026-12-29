# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Current state

Poltva is an original first-person 3D shooter set in an inhabited storm drain under Lviv, built in Godot 4 for macOS. Its first level is Dry Ford. The repository holds the design documents and the result of seven phases. Phase 0 is a technical probe: the main hall with its water, lamps and 30 walking people, and the tools that measure it. Phase 1 is a grey box of the whole level: seven zones joined into a loop, the player, three water states with their routes, and navigation. Phase 2 adds danger: the player's lamp, harpoon gun and wrench, noises and generated sounds, hits and checkpoints, four feelers and three guards. Phase 3 gives the station its life: thirty residents with a daily routine who react to the weapon, the bell and the rising water, five named characters, spoken lines with subtitles, rumours, trade for matches, and the guard's question at the footbridge. Phase 4 tells the story in five stages, from the first task through the choice at the gates to one of two endings, and adds saved games, the main menu, the pause menu, the settings and the credits. The voices are recordings made with ElevenLabs from eleven voices designed for the game. Phase 5 gives everything its final look and sound: models and surfaces of all zones, people and enemies, light, water, echo, sounds, music, an introduction and an explanation at the end. At the owner's request it also changes the game: feelers that attack, more use of the harpoon, a dark waterworks to search before the sluice hall, another last choice, Sych the seller of maps, and keys for the settings during the game. Phase 6 adds English as a second language beside Ukrainian: every text, all 358 lines with recordings (Yurchyk, Sych and the four residents have a Ukrainian accent on purpose; Myroslava, Hnat, Ostap, Teofila and the guard, who talk at length, have none), and the choice of the language in the main menu and the settings. The status of each phase is in `specification/Roadmap.md`.

## Documents

The design lives in `specification/`, in English. These five files are the maintained source of truth. Read the relevant one before changing code or design, and update it when a decision changes:

| File | Covers |
| --- | --- |
| `Vision.md` | What the game is, pillars, tone, scope, non-goals, decisions made |
| `Design.md` | Station, zones, water states, characters, story, mechanics, balance values |
| `UX.md` | Player experience: pacing, onboarding, on-screen information, controls, voice and subtitles, menus |
| `Architecture.md` | Engine setup, modules, signal contract, data formats, budgets, tests, build |
| `Roadmap.md` | Development phases with acceptance criteria, status, definition of done, risks |

- Items marked *(proposed)* await the owner's review. When the owner approves or changes one, update the text and remove the mark. Design.md, UX.md and Architecture.md end with open questions.
- `specification/concept/` holds the original concept, which the five files were drawn from. It is kept for reference, is not updated, and gives way to the five files where they differ:
  - `specification/concept/Poltva Dry Ford level specification.md` is the original combined specification in English.
  - `specification/concept/Полтва специфікація рівня «Сухий Брід».md` is its Ukrainian version, which is no longer maintained: do not update it or sync it with anything.
- When code and documents disagree, ask which one should change.

## Working by phases

Development goes phase by phase through `Roadmap.md`, with the `run-phase` skill (`/run-phase 0`). It commits on its own and pushes only after the owner says the phase is validated. It splits the work among as many parallel agents as the files allow. Each phase leaves `phases/phase-N/plan.md` and `decisions.md` in English and `phases/phase-N/validation.md` in Ukrainian. The validation files are the one exception to English documents.

"Phase" means a step of development, 0 to 6. "Stage" means a part of the story, 1 to 5.

## Toolchain

- Godot 4.7 (4.7.2 is installed at `/opt/homebrew/bin/godot`), Mobile renderer, GDScript with strict typing. The Mobile renderer lights a mesh with at most 8 omni lights.
- Target: macOS on Apple Silicon (arm64), 60 fps at 1920 × 1080 on a MacBook M1. There is also a build for Windows (x86_64, Vulkan), which can only be made and not tried here.
- Models: Python scripts run in Blender, exported to glTF. Blender 5.3.1 is installed at `/opt/homebrew/bin/blender`.

## Commands

```
tools/test.sh                          # all tests, without a window
tools/test.sh water_system             # one file, tests/test_water_system.gd
tools/test.sh water_system redirect    # the tests of that file with "redirect" in the name
godot --path .                         # run the app: the main menu, then the game; saves to user://save.json
godot --path . -- --game               # a new game without the menu, which is not saved
godot --path . -- --game --english     # the same in English, without changing the settings
godot --path . -- --debug-keys         # with keys for checking: F1-F3 water, F4 the dam cracks, Shift+1...7 zones, B bell, H hides the help
                                       # also together with --game, and in the build: open build/Poltva.app --args --debug-keys
godot --path . -- --probe              # the level with a free camera and no player
tools/build.sh                         # build/Poltva.app; opens a window to compile the shaders; --without-music in a clone that has none
tools/make_installers.sh               # build/installers/: a disk image for macOS and an installer for Windows; --mac, --windows; needs NSIS
tools/make_icon.sh                     # the icon of the app again, tools/icon/
tools/make_menu_picture.sh             # the picture of the hall behind the menu again, after a change of the look
tools/make_teaser.sh                   # the teaser, build/teaser/Poltva-teaser.mp4; --upright for TikTok and Instagram, --draft, --stills, --shot <name>, see teaser/README.md
tools/build_models.sh                  # rebuild models/*.glb from tools/blender/
tools/make_textures.sh [name]          # the textures of the surfaces and of the water again
tools/make_sounds.sh [name]            # generate audio/effects/*.wav again from tools/sounds/
tools/make_voices.sh [id]              # record the lines whose text has changed, needs a key, see tools/voices/README.md; --check, --draft
tools/make_voices.sh --english [id]    # the same for the English recordings; a new English word of a speaker with an accent needs a row in tools/voices/sounds_en.txt
tools/make_music.sh --check            # measures the music; --ask and --finish make it again, see tools/music/README.md
tools/measure_echo.sh [folder]         # the echo of each zone as a table; with a folder also curves and WAV files
tools/bake_navigation.sh               # bake level/navigation/ again; --check only tells whether it is old
tools/capture.sh <folder> working,drought,surge   # pictures from the five viewpoints
tools/capture_texts.sh <folder>        # pictures of every text in both languages and three sizes, and what is cut off or covered; about a minute
tools/measure.sh                       # late pictures, GPU, memory and loading of the build: two runs of 60 s
tools/measure.sh --first-start         # the same with empty shader caches
tools/measure.sh --zones               # late pictures and GPU in every zone, two runs, about 8 minutes
tools/measure.sh --zones 5,6           # only these zones, for a quick look; does not count
tools/measure.sh --walk                # the camera runs through all zones: stutter, and where the longest frames are
tools/measure.sh --soak 5 [--debug]    # criterion C-3: no errors or warnings in the log
tools/measure.sh --frames --seconds 20 # only the run in a window, for a quick look; does not count
```

Tests use GUT 9.7.1 in `addons/gut`. Measure with the screen unlocked and no other work running on the machine: other programs on the GPU make the result worse. Godot has no GPU times on Metal, so `tools/measure.sh` takes them from a small library that it compiles and loads into the app.

## Rules every change must keep

Details are in `specification/Architecture.md` and `specification/Design.md`.

- WaterSystem is the only owner of the water level; nothing else stores or computes the water height.
- Modules talk through signals and never call each other directly. The signal contract in Architecture.md is the interface between them.
- Gameplay numbers come from `data/balance.tres`, lines from `data/lines.json` and conversations from `data/talks.json`; code holds no tuning literals.
- Every text exists in Ukrainian and in English: those of the screen under a key in `texts/uk.po` and `texts/en.po`, lines in `text_uk` and `text_en`. Scripts and scenes hold keys, not texts.
- Models are rebuilt from their Blender scripts; exported glTF is never edited by hand.
- After a change of colliders, rungs, links or markers the navigation is baked again; a test fails if it is older than the level.
- Every fight can be avoided, and a water change never traps the player without an exit.
- Code stays within the frame budget in Architecture.md. Phase 0 of the Roadmap must pass before later phases start.
