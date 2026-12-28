"""What breaks, opens and is pulled in the story, the last line on the wall, and the menu.

People speak while most of this is heard. So the loud moments are short, and what lasts lies
mostly below 700 Hz, where a voice needs little.
"""

import numpy as np

from synth import (
    RATE, Track, bubble, bubbles, contacts, fall, filtered, grains, hiss, high, joined, knock, low, modes, moving_band,
    plate, ringing, rod, rough, samples, shape, spread, times, unit, varied, wander,
)

# What stands in the level is always the same, so its partials are drawn once.
THINGS = np.random.default_rng(1932)
# Blocks of stone as large as a person, wedged into each other.
STONE = modes(THINGS, 48.0, 3600.0, 46, 13.0, 0.42, 0.15, 0.34)
# The spindle, the wheel and the frame of a gate: thick iron that is bolted to a wall.
IRON = modes(THINGS, 82.0, 6200.0, 62, 85.0, 0.18, 0.25, 0.24)
# A plank of the length of a person, nailed at its ends.
PLANK = modes(THINGS, 142.0, 4400.0, 44, 15.0, 0.32, 0.25, 0.10)
# The beams of a floor that thirty people live on.
BEAM = modes(THINGS, 61.0, 2900.0, 44, 16.0, 0.45, 0.2, 0.20)


def _above(partials, hertz):
    return [partial for partial in partials if partial[0] >= hertz]


def _slips(rng, length, rate, strength, width, uneven=0.12):
    """The force between two things that stick to each other and slip, again and again: a creak.
    rate is a curve of slips a second and strength one of their force."""
    track = Track(length)
    way = np.cumsum(rate) / RATE
    for number in range(1, int(way[-1]) + 1):
        place = np.searchsorted(way, number + uneven * rng.uniform(-1.0, 1.0))
        if place < len(way):
            track.add(rough(rng, width), place / RATE, strength[place] * rng.uniform(0.55, 1.0))
    return track.data


def _splash(rng, length, size):
    """Something falls into water: the slap, the hole that closes behind it, spray that falls
    back, and air that rises. size is 1 for a stone as large as a person."""
    out = Track(length)
    deep = size ** -0.4
    slap = filtered(hiss(rng, length), joined(high(90.0 * deep), low(620.0 * deep), low(1500.0 * deep)))
    out.add(unit(slap * fall(length, 0.004 + 0.004 * size, 0.16 + 0.22 * size)), 0.0, 0.9)
    touch = filtered(hiss(rng, length), joined(high(500.0), low(3200.0)))
    out.add(unit(touch * fall(length, 0.001, 0.05 + 0.03 * size)), 0.0, 0.55)
    for _ in range(3):
        hole = bubble(rng.uniform(17.0, 24.0) / deep, rng.uniform(0.1, 0.3))
        out.add(unit(hole), rng.uniform(0.05, 0.12) + 0.09 * size, rng.uniform(0.35, 0.6))
    lasting = 0.35 + 0.45 * size
    spray = moving_band(rng, length, shape(length, (0.0, 1500.0), (0.12, 2300.0), (lasting, 1300.0), (length, 1000.0)), 1.8)
    spray *= shape(length, (0.0, 0.0), (0.05 + 0.05 * size, 1.0), (lasting, 0.18), (min(1.8 * lasting, 0.98 * length), 0.0), (length, 0.0))
    out.add(unit(spray), 0.0, 0.13)
    rising = shape(length, (0.0, 0.0), (0.08, 260.0), (lasting, 110.0), (min(2.6 * lasting, 0.98 * length), 0.0), (length, 0.0))
    out.add(unit(bubbles(rng, length, rising, 2.5, 14.0 / deep, 0.9, rise=0.2)), 0.0, 0.42)
    return out.data


def _break(rng, length, partials, width, splinters, lowest, highest):
    """Something thick breaks: many small tears within a few hundredths of a second, and the
    body that carries them on. splinters is the share of the loose bits."""
    force = Track(length)
    at = 0.0
    while at < 0.045:
        force.add(rough(rng, width), at, rng.uniform(0.35, 1.0) * np.exp(-at / 0.022))
        at += rng.exponential(0.006) + 0.0008
    # What still holds is torn through by and by.
    torn = shape(length, (0.0, 1.0), (0.05, 0.35), (0.16, 0.0), (length, 0.0))
    force.data += 0.02 * contacts(rng, length, 1500.0 * torn, 0.6 * width)
    body = unit(ringing(force.data, varied(rng, partials, 0.06, 0.6), length))
    tear = filtered(hiss(rng, length), joined(high(lowest), low(highest), low(1.7 * highest)))
    tear *= fall(length, 0.0008, 0.07) * np.maximum(1.0 + 0.8 * wander(rng, length, 130.0), 0.0)
    loose = shape(length, (0.0, 420.0), (0.10, 170.0), (min(0.6, 0.98 * length), 0.0), (length, 0.0))
    bits = grains(rng, length, loose, lowest, 2.2 * highest, 0.009)
    return body + 0.5 * unit(tear) + splinters * unit(bits)


def dam_crack(rng, _variant):
    """The dam gives way: one deep crack, then others that run through the stones; blocks grind
    on each other, come loose and fall into the water."""
    length = 4.4
    out = Track(length)
    ground = ringing(knock(0.012), [(33.0, 0.7, 1.0), (47.0, 0.6, 0.9), (68.0, 0.45, 0.6)], 0.9)
    # Most of its strength lies between 100 and 700 Hz: small speakers play nothing below.
    burst = filtered(hiss(rng, 0.9), joined(high(110.0), low(420.0), low(900.0))) * fall(0.9, 0.002, 0.42)
    crack = 0.8 * unit(_break(rng, 0.9, _above(STONE, 110.0), 0.0016, 0.10, 260.0, 1900.0)) + 0.9 * unit(burst) + 0.22 * unit(ground)
    # So loud that the ear no longer follows it.
    out.add(np.tanh(3.0 * crack), 0.004, 1.0)
    for at, strength in ((0.15, 0.32), (0.24, 0.20), (0.49, 0.36), (0.76, 0.20), (0.99, 0.26)):
        out.add(unit(_break(rng, 0.7, _above(STONE, 75.0), spread(rng, 0.0016, 0.25), 0.12, 300.0, 1900.0)), at, strength)
    # Blocks that move against each other under their load.
    grinding = moving_band(rng, length, 170.0 * 2.0 ** (0.35 * wander(rng, length, 5.0)), 2.0)
    grinding *= np.maximum(0.6 + 0.55 * wander(rng, length, 24.0), 0.0)
    grinding *= shape(length, (0.0, 0.0), (0.12, 0.7), (0.9, 1.0), (1.9, 0.45), (2.6, 0.0), (length, 0.0))
    out.add(unit(grinding), 0.0, 0.20)
    gravel = shape(length, (0.0, 0.0), (0.06, 170.0), (0.9, 120.0), (2.0, 45.0), (3.0, 0.0), (length, 0.0))
    out.add(unit(grains(rng, length, gravel, 420.0, 2600.0, 0.014)), 0.0, 0.11)
    for at, size in ((1.12, 0.6), (1.55, 1.0), (2.02, 0.8), (2.38, 0.35)):
        # A block knocks against another one on its way down.
        out.add(unit(ringing(knock(0.003), varied(rng, _above(STONE, 110.0), 0.08), 0.4)), at - rng.uniform(0.10, 0.16), 0.20 * size)
        out.add(unit(_splash(rng, length - at, size)), at, 0.36 * size ** 0.5)
    pressure = filtered(hiss(rng, length), joined(high(40.0), low(130.0), low(260.0)))
    pressure *= shape(length, (0.0, 0.0), (0.3, 0.7), (1.8, 1.0), (3.0, 0.5), (length, 0.0))
    out.add(unit(pressure), 0.0, 0.16)
    return out.data


def dam_flood(rng, _variant):
    """Water presses through the gap for as long as the level lasts. Nothing in it stands out,
    because the same six seconds come again and again."""
    length = 6.0
    mass = filtered(hiss(rng, length), joined(high(48.0), low(150.0), low(300.0)), loop=True)
    mass *= 1.0 + 0.10 * wander(rng, length, 1.5, loop=True)
    roar = moving_band(rng, length, 330.0 * 2.0 ** (0.14 * wander(rng, length, 1.6, loop=True)), 2.3, loop=True)
    roar *= 1.0 + 0.08 * wander(rng, length, 2.5, loop=True)
    wash = moving_band(rng, length, 1050.0 * 2.0 ** (0.12 * wander(rng, length, 2.2, loop=True)), 2.0, loop=True)
    wash *= 1.0 + 0.10 * wander(rng, length, 4.0, loop=True)
    spray = filtered(hiss(rng, length), joined(high(2600.0), low(6000.0)), loop=True)
    air = bubbles(rng, length, np.full(samples(length), 420.0), 3.0, 20.0, 0.7, loop=True, rise=0.2)
    out = _level(mass) + 0.80 * _level(roar) + 0.26 * _level(wash) + 0.05 * _level(spray) + 0.42 * _level(air)
    return out


def _level(sound):
    """With a mean strength of 1. For a noise that lasts this says more than its peak."""
    return sound / np.std(sound)


def gates_jam(rng, _variant):
    """She throws herself at the wheel: the slack in the teeth, a short groan of the spindle,
    and then the iron stops dead."""
    length = 1.1
    out = Track(length)
    out.add(unit(ringing(rough(rng, 0.0012), varied(rng, _above(IRON, 330.0), 0.05), 0.2)), 0.015, 0.28)
    part = 0.42
    rate = shape(part, (0.0, 46.0), (0.22, 78.0), (part, 40.0))
    force = _slips(rng, part, rate, shape(part, (0.0, 0.15), (0.10, 0.6), (0.36, 1.0), (part, 0.7)), 0.0015)
    out.add(unit(ringing(force, varied(rng, _above(IRON, 130.0), 0.04), 0.7)), 0.07, 0.26)
    stop = 0.49
    # Teeth hit teeth, and the whole frame takes the blow.
    teeth = filtered(hiss(rng, 0.2), joined(high(900.0), low(4200.0))) * fall(0.2, 0.0004, 0.045)
    out.add(unit(teeth), stop, 0.60)
    out.add(unit(ringing(rough(rng, 0.0008), varied(rng, IRON, 0.03), 0.6)), stop, 1.0)
    out.add(unit(ringing(knock(0.007), modes(rng, 88.0, 420.0, 12, 8.0, 0.5), 0.4)), stop, 0.60)
    out.add(unit(ringing(rough(rng, 0.0012), varied(rng, _above(IRON, 210.0), 0.04), 0.4)), stop + 0.052, 0.22)
    rust = shape(length, (0.0, 0.0), (stop, 0.0), (stop + 0.04, 130.0), (0.95, 0.0), (length, 0.0))
    out.add(unit(grains(rng, length, rust, 1500.0, 5000.0, 0.008)), 0.0, 0.05)
    return out.data


# A leaf of riveted plates as large as a wall, in guides that have rusted shut.
LEAF = modes(THINGS, 38.0, 2400.0, 60, 46.0, 0.28, 0.25, 0.30)
# When each of the three jerks of the wheel gives way, and when it stops. One lasts a second.
GIVES_WAY, JERK = 0.45, 1.0


def _shriek(rng, length, lowest, highest, width=0.0006):
    """Rust that is torn between iron and iron: slips so fast that they make a tone, which slides."""
    rate = lowest * (highest / lowest) ** np.clip(times(length) / length + 0.10 * wander(rng, length, 9.0), 0.0, 1.2)
    strength = np.maximum(0.65 + 0.5 * wander(rng, length, 26.0), 0.0) * shape(length, (0.0, 0.0), (0.2 * length, 0.6), (0.9 * length, 1.0), (length, 0.0))
    return unit(ringing(_slips(rng, length, rate, strength, width, 0.07), varied(rng, _above(IRON, 260.0), 0.05), length + 0.35))


def _groan(rng, length, slow, fast):
    """The leaf bends under a load: it slips in its guides, slowly, and all of it sounds."""
    rate = shape(length, (0.0, slow), (0.55 * length, fast), (length, 0.7 * slow)) * (1.0 + 0.12 * wander(rng, length, 5.0))
    strength = shape(length, (0.0, 0.0), (0.3 * length, 0.8), (0.65 * length, 1.0), (length, 0.0))
    return unit(ringing(_slips(rng, length, rate, strength, 0.0026, 0.16), varied(rng, LEAF, 0.05), length + 0.8))


def sluice_turn(rng, _variant):
    """The wheel of the old sluice is turned: three times the iron shrieks and holds, gives way at
    once, and the leaf comes up by a third with it. The third time the teeth lock."""
    length = 3.0 * JERK + 1.1
    out = Track(length)
    for number in range(3):
        start = number * JERK
        out.add(_shriek(rng, 0.42, 58.0 + 14.0 * number, 210.0 + 60.0 * number), start + 0.02, 0.25)
        way = start + GIVES_WAY
        # It breaks loose: a blow through the whole drive.
        out.add(unit(ringing(rough(rng, 0.0009), varied(rng, IRON, 0.05), 0.7)), way, 0.80)
        out.add(unit(ringing(knock(0.011), varied(rng, LEAF, 0.05), 1.0)), way + 0.012, 0.75)
        # Teeth run over each other while the leaf comes up.
        run = 0.46
        teeth = Track(run)
        for tooth in range(7):
            teeth.add(unit(ringing(rough(rng, 0.0012), varied(rng, _above(IRON, 300.0), 0.07), 0.16)), 0.02 + 0.060 * tooth, rng.uniform(0.5, 1.0))
        out.add(teeth.data, way + 0.03, 0.26)
        out.add(_groan(rng, 0.5, 26.0, 52.0 + 8.0 * number), way, 0.30)
        rust = shape(0.8, (0.0, 240.0), (0.3, 90.0), (0.75, 0.0), (0.8, 0.0))
        out.add(unit(grains(rng, 0.8, rust, 1300.0, 5200.0, 0.008)), way, 0.07)
        stop = start + JERK - 0.04
        out.add(unit(ringing(rough(rng, 0.0010), varied(rng, _above(IRON, 150.0), 0.05), 0.5)), stop, 0.34 + 0.22 * (number == 2))
    # The pawl falls, and the leaf hangs.
    out.add(unit(ringing(rough(rng, 0.0010), plate(rng, 57.0, 90, 1.1, 0.95, 5.0), 1.0)), 3.0 * JERK + 0.05, 0.55)
    return np.tanh(1.5 * out.data)


def sluice_groan(rng, _variant):
    """The water leans on the old leaf: it bends in its guides, and rust falls from it."""
    length = 2.7
    out = Track(length)
    out.add(_groan(rng, 1.7, 13.0, 31.0), 0.05, 0.9)
    out.add(_groan(rng, 0.9, 34.0, 21.0), 0.75, 0.4)
    out.add(unit(ringing(knock(0.012), varied(rng, LEAF, 0.05), 1.2)), 0.02, 0.45)
    out.add(unit(ringing(rough(rng, 0.0014), varied(rng, _above(IRON, 180.0), 0.05), 0.6)), 1.34, 0.22)
    rust = shape(length, (0.0, 0.0), (0.15, 110.0), (1.4, 160.0), (2.3, 0.0), (length, 0.0))
    out.add(unit(grains(rng, length, rust, 1400.0, 5200.0, 0.009)), 0.0, 0.07)
    return out.data * shape(length, (0.0, 1.0), (2.2, 1.0), (length, 0.0))


def wheel_rattle(rng, _variant):
    """The old wheel trembles on its axle while the leaf is under load."""
    length = 2.5
    out = Track(length)
    loose = varied(rng, _above(IRON, 240.0), 0.06)
    at = 0.03
    while at < 2.25:
        strength = float(np.interp(at, (0.0, 0.3, 1.3, 2.3), (0.4, 1.0, 0.7, 0.05)))
        out.add(unit(ringing(rough(rng, spread(rng, 0.0011, 0.3)), loose, 0.14)), at, strength * rng.uniform(0.45, 1.0))
        at += rng.uniform(0.075, 0.105)
    return out.data


def wheel_rusted(rng, _variant):
    """A try at a wheel that has rusted in: a dull knock, a short creak, crumbs of rust."""
    length = 0.62
    out = Track(length)
    out.add(unit(ringing(knock(0.0050), [part for part in varied(rng, IRON, 0.05) if part[0] < 900.0], 0.25)), 0.01, 0.75)
    out.add(unit(ringing(_slips(rng, 0.16, np.full(samples(0.16), 52.0), shape(0.16, (0.0, 0.3), (0.1, 1.0), (0.16, 0.0)), 0.0020), varied(rng, _above(IRON, 110.0), 0.05), 0.35)), 0.06, 0.5)
    rust = shape(length, (0.0, 0.0), (0.1, 170.0), (0.45, 0.0), (length, 0.0))
    out.add(unit(grains(rng, length, rust, 1300.0, 4600.0, 0.008)), 0.0, 0.10)
    return out.data * shape(length, (0.0, 1.0), (0.45, 1.0), (length, 0.0))


def overflow(rng, _variant):
    """Water runs over a stone lip and falls down a drain behind the wall. It lasts as long as the
    level stands, so nothing in it stands out."""
    length = 5.0
    fall_away = moving_band(rng, length, 240.0 * 2.0 ** (0.12 * wander(rng, length, 1.8, loop=True)), 1.8, loop=True)
    fall_away *= 1.0 + 0.10 * wander(rng, length, 2.4, loop=True)
    sheet = moving_band(rng, length, 720.0 * 2.0 ** (0.16 * wander(rng, length, 2.6, loop=True)), 2.0, loop=True)
    sheet *= 1.0 + 0.16 * wander(rng, length, 5.0, loop=True)
    edge = filtered(hiss(rng, length), joined(high(1900.0), low(4600.0)), loop=True)
    # The drain is narrow and swallows air.
    air = bubbles(rng, length, np.full(samples(length), 190.0), 5.0, 26.0, 0.9, loop=True, rise=0.3)
    return _level(fall_away) + 0.62 * _level(sheet) + 0.07 * _level(edge) + 0.75 * _level(air)


def gangway_break(rng, _variant):
    """The water lifts the gangway off its brackets: wood breaks, iron bends and tears, the
    cable of the bell snaps, and the planks fall into the channel."""
    length = 3.4
    out = Track(length)
    part = 0.50
    creak = _slips(rng, part, shape(part, (0.0, 26.0), (part, 64.0)), shape(part, (0.0, 0.2), (part, 1.0)), 0.0022)
    out.add(unit(ringing(creak, varied(rng, PLANK, 0.05), 0.7)), 0.0, 0.34)
    for at, strength in ((0.34, 0.60), (0.45, 0.40), (0.63, 1.0), (0.82, 0.45), (1.03, 0.65), (1.31, 0.3)):
        out.add(unit(_break(rng, 0.6, PLANK, spread(rng, 0.0011, 0.3), 0.22, 500.0, 2600.0)), at, strength)
    part = 0.55
    rate = shape(part, (0.0, 88.0), (0.35, 142.0), (part, 118.0))
    force = _slips(rng, part, rate, shape(part, (0.0, 0.1), (0.3, 1.0), (0.5, 0.6), (part, 0.0)), 0.0007, 0.2)
    bracket = [(f, d, w) for f, d, w in varied(rng, rod(186.0, 0.16, 5.0, 0.35), 0.05) if f < 5000.0]
    out.add(unit(ringing(force, bracket, 0.8)), 0.52, 0.17)
    # The cable was tight: the crack, the ends that whip through the air, the pull that is gone.
    snap = 1.16
    crack = filtered(hiss(rng, 0.05), joined(high(700.0), low(4200.0))) * fall(0.05, 0.0004, 0.028)
    out.add(unit(crack), snap, 0.80)
    part = 0.45
    t = times(part)
    tone = 2.0 * np.pi * np.cumsum(62.0 + 170.0 * np.exp(-t / 0.055)) / RATE
    twang = sum(np.sin(n * tone + rng.uniform(0.0, 6.0)) / n ** 0.8 for n in range(1, 9)) * fall(part, 0.001, 0.30)
    out.add(unit(twang), snap, 0.42)
    whip = moving_band(rng, part, shape(part, (0.0, 700.0), (0.10, 1900.0), (part, 420.0)), 1.0)
    whip *= shape(part, (0.0, 0.0), (0.09, 1.0), (0.30, 0.15), (part, 0.0))
    out.add(unit(whip), snap + 0.02, 0.20)
    for at, size in ((1.42, 0.30), (1.63, 0.50), (1.94, 0.35), (2.22, 0.16)):
        # A plank lies flat when it falls: the wood is heard before the water.
        out.add(unit(ringing(knock(0.0018), varied(rng, PLANK, 0.08), 0.4)), at, 0.34 * size ** 0.5)
        out.add(unit(_splash(rng, length - at, size)), at + 0.004, 0.40 * size ** 0.5)
    return np.tanh(1.5 * out.data)


# When the roof of the hut comes down.
ROOF_FALLS = 1.0


def hut_break(rng, _variant):
    """The water takes the hut of Ostap: it strikes the wall of boards, nails are drawn out of the beams, the
    posts of the crib break one after another, and the roof with its sheets of iron comes down into the water."""
    length = 3.1
    out = Track(length)
    blow = ringing(knock(0.018), [(34.0, 0.7, 0.8), (52.0, 0.6, 1.0), (79.0, 0.45, 0.9), (118.0, 0.32, 0.6), (176.0, 0.2, 0.4)], 1.2)
    out.add(unit(blow), 0.0, 0.62)
    out.add(unit(_splash(rng, 2.2, 2.6)), 0.0, 0.62)
    out.add(unit(ringing(knock(0.0026), varied(rng, BEAM, 0.09), 0.5)), 0.01, 0.42)
    # The frame leans over: slow creaks that get faster, and nails that shriek out of the wood.
    for at, part, slow, fast, strength in ((0.04, 0.55, 17.0, 58.0, 0.30), (0.42, 0.62, 28.0, 90.0, 0.34)):
        creak = _slips(rng, part, shape(part, (0.0, slow), (part, fast)), shape(part, (0.0, 0.2), (0.8 * part, 1.0), (part, 0.3)), 0.0028, 0.25)
        out.add(unit(ringing(creak, varied(rng, BEAM, 0.08), part + 0.25)), at, strength)
    for at, part, start, stop, strength in ((0.20, 0.22, 420.0, 720.0, 0.10), (0.55, 0.30, 330.0, 610.0, 0.13), (0.80, 0.18, 520.0, 800.0, 0.09)):
        rate = shape(part, (0.0, start), (part, stop))
        force = _slips(rng, part, rate, shape(part, (0.0, 0.2), (0.5 * part, 1.0), (part, 0.0)), 0.0004, 0.15)
        out.add(unit(ringing(force, [(f, d, w) for f, d, w in varied(rng, PLANK, 0.06) if f > 260.0], 0.3)), at, strength)
    breaks = ((0.10, 0.75, BEAM), (0.24, 0.50, PLANK), (0.31, 0.85, BEAM), (0.43, 0.70, PLANK), (0.52, 0.45, PLANK), (0.61, 0.90, BEAM), (0.71, 0.60, PLANK),
              (0.81, 0.80, BEAM), (0.90, 0.60, PLANK), (1.13, 0.75, BEAM), (1.21, 0.5, PLANK), (1.42, 0.55, PLANK), (1.68, 0.40, BEAM))
    for at, strength, wood in breaks:
        out.add(unit(_break(rng, 0.6, wood, spread(rng, 0.0013, 0.3), 0.18, 420.0, 2500.0)), at, 0.62 * strength)
    # The roof: boards flat on the water, and sheets of iron that boom and rattle.
    left = length - ROOF_FALLS
    sheet = [(f, d * 0.6, w) for f, d, w in modes(rng, 74.0, 2600.0, 40, 5.0, 0.34, 0.5)]
    out.add(unit(ringing(knock(0.006), sheet, 1.4)), ROOF_FALLS + 0.02, 0.34)
    for at, strength in ((0.0, 1.0), (0.07, 0.6), (0.15, 0.75), (0.24, 0.5), (0.42, 0.55)):
        out.add(unit(ringing(knock(0.0020), varied(rng, PLANK, 0.09), 0.4)), ROOF_FALLS + at, 0.5 * strength)
    for at, size, strength in ((0.02, 2.4, 0.8), (0.24, 1.4, 0.5), (0.55, 1.0, 0.36)):
        out.add(unit(_splash(rng, left - at, size)), ROOF_FALLS + at, strength)
    # The water runs through the place where the hut stood and carries the boards along.
    rush = moving_band(rng, length, shape(length, (0.0, 300.0), (0.8, 640.0), (2.0, 500.0), (length, 280.0)), 1.8)
    rush *= shape(length, (0.0, 0.0), (0.35, 0.8), (1.3, 1.0), (2.3, 0.5), (length, 0.0))
    out.add(unit(rush), 0.0, 0.34)
    for at, strength in ((1.95, 0.9), (2.18, 0.5), (2.46, 0.7)):
        out.add(unit(ringing(knock(0.0032), varied(rng, _above(BEAM, 98.0), 0.09), 0.5)), at, 0.17 * strength)
    out.add(unit(ringing(knock(0.003), [(f, d * 0.4, w) for f, d, w in sheet if f > 160.0], 0.7)), 2.1, 0.07)
    return np.tanh(1.35 * out.data) * shape(length, (0.0, 1.0), (length - 0.8, 1.0), (length, 0.0))


# When the mass of the floor hits the water.
TIER_HITS = 2.05


def _chains(rng, length, density, lowest=520.0, highest=3400.0):
    """Links that run over each other and over an edge."""
    track = Track(length)
    links = [varied(rng, rod(spread(rng, 410.0, 0.2), 0.09, 6.0, 0.3), 0.05) + modes(rng, 480.0, 5200.0, 14, 60.0, 0.3, 0.4, 0.09) for _ in range(6)]
    links = [[part for part in link if lowest * 0.7 < part[0] < highest] for link in links]
    sounds = [unit(ringing(rough(rng, spread(rng, 0.0007, 0.4)), link, 0.13)) for link in links for _ in range(3)]
    for place in np.flatnonzero(rng.random(samples(length)) < density / RATE):
        track.add(sounds[rng.integers(len(sounds))], place / RATE, rng.uniform(0.2, 1.0) ** 1.6)
    return track.data


def tier_break(rng, _variant):
    """The lowest floor of the hall is torn off its chains: the beams creak, the chains go one
    after another, and the whole of it falls flat on the water."""
    length = 5.4
    out = Track(length)
    for at, part, slow, fast, strength in ((0.0, 0.95, 13.0, 31.0, 0.22), (0.62, 0.85, 21.0, 52.0, 0.28), (1.22, 0.70, 34.0, 17.0, 0.26)):
        load = shape(part, (0.0, 0.1), (0.75 * part, 1.0), (part, 0.2))
        creak = _slips(rng, part, shape(part, (0.0, slow), (part, fast)), load, 0.0032, 0.25)
        out.add(unit(ringing(creak, varied(rng, BEAM, 0.08), part + 0.25)), at, strength)
    for at, strength in ((0.58, 0.40), (1.02, 0.55), (1.38, 0.75), (1.55, 0.60), (1.70, 0.70)):
        jerk = unit(ringing(rough(rng, 0.0014), varied(rng, _above(IRON, 130.0), 0.07), 0.6))
        out.add(jerk, at, 0.36 * strength)
        out.add(unit(_break(rng, 0.6, BEAM, 0.0020, 0.12, 320.0, 2100.0)), at + rng.uniform(0.01, 0.04), 0.42 * strength)
    running = shape(length, (0.0, 0.0), (0.5, 8.0), (1.0, 26.0), (1.4, 120.0), (1.95, 170.0), (2.6, 24.0), (4.0, 5.0), (length, 0.0))
    out.add(unit(_chains(rng, length, running)), 0.0, 0.13)
    left = length - TIER_HITS
    mass = ringing(knock(0.022), [(29.0, 0.9, 0.7), (41.0, 0.8, 0.9), (60.0, 0.6, 1.0), (88.0, 0.42, 0.8), (131.0, 0.30, 0.6), (197.0, 0.2, 0.4)], 1.6)
    hit = Track(left).add(unit(mass), 0.0, 0.7).add(unit(_splash(rng, left, 3.2)), 0.0, 0.9)
    for at in (0.0, 0.03):
        hit.add(unit(ringing(knock(0.0024), varied(rng, _above(BEAM, 98.0), 0.09), 0.5)), at, 0.55)
    out.add(np.tanh(2.0 * hit.data * shape(left, (0.0, 1.0), (0.10, 1.0), (0.45, 0.42), (left, 0.42))), TIER_HITS, 1.0)
    # The floor was tilted: its other end comes down a little later.
    out.add(unit(_splash(rng, left - 0.27, 2.0)), TIER_HITS + 0.27, 0.42)
    out.add(unit(ringing(knock(0.0030), varied(rng, _above(BEAM, 98.0), 0.09), 0.5)), TIER_HITS + 0.28, 0.25)
    # What was thrown up falls back, and a wave goes along the walls.
    wave = moving_band(rng, left, shape(left, (0.0, 520.0), (0.6, 760.0), (left, 330.0)), 2.0)
    wave *= shape(left, (0.0, 0.0), (0.45, 1.0), (1.2, 0.55), (2.6, 0.16), (left, 0.0))
    out.add(unit(wave), TIER_HITS, 0.20)
    # Beams that float knock against each other.
    for at, strength in ((3.18, 0.8), (3.44, 0.45), (3.95, 0.6), (4.42, 0.35)):
        out.add(unit(ringing(knock(0.0035), varied(rng, _above(BEAM, 98.0), 0.08), 0.5)), at, 0.12 * strength)
    return out.data


# A single brick, and the wall of half a brick that she knocks out: both were always the same.
SINGLE_BRICK = modes(np.random.default_rng(1893), 480.0, 7200.0, 34, 11.0, 0.12, 0.35, 0.09)
THIN_WALL = modes(np.random.default_rng(1894), 96.0, 4800.0, 48, 7.0, 0.2, 0.3)


def _bricks(rng, length, moments, strengths, width=0.0007):
    """Bricks that hit something, each at its moment: a short clink and the dull blow below it."""
    out = Track(length)
    for at, strength in zip(moments, strengths):
        clink = unit(ringing(rough(rng, spread(rng, width, 0.4)), varied(rng, SINGLE_BRICK, 0.12, 0.6), 0.14))
        thud = unit(ringing(knock(spread(rng, 0.0024, 0.3)), varied(rng, _above(THIN_WALL, 110.0), 0.1), 0.2))
        out.add(clink, at, strength).add(thud, at, 0.8 * strength)
    return out


def brickwork_break(rng, _variant):
    """Old mortar gives way under the wrench: the wall cracks, and the bricks around the place
    slide off each other."""
    length = 1.0
    out = Track(length)
    out.add(unit(_break(rng, 0.6, _above(THIN_WALL, 100.0), 0.0013, 0.22, 420.0, 3000.0)), 0.003, 1.0)
    moments = np.sort(rng.uniform(0.05, 0.52, 9))
    out.add(unit(_bricks(rng, length, moments, np.exp(-moments / 0.28) * rng.uniform(0.4, 1.0, 9)).data), 0.0, 0.62)
    crumbs = shape(length, (0.0, 0.0), (0.02, 420.0), (0.35, 210.0), (0.95, 0.0), (length, 0.0))
    out.add(unit(grains(rng, length, crumbs, 900.0, 5200.0, 0.009)), 0.0, 0.20)
    return np.tanh(1.3 * unit(out.data))


def bricks_land(rng, _variant):
    """Some dozens of bricks fall on the paving of the quay, jump up and come to rest."""
    length = 1.9
    moments = np.concatenate([[0.004], np.sort(np.abs(rng.normal(0.16, 0.17, 26))) + 0.006, rng.uniform(0.55, 1.15, 7)])
    strengths = np.concatenate([[1.0], rng.uniform(0.35, 1.0, 26), rng.uniform(0.08, 0.28, 7)])
    out = Track(length).add(unit(_bricks(rng, length, moments, strengths).data), 0.0, 1.0)
    ground = ringing(knock(0.007), [(58.0, 0.22, 0.8), (87.0, 0.18, 1.0), (131.0, 0.14, 0.7)], 0.5)
    for at in (0.01, 0.14, 0.27):
        out.add(unit(ground), at, 0.30)
    rubble = shape(length, (0.0, 0.0), (0.05, 260.0), (0.5, 150.0), (1.1, 30.0), (1.75, 0.0), (length, 0.0))
    out.add(unit(grains(rng, length, rubble, 700.0, 4600.0, 0.011)), 0.0, 0.24)
    return np.tanh(1.3 * unit(out.data))


def bricks_sink(rng, _variant):
    """The same bricks fall into the water that stands over the quay."""
    length = 2.2
    out = Track(length)
    for at in np.concatenate([[0.004], np.sort(np.abs(rng.normal(0.18, 0.16, 8))) + 0.01]):
        out.add(unit(_splash(rng, length - at, rng.uniform(0.10, 0.34))), at, rng.uniform(0.35, 1.0))
    return out.data


# When the first blocks of the vault meet the floor of the landing.
VAULT_LANDS = 0.42


def walkway_collapse(rng, _variant):
    """The shaking of the old sluice brings down the vault over the landing: it cracks, a load of earth and
    masonry comes down in several masses, and bricks and stones roll down the heap until it lies still."""
    length = 3.6
    out = Track(length)
    out.add(unit(_break(rng, 0.8, _above(STONE, 75.0), 0.0018, 0.10, 280.0, 1700.0)), 0.004, 0.55)
    out.add(unit(_break(rng, 0.6, _above(STONE, 90.0), 0.0014, 0.14, 320.0, 1900.0)), 0.21, 0.38)
    # The ground shakes under it: most of this lies between 90 and 500 Hz, because small speakers play nothing below.
    ground = [(31.0, 0.8, 0.8), (44.0, 0.7, 1.0), (63.0, 0.55, 0.9), (92.0, 0.42, 0.8), (137.0, 0.3, 0.6), (205.0, 0.2, 0.4)]
    left = length - VAULT_LANDS
    fall_down = Track(left)
    for at, strength in ((0.0, 1.0), (0.17, 0.7), (0.36, 0.9), (0.62, 0.55), (0.95, 0.35)):
        fall_down.add(unit(ringing(knock(spread(rng, 0.016, 0.25)), varied(rng, ground, 0.12), 1.3)), at, 0.75 * strength)
        fall_down.add(unit(ringing(rough(rng, 0.0026), varied(rng, _above(STONE, 95.0), 0.1), 0.6)), at + 0.01, 0.55 * strength)
    mass = moving_band(rng, left, shape(left, (0.0, 260.0), (0.4, 420.0), (1.3, 240.0), (left, 170.0)), 1.6)
    mass *= np.maximum(0.75 + 0.5 * wander(rng, left, 14.0), 0.0) * shape(left, (0.0, 0.0), (0.05, 1.0), (0.6, 0.8), (1.5, 0.22), (2.6, 0.0), (left, 0.0))
    fall_down.add(unit(mass), 0.0, 0.85)
    out.add(np.tanh(2.0 * unit(fall_down.data)), VAULT_LANDS, 1.0)
    # Single bricks and blocks, many at first, and the last ones far apart.
    moments = np.concatenate([np.sort(np.abs(rng.normal(0.25, 0.35, 34))) + VAULT_LANDS, rng.uniform(1.5, 2.3, 7), [2.52, 2.71, 3.02]])
    strengths = np.concatenate([rng.uniform(0.3, 1.0, 34), rng.uniform(0.12, 0.4, 7), [0.26, 0.12, 0.09]])
    out.add(unit(_bricks(rng, length, moments, strengths, 0.0010).data), 0.0, 0.30)
    for at, strength in ((1.42, 0.8), (1.78, 0.5), (2.15, 0.6), (2.60, 0.3)):
        out.add(unit(ringing(knock(0.0040), varied(rng, _above(STONE, 80.0), 0.1), 0.5)), at, 0.24 * strength)
    earth = shape(length, (0.0, 0.0), (0.15, 90.0), (VAULT_LANDS + 0.1, 420.0), (1.5, 210.0), (2.5, 60.0), (3.4, 0.0), (length, 0.0))
    out.add(unit(grains(rng, length, earth, 380.0, 2300.0, 0.014)), 0.0, 0.16)
    return np.tanh(1.2 * unit(out.data)) * shape(length, (0.0, 1.0), (length - 0.5, 1.0), (length, 0.0))


def cable_pull(rng, _variant):
    """She hangs her weight on the cable: rope runs over a wheel, tightens and creaks."""
    length = 1.05
    out = Track(length)
    handle = modes(rng, 380.0, 3600.0, 22, 9.0, 0.3)
    out.add(unit(ringing(knock(0.0020), varied(rng, handle, 0.05), 0.15)), 0.012, 0.35)
    part = 0.50
    speed = shape(part, (0.0, 0.0), (0.12, 1.0), (0.32, 0.8), (part, 0.0))
    fibres = moving_band(rng, part, 620.0 + 850.0 * speed, 1.5)
    fibres *= speed * np.maximum(0.65 + 0.5 * wander(rng, part, 65.0), 0.0)
    out.add(unit(fibres), 0.04, 0.40)
    # The wheel wants oil: a thin tone that is not steady.
    pitch = 940.0 * 2.0 ** (0.16 * speed + 0.03 * wander(rng, part, 18.0))
    pull = speed ** 2 * np.maximum(0.6 + 0.5 * wander(rng, part, 40.0), 0.0)
    squeak = ringing(_slips(rng, part, pitch, pull, 0.0003, 0.06), modes(rng, 700.0, 5600.0, 24, 26.0, 0.3), part)
    out.add(unit(squeak), 0.04, 0.10)
    part = 0.46
    rate = shape(part, (0.0, 24.0), (0.26, 74.0), (part, 58.0))
    strain = _slips(rng, part, rate, shape(part, (0.0, 0.15), (0.28, 1.0), (part, 0.25)), 0.0013, 0.2)
    rope = modes(rng, 215.0, 3400.0, 34, 16.0, 0.35, 0.25, 0.06)
    out.add(unit(ringing(strain, varied(rng, rope, 0.05), 0.6)), 0.34, 0.80)
    out.add(unit(ringing(knock(0.0060), modes(rng, 98.0, 460.0, 12, 7.0, 0.5), 0.3)), 0.62, 0.45)
    return out.data


# A small block of hard wood that is held between two fingers.
CLICK = [
    (820.0, 0.060, 0.45), (1310.0, 0.052, 1.0), (2060.0, 0.036, 0.75), (2840.0, 0.024, 0.45), (3900.0, 0.014, 0.25),
    (5300.0, 0.008, 0.12),
] + [(f, 0.4 * d, 0.22 * w) for f, d, w in modes(THINGS, 640.0, 7400.0, 20, 45.0, 0.2, 0.4)]


def menu_move(rng, _variant):
    """The mark in the menu goes one line on."""
    return ringing(knock(0.0007), varied(rng, CLICK, 0.02, 0.1), 0.12)


def menu_choose(rng, _variant):
    """A line of the menu is chosen: the same wood, a larger piece."""
    larger = [(0.58 * f, 1.5 * d, w) for f, d, w in CLICK]
    return ringing(knock(0.0012), varied(rng, larger, 0.02, 0.1), 0.16)


def chalk_line(rng, _variant):
    """One stroke of chalk along a wall of bricks: it touches, runs evenly, ticks over the
    joints and is taken off."""
    length = 2.05
    start, end = 0.05, 1.88
    speed = shape(length, (0.0, 0.0), (start, 0.0), (start + 0.16, 1.0), (1.55, 0.92), (end, 0.0), (length, 0.0))
    speed *= 1.0 + 0.10 * wander(rng, length, 3.0)
    # The grain of the brick: the faster the chalk, the brighter the noise.
    grain = np.exp(0.40 * wander(rng, length, 110.0) + 0.14 * wander(rng, length, 14.0))
    dust = moving_band(rng, length, 1500.0 + 1900.0 * np.maximum(speed, 0.0), 1.7) * grain
    wall = moving_band(rng, length, np.full(samples(length), 640.0), 1.3) * grain
    stroke = (0.75 * _level(dust) + 0.30 * _level(wall)) * np.maximum(speed, 0.0) ** 1.2
    out = Track(length)
    joints = Track(length)
    chalk = modes(rng, 860.0, 6800.0, 24, 9.0, 0.1, 0.4)
    gaps = np.ones(samples(length))
    at = start + 0.17
    while at < end - 0.12:
        joints.add(unit(ringing(knock(0.0008), varied(rng, chalk, 0.08), 0.05)), at + 0.012, rng.uniform(0.4, 1.0))
        dip = samples(0.016)
        gaps[samples(at):samples(at) + dip] *= 0.12
        at += spread(rng, 0.152, 0.07)
    gaps = filtered(gaps - 1.0, low(220.0)) + 1.0
    out.add(unit(stroke * gaps), 0.0, 1.0)
    out.add(unit(joints.data), 0.0, 0.40)
    out.add(unit(ringing(knock(0.0010), varied(rng, chalk, 0.05), 0.06)), start - 0.012, 0.42)
    crumbs = grains(rng, length, 26.0 * np.maximum(speed, 0.0), 2600.0, 6500.0, 0.006)
    out.add(unit(crumbs), 0.0, 0.10)
    return out.data
