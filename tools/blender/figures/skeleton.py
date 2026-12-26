"""The skeleton of all figures, in Godot axes. The origin is between the feet and a figure
faces -Z."""

from mathutils import Vector

# Joints of the right half of the body, in Godot axes. The left half mirrors x.
PELVIS = Vector((0, 0.94, 0))
SPINE = Vector((0, 1.05, 0))
CHEST = Vector((0, 1.21, 0.005))
NECK = Vector((0, 1.47, 0.0))
SHOULDER = Vector((0.178, 1.385, 0))
ELBOW = Vector((0.222, 1.115, 0.012))
WRIST = Vector((0.238, 0.875, -0.02))
KNUCKLES = Vector((0.236, 0.790, -0.036))
HIP = Vector((0.09, 0.90, 0))
KNEE = Vector((0.09, 0.49, 0))
ANKLE = Vector((0.09, 0.08, 0))
SKIRT = Vector((0.07, 0.93, 0))
HEEL_Z = 0.06
BALL_Z = -0.12
THIGH = HIP.y - KNEE.y
SHIN = KNEE.y - ANKLE.y
SIDES = {"r": 1, "l": -1}
# Long clothes bend here when somebody sits or kneels.
HEM = Vector((0.07, 0.50, 0))
# The middle of what the right palm carries, and the grip of what hangs from the left hand.
WARE = Vector((0.178, 0.80, -0.035))
GRIP = Vector((-0.232, 0.765, -0.045))
# These bones carry things. In a clip that does not need the thing it is as small as a point.
HIDDEN = ("bowl", "ware")


def mirrored(v, side):
    return Vector((v.x * side, v.y, v.z))


def bone_table():
    """Name -> (parent, head, tail)."""
    bones = {
        "pelvis": (None, PELVIS, SPINE),
        "spine": ("pelvis", SPINE, CHEST),
        "chest": ("spine", CHEST, NECK),
        "head": ("chest", NECK, Vector((0, 1.70, 0))),
    }
    for key, side in SIDES.items():
        toe = Vector((ANKLE.x, 0.02, -0.17))
        bones |= {
            f"upper_arm_{key}": ("chest", mirrored(SHOULDER, side), mirrored(ELBOW, side)),
            f"forearm_{key}": (f"upper_arm_{key}", mirrored(ELBOW, side), mirrored(WRIST, side)),
            f"hand_{key}": (f"forearm_{key}", mirrored(WRIST, side), mirrored(KNUCKLES, side)),
            f"fingers_{key}": (f"hand_{key}", mirrored(KNUCKLES, side), mirrored(KNUCKLES, side) + Vector((0, -0.08, -0.01))),
            f"thigh_{key}": ("pelvis", mirrored(HIP, side), mirrored(KNEE, side)),
            f"shin_{key}": (f"thigh_{key}", mirrored(KNEE, side), mirrored(ANKLE, side)),
            f"foot_{key}": (f"shin_{key}", mirrored(ANKLE, side), mirrored(toe, side)),
            # Cloth below the waist: the front is pushed by a leg going forward and the
            # back by a leg going backward, so the hem never follows a leg through itself.
            f"skirt_front_{key}": ("pelvis", mirrored(SKIRT, side), mirrored(SKIRT, side) + Vector((0, -0.4, -0.1))),
            f"skirt_back_{key}": ("pelvis", mirrored(SKIRT, side), mirrored(SKIRT, side) + Vector((0, -0.4, 0.1))),
            # The lower half of the same cloth.
            f"hem_front_{key}": (f"skirt_front_{key}", mirrored(HEM, side), mirrored(HEM, side) + Vector((0, -0.3, -0.1))),
            f"hem_back_{key}": (f"skirt_back_{key}", mirrored(HEM, side), mirrored(HEM, side) + Vector((0, -0.3, 0.1))),
        }
    bones |= {
        "ware": ("hand_r", WARE, WARE + Vector((0, 0.1, 0))),
        "bowl": ("hand_l", GRIP, GRIP + Vector((0, 0.1, 0))),
        # It hangs upright, however the hand is turned.
        "lantern": ("hand_l", GRIP, GRIP - Vector((0, 0.1, 0))),
    }
    return bones


BONES = bone_table()


def smooth(edge0, edge1, x):
    t = min(max((x - edge0) / (edge1 - edge0), 0.0), 1.0)
    return t * t * (3 - 2 * t)
