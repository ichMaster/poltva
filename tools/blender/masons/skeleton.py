"""The skeleton of the guards of the Masons, in Godot axes. The origin is between the feet, a guard
faces -Z, and x is positive at his right hand. It is the skeleton of the residents with what a
fighter needs besides: necks, collar bones, hands and toes that bend."""

from mathutils import Vector

HEIGHT = 1.80
# Joints of the right half of the body. The left half mirrors x.
PELVIS = Vector((0, 0.98, 0.0))
SPINE = Vector((0, 1.10, 0.0))
CHEST = Vector((0, 1.27, 0.010))
NECK = Vector((0, 1.495, 0.015))
HEAD = Vector((0, 1.580, 0.005))
CLAVICLE = Vector((0.030, 1.452, 0.005))
SHOULDER = Vector((0.190, 1.445, 0.008))
ELBOW = Vector((0.222, 1.160, 0.018))
WRIST = Vector((0.242, 0.910, -0.012))
HIP = Vector((0.095, 0.940, 0.0))
KNEE = Vector((0.098, 0.515, -0.004))
ANKLE = Vector((0.100, 0.090, 0.012))
# The toes bend here.
BALL = Vector((0.104, 0.022, -0.125))
HEEL_Z = 0.085
# The skirts of the coat hang from here and bend at the lower point.
SKIRT = Vector((0.080, 0.980, 0.0))
HEM = Vector((0.080, 0.640, 0.0))
# The middle of what a fist holds. What is held lies along z.
GRIP = Vector((0.2185, 0.815, -0.004))
# Where the lantern and the hammer hang on the belt while both hands are needed.
BELT_LANTERN = Vector((-0.215, 1.045, -0.085))
BELT_HAMMER = Vector((0.215, 1.090, 0.060))
SIDES = {"r": 1, "l": -1}


def mirrored(v, side):
    return Vector((v.x * side, v.y, v.z))


def bone_table():
    """Name -> (parent, head, tail)."""
    bones = {
        "pelvis": (None, PELVIS, SPINE),
        "spine": ("pelvis", SPINE, CHEST),
        "chest": ("spine", CHEST, NECK),
        "neck": ("chest", NECK, HEAD),
        "head": ("neck", HEAD, Vector((0, HEIGHT, 0.005))),
    }
    for key, side in SIDES.items():
        def at(v, side=side):
            return mirrored(v, side)

        bones |= {
            f"clavicle_{key}": ("chest", at(CLAVICLE), at(SHOULDER)),
            f"upper_arm_{key}": (f"clavicle_{key}", at(SHOULDER), at(ELBOW)),
            f"forearm_{key}": (f"upper_arm_{key}", at(ELBOW), at(WRIST)),
            f"hand_{key}": (f"forearm_{key}", at(WRIST), at(WRIST) + Vector((0, -0.10, 0))),
            f"thigh_{key}": ("pelvis", at(HIP), at(KNEE)),
            f"shin_{key}": (f"thigh_{key}", at(KNEE), at(ANKLE)),
            f"foot_{key}": (f"shin_{key}", at(ANKLE), at(BALL)),
            f"toes_{key}": (f"foot_{key}", at(BALL), at(BALL) + Vector((0, 0, -0.08))),
            # Cloth below the belt. The front is pushed by a leg that goes forward and the back by
            # one that goes backward, so no leg comes through it.
            f"skirt_front_{key}": ("pelvis", at(SKIRT), at(SKIRT) + Vector((0, -0.3, -0.08))),
            f"skirt_back_{key}": ("pelvis", at(SKIRT), at(SKIRT) + Vector((0, -0.3, 0.08))),
            f"hem_front_{key}": (f"skirt_front_{key}", at(HEM), at(HEM) + Vector((0, -0.2, -0.05))),
        }
    bones |= {
        "hammer": ("hand_r", GRIP, GRIP + Vector((0, 0, -0.2))),
        "lantern": ("hand_l", mirrored(GRIP, -1), mirrored(GRIP, -1) - Vector((0, 0.1, 0))),
    }
    return bones


BONES = bone_table()
# These bones also change their places in a clip and not only turn.
MOVING = ("pelvis", "hammer", "lantern")


def smooth(edge0, edge1, x):
    t = min(max((x - edge0) / (edge1 - edge0), 0.0), 1.0)
    return t * t * (3 - 2 * t)
