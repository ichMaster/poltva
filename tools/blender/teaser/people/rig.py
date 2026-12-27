"""The skeleton of everybody in the teaser. It is the one of the game (figures/skeleton.py) with a neck,
toes, forearms that turn along their length, eyes and single fingers. At rest every bone stands upright,
so a turn means the same for everybody: one set of clips fits a man of 1.85 m and a child of six.

A person has other measures than the figure on which clothes and heads are modelled: Measures moves the
joints, and warp() moves the points of the meshes with them."""

from dataclasses import dataclass

import numpy as np
from mathutils import Vector

from figures.skeleton import BONES, HIDDEN, KNUCKLES, SIDES, WRIST, mirrored, smooth
from player.hand import CHAINS, FINGERS

NECK_LOW = Vector((0.0, 1.440, 0.004))
TWIST = Vector((0.230, 0.990, -0.004))
BALL = Vector((0.09, 0.035, -0.118))
EYE = Vector((0.0315, 1.5975, -0.0800))
# Her hands come from tools/blender/player/hand.py: the wrist is the origin, the fingers point to -Z.
# These are its axes in the body whose arm hangs down, for the right hand.
HAND_AXES = np.array([[0.0, 1.0, 0.0], [0.0, 0.0, 1.0], [1.0, 0.0, 0.0]])
HAND_SIZE = 0.95


def _bones():
    """Name -> (parent, joint), parents before their children."""
    out = {}
    for name, (parent, head, _) in BONES.items():
        if name in HIDDEN or name == "lantern":
            continue
        if name == "head":
            out["neck"] = ("chest", NECK_LOW)
            parent = "neck"
        out[name] = (parent, head.copy())
        if name.startswith("forearm"):
            key = name[-1]
            out[f"twist_{key}"] = (name, mirrored(TWIST, SIDES[key]))
        if name.startswith("hand"):
            out[name] = (f"twist_{name[-1]}", head.copy())
        if name.startswith("foot"):
            out[f"toes_{name[-1]}"] = (name, mirrored(BALL, SIDES[name[-1]]))
    for key, side in SIDES.items():
        out[f"eye_{key}"] = ("head", mirrored(EYE, side))
    return out


RIG = _bones()


def finger_bones():
    """Her single fingers, three bones for each."""
    out = {}
    for key, side in SIDES.items():
        for name in FINGERS:
            for i in range(3):
                parent = f"hand_{key}" if i == 0 else f"{name}{i}_{key}"
                out[f"{name}{i + 1}_{key}"] = (parent, from_hand(CHAINS[name].joints[i], side))
    return out


def from_hand(p, side):
    """A place in the space of player/hand.py on the body at rest."""
    q = HAND_AXES @ np.asarray(p, dtype=float) * HAND_SIZE
    return Vector(((WRIST.x + q[0]) * side, WRIST.y + q[1], WRIST.z + q[2]))


@dataclass(frozen=True)
class Measures:
    """Shares of the usual figure, which is 1.71 m tall. Everything below the hip is as long as legs."""
    legs: float = 1.0
    trunk: float = 1.0  # from the hip to the neck
    girth: float = 1.0  # of the trunk
    depth: float = 1.0  # of the trunk, more than its width
    shoulders: float = 1.0  # how far the arms are apart
    arms: float = 1.0
    arm_girth: float = 1.0
    leg_girth: float = 1.0
    hips: float = 1.0
    foot: float = 1.0  # its length, as a share of the usual one
    hand: float = 1.0
    head: float = 1.0
    neck: float = 1.0  # its length


def joints(measures, bones):
    """Where the joints of this person are."""
    m = measures
    hip = 0.90
    out = {}
    for name, (parent, usual) in bones.items():
        side = -1.0 if usual.x < 0 else 1.0
        if parent is None:
            y = hip * m.legs + (usual.y - hip) * m.trunk
            out[name] = Vector((0.0, y, usual.z))
            continue
        step = usual - bones[parent][1]
        if name.startswith(("thigh", "skirt")):
            step = Vector((step.x * m.hips, step.y * (m.legs if name.startswith("thigh") else m.trunk), step.z))
        elif name.startswith(("shin", "foot", "hem")):
            step = Vector((step.x, step.y * m.legs, step.z))
        elif name.startswith("toes"):
            step = Vector((step.x * m.foot, step.y * m.legs, step.z * m.foot))
        elif name.startswith("upper_arm"):
            step = Vector((step.x * m.shoulders, step.y * m.trunk, step.z))
        elif name.startswith(("forearm", "twist", "hand")):
            step = step * m.arms
        elif name.startswith("eye"):
            step = step * m.head
        elif name == "head":
            step = Vector((step.x, step.y * m.neck, step.z))
        elif parent.startswith(("hand", *FINGERS)):
            step = step * m.hand
        else:
            step = Vector((step.x, step.y * m.trunk, step.z))
        out[name] = out[parent] + step
    # Exactly on the ground, whatever was rounded.
    lift = 0.08 * m.legs - out["foot_r"].y
    return {name: p + Vector((0, lift, 0)) for name, p in out.items()}


def _size(name, m):
    """How much what follows a bone grows along x, y and z."""
    if name.startswith(("thigh", "shin")):
        return (m.leg_girth, m.legs, m.leg_girth)
    if name.startswith(("skirt", "hem")):
        return (m.girth, m.legs, m.girth * m.depth)
    if name.startswith(("foot", "toes")):
        return (m.foot, m.legs, m.foot)
    if name.startswith("upper_arm"):
        return (m.arm_girth, m.arms, m.arm_girth)
    if name.startswith(("forearm", "twist")):
        return (m.arm_girth, m.arms, m.arm_girth)
    if name.startswith(("hand", *FINGERS)):
        return (m.hand, m.hand, m.hand)
    if name in ("head", "eye_l", "eye_r"):
        return (m.head, m.head, m.head)
    if name == "neck":
        return (0.5 * (m.head + m.girth), m.neck, 0.5 * (m.head + m.girth))
    return (m.girth, m.trunk, m.girth * m.depth)


def warp(points, shares, measures, bones):
    """Points of the usual figure on the body of this person. shares: {bone: array of weights}."""
    points = np.asarray(points, dtype=float)
    after = joints(measures, bones)
    out = np.zeros_like(points)
    for name, share in shares.items():
        if not share.any():
            continue
        before = np.array(bones[name][1])
        size = np.array(_size(name, measures))
        out += share[:, None] * (np.array(after[name]) + (points - before) * size)
    return out


def refined(p, weight, slot):
    """The weights of a part of the game on this skeleton: a neck, toes, and a forearm that turns
    along its length."""
    out = {}
    for name, share in weight.items():
        if share <= 0.0:
            continue
        parts = ((name, 1.0),)
        if name in ("head", "chest") and slot == "skin" and p.y > 1.40 and abs(p.x) < 0.12:
            at = p.y + 0.55 * max(0.0, -p.z - 0.02)
            low, high = smooth(1.405, 1.462, at), smooth(1.462, 1.527, at)
            parts = (("chest", 1.0 - low), ("neck", low * (1.0 - high)), ("head", low * high))
        elif name == "head" and p.y < 1.53 and slot != "skin":
            # The lower a scarf hangs, the less it turns with the head. Beards and hair stay with it.
            low = smooth(1.535, 1.455, p.y) * (slot != "hair" or "chest" in weight)
            parts = (("neck", low), ("head", 1.0 - low))
        elif name.startswith("foot"):
            t = smooth(-0.098, -0.140, p.z)
            parts = ((name, 1.0 - t), (f"toes_{name[-1]}", t))
        elif name.startswith("forearm"):
            t = smooth(1.075, 0.900, p.y)
            parts = ((name, 1.0 - t), (f"twist_{name[-1]}", t))
        for bone, part in parts:
            if part > 0.0:
                out[bone] = out.get(bone, 0.0) + share * part
    return out
