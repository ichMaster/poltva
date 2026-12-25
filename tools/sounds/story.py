"""What breaks, shuts and is pulled in the story, the last line on the wall, and the menu.

People speak while most of this is heard. So the loud moments are short, and what lasts lies
mostly below 700 Hz, where a voice needs little.
"""

import numpy as np

from synth import (
    RATE, Track, bubble, bubbles, fall, filtered, grains, hiss, high, joined, knock, low, moving_band, plate,
    ringing, rod, rough, samples, shape, spread, times, unit, varied, vault, wander,
)

# Partials: frequency, time to fall by 60 dB, weight.
# Blocks of stone as large as a person, wedged into each other.
STONE = [
    (52.0, 0.34, 1.0), (78.0, 0.30, 0.95), (117.0, 0.24, 0.85), (176.0, 0.18, 0.75), (262.0, 0.13, 0.65), (405.0, 0.09, 0.55),
    (640.0, 0.06, 0.45), (1010.0, 0.04, 0.35), (1650.0, 0.025, 0.25), (2700.0, 0.015, 0.15),
]
# The spindle, the wheel and the frame of a gate: thick iron that is bolted to a wall.
IRON = [
    (86.0, 0.20, 0.8), (137.0, 0.24, 0.9), (216.0, 0.26, 1.0), (343.0, 0.25, 0.9), (528.0, 0.22, 0.8), (815.0, 0.18, 0.7),
    (1290.0, 0.14, 0.5), (2040.0, 0.10, 0.35), (3260.0, 0.06, 0.2), (4900.0, 0.03, 0.12),
]
# A plank of the length of a person, nailed at its ends.
PLANK = [
    (148.0, 0.10, 0.9), (262.0, 0.09, 1.0), (418.0, 0.075, 0.9), (655.0, 0.06, 0.8), (980.0, 0.045, 0.65), (1480.0, 0.03, 0.5),
    (2260.0, 0.02, 0.35), (3400.0, 0.012, 0.2),
]
# The beams of a floor that thirty people live on.
BEAM = [
    (64.0, 0.20, 0.8), (103.0, 0.18, 1.0), (161.0, 0.15, 1.0), (247.0, 0.12, 0.85), (372.0, 0.10, 0.7), (566.0, 0.075, 0.55),
    (870.0, 0.05, 0.4), (1340.0, 0.035, 0.25), (2100.0, 0.02, 0.15),
]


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
    body = unit(ringing(force.data, varied(rng, partials, 0.06), length))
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
    crack = 0.8 * unit(_break(rng, 0.9, STONE[2:], 0.0016, 0.10, 260.0, 1900.0)) + 0.9 * unit(burst) + 0.22 * unit(ground)
    # So loud that the ear no longer follows it.
    out.add(np.tanh(3.0 * crack), 0.004, 1.0)
    for at, strength in ((0.15, 0.32), (0.24, 0.20), (0.49, 0.36), (0.76, 0.20), (0.99, 0.26)):
        out.add(unit(_break(rng, 0.7, STONE[1:], spread(rng, 0.0016, 0.25), 0.12, 300.0, 1900.0)), at, strength)
    # Blocks that move against each other under their load.
    grinding = moving_band(rng, length, 170.0 * 2.0 ** (0.35 * wander(rng, length, 5.0)), 2.0)
    grinding *= np.maximum(0.6 + 0.55 * wander(rng, length, 24.0), 0.0)
    grinding *= shape(length, (0.0, 0.0), (0.12, 0.7), (0.9, 1.0), (1.9, 0.45), (2.6, 0.0), (length, 0.0))
    out.add(unit(grinding), 0.0, 0.20)
    gravel = shape(length, (0.0, 0.0), (0.06, 170.0), (0.9, 120.0), (2.0, 45.0), (3.0, 0.0), (length, 0.0))
    out.add(unit(grains(rng, length, gravel, 420.0, 2600.0, 0.014)), 0.0, 0.11)
    for at, size in ((1.12, 0.6), (1.55, 1.0), (2.02, 0.8), (2.38, 0.35)):
        # A block knocks against another one on its way down.
        out.add(unit(ringing(knock(0.003), varied(rng, STONE[2:], 0.08), 0.4)), at - rng.uniform(0.10, 0.16), 0.20 * size)
        out.add(unit(_splash(rng, length - at, size)), at, 0.36 * size ** 0.5)
    pressure = filtered(hiss(rng, length), joined(high(40.0), low(130.0), low(260.0)))
    pressure *= shape(length, (0.0, 0.0), (0.3, 0.7), (1.8, 1.0), (3.0, 0.5), (length, 0.0))
    out.add(unit(pressure), 0.0, 0.16)
    return vault(out.data, 0.24, length, size=6.0, decay=1.4)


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
    # The echo of the end is heard at the start.
    echo = vault(np.concatenate((out, np.zeros(samples(1.6)))), 0.5, size=6.0, decay=1.4)
    return Track(length, loop=True).add(echo).data


def _level(sound):
    """With a mean strength of 1. For a noise that lasts this says more than its peak."""
    return sound / np.std(sound)


def gates_jam(rng, _variant):
    """She throws herself at the wheel: the slack in the teeth, a short groan of the spindle,
    and then the iron stops dead."""
    length = 1.1
    out = Track(length)
    out.add(unit(ringing(rough(rng, 0.0012), varied(rng, IRON[3:], 0.05), 0.2)), 0.015, 0.28)
    part = 0.42
    rate = shape(part, (0.0, 46.0), (0.22, 78.0), (part, 40.0))
    force = _slips(rng, part, rate, shape(part, (0.0, 0.15), (0.10, 0.6), (0.36, 1.0), (part, 0.7)), 0.0015)
    out.add(unit(ringing(force, varied(rng, IRON[1:], 0.04), 0.7)), 0.07, 0.26)
    stop = 0.49
    # Teeth hit teeth, and the whole frame takes the blow.
    teeth = filtered(hiss(rng, 0.2), joined(high(900.0), low(4200.0))) * fall(0.2, 0.0004, 0.045)
    out.add(unit(teeth), stop, 0.60)
    out.add(unit(ringing(rough(rng, 0.0008), varied(rng, IRON, 0.03), 0.6)), stop, 1.0)
    out.add(unit(ringing(knock(0.007), [(94.0, 0.14, 0.9), (148.0, 0.12, 1.0), (231.0, 0.10, 0.6)], 0.4)), stop, 0.60)
    out.add(unit(ringing(rough(rng, 0.0012), varied(rng, IRON[2:], 0.04), 0.4)), stop + 0.052, 0.22)
    rust = shape(length, (0.0, 0.0), (stop, 0.0), (stop + 0.04, 130.0), (0.95, 0.0), (length, 0.0))
    out.add(unit(grains(rng, length, rust, 1500.0, 5000.0, 0.008)), 0.0, 0.05)
    return vault(out.data, 0.24, length, size=5.0, decay=0.9)


# When each of the three leaves is down, and how hard it hits.
LEAVES = ((0.72, 0.88), (1.27, 0.94), (1.88, 1.0))


def gates_shut(rng, _variant):
    """Three leaves of iron run down in their grooves, faster and faster, and hit the sill one
    after the other. Then the water stands."""
    length = 3.4
    out = Track(length)
    for number, (down, strength) in enumerate(LEAVES):
        way = 0.62
        t = times(way)
        faster = (t / way) ** 1.6
        force = _slips(rng, way, 24.0 + 130.0 * faster, 0.1 + 0.9 * faster, 0.0011, 0.35)
        rails = unit(ringing(force, varied(rng, IRON[3:], 0.06), way))
        scrape = unit(moving_band(rng, way, 420.0 + 700.0 * faster, 1.5) * faster)
        out.add(rails, down - way, 0.10 * strength)
        out.add(scrape, down - way, 0.05 * strength)
        # Each leaf has a tone of its own, and the water on both sides swallows it.
        leaf = plate(rng, 61.0 * (1.0, 1.12, 0.92)[number], 34, 1.25, 0.95, 5.0)
        hit = 0.60 * unit(ringing(rough(rng, 0.0009), leaf, 1.4))
        hit += Track(1.4).add(unit(ringing(rough(rng, 0.0007), varied(rng, IRON, 0.05), 0.6)), 0.0, 0.55).data
        hit += 0.60 * unit(ringing(knock(0.009), [(44.0, 0.36, 0.6), (67.0, 0.32, 0.8), (101.0, 0.26, 1.0), (158.0, 0.18, 0.7)], 1.4))
        out.add(np.tanh(2.4 * hit), down, strength)
        out.add(unit(_splash(rng, length - down, 0.7)), down + 0.01, 0.11 * strength)
    settle = shape(length, (0.0, 0.0), (1.9, 0.0), (2.1, 90.0), (2.7, 14.0), (2.95, 0.0), (length, 0.0))
    out.add(unit(bubbles(rng, length, settle, 4.0, 18.0, 0.8, rise=0.2)), 0.0, 0.10)
    return vault(out.data, 0.24, length, size=6.0, decay=1.4)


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
    return vault(np.tanh(1.5 * out.data), 0.22, length, size=6.0, decay=1.3)


# When the mass of the floor hits the water.
TIER_HITS = 2.05


def _chains(rng, length, density, lowest=520.0, highest=3400.0):
    """Links that run over each other and over an edge."""
    track = Track(length)
    links = [varied(rng, rod(spread(rng, 410.0, 0.2), 0.09, 6.0, 0.3), 0.05) for _ in range(6)]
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
        jerk = unit(ringing(rough(rng, 0.0014), varied(rng, IRON[1:], 0.07), 0.6))
        out.add(jerk, at, 0.36 * strength)
        out.add(unit(_break(rng, 0.6, BEAM, 0.0020, 0.12, 320.0, 2100.0)), at + rng.uniform(0.01, 0.04), 0.42 * strength)
    running = shape(length, (0.0, 0.0), (0.5, 8.0), (1.0, 26.0), (1.4, 120.0), (1.95, 170.0), (2.6, 24.0), (4.0, 5.0), (length, 0.0))
    out.add(unit(_chains(rng, length, running)), 0.0, 0.13)
    left = length - TIER_HITS
    mass = ringing(knock(0.022), [(29.0, 0.9, 0.7), (41.0, 0.8, 0.9), (60.0, 0.6, 1.0), (88.0, 0.42, 0.8), (131.0, 0.30, 0.6), (197.0, 0.2, 0.4)], 1.6)
    hit = Track(left).add(unit(mass), 0.0, 0.7).add(unit(_splash(rng, left, 3.2)), 0.0, 0.9)
    for at in (0.0, 0.03):
        hit.add(unit(ringing(knock(0.0024), varied(rng, BEAM[1:], 0.09), 0.5)), at, 0.55)
    out.add(np.tanh(2.0 * hit.data * shape(left, (0.0, 1.0), (0.10, 1.0), (0.45, 0.42), (left, 0.42))), TIER_HITS, 1.0)
    # The floor was tilted: its other end comes down a little later.
    out.add(unit(_splash(rng, left - 0.27, 2.0)), TIER_HITS + 0.27, 0.42)
    out.add(unit(ringing(knock(0.0030), varied(rng, BEAM[1:], 0.09), 0.5)), TIER_HITS + 0.28, 0.25)
    # What was thrown up falls back, and a wave goes along the walls.
    wave = moving_band(rng, left, shape(left, (0.0, 520.0), (0.6, 760.0), (left, 330.0)), 2.0)
    wave *= shape(left, (0.0, 0.0), (0.45, 1.0), (1.2, 0.55), (2.6, 0.16), (left, 0.0))
    out.add(unit(wave), TIER_HITS, 0.20)
    # Beams that float knock against each other.
    for at, strength in ((3.18, 0.8), (3.44, 0.45), (3.95, 0.6), (4.42, 0.35)):
        out.add(unit(ringing(knock(0.0035), varied(rng, BEAM[1:], 0.08), 0.5)), at, 0.12 * strength)
    return vault(out.data, 0.26, length, size=14.0, decay=2.0)


def cable_pull(rng, _variant):
    """She hangs her weight on the cable: rope runs over a wheel, tightens and creaks."""
    length = 1.05
    out = Track(length)
    handle = [(410.0, 0.035, 0.9), (690.0, 0.03, 1.0), (1130.0, 0.022, 0.7), (1840.0, 0.015, 0.4)]
    out.add(unit(ringing(knock(0.0020), varied(rng, handle, 0.05), 0.15)), 0.012, 0.35)
    part = 0.50
    speed = shape(part, (0.0, 0.0), (0.12, 1.0), (0.32, 0.8), (part, 0.0))
    fibres = moving_band(rng, part, 620.0 + 850.0 * speed, 1.5)
    fibres *= speed * np.maximum(0.65 + 0.5 * wander(rng, part, 65.0), 0.0)
    out.add(unit(fibres), 0.04, 0.40)
    # The wheel wants oil: a thin tone that is not steady.
    pitch = 940.0 * 2.0 ** (0.16 * speed + 0.03 * wander(rng, part, 18.0))
    tone = 2.0 * np.pi * np.cumsum(pitch) / RATE
    squeak = (np.sin(tone) + 0.5 * np.sin(2.0 * tone + 1.0) + 0.25 * np.sin(3.0 * tone)) * speed ** 2
    out.add(unit(squeak * np.maximum(0.6 + 0.5 * wander(rng, part, 40.0), 0.0)), 0.04, 0.12)
    part = 0.46
    rate = shape(part, (0.0, 24.0), (0.26, 74.0), (part, 58.0))
    strain = _slips(rng, part, rate, shape(part, (0.0, 0.15), (0.28, 1.0), (part, 0.25)), 0.0013, 0.2)
    rope = [(235.0, 0.05, 0.7), (372.0, 0.05, 1.0), (590.0, 0.045, 1.0), (905.0, 0.035, 0.8), (1420.0, 0.025, 0.5), (2300.0, 0.015, 0.25)]
    out.add(unit(ringing(strain, varied(rng, rope, 0.05), 0.6)), 0.34, 0.80)
    out.add(unit(ringing(knock(0.0060), [(104.0, 0.12, 1.0), (171.0, 0.10, 0.8), (290.0, 0.07, 0.5)], 0.3)), 0.62, 0.45)
    return vault(out.data, 0.16, length)


# A small block of hard wood that is held between two fingers.
CLICK = [
    (820.0, 0.060, 0.45), (1310.0, 0.052, 1.0), (2060.0, 0.036, 0.75), (2840.0, 0.024, 0.45), (3900.0, 0.014, 0.25),
    (5300.0, 0.008, 0.12),
]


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
    chalk = [(930.0, 0.012, 0.6), (1740.0, 0.010, 1.0), (2900.0, 0.008, 0.8), (4600.0, 0.005, 0.5)]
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
    return vault(out.data, 0.10, length)
