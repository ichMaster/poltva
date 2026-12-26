"""The movements of a guard. actors/guard_body.gd plays them: it goes through a clip with steps as
fast as he moves, and through a blow in the time that data/balance.tres gives it."""

import math

from mathutils import Vector

from masons.moves import (bend_arm, bend_leg, bend_trunk, hang_arm, hold_hammer_low, mix, put_hammer, put_lantern, rotation, solve, step,
                          through, use_arms, wave)
from masons.skeleton import ANKLE, BALL, SIDES, smooth

STRAIGHT = (0.0, 0.0, 0.0)


def feet(left, right, spread=0.115, out=(9, -9), heel=(0.0, 0.0)):
    """Both feet on the ground. left and right are their z, heel how far they are tipped forward."""
    result = {}
    for key, side, z, turned, lifted in (("l", -1, left, out[0], heel[0]), ("r", 1, right, out[1], heel[1])):
        rise = math.sin(math.radians(lifted)) * (ANKLE.z - BALL.z)
        result |= {f"foot_{key}": (spread * side, ANKLE.y * math.cos(math.radians(lifted)) + rise, z), f"foot_turn_{key}": (-lifted, turned, 0),
                   f"knee_{key}": (0.16 * side, 0, -1)}
    return result


# --- Calm ---------------------------------------------------------------------------------

def calm_arms(swing, bend=9.0):
    """The lantern hangs low in the left hand, clear of the coat, and the hammer in the right one."""
    def arms(moves, p):
        ahead = -math.cos(math.tau * p - 0.15)
        hang_arm(moves, "l", ahead * swing * 0.55 + 9, bend + 9, 16.0)
        directions = hang_arm(moves, "r", -ahead * swing - 1, bend + swing * 0.30 * (1 - ahead), 7.0)
        hold_hammer_low(moves, *directions, 47 + 3 * ahead)
        put_lantern(moves)
    return arms


def calm_stand(p):
    """He waits: the weight goes from one leg to the other, and he looks about without haste."""
    shift = wave(p)
    look = 16 * wave(p, 1, 0.15) + 7 * wave(p, 2, 0.4)
    k = dict(hips=(0.026 * shift, -0.012 - 0.005 * abs(shift), 0.004), pelvis=(-1, 3 * shift, -2.0 * shift), spine=(-2, 0, 1.6 * shift),
             chest=(-3 + 0.9 * wave(p, 3), look * 0.15, 0.8 * shift), neck=(-2, look * 0.4, 0), head=(-3 - 0.6 * wave(p, 3), look * 0.45, 0))
    moves = {}
    bend_trunk(moves, k)
    for key, side in SIDES.items():
        bend_leg(moves, key, Vector((0.125 * side, ANKLE.y, 0.035 * side)), rotation(y=-11 * side), Vector((0.18 * side, 0, -1)))
    hang_arm(moves, "l", 10 + 0.8 * wave(p, 3, 0.1), 19, 16.0)
    hold_hammer_low(moves, *hang_arm(moves, "r", 1 + 0.8 * wave(p, 3, 0.1), 12, 8.0), 50)
    put_lantern(moves)
    return moves


# --- Alert: the lantern is up at the height of his eyes -------------------------------------

SEARCH_ARMS = dict(wrist_l=(-0.285, 1.690, -0.400), elbow_l=(-1.0, -0.55, 0.15), grip_l=(0.75, 0.0, -0.65),
                   wrist_r=(0.300, 1.090, -0.180), elbow_r=(0.55, -0.35, 1.0), bar=(-0.10, 0.72, -0.70), face=(0.0, -0.70, -0.72))


def search_arms(moves, p):
    sway = wave(p, 2)
    k = SEARCH_ARMS | dict(wrist_l=(-0.285, 1.690 + 0.010 * sway, -0.400), wrist_r=(0.300, 1.090 + 0.012 * sway, -0.180 + 0.02 * wave(p)))
    use_arms(moves, k, moves["chest"])


def search_stand(p):
    """Stopped dead, the knees bent and the chin up."""
    breath = wave(p, 2)
    k = dict(hips=(0.012 * wave(p), -0.062 - 0.004 * breath, 0.012), pelvis=(-5, -8, 0), spine=(-5, -2, 0), chest=(-4 + 1.4 * breath, -2, 0),
             neck=(1, 6, 0), head=(10 - 0.8 * breath, 4 + 3 * wave(p), 0), **feet(-0.150, 0.150, 0.130, (4, -26)))
    moves = {}
    bend_trunk(moves, k)
    for key in SIDES:
        bend_leg(moves, key, Vector(k[f"foot_{key}"]), rotation(*k[f"foot_turn_{key}"]), Vector(k[f"knee_{key}"]))
    use_arms(moves, SEARCH_ARMS | dict(wrist_l=(-0.285, 1.690 + 0.006 * breath, -0.400)), moves["chest"])
    return moves


# --- Attack: the hammer is up -----------------------------------------------------------------

# Beside a man who stands with the left foot in front. The places are those of the level, not of
# the chest, so that one can see how far a blow reaches.
STANCE = dict(hips=(0.0, -0.075, 0.020), pelvis=(-5, -20, 0), spine=(-7, -6, 0), chest=(-7, -8, 0), neck=(5, 15, 0), head=(9, 17, 0),
              **feet(-0.190, 0.190, 0.125, (2, -38), (0, 6)),
              wrist_l=(-0.350, 1.300, -0.330), elbow_l=(-0.9, -0.8, 0.3), grip_l=(0.55, 0, -0.85),
              wrist_r=(0.330, 1.610, 0.060), elbow_r=(1.0, -0.65, 0.25), bar=(0.05, 0.93, 0.36), face=(0.0, 0.36, -0.93))
# Over the head and behind it, the chest open.
RAISED = STANCE | dict(hips=(0.015, -0.060, 0.085), pelvis=(4, -26, 0), spine=(7, -9, 0), chest=(10, -12, 0), neck=(-6, 20, 0), head=(-8, 22, 0),
                       wrist_l=(-0.370, 1.330, -0.310), wrist_r=(0.190, 1.930, 0.075), elbow_r=(1.0, 0.1, -0.45),
                       bar=(-0.05, 0.42, 0.90), face=(0.0, 0.90, -0.42))
COCKED = RAISED | dict(hips=(0.018, -0.070, 0.110), wrist_r=(0.185, 1.925, 0.120), bar=(-0.08, 0.10, 0.99), face=(0.0, 0.99, -0.10))
# The hammer comes over the top.
FALLING = STANCE | dict(hips=(0.0, -0.090, -0.050), pelvis=(-8, -6, 0), spine=(-6, 0, 0), chest=(-6, 4, 0), neck=(3, 2, 0), head=(4, 2, 0),
                        **feet(-0.340, 0.190, 0.125, (2, -34), (0, 22)),
                        wrist_l=(-0.400, 1.180, -0.160), wrist_r=(0.130, 1.800, -0.330), elbow_r=(1.0, -0.2, -0.2),
                        bar=(0.0, 0.92, -0.40), face=(0.0, -0.40, -0.92))
# The moment it lands: as far ahead as his blow reaches.
LANDS = STANCE | dict(hips=(-0.010, -0.150, -0.150), pelvis=(-14, 10, 0), spine=(-12, 8, 0), chest=(-12, 9, 0), neck=(12, -12, 0), head=(16, -10, 0),
                      **feet(-0.400, 0.200, 0.125, (2, -30), (0, 40)),
                      wrist_l=(-0.430, 1.060, 0.060), elbow_l=(-0.7, -0.3, 0.9), wrist_r=(0.040, 1.240, -0.610), elbow_r=(1.0, -0.35, 0.1),
                      bar=(0.0, -0.12, -0.99), face=(0.0, -0.99, 0.12))
# It pulls him down after it.
SPENT = LANDS | dict(hips=(-0.015, -0.215, -0.170), pelvis=(-20, 16, 0), spine=(-17, 10, 0), chest=(-16, 12, 0), neck=(14, -14, 0), head=(20, -12, 0),
                     **feet(-0.400, 0.200, 0.125, (2, -30), (0, 48)),
                     wrist_l=(-0.420, 0.960, 0.060), wrist_r=(-0.080, 0.830, -0.500), elbow_r=(1.0, 0.2, 0.2),
                     bar=(-0.25, -0.74, -0.62), face=(0.1, -0.62, 0.77))


def attack_stand(p):
    breath = wave(p, 2)
    k = STANCE | dict(hips=(0.010 * wave(p), -0.075 - 0.006 * breath, 0.020), chest=(-7 + 1.6 * breath, -8, 0),
                      wrist_r=(0.330, 1.610 + 0.012 * breath, 0.060), wrist_l=(-0.350, 1.300 + 0.008 * breath, -0.330))
    return solve(k)


def windup(p):
    """The arm is over the head before the half of the time and stays there, so that one can see the
    blow coming. The hammer falls in the last sixth and lands with the end of the clip."""
    return solve(through(p, [(0.0, STANCE), (0.42, RAISED), (0.82, COCKED), (0.92, FALLING), (1.0, LANDS)], (0, 0, 2, 1)))


def struck(p):
    return solve(through(p, [(0.0, LANDS), (0.20, SPENT), (0.45, mix(SPENT, STANCE, 0.06)), (1.0, STANCE)], (0.6, 0, 0)))


ATTACK_ARMS = dict(wrist_l=(-0.400, 1.230, -0.270), elbow_l=(-0.9, -0.6, 0.6), grip_l=(0.55, 0, -0.85),
                   wrist_r=(0.300, 1.700, -0.020), elbow_r=(1.0, -0.45, 0.10), bar=(0.04, 0.95, 0.30), face=(0.0, 0.30, -0.95))


def attack_arms(moves, p):
    shake = wave(p, 2, 0.1)
    k = ATTACK_ARMS | dict(wrist_l=(-0.400, 1.230 + 0.020 * shake, -0.270 - 0.070 * wave(p, 1, 0.25)),
                           wrist_r=(0.300, 1.700 + 0.022 * shake, -0.020 - 0.045 * wave(p, 1, 0.75)), bar=(0.04, 0.95, 0.30 + 0.10 * shake))
    use_arms(moves, k, moves["chest"])


# --- Flight, wounds and water ------------------------------------------------------------------

def hurry_arms(moves, p):
    """The lantern in front of him, and the hammer swings with the steps."""
    shake = wave(p, 2, 0.1)
    k = dict(wrist_l=(-0.270, 1.330 + 0.022 * shake, -0.400), elbow_l=(-0.9, -0.8, 0.3), grip_l=(0.6, 0, -0.8))
    bend_arm(moves, "l", moves["chest"] @ Vector(k["wrist_l"]), moves["chest"].to_3x3() @ Vector(k["elbow_l"]), moves["chest"].to_3x3() @ Vector(k["grip_l"]))
    ahead = math.cos(math.tau * p - 0.15)
    hold_hammer_low(moves, *hang_arm(moves, "r", 34 * ahead - 6, 62 + 14 * ahead, 12.0), 22)
    put_lantern(moves)


WOUND = dict(elbow_r=(0.9, -0.6, -0.7), bar=(-0.15, 0.85, -0.50), face=(0, -0.5, -0.85))


def wounded_arms(moves, p):
    """The right hand holds the left arm, which hangs with the lantern."""
    shake = wave(p, 2, 0.1)
    hang_arm(moves, "l", 28 + 5 * shake, 30, 2.0)
    hold_wound(moves)
    put_lantern(moves)


def hold_wound(moves):
    """The hand lies in front of the upper arm, wherever that is, and the forearm stays in front
    of the chest."""
    chest = moves["chest"]
    turn = chest.to_3x3()
    wrist = chest.inverted() @ moves["upper_arm_l"] @ Vector((-0.195, 1.275, -0.075)) + Vector((0.052, -0.020, -0.050))
    wrist.z = min(wrist.z, -0.272)
    bend_arm(moves, "r", chest @ wrist, turn @ Vector(WOUND["elbow_r"]), turn @ Vector(WOUND["bar"]))
    put_hammer(moves, turn @ Vector(WOUND["bar"]), turn @ Vector(WOUND["face"]))


def wounded_stand(p):
    breath = wave(p, 3)
    k = dict(hips=(0.018 + 0.008 * wave(p), -0.075 - 0.006 * breath, 0.030), pelvis=(-9, 6, -3), spine=(-13, 4, 0), chest=(-13 + 2.4 * breath, 6, 3),
             neck=(3, -4, 0), head=(4 - 1.5 * breath, -8 + 5 * wave(p), 4), **feet(0.060, -0.080, 0.130, (12, -10)))
    moves = {}
    bend_trunk(moves, k)
    for key in SIDES:
        bend_leg(moves, key, Vector(k[f"foot_{key}"]), rotation(*k[f"foot_turn_{key}"]), Vector(k[f"knee_{key}"]))
    hang_arm(moves, "l", 28, 26, 2.0)
    hold_wound(moves)
    put_lantern(moves)
    return moves


def wade_arms(moves, p):
    """Everything that must stay dry is held up."""
    push = wave(p, 1, 0.25)
    k = dict(wrist_l=(-0.330, 1.640 + 0.012 * wave(p, 2), -0.330), elbow_l=(-1.0, -0.5, 0.2), grip_l=(0.7, 0, -0.7),
             wrist_r=(0.430, 1.420, -0.230 + 0.09 * push), elbow_r=(0.8, -0.8, 0.5), bar=(-0.25, 0.70, -0.65), face=(0, -0.65, -0.70))
    use_arms(moves, k, moves["chest"])


# He floats with his feet this far below the surface, see swim_from_m in data/balance.tres.
SURFACE = 1.20


def swim_pose(p, lean, reach, kick):
    """The lantern stays over the water. The right arm pulls and the legs beat."""
    pull = p % 1.0
    out = smooth(0.62, 0.98, pull)
    ahead = Vector((0.20, SURFACE - 0.02 + 0.03 * out, -0.30 - reach))
    down = Vector((0.36, SURFACE - 0.38, -0.12))
    back = Vector((0.30, SURFACE - 0.20, 0.08))
    if pull < 0.62:
        t = pull / 0.62
        wrist = ahead.lerp(down, smooth(0, 0.6, t)).lerp(back, smooth(0.5, 1, t))
    else:
        wrist = back.lerp(ahead, out)
    k = dict(hips=(0, -0.075 + 0.02 * wave(p, 2), 0.10 + 0.20 * lean / 40), pelvis=(-lean * 0.55, 0, 3 * wave(p)), spine=(-lean * 0.25, 5 * wave(p, 1, 0.2), 0),
             chest=(-lean * 0.2, 7 * wave(p, 1, 0.2), 0), neck=(lean * 0.40, -4 * wave(p, 1, 0.2), 0), head=(lean * 0.50, -5 * wave(p, 1, 0.2), 0),
             wrist_l=(-0.250, SURFACE + 0.44 + 0.012 * wave(p, 2), -0.34 - reach * 0.4), elbow_l=(-1.0, -0.4, 0.2), grip_l=(0.75, 0, -0.65),
             wrist_r=tuple(wrist), elbow_r=(0.9, 0.35, 0.5), bar=(-0.5, 0.0, -0.85), face=(0, -1, 0), hammer_on_belt=1.0)
    for key, side in SIDES.items():
        beat = wave(p, 2, 0.0 if key == "l" else 0.5)
        behind = 0.10 + 0.52 * lean / 40
        k |= {f"foot_{key}": (0.12 * side, 0.20 + 0.22 * lean / 40 + 0.05 * beat, behind + kick * beat), f"foot_turn_{key}": (-28 - lean * 0.9 - 14 * beat, 0, 0),
              f"knee_{key}": (0.25 * side, -0.1, -1)}
    return solve(k | {"toes_bend": 0.0})


def tread(p):
    return swim_pose(p, 10, 0.06, 0.13)


def swim(p):
    return swim_pose(p, 38, 0.22, 0.10)


# --- Rungs ------------------------------------------------------------------------------------

# Two rungs, see Rungs.STEP_M and Rungs.STAND_OFF_M.
CLIMB_STRIDE = 0.60
STAND_OFF = 0.42


def climb(p):
    """Hands and feet go up by turns, each two rungs at a time. Lantern and hammer hang on the belt."""
    stance = 0.62

    def grip(q, top, lift):
        """Height above the feet of the figure and distance from the wall."""
        low = top - CLIMB_STRIDE * stance
        if q < stance:
            return top - CLIMB_STRIDE * q, 0.0
        t = (q - stance) / (1 - stance)
        return low + (top - low) * smooth(0, 0.92, t), lift * math.sin(math.pi * t)

    sway = wave(p)
    k = dict(hips=(-0.024 * sway, -0.045, -0.050), pelvis=(-7, 6 * math.cos(math.tau * p), -3.5 * sway), spine=(-3, 0, 2 * sway),
             chest=(-2, -6 * math.cos(math.tau * p), 2.5 * sway), neck=(8, 0, 0), head=(12, -3 * sway, 0),
             grip_l=(1, 0, 0), bar=(-1, 0, 0), face=(0, -1, 0), hammer_on_belt=1.0, lantern_on_belt=1.0)
    for key, side in SIDES.items():
        y, off = grip((p + (0.0 if key == "l" else 0.5)) % 1.0, 0.33, 0.09)
        k |= {f"foot_{key}": (0.105 * side, y + ANKLE.y + 0.015, -STAND_OFF + 0.100 + off), f"foot_turn_{key}": (-8 - 90 * off, -6 * side, 0),
              f"knee_{key}": (0.45 * side, 0, -1)}
        # The hand goes with the foot of the other side.
        y, off = grip((p + (0.5 if key == "l" else 0.0)) % 1.0, 1.72, 0.07)
        k |= {f"wrist_{key}": (0.19 * side, y - 0.05, -STAND_OFF + 0.105 + off), f"elbow_{key}": (0.6 * side, -1, 0.35)}
    return solve(k | {"toes_bend": 0.0})


# --- Turning on the spot, and falling ------------------------------------------------------------

# How far he turns in one round of the clip, to the left. Backwards it is a turn to the right.
TURN_DEG = 100.0


def turn(p):
    """Two steps on the spot. While a foot stands, the body turns over it."""
    k = dict(hips=(0.022 * -wave(p), -0.030 - 0.008 * wave(p, 2), 0), pelvis=(-3, 0, -1.5 * wave(p)), spine=(-2, 0, 0), chest=(-3, 0, 0), neck=(-1, 0, 0), head=(-2, 0, 0))
    moves = {}
    bend_trunk(moves, k)
    for key, side in SIDES.items():
        q = (p + (0.0 if key == "l" else 0.5)) % 1.0
        stance = 0.60
        half = TURN_DEG * stance / 2
        if q < stance:
            yaw, lift = half - TURN_DEG * q, 0.0
        else:
            t = (q - stance) / (1 - stance)
            yaw, lift = -half + 2 * half * smooth(0, 1, t), 0.06 * math.sin(math.pi * t)
        # Seen from him the ground goes round to the right while he turns to the left.
        around = rotation(y=yaw)
        place = around @ Vector((0.120 * side, ANKLE.y + lift, 0.0))
        bend_leg(moves, key, place, around @ rotation(x=-90 * lift, y=-9 * side), around @ Vector((0.16 * side, 0, -1)))
    calm_arms(0.0)(moves, p)
    return moves


def fall(p):
    """The knees give way, and he falls on his face. The last picture is how he stays."""
    begin = dict(hips=(0, -0.04, 0.01), pelvis=(-4, 0, 0), spine=(-6, 0, 0), chest=(-8, 0, 0), neck=(-6, 0, 0), head=(-10, 0, 0), **feet(-0.07, 0.07),
                 wrist_l=(-0.33, 1.00, -0.10), elbow_l=(-0.6, -0.2, 1), grip_l=(0, 0, -1), wrist_r=(0.33, 1.02, -0.12), elbow_r=(0.6, -0.2, 1), bar=(0, -0.5, -0.85), face=(0, -0.85, 0.5))
    knees = begin | dict(hips=(0.02, -0.470, 0.02), pelvis=(-8, 8, 3), spine=(-14, 0, 4), chest=(-18, 0, 4), neck=(-14, 0, 0), head=(-18, 0, 0),
                         foot_l=(-0.13, 0.115, 0.36), foot_turn_l=(-62, 5, 0), foot_r=(0.14, 0.115, 0.40), foot_turn_r=(-62, -5, 0), knee_l=(-0.15, -1.0, -1), knee_r=(0.15, -1.0, -1),
                         wrist_l=(-0.36, 0.52, -0.16), wrist_r=(0.38, 0.56, -0.20))
    tips = knees | dict(hips=(0.03, -0.640, -0.12), pelvis=(-52, 8, 5), spine=(-12, 0, 0), chest=(-8, 0, 0), neck=(6, 0, 0), head=(0, 22, 0),
                        foot_l=(-0.14, 0.110, 0.52), foot_turn_l=(-78, 5, 0), foot_r=(0.16, 0.110, 0.50), foot_turn_r=(-78, -5, 0),
                        wrist_l=(-0.34, 0.12, -0.42), wrist_r=(0.36, 0.14, -0.66), elbow_l=(-1, 0.3, 0.5), elbow_r=(1, 0.3, 0.5), bar=(0.5, 0, -0.85), face=(0, -1, 0))
    lies = tips | dict(hips=(0.03, -0.815, -0.16), pelvis=(-86, 6, 4), spine=(-4, 0, 0), chest=(2, 0, 0), neck=(6, 18, 0), head=(4, 44, 0),
                       foot_l=(-0.17, 0.105, 0.70), foot_turn_l=(-88, 16, 0), foot_r=(0.22, 0.105, 0.62), foot_turn_r=(-88, -22, 0), knee_l=(-0.35, -1, 0), knee_r=(0.75, -1, 0),
                       wrist_l=(-0.40, 0.055, -0.46), wrist_r=(0.42, 0.055, -0.98), elbow_l=(-1, 0.1, 0.6), elbow_r=(1, 0.1, 0.2), bar=(0.75, 0, -0.65), face=(0, -1, 0))
    return solve(through(p, [(0.0, begin), (0.38, knees), (0.66, tips), (0.86, lies), (1.0, lies)], (1.6, 1.3, 1.6, 1)) | {"toes_bend": 0.0})


# --- The clips --------------------------------------------------------------------------------------

# stride: metres in one cycle, the same as STRIDES in actors/guard_body.gd. reach: where a foot lands,
# ahead is negative. low: the phase at which the body is lowest.
CALM_WALK = dict(stride=1.36, reach=-0.325, stance=0.62, strike=19, push=44, lift=0.050, drop=0.026, bob=0.017, low=0.05, sway=0.020, turn=5.0, tilt=2.6, lean=5.0,
                 nod=3.0, track=0.80, arms=calm_arms(15.0))
SEARCH_WALK = dict(stride=1.46, reach=-0.360, stance=0.60, strike=12, push=40, lift=0.075, drop=0.085, bob=0.012, low=0.05, sway=0.016, turn=4.0, tilt=1.8, lean=13.0,
                   nod=-6.0, track=0.95, knees_out=0.16, chest_yaw=-6.0, arms=search_arms)
RUN = dict(stride=2.26, reach=-0.300, stance=0.35, strike=8, push=50, lift=0.225, lift_early=0.72, carry=0.95, rise=0.45, drop=0.062, bob=0.034, low=0.175, sway=0.010, turn=8.0,
           tilt=3.0, lean=17.0, nod=-4.0, track=0.55, arms=attack_arms)
HURRY_RUN = RUN | dict(lean=20.0, nod=0.0, arms=hurry_arms)
WOUNDED_RUN = RUN | dict(stride=1.98, reach=-0.270, stance=0.38, lift=0.150, push=42, drop=0.095, low=0.19, turn=6.0, tilt=5.0, lean=34.0, nod=2.0, limp=0.045, track=0.85, arms=wounded_arms)
WADE = dict(stride=1.10, reach=-0.250, stance=0.62, strike=6, push=30, lift=0.130, drop=0.070, bob=0.010, low=0.05, sway=0.045, turn=11.0, tilt=3.0, lean=9.0,
            nod=-3.0, track=1.15, arms=wade_arms)


def steps(gait):
    return lambda p: step(p, gait)


# Name -> (frames, whether it begins again, movement at a phase from 0 to 1). In a clip with steps
# the left foot lands at phase 0.
CLIPS = {
    "calm_stand": (180, True, calm_stand),
    "calm_walk": (32, True, steps(CALM_WALK)),
    "search_stand": (90, True, search_stand),
    "search_walk": (28, True, steps(SEARCH_WALK)),
    "attack_stand": (60, True, attack_stand),
    "attack_run": (24, True, steps(RUN)),
    "windup": (42, False, windup),
    "struck": (24, False, struck),
    "hurry_run": (24, True, steps(HURRY_RUN)),
    "wounded_stand": (90, True, wounded_stand),
    "wounded_run": (24, True, steps(WOUNDED_RUN)),
    "wade": (28, True, steps(WADE)),
    "tread": (48, True, tread),
    "swim": (36, True, swim),
    "climb": (28, True, climb),
    "turn": (28, True, turn),
    "fall": (36, False, fall),
}
