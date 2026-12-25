"""What she carries and uses: the lamp, the harpoon gun, the wrench."""

import numpy as np

from synth import (
    RATE, Track, band, beside, bubble, bubbles, convolved, fall, filtered, grains, hiss, high, joined, knock,
    low, moving_band, ringing, rod, rough, rustle, samples, shape, spread, times, unit, varied, vault, wander,
)

# Small steel parts that sit in a housing: they click and do not ring.
STEEL_PART = [
    (1240.0, 0.030, 0.5), (2150.0, 0.026, 0.9), (3380.0, 0.020, 1.0), (4720.0, 0.015, 0.9), (6400.0, 0.010, 0.8),
    (8300.0, 0.007, 0.5),
]
# Springs, pins and edges in the same housing, which make a click a noise and not a tone.
SMALL_PARTS = [
    (f, 14.0 / f, 0.45) for f in (1510.0, 1790.0, 2480.0, 2760.0, 3050.0, 3710.0, 4180.0, 5230.0, 5870.0, 7050.0, 7640.0, 9200.0)
]
# The housing of the gun: a thick steel tube on a wooden stock, held in two hands.
GUN = [(185.0, 0.07, 1.0), (330.0, 0.06, 0.8), (610.0, 0.05, 0.8), (980.0, 0.045, 0.6), (1620.0, 0.035, 0.4)]
# The air in the barrel, a tube that is closed at one end.
BARREL = [(138.0, 0.09, 1.0), (414.0, 0.06, 0.7), (690.0, 0.045, 0.5), (966.0, 0.035, 0.35), (1240.0, 0.025, 0.25)]


def _click(rng, length, at, width, partials):
    return ringing(Track(length).add(rough(rng, width), at).data, varied(rng, partials, 0.04), length)


def lamp_click(rng, _variant):
    """A brass switch: the spring gives way, then the lever stops at the housing."""
    length = 0.11
    gap = rng.uniform(0.016, 0.024)
    tin = [(720.0, 0.020, 0.8), (1180.0, 0.016, 0.7)]
    press = unit(_click(rng, length, 0.001, 0.0006, STEEL_PART + SMALL_PARTS))
    stop = unit(_click(rng, length, 0.001 + gap, 0.0008, STEEL_PART + SMALL_PARTS + tin))
    return 0.35 * press + stop


def crank(rng, _variant):
    """Four turns of the hand crank: teeth of brass wheels, a pawl, and the uneven hand."""
    length, turns, teeth, pawls = 2.0, 4, 168, 14
    t = times(length)
    # The hand pushes down harder than it pulls up, each turn a little differently.
    uneven = 0.16 * np.sin(2.0 * np.pi * turns * t / length) + 0.035 * wander(rng, length, 3.0, loop=True)
    speed = 1.0 + uneven - np.mean(uneven)
    way = np.cumsum(speed) / len(t)
    wheels, ratchet = Track(length, loop=True), Track(length, loop=True)
    wear = rng.uniform(0.35, 1.0, teeth)
    for tooth in range(turns * teeth):
        at = np.searchsorted(way, tooth / (turns * teeth)) / RATE
        load = speed[min(samples(at), len(speed) - 1)] ** 3
        wheels.add(knock(0.0007), at + rng.uniform(-0.0004, 0.0004), load * wear[tooth % teeth] * rng.uniform(0.6, 1.0))
    for pawl in range(turns * pawls):
        at = np.searchsorted(way, (pawl + 0.5) / (turns * pawls)) / RATE
        ratchet.add(knock(0.0004), at + rng.uniform(-0.001, 0.001), rng.uniform(0.6, 1.0))
    brass = [(860.0, 0.012, 0.6), (1420.0, 0.012, 1.0), (2230.0, 0.010, 0.8), (3500.0, 0.008, 0.5)]
    housing = [(290.0, 0.030, 0.8), (470.0, 0.028, 1.0), (760.0, 0.022, 0.7)]
    out = Track(length, loop=True)
    out.add(unit(_round(wheels.data, brass + housing)), 0.0, 0.55)
    out.add(unit(_round(ratchet.data, STEEL_PART + housing)), 0.0, 0.60)
    bearing = filtered(hiss(rng, length), joined(band(1100.0, 0.7), low(3000.0)), loop=True) * speed ** 4
    out.add(unit(bearing), 0.0, 0.16)
    return out.data


def _round(force, partials):
    """A ringing body on a loop."""
    track = Track(len(force) / RATE, loop=True)
    return track.add(ringing(np.concatenate((force, np.zeros(samples(0.3)))), partials, len(force) / RATE + 0.3)).data


def gun_draw(rng, _variant):
    length = 0.55
    cloth = rustle(rng, length, shape(length, (0.0, 0.2), (0.12, 1.0), (0.28, 0.5), (length, 0.0)))
    slide = moving_band(rng, length, shape(length, (0.0, 1500.0), (0.3, 2600.0), (length, 2300.0)), 0.8)
    slide *= shape(length, (0.0, 0.0), (0.08, 0.0), (0.2, 1.0), (0.3, 0.0), (length, 0.0)) * np.maximum(0.6 + 0.5 * wander(rng, length, 60.0), 0.0)
    grip = _click(rng, length, 0.33, 0.0018, GUN + STEEL_PART[:2])
    settle = _click(rng, length, 0.41, 0.0012, GUN + STEEL_PART[:3])
    return 0.5 * unit(cloth) + 0.16 * unit(slide) + 0.8 * unit(grip) + 0.35 * unit(settle)


def gun_holster(rng, _variant):
    length = 0.55
    cloth = rustle(rng, length, shape(length, (0.0, 0.1), (0.18, 0.9), (0.32, 0.8), (length, 0.0)), 500.0, 3200.0)
    seat = _click(rng, length, 0.30, 0.0035, GUN)
    hook = _click(rng, length, 0.36, 0.0009, STEEL_PART[:3] + GUN[2:])
    return 0.5 * unit(cloth) + 0.9 * unit(seat) + 0.25 * unit(hook)


def gun_shot(rng, _variant):
    """Compressed air throws a steel harpoon out of the barrel."""
    length = 1.0
    valve = _click(rng, length, 0.001, 0.0005, STEEL_PART)
    burst = shape(length, (0.0, 0.0), (0.004, 1.0), (length, 1.0)) * fall(length, 0.002, 0.16)
    # The pressure drops, and the air that still flows gets duller.
    blast = moving_band(rng, length, shape(length, (0.0, 3800.0), (0.02, 2300.0), (0.12, 1100.0), (length, 700.0)), 3.0) * burst
    push = ringing(np.concatenate((np.zeros(samples(0.003)), knock(0.0045))), varied(rng, BARREL, 0.03), length)
    pipe = convolved(unit(blast), ringing(knock(0.0005), varied(rng, BARREL, 0.03), 0.2), length)
    kick = ringing(np.concatenate((np.zeros(samples(0.003)), knock(0.009))), [(74.0, 0.16, 1.0), (118.0, 0.12, 0.7)], length)
    steel = ringing(np.concatenate((np.zeros(samples(0.004)), knock(0.0006))), varied(rng, rod(150.0, 0.22, 2.5), 0.04), length)
    leak = filtered(hiss(rng, length), joined(high(1800.0), low(6500.0))) * shape(length, (0.0, 0.0), (0.02, 1.0), (0.12, 0.35), (0.5, 0.0), (length, 0.0))
    flight = moving_band(rng, length, shape(length, (0.0, 2400.0), (0.25, 1100.0), (length, 700.0)), 0.7)
    flight *= shape(length, (0.0, 0.0), (0.03, 1.0), (0.3, 0.0), (length, 0.0))
    shot = 0.25 * unit(valve) + 1.0 * unit(blast) + 0.6 * unit(push) + 0.5 * unit(pipe) + 0.6 * unit(kick)
    # So loud that the ear no longer follows it.
    shot = np.tanh(1.8 * shot) + 0.10 * unit(steel) + 0.06 * unit(leak) + 0.05 * unit(flight)
    return np.tanh(1.6 * unit(vault(shot, 0.38, length, size=5.0, decay=0.8)))


def gun_reload(rng, _variant):
    """A new harpoon goes into the barrel, two strokes of the pump, the valve closes."""
    length = 2.7
    out = Track(length)
    shaft = rod(150.0, 0.10, 4.0)
    for at, gain in ((0.12, 0.35), (0.19, 0.5)):
        out.add(unit(ringing(knock(0.0007), varied(rng, shaft + STEEL_PART, 0.05), 0.25)), at, gain)
    part = 0.52
    scrape = moving_band(rng, part, shape(part, (0.0, 1500.0), (part, 2700.0)), 1.0) + 0.7 * filtered(hiss(rng, part), beside(*[(w, band(f, 12.0)) for f, _, w in rod(780.0, 0.1, 1.0)[:4]]))
    scrape *= shape(part, (0.0, 0.0), (0.06, 0.6), (0.42, 1.0), (part, 0.0)) * np.maximum(0.65 + 0.4 * wander(rng, part, 45.0), 0.05)
    out.add(unit(scrape), 0.24, 0.20)
    out.add(unit(ringing(knock(0.0016), varied(rng, GUN + shaft[3:9], 0.04), 0.35)), 0.77, 0.9)
    for at in (1.06, 1.62):
        part = spread(rng, 0.40, 0.05)
        piston = filtered(hiss(rng, part), joined(high(220.0), band(620.0, 0.7), low(1800.0))) * shape(part, (0.0, 0.0), (0.05, 0.6), (0.8 * part, 1.0), (part, 0.0))
        piston *= np.maximum(0.8 + 0.25 * wander(rng, part, 35.0), 0.1)
        air = moving_band(rng, part, shape(part, (0.0, 1700.0), (part, 3400.0)), 0.9) * shape(part, (0.0, 0.0), (0.1, 0.4), (0.85 * part, 1.0), (part, 0.0))
        out.add(unit(piston), at, 0.26)
        out.add(unit(air), at, 0.10)
        out.add(unit(ringing(knock(0.0030), varied(rng, GUN, 0.05), 0.3)), at + part - 0.01, 0.65)
    out.add(unit(ringing(rough(rng, 0.0007), varied(rng, STEEL_PART + SMALL_PARTS + GUN[2:], 0.04), 0.2)), 2.24, 0.45)
    out.add(unit(ringing(rough(rng, 0.0011), varied(rng, STEEL_PART + SMALL_PARTS + GUN[1:], 0.04), 0.3)), 2.31, 0.85)
    return vault(out.data, 0.06, length)


def gun_empty(rng, _variant):
    """The trigger falls on nothing: a dry, bright double click."""
    length = 0.16
    release = unit(_click(rng, length, 0.001, 0.0005, STEEL_PART + SMALL_PARTS))
    fallen = unit(_click(rng, length, 0.001 + rng.uniform(0.026, 0.034), 0.0007, STEEL_PART + SMALL_PARTS + [(980.0, 0.030, 0.3), (1620.0, 0.028, 0.4)]))
    return 0.4 * release + fallen


def gun_misfire(rng, _variant):
    """The trigger falls, but water stands in the valve: a dull click, spluttering air, drops."""
    length = 0.5
    dull = [(310.0, 0.035, 1.0), (560.0, 0.030, 0.9), (900.0, 0.022, 0.6), (1500.0, 0.012, 0.25)]
    click = unit(_click(rng, length, 0.001, 0.0011, dull))
    splutter = np.zeros(samples(length))
    at = 0.022
    while at < 0.24:
        part = rng.uniform(0.016, 0.034)
        puff = filtered(hiss(rng, part), joined(high(260.0), low(1300.0), low(2000.0))) * np.sin(np.pi * times(part) / part) ** 2
        splutter = Track(length).add(splutter).add(unit(puff), at, rng.uniform(0.4, 1.0) * np.exp(-at / 0.12)).data
        at += part * rng.uniform(0.8, 1.3)
    wet = bubbles(rng, length, shape(length, (0.0, 0.0), (0.03, 230.0), (0.2, 90.0), (0.4, 6.0), (length, 0.0)), 1.3, 5.5, 0.6, rise=0.25)
    drops = Track(length)
    for _ in range(2):
        drops.add(bubble(rng.uniform(1.6, 2.6), 0.5), rng.uniform(0.27, 0.42), rng.uniform(0.6, 1.0))
    return 0.8 * click + 0.42 * unit(splutter) + 0.55 * unit(wet) + 0.16 * unit(drops.data)


def gun_drip(rng, _variant):
    """One drop falls from the gun into a puddle: the touch, then the bubble it takes along."""
    length = 0.24
    drop = Track(length)
    touch = filtered(hiss(rng, 0.006), joined(high(2500.0), low(7000.0))) * fall(0.006, 0.0006, 0.005)
    drop.add(unit(touch), 0.001, 0.22)
    radius = rng.uniform(1.5, 2.9)
    drop.add(bubble(radius, rng.uniform(0.25, 0.5)), 0.001 + rng.uniform(0.010, 0.020), 1.0)
    if rng.random() < 0.6:
        drop.add(bubble(radius * rng.uniform(0.5, 0.8), 0.4), rng.uniform(0.045, 0.08), 0.3)
    return vault(drop.data, 0.12, length)


def gun_dry(rng, _variant):
    """The wet gun is held to the hot iron of a stove: drops hiss away and jump."""
    length = 1.3
    out = Track(length)
    for at, strength in ((0.02, 1.0), (0.21, 0.6), (0.36, 0.8), (0.62, 0.45), (0.80, 0.3)):
        part = rng.uniform(0.28, 0.46)
        steam = moving_band(rng, part, shape(part, (0.0, 3200.0), (0.05, 5200.0), (part, 6800.0)), 1.6)
        steam *= fall(part, 0.006, part * 0.28) * np.maximum(0.75 + 0.5 * wander(rng, part, 40.0), 0.05)
        out.add(unit(steam), at + rng.uniform(0.0, 0.03), strength)
    jumps = grains(rng, length, shape(length, (0.0, 90.0), (0.7, 40.0), (1.1, 4.0), (length, 0.0)), 1800.0, 7000.0, 0.006)
    return vault(unit(out.data) + 0.35 * unit(jumps), 0.08, length)


def _chips(rng, length, start, strength=1.0):
    """Splinters of brick that fall on the ground."""
    falling = shape(length, (0.0, 0.0), (start, 0.0), (start + 0.06, 260.0 * strength), (0.7 * length, 60.0 * strength), (length, 0.0))
    return grains(rng, length, falling, 1500.0, 6000.0, 0.010)


def _brick(rng, length, width):
    """A wall takes a blow: dull, and gone at once."""
    wall = [(130.0, 0.05, 0.45), (240.0, 0.045, 0.6), (430.0, 0.035, 0.8), (760.0, 0.025, 0.9), (1350.0, 0.018, 0.9), (2300.0, 0.012, 0.8), (3600.0, 0.008, 0.6)]
    crush = filtered(hiss(rng, length), joined(high(700.0), low(4500.0))) * fall(length, 0.0008, 0.035)
    return unit(ringing(knock(width), varied(rng, wall, 0.08), length)) + 0.45 * unit(crush)


def harpoon_wall(rng, _variant):
    """The steel tip hits brick, and the shaft trembles."""
    length = 0.75
    shaft = varied(rng, rod(spread(rng, 150.0, 0.06), 0.50, 0.9, 0.0), 0.01, 0.6)
    ring = unit(ringing(rough(rng, 0.0004), shaft, length))
    hit = 0.9 * _brick(rng, length, 0.0006) + ring + 0.10 * unit(_chips(rng, length, 0.05))
    return vault(hit, 0.28, length)


def harpoon_body(rng, _variant):
    """Something soft and wet stops the harpoon."""
    length = 0.40
    thud = unit(ringing(knock(0.007), varied(rng, [(88.0, 0.10, 1.0), (152.0, 0.08, 0.8), (260.0, 0.05, 0.5), (430.0, 0.035, 0.3)], 0.08), length))
    flesh = filtered(hiss(rng, length), joined(high(260.0), low(1300.0), low(2200.0))) * fall(length, 0.003, 0.11)
    wet = bubbles(rng, length, shape(length, (0.0, 200.0), (0.1, 120.0), (length, 0.0)), 1.5, 6.0, 0.6, rise=0.2)
    shaft = ringing(knock(0.0012), varied(rng, rod(150.0, 0.07, 6.0), 0.04), length)
    return vault(thud + 0.65 * unit(flesh) + 0.24 * unit(wet) + 0.06 * unit(shaft), 0.12, length)


def wrench_swing(rng, _variant):
    """A short piece of steel cuts the air; the sleeve goes with it."""
    length = 0.42
    peak = rng.uniform(0.19, 0.23)
    air = moving_band(rng, length, shape(length, (0.0, 260.0), (peak, spread(rng, 880.0, 0.1)), (length, 300.0)), 1.1)
    air *= shape(length, (0.0, 0.0), (peak, 1.0), (peak + 0.12, 0.12), (length, 0.0)) ** 1.5
    sleeve = rustle(rng, length, shape(length, (0.0, 0.3), (0.10, 1.0), (0.25, 0.3), (length, 0.0)), 900.0, 3500.0)
    return unit(air) + 0.10 * unit(sleeve)


def wrench_wall(rng, _variant):
    """Heavy steel on brick. The hand around the handle swallows the ringing."""
    length = 0.60
    steel = varied(rng, rod(spread(rng, 1050.0, 0.05), 0.24, 1.2, 0.1), 0.03, 0.4)
    jaw = [(spread(rng, f, 0.03), 0.05, w) for f, w in ((1580.0, 0.7), (2320.0, 0.7), (4150.0, 0.6), (5100.0, 0.5))]
    force = Track(length).add(rough(rng, 0.0005), 0.0).add(rough(rng, 0.0005), rng.uniform(0.020, 0.036), rng.uniform(0.15, 0.3)).data
    ring = unit(ringing(force, steel + jaw, length))
    hit = _brick(rng, length, 0.0009) + ring + 0.08 * unit(_chips(rng, length, 0.04, 0.7))
    return vault(hit, 0.24, length)


def wrench_body(rng, _variant):
    """Steel on a coat with somebody in it."""
    length = 0.36
    thud = unit(ringing(knock(0.006), varied(rng, [(76.0, 0.11, 1.0), (128.0, 0.09, 0.9), (215.0, 0.06, 0.6), (370.0, 0.04, 0.35)], 0.08), length))
    coat = filtered(hiss(rng, length), joined(high(320.0), low(1700.0), low(2600.0))) * fall(length, 0.002, 0.07)
    cloth = rustle(rng, length, shape(length, (0.0, 0.2), (0.06, 1.0), (0.2, 0.3), (length, 0.0)))
    return vault(thud + 0.9 * unit(coat) + 0.10 * unit(cloth), 0.12, length)


def pickup(rng, _variant):
    """A harpoon is taken off the bricks and goes into the quiver."""
    length = 0.50
    shaft = rod(spread(rng, 150.0, 0.04), 0.16, 3.0, 0.0)
    out = Track(length)
    out.add(unit(ringing(knock(0.0008), varied(rng, shaft, 0.03), 0.3)), 0.004, 0.55)
    out.add(unit(ringing(knock(0.0010), varied(rng, shaft, 0.03), 0.3)), 0.05 + rng.uniform(0.0, 0.03), 0.30)
    cloth = rustle(rng, length, shape(length, (0.0, 0.1), (0.2, 1.0), (0.34, 0.7), (length, 0.0)), 500.0, 3500.0)
    out.add(unit(ringing(knock(0.0022), varied(rng, GUN + shaft[3:8], 0.05), 0.2)), 0.31, 0.60)
    return vault(out.data + 0.30 * unit(cloth), 0.08, length)
