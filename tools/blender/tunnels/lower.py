"""What is in the rooms at the level of the bank: the service passage, the machine chamber with its dead
pump, the store and the drain that one crawls through."""

import math

from props import furniture as fu
from props.geo import Frame, add, lathe, lerp, mul, shade, tint, tube
from sluice.shapes import turned as cast
from sluice_hall.masonry import Wall, chain, flat, mottled, noise, patch, rubble, segment, steps, turned
from . import things as t
from .place import BLOCKS, HALL_X, high, low, streak
from .things import X, Y, Z, Rusting, beam, box, stone

FLOOR = 0.3
MACHINE_X, MACHINE_Z = (-19.6, -14.6), (-83.6, -77.0)


def streaks():
    """Before the walls are made: where rust runs down them."""
    for x, y, z, wide, long in ((-12.05, 2.35, -78.5, 0.3, 1.5), (-14.6, 4.55, -80.9, 0.35, 2.6), (-14.6, 3.9, -82.7, 0.22, 1.7),
                                (-19.6, 4.0, -82.4, 0.3, 2.2), (-17.95, 3.75, -83.6, 0.35, 2.4), (-18.9, 2.8, -77.0, 0.25, 1.9),
                                (-16.6, 2.8, -77.0, 0.22, 1.4), (-19.6, 2.3, -87.2, 0.3, 1.4), (-14.6, 2.5, -86.2, 0.25, 1.7)):
        streak((x, y, z), wide, long)


# --- The service passage -------------------------------------------------------------------

def build_service(model, rng):
    part = model.of("Service")
    x0, x1, z0, z1 = -14.6, HALL_X, -78.5, -77.3
    far, near = Wall("x", z0, 1), Wall("x", z1, -1)
    # The leaf of an iron door that stood here once. It leans open against the wall.
    rust = part("rust")
    a0, a1, b0, b1 = -11.95, -10.85, FLOOR + 0.03, 2.2
    with Rusting(rust, 0.95, 2.0) as here:
        for k, (p, q) in enumerate(((a0, (a0 + a1) / 2 - 0.02), ((a0 + a1) / 2 + 0.02, a1))):
            stone(here, far, (p, q), (b0, b1), (0.0, 0.028 + 0.004 * k), (0.95, 0.9, 0.86), 0.006)
        for b in (b0 + 0.12, 1.25, b1 - 0.14):
            stone(here, far, (a0 + 0.02, a1 + 0.05), (b - 0.045, b + 0.045), (0.0, 0.045), (0.9, 0.82, 0.76), 0.006)
            for a in steps(a0 + 0.1, a1 - 0.08, 0.17):
                t.rivet(here, far(a, b, 0.045), Z, 0.013)
        for b in (b0 + 0.12, b1 - 0.14):
            cast(here, far(a1 + 0.05, b - 0.07, 0.03), Y, [(0.0, 0.0), (0.024, 0.0), (0.024, 0.14), (0.0, 0.14)], 7)
    ring = [far(a0 + 0.16 + 0.055 * math.sin(k), 1.16 - 0.055 * math.cos(k), 0.056) for k in steps(0, math.tau, math.tau / 9)]
    tube(part("chain"), ring, 0.007, 4, (0.9, 0.86, 0.8), False)
    # A pipe under the vault. It has dripped at its joints for years.
    y, z = 2.6, -78.31
    t.pipe(rust, [(x0 + 0.02, y, z), (-12.6, y - 0.012, z), (x1 + 0.02, y, z)], 0.052, 8, 0.95, None, (0.19, 0.62), True)
    for x in (-13.9, -12.9, -11.5):
        tube(rust, [far(x, y + 0.13, 0.0), (x, y + 0.09, z), (x, y - 0.06, z), far(x, y - 0.08, 0.0)], 0.009, 4, (0.7, 0.6, 0.52), False)
    # Two ribs of the vault, as strong as one brick.
    for x in (-13.35, -11.4):
        for wall in (far, near):
            stone(part("zone_6_slab"), wall, (x - 0.13, x + 0.13), (2.21, 2.36), (-0.05, 0.055), mottled(rng, 0.9), 0.012)
        curve = [(-77.9 + a, 2.35 + b) for a, b in segment(0.555, 0.47, 10)]
        bricks = part("brick_wall")
        patch(bricks, [[(x + s, b, a) for s in (-0.12, 0.12)] for a, b in curve], lambda p: (0, 2.35 - p[1], -77.9 - p[2]), 0.85)
        for side in (-1, 1):
            patch(bricks, [[(x + side * 0.12, b + k * 0.08, a + k * 0.08 * (1 if a > -77.9 else -1)) for a, b in curve] for k in (0, 1)], (side, 0, 0), 0.7)
    # Mud from the surges along the walls. In the middle it is trodden away.
    for wall_z, side in ((z0, 1), (z1, -1)):
        silt_along(part("silt"), (x0 + 0.5, x1), wall_z, side, rng)
    for _ in range(9):
        rubble(part("brick_wall"), rng.uniform(x0 + 0.3, x1 - 0.2), FLOOR - 0.005, rng.choice((z0 + rng.uniform(0.07, 0.17), z1 - rng.uniform(0.07, 0.17))), rng, 0.75)
    t.fringe(part("moss"), near, -13.2, -11.9, 0.75, rng, 0.3)
    t.fringe(part("moss"), far, -14.5, -13.5, 0.7, rng, 0.3)
    for _ in range(7):
        lime(part("paint"), (rng.uniform(x0 + 0.4, x1 - 0.2), 2.86, -77.9 + rng.uniform(-0.12, 0.12)), rng)


def silt_along(part, span, place, side, rng, floor=FLOOR, axis="x", wide=0.3, high_=0.045):
    """A ledge of dried mud along the foot of a wall."""
    seed = rng.uniform(0, 40)
    rows, shades = [], []
    lines = steps(span[0], span[1], 0.28)
    for v, (out, up) in enumerate(((-0.01, 1.0), (0.35, 0.75), (0.75, 0.3), (1.0, -0.12))):
        row = []
        for a in lines:
            k = 0.55 + 0.75 * max(-0.4, noise(a, seed, 0, 0.9) + 0.4 * noise(a, seed, 4, 3.0))
            q = place + side * wide * out * k
            y = floor + max(-0.006, high_ * up * k)
            row.append((a, y, q) if axis == "x" else (q, y, a))
        rows.append(row)
    patch(part, rows, Y, lambda p: (1.15 + 0.3 * noise(p[0], 0, p[2], 1.5),) * 3)


def lime(part, top, rng, long=None):
    """A little stalactite below a joint."""
    long = long or rng.uniform(0.05, 0.16)
    tube(part, [(top[0], top[1] + 0.02, top[2]), (top[0], top[1] - long * 0.4, top[2]), (top[0], top[1] - long, top[2])], [0.012, 0.006, 0.0015], 4, (0.42, 0.4, 0.34), False)


# --- The machine chamber -------------------------------------------------------------------

def build_ceiling(model, rng):
    """The ceiling is the floor of the tank room: joists, and the boards that lie on them."""
    part = model.of("Machine")
    dark = part("wood_dark")
    under, top = low("Floor/TankFloor")[1], high("Floor/TankFloor")[1]
    for wall, span in ((Wall("z", MACHINE_X[0], 1), MACHINE_Z), (Wall("z", MACHINE_X[1], -1), MACHINE_Z), (Wall("x", MACHINE_Z[0], 1), MACHINE_X), (Wall("x", MACHINE_Z[1], -1), MACHINE_X)):
        patch(part("brick_wall"), [[wall(a, b) for a in steps(*span, 1.3)] for b in (under - 0.03, top - 0.05)], wall.normal, 0.7)
    # Below the tank it has dripped for a hundred years: the wood there is black.
    def wet(x, z):
        return max(0.0, 1 - math.hypot(x + 16.0, z + 81.6) / 1.9)
    x = steps(*MACHINE_X, 0.26)
    for a, b in zip(x, x[1:]):
        tone = tint(rng, (0.62, 0.55, 0.47), 0.15)
        rows = [[(q, top - 0.06, z) for q in (a + 0.004, b - 0.004)] for z in steps(*MACHINE_Z, 1.4)]
        patch(dark, rows, (0, -1, 0), lambda p, c=tone: shade(c, 0.8 - 0.5 * wet(p[0], p[2])), False)
    flat(part("darkness"), [(p, top - 0.05, q) for p, q in ((MACHINE_X[0] - 0.03, MACHINE_Z[0] - 0.03), (MACHINE_X[1] + 0.03, MACHINE_Z[0] - 0.03), (MACHINE_X[1] + 0.03, MACHINE_Z[1] + 0.03), (MACHINE_X[0] - 0.03, MACHINE_Z[1] + 0.03))], (0, -1, 0))
    for z in steps(MACHINE_Z[0] + 0.35, MACHINE_Z[1] - 0.35, 0.86):
        tone = tint(rng, (0.6, 0.53, 0.45), 0.12)
        cuts = steps(MACHINE_X[0] - 0.05, MACHINE_X[1] + 0.05, 1.7)
        for a, b in zip(cuts, cuts[1:]):
            k = 1 - 0.5 * wet((a + b) / 2, z)
            box(dark, Frame(((a + b) / 2, (under + 0.03 + top - 0.06) / 2, z)), (0, 0, 0), (b - a, top - 0.09 - under, 0.17), shade(tone, k), hide=("-x", "+x", "+y"))
    # Threads of rust and slime below the leak.
    for _ in range(16):
        x, z = -16.0 + rng.gauss(0, 0.5), -81.6 + rng.gauss(0, 0.5)
        if -18.3 < x < -16.3 and -81.9 < z < -79.1 or rng.random() < 0.5:
            t.thread(part("moss"), (x, under + 0.06, z), rng.uniform(0.12, 0.4), rng, 0.007)


def build_pump(model, rng):
    """A steam pump with a flywheel: two lying cylinders, crank and rods, a case with the valves, and over
    it a vessel for air. All of it has seized."""
    rust, iron = model.batch.part("Machine_Pump", "rust"), model.batch.part("Machine_Pump", "iron")
    (x0, y0, z0), (x1, y1, z1) = low("Props/DeadPump"), high("Props/DeadPump")
    f = Frame(((x0 + x1) / 2, y0, (z0 + z1) / 2))
    hx, hz = (x1 - x0) / 2, (z1 - z0) / 2
    # A kerb of stones on the floor, and the foundation on it.
    stones = model.of("Machine")("zone_6_slab")
    for side in (-1, 1):
        for a0, a1 in ((-hz, -0.4), (-0.4, 0.6), (0.6, hz)):
            stone(stones, lambda a, b, c, s=side: f(s * (hx - 0.25 + b), c, a), (a0 + 0.005, a1 - 0.005), (0.0, 0.29), (-0.02, 0.035), mottled(rng, 0.8), 0.012)
        stone(stones, lambda a, b, c, s=side: f(a, c, s * (hz - 0.25 + b)), (-hx, hx), (0.0, 0.29), (-0.02, 0.034), mottled(rng, 0.8), 0.012)
    with Rusting(rust, 0.92, 4.0) as here:
        for x in (-0.62, 0.62):
            box(here, f, (x, 0.13, 0), (0.24, 0.26, 2 * hz - 0.06), (0.9, 0.86, 0.82), 0.02)
            for z in steps(-hz + 0.2, hz - 0.2, 0.62):
                t.rivet(here, f(x + math.copysign(0.07, x), 0.26, z), Y, 0.026)
        for z in (-hz + 0.12, -0.35, 0.45, hz - 0.1):
            box(here, f, (0, 0.12, z), (1.0, 0.2, 0.16), (0.8, 0.76, 0.72), hide=("-x", "+x", "-y"))
        box(here, f, (0, 0.04, 0), (1.1, 0.05, 2 * hz - 0.2), (0.45, 0.42, 0.4), hide=("-y",))
    axle_y, axle_z = 0.8, 0.62
    # The flywheel stands on the side from which one comes in.
    wheel_x, big = hx - 0.09, 0.765
    with Rusting(iron, 1.2, 1.0) as here:
        sides = 22
        outline = [(big - 0.1, -0.05), (big, -0.065), (big, 0.065), (big - 0.1, 0.05)]
        points = [f(wheel_x + w, axle_y + r * math.cos(k * math.tau / sides), axle_z + r * math.sin(k * math.tau / sides)) for r, w in outline for k in range(sides)]
        faces = [(m * sides + k, m * sides + (k + 1) % sides, ((m + 1) % 4) * sides + (k + 1) % sides, ((m + 1) % 4) * sides + k) for m in range(4) for k in range(sides)]
        centre = f(wheel_x, axle_y, axle_z)

        def away(p):
            """Out of the ring of the rim."""
            y, z = p[1] - centre[1], p[2] - centre[2]
            long = math.hypot(y, z) or 1.0
            k = (big - 0.05) / long
            return (p[0] - centre[0], y - y * k, z - z * k)
        here.add(points, turned(points, faces, away), (0.95, 0.9, 0.86))
        for k in range(6):
            a = 0.35 + k * math.tau / 6
            way = [f(wheel_x, axle_y + r * math.cos(a + d), axle_z + r * math.sin(a + d)) for r, d in ((0.07, 0.0), (0.24, 0.2), (0.45, 0.2), (big - 0.07, 0.02))]
            tube(here, way, [0.042, 0.034, 0.03, 0.038], 6, (0.9, 0.86, 0.8), False)
        cast(here, f(wheel_x - 0.1, axle_y, axle_z), X, [(0.0, 0.0), (0.125, 0.0), (0.125, 0.19), (0.06, 0.2), (0.06, 0.235), (0.0, 0.235)], 12)
        # The shaft, its bearings and the two cranks.
        cast(here, f(-hx + 0.05, axle_y, axle_z), X, [(0.0, 0.0), (0.05, 0.0), (0.05, 2 * hx - 0.12)], 9)
    lines = (-0.5, 0.28)
    for x in (-0.86, -0.1, 0.62):
        with Rusting(rust, 0.85, x) as here:
            for side in (-1, 1):
                beam(here, f(x, 0.24, axle_z + side * 0.24), f(x, axle_y - 0.02, axle_z + side * 0.05), 0.12, 0.07, (0.9, 0.86, 0.82))
            box(here, f, (x, axle_y + 0.01, axle_z), (0.14, 0.19, 0.24), (0.95, 0.9, 0.86), 0.025)
            for side in (-1, 1):
                t.rivet(here, f(x, axle_y + 0.105, axle_z + side * 0.085), Y, 0.024)
            lathe(here, Frame(f(x, axle_y + 0.105, axle_z)), [(0.02, 0.0), (0.02, 0.02), (0.032, 0.03), (0.032, 0.07), (0.0, 0.075)], 7, (0.8, 0.7, 0.5))
    for n, x in enumerate(lines):
        phase = 0.7 + n * math.pi / 2
        pin = (axle_y + 0.2 * math.sin(phase), axle_z + 0.2 * math.cos(phase))
        with Rusting(rust, 0.95, x) as here:
            for side in (-1, 1):
                cast(here, f(x + side * 0.085 - 0.025, axle_y, axle_z), X, [(0.0, 0.0), (0.26, 0.0), (0.26, 0.05), (0.0, 0.05)], 14, (0.92, 0.88, 0.84))
            cast(here, f(x - 0.085, *pin), X, [(0.04, 0.0), (0.04, 0.17)], 7)
        head_z = -0.18 - 0.1 * n
        # The rods were kept bright once, so less rust has eaten them.
        beam(iron, f(x, *pin), f(x, axle_y, head_z), 0.045, 0.085, (0.72, 0.66, 0.6), 0.008)
        with Rusting(rust, 1.0, x + 3) as here:
            box(here, f, (x, axle_y, head_z), (0.17, 0.17, 0.15), (0.95, 0.9, 0.84), 0.02)
            for up in (-0.115, 0.115):
                beam(here, f(x, axle_y + up, 0.1), f(x, axle_y + up, -0.62), 0.12, 0.035, (0.85, 0.8, 0.76))
        tube(iron, [f(x, axle_y, head_z), f(x, axle_y, -0.62)], 0.027, 7, (0.8, 0.75, 0.7), False)
        # The cylinder, with covers held by bolts at both ends.
        with Rusting(rust, 1.0, x + 5) as here:
            back, front = -hz + 0.06, -0.56
            cast(here, f(x, axle_y, back), Z, [(0.0, 0.0), (0.18, 0.0), (0.2, 0.03), (0.285, 0.03), (0.285, 0.085), (0.235, 0.085), (0.235, 0.36), (0.25, 0.37), (0.25, 0.41), (0.235, 0.42),
                                             (0.235, front - back - 0.085), (0.285, front - back - 0.085), (0.285, front - back - 0.03), (0.1, front - back - 0.03),
                                             (0.075, front - back + 0.05), (0.0, front - back + 0.05)], 13, (0.95, 0.92, 0.88))
            for k in range(10):
                a = math.tau * (k + 0.5) / 10
                for z, way in ((front - 0.03, 1), (back + 0.03, -1)):
                    t.rivet(here, f(x + 0.25 * math.cos(a), axle_y + 0.25 * math.sin(a), z), (0, 0, way), 0.02)
            box(here, f, (x, 0.45, (back + front) / 2), (0.26, 0.4, 0.45), (0.8, 0.76, 0.72), hide=("-y", "+y"))
    # The case with the valves lies across both cylinders.
    with Rusting(rust, 1.0, 8.0) as here:
        case_z = -1.0
        box(here, f, (-0.11, 1.13, case_z), (1.25, 0.26, 0.42), (0.95, 0.9, 0.86), 0.02)
        box(here, f, (-0.11, 1.275, case_z), (1.33, 0.045, 0.5), (0.9, 0.86, 0.82), 0.01)
        for x in steps(-0.68, 0.46, 0.19):
            for side in (-1, 1):
                t.rivet(here, f(x, 1.297, case_z + side * 0.215), Y, 0.02)
        # The vessel for air: a riveted dome.
        lathe(here, Frame(f(-0.4, 1.29, case_z)), [(0.19, 0.0), (0.19, 0.03), (0.11, 0.035), (0.11, 0.1), (0.2, 0.17), (0.235, 0.3), (0.235, 0.62), (0.243, 0.63), (0.243, 0.68), (0.235, 0.69),
                                                   (0.22, 0.84), (0.15, 0.95), (0.05, 0.99), (0.05, 1.03), (0.0, 1.035)], 14, (0.95, 0.91, 0.87))
        for k in range(14):
            a = math.tau * k / 14
            t.rivet(here, f(-0.4 + 0.243 * math.cos(a), 1.29 + 0.655, case_z + 0.243 * math.sin(a)), (math.cos(a), 0, math.sin(a)), 0.015)
        # The plate of its maker.
        box(here, f, (0.18, 1.13, case_z + 0.215), (0.42, 0.16, 0.012), (0.62, 0.55, 0.5), 0.004)
    plate = Wall("x", f(0, 0, case_z + 0.221)[2], 1)
    t.text(model.batch.part("Machine_Pump", "paint"), plate, "1889", f(0.02, 0, 0)[0], f(0, 1.085, 0)[1], 0.09, (0.62, 0.55, 0.42), rng, 0.016, out=0.007)
    # The pipes. One brought the steam from the other side of the wall, one took the water up to the tank.
    rise = f(0.26, 1.29, case_z)
    t.pipe(rust, [rise, (rise[0], 4.62, rise[2]), (rise[0] + 0.02, 4.62, -80.95), (MACHINE_X[1] - 0.02, 4.62, -80.95)], 0.062, 9, 1.0, 0.22, (0.02, 0.3, 0.78))
    lift = f(-0.72, 1.0, case_z + 0.12)
    t.pipe(rust, [lift, (lift[0] - 0.1, 1.45, lift[2]), (lift[0] - 0.1, 3.75, lift[2]), (lift[0] - 0.1, 3.75, MACHINE_Z[0] + 0.02)], 0.1, 10, 0.95, 0.26, (0.2, 0.62))
    t.valve(rust, (lift[0] - 0.1, 2.75, lift[2]), Y, (0.5, 0, 1), 0.1, rng, 0.19, 0.4)
    cast(rust, (MACHINE_X[1] - 0.05, 4.62, -80.95), X, [(0.05, 0.0), (0.13, 0.0), (0.13, 0.05)], 12, (0.7, 0.62, 0.56))
    cast(rust, (lift[0] - 0.1, 3.75, MACHINE_Z[0] + 0.05), (0, 0, -1), [(0.08, 0.0), (0.18, 0.0), (0.18, 0.05)], 12, (0.7, 0.62, 0.56))
    # The strap by which the pipe of the steam hangs from a joist.
    for x in (-16.0, -15.2):
        tube(rust, [(x, 4.95, -80.95), (x, 4.69, -80.95), (x, 4.69, -80.94)], 0.008, 4, (0.7, 0.6, 0.52), False)
    # What the last man has left: a spanner across the bed, a rag, and cobwebs in the wheel.
    beam(iron, f(-0.62, 0.275, 0.62), f(-0.5, 0.275, 1.12), 0.035, 0.014, (0.7, 0.62, 0.56))
    t.web(model.batch.part("Machine_Pump", "paint"), [f(wheel_x - 0.02, axle_y + r * math.cos(a), axle_z + r * math.sin(a)) for r, a in ((0.66, 0.45), (0.3, 0.6), (0.12, 0.95), (0.32, 1.4), (0.66, 1.33))], rng, 5, (0.4, 0.4, 0.38))


def build_ledge(model, rng):
    """A grating on brackets along the wall. From it one reached the valve in the wall behind."""
    rust, iron = model.of("Machine_Ledge")("rust"), model.of("Machine_Ledge")("iron")
    (x0, y0, z0), (x1, y1, z1) = low("Props/MachineLedge"), high("Props/MachineLedge")
    with Rusting(rust, 1.0, 6.0) as here:
        for z in (z0 + 0.03, z1 - 0.03):
            beam(here, (x0, y1 - 0.075, z), (x1, y1 - 0.075, z), 0.05, 0.15, (0.95, 0.88, 0.82))
        for x in (x0 + 0.03, -18.4, -17.2, x1 - 0.03):
            beam(here, (x, y1 - 0.08, z0 + 0.05), (x, y1 - 0.08, z1), 0.05, 0.13, (0.9, 0.84, 0.78))
        for x in steps(x0 + 0.07, x1 - 0.07, 0.098):
            if rng.random() < 0.04:
                continue
            beam(here, (x, y1 - 0.02, z0 + 0.05), (x, y1 - 0.02, z1 - 0.05), 0.014, 0.036, tint(rng, (0.95, 0.88, 0.82), 0.1), ends=False)
        for z in (z0 + 0.42, z0 + 0.82):
            beam(here, (x0 + 0.04, y1 - 0.03, z), (x1 - 0.04, y1 - 0.03, z), 0.012, 0.012, (0.85, 0.78, 0.72), ends=False)
        for x in (-19.3, -18.4, -17.2, -16.2):
            beam(here, (x, y0 - 0.26, z1 + 0.01), (x, y0 + 0.02, z1 - 0.3), 0.04, 0.05, (0.85, 0.78, 0.72))
        # The post: two angles back to back, on a plate.
        (px0, py0, pz0), (px1, py1, pz1) = low("Props/MachineLedgePost"), high("Props/MachineLedgePost")
        middle = Frame(((px0 + px1) / 2, 0, (pz0 + pz1) / 2))
        box(here, middle, (0, (py0 + py1) / 2, 0), (0.11, py1 - py0, 0.02), (0.92, 0.86, 0.8))
        box(here, middle, (0, (py0 + py1) / 2, 0), (0.02, py1 - py0, 0.11), (0.86, 0.8, 0.74))
        box(here, middle, (0, py0 + 0.015, 0), (0.22, 0.03, 0.2), (0.86, 0.8, 0.74), 0.006)
        for y in steps(py0 + 0.2, py1 - 0.15, 0.4):
            t.rivet(here, middle(0.03, y, -0.011), (0, 0, -1), 0.014)
    # The boards that carry the rungs, held together by two irons.
    (bx0, by0, bz0), (bx1, by1, bz1) = low("Props/MachineLedgeBoards"), high("Props/MachineLedgeBoards")
    face = Wall("x", bz0, -1)
    wide = (bx1 - bx0) / 3
    for k in range(3):
        long = by1 - by0 - rng.uniform(0.0, 0.05)
        box(model.of("Machine_Ledge")("wood_dark"), Frame((bx0 + wide * (k + 0.5), by0 + long / 2, (bz0 + bz1) / 2)), (0, 0, 0), (wide - 0.012, long, bz1 - bz0 - 0.01),
            tint(rng, (0.7, 0.62, 0.53), 0.15), 0.006)
    for y in (0.75, 2.35):
        stone(rust, face, (bx0 + 0.01, bx1 - 0.01), (y - 0.03, y + 0.03), (-0.01, 0.012), (0.8, 0.68, 0.6), 0.003)


def build_machine_walls(model, rng):
    part = model.of("Machine")
    rust, iron, wood, white = part("rust"), part("iron"), part("wood"), part("paint")
    near, west, east, far = Wall("x", MACHINE_Z[1], -1), Wall("z", MACHINE_X[0], 1), Wall("z", MACHINE_X[1], -1), Wall("x", MACHINE_Z[0], 1)
    # A board for the tools beside the way in. The outlines are painted, most of the tools are gone.
    a0, a1 = -15.95, -14.78
    for k in range(3):
        b = 1.24 + 0.26 * k
        stone(wood, near, (a0 + rng.uniform(0, 0.02), a1 - rng.uniform(0, 0.02)), (b, b + 0.25), (-0.01, 0.022), tint(rng, (0.72, 0.66, 0.58), 0.12), 0.003)
    pale = (0.72, 0.7, 0.62)
    for a, b, long in ((-15.0, 1.92, 0.5), (-15.22, 1.92, 0.42), (-15.44, 1.92, 0.34)):
        outline = [(a - 0.02, b - long + 0.07), (a - 0.02, b - 0.08), (a - 0.055, b - 0.04), (a - 0.045, b), (a - 0.015, b - 0.035), (a + 0.015, b - 0.035), (a + 0.045, b), (a + 0.055, b - 0.04),
                   (a + 0.02, b - 0.08), (a + 0.02, b - long + 0.07), (a, b - long + 0.05), (a - 0.02, b - long + 0.07)]
        t.stroke(white, near, outline, 0.009, pale, rng, 0.0255, 0.2)
        t.rivet(rust, near(a, b + 0.03, 0.022), (0, 0, -1), 0.01)
    # One spanner still hangs, and a hoop of wire.
    with Rusting(iron, 1.0, 3.0) as here:
        beam(here, near(-15.22, 1.9, 0.034), near(-15.22, 1.55, 0.034), 0.036, 0.012, (0.95, 0.9, 0.85), up=(0, 0, 1))
        for side in (-1, 1):
            beam(here, near(-15.22 + side * 0.012, 1.88, 0.034), near(-15.22 + side * 0.04, 1.94, 0.034), 0.026, 0.013, (0.95, 0.9, 0.85), up=(0, 0, 1))
    for k in range(4):
        r = 0.13 + 0.008 * k
        tube(rust, [near(-15.72 + r * math.sin(a), 1.76 + r * math.cos(a) * 1.08, 0.03 + 0.006 * (k % 3)) for a in steps(0, math.tau, math.tau / 14)], 0.0045, 3, tint(rng, (0.8, 0.66, 0.55), 0.2), False)
    # Two gauges on the west wall. Their hands stand at nothing.
    stone(wood, west, (-83.05, -82.05), (1.55, 2.05), (-0.01, 0.02), (0.6, 0.55, 0.48), 0.006)
    for a in (-82.8, -82.3):
        centre = west(a, 1.82, 0.02)
        cast(iron, centre, X, [(0.15, 0.0), (0.15, 0.03), (0.125, 0.036), (0.125, 0.026), (0.0, 0.026)], 14, (0.6, 0.5, 0.42))
        cast(white, west(a, 1.82, 0.0465), X, [(0.123, 0.0), (0.0, 0.001)], 14, (0.5, 0.45, 0.36))
        for k in range(9):
            at = math.radians(-130 + 260 * k / 8)
            t.stroke(part("darkness"), west, [(a - r * math.sin(at), 1.82 + r * math.cos(at)) for r in (0.082, 0.112)], 0.012, (0, 0, 0), rng, 0.049, 0.2, 0.0)
        at = math.radians(-128)
        t.stroke(part("darkness"), west, [(a + 0.02 * math.sin(at), 1.82 - 0.02 * math.cos(at)), (a - 0.095 * math.sin(at), 1.82 + 0.095 * math.cos(at))], 0.013, (0, 0, 0), rng, 0.05, 0.2, 0.0)
        tube(rust, [west(a, 1.67, 0.03), west(a, 1.2, 0.028), west(-83.3, 1.12, 0.028), west(-83.52, 1.12, 0.028)], 0.011, 5, (0.8, 0.66, 0.56), False)
    # An arch on the east wall, closed long ago.
    middle, half, spring = -80.4, 0.95, 1.65
    curve = segment(half, 0.6, 8)
    radius = (half ** 2 + 0.36) / 1.2
    for k in range(19):
        reach = math.asin(half / radius) if spring + 0.6 - radius <= spring else math.pi - math.asin(half / radius)
        a0_, a1_ = -reach + 2 * reach * k / 19, -reach + 2 * reach * (k + 1) / 19
        stone(part("brick_wall"), lambda s, r, c: east(middle + r * math.sin(s), spring + 0.6 - radius + r * math.cos(s), c), (a0_ + 0.004, a1_ - 0.004), (radius, radius + 0.24),
              (-0.04, 0.028 + rng.uniform(-0.006, 0.006)), mottled(rng, 0.8, 0.2), 0.006)
    for side in (-1, 1):
        for b in steps(FLOOR, spring, 0.27)[:-1]:
            stone(part("brick_wall"), east, tuple(sorted((middle + side * half, middle + side * (half + (0.24 if int(b * 4) % 2 else 0.14))))), (b, b + 0.262), (-0.04, 0.026), mottled(rng, 0.8, 0.2), 0.006)
    # Mud, bricks and boards that the surges have carried in.
    silt = part("silt")
    silt_along(silt, (MACHINE_X[0], -16.4), MACHINE_Z[0], 1, rng, wide=0.5)
    silt_along(silt, (MACHINE_X[0], -14.9), MACHINE_Z[1], -1, rng, wide=0.45)
    silt_along(silt, (-83.6, -81.0), MACHINE_X[0], 1, rng, axis="z", wide=0.4)
    silt_along(silt, (-83.5, -78.6), MACHINE_X[1], -1, rng, axis="z", wide=0.4)
    for x, z, r in ((-18.9, -82.9, 0.5), (-14.95, -83.2, 0.4), (-18.7, -78.6, 0.55), (-15.0, -79.4, 0.35)):
        t.heap(silt, x, z, FLOOR, r, 0.05, rng, inside=lambda a, b: (min(MACHINE_X[1], max(MACHINE_X[0], a)), min(MACHINE_Z[1], max(MACHINE_Z[0], b))))
    for _ in range(14):
        x, z = rng.choice(((-19.3, -83.2), (-14.9, -79.3), (-19.2, -78.0), (-14.95, -83.0)))
        rubble(part("brick_wall"), x + rng.gauss(0, 0.16), FLOOR, z + rng.gauss(0, 0.2), rng, 0.8)
    for a, b in (((-19.3, FLOOR + 0.02, -81.6), (-18.6, FLOOR + 0.02, -82.95)), ((-15.1, FLOOR + 0.02, -80.0), (-14.75, FLOOR + 0.02, -81.7)), ((-19.0, FLOOR + 0.05, -81.9), (-18.75, FLOOR + 0.03, -83.4))):
        t.plank(part("wood_dark"), a, b, 0.17, 0.024, rng)
    t.fringe(part("moss"), west, -83.6, -80.95, 0.75, rng, 0.4)
    t.fringe(part("moss"), far, MACHINE_X[0], -16.3, 0.7, rng, 0.4)
    # A chain with a hook over the pump: with it they lifted the covers.
    chain(part("chain"), (-17.95, 4.95, -79.95), 1.15, rng, hook=rust)


# --- The store ---------------------------------------------------------------------------

def build_store(model, rng):
    part = model.of("Store")
    kit = fu.Kit(model.batch, "Store")
    wood, rust = part("wood"), part("rust")
    (x0, y0, z0), (x1, y1, z1) = low("Props/StoreShelf"), high("Props/StoreShelf")
    # The shelf. One of its boards has come down at one end.
    decks = (0.62, 1.12, 1.6)
    for z in (z0 + 0.03, (z0 + z1) / 2, z1 - 0.03):
        for x in (x0 + 0.04, x1 - 0.035):
            box(wood, Frame((x, (y0 + y1) / 2, z)), (0, 0, 0), (0.06, y1 - y0, 0.055), tint(rng, (0.62, 0.56, 0.5), 0.12), hide=("-y",))
    for k, y in enumerate(decks + (y1 - y0,)):
        for n, (za, zb) in enumerate(((z0, (z0 + z1) / 2), ((z0 + z1) / 2, z1))):
            fall = 0.22 if (k, n) == (2, 1) else 0.0
            for a, b in ((x0 + 0.02, x0 + 0.3), (x0 + 0.31, x1)):
                beam(wood, ((a + b) / 2, y0 + y - 0.015, za), ((a + b) / 2, y0 + y - 0.015 - fall, zb), b - a - 0.01, 0.028, tint(rng, (0.72, 0.65, 0.57), 0.14), up=Y)
    deck = Frame((x0 + 0.3, y0, 0.0))
    for z, k in ((-88.35, 0), (-88.05, 0), (-87.72, 1), (-88.4, 1), (-88.1, 2)):
        t.lantern(kit, Frame((x0 + rng.uniform(0.25, 0.42), y0 + decks[k], z), rng.uniform(0, 6)), rng, rng.random() < 0.6, None, 6, False)
    # Reels with wire, jars, a tin with bolts.
    for z, k, r in ((-86.75, 0, 0.15), (-87.15, 0, 0.13), (-88.1, 1, 0.12)):
        reel(part, (x0 + 0.33, y0 + decks[k] + r, z), r, rng)
    fu.jars(kit, Frame((x0 + 0.24, y0 + decks[1], -86.85), math.pi / 2), rng, 0.6, 4, 0.05)
    t.can(kit, Frame((x0 + 0.32, y0 + decks[2], -88.38), 2.0), rng, 1.0)
    fu.bucket(kit, Frame((x0 + 0.34, y0 + 1.7, -88.2), 0.5), rng, 0.13, 0.22)
    fu.crate(kit, Frame((x0 + 0.31, y0 + 1.7, -87.55), math.pi / 2), rng, 0.6, 0.24, 0.4, lid=False)
    fu.crate(kit, Frame((x0 + 0.31, y0, -86.8), math.pi / 2), rng, 0.62, 0.4, 0.42)
    t.can(kit, Frame((x0 + 0.3, y0, -87.72), 0.9), rng, 1.7)
    # The crates in the corner.
    (cx0, cy0, cz0), (cx1, cy1, cz1) = low("Props/StoreCrates"), high("Props/StoreCrates")
    fu.crate(kit, Frame((cx0 + 0.27, cy0, cz1 - 0.32), 0.04), rng, 0.5, 0.42, 0.58)
    fu.crate(kit, Frame((cx1 - 0.24, cy0, cz1 - 0.34), -0.05), rng, 0.44, 0.45, 0.62)
    fu.crate(kit, Frame((cx0 + 0.36, cy0, cz0 + 0.27), 0.08), rng, 0.66, 0.5, 0.46)
    fu.crate(kit, Frame((cx1 - 0.3, cy0 + 0.45, cz0 + 0.5), 0.2), rng, 0.5, 0.36, 0.52, lid=False)
    # Rungs hang on two pegs: they are what holds the ways of this place together, and they rust away.
    wall = Wall("z", -14.6, -1)
    stone(wood, wall, (-86.75, -85.5), (1.82, 1.94), (-0.01, 0.022), (0.62, 0.56, 0.5), 0.004)
    for n, (a, b) in enumerate(((-86.42, 1.86), (-86.4, 1.8), (-86.44, 1.73), (-86.41, 1.66), (-85.84, 1.86), (-85.82, 1.79))):
        lean, out = rng.uniform(-0.035, 0.035), 0.034 + 0.006 * (n % 2)
        with Rusting(rust, 1.1, n) as here:
            tube(here, [wall(a - 0.21, b - 0.17 - lean, out), wall(a - 0.205, b - 0.02 - lean, out), wall(a - 0.18, b - lean, out), wall(a + 0.18, b + lean, out),
                        wall(a + 0.205, b - 0.02 + lean, out), wall(a + 0.21, b - 0.17 + lean, out)], 0.0125, 5, (1.0, 0.94, 0.88), True)
    for a in (-86.52, -86.3, -85.94, -85.72):
        t.nail_out(rust, wall, a, 1.88, 0.055)
    # A spare hand wheel, two boards of a sluice and iron bars lean flat on the walls.
    west = Wall("z", -19.6, 1)
    t.handwheel(rust, west(-85.55, 1.62, 0.035), X, 0.42, rng, 6, 0.022, (1.0, 0.94, 0.88), 5, 20)
    t.nail_out(rust, west, -85.55, 2.03, 0.06)
    for k, (a, top) in enumerate(((-84.95, 1.95), (-84.72, 2.1), (-84.5, 1.75))):
        stone(part("wood_dark"), west, (a - 0.108, a + 0.108), (FLOOR, top), (-0.01, 0.028 + 0.004 * k), tint(rng, (0.72, 0.64, 0.55), 0.14), 0.005)
    for b in (0.7, 1.45):
        stone(rust, west, (-85.05, -84.4), (b, b + 0.055), (-0.01, 0.045), (0.85, 0.74, 0.66), 0.004)
    far = Wall("x", -88.6, 1)
    for a, long, r in ((-15.82, 2.1, 0.022), (-15.9, 1.85, 0.018), (-16.02, 1.95, 0.026), (-16.13, 1.4, 0.016)):
        with Rusting(rust, 1.0, a) as here:
            tube(here, [far(a, FLOOR, 0.035), far(a + rng.uniform(-0.09, 0.09), FLOOR + long, 0.034)], r, 7, (0.95, 0.88, 0.8))
    # On the floor: a coil of rope that has gone stiff, and a flat sack.
    for k in range(4):
        r = 0.13 + 0.026 * k
        tube(part("rope"), [(-16.6 + r * math.sin(a), FLOOR + 0.018 + 0.012 * (k % 2), -88.2 + r * math.cos(a)) for a in steps(0, math.tau, math.tau / 12)], 0.013, 3, tint(rng, (0.34, 0.31, 0.26), 0.15), False)
    # A coil of rope on a nail, and a saw.
    for k in range(4):
        w, h = 0.16 + 0.014 * k, 0.24 + 0.016 * k
        tube(part("rope"), [far(-18.35 + w * math.sin(a), 1.7 + h * math.cos(a), 0.022 + 0.006 * (k % 4)) for a in steps(0, math.tau, math.tau / 12)], 0.011, 3, tint(rng, (0.36, 0.32, 0.27), 0.15), False)
    blade = [far(-17.75, 1.92, 0.012), far(-16.6, 1.84, 0.012), far(-16.6, 1.92, 0.012), far(-17.75, 2.06, 0.012)]
    part("iron").add(blade, turned(blade, [(0, 1, 2, 3)], Z), (0.6, 0.5, 0.42))
    for a, b in ((-17.78, 1.99), (-16.56, 1.88)):
        beam(wood, far(a, b - 0.1, 0.022), far(a, b + 0.1, 0.022), 0.03, 0.028, (0.62, 0.52, 0.42))
    # The floor: broken glass of lamps, straw, a trodden box. The middle stays free.
    for _ in range(16):
        x, z = -18.55 + rng.gauss(0, 0.2), -87.0 + rng.gauss(0, 0.4)
        s = rng.uniform(0.015, 0.04)
        a = rng.uniform(0, 6)
        points = [(x + s * math.cos(a + q), FLOOR + 0.006 + rng.uniform(0, 0.006), z + s * math.sin(a + q)) for q in (0, 2.0, 4.1)]
        part("lamp_metal").add(points, turned(points, [(0, 1, 2)], Y), (1.0, 1.0, 1.0))
    silt_along(part("silt"), (-88.6, -84.3), -14.6, -1, rng, axis="z", wide=0.35)
    silt_along(part("silt"), (-19.0, -15.6), -88.6, 1, rng, wide=0.35)
    silt_along(part("silt"), (-19.6, -16.5), -84.2, -1, rng, wide=0.5)
    for a, b in (((-18.9, FLOOR + 0.02, -84.5), (-17.5, FLOOR + 0.02, -84.75)), ((-18.7, FLOOR + 0.045, -84.9), (-17.9, FLOOR + 0.03, -84.4))):
        t.plank(part("wood_dark"), a, b, 0.18, 0.024, rng)
    # Two girders carry hooks, and lamps hang there that nobody has filled again.
    for x, z in ((-18.2, -87.48), (-17.6, -87.48), (-18.7, -86.4)):
        tube(rust, [(x, 2.73, z), (x, 2.685, z), (x + 0.02, 2.67, z)], 0.006, 4, (0.8, 0.66, 0.55), False)


def reel(part, centre, radius, rng):
    """A wooden reel with wire, lying with its axle across the shelf."""
    tone = tint(rng, (0.62, 0.54, 0.46), 0.12)
    for side in (-1, 1):
        cast(part("wood"), add(centre, (side * 0.1 - 0.012, 0, 0)), X, [(0.0, 0.0), (radius, 0.0), (radius, 0.024), (0.0, 0.024)], 12, tone)
    cast(part("rust"), add(centre, (-0.09, 0, 0)), X, [(radius * 0.72, 0.0), (radius * 0.8, 0.05), (radius * 0.7, 0.1), (radius * 0.78, 0.18)], 10, (0.8, 0.66, 0.56))


# --- The drain ---------------------------------------------------------------------------

def build_drain(model, rng):
    part = model.of("Drain")
    x0, x1, z0, z1 = -21.4, -19.6, -80.9, -79.9
    far, near = Wall("x", z0, 1), Wall("x", z1, -1)
    # Mud on its floor, and in it the furrow of whoever crawls here.
    rows, zs = [], steps(z0 - 0.0, z1 + 0.0, 0.1)
    for x in steps(x0 - 0.5, x1 + 0.45, 0.2):
        fade = min(1.0, (x - x0 + 0.5) / 0.4, (x1 + 0.45 - x) / 0.4)
        row = []
        for z in zs:
            off = abs(z - (z0 + z1) / 2 - 0.04 * math.sin(3 * x))
            y = 0.045 * min(1.0, max(0.0, (off - 0.1) / 0.28)) + 0.006 * noise(x, 0, z, 4.0)
            row.append((x, FLOOR - 0.006 + max(0.0, y) * fade, z))
        rows.append(row)
    patch(part("silt"), rows, Y, lambda p: (1.0 + 0.3 * noise(p[0], 0, p[2], 2.0),) * 3)
    for wall in (far, near):
        t.fringe(part("moss"), wall, x0, x1, 0.62, rng, 0.25)
        t.scratches(part("zone_6_slab"), wall, x0 + 0.35, 1.05, rng, 4, 0.3, 0.04)
    for _ in range(8):
        t.thread(part("moss"), (rng.uniform(x0, x1), 1.46, -80.4 + rng.uniform(-0.2, 0.2)), rng.uniform(0.04, 0.1), rng, 0.005, 0.01)


def build(model, rng_of):
    for number, make in enumerate((build_service, build_ceiling, build_pump, build_ledge, build_machine_walls, build_store, build_drain)):
        make(model, rng_of(20 + number))
