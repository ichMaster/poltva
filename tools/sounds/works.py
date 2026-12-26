"""What slides, turns, is wound and lands in the level: gates, doors, winches, lids, the ferry. And the
small things that pass through her hands: the map, matches."""

import numpy as np

from body import creak
from synth import (
    RATE, Track, bubbles, contacts, fall, filtered, grains, high, hiss, joined, knock, low, modes, moving_band, ringing,
    rough, rustle, samples, shape, unit, varied, wander,
)

# What stands in the level is always the same, so its partials are drawn once.
THINGS = np.random.default_rng(1888)
# Nine bars as thick as a thumb, riveted into bands: each of them rings a little against the others.
BARS = modes(THINGS, 190.0, 8400.0, 78, 230.0, -0.12, 0.4, 0.70)
# An iron rail that is let into brick, and the frame around an opening.
RAIL = modes(THINGS, 240.0, 6800.0, 50, 48.0, 0.15, 0.35, 0.12)
# A door of planks as wide as a cart.
DOOR = modes(THINGS, 92.0, 4600.0, 58, 10.0, 0.0, 0.3, 0.11)
# The spindle and the gear of a gate: thick iron that is bolted to a wall.
GEAR = modes(THINGS, 118.0, 6200.0, 60, 58.0, 0.08, 0.3, 0.20)
# The drum of a winch: wood with an iron rim, on the beam of a floor.
DRUM = modes(THINGS, 125.0, 4400.0, 50, 12.0, -0.05, 0.3, 0.09)
# The floor on which twenty people live, as a whole.
FLOOR = modes(THINGS, 48.0, 2600.0, 52, 9.0, 0.12, 0.2, 0.22)
# The boat, a hollow shell of thin boards.
HULL = modes(THINGS, 96.0, 3300.0, 48, 9.0, 0.10, 0.25, 0.13)
BRICK = modes(THINGS, 125.0, 6200.0, 48, 7.0, -0.10, 0.35)


def _around(force, partials):
    """A ringing body on a loop."""
    length = len(force) / RATE
    longer = np.concatenate((force, np.zeros(samples(0.5))))
    return Track(length, loop=True).add(ringing(longer, partials, length + 0.5)).data


def _clack(rng, partials, width, length=0.4):
    """Two heavy things meet: one contact and a second, weaker one."""
    force = Track(length).add(rough(rng, width)).add(rough(rng, 0.7 * width), rng.uniform(0.004, 0.016), rng.uniform(0.15, 0.45))
    return unit(ringing(force.data, varied(rng, partials, 0.03, 0.6), length))


def _links(rng, length, density, lowest=430.0):
    """Links of a chain or a rope of wire that settle against each other."""
    force = Track(length)
    for place in np.flatnonzero(rng.random(samples(length)) < density / RATE):
        force.add(rough(rng, rng.uniform(0.0002, 0.0007)), place / RATE, rng.uniform(0.15, 1.0) ** 1.8)
    return unit(ringing(force.data, modes(rng, lowest, 6200.0, 40, 75.0, 0.15, 0.4, 0.12), length))


# The gate of the footbridge. The leaf goes as smoothstep(time / door_open_s).
DOOR_S = 1.5


def bars_slide(rng, _variant):
    """The lock is thrown back, and the leaf of bars rolls sideways into the wall. It is fastest in
    the middle, and it is nearly still when it arrives: the stop has a sound of its own."""
    length = DOOR_S + 0.05
    share = np.clip(np.arange(samples(length)) / samples(DOOR_S), 0.0, 1.0)
    speed = 4.0 * share * (1.0 - share)
    out = Track(length)
    out.add(_clack(rng, RAIL, 0.0009), 0.004, 0.55)
    # Two small wheels on a rusty rail: they grind, and at each joint of the rail the bars jump.
    unsteady = np.maximum(0.8 + 0.35 * wander(rng, length, 16.0), 0.1)
    grinding = contacts(rng, length, 5200.0 * speed * unsteady, 0.00045)
    out.add(unit(ringing(grinding, varied(rng, RAIL + BARS[::3], 0.02), length)), 0.0, 0.45)
    rumble = moving_band(rng, length, 130.0 + 260.0 * speed, 1.4) * speed * unsteady
    out.add(unit(rumble), 0.0, 0.22)
    jumps = Track(length)
    way = np.cumsum(speed) / np.sum(speed)
    for joint in (0.09, 0.31, 0.52, 0.55, 0.77, 0.93):
        jumps.add(rough(rng, 0.0007), np.searchsorted(way, joint) / RATE, rng.uniform(0.5, 1.0))
    for place in np.flatnonzero(rng.random(samples(length)) < 60.0 * speed / RATE):
        jumps.add(rough(rng, 0.0004), place / RATE, 0.45 * rng.random() ** 2)
    out.add(unit(ringing(jumps.data, varied(rng, BARS, 0.02, 0.6), length)), 0.0, 0.62)
    # A dry axle.
    tone = 1050.0 * 2.0 ** (0.35 * speed + 0.05 * wander(rng, length, 14.0))
    out.add(unit(_squeal(rng, length, tone, speed ** 1.5 * np.maximum(wander(rng, length, 5.0), 0.0))), 0.0, 0.10)
    return out.data * shape(length, (0.0, 1.0), (DOOR_S - 0.06, 1.0), (length, 0.0))


def _squeal(rng, length, tone, strength):
    """Metal that sticks and slips so fast that it is a tone, but not a clean one."""
    way = np.cumsum(tone) / RATE
    slips = Track(length)
    for number in range(1, int(way[-1]) + 1):
        place = np.searchsorted(way, number + 0.05 * rng.uniform(-1.0, 1.0))
        if place < len(way) and strength[place] > 0.0:
            slips.add(knock(0.0003), place / RATE, strength[place] * rng.uniform(0.6, 1.0))
    return ringing(slips.data, modes(rng, 750.0, 7200.0, 30, 30.0, 0.25, 0.4), length)


def bars_stop(rng, _variant):
    """The leaf of bars runs against its stop in the wall and trembles."""
    length = 1.1
    force = Track(length).add(rough(rng, 0.0008)).add(rough(rng, 0.0006), 0.021, 0.5).add(rough(rng, 0.0005), 0.058, 0.22)
    ring = unit(ringing(force.data, varied(rng, BARS, 0.015, 0.6), length))
    rattle = unit(ringing(contacts(rng, length, 420.0 * fall(length, 0.002, 0.5), 0.0004), varied(rng, BARS, 0.02, 0.8), length))
    wall = unit(ringing(knock(0.0035), varied(rng, BRICK, 0.05), length))
    return ring + 0.24 * rattle + 0.55 * wall


def door_open(rng, _variant):
    """The door of the upper walkway: an iron bolt is thrown back, the heavy leaf of planks slides
    aside on its rail, creaks, and runs against the post."""
    length = 2.5
    out = Track(length)
    share = np.clip(np.arange(samples(length)) / samples(DOOR_S), 0.0, 1.0)
    speed = np.sin(np.pi * share)
    # The bolt scrapes out of its staple and hits the end of its way.
    drawn = shape(0.12, (0.0, 0.0), (0.02, 1.0), (0.09, 0.7), (0.12, 0.0))
    out.add(unit(ringing(contacts(rng, 0.12, 6500.0 * drawn, 0.0003), RAIL, 0.25)), 0.0, 0.26)
    out.add(_clack(rng, RAIL, 0.0007), 0.095, 0.55)
    out.add(_clack(rng, DOOR, 0.0030), 0.10, 0.40)
    unsteady = np.maximum(0.8 + 0.4 * wander(rng, length, 11.0), 0.05)
    grinding = contacts(rng, length, 3000.0 * speed * unsteady, 0.0009)
    out.add(unit(ringing(grinding, varied(rng, DOOR + RAIL[::4], 0.03), length)), 0.0, 0.34)
    rumble = moving_band(rng, length, 95.0 + 170.0 * speed, 1.3) * speed * unsteady
    out.add(unit(rumble), 0.0, 0.34)
    for at, lasting, gain in ((0.20, 0.32, 0.20), (0.78, 0.50, 0.28)):
        out.add(creak(rng, length, at, lasting, 38.0, 92.0), 0.0, gain)
    # Planks on both sides of the rail knock while it moves.
    for _ in range(9):
        at = rng.uniform(0.25, 1.4)
        out.add(_clack(rng, DOOR, 0.0016, 0.25), at, 0.16 * np.sin(np.pi * at / DOOR_S) * rng.random())
    out.add(_clack(rng, DOOR, 0.0018), DOOR_S, 1.5)
    out.add(_clack(rng, RAIL, 0.0008), DOOR_S + 0.012, 0.60)
    out.add(unit(ringing(knock(0.010), modes(rng, 58.0, 240.0, 9, 6.0, 0.5), 0.5)), DOOR_S, 0.40)
    dust = shape(length, (0.0, 0.0), (DOOR_S, 0.0), (DOOR_S + 0.05, 130.0), (2.2, 6.0), (length, 0.0))
    out.add(unit(grains(rng, length, dust, 1400.0, 6500.0, 0.007)), 0.0, 0.05)
    return out.data


# The sluice.


def gate_wheel(rng, _variant):
    """Two hands turn a wheel of iron: it has to be torn loose, then the pawl clicks and the spindle
    groans in its nut."""
    length = 1.5
    out = Track(length)
    out.add(_clack(rng, GEAR[20:], 0.0018), 0.01, 0.35)
    part = 0.95
    speed = shape(part, (0.0, 0.1), (0.10, 0.35), (0.20, 1.0), (0.7, 0.85), (part, 0.0))
    # Grease and rust: the nut sticks and slips, not evenly.
    rate = 34.0 + 46.0 * speed * (1.0 + 0.10 * wander(rng, part, 6.0))
    way = np.cumsum(rate) / RATE
    slips = Track(part)
    for number in range(1, int(way[-1]) + 1):
        place = np.searchsorted(way, number + 0.16 * rng.uniform(-1.0, 1.0))
        if place < len(way):
            slips.add(rough(rng, rng.uniform(0.0007, 0.0018)), place / RATE, speed[place] * rng.uniform(0.3, 1.0))
    out.add(unit(ringing(slips.data, varied(rng, GEAR, 0.03, 0.6), part + 0.3)), 0.10, 0.60)
    out.add(unit(_squeal(rng, part, 620.0 * 2.0 ** (0.25 * speed + 0.05 * wander(rng, part, 9.0)), speed * np.maximum(0.3 + wander(rng, part, 6.0), 0.0))), 0.10, 0.16)
    for at in (0.32, 0.55, 0.77, 0.98):
        out.add(_clack(rng, GEAR[12:], 0.0006, 0.3), at + rng.uniform(-0.02, 0.02), rng.uniform(0.55, 0.85))
    return out.data


def gate_run(rng, _variant):
    """A leaf of planks as high as two men goes up in its iron grooves, and another one goes down.
    Teeth turn slowly over a rack, wood drags along iron, water runs off."""
    length = 3.2
    teeth = Track(length, loop=True)
    count = 13
    for number in range(count):
        at = (number + 0.10 * rng.uniform(-1.0, 1.0)) * length / count
        hard = rng.uniform(0.45, 1.0)
        teeth.add(rough(rng, 0.0016), at, hard)
        teeth.add(rough(rng, 0.0009), at + rng.uniform(0.03, 0.07), 0.4 * hard * rng.random())
    out = Track(length, loop=True)
    out.add(unit(_around(teeth.data, varied(rng, GEAR, 0.02))), 0.0, 0.62)
    load = np.maximum(0.62 + 0.42 * wander(rng, length, 4.0, loop=True), 0.08)
    dragging = contacts(rng, length, 1500.0 * load, 0.0016)
    out.add(unit(_around(dragging, varied(rng, DOOR + GEAR[::3], 0.03))), 0.0, 0.40)
    rumble = moving_band(rng, length, 105.0 * 2.0 ** (0.3 * wander(rng, length, 3.0, loop=True)), 1.5, loop=True) * load
    out.add(unit(rumble), 0.0, 0.34)
    groan = Track(length, loop=True)
    for start in (0.45, 1.95):
        groan.add(creak(rng, 1.1, 0.03, rng.uniform(0.6, 0.9), 24.0, 58.0), start, rng.uniform(0.6, 1.0))
    out.add(unit(groan.data), 0.0, 0.26)
    runs = moving_band(rng, length, 1500.0 * 2.0 ** (0.25 * wander(rng, length, 5.0, loop=True)), 1.8, loop=True)
    out.add(unit(runs), 0.0, 0.07)
    drops = bubbles(rng, length, 90.0 * np.maximum(0.8 + 0.5 * wander(rng, length, 4.0, loop=True), 0.1), 0.5, 3.6, 0.6, loop=True, rise=0.25)
    out.add(unit(drops), 0.0, 0.16)
    return out.data


def gate_stop(rng, _variant):
    """One leaf comes down on its sill of stone, the other one stops at the top."""
    length = 1.8
    out = Track(length)
    out.add(unit(ringing(knock(0.0065), modes(rng, 54.0, 420.0, 16, 8.0, 0.35), 0.9)), 0.0, 0.70)
    out.add(_clack(rng, DOOR, 0.0026, 0.6), 0.0, 0.85)
    out.add(_clack(rng, GEAR, 0.0010, 0.7), 0.055, 0.55)
    out.add(_clack(rng, GEAR[10:], 0.0008, 0.5), 0.19, 0.20)
    pressed = shape(length, (0.0, 0.0), (0.03, 1.0), (0.35, 0.35), (1.1, 0.0), (length, 0.0))
    out.add(unit(moving_band(rng, length, 900.0 + 700.0 * pressed, 2.0) * pressed), 0.0, 0.16)
    out.add(unit(bubbles(rng, length, 520.0 * pressed, 0.7, 4.5, 0.6, rise=0.25)), 0.0, 0.20)
    return out.data


# The lowest tier of the hall, lifted by four winches.


def winch(rng, _variant):
    """Somebody turns a hand winch under load: the pawl falls from tooth to tooth, the drum of wood
    turns on a dry axle, the rope lays itself down in turns and tightens."""
    length, turns, pawls = 3.6, 3, 8
    t = np.arange(samples(length)) / samples(length)
    uneven = 0.30 * np.sin(2.0 * np.pi * turns * t) + 0.10 * wander(rng, length, 2.0, loop=True)
    speed = 1.0 + uneven - np.mean(uneven)
    way = np.cumsum(speed) / len(t)
    pawl, teeth = Track(length, loop=True), Track(length, loop=True)
    for number in range(turns * pawls):
        at = np.searchsorted(way, (number + 0.4) / (turns * pawls)) / RATE + rng.uniform(-0.006, 0.006)
        hard = rng.uniform(0.5, 1.0)
        pawl.add(rough(rng, 0.0007), at, hard)
        pawl.add(rough(rng, 0.0004), at + rng.uniform(0.006, 0.018), 0.35 * hard * rng.random())
    for number in range(turns * pawls * 4):
        at = np.searchsorted(way, (number + 0.5) / (turns * pawls * 4)) / RATE
        teeth.add(knock(rng.uniform(0.0007, 0.0020)), at + rng.uniform(-0.008, 0.008), rng.uniform(0.2, 1.0))
    out = Track(length, loop=True)
    out.add(unit(_around(pawl.data, varied(rng, RAIL + DRUM[::2], 0.02))), 0.0, 1.0)
    out.add(unit(_around(teeth.data, varied(rng, DRUM + GEAR[::3], 0.02))), 0.0, 0.26)
    strain = np.maximum(speed - 0.55, 0.0) ** 1.5
    rope = contacts(rng, length, 1500.0 * strain * np.maximum(0.7 + 0.5 * wander(rng, length, 9.0, loop=True), 0.0), 0.0009)
    out.add(unit(_around(rope, modes(rng, 260.0, 3600.0, 34, 8.0, 0.2, 0.3))), 0.0, 0.24)
    axle = Track(length, loop=True)
    for turn in range(turns):
        lasting = rng.uniform(0.34, 0.55)
        axle.add(creak(rng, 0.8, 0.02, lasting, 60.0, 150.0), (turn + 0.12) * length / turns, rng.uniform(0.5, 1.0))
    out.add(unit(axle.data), 0.0, 0.25)
    return out.data


def tier_lifts(rng, _variant):
    """The ropes take the weight: they tighten one after another, the beams creak, the whole floor
    comes off its rests."""
    length = 2.4
    out = Track(length)
    for at, gain in ((0.03, 0.6), (0.31, 0.45), (0.52, 0.7)):
        out.add(_clack(rng, FLOOR, 0.0042, 0.6), at, 0.75 * gain)
        out.add(_clack(rng, GEAR, 0.0013, 0.4), at + rng.uniform(0.0, 0.02), 0.32 * gain)
    for at, lasting, slow, fast, gain in ((0.12, 0.75, 17.0, 44.0, 0.50), (0.62, 0.95, 24.0, 66.0, 0.62), (1.35, 0.7, 40.0, 22.0, 0.34)):
        slips = Track(length)
        place = at
        while place < min(at + lasting, length - 0.1):
            way = (place - at) / lasting
            slips.add(rough(rng, rng.uniform(0.0016, 0.0034)), place, rng.uniform(0.4, 1.0) * np.sin(np.pi * way) ** 0.7)
            place += rng.uniform(0.75, 1.25) / (slow + (fast - slow) * way)
        out.add(unit(ringing(slips.data, varied(rng, FLOOR + DOOR[8:], 0.05, 0.6), length)), 0.0, gain)
    out.add(_links(rng, length, shape(length, (0.0, 40.0), (0.55, 70.0), (1.4, 12.0), (length, 0.0))), 0.0, 0.16)
    # What stands on it moves a little: pots, a bucket.
    for _ in range(5):
        out.add(_clack(rng, BARS[24:], 0.0009, 0.25), rng.uniform(0.35, 1.5), 0.10 * rng.random())
    return out.data


def tier_land(rng, _variant):
    """The floor comes down on its rests, one end first, and the chains and ropes go slack."""
    length = 2.2
    out = Track(length)
    for at, gain in ((0.0, 1.0), (0.13, 0.62), (0.22, 0.30)):
        out.add(unit(ringing(knock(0.011), modes(rng, 41.0, 260.0, 14, 7.0, 0.35, 0.2, 0.5), 1.0)), at, 0.62 * gain)
        out.add(_clack(rng, FLOOR + DOOR[10:], 0.0030, 0.6), at, 0.80 * gain)
    out.add(_links(rng, length, shape(length, (0.0, 0.0), (0.05, 170.0), (0.5, 55.0), (1.4, 8.0), (length, 0.0))), 0.0, 0.26)
    out.add(creak(rng, length, 0.42, 0.55, 48.0, 20.0), 0.0, 0.22)
    for _ in range(6):
        out.add(_clack(rng, BARS[24:], 0.0008, 0.25), 0.02 + 0.5 * rng.random() ** 2, 0.14 * rng.random())
    dust = shape(length, (0.0, 0.0), (0.05, 180.0), (0.8, 25.0), (length, 0.0))
    out.add(unit(grains(rng, length, dust, 1200.0, 5500.0, 0.008)), 0.0, 0.05)
    return out.data


def lid_shut(rng, _variant):
    """A lid of planks falls over an opening of the floor and jumps once."""
    length = 1.2
    out = Track(length)
    for at, gain, width in ((0.015, 1.0, 0.0008), (0.015 + rng.uniform(0.10, 0.14), 0.32, 0.0026), (0.21 + rng.uniform(0.0, 0.03), 0.13, 0.0030)):
        out.add(_clack(rng, DOOR, width, 0.5), at, gain)
        out.add(unit(ringing(knock(0.0065), modes(rng, 66.0, 330.0, 12, 5.0, 0.4, 0.4, 0.12), 0.6)), at, 0.40 * gain)
    # The air under it is pressed out through the gaps.
    puff = moving_band(rng, length, shape(length, (0.0, 700.0), (0.05, 420.0), (length, 250.0)), 1.6)
    out.add(unit(puff * fall(length, 0.004, 0.22)), 0.012, 0.22)
    out.add(_clack(rng, RAIL, 0.0006, 0.4), 0.03, 0.18)
    dust = shape(length, (0.0, 0.0), (0.04, 150.0), (0.5, 18.0), (length, 0.0))
    out.add(unit(grains(rng, length, dust, 1300.0, 6000.0, 0.007)), 0.0, 0.06)
    return out.data


# When an opened lid meets the rail behind it.
LEANS_AT = 0.80


def lid_open(rng, _variant):
    """The lid is lifted by its ring, creaks in its hinges and is leaned against the rail."""
    length = 1.6
    out = Track(length)
    out.add(_clack(rng, BARS[20:], 0.0006, 0.3), 0.01, 0.30)
    out.add(_clack(rng, DOOR, 0.0030, 0.4), 0.09, 0.30)
    out.add(creak(rng, length, 0.12, rng.uniform(0.50, 0.60), 42.0, 118.0), 0.0, 0.30)
    out.add(_clack(rng, DOOR, 0.0017, 0.5), LEANS_AT, 1.3)
    out.add(_clack(rng, DOOR, 0.0030, 0.4), LEANS_AT + rng.uniform(0.08, 0.12), 0.25)
    out.add(unit(ringing(knock(0.008), modes(rng, 72.0, 300.0, 10, 6.0, 0.4), 0.5)), LEANS_AT, 0.35)
    return out.data


# The ferry.


def ferry_start(rng, _variant):
    """The mooring rope comes off its post, a hand pushes the boat away from the jetty."""
    length = 1.5
    out = Track(length)
    loosened = shape(length, (0.0, 0.0), (0.05, 1.0), (0.24, 0.5), (0.36, 0.0), (length, 0.0))
    rope = contacts(rng, length, 2600.0 * loosened * np.maximum(0.6 + 0.6 * wander(rng, length, 22.0), 0.0), 0.0007)
    out.add(unit(ringing(rope, modes(rng, 300.0, 3800.0, 34, 7.0, 0.1, 0.3), length)), 0.0, 0.42)
    # The end of the rope falls into the boat.
    out.add(_clack(rng, HULL, 0.0050, 0.5), 0.44, 0.62)
    out.add(_clack(rng, HULL, 0.0032, 0.5), 0.63, 0.30)
    out.add(creak(rng, length, 0.50, 0.42, 26.0, 58.0), 0.0, 0.24)
    pushes = shape(length, (0.0, 0.0), (0.45, 0.0), (0.80, 1.0), (1.2, 0.45), (length, 0.0))
    out.add(unit(moving_band(rng, length, 330.0 + 520.0 * pushes, 2.0) * pushes), 0.0, 0.32)
    out.add(unit(bubbles(rng, length, 330.0 * pushes, 0.9, 9.0, 0.7, rise=0.25)), 0.0, 0.34)
    return out.data


def ferry_run(rng, _variant):
    """Hand over hand along the rope: at each pull the boat gains speed, the water parts at its bow and
    gurgles under the boards, the rope runs through its ring."""
    length, pulls = 4.2, 3
    out = Track(length, loop=True)
    t = np.arange(samples(length)) / samples(length)
    pull = np.maximum(np.sin(2.0 * np.pi * (pulls * t + 0.02 * wander(rng, length, 0.8, loop=True))), 0.0) ** 0.8
    # The boat follows each pull later and more softly.
    way = 0.55 + 0.30 * np.sin(2.0 * np.pi * pulls * (t - 0.09)) + 0.10 * wander(rng, length, 1.4, loop=True)
    bow = moving_band(rng, length, 520.0 + 640.0 * way, 2.0, loop=True) * way ** 1.5 * np.maximum(0.8 + 0.3 * wander(rng, length, 9.0, loop=True), 0.1)
    out.add(unit(bow), 0.0, 0.42)
    out.add(unit(bubbles(rng, length, 240.0 * way ** 2, 0.7, 6.5, 0.6, loop=True, rise=0.25)), 0.0, 0.46)
    out.add(unit(bubbles(rng, length, 7.0 * way, 7.0, 15.0, 0.6, loop=True, rise=0.3)), 0.0, 0.18)
    rope = contacts(rng, length, 2100.0 * pull * np.maximum(0.7 + 0.5 * wander(rng, length, 18.0, loop=True), 0.0), 0.0006)
    out.add(unit(_around(rope, modes(rng, 330.0, 4200.0, 34, 9.0, 0.1, 0.3))), 0.0, 0.26)
    boards = Track(length, loop=True)
    for number in range(pulls):
        at = (number + 0.07) * length / pulls
        boards.add(creak(rng, 0.9, 0.03, rng.uniform(0.35, 0.6), 30.0, 74.0), at, rng.uniform(0.4, 1.0))
        boards.add(_clack(rng, HULL, 0.0045, 0.4), at + rng.uniform(0.45, 0.8), rng.uniform(0.3, 0.8))
    out.add(unit(boards.data), 0.0, 0.26)
    return out.data


def ferry_land(rng, _variant):
    """The hull bumps against the jetty, rubs along it, and the water that came with it slaps."""
    length = 1.7
    out = Track(length)
    out.add(_clack(rng, HULL, 0.0042, 0.6), 0.004, 1.0)
    out.add(_clack(rng, DOOR, 0.0030, 0.5), 0.010, 0.45)
    out.add(_clack(rng, HULL, 0.0050, 0.5), 0.34, 0.30)
    out.add(creak(rng, length, 0.06, 0.40, 52.0, 24.0), 0.0, 0.30)
    slaps = shape(length, (0.0, 0.0), (0.12, 0.8), (0.24, 0.3), (0.46, 0.7), (0.72, 0.2), (0.98, 0.35), (1.5, 0.0), (length, 0.0))
    out.add(unit(moving_band(rng, length, 380.0 + 600.0 * slaps, 2.1) * slaps), 0.0, 0.34)
    out.add(unit(bubbles(rng, length, 360.0 * slaps, 0.9, 10.0, 0.7, rise=0.25)), 0.0, 0.38)
    # The rope is laid over the post again.
    out.add(unit(ringing(contacts(rng, 0.4, 2400.0 * fall(0.4, 0.05, 0.5), 0.0008), modes(rng, 260.0, 3000.0, 30, 7.0, 0.1), 0.45)), 0.78, 0.20)
    return out.data


# Where she goes.


def crawl(rng, variant):
    """Through a hole in a wall on hands and knees: the coat drags over broken brick, a hand and a
    knee come down in rubble, crumbs fall."""
    length = 1.7
    out = Track(length)
    drags = [(0.05, 0.55), (0.62, 0.50), (1.12, 0.42)] if variant == 1 else [(0.02, 0.42), (0.50, 0.62), (1.16, 0.40)]
    for at, part in drags:
        press = shape(part, (0.0, 0.0), (0.3 * part, 1.0), (0.7 * part, 0.6), (part, 0.0)) * np.maximum(0.65 + 0.5 * wander(rng, part, 17.0), 0.0)
        cloth = contacts(rng, part, 6800.0 * press, 0.00045)
        out.add(unit(ringing(cloth, modes(rng, 320.0, 5200.0, 40, 3.2, 0.15, 0.35), part)), at, 0.50)
        out.add(unit(rustle(rng, part, press, 520.0, 3800.0)), at, 0.24)
        knee = at + 0.72 * part
        out.add(_clack(rng, BRICK, 0.0040, 0.3), knee, 0.26 * rng.uniform(0.6, 1.0))
        rubble = Track(0.4)
        for _ in range(rng.integers(3, 8)):
            rubble.add(rough(rng, rng.uniform(0.0003, 0.0009)), rng.uniform(0.0, 0.16), rng.uniform(0.2, 1.0))
        out.add(unit(ringing(rubble.data, modes(rng, 700.0, 6500.0, 34, 11.0, 0.0, 0.4), 0.4)), knee + 0.01, 0.26)
    crumbs = shape(length, (0.0, 0.0), (0.3, 70.0), (1.2, 90.0), (1.5, 25.0), (length, 0.0))
    out.add(unit(grains(rng, length, crumbs, 1500.0, 6800.0, 0.006)), 0.0, 0.10)
    return out.data


def gangway_creak(rng, variant):
    """Old boards on brackets of iron take the weight of a step and give it back."""
    length = 1.2
    out = Track(length)
    at, lasting, slow, fast = ((0.02, 0.55, 30.0, 88.0), (0.05, 0.75, 22.0, 60.0), (0.02, 0.38, 48.0, 112.0))[variant - 1]
    out.add(creak(rng, length, at, lasting, slow, fast), 0.0, 1.0)
    out.add(creak(rng, length, at + lasting + 0.06, 0.24, 0.9 * fast, slow), 0.0, 0.42)
    out.add(_clack(rng, DOOR, 0.0040, 0.4), at + 0.4 * lasting, 0.22)
    out.add(_clack(rng, GEAR[16:], 0.0009, 0.3), at + 0.8 * lasting, 0.10)
    return out.data


# The lamps of the station, when the surge takes their current.


def lamp_crackle(rng, variant):
    """The current jumps over a bad contact: a few sparks that bite, and the tin around them."""
    length = 0.42
    sparks = Track(length)
    at = 0.002
    end = (0.16, 0.24, 0.30)[variant - 1]
    while at < end:
        size = rng.exponential() ** 1.4
        bite = filtered(hiss(rng, 0.006), joined(high(1500.0), low(9500.0))) * fall(0.006, 0.0001, rng.uniform(0.0012, 0.005))
        sparks.add(unit(bite), at, size)
        at += rng.exponential(0.007) + (0.035 if rng.random() < 0.14 else 0.0005)
    arc = filtered(hiss(rng, length), joined(high(2200.0), low(8000.0))) * shape(length, (0.0, 0.7), (0.5 * end, 1.0), (end, 0.0), (length, 0.0))
    arc *= np.maximum(wander(rng, length, 95.0), 0.0)
    tin = ringing(sparks.data, modes(rng, 720.0, 6200.0, 28, 26.0, 0.0, 0.4, 0.05), length)
    return unit(sparks.data) + 0.45 * unit(arc) + 0.35 * unit(tin)


def lamp_out(rng, _variant):
    """The last spark; then glass and tin grow cold and tick."""
    length = 1.6
    out = Track(length).add(lamp_crackle(rng, 1), 0.0, 1.0)
    glass = modes(rng, 2400.0, 9200.0, 9, 420.0, 0.1, 0.3, 0.12)
    out.add(unit(ringing(rough(rng, 0.00015), glass, 0.3)), 0.10, 0.42)
    tin = modes(rng, 1300.0, 6800.0, 18, 60.0, 0.1, 0.4, 0.06)
    at = 0.22
    while at < 1.3:
        out.add(unit(ringing(rough(rng, 0.0002), varied(rng, tin, 0.04, 0.8), 0.15)), at, rng.uniform(0.08, 0.26) * (1.35 - at))
        at += rng.uniform(0.05, 0.12) + 0.18 * at
    return out.data


# In her hands.


def _paper(rng, length, moves, folds):
    """Stiff paper that is bent: along each crease it snaps in very many small steps. moves is a
    curve, folds are the moments at which a crease opens."""
    bends = contacts(rng, length, 2200.0 * np.maximum(moves, 0.0) ** 1.4, 0.00010, 1.8)
    sheet = modes(rng, 480.0, 12500.0, 70, 4.5, -0.30, 0.6)
    out = 0.8 * unit(ringing(bends, sheet, length)) + 0.20 * unit(rustle(rng, length, moves, 1500.0, 7500.0))
    for at, gain in folds:
        snap = Track(length)
        for _ in range(7):
            snap.add(knock(0.00010), max(at + rng.normal(0.0, 0.012), 0.0), rng.uniform(0.2, 1.0))
        flap = filtered(hiss(rng, 0.09), joined(high(180.0), low(1100.0))) * fall(0.09, 0.006, 0.09)
        out += gain * unit(ringing(snap.data, sheet, length)) + Track(length).add(unit(flap), at, 0.30 * gain).data
    return out


def map_unfold(rng, _variant):
    """She takes the map out and opens it: two creases, and the sheet is pulled flat."""
    length = 0.85
    moves = shape(length, (0.0, 0.3), (0.06, 1.0), (0.14, 0.4), (0.24, 1.0), (0.34, 0.35), (0.50, 0.25), (0.72, 0.05), (length, 0.0))
    return _paper(rng, length, moves, [(0.07, 0.55), (0.21, 0.85), (0.33, 0.45)])


def map_fold(rng, _variant):
    """The map is folded along its creases and goes under the coat."""
    length = 0.80
    moves = shape(length, (0.0, 0.2), (0.05, 0.9), (0.14, 0.4), (0.21, 0.8), (0.32, 0.2), (0.46, 0.35), (0.62, 0.0), (length, 0.0))
    coat = rustle(rng, length, shape(length, (0.0, 0.0), (0.28, 0.0), (0.45, 1.0), (0.62, 0.5), (length, 0.0)), 380.0, 2600.0)
    return _paper(rng, length, moves, [(0.05, 0.6), (0.19, 0.5)]) + 0.42 * unit(coat)


# A match: a splint of pine as long as a finger. A tube of tin holds some of them.
SPLINT = modes(THINGS, 1700.0, 9800.0, 18, 13.0, 0.05, 0.4)
TUBE = modes(THINGS, 980.0, 7600.0, 26, 24.0, 0.05, 0.4, 0.045)


def matches_take(rng, _variant):
    """A tube of matches is picked up, and they slide to its end."""
    length = 0.55
    out = Track(length)
    out.add(_clack(rng, TUBE, 0.0006, 0.2), 0.004, 0.45)
    rattle = Track(length)
    for start, count, spreads in ((0.10, 11, 0.030), (0.27, 7, 0.028)):
        for _ in range(count):
            rattle.add(rough(rng, 0.0002), start + abs(rng.normal(0.0, spreads)), rng.uniform(0.2, 1.0))
    out.add(unit(ringing(rattle.data, SPLINT + TUBE, length)), 0.0, 0.80)
    cloth = rustle(rng, length, shape(length, (0.0, 0.1), (0.3, 0.8), (0.42, 1.0), (length, 0.0)), 420.0, 3400.0)
    return out.data + 0.30 * unit(cloth)


def matches_pay(rng, _variant):
    """The tube is opened, and matches are counted out on a board, one by one."""
    length = 0.95
    out = Track(length)
    out.add(_clack(rng, TUBE, 0.0004, 0.2), 0.006, 0.34)
    out.add(_clack(rng, TUBE, 0.0005, 0.2), 0.075, 0.22)
    board = modes(rng, 330.0, 3400.0, 26, 11.0, 0.2, 0.3)
    for at in (0.23, 0.42, 0.60):
        at += rng.uniform(-0.02, 0.02)
        for later, gain in ((0.0, 1.0), (rng.uniform(0.012, 0.030), 0.5), (rng.uniform(0.035, 0.06), 0.22)):
            force = rough(rng, 0.00028)
            tap = unit(ringing(force, varied(rng, SPLINT, 0.05, 0.6), 0.15)) + 0.55 * unit(ringing(force, varied(rng, board, 0.03, 0.6), 0.15))
            out.add(tap, at + later, 0.60 * gain * rng.uniform(0.7, 1.0))
    cloth = rustle(rng, length, shape(length, (0.0, 0.8), (0.18, 0.4), (0.5, 0.35), (0.8, 0.7), (length, 0.0)), 420.0, 3000.0)
    return out.data + 0.14 * unit(cloth)


# What a harpoon breaks: lamps, and loads that hang on a rope.


def lamp_break(rng, _variant):
    """The glass of a lamp bursts, a spark jumps, and splinters fall on stone."""
    length = 0.95
    glass = modes(rng, 1900.0, 11500.0, 60, 90.0, 0.05, 0.6, 0.10)
    force = Track(length).add(rough(rng, 0.0003))
    for _ in range(9):
        force.add(rough(rng, 0.0002), rng.uniform(0.001, 0.045), rng.uniform(0.2, 0.7))
    burst = unit(ringing(force.data, glass, length))
    # The bulb is empty inside, so the air falls into it.
    air = filtered(hiss(rng, length), joined(high(300.0), low(3200.0))) * fall(length, 0.001, 0.05)
    spark = contacts(rng, length, 1500.0 * shape(length, (0.0, 0.0), (0.03, 1.0), (0.16, 0.5), (0.24, 0.0), (length, 0.0)), 0.00012)
    spark = filtered(spark, joined(high(1500.0), low(9000.0)))
    falling = shape(length, (0.0, 0.0), (0.26, 0.0), (0.34, 150.0), (0.55, 45.0), (0.88, 0.0), (length, 0.0))
    return burst + 0.35 * unit(air) + 0.30 * unit(spark) + 0.42 * unit(grains(rng, length, falling, 2600.0, 10500.0, 0.022))


def rope_creak(rng, _variant):
    """A heavy net turns on its rope: hemp under load, and the hook in its ring."""
    length = 1.4
    out = Track(length)
    out.add(creak(rng, length, 0.03, rng.uniform(0.75, 0.95), 22.0, 54.0), 0.0, 0.75)
    strain = shape(length, (0.0, 0.0), (0.35, 1.0), (0.9, 0.3), (1.2, 0.0), (length, 0.0))
    hemp = contacts(rng, length, 1300.0 * strain * np.maximum(0.6 + 0.6 * wander(rng, length, 9.0), 0.0), 0.0009)
    out.add(unit(ringing(hemp, modes(rng, 240.0, 3000.0, 34, 7.0, 0.2, 0.3), length)), 0.0, 0.40)
    out.add(_clack(rng, RAIL[8:], 0.0012, 0.4), rng.uniform(0.85, 0.95), 0.16)
    return out.data


def load_falls(rng, _variant):
    """The rope snaps. Stones in a net meet the ground, one on another, and roll apart."""
    length = 2.1
    out = Track(length)
    stones = modes(rng, 62.0, 4200.0, 56, 9.0, 0.30, 0.2, 0.22)
    out.add(unit(ringing(knock(0.012), modes(rng, 42.0, 260.0, 12, 5.0, 0.5), 0.8)), 0.0, 0.95)
    for number in range(11):
        at = 0.0 if number == 0 else rng.uniform(0.01, 0.30) * (1.0 + 0.18 * number)
        out.add(_clack(rng, varied(rng, stones, 0.12), rng.uniform(0.0012, 0.0034), 0.4), at, 0.85 * 0.86 ** number)
    rolls = shape(length, (0.0, 0.0), (0.12, 1.0), (0.5, 0.5), (1.3, 0.0), (length, 0.0))
    out.add(unit(ringing(contacts(rng, length, 420.0 * rolls, 0.0022), stones, length)), 0.0, 0.36)
    grit = shape(length, (0.0, 260.0), (0.4, 200.0), (1.6, 8.0), (length, 0.0))
    out.add(unit(grains(rng, length, grit, 900.0, 5200.0, 0.008)), 0.0, 0.11)
    # So loud that the ear no longer follows it.
    return np.tanh(3.2 * unit(out.data))


def load_splash(rng, _variant):
    """The same weight falls into water: a slap, the column that comes down again, long bubbling."""
    length = 2.2
    slap = filtered(hiss(rng, length), joined(high(160.0), low(2600.0), low(4200.0))) * fall(length, 0.002, 0.16)
    blow = unit(ringing(knock(0.014), modes(rng, 46.0, 420.0, 16, 5.0, 0.45), length))
    down = shape(length, (0.0, 0.0), (0.38, 0.0), (0.52, 1.0), (0.95, 0.25), (1.6, 0.0), (length, 0.0))
    column = moving_band(rng, length, 1500.0 + 1500.0 * down, 2.4) * down
    rising = shape(length, (0.0, 0.0), (0.05, 950.0), (0.45, 620.0), (1.1, 170.0), (1.9, 10.0), (length, 0.0))
    air = bubbles(rng, length, rising, 1.2, 9.0, 0.7, rise=0.2)
    return np.tanh(1.4 * (0.8 * unit(slap) + 0.7 * blow + 0.45 * unit(column) + 0.75 * unit(air)))
