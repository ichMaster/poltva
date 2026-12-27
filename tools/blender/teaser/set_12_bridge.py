"""Shot 12: a tall brick chamber where two tunnels meet over deep water. A bridge of planks and ropes leads
from the mouth on the near side to the far bank. Every plank and rope is a node of its own.

The water is at the height 0, the bridge at 8. It leads along -z from z = 0 to z = -LONG."""

import math

import numpy as np

import kit
from kit import Arch, WHITE, tint, vec
from stage import Stage
from tunnels import Spine, Tunnel, pipe_run, planks, rubble, stalactites
import things

HIGH, LONG, WIDE = 8.0, 15.0, 1.25
X0, X1, TOP = -12.0, 12.0, 21.0
NEAR_EDGE, FAR_EDGE = 0.0, -LONG


def sag(z):
    t = np.clip(-np.asarray(z, dtype=float) / LONG, 0, 1)
    return HIGH - 0.55 * 4 * t * (1 - t)


def flat_wall(b, obj, mat, a, c, y0, y1, toward, step=0.35, holes=(), rough=0.06, shift=0.0):
    a, c = np.asarray(a, dtype=float), np.asarray(c, dtype=float)
    d = kit.unit(c - a)
    n = np.cross(d, kit.UP)
    if n @ (np.asarray(toward) - a) < 0:
        n = -n

    def place(s, v):
        p = a + d * s[..., None] + kit.UP * v[..., None]
        return p + n * (kit.fbm(p * 0.4, 3, 12) * rough)[..., None]
    b.surface(obj, mat, place, (0, float(np.linalg.norm(c - a))), (y0, y1), step, toward, holes, uv_shift=(shift, 0))
    return place


def build():
    b = kit.Batch(12)
    middle = vec(0, 9, -LONG / 2)
    # Far wall: the gate in the middle, tall blind arches on both sides.
    zf = FAR_EDGE - 3.4
    gate = Arch(12.0, HIGH + 0.2, 1.9, HIGH + 2.2)
    niches = [Arch(4.1, 1.5, 1.9, 11.5), Arch(19.9, 1.5, 1.9, 11.5)]
    windows = [Arch(8.05, HIGH + 1.2, 0.5, HIGH + 2.3), Arch(15.95, HIGH + 1.2, 0.5, HIGH + 2.3)]
    far = flat_wall(b, "FarWall", "brick", (X0, 0, zf), (X1, 0, zf), -0.05, TOP, middle, 0.27, [gate, *niches, *windows])
    for a in [gate, *niches, *windows]:
        a.front = middle
        b.ring("Rings", "stone" if a is gate else "brick", far, a, 0.45 if a is gate else 0.3, 0.12 if a is gate else 0.06, stone=a is gate)
    for a in niches:
        x = X0 + a.s
        flat_wall(b, "FarWall", "brick_dark", (x - 2.2, 0, zf - 0.8), (x + 2.2, 0, zf - 0.8), 1.2, 14.0, middle, 0.6, shift=5)
        for h in (-1, 1):
            v = np.linspace(1.5, 11.5, 12)
            p = np.stack([np.stack([0 * v + x + h * 1.9, v, 0 * v + z], -1) for z in (zf + 0.02, zf - 0.8)])
            b.grid("FarWall", "brick_dark", p, np.stack([np.stack([0 * v + q, v], -1) for q in (0, 0.8)]), toward=vec(x, 6, zf))
            q = np.linspace(0, math.pi / 2, 10)
            p = np.stack([np.stack([x + h * 1.9 * np.cos(q), 11.5 + 1.9 * np.sin(q), 0 * q + z], -1) for z in (zf + 0.02, zf - 0.8)])
            b.grid("FarWall", "brick_dark", p, np.stack([np.stack([0 * q + w, q * 1.9], -1) for w in (0, 0.8)]), toward=vec(x, 11, zf))
        b.box("FarWall", "stone", (x, 1.42, zf - 0.3), (4.2, 0.2, 1.2), None, 0.03, uv0=(0, 0))
    # Behind the gate a passage with light, behind the windows lit rooms.
    s = Spine([(0, HIGH + 0.2, zf + 0.1), (0, HIGH + 0.2, zf - 9), (-3, HIGH + 0.2, zf - 18)])
    g = Tunnel(s, 1.9, 2.0, rough=0.02)
    g.shell(b, "Gate", "brick", 0, s.length, 0.3)
    g.floor(b, "Gate", "paving", 0, s.length, 0.0, 0.5, 0.03)
    for a in windows:
        x = X0 + a.s
        b.box("Gate", "pane", (x, a.base + 0.75, zf - 0.32), (1.1, 1.8, 0.02), None, 0.0, (0.5, 0.36, 0.2))
        for k in (-0.17, 0.17):
            b.box("Gate", "wood_dark", (x + k, a.base + 0.75, zf - 0.28), (0.05, 1.8, 0.05), None, 0.004)
        for y in (0.4, 0.95):
            b.box("Gate", "wood_dark", (x, a.base + y, zf - 0.28), (1.0, 0.05, 0.05), None, 0.004)
        for h in (-1, 1):
            b.box("Gate", "brick_dark", (x + h * 0.54, a.base + 0.6, zf - 0.17), (0.08, 1.8, 0.36), None, 0.0)
        b.box("Gate", "stone", (x, a.base - 0.05, zf - 0.05), (1.3, 0.12, 0.6), None, 0.015)
    # The other walls and the vault.
    zn = NEAR_EDGE + 2.6
    mouth = Arch(-X0, HIGH + 0.02, 2.3, HIGH + 1.7)
    near = flat_wall(b, "NearWall", "brick", (X0, 0, zn), (X1, 0, zn), -0.05, TOP, middle, 0.4, [mouth])
    mouth.front = middle
    b.ring("Rings", "stone", near, mouth, 0.45, 0.12, stone=True)
    left_hole = Arch(6.0, 12.2, 1.1, 13.0)
    right_hole = Arch(11.5, 10.2, 0.9, 10.8)
    side = {}
    for x, hole in ((X0, left_hole), (X1, right_hole)):
        hole.front = middle
        side[x] = flat_wall(b, "SideWalls", "brick", (x, 0, zn), (x, 0, zf), -0.05, TOP, middle, 0.4, [hole])
        b.ring("Rings", "stone", side[x], hole, 0.35, 0.12, stone=True)
        out = np.sign(x)
        for h in (-1, 1):
            q = np.linspace(0, math.pi / 2, 10)
            zc = zn - hole.s
            p = np.stack([np.stack([0 * q + x + out * w, hole.spring + hole.half * np.sin(q), zc + h * hole.half * np.cos(q)], -1) for w in (-0.02, 3.0)])
            b.grid("SideWalls", "brick_dark", p, np.stack([np.stack([0 * q + w, q], -1) for w in (0, 3.0)]), toward=vec(x, hole.spring, zc))
            p = np.array([[(x + out * w, y, zc + h * hole.half) for y in (hole.base, hole.spring)] for w in (-0.02, 3.0)])
            b.grid("SideWalls", "brick_dark", p, np.array([[(w, y) for y in (0, 0.7)] for w in (0, 3)]), toward=vec(x, hole.spring, zc))
        p = np.array([[(x + out * w, hole.base, zc + h * hole.half) for h in (-1, 1)] for w in (-0.05, 3.0)])
        b.grid("SideWalls", "stone", p, np.array([[(w, h) for h in (0, 2)] for w in (0, 3)]), toward=p + kit.UP)
        things.waterfall(b, "Falls", (x - out * 0.1, hole.base + 0.05, zc), (0, 0, 1), (-out * 2.2, 0, 0), hole.base, hole.half * 1.2, 0.5)
    # Buttresses in the corners, bands of stone.
    for x in (X0, X1):
        for z in (zf, zn):
            b.box("SideWalls", "brick", (x - np.sign(x) * 0.5, 9, z + np.sign(middle[2] - z) * 0.5), (1.4, 19, 1.4), None, 0.0, uv0=(0, -0.5), grain=0)
            b.box("SideWalls", "stone", (x - np.sign(x) * 0.5, 0.4, z + np.sign(middle[2] - z) * 0.5), (1.7, 1.0, 1.7), None, 0.05)
    for y in (6.6, 15.6):
        for x in (X0, X1):
            for z in np.arange(zf + 0.6, zn, 1.2):
                b.box("Bands", "stone", (x, y, z), (0.36, 0.42, 1.17), None, 0.025, tint(b.rng, WHITE, 0.1))
        for x in np.arange(X0 + 0.6, X1, 1.2):
            if abs(x) > 2.4 or y > 14:
                if not (y < 10 and any(abs(x - X0 - a.s) < 2.3 for a in niches)) and not (y > 14 and False):
                    b.box("Bands", "stone", (x, y, zf), (1.17, 0.42, 0.36), None, 0.025, tint(b.rng, WHITE, 0.1))
    a, z = np.meshgrid(np.linspace(0, math.pi, 41), np.linspace(zn, zf, 40), indexing="ij")
    p = np.stack([np.cos(a) * X1, 15.6 + np.sin(a) * 6.5, z], -1)
    b.grid("Vault", "brick_dark", p, np.stack([z, a * 9.5], -1), toward=middle)
    # Ledges on both sides.
    b.box("Banks", "stone", (0, HIGH - 0.2, (NEAR_EDGE + zn) / 2 + 0.1), (6.4, 0.4, zn - NEAR_EDGE + 0.2), None, 0.04, uv0=(0.1, 0.1))
    b.box("Banks", "stone", (0, HIGH, (FAR_EDGE + zf) / 2), (9.6, 0.4, FAR_EDGE - zf), None, 0.04, uv0=(0.3, 0.1))
    for x, w in ((0, 5.6), (0, 4.6)):
        pass
    for z, y, w in (((NEAR_EDGE + zn) / 2 + 0.3, HIGH - 0.4, 6.0), ((FAR_EDGE + zf) / 2 - 0.3, HIGH - 0.2, 9.0)):
        # Brick consoles below the ledges.
        for k in range(5):
            x = (k - 2) * w / 4.6
            for j in range(5):
                d = 2.1 - j * 0.42
                zz = zn - d / 2 if z > -5 else zf + d / 2
                b.box("Banks", "brick", (x, y - 0.22 - j * 0.42, zz), (0.62, 0.42, d), None, 0.01, uv0=(0, 0))
    sp = Spine([(0, HIGH, zn - 0.1), (0, HIGH, 14), (2, HIGH, 26)])
    m = Tunnel(sp, 2.3, 1.7, rough=0.04)
    m.shell(b, "Mouth", "brick", 0, sp.length, 0.3)
    m.floor(b, "Mouth", "paving", 0, sp.length, 0.0, 0.4, 0.04)
    # Posts that hold the ropes, a winch, barrels, a railing on the far side.
    for z in (NEAR_EDGE + 0.35, FAR_EDGE - 0.35):
        base = HIGH + (0.2 if z < -5 else 0.0)
        for x in (-1, 1):
            b.beam("Banks", "wood_dark", (x * 0.82, base - 0.1, z), (x * 0.8, base + 1.75, z), 0.2, 0.2)
            b.tube("Banks", "rope", [(x * 0.82 + 0.13 * math.cos(q), base + 1.18 + q * 0.012, z + 0.13 * math.sin(q)) for q in np.linspace(0, 25, 90)], 0.018, 6)
            b.beam("Banks", "wood_dark", (x * 0.82, base + 1.5, z), (x * 0.95, base, z + (1.2 if z > -5 else -1.2)), 0.12, 0.12)
        b.beam("Banks", "wood_dark", (-0.95, base + 1.7, z), (0.95, base + 1.7, z), 0.14, 0.16)
    for x in (-1, 1):
        things.railing(b, "Banks", [(x * 1.3, HIGH + 0.2, FAR_EDGE - 0.15), (x * 4.6, HIGH + 0.2, FAR_EDGE - 0.15)], 1.0, "wood_dark", 1.1)
    things.barrel(b, "Banks", (3.6, HIGH + 0.2, zf + 0.7))
    things.barrel(b, "Banks", (4.3, HIGH + 0.2, zf + 0.6), 0.26, 0.75)
    things.crate(b, "Banks", (-3.4, HIGH + 0.2, zf + 0.7), (0.9, 0.6, 0.6), 5)
    things.crate(b, "Banks", (-3.5, HIGH + 0.82, zf + 0.7), (0.6, 0.42, 0.5), -12)
    things.washing(b, "Cloth", (-9.5, 13.6, zf + 0.3), (-3.2, 12.6, zf + 0.5), 0.5, 0.95)
    things.washing(b, "Cloth", (3.0, 12.8, zf + 0.5), (9.0, 13.8, zf + 0.4), 0.5, 0.9)
    for x, y0, y1 in ((-6.2, 9.0, 21.0), (6.6, 4.0, 21.0), (2.9, 11.0, 21)):
        b.tube("Cloth", "iron", [(x, y, -9.0) for y in np.linspace(y0, y1, 4)], 0.02, 6)
    for x, r in ((-10.6, 0.22), (10.4, 0.16), (10.9, 0.09)):
        b.tube("Pipes", "rust", [(x, y, zf + 0.5) for y in np.arange(-0.05, 18, 1.5)], r, 16)
        for y in np.arange(1.2, 18, 3):
            b.tube("Pipes", "rust", [(x, y, zf + 0.5), (x, y + 0.14, zf + 0.5)], r * 1.3, 16)
    # Broken piers in the water below: once there was a bridge of stone.
    for x, z, h in ((-0.4, -5.2, 2.3), (0.3, -10.6, 1.4)):
        b.lathe("Banks", "stone", (x, 0, z), [(1.5, -0.03), (1.5, h * 0.6), (1.35, h * 0.62), (1.32, h), (1.32, h), (0.6, h + 0.25), (0, h + 0.1)], 14)
    stalactites(b, "Falls", [(b.rng.uniform(-9, 9), 15.6 + 6.5 * 0.9, b.rng.uniform(zf + 1, zn - 1)) for _ in range(12)], 1.2)
    b.build()
    kit.export("bridge.glb")

    kit.reset()
    b = kit.Batch(13)
    n = 50
    for k in range(n):
        z = -(k + 0.5) * LONG / n
        y = float(sag(z))
        name = f"Plank{k + 1:02d}"
        slope = float(sag(z - 0.1) - sag(z + 0.1)) / 0.2
        along = kit.unit(vec(0, slope, -1))
        w = WIDE * b.rng.uniform(0.94, 1.06)
        basis = np.stack([vec(1, 0, 0), kit.unit(np.cross(along, vec(1, 0, 0))) * -1, along * -1], 1)
        basis[:, 1] = np.cross(basis[:, 2], basis[:, 0])
        turn = basis @ kit.turn_y(b.rng.normal(0, 1.2)) @ kit.turn_z(b.rng.normal(0, 0.7))
        b.box(name, "wood" if k % 5 else "wood_dark", (b.rng.normal(0, 0.02), y, z), (w, 0.045, LONG / n - 0.022), turn, 0.006, tint(b.rng, WHITE, 0.18))
        b.origins[name] = (0, y, z)
    m = 12
    for x, side_ in ((-1, "Left"), (1, "Right")):
        for part, dx, dy, r in (("Deck", 0.56, -0.05, 0.026), ("Hand", 0.72, 1.05, 0.021)):
            for k in range(m):
                z = np.linspace(-k * LONG / m, -(k + 1) * LONG / m, 5)
                name = f"Rope{part}{side_}{k + 1:02d}"
                extra = 0.12 * (0 if part == "Deck" else 1)
                p = np.stack([0 * z + x * dx, sag(z) + dy - extra * 4 * (-z / LONG) * (1 + z / LONG), z], 1)
                b.tube(name, "rope", p, r, 8)
                b.origins[name] = tuple(p[0])
        for k in range(1, m):
            z = -k * LONG / m
            y = float(sag(z))
            t = k / m
            name = f"RopeHanger{side_}{k:02d}"
            b.tube(name, "rope", [(x * 0.72, y + 1.05 - 0.48 * t * (1 - t), z), (x * 0.6, y + 0.4, z), (x * 0.56, y - 0.06, z)], 0.012, 6)
            b.origins[name] = (x * 0.72, y + 1.0, z)
    b.build()
    kit.export("bridge_planks.glb")

    st = Stage("12_bridge", "BridgeSet")
    st.environment(ambient=(0.4, 0.5, 0.52), ambient_energy=0.045, fog_density=0.012, fog_length=60.0, anisotropy=0.35)
    st.model("Model", "bridge.glb")
    st.model("Bridge", "bridge_planks.glb")
    st.water((0, 0, (zf + zn) / 2), (X1 - X0, zn - zf), ripples=0.035, ripple_size_m=1.8, drops=0.1, blur=0.02,
             body_color="Color(0.05, 0.055, 0.035, 1)", mirror_least=0.08)
    amber = (1.0, 0.62, 0.3)
    st.spot("GateLight", (0, HIGH + 2.9, zf - 5.5), (0, HIGH + 0.3, -1), amber, 24.0, 30.0, 36.0, fog=1.0, size=0.2)
    st.omni("GateGlow", (0, HIGH + 2.6, zf - 2.2), amber, 2.6, 9.0, fog=0.7)
    for k, x in enumerate((-2.75, 2.75)):
        st.lantern(f"GateLamp{k + 1}", (x, HIGH + 2.9, zf + 0.45), 2.2, 12.0, shadow=True, fog=0.6)
        st.model(f"GateBracket{k + 1}", "wall_lamp.glb", position=(x, HIGH + 2.87, zf + 0.02))
    st.lantern("FarPost", (0.0, HIGH + 1.8, FAR_EDGE - 0.35), 1.2, 7.0, shadow=True, fog=0.5)
    st.lantern("NearPost", (-0.55, HIGH + 1.6, NEAR_EDGE + 0.35), 1.2, 7.0, shadow=True, fog=0.4)
    st.omni("NicheLeft", (X0 + 4.1, 2.2, zf + 0.2), amber, 2.2, 9.0, fog=1.4)
    st.omni("NicheRight", (X0 + 19.9, 2.2, zf + 0.2), amber, 2.2, 9.0, fog=1.4)
    st.omni("LeftHole", (X0 - 1.6, 13.0, zn - 6.0), amber, 3.2, 11.0, shadow=True, fog=0.9)
    st.omni("RightHole", (X1 + 1.6, 11.0, zn - 11.5), amber, 3.2, 11.0, shadow=True, fog=0.9)
    st.omni("Lift", (0, 14.0, -6), (0.6, 0.7, 0.7), 0.5, 26.0, fog=0.0, specular=0.0)
    st.camera("From", (0.75, HIGH + 2.75, 4.6), (0.0, HIGH + 0.55, -9))
    st.camera("To", (0.55, HIGH + 2.6, 2.7), (0.0, HIGH + 0.7, -11))
    zs = np.linspace(5, 0, 4)
    way = [(0, HIGH + 0.02, z) for z in zs] + [(0, float(sag(z)) + 0.025, z) for z in np.linspace(-1.5, -LONG, 9)] + [(0, HIGH + 0.2, FAR_EDGE - 1.2), (0, HIGH + 0.22, zf - 4)]
    st.way("Cross", way)
    st.place("Leap", (0, float(sag(-LONG * 0.8)) + 0.025, -LONG * 0.8), (0, 0, -30))
    st.place("Land", (0, HIGH + 0.2, FAR_EDGE - 0.9), (0, 0, -30))
    st.place("Child", (0.3, HIGH + 0.2, FAR_EDGE - 1.8), (0, 0, 0))
    st.place("Waiting1", (-1.7, HIGH + 0.2, FAR_EDGE - 1.6), (0, 0, 0))
    st.place("Waiting2", (1.9, HIGH + 0.2, FAR_EDGE - 1.9), (0, 0, 0))
    st.place("Waiting3", (0.9, HIGH + 0.22, zf - 1.0), (0, 0, 0))
    st.write()
