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

import ambience  # noqa: E402
import body  # noqa: E402
import creatures  # noqa: E402
import equipment  # noqa: E402
import places  # noqa: E402
import story  # noqa: E402
import synth  # noqa: E402
import whispers  # noqa: E402
import works  # noqa: E402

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
    "gun_shot": Sound(equipment.gun_shot, 2, -15.0),
    "gun_reload": Sound(equipment.gun_reload, 1, -25.0),
    "gun_empty": Sound(equipment.gun_empty, 2, -27.0),
    "gun_misfire": Sound(equipment.gun_misfire, 2, -25.0),
    "gun_drip": Sound(equipment.gun_drip, 4, -34.0),
    "gun_dry": Sound(equipment.gun_dry, 1, -30.0),
    "harpoon_wall": Sound(equipment.harpoon_wall, 3, -20.5),
    "harpoon_iron": Sound(equipment.harpoon_iron, 2, -18.0),
    "harpoon_water": Sound(equipment.harpoon_water, 2, -21.0),
    "harpoon_body": Sound(equipment.harpoon_body, 2, -22.0),
    "harpoon_out": Sound(equipment.harpoon_out, 1, -26.0),
    "wrench_swing": Sound(equipment.wrench_swing, 3, -28.0),
    "wrench_wall": Sound(equipment.wrench_wall, 3, -22.0),
    "wrench_body": Sound(equipment.wrench_body, 2, -22.0),
    "pickup": Sound(equipment.pickup, 2, -28.0),
    "hurt": Sound(body.hurt, 3, -24.0),
    "breath_strained": Sound(body.breath_strained, LOOP, -33.0),
    "breath_gasp": Sound(body.breath_gasp, 2, -25.0),
    "bell": Sound(places.bell, 1, -13.5),
    "feeler_idle": Sound(creatures.feeler_idle, LOOP, -36.0),
    "feeler_alert": Sound(creatures.feeler_alert, 2, -20.0),
    "feeler_hiss": Sound(creatures.feeler_hiss, 2, -20.0),
    "feeler_strike": Sound(creatures.feeler_strike, 3, -19.5),
    "feeler_burst": Sound(creatures.feeler_burst, 2, -17.0),
    "feeler_crawl": Sound(creatures.feeler_crawl, LOOP, -25.0),
    "feeler_hurt": Sound(creatures.feeler_hurt, 2, -20.0),
    "feeler_die": Sound(creatures.feeler_die, 1, -20.0),
    "swarm": Sound(creatures.swarm, LOOP, -29.0),
    "guard_alert": Sound(creatures.guard_alert, 3, -21.0),
    "guard_strike": Sound(creatures.guard_strike, 3, -23.0),
    "guard_hurt": Sound(body.guard_hurt, 3, -22.0),
    "stove": Sound(places.stove, LOOP, -34.0),
    "dam_crack": Sound(story.dam_crack, 1, -14.5),
    "dam_flood": Sound(story.dam_flood, LOOP, -31.0),
    "gates_jam": Sound(story.gates_jam, 1, -21.0),
    "overflow": Sound(story.overflow, LOOP, -31.5),
    "wheel_rusted": Sound(story.wheel_rusted, 1, -25.0),
    "wheel_rattle": Sound(story.wheel_rattle, 1, -27.0),
    "sluice_groan": Sound(story.sluice_groan, 1, -23.0),
    "sluice_turn": Sound(story.sluice_turn, 1, -18.5),
    "gangway_break": Sound(story.gangway_break, 1, -18.0),
    "tier_break": Sound(story.tier_break, 1, -16.0),
    "hut_break": Sound(story.hut_break, 1, -15.0),
    "brickwork_break": Sound(story.brickwork_break, 3, -19.0),
    "bricks_land": Sound(story.bricks_land, 3, -20.0),
    "bricks_sink": Sound(story.bricks_sink, 2, -21.0),
    "walkway_collapse": Sound(story.walkway_collapse, 1, -14.5),
    "cable_pull": Sound(story.cable_pull, 1, -26.5),
    "menu_move": Sound(story.menu_move, 1, -37.0),
    "menu_choose": Sound(story.menu_choose, 1, -34.0),
    "chalk_line": Sound(story.chalk_line, 1, -27.0),
    "ambience_canal": Sound(ambience.canal, LOOP, -34.0),
    "ambience_trickle": Sound(ambience.trickle, LOOP, -34.0),
    "ambience_rush": Sound(ambience.rush, LOOP, -28.0),
    "outlet_draw": Sound(ambience.outlet_draw, LOOP, -32.0),
    "ambience_gurgle": Sound(ambience.gurgle, 3, -30.0),
    "ambience_drop_water": Sound(ambience.drop_water, 5, -33.0),
    "ambience_drop_stone": Sound(ambience.drop_stone, 4, -38.0),
    "ambience_wind": Sound(ambience.wind, LOOP, -34.0),
    "ambience_rain": Sound(ambience.rain, LOOP, -34.0),
    "ambience_crowd": Sound(ambience.crowd, LOOP, -34.0),
    "ambience_whispers": Sound(whispers.murmur, LOOP, -34.0),
    "ambience_call": Sound(ambience.call, 4, -30.0),
    "ambience_cough": Sound(ambience.cough, 3, -33.0),
    "ambience_shuffle": Sound(ambience.shuffle, 3, -34.0),
    "ambience_creak": Sound(ambience.creak, 4, -33.0),
    "ambience_chain": Sound(ambience.chain, 3, -32.0),
    "ambience_hammer": Sound(ambience.hammer, 2, -32.0),
    "ambience_pot": Sound(ambience.pot, 3, -33.0),
    "ambience_paddle": Sound(ambience.paddle, 3, -31.0),
    "bars_slide": Sound(works.bars_slide, 1, -24.0),
    "bars_stop": Sound(works.bars_stop, 1, -20.0),
    "door_open": Sound(works.door_open, 1, -21.0),
    "winch": Sound(works.winch, LOOP, -27.0),
    "tier_lifts": Sound(works.tier_lifts, 1, -21.0),
    "tier_land": Sound(works.tier_land, 1, -22.5),
    "lid_shut": Sound(works.lid_shut, 2, -22.0),
    "lid_open": Sound(works.lid_open, 2, -23.0),
    "ferry_start": Sound(works.ferry_start, 1, -25.0),
    "ferry_run": Sound(works.ferry_run, LOOP, -29.0),
    "ferry_land": Sound(works.ferry_land, 1, -22.0),
    "crawl": Sound(works.crawl, 2, -28.0),
    "gangway_creak": Sound(works.gangway_creak, 3, -26.0),
    "lamp_crackle": Sound(works.lamp_crackle, 3, -25.0),
    "lamp_out": Sound(works.lamp_out, 2, -26.0),
    "lamp_break": Sound(works.lamp_break, 2, -21.0),
    "rope_creak": Sound(works.rope_creak, 2, -29.0),
    "load_falls": Sound(works.load_falls, 1, -19.6),
    "load_splash": Sound(works.load_splash, 1, -16.0),
    "map_unfold": Sound(works.map_unfold, 1, -28.0),
    "map_fold": Sound(works.map_fold, 1, -29.0),
    "matches_take": Sound(works.matches_take, 1, -29.0),
    "matches_pay": Sound(works.matches_pay, 1, -29.0),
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
