# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Current state

The repository holds no code yet, only the design documents of Dry Ford, the first level of Poltva: an original first-person 3D shooter set in an inhabited storm drain under Lviv, built in Godot 4 for macOS.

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

"Phase" means a step of development, 0 to 5. "Stage" means a part of the story, 1 to 5.

## Toolchain

- Godot 4.7 (4.7.2 is installed at `/opt/homebrew/bin/godot`), Forward+ renderer, GDScript with strict typing.
- Target: macOS on Apple Silicon (arm64), 60 fps at 1920 × 1080 on a MacBook M1.
- Models: Python scripts run in Blender, exported to glTF. Blender 5.3.1 is installed at `/opt/homebrew/bin/blender`.

## Commands

`project.godot`, a test framework and export presets do not exist yet. The specification fixes only that tests run without a window through `godot --headless`. Once the framework and presets are chosen, replace this section with the exact commands, including how to run a single test.

Standard Godot CLI calls that apply once `project.godot` exists:

```
godot --headless --path . --import        # import assets, then quit
godot --path .                            # run the game
godot --headless --path . --export-release "<preset>" build/Poltva.app
```

## Rules every change must keep

Details are in `specification/Architecture.md` and `specification/Design.md`.

- WaterSystem is the only owner of the water level; nothing else stores or computes the water height.
- Modules talk through signals and never call each other directly. The signal contract in Architecture.md is the interface between them.
- Gameplay numbers come from `data/balance.tres` and lines from `data/lines.json`; code holds no tuning literals.
- Models are rebuilt from their Blender scripts; exported glTF is never edited by hand.
- Every fight can be avoided, and a water change never traps the player without an exit.
- Code stays within the frame budget in Architecture.md. Phase 0 of the Roadmap must pass before later phases start.
