"""Shot 04: a round shaft 40 m deep with a stair of stone steps along its wall. The water at its foot is
at the height 0, the camera at the top looks straight down."""

import math

import numpy as np

import kit
from kit import Arch, WHITE, tint, vec
from stage import Stage
from tunnels import stalactites
import things

R = 4.6
TOP = 41.0
RISE = 0.19
STEPS_PER_TURN = 66
WIDTH = 1.25


def around(r, angle, y=0.0):
    """angle 0 lies at -z, and it grows to the right as seen from below, so the stair falls clockwise from above."""
    return vec(math.sin(angle) * r, y, -math.cos(angle) * r)


def build():
    b = kit.Batch(4)

    def wall(s, v):
        a = s / R
        p = np.stack([np.sin(a) * R, v, -np.cos(a) * R], -1)
        out = np.stack([np.sin(a), 0 * a, -np.cos(a)], -1)
        return p + out * (kit.fbm(p * 0.6, 3, 4) * 0.05)[..., None]

    round_ = 2 * math.pi * R
    # Ways that open onto the stair, at its landings.
    doors = []
    count = int((TOP - 1.2) / RISE)
    for k, y in enumerate((33.6, 25.6, 17.0, 9.2, 1.5)):
        step = (TOP - 1.0 - y) / RISE
        a = (step / STEPS_PER_TURN * 2 * math.pi) % (2 * math.pi)
        a = min(max(a, 0.35), 2 * math.pi - 0.35)
        doors.append(Arch(a * R, y, 0.62, y + 1.35))
    for k in range(4):
        y0, y1 = TOP * k / 4 - (0.1 if k == 0 else 0), TOP * (k + 1) / 4
        b.surface(f"Wall{k + 1}", "brick", wall, (0, round_), (y0, y1), 0.24, vec(0, (y0 + y1) / 2, 0), [d for d in doors if y0 < d.spring < y1])
    for d in doors:
        a = d.s / R
        d.front = (0, d.spring, 0)
        b.ring("Rings", "stone", wall, d, 0.3, 0.08, stone=True)
        out, along = around(1, a), vec(math.cos(a), 0, math.sin(a))
        n = np.linspace(0, 5.0, 14)
        for hand in (-1, 1):
            v = np.linspace(0, 1.35 + 0.62 * math.pi / 2, 14)
            rise = 1.35
            q = np.clip((v - rise) / 0.62, 0, math.pi / 2)
            x = np.where(v > rise, 0.62 * np.cos(q), 0.62) * hand
            y = d.base + np.where(v > rise, rise + 0.62 * np.sin(q), v)
            p = (around(R - 0.02, a) + out * n[:, None, None] + along * x[None, :, None] + kit.UP * y[None, :, None])
            b.grid("Rings", "brick_dark", p, np.stack(np.broadcast_arrays(n[:, None], v[None]), -1), toward=around(R, a, d.spring) + out * n[:, None, None])
        p = np.stack([around(R - 0.1, a, d.base) + out * m + along * x for m in (0, 5.0) for x in (-0.62, 0.62)]).reshape(2, 2, 3)
        b.grid("Rings", "stone", p, np.array([[(0, 0), (0, 1.2)], [(5, 0), (5, 1.2)]]), toward=p + kit.UP)
        p = np.stack([around(R + 4.9, a, d.base + y) + along * x for y in (-0.2, 2.4) for x in (-0.8, 0.8)]).reshape(2, 2, 3)
        b.grid("Rings", "brick_dark", p, np.array([[(0, 0), (0, 1.6)], [(2.6, 0), (2.6, 1.6)]]), toward=around(0, 0, d.base))
    # Rings of stone that hold the brick together.
    for y in np.arange(4.5, TOP, 6.0):
        b.lathe("Bands", "stone", (0, y, 0), [(R + 0.05, 0.42), (R - 0.14, 0.42), (R - 0.14, 0.42), (R - 0.17, 0.38), (R - 0.17, 0.02), (R - 0.17, 0.02), (R - 0.12, -0.02), (R + 0.05, -0.02)], 72)
    b.lathe("Bands", "stone", (0, TOP, 0), [(R + 2.5, 0.25), (R - 0.35, 0.25), (R - 0.35, 0.25), (R - 0.35, -0.12), (R - 0.35, -0.12), (R + 0.05, -0.12)], 72)

    # One tread around the origin: it sits in the wall and tapers inwards. Its top is at y = 0.
    ri, ro = R - WIDTH, R + 0.12
    da = 2 * math.pi / STEPS_PER_TURN
    top = np.array([around(ri, -da * 0.62), around(ro, -da * 0.55), around(ro, da * 0.55), around(ri, da * 0.62)])
    v, n, uv, f = [], [], [], []

    def quad(c):
        c = np.asarray(c)
        normal = kit.unit(np.cross(c[1] - c[0], c[2] - c[0]))
        base = len(v)
        d1 = kit.unit(c[1] - c[0])
        d2 = np.cross(normal, d1)
        for q in c:
            v.append(q)
            n.append(normal)
            uv.append(((q - c[0]) @ d1 + 0.1, (q - c[0]) @ d2 + 0.05))
        f.append((base, base + 1, base + 2, base + 3))

    low = top - kit.UP * 0.17
    quad(top[[0, 1, 2, 3]] if np.cross(top[1] - top[0], top[2] - top[0])[1] > 0 else top[[0, 3, 2, 1]])
    quad(low[[0, 3, 2, 1]] if np.cross(top[1] - top[0], top[2] - top[0])[1] > 0 else low[[0, 1, 2, 3]])
    middle = (top.mean(0) + low.mean(0)) / 2
    for i in range(4):
        c = np.array([top[i], top[(i + 1) % 4], low[(i + 1) % 4], low[i]])
        if np.cross(c[1] - c[0], c[2] - c[0]) @ (c.mean(0) - middle) < 0:
            c = c[::-1]
        quad(c)
    b.add("Tread", "stone", v, n, uv, f)
    # The baluster of every second step.
    p = around(ri + 0.06, 0)
    b.tube("Baluster", "rust", [p, p + kit.UP * 1.0], 0.012, 6)
    broken = {61, 62, 118, 119, 120, 171}
    way = []
    for k in range(count):
        a = -k * da + 0.0
        y = TOP - 1.0 - k * RISE
        turn = kit.turn_y(-math.degrees(a))
        gone = k in broken
        if k % 2 == 0 and not gone:
            b.instance(f"Baluster{k}", "Baluster", kit.place_matrix((0, y, 0), turn))
        if not gone:
            tilt = kit.turn_y(b.rng.normal(0, 0.25))
            b.instance(f"Tread{k}", "Tread", kit.place_matrix((0, y + b.rng.normal(0, 0.006), 0), turn @ tilt))
        way.append(around(R - WIDTH * 0.52, a, y))
    rail = np.array([around(ri + 0.06, -k * da, TOP - 1.0 - k * RISE + 1.0) for k in range(0, count)])
    for k0, k1 in ((0, 60), (63, 117), (121, 170), (173, count)):
        b.tube("Rail", "rust", rail[k0:k1], 0.021, 8)
    b.tube("Rail", "rust", np.vstack([rail[116:118], rail[118] - vec(0, 0.5, 0) * 1, rail[118] * 0.86 - vec(0, 1.4, 0)]), 0.021, 8)

    # Pipes down the wall, and what hangs in the middle: a chain with a hook, a rope with a bucket.
    for a, r, mat in ((2.2, 0.12, "rust"), (2.33, 0.07, "pipe"), (4.4, 0.16, "rust")):
        p = [around(R - r - 0.05, a, y) for y in np.arange(-0.05, TOP + 1, 1.0)]
        b.tube("Pipes", mat, p, r, 14)
        for y in np.arange(1.0, TOP, 3.0):
            b.tube("Pipes", mat, [around(R - r - 0.05, a, y), around(R - r - 0.05, a, y + 0.12)], r * 1.3, 14)
    b.beam("Hoist", "wood_dark", (-R - 0.3, TOP + 0.35, 0.9), (R + 0.3, TOP + 0.35, 0.9), 0.24, 0.26)
    a = np.linspace(0, 2 * math.pi, 25)
    b.lathe("Hoist", "iron", (0.55, TOP + 0.05, 0.9), [(0.0, -0.04), (0.2, -0.04), (0.2, -0.04), (0.17, 0), (0.2, 0.04), (0.2, 0.04), (0, 0.04)], 24, kit.turn_z(0) @ kit.turn_x(90))
    b.tube("Hoist", "rope", [vec(0.74, y, 0.9) + vec(0.02 * math.sin(y * 0.3), 0, 0.02 * math.cos(y * 0.23)) for y in np.arange(13.0, TOP, 0.8)], 0.017, 7)
    b.tube("Hoist", "rope", [vec(0.36, y, 0.9) + vec(0.05 * math.sin(y * 0.2), 0, 0.03 * math.cos(y * 0.21)) for y in np.arange(4.0, TOP, 0.8)], 0.017, 7)
    b.lathe("Hoist", "wood_dark", (0.74, 12.45, 0.9), [(0, 0), (0.17, 0), (0.17, 0), (0.22, 0.4), (0.22, 0.4), (0.2, 0.4), (0.16, 0.05)], 16)
    for y in (12.53, 12.76):
        b.lathe("Hoist", "rust", (0.74, y, 0.9), [(0.19 + (y - 12.45) * 0.1, 0), (0.2 + (y - 12.45) * 0.1, 0.03)], 16)
    for d in (-1, 1):
        b.tube("Hoist", "rope", [(0.74 + d * 0.2, 12.85, 0.9), (0.74, 13.1, 0.9)], 0.012, 6)
    stalactites(b, "Lime", [around(R - 0.18, x, y - 0.02) for x, y in zip(b.rng.uniform(0, 6.28, 30), b.rng.choice(np.arange(4.5, TOP, 6.0), 30))], 0.6)
    b.build(only_sources=("Tread", "Baluster"))
    kit.export("shaft.glb")

    st = Stage("04_shaft", "Shaft")
    st.environment(ambient=(0.4, 0.5, 0.52), ambient_energy=0.035, fog_density=0.009, fog_length=50.0, anisotropy=0.2)
    st.model("Model", "shaft.glb")
    st.water((0, 0, 0), (2 * R + 0.3, 2 * R + 0.3), is_round=True, ripples=0.012, ripple_size_m=1.4, drops=0.35, mirror_least=0.35, blur=0.012,
             body_color="Color(0.04, 0.05, 0.035, 1)")
    for k, d in enumerate(doors):
        a = d.s / R
        out = around(1, a)
        start = around(R + 3.2, a, d.base + 1.7)
        st.spot(f"Way{k + 1}", start, around(-R, a, d.base - 1.0), (1.0, 0.62, 0.3), (9.0, 11.0, 16.0, 18.0, 26.0)[k], 13.0, 36.0, fog=2.0, size=0.12)
        st.omni(f"WayGlow{k + 1}", around(R + 1.2, a, d.base + 1.3), (1.0, 0.62, 0.3), 1.8, 5.0, fog=0.5)
    st.omni("Foot", (1.2, 1.8, 1.4), (1.0, 0.66, 0.36), 1.6, 11.0, shadow=True, fog=0.6, specular=0.0, size=0.1)
    for k, y in enumerate((37.0, 29.0, 21.0, 13.0)):
        st.omni(f"Lift{k + 1}", (0, y, 0), (0.7, 0.78, 0.74), 0.3, 12.0, fog=0.0, specular=0.3)
    st.node("Drips", "MultiMeshInstance3D", script=st.external("Script", "res://teaser/sets/drips.gd"),
            transform=f"Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, {TOP - 2}, 0)", count=40, space=f"Vector3(6, {TOP - 2}, 6)", seconds_between="Vector2(2.9, 7)")
    st.camera("From", (0.15, TOP + 1.2, 0.2), (0.0, 0, -0.3), up=(0, 0, -1))
    st.camera("To", (-0.2, TOP - 2.6, 0.0), (0.1, 0, 0.1), up=(0.38, 0, -0.92))
    way = [w for i, w in enumerate(way) if i % 6 == 0]
    st.way("Stairs", way)
    st.write()
