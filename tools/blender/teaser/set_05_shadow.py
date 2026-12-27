"""Shot 05: a narrow passage. Pipes at the height of the chest run along its left side, and on the even wall
on its right walks her shadow, thrown by a lamp that stands low between the pipes and the camera."""

import math

import numpy as np

import kit
from kit import WHITE, tint, vec
from stage import Stage
from tunnels import rubble
import things

LEFT, RIGHT, HIGH, NEAR, FAR = -1.15, 1.75, 3.1, 5.0, -27.0


def valve(b, obj, q, r, out, wheel=0.13):
    """A valve on a pipe along z, with a wheel that points towards out."""
    q, out = np.asarray(q, dtype=float), kit.unit(out)
    along = kit.frame((0, 0, 1)) @ np.array([[0, 1, 0], [1, 0, 0], [0, 0, -1.0]])
    for z in (-0.16, 0.16):
        b.lathe(obj, "rust", q + vec(0, 0, z), [(r, -0.02), (r * 1.75, -0.02), (r * 1.75, -0.02), (r * 1.75, 0.02), (r * 1.75, 0.02), (r, 0.02)], 16, along)
        for k in range(6):
            a = k * math.pi / 3
            c = q + vec(math.cos(a) * r * 1.45, math.sin(a) * r * 1.45, z)
            b.tube(obj, "iron", [c - vec(0, 0, 0.035), c + vec(0, 0, 0.035)], 0.011, 6)
    b.ball(obj, "rust", q, r * 1.5, 14)
    b.tube(obj, "iron", [q, q + out * (r + 0.2)], 0.02, 8)
    f = kit.frame(out)
    a = np.linspace(0, 2 * math.pi, 29)
    c = q + out * (r + 0.19)
    b.tube(obj, "brass" if wheel > 0.12 else "iron", c + np.outer(np.cos(a), f[:, 1]) * wheel + np.outer(np.sin(a), f[:, 2]) * wheel, 0.013, 8, caps=False)
    for k in range(5):
        d = f[:, 1] * math.cos(k * 2 * math.pi / 5) + f[:, 2] * math.sin(k * 2 * math.pi / 5)
        b.tube(obj, "iron", [c, c + d * wheel], 0.008, 6)


def pipe(b, obj, points, r, mat, flange=2.6, sides=20):
    p = np.asarray(points, dtype=float)
    b.tube(obj, mat, p, r, sides)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    for x in np.arange(flange * 0.4, s[-1], flange):
        c = np.array([np.interp(x, s, p[:, k]) for k in range(3)])
        d = np.array([np.interp(min(x + 0.05, s[-1]), s, p[:, k]) for k in range(3)]) - c
        d = kit.unit(d)
        b.tube(obj, mat, [c - d * 0.03, c + d * 0.03], r * 1.32, sides)
        f = kit.frame(d)
        for k in range(8):
            a = k * math.pi / 4
            o = (f[:, 1] * math.cos(a) + f[:, 2] * math.sin(a)) * r * 1.2
            b.tube(obj, "iron", [c + o - d * 0.042, c + o + d * 0.042], 0.009, 6)


def corner_points(points, r=0.25, n=6):
    """Rounds the corners of a line, as pipes turn."""
    p = [np.asarray(q, dtype=float) for q in points]
    out = [p[0]]
    for a, c, d in zip(p[:-2], p[1:-1], p[2:]):
        e0, e1 = c + kit.unit(a - c) * r, c + kit.unit(d - c) * r
        for t in np.linspace(0, 1, n):
            out.append(e0 * (1 - t) ** 2 + c * 2 * t * (1 - t) + e1 * t ** 2)
    return np.array(out + [p[-1]])


def build():
    b = kit.Batch(5)

    def flat(x, sign, bump):
        def place(s, v):
            p = np.stack([0 * s + x, v, NEAR - s], -1)
            p[..., 0] -= sign * kit.fbm(p * vec(1, 0.6, 0.6), 3, 5) * bump
            return p
        return place

    long = NEAR - FAR
    b.surface("LeftWall", "brick", flat(LEFT, 1, 0.02), (0, long), (-0.1, HIGH), 0.25, vec(0, 1.4, -10))
    b.surface("RightWall", "smooth_brick", flat(RIGHT, -1, 0.008), (0, long), (-0.1, HIGH), 0.25, vec(0, 1.4, -10), uv_shift=(40, 0))
    # A flat brick arch as the ceiling, with iron girders.
    s, x = np.meshgrid(np.arange(0, long + 0.1, 0.3), np.linspace(LEFT, RIGHT, 13), indexing="ij")
    mid, half = (LEFT + RIGHT) / 2, (RIGHT - LEFT) / 2
    p = np.stack([x, HIGH + 0.3 * (1 - ((x - mid) / half) ** 2), NEAR - s], -1)
    b.grid("Ceiling", "brick_dark", p, np.stack([s, x], -1), toward=vec(0, 1, -10))
    for z in np.arange(NEAR - 1.5, FAR, -2.9):
        b.box("Ceiling", "rust", (mid, HIGH + 0.02, z), (half * 2 + 0.1, 0.012, 0.13), None, 0.0)
        b.box("Ceiling", "rust", (mid, HIGH + 0.09, z), (half * 2 + 0.1, 0.14, 0.014), None, 0.0)
    p = np.stack([x, -0.02 + kit.fbm(np.stack([x, 0 * x, s], -1) * 1.1, 3, 8) * 0.03, NEAR - s], -1)
    b.grid("Floor", "paving", p, np.stack([s, x], -1), toward=p + kit.UP)
    b.box("Floor", "stone", (RIGHT - 0.04, 0.09, (NEAR + FAR) / 2), (long, 0.24, 0.1), kit.turn_y(90), 0.015, uv0=(0, 0))
    b.box("Floor", "brick_dark", (mid, 1.4, FAR), (half * 2.2, 3.6, 0.1), None)

    # Pipes at the height of her chest and around it.
    z0, z1 = NEAR, FAR
    pipe(b, "Pipes", [(LEFT + 0.33, 1.22, z) for z in np.linspace(z0, z1, 40)], 0.17, "pipe", 3.1, 24)
    pipe(b, "Pipes", [(LEFT + 0.2, 0.83, z) for z in np.linspace(z0, z1, 40)], 0.085, "rust", 2.2)
    pipe(b, "Pipes", [(LEFT + 0.14, 1.52, z) for z in np.linspace(z0, z1, 40)], 0.055, "rust", 1.7, 14)
    pipe(b, "Pipes", [(LEFT + 0.29, 1.53, z) for z in np.linspace(z0, z1, 40)], 0.032, "brass", 2.0, 12)
    pipe(b, "Pipes", [(LEFT + 0.26, 0.46, z) for z in np.linspace(z0, z1, 40)], 0.12, "rust", 3.4, 20)
    pipe(b, "Pipes", [(LEFT + 0.4, 2.62, z) for z in np.linspace(z0, z1, 40)], 0.2, "rust", 3.8, 24)
    pipe(b, "Pipes", [(LEFT + 0.75, 2.72, z) for z in np.linspace(z0, z1, 40)], 0.07, "pipe", 2.4, 14)
    for z in (-3.55, -10.4, -17.0):
        pipe(b, "Pipes", corner_points([(LEFT + 0.33, 1.22, z), (LEFT + 0.33, 1.95, z), (LEFT + 0.4, 2.62, z)], 0.1), 0.07, "pipe", 0.8, 16)
    for z in (-7.2, -14.6):
        pipe(b, "Pipes", corner_points([(LEFT + 0.2, 0.83, z), (LEFT + 0.5, 0.83, z), (LEFT + 0.5, 0.1, z), (LEFT + 0.5, -0.1, z)], 0.12), 0.05, "rust", 0.7, 14)
    for z in np.arange(NEAR - 0.7, FAR, -2.4):
        b.beam("Pipes", "rust", (LEFT, 1.02, z), (LEFT + 0.55, 1.02, z), 0.06, 0.03)
        b.beam("Pipes", "rust", (LEFT + 0.5, 1.02, z), (LEFT + 0.02, 0.6, z), 0.04, 0.02)
        a = np.linspace(-0.2, math.pi + 0.2, 14)
        b.tube("Pipes", "rust", np.stack([LEFT + 0.33 + np.cos(a) * 0.182, 1.22 + np.sin(a) * 0.182, 0 * a + z], 1), 0.012, 6)
        b.beam("Pipes", "rust", (LEFT, 0.31, z + 0.3), (LEFT + 0.42, 0.31, z + 0.3), 0.05, 0.03)
        b.tube("Pipes", "iron", [(LEFT + 0.4, 2.62, z), (LEFT + 0.4, 3.1, z)], 0.012, 6)
    valve(b, "Pipes", (LEFT + 0.33, 1.22, -1.9), 0.17, (1, 0.25, 0), 0.17)
    valve(b, "Pipes", (LEFT + 0.2, 0.83, -5.0), 0.085, (1, 0, 0), 0.1)
    valve(b, "Pipes", (LEFT + 0.33, 1.22, -8.9), 0.17, (1, 0.4, 0), 0.17)
    valve(b, "Pipes", (LEFT + 0.14, 1.52, -3.0), 0.055, (0.6, 1, 0), 0.08)
    # A gauge with no writing on it.
    b.tube("Pipes", "brass", [(LEFT + 0.29, 1.53, -4.3), (LEFT + 0.29, 1.72, -4.3)], 0.014, 8)
    b.lathe("Pipes", "brass", (LEFT + 0.29, 1.8, -4.3), [(0, -0.02), (0.075, -0.02), (0.08, 0.02), (0.08, 0.02), (0.07, 0.024), (0.07, 0.015)], 22, kit.turn_z(-90) @ np.eye(3))
    b.lathe("Pipes", "matter", (LEFT + 0.31, 1.8, -4.3), [(0.07, 0.0), (0, 0.001)], 20, kit.turn_z(-90))
    for z, k in ((2.6, 0), (-6.0, 1), (-12.5, 2), (-19.5, 3)):
        things.cloth_piece(b, "Rags", [(LEFT + 0.35, 1.41, z), (LEFT + 0.36, 1.42, z - 0.3), (LEFT + 0.35, 1.41, z - 0.55)], 0.42, tint(b.rng, things.LINEN[k * 2 % 8]), "canvas", 0.8, (7, 8))
    rubble(b, "Rubble", [(b.rng.uniform(LEFT + 0.1, LEFT + 0.5), 0.02, b.rng.uniform(FAR + 2, NEAR)) for _ in range(24)])
    things.crate(b, "Rubble", (LEFT + 0.35, 0, -8.0), (0.5, 0.3, 0.4), 7)
    b.build()
    kit.export("shadow.glb")

    st = Stage("05_shadow", "Shadow")
    st.environment(ambient=(0.42, 0.5, 0.5), ambient_energy=0.03, fog_density=0.03, fog_length=40.0, anisotropy=0.45)
    st.model("Model", "shadow.glb")
    st.water((mid, -0.018, (z0 + z1) / 2), (half * 2, long), ripples=0.006, ripple_size_m=0.8, drops=0.15, blur=0.012,
             clear_after_1m="Color(0.2, 0.17, 0.1, 1)", body_color="Color(0.05, 0.05, 0.035, 1)")
    lamp = vec(LEFT + 0.5, 0.76, -0.75)
    st.place("Lamp", lamp, (RIGHT, 0, -6))
    st.spot("LowLamp", lamp, (RIGHT, 1.3, -4.6), (1.0, 0.7, 0.4), 34.0, 26.0, 64.0, fog=0.5, size=0.02, attenuation=1.0, edge=0.5)
    # The crate it stands on goes away with it.
    path = st.model("LampModel", "lantern.glb", position=lamp + vec(-0.02, 0.27, 0.02))
    st.model("LampCrate", "crate.glb", path, position=vec(0.04, -lamp[1] - 0.27, -0.02))
    st.omni("LowLampGlow", lamp + vec(0.0, 0.05, 0), (1.0, 0.62, 0.3), 1.2, 4.0, fog=0.8)
    for k, z in enumerate((-11.5, -18.5, -25.5)):
        st.lantern(f"Hanging{k + 1}", (0.3, HIGH + 0.05, z), 1.1, 6.5, drop=0.25, shadow=k == 0, fog=1.6)
    smoke = st.sub("QuadMesh", size="Vector2(1, 1)")
    for k, (z, h, w, thick) in enumerate(((-6.4, 1.9, 1.5, 0.55), (-10.6, 2.3, 1.8, 0.7), (-15.0, 2.4, 2.0, 0.8), (-21.0, 2.6, 2.2, 0.9))):
        st.node(f"Steam{k + 1}", "MeshInstance3D", mesh=smoke, transform=f"Transform3D({w}, 0, 0, 0, {h}, 0, 0, 0, 1, {LEFT + 0.55}, {0.8 + h / 2}, {z})",
                material_override=st.external("Material", "res://teaser/materials/smoke.tres"), cast_shadow=0,
                **{"instance_shader_parameters/thickness": thick, "instance_shader_parameters/rise": 0.35, "instance_shader_parameters/foot": 0.05,
                   "instance_shader_parameters/shift": 0.37 * k, "instance_shader_parameters/lean": 0.12})
    st.camera("From", (-0.45, 1.5, 2.6), (0.95, 1.4, -5.0))
    st.camera("To", (-0.35, 1.48, 1.2), (0.95, 1.4, -7.0))
    st.way("Walk", [(0.4, 0, 1.0), (0.4, 0, -2.0), (0.4, 0, -6.0), (0.35, 0, -12.0), (0.3, 0, -24.0)])
    st.write()
