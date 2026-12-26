"""The shape of a human head as a distance field: a smooth union of a skull, a jaw, a nose, lips
and eyelids, minus eye sockets, nostrils and wrinkles. Everybody has the same parts in other
measures, see Face. head.py lays the meshes over the field.

Points are rows of x, y and f in metres: x to the right hand of the figure, y up from between the
feet and f forward, so f is -z in Godot axes. The field is symmetric in x."""

from dataclasses import dataclass

import numpy as np

EYE = np.array((0.0315, 1.5975, 0.0800))
EYEBALL_R = 0.0121
LID_R = 0.0136
MOUTH_Y = 1.5235


@dataclass(frozen=True)
class Face:
    """The measures by which people differ. 1 is an average grown-up, 0 leaves something out."""
    jaw: float = 1.0  # width of the lower jaw
    chin: float = 1.0  # size of the chin
    chin_ahead: float = 0.0  # metres
    long: float = 0.0  # metres by which the chin is lower
    cheekbones: float = 1.0
    gaunt: float = 0.0  # hollow cheeks and temples, to 1
    plump: float = 0.0  # full cheeks and a soft throat, to 1
    brow: float = 1.0  # the ridge above the eyes
    nose: float = 1.0  # how far it stands out
    nose_wide: float = 1.0
    nose_drop: float = 0.0  # metres by which the tip is lower
    hump: float = 0.0  # on the bridge, to 1
    lips: float = 1.0
    mouth: float = 1.0  # width
    corners: float = 0.0  # metres by which the corners of the mouth are lower
    eyes: float = 1.0  # how far they are open
    hooded: float = 0.0  # the fold above the lid hangs down, to 1
    bags: float = 0.0  # under the eyes, to 1
    wrinkles: float = 0.0  # to 1
    neck: float = 1.0
    ears: float = 1.0
    child: float = 0.0  # a small jaw and nose, large eyes and round cheeks, to 1


def _length(v):
    return np.sqrt((v * v).sum(axis=1))


def ellipsoid(p, center, radii):
    radii = np.asarray(radii)
    q = (p - np.asarray(center)) / radii
    near = _length(q)
    return near * (near - 1.0) / np.maximum(_length(q / radii), 1e-9)


def chain(p, points, sizes):
    """A round rod through several points with a radius at each."""
    best = np.full(len(p), np.inf)
    points = [np.asarray(q, dtype=float) for q in points]
    for a, b, ra, rb in zip(points, points[1:], sizes, sizes[1:]):
        along = b - a
        t = np.clip(((p - a) @ along) / (along @ along), 0.0, 1.0)
        best = np.minimum(best, _length(p - a - t[:, None] * along) - (ra + (rb - ra) * t))
    return best


def join(a, b, soft):
    h = np.maximum(soft - np.abs(a - b), 0.0) / soft
    return np.minimum(a, b) - h * h * soft * 0.25


def carve(a, b, soft):
    h = np.maximum(soft - np.abs(a + b), 0.0) / soft
    return np.maximum(a, -b) + h * h * soft * 0.25


def bump(p, center, radii):
    """1 at the centre and 0 far away, to push the surface in or out softly."""
    q = (p - np.asarray(center)) / np.asarray(radii)
    return np.exp(-(q * q).sum(axis=1))


def skin(p, face, with_lids=True):
    """The distance to the skin, negative inside."""
    p = p.copy()
    # Both halves of the face meet without an edge.
    side = np.sqrt(p[:, 0] ** 2 + 0.0012 ** 2)
    p[:, 0] = side
    # A longer face stretches below the nose.
    low = np.clip((1.545 - p[:, 1]) / 0.05, 0.0, 1.0)
    p[:, 1] += face.long * low * low * (3 - 2 * low) * (p[:, 1] > 1.40)
    p[:, 2] -= face.chin_ahead * np.clip((1.53 - p[:, 1]) / 0.03, 0.0, 1.0) * np.clip((p[:, 2] - 0.03) / 0.04, 0.0, 1.0)
    small = 1.0 - 0.12 * face.child
    jaw = face.jaw * small

    d = ellipsoid(p, (0, 1.628, -0.002), (0.0745, 0.083, 0.097))
    d = join(d, ellipsoid(p, (0, 1.642, 0.038), (0.059, 0.046, 0.0625)), 0.020)
    d = join(d, ellipsoid(p, (0, 1.564, 0.032), (0.0590, 0.076, 0.0600)), 0.024)
    # The jaw: from the chin along its edge to the angle below the ear, and up.
    gonion = (0.047 * jaw, 1.5215, 0.014)
    d = join(d, chain(p, [(0.011 * jaw, 1.5015, 0.0790), (0.034 * jaw, 1.508, 0.050), gonion, (0.0615, 1.575, -0.006)],
                      [0.0135, 0.0125, 0.0125, 0.0120]), 0.018)
    chin = face.chin * (1.0 - 0.2 * face.child)
    d = join(d, ellipsoid(p, (0, 1.5015, 0.0835), (0.0190 * chin, 0.0145, 0.0145 * chin)), 0.012)
    d = join(d, ellipsoid(p, (0, 1.5290, 0.0670), (0.0300, 0.0235, 0.0330)), 0.014)
    # Cheekbones, and the cheeks below them.
    bone = face.cheekbones
    d = join(d, ellipsoid(p, (0.0440, 1.5720, 0.0545), (0.0210 * bone, 0.0145, 0.0230 * bone)), 0.034)
    d -= 0.0060 * (face.plump + 0.6 * face.child) * bump(p, (0.043, 1.545, 0.066), (0.020, 0.020, 0.030))
    d -= 0.0100 * face.plump * bump(p, (0.020, 1.482, 0.045), (0.040, 0.016, 0.035))
    d += 0.0062 * face.gaunt * bump(p, (0.0450, 1.5400, 0.056), (0.020, 0.024, 0.034))
    d += 0.0050 * face.gaunt * bump(p, (0.066, 1.622, 0.040), (0.018, 0.020, 0.022))
    # Brows and sockets.
    d = join(d, chain(p, [(0.0095, 1.6105, 0.0945), (0.030, 1.6150, 0.0890), (0.0495, 1.6100, 0.0660)],
                      [0.0080 * face.brow, 0.0082 * face.brow, 0.0075]), 0.012)
    d = carve(d, ellipsoid(p, (0.0325, 1.5975, 0.1045), (0.0190, 0.0120, 0.0215)), 0.012)
    # The nose: a wedge from the brows, the tip, the wings and the partition between the nostrils.
    out = 0.0125 * (face.nose - 1.0) - 0.006 * face.child
    wide = face.nose_wide
    tip = np.array((0, 1.5560 - face.nose_drop, 0.1175 + out))
    d = join(d, chain(p, [(0, 1.6040, 0.0930), (0, 1.5860, 0.1010 + 0.35 * out + 0.0045 * face.hump), tip],
                      [0.0056, 0.0054, 0.0070]), 0.013)
    d = join(d, chain(p, [(0.0050, 1.5900, 0.0870), (0.0098 * wide, 1.5560, 0.0960)], [0.0055, 0.0080]), 0.017)
    d = join(d, ellipsoid(p, tip, (0.0098 * wide, 0.0080, 0.0092)), 0.005)
    d = join(d, ellipsoid(p, (0.0118 * wide, 1.5515 - 0.5 * face.nose_drop, 0.1050 + 0.4 * out), (0.0062, 0.0064, 0.0090)), 0.004)
    d = carve(d, ellipsoid(p, (0.0068 * wide, 1.5445 - 0.8 * face.nose_drop, 0.1100 + 0.6 * out), (0.0034, 0.0042, 0.0062)), 0.003)
    # Lips with the line between them.
    w, down, full = face.mouth, face.corners, face.lips
    corner = (0.0245 * w, MOUTH_Y - 0.0008 - down, 0.0890)
    d = join(d, chain(p, [(0, 1.5280, 0.1010), (0.0060 * w, 1.5290, 0.1006), (0.0155 * w, 1.5266, 0.0955), corner],
                      [0.0045 * full, 0.0046 * full, 0.0034 * full, 0.0014]), 0.006)
    d = join(d, chain(p, [(0, 1.5180, 0.0995), (0.0115 * w, 1.5186, 0.0965), corner], [0.0052 * full, 0.0046 * full, 0.0014]),
             0.006)
    d = carve(d, chain(p, [(0, MOUTH_Y, 0.1078), (0.0125 * w, MOUTH_Y + 0.0002, 0.1035), (corner[0], corner[1], 0.0925)],
                       [0.0016, 0.0015, 0.0010]), 0.0040)
    d += 0.0010 * bump(p, (0, 1.5370, 0.1010), (0.0035, 0.0070, 0.0100))
    # The neck with the strands that run from behind the ears to the collar bones.
    d = join(d, chain(p, [(0, 1.38, -0.022), (0, 1.46, -0.016), (0, 1.56, -0.020)],
                      [0.058 * face.neck, 0.0525 * face.neck, 0.050 * face.neck]), 0.018)
    strands = 0.6 + 0.6 * max(face.gaunt, face.wrinkles) - 0.6 * face.child
    d = join(d, chain(p, [(0.054, 1.560, -0.026), (0.030, 1.470, 0.018), (0.012, 1.415, 0.030)],
                      [0.0100 * strands, 0.0085 * strands, 0.0080 * strands]), 0.012)
    d = _wrinkled(d, p, face)
    if with_lids:
        ball = _length(p - EYE) - LID_R
        d = join(d, ball, 0.0035)
        # The fold above the lid, which hangs over it with age.
        d = join(d, chain(p, [(0.0170, 1.6040, 0.0860), (0.0310, 1.6085 - 0.0020 * face.hooded, 0.0925),
                              (0.0480, 1.6010 - 0.0035 * face.hooded, 0.0790)],
                          [0.0024, 0.0030 + 0.0014 * face.hooded, 0.0026]), 0.0050)
        d = join(d, chain(p, [(0.0190, 1.5895, 0.0855), (0.0320, 1.5850, 0.0885), (0.0450, 1.5890, 0.0780)],
                          [0.0014, 0.0016 + 0.0030 * face.bags, 0.0014]), 0.0050)
    return d


def _wrinkled(d, p, face):
    """The furrows from the nose to the mouth, across the forehead and between the brows."""
    deep = face.wrinkles
    fold = chain(p, [(0.0165, 1.5570, 0.1010), (0.0285, 1.5380, 0.0945), (0.0325 * face.mouth, 1.5180, 0.0835)],
                 [0.0010, 0.0014, 0.0008])
    d = d + (0.0010 + 0.0034 * deep) * (1.0 - 0.7 * face.child) * np.exp(-(np.maximum(fold, 0.0) / 0.0042) ** 2)
    if deep <= 0.0:
        return d
    from_mouth = chain(p, [(0.0270 * face.mouth, 1.5200, 0.0880), (0.0285, 1.5050, 0.0790)], [0.0008, 0.0008])
    d = d + 0.0024 * deep * np.exp(-(np.maximum(from_mouth, 0.0) / 0.0030) ** 2)
    ahead = np.clip((p[:, 2] - 0.05) / 0.03, 0.0, 1.0)
    brow = np.clip((p[:, 1] - 1.622) / 0.006, 0.0, 1.0) * np.clip((1.664 - p[:, 1]) / 0.010, 0.0, 1.0)
    waves = np.cos((p[:, 1] - 0.10 * p[:, 0] ** 2 / 0.05 + 0.0015 * np.sin(p[:, 0] * 160.0)) * 2 * np.pi / 0.0098)
    d = d - 0.00085 * deep * waves * brow * ahead * np.exp(-(p[:, 0] / 0.045) ** 4)
    d = d + 0.0022 * deep * bump(p, (0.0065, 1.6130, 0.1030), (0.0018, 0.0070, 0.0100))
    # Fans beside the eyes.
    fan = p - np.array((0.0465, 1.5975, 0.0740))
    turn = np.arctan2(fan[:, 1], np.maximum(fan[:, 0] + 0.004, 1e-4))
    far = np.hypot(fan[:, 0], fan[:, 1])
    rays = np.cos(turn * 9.0) * np.exp(-((far - 0.011) / 0.008) ** 2) * (np.abs(turn) < 1.0)
    return d - 0.0008 * deep * rays


def outward(field, p, step=0.0004):
    """The normals of a field at points, away from the inside."""
    slope = np.stack([field(p + step * axis) - field(p - step * axis) for axis in np.eye(3)], axis=1)
    return slope / np.maximum(_length(slope)[:, None], 1e-12)


def meet(field, origins, directions, far=0.30, steps=90):
    """Where rays from outside, which run back to their origins, meet the surface of a field."""
    t = np.full(len(origins), far)
    for _ in range(steps):
        t = np.maximum(t - 0.65 * np.maximum(field(origins + directions * t[:, None]), 0.0), 0.0)
    return origins + directions * t[:, None]
