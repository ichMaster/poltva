"""How her hands hold each thing. A grip says where the palm lies on the thing; the fingers are then
closed until their pads touch it. The bodies of the things are simple shapes at the places that
gun.py, wrench.py and lamp.py give.

Every grip is worked out for the right hand. For the left hand the thing is mirrored first, and
the result is mirrored back. The space is that of the thing."""

import math

import numpy as np

from player import gun, lamp, wrench
from player.field import box, cone, oval_cone, unit, vec
from player.hand import CHAINS, FINGERS, GLOVE

MIRROR = np.diag([-1.0, 1.0, 1.0, 1.0])
PALM = 0.0150 + GLOVE
# The middle of the handle in a closed hand lies this far before the wrist.
FIST_Z = -0.066
# The most that each joint turns: to the side or around itself, then the three that bend it, in degrees.
LIMITS = {name: [(-9, 9), (-5, 92), (0, 108), (0, 72)] for name in FINGERS[1:]}
LIMITS["thumb"] = [(-58, 40), (-22, 58), (-30, 62), (-12, 58), (-12, 78)]
USUAL = {name: [0, 34, 42, 26] for name in FINGERS[1:]}
USUAL["thumb"] = [-12, 14, 10, 14, 18]


def about(point, axis, degrees):
    """A turn around an axis through a point."""
    a = math.radians(degrees)
    x, y, z = axis
    k = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    out = np.eye(4)
    out[:3, :3] = np.eye(3) + math.sin(a) * k + (1 - math.cos(a)) * (k @ k)
    out[:3, 3] = point - out[:3, :3] @ point
    return out


def bend(name, angles):
    """The movement of each of the three bones of a finger in the space of the hand."""
    finger = CHAINS[name]
    if name == "thumb":
        aside, flex, twist, second, third = angles
        first = about(finger.joints[0], vec(0.0, 1.0, 0.0), aside) @ about(finger.joints[0], finger.aside[0], flex) \
            @ about(finger.joints[0], finger.ahead[0], twist)
    else:
        aside, flex, second, third = angles
        first = about(finger.joints[0], finger.nail[0], aside) @ about(finger.joints[0], finger.aside[0], flex)
    middle = first @ about(finger.joints[1], finger.aside[1], second)
    return [first, middle, middle @ about(finger.joints[2], finger.aside[2], third)]


_SHARES = (0.2, 0.45, 0.7, 0.95)


def _axis_points(name, moves):
    """Points along the middle of the bones and the thickness of the finger there."""
    finger = CHAINS[name]
    points, radii = [], []
    for i in range(3):
        for share in _SHARES:
            p = finger.joints[i] + finger.ahead[i] * finger.lengths[i] * share
            points.append(moves[i][:3, :3] @ p + moves[i][:3, 3])
            wool = GLOVE if (i == 0 and name != "thumb") or (name == "thumb" and i < 2) else 0.0
            radii.append(finger.radii[i] + (finger.radii[i + 1] - finger.radii[i]) * share + wool)
    return np.array(points), np.array(radii)


def _pads(name, moves):
    finger = CHAINS[name]
    p = finger.joints[2] + finger.ahead[2] * finger.lengths[2] * 0.62 - finger.nail[2] * finger.radii[2] * 0.9
    return moves[2][:3, :3] @ p + moves[2][:3, 3]


def _search(cost, start, limits):
    """Goes along one angle after the other with smaller and smaller steps."""
    best, value = np.array(start, dtype=float), None
    low, high = np.array(limits, dtype=float).T
    best = np.clip(best, low, high)
    value = cost(best)
    step = 16.0
    while step > 0.4:
        better = False
        for i in range(len(best)):
            for way in (step, -step):
                other = best.copy()
                other[i] = np.clip(other[i] + way, low[i], high[i])
                found = cost(other)
                if found < value - 1e-12:
                    best, value, better = other, found, True
        if not better:
            step *= 0.5
    return best, value


class Grip:
    """place is where the hand is, as a matrix. thing gives the distance to what it holds. touch holds
    a point for the pad of a finger, and usual the angles that a finger would like to have. A
    finger in free only keeps out of the thing."""

    def __init__(self, place, thing, elbow, touch=None, usual=None, free=(), pull=1.0):
        self.place, self.thing, self.elbow = place, thing, np.asarray(elbow, dtype=float)
        self.touch, self.usual, self.free, self.pull = touch or {}, usual or {}, free, pull
        self.angles = {}

    def solve(self):
        inverse = np.linalg.inv(self.place)
        others = []
        for name in ("little", "ring", "middle", "index", "thumb"):
            usual = np.array(self.usual.get(name, USUAL[name]), dtype=float)
            target = self.touch.get(name)
            if target is not None:
                target = inverse[:3, :3] @ np.asarray(target) + inverse[:3, 3]

            def cost(angles, name=name, usual=usual, target=target):
                moves = bend(name, angles)
                points, radii = _axis_points(name, moves)
                there = points @ self.place[:3, :3].T + self.place[:3, 3]
                gap = self.thing(there) - radii
                if name == "thumb":
                    for other, thick in others:
                        near = np.linalg.norm(points[:, None] - other[None], axis=2) - thick[None] - radii[:, None]
                        gap = np.minimum(gap, near.min(axis=1) + 0.0010)
                out = 4000.0 * np.square(np.minimum(gap + 0.0012, 0.0) * 100).sum()
                if target is not None:
                    out += 60.0 * np.square((_pads(name, moves) - target) * 100).sum()
                elif name not in self.free:
                    out += self.pull * np.square(np.clip(gap[5:], 0.0, 0.03) * 100).sum()
                natural = 0.0009 * np.square((angles - usual) * (0.6 if name not in self.free else 3.0)).sum()
                natural += 0.0010 * (angles[-1] - 0.62 * angles[-2]) ** 2
                return out + 0.25 * natural

            starts = [usual, usual * 1.7, usual * np.array([1.0] + [0.4] * (len(usual) - 1))]
            found = min((_search(cost, start, LIMITS[name]) for start in starts), key=lambda pair: pair[1])
            self.angles[name] = found[0]
            others.append(_axis_points(name, bend(name, found[0])))
        return self

    def moves(self):
        out = {"hand": self.place}
        for name in FINGERS:
            for i, move in enumerate(bend(name, self.angles[name])):
                out[f"{name}{i + 1}"] = self.place @ move
        # The arm comes from the elbow, as far as the wrist bends.
        inverse = np.linalg.inv(self.place)
        way = unit(inverse[:3, :3] @ self.elbow + inverse[:3, 3])
        back = vec(0.0, 0.0, 1.0)
        axis = np.cross(back, way)
        if np.linalg.norm(axis) > 1e-6:
            angle = min(math.degrees(math.acos(np.clip(way[2], -1.0, 1.0))), 42.0)
            out["forearm"] = self.place @ about(vec(0.0, 0.0, 0.0), unit(axis), angle)
        else:
            out["forearm"] = self.place
        out["elbow"] = out["forearm"]
        return out


def frame(x, y, z, origin):
    out = np.eye(4)
    out[:3, 0], out[:3, 1], out[:3, 2], out[:3, 3] = x, y, z, origin
    return out


def on_handle(center, axis, palm, radius, tilt=0.18, along=FIST_Z, slide=0.0):
    """A closed hand on a handle. axis goes along it to the side of the thumb, palm from the palm to it."""
    axis = unit(np.asarray(axis, dtype=float))
    palm = np.asarray(palm, dtype=float)
    palm = unit(palm - axis * (palm @ axis))
    third = np.cross(axis, palm)
    # The same three directions in the hand.
    a = unit(vec(-1.0, 0.0, -tilt))
    n = vec(0.0, -1.0, 0.0)
    turn = np.stack([axis, palm, third], axis=1) @ np.stack([a, n, np.cross(a, n)], axis=1).T
    held = vec(slide, -(PALM + radius), along)
    return frame(turn[:, 0], turn[:, 1], turn[:, 2], np.asarray(center) - turn @ held)


def with_tips(point, ahead, palm, held):
    """A hand whose fingers point ahead and that has the place "held" of its own space at a point."""
    z = -unit(np.asarray(ahead, dtype=float))
    y = -np.asarray(palm, dtype=float)
    y = unit(y - z * (y @ z))
    x = np.cross(y, z)
    turn = np.stack([x, y, z], axis=1)
    return frame(x, y, z, np.asarray(point) - turn @ np.asarray(held))


# The things


def _v(vector):
    return np.array([vector.x, vector.y, vector.z])


def _gun_body(p):
    top, foot = _v(gun.GRIP_TOP), _v(gun.GRIP_FOOT)
    grip = oval_cone(p, top, foot, vec(1.0, 0.0, 0.0), gun.GRIP_R + 0.0004, gun.GRIP_R + 0.0014, gun.GRIP_OVAL)
    out = np.minimum(grip, box(p, vec(0.0, 0.044, -0.036), np.eye(3), vec(0.0190, 0.034, 0.076), 0.003))
    stock = vec(0.0, 0.036, 0.046)
    out = np.minimum(out, oval_cone(p, stock, stock + vec(0.0, -0.012, 0.118), vec(1.0, 0.0, 0.0), 0.0175, 0.0205, 1.38))
    loop = [vec(0, 0.012, -0.046), vec(0, -0.018, -0.047), vec(0, -0.030, -0.016), vec(0, -0.022, 0.022)]
    for a, b in zip(loop, loop[1:]):
        out = np.minimum(out, cone(p, a, b, 0.0030, 0.0030))
    trigger = _v(gun.TRIGGER)
    return np.minimum(out, cone(p, trigger, trigger + vec(0.0, -0.019, 0.003), 0.0030, 0.0024))


def _fore_end(p):
    pump = cone(p, vec(0, gun.PUMP_Y, gun.PUMP_Z - 0.04), vec(0, gun.PUMP_Y, gun.PUMP_Z + 0.04), gun.PUMP_R, gun.PUMP_R)
    bottle = cone(p, vec(0, gun.BOTTLE_Y, -0.42), vec(0, gun.BOTTLE_Y, -0.18), gun.BOTTLE_R, gun.BOTTLE_R)
    return np.minimum(np.minimum(pump, bottle), cone(p, vec(0, gun.PUMP_Y, -0.46), vec(0, gun.PUMP_Y, -0.15), 0.0084, 0.0084))


def _rod(p):
    return cone(p, vec(0.0, 0.0, 0.0), vec(0.0, 0.0, 0.66), 0.0076, 0.0076)


def _valve(p):
    at = _v(gun.VALVE) * vec(-1.0, 1.0, 1.0)
    lever = cone(p, at + vec(0.0050, 0.0, 0.002), at + vec(0.0078, 0.0, 0.040), 0.0040, 0.0050)
    body = box(p, vec(0.0, 0.047, -0.036), np.eye(3), vec(0.0190, 0.027, 0.076), 0.003)
    bottle = cone(p, vec(0, gun.BOTTLE_Y, -0.42), vec(0, gun.BOTTLE_Y, -0.18), gun.BOTTLE_R, gun.BOTTLE_R)
    return np.minimum(np.minimum(lever, body), bottle)


def _wrench_handle(p):
    return box(p, vec(0.0, 0.125, 0.0), np.eye(3), vec(0.0145, 0.127, 0.0094), 0.004)


def _lamp_body(p):
    top, foot = _v(lamp.HANDLE_TOP), _v(lamp.HANDLE_FOOT)
    handle = oval_cone(p, top, foot, vec(1.0, 0.0, 0.0), lamp.HANDLE_R, lamp.HANDLE_R, lamp.HANDLE_OVAL)
    collar = oval_cone(p, top + vec(0, 0.006, 0), top + vec(0, -0.007, 0.001), vec(1.0, 0.0, 0.0), 0.0185, 0.0170, lamp.HANDLE_OVAL)
    return np.minimum(np.minimum(handle, collar), cone(p, vec(0, 0, -0.036), vec(0, 0, 0.020), lamp.BODY_R, lamp.BODY_R))


def _knob(p):
    knob = cone(p, vec(0.0100, 0.0, 0.0), vec(0.0290, 0.0, 0.0), 0.0074, 0.0076)
    return np.minimum(knob, box(p, vec(0.0028, -lamp.ARM_M / 2, 0.0), np.eye(3), vec(0.0020, lamp.ARM_M / 2 + 0.005, 0.0055)))


def _nothing(p):
    return np.full(len(p), 1.0)


def grips():
    """For each side the grips by name, as the movement of every bone in the space of the thing."""
    down = unit(_v(gun.GRIP_FOOT) - _v(gun.GRIP_TOP))
    held = _v(gun.GRIP_TOP) + down * 0.040
    in_gun = on_handle(held, -down, (-0.80, 0.0, -0.62), 0.0168, 0.16)
    trigger = _v(gun.TRIGGER) + vec(0.0010, -0.0125, -0.0035)
    elbow = (0.09, -0.26, 0.42)
    thumb = [-20, 26, 22, 18, 20]
    right = {
        "gun": Grip(in_gun, _gun_body, elbow, {"index": trigger}, {"index": [4, 22, 48, 26], "thumb": thumb}),
        "gun_pulled": Grip(in_gun, _gun_body, elbow, {"index": trigger + vec(0.0, 0.0008, 0.0072)}, {"index": [4, 24, 62, 34], "thumb": thumb}),
        "wrench": Grip(on_handle(vec(0.0, wrench.HANDLE_Y, 0.0), (0, 1, 0), (-0.86, 0.0, -0.50), 0.0125, 0.20), _wrench_handle,
                       (0.16, -0.18, 0.40), None, {"thumb": [-24, 34, 26, 20, 30]}),
        "crank": Grip(on_handle(vec(0.0205, 0.0, 0.0), (-1, 0, 0), (0.0, -0.80, -0.60), 0.0082, 0.10, -0.074, 0.010), _knob,
                      (0.16, -0.30, 0.40), None, {"thumb": [-20, 34, 30, 20, 30]}),
        "free": Grip(with_tips((0, 0, 0), (0, 0, -1), (0, -1, 0), (0, 0, 0)), _nothing, (0.02, -0.05, 0.4), None, None, FINGERS),
    }
    # From here on for a thing that has been mirrored.
    elbow = (0.50, -0.30, 0.42)
    pump = vec(0.0, gun.PUMP_Y, gun.PUMP_Z + 0.004)
    fore = {name: [0, 40, 34, 20] for name in FINGERS[1:]} | {"thumb": [-34, 4, 6, 8, 10]}
    left = {
        "pump": Grip(on_handle(pump, (0.0, 0.0, -1.0), (-0.42, 1.0, 0.0), gun.PUMP_R, 0.50, -0.070), _fore_end, (0.30, -0.52, 0.14), None, fore, (), 1.6),
        # The harpoon lies in the space of its tip.
        "harpoon": Grip(on_handle(vec(0.0, 0.0, 0.222), (0.0, 0.0, -1.0), (-0.75, 0.75, 0.0), 0.0078, 0.42, -0.074), _rod, (0.42, -0.42, 0.62),
                        None, {"thumb": [-28, 26, 20, 16, 24]}, (), 1.6),
        "valve": Grip(with_tips(_v(gun.VALVE) * vec(-1, 1, 1) + vec(0.0078, 0.0, 0.034), (-0.42, 0.16, -0.90), (-0.72, -0.62, 0.10), (-0.036, -0.036, -0.104)),
                      _valve, (0.42, -0.28, 0.50),
                      {"thumb": _v(gun.VALVE) * vec(-1, 1, 1) + vec(0.0080, -0.0045, 0.036), "index": _v(gun.VALVE) * vec(-1, 1, 1) + vec(0.0080, 0.0045, 0.034)},
                      {"middle": [0, 48, 56, 34], "ring": [0, 58, 62, 38], "little": [0, 62, 62, 38]}, ("middle", "ring", "little")),
        "lamp": Grip(on_handle(_v(lamp.HANDLE_TOP) * 0.52 + _v(lamp.HANDLE_FOOT) * 0.48, _v(lamp.HANDLE_TOP - lamp.HANDLE_FOOT), (-0.84, 0.0, -0.54), 0.0150, 0.16),
                     _lamp_body, (0.10, -0.32, 0.40), None, {"thumb": [-18, 26, 22, 16, 18]}),
        "free": Grip(with_tips((0, 0, 0), (0, 0, -1), (0, -1, 0), (0, 0, 0)), _nothing, (0.02, -0.05, 0.4), None, None, FINGERS),
    }
    out = {"right": {}, "left": {}}
    for name, grip in right.items():
        out["right"][name] = grip.solve().moves()
    for name, grip in left.items():
        out["left"][name] = {bone: MIRROR @ move @ MIRROR for bone, move in grip.solve().moves().items()}
    return out
