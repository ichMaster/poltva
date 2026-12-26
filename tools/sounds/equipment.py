"""What she carries and uses: the lamp, the harpoon gun, the wrench."""

import numpy as np

from synth import (
    RATE, Track, band, beside, bubble, bubbles, contacts, convolved, fall, filtered, grains, hiss, high, joined, knock,
    low, modes, moving_band, ringing, rod, rough, rustle, samples, shape, spread, thin, times, unit, varied,
    wander,
)

# What she carries is always the same, so its partials are drawn once.
THINGS = np.random.default_rng(1772)
# Small steel parts that sit in a housing, with their springs and pins: they click and do not ring.
STEEL_PART = modes(THINGS, 1150.0, 11500.0, 44, 30.0, -0.05, 0.55, 0.035)
# The brass and tin of the lamp around its switch.
TIN = modes(THINGS, 640.0, 5200.0, 26, 13.0, 0.15, 0.4)
# The housing of the gun: a thick steel tube on a wooden stock, held in two hands.
GUN = modes(THINGS, 170.0, 3400.0, 40, 9.0, 0.10, 0.3, 0.08)
# The air in the barrel, a tube that is closed at one end.
BARREL = [(138.0, 0.09, 1.0), (414.0, 0.06, 0.7), (690.0, 0.045, 0.5), (966.0, 0.035, 0.35), (1240.0, 0.025, 0.25)]
# A harpoon: a steel rod of 0.7 m, as thick as a finger. It is too thin to be loud below 1 kHz.
SHAFT = 118.0
# A wall of brick takes a blow: dull, and gone at once.
WALL = modes(THINGS, 118.0, 6500.0, 56, 7.0, -0.10, 0.35)
# Somebody in a wet coat.
FLESH = modes(THINGS, 82.0, 1100.0, 24, 4.0, 0.45, 0.2)


def _click(rng, length, at, width, partials):
    """Two edges of metal meet: they touch at two or three places one after another."""
    force = Track(length).add(rough(rng, width), at)
    for _ in range(2):
        force.add(rough(rng, 0.6 * width), at + rng.uniform(0.0006, 0.0045), rng.uniform(0.1, 0.45))
    return ringing(force.data, varied(rng, partials, 0.03, 0.6), length)


def lamp_click(rng, _variant):
    """A brass switch: the spring gives way, then the lever stops at the housing."""
    length = 0.11
    gap = rng.uniform(0.016, 0.024)
    press = unit(_click(rng, length, 0.001, 0.0004, STEEL_PART))
    slide = shape(length, (0.0, 0.0), (0.002, 1.0), (gap, 0.5), (gap + 0.001, 0.0), (length, 0.0))
    scrape = unit(ringing(contacts(rng, length, 4500.0 * slide, 0.0002), STEEL_PART, length))
    stop = unit(_click(rng, length, 0.001 + gap, 0.0005, STEEL_PART + TIN))
    # The spring trembles after the stop.
    spring = shape(length, (0.0, 0.0), (gap, 0.0), (gap + 0.002, 1.0), (0.09, 0.0), (length, 0.0))
    twang = filtered(hiss(rng, length), beside((1.0, band(3150.0, 28.0)), (0.7, band(4870.0, 34.0)))) * spring ** 2
    return 0.35 * press + 0.06 * scrape + stop + 0.05 * unit(twang)


def crank(rng, _variant):
    """Four turns of the hand crank: teeth of brass wheels, a pawl, and the uneven hand."""
    length, turns, teeth, pawls = 2.0, 4, 126, 14
    t = times(length)
    # The hand pushes down harder than it pulls up, each turn a little differently.
    uneven = 0.16 * np.sin(2.0 * np.pi * turns * t / length) + 0.045 * wander(rng, length, 3.0, loop=True)
    speed = 1.0 + uneven - np.mean(uneven)
    way = np.cumsum(speed) / len(t)
    wheels, ratchet = Track(length, loop=True), Track(length, loop=True)
    wear = rng.uniform(0.15, 1.0, teeth)
    for tooth in range(turns * teeth):
        at = np.searchsorted(way, tooth / (turns * teeth)) / RATE
        load = speed[min(samples(at), len(speed) - 1)] ** 3
        wheels.add(knock(rng.uniform(0.0004, 0.0011)), at + rng.uniform(-0.0012, 0.0012), load * wear[tooth % teeth] * rng.uniform(0.4, 1.0))
    for pawl in range(turns * pawls):
        at = np.searchsorted(way, (pawl + 0.5) / (turns * pawls)) / RATE + rng.uniform(-0.002, 0.002)
        hard = rng.uniform(0.55, 1.0)
        ratchet.add(rough(rng, 0.0004), at, hard)
        # The pawl jumps once more in its gap.
        ratchet.add(knock(0.0003), at + rng.uniform(0.004, 0.009), 0.3 * hard * rng.random())
    brass = modes(rng, 780.0, 6400.0, 30, 16.0, 0.25, 0.4)
    housing = modes(rng, 240.0, 1500.0, 22, 15.0, 0.1, 0.3)
    out = Track(length, loop=True)
    out.add(unit(_round(wheels.data, brass + housing)), 0.0, 0.55)
    out.add(unit(_round(ratchet.data, STEEL_PART + housing)), 0.0, 0.62)
    bearing = filtered(hiss(rng, length), joined(band(1100.0, 0.7), low(3000.0)), loop=True) * speed ** 4
    out.add(unit(bearing), 0.0, 0.12)
    # Once in a turn the handle moves on its pin.
    for turn in range(turns):
        out.add(unit(_click(rng, 0.12, 0.002, 0.0012, TIN + housing)), (turn + rng.uniform(0.66, 0.74)) * length / turns, rng.uniform(0.12, 0.26))
    return out.data


def _round(force, partials):
    """A ringing body on a loop."""
    track = Track(len(force) / RATE, loop=True)
    return track.add(ringing(np.concatenate((force, np.zeros(samples(0.3)))), partials, len(force) / RATE + 0.3)).data


def gun_draw(rng, _variant):
    """Out of the loop on her back: canvas, a strap that runs off, two hands take hold."""
    length = 0.55
    cloth = rustle(rng, length, shape(length, (0.0, 0.2), (0.12, 1.0), (0.28, 0.5), (length, 0.0)), 450.0, 4200.0)
    rubbing = shape(length, (0.0, 0.0), (0.06, 0.0), (0.17, 1.0), (0.29, 0.25), (0.33, 0.0), (length, 0.0))
    slide = ringing(contacts(rng, length, 3800.0 * rubbing, 0.0004), GUN[8:] + STEEL_PART[:14], length)
    buckle = _click(rng, length, 0.075, 0.0006, STEEL_PART)
    grip = _click(rng, length, 0.33, 0.0015, GUN + STEEL_PART[:8])
    settle = _click(rng, length, 0.41, 0.0010, GUN + STEEL_PART[:14])
    return 0.42 * unit(cloth) + 0.20 * unit(slide) + 0.13 * unit(buckle) + 0.8 * unit(grip) + 0.38 * unit(settle)


def gun_holster(rng, _variant):
    length = 0.55
    cloth = rustle(rng, length, shape(length, (0.0, 0.1), (0.18, 0.9), (0.32, 0.8), (length, 0.0)), 420.0, 3400.0)
    rubbing = shape(length, (0.0, 0.0), (0.10, 0.6), (0.27, 1.0), (0.31, 0.0), (length, 0.0))
    slide = ringing(contacts(rng, length, 3000.0 * rubbing, 0.0005), GUN[8:], length)
    seat = _click(rng, length, 0.30, 0.0028, GUN)
    hook = _click(rng, length, 0.36, 0.0007, STEEL_PART + GUN[14:])
    return 0.45 * unit(cloth) + 0.18 * unit(slide) + 0.9 * unit(seat) + 0.28 * unit(hook)


def gun_shot(rng, _variant):
    """Compressed air throws a steel harpoon out of the barrel."""
    length = 1.0
    valve = _click(rng, length, 0.001, 0.0004, STEEL_PART + GUN[10:])
    # The air breaks out: a front of pressure first, then the jet, which gets duller as the pressure
    # drops.
    front = np.concatenate((np.zeros(samples(0.003)), np.diff(knock(0.0011), prepend=0.0), np.zeros(samples(length))))[: samples(length)]
    burst = shape(length, (0.0, 0.0), (0.0035, 1.0), (length, 1.0)) * fall(length, 0.002, 0.16)
    blast = moving_band(rng, length, shape(length, (0.0, 5200.0), (0.015, 3300.0), (0.05, 1900.0), (0.14, 950.0), (length, 600.0)), 2.8) * burst
    blast *= np.maximum(1.0 + 0.25 * wander(rng, length, 220.0), 0.1)
    push = ringing(np.concatenate((np.zeros(samples(0.003)), knock(0.0045))), varied(rng, BARREL, 0.03), length)
    pipe = convolved(unit(blast), ringing(knock(0.0005), varied(rng, BARREL, 0.03), 0.2), length)
    kick = ringing(np.concatenate((np.zeros(samples(0.003)), knock(0.008))), modes(rng, 62.0, 260.0, 9, 6.0, 0.6), length)
    # The harpoon leaves the barrel and trembles.
    steel = ringing(np.concatenate((np.zeros(samples(0.004)), rough(rng, 0.0004))), varied(rng, thin(rod(SHAFT, 0.35, 2.0, 0.0), 1400.0), 0.03, 0.6), length)
    leak = moving_band(rng, length, shape(length, (0.0, 6200.0), (0.3, 4100.0), (length, 3300.0)), 1.1) * shape(length, (0.0, 0.0), (0.02, 1.0), (0.12, 0.35), (0.5, 0.0), (length, 0.0))
    flight = moving_band(rng, length, shape(length, (0.0, 2600.0), (0.25, 1000.0), (length, 700.0)), 0.7)
    flight *= shape(length, (0.0, 0.0), (0.03, 1.0), (0.3, 0.0), (length, 0.0))
    # The valve falls shut again when the air is out.
    shuts = _click(rng, length, 0.19, 0.0012, GUN + STEEL_PART[:20])
    shot = 0.30 * unit(valve) + 0.70 * unit(front) + 1.0 * unit(blast) + 0.42 * unit(push) + 0.40 * unit(pipe) + 0.36 * unit(kick)
    # So loud that the ear no longer follows it.
    shot = np.tanh(1.8 * shot) + 0.20 * unit(steel) + 0.07 * unit(leak) + 0.05 * unit(flight) + 0.07 * unit(shuts)
    return np.tanh(1.6 * unit(shot))


def gun_reload(rng, _variant):
    """A new harpoon goes into the barrel, two strokes of the pump, the valve closes."""
    length = 1.8
    out = Track(length)
    shaft = thin(rod(SHAFT, 0.16, 4.0, 0.0), 1300.0)
    cloth = rustle(rng, length, shape(length, (0.0, 0.6), (0.14, 0.7), (0.34, 0.1), (0.63, 0.6), (1.03, 0.25), (1.48, 0.5), (length, 0.0)), 450.0, 3000.0)
    out.add(unit(cloth), 0.0, 0.07)
    # The tip looks for the mouth of the barrel.
    for at, gain in ((0.08, 0.35), (0.13, 0.5), (0.15, 0.18)):
        out.add(unit(ringing(rough(rng, 0.0004), varied(rng, shaft + STEEL_PART, 0.04, 0.6), 0.25)), at, gain)
    part = 0.345
    moves = shape(part, (0.0, 0.0), (0.04, 0.6), (0.28, 1.0), (part, 0.0)) * np.maximum(0.70 + 0.4 * wander(rng, part, 26.0), 0.05)
    rubbing = contacts(rng, part, 6500.0 * moves, 0.00022)
    # The free end gets shorter, so its tones climb.
    scrape = unit(ringing(rubbing, varied(rng, shaft, 0.03) + GUN[16:], part)) + 0.8 * unit(moving_band(rng, part, shape(part, (0.0, 1500.0), (part, 3300.0)), 1.0) * moves)
    out.add(unit(scrape), 0.17, 0.20)
    out.add(unit(_click(rng, 0.35, 0.0, 0.0013, GUN + shaft[3:])), 0.52, 0.9)
    for at in (0.71, 1.09):
        part = spread(rng, 0.27, 0.05)
        pressed = shape(part, (0.0, 0.0), (0.04, 0.6), (0.8 * part, 1.0), (part, 0.0))
        rubbing = contacts(rng, part, 4200.0 * pressed * np.maximum(0.8 + 0.3 * wander(rng, part, 30.0), 0.1), 0.0007)
        piston = unit(ringing(rubbing, GUN, part)) + 0.8 * unit(filtered(hiss(rng, part), joined(high(220.0), band(620.0, 0.7), low(1800.0))) * pressed)
        air = moving_band(rng, part, shape(part, (0.0, 1500.0), (0.7 * part, 2900.0), (part, 4600.0)), 0.8) * shape(part, (0.0, 0.0), (0.07, 0.35), (0.85 * part, 1.0), (part, 0.0))
        out.add(unit(_click(rng, 0.2, 0.0, 0.0011, GUN[6:] + STEEL_PART[:10])), at - 0.012, 0.16)
        out.add(unit(piston), at, 0.28)
        out.add(unit(air), at, 0.11)
        out.add(unit(_click(rng, 0.3, 0.0, 0.0026, GUN)), at + part - 0.01, 0.65)
    out.add(unit(_click(rng, 0.2, 0.0, 0.0005, STEEL_PART + GUN[10:])), 1.50, 0.45)
    out.add(unit(_click(rng, 0.3, 0.0, 0.0008, STEEL_PART + GUN[5:])), 1.55, 0.85)
    return out.data


def gun_empty(rng, _variant):
    """The trigger falls on nothing: a dry, bright double click."""
    length = 0.16
    release = unit(_click(rng, length, 0.001, 0.00035, STEEL_PART))
    fallen = unit(_click(rng, length, 0.001 + rng.uniform(0.026, 0.034), 0.0004, STEEL_PART + GUN[26:]))
    return 0.4 * release + fallen


def gun_misfire(rng, _variant):
    """The trigger falls, but water stands in the valve: a dull click, spluttering air, drops."""
    length = 0.5
    click = unit(_click(rng, length, 0.001, 0.0011, [(f, d, w) for f, d, w in GUN if f < 1700.0]))
    splutter = Track(length)
    at = 0.022
    while at < 0.24:
        part = rng.uniform(0.012, 0.034)
        colour = rng.uniform(700.0, 1700.0)
        puff = filtered(hiss(rng, part), joined(high(260.0), low(colour), low(1.6 * colour))) * np.sin(np.pi * times(part) / part) ** 2
        splutter.add(unit(puff), at, rng.uniform(0.3, 1.0) * np.exp(-at / 0.12))
        at += part * rng.uniform(0.7, 1.4)
    wet = bubbles(rng, length, shape(length, (0.0, 0.0), (0.03, 420.0), (0.2, 170.0), (0.4, 10.0), (length, 0.0)), 1.0, 5.0, 0.6, rise=0.25)
    drops = Track(length)
    for _ in range(2):
        drops.add(bubble(rng.uniform(1.6, 2.6), 0.5), rng.uniform(0.27, 0.42), rng.uniform(0.6, 1.0))
    return 0.8 * click + 0.48 * unit(splutter.data) + 0.50 * unit(wet) + 0.16 * unit(drops.data)


def gun_drip(rng, variant):
    """One drop falls from the gun into a puddle: the touch, then the bubble it takes along, and
    what splashes up falls down again."""
    length = 0.24
    drop = Track(length)
    touch = filtered(hiss(rng, 0.008), joined(high(2200.0), low(8000.0))) * fall(0.008, 0.0004, 0.007)
    drop.add(unit(touch), 0.001, 0.30)
    radius = (1.35, 2.7, 1.9, 3.3)[variant - 1] * rng.uniform(0.92, 1.08)
    drop.add(bubble(radius, rng.uniform(0.35, 0.8)), 0.001 + rng.uniform(0.009, 0.020), 1.0)
    for _ in range(rng.integers(1, 5)):
        drop.add(bubble(radius * rng.uniform(0.25, 0.7), 0.5), rng.uniform(0.03, 0.10), rng.uniform(0.05, 0.30))
    return drop.data


def gun_dry(rng, _variant):
    """The wet gun is held to the hot iron of a stove: drops hiss away and jump."""
    length = 1.3
    out = Track(length)
    for at, strength in ((0.02, 1.0), (0.21, 0.6), (0.36, 0.8), (0.62, 0.45), (0.80, 0.3)):
        part = rng.uniform(0.28, 0.46)
        steam = moving_band(rng, part, shape(part, (0.0, 2600.0), (0.05, 5000.0), (part, 7400.0)), 1.6)
        steam *= fall(part, 0.006, part * rng.uniform(0.6, 0.9)) * np.maximum(0.70 + 0.5 * wander(rng, part, 40.0) + 0.3 * wander(rng, part, 160.0), 0.03)
        # Under the drop the steam breaks out in tiny bursts.
        boiling = grains(rng, part, 900.0 * fall(part, 0.004, 0.7 * part), 900.0, 6500.0, 0.004)
        out.add(unit(steam) + 0.45 * unit(boiling), at + rng.uniform(0.0, 0.03), strength)
    jumps = grains(rng, length, shape(length, (0.0, 90.0), (0.7, 40.0), (1.1, 4.0), (length, 0.0)), 1800.0, 7000.0, 0.006)
    iron = unit(_click(rng, length, 0.004, 0.0016, GUN + STEEL_PART[:10]))
    return unit(out.data) + 0.30 * unit(jumps) + 0.16 * iron


def _chips(rng, length, start, strength=1.0):
    """Splinters of brick that fall on the ground and jump there."""
    falling = shape(length, (0.0, 0.0), (start, 0.0), (start + 0.06, 340.0 * strength), (0.7 * length, 70.0 * strength), (length, 0.0))
    return grains(rng, length, falling, 1100.0, 7500.0, 0.008)


def _brick(rng, length, width):
    """A wall takes a blow: the brick is crushed under the edge, and the wall answers dully."""
    crushed = shape(length, (0.0, 1.0), (0.004, 0.6), (0.030, 0.0), (length, 0.0))
    force = Track(length).add(knock(width)).add(0.004 * contacts(rng, length, 9000.0 * crushed, 0.00025)).data
    crush = filtered(hiss(rng, length), joined(high(700.0), low(4500.0))) * fall(length, 0.0006, 0.040)
    return unit(ringing(force, varied(rng, WALL, 0.06, 0.7), length)) + 0.38 * unit(crush)


def harpoon_wall(rng, _variant):
    """The steel tip hits brick, and the shaft trembles."""
    length = 0.75
    shaft = varied(rng, thin(rod(spread(rng, SHAFT, 0.06), 0.75, 1.0, 0.05), 1100.0), 0.012, 0.6)
    ring = unit(ringing(rough(rng, 0.00022), shaft, length))
    hit = _brick(rng, length, 0.0005) + 0.62 * ring + 0.13 * unit(_chips(rng, length, 0.05))
    return np.tanh(1.5 * unit(hit))


def harpoon_iron(rng, _variant):
    """The steel tip hits a sheet of iron: the sheet rings for longer than the shaft, and its pitch is
    lower."""
    length = 1.1
    sheet = modes(rng, 205.0, 5200.0, 46, 620.0, 0.15, 0.4, 1.1)
    shaft = varied(rng, thin(rod(spread(rng, SHAFT, 0.06), 0.60, 1.0, 0.05), 1100.0), 0.012, 0.6)
    # The tip jumps back once before it holds.
    force = Track(length).add(rough(rng, 0.00035)).add(rough(rng, 0.0003), rng.uniform(0.012, 0.022), 0.3)
    ring = 1.6 * unit(ringing(force.data, sheet, length)) + 0.45 * unit(ringing(rough(rng, 0.00022), shaft, length))
    return np.tanh(1.5 * unit(ring + 0.25 * _brick(rng, length, 0.0006)))


def harpoon_water(rng, _variant):
    """A thin rod goes into the water at great speed: a hard slap, a hole that closes, bubbles."""
    length = 0.8
    slap = filtered(hiss(rng, length), joined(high(420.0), low(5200.0), low(6000.0))) * fall(length, 0.0008, 0.045)
    closes = unit(ringing(np.concatenate((np.zeros(samples(0.045)), knock(0.006))), modes(rng, 150.0, 900.0, 14, 6.0, 0.4), length))
    air = bubbles(rng, length, shape(length, (0.0, 0.0), (0.04, 900.0), (0.2, 260.0), (0.55, 25.0), (length, 0.0)), 0.8, 5.5, 0.6, rise=0.25)
    drops = Track(length)
    for _ in range(4):
        drops.add(bubble(rng.uniform(1.2, 2.6), 0.4), rng.uniform(0.22, 0.60), rng.uniform(0.3, 1.0))
    return 0.75 * unit(slap) + 0.45 * closes + 0.60 * unit(air) + 0.15 * unit(drops.data)


def harpoon_out(rng, _variant):
    """She pulls the harpoon out of the bricks: the tip grinds, comes free, and the shaft rings in her
    hand."""
    length = 0.55
    pulled = shape(length, (0.0, 0.0), (0.03, 0.7), (0.20, 1.0), (0.24, 0.0), (length, 0.0)) * np.maximum(0.7 + 0.5 * wander(rng, length, 24.0), 0.05)
    shaft = thin(rod(SHAFT, 0.14, 3.0, 0.0), 1000.0)
    scrape = unit(ringing(contacts(rng, length, 5200.0 * pulled, 0.0004), varied(rng, WALL + shaft, 0.03), length))
    free = Track(length).add(unit(ringing(rough(rng, 0.0004), varied(rng, shaft, 0.03, 0.6), 0.3)), 0.235)
    return 0.7 * scrape + 0.55 * free.data + 0.18 * unit(_chips(rng, length, 0.20, 0.5))


def harpoon_body(rng, _variant):
    """Something soft and wet stops the harpoon."""
    length = 0.40
    thud = unit(ringing(knock(0.0055), varied(rng, FLESH, 0.07, 0.5), length))
    enters = shape(length, (0.0, 1.0), (0.02, 0.8), (0.07, 0.2), (0.12, 0.0), (length, 0.0))
    flesh = unit(ringing(contacts(rng, length, 5200.0 * enters, 0.0006), modes(rng, 210.0, 3000.0, 34, 3.0, 0.45), length))
    flesh += 0.5 * unit(filtered(hiss(rng, length), joined(high(300.0), low(1500.0), low(2600.0))) * fall(length, 0.003, 0.10))
    wet = bubbles(rng, length, shape(length, (0.0, 420.0), (0.1, 260.0), (0.25, 60.0), (length, 0.0)), 0.8, 5.0, 0.6, rise=0.2)
    shaft = ringing(rough(rng, 0.0008), varied(rng, thin(rod(SHAFT, 0.06, 8.0, 0.0), 900.0), 0.04), length)
    return 0.85 * thud + 0.80 * unit(flesh) + 0.24 * unit(wet) + 0.10 * unit(shaft)


def wrench_swing(rng, _variant):
    """A short piece of steel cuts the air; the sleeve goes with it."""
    length = 0.42
    peak = rng.uniform(0.19, 0.23)
    top = spread(rng, 880.0, 0.12)
    speed = shape(length, (0.0, 0.0), (peak, 1.0), (peak + 0.12, 0.12), (length, 0.0))
    # Air behind an edge tears off in whirls: a tone that never settles, and a broad rush above it.
    air = moving_band(rng, length, 220.0 + (top - 220.0) * speed * (1.0 + 0.10 * wander(rng, length, 28.0)), 0.8)
    rush = moving_band(rng, length, 500.0 + 1900.0 * speed, 1.9)
    air = unit(air * speed ** 1.6) + 0.42 * unit(rush * speed ** 2.6)
    sleeve = rustle(rng, length, shape(length, (0.0, 0.3), (0.10, 1.0), (0.25, 0.3), (length, 0.0)), 700.0, 3800.0)
    return unit(air) + 0.12 * unit(sleeve)


def wrench_wall(rng, _variant):
    """Heavy steel on brick. The hand around the handle swallows the ringing."""
    length = 0.60
    steel = varied(rng, rod(spread(rng, 1050.0, 0.05), 0.24, 1.2, 0.1), 0.03, 0.5) + modes(rng, 1250.0, 9000.0, 30, 210.0, 0.25, 0.5, 0.16)
    # It hits, comes back and hits once more, always at another edge.
    force = Track(length).add(rough(rng, 0.0004), 0.0)
    force.add(rough(rng, 0.0003), rng.uniform(0.002, 0.004), 0.35).add(rough(rng, 0.0005), rng.uniform(0.020, 0.036), rng.uniform(0.15, 0.3))
    ring = unit(ringing(force.data, steel, length))
    hit = _brick(rng, length, 0.0008) + 0.95 * ring + 0.12 * unit(_chips(rng, length, 0.04, 0.7))
    return np.tanh(1.5 * unit(hit))


def wrench_body(rng, _variant):
    """Steel on a coat with somebody in it."""
    length = 0.36
    thud = unit(ringing(knock(0.0048), varied(rng, FLESH, 0.07, 0.5), length))
    slap = shape(length, (0.0, 1.0), (0.012, 0.7), (0.05, 0.0), (length, 0.0))
    coat = unit(ringing(contacts(rng, length, 7000.0 * slap, 0.0004), modes(rng, 260.0, 3800.0, 36, 3.2, 0.30), length))
    coat += 0.6 * unit(filtered(hiss(rng, length), joined(high(320.0), low(1700.0), low(2800.0))) * fall(length, 0.002, 0.07))
    cloth = rustle(rng, length, shape(length, (0.0, 0.2), (0.06, 1.0), (0.2, 0.3), (length, 0.0)), 500.0, 3800.0)
    return 0.7 * thud + 0.95 * unit(coat) + 0.12 * unit(cloth)


def pickup(rng, _variant):
    """A harpoon is taken off the bricks and goes into the quiver."""
    length = 0.50
    shaft = thin(rod(spread(rng, SHAFT, 0.04), 0.30, 2.6, 0.0), 1000.0)
    bricks = varied(rng, WALL, 0.06, 0.6)
    out = Track(length)
    for at, gain in ((0.004, 0.55), (0.05 + rng.uniform(0.0, 0.03), 0.32), (0.105 + rng.uniform(0.0, 0.03), 0.14)):
        force = rough(rng, 0.0005)
        out.add(unit(ringing(force, varied(rng, shaft, 0.02, 0.6), 0.35)) + 0.35 * unit(ringing(force, bricks, 0.35)), at, gain)
    cloth = rustle(rng, length, shape(length, (0.0, 0.1), (0.2, 1.0), (0.34, 0.7), (length, 0.0)), 420.0, 3600.0)
    leather = modes(rng, 180.0, 2400.0, 26, 4.5, 0.35)
    out.add(unit(ringing(rough(rng, 0.0018), leather, 0.2)) + 0.35 * unit(ringing(rough(rng, 0.0005), varied(rng, shaft, 0.02), 0.2)), 0.31, 0.60)
    return out.data + 0.28 * unit(cloth)
