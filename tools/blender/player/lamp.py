"""The lamp with a dynamo: a tin body with a chimney, a brass rim around a thick glass, wheels in a brass
case on the right side with the crank, and a handle below. The light goes to -Z; the origin is
the middle of the body."""

import math

from mathutils import Matrix, Vector

from player.kit import BRASS, GLASS, LEATHER, STEEL, WOOD, Thing, place

BODY_R = 0.0365
HANDLE_TOP, HANDLE_FOOT = Vector((0.0, -0.040, 0.004)), Vector((0.0, -0.142, 0.020))
HANDLE_R, HANDLE_OVAL = 0.0138, 1.22
AXLE = Vector((0.0560, -0.004, 0.002))
ARM_M, KNOB_M = 0.046, 0.030
TIN = (0.255, 0.250, 0.230)


def build_lamp():
    lamp = Thing("Lamp")
    shell = [(0.0350, -0.046), (BODY_R, -0.045)] + [(BODY_R, -0.036 + 0.066 * k / 4) for k in range(5)] + [(BODY_R, 0.036), (0.0350, 0.0385), (0.0330, 0.0385), (0.0325, 0.0400), (0.0230, 0.0440), (0.0110, 0.0455), (0.0002, 0.0460)]
    lamp.turned(place(), shell, 24, STEEL, TIN, wear=[0.5, 0.5] + [0.25, 0.15, 0.2, 0.15, 0.25] + [0.5, 0.7, 0.5, 0.5, 0.4, 0.4, 0.4])
    for z in (-0.036, 0.029):
        lamp.turned(place((0, 0, z)), [(BODY_R, -0.0022), (BODY_R + 0.0015, -0.001), (BODY_R + 0.0015, 0.001), (BODY_R, 0.0022)], 24, STEEL, TIN, wear=[0.8] * 4)
    # The seam where the tin was soldered.
    lamp.tube([(-0.0215, 0.0298, z) for z in (-0.033, 0.0, 0.026)], 0.0017, 6, STEEL, (0.33, 0.33, 0.32), oval=0.6)
    # The rim, the glass that bulges out of it, and the wires before it.
    rim = [(0.0345, 0.012), (0.0400, 0.010), (0.0430, 0.004), (0.0430, -0.008), (0.0410, -0.0115), (0.0385, -0.0120), (0.0372, -0.0100), (0.0372, -0.0020)][::-1]
    lamp.turned(place((0, 0, -0.050)), rim, 28, BRASS)
    glass = [(0.0002, -0.0280), (0.0110, -0.0268), (0.0210, -0.0232), (0.0300, -0.0170), (0.0372, -0.0070)]
    lamp.turned(place((0, 0, -0.050)), glass, 22, GLASS)
    for turn in (0.0, math.pi / 2):
        wire = [Matrix.Rotation(turn, 4, "Z") @ Vector((0.0420 * math.cos(a), 0, -0.056 - 0.0300 * math.sin(a))) for a in (math.pi * k / 10 for k in range(11))]
        lamp.tube(wire, 0.0014, 5, BRASS, wear=0.6)
    for k in range(6):
        a = math.pi * (k + 0.5) / 3
        lamp.screw(Vector((0.0398 * math.cos(a), 0.0398 * math.sin(a), -0.0392)), (0, 0, 1), 0.0019, None, BRASS)
    # The chimney lets the warm air out, and some light: slots with the glow behind them.
    top = place((0, BODY_R - 0.003, -0.012), (0, 1, 0))
    lamp.turned(top, [(0.0150, 0.0), (0.0150, 0.0060), (0.0135, 0.0065), (0.0135, 0.0150)], 16, GLASS, (0.85, 0.50, 0.20))
    for k in range(8):
        lamp.block(top @ Matrix.Rotation(math.pi * k / 4, 4, "Z") @ Matrix.Translation((0.0142, 0, 0.0100)), (0.0018, 0.0068, 0.0100), STEEL, TIN, 0.0004, 0.5)
    lamp.turned(top, [(0.0140, 0.0148), (0.0205, 0.0140), (0.0208, 0.0152), (0.0150, 0.0205), (0.0060, 0.0235), (0.0002, 0.0240)], 18, BRASS)
    lamp.turned(top, [(0.0195, 0.0002), (0.0195, 0.0022), (0.0150, 0.0040)], 18, STEEL, TIN, wear=[0.7] * 3)
    # A ruby glass at the back: whoever walks behind her sees her by it, and she sees how strongly it burns.
    out = Vector((0.25, 0.55, 0.80)).normalized()
    seat = place(Vector((0.0085, 0.0175, 0.0405)), out)
    lamp.turned(seat, [(0.0100, -0.004), (0.0100, 0.0022), (0.0088, 0.0036), (0.0074, 0.0030)], 16, BRASS)
    lamp.turned(seat, [(0.0076, 0.0026), (0.0060, 0.0056), (0.0034, 0.0074), (0.0002, 0.0080)], 14, GLASS, (0.85, 0.30, 0.08))
    # The switch beside it.
    lamp.turned(place((-0.0130, 0.0060, 0.0440)), [(0.0062, 0.0), (0.0062, 0.0022), (0.0040, 0.0030), (0.0002, 0.0030)], 12, BRASS)
    lamp.tube([(-0.0130, 0.0060, 0.0455), (-0.0140, 0.0105, 0.0520)], [0.0020, 0.0028], 7, BRASS)
    # The case of the wheels, and the bearing of the crank.
    side = place((0.0, AXLE.y, AXLE.z), (1, 0, 0))
    case = [(0.0275, 0.0200), (0.0275, 0.0385), (0.0262, 0.0405), (0.0190, 0.0420), (0.0180, 0.0440), (0.0100, 0.0450), (0.0092, 0.0462), (0.0092, 0.0520), (0.0070, 0.0532), (0.0002, 0.0532)]
    lamp.turned(side, case, 24, BRASS, (0.40, 0.25, 0.09))
    for k in range(5):
        a = 2 * math.pi * k / 5 + 0.4
        lamp.screw(Vector((0.0402, AXLE.y + 0.0232 * math.sin(a), AXLE.z + 0.0232 * math.cos(a))), (1, 0, 0), 0.0022)
    # The wire by which it hangs on her belt while she needs both hands.
    for x in (-1, 1):
        lamp.turned(place((x * 0.0345, 0.012, -0.012), (x, 0, 0)), [(0.0050, 0.0), (0.0050, 0.0042), (0.0036, 0.0054), (0.0002, 0.0054)], 10, BRASS)
    bail = [Vector((0.0405 * math.cos(a), 0.0120 + 0.0475 * math.sin(a), -0.012 - 0.030 * math.sin(a))) for a in (math.pi * k / 14 for k in range(15))]
    lamp.tube(bail, 0.0017, 6, STEEL, wear=0.7)
    # The handle, bound with a strip of leather.
    down = (HANDLE_FOOT - HANDLE_TOP).normalized()
    length = (HANDLE_FOOT - HANDLE_TOP).length
    frame = place(HANDLE_TOP, down, (1, 0, 0))
    lamp.turned(frame, [(0.0175, -0.006), (0.0185, 0.0), (0.0175, 0.006), (0.0145, 0.009)], 16, BRASS, None, HANDLE_OVAL)
    grip, turns = [], 9
    for k in range(turns):
        z = 0.008 + (length - 0.016) * k / turns
        pitch = (length - 0.016) / turns
        grip += [(HANDLE_R - 0.0010, z), (HANDLE_R, z + pitch * 0.18), (HANDLE_R + 0.0003, z + pitch * 0.85)]
    lamp.turned(frame, grip, 16, LEATHER, None, HANDLE_OVAL)
    lamp.turned(frame, [(0.0136, length - 0.009), (0.0158, length - 0.008), (0.0162, length - 0.002), (0.0140, length + 0.001), (0.0002, length + 0.0014)], 16, BRASS, None, HANDLE_OVAL)
    return lamp


def build_crank():
    """Around its axle at the origin, which goes along X. The arm points up."""
    crank = Thing("Crank")
    crank.turned(place((-0.0020, 0, 0), (1, 0, 0)), [(0.0002, 0.0), (0.0080, 0.0), (0.0086, 0.001), (0.0086, 0.0070), (0.0070, 0.0082), (0.0002, 0.0084)], 14, STEEL, None, wear=[0.6] * 6)
    outline = [(-0.0060, -0.004), (0.0, -0.0075), (0.0060, -0.004), (0.0052, ARM_M - 0.004), (0.0040, ARM_M + 0.0035), (0.0, ARM_M + 0.0056), (-0.0040, ARM_M + 0.0035), (-0.0052, ARM_M - 0.004)]
    crank.cut(Matrix(((0, 0, 1, 0.0028), (0, 1, 0, 0), (-1, 0, 0, 0), (0, 0, 0, 1))), outline, 0.0036, STEEL, None, 0.0010, 0.75)
    crank.nut(place((0.0046, 0, 0), (1, 0, 0)), 0.0095, 0.0042, BRASS)
    knob = place((0.0046, ARM_M, 0), (1, 0, 0))
    crank.turned(knob, [(0.0032, 0.0), (0.0032, 0.004), (0.0058, 0.005), (0.0078, 0.010), (0.0086, 0.017), (0.0082, 0.024), (0.0062, 0.0290), (0.0030, KNOB_M), (0.0002, KNOB_M + 0.0004)], 14, WOOD, (0.24, 0.125, 0.055), wear=[0.3] * 9)
    return crank
