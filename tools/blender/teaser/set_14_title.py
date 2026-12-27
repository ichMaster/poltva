"""Shot 14: still black water. The lamp floats on it, and one hardly sees the arches far behind."""

import math

import numpy as np

import kit
from kit import vec
from stage import Stage
from tunnels import Spine, Tunnel


def build():
    b = kit.Batch(14)
    spine = Spine([(0, 0, 8), (0, 0, -20), (0, 0, -60)])
    t = Tunnel(spine, 7.5, 1.2, rough=0.05)
    t.shell(b, "Shell", "brick_dark", 0, spine.length, 0.6)
    t.rib(b, "Rib", "brick", 0.8, 0.4, steps=60)
    for k, s in enumerate(np.arange(14.0, spine.length, 9.0)):
        b.instance(f"Rib{k}", "Rib", kit.place_matrix(spine.point(np.array([s]))[0], spine.basis(float(s))))
    b.build(only_sources=("Rib",))
    kit.export("title.glb")

    st = Stage("14_title", "Title")
    st.environment(ambient=(0.4, 0.5, 0.55), ambient_energy=0.02, fog_density=0.009, fog_length=60.0, anisotropy=0.3, fog_albedo=(0.7, 0.75, 0.75))
    st.model("Model", "title.glb")
    st.water((0, 0, -26), (16, 70), ripples=0.01, ripple_size_m=1.8, drops=0.0, blur=0.012, mirror_scale=1.0, body_color="Color(0.03, 0.035, 0.03, 1)", mirror_least=0.05)
    st.place("Lamp", (0, 0.0, -3.2), (0.4, 0, -8))
    # The film puts the lamp there and moves this light with it.
    st.omni("LampLight", (0, 0.18, -3.2), (1.0, 0.68, 0.36), 1.6, 9.0, fog=2.0, size=0.03)
    for k, (z, e) in enumerate(((-17.0, 0.35), (-34.0, 0.8))):
        st.omni(f"Far{k + 1}", (0, 3.0, z), (0.6, 0.72, 0.74), e, 15.0, fog=0.0, specular=0.0)
    st.camera("From", (0.0, 0.62, 0.0), (0.0, 0.42, -3.2))
    st.camera("To", (0.0, 0.58, -0.35), (0.0, 0.42, -3.5))
    st.write()
