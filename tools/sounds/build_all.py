"""Makes every sound of audio/effects, always the same from fixed seeds:
    tools/make_sounds.sh [name ...]
"""

import pathlib
import sys
import zlib
from typing import Callable, NamedTuple

FOLDER = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(FOLDER))
import numpy as np  # noqa: E402

import body  # noqa: E402
import creatures  # noqa: E402
import equipment  # noqa: E402
import places  # noqa: E402
import story  # noqa: E402
import synth  # noqa: E402

EFFECTS = FOLDER.parents[1] / "audio" / "effects"
HIGHEST_PEAK_DB = -3.0
LOOP = 0
# Godot fills in the rest at the import and then keeps the file. Without this it would compress
# the sounds and add noise to them.
IMPORT = '[remap]\n\nimporter="wav"\n\n[params]\n\ncompress/mode=0\n'


class Sound(NamedTuple):
    make: Callable  # gets a random generator and the number of the variant, from 1
    variants: int  # LOOP: one file that is played as a loop
    loudness_db: float  # of the loudest tenth of a second, for a loop of the whole


# The loudness is weighted like the ear, 0 is full scale. A peak never goes over HIGHEST_PEAK_DB:
# a sound that would is made quieter, and the script says so.
SOUNDS = {
    "step_stone": Sound(body.step_stone, 5, -29.0),
    "step_wood": Sound(body.step_wood, 5, -29.0),
    "step_metal": Sound(body.step_metal, 5, -28.0),
    "step_soft": Sound(body.step_soft, 5, -33.0),
    "step_water": Sound(body.step_water, 5, -28.0),
    "swim": Sound(body.swim, 3, -27.0),
    "land": Sound(body.land, 3, -23.0),
    "lamp_click": Sound(equipment.lamp_click, 2, -32.0),
    "crank": Sound(equipment.crank, LOOP, -29.0),
    "gun_draw": Sound(equipment.gun_draw, 1, -28.0),
    "gun_holster": Sound(equipment.gun_holster, 1, -28.0),
    "gun_shot": Sound(equipment.gun_shot, 2, -14.5),
    "gun_reload": Sound(equipment.gun_reload, 1, -25.0),
    "gun_empty": Sound(equipment.gun_empty, 2, -27.0),
    "gun_misfire": Sound(equipment.gun_misfire, 2, -25.0),
    "gun_drip": Sound(equipment.gun_drip, 4, -34.0),
    "gun_dry": Sound(equipment.gun_dry, 1, -30.0),
    "harpoon_wall": Sound(equipment.harpoon_wall, 3, -19.0),
    "harpoon_body": Sound(equipment.harpoon_body, 2, -22.0),
    "wrench_swing": Sound(equipment.wrench_swing, 3, -28.0),
    "wrench_wall": Sound(equipment.wrench_wall, 3, -21.0),
    "wrench_body": Sound(equipment.wrench_body, 2, -22.0),
    "pickup": Sound(equipment.pickup, 2, -28.0),
    "hurt": Sound(body.hurt, 3, -24.0),
    "breath_strained": Sound(body.breath_strained, LOOP, -33.0),
    "breath_gasp": Sound(body.breath_gasp, 2, -25.0),
    "bell": Sound(places.bell, 1, -13.5),
    "feeler_idle": Sound(creatures.feeler_idle, LOOP, -36.0),
    "feeler_alert": Sound(creatures.feeler_alert, 2, -20.0),
    "feeler_strike": Sound(creatures.feeler_strike, 3, -19.5),
    "feeler_hurt": Sound(creatures.feeler_hurt, 2, -20.0),
    "feeler_die": Sound(creatures.feeler_die, 1, -20.0),
    "guard_alert": Sound(creatures.guard_alert, 3, -21.0),
    "guard_strike": Sound(creatures.guard_strike, 3, -23.0),
    "guard_hurt": Sound(body.guard_hurt, 3, -22.0),
    "stove": Sound(places.stove, LOOP, -34.0),
    "dam_crack": Sound(story.dam_crack, 1, -14.5),
    "dam_flood": Sound(story.dam_flood, LOOP, -30.0),
    "gates_jam": Sound(story.gates_jam, 1, -21.0),
    "gates_shut": Sound(story.gates_shut, 1, -16.0),
    "gangway_break": Sound(story.gangway_break, 1, -18.0),
    "tier_break": Sound(story.tier_break, 1, -16.0),
    "cable_pull": Sound(story.cable_pull, 1, -25.0),
    "menu_move": Sound(story.menu_move, 1, -37.0),
    "menu_choose": Sound(story.menu_choose, 1, -34.0),
    "chalk_line": Sound(story.chalk_line, 1, -27.0),
}


def build(name):
    make, variants, target = SOUNDS[name]
    loop = variants == LOOP
    stems = [f"{name}_{variant}" for variant in range(1, variants + 1)] if variants > 1 else [name]
    for old in EFFECTS.glob(f"{name}*.wav*"):
        stem = old.name.split(".")[0]
        if stem not in stems and (stem == name or stem[len(name) + 1:].isdigit()):
            old.unlink()
    for variant, stem in enumerate(stems, 1):
        rng = np.random.default_rng(zlib.crc32(stem.encode()))
        sound = synth.finished(make(rng, variant), target, HIGHEST_PEAK_DB, loop)
        synth.write(EFFECTS / f"{stem}.wav", sound, loop)
        settings = EFFECTS / f"{stem}.wav.import"
        if not settings.exists():
            settings.write_text(IMPORT)
        reached = synth.loudness(sound, loop)
        peak = 20.0 * np.log10(np.max(np.abs(sound)))
        quieter = "  quieter than wanted, because of its peak" if reached < target - 0.5 else ""
        print(f"[poltva] {stem}: {len(sound) / synth.RATE:.2f} s, {reached:.1f} dB, peak {peak:.1f} dB{quieter}")


EFFECTS.mkdir(parents=True, exist_ok=True)
names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for unknown in set(names) - set(SOUNDS):
    sys.exit(f"there is no sound {unknown}")
for name in names or SOUNDS:
    build(name)
