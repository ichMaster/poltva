"""Shot 01: a dark corner of brick where a tunnel begins. She stands before it with her back to the camera."""

import math

import numpy as np

import kit
from kit import Arch, WHITE, vec
from stage import Stage
from tunnels import Spine, Tunnel, cable_run, pipe_run, rubble, stalactites
import things


def build():
    b = kit.Batch(1)
    spine = Spine([(0, 0, 4), (0, 0, -4), (0.6, 0, -14), (3.0, 0, -28), (8.5, 0, -42)])
    t = Tunnel(spine, 1.75, 1.35, rough=0.03)
    niche = Arch(9.2, 0.35, 0.55, 1.1)
    t.shell(b, "Shell1", "brick", 0, 14, 0.14, [(1, niche)])
    t.shell(b, "Shell2", "brick", 14, spine.length, 0.3)
    t.floor(b, "Floor", "paving", 0, spine.length, -0.015, 0.14, 0.05)
    niche.front = (0, 1, -5.2)
    b.ring("Ring", "brick", t.wall(1), niche, 0.24, 0.045)
    t.side_tunnel(b, "Shell1", "brick_dark", 1, niche, 0.7, floor_y=0.35, end="brick_dark")
    # The pier in front of which she stands: the first thing that her lamp shows.
    x0, x1, z0, z1 = -1.9, -0.42, -2.75, -3.75
    top = 3.05

    def face(a, c, u0):
        a, c = np.asarray(a, dtype=float), np.asarray(c, dtype=float)
        n = np.cross(c - a, kit.UP)
        n = kit.unit(n)

        def place(s, v):
            p = a + kit.unit(c - a) * s[..., None] + kit.UP * v[..., None]
            return p + n * (kit.fbm(p * 1.3, 3, 4) * 0.018)[..., None]
        length = float(np.linalg.norm(c - a))
        middle = (a + c) / 2 + n * 4
        b.surface("Pier", "brick", place, (0, length), (-0.1, top), 0.1, middle, uv_shift=(u0, 0))

    face((x0, 0, z0), (x1, 0, z0), 0.02)
    face((x1, 0, z0), (x1, 0, z1), 1.5)
    b.box("Pier", "stone", (x1 - 0.7, 0.14, (z0 + z1) / 2), (1.56, 0.42, 1.12), None, 0.03, WHITE, uv0=(0.1, 0))
    # Broken corner bricks and one that sticks out.
    for y in np.arange(0.4, top, 0.15):
        if b.rng.random() < 0.4:
            b.box("Pier", "brick", (x1 - 0.05 + b.rng.uniform(-0.005, 0.02), y + 0.035, z0 - 0.08), (0.12, 0.064, 0.25), kit.turn_y(b.rng.normal(0, 3)), 0.008,
                  kit.tint(b.rng, WHITE, 0.2), alpha=b.rng.integers(0, 120) / 255)

    pipe_run(b, "Pipes", t, 1, 0.24, 1.72, 0.07, 0, spine.length, "rust", every=2.6, bracket=2.6, sides=16)
    pipe_run(b, "Pipes", t, 1, 0.2, 1.5, 0.035, 0, spine.length, "pipe", every=1.9, bracket=2.6)
    cable_run(b, "Pipes", t, -1, 0.2, 1.9, 0, spine.length, 3, 2.2, 0.08)
    # A valve on the pipe: from it the drops fall.
    q = vec(1.75 - 0.24, 1.72, -1.9)
    b.lathe("Pipes", "rust", q, [(0.0, -0.13), (0.085, -0.13), (0.1, -0.09), (0.1, 0.09), (0.085, 0.13), (0, 0.13)], 14, kit.frame((0, 0, 1)) @ np.array([[0, 1, 0], [1, 0, 0], [0, 0, -1.0]]))
    a = np.linspace(0, 2 * math.pi, 25)
    wheel = q + vec(-0.2, 0, 0)
    b.tube("Pipes", "iron", wheel + np.stack([0 * a, np.cos(a) * 0.11, np.sin(a) * 0.11], 1), 0.011, 8, caps=False)
    b.tube("Pipes", "iron", [q, wheel], 0.013, 8)
    for k in range(4):
        c = k * math.pi / 2
        b.tube("Pipes", "iron", [wheel, wheel + vec(0, math.cos(c) * 0.11, math.sin(c) * 0.11)], 0.007, 6)
    stalactites(b, "Pipes", [(0.4, 3.0, -2.2), (0.8, 2.82, -4.6), (-0.5, 3.0, -6.5), (0.1, 3.08, -9)], 0.32)
    rubble(b, "Rubble", [(b.rng.uniform(-1.5, 1.5), 0.02, b.rng.uniform(-9, -2)) for _ in range(26)])
    for s in np.arange(18, spine.length - 1, 5.0):
        b.instance(f"Rib{int(s)}", "Rib", kit.place_matrix(spine.point(np.array([s]))[0], spine.basis(float(s))))
    t.rib(b, "Rib", "brick", 0.5, 0.16, steps=34)
    b.build(only_sources=("Rib",))
    kit.export("crank.glb")

    st = Stage("01_crank", "Crank")
    st.environment(ambient=(0.42, 0.5, 0.52), ambient_energy=0.03, fog_density=0.03, fog_length=45.0, exposure=1.25)
    st.model("Model", "crank.glb")
    st.water((0, 0, -20), (30, 56), ripples=0.008, ripple_size_m=0.9, drops=0.35, blur=0.01,
             clear_after_1m="Color(0.2, 0.17, 0.1, 1)", body_color="Color(0.05, 0.05, 0.035, 1)")
    st.omni("Far", (6.5, 1.9, -38), (1.0, 0.62, 0.3), 2.2, 13.0, fog=2.0)
    st.spot("Rim", (1.2, 2.6, -8.5), (-0.4, 1.1, -1.6), (0.7, 0.72, 0.68), 0.6, 12.0, 32.0, fog=0.8, size=0.2, specular=0.15)
    st.node("Drips", "MultiMeshInstance3D", script=st.external("Script", "res://teaser/sets/drips.gd"),
            transform="Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 2.95, -5.5)", count=26, space="Vector3(2.2, 2.95, 9)")
    st.camera("From", (0.62, 1.5, 0.75), (-0.35, 1.28, -2.6))
    st.camera("To", (0.72, 1.55, 0.35), (0.25, 1.3, -4.0))
    st.place("Stand", (-0.12, 0.0, -1.3), (-0.7, 0, -2.75))
    st.place("Lamp", (-0.25, 1.1, -1.75), (-0.8, 1.1, -2.75))
    st.way("Walk", [(-0.12, 0, -1.3), (0.35, 0, -2.4), (0.45, 0, -4.5), (0.5, 0, -9.0), spine.at(np.array([20.0]))[0], spine.at(np.array([34.0]))[0]])
    st.write()
