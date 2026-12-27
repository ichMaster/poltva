"""Shot 02: a brick tunnel 190 m long that turns a little to the right, ankle-deep in water."""

import math

import numpy as np

import kit
from kit import Arch, tint, vec
from stage import Stage
from tunnels import Spine, Tunnel, cable_run, lime_sheet, pipe_run, rubble, stalactites
import things

AMBER, DIM = (1.0, 0.6, 0.28), (1.0, 0.72, 0.46)


def build():
    b = kit.Batch(2)
    spine = Spine([(0, 0, 14), (0, 0, -20), (1.2, 0, -55), (6, 0, -92), (16, 0, -130), (31, 0, -165)])
    t = Tunnel(spine, 3.0, 1.75, rough=0.045)
    # The ways that lead off, with their distance from the start, which lies 14 m behind the camera.
    left = [Arch(43.0, 0.25, 1.0, 1.55), Arch(86.0, -0.12, 1.25, 1.5), Arch(133.0, 0.25, 1.0, 1.5)]
    right = [Arch(29.5, 0.9, 0.62, 1.55), Arch(64.0, -0.12, 1.3, 1.5), Arch(110.0, 0.25, 1.0, 1.5)]
    holes = [(-1, a) for a in left] + [(1, a) for a in right]
    for k, (s0, s1, step) in enumerate(((0, 40, 0.25), (40, 80, 0.33), (80, spine.length, 0.5))):
        t.shell(b, f"Shell{k + 1}", "brick", s0, s1, step, [(d, a) for d, a in holes if s0 < a.s < s1])
        t.floor(b, f"Floor{k + 1}", "mud", s0, s1, -0.17, 0.35 + 0.2 * k, 0.07)
    for d, a in holes:
        a.front = spine.point(np.array([a.s]), np.array([0.0]), np.array([1.2]))[0]
        b.ring("Rings", "brick", t.wall(d), a, 0.26, 0.05, 0.088, jambs=True)
        base, out, along = t.side_tunnel(b, "Sides", "brick_dark", d, a, 9.0, end="brick_dark")
        if a.base > 0:
            c = base + out * 0.12 + kit.UP * (a.base - 0.07)
            b.box("Rings", "stone", c, (a.half * 2 + 0.5, 0.16, 0.5), np.stack([along, kit.UP, np.cross(along, kit.UP)], 1), 0.02, uv0=(0, 0))

    t.rib(b, "Rib", "brick", 0.62, 0.24)
    for k, s in enumerate(np.arange(8.0, spine.length - 3, 7.0)):
        b.instance(f"Rib{k + 2}", "Rib", spine.matrix(np.array([s]))[0] if False else kit.place_matrix(
            spine.point(np.array([s]))[0], spine.basis(float(s))))

    # A pipe that is still whole, one that has come down, and cables of which some hang loose.
    pipe_run(b, "Pipes", t, 1, 0.42, 2.35, 0.13, 0, 63.0, "rust", every=3.5, bracket=3.5)
    pipe_run(b, "Pipes", t, 1, 0.42, 2.35, 0.13, 66.5, 140.0, "rust", every=3.5, bracket=3.5)
    cable_run(b, "Pipes", t, -1, 0.33, 2.15, 0, 120.0, 4, 3.5, 0.13)
    p = [spine.point(np.array([s]), np.array([x]), np.array([y]))[0] for s, x, y in
         ((31.0, -2.65, 2.05), (31.7, -2.5, 1.2), (32.6, -2.2, 0.35), (33.5, -1.7, -0.02), (34.6, -1.2, -0.05))]
    b.tube("Pipes", "iron", p, 0.016, 6)
    fallen = [spine.point(np.array([s]), np.array([x]), np.array([y]))[0] for s, x, y in ((24.0, 2.55, 0.5), (27.6, 1.35, 0.0))]
    b.tube("Pipes", "rust", fallen, 0.13, 14)

    rng = b.rng
    for s in (17.5, 22.0, 27.3, 36.2, 40.5, 47.0, 53.5, 61.0, 71.0, 83.0, 96.0):
        side = -1 if rng.random() < 0.5 else 1
        if any(abs(a.s - s) < 2 and d == side for d, a in holes):
            side = -side
        # Lime has run down in thin threads from the cracks.
        for _ in range(rng.integers(4, 9)):
            q = s + rng.normal(0, 0.5)
            if any(abs(a.s - q) < a.half + 0.4 and d == side for d, a in holes):
                continue
            v1 = rng.uniform(1.6, 4.4)
            v0 = max(0.0, v1 - rng.uniform(0.5, 2.2))
            lime_sheet(b, "Lime", t.wall(side), q, v0, v1, rng.uniform(0.015, 0.05), spine.point(np.array([q]), np.array([0.0]), np.array([1.6]))[0])
        tips = [spine.point(np.array([s + rng.normal(0, 0.8)]), np.array([side * rng.uniform(0.2, 1.7)]), np.array([0.0]))[0] for _ in range(5)]
        for q in tips:
            across = float((q - spine.point(np.array([s]))[0]) @ spine.right(np.array([s]))[0])
            q[1] = 1.75 + math.sqrt(max(9.0 - across ** 2, 0.1)) - 0.02
        stalactites(b, "Lime", tips, 0.65)

    # What the water has left along the walls.
    heap = []
    for s in np.concatenate([rng.uniform(15, 60, 46), rng.normal(27, 1.2, 26), rng.normal(45, 1.0, 20)]):
        side = rng.choice([-1, 1])
        heap.append(spine.point(np.array([s]), np.array([side * (2.75 - abs(rng.normal(0, 0.45)))]), np.array([rng.uniform(-0.14, 0.03)]))[0])
    rubble(b, "Rubble", heap)
    for s, x, tilt in ((25.6, -2.25, 80), (57.0, 2.2, 30)):
        q = spine.point(np.array([s]), np.array([x]), np.array([0.08]))[0]
        things.barrel(b, "Rubble", q, 0.27, 0.8, kit.turn_y(tilt) @ kit.turn_x(78))
    b.beam("Rubble", "wood_dark", spine.point(np.array([19.0]), np.array([-2.9]), np.array([1.1]))[0],
           spine.point(np.array([21.5]), np.array([-1.9]), np.array([-0.1]))[0], 0.24, 0.05)

    b.build(only_sources=())
    kit.export("long_tunnel.glb")

    st = Stage("02_long_tunnel", "LongTunnel")
    st.environment(ambient=(0.42, 0.5, 0.5), ambient_energy=0.035, fog_density=0.018, fog_length=120.0, anisotropy=0.45)
    st.model("Model", "long_tunnel.glb")
    st.water((spine.at(np.array([80.0]))[0][0], 0, -76), (90, 200), ripples=0.022, ripple_size_m=1.3, drops=0.12, blur=0.014,
             clear_after_1m="Color(0.12, 0.1, 0.055, 1)", body_color="Color(0.06, 0.06, 0.04, 1)")
    # Light from the ways that lead off. Nobody sees the lamps themselves.
    for name, d, a, e in (("SideA", -1, left[0], 40.0), ("SideB", 1, right[1], 55.0), ("SideC", -1, left[1], 55.0),
                          ("SideD", 1, right[2], 60.0), ("SideE", -1, left[2], 70.0)):
        x = t.half + 5.0
        start = spine.point(np.array([a.s + 1.2]), np.array([d * x]), np.array([2.3]))[0]
        end = spine.point(np.array([a.s - 1.6]), np.array([-d * 2.0]), np.array([0.2]))[0]
        st.spot(name, start, end, AMBER if name != "SideA" else DIM, e, 16.0, 34.0, fog=2.4, size=0.12)
        st.omni(name + "Glow", spine.point(np.array([a.s]), np.array([d * (t.half + 2.2)]), np.array([1.5]))[0], AMBER, 2.5, 6.0, fog=0.8)
    for k, s in enumerate((160.0, 184.0)):
        st.omni(f"Far{k + 1}", spine.point(np.array([s]), np.array([-1.2]), np.array([2.4]))[0], AMBER, 14.0, 30.0, fog=2.5)
    st.omni("Behind", (1.6, 2.7, 13.0), DIM, 1.9, 17.0, shadow=True, fog=0.3, specular=0.4, size=0.1)
    # So little that one only sees the shape of the vault.
    for k, q in enumerate(np.arange(16.0, 150.0, 13.0)):
        st.omni(f"Lift{k + 1}", spine.point(np.array([q]), np.array([0.8 * (-1) ** k]), np.array([2.6]))[0], (0.75, 0.78, 0.7), 0.42, 12.0, fog=0.0, specular=0.3)
    st.node("Drips", "MultiMeshInstance3D", script=st.external("Script", "res://teaser/sets/drips.gd"),
            transform="Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 4.4, -22)", count=70, space="Vector3(3.6, 4.4, 60)")
    st.camera("From", (-0.75, 1.0, 9.0), (0.15, 1.95, -8))
    st.camera("To", (-0.5, 1.2, 5.0), (0.2, 1.95, -12))
    st.way("Walk", [spine.point(np.array([s]), np.array([x]), np.array([-0.15]))[0] for s, x in
                    ((13.0, 0.1), (24.0, 0.25), (40.0, 0.0), (60.0, -0.1), (90.0, 0.1), (130.0, 0.0), (165.0, 0.0))])
    st.write()
