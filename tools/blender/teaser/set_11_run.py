"""Shot 11: a low tunnel propped with timber. They run away from the camera, and the water comes from behind it.
The camera stands 45 m from the end behind it."""

import math

import numpy as np

import kit
from kit import Arch, WHITE, tint, vec
from stage import Stage
from tunnels import Spine, Tunnel, cable_run, planks, rubble
import things


def build():
    b = kit.Batch(11)
    spine = Spine([(-3, 0, 48), (0, 0, 28), (0, 0, 4), (0, 0, -18), (-1.5, 0, -40), (-7, 0, -60), (-16, 0, -78)])
    t = Tunnel(spine, 2.35, 1.5, rough=0.06)
    cam = 46.0
    holes = [(-1, Arch(cam + 13.0, 0.2, 0.8, 1.35)), (1, Arch(cam + 27.0, 0.2, 0.8, 1.35)), (-1, Arch(cam + 41, 0.2, 0.8, 1.35))]
    for k, (s0, s1, step) in enumerate(((0, 40, 0.4), (40, 80, 0.26), (80, spine.length, 0.4))):
        t.shell(b, f"Shell{k + 1}", "brick", s0, s1, step, [(d, a) for d, a in holes if s0 < a.s < s1])
        t.floor(b, f"Shell{k + 1}", "mud", s0, s1, -0.06, 0.35, 0.11)
    for d, a in holes:
        a.front = spine.point(np.array([a.s]), np.array([0.0]), np.array([1.2]))[0]
        b.ring("Rings", "brick", t.wall(d), a, 0.26, 0.05)
        t.side_tunnel(b, "Rings", "brick_dark", d, a, 5.0, floor_y=0.2, end="brick_dark")
    # Frames of squared timber, some of them askew, with boards behind the posts.
    for k, s in enumerate(np.arange(2.0, spine.length - 1, 3.2)):
        c, f = spine.at(np.array([s]))[0], spine.basis(float(s))

        def at(x, y, z=0.0):
            return c + f @ vec(x, y, z)

        lean = b.rng.normal(0, 0.05, 4)
        name = f"Frames{int(k // 6) + 1}"
        b.beam(name, "wood_dark", at(-1.95 + lean[0], -0.15), at(-1.72 + lean[1], 2.62), 0.22, 0.2, f[:, 2])
        b.beam(name, "wood_dark", at(1.95 + lean[2], -0.15), at(1.72 + lean[3], 2.62), 0.22, 0.2, f[:, 2])
        b.beam(name, "wood_dark", at(-2.1, 2.74 + lean[0]), at(2.1, 2.74 + lean[2]), 0.24, 0.24)
        for d in (-1, 1):
            b.beam(name, "wood_dark", at(d * 1.75, 1.95), at(d * 1.05, 2.64), 0.13, 0.14, f[:, 2])
            b.box(name, "iron", at(d * 1.74, 2.6, 0.125), (0.07, 0.3, 0.012), f, 0.0)
        for j in range(5):
            if b.rng.random() < 0.75:
                x = -1.3 + j * 0.62 + b.rng.normal(0, 0.05)
                b.beam(name, "wood", at(x, 2.9 + b.rng.normal(0, 0.015), 0.4), at(x + b.rng.normal(0, 0.06), 2.9, -3.3), 0.24, 0.035)
        for d in (-1, 1):
            for j in range(4):
                if b.rng.random() < 0.45:
                    y = 0.45 + j * 0.45
                    b.beam(name, "wood", at(d * 2.08, y, 0.2), at(d * 2.08, y + b.rng.normal(0, 0.07), -3.35), 0.03, 0.2)
    cable_run(b, "Cables", t, 1, 0.75, 2.45, 0, spine.length, 2, 3.2, 0.16)
    for s, x, turn in ((cam + 7, -1.45, 10), (cam + 7.8, -1.5, 40), (cam + 19, 1.4, 0), (cam + 33, -1.4, 15)):
        p = spine.point(np.array([s]), np.array([x]), np.array([0.0]))[0]
        (things.barrel if b.rng.random() < 0.5 else things.crate)(b, "Things", p)
    things.sack(b, "Things", spine.point(np.array([cam + 19.8]), np.array([1.45]), np.array([0.0]))[0])
    rubble(b, "Things", [spine.point(np.array([s]), np.array([x]), np.array([0.02]))[0] for s, x in
                         zip(b.rng.uniform(cam - 3, cam + 45, 60), b.rng.choice([-1, 1], 60) * b.rng.uniform(1.2, 2.1, 60))])
    b.build()
    kit.export("run.glb")

    st = Stage("11_run", "Run")
    st.environment(ambient=(0.4, 0.5, 0.52), ambient_energy=0.035, fog_density=0.018, fog_length=80.0, anisotropy=0.45)
    st.model("Model", "run.glb")
    st.water((-7, 0, -15), (40, 130), ripples=0.03, ripple_size_m=1.1, drops=0.25, blur=0.016,
             clear_after_1m="Color(0.12, 0.1, 0.055, 1)", body_color="Color(0.055, 0.055, 0.035, 1)", stream="Vector2(0, -0.8)")
    amber = (1.0, 0.6, 0.27)
    for k, (s, x) in enumerate(((cam + 4.6, 0.7), (cam + 14.2, -0.75), (cam + 23.8, 0.6), (cam + 33.4, -0.6), (cam + 43.0, 0.5), (cam + 52.6, 0.0), (cam - 8, -0.6), (cam - 21, 0.6))):
        # The frames stand every 3.2 m from s = 2.
        s = 2.0 + 3.2 * round((s - 2.0) / 3.2)
        st.lantern(f"Lamp{k + 1}", spine.point(np.array([s]), np.array([x]), np.array([2.6]))[0], 2.5, 10.0, drop=0.12, shadow=k < 5, fog=0.7, tone=amber)
    for k, (d, a) in enumerate(holes):
        st.spot(f"Side{k + 1}", spine.point(np.array([a.s + 0.8]), np.array([d * 6.6]), np.array([1.9]))[0], spine.point(np.array([a.s - 1.0]), np.array([-d * 1.5]), np.array([0.2]))[0],
                amber, 9.0, 12.0, 30.0, fog=2.2, size=0.12)
    st.omni("End", spine.point(np.array([spine.length - 6]), np.array([0.0]), np.array([1.8]))[0], amber, 7.0, 20.0, fog=2.5)
    st.camera("From", spine.point(np.array([cam]), np.array([0.25]), np.array([0.95]))[0], spine.point(np.array([cam + 20]), np.array([-0.1]), np.array([1.35]))[0])
    st.camera("To", spine.point(np.array([cam + 11]), np.array([0.2]), np.array([1.05]))[0], spine.point(np.array([cam + 31]), np.array([-0.1]), np.array([1.35]))[0])
    st.way("Run", [spine.point(np.array([s]), np.array([x]), np.array([0.0]))[0] for s, x in ((cam - 12, 0.0), (cam + 3, -0.15), (cam + 15, 0.1), (cam + 30, 0.0), (cam + 45, 0.1), (cam + 58, 0.0))])
    st.way("Flood", [spine.point(np.array([s]))[0] for s in np.linspace(0, spine.length, 14)])
    st.write()
