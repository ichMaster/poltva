"""Shot 06: an old tram has stood in this tunnel since the war, and people live in it."""

import math

import numpy as np

import kit
from kit import Arch, WHITE, tint, vec
from stage import Stage
from tunnels import Spine, Tunnel, cable_run, pipe_run, planks, rubble
import things
import tram

AMBER = (1.0, 0.64, 0.32)
# Middle of the tram.
TX, TZ = 1.35, -10.5
GROUND = 0.0


def build():
    b = kit.Batch(6)
    spine = Spine([(0, 0, 9), (0, 0, -20), (0.8, 0, -38), (4.5, 0, -56), (12, 0, -74)])
    t = Tunnel(spine, 4.5, 1.9, rough=0.05, squash=0.94)
    left = [Arch(18.7, 0.0, 1.0, 1.5), Arch(33.0, 0.0, 1.3, 1.6)]
    right = [Arch(44.0, 0.0, 1.3, 1.6)]
    holes = [(-1, a) for a in left] + [(1, a) for a in right]
    for k, (s0, s1, step) in enumerate(((0, 32, 0.28), (32, spine.length, 0.45))):
        t.shell(b, f"Shell{k + 1}", "brick", s0, s1, step, [(d, a) for d, a in holes if s0 < a.s < s1])
        t.floor(b, f"Floor{k + 1}", "paving", s0, s1, 0.012, 0.2 + 0.25 * k, 0.05)
    for d, a in holes:
        a.front = spine.point(np.array([a.s]), np.array([0.0]), np.array([1.2]))[0]
        b.ring("Rings", "brick", t.wall(d), a, 0.28, 0.06)
        t.side_tunnel(b, "Rings", "brick_dark", d, a, 5.0 if a.s > 20 else 2.4, floor_y=0.02, end="brick_dark")
    t.rib(b, "Rib", "brick", 0.6, 0.24)
    for k, s in enumerate(np.arange(4.5, spine.length - 1, 7.0)):
        b.instance(f"Rib{k + 2}", "Rib", kit.place_matrix(spine.point(np.array([s]))[0], spine.basis(float(s))))
    # Rails between the stones.
    for x in (-0.5, 0.5):
        s = np.arange(0, spine.length, 1.0)
        p = spine.point(s, 0 * s + TX + x, 0 * s + 0.045)
        for o, w, h in ((0.0, 0.06, 0.05), (0.055, 0.02, 0.035)):
            for q, r in zip(p[:-1], p[1:]):
                b.beam("Rails", "iron", q + vec(o, -0.01, 0), r + vec(o, -0.01, 0), w, h + 0.05, colour=(0.75, 0.6, 0.5))
    tram.build(b)
    move = vec(TX, 0.05, TZ)
    for name in ("Tram", "TramGlass"):
        for mat in b.parts[name].values():
            for i, piece in enumerate(mat):
                mat[i] = (piece[0] + move, *piece[1:])
        b.origins[name] = move

    # The stove pipe leaves the roof and goes up to the crown.
    pipe = [vec(TX - 0.61, 2.75, TZ + 2.5), vec(TX - 0.61, 3.7, TZ + 2.5), vec(TX - 0.66, 3.85, TZ + 2.5), vec(TX - 1.3, 4.35, TZ + 2.6), vec(TX - 1.36, 4.5, TZ + 2.6), vec(TX - 1.36, 5.3, TZ + 2.6)]
    b.tube("Pipe", "rust", pipe, 0.07, 14)
    for q in (pipe[1], pipe[3]):
        b.tube("Pipe", "rust", [q - vec(0, 0.04, 0), q + vec(0, 0.04, 0)], 0.082, 14)
    b.lathe("Pipe", "rust", pipe[-1] + vec(0, 0.12, 0), [(0.17, 0.0), (0.0, 0.1)], 14)
    b.lathe("Pipe", "rust", pipe[-1] + vec(0, 0.12, 0), [(0.0, 0.09), (0.17, -0.005)], 14)
    for a in (0, 2.1, 4.2):
        b.tube("Pipe", "iron", [pipe[-1] + vec(math.cos(a) * 0.06, 0, math.sin(a) * 0.06), pipe[-1] + vec(math.cos(a) * 0.13, 0.13, math.sin(a) * 0.13)], 0.005, 5)

    # Steps of crates to the near platform, a mat, boots.
    x0 = TX - tram.SIDE
    things.crate(b, "Crates", (x0 - 0.38, 0.02, TZ + 3.55), (0.85, 0.26, 0.5), 88)
    things.crate(b, "Crates", (x0 - 0.12, 0.02, TZ + 3.6), (0.8, 0.52, 0.36), 91)
    things.crate(b, "Crates", (x0 - 0.35, 0.02, TZ + 0.55), (0.75, 0.42, 0.45), -4)
    things.crate(b, "Crates", (x0 - 0.33, 0.47, TZ + 0.5), (0.6, 0.35, 0.4), 9)
    things.crate(b, "Crates", (-3.85, 0.02, -4.0), (0.9, 0.6, 0.6), 82)
    things.crate(b, "Crates", (-3.8, 0.65, -4.1), (0.7, 0.45, 0.5), 96)
    things.crate(b, "Crates", (-3.7, 0.02, -13.2), (0.9, 0.55, 0.6), 80)
    things.barrel(b, "Crates", (-3.75, 0.02, -5.2), 0.31, 0.92, lid=False)
    things.barrel(b, "Crates", (-3.9, 0.02, -12.2))
    things.barrel(b, "Crates", (x0 - 0.42, 0.02, TZ - 3.4), 0.3, 0.88, lid=False)
    # Table outside with what they had for supper.
    tx, tz = -1.05, -9.2
    things.table(b, "Table", (tx, 0.02, tz), (0.8, 0.76, 1.35), 4)
    for x, z, turn in ((tx - 0.75, tz + 0.3, 85), (tx - 0.7, tz - 0.45, 100), (tx + 0.72, tz - 0.1, 90)):
        things.stool(b, "Table", (x, 0.02, z), turn)
    top = 0.78
    things.pot(b, "Table", (tx + 0.1, top, tz - 0.15), 0.13, 0.17)
    things.jug(b, "Table", (tx - 0.2, top, tz + 0.05), 0.27)
    for x, z in ((-0.22, 0.4), (0.2, 0.32), (-0.24, -0.42), (0.24, -0.45)):
        b.lathe("Table", "clay", (tx + x, top, tz + z), [(0, 0.004), (0.05, 0.0), (0.085, 0.035), (0.09, 0.05), (0.078, 0.036), (0.045, 0.012), (0, 0.012)], 16, colour=(1.2, 1.1, 0.95))
        b.lathe("Table", "enamel", (tx + x * 0.45, top, tz + z * 0.8), [(0, 0), (0.038, 0), (0.04, 0.085), (0.036, 0.085), (0.034, 0.01)], 12)
    # Wash tub, shelf on the wall, bench, firewood, a bicycle wheel, tools.
    b.lathe("Home", "wood", (-2.95, 0.02, -7.0), [(0.0, 0.05), (0.38, 0.05), (0.38, 0.0), (0.44, 0.4), (0.44, 0.4), (0.41, 0.4), (0.36, 0.08)], 22)
    for y in (0.1, 0.32):
        b.lathe("Home", "rust", (-2.95, 0.02 + y, -7.0), [(0.4 + y * 0.14, 0), (0.405 + y * 0.14, 0.04)], 22)
    things.bench(b, "Home", (-3.85, 0.02, -8.4), 1.7, 90)
    for k, y in enumerate((1.15, 1.6)):
        b.box("Home", "wood", (-4.28, y, -8.5), (0.28, 0.035, 2.2), None, 0.005, grain=2)
        for z in np.arange(-9.5, -7.5, 0.21):
            if b.rng.random() < 0.8:
                pick = b.rng.integers(3)
                at = (-4.27, y + 0.018, z)
                if pick == 0:
                    things.jug(b, "Home", at, b.rng.uniform(0.17, 0.28))
                elif pick == 1:
                    things.pot(b, "Home", at, b.rng.uniform(0.07, 0.1), b.rng.uniform(0.1, 0.17))
                else:
                    b.box("Home", "wood", (at[0], at[1] + 0.08, at[2]), (0.16, 0.16, 0.18), None, 0.005, tint(b.rng, (0.9, 0.6, 0.45)))
    for z in (-9.45, -7.55):
        b.beam("Home", "rust", (-4.45, 1.12, z), (-4.15, 1.12, z), 0.03, 0.02)
        b.beam("Home", "rust", (-4.42, 0.85, z), (-4.17, 1.12, z), 0.03, 0.02)
    for k in range(34):
        r = k % 7
        y = 0.07 + (k // 7) * 0.115
        z = -11.4 + r * 0.125 - (0.06 if (k // 7) % 2 else 0) - 3.2
        b.tube("Home", "wood_dark", [(-4.35, y, z), (-3.75 + b.rng.normal(0, 0.03), y, z)], 0.055, 8, tint(b.rng, WHITE, 0.3))
    a = np.linspace(0, 2 * math.pi, 33)
    c = vec(-4.2, 2.1, -5.4)
    b.tube("Home", "rust", c + np.stack([0 * a + 0.0, np.cos(a) * 0.32, np.sin(a) * 0.32], 1), 0.014, 7, caps=False)
    for k in range(14):
        q = k * 2 * math.pi / 14
        b.tube("Home", "iron", [c, c + vec(0, math.cos(q) * 0.32, math.sin(q) * 0.32)], 0.0025, 4, caps=False)
    things.sack(b, "Home", (-3.8, 0.02, -10.4), 0.3, 0.6)
    things.sack(b, "Home", (-3.45, 0.02, -10.75), 0.26, 0.5, (0.65, 0.55, 0.45))
    things.ladder(b, "Home", (x0 - 0.45, 0.02, TZ - 1.9), (x0 + 0.02, 3.15, TZ - 1.9), 0.4)
    # Laundry from the roof of the tram to hooks in the wall.
    for z, y, sag in ((-6.9, 3.35, 0.32), (-12.4, 3.5, 0.3), (-15.8, 3.45, 0.35)):
        things.washing(b, "Laundry", (TX - 0.95, 2.95, z - 0.1), (-4.2, y, z + 0.3), sag, 0.95, 0.45)
    things.washing(b, "Laundry", (TX + 1.0, 3.0, -7.5), (4.2, 3.2, -7.9), 0.25, 0.9, 0.3)
    things.washing(b, "Laundry", (-3.9, 2.95, -19.0), (4.0, 3.1, -19.4), 0.4, 0.8, 0.5)
    pipe_run(b, "Pipes", t, 1, 0.5, 2.6, 0.13, 0, spine.length, "rust", every=3.4, bracket=3.4)
    cable_run(b, "Pipes", t, -1, 0.5, 3.1, 0, spine.length, 3, 3.5, 0.15)
    rubble(b, "Rubble", [(b.rng.choice([-4.0, 3.9]) + b.rng.normal(0, 0.25), 0.04, b.rng.uniform(-30, 2)) for _ in range(40)])
    b.build()
    kit.export("tram.glb")

    st = Stage("06_tram", "Tram")
    st.environment(ambient=(0.42, 0.5, 0.5), ambient_energy=0.05, fog_density=0.014, fog_length=80.0, anisotropy=0.4)
    st.model("Model", "tram.glb")
    st.water((0, 0.0, -30), (40, 90), ripples=0.004, ripple_size_m=0.9, drops=0.03, blur=0.01,
             clear_after_1m="Color(0.25, 0.21, 0.13, 1)", body_color="Color(0.05, 0.05, 0.035, 1)")
    st.omni("InsideNear", (TX, 2.45, TZ + 1.0), AMBER, 3.8, 9.0, shadow=True, fog=0.7, size=0.06)
    st.omni("InsideFar", (TX, 2.45, TZ - 1.7), AMBER, 3.8, 9.0, shadow=True, fog=0.7, size=0.06)
    st.omni("PlatformNear", (TX - 0.1, 2.4, TZ + 3.6), AMBER, 1.6, 5.0, shadow=True, fog=1.0, size=0.05)
    st.lantern("OverTheTable", (-1.5, 4.9, -9.3), 1.9, 8.5, drop=2.35, shadow=True, fog=0.6)
    st.lantern("AtTheSteps", (x0 - 0.12, 2.72, TZ + 4.0), 1.2, 6.0, shadow=True, fog=0.6)
    st.lantern("OnTheWall", (-4.0, 2.7, -14.2), 1.8, 7.0, fog=1.4)
    st.lantern("Farther", (3.3, 3.1, -24.0), 1.8, 8.0, fog=1.6)
    st.lantern("Farthest", (-2.6, 3.3, -31.0), 2.0, 9.0, fog=1.8)
    st.omni("SideLeft", (-6.2, 1.6, -24.0), AMBER, 2.0, 7.0, fog=1.5)
    st.omni("SideRight", (7.0, 1.7, -35.0), AMBER, 3.0, 8.0, fog=1.5)
    st.omni("End", (9.0, 2.6, -66.0), AMBER, 7.0, 22.0, fog=2.4)
    st.omni("Lift", (-1.5, 3.8, 0.5), (0.8, 0.75, 0.62), 0.25, 12.0, fog=0.0, specular=0.0)
    smoke = st.sub("QuadMesh", size="Vector2(1, 1)")
    st.node("Smoke", "MeshInstance3D", mesh=smoke, transform=f"Transform3D(2.4, 0, 0, 0, 1.7, 0, 0, 0, 1, {TX - 1.36}, 6.0, {TZ + 2.6})",
            material_override=st.external("Material", "res://teaser/materials/smoke.tres"), cast_shadow=0,
            **{"instance_shader_parameters/thickness": 0.6, "instance_shader_parameters/rise": 0.2, "instance_shader_parameters/foot": 0.08})
    st.camera("From", (-2.75, 1.5, 0.6), (-0.4, 1.75, -9.5))
    st.camera("To", (-2.85, 1.6, -2.6), (-0.2, 1.75, -12.5))
    st.way("Walk", [(-1.9, 0.02, -1.6), (-2.2, 0.02, -5.0), (-2.45, 0.02, -9.0), (-2.4, 0.02, -13.0), (-1.9, 0.02, -20.0), (-0.8, 0.02, -34.0)])
    st.place("Nod", (-0.2, 0.02, -7.6), (-2.3, 0, -6.5))
    st.place("Steps", (x0 - 0.38, 0.28, TZ + 3.55), (-2.4, 0, -6.0))
    st.place("TableLeft", (tx - 0.75, 0.02, tz + 0.3), (tx, 0, tz + 0.2))
    st.place("TableBack", (tx - 0.7, 0.02, tz - 0.45), (tx, 0, tz - 0.3))
    st.place("TableRight", (tx + 0.72, 0.02, tz - 0.1), (tx, 0, tz))
    st.place("Window", (TX - 0.55, 0.83, TZ + 1.45), (-3, 0, TZ + 1.45))
    st.place("InsideFar", (TX - 0.1, 0.83, TZ - 1.0), (TX + 1, 0, TZ - 1.0))
    st.place("Tub", (-2.35, 0.02, -7.0), (-2.95, 0, -7.0))
    st.place("FarStand", (1.4, 0.02, -22.0), (-1.0, 0, -18))
    st.write()
