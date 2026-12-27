"""What a face can do: other places for the points of a finished head, as shares of which TeaserFigure moves them.
Points are those of figures/face.py: x to the right hand, y up and f forward, before the head is bent or made larger."""

import numpy as np

from figures.face import EYE, MOUTH_Y, bump

# The jaw turns around a line before the ears.
HINGE_Y, HINGE_F = 1.572, -0.004
OPENS_DEG = 12.0


def _smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def _side(p):
    q = p.copy()
    q[:, 0] = np.abs(q[:, 0])
    return q


def lip_line(p):
    return MOUTH_Y - 0.0008 * np.abs(p[:, 0]) / 0.0245


def mouth(p, hair):
    """The jaw goes down. Between the lips a dark hollow opens."""
    below = lip_line(p) - p[:, 1]
    # Beards go down with the chin; skin parts at the line between the lips.
    share = _smooth(-0.0005, 0.0005, below) if not hair else _smooth(-0.004, 0.012, below)
    front = _smooth(-0.020, 0.045, p[:, 2])
    # An oval: the lips hardly part at the corners.
    corner = 1.0 - _smooth(0.003, 0.0255, np.abs(p[:, 0])) * _smooth(0.016, 0.0, below) * 0.96
    neck = _smooth(1.440, 1.495, p[:, 1])
    a = np.radians(OPENS_DEG) * share * front * corner * neck
    y, f = p[:, 1] - HINGE_Y, p[:, 2] - HINGE_F
    out = p.copy()
    out[:, 1] = HINGE_Y + y * np.cos(a) - f * np.sin(a)
    out[:, 2] = HINGE_F + f * np.cos(a) + y * np.sin(a)
    if not hair:
        within = np.sqrt(np.clip(1.0 - np.square(p[:, 0] / 0.0235), 0.0, 1.0))
        inside = np.exp(-np.square(below / 0.00065)) * within * _smooth(0.05, 0.08, p[:, 2])
        out[:, 2] -= 0.026 * inside
        out[:, 1] -= 0.006 * inside
        # The cheeks grow longer, and the corners of the mouth come nearer to each other.
        near = bump(_side(p), (0.026, MOUTH_Y, 0.088), (0.012, 0.012, 0.020))
        out[:, 0] -= np.sign(p[:, 0]) * 0.0030 * near
    return out


def fear(p, hair):
    """Brows go up in the middle, eyes grow wide, the mouth is drawn apart."""
    q = _side(p)
    out = p.copy()
    out[:, 1] += 0.0055 * bump(q, (0.010, 1.6150, 0.095), (0.012, 0.012, 0.030)) + 0.0028 * bump(q, (0.034, 1.6150, 0.085), (0.018, 0.012, 0.030))
    out[:, 1] += 0.0018 * bump(q, (EYE[0], EYE[1] + 0.0055, 0.092), (0.013, 0.0030, 0.02))
    out[:, 1] -= 0.0009 * bump(q, (EYE[0], EYE[1] - 0.0045, 0.092), (0.013, 0.0028, 0.02))
    apart = bump(q, (0.0245, MOUTH_Y - 0.002, 0.088), (0.010, 0.009, 0.020))
    out[:, 0] += np.sign(p[:, 0]) * 0.0032 * apart
    out[:, 1] -= 0.0026 * apart
    out[:, 2] -= 0.0014 * apart
    return out


def smile(p, hair):
    """The corners of the mouth go up and out, the cheeks rise and the lower lids with them."""
    q = _side(p)
    out = p.copy()
    corner = bump(q, (0.0245, MOUTH_Y, 0.088), (0.010, 0.010, 0.020))
    out[:, 0] += np.sign(p[:, 0]) * 0.0040 * corner
    out[:, 1] += 0.0044 * corner
    out[:, 2] -= 0.0022 * corner
    cheek = bump(q, (0.038, 1.558, 0.078), (0.017, 0.013, 0.030))
    out[:, 1] += 0.0032 * cheek
    out[:, 2] += 0.0020 * cheek
    out[:, 1] += 0.0011 * bump(q, (EYE[0], EYE[1] - 0.0050, 0.092), (0.013, 0.0035, 0.02))
    return out


# --- Children ------------------------------------------------------------------------------------

def childlike(p, share):
    """The head of a child from that of a grown-up: the face below the eyes is short, the cheeks are round, the eyes are large
    and the forehead is high. share: 1 for a child of five."""
    q = _side(p)
    out = p.copy()
    y, f = p[:, 1], p[:, 2]
    # What lies below the eyes moves up, and with it what is under the chin; at the collar bones nothing moves.
    below = np.clip(EYE[1] - 0.006 - y, 0.0, 0.104)
    rise = 0.215 * below * _smooth(1.412, 1.480, y)
    out[:, 1] += share * rise
    # The neck is thin.
    neck = _smooth(1.505, 1.470, y) * _smooth(1.405, 1.430, y)
    out[:, 0] *= 1.0 - 0.14 * share * neck * (np.abs(p[:, 0]) < 0.075)
    # The jaw is narrow and the cheeks are full.
    jaw = _smooth(1.540, 1.500, y) * _smooth(1.465, 1.490, y)
    out[:, 0] *= 1.0 - 0.10 * share * jaw
    cheek = bump(q, (0.040, 1.5540, 0.070), (0.021, 0.020, 0.030))
    out[:, 0] += np.sign(p[:, 0]) * 0.0045 * share * cheek
    out[:, 2] += 0.0030 * share * cheek
    # A flat bridge and a short nose that points up.
    out[:, 2] -= share * (0.0050 * bump(q, (0.0, 1.5800, 0.105), (0.013, 0.016, 0.020)) + 0.0045 * bump(q, (0.0, 1.5580, 0.116), (0.013, 0.010, 0.018)))
    out[:, 1] += 0.0022 * share * bump(q, (0.0, 1.5550, 0.116), (0.012, 0.009, 0.018))
    # The forehead stands out, and the back of the head too.
    out[:, 2] += 0.0050 * share * bump(q, (0.0, 1.6550, 0.090), (0.045, 0.026, 0.040))
    # Large eyes.
    eye = np.exp(-np.square(np.hypot(q[:, 0] - EYE[0], (y - EYE[1]) * 1.1) / 0.0215)) * _smooth(0.045, 0.060, f)
    grow = 0.17 * share * eye
    out[:, 0] += np.sign(p[:, 0]) * (q[:, 0] - EYE[0]) * grow
    out[:, 1] += (y - EYE[1]) * grow
    # The mouth is small.
    small = bump(q, (0.0, MOUTH_Y, 0.095), (0.034, 0.014, 0.026))
    out[:, 0] *= 1.0 - 0.13 * share * small
    return out


ALL = {"mouth": mouth, "fear": fear, "smile": smile}
