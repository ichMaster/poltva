"""Shot 03: a half-flooded cistern with 99 columns. Brick arches and vaults, 11 m to their crowns."""

import math

import numpy as np

import kit
from kit import Arch, WHITE, tint, vec
from stage import Stage
from tunnels import planks, rubble, stalactites
import things

BAY = 6.0
SPRING = 7.4
COLUMNS_X = 9
COLUMNS_Z = 11
# The middle aisle lies around x = 0, the first row of columns at this z.
FIRST_Z = 6.0


def vault_web(b, obj, mat):
    """The groined vault of one bay around the origin: two barrels that cross."""
    r = BAY / 2
    n = 12
    for turn in range(4):
        q = kit.turn_y(90 * turn)
        t, z = np.meshgrid(np.linspace(-1, 1, 17), np.linspace(0.001, 1, n) * r, indexing="ij")
        x = t * z
        p = np.stack([x, SPRING + np.sqrt(np.maximum(r * r - x * x, 0)), z], -1)
        # A little rise towards the middle, as masons gave it.
        p[..., 1] += 0.18 * (1 - z / r)
        p[..., 1] += kit.fbm(p * 0.9, 2, 3) * 0.03
        b.grid(obj, mat, p @ q.T, np.stack([z + turn * 9.7, r * np.arcsin(np.clip(x / r, -1, 1)) + 20], -1), toward=vec(0, 2, 0))


def cross_arch(b, obj, mat):
    """A brick arch between two columns, along x around the origin."""
    inner, outer, half = BAY / 2 - 0.52, BAY / 2 + 0.06, 0.42
    a = np.linspace(0, math.pi, 41)
    for z in (-half, half):
        p = np.stack([np.stack([np.cos(a) * r, SPRING + np.sin(a) * r, 0 * a + z], -1) for r in (inner, outer)])
        b.grid(obj, mat, p, np.stack([np.stack([0 * a + r + (3.3 if z > 0 else 0), a * inner], -1) for r in (0.0, outer - inner)]),
               toward=p + vec(0, 0, np.sign(z)))
    p = np.stack([np.stack([np.cos(a) * inner, SPRING + np.sin(a) * inner, 0 * a + z], -1) for z in (-half, half)])
    b.grid(obj, mat, p, np.stack([np.stack([0 * a + z, a * inner], -1) for z in (-half, half)]), toward=vec(0, SPRING, 0))


def column(b, obj):
    """A round shaft of drums with a base at the water and a capital that turns into a square."""
    b.lathe(obj, "stone", (0, 0, 0), [(0.62, -0.03), (0.62, 0.32), (0.62, 0.32), (0.57, 0.36), (0.6, 0.45), (0.57, 0.54), (0.49, 0.58)], 28)
    y = np.linspace(0.58, SPRING - 1.12, 22)
    r = 0.475 - 0.05 * ((y - 0.58) / (SPRING - 1.7)) ** 1.5
    joint = np.abs(((y - 0.58) / 0.95) % 1 - 0.5) > 0.44
    b.lathe(obj, "stone", (0, 0, 0), np.stack([r - joint * 0.006, y], 1), 28)
    b.lathe(obj, "stone", (0, 0, 0), [(0.425, SPRING - 1.12), (0.475, SPRING - 1.09), (0.475, SPRING - 1.02), (0.43, SPRING - 0.99)], 28)
    # From the round neck to the square block.
    a = np.linspace(0, 2 * math.pi, 49)
    k = np.linspace(0, 1, 8)
    square = 0.56 / np.maximum(np.abs(np.cos(a)), np.abs(np.sin(a)))
    rr = 0.43 * (1 - k[:, None] ** 1.5) + np.minimum(square, 0.72)[None] * k[:, None] ** 1.5
    p = np.stack([rr * np.cos(a), np.broadcast_to((SPRING - 0.99 + k * 0.55)[:, None], rr.shape), -rr * np.sin(a)], -1)
    b.grid(obj, "stone", p, np.stack(np.broadcast_arrays(a[None] * 0.5, k[:, None] * 0.6), -1), toward=2 * p - vec(0, SPRING - 0.7, 0), closed=False)
    b.box(obj, "stone", (0, SPRING - 0.3, 0), (1.16, 0.3, 1.16), None, 0.03, uv0=(0.1, 0.03))
    b.box(obj, "stone", (0, SPRING - 0.08, 0), (1.28, 0.16, 1.28), None, 0.03, uv0=(0.4, 0.2))
    b.box(obj, "brick", (0, SPRING + 0.5, 0), (0.9, 1.1, 0.9), None, 0.0, uv0=(0.0, 0.0))


def build():
    b = kit.Batch(3)
    column(b, "Column")
    cross_arch(b, "Arch", "brick")
    vault_web(b, "Web", "brick")
    xs = [(i - (COLUMNS_X - 1) / 2) * BAY + BAY / 2 for i in range(COLUMNS_X)]
    zs = [FIRST_Z - k * BAY for k in range(COLUMNS_Z)]
    for i, x in enumerate(xs):
        for k, z in enumerate(zs):
            b.instance(f"Column_{i}_{k}", "Column", kit.place_matrix((x, 0, z), kit.turn_y(90 * ((i * 3 + k) % 4))))
            if i + 1 < COLUMNS_X:
                b.instance(f"ArchX_{i}_{k}", "Arch", kit.place_matrix((x + BAY / 2, 0, z)))
            if k + 1 < COLUMNS_Z:
                b.instance(f"ArchZ_{i}_{k}", "Arch", kit.place_matrix((x, 0, z - BAY / 2), kit.turn_y(90)))
            if i + 1 < COLUMNS_X and k + 1 < COLUMNS_Z:
                b.instance(f"Web_{i}_{k}", "Web", kit.place_matrix((x + BAY / 2, 0, z - BAY / 2), kit.turn_y(180 * ((i + k) % 2))))
    x0, x1, z0, z1 = xs[0], xs[-1], zs[-1], zs[0]
    door = Arch(-x0, 1.05, 1.15, 2.6)

    def wall(a, c, holes=()):
        a, c = np.asarray(a, dtype=float), np.asarray(c, dtype=float)
        d = kit.unit(c - a)
        middle = vec((x0 + x1) / 2, 3, (z0 + z1) / 2)

        def place(s, v):
            return a + d * s[..., None] + kit.UP * v[..., None] + np.cross(d, kit.UP) * (kit.fbm((a + d * s[..., None] + kit.UP * v[..., None]) * 0.5, 3, 6) * 0.05)[..., None]
        b.surface("Walls", "brick_render", place, (0, float(np.linalg.norm(c - a))), (-0.05, SPRING + BAY / 2 + 0.2), 0.5, middle, holes)
        return place

    far = wall((x0, 0, z0), (x1, 0, z0), [door])
    wall((x0, 0, z0), (x0, 0, z1))
    wall((x1, 0, z0), (x1, 0, z1))
    wall((x0, 0, z1), (x1, 0, z1))
    door.front = (0, 2, 0)
    b.ring("Door", "stone", far, door, 0.4, 0.1, stone=True)
    # The passage behind the door, with its stair up.
    for k in range(14):
        b.box("Door", "stone", (0, 1.0 + k * 0.19 - 0.09, z0 - 0.2 - k * 0.32), (2.4, 0.2, 0.36), None, 0.015, uv0=(k * 0.3, 0.1))
    for side in (-1, 1):
        p = np.array([[(side * 1.17, 0.9, z0 + 0.05), (side * 1.17, 5.6, z0 + 0.05)], [(side * 1.17, 0.9, z0 - 6), (side * 1.17, 5.6, z0 - 6)]], dtype=float)
        b.grid("Door", "brick", p, np.array([[(0, 0), (0, 4.7)], [(6, 0), (6, 4.7)]]), toward=(0, 2, z0 - 3))
    p = np.array([[(-1.3, 0.8, z0 - 4.7), (-1.3, 6, z0 - 4.7)], [(1.3, 0.8, z0 - 4.7), (1.3, 6, z0 - 4.7)]], dtype=float)
    b.grid("Door", "brick", p, np.array([[(0, 0), (0, 5)], [(2.6, 0), (2.6, 5)]]), toward=(0, 2, 0))
    # The landing before it.
    b.box("Door", "stone", (0, 0.5, z0 + 1.3), (3.6, 1.06, 2.6), None, 0.03, uv0=(0.1, 0.05))
    for k in range(4):
        b.box("Door", "stone", (0, 0.84 - k * 0.22 - 0.4, z0 + 2.75 + k * 0.32), (2.4, 0.8, 0.34), None, 0.02, uv0=(k * 0.2, 0.1))

    # The way of planks on barrels, wandering a little.
    zz = np.arange(9.0, z0 + 3.9, -2.35)
    knots = [vec(0.35 + 0.55 * math.sin(k * 0.55 + 0.4) + 0.14 * (-1) ** k, 0.34 + b.rng.normal(0, 0.015), z) for k, z in enumerate(zz)]
    for k, (p, q) in enumerate(zip(knots[:-1], knots[1:])):
        across = kit.unit(np.cross(q - p, kit.UP))
        for n, off in enumerate((-0.27, 0.0, 0.27)):
            if (k * 7 + n * 3) % 11 == 0:
                continue
            over = b.rng.uniform(0.1, 0.32, 2)
            d = kit.unit(q - p)
            lift = kit.UP * (0.045 if k % 2 else 0.0)
            b.beam("Planks", "wood", p - d * over[0] + across * (off + b.rng.normal(0, 0.012)) + lift, q + d * over[1] + across * (off + b.rng.normal(0, 0.02)) + lift, 0.245, 0.042)
        b.beam("Planks", "wood_dark", p - across * 0.55 - kit.UP * 0.05, p + across * 0.55 - kit.UP * 0.05, 0.12, 0.07)
        things.barrel(b, "Planks", p + vec(0, -0.36, 0) - kit.unit(vec(across[0], 0, across[2])) * 0.42, 0.27, 0.84, kit.frame(across) @ np.array([[0, 1, 0], [0, 0, 1], [1, 0, 0]], dtype=float))
        if k % 3 == 1:
            pole = p + across * 0.6
            b.beam("Planks", "wood_dark", pole - vec(0, 0.4, 0), pole + vec(0.03, 1.25, 0), 0.07, 0.07)
    for k in range(1, len(knots) - 3, 3):
        a, c = knots[k], knots[k + 3]
        ax = kit.unit(np.cross(knots[k + 1] - a, kit.UP)) * 0.6
        cx = kit.unit(np.cross(knots[min(k + 4, len(knots) - 1)] - c, kit.UP)) * 0.6
        things.rope(b, "Planks", a + ax + vec(0.03, 1.15, 0), c + cx + vec(0.03, 1.15, 0), 0.22, 0.012, 18)
    # Wreckage that floats or leans against the columns.
    b.beam("Wreck", "wood_dark", (-4.6, -0.1, -7.5), (-2.9, 2.1, -6.1), 0.2, 0.12)
    b.beam("Wreck", "wood_dark", (9.7, -0.1, -19), (8.8, 2.8, -18.0), 0.22, 0.14)
    for x, z, turn in ((-5.2, -3.0, 40), (5.8, -9.5, 100), (-10.4, -16, 10), (4.9, -25.5, 70)):
        things.barrel(b, "Wreck", (x, -0.12, z), 0.28, 0.85, kit.turn_y(turn) @ kit.turn_x(84))
    drops = [(b.rng.uniform(-14, 14), 0, b.rng.uniform(-34, 3)) for _ in range(60)]
    tips = []
    for x, _, z in drops:
        lx, lz = (x + BAY / 2) % BAY - BAY / 2, (z - FIRST_Z + BAY / 2 + BAY / 2) % BAY - BAY / 2
        lx = (x) % BAY
        lx = lx - BAY / 2 if False else (x + BAY / 2) % BAY - BAY / 2
        lz = (z - FIRST_Z + BAY) % BAY - BAY / 2
        r = BAY / 2
        near = min(abs(lx), abs(lz))
        tips.append(vec(x, SPRING + math.sqrt(max(r * r - near * near, 0)) + 0.1, z))
    stalactites(b, "Lime", tips, 0.8)
    b.build(only_sources=("Column", "Arch", "Web"))
    kit.export("cistern.glb")

    st = Stage("03_cistern", "Cistern")
    st.environment(ambient=(0.4, 0.5, 0.5), ambient_energy=0.045, fog_density=0.016, fog_length=90.0, anisotropy=0.5)
    st.model("Model", "cistern.glb")
    st.water((0, 0, (z0 + z1) / 2), (x1 - x0, z1 - z0), ripples=0.006, ripple_size_m=2.2, drops=0.02, blur=0.006, mirror_scale=0.8,
             body_color="Color(0.035, 0.045, 0.035, 1)")
    amber = (1.0, 0.62, 0.3)
    st.spot("DoorLight", (0, 3.7, z0 - 3.2), (0, 1.9, 8), amber, 44.0, 62.0, 40.0, fog=1.4, size=0.25, attenuation=0.8)
    st.omni("DoorGlow", (0, 3.4, z0 + 0.9), amber, 5.5, 20.0, shadow=True, fog=1.5, size=0.15)
    st.lantern("DoorLantern", (0.95, 4.3, z0 + 0.35), 3.0, 9.0)
    st.omni("SideLeft", (-15.0, 2.2, -32), (1.0, 0.7, 0.42), 3.5, 22.0, shadow=True, fog=1.2, size=0.2)
    st.omni("SideRight", (18.0, 2.0, -21), (1.0, 0.7, 0.42), 3.0, 22.0, shadow=True, fog=1.2, size=0.2)
    st.omni("LiftNear", (-3.5, 3.4, 9.0), (0.8, 0.74, 0.62), 0.4, 13.0, shadow=True, fog=0.0, specular=0.2, size=0.1)
    st.omni("Lift", (-1.0, 6.0, -6), (0.55, 0.7, 0.72), 0.5, 26.0, fog=0.0, specular=0.0)
    st.camera("From", (-2.1, 2.3, 11.0), (0.5, 3.2, -26))
    st.camera("To", (0.2, 2.75, 9.5), (0.3, 3.3, -26))
    st.way("Planks", [k + vec(0, 0.045, 0) for k in knots])
    st.write()
