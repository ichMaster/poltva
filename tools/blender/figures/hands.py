"""Hands with four fingers and a thumb. At rest they hang beside the body, a little bent, with the
palm to the thigh and the thumb ahead."""

import math

from mathutils import Vector

from figures.body import limb_ring, only
from figures.skeleton import KNUCKLES, WRIST

# For each finger: where it begins beside the middle of the knuckles (ahead and up), the lengths of
# its three bones and its half width.
FINGERS = [((-0.0290, -0.002), (0.040, 0.024, 0.021), 0.0088), ((-0.0098, 0.0015), (0.044, 0.028, 0.022), 0.0092),
           ((0.0095, 0.000), (0.041, 0.026, 0.022), 0.0088), ((0.0275, 0.0055), (0.032, 0.020, 0.019), 0.0076)]
# How much each joint is bent at rest, in degrees.
BENT = (10.0, 20.0, 14.0)
HOLDS = (42.0, 58.0, 44.0)


def add_hand(body, side, *, group, shade=(1.0, 0.93, 0.90), size=1.0, old=0.0, bent=BENT):
    """old: thin fingers with thick joints, to 1. bent: how much each joint is bent when the clips do not
    bend it more, for a hand that always holds something."""
    hand, fingers = only(f"hand_{'r' if side > 0 else 'l'}"), only(f"fingers_{'r' if side > 0 else 'l'}")
    down = (KNUCKLES - WRIST).normalized()
    ahead = (Vector((0, 0, -1)) - down * -down.z).normalized()
    # Away from the thigh: the back of the right hand.
    back = Vector((1, 0, 0))
    back = (back - down * back.dot(down) - ahead * back.dot(ahead)).normalized()

    def place(p):
        """Along the hand, ahead and to its back, from the wrist."""
        return WRIST + (down * p[0] + ahead * p[1] + back * p[2]) * size

    def paler(color, share):
        return tuple(c * share for c in color)

    if body.is_far:
        rings = [limb_ring(place((0, 0, 0)), down, 0.032 * size, 0.022 * size),
                 limb_ring(place((0.15, 0, -0.02)), down, 0.022 * size, 0.012 * size)]
        body.loft(rings, 4, "skin", hand, mirror=side, group=group)
        return
    palm = [(-0.030, 0.0, 0.0, 0.0265, 0.0215), (0.000, 0.001, 0.0, 0.0265, 0.0195), (0.022, 0.003, 0.0, 0.0330, 0.0180),
            (0.048, 0.003, 0.0, 0.0400, 0.0165), (0.074, 0.001, 0.0, 0.0405, 0.0145), (0.086, 0.0, 0.0, 0.0390, 0.0118),
            (0.096, 0.0, -0.001, 0.0360, 0.0072)]
    if not body.is_close:
        palm = [palm[0], palm[3], palm[6]]
    around = body.pick(14, 7, 0)
    rings = [limb_ring(place((x, y, z)), down, wide * size, thin * size, up=ahead, power=2.7) for x, y, z, wide, thin in palm]

    def palm_color(p):
        # Knuckles are redder, the inside is lighter.
        along = (p - WRIST).dot(down) / size
        out = (p - WRIST).dot(back)
        knuckle = math.exp(-((along - 0.080) / 0.012) ** 2) * (out > 0.004)
        return tuple(c * (1.0 - amount * knuckle) for c, amount in zip(shade, (0.06, 0.26, 0.28)))

    body.loft(rings, around, "skin", hand, palm_color, mirror=side, group=group, start=False)
    for (across, up), bones, wide in FINGERS if body.is_close else [((0.0, 0.0), (0.041, 0.027, 0.024), 0.0330)]:
        joint = Vector((0.086 - up, across, 0.0))
        angle = 0.0
        centers, axes, widths = [joint - Vector((0.018, 0, 0.001)), joint], [Vector((1, 0, 0))] * 2, [1.10, 1.12 + 0.10 * old]
        for number, (length, bend) in enumerate(zip(bones, bent)):
            angle += math.radians(bend)
            # Bent to the palm, and the fingers come together at their tips.
            way = Vector((math.cos(angle), -across * 1.4, -math.sin(angle)))
            if number > 0:
                # The joints.
                centers.append(joint.copy())
                axes.append(way)
                widths.append(1.04 + 0.12 * old)
            if body.is_close:
                centers.append(joint + way * length * 0.5)
                axes.append(way)
                widths.append(0.93 - 0.10 * old if number < 2 else 0.90)
            joint = joint + way * length
        centers.append(joint - way * 0.003)
        axes.append(way)
        widths.append(0.55)
        rings = []
        for center, axis, share in zip(centers, axes, widths):
            along = (down * axis.x + ahead * axis.y + back * axis.z).normalized()
            thin = wide * 0.92 if body.is_close else 0.0105
            rings.append(limb_ring(place(center), along, wide * share * size, thin * share * size, up=ahead,
                                   power=2.2 if body.is_close else 3.0))
        reddish = lambda p: paler((shade[0], shade[1] * 0.96, shade[2] * 0.95), 1.0)
        body.loft(rings, body.pick(6, 6, 0), "skin", fingers, reddish, mirror=side, group=group, start=False)
        if body.is_close:
            _add_nail(body, side, centers[-1], axes[-1], wide, place, fingers, group, shade)
    thumb = [((0.010, 0.022, -0.004), (0.5, 0.8, -0.1), 0.0135), ((0.030, 0.042, -0.009), (0.75, 0.65, -0.1), 0.0135),
             ((0.054, 0.057, -0.013), (0.9, 0.35, -0.1), 0.0112), ((0.074, 0.063, -0.016), (1, 0.15, -0.1), 0.0108),
             ((0.089, 0.065, -0.018), (1, 0.05, -0.1), 0.0062)]
    if not body.is_close:
        thumb = [thumb[0], thumb[2], thumb[4]]
    rings = [limb_ring(place(c), down * a[0] + ahead * a[1] + back * a[2], w * size, w * 0.9 * size, up=back) for c, a, w in thumb]
    body.loft(rings, body.pick(8, 5, 0), "skin", hand, shade, mirror=side, group=group, start=False)


def _add_nail(body, side, tip, axis, wide, place, weight, group, shade):
    up = Vector((0, 0, 1)) - axis * axis.z
    up.normalize()
    points = []
    for along in (-0.010, 0.003):
        for across in (-0.62, 0.62):
            sidewards = Vector((0, across * wide * (0.9 if along < 0 else 0.62), 0))
            points.append(place(tip + axis * along + sidewards + up * (wide * 0.92 if along < 0 else wide * 0.62)))
    body.add(points, [(0, 2, 3, 1)], "skin", weight, (min(shade[0], 1.0), shade[1] * 0.90, shade[2] * 0.84), mirror=side,
             group=group)
