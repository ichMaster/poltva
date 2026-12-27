"""The movements of all figures: for every clip the place of every bone at a phase from 0 to 1.
Clips with steps come from a description of the gait, clips on the spot from the places of
hands and feet. Everything is in Godot axes, a figure faces -Z, and x is positive at its
right hand."""

import math

from mathutils import Matrix, Vector

from figures.skeleton import (ANKLE, BALL_Z, CHEST, ELBOW, GRIP, HEEL_Z, HEM, HIP, KNEE, KNUCKLES, NECK, PELVIS,
                              SHIN, SHOULDER, SIDES, SKIRT, SPINE, THIGH, WARE, WRIST, mirrored, smooth)

UPPER_ARM = (ELBOW - SHOULDER).length
FOREARM = (WRIST - ELBOW).length
TAU = 2 * math.pi
# How far the wrist and the fingers are bent to the palm if a clip says nothing else, in degrees. The
# model has loosely bent fingers already.
LOOSE = (0.0, 8.0)
FLAT = (0.0, -22.0)
GRASP = (0.0, 48.0)


def rotation(x=0.0, y=0.0, z=0.0):
    """Degrees. +x swings a leg forward or lifts a toe, +y turns left, +z tips to the left."""
    return (Matrix.Rotation(math.radians(y), 4, "Y") @ Matrix.Rotation(math.radians(x), 4, "X")
            @ Matrix.Rotation(math.radians(z), 4, "Z"))


def about(parent, pivot, turn):
    """The movement of a bone that turns around its joint and follows its parent."""
    return parent @ Matrix.Translation(pivot) @ turn @ Matrix.Translation(-pivot)


def foot_path(q, gait):
    """Height and depth of the ankle and the pitch of the foot. While the foot stands, the
    point it stands on moves back by one stride per cycle, so it does not slide."""
    stance, stride = gait["stance"], gait["stride"]
    strike, rise = 0.10, 0.36

    def standing(at):
        flat = gait["reach"] + stride * at
        if at < strike:
            pitch, pivot = gait["strike"] * (1 - smooth(0, strike, at)), HEEL_Z
        else:
            pitch, pivot = -gait["push"] * max(0.0, (at - rise) / (stance - rise)) ** 1.6, BALL_Z
        a = math.radians(pitch)
        return (ANKLE.y * math.cos(a) + pivot * math.sin(a),
                flat + pivot + ANKLE.y * math.sin(a) - pivot * math.cos(a), pitch)

    if q < stance:
        return standing(q)
    t = (q - stance) / (1 - stance)
    (y0, z0, pitch0), (y1, z1, pitch1) = standing(stance), standing(0.0)
    speed = stride * (1 - stance) * 0.7
    h = (2 * t**3 - 3 * t**2 + 1, t**3 - 2 * t**2 + t, -2 * t**3 + 3 * t**2, t**3 - t**2)
    z = h[0] * z0 + h[1] * speed + h[2] * z1 + h[3] * speed
    y = y0 + (y1 - y0) * smooth(0, 1, t) + gait["lift"] * math.sin(math.pi * t ** 0.8)
    return y, z, pitch0 + (pitch1 - pitch0) * smooth(0, 0.85, t)


def aim(rest_from, to_from, to_to, hinge=Vector((1, 0, 0))):
    """The movement of a vertical bone whose ends go to two points. hinge is the axis of the
    knee: it points to the right of the figure as long as the knee points ahead."""
    y = (to_from - to_to).normalized()
    x = (hinge - y * hinge.dot(y)).normalized()
    turn = Matrix((x, y, x.cross(y))).transposed().to_4x4()
    return Matrix.Translation(to_from) @ turn @ Matrix.Translation(-rest_from), turn


def soft_max(a, b, k=6.0):
    return 0.5 * (a + b + math.sqrt((a - b) ** 2 + k * k))


def angle_ahead(top, low):
    """How far a limb hangs forward from straight down, in degrees."""
    return math.degrees(math.atan2(top.z - low.z, top.y - low.y))


def bend_leg(moves, key, ankle, foot_turn, ahead):
    """Puts the ankle to a place; the knee points in the direction ahead. Returns the angles of
    the thigh, the shin and the whole leg from straight down."""
    side = SIDES[key]
    hip = moves["pelvis"] @ mirrored(HIP, side)
    line = ankle - hip
    reach = min(line.length, (THIGH + SHIN) * 0.9995)
    along = (THIGH**2 - SHIN**2 + reach**2) / (2 * reach)
    out = math.sqrt(max(THIGH**2 - along**2, 0.0))
    down = line.normalized()
    ahead = (ahead - down * ahead.dot(down)).normalized()
    knee = hip + down * along + ahead * out
    hinge = down.cross(ahead)
    moves[f"thigh_{key}"], _ = aim(mirrored(HIP, side), hip, knee, hinge)
    moves[f"shin_{key}"], _ = aim(mirrored(KNEE, side), knee, ankle, hinge)
    moves[f"foot_{key}"] = Matrix.Translation(ankle) @ foot_turn @ Matrix.Translation(-mirrored(ANKLE, side))
    return angle_ahead(hip, knee), angle_ahead(knee, ankle), angle_ahead(hip, ankle)


def frame(along, hinge):
    y = along.normalized()
    x = (hinge - y * hinge.dot(y)).normalized()
    return Matrix((x, y, x.cross(y))).transposed().to_4x4()


def bend_arm(moves, key, wrist, elbow_to, twist=0.0):
    """Puts the wrist to a place; the elbow points in the direction elbow_to. With twist 0 the
    thumb is on the upper side of a raised forearm; with 90 the palm looks down, with -90 up."""
    side = SIDES[key]
    rest_shoulder, rest_elbow, rest_wrist = (mirrored(v, side) for v in (SHOULDER, ELBOW, WRIST))
    shoulder = moves["chest"] @ rest_shoulder
    line = wrist - shoulder
    reach = min(max(line.length, 0.12), (UPPER_ARM + FOREARM) * 0.998)
    along = (UPPER_ARM**2 - FOREARM**2 + reach**2) / (2 * reach)
    out = math.sqrt(max(UPPER_ARM**2 - along**2, 0.0))
    down = line.normalized()
    away = (elbow_to - down * elbow_to.dot(down)).normalized()
    elbow = shoulder + down * along + away * out
    wrist = shoulder + down * reach
    # The axis of the elbow points to the right of the figure when the hand is in front.
    hinge = (elbow - shoulder).cross(wrist - elbow).normalized()
    x = Vector((1, 0, 0))
    for bone, rest_from, rest_to, start, end, turned in (
            ("upper_arm", rest_shoulder, rest_elbow, shoulder, elbow, 0.0),
            ("forearm", rest_elbow, rest_wrist, elbow, wrist, -twist * side)):
        about_itself = Matrix.Rotation(math.radians(turned), 4, end - start)
        turn = about_itself @ frame(end - start, hinge) @ frame(rest_to - rest_from, x).inverted()
        moves[f"{bone}_{key}"] = Matrix.Translation(start) @ turn @ Matrix.Translation(-rest_from)


def finish_hands(moves, shown, grips=None):
    """The hands with their fingers, and the things in them. grips: the bend of the wrist and of the
    fingers for a side. shown gives the size of what the clip needs."""
    for key, side in SIDES.items():
        wrist, curl = (grips or {}).get(key, LOOSE)
        moves[f"hand_{key}"] = about(moves[f"forearm_{key}"], mirrored(WRIST, side), rotation(z=-wrist * side))
        moves[f"fingers_{key}"] = about(moves[f"hand_{key}"], mirrored(KNUCKLES, side), rotation(z=-curl * side))
    for bone, hand, pivot, upright in (("ware", "hand_r", WARE, False), ("bowl", "hand_l", GRIP, True),
                                       ("lantern", "hand_l", GRIP, True)):
        place = Matrix.Translation(moves[hand] @ pivot) if upright else moves[hand] @ Matrix.Translation(pivot)
        size = 1.0 if bone == "lantern" else shown.get(bone, 0.001)
        moves[bone] = place @ Matrix.Scale(size, 4) @ Matrix.Translation(-pivot)


def drape(moves, key, front, back, hem_front, hem_back, flat=0.0, yaw=0.0, hem_flat=(0.0, 0.0)):
    """Long clothes below the waist, by the angles of their four halves. flat and hem_flat pull
    the cloth toward the legs: it lies on them when somebody sits or kneels. hem_flat is for the front
    and the back."""
    pivot, knee = mirrored(SKIRT, SIDES[key]), mirrored(HEM, SIDES[key])
    for part, angle, hem, inward, pressed in (("front", front, hem_front, 1, hem_flat[0]), ("back", back, hem_back, -1, hem_flat[1])):
        pull = Matrix.Translation((0, 0, inward * flat))
        skirt = (Matrix.Translation(moves["pelvis"] @ pivot) @ rotation(x=angle, y=yaw) @ pull
                 @ Matrix.Translation(-pivot))
        moves[f"skirt_{part}_{key}"] = skirt
        moves[f"hem_{part}_{key}"] = (skirt if hem is None else
                                      Matrix.Translation(skirt @ knee) @ rotation(x=hem, y=yaw)
                                      @ Matrix.Translation((0, 0, inward * pressed)) @ Matrix.Translation(-knee))


def gait_pose(p, gait):
    """Movement of every bone from its rest place at phase p. Phase 0 is the moment the left
    heel lands. arms(moves, p) replaces the swinging arms, or one of them."""
    wave, turn = 2 * math.pi * p, gait["turn"]
    feet = {key: foot_path((p + shift) % 1.0, gait) for key, shift in (("l", 0.0), ("r", 0.5))}
    moves = {}
    height = -gait["drop"] - gait["bob"] * math.cos(2 * wave - 0.6)
    pelvis_turn = rotation(x=-gait["lean"] * 0.4, y=-turn * math.cos(wave), z=-gait["tilt"] * math.sin(wave))
    shift = Vector((-gait["sway"] * math.sin(wave), height, 0))
    for _ in range(4):
        moves["pelvis"] = about(Matrix.Translation(shift), PELVIS, pelvis_turn)
        for key, side in SIDES.items():
            hip = moves["pelvis"] @ mirrored(HIP, side)
            dy, dz = hip.y - feet[key][0], hip.z - feet[key][1]
            longest = (THIGH + SHIN) * 0.9985
            excess = math.sqrt(dy * dy + dz * dz) - longest
            if excess > 0:
                shift.y -= excess * 1.05
    chest_yaw = turn * 1.7 * math.cos(wave)
    breath = gait.get("breath", 0.0) * math.sin(wave)
    moves["spine"] = about(moves["pelvis"], SPINE,
                           rotation(x=-gait["lean"] * 0.4, y=chest_yaw * 0.5, z=gait["tilt"] * 0.6 * math.sin(wave)))
    moves["chest"] = about(moves["spine"], CHEST,
                           rotation(x=-gait["lean"] * 0.5 + breath, y=chest_yaw * 0.6, z=gait["tilt"] * 0.4 * math.sin(wave)))
    look = gait.get("look", 0.0) * math.sin(wave)
    moves["head"] = about(moves["chest"], NECK, rotation(x=gait["lean"] * 0.7 - gait["nod"], y=-0.6 * turn * math.cos(wave) + look))
    for key, side in SIDES.items():
        leg_wave = wave if key == "l" else wave + math.pi
        ankle_y, ankle_z, pitch = feet[key]
        hip = moves["pelvis"] @ mirrored(HIP, side)
        ankle = Vector((ANKLE.x * side * gait["track"], ankle_y, ankle_z))
        ahead = Vector((0.06 * side, 0, -1))
        thigh_angle, _, leg_angle = bend_leg(moves, key, ankle, rotation(x=pitch), ahead)
        front = (soft_max(soft_max(thigh_angle * 0.8, leg_angle, 3.0), 0.0) - 3.0) * 0.9
        back = -(soft_max(-leg_angle, 0.0) - 3.0) * 0.78
        drape(moves, key, front, back, None, None, yaw=-turn * 0.5 * math.cos(wave))
        swing = -gait["arm"] * math.cos(leg_wave - 0.15) + gait["arm_rest"]
        bend = gait["elbow"] + gait["arm"] * 0.45 * (1 - math.cos(leg_wave - 0.4))
        moves[f"upper_arm_{key}"] = about(moves["chest"], mirrored(SHOULDER, side), rotation(x=swing, z=1.5 * side))
        moves[f"forearm_{key}"] = about(moves[f"upper_arm_{key}"], mirrored(ELBOW, side), rotation(x=bend))
    if "arms" in gait:
        gait["arms"](moves, p)
    finish_hands(moves, {}, gait.get("grips"))
    return moves


def backwards(p, gait):
    """The same steps the other way round: the toes land first and the heel leaves last. The
    left foot stands flat at the same phases as in the other clips, see FigureModel."""
    return gait_pose((0.48 - p) % 1.0, gait)


# --- Poses from the places of hands and feet --------------------------------------------

def wave(p, times=1, shift=0.0):
    return math.sin(TAU * (p * times + shift))


def through(p, keys):
    """Goes from one value to the next and rests at none longer than its keys say. keys are
    pairs of phase and value; after the last one comes the first again."""
    keys = [(t, Vector(v) if isinstance(v, (tuple, Vector)) else v) for t, v in keys]
    keys = [(keys[-1][0] - 1.0, keys[-1][1]), *keys, (keys[0][0] + 1.0, keys[0][1])]
    for (t0, v0), (t1, v1) in zip(keys, keys[1:]):
        if t0 <= p < t1:
            return v0 + (v1 - v0) * smooth(t0, t1, p)
    raise ValueError(p)


def pose(p, *, hips=(0, 0, 0), pelvis=(0, 0, 0), spine=(0, 0, 0), chest=(0, 0, 0), head=(0, 0, 0),
         feet, knees=None, hands, things=None, seat=0.0, kneels=None):
    """hips moves the pelvis from its rest place. pelvis, spine, chest and head turn in degrees,
    as in rotation(). feet: the ankle and the turn of the foot. knees: where a knee points.
    hands: the wrist, where the elbow points, the twist of the palm, and a grip as for finish_hands()."""
    moves = {"pelvis": about(Matrix.Translation(Vector(hips)), PELVIS, rotation(*pelvis))}
    moves["spine"] = about(moves["pelvis"], SPINE, rotation(*spine))
    breath = 0.8 * wave(p, 2)
    moves["chest"] = about(moves["spine"], CHEST, rotation(chest[0] + breath, *chest[1:]))
    moves["head"] = about(moves["chest"], NECK, rotation(head[0] - 0.7 * breath, *head[1:]))
    hangs = {}
    for key, side in SIDES.items():
        ankle, foot_turn = feet[key]
        ahead = Vector((knees or {}).get(key, (0.12 * side, 0, -1)))
        thigh, shin, leg = bend_leg(moves, key, Vector(ankle), rotation(*foot_turn), ahead)
        raised = smooth(25, 70, thigh)
        front = (soft_max(soft_max(thigh * 0.8, leg, 3.0), 0.0) - 3.0) * 0.9
        front += (thigh - 2.0 - front) * raised
        back = -(soft_max(-leg, 0.0) - 3.0) * 0.78
        back += (thigh * 0.97 - back) * seat
        hem_front = front + (max(shin, 0.0) + 2.0 - front) * raised
        hem_back = back + (min(shin, 0.0) - back) * seat
        if key == kneels:
            hem_front, hem_back = shin, shin + 18
        hangs[key] = [front, back, hem_front, hem_back, (0.03 if kneels else 0.085) * raised]
        wrist, elbow_to, twist = hands[key][:3]
        bend_arm(moves, key, Vector(wrist), Vector(elbow_to), twist)
    if kneels:
        # Behind them the cloth lies on the ground on both sides.
        for key in SIDES:
            hangs[key][1], hangs[key][3] = hangs[kneels][1], hangs[kneels][3]
    for key, how in hangs.items():
        drape(moves, key, *how, hem_flat=(0.19 if key == kneels else 0.0, 0.19 if kneels else 0.0))
    finish_hands(moves, things or {}, {key: hand[3] for key, hand in hands.items() if len(hand) > 3})
    return moves


def feet_at(left, right, spread=0.10):
    """Both feet flat on the ground, turned out a little; left and right are their z."""
    return {"l": ((-spread, ANKLE.y, left), (0, 8, 0)), "r": ((spread, ANKLE.y, right), (0, -8, 0))}


# A seat 0.42 m high whose middle is 0.42 m behind the feet.
SEATED = dict(hips=(0, -0.385, 0.42), seat=1.0, feet=feet_at(0.03, -0.03, 0.12))


def sit(p):
    turn = through(p, [(0.05, 0), (0.18, 14), (0.42, 12), (0.55, -10), (0.80, -12), (0.92, 0)])
    lap = 0.006 * wave(p, 2)
    return pose(p, **SEATED, pelvis=(6, 0, 0), spine=(-10, 0, 0.8 * wave(p)), chest=(-9, turn * 0.15, 0),
                head=(6, turn, 0),
                hands={"l": ((-0.13, 0.70 + lap, 0.15), (-0.7, -0.3, 0.5), 70, (4, -8)),
                       "r": ((0.11, 0.70 + lap, 0.12), (0.7, -0.3, 0.5), 70, (4, -4))})


# Whoever hides sits on a crate as high as any other seat, bent over the knees.
HUDDLED = dict(hips=(0, -0.385, 0.42), seat=1.0, feet={"l": ((-0.13, ANKLE.y, 0.02), (0, 12, 0)), "r": ((0.10, ANKLE.y, -0.05), (0, -14, 0))},
               knees={"l": (-0.16, 0, -1), "r": (0.20, 0, -1)})


def huddle(p):
    """Rubs the hands before the knees, looks round to both sides, listens and sniffs."""
    turn = through(p, [(0.02, 0), (0.12, 34), (0.24, 31), (0.32, -8), (0.50, -6), (0.58, -38), (0.70, -34), (0.80, 6), (0.95, 0)])
    sniff = through(p, [(0.0, 0), (0.355, 0), (0.375, 1), (0.40, 0.2), (0.42, 1), (0.45, 0.2), (0.47, 1), (0.52, 0), (0.95, 0)])
    rubs = through(p, [(0.0, 1), (0.10, 1), (0.16, 0), (0.26, 0), (0.32, 0.3), (0.50, 0), (0.60, 0), (0.70, 0), (0.78, 1), (0.95, 1)])
    # Whole turns of the hands in one round of the clip.
    slide, lap = 0.030 * wave(p, 16) * rubs, 0.006 * wave(p, 2)
    duck = 4.0 * abs(turn) / 38.0
    return pose(p, **HUDDLED, pelvis=(-6, turn * 0.06, 0), spine=(-19 - duck * 0.5, turn * 0.10, 0), chest=(-20 + 3 * sniff - duck * 0.5, turn * 0.14, 0),
                head=(34 + 9 * sniff - duck, turn * 0.80, 5 * wave(p, 1, 0.3)),
                hands={"l": ((-0.040, 0.715 + lap + slide, -0.045 - 0.5 * slide), (-1.0, -0.75, 0.35), 25, (4, 4)),
                       "r": ((0.040, 0.720 + lap - slide, -0.050 + 0.5 * slide), (1.0, -0.75, 0.35), 25, (4, 4))})


def huddle_talk(p):
    """Leans forward, beckons with one hand and holds the other one beside the mouth."""
    beckon = through(p, [(0.0, 0), (0.05, 1), (0.10, 0), (0.15, 1), (0.20, 0), (0.25, 1), (0.31, 0), (0.62, 0), (0.67, 1), (0.72, 0), (0.95, 0)])
    out = through(p, [(0.0, 1), (0.30, 1), (0.42, 0), (0.55, 0), (0.62, 1), (0.74, 1), (0.86, 0.5), (0.95, 1)])
    hush = through(p, [(0.0, 0.6), (0.30, 1), (0.44, 1), (0.58, 0.2), (0.80, 0), (0.95, 0.6)])
    glance = through(p, [(0.0, 0), (0.42, 0), (0.48, 24), (0.54, 22), (0.60, 0), (0.80, 0), (0.86, -20), (0.91, -18), (0.97, 0)])
    nod = 2.6 * wave(p, 5) + 1.4 * wave(p, 8, 0.2)
    moves = pose(p, **HUDDLED, pelvis=(-9, 0, 0), spine=(-20 - 2 * out, 3 * out, 0), chest=(-18 - 3 * out, 5 * out, 2 * wave(p)),
                 head=(35 + nod, glance, 6 * wave(p, 1, 0.15)),
                 hands={"l": ((-0.10, 0.78, -0.12), (-1.0, -0.4, 0.3), 30, (4, 6)),
                        "r": (Vector((0.13, 0.80, -0.14)).lerp(Vector((0.20, 1.00, -0.24)), out), (0.9, -0.8, 0.3), -60, (0, 8 + 46 * beckon))})
    cheek = moves["head"] @ Vector((-0.105, 1.500, -0.150))
    lap = moves["chest"] @ Vector((-0.10, 1.10, -0.30))
    bend_arm(moves, "l", lap.lerp(cheek, hush), Vector((-0.8, -0.9, 0.2)), 40 * (1 - hush) - 20 * hush)
    finish_hands(moves, {}, {"l": (0.0, -10.0 * hush), "r": (0.0, 8 + 46 * beckon)})
    return moves


def eat(p):
    mouth = (0.105, 0.985, 0.120)
    bowl = (0.10, 0.90, 0.02)
    right = through(p, [(0.0, bowl), (0.07, (0.09, 0.875, 0.02)), (0.13, bowl), (0.25, mouth), (0.33, mouth),
                        (0.45, (0.13, 0.86, 0.06)), (0.72, (0.13, 0.85, 0.06)), (0.88, bowl)])
    bites = through(p, [(0.0, 0), (0.13, 0), (0.25, 1), (0.33, 1), (0.45, 0.1), (0.8, 0)])
    chews = 1.5 * wave(p, 9) * (1 - bites) if 0.35 < p < 0.8 else 0.0
    look = through(p, [(0.0, 0), (0.45, 0), (0.55, 9), (0.70, 8), (0.82, 0)])
    return pose(p, **SEATED, pelvis=(2, 0, 0), spine=(-12, 0, 0), chest=(-12 - 3 * bites, 0, 0),
                head=(-6 - 3 * bites + chews + look * 0.7, look, 0),
                hands={"l": ((-0.10, 0.86, 0.02), (-0.8, -0.8, 0.3), -20, (0, 26)),
                       "r": (right, (0.7 + 0.3 * bites, -1.0 + 0.55 * bites, 0.2), 70 - 30 * bites, (6, 34))},
                things={"bowl": 1.0, "ware": 0.5})


def work_table(p):
    """Cuts three times, turns the thing over, and wipes the rest away."""
    cut = through(p, [(0.0, 0), (0.06, 1), (0.12, 0), (0.18, 1), (0.24, 0), (0.30, 1), (0.36, 0), (0.62, 0)])
    aside = through(p, [(0.0, 0), (0.38, 0), (0.50, 1), (0.66, 1), (0.80, 0)])
    lift = through(p, [(0.36, 0), (0.46, 1), (0.54, 0), (0.62, 0), (0.70, 0.7), (0.80, 0)])
    look = through(p, [(0.0, 0), (0.5, 0), (0.60, 1), (0.72, 1), (0.84, 0)])
    return pose(p, hips=(0.012 * wave(p), -0.018, 0.03), pelvis=(-5, 0, 0), spine=(-9, 0, 0),
                chest=(-10 - 2 * cut, -4 * aside, 0), head=(-19 + 13 * look, 14 * look, 0),
                feet=feet_at(-0.05, 0.05, 0.12),
                hands={"l": ((-0.10 + 0.03 * lift, 0.965 + 0.05 * lift, -0.36), (-0.8, -0.5, 0.4), 65, (8, 22 + 20 * lift)),
                       "r": ((0.11 - 0.10 * aside, 0.975 - 0.03 * cut + 0.07 * lift, -0.33 - 0.07 * cut),
                             (0.8, -0.4, 0.5), 40, (0, 50 - 30 * aside))})


def work_low(p):
    """On one knee, with both hands at a net or a plank on the ground."""
    pull = through(p, [(0.0, 0), (0.12, 1), (0.22, 0), (0.34, 1), (0.44, 0), (0.60, 0), (0.95, 0)])
    reach = through(p, [(0.0, 0), (0.44, 0), (0.58, 1), (0.74, 1), (0.90, 0)])
    look = through(p, [(0.0, 0), (0.70, 0), (0.80, 1), (0.88, 1), (0.97, 0)])
    return pose(p, hips=(-0.02, -0.425, 0.05), pelvis=(-12, 0, 0), spine=(-15, 0, 0),
                chest=(-17 - 4 * reach + 2 * pull, 6 * reach, 0), head=(-10 + 14 * look, 16 * look, 0),
                feet={"l": ((-0.13, ANKLE.y, -0.33), (0, 8, 0)), "r": ((0.11, 0.182, 0.44), (-54, 0, 0))},
                knees={"l": (-0.10, 0, -1), "r": (0.1, -1, -0.3)}, kneels="r",
                hands={"l": ((-0.13 - 0.10 * reach, 0.30, -0.50 - 0.05 * reach), (-0.8, 0.0, 0.5), 50, (0, 30)),
                       "r": ((0.10 + 0.05 * pull, 0.29 + 0.10 * pull, -0.50 + 0.07 * pull), (0.9, 0.1, 0.4), 30, (0, 46))})


def trade(p):
    """Holds something out on the palm, points at it, and waits."""
    offer = through(p, [(0.0, 0), (0.12, 1), (0.34, 1), (0.46, 0), (0.95, 0)])
    point = through(p, [(0.0, 0), (0.10, 0), (0.20, 1), (0.24, 0.7), (0.28, 1), (0.40, 0), (0.95, 0)])
    look = through(p, [(0.0, 0), (0.46, 0), (0.56, 1), (0.70, 1), (0.82, -0.7), (0.92, -0.7)])
    left = Vector((-0.17, 1.01, -0.16)).lerp(Vector((-0.02, 1.20, -0.34)), point)
    return pose(p, hips=(0.022 * wave(p, 1, 0.1), -0.014, 0.0), pelvis=(-1, 0, 1.4 * wave(p, 1, 0.1)),
                spine=(-3 - 3 * offer, 0, 0), chest=(-3 - 3 * offer, 6 * offer, 0),
                head=(-3 - 6 * offer * (1 - point * 0.3) + 2 * wave(p, 3) * point, 20 * look - 4 * offer, 0),
                feet=feet_at(0.03, -0.05, 0.11),
                hands={"l": (left, (-0.7, -0.6, 0.4), 15 + 30 * point, (0, 16 - 30 * point)),
                       "r": (Vector((0.20, 1.08, -0.27)).lerp(Vector((0.17, 1.17, -0.42)), offer), (0.6, -0.8, 0.3), -78, (-6, 4))},
                things={"ware": 1.0})


def talk(p):
    rest_l, rest_r = (-0.17, 1.02, -0.17), (0.17, 1.00, -0.19)
    right = through(p, [(0.0, rest_r), (0.08, (0.25, 1.17, -0.34)), (0.13, (0.27, 1.10, -0.36)), (0.18, (0.26, 1.18, -0.35)),
                        (0.24, (0.28, 1.10, -0.35)), (0.36, rest_r), (0.58, rest_r), (0.67, (0.30, 1.14, -0.28)),
                        (0.78, (0.33, 1.12, -0.28)), (0.90, rest_r)])
    left = through(p, [(0.0, rest_l), (0.36, rest_l), (0.45, (-0.20, 1.22, -0.33)), (0.50, (-0.18, 1.14, -0.36)),
                       (0.56, (-0.24, 1.20, -0.33)), (0.67, (-0.31, 1.14, -0.28)), (0.78, (-0.34, 1.12, -0.28)), (0.90, rest_l)])
    palm = through(p, [(0.0, 20), (0.08, -30), (0.24, -45), (0.36, 20), (0.58, 20), (0.67, -65), (0.78, -65), (0.90, 20)])
    palm_l = through(p, [(0.0, 20), (0.36, 20), (0.45, 30), (0.56, 10), (0.67, -65), (0.78, -65), (0.90, 20)])
    shrug = through(p, [(0.0, 0), (0.60, 0), (0.70, 1), (0.78, 1), (0.88, 0)])
    nod = 3.0 * wave(p, 4) + 1.5 * wave(p, 7, 0.2)
    return pose(p, hips=(0.03 * wave(p, 1, 0.05), -0.016, 0), pelvis=(-1, 3 * wave(p), 1.8 * wave(p, 1, 0.05)),
                spine=(-3, 2 * wave(p), 0), chest=(-4 + 3 * shrug, 5 * wave(p, 1, 0.1), 0),
                head=(-2 + nod + 3 * shrug, -7 * wave(p, 1, 0.1), 6 * shrug),
                feet=feet_at(-0.05, 0.04, 0.11),
                hands={"l": (left, (-0.6, -0.8, 0.35), palm_l, (0, 10 - 0.25 * abs(palm_l - 20))),
                       "r": (right, (0.6, -0.8, 0.35), palm, (0, 10 - 0.25 * abs(palm - 20)))})


def look(p):
    """Leans over a rail, or over the edge of a quay, with the eyes on the water."""
    turn = through(p, [(0.0, 0), (0.10, 0), (0.28, 13), (0.45, 13), (0.65, -12), (0.82, -12), (0.95, 0)])
    lean = wave(p, 1, 0.2)
    return pose(p, hips=(0.012 * wave(p), -0.022, 0.05), pelvis=(-7 - lean, 0, 0), spine=(-9, 0, 0),
                chest=(-10 - lean, turn * 0.2, 0),
                head=(-20 + 2 * lean, turn, 0), feet=feet_at(-0.02, 0.06, 0.10),
                hands={"l": ((-0.10, 1.025, -0.285), (-0.8, -0.45, 0.35), 60, (6, 34)),
                       "r": ((0.08, 1.035, -0.30), (0.8, -0.45, 0.35), 55, (6, 30))})


OPEN_HANDS = {"l": (-18.0, -18.0), "r": (-18.0, -18.0)}


def raised_hands(moves, p, sway=0.0):
    """Both palms toward somebody ahead."""
    for key, side in SIDES.items():
        middle = moves["chest"] @ Vector((0.27 * side, 1.37, -0.25))
        bend_arm(moves, key, middle + Vector((0, 0.012 * wave(p, 2) + sway * side, 0)), Vector((0.45 * side, -1, 0.15)), 70)


def hold_off(p):
    turn = 6 * wave(p)
    moves = pose(p, hips=(0.01 * wave(p), -0.035, 0.03), pelvis=(1, 0, 0), spine=(2, 0, 0), chest=(1, 0, 0), head=(-4, turn, 0),
                 feet=feet_at(-0.09, 0.08, 0.11),
                 hands={key: ((0.2 * side, 1.0, -0.2), (side, -1, 0.3), 0) for key, side in SIDES.items()})
    raised_hands(moves, p)
    finish_hands(moves, {}, OPEN_HANDS)
    return moves


def reaching_arm(moves, p, beckon=0.0):
    """The right arm goes out to somebody ahead, up to the shoulder blade of that person."""
    hand = moves["chest"] @ Vector((0.16, 1.30, -0.47))
    bend_arm(moves, "r", hand + Vector((0, 0.05 * beckon, 0.09 * beckon)), Vector((0.5, -1, 0.1)), 20 - 40 * beckon)


def reach_out(p):
    beckon = through(p, [(0.0, 0), (0.15, 1), (0.28, 0), (0.42, 1), (0.55, 0), (0.95, 0)])
    moves = pose(p, hips=(0.0, -0.045, -0.05), pelvis=(-6, 6, 0), spine=(-7, 4, 0), chest=(-6 + 2 * beckon, 6, 0),
                 head=(4 + 3 * beckon, -14, 0), feet=feet_at(0.20, -0.24, 0.10),
                 hands={"l": ((-0.30, 1.00, 0.02), (-0.5, -0.6, 0.6), 20), "r": ((0.2, 1.0, -0.2), (1, -1, 0.3), 0)})
    reaching_arm(moves, p, beckon)
    finish_hands(moves, {}, {"r": (0.0, -14.0 + 40.0 * beckon)})
    return moves


# Two rungs, which are 0.28 m apart along every ladder and steep stair of the hall.
CLIMB_STRIDE = 0.56
# Whoever climbs is moved along a line this far in front of the rungs, see Rungs.STAND_OFF_M.
STAND_OFF = 0.42


def climb(p, slope):
    """Hands and feet go up a ladder by turns, each two rungs at a time. slope: metres ahead
    for every metre up."""
    stance = 0.62

    def grip(q, top, lift):
        """Height above the feet of the figure and distance from the ladder."""
        low = top - CLIMB_STRIDE * stance * up
        if q < stance:
            return top - CLIMB_STRIDE * q * up, 0.0
        t = (q - stance) / (1 - stance)
        return low + (top - low) * smooth(0, 0.92, t), lift * math.sin(math.pi * t)

    up = 1 / math.sqrt(1 + slope * slope)
    at = lambda y: -(STAND_OFF + slope * y)
    sway = wave(p)
    moves = {"pelvis": about(Matrix.Translation((-0.022 * sway, -0.03, -0.07 - 0.75 * slope)), PELVIS,
                             rotation(-5 - 16 * slope, 5 * math.cos(TAU * p), -3 * sway))}
    moves["spine"] = about(moves["pelvis"], SPINE, rotation(-3 - 9 * slope, 0, 2 * sway))
    moves["chest"] = about(moves["spine"], CHEST, rotation(-3 - 12 * slope, -5 * math.cos(TAU * p), 2 * sway))
    moves["head"] = about(moves["chest"], NECK, rotation(12 + 10 * slope, -2 * sway, 0))
    for key, side in SIDES.items():
        y, off = grip((p + (0.0 if key == "l" else 0.5)) % 1.0, 0.30, 0.09)
        pitch = -10 - 90 * off
        ankle = Vector((0.095 * side, y + ANKLE.y + 0.02, at(y) - BALL_Z - 0.01 + off))
        thigh, shin, leg = bend_leg(moves, key, ankle, rotation(pitch, -6 * side), Vector((0.35 * side, 0, -1)))
        raised = smooth(25, 70, thigh)
        front = (soft_max(soft_max(thigh * 0.8, leg, 3.0), 0.0) - 3.0) * 0.9
        front += (thigh - 2.0 - front) * raised
        back = -(soft_max(-leg, 0.0) - 3.0) * 0.78 + 0.25 * max(thigh, 0.0) * raised
        drape(moves, key, front, back, front * (1 - raised), back * 0.5, 0.02 * raised)
        # The hand goes with the foot of the other side.
        y, off = grip((p + (0.5 if key == "l" else 0.0)) % 1.0, 1.58 - 0.3 * slope, 0.07)
        bend_arm(moves, key, Vector((0.19 * side, y - 0.09, at(y) + 0.10 + off)), Vector((0.6 * side, -1, 0.35)), 35)
    finish_hands(moves, {}, {"l": GRASP, "r": GRASP})
    return moves


# --- Hnat with the raised lantern, after the silence -------------------------------------


# Where the left wrist holds the lantern, as the chest at rest sees it: raised beside the face, and
# before the shoulder. The upper arm stays below the shoulder, or it would draw the cape into the coat.
LANTERN_UP, LANTERN_LOW = Vector((-0.31, 1.48, -0.24)), Vector((-0.30, 1.21, -0.33))


def hold_lantern(moves, lift):
    """The left hand holds the ring of the lantern: up with lift 1, before the shoulder with 0."""
    bend_arm(moves, "l", moves["chest"] @ LANTERN_LOW.lerp(LANTERN_UP, lift), Vector((-0.8 + 0.3 * lift, -1.0, 0.25)), 10)


def with_lantern(p, lift, right, right_elbow, palm, curl, **body):
    """A pose on both feet with the lantern in the left hand. The right hand is given as the chest at rest
    sees it."""
    moves = pose(p, **body, hands={"l": ((-0.3, 1.2, -0.3), (-1, -0.6, 0.3), 0), "r": ((0.2, 1.2, -0.3), (1, -0.8, 0.3), 0)})
    hold_lantern(moves, lift)
    bend_arm(moves, "r", moves["chest"] @ right, right_elbow, palm)
    finish_hands(moves, {}, {"l": GRASP, "r": (0.0, curl)})
    return moves


def shine_call(p):
    """Leans forward with the lantern up and calls through the hollow hand."""
    push = through(p, [(0.0, 0), (0.12, 1), (0.40, 0.7), (0.50, 0), (0.62, 1), (0.85, 0.8), (0.95, 0)])
    turn = 5 * wave(p, 1, 0.1)
    moves = with_lantern(p, 1.0, Vector((0.13, 1.40, -0.20)), Vector((0.25, -1.0, 0.1)), 0, 14,
                         hips=(0.012 * wave(p), -0.035, -0.02 - 0.02 * push), pelvis=(-4 - 2 * push, 0, 0), spine=(-3 - 3 * push, turn * 0.3, 0),
                         chest=(-2 - 4 * push, turn * 0.5, 1.5 * wave(p)), head=(8 + 6 * push, turn, 0), feet=feet_at(-0.16, 0.13, 0.12))
    beside_mouth = moves["head"] @ Vector((0.115, 1.415, -0.165))
    bend_arm(moves, "r", beside_mouth, Vector((0.25, -1.0, 0.1)), -8)
    finish_hands(moves, {}, {"l": GRASP, "r": (6.0, 14.0)})
    return moves


def shine_wave(p):
    """Holds the lantern up, looks for her, and beckons with the whole arm. Then the hand shows the place
    right before him."""
    out, back, here = Vector((0.36, 1.38, -0.38)), Vector((0.24, 1.30, -0.22)), Vector((0.26, 1.02, -0.42))
    right = through(p, [(0.0, out), (0.10, back), (0.21, out), (0.31, back), (0.42, out), (0.56, here), (0.63, here + Vector((0, 0.09, -0.02))),
                        (0.70, here), (0.80, here + Vector((0, 0.04, 0))), (0.93, out)])
    curl = through(p, [(0.0, -14), (0.10, 42), (0.21, -14), (0.31, 42), (0.42, -14), (0.56, 4), (0.80, 4), (0.93, -14)])
    palm = through(p, [(0.0, -20), (0.42, -20), (0.56, 80), (0.80, 80), (0.93, -20)])
    bow = through(p, [(0.0, 0), (0.42, 0), (0.56, 1), (0.80, 1), (0.93, 0)])
    turn = 7 * wave(p, 1, 0.15)
    return with_lantern(p, 1.0, right, Vector((0.6, -1.0, 0.2)), palm, curl,
                        hips=(0.015 * wave(p, 1, 0.1), -0.030, -0.01 - 0.02 * bow), pelvis=(-3 - 3 * bow, 0, 0), spine=(-3 - 4 * bow, turn * 0.3, 0),
                        chest=(-3 - 4 * bow, turn * 0.4, 0), head=(4 + 7 * bow, turn, 0), feet=feet_at(-0.14, 0.11, 0.12))


# Between two words, and where pull_out() begins and ends: the right hand, and the lift of the lantern.
SHINE_REST, SHINE_LIFT = Vector((0.20, 1.02, -0.22)), 0.25


def shine_talk(p):
    """Asks with the open palm, and shows the water beside them twice."""
    open_, water = Vector((0.31, 1.15, -0.33)), Vector((0.42, 1.06, -0.26))
    gesture = through(p, [(0.0, SHINE_REST), (0.09, open_), (0.15, open_ - Vector((0, 0.05, 0))), (0.21, open_), (0.33, SHINE_REST), (0.45, water),
                          (0.51, water + Vector((0, 0.05, 0))), (0.57, water), (0.70, open_), (0.82, open_ - Vector((0, 0.04, 0))), (0.94, SHINE_REST)])
    palm = through(p, [(0.0, 20), (0.09, -62), (0.21, -62), (0.33, 10), (0.45, 30), (0.57, 30), (0.70, -70), (0.82, -70), (0.94, 20)])
    ask = through(p, [(0.0, 0), (0.60, 0), (0.70, 1), (0.84, 1), (0.95, 0)])
    nod = 2.6 * wave(p, 4) + 1.4 * wave(p, 7, 0.2)
    return with_lantern(p, SHINE_LIFT + 0.03 * wave(p, 2), gesture, Vector((0.7, -0.9, 0.35)), palm, 8.0 - 0.12 * abs(palm),
                        hips=(0.016 * wave(p, 1, 0.05), -0.022, 0.0), pelvis=(-2, 0, 1.0 * wave(p, 1, 0.05)), spine=(-4 - 2 * ask, 0, 0),
                        chest=(-4 - 2 * ask, 4 * wave(p, 1, 0.1), 0), head=(2 + nod, -4 * wave(p, 1, 0.1), 5 * ask), feet=feet_at(-0.07, 0.05, 0.11))


def pull_out(p):
    """Goes down on one knee at the edge of a deck, reaches down over it, comes up with the weight of
    somebody on the arm, and lets go when they stand. It is shown once: the first and the last pose are
    those of shine_talk() between two words."""
    down = through(p, [(0.0, 0), (0.24, 1), (0.40, 1), (0.68, 0.22), (0.86, 0), (0.999, 0)])
    reach = through(p, [(0.0, 0), (0.05, 0), (0.29, 1), (0.36, 1), (0.54, 0.40), (0.72, 0), (0.999, 0)])
    pulls = through(p, [(0.0, 0), (0.33, 0), (0.46, 1), (0.62, 1), (0.78, 0), (0.999, 0)])
    # Each foot is lifted while it goes to its new place and back.
    step = math.sin(math.pi * smooth(0.0, 0.24, p)) + math.sin(math.pi * smooth(0.60, 0.88, p))
    stands = feet_at(-0.07, 0.05, 0.11)
    kneels = {"l": ((-0.15, ANKLE.y, -0.27), (0, 14, 0)), "r": ((0.12, 0.182, 0.44), (-54, 0, 0))}
    feet = {}
    for key, lifted in (("l", 0.05), ("r", 0.02)):
        (a, turn_a), (b, turn_b) = stands[key], kneels[key]
        feet[key] = (Vector(a).lerp(Vector(b), down) + Vector((0, lifted * step, 0)), tuple(u + (v - u) * down for u, v in zip(turn_a, turn_b)))
    body = dict(hips=(0.0, -0.022 - 0.418 * down, 0.05 * down + 0.09 * pulls * (1 - 0.5 * down)), pelvis=(-2 - 44 * reach + 4 * pulls, 0, 0),
                spine=(-4 - 26 * reach + 6 * pulls, -5 * reach, 0), chest=(-4 - 20 * reach + 5 * pulls, -10 * reach, 0),
                head=(2 + 52 * reach + 5 * pulls, 0, 0), feet=feet, knees={"l": (-0.12 - 0.35 * down, 0, -1), "r": (0.1, -down, -1 + 0.7 * down)},
                hands={"l": ((-0.3, 1.2, -0.3), (-1, -0.6, 0.3), 0), "r": ((0.2, 1.2, -0.3), (1, -0.8, 0.3), 0)})
    moves = pose(p, **body)
    # The coat goes over from the way it hangs to the way it lies on the ground.
    lying = pose(p, **body, kneels="r")
    for bone in moves:
        if bone.startswith(("skirt", "hem")):
            moves[bone] = moves[bone].lerp(lying[bone], smooth(0.35, 0.95, down))
    # The lantern stays up at his side and does not go down with the chest.
    held = moves["chest"] @ LANTERN_LOW.lerp(LANTERN_UP, SHINE_LIFT)
    aside = Vector((-0.45, 1.36 - 0.60 * down, -0.36))
    bend_arm(moves, "l", held.lerp(aside, smooth(0.0, 0.7, max(reach, down))), Vector((-0.8, -1.0, 0.25)), 10)
    # The hand goes to somebody below the edge, comes up with them, and lets go at the height of the belt.
    hand = Vector((0.12, 0.02, -0.62)).lerp(Vector((0.17, 0.88, -0.50)), smooth(0.36, 0.68, p))
    out = through(p, [(0.0, 0), (0.05, 0), (0.28, 1), (0.66, 1), (0.88, 0), (0.999, 0)])
    grasps = through(p, [(0.0, 0), (0.26, 0), (0.34, 1), (0.64, 1), (0.74, 0), (0.999, 0)])
    bend_arm(moves, "r", (moves["chest"] @ SHINE_REST).lerp(hand, out), Vector((0.7, -0.9 + 0.7 * out, 0.35 + 0.3 * out)), 20 - 10 * out)
    finish_hands(moves, {}, {"l": GRASP, "r": (0.0, 5.6 - 20 * out * (1 - grasps) + 42 * grasps)})
    return moves


# --- The clips --------------------------------------------------------------------------

# stride: metres walked in one cycle. reach: where the ankle lands, ahead is negative.
WALK = dict(stride=1.30, reach=-0.30, stance=0.62, strike=20, push=46, lift=0.055, drop=0.030, bob=0.017,
            sway=0.018, turn=5.0, tilt=2.5, lean=6.0, nod=2.0, arm=23, arm_rest=-1, elbow=10, track=0.75)
STROLL = dict(stride=0.90, reach=-0.215, stance=0.64, strike=13, push=33, lift=0.045, drop=0.024, bob=0.011,
              sway=0.024, turn=3.5, tilt=2.2, lean=6.5, nod=6.0, arm=13, arm_rest=2, elbow=12, track=0.85)
IDLE = dict(stride=0.0, reach=0.0, stance=1.0, strike=0, push=0, lift=0.0, drop=0.012, bob=0.0,
            sway=0.014, turn=0.0, tilt=1.2, lean=4.0, nod=4.0, arm=0, arm_rest=3, elbow=16, track=1.0,
            breath=1.0, look=9.0)
HURRY = dict(stride=1.62, reach=-0.37, stance=0.52, strike=20, push=52, lift=0.085, drop=0.045, bob=0.022,
             sway=0.012, turn=8.0, tilt=2.5, lean=13.0, nod=-2.0, arm=30, arm_rest=4, elbow=52, track=0.6,
             grips={"l": (0.0, 34.0), "r": (0.0, 34.0)})
BACK_AWAY = dict(stride=0.72, reach=-0.17, stance=0.64, strike=8, push=26, lift=0.045, drop=0.035, bob=0.008,
                 sway=0.020, turn=2.5, tilt=1.5, lean=-4.0, nod=8.0, arm=0, arm_rest=0, elbow=0, track=1.05,
                 arms=raised_hands, grips=OPEN_HANDS)
HELP = STROLL | dict(stride=1.00, reach=-0.24, lean=9.0, nod=0.0, arms=reaching_arm, grips={"r": FLAT})

# Name -> (frames, movement at a phase from 0 to 1). A clip with steps lands the left foot at
# phase 0; hold_off and reach_out show somebody who backs away or helps and stands still.
CLIPS = {
    "walk": (30, lambda p: gait_pose(p, WALK)),
    "stroll": (36, lambda p: gait_pose(p, STROLL)),
    "idle": (150, lambda p: gait_pose(p, IDLE)),
    "hurry": (22, lambda p: gait_pose(p, HURRY)),
    "back_away": (28, lambda p: backwards(p, BACK_AWAY)),
    "help": (34, lambda p: gait_pose(p, HELP)),
    "climb": (28, lambda p: climb(p, 0.33)),
    "climb_upright": (28, lambda p: climb(p, 0.0)),
    "sit": (240, sit),
    "huddle": (300, huddle),
    "huddle_talk": (210, huddle_talk),
    "eat": (150, eat),
    "work_table": (150, work_table),
    "work_low": (180, work_low),
    "trade": (210, trade),
    "talk": (210, talk),
    "look": (240, look),
    "hold_off": (120, hold_off),
    "reach_out": (120, reach_out),
    "shine_call": (120, shine_call),
    "shine_wave": (180, shine_wave),
    "shine_talk": (210, shine_talk),
    "pull_out": (108, pull_out),
}
