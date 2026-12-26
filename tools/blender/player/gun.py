"""The harpoon gun, put together in a workshop under the ground: the red bottle of an old fire
extinguisher under a piece of gas pipe, a cast brass body, a manometer from a boiler, wood and
cord. The barrel points to -Z; the origin is between the trigger and the grip."""

import math

from mathutils import Matrix, Vector

from player.kit import BRASS, CORD, DIAL, GLASS, LEATHER, PAINT, STEEL, WOOD, Thing, place

BARREL_Y, BARREL_R, MUZZLE_Z = 0.050, 0.0150, -0.585
BOTTLE_Y, BOTTLE_R = -0.0065, 0.0325
PUMP_Y, PUMP_R, PUMP_Z, PUMP_HALF = -0.0585, 0.0175, -0.335, 0.055
GRIP_TOP, GRIP_FOOT, GRIP_R, GRIP_OVAL = Vector((0.0, 0.006, 0.020)), Vector((0.0, -0.108, 0.060)), 0.0145, 1.30
TRIGGER = Vector((0.0, -0.004, -0.018))
VALVE = Vector((-0.0215, 0.052, -0.052))
GAUGE, GAUGE_FACE = Vector((-0.030, 0.103, 0.000)), Vector((-0.30, 0.42, 0.86))
COPPER = (0.42, 0.17, 0.075)
DARK = (0.010, 0.009, 0.008)
BLACKED = (0.075, 0.072, 0.070)


def _clamp(thing, z):
    """A steel band around the barrel and the bottle, drawn tight with a screw."""
    points, r0, r1 = [], BARREL_R + 0.0014, BOTTLE_R + 0.0014
    lean = math.asin((r1 - r0) / (BARREL_Y - BOTTLE_Y))
    for k in range(9):
        a = -lean + (math.pi + 2 * lean) * k / 8
        points.append((r0 * math.cos(a), BARREL_Y + r0 * math.sin(a)))
    for k in range(13):
        a = math.pi + lean + (math.pi - 2 * lean) * k / 12
        points.append((r1 * math.cos(a), BOTTLE_Y + r1 * math.sin(a)))
    thing.cut(place((0, 0, z)), points, 0.0125, STEEL, (0.23, 0.22, 0.20), 0.0010, 0.5)
    side = Vector((-r0 - 0.004, BARREL_Y - 0.022, z))
    thing.block(place(side, (0, 0, 1)), (0.010, 0.013, 0.015), STEEL, None, 0.0012)
    thing.tube([side + Vector((-0.001, -0.013, 0)), side + Vector((-0.001, 0.014, 0))], 0.0026, 7, STEEL, BLACKED)
    thing.nut(place(side + Vector((-0.001, 0.0065, 0)), (0, 1, 0)), 0.0085, 0.0045, BRASS)


def build_gun():
    gun = Thing("Gun")
    # The barrel, blacked over a fire, with a brass ring at its mouth.
    steps = [MUZZLE_Z + 0.02 + (0.50 * k / 9) for k in range(10)]
    gun.turned(place((0, BARREL_Y, 0)), [(BARREL_R, z) for z in steps], 16, STEEL, (0.125, 0.12, 0.115), wear=[0.35] * 10)
    mouth = [(0.0088, 0.045), (0.0088, 0.001), (0.0105, -0.0010), (0.0165, -0.0010), (0.0188, 0.0016), (0.0188, 0.0090), (0.0172, 0.0105),
             (0.0172, 0.0150), (0.0188, 0.0165), (0.0188, 0.0330), (0.0172, 0.0350), (BARREL_R, 0.0352)]
    gun.turned(place((0, BARREL_Y, MUZZLE_Z)), mouth, 18, BRASS, [DARK if k == 0 else (0.52, 0.33, 0.12) for k in range(len(mouth)) for _ in range(18)])
    gun.block(place((0, BARREL_Y + 0.0225, MUZZLE_Z + 0.024)), (0.0028, 0.011, 0.012), BRASS, None, 0.0007)
    # The bottle.
    front, back = -0.445, -0.150
    bottle = [(0.0002, front - 0.0060), (0.014, front - 0.0045), (0.0245, front + 0.002), (0.0300, front + 0.009), (BOTTLE_R, front + 0.020)]
    # A cream band with sharp edges, so its ends are there twice.
    bottle += [(BOTTLE_R, front + z) for z in (0.0560, 0.0562, 0.0920, 0.0922, 0.155, 0.225, 0.265)]
    bottle += [(0.0305, back - 0.020), (0.0255, back - 0.010), (0.0180, back - 0.003), (0.0125, back + 0.001), (0.0125, back + 0.010)]
    worn = [0.6, 0.6, 0.8, 0.8, 0.55] + [0.25, 0.35, 0.30, 0.2, 0.3, 0.35, 0.5] + [0.75, 0.6, 0.5, 0.4, 0.4]
    red, cream = (0.30, 0.045, 0.028), (0.40, 0.33, 0.21)
    tones = [cream if k in (6, 7) else red for k in range(len(bottle)) for _ in range(20)]
    gun.turned(place((0, BOTTLE_Y, 0)), bottle, 20, PAINT, tones, wear=worn)
    gun.turned(place((0, BOTTLE_Y, front + 0.004)), [(0.0270, 0.0), (0.0295, 0.0), (0.0295, -0.013), (0.0270, -0.013), (0.0270, 0.0)][::-1], 20, PAINT, red, wear=[0.9] * 5)
    gun.turned(place((0, BOTTLE_Y, -0.2675)), [(BOTTLE_R, -0.0035), (BOTTLE_R + 0.0012, -0.002), (BOTTLE_R + 0.0012, 0.002), (BOTTLE_R, 0.0035)], 20, PAINT, red, wear=[0.8] * 4)
    for z in (-0.185, -0.412):
        _clamp(gun, z)
    # The neck of the bottle goes into the body.
    gun.nut(place((0, BOTTLE_Y, back + 0.006), (0, 0, 1)), 0.030, 0.013, BRASS)
    gun.turned(place((0, BOTTLE_Y, back + 0.018)), [(0.0105, 0.0), (0.0105, 0.022), (0.0135, 0.024), (0.0135, 0.060), (0.011, 0.062)], 14, BRASS)
    gun.tube([(0, BOTTLE_Y, -0.075), (0, 0.004, -0.066), (0, 0.022, -0.062)], 0.0120, 12, BRASS)
    # The body: a casting with the marks of the file, plates and screws.
    side = [(-0.112, 0.030), (-0.106, 0.024), (-0.062, 0.022), (-0.040, 0.012), (0.012, 0.010), (0.030, 0.016), (0.040, 0.026),
            (0.040, 0.066), (0.030, 0.074), (-0.030, 0.077), (-0.052, 0.074), (-0.106, 0.073), (-0.112, 0.068)]
    turned = Matrix(((0, 0, -1, 0), (0, 1, 0, 0), (1, 0, 0, 0), (0, 0, 0, 1)))
    gun.cut(turned, side, 0.033, BRASS, (0.36, 0.225, 0.085), 0.0032, 0.30)
    plate = [(-0.030, 0.019), (0.022, 0.017), (0.034, 0.028), (0.034, 0.062), (0.026, 0.069), (-0.030, 0.071), (-0.036, 0.064), (-0.036, 0.026)]
    for x in (-0.0170, 0.0170):
        gun.cut(Matrix.Translation((x, 0, 0)) @ turned, plate, 0.0030, STEEL, BLACKED, 0.0008, 0.45)
        for z, y in ((-0.029, 0.026), (-0.029, 0.063), (0.026, 0.030), (0.025, 0.061)):
            gun.screw(Vector((x + math.copysign(0.0014, x), y, z)), (math.copysign(1, x), 0, 0), 0.0030)
    gun.turned(place((0, BARREL_Y, -0.124)), [(BARREL_R, 0.0), (0.0195, 0.0), (0.0208, 0.0014), (0.0208, 0.0200), (0.0195, 0.0216), (0.017, 0.0216)], 18, BRASS)
    gun.nut(place((0, BARREL_Y, -0.103), (0, 0, 1)), 0.0375, 0.0075, STEEL, BLACKED)
    gun.nut(place((0, BARREL_Y - 0.004, 0.0385), (0, 0, 1)), 0.024, 0.0095, STEEL)
    # A copper pipe brings the air from the bottle to the valve.
    path = [(-0.0100, BOTTLE_Y + 0.002, -0.118), (-0.0230, BOTTLE_Y + 0.003, -0.117), (-0.0315, 0.004, -0.112), (-0.0335, 0.018, -0.100),
            (-0.0325, 0.034, -0.088), (-0.0270, 0.044, -0.080), (-0.0150, 0.048, -0.078)]
    smooth = []
    for a, b, c in zip(path, path[1:], path[2:]):
        a, b, c = Vector(a), Vector(b), Vector(c)
        smooth += [(a + b) / 2 if not smooth else (a + b) / 2, ((a + b) / 2 + 2 * b + (b + c) / 2) / 4]
    smooth = [Vector(path[0])] + smooth + [Vector(path[-1])]
    gun.tube(smooth, 0.0036, 8, BRASS, COPPER, wear=0.3)
    gun.nut(place((-0.0170, 0.0475, -0.0783), (-1, -0.3, 0)), 0.0105, 0.007, BRASS)
    gun.nut(place((-0.0130, BOTTLE_Y + 0.002, -0.118), (-1, 0, 0)), 0.0105, 0.007, BRASS)
    # The seat of the valve.
    gun.turned(place((-0.016, VALVE.y, VALVE.z), (-1, 0, 0)), [(0.0112, 0.0), (0.0112, 0.003), (0.0095, 0.0045), (0.0072, 0.0050)], 14, BRASS)
    # The manometer on its stem.
    face = GAUGE_FACE.normalized()
    gun.tube([(-0.006, 0.072, 0.004), (-0.012, 0.082, 0.002), GAUGE - face * 0.013 + Vector((0.008, -0.010, 0)), GAUGE - face * 0.012], 0.0048, 8, BRASS)
    gun.nut(place((-0.006, 0.073, 0.004), (-0.3, 1, 0)), 0.014, 0.0065, BRASS)
    dial = place(GAUGE, face)
    case = [(0.0002, -0.0150), (0.0190, -0.0150), (0.0228, -0.0120), (0.0228, 0.0002), (0.0246, 0.0014), (0.0246, 0.0050), (0.0232, 0.0064),
            (0.0212, 0.0060), (0.0205, 0.0010)]
    gun.turned(dial, case, 26, BRASS)
    gun.turned(dial, [(0.0208, 0.0012), (0.0002, 0.0012)], 26, DIAL)
    for k in range(11):
        a = math.radians(220 - 26 * k)
        long = 0.0050 if k % 5 == 0 else 0.0032
        at = Vector((math.cos(a), math.sin(a), 0)) * (0.0188 - long / 2) + Vector((0, 0, 0.0014))
        gun.block(dial @ Matrix.Translation(at) @ Matrix.Rotation(a, 4, "Z"), (long, 0.0011 if k % 5 == 0 else 0.0007, 0.0002), DIAL, (0.025, 0.02, 0.018), 0.0, 0.0)
    ring = [Vector((math.cos(a), math.sin(a), 0)) for a in (math.radians(12 - 7.4 * k) for k in range(8))]
    band = [p * 0.0195 for p in ring] + [p * 0.0176 for p in reversed(ring)]
    gun.cut(dial @ Matrix.Translation((0, 0, 0.0014)), [p.xy for p in reversed(band)], 0.0003, DIAL, (0.42, 0.045, 0.03), 0.0, 0.0)
    # The stock and the grip: walnut from a table leg, wound with cord.
    along = Vector((0.0, -0.10, 1.0)).normalized()
    stock = [(0.0002, -0.004), (0.0150, -0.004), (0.0160, 0.004), (0.0170, 0.030), (0.0190, 0.062), (0.0205, 0.095), (0.0205, 0.112), (0.0185, 0.118), (0.0002, 0.119)]
    gun.turned(place((0, 0.036, 0.046), along), stock, 16, WOOD, None, 1.38, turn=0.2)
    gun.wound(place((0, 0.0355, 0.055), along), 0.042, (0.0168, 0.0186), 1.38, 9, 13, 0.0019)
    down = (GRIP_FOOT - GRIP_TOP).normalized()
    length = (GRIP_FOOT - GRIP_TOP).length
    frame = place(GRIP_TOP, down, (1, 0, 0))
    grip = [(0.0150, -0.008), (0.0150, 0.004), (0.0135, 0.020), (0.0142, 0.055), (0.0148, 0.085), (0.0158, length - 0.004), (0.0162, length), (0.0150, length + 0.004)]
    gun.turned(frame, grip, 16, WOOD, None, GRIP_OVAL, caps=(False, True))
    gun.wound(frame @ Matrix.Translation((0, 0, 0.018)), 0.074, (0.0136, 0.0148), GRIP_OVAL, 16, 13, 0.0017)
    gun.turned(frame @ Matrix.Translation((0, 0, length + 0.002)), [(0.0162, 0.0), (0.0168, 0.0012), (0.0168, 0.0040), (0.0140, 0.0062), (0.0002, 0.0066)], 16, BRASS, None, GRIP_OVAL)
    # The guard of the trigger.
    loop = [(0, 0.012, -0.046), (0, -0.002, -0.050), (0, -0.018, -0.046), (0, -0.027, -0.034), (0, -0.030, -0.016), (0, -0.027, 0.004), (0, -0.022, 0.022)]
    gun.tube(loop, 0.0028, 7, BRASS, oval=1.8)
    # The rod on which the handle of the pump slides.
    gun.turned(place((0, PUMP_Y, 0)), [(0.0002, -0.462), (0.0070, -0.462), (0.0082, -0.460)] + [(0.0082, -0.44 + 0.28 * k / 4) for k in range(5)] + [(0.0082, -0.150), (0.0002, -0.1495)], 12, STEEL, None, wear=[0.8] * 10)
    for z in (-0.452, -0.158):
        gun.block(place((0, (PUMP_Y + BOTTLE_Y - BOTTLE_R) / 2 - 0.002, z)), (0.012, 0.028, 0.009), BRASS, None, 0.0014)
        gun.turned(place((0, PUMP_Y, z - 0.0055)), [(0.0082, 0.0), (0.0118, 0.0), (0.0128, 0.0012), (0.0128, 0.0098), (0.0118, 0.011), (0.0082, 0.011)], 12, BRASS)
    return gun


def build_pump():
    """The handle of the pump at rest. A stroke pulls it along +Z."""
    pump = Thing("Pump")
    h = PUMP_HALF
    profile = [(0.0086, -h), (0.0125, -h), (0.0150, -h + 0.003), (0.0168, -h + 0.012)]
    for k in range(6):
        z = -h + 0.022 + k * 0.0125
        profile += [(PUMP_R, z), (PUMP_R - 0.0016, z + 0.0018), (PUMP_R, z + 0.0036)]
    profile += [(PUMP_R, h - 0.012), (0.0160, h - 0.005), (0.0125, h), (0.0086, h)]
    pump.turned(place((0, PUMP_Y, PUMP_Z)), profile, 16, WOOD, (0.225, 0.115, 0.052))
    for z in (-h - 0.004, h):
        pump.turned(place((0, PUMP_Y, PUMP_Z + z)), [(0.0084, 0.0), (0.0112, 0.0), (0.0118, 0.001), (0.0118, 0.003), (0.0112, 0.004), (0.0084, 0.004)], 14, BRASS)
    return pump


def build_trigger():
    """Around its pin at the origin."""
    trigger = Thing("Trigger")
    bend = [(0.0, 0.006, 0.0), (0.0, -0.004, -0.0015), (0.0, -0.012, -0.0005), (0.0, -0.019, 0.0035)]
    trigger.tube(bend, [0.0030, 0.0030, 0.0028, 0.0022], 7, STEEL, wear=0.9, oval=1.5)
    return trigger


def build_valve():
    """The tap around its spindle at the origin. It is closed while it lies along the barrel."""
    valve = Thing("Valve")
    valve.turned(place((0, 0, 0), (-1, 0, 0)), [(0.0068, -0.002), (0.0068, 0.0060), (0.0056, 0.0074), (0.0002, 0.0078)], 12, BRASS)
    points = [(-0.0045, 0.0, 0.002), (-0.0052, 0.0, 0.016), (-0.0072, 0.0, 0.030), (-0.0078, 0.0, 0.040)]
    valve.tube(points, [0.0040, 0.0036, 0.0040, 0.0052], 8, BRASS, wear=0.7, oval=0.8)
    return valve


def build_needle():
    """In the plane of the dial, around the origin, pointing up."""
    needle = Thing("Needle")
    needle.cut(place((0, 0, 0)), [(-0.0009, -0.0052), (0.0009, -0.0052), (0.0011, 0.0), (0.0003, 0.0165), (-0.0003, 0.0165), (-0.0011, 0.0)], 0.0005, DIAL, (0.02, 0.016, 0.014), 0.0, 0.0)
    needle.turned(place((0, 0, 0)), [(0.0026, 0.0), (0.0022, 0.0016), (0.0002, 0.0019)], 10, BRASS)
    return needle


def build_harpoon():
    """The tip is the origin, and the shaft lies behind it along +Z. As long as the shape of phase 2."""
    harpoon = Thing("Harpoon")
    bright = (0.34, 0.335, 0.32)
    # A forged head with four sides, ground at the edges.
    head = [(0.0002, 0.0), (0.0034, 0.012), (0.0070, 0.032), (0.0096, 0.052), (0.0100, 0.060), (0.0080, 0.072), (0.0074, 0.084)]
    harpoon.turned(place((0, 0, 0)), head, 4, STEEL, bright, 0.72, wear=[1.0, 1.0, 1.0, 0.9, 0.7, 0.4, 0.3], turn=math.pi / 4, flat=True)
    shaft = [(0.0074, 0.080)] + [(0.0074, 0.09 + 0.52 * k / 8) for k in range(9)] + [(0.0074, 0.632)]
    harpoon.turned(place((0, 0, 0)), shaft, 10, STEEL, (0.21, 0.20, 0.19), wear=[0.5] * len(shaft))
    # Two barbs beaten out of the shaft, sharp towards the back.
    for side in (-1, 1):
        root, middle, tip = Vector((side * 0.0060, 0, 0.066)), Vector((side * 0.0155, 0, 0.100)), Vector((side * 0.0285, 0, 0.1300))
        outline = [root, middle + Vector((side * 0.0022, 0, -0.006)), tip, middle + Vector((side * -0.0035, 0, 0.008)), Vector((side * 0.0050, 0, 0.092))]
        flat = [(p.x, p.z) for p in outline]
        if side > 0:
            flat.reverse()
        harpoon.cut(Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1))), flat, 0.0050, STEEL, bright, 0.0012, 0.8)
    # Wire around the neck, a brass collar, and the ring for a line.
    harpoon.wound(place((0, 0, 0.140)), 0.026, (0.0074, 0.0074), 1.0, 7, 10, 0.0012, (0.20, 0.13, 0.06))
    collar = [(0.0074, 0.618), (0.0125, 0.619), (0.0138, 0.621), (0.0138, 0.634), (0.0120, 0.636), (0.0120, 0.645), (0.0138, 0.647), (0.0134, 0.651)]
    harpoon.turned(place((0, 0, 0)), collar, 12, BRASS)
    # The air pushes against a washer of greased leather. It is dark, so her lamp does not blaze in it.
    washer = [(0.0134, 0.651), (0.0142, 0.653), (0.0142, 0.657), (0.0126, 0.660), (0.0050, 0.6585), (0.0002, 0.6585)]
    harpoon.turned(place((0, 0, 0)), washer, 12, LEATHER)
    return harpoon


def build_spare():
    """A harpoon that she carries on the side of the gun, with few faces: it is thin, half of it lies
    behind the bottle, and there are up to three."""
    spare = Thing("SpareHarpoon")
    bright = (0.34, 0.335, 0.32)
    head = [(0.0002, 0.0), (0.0070, 0.032), (0.0100, 0.060), (0.0074, 0.084)]
    spare.turned(place((0, 0, 0)), head, 4, STEEL, bright, 0.72, wear=[1.0, 1.0, 0.7, 0.3], turn=math.pi / 4, flat=True)
    spare.turned(place((0, 0, 0)), [(0.0074, 0.080), (0.0074, 0.645)], 5, STEEL, (0.21, 0.20, 0.19), wear=[0.5, 0.5])
    for side in (-1, 1):
        flat = [(side * 0.0060, 0.066), (side * 0.0285, 0.1300), (side * 0.0050, 0.092)]
        if side > 0:
            flat.reverse()
        spare.cut(Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1))), flat, 0.0050, STEEL, bright, 0.0, 0.8)
    return spare
