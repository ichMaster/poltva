"""The way back: the old tunnel for the workmen of the waterworks. It runs from the loggia behind the sluice
tower to the main hall, sixty metres in a straight line under the bank, turns once and ends in an opening
high in the corridor beside the bricked-up exit of zone 5.

All sizes come from the solid blocks of level/way_back.tscn. What stands out more than 6 cm has a block of
its own or hangs above people's heads. Ribs of brick divide the tunnel into bays of one length, and each bay
shows something else, so that one sees how far one has come. The objects end at ribs. Those whose names begin
with Things_ are small and are not drawn from far away, see level/way_back.gd.

Its ends belong to others: the reveal of the loggia, z -89.0 to -88.7, and the side passage from x -20.9 to
the tank room to zone_6_tunnels.py, the shaft below the mouth to zone_5.py.
"""

import math
import pathlib
import random
import sys

import numpy as np

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import common  # noqa: E402
import zone_blocks  # noqa: E402
from hall_structure import pieces  # noqa: E402
from props import geo  # noqa: E402
from props.geo import Frame, add, lerp, mul, shade, smoothstep, tint, tube  # noqa: E402
from sluice_hall import masonry  # noqa: E402
from sluice_hall.masonry import (  # noqa: E402
    Vaults, Wall, arched, brickwork, flat, mottled, noise, patch, quoins, rubble, segment, steps, stone)
from tunnels import things, valve_plate  # noqa: E402

WAY = zone_blocks.read("../way_back")
BLOCKS = WAY.blocks
UP, DOWN = (0.0, 1.0, 0.0), (0.0, -1.0, 0.0)


def low(path):
    return tuple(float(v) for v in BLOCKS[path].low)


def high(path):
    return tuple(float(v) for v in BLOCKS[path].high)


# --- Sizes, from the solid blocks ------------------------------------------------------------

FLOOR, END_FLOOR = high("Floor/TunnelFloor")[1], high("Floor/EndFloor")[1]
WEST, EAST = low("Floor/TunnelFloor")[0], high("Floor/TunnelFloor")[0]
START, HALL = low("Floor/TunnelFloor")[2], high("Floor/TunnelFloor")[2]
SLUICE = low("Floor/TurnFloor")[2]                        # the wall of the turn toward the sluice hall
STAIR_X, STAIR_FOOT_X = low("Floor/TurnStair")[0], high("Floor/TurnStair")[0]
MOUTH_X, DROP_X = low("Floor/EndSill")[0], high("Floor/EndSill")[0]
MOUTH_Z = (low("Floor/EndSill")[2], high("Floor/EndSill")[2])
JUNCTION_Z = (low("Floor/JunctionFloor")[2], high("Floor/JunctionFloor")[2])
JUNCTION_STAIR_X = high("Floor/JunctionFloor")[0]
JUNCTION_END_X = high("Walls/JunctionWallFar")[0]         # from here on it is a part of zone_6_tunnels.py
NICHE_Z, NICHE_X = (low("Floor/NicheFloor")[2], high("Floor/NicheFloor")[2]), high("Floor/NicheFloor")[0]
PIPE_TOP, PIPE_END_TOP = high("Props/Pipe")[1], high("Props/PipeInEnd")[1]

# --- What the model adds to them -------------------------------------------------------------

HALF = (EAST - WEST) / 2
MIDDLE, ACROSS = (WEST + EAST) / 2, (SLUICE + HALL) / 2   # of the tunnel, and of its end behind the turn
SPRING, CROWN = 7.45, 8.42
END_SPRING, END_CROWN = 6.8, 7.62
JUNCTION_CROWN = 8.12
BRICK, COURSE = 0.26, 0.075                               # as the brick materials lay them
RIB, RIB_OUT = 0.26, 0.05
FIRST, LAST, COUNT = -76.7, -29.3, 11                     # ribs between the junction and the turn
BAYS = steps(FIRST, LAST, (LAST - FIRST) / COUNT)
RIBS = [START + 0.15, -85.0, -81.3] + BAYS
CUTS = [START, BAYS[0], BAYS[3], BAYS[6], BAYS[9], SLUICE]
END_RIBS = [-15.1, -11.7]
GUTTER = (-24.5, -24.2)
PIPE_X, PIPE_R = WEST + 0.14, 0.11
PIPE_Y, PIPE_END_Y, PIPE_Z = PIPE_TOP - PIPE_R - 0.05, PIPE_END_TOP - PIPE_R - 0.05, HALL - 0.14
# The letter Х of Ukrainian, which looks like the Latin one.
things.LETTERS.setdefault("Х", things.LETTERS["X"])
WHITEWASH = (0.93, 0.92, 0.86)
DUST, CALCITE = "zone_5_mortar", "zone_7_calcite"
DUSTY = (0.36, 0.33, 0.28)


def bay(number):
    """The middle of a bay between the junction and the turn."""
    return (BAYS[number] + BAYS[number + 1]) / 2


NICHE, WET, MARKS, FALLEN, HALF_WAY, LIME, SIDE_ARCH, SHELF, PLAIN, LADDER, NEAR_TURN = (bay(k) for k in range(COUNT))
# The hole in the vault: middle along, middle over the arc, half length and half width.
HOLE = (FALLEN - 0.1, 2.15, 0.85, 0.42)
# Where the faces of the bricks have come off a wall: wall, middle along, middle up, half length, half height.
SPALLED = [("east", WET + 0.7, 6.95, 0.75, 0.36), ("west", FALLEN + 0.9, 7.05, 0.6, 0.26), ("east", LIME + 0.9, 6.7, 0.7, 0.3),
           ("east", PLAIN + 0.6, 7.0, 0.8, 0.3), ("west", LADDER - 0.4, 7.1, 0.7, 0.24), ("east", NEAR_TURN - 0.2, 6.85, 0.55, 0.32)]
ARCH_HALF, ARCH_SPRING, ARCH_CROWN, ARCH_DEEP = 0.78, 6.98, 7.38, 0.1

# What has run down the walls: wall, along, top, half width, length, the share of red, green and blue it takes.
RED, BLACK = (0.2, 0.5, 0.66), (0.55, 0.55, 0.55)
STREAKS = []


# --- Tints -----------------------------------------------------------------------------------

def floor_below(p):
    if p[0] > STAIR_FOOT_X:
        return END_FLOOR
    if p[0] > STAIR_X and p[2] > SLUICE - 0.5:
        return lerp(FLOOR, END_FLOOR, (p[0] - STAIR_X) / (STAIR_FOOT_X - STAIR_X))
    return FLOOR


def weather(p):
    """Old brickwork that has never stood in water: soot of the lamps above, dirt at the foot, dark places
    where it drips through."""
    x, y, z = map(float, p)
    k = 0.92 + 0.13 * noise(x, y, z, 0.28) + 0.1 * noise(x, y, z, 1.1)
    k *= 1 - 0.34 * smoothstep(0.45, 0.0, y - floor_below(p) + 0.12 * noise(x, 2, z, 1.4))
    k *= 1 - 0.2 * smoothstep(7.9, 8.4, y)
    red = green = blue = k
    for wall, at, top, half, long, takes in STREAKS:
        place, axis = SIDES[wall].place, SIDES[wall].axis
        along, away = (z, x) if axis == "z" else (x, z)
        off = abs(along - at + 0.05 * noise(along, y, at, 2.0))
        if abs(away - place) > 0.12 or off > half or not top - long < y < top + 0.05:
            continue
        strength = smoothstep(half, half * 0.2, off) * smoothstep(top - long, top - long * 0.25, y)
        red, green, blue = (c * (1 - t * strength) for c, t in zip((red, green, blue), takes))
    return red, green * 0.985, blue * 0.95


def floor_tint(p):
    """Dirty along the walls, and worn paler where people have walked."""
    x, _, z = map(float, p)
    k = 0.72 + 0.12 * noise(x, 0, z, 0.33) + 0.1 * noise(x, 0, z, 1.2)
    off = abs(z - ACROSS) if x > EAST and z > SLUICE - 0.1 else abs(z - sum(JUNCTION_Z) / 2) if x > EAST else abs(x - (MIDDLE + 0.2))
    k *= 1 + 0.36 * smoothstep(0.75, 0.1, off + 0.2 * noise(x, 3, z, 0.8))
    return k, k * 0.98, k * 0.93


# --- Places on the walls and vaults ------------------------------------------------------------

class Barrel:
    """A vault over a room that runs along x or z: half an ellipse. The angle is 0 at the foot at the lower
    place across and pi at the other one."""

    def __init__(self, axis, middle, half, spring, crown):
        self.axis, self.middle, self.half, self.spring, self.rise = axis, middle, half, spring, crown - spring
        self.angles = np.linspace(0, math.pi, 721)
        x, y = -half * np.cos(self.angles), self.rise * np.sin(self.angles)
        self.lengths = np.concatenate([[0], np.cumsum(np.hypot(np.diff(x), np.diff(y)))])
        self.long = float(self.lengths[-1])

    def metres(self, angle):
        return float(np.interp(angle, self.angles, self.lengths))

    def angle(self, metres):
        return float(np.interp(metres, self.lengths, self.angles))

    def height(self, off):
        """Above its foot, so far from the middle."""
        return self.rise * math.sqrt(max(0.0, 1 - (off / self.half) ** 2))

    def at(self, angle, along, out=0.0):
        across, up = self.middle - self.half * math.cos(angle), self.spring + self.rise * math.sin(angle)
        # The same unevenness as that of a masonry.Wall, so that the two meet without a gap.
        out += 0.009 * noise(across, up, along, 0.4) + 0.005 * noise(across, up, along, 1.3) - 0.004
        n = (math.cos(angle) / self.half, -math.sin(angle) / self.rise)
        long = math.hypot(*n)
        across, up = across + n[0] / long * out, up + n[1] / long * out
        return (across, up, along) if self.axis == "z" else (along, up, across)

    def inward(self, p):
        across = p[0] if self.axis == "z" else p[2]
        to = self.middle - across
        return (to, self.spring - p[1] - 0.02, 0.0) if self.axis == "z" else (0.0, self.spring - p[1] - 0.02, to)


class Side:
    """A wall and the foot of the vault above it as one surface: along, up over the surface, out of it."""

    def __init__(self, wall, barrel):
        self.wall, self.barrel = wall, barrel
        self.axis, self.place, self.facing, self.normal = wall.axis, wall.place, wall.facing, wall.normal

    def __call__(self, a, b, out=0.0):
        if b <= self.barrel.spring:
            return self.wall(a, b, out)
        angle = self.barrel.angle(b - self.barrel.spring)
        return self.barrel.at(angle if self.facing > 0 else math.pi - angle, a, out)


TUNNEL = Barrel("z", MIDDLE, HALF, SPRING, CROWN)
TURN = Barrel("x", ACROSS, HALF, SPRING, CROWN)
END = Barrel("x", ACROSS, HALF, END_SPRING, END_CROWN)
JUNCTION = Barrel("x", sum(JUNCTION_Z) / 2, (JUNCTION_Z[1] - JUNCTION_Z[0]) / 2, SPRING, JUNCTION_CROWN)
SIDES = {"west": Side(Wall("z", WEST, 1), TUNNEL), "east": Side(Wall("z", EAST, -1), TUNNEL),
         "hall": Side(Wall("x", HALL, -1), TURN), "sluice": Side(Wall("x", SLUICE, 1), TURN),
         "end_hall": Side(Wall("x", HALL, -1), END), "end_sluice": Side(Wall("x", SLUICE, 1), END)}


class Model:
    def __init__(self):
        self.batch = geo.Batch()
        self.vaults = Vaults(self.batch)

    def part(self, name, material):
        return self.batch.part(name, material)

    @staticmethod
    def piece(z):
        """The number of the piece of the tunnel in which a place lies, from 1."""
        return 1 + sum(z > cut for cut in CUTS[1:-1])

    def shell(self, z, material):
        return self.part(f"Tunnel_{self.piece(z)}", material)

    def thing(self, z, material):
        return self.part(f"Things_{self.piece(z)}", material)

    def lay(self, name, rows, metres, facing, colour=1.0):
        self.vaults.add(name, rows, metres, facing, colour)


# --- Walls, vaults, floors ---------------------------------------------------------------------

def is_missing(a, b, hole):
    """Whether the brick at a place has fallen out of a hole: middle a, middle b, half a, half b."""
    odd = math.floor(b / COURSE + 1e-6) % 2
    lot = math.floor(a / BRICK + 0.5 * odd + 1e-6)
    a, b = (lot + 0.5 - 0.5 * odd) * BRICK, (math.floor(b / COURSE + 1e-6) + 0.5) * COURSE
    off = math.hypot((a - hole[0]) / hole[2], (b - hole[1]) / hole[3])
    return off + 0.42 * noise(a, b, hole[0], 2.6) + 0.2 * noise(a, b, hole[1], 9.0) < 0.78


def broken(add_patch, frame, a, b, hole, deep, inside_tint=0.42):
    """A field of brickwork, a and b as (from, to), out of which bricks have fallen. Its edges lie on joints.
    add_patch(rows, metres, facing, colour) lays a sheet, frame(a, b, out) gives its places."""
    columns = [round(a[0] + BRICK / 2 * i, 5) for i in range(round((a[1] - a[0]) / BRICK * 2) + 1)]
    lines = [round(b[0] + COURSE * i, 5) for i in range(round((b[1] - b[0]) / COURSE) + 1)]
    gone = [[is_missing((c0 + c1) / 2, (r0 + r1) / 2, hole) for c0, c1 in zip(columns, columns[1:])] for r0, r1 in zip(lines, lines[1:])]

    def is_gone(r, c):
        return 0 <= r < len(gone) and 0 <= c < len(gone[0]) and gone[r][c]
    for r, (r0, r1) in enumerate(zip(lines, lines[1:])):
        c = 0
        while c < len(gone[0]):
            stop = c + 1
            while stop < len(gone[0]) and gone[r][stop] == gone[r][c] and (stop - c) * BRICK / 2 < 0.5:
                stop += 1
            out = -deep * (0.92 + 0.16 * noise(c, r, 0, 0.9)) if gone[r][c] else 0.0
            places = (columns[c], columns[stop])
            rows = [[frame(p, q, out) for p in places] for q in (r0, r1)]
            middle = frame(sum(places) / 2, (r0 + r1) / 2, 0.0)
            front = frame(sum(places) / 2, (r0 + r1) / 2, 0.1)
            facing = geo.sub(front, middle)
            metres = [[(p, q) for p in places] for q in (r0, r1)]
            add_patch(rows, metres, facing, inside_tint if gone[r][c] else 1.0)
            if gone[r][c]:
                # The bricks inside lie at different depths. This is seen between them.
                add_patch([[frame(p, q, -deep * 1.14) for p in places] for q in (r0, r1)], metres, facing, inside_tint * 0.4)
            c = stop
    # The sides of the bricks that are still there.
    for r in range(len(gone)):
        for c in range(len(gone[0])):
            if not gone[r][c]:
                continue
            c0, c1, r0, r1 = columns[c], columns[c + 1], lines[r], lines[r + 1]
            for (dr, dc), edge in (((0, -1), ((c0, r0), (c0, r1))), ((0, 1), ((c1, r0), (c1, r1))), ((-1, 0), ((c0, r0), (c1, r0))), ((1, 0), ((c0, r1), (c1, r1)))):
                if is_gone(r + dr, c + dc):
                    continue
                rows = [[frame(p, q, out) for p, q in edge] for out in (0.0, -deep * 1.2)]
                centre, border = frame((c0 + c1) / 2, (r0 + r1) / 2, 0.0), frame((edge[0][0] + edge[1][0]) / 2, (edge[0][1] + edge[1][1]) / 2, 0.0)
                add_patch(rows, [[(c0 + 0.03 + 0.05 * k, r0 + 0.012 + 0.04 * v) for k in range(2)] for v in range(2)], geo.sub(centre, border), 0.62)


def on_joints(a, half, unit):
    """The nearest places on joints around a - half and a + half."""
    return math.floor((a - half) / unit) * unit, math.ceil((a + half) / unit) * unit


def wall_with(model, side, a0, a1, bottom, top, openings=()):
    """A wall of a bay. openings are outlines that begin and end at its foot, from lower to greater a."""
    wall, part = SIDES[side].wall, model.shell((a0 + a1) / 2, "brick_wall")
    holes = []
    for name, a, b, half_a, half_b in SPALLED:
        if name != side or not a0 < a < a1:
            continue
        span_a, span_b = on_joints(a, half_a * 1.35, BRICK), on_joints(b, half_b * 1.35, COURSE)
        holes.append([(span_a[0], span_b[0]), (span_a[1], span_b[0]), (span_a[1], span_b[1]), (span_a[0], span_b[1])])
        broken(lambda rows, _, facing, colour: patch(part, rows, facing, colour, False), wall, span_a, span_b, (a, b, half_a, half_b), 0.035, 0.7)
    if not holes and not openings:
        patch(part, [[wall(a, b) for a in steps(a0, a1, 0.3)] for b in [bottom, bottom + 0.12] + steps(bottom + 0.12, top, 0.3)[1:]], wall.normal)
        return
    outline = [(a0, bottom)] + [q for opening in openings for q in opening] + [(a1, bottom), (a1, top), (a0, top)]
    brickwork(part, wall, outline, holes, 1.0, 0.33)


def build_tunnel_walls(model, rng):
    lines = [START] + RIBS[1:] + [SLUICE]
    for a0, a1 in zip(lines, lines[1:]):
        middle, foot = (a0 + a1) / 2, FLOOR - 0.03
        wall_with(model, "west", a0, a1, foot, SPRING + 0.05)
        openings = []
        if a0 < JUNCTION_Z[0] < a1:
            z0, z1 = JUNCTION_Z
            openings.append([(z0, foot), (z0, SPRING + 0.05), (z1, SPRING + 0.05), (z1, foot)])
        if a0 < NICHE_Z[0] < a1:
            openings.append(niche_outline(foot))
        if a0 < SIDE_ARCH < a1:
            openings.append(arch_outline(SIDE_ARCH, ARCH_HALF, ARCH_SPRING, ARCH_CROWN, foot))
        if a0 < JUNCTION_Z[0] < a1:
            part, wall = model.shell(middle, "brick_wall"), SIDES["east"].wall
            for span in ((a0, JUNCTION_Z[0]), (JUNCTION_Z[1], a1)):
                patch(part, [[wall(a, b) for a in steps(*span, 0.3)] for b in steps(foot, SPRING + 0.05, 0.3)], wall.normal)
        else:
            wall_with(model, "east", a0, a1, foot, SPRING + 0.05, openings)


def arch_outline(middle, half, spring, crown, foot):
    curve = [(middle + a, spring + b) for a, b in segment(half, crown - spring, 12)]
    return [(middle - half, foot)] + curve + [(middle + half, foot)]


NICHE_SPRING, NICHE_CROWN = 7.42, 7.9


def niche_outline(foot):
    """The niche is higher than the foot of the vault: the wall is open up to it, and its head cuts the vault."""
    z0, z1 = NICHE_Z
    return [(z0, foot), (z0, SPRING + 0.05), (z1, SPRING + 0.05), (z1, foot)]


def cut_at(z, middle, half, rise):
    """Where the vault ends above an opening in the east wall, whose head is an ellipse: an angle of the vault."""
    off = (z - middle) / half
    if abs(off) >= 1:
        return math.pi
    return math.pi - math.asin(min(1.0, rise * math.sqrt(1 - off * off) / TUNNEL.rise))


def build_tunnel_vault(model, rng):
    """One sheet per bay. Two openings cut it from the side, and out of one bay bricks have fallen."""
    def colour(p):
        k = 0.88 + 0.16 * noise(*p, 0.5) + 0.12 * noise(*p, 1.7) + 0.24 * max(0.0, noise(p[0], 6, p[2], 0.35) - 0.12)
        k *= 1 - 0.28 * smoothstep(8.1, 8.42, p[1]) * (0.7 + 0.6 * noise(p[0], 9, p[2], 0.4))
        return k, k * 0.98, k * 0.94
    lines = [START] + RIBS[1:] + [SLUICE + 0.03]
    for a0, a1 in zip(lines, lines[1:]):
        name = f"Tunnel_{model.piece((a0 + a1) / 2)}_Vault"
        columns, cut = steps(a0, a1, 0.45), lambda z: math.pi
        if a0 < HOLE[0] < a1:
            build_hole(model, name, a0, a1, colour)
            continue
        for opening, half, rise in ((JUNCTION_Z, JUNCTION.half, JUNCTION.rise), (NICHE_Z, (NICHE_Z[1] - NICHE_Z[0]) / 2, NICHE_CROWN - SPRING)):
            if a0 < opening[0] < a1:
                middle = sum(opening) / 2
                rounded = [middle - half * math.cos(t) for t in steps(0, math.pi, math.pi / 14)]
                columns = steps(a0, opening[0], 0.45)[:-1] + rounded + steps(opening[1], a1, 0.45)[1:]

                def cut(z, m=middle, h=half, r=rise):
                    return cut_at(z, m, h, r)
        rows, metres = [], []
        for t in steps(0, 1, 1 / 22):
            angles = [t * cut(z) for z in columns]
            rows.append([TUNNEL.at(angle, z) for angle, z in zip(angles, columns)])
            metres.append([(z, TUNNEL.metres(angle)) for angle, z in zip(angles, columns)])
        model.lay(name, rows, metres, TUNNEL.inward, colour)


def build_hole(model, name, a0, a1, colour):
    def frame(a, b, out):
        return TUNNEL.at(TUNNEL.angle(b), a, out)

    def lay(rows, metres, facing, k=1.0):
        model.lay(name, rows, metres, facing, (lambda p: shade(colour(p), k)) if isinstance(k, float) else k)
    span_a, span_b = on_joints(HOLE[0], HOLE[2] * 1.35, BRICK), on_joints(HOLE[1], HOLE[3] * 1.35, COURSE)
    broken(lay, frame, span_a, span_b, HOLE, 0.12, 0.36)
    up = steps(0, span_b[0], 0.15), steps(*span_b, 0.15), steps(span_b[1], TUNNEL.long, 0.15)
    for z, b in (((a0, a1), up[0]), ((a0, span_a[0]), up[1]), ((span_a[1], a1), up[1]), ((a0, a1), up[2])):
        columns = steps(*z, 0.45)
        lay([[frame(a, q, 0.0) for a in columns] for q in b], [[(a, q) for a in columns] for q in b], TUNNEL.inward)


def build_rib(model, name, barrel, sides, at, floor, lowest=None, openings=()):
    """A band of brickwork over both walls and the vault. openings are sides on which it has no foot."""
    foot = floor - 0.02
    # Every place as (point at an out, metres over the band).
    line = []
    tall = barrel.spring - foot
    for b in steps(foot, barrel.spring, 0.4):
        line.append((lambda along, out, y=b: sides[0].wall(along, y, out), b - foot))
    for angle in steps(0, math.pi, math.pi / 22)[1:-1]:
        line.append((lambda along, out, t=angle: barrel.at(t, along, out), tall + barrel.metres(angle)))
    for b in steps(barrel.spring, foot, 0.4):
        line.append((lambda along, out, y=b: sides[1].wall(along, y, out), tall + barrel.long + barrel.spring - b))

    def colour(p):
        k = 0.84 + 0.2 * noise(*p, 0.8) + 0.1 * noise(*p, 2.3)
        k *= 1 - 0.3 * smoothstep(0.4, 0.0, p[1] - floor)
        return k, k * 0.97, k * 0.91
    a, b = at - RIB / 2, at + RIB / 2

    def inward(p):
        return barrel.inward((p[0], max(p[1], barrel.spring), p[2]))
    model.lay(name, [[place(z, RIB_OUT) for z in (a, b)] for place, _ in line], [[(0.0, m), (RIB, m)] for _, m in line], inward, colour)
    for z, to in ((a, -1.0), (b, 1.0)):
        facing = (0.0, 0.0, to) if barrel.axis == "z" else (to, 0.0, 0.0)
        model.lay(name, [[place(z, out) for out in (RIB_OUT, -0.02)] for place, _ in line], [[(0.0, m), (0.07, m)] for _, m in line], facing, lambda p: shade(colour(p), 0.75))


def build_ribs(model, rng):
    for z in RIBS:
        name = f"Tunnel_{model.piece(z)}"
        build_rib(model, name + "_Vault", TUNNEL, (SIDES["west"], SIDES["east"]), z, FLOOR)
        for side in ("west", "east"):
            stone(model.shell(z, "stone"), SIDES[side].wall, (z - 0.2, z + 0.2), (FLOOR - 0.02, FLOOR + 0.27 + rng.uniform(-0.02, 0.03)), (-0.03, 0.058),
                  mottled(rng, 0.85, 0.14), 0.02)


def floor_y(x, z, y=FLOOR):
    """Paving that has settled a little and is worn in the middle of the way."""
    return y - 0.005 + 0.008 * noise(x, 1, z, 0.45) + 0.004 * noise(x, 1, z, 1.4)


def build_tunnel_floor(model, rng):
    """Slabs, and between two rows of kerb stones a gutter in which no water has run for a long time."""
    kerb = 0.13
    lines = [START] + RIBS[1:] + [HALL]
    for a0, a1 in zip(lines, lines[1:]):
        middle, z = (a0 + a1) / 2, steps(a0, a1, 0.45)
        part = model.shell(min(middle, SLUICE - 1), "stone")
        for x0, x1 in ((WEST - 0.03, GUTTER[0] - kerb), (GUTTER[1] + kerb, EAST + 0.02)):
            patch(part, [[(x, floor_y(x, one), one) for x in steps(x0, x1, 0.33)] for one in z], UP, floor_tint)
        profile = ((GUTTER[0] - kerb - 0.12, -0.035), (GUTTER[0], -0.035), (GUTTER[0] + 0.02, -0.085), (sum(GUTTER) / 2, -0.095), (GUTTER[1] - 0.02, -0.085), (GUTTER[1], -0.035), (GUTTER[1] + kerb + 0.12, -0.035))

        def dirty(p):
            k = 0.4 + 0.12 * noise(p[0], 0, p[2], 1.3)
            return k, k * 0.95, k * 0.84
        end = [one for one in z if one <= ACROSS - 0.2] + ([ACROSS - 0.2] if a1 == HALL else [])
        patch(part, [[(x, FLOOR + y + 0.006 * noise(x, 2, one, 2.0), one) for x, y in profile] for one in end], UP, dirty)
    # What has dried in it.
    for z0, z1 in zip(CUTS, CUTS[1:]):
        rows = [[(x, FLOOR - 0.088 + 0.028 * max(-0.4, noise(x, 0, z, 0.6) + 0.3 * noise(x, 0, z, 3.0)) - 0.05 * (abs(x - sum(GUTTER) / 2) / 0.14) ** 4, z)
                 for x in steps(GUTTER[0] + 0.01, GUTTER[1] - 0.01, 0.07)] for z in steps(z0, z1, 0.3)]
        patch(model.shell((z0 + z1) / 2, DUST), rows, UP, lambda p: shade(DUSTY, 0.6 + 0.3 * noise(p[0], 0, p[2], 1.2)))
    for x0, x1 in ((GUTTER[0] - kerb, GUTTER[0]), (GUTTER[1], GUTTER[1] + kerb)):
        cuts = pieces(START, ACROSS - 0.2, 0.7, 1.3, rng)
        for a, b in zip(cuts, cuts[1:]):
            lift, middle = rng.uniform(-0.006, 0.006), (a + b) / 2
            stone(model.shell(min(middle, SLUICE - 1), "stone"), lambda p, q, c: (q, FLOOR + c, p), (a + 0.005, b - 0.005), (x0 + 0.003, x1 - 0.003), (-0.08, 0.004 + lift),
                  mottled(rng, 0.8, 0.16), 0.014)
    # A stone closes it toward the loggia, and before the wall of the turn it ends in a grating.
    stone(model.shell(START, "stone"), lambda p, q, c: (p, FLOOR + c, q), (GUTTER[0] - 0.02, GUTTER[1] + 0.02), (START - 0.02, START + 0.16), (-0.12, 0.002), mottled(rng, 0.85, 0.1), 0.012)
    for x0, x1 in ((GUTTER[0] - kerb - 0.02, GUTTER[0] - 0.02), (GUTTER[1] + 0.02, GUTTER[1] + kerb + 0.02)):
        patch(model.shell(SLUICE - 1, "stone"), [[(x, floor_y(x, z), z) for x in (x0, x1)] for z in (ACROSS - 0.24, ACROSS, ACROSS + 0.16)], UP, floor_tint)
    iron = model.shell(SLUICE - 1, "rust")
    for x in steps(GUTTER[0] - 0.02, GUTTER[1] + 0.02, 0.05):
        geo.beam(iron, (x, FLOOR - 0.004, ACROSS - 0.21), (x, FLOOR - 0.004, ACROSS + 0.14), 0.014, 0.02, (0.7, 0.62, 0.56), ends=True)
    flat(iron, [(GUTTER[0] - 0.03, FLOOR - 0.03, ACROSS - 0.2), (GUTTER[1] + 0.03, FLOOR - 0.03, ACROSS - 0.2), (GUTTER[1] + 0.03, FLOOR - 0.03, ACROSS + 0.15),
                (GUTTER[0] - 0.03, FLOOR - 0.03, ACROSS + 0.15)], UP, lambda p: (0.04, 0.035, 0.03))
    patch(model.shell(SLUICE - 1, "stone"), [[(x, floor_y(x, z), z) for x in steps(GUTTER[0] - kerb, GUTTER[1] + kerb, 0.3)] for z in steps(ACROSS + 0.13, HALL + 0.02, 0.3)], UP, floor_tint)


def dust_along(part, side, a0, a1, floor, rng, wide=0.3, tall=0.05):
    """Fallen mortar and dust along the foot of a wall."""
    seed, wall = rng.uniform(0, 40), SIDES[side].wall
    rows = []
    for out, up in ((-0.01, 1.0), (0.35, 0.7), (0.75, 0.25), (1.0, -0.14)):
        row = []
        for a in steps(a0, a1, 0.28):
            k = 0.5 + 0.8 * max(-0.5, noise(a, seed, 0, 0.9) + 0.4 * noise(a, seed, 4, 3.0))
            x, _, z = wall(a, floor, wide * out * k)
            row.append((x, floor + max(-0.012, tall * up * k), z))
        rows.append(row)
    patch(part, rows, UP, lambda p: shade(DUSTY, 0.85 + 0.35 * noise(p[0], 0, p[2], 1.5)))


# --- Junction, turn and end ----------------------------------------------------------------------

def stairs(part, block, count, rng, first=0):
    """Worn steps of stone over a ramp, from the lowest or from a later one."""
    half = block.size / 2

    def at(x, y, z):
        return tuple(float(c) for c in block.center + block.basis @ np.array([x, y, z]))
    rise, run = 2 * half[1] / count, 2 * half[2] / count
    for i in range(first, count):
        top, front = -half[1] + rise * (i + 1), half[2] - run * i - run * 0.5 + 0.02
        back = max(front - run - 0.06, -half[2])
        level, rows = mottled(rng, 0.85, 0.14), []
        for x in steps(-half[0] - 0.01, half[0] + 0.01, 0.2):
            t = top + 0.006 - 0.022 * max(0.0, math.sin(math.pi * (x + half[0]) / (2 * half[0]))) ** 2 + 0.004 * noise(x, i, 0, 2.0)
            rows.append([at(x, t, back), at(x, t, front - 0.05), at(x, t - 0.006, front - 0.02), at(x, t - 0.028, front), at(x, top - rise - 0.03, front - 0.006)])
        centre, tread = at(0, top - 0.3, front - 0.3), float(block.center[1]) + top - rise * 0.6
        patch(part, rows, lambda p, c=centre: (p[0] - c[0], p[1] - c[1], p[2] - c[2]), lambda p, k=level, t=tread: mul(k, 0.5 if p[1] < t else 0.95))


def build_junction(model, rng):
    """The side passage to the tank room, down to the fifth of its six steps. Its vault cuts that of the
    tunnel."""
    name = "Junction"
    bricks, stones = model.part(name, "brick_wall"), model.part(name, "stone")
    foot, stop = low("Floor/JunctionStair")[1] - 0.05, JUNCTION_END_X
    for wall in (Wall("x", JUNCTION_Z[0], 1), Wall("x", JUNCTION_Z[1], -1)):
        patch(bricks, [[wall(x, y) for x in steps(EAST, stop, 0.3)] for y in steps(foot, SPRING + 0.03, 0.3)], wall.normal)
    rows, metres = [], []
    for angle in steps(0, math.pi, math.pi / 14):
        reach = TUNNEL.half * math.sqrt(1 - (JUNCTION.rise * math.sin(angle) / TUNNEL.rise) ** 2)
        line = [lerp(MIDDLE + reach, stop, t) for t in steps(0, 1, 1 / 6)]
        rows.append([JUNCTION.at(angle, x) for x in line])
        metres.append([(x, JUNCTION.metres(angle)) for x in line])
    model.lay(name + "_Vault", rows, metres, JUNCTION.inward, lambda p: shade(weather(p), 0.9))
    # The part toward the tank room has a higher vault. Between the two is a wall.
    curve = [JUNCTION.at(angle, stop) for angle in steps(0, math.pi, math.pi / 14)]
    patch(bricks, [curve, [(x, 8.24, z) for x, _, z in curve]], (1, 0, 0), 0.8)
    ends = Wall("z", stop, 1)
    for z0, z1 in ((JUNCTION_Z[0] - 0.02, curve[0][2] + 0.001), (curve[-1][2] - 0.001, JUNCTION_Z[1] + 0.02)):
        patch(bricks, [[ends(z, y) for z in (z0, z1)] for y in (SPRING - 0.02, 8.24)], ends.normal, 0.8)
    patch(stones, [[(x, floor_y(x, z), z) for x in steps(EAST + 0.02, JUNCTION_STAIR_X + 0.02, 0.3)] for z in steps(JUNCTION_Z[0] - 0.02, JUNCTION_Z[1] + 0.02, 0.3)], UP, floor_tint)
    block = BLOCKS["Floor/JunctionStair"]
    stairs(stones, block, 6, rng, 4)
    # The last of the fourth step, which the other model begins.
    y = low("Floor/JunctionStair")[1] + 0.6
    patch(stones, [[(x, y, z) for x in (stop - 0.07, stop)] for z in steps(JUNCTION_Z[0] - 0.01, JUNCTION_Z[1] + 0.01, 0.3)], UP, 0.8)
    quoins(stones, SIDES["east"].wall, [(JUNCTION_Z[0], -1), (JUNCTION_Z[1], 1)], FLOOR - 0.02, SPRING, rng, 0.03, (0.36, 0.22), (0.4, 0.4))
    # A ring of bricks on edge where the two vaults meet.
    ring_of_headers(bricks, JUNCTION.middle, JUNCTION.half, JUNCTION.rise, rng)


def ring_of_headers(part, middle, half, rise, rng, count=27):
    """Bricks on edge around an opening that cuts the vault of the tunnel."""
    curve = Barrel("x", middle, half, SPRING, SPRING + rise)
    for i in range(count):
        t0, t1 = curve.angle(curve.long * (i + 0.06) / count), curve.angle(curve.long * (i + 0.94) / count)

        def place(t, r, c):
            """Around the opening, away from it, out of the vault of the tunnel."""
            z, y = middle - (half + r) * math.cos(t), (rise + r) * math.sin(t)
            angle = math.pi - math.asin(min(0.999, max(0.0, y) / TUNNEL.rise))
            return TUNNEL.at(angle, z, c)
        slip = rng.uniform(-0.006, 0.006)
        stone(part, place, (t0, t1), (-0.012, 0.12 + slip), (-0.05, 0.022 + slip * 0.6), mottled(rng, 0.92, 0.18), 0.006)


def build_niche(model, rng):
    """A place to stand aside when a barrow came. A bench of stone in it."""
    part, stones = model.shell(NICHE, "brick_wall"), model.shell(NICHE, "stone")
    z0, z1 = NICHE_Z
    middle, half = (z0 + z1) / 2, (z1 - z0) / 2
    rise = NICHE_CROWN - SPRING
    for wall in (Wall("x", z0, 1), Wall("x", z1, -1)):
        patch(part, [[wall(x, y) for x in steps(EAST, NICHE_X + 0.02, 0.26)] for y in steps(FLOOR - 0.03, SPRING, 0.3)], wall.normal, 0.8)
    back = Wall("z", NICHE_X, -1)
    patch(part, [[back(z, y) for z in steps(z0 - 0.02, z1 + 0.02, 0.26)] for y in steps(FLOOR - 0.03, NICHE_CROWN + 0.05, 0.3)], back.normal, 0.7)
    head = Barrel("x", middle, half, SPRING, NICHE_CROWN)
    rows, metres = [], []
    for angle in steps(0, math.pi, math.pi / 12):
        reach = TUNNEL.half * math.sqrt(1 - (rise * math.sin(angle) / TUNNEL.rise) ** 2)
        line = [lerp(MIDDLE + reach, NICHE_X + 0.02, t) for t in (0, 0.5, 1)]
        rows.append([head.at(angle, x) for x in line])
        metres.append([(x, head.metres(angle)) for x in line])
    model.lay(f"Tunnel_{model.piece(NICHE)}_Vault", rows, metres, head.inward, lambda p: shade(weather(p), 0.72))
    ring_of_headers(part, middle, half, rise, rng, 21)
    patch(stones, [[(x, floor_y(x, z), z) for x in steps(EAST + 0.02, NICHE_X + 0.02, 0.2)] for z in steps(z0 - 0.02, z1 + 0.02, 0.26)], UP, lambda p: shade(floor_tint(p), 0.8))
    bench_x, bench_y = low("Props/NicheBench")[0], high("Props/NicheBench")[1]
    stone(stones, lambda z, x, c: (x, bench_y - 0.1 + c, z), (z0 + 0.004, z1 - 0.004), (bench_x - 0.035, NICHE_X + 0.02), (0.0, 0.1), mottled(rng, 0.95), 0.016, True)
    front = Wall("z", bench_x, -1)
    patch(part, [[front(z, y) for z in steps(z0, z1, 0.3)] for y in (FLOOR - 0.03, bench_y - 0.09)], front.normal, 0.7)
    dust_along(model.thing(NICHE, DUST), "east", z0 + 0.02, z1 - 0.02, FLOOR, rng, 0.12, 0.02)
    # Where a lamp has stood for years.
    things.crust(model.thing(NICHE, "paint"), Wall("z", NICHE_X, -1), middle - 0.2, 7.18, 0.3, 0.8, rng, (0.06, 0.055, 0.05), 0.003, 14, 0.4)


def groin(model, name):
    """Over the turn the two vaults meet: four webs, each a part of one of them."""
    def web(barrel, to):
        rows, metres = [], []
        # From the outside in: with the middle first, where all points are one, the first faces would be inside out.
        for t in reversed(steps(0, 1, 0.1)):
            half = HALF * t
            angles = [math.acos(max(-1.0, min(1.0, -off * half / HALF))) for off in steps(-1, 1, 0.125)]
            along = (ACROSS if barrel.axis == "z" else MIDDLE) + to * half
            rows.append([barrel.at(angle, along) for angle in angles])
            metres.append([(along, barrel.metres(angle)) for angle in angles])
        model.lay(name, rows, metres, lambda p: (0.0, -1.0, 0.0), lambda p: shade(weather(p), 0.95))
    web(TUNNEL, -1)
    web(TUNNEL, 1)
    web(Barrel("x", ACROSS, HALF, SPRING, CROWN), 1)
    web(Barrel("x", ACROSS, HALF, SPRING, CROWN), -1)


def build_turn(model, rng):
    name = "Turn"
    bricks, stones = model.part(name, "brick_wall"), model.part(name, "stone")
    for wall, a0, a1, bottom, top in ((SIDES["west"].wall, SLUICE, HALL + 0.02, FLOOR - 0.03, CROWN + 0.02), (SIDES["hall"].wall, WEST - 0.02, EAST, FLOOR - 0.03, CROWN + 0.02),
                                      (SIDES["hall"].wall, EAST, STAIR_FOOT_X, END_FLOOR - 0.03, SPRING + 0.05), (SIDES["sluice"].wall, EAST, STAIR_FOOT_X, END_FLOOR - 0.03, SPRING + 0.05)):
        patch(bricks, [[wall(a, b) for a in steps(a0, a1, 0.3)] for b in steps(bottom, top, 0.3)], wall.normal)
    groin(model, name + "_Vault")
    columns, angles = steps(EAST, STAIR_FOOT_X, 0.45), steps(0, math.pi, math.pi / 22)
    model.lay(name + "_Vault", [[TURN.at(t, x) for x in columns] for t in angles], [[(x, TURN.metres(t)) for x in columns] for t in angles], TURN.inward, lambda p: shade(weather(p), 0.95))
    build_rib(model, name + "_Vault", TURN, (SIDES["sluice"], SIDES["hall"]), EAST + 0.16, FLOOR)
    patch(stones, [[(x, floor_y(x, z), z) for x in steps(EAST + 0.02, STAIR_X + 0.02, 0.33)] for z in steps(SLUICE - 0.02, HALL + 0.02, 0.33)], UP, floor_tint)
    stairs(stones, BLOCKS["Floor/TurnStair"], 5, rng)
    # At the foot of the steps the tunnel is lower: a wall over an arch of stones.
    face = Wall("z", STAIR_FOOT_X, -1)
    curve = [(ACROSS + a, END_SPRING + b) for a, b in ellipse(HALF, END_CROWN - END_SPRING)]
    brickwork(bricks, face, [(SLUICE - 0.02, END_SPRING)] + curve + [(HALL + 0.02, END_SPRING), (HALL + 0.02, CROWN + 0.03), (SLUICE - 0.02, CROWN + 0.03)], (), 0.95, 0.35)
    ring_of_stones(stones, face, END, rng, 15, 0.3)


def ellipse(half, rise, count=20):
    return [(-half * math.cos(t), rise * math.sin(t)) for t in steps(0, math.pi, math.pi / count)]


def ring_of_stones(part, face, barrel, rng, count, wide, out=0.045):
    """Dressed stones around the mouth of a vault."""
    for i in range(count):
        t0, t1 = barrel.angle(barrel.long * i / count), barrel.angle(barrel.long * (i + 1) / count)
        key = i == count // 2

        def place(t, r, c):
            return face(barrel.middle - (barrel.half + r) * math.cos(t), barrel.spring + (barrel.rise + r) * math.sin(t), c)
        gap = 0.004
        stone(part, place, (t0 + gap, t1 - gap), (-0.008, wide + (0.07 if key else rng.uniform(-0.01, 0.01))), (-0.12, out + (0.02 if key else rng.uniform(-0.007, 0.007))),
              mottled(rng, 0.92, 0.16), 0.014)


def build_end(model, rng):
    """The lowest part, down to the mouth above the corridor."""
    name = "End"
    bricks, stones = model.part(name, "brick_wall"), model.part(name, "stone")
    for side in ("end_hall", "end_sluice"):
        wall = SIDES[side].wall
        patch(bricks, [[wall(a, b) for a in steps(STAIR_FOOT_X, MOUTH_X, 0.3)] for b in steps(END_FLOOR - 0.03, END_SPRING + 0.05, 0.3)], wall.normal)
    columns, angles = steps(STAIR_FOOT_X, MOUTH_X, 0.45), steps(0, math.pi, math.pi / 20)
    model.lay(name + "_Vault", [[END.at(t, x) for x in columns] for t in angles], [[(x, END.metres(t)) for x in columns] for t in angles], END.inward, lambda p: shade(weather(p), 0.95))
    for x in END_RIBS:
        build_rib(model, name + "_Vault", END, (SIDES["end_sluice"], SIDES["end_hall"]), x, END_FLOOR)
    # It begins below the lowest step and ends at the sill, and beside that at the wall.
    for x0, x1, z0, z1 in ((STAIR_FOOT_X - 0.2, MOUTH_X - 0.1, SLUICE - 0.02, HALL + 0.02), (MOUTH_X - 0.1, MOUTH_X + 0.02, SLUICE - 0.02, MOUTH_Z[0] + 0.02),
                           (MOUTH_X - 0.1, MOUTH_X + 0.02, MOUTH_Z[1] - 0.02, HALL + 0.02)):
        patch(stones, [[(x, floor_y(x, z, END_FLOOR), z) for x in steps(x0, x1, 0.33)] for z in steps(z0, z1, 0.33)], UP, floor_tint)
    build_mouth(model, name, rng)
    for side in ("end_hall", "end_sluice"):
        dust_along(model.part("Things_End", DUST), side, STAIR_FOOT_X + 0.1, MOUTH_X - 0.05, END_FLOOR, rng, 0.42, 0.06)
    dust_over_the_floor(model, rng)


def build_mouth(model, name, rng):
    """The opening above the corridor: jambs and an arch of stone, and a sill that many boots have worn."""
    bricks, stones = model.part(name, "brick_wall"), model.part(name, "stone")
    z0, z1 = MOUTH_Z
    deep, spring, crown = DROP_X - MOUTH_X, 6.72, 7.42
    mouth = Barrel("x", (z0 + z1) / 2, (z1 - z0) / 2, spring, crown)
    inner, outer = Wall("z", MOUTH_X, -1), Wall("z", DROP_X, 1)
    curve = [(mouth.middle + a, spring + b) for a, b in ellipse(mouth.half, mouth.rise)]
    for face, a0, a1, bottom, top in ((inner, SLUICE - 0.02, HALL + 0.02, END_FLOOR - 0.03, END_CROWN + 0.05), (outer, z0, z1, None, 7.72)):
        if bottom is not None:
            outline = [(a0, bottom), (z0, bottom), (z0, spring)] + curve[1:-1] + [(z1, spring), (z1, bottom), (a1, bottom), (a1, top), (a0, top)]
        else:
            outline = [(z0, spring)] + curve[1:-1] + [(z1, spring), (z1, top), (z0, top)]
        brickwork(bricks, face, outline, (), 0.9, 0.35)
        ring_of_stones(stones, face, mouth, rng, 13, 0.24, 0.035)
    for wall in (Wall("x", z0, 1), Wall("x", z1, -1)):
        patch(bricks, [[wall(x, y) for x in (MOUTH_X, DROP_X + 0.012)] for y in steps(END_FLOOR - 0.05, spring, 0.3)], wall.normal, 0.8)
    patch(bricks, [[mouth.at(t, x) for x in (MOUTH_X, DROP_X)] for t in steps(0, math.pi, math.pi / 16)], mouth.inward, 0.75)
    quoins(stones, inner, [(z0, -1), (z1, 1)], END_FLOOR - 0.02, spring, rng, 0.03, (0.19, 0.19), (0.2, 0.2))
    # The sill: three stones, hollow in the middle and round at the edge.
    cuts = [z0 - 0.0, z0 + 0.62, z1 - 0.52, z1]
    for a, b in zip(cuts, cuts[1:]):
        level, rows, slip = mottled(rng, 1.0, 0.1), [], rng.uniform(-0.004, 0.004)
        ends = steps(a + 0.003, b - 0.003, 0.09)
        for z in ends:
            hollow = 0.034 * smoothstep(0.62, 0.05, abs(z - ACROSS - 0.08)) + 0.004 * noise(z, 0, 3, 3.0)
            joint = 0.02 if z in (ends[0], ends[-1]) else 0.0
            y, worn = END_FLOOR + 0.004 + slip - joint, 0.025 + hollow
            profile = [(MOUTH_X - 0.14, -0.05), (MOUTH_X - 0.13, 0.0), (MOUTH_X + 0.08, -hollow * 0.4), (DROP_X - 0.09, -hollow * 0.8), (DROP_X - 0.03, -hollow - worn * 0.3),
                       (DROP_X + 0.012, -hollow - worn), (DROP_X + 0.024, -hollow - worn - 0.05), (DROP_X + 0.022, -0.2), (DROP_X - 0.02, -0.215)]
            rows.append([(x, y + up, z) for x, up in profile])
        patch(stones, rows, lambda p: (p[0] - (DROP_X - 0.25), p[1] - (END_FLOOR - 0.2), 0.0),
              lambda p, k=level: shade(k, (1.0 + 0.25 * smoothstep(0.5, 0.1, abs(p[2] - ACROSS - 0.08))) * (0.7 if p[1] < END_FLOOR - 0.15 else 1.0)))
    # An iron ring beside it, and what is left of a rope on which somebody has let himself down.
    ring = Wall("x", z1, -1)
    iron = model.part("Things_End", "rust")
    at = ring(MOUTH_X + 0.13, END_FLOOR + 0.42, 0.0)
    things.rivet(iron, add(at, (0, 0, -0.004)), (0, 0, -1), 0.03)
    loop = [add(at, (0.052 * math.sin(t), -0.05 + 0.052 * math.cos(t), -0.024)) for t in steps(0, math.tau, math.tau / 14)]
    tube(iron, loop, 0.008, 5, (0.85, 0.75, 0.68), False)
    knot = add(at, (0.0, -0.1, -0.026))
    rope = model.part("Things_End", "rope")
    for k in range(3):
        tube(rope, [add(knot, (0.03 * math.cos(t) + 0.004, 0.012 * (k - 1), 0.02 * math.sin(t))) for t in steps(0, math.tau, math.tau / 8)], 0.011, 5, (0.5, 0.45, 0.36), False)
    way = [knot, add(knot, (0.03, -0.16, -0.02)), (DROP_X - 0.13, END_FLOOR + 0.02, z1 - 0.13), (DROP_X - 0.02, END_FLOOR + 0.003, z1 - 0.19), (DROP_X + 0.04, END_FLOOR - 0.06, z1 - 0.2), (DROP_X + 0.043, END_FLOOR - 0.17, z1 - 0.2)]
    tube(rope, way, [0.011, 0.011, 0.011, 0.011, 0.011, 0.012], 5, (0.5, 0.45, 0.36), False)
    for k in range(5):
        t = math.tau * k / 5
        tube(rope, [way[-1], add(way[-1], (0.012 * math.cos(t) + 0.012, -0.05, 0.014 * math.sin(t)))], [0.005, 0.002], 3, (0.56, 0.5, 0.4), False)


def dust_over_the_floor(model, rng):
    """Dust lies thick in the last part, and somebody has walked through it to the edge."""
    part = model.part("Things_End", DUST)

    def dust(x, z):
        wall = min(z - SLUICE, HALL - z)
        rough = 0.5 * noise(x, 5, z, 0.8) + 0.3 * noise(x, 5, z, 2.7) + 0.35 * noise(x, 5, z, 7.0)
        return 0.004 + 0.012 * rough + 0.012 * smoothstep(0.7, 0.1, wall)
    rows = [[(x, floor_y(x, z, END_FLOOR) + dust(x, z), z) for z in steps(SLUICE + 0.1, HALL - 0.24, 0.085)] for x in steps(STAIR_FOOT_X + 0.15, MOUTH_X - 0.16, 0.1)]
    patch(part, rows, UP, lambda p: shade(DUSTY, 0.95 + 0.25 * noise(p[0], 0, p[2], 1.3) + 0.2 * noise(p[0], 0, p[2], 6.0)))
    x, right = STAIR_FOOT_X + 0.5, True
    while x < MOUTH_X - 0.2:
        z = ACROSS - 0.12 * math.sin(x * 0.9) + 0.05 + (0.09 if right else -0.09)
        print_of_a_boot(part, x, z, END_FLOOR + 0.019, right, rng)
        x, right = x + rng.uniform(0.5, 0.62), not right


def print_of_a_boot(part, x, z, y, right, rng):
    """In the dust, on the way to the mouth."""
    k = rng.uniform(0.07, 0.11)
    start = len(part.vertices)
    things.boot(part, x, y, z - (0.09 if right else -0.09), (1.0, rng.uniform(-0.08, 0.08)), right, rng)
    for i in range(start, len(part.vertices)):
        part.colours[i] = (k, k * 0.92, k * 0.8)


def build_start(model, rng):
    """What the loggia shows of the tunnel: a ring of stones in the wall behind its opening."""
    face = Wall("x", START, -1)
    bricks, stones = model.shell(START, "brick_wall"), model.shell(START, "stone")
    curve = [(MIDDLE + a, SPRING + b) for a, b in ellipse(HALF, TUNNEL.rise)]
    brickwork(bricks, face, curve[:1] + curve[1:-1] + curve[-1:] + [(EAST + 0.02, 8.52), (WEST - 0.02, 8.52)], (), 0.85, 0.35)
    for i in range(17):
        t0, t1 = (TUNNEL.angle(TUNNEL.long * (i + k) / 17) for k in (0.02, 0.98))
        stone(stones, lambda t, r, c: face(max(WEST, min(EAST, MIDDLE - (HALF - r) * math.cos(t))), SPRING + (TUNNEL.rise - r) * math.sin(t), c), (t0, t1), (-0.05, 0.1), (-0.2, 0.03),
              mottled(rng, 0.95, 0.15), 0.014, True)


# --- What each bay shows ---------------------------------------------------------------------------

def build_pipe(model, rng):
    """An old water main along the west wall, and round the turn down to the hall."""
    def saddle(part, place, along, floor, y):
        """A stone on which the pipe lies."""
        size = (0.24, y - PIPE_R - floor + 0.045, 0.17) if along == "z" else (0.17, y - PIPE_R - floor + 0.045, 0.24)
        geo.box(part, Frame((place[0], floor + size[1] / 2 - 0.02, place[1])), (0, 0, 0), size, shade(tint(rng, (0.72, 0.7, 0.64), 0.12), 0.9), 0.016, rng.uniform(-0.05, 0.05))
    cuts = CUTS[:-1] + [ACROSS]
    for z0, z1 in zip(cuts, cuts[1:]):
        part = model.shell(min((z0 + z1) / 2, SLUICE - 1), "rust")
        start = z0 if z0 > START else START + 0.5
        points = [(PIPE_X, PIPE_Y + 0.006 * math.sin(3 * z), z) for z in (start, z1)]
        if z0 == START:
            points = [(WEST - 0.05, PIPE_Y, start - 0.16), (PIPE_X, PIPE_Y, start - 0.16)] + points[1:]
        joints = [k / round((z1 - start) / 3.1) for k in range(1, round((z1 - start) / 3.1))]
        things.pipe(part, points, PIPE_R, 10, rng.uniform(0.85, 1.0), 0.2, joints)
        things.flange(part, (PIPE_X, PIPE_Y, z1), (0, 0, 1), PIPE_R * 1.5, 0.05, 10, 0, (0.7, 0.6, 0.52))
        for z in steps(start + 0.4, z1 - 0.7, 1.7):
            saddle(model.shell(min(z, SLUICE - 1), "stone"), (PIPE_X, z), "z", FLOOR, PIPE_Y)
    part = model.part("Turn", "rust")
    things.pipe(part, [(PIPE_X, PIPE_Y, ACROSS - 0.02), (PIPE_X, PIPE_Y, PIPE_Z), (-22.0, PIPE_Y, PIPE_Z)], PIPE_R, 10, 0.9, 0.24, (0.7,))
    things.pipe(part, [(-22.02, PIPE_Y, PIPE_Z), (STAIR_X - 0.05, PIPE_Y, PIPE_Z), (STAIR_FOOT_X + 0.1, PIPE_END_Y, PIPE_Z), (-16.9, PIPE_END_Y, PIPE_Z)], PIPE_R, 10, 0.95, 0.24, (0.02, 0.98))
    for x in (-23.6, -21.6, -20.4):
        saddle(model.part("Turn", "stone"), (x, PIPE_Z), "x", FLOOR, PIPE_Y)
    part = model.part("End", "rust")
    things.pipe(part, [(-16.92, PIPE_END_Y, PIPE_Z), (MOUTH_X + 0.04, PIPE_END_Y, PIPE_Z)], PIPE_R, 10, 0.9, joints=(0.35, 0.7))
    for x in steps(-17.6, MOUTH_X - 0.5, 1.8):
        saddle(model.part("End", "stone"), (x, PIPE_Z), "x", END_FLOOR, PIPE_END_Y)


def bracket(part, side, a, b):
    """An iron hook of the old lamp cable, close to the wall."""
    wall = SIDES[side]
    stone(part, wall, (a - 0.013, a + 0.013), (b - 0.08, b + 0.03), (-0.01, 0.01), (0.42, 0.36, 0.32), 0.004)
    points = [wall(a, b - 0.05, 0.01), wall(a, b - 0.07, 0.035), wall(a, b - 0.045, 0.05), wall(a, b - 0.012, 0.05)]
    tube(part, points, 0.008, 4, (0.45, 0.38, 0.34), False)


def build_brackets(model, rng):
    """Hooks for a cable run along the east wall. It has been taken away but for some lengths."""
    places = [(z0 + (z1 - z0) * k, z0) for z0, z1 in zip(RIBS[3:], RIBS[4:]) for k in (0.22, 0.78)]
    held = []
    for z, z0 in places:
        if any(abs(z - m) < w for m, w in ((NICHE, 0.75), (SIDE_ARCH, 1.05), (LADDER, 0.5))):
            continue
        y = 7.32 + rng.uniform(-0.015, 0.015)
        bracket(model.thing(z, "rust"), "east", z, y)
        held.append((z, y))
    for (z0, y0), (z1, y1) in zip(held, held[1:]):
        if z1 - z0 > 3.0 or rng.random() < 0.3:
            continue
        part = model.thing((z0 + z1) / 2, "cable")
        whole = rng.random() < 0.65
        stop, sag = (1.0, rng.uniform(0.05, 0.12)) if whole else (rng.uniform(0.3, 0.55), 0.0)
        line = []
        for t in steps(0, stop, stop / 8):
            down = sag * 4 * t * (1 - t) if whole else 0.62 * (t / stop) ** 2
            line.append(SIDES["east"](lerp(z0, z1, t if whole else t * 0.55), lerp(y0, y1, t) - 0.035 - down, 0.035))
        tube(part, line, 0.009, 4, (0.6, 0.58, 0.55), False)


def dripstone(model, a, side, rng, wide=0.5, long=1.0, top=None):
    """Lime that has come through a joint: tongues of it that run down the wall and end one by one, and small
    stalactites above them."""
    wall, part = SIDES[side], model.thing(a, CALCITE)
    top = top or SPRING + rng.uniform(0.1, 0.45)
    at = a - wide / 2
    while at < a + wide / 2:
        half = rng.uniform(0.003, 0.009)
        reach = long * rng.uniform(0.25, 1.0) * (1 - 0.6 * (2 * (at - a) / wide) ** 2)
        head, thick, seed = top + rng.uniform(-0.05, 0.1), half * rng.uniform(0.3, 0.5), rng.uniform(0, 9)
        rows = []
        for v in steps(0, 1, 0.09):
            y = head - v * reach
            # It grows thinner on its way down and has a round end.
            size = half * smoothstep(0.0, 0.12, v) * (1.0 - 0.35 * v + 0.15 * math.sin(v * 9 + seed)) * math.sqrt(max(0.0, 1 - max(0.0, v - 0.9) / 0.1))
            middle = at + 0.02 * math.sin(v * 4 + seed)
            rows.append([wall(middle + size * k, y, -0.004 + (thick * (1 - k * k) + 0.004) * min(1.0, size / half * 1.4)) for k in (-1.0, -0.6, 0.0, 0.6, 1.0)])
        level = rng.uniform(0.24, 0.42)
        patch(part, rows, wall.normal, lambda p, k=level: shade((0.95, 0.92, 0.84), k * (0.8 + 0.3 * noise(p[0], p[1], p[2], 2.4))))
        at += half * rng.uniform(1.6, 6.0)
    for _ in range(int(wide * 9)):
        root = wall(a + rng.uniform(-wide, wide) * 0.6, top + rng.uniform(0.02, 0.5), 0.0)
        if root[1] > 7.75:
            size = rng.uniform(0.04, 0.11)
            tube(part, [add(root, (0, 0.02, 0)), add(root, (0, -size * 0.4, 0)), add(root, (0, -size, 0))], [0.009, 0.0045, 0.0012], 4, (0.5, 0.48, 0.42), False)


def drops_of_lime(model, rng):
    """Small stalactites along the joints of the crown."""
    for _ in range(90):
        z = rng.uniform(START + 1, SLUICE)
        if noise(1, 2, z, 0.3) < -0.05 or abs(z - HOLE[0]) < 1.1:
            continue
        x_angle = math.pi / 2 + rng.gauss(0, 0.35)
        root, size = TUNNEL.at(x_angle, round(z / BRICK) * BRICK), rng.uniform(0.03, 0.12)
        tube(model.thing(z, CALCITE), [add(root, (0, 0.02, 0)), add(root, (0, -size * 0.4, 0)), add(root, (0, -size, 0))], [0.008, 0.004, 0.0012], 4, (0.5, 0.48, 0.42), False)


def loose_brick(part, at, rng, yaw=None, pitch=0.0):
    """A whole brick, as it has fallen."""
    geo.box(part, Frame(at), (0, 0, 0), (0.25, 0.066, 0.12), mottled(rng, 0.85, 0.18), 0.006, rng.uniform(0, math.pi) if yaw is None else yaw, pitch)


def heap_of_bricks(model, z, block, rng, count):
    """What has fallen out of the vault lies at the foot of the wall, where somebody has pushed it aside."""
    part, (x0, y0, z0), (x1, y1, z1) = model.thing(z, "brick_wall"), low(block), high(block)
    dust = model.thing(z, DUST)
    middle, tall = (z0 + z1) / 2, y1 - y0

    def height(x, one):
        k = smoothstep(1.0, 0.15, abs(one - middle) / (z1 - z0) * 1.9) * smoothstep(x0 - 0.15, x1 - 0.12, x)
        return y0 - 0.012 + tall * 0.75 * k * (0.85 + 0.6 * noise(x, 0, one, 2.2))
    patch(dust, [[(x, height(x, one), one) for x in steps(x0 - 0.2, x1 + 0.02, 0.09)] for one in steps(z0 - 0.2, z1 + 0.2, 0.12)], UP, lambda p: shade(DUSTY, 0.7 + 0.35 * noise(p[0], 1, p[2], 2.2)))
    for _ in range(count):
        x, one = x1 - 0.12 - abs(rng.gauss(0, 0.4)) * (x1 - x0), middle + rng.gauss(0, 0.32) * (z1 - z0)
        x, one = min(x1 - 0.14, max(x0 - 0.05, x)), min(z1, max(z0, one))
        y = height(x, one) + 0.022
        if rng.random() < 0.45:
            loose_brick(part, (x, min(y, y1 - 0.02), one), rng, pitch=rng.uniform(-0.3, 0.3))
        else:
            rubble(part, x, y - 0.015, one, rng, rng.uniform(0.7, 1.2))
    for _ in range(count):
        rubble(part, x1 - abs(rng.gauss(0.1, 0.45)), FLOOR, middle + rng.gauss(0, 0.9), rng, rng.uniform(0.3, 0.6))


def build_side_arch(model, rng):
    """A side tunnel that was given up: an arch of stones, closed with bricks that nobody has laid with care."""
    wall, back = SIDES["east"].wall, Wall("z", EAST + ARCH_DEEP, -1)
    bricks, stones = model.shell(SIDE_ARCH, "brick_wall"), model.shell(SIDE_ARCH, "stone")
    a, b = on_joints(SIDE_ARCH, ARCH_HALF + 0.05, BRICK), on_joints((FLOOR + ARCH_CROWN) / 2, (ARCH_CROWN - FLOOR) / 2 + 0.05, COURSE)
    broken(lambda rows, _, facing, colour: patch(bricks, rows, facing, colour if colour < 1 else 0.86, False), back, a, b, (SIDE_ARCH + 0.3, 6.95, 0.42, 0.2), 0.14, 0.06)
    outline = arch_outline(SIDE_ARCH, ARCH_HALF, ARCH_SPRING, ARCH_CROWN, FLOOR - 0.03)
    dense = [outline[0]] + [(outline[0][0], y) for y in steps(FLOOR, ARCH_SPRING, 0.3)] + outline[1:-1] + [(outline[-1][0], y) for y in steps(ARCH_SPRING, FLOOR, 0.3)] + [outline[-1]]
    patch(stones, [[wall(*q, out) for q in dense] for out in (0.0, -ARCH_DEEP - 0.02)], lambda p: (0.0, 6.9 - p[1], SIDE_ARCH - p[2]), 0.7)
    patch(stones, [[(x, floor_y(x, z), z) for x in (EAST - 0.02, EAST + ARCH_DEEP + 0.02)] for z in steps(SIDE_ARCH - ARCH_HALF - 0.02, SIDE_ARCH + ARCH_HALF + 0.02, 0.3)], UP, floor_tint)
    quoins(stones, wall, [(SIDE_ARCH - ARCH_HALF, -1), (SIDE_ARCH + ARCH_HALF, 1)], FLOOR - 0.02, ARCH_SPRING, rng, 0.04, (0.34, 0.22), (0.09, 0.09))
    radius = (ARCH_HALF ** 2 + (ARCH_CROWN - ARCH_SPRING) ** 2) / (2 * (ARCH_CROWN - ARCH_SPRING))
    reach, foot = math.asin(ARCH_HALF / radius), ARCH_CROWN - radius
    side = SIDES["east"]
    for i in range(11):
        t0, t1 = -reach + 2 * reach * i / 11, -reach + 2 * reach * (i + 1) / 11
        stone(stones, lambda t, r, c: side(SIDE_ARCH + r * math.sin(t), foot + r * math.cos(t), c), (t0 + 0.003, t1 - 0.003), (radius - 0.006, radius + 0.2 + rng.uniform(-0.012, 0.012)),
              (-0.09, 0.04 + rng.uniform(-0.006, 0.006)), mottled(rng, 0.92, 0.16), 0.014)
    # Mortar that has run out of its joints.
    mortar = model.thing(SIDE_ARCH, DUST)
    for _ in range(16):
        things.crust(mortar, back, SIDE_ARCH + rng.uniform(-0.68, 0.68), round(rng.uniform(6.3, 7.0) / COURSE) * COURSE, rng.uniform(0.06, 0.2), rng.uniform(0.02, 0.05), rng, shade((0.62, 0.59, 0.52), rng.uniform(0.7, 1.0)), 0.008, 9)


def build_mason_marks(model, rng):
    """A course of dressed stones with the marks of the masons who cut them, and the year on the longest."""
    marks = (((0.2, 0), (0.2, 1)), ((0, 0.65), (0.4, 0.65))), (((0, 0), (0.25, 1), (0.5, 0)),), (((0, 1), (0.5, 0)), ((0, 0), (0.5, 1)), ((0.25, 0), (0.25, 1))), \
        (((0, 0.2), (0.5, 0.2), (0.25, 0.95), (0, 0.2)),), (((0, 0), (0, 1), (0.45, 0.7), (0, 0.45)),), (((0.25, 0), (0.25, 1)), ((0.0, 0.7), (0.25, 1), (0.5, 0.7))), \
        (((0, 0.5), (0.25, 1), (0.5, 0.5), (0.25, 0), (0, 0.5)),)
    order = list(marks)
    for side in ("west", "east"):
        wall, z0, z1 = SIDES[side].wall, BAYS[2] + 0.17, BAYS[3] - 0.17
        stones, cut = model.shell(MARKS, "stone"), model.thing(MARKS, "darkness")
        dates = [z0, MARKS - 0.55, MARKS + 0.55, z1] if side == "east" else [z0, z1]
        cuts = sorted({c for a, b in zip(dates, dates[1:]) for c in ([a, b] if b - a < 1.2 else pieces(a, b, 0.55, 0.8, rng))})
        rng.shuffle(order)
        for k, (a, b) in enumerate(zip(cuts, cuts[1:])):
            y0, y1, out = 6.82, 7.24, 0.036 + rng.uniform(-0.006, 0.006)
            stone(stones, wall, (a + 0.004, b - 0.004), (y0, y1), (-0.02, out), mottled(rng, 1.05, 0.1), 0.014)
            right = -1 if side == "west" else 1
            if side == "east" and abs((a + b) / 2 - MARKS) < 0.1:
                things.text(cut, wall, "1889", MARKS - right * things.text_width("1889", 0.2) / 2 + right * 0.03, 6.93, 0.2, (0.5, 0.5, 0.5), rng, 0.018, None, out + 0.005, 0.1)
                continue
            size = rng.uniform(0.11, 0.15)
            for line in order[k % len(order)]:
                things.stroke(cut, wall, [((a + b) / 2 + right * (x - 0.25) * size * 1.1, 6.96 + y * size) for x, y in line], 0.011, (0.5, 0.5, 0.5), rng, out + 0.005, 0.1, 0.12)


def build_shelf(model, rng):
    """A shelf of the workmen. One of its irons has rusted through, and the boards have come down."""
    block, wall = "Props/FallenShelf", SIDES["east"].wall
    (x0, y0, z0), (x1, y1, z1) = low(block), high(block)
    wood, iron = model.thing(SHELF, "wood_dark"), model.thing(SHELF, "rust")
    middle = (z0 + z1) / 2
    for z in (z0 + 0.12, z1 - 0.1):
        whole = z < middle
        stone(iron, wall, (z - 0.018, z + 0.018), (y1 - 0.32, y1 + 0.02), (-0.01, 0.012), (0.45, 0.38, 0.33), 0.004)
        reach = 0.27 if whole else 0.07
        geo.beam(iron, wall(z, y1 - 0.02, 0.0), wall(z, y1 - 0.02, reach), 0.03, 0.012, (0.45, 0.38, 0.33))
        if whole:
            geo.beam(iron, wall(z, y1 - 0.28, 0.0), wall(z, y1 - 0.03, 0.22), 0.012, 0.012, (0.45, 0.38, 0.33))
    # One board hangs from the iron that has held, its other end on the floor. The second lies below.
    tone = (0.62, 0.55, 0.46)
    geo.beam(wood, wall(z0 - 0.02, y1 + 0.015, 0.15), wall(z1 + 0.02, y0 + 0.03, 0.17), 0.23, 0.026, tint(rng, tone, 0.1), 0.0, up=(0, 1, 0))
    geo.beam(wood, wall(z0 + 0.15, y0 + 0.016, 0.24), wall(z0 + 0.78, y0 + 0.045, 0.13), 0.2, 0.026, tint(rng, tone, 0.14), 0.0, up=(0.2, 1, 0))
    geo.beam(wood, wall(z0 + 0.83, y0 + 0.02, 0.11), wall(z1 + 0.05, y0 + 0.018, 0.25), 0.19, 0.026, tint(rng, shade(tone, 0.85), 0.14), 0.0, up=(0.0, 1, 0))
    # Shards of the jars that stood on it.
    glass = model.thing(SHELF, "paint")
    for _ in range(13):
        x, _, z = wall(rng.uniform(z0, z1 + 0.3), 0.0, rng.uniform(0.1, 0.42))
        turn, size = rng.uniform(0, math.tau), rng.uniform(0.02, 0.05)
        points = [(x + size * k * math.cos(turn + t), y0 + 0.012 + 0.012 * rng.random(), z + size * k * math.sin(turn + t)) for t, k in ((0, 1), (1.9, 0.6), (3.6, 0.9), (4.9, 0.5))]
        flat(glass, points, UP, lambda p: (0.42, 0.36, 0.27))
    STREAKS.append(("east", z0 + 0.12, y1 - 0.3, 0.1, 0.4, RED))


def build_ladder(model, rng):
    """The upper end of a ladder below a shaft to the street that has been closed with a slab."""
    (x0, y0, z0), (x1, y1, z1) = low("Props/LadderStump"), high("Props/LadderStump")
    side, iron = SIDES["east"], model.thing(LADDER, "rust")
    middle = (z0 + z1) / 2
    half = (z1 - z0) / 2 - 0.05
    top = SPRING + 0.32
    for s, foot in ((-1, y0 + 0.02), (1, y0 + 0.17)):
        line = [side(middle + s * half, b, out) for b, out in ((foot, 0.115), (7.3, 0.11), (SPRING + 0.1, 0.1), (top, 0.04), (top + 0.03, -0.05))]
        tube(iron, line, 0.017, 6, (0.82, 0.7, 0.6))
        stone(iron, side.wall, (middle + s * half - 0.02, middle + s * half + 0.02), (7.1, 7.14), (-0.02, 0.11), (0.8, 0.66, 0.56), 0.004)
    for k, b in enumerate((7.0, 7.27, 7.54)):
        start, stop = side(middle - half, b, 0.112 - 0.005 * k), side(middle + half, b, 0.112 - 0.005 * k)
        if k == 0:
            stop = add(side(middle - 0.02, b, 0.11), (-0.012, -0.05, 0))
        tube(iron, [start, stop], 0.012, 5, (0.85, 0.72, 0.62), False)
    # The frame of the shaft in the vault, and the slab in it.
    stones = model.shell(LADDER, "stone")
    a0, a1, b0, b1 = middle - 0.33, middle + 0.33, SPRING + 0.34, SPRING + 1.02
    for a, b in (((a0 - 0.16, a0), (b0 - 0.14, b1 + 0.14)), ((a1, a1 + 0.16), (b0 - 0.14, b1 + 0.14))):
        cuts = steps(*b, 0.33)
        for q, r in zip(cuts, cuts[1:]):
            stone(stones, side, a, (q + 0.003, r - 0.003), (-0.05, 0.05), mottled(rng, 0.95, 0.12), 0.014)
    for b in ((b0 - 0.14, b0), (b1, b1 + 0.14)):
        stone(stones, side, (a0 + 0.004, a1 - 0.004), b, (-0.05, 0.048), mottled(rng, 0.95, 0.12), 0.014)
    cuts = steps(b0, b1, 0.23)
    for q, r in zip(cuts, cuts[1:]):
        stone(stones, side, (a0 - 0.01, a1 + 0.01), (q + 0.006, r - 0.006), (-0.04, 0.012 + rng.uniform(-0.006, 0.004)), mottled(rng, 0.62, 0.14), 0.01)
    STREAKS.append(("east", middle - half, 6.9, 0.12, 0.7, RED))
    STREAKS.append(("east", middle + half, 7.05, 0.1, 0.6, RED))


# --- The marks on the walls ------------------------------------------------------------------------

def arrow(part, side, start, stop, b, width, rng, colour, head=0.2):
    to = 1 if stop > start else -1
    line = [(lerp(start, stop, t), b + 0.012 * math.sin(3 * t + start)) for t in (0.0, 0.35, 0.7, 1.0)]
    things.stroke(part, side, line, width, colour, rng, 0.006, 0.07, 0.24)
    tip = line[-1]
    for s in (-1, 1):
        things.stroke(part, side, [(tip[0] + to * 0.02, tip[1]), (tip[0] - to * head, tip[1] + s * head * 0.78)], width * 0.95, colour, rng, 0.0075, 0.06, 0.24)


def write(part, side, words, a, b, height, rng, colour=WHITEWASH, middle=False):
    """Letters on a wall, a the left end of the line or its middle. Paint has run down from some of them."""
    right = -1 if (side.axis == "z") == (side.facing > 0) else 1
    long = things.text_width(words, height)
    a = a - right * long / 2 if middle else a
    things.text(part, side, words, a, b, height, colour, rng, height * 0.145, None, 0.006, 0.055)
    for _ in range(max(2, len(words) // 3)):
        at = a + right * rng.uniform(0.05, 0.95) * long
        things.stroke(part, side, [(at, b + 0.02), (at + 0.004, b - rng.uniform(0.06, 0.16))], 0.011, shade(colour, 0.85), rng, 0.005, 0.05, 0.3)
    return a + right * long


def build_marks(model, rng):
    """A workman has painted the way to the hall on the walls."""
    west, turn = SIDES["west"], SIDES["hall"]
    # Before whoever comes up from the tank room.
    part = model.part("Marks_Junction", "paint")
    write(part, west, "НА СУХИЙ", -77.98, 7.27, 0.32, rng)
    write(part, west, "БРІД", -79.05, 6.83, 0.32, rng)
    arrow(part, west, -78.92, -77.95, 6.98, 0.052, rng, WHITEWASH, 0.2)
    # Under the lantern near the loggia.
    part = model.part("Marks_Start", "paint")
    write(part, west, "НА СУХИЙ БРІД", -81.75, 7.18, 0.24, rng)
    arrow(part, west, -83.9, -81.8, 6.95, 0.045, rng, WHITEWASH, 0.18)
    # Half of the way.
    part = model.part("Marks_Half", "paint")
    long = write(part, west, "СУХИЙ БРІД 50 М", HALF_WAY + 1.35, 7.16, 0.225, rng, shade(WHITEWASH, 0.94))
    arrow(part, west, long, HALF_WAY + 1.3, 6.94, 0.042, rng, shade(WHITEWASH, 0.94), 0.17)
    # The turn. No lamp burns there, so it is read by her own.
    part = model.part("Marks_Turn", "paint")
    write(part, turn, "СУХИЙ БРІД", MIDDLE + 0.02, 6.94, 0.235, rng, middle=True)
    arrow(part, turn, MIDDLE - 0.72, MIDDLE + 0.82, 6.79, 0.046, rng, WHITEWASH, 0.17)


# --- The plates of the waterworks -------------------------------------------------------------------

# Both hang on the west wall to the right of the painted words, so the reader has the way to Dry Ford on the left and
# the wheel of the old sluice, toward -z, on the right: the object, the place of the middle along the wall and up,
# and what has become of it.
PLATES = [
    # Before whoever comes up from the tank room, between the words and the next rib. Its lower corner has broken off.
    ("Plate_Junction", -80.505, 7.29, valve_plate.Fate(
        seed=3, turned=-0.006, bent=(((1, 1), 0.25, 0.010),), broken=((-1, -1), 0.13, 0.11), bolts_gone=(), lost={(0, 7): (0.55, 0.95, 0.12)})),
    # Across from the lantern near the loggia, behind the rib where the words end. A bolt is gone, it has sunk on that
    # side, and the corner stands off.
    ("Plate_Start", -86.14, 7.14, valve_plate.Fate(
        seed=11, turned=0.016, bent=(((-1, 1), 0.45, 0.022), ((1, -1), 0.25, 0.008)), broken=((1, 1), 0.10, 0.10), bolts_gone=((-1, 1),),
        lost={(0, 4): (0.08, 0.02, 0.13), (1, 4): (0.60, 1.0, 0.12)})),
]


def build_plates(model, rng):
    for name, z, y, fate in PLATES:
        def on_wall(right, up, out, z=z, y=y):
            return WEST + out, y + up, z - right
        valve_plate.ValvePlate(lambda material, name=name: model.part(name, material), on_wall, fate).build()


def streaks():
    """Rust below the irons, and dark places where it comes through."""
    rng = random.Random(7707)
    for _, z, y, _ in PLATES:
        STREAKS.append(("west", z, y - valve_plate.HIGH / 2 + 0.05, 0.6, 0.75, RED))
    for z in (WET - 1.1, WET + 1.6, LIME - 1.3, LIME + 0.2, PLAIN - 1.2, NEAR_TURN + 0.9, -86.6, -84.1):
        STREAKS.append((rng.choice(("west", "east")), z, SPRING + 0.1, rng.uniform(0.3, 0.6), rng.uniform(0.8, 1.3), BLACK))
    for x, side in ((-14.0, "end_sluice"), (-10.4, "end_hall"), (-16.6, "end_hall")):
        STREAKS.append((side, x, END_SPRING + 0.1, 0.4, 1.2, BLACK))
    for z0, z1 in zip(RIBS[3:], RIBS[4:]):
        for k in (0.22, 0.78):
            STREAKS.append(("east", lerp(z0, z1, k), 7.27, 0.09, rng.uniform(0.3, 0.7), RED))


def build_things(model, rng):
    for z, side, wide, long in ((WET - 0.9, "west", 0.7, 1.2), (WET - 1.4, "east", 0.45, 0.8), (LIME - 0.6, "west", 0.9, 1.0), (LIME - 1.2, "east", 0.6, 1.3),
                                (PLAIN - 0.9, "west", 0.5, 0.9), (NEAR_TURN + 1.1, "west", 0.6, 1.0), (-86.7, "east", 0.55, 0.9), (HALF_WAY - 1.4, "east", 0.4, 0.8)):
        dripstone(model, z, side, rng, wide, long)
    drops_of_lime(model, rng)
    heap_of_bricks(model, FALLEN, "Props/FallenBricks", rng, 17)
    heap_of_bricks(model, NEAR_TURN, "Props/FallenBricksNearTurn", rng, 6)
    for a0, a1 in zip(CUTS, CUTS[1:]):
        spans = [(a0, a1)]
        for gap in (JUNCTION_Z, NICHE_Z):
            spans = [s for x, y in spans for s in (((x, gap[0]), (gap[1], y)) if x < gap[0] < y else ((x, y),))]
        for x, y in spans:
            dust_along(model.thing((a0 + a1) / 2, DUST), "east", x, y, FLOOR, rng, 0.26, 0.045)
        dust_along(model.thing((a0 + a1) / 2, DUST), "west", a0, a1, FLOOR, rng, 0.3, 0.05)
    for _ in range(34):
        z = rng.uniform(START + 1, SLUICE)
        rubble(model.thing(z, "brick_wall"), rng.choice((WEST + 0.4, EAST - 0.12)) + rng.uniform(-0.06, 0.06), FLOOR, z, rng, rng.uniform(0.35, 0.8))


def build():
    masonry.use_weather(weather, -99.0)
    model = Model()
    streaks()

    # Each part has random numbers of its own, so that a change in one does not move the others.
    def rng_of(number):
        return random.Random(7700 + number)
    with things.SharpEdges():
        build_shelf(model, rng_of(1))
        build_ladder(model, rng_of(2))
        for number, make in enumerate((build_tunnel_walls, build_tunnel_vault, build_ribs, build_tunnel_floor, build_start, build_junction, build_niche, build_turn, build_end,
                                       build_pipe, build_brackets, build_side_arch, build_mason_marks, build_marks, build_things, build_plates), 3):
            make(model, rng_of(number))
    model.batch.build()
    model.vaults.lay()
    triangles = model.batch.triangles()
    print(f"[poltva] way_back: {sum(triangles.values())} triangles in {len(triangles)} objects")
    for name, count in sorted(triangles.items()):
        print(f"[poltva]   {name} {count}")
    common.split_for_lamps(WAY.lamps(zone_blocks.read("zone_5_passage"), zone_blocks.read("zone_6_sluice")))
    common.export("way_back.glb")


common.run(build)
