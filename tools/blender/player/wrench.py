"""The adjustable wrench: a heavy pipe wrench with a hooked jaw that a knurled nut moves. The handle
goes up from the origin along +Y, and the mouth opens to -X."""

import math

from mathutils import Matrix, Vector

from player.kit import BRASS, LEATHER, PAINT, STEEL, Thing, place

HANDLE_R, HANDLE_OVAL, HANDLE_Y = 0.0145, 0.72, 0.075
FORGED = (0.105, 0.100, 0.094)
GREEN = (0.045, 0.085, 0.060)


def build_wrench():
    wrench = Thing("Wrench")
    flat = Matrix.Identity(4)
    left = [(-0.0135, 0.010), (-0.0140, 0.10), (-0.0155, 0.19), (-0.0190, 0.232), (-0.0225, 0.262)]
    right = [(0.0135, 0.010), (0.0140, 0.10), (0.0150, 0.19), (0.0120, 0.232), (0.0060, 0.262)]
    # A web between two ribs, as such handles are forged. What is left of the paint lies between them.
    wrench.cut(flat, left + right[::-1], 0.0085, PAINT, GREEN, 0.0, 0.45)
    for side, inward in ((left, 1), (right, -1)):
        rib = [Vector(p) for p in side] + [Vector(p) + Vector((inward * 0.0062, 0)) for p in reversed(side)]
        wrench.cut(flat, rib, 0.0185, STEEL, FORGED, 0.0022, 0.45)
    foot = [(0.0135 * math.cos(a), 0.012 + 0.0135 * math.sin(a)) for a in (math.radians(180 + 20 * k) for k in range(10))]
    wrench.cut(flat, foot + [(0.0135, 0.020), (-0.0135, 0.020)], 0.0170, STEEL, FORGED, 0.0022, 0.6)
    wrench.turned(place((0, 0.0105, -0.0089)), [(0.0062, 0.0), (0.0072, -0.0004), (0.0072, 0.0182), (0.0062, 0.0178)], 14, STEEL, (0.012, 0.011, 0.010))
    # The heel with its teeth, which look up.
    teeth, low, high = [], 0.2790, 0.2835
    for k in range(9):
        x = 0.006 - 0.0036 * k
        teeth += [(x, low), (x - 0.0009, high)]
    heel = [(0.0065, 0.250), (0.0075, low)] + teeth[1:] + [(-0.0270, low - 0.002), (-0.0260, 0.262), (-0.0180, 0.246)]
    wrench.cut(flat, heel, 0.0200, STEEL, (0.25, 0.245, 0.235), 0.0009, 0.8)
    # The hook: a threaded shank through the frame, and the upper jaw over the heel.
    wrench.turned(place((0.0155, 0.186, 0), (0, 1, 0)), [(0.0002, 0.0), (0.0062, 0.0)] + [(0.0074 if k % 2 else 0.0064, 0.003 + 0.0026 * k) for k in range(24)] + [(0.0066, 0.068)], 10, STEEL, FORGED)
    teeth = []
    for k in range(9):
        x = -0.0265 + 0.0036 * k
        teeth += [(x, 0.3040), (x + 0.0009, 0.2995)]
    hook = [(-0.0300, 0.3060), (-0.0285, 0.3035)] + teeth + [(0.0075, 0.3035), (0.0085, 0.2500), (0.0225, 0.2500), (0.0235, 0.3100), (0.0205, 0.3270), (0.0120, 0.3370),
            (-0.0010, 0.3400), (-0.0160, 0.3350), (-0.0270, 0.3220)]
    wrench.cut(flat, hook, 0.0195, STEEL, FORGED, 0.0022, 0.7)
    # The frame that holds the shank, the nut and the spring behind it.
    wrench.block(place((0.0135, 0.2570, 0)), (0.0290, 0.0130, 0.0260), STEEL, FORGED, 0.0026, 0.55)
    wrench.block(place((0.0110, 0.2050, 0)), (0.0230, 0.0080, 0.0220), STEEL, FORGED, 0.0020, 0.55)
    nut = [(0.0070, 0.0), (0.0140, 0.0), (0.0156, 0.0016), (0.0156, 0.0174), (0.0140, 0.0190), (0.0070, 0.0190)]
    wrench.turned(place((0.0155, 0.2200, 0), (0, 1, 0)), nut, 22, BRASS, None, flat=True)
    coil = [Vector((0.0155 + 0.0094 * math.cos(a), 0.2400 + 0.0105 * a / 18.9, 0.0094 * math.sin(a))) for a in (0.63 * k for k in range(31))]
    wrench.tube(coil, 0.0011, 5, STEEL, wear=0.6)
    wrench.screw(Vector((0.002, 0.2570, 0.0128)), (0, 0, 1), 0.0040)
    # A strap for the wrist.
    strap = [(0.0, 0.0105, 0.012), (0.004, 0.000, 0.012), (0.010, -0.022, 0.006), (0.004, -0.046, 0.0), (-0.006, -0.040, -0.004), (-0.006, -0.018, -0.008), (0.0, 0.0105, -0.012)]
    wrench.tube(strap, 0.0021, 6, LEATHER, oval=1.8)
    return wrench
