"""What the people of the teaser carry: a storm lantern and three bundles. The origin of the lantern is the grip from which it
hangs, that of a bundle its middle."""

import math

import numpy as np
from mathutils import Vector

from player.field import cone, ellipsoid, join, noise, settle, slope, smooth, surface, unit, vec
from player.kit import BRASS, GLASS, STEEL, WOOD, Thing, place
from teaser.people.garment import make, shade, tree_of

TIN = (0.165, 0.160, 0.150)
UP = (0, 1, 0)


def lantern():
    thing = Thing("Lantern")
    foot = -0.292
    tank = [(0.0002, 0.0), (0.050, 0.0), (0.0535, 0.003), (0.0535, 0.030), (0.050, 0.037), (0.030, 0.043), (0.024, 0.046), (0.024, 0.052), (0.031, 0.054), (0.031, 0.060), (0.018, 0.066)]
    thing.turned(place((0, foot, 0), UP), tank, 28, STEEL, TIN, wear=[0.4, 0.5, 0.7, 0.4, 0.5, 0.2, 0.3, 0.4, 0.6, 0.5, 0.2])
    thing.turned(place((0.034, foot + 0.034, 0), (0.45, 1, 0)), [(0.010, -0.004), (0.010, 0.006), (0.008, 0.008), (0.0002, 0.008)], 12, BRASS)
    thing.turned(place((0.026, foot + 0.056, 0.0), (1, 0, 0)), [(0.0022, 0.0), (0.0022, 0.022), (0.0065, 0.022), (0.0065, 0.026), (0.0002, 0.026)], 10, BRASS)
    globe = [(0.0245, 0.060), (0.0290, 0.066), (0.0375, 0.080), (0.0425, 0.098), (0.0420, 0.116), (0.0360, 0.134), (0.0285, 0.148), (0.0265, 0.156)]
    thing.turned(place((0, foot, 0), UP), globe, 28, GLASS, (0.92, 0.80, 0.58))
    hood = [(0.0320, 0.152), (0.0335, 0.158), (0.0300, 0.166), (0.0240, 0.172), (0.0240, 0.190), (0.0360, 0.193), (0.0350, 0.198), (0.0220, 0.210), (0.0090, 0.216), (0.0002, 0.217)]
    thing.turned(place((0, foot, 0), UP), hood, 24, STEEL, TIN, wear=[0.6, 0.7, 0.4, 0.2, 0.3, 0.8, 0.6, 0.4, 0.5, 0.5])
    # Two pipes at the sides that carry the hood, and the wires around the glass.
    for side in (1, -1):
        path = [(side * 0.050, foot + 0.022, 0), (side * 0.062, foot + 0.040, 0), (side * 0.064, foot + 0.090, 0), (side * 0.060, foot + 0.150, 0), (side * 0.046, foot + 0.176, 0), (side * 0.022, foot + 0.183, 0)]
        thing.tube(path, 0.0050, 9, STEEL, TIN, wear=0.35)
    for y, r in ((0.086, 0.0435), (0.126, 0.0430)):
        ring = [(r * math.cos(a), foot + y, r * math.sin(a)) for a in (2 * math.pi * k / 24 for k in range(24))]
        thing.tube(ring, 0.0013, 5, STEEL, closed=True, wear=0.6)
    for turn in (math.pi / 2, -math.pi / 2):
        thing.tube([((0.0440 if 0.08 < y < 0.13 else 0.033) * math.cos(turn), foot + y, (0.0440 if 0.08 < y < 0.13 else 0.033) * math.sin(turn)) for y in (0.058, 0.070, 0.090, 0.120, 0.140, 0.156)],
                   0.0013, 5, STEEL, wear=0.6)
    # The bail with a wooden grip.
    bail = [Vector((0.066 * math.cos(a), foot + 0.170 + (0.292 - 0.170) * math.sin(a) ** 0.8, 0)) for a in (math.pi * k / 22 for k in range(23))]
    thing.tube(bail, 0.0018, 6, STEEL, wear=0.7)
    thing.turned(place((-0.030, 0, 0), (1, 0, 0)), [(0.0025, 0.0), (0.0080, 0.001), (0.0092, 0.012), (0.0096, 0.030), (0.0092, 0.048), (0.0080, 0.059), (0.0025, 0.060)], 12, WOOD, (0.26, 0.15, 0.075))
    return thing


def _folds(p, size, seed):
    return (1.0 - np.abs(noise(p, np.asarray(size), seed))) ** 2.2


def _tied(p):
    """Belongings in a cloth whose corners are knotted above."""
    d = ellipsoid(p, vec(0, -0.012, 0), np.eye(3), vec(0.190, 0.128, 0.150))
    d = join(d, ellipsoid(p, vec(0.075, -0.020, 0.030), np.eye(3), vec(0.105, 0.105, 0.105)), 0.05)
    d = join(d, ellipsoid(p, vec(-0.085, -0.004, -0.028), np.eye(3), vec(0.095, 0.095, 0.095)), 0.05)
    knot = vec(0.010, 0.128, 0.0)
    around = np.arctan2(p[:, 2] - knot[2], p[:, 0] - knot[0])
    up = smooth(-0.06, 0.11, p[:, 1])
    d = join(d, cone(p, vec(0.008, 0.070, 0), knot, 0.060, 0.021), 0.04)
    star = np.stack([np.cos(around), np.sin(around), p[:, 1] * 2.2], axis=1)
    d -= 0.013 * up * (_folds(star, (0.42, 0.42, 0.9), 81) - 0.42)
    d -= 0.006 * (1 - up) * (_folds(p, (0.07, 0.09, 0.07), 82) - 0.42)
    # The knot and its four ends.
    d = join(d, ellipsoid(p, knot + vec(0, 0.012, 0), np.eye(3), vec(0.030, 0.021, 0.026)), 0.008)
    for a, long, rise in ((0.4, 0.085, 0.035), (2.0, 0.075, 0.050), (3.5, 0.095, 0.020), (5.2, 0.070, 0.045)):
        way = unit(vec(math.cos(a), rise / 0.05, math.sin(a)))
        side = unit(np.cross(way, vec(0, 1, 0)))
        middle = knot + vec(0, 0.012, 0) + way * long * 0.55
        d = join(d, ellipsoid(p, middle, (way, side, np.cross(way, side)), vec(long * 0.62, 0.024, 0.009)), 0.010)
    return d


ROPES = (-0.135, 0.120)


def _roll(p):
    """A blanket, rolled up and tied twice with a rope."""
    r = np.hypot(p[:, 1] / 0.92, p[:, 2])
    turn = np.arctan2(p[:, 2], p[:, 1])
    tight = sum(np.exp(-np.square((p[:, 0] - x) / 0.026)) for x in ROPES)
    big = 0.118 - 0.020 * tight + 0.006 * np.sin(2 * turn + 1.0)
    # The outer edge of the cloth lies on the roll, and its turns are seen at the ends.
    edge = np.mod(turn - 0.9, 2 * math.pi) / (2 * math.pi)
    big = big + 0.010 * edge
    d = np.maximum(r - big, np.abs(p[:, 0] + 0.012 * np.sin(3 * turn)) - 0.265)
    ends = smooth(0.235, 0.262, np.abs(p[:, 0]))
    d += 0.012 * ends * (0.5 + 0.5 * np.cos(2 * math.pi * (r / 0.021 - edge)))
    ring = np.stack([p[:, 0], np.cos(turn) * 0.1, np.sin(turn) * 0.1], axis=1)
    d -= 0.007 * (_folds(ring, (0.050, 0.10, 0.10), 84) - 0.42) * (1.0 + 1.2 * tight)
    for x in ROPES:
        d = np.minimum(d, np.hypot(np.hypot(p[:, 1] / 0.92, p[:, 2]) - 0.1045 - 0.010 * edge, p[:, 0] - x - 0.004 * np.sin(turn)) - 0.0058)
    return d


def _sack(p):
    """A half full sack, tied at its neck."""
    d = ellipsoid(p, vec(0, -0.045, 0), np.eye(3), vec(0.150, 0.150, 0.130))
    d = join(d, ellipsoid(p, vec(0.060, -0.080, 0.020), np.eye(3), vec(0.100, 0.090, 0.100)), 0.04)
    neck = vec(-0.030, 0.135, 0.0)
    d = join(d, cone(p, vec(-0.010, 0.050, 0), neck, 0.090, 0.024), 0.05)
    around = np.arctan2(p[:, 2], p[:, 0] + 0.02)
    up = smooth(-0.02, 0.12, p[:, 1])
    star = np.stack([np.cos(around), np.sin(around), p[:, 1] * 2.0], axis=1)
    d = join(d, cone(p, neck, neck + vec(-0.018, 0.060, 0.0), 0.021, 0.050), 0.012)
    d = np.maximum(d, p[:, 1] - 0.190 - 0.010 * np.sin(3 * around))
    d -= 0.015 * up * (_folds(star, (0.36, 0.36, 1.1), 86) - 0.42)
    d -= 0.008 * (1 - up) * (_folds(p, (0.06, 0.08, 0.06), 87) - 0.42)
    return np.minimum(d, np.hypot(np.hypot(p[:, 0] + 0.030, p[:, 2]) - 0.0265, p[:, 1] - 0.137) - 0.0055)


def _cloth_thing(name, body, slot, color, second, step=0.0080):
    points, faces = surface(body, (-0.30, -0.24, -0.24), (0.30, 0.24, 0.24), step)
    points = settle(body, points)
    normals = slope(body, points, 6e-4)
    air = shade(points, normals, [tree_of(points, faces)], 0.10)
    turn = np.arctan2(points[:, 2], points[:, 0])
    uv = np.stack([turn * 0.15, points[:, 1]], axis=1)
    tone = np.tile(color, (len(points), 1)) * (0.92 + 0.2 * noise(points, 0.08, 88))[:, None]
    tone = np.where(second(points)[:, None], vec(0.46, 0.36, 0.23), tone)
    # figure_laundry.tres is brighter by this number.
    colors = np.concatenate([np.clip(tone * air[:, None] / 2.1, 0, 1), np.ones((len(points), 1))], axis=1)
    make(name, points, faces, normals, colors, uv, np.zeros((len(points), 2)), slot, {}, None, np.full(len(points), 0.30 * math.pi))


def build():
    lantern().build()
    _cloth_thing("Bundle1", _tied, "laundry", vec(0.52, 0.24, 0.17), lambda p: np.zeros(len(p), dtype=bool))
    ropes = lambda p: (np.abs(np.abs(p[:, 0] + 0.0075) - 0.1275) < 0.0085) & (np.hypot(p[:, 1] / 0.92, p[:, 2]) > 0.1065)
    _cloth_thing("Bundle2", _roll, "wool", vec(0.40, 0.39, 0.33), ropes)
    _cloth_thing("Bundle3", _sack, "laundry", vec(0.58, 0.50, 0.36), lambda p: (np.abs(p[:, 1] - 0.137) < 0.007) & (np.hypot(p[:, 0] + 0.03, p[:, 2]) > 0.0265))
