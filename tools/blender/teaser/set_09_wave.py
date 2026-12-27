"""Shot 09: a wide tunnel of stone and brick with iron ribs. It bends, and round the bend comes the water."""

import math

import numpy as np

import kit
from kit import Arch, WHITE, tint, vec
from stage import Stage
from tunnels import Spine, Tunnel, cable_run, pipe_run, planks, rubble
import things


def build():
    b = kit.Batch(9)
    # s = 0 lies behind the camera, the water comes from the far end.
    spine = Spine([(0, 0, 10), (0, 0, -8), (0, 0, -26), (-3.5, 0, -44), (-14, 0, -58), (-30, 0, -65), (-50, 0, -66)])
    t = Tunnel(spine, 3.9, 2.0, rough=0.05, squash=0.92)
    left = Arch(24.0, 0.75, 0.75, 1.9)
    right = Arch(38.0, 0.75, 0.9, 1.9)
    for k, (s0, s1) in enumerate(((0, 32), (32, 64), (64, spine.length))):
        t.shell(b, f"Shell{k + 1}", "brick_dark", s0, s1, 0.32, [(d, a) for d, a in ((-1, left), (1, right)) if s0 < a.s < s1])
        t.floor(b, f"Shell{k + 1}", "mud", s0, s1, -0.1, 0.4, 0.09)
    for d, a in ((-1, left), (1, right)):
        a.front = spine.point(np.array([a.s]), np.array([0.0]), np.array([1.5]))[0]
        b.ring("Rings", "stone", t.wall(d), a, 0.34, 0.08, stone=True)
        t.side_tunnel(b, "Rings", "brick_dark", d, a, 6.0, floor_y=a.base, end="brick_dark")
    # Kerbs of stone along both sides, on which people walk.
    for d in (-1, 1):
        for s in np.arange(0.6, spine.length, 1.2):
            f = spine.basis(float(s))
            p = spine.point(np.array([s]), np.array([d * 3.35]), np.array([0.3]))[0]
            b.box("Kerbs", "stone", p + vec(0, b.rng.normal(0, 0.008), 0), (1.18, 0.86, 1.15), f @ kit.turn_y(90), 0.03, uv0=(0.1 + 0.9 * (int(s) % 3), 0.0),
                  colour=tint(b.rng, WHITE, 0.12))
    # A rib of riveted iron.
    v = np.linspace(0.7, t.crown, 25)
    for side in (-1, 1):
        for inward, w in ((0.02, 0.26), (0.24, 0.26)):
            x, y = t.section(v, inward)
            p = np.stack([np.stack([x * side, y, 0 * v + z], -1) for z in (-w / 2, w / 2)])
            b.grid("Rib", "rust", p, np.stack([np.stack([v, 0 * v + z], -1) for z in (0, w)]), toward=vec(0, 2, 0))
        x0, y0 = t.section(v, 0.02)
        x1, y1 = t.section(v, 0.24)
        p = np.stack([np.stack([x0 * side, y0, 0 * v], -1), np.stack([x1 * side, y1, 0 * v], -1)])
        for z in (-0.008, 0.008):
            b.grid("Rib", "rust", p + vec(0, 0, z), np.stack([np.stack([v, 0 * v], -1), np.stack([v, 0 * v + 0.22], -1)]), toward=p + vec(0, 0, np.sign(z)))
        for q in np.linspace(0.8, t.crown - 0.1, 26):
            x, y = t.section(np.array([q]), 0.235)
            for z in (-0.08, 0.08):
                b.ball("Rib", "rust", (x[0] * side, y[0], z), 0.02, 6)
    for k, s in enumerate(np.arange(4.0, spine.length - 1, 4.0)):
        b.instance(f"Rib{k + 2}", "Rib", kit.place_matrix(spine.point(np.array([s]))[0], spine.basis(float(s))))
    pipe_run(b, "Pipes", t, -1, 0.5, 2.7, 0.2, 0, spine.length, "rust", every=4.0, bracket=4.0, sides=18)
    pipe_run(b, "Pipes", t, -1, 0.3, 2.3, 0.07, 0, spine.length, "pipe", every=3.0, bracket=4.0)
    cable_run(b, "Pipes", t, 1, 0.4, 2.7, 0, spine.length, 4, 4.0, 0.16)
    # What the water will take along.
    for s, x, y, turn in ((20.5, 3.3, 0.73, 0), (21.3, 3.5, 0.73, 30), (28.0, -3.4, 0.73, 0), (44.0, 3.4, 0.73, 0)):
        p = spine.point(np.array([s]), np.array([x]), np.array([y]))[0]
        things.barrel(b, "Things", p, 0.29, 0.86)
    for s, x, turn in ((19.2, 3.4, 12), (29.4, -3.5, -20), (45.5, 3.4, 40)):
        things.crate(b, "Things", spine.point(np.array([s]), np.array([x]), np.array([0.73]))[0], (0.7, 0.5, 0.5), turn)
    for s in (33.0,):
        a, c = (spine.point(np.array([s]), np.array([x]), np.array([0.8]))[0] for x in (-3.0, 3.0))
        planks(b, "Things", a, c, 1.1, "wood", 0.3, 0.05, lengthwise=True)
    b.build(only_sources=("Rib",))
    kit.export("wave.glb")

    st = Stage("09_wave", "Wave")
    st.environment(ambient=(0.4, 0.5, 0.52), ambient_energy=0.035, fog_density=0.022, fog_length=90.0, anisotropy=0.5)
    st.model("Model", "wave.glb")
    st.water((-22, 0, -28), (70, 90), ripples=0.02, ripple_size_m=1.4, drops=0.08, blur=0.014,
             clear_after_1m="Color(0.12, 0.1, 0.055, 1)", body_color="Color(0.055, 0.055, 0.035, 1)", stream="Vector2(0, 0.5)")
    amber = (1.0, 0.6, 0.27)
    for k, (s, side) in enumerate(((22.0, 1), (30.0, -1), (38.0, 1), (46.0, -1), (54.0, 1), (62.0, 1))):
        q = spine.point(np.array([s]), np.array([side * (t.half - 0.45)]), np.array([3.0]))[0]
        st.lantern(f"Lamp{k + 1}", q, 3.4, 12.0, shadow=k < 4, fog=1.2, tone=amber)
        d = spine.right(np.array([s]))[0] * -side
        st.model(f"Bracket{k + 1}", "wall_lamp.glb", position=q - d * 0.43 - vec(0, 0.03, 0), basis=np.stack([np.cross(kit.UP, d), kit.UP, d], 1))
    # The nearest walls would else be black: a light behind the camera, and a cold one so weak that nobody asks for it.
    st.omni("Near", spine.point(np.array([10.0]), np.array([-2.6]), np.array([3.4]))[0], amber, 1.5, 15.0, shadow=True, fog=0.4, specular=0.4, size=0.1)
    for k, s in enumerate((20.0, 34.0, 48.0)):
        st.omni(f"Lift{k + 1}", spine.point(np.array([s]), np.array([-1.0]), np.array([3.4]))[0], (0.66, 0.78, 0.78), 0.4, 14.0, fog=0.0, specular=0.3)
    st.spot("Behind", spine.point(np.array([80.0]), np.array([0.5]), np.array([3.0]))[0], spine.point(np.array([50.0]), np.array([1.5]), np.array([1.0]))[0],
            amber, 40.0, 45.0, 42.0, fog=2.5, size=0.3)
    st.omni("BehindGlow", spine.point(np.array([70.0]), np.array([0.0]), np.array([3.0]))[0], amber, 6.0, 20.0, fog=2.0)
    st.camera("From", (0.6, 1.35, 1.0), (-0.4, 1.9, -30))
    st.camera("To", (0.75, 1.5, 3.2), (-0.4, 1.9, -30))
    st.way("Flood", [spine.point(np.array([s]), np.array([0.0]), np.array([0.0]))[0] for s in np.linspace(spine.length - 1, 0, 12)])
    st.write()
