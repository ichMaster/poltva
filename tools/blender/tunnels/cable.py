"""The steel cable of the bell. It runs on iron eyes from the opening of the service passage through all rooms to
the last keeper. It is bright, because he uses it. Nothing else shows the way: where it is, he has gone."""

import math

from props.geo import lerp, tube
from sluice.shapes import turned as cast
from sluice_hall.masonry import Wall, steps
from . import things as t
from .place import high, low, room_at
from .things import Rusting, stone

# How far its middle is from the wall, how thick it is, and how far apart its eyes are.
OFF, RADIUS, APART = 0.043, 0.011, 1.75
BRIGHT = (0.64, 0.68, 0.72)
# From here to there the cable is in the hall, along the wall of the gallery.
HALL_WALL_X = -10.02


def legs():
    """Two ways, each a list of (wall, start, end) with (along, up). At the corners the ends reach so far
    that the cable goes around the edge and not through it."""
    drain_z, inside_x = high("Floor/DrainFloor")[2], high("Floor/DrainFloor")[0]
    settling_x = low("Floor/DrainFloor")[0]
    foot, top = low("Floor/ValveStair")[2], high("Floor/ValveStair")[2]
    door_z = high("Walls/SettlingWallEast2")[2]
    walkway_z = high("Props/Walkway")[2]
    way_z0, way_z1 = high("Walls/MachineWallWest5")[2], low("Walls/MachineWallWest6")[2]
    # Two such ways from an edge are still less than 6 cm away from it.
    e = 0.028
    first = [
        (Wall("x", -77.3, -1), (HALL_WALL_X, 2.1), (-14.6 - e, 2.1)),
        (Wall("x", -77.0, -1), (-14.75, 2.12), (-19.6 + 0.09, 2.14)),
        (Wall("z", inside_x, 1), (-77.1, 2.14), (-79.55, 2.12)),
        (Wall("z", inside_x, 1), (-79.72, 1.95), (drain_z - e, 1.08)),
        (Wall("x", drain_z, -1), (inside_x - 0.12, 1.06), (settling_x + 0.12, 1.06)),
        (Wall("z", settling_x, -1), (drain_z - e, 1.08), (-79.74, 2.78)),
        # It passes the iron walkway a little above its grating and below its rail.
        (Wall("z", settling_x, -1), (-80.0, 2.9), (walkway_z + 0.55, 2.92)),
        (Wall("z", settling_x, -1), (walkway_z + 0.2, 3.24), (door_z + 0.14, 3.26)),
        (Wall("z", settling_x, -1), (door_z + 0.06, 3.5), (door_z + 0.05, 4.8), 0.051),
        # Around the corner stones.
        (Wall("z", settling_x, -1), (door_z - 0.045, 4.85), (door_z - 0.055, 4.88), 0.062),
        (Wall("x", door_z, -1), (settling_x + 0.03, 4.93), (-20.9 - 0.03, 4.95)),
        (Wall("z", -20.9, 1), (door_z + 0.1, 4.97), (-95.4 - 0.09, 5.0), 0.051),
        (Wall("x", -95.4, -1), (-20.9 + 0.09, 5.0), (-17.4 + 0.03, 4.95)),
        (Wall("z", -17.4, 1), (-95.3, 4.94), (-88.6 - 0.03, 4.94)),
        (Wall("x", -88.6, 1), (-17.4 - 0.06, 4.94), (-19.6 + 0.09, 4.96)),
        (Wall("z", -19.6, 1), (foot - 0.25, 4.98), (top - 0.05, 7.08)),
        # Over the opening of the way to the wheel.
        (Wall("z", -19.6, 1), (-84.0, 7.12), (way_z0 - 0.2, 7.53)),
        (Wall("z", -19.6, 1), (way_z0 - 0.05, 7.54), (way_z1 + 0.05, 7.54)),
        (Wall("z", -19.6, 1), (way_z1 + 0.2, 7.53), (-77.0 - 0.09, 7.14)),
        (Wall("x", -77.0, -1), (-19.6 + 0.09, 7.12), (-10.5 - 0.09, 7.1)),
        (Wall("z", -10.5, -1), (-77.09, 7.1), (-86.0 - e, 7.0)),
        (Wall("x", -86.0, -1), (-10.42, 7.0), (HALL_WALL_X, 7.0)),
    ]
    stair = low("Floor/StairDown")[2]
    second = [
        (Wall("x", -92.2, -1), (HALL_WALL_X, 7.0), (-13.9 + 0.09, 7.12)),
        (Wall("z", -13.9, 1), (-92.29, 7.12), (-93.35, 7.1)),
        # Over the back door.
        (Wall("z", -13.9, 1), (-93.6, 7.0), (stair + 0.1, 5.12)),
        (Wall("z", -13.9, 1), (-96.9, 5.1), (-97.61, 5.1)),
        (Wall("x", -97.7, 1), (-13.9 + 0.09, 5.09), (-10.5 - 0.09, 4.95)),
        (Wall("z", -10.5, -1), (-97.61, 4.93), (-95.42, 4.98)),
    ]
    return first, second


def points_of(way):
    """The places at which the cable is held: (point, wall, along, up, offset)."""
    result = []
    for wall, (a0, b0), (a1, b1), *off in way:
        out = off[0] if off else OFF
        long = math.hypot(a1 - a0, b1 - b0)
        count = max(1, round(long / APART))
        for k in range(count + 1):
            s = k / count
            # Its irons are not at the edge of a wall but a little before it.
            inside = min(max(s, 0.13 / long), 1 - 0.13 / long) if long > 0.3 else 0.5
            result.append((wall(lerp(a0, a1, s), lerp(b0, b1, s), out), wall, lerp(a0, a1, inside), lerp(b0, b1, inside), out))
    return result


def lay(model, way, rng):
    """The cable hangs a little between its irons."""
    points = points_of(way)
    last = None
    for (p, *_), (q, *_) in zip(points, points[1:]):
        long = math.dist(p, q)
        middle = tuple((a + b) / 2 for a, b in zip(p, q))
        line = [p, q]
        if long > 0.7:
            line = [p, (middle[0], middle[1] - 0.011 * long, middle[2]), q]
        tube(room_part(model, middle, "paint"), line, RADIUS, 4, BRIGHT, False)
    for _, wall, a, b, out in points:
        p = wall(a, b, out)
        if last and math.dist(p, last) < 0.35:
            continue
        last = p
        eye(room_part(model, p, "rust"), wall, a, b, out, rng)


def room_part(model, p, material):
    """In the reveals of the wall to the hall it belongs to the room behind."""
    return model.of(room_at((min(p[0], -10.52), p[1], p[2])))(material)


def eye(part, wall, a, b, out, rng):
    """An iron that has been driven into a joint, with a hole for the cable."""
    with Rusting(part, 1.0, a) as here:
        stone(here, wall, (a - 0.011, a + 0.011), (b - 0.024, b + 0.022), (-0.01, min(out + 0.015, 0.06)), (0.66, 0.56, 0.5), 0.0)


def end_at_him(model, rng):
    """It goes into a sleeve in the wall, above the door of the last keeper."""
    wall = Wall("z", -10.5, -1)
    a, b = -95.3, 4.985
    part = model.of("Porch")
    tube(part("paint"), [wall(-95.42, 4.98, OFF), wall(a + 0.04, b, 0.035), wall(a + 0.07, b, -0.03)], RADIUS, 5, BRIGHT, False)
    cast(part("rust"), wall(a + 0.05, b, -0.01), (-1.0, 0.0, 0.0), [(0.036, 0.0), (0.036, 0.03), (0.02, 0.032), (0.02, 0.0)], 8, (0.8, 0.7, 0.6))


def prints(model, rng):
    """Wet prints of his boots, from the foot of the stair past the barricade to his door."""
    way = [(-13.25, -96.95), (-12.95, -97.3), (-12.2, -97.28), (-11.35, -96.95), (-10.98, -96.2), (-10.95, -95.4), (-10.85, -94.95), (-10.72, -94.87)]
    lengths = [0.0]
    for p, q in zip(way, way[1:]):
        lengths.append(lengths[-1] + math.dist(p, q))
    for k, at in enumerate(steps(0.05, lengths[-1] - 0.02, 0.33)):
        i = next(n for n in range(1, len(lengths)) if lengths[n] >= at)
        s = (at - lengths[i - 1]) / (lengths[i] - lengths[i - 1])
        p, q = way[i - 1], way[i]
        x, z = lerp(p[0], q[0], s), lerp(p[1], q[1], s)
        heading = (q[0] - p[0] + rng.uniform(-0.08, 0.08), q[1] - p[1] + rng.uniform(-0.08, 0.08))
        room = "Stair" if x < -12.7 else "Porch"
        t.boot(model.of(room)("silt"), x, 3.0135, z, heading, k % 2 == 0, rng, 0.75)


def build(model, rng_of):
    first, second = legs()
    lay(model, first, rng_of(80))
    lay(model, second, rng_of(81))
    end_at_him(model, rng_of(82))
    prints(model, rng_of(83))
