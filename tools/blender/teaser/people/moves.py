"""The movements of everybody in the teaser: those of the game (figures/clips.py) and the new ones. A clip
gives the movement of each bone of the usual figure at a phase from 0 to 1. write() turns them into turns
of the bones, which fit every body, and stores them in one file, see teaser/people/teaser_moves.gd.

In clips with steps the feet stand still on ground that moves back by "stride" in one round."""

import json
import math
import struct

import numpy as np
from mathutils import Matrix, Vector

from figures import clips as game
from figures.clips import (FLAT, GRASP, about, bend_arm, bend_leg, drape, finish_hands, gait_pose, pose, rotation, soft_max,
                           through, wave)
from figures.skeleton import (ANKLE, BALL_Z, CHEST, HEEL_Z, HIP, NECK, PELVIS, SHIN, SHOULDER, SIDES, SPINE, THIGH, mirrored,
                              smooth)
from teaser.people.heroine_hands import grip_table
from teaser.people.rig import NECK_LOW, RIG

TAU = 2 * math.pi


# --- Running ---------------------------------------------------------------------------------

def _through_points(keys, q):
    """A soft line through (phase, value, slope) from one key to the next."""
    for (t0, v0, s0), (t1, v1, s1) in zip(keys, keys[1:]):
        if t0 <= q <= t1:
            h = t1 - t0
            t = (q - t0) / h
            return ((2 * t**3 - 3 * t**2 + 1) * v0 + (t**3 - 2 * t**2 + t) * h * s0
                    + (-2 * t**3 + 3 * t**2) * v1 + (t**3 - t**2) * h * s1)
    return keys[-1][1]


def _slopes(keys):
    """Slopes for keys (phase, value) or (phase, value, slope): those that are not given are taken from the
    neighbours."""
    out = []
    for i, key in enumerate(keys):
        if len(key) == 3:
            out.append(key)
            continue
        before, after = keys[i - 1], keys[i + 1]
        out.append((key[0], key[1], (after[1] - before[1]) / (after[0] - before[0])))
    return out


def running_foot(q, g):
    """Height and depth of the ankle, the pitch of the foot and that of the toes in it. The foot lands at
    q = 0 and leaves the ground at g["stance"]."""
    stance, stride = g["stance"], g["stride"]
    rise, strike = 0.42 * stance, 0.16 * stance

    def standing(at):
        flat = g["reach"] + stride * at
        if at < strike:
            pitch, pivot = g["strike"] * (1 - smooth(0, strike, at)), HEEL_Z
        else:
            pitch, pivot = -g["push"] * max(0.0, (at - rise) / (stance - rise)) ** 1.5, BALL_Z
        a = math.radians(pitch)
        return (ANKLE.y * math.cos(a) + pivot * math.sin(a), flat + pivot + ANKLE.y * math.sin(a) - pivot * math.cos(a), pitch)

    if q <= stance:
        y, z, pitch = standing(q)
        return y, z, pitch, -min(pitch, 0.0)
    e = 0.002
    (y0, z0, a0), (y1, z1, a1) = standing(stance), standing(0.0)
    leaves = [(b - a) / e for a, b in zip(standing(stance - e), standing(stance))]
    lands = [(b - a) / e for a, b in zip(standing(0.0), standing(e))]
    t = lambda share: stance + (1 - stance) * share
    kick, knee = g["kick"], g["knee"]
    y = _through_points(_slopes([(stance, y0, leaves[0]), (t(0.30), kick), (t(0.55), 0.62 * kick + 0.38 * knee), (t(0.78), knee * 0.80),
                                 (1.0, y1, min(lands[0], 0.0) - 0.5)]), q)
    z = _through_points(_slopes([(stance, z0, leaves[1] * 0.6), (t(0.22), z0 + 0.06), (t(0.52), 0.08), (t(0.80), z1 - 0.03),
                                 (1.0, z1, lands[1] * 0.7)]), q)
    pitch = _through_points(_slopes([(stance, a0, leaves[2] * 0.4), (t(0.28), -88 * g.get("fold", 1.0)), (t(0.60), -34),
                                     (t(0.85), g["strike"] * 0.8), (1.0, a1, 0.0)]), q)
    return y, z, pitch, max(0.0, -pitch) * 0.5 * (1 - smooth(stance, t(0.3), q))


def run_pose(p, g, cycles=1):
    """Everybody at a phase of a clip that holds this number of rounds of the legs. Phase 0 is the moment the left
    foot lands. What is not the same in every round comes from functions of the whole phase: look (degrees to
    the left), stumble (0 to 1), arms(moves, p, round)."""
    whole, p = p, (p * cycles) % 1.0
    w = TAU * p
    look = g["look"](whole) if "look" in g else 0.0
    trip = g["stumble"](whole) if "stumble" in g else 0.0
    feet = {key: running_foot((p + shift) % 1.0, g) for key, shift in (("l", 0.0), ("r", 0.5))}
    # Highest in the middle of the flight, which is before each landing.
    flight = 0.5 * (0.5 - g["stance"])
    height = -g["drop"] + g["bob"] * math.cos(2 * (w + TAU * flight)) - 0.055 * trip
    lean = g["lean"] + 16 * trip
    turn, sway = g["turn"], g["sway"] * math.sin(w - 0.4)
    hips = Vector((-sway + 0.03 * trip * math.sin(w), height, 0))
    moves = {}
    pelvis_turn = rotation(x=-lean * 0.35 + 2.0 * math.cos(2 * w + 0.8), y=-turn * math.cos(w - 0.2), z=-g["tilt"] * math.sin(w - 0.2))
    for _ in range(5):
        moves["pelvis"] = about(Matrix.Translation(hips), PELVIS, pelvis_turn)
        for key, side in SIDES.items():
            hip = moves["pelvis"] @ mirrored(HIP, side)
            reach = math.hypot(hip.y - feet[key][0], hip.z - feet[key][1])
            excess = reach - (THIGH + SHIN) * 0.995
            if excess > 0:
                hips.y -= excess * 1.05
    back = look * 0.22
    moves["spine"] = about(moves["pelvis"], SPINE, rotation(x=-lean * 0.35, y=turn * 0.9 * math.cos(w - 0.2) + back * 0.8, z=g["tilt"] * 0.7 * math.sin(w - 0.2)))
    moves["chest"] = about(moves["spine"], CHEST, rotation(x=-lean * 0.35 + 1.5 * math.cos(2 * w), y=turn * 1.2 * math.cos(w - 0.2) + back, z=g["tilt"] * 0.5 * math.sin(w - 0.2) + 5 * trip * math.sin(w)))
    moves["head"] = about(moves["chest"], NECK, rotation(x=lean * 0.85 - g["nod"] - 2.0 * math.cos(2 * w - 0.5) - 8 * trip, y=-1.1 * turn * math.cos(w - 0.2) + look * 0.62, z=-0.06 * look))
    for key, side in SIDES.items():
        y, z, pitch, toes = feet[key]
        ankle = Vector((ANKLE.x * side * g["track"], y, z))
        thigh, shin, leg = bend_leg(moves, key, ankle, rotation(x=pitch), Vector((0.05 * side, 0, -1)))
        moves[f"toes_{key}"] = about(moves[f"foot_{key}"], Vector((ANKLE.x * side, 0.035, -0.118)), rotation(x=toes))
        # Cloth lies on the thigh that comes up, and streams behind the leg that goes back.
        front = (soft_max(soft_max(thigh * 0.92, leg, 3.0), 0.0) - 2.0) * 0.96
        rear = -(soft_max(-leg, 0.0) - 1.0) * 0.86 - g.get("stream", 9.0)
        other = w + (0.0 if key == "l" else math.pi)
        hem_front = front * 0.72 - 7.0 * math.sin(other + 0.9)
        hem_rear = rear - 9.0 - 9.0 * math.sin(other - 0.6)
        drape(moves, key, front, rear, hem_front, hem_rear, yaw=-turn * 0.5 * math.cos(w))
        swing = -g["arm"] * math.cos(other - 0.10) + g["arm_rest"]
        bend = g["elbow"] + g["arm"] * 0.45 * math.cos(other - 0.5) * -1.0
        out = g.get("arm_out", 7.0) + 26 * trip
        moves[f"upper_arm_{key}"] = about(moves["chest"], mirrored(SHOULDER, side), rotation(y=side * 6.0, z=out * side) @ rotation(x=swing + 24 * trip))
        moves[f"forearm_{key}"] = about(moves[f"upper_arm_{key}"], mirrored(game.ELBOW, side), rotation(x=bend - 14 * trip, z=-10.0 * side * (1 - trip)))
    if "arms" in g:
        g["arms"](moves, whole, p)
    finish_hands(moves, {}, g.get("grips", {"l": (0.0, 40.0), "r": (0.0, 40.0)}))
    return moves


RUN = dict(stride=2.40, reach=-0.33, stance=0.35, strike=9, push=52, kick=0.50, knee=0.27, drop=0.060, bob=0.036, sway=0.012, turn=9.0,
           tilt=3.0, lean=13.0, nod=-1.0, arm=38, arm_rest=-6, elbow=82, track=0.55)
SCARED = RUN | dict(stride=2.30, reach=-0.32, stance=0.36, kick=0.44, knee=0.25, drop=0.075, lean=19.0, nod=-3.0, arm=30, arm_rest=6, elbow=88,
                    arm_out=16.0, turn=10.0, tilt=3.6,
                    look=lambda p: through(p, [(0.0, 0), (0.22, 0), (0.31, 96), (0.42, 92), (0.50, 4), (0.70, -8), (0.92, 0)]),
                    stumble=lambda p: through(p, [(0.0, 0), (0.62, 0), (0.68, 1.0), (0.735, 0.75), (0.84, 0), (0.95, 0)]))


def hand_back(moves, p, _round):
    """She holds a child behind her by the hand: her right arm reaches back and down. The left one has the lamp."""
    sway = Vector((0.0, 0.020 * math.sin(3 * TAU * p * 2), 0.022 * math.sin(3 * TAU * p)))
    hips = moves["pelvis"].to_translation() * 0.4
    bend_arm(moves, "r", hips + Vector((0.40, 0.95, 0.32)) + sway, Vector((0.7, 0.1, 0.8)), 25)


HOLDING = RUN | dict(stride=2.06, reach=-0.30, stance=0.37, kick=0.44, drop=0.055, lean=15.0, arms=hand_back,
                     grips={"r": (0.0, 52.0), "l": (0.0, 40.0)},
                     look=lambda p: through(p, [(0.0, 0), (0.40, 0), (0.52, -48), (0.66, -46), (0.78, 0), (0.95, 0)]))


def hand_ahead(moves, p, _round):
    """The child is drawn along: the left arm goes up and ahead, to the hand that holds it."""
    sway = Vector((0.0, 0.020 * math.sin(4 * TAU * p * 2), 0.022 * math.sin(4 * TAU * p)))
    bend_arm(moves, "l", Vector((-0.20, 1.36, -0.40)) + sway, Vector((-0.8, -0.5, 0.1)), 20)


# In the third and the fourth round the child looks back over the right shoulder.
LED = RUN | dict(stride=2.10, reach=-0.30, stance=0.36, kick=0.46, knee=0.27, bob=0.045, lean=17.0, tilt=4.5, turn=11.0, arm=44, elbow=72, arm_out=20.0,
                 arms=hand_ahead, grips={"l": (0.0, 40.0), "r": (0.0, 10.0)},
                 look=lambda p: through(p, [(0.0, 0), (0.34, 0), (0.46, -104), (0.72, -100), (0.84, 0), (0.95, 0)]))


# --- Walking in other ways -------------------------------------------------------------------

def wade(p):
    """Through water up to the knees: the legs come high out of it and the arms keep the balance."""
    g = dict(stride=0.98, reach=-0.26, stance=0.60, strike=2, push=30, lift=0.20, drop=0.045, bob=0.016, sway=0.036, turn=7.0,
             tilt=4.0, lean=12.0, nod=9.0, arm=12, arm_rest=8, elbow=34, track=1.05)
    moves = gait_pose(p, g)
    w = TAU * p
    for key, side in SIDES.items():
        other = w + (0.0 if key == "l" else math.pi)
        moves[f"upper_arm_{key}"] = about(moves["chest"], mirrored(SHOULDER, side), rotation(z=(24 + 6 * math.sin(other)) * side) @ rotation(x=10 - 15 * math.cos(other)))
        moves[f"forearm_{key}"] = about(moves[f"upper_arm_{key}"], mirrored(game.ELBOW, side), rotation(x=46 - 10 * math.cos(other - 0.5)))
    finish_hands(moves, {}, {"l": (0.0, 14.0), "r": (0.0, 14.0)})
    return moves


SLIDE_CYCLES = 3


def slide_hand(p):
    """A slow walk. The right hand lies on a pipe or a wall beside her at the height of her chest and slides along
    it, the fingers behind the wrist. The runtime can put it exactly on a surface, see TeaserFigure.touch()."""
    q = (p * SLIDE_CYCLES) % 1.0
    g = game.STROLL | dict(stride=0.92, lean=5.0, nod=3.0, arm=9, track=0.7)
    moves = gait_pose(q, g)
    drag = 0.030 * wave(p, 1) + 0.012 * wave(p, SLIDE_CYCLES, 0.2)
    turn = 14 * smooth(0.0, 1.0, 0.5 + 0.5 * wave(p, 1, 0.1)) - 4
    moves["head"] = moves["head"] @ about(Matrix.Identity(4), NECK, rotation(y=-turn, x=-2))
    bend_arm(moves, "r", Vector((0.50, 1.235 + 0.012 * wave(p, 2), -0.10 + drag)), Vector((0.45, -1.0, 0.25)), 68)
    finish_hands(moves, {}, {"r": (-38.0, -14.0 + 6 * wave(p, 2, 0.3)), "l": game.LOOSE})
    return moves


# --- The leap --------------------------------------------------------------------------------

LEAP_S = 1.60
# Metres per second along the way while she runs, flies and runs on.
LEAP_SPEED = 4.3


def leap(p):
    """Two steps of a run, off with the left foot, a long flight with the arms up, down on the right foot, and on. It
    begins and ends as "run" begins."""
    t = p * LEAP_S
    ground = lambda at: at * LEAP_SPEED
    # When each foot stands: from, to, and where on the ground its ankle is.
    left = [(-0.02, 0.18, 0.33), (0.38, 0.56, ground(0.38) + 0.36), (1.32, 1.51, ground(1.32) + 0.36)]
    right = [(0.20, 0.38, ground(0.20) + 0.36), (1.10, 1.30, ground(1.10) + 0.42)]
    off, down = 0.56, 1.10
    fly = min(max((t - off) / (down - off), 0.0), 1.0)
    air = 4 * fly * (1 - fly)
    crouch = math.exp(-((t - 0.50) / 0.07) ** 2) * 0.085 + math.exp(-((t - 1.19) / 0.085) ** 2) * 0.17
    steps = 0.026 * math.cos(TAU * 2 * (t - 0.09) / 0.40 + math.pi) * (1 - smooth(0.38, 0.5, t)) * (1 - smooth(1.45, 1.6, t))
    hips = Vector((0, -0.055 + 0.34 * air - crouch + steps, 0))
    up, landing = smooth(0.42, 0.62, t) * (1 - smooth(0.95, 1.12, t)), math.exp(-((t - 1.20) / 0.13) ** 2)
    lean = 13 - 10 * up * (1 - fly) + 14 * up * fly + 26 * landing
    w = TAU * t / 0.80
    twist = 9 * math.cos(w) * (1 - up)
    moves = {"pelvis": about(Matrix.Translation(hips), PELVIS, rotation(x=-0.35 * lean, y=-twist))}

    def foot(stands, swings):
        for a, b, place in stands:
            if a <= t <= b:
                share = (t - a) / (b - a)
                pitch = -58 * max(0.0, (share - 0.40) / 0.60) ** 1.5
                r = math.radians(pitch)
                return (ANKLE.y * math.cos(r) + BALL_Z * math.sin(r),
                        -(place - ground(t)) + BALL_Z + ANKLE.y * math.sin(r) - BALL_Z * math.cos(r), pitch)
        return _through_keys(swings, t)

    left_foot = foot(left, [(0.18, (0.16, 0.30, -58)), (0.27, (0.46, 0.34, -84)), (0.33, (0.36, -0.12, -30)), (0.38, (0.09, -0.34, 4)),
                            (0.56, (0.16, 0.42, -58)), (0.76, (0.62, 0.62, -82)), (0.98, (0.74, 0.56, -88)), (1.12, (0.52, 0.42, -80)), (1.24, (0.34, -0.10, -28)),
                            (1.32, (0.09, -0.34, 4)), (1.51, (0.16, 0.45, -58)), (1.60, (0.42, 0.40, -84))])
    right_foot = foot(right, [(0.0, (0.42, 0.36, -84)), (0.08, (0.40, 0.02, -40)), (0.20, (0.09, -0.34, 4)), (0.38, (0.16, 0.32, -58)),
                              (0.48, (0.50, 0.22, -70)), (0.60, (0.60, -0.36, -20)), (0.80, (0.74, -0.56, -6)), (1.00, (0.44, -0.58, 8)), (1.10, (0.09, -0.42, 6)),
                              (1.30, (0.16, 0.44, -58)), (1.42, (0.46, 0.36, -84)), (1.60, (0.42, 0.36, -84))])
    feet = {"l": left_foot, "r": right_foot}
    for _ in range(4):
        for key, side in SIDES.items():
            hip = moves["pelvis"] @ mirrored(HIP, side)
            excess = math.hypot(hip.y - feet[key][0], hip.z - feet[key][1]) - (THIGH + SHIN) * 0.995
            if excess > 0 and feet[key][0] < 0.30 and not off < t < down:
                hips.y -= excess * 1.05
                moves["pelvis"] = about(Matrix.Translation(hips), PELVIS, rotation(x=-0.35 * lean, y=-twist))
    moves["spine"] = about(moves["pelvis"], SPINE, rotation(x=-lean * 0.35, y=twist * 0.9))
    moves["chest"] = about(moves["spine"], CHEST, rotation(x=-lean * 0.35, y=twist * 1.2))
    moves["head"] = about(moves["chest"], NECK, rotation(x=lean * 0.8 - 6 * landing, y=-twist * 1.1))
    for key, side in SIDES.items():
        y, z, pitch = feet[key]
        thigh, shin, leg = bend_leg(moves, key, Vector((ANKLE.x * side * 0.6, y, z)), rotation(x=pitch), Vector((0.05 * side, 0, -1)))
        moves[f"toes_{key}"] = about(moves[f"foot_{key}"], Vector((ANKLE.x * side, 0.035, -0.118)), rotation(x=max(0.0, -pitch) * (0.9 if y < 0.2 else 0.3)))
        front = (soft_max(soft_max(thigh * 0.9, leg, 3.0), 0.0) - 2.0) * 0.95
        rear = -(soft_max(-leg, 0.0) - 1.0) * 0.85 - 9 - 16 * up * (1 - fly) + 20 * landing
        drape(moves, key, front, rear, front * 0.7 + 10 * up * fly, rear - 10)
        other = w + (0.0 if key == "l" else math.pi)
        run_x, run_bend = -38 * math.cos(other - 0.1) - 6, 82
        # Both arms are thrown up and ahead, spread in the flight, and come down ahead at the landing.
        fly_x, fly_out, fly_bend = (118 if key == "r" else 84) - 46 * fly, 24 + 40 * fly, 32 - 8 * fly
        fall_x, fall_out, fall_bend = 34, 34, 48
        x = run_x + (fly_x - run_x) * up
        out = 7 + (fly_out - 7) * up
        bend = run_bend + (fly_bend - run_bend) * up
        x, out, bend = x + (fall_x - x) * landing, out + (fall_out - out) * landing, bend + (fall_bend - bend) * landing
        moves[f"upper_arm_{key}"] = about(moves["chest"], mirrored(SHOULDER, side), rotation(z=out * side) @ rotation(x=x))
        moves[f"forearm_{key}"] = about(moves[f"upper_arm_{key}"], mirrored(game.ELBOW, side), rotation(x=bend))
    curl = 40 - 48 * up
    finish_hands(moves, {}, {"l": (0.0, curl), "r": (0.0, curl)})
    return moves


def _through_keys(keys, t):
    """A soft line through (time, (values)). Its slopes come from the neighbours."""
    t = min(max(t, keys[0][0]), keys[-1][0])
    times, values = [k[0] for k in keys], np.array([k[1] for k in keys], dtype=float)
    i = min(max(np.searchsorted(times, t, side="right") - 1, 0), len(keys) - 2)
    slope = lambda j: ((values[j + 1] - values[j - 1]) / (times[j + 1] - times[j - 1]) if 0 < j < len(keys) - 1 else np.zeros(values.shape[1]))
    h = times[i + 1] - times[i]
    s = (t - times[i]) / h
    return tuple((2 * s**3 - 3 * s**2 + 1) * values[i] + (s**3 - 2 * s**2 + s) * h * slope(i)
                 + (-2 * s**3 + 3 * s**2) * values[i + 1] + (s**3 - s**2) * h * slope(i + 1))


# --- On the spot -----------------------------------------------------------------------------

# The lamp before her chest and her hands on it, in the space of the usual figure. The runtime puts the lamp
# into the left hand and the right hand on the crank; the clip only brings both arms there.
CRANK_TURNS = 8
CRANK_S = 4.0


def crank_lamp(p):
    """She holds the lamp by its handle before her chest and turns the crank on its right side in even turns, while she
    looks down at it."""
    w = TAU * p * CRANK_TURNS
    shake = Vector((0.0, 0.0035 * math.cos(w), 0.0030 * math.sin(w)))
    moves = pose(p, hips=(0.010 * wave(p), -0.016, 0.01), pelvis=(-2, 0, 0.8 * wave(p)), spine=(-4, 0, 0), chest=(-6, 3 + 1.2 * math.sin(w - 0.5), 0),
                 head=(-23 + 1.2 * math.sin(w - 0.8), 4 + 3 * wave(p), 0), feet=game.feet_at(-0.05, 0.05, 0.11),
                 hands={"l": (Vector((-0.055, 1.045, -0.300)) + shake, (-0.75, -1.0, 0.15), 8, (0, 52)),
                        "r": (Vector((0.135, 1.135 + 0.046 * math.cos(w), -0.270 - 0.046 * math.sin(w))) + shake * 0.5, (0.9, -0.75, 0.30), 30, (0, 60))})
    return moves


def lift_lamp(p):
    """Once: she lets go of the crank, lifts the lamp and looks ahead. It begins as crank_lamp begins."""
    t = smooth(0.10, 0.62, p)
    moves = pose(p, hips=(0.0, -0.016 + 0.004 * t, 0.01 - 0.01 * t), pelvis=(-2 + 2 * t, 0, 0), spine=(-4 + 2 * t, 0, 0), chest=(-6 + 5 * t, 3 - 7 * t, 0),
                 head=(-23 + 21 * smooth(0.18, 0.60, p), 4 - 4 * t, 0), feet=game.feet_at(-0.05, 0.05, 0.11),
                 hands={"l": (Vector((-0.055, 1.045, -0.300)).lerp(Vector((-0.20, 1.27, -0.40)), t), (-0.75, -1.0, 0.15), 8, (0, 52)),
                        "r": (Vector((0.135, 1.181, -0.270)).lerp(Vector((0.265, 0.93, -0.10)), smooth(0.05, 0.75, p)),
                              (0.9, -0.75, 0.30 + 0.5 * t), 30 - 20 * t, (0, 60 - 46 * smooth(0.0, 0.3, p)))})
    return moves


def look_up(p):
    """Something falls from the vault: everybody lifts the head, looks about and shifts the weight."""
    up = through(p, [(0.0, 0.86), (0.18, 1.0), (0.40, 0.92), (0.60, 1.0), (0.82, 0.9)])
    turn = through(p, [(0.0, 0), (0.15, -4), (0.35, 22), (0.50, 19), (0.72, -20), (0.86, -16)])
    guard_ = through(p, [(0.0, 0.25), (0.20, 0.8), (0.55, 0.75), (0.85, 0.25)])
    left, right = Vector((-0.235, 0.90, -0.05)), Vector((0.235, 0.90, -0.05))
    return pose(p, hips=(0.020 * wave(p), -0.016, 0.02), pelvis=(2, 0.15 * turn, 1.2 * wave(p)), spine=(3 * up, 0.15 * turn, 0),
                chest=(5 * up, 0.25 * turn, 0), head=(30 * up, 0.6 * turn, 3 * wave(p)), feet=game.feet_at(0.05, -0.05, 0.11),
                hands={"l": (left.lerp(Vector((-0.12, 1.10, -0.24)), guard_ * 0.9), (-0.8, -0.7, 0.4), 20, (0, 18)),
                       "r": (right.lerp(Vector((0.17, 1.02, -0.22)), guard_ * 0.6), (0.8, -0.7, 0.4), 20, (0, 18))})


def start_up(p):
    """Once, 1.5 s: somebody who sits hears it, jumps up with a push of the hands on the knees, and stands ready to
    run. The seat is that of "sit"."""
    hears = smooth(0.0, 0.10, p)
    bends = smooth(0.12, 0.34, p) * (1 - smooth(0.36, 0.60, p))
    rises = smooth(0.26, 0.60, p)
    step = smooth(0.50, 0.74, p)
    over = math.exp(-((p - 0.62) / 0.07) ** 2)
    hips = Vector((0, -0.385, 0.42)).lerp(Vector((0, -0.035, 0.0)), rises) + Vector((0, 0.022 * over, -0.10 * bends))
    turn = 46 * smooth(0.02, 0.12, p) - 12 * smooth(0.5, 0.75, p)
    lap_l, lap_r = Vector((-0.13, 0.66, 0.06)), Vector((0.13, 0.66, 0.04))
    out_l, out_r = Vector((-0.34, 1.02, -0.20)), Vector((0.30, 1.10, -0.26))
    y = 0.075 * math.sin(math.pi * min(max((p - 0.50) / 0.24, 0.0), 1.0))
    return pose(p, hips=hips, seat=1.0 - rises, pelvis=(6 - 34 * bends - 8 * rises, 0, 0), spine=(-8 - 10 * bends, 0.1 * turn, 0),
                chest=(-6 - 8 * bends + 2 * rises, 0.2 * turn, 0), head=(6 + 22 * bends + 4 * hears, turn * 0.8, 0),
                feet={"l": ((-0.12, ANKLE.y, 0.03), (0, 8, 0)), "r": ((0.12, ANKLE.y + y, -0.03 + 0.24 * step), (-30 * y / 0.075, -8, 0))},
                hands={"l": (lap_l.lerp(out_l, smooth(0.34, 0.66, p)), (-0.8, -0.3, 0.5), 60, (0, -6)),
                       "r": (lap_r.lerp(out_r, smooth(0.38, 0.70, p)), (0.8, -0.3, 0.5), 60, (0, -6))})


# Name -> (seconds, metres in one round, does it repeat, movement). Those of the game keep their speed.
NEW = {
    "run": (0.64, 2.40, True, lambda p: run_pose(p, RUN)),
    "run_scared": (0.60 * 8, 2.30 * 8, True, lambda p: run_pose(p, SCARED, 8)),
    # Three rounds of her legs take as long as four of the child, and both go as far.
    "run_holding_hand": (0.62 * 3, 2.06 * 3, True, lambda p: run_pose(p, HOLDING, 3)),
    "run_led": (0.62 * 3, 2.10 * 4, True, lambda p: run_pose(p, LED, 4)),
    "leap": (LEAP_S, LEAP_SPEED * LEAP_S, True, leap),
    "wade": (1.50, 0.98, True, wade),
    "slide_hand": (1.35 * SLIDE_CYCLES, 0.92 * SLIDE_CYCLES, True, slide_hand),
    "crank_lamp": (CRANK_S, 0.0, True, crank_lamp),
    "lift_lamp": (1.6, 0.0, False, lift_lamp),
    "look_up": (6.0, 0.0, True, look_up),
    "start_up": (1.5, 0.0, False, start_up),
}
GAME_FPS = 30
STRIDES = {"walk": game.WALK["stride"], "stroll": game.STROLL["stride"], "hurry": game.HURRY["stride"], "back_away": game.BACK_AWAY["stride"],
           "help": game.HELP["stride"]}
SAMPLES_PER_S = {"run": 75, "run_scared": 50, "run_holding_hand": 50, "run_led": 50, "leap": 50, "crank_lamp": 40}


def all_clips():
    clips = {name: (frames / GAME_FPS, STRIDES.get(name, 0.0), True, movement) for name, (frames, movement) in game.CLIPS.items()}
    return clips | NEW


def _turn_between(above, below):
    return (above.to_3x3().transposed() @ below.to_3x3()).to_quaternion()


def _completed(moves):
    """The bones that no clip knows: the neck takes a half of what the head does, and the forearm leaves the
    turn along its length to a bone of its own."""
    out = dict(moves)
    chest, head = moves["chest"], moves["head"]
    half = Matrix.Identity(3).to_quaternion().slerp(_turn_between(chest, head), 0.5).to_matrix().to_4x4()
    out["neck"] = about(chest, NECK_LOW, half)
    for key, side in SIDES.items():
        upper, fore = moves[f"upper_arm_{key}"], moves[f"forearm_{key}"]
        turn = _turn_between(upper, fore)
        axis = (mirrored(game.WRIST, side) - mirrored(game.ELBOW, side)).normalized()
        along = Vector((turn.x, turn.y, turn.z)).dot(axis)
        itself = Matrix.Rotation(2 * math.atan2(along, turn.w), 4, axis)
        elbow = mirrored(game.ELBOW, side)
        # Without the turn along the forearm: that belongs to "twist".
        out[f"forearm_{key}"] = fore @ about(Matrix.Identity(4), elbow, itself.inverted())
        out[f"twist_{key}"] = fore
        out.setdefault(f"toes_{key}", moves[f"foot_{key}"])
        out[f"eye_{key}"] = head
    return out


MOVED = ("pelvis", *(f"{part}_{end}_{key}" for part in ("skirt", "hem") for end in ("front", "back") for key in SIDES))


def write(path):
    """One line of JSON with its length before it, then for every clip and frame the turns (x, y, z, w) of all bones and
    after them how far the bones in "moved" lie from their usual place."""
    names = list(RIG)
    header = {"bones": names, "moved": list(MOVED), "clips": {}, "hands": grip_table()}
    rows = []
    for clip, (seconds, stride, repeats, movement) in all_clips().items():
        steps = max(round(seconds * SAMPLES_PER_S.get(clip, 30 if stride else 20)), 2)
        header["clips"][clip] = {"first": len(rows), "frames": steps, "seconds": seconds, "stride": stride, "repeats": repeats}
        before = {}
        for frame in range(steps + 1):
            p = frame / steps
            moves = _completed(movement(p % 1.0 if repeats else min(p, 0.99999)))
            row, places = [], []
            for name in names:
                parent, joint = RIG[name]
                above = moves[parent] if parent else Matrix.Identity(4)
                turn = _turn_between(above, moves[name])
                if name in before and turn.dot(before[name]) < 0:
                    turn.negate()
                before[name] = turn
                row += [turn.x, turn.y, turn.z, turn.w]
                if name in MOVED:
                    usual = joint - (RIG[parent][1] if parent else Vector((0, 0, 0)))
                    start = RIG[parent][1] if parent else Vector((0, 0, 0))
                    places += list(above.to_3x3().transposed() @ (moves[name] @ joint - above @ start) - usual)
            rows.append(row + places)
    data = np.array(rows, dtype="<f4")
    text = json.dumps(header).encode()
    path.write_bytes(struct.pack("<I", len(text)) + text + data.tobytes())
    print(f"[poltva] wrote {path.name}: {len(header['clips'])} clips, {len(rows)} rows, {path.stat().st_size / 1e6:.1f} MB")
