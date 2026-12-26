"""How a described posture becomes the movement of every bone from its rest place. Everything is in
Godot axes, a guard faces -Z, and x is positive at his right hand.

A posture is a dictionary:
    hips                 how far the pelvis is moved
    pelvis, spine, chest, neck, head     turns in degrees, see rotation()
    foot_l, foot_r       the place of the ankle, and foot_turn_* the turn of the foot
    knee_l, knee_r       where a knee points
    wrist_l, wrist_r     the place of a wrist, elbow_* where that elbow points
    bar                  where the handle of the hammer points, face where its square face looks
    grip_l               the direction of the ring of the lantern in the left fist
    lantern_on_belt, hammer_on_belt      1 where it hangs on the belt and not in the hand
Postures of the same clip can be mixed, see through()."""

import math

from mathutils import Matrix, Quaternion, Vector

from masons.skeleton import (ANKLE, BALL, BELT_HAMMER, BELT_LANTERN, CHEST, CLAVICLE, ELBOW, GRIP, HEAD, HEEL_Z, HEM, HIP, KNEE,
                             NECK, PELVIS, SHOULDER, SIDES, SKIRT, SPINE, WRIST, mirrored, smooth)

THIGH, SHIN = (KNEE - HIP).length, (ANKLE - KNEE).length
UPPER_ARM, FOREARM = (ELBOW - SHOULDER).length, (WRIST - ELBOW).length
TAU = 2 * math.pi
# From the ring of the lantern to its foot.
LANTERN_HEIGHT = 0.293
X = Vector((1, 0, 0))


def rotation(x=0.0, y=0.0, z=0.0):
    """Degrees. +x swings a leg forward, lifts a toe or bends the trunk back, +y turns left, +z tips
    to the left."""
    return (Matrix.Rotation(math.radians(y), 4, "Y") @ Matrix.Rotation(math.radians(x), 4, "X")
            @ Matrix.Rotation(math.radians(z), 4, "Z"))


def about(parent, pivot, turn):
    """The movement of a bone that turns around its joint and follows its parent."""
    return parent @ Matrix.Translation(pivot) @ turn @ Matrix.Translation(-pivot)


def frame(along, beside):
    """Axes with y along a direction and x as near to the other one as possible."""
    y = along.normalized()
    x = (beside - y * beside.dot(y)).normalized()
    return Matrix((x, y, x.cross(y))).transposed().to_4x4()


def carry(rest_from, rest_to, start, end, rest_beside, beside):
    """The movement of a bone whose ends go to two points."""
    turn = frame(end - start, beside) @ frame(rest_to - rest_from, rest_beside).inverted()
    return Matrix.Translation(start) @ turn @ Matrix.Translation(-rest_from)


def wave(p, times=1, shift=0.0):
    return math.sin(TAU * (p * times + shift))


def mix(a, b, t):
    """Between two postures."""
    result = {}
    for name in a.keys() | b.keys():
        u, v = a.get(name, b.get(name)), b.get(name, a.get(name))
        result[name] = tuple(i + (j - i) * t for i, j in zip(u, v)) if isinstance(u, (tuple, Vector)) else u + (v - u) * t
    return result


def through(p, keys, ease=None):
    """From one posture to the next: keys of (phase, posture). ease[i] is the power of the way to key
    i + 1: 1 even, 2 faster at its end; without one it starts and ends slowly."""
    for i, ((t0, a), (t1, b)) in enumerate(zip(keys, keys[1:])):
        if p <= t1 or i == len(keys) - 2:
            t = min(max((p - t0) / (t1 - t0), 0.0), 1.0)
            power = ease[i] if ease else 0
            return mix(a, b, t ** power if power else smooth(0, 1, t))


# --- Legs ---------------------------------------------------------------------------------

def ankle_over(pivot_z, flat, pitch):
    """Height and depth of the ankle when the foot is tipped over a point on its sole."""
    a = math.radians(pitch)
    back = ANKLE.z - pivot_z
    return (ANKLE.y * math.cos(a) - back * math.sin(a), flat + pivot_z + ANKLE.y * math.sin(a) + back * math.cos(a))


def foot_path(q, gait):
    """Height and depth of the ankle, pitch of the foot and bend of the toes. While the foot stands,
    the point it stands on moves back by one stride per cycle, so it does not slide."""
    stance, stride = gait["stance"], gait["stride"]
    strike, rise = min(0.10, stance * 0.25), stance * gait.get("rise", 0.58)

    def standing(at):
        flat = gait["reach"] + stride * at
        if at < strike:
            pitch = gait["strike"] * (1 - smooth(0, strike, at))
            return (*ankle_over(HEEL_Z, flat, pitch), pitch, 0.0)
        pitch = -gait["push"] * max(0.0, (at - rise) / (stance - rise)) ** 1.6
        return (*ankle_over(BALL.z, flat, pitch), pitch, -pitch * 0.9)

    if q < stance:
        return standing(q)
    t = (q - stance) / (1 - stance)
    (y0, z0, pitch0, toes0), (y1, z1, pitch1, _) = standing(stance), standing(0.0)
    speed = stride * (1 - stance) * gait.get("carry", 0.7)
    h = (2 * t**3 - 3 * t**2 + 1, t**3 - 2 * t**2 + t, -2 * t**3 + 3 * t**2, t**3 - t**2)
    z = h[0] * z0 + h[1] * speed + h[2] * z1 + h[3] * speed
    y = y0 + (y1 - y0) * smooth(0, 1, t) + gait["lift"] * math.sin(math.pi * t ** gait.get("lift_early", 0.8))
    return y, z, pitch0 + (pitch1 - pitch0) * smooth(0, 0.85, t), toes0 * (1 - smooth(0.0, 0.35, t))


def soft_max(a, b, k=6.0):
    return 0.5 * (a + b + math.sqrt((a - b) ** 2 + k * k))


def angle_ahead(top, low):
    """How far a limb hangs forward from straight down, in degrees."""
    return math.degrees(math.atan2(top.z - low.z, top.y - low.y))


def bend_leg(moves, key, ankle, foot_turn, ahead, toes=0.0):
    """Puts the ankle to a place; the knee points ahead. The cloth of the coat and the apron follows
    the leg: the front is pushed by a raised thigh and the back by a leg behind."""
    side = SIDES[key]
    hip = moves["pelvis"] @ mirrored(HIP, side)
    line = ankle - hip
    reach = min(line.length, (THIGH + SHIN) * 0.9995)
    along = (THIGH**2 - SHIN**2 + reach**2) / (2 * reach)
    out = math.sqrt(max(THIGH**2 - along**2, 0.0))
    down = line.normalized()
    ahead = (ahead - down * ahead.dot(down)).normalized()
    knee = hip + down * along + ahead * out
    ankle = hip + down * reach
    # The hinge points to the right of the figure as long as the knee points ahead.
    hinge = down.cross(ahead)
    rest_hip, rest_knee, rest_ankle = (mirrored(v, side) for v in (HIP, KNEE, ANKLE))
    moves[f"thigh_{key}"] = carry(rest_hip, rest_knee, hip, knee, X, hinge)
    moves[f"shin_{key}"] = carry(rest_knee, rest_ankle, knee, ankle, X, hinge)
    moves[f"foot_{key}"] = Matrix.Translation(ankle) @ foot_turn @ Matrix.Translation(-rest_ankle)
    moves[f"toes_{key}"] = about(moves[f"foot_{key}"], mirrored(BALL, side), rotation(x=toes))

    # In the axes of the pelvis, so that it also holds for somebody who lies on the ground.
    level = moves["pelvis"].inverted().to_3x3()
    thigh, shin, whole = (math.degrees(math.atan2((level @ v).z * -1, -(level @ v).y)) for v in (knee - hip, ankle - knee, ankle - hip))
    front = (soft_max(soft_max(thigh * 0.93, whole, 3.0), 0.0) - 3.0) * 0.97
    back = -(soft_max(-whole, 0.0) - 3.0) * 0.80
    # Cloth hangs down again beyond a raised knee.
    hem = front * (1 - 0.34 * smooth(15, 60, thigh)) + min(shin, 0.0) * 0.05 * smooth(15, 60, thigh)
    # A knee that points outward pushes the cloth to that side.
    out = level @ (knee - hip)
    aside = max(0.0, math.degrees(math.atan2(out.x * side, math.hypot(out.y, out.z))) - 2.0) * 1.05 * side
    moves.setdefault("cloth", {})[key] = (front, hem, back, aside)
    hang_cloth(moves)
    return thigh, shin


def hang_cloth(moves):
    """Each half of the cloth follows its leg, and a raised knee takes the other half of the front
    along, because the apron is one piece."""
    cloth = moves["cloth"]
    for key, (front, hem, back, aside) in cloth.items():
        other = cloth.get("l" if key == "r" else "r", (0.0, 0.0, 0.0, 0.0))
        front, hem = max(front, 0.72 * other[0]), max(hem, 0.72 * other[1])
        pivot, low = mirrored(SKIRT, SIDES[key]), mirrored(HEM, SIDES[key])
        moves[f"skirt_front_{key}"] = about(moves["pelvis"], pivot, rotation(x=front) @ rotation(z=aside))
        moves[f"skirt_back_{key}"] = about(moves["pelvis"], pivot, rotation(x=back) @ rotation(z=aside))
        moves[f"hem_front_{key}"] = about(moves[f"skirt_front_{key}"], low, rotation(x=hem - front))


# --- Trunk and arms -----------------------------------------------------------------------

def bend_trunk(moves, k):
    moves["pelvis"] = about(Matrix.Translation(Vector(k["hips"])), PELVIS, rotation(*k["pelvis"]))
    moves["spine"] = about(moves["pelvis"], SPINE, rotation(*k["spine"]))
    moves["chest"] = about(moves["spine"], CHEST, rotation(*k["chest"]))
    moves["neck"] = about(moves["chest"], NECK, rotation(*k["neck"]))
    moves["head"] = about(moves["neck"], HEAD, rotation(*k["head"]))


def lift_shoulder(moves, key, degrees, ahead=0.0):
    side = SIDES[key]
    moves[f"clavicle_{key}"] = about(moves["chest"], mirrored(CLAVICLE, side), rotation(y=ahead * side, z=degrees * side))


def put_hand(moves, key, along, bar):
    """Turns the hand so that it goes on along the forearm and holds a bar of this direction as
    well as a wrist allows."""
    side = SIDES[key]
    wrist = moves[f"forearm_{key}"] @ mirrored(WRIST, side)
    rest = frame(Vector((0, -1, 0)), Vector((0, 0, -1)))
    moves[f"hand_{key}"] = Matrix.Translation(wrist) @ frame(along, bar) @ rest.inverted() @ Matrix.Translation(-mirrored(WRIST, side))


def put_hammer(moves, bar, face, on_belt=0.0):
    held = moves["hand_r"] @ GRIP
    rest = frame(Vector((0, 0, -1)), Vector((0, -1, 0)))
    turn = frame(bar, face)
    if on_belt > 0:
        # Its head lies on the ring and the handle hangs down.
        level = moves["pelvis"].to_3x3().to_4x4()
        hung = level @ frame(Vector((0.0, 1.0, 0.10)), Vector((0.2, 0, 1)))
        held = held.lerp(moves["pelvis"] @ (BELT_HAMMER - Vector((0, 0.44, 0.03))), on_belt)
        turn = turn.to_quaternion().slerp(hung.to_quaternion(), on_belt).to_matrix().to_4x4()
    moves["hammer"] = Matrix.Translation(held) @ turn @ rest.inverted() @ Matrix.Translation(-GRIP)


def put_lantern(moves, on_belt=0.0):
    """It hangs upright, and stands on the ground if the hand is that low. How it swings is worked
    out in the game."""
    grip = mirrored(GRIP, -1)
    held = (moves["hand_l"] @ grip).lerp(moves["pelvis"] @ BELT_LANTERN, on_belt)
    held.y = max(held.y, LANTERN_HEIGHT)
    moves["lantern"] = Matrix.Translation(held - grip)


def bend_arm(moves, key, wrist, elbow_to, bar):
    """Puts the wrist to a place; the elbow points in the direction elbow_to. The shoulder rises
    with a high hand."""
    side = SIDES[key]
    rest_shoulder, rest_elbow, rest_wrist = (mirrored(v, side) for v in (SHOULDER, ELBOW, WRIST))
    level = moves["chest"].to_3x3().inverted()
    toward = level @ (wrist - moves["chest"] @ rest_shoulder)
    lift_shoulder(moves, key, 34 * smooth(-0.05, 0.50, toward.y) - 3 * smooth(0.0, -0.4, toward.y), 22 * smooth(0.10, 0.50, -toward.z) - 14 * smooth(0.02, 0.3, toward.z))
    shoulder = moves[f"clavicle_{key}"] @ rest_shoulder
    line = wrist - shoulder
    reach = min(max(line.length, 0.14), (UPPER_ARM + FOREARM) * 0.997)
    along = (UPPER_ARM**2 - FOREARM**2 + reach**2) / (2 * reach)
    out = math.sqrt(max(UPPER_ARM**2 - along**2, 0.0))
    down = line.normalized()
    away = (elbow_to - down * elbow_to.dot(down)).normalized()
    elbow = shoulder + down * along + away * out
    wrist = shoulder + down * reach
    # The axis of the elbow points to the right of the figure when the hand is in front.
    hinge = (elbow - shoulder).cross(wrist - elbow).normalized()
    moves[f"upper_arm_{key}"] = carry(rest_shoulder, rest_elbow, shoulder, elbow, X, hinge)
    moves[f"forearm_{key}"] = carry(rest_elbow, rest_wrist, elbow, wrist, X, hinge)
    put_hand(moves, key, wrist - elbow, bar)


def hang_arm(moves, key, swing, bend, out=5.0, turned=0.0):
    """An arm that hangs down and swings. Returns the directions ahead and along of its hand."""
    side = SIDES[key]
    lift_shoulder(moves, key, -2.0)
    moves[f"upper_arm_{key}"] = about(moves[f"clavicle_{key}"], mirrored(SHOULDER, side), rotation(x=swing, z=out * side))
    moves[f"forearm_{key}"] = about(moves[f"upper_arm_{key}"], mirrored(ELBOW, side), rotation(x=bend))
    turn = moves[f"forearm_{key}"].to_3x3()
    along = turn @ mirrored(WRIST - ELBOW, side).normalized()
    ahead = turn @ rotation(y=turned * side).to_3x3() @ Vector((0, 0, -1))
    put_hand(moves, key, along, ahead)
    return ahead, along


def hold_hammer_low(moves, ahead, along, droop):
    """The handle points forward and down from a hanging hand."""
    a = math.radians(droop)
    put_hammer(moves, ahead * math.cos(a) + along * math.sin(a), along * math.cos(a) - ahead * math.sin(a))


def solve(k):
    """The whole body of a posture with both feet and both hands in given places."""
    moves = {}
    bend_trunk(moves, k)
    for key in SIDES:
        foot_turn = k[f"foot_turn_{key}"]
        height = k[f"foot_{key}"][1]
        toes = max(0.0, -foot_turn[0]) * 0.9 * smooth(0.40, 0.25, height) if k.get("toes_bend", 1.0) else 0.0
        bend_leg(moves, key, Vector(k[f"foot_{key}"]), rotation(*foot_turn), Vector(k[f"knee_{key}"]), min(toes, 62.0))
    use_arms(moves, k, Matrix.Identity(4))
    return moves


def use_arms(moves, k, space):
    """space moves the places of the wrists: the chest for somebody who walks."""
    turn = space.to_3x3()
    for key in SIDES:
        bar = turn @ Vector(k["bar"] if key == "r" else k["grip_l"])
        bend_arm(moves, key, space @ Vector(k[f"wrist_{key}"]), turn @ Vector(k[f"elbow_{key}"]), bar)
    put_hammer(moves, turn @ Vector(k["bar"]), turn @ Vector(k["face"]), k.get("hammer_on_belt", 0.0))
    put_lantern(moves, k.get("lantern_on_belt", 0.0))


# --- Steps --------------------------------------------------------------------------------

def step(p, gait):
    """Every bone at phase p of a walk or a run. Phase 0 is the moment the left heel lands.
    arms(moves, p) places the arms and what they hold."""
    turned, twist = TAU * p, gait["turn"]
    feet = {key: foot_path((p + shift) % 1.0, gait) for key, shift in (("l", 0.0), ("r", 0.5))}
    limp = gait.get("limp", 0.0)
    # Lowest at the phase "low", which is right after the landing of a walk and in the middle
    # of the stance of a run.
    height = -gait["drop"] - gait["bob"] * math.cos(2 * (turned - TAU * gait["low"])) - limp * max(0.0, wave(p, 1, 0.45))
    shift = Vector((-gait["sway"] * math.sin(turned), height, gait.get("back", 0.0)))
    lean = gait["lean"]
    k = {
        "pelvis": (-lean * 0.35, -twist * math.cos(turned), -gait["tilt"] * math.sin(turned)),
        "spine": (-lean * 0.35, twist * 0.9 * math.cos(turned), gait["tilt"] * 0.6 * math.sin(turned)),
        "chest": (-lean * 0.35, twist * 1.0 * math.cos(turned) + gait.get("chest_yaw", 0.0), gait["tilt"] * 0.4 * math.sin(turned)),
        "neck": (lean * 0.35 - gait["nod"] * 0.5, -twist * 0.4 * math.cos(turned) - gait.get("chest_yaw", 0.0) * 0.5, 0),
        "head": (lean * 0.45 - gait["nod"] * 0.5 + gait["bob"] * 60 * math.cos(2 * (turned - TAU * gait["low"]) - 0.8), -twist * 0.4 * math.cos(turned) - gait.get("chest_yaw", 0.0) * 0.5, 0),
    }
    moves = {}
    for _ in range(5):
        k["hips"] = tuple(shift)
        bend_trunk(moves, k)
        for key, side in SIDES.items():
            hip = moves["pelvis"] @ mirrored(HIP, side)
            dy, dz = hip.y - feet[key][0], hip.z - feet[key][1]
            excess = math.hypot(dy, dz) - (THIGH + SHIN) * 0.998
            if excess > 0:
                shift.y -= excess * 1.05
    for key, side in SIDES.items():
        y, z, pitch, toes = feet[key]
        ankle = Vector((ANKLE.x * side * gait["track"], y, z))
        bend_leg(moves, key, ankle, rotation(x=pitch, y=-gait.get("toe_out", 5.0) * side), Vector((gait.get("knees_out", 0.08) * side, 0, -1)), toes)
    gait["arms"](moves, p)
    return moves
