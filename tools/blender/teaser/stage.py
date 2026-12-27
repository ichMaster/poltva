"""Writes a set of the teaser as a Godot scene: the model, lights, lanterns, the still water, and
the nodes that the film needs (Cameras, Ways, Places, Water), all from the script of the model."""

import math

import numpy as np

from kit import ROOT, UP, unit, vec

SETS = ROOT / "teaser" / "sets"


def number(x):
    text = f"{float(x):.4f}".rstrip("0").rstrip(".")
    return "0" if text in ("", "-0") else text


def value(v):
    """A Python value as Godot writes it."""
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, np.integer)):
        return str(int(v))
    if isinstance(v, (float, np.floating)):
        return number(v)
    return str(v)


def colour(c, alpha=1.0):
    return f"Color({number(c[0])}, {number(c[1])}, {number(c[2])}, {number(alpha)})"


def lamplight(tone):
    """Oil light as the eye sees it that is used to it: less yellow than a camera would show it."""
    t = np.asarray(tone, dtype=float)
    if t[0] > t[2] * 1.3:
        t = t * 0.65 + np.array([1.0, 0.8, 0.58]) * 0.35
    return t


def vector(v):
    return f"Vector{len(v)}(" + ", ".join(number(x) for x in v) + ")"


def transform(position=(0, 0, 0), basis=None):
    b = np.eye(3) if basis is None else np.asarray(basis, dtype=float)
    return "Transform3D(" + ", ".join(number(x) for x in list(b.ravel()) + list(position)) + ")"


def look(position, target, up=UP):
    """The basis of something at position whose -Z points at the target."""
    z = unit(np.asarray(position, dtype=float) - np.asarray(target, dtype=float))
    x = np.cross(np.asarray(up, dtype=float), z)
    if np.linalg.norm(x) < 1e-3:
        x = vec(1, 0, 0)
    x = unit(x)
    return np.stack([x, np.cross(z, x), z], axis=1)


class Stage:
    def __init__(self, shot, root):
        self.shot, self.root = shot, root
        self.externals, self.subs, self.nodes = {}, [], []
        self.names = set()
        self.script = self.external("Script", "res://teaser/sets/film_set.gd")

    # -- the file

    def external(self, kind, path):
        if path not in self.externals:
            self.externals[path] = (kind, f"e{len(self.externals) + 1}")
        return f'ExtResource("{self.externals[path][1]}")'

    def sub(self, kind, **settings):
        name = f"s{len(self.subs) + 1}"
        self.subs.append((kind, name, settings))
        return f'SubResource("{name}")'

    def node(self, name, kind=None, parent=".", groups=(), instance=None, meta=None, **settings):
        path = name if parent == "." else f"{parent}/{name}"
        assert path not in self.names, f"{self.shot}: two nodes are called {path}"
        self.names.add(path)
        self.nodes.append((name, kind, parent, groups, instance, meta or {}, settings))
        return path

    def write(self):
        lines = ["[gd_scene format=3]", ""]
        for path, (kind, name) in self.externals.items():
            lines.append(f'[ext_resource type="{kind}" path="{path}" id="{name}"]')
        lines.append("")
        for kind, name, settings in self.subs:
            lines.append(f'[sub_resource type="{kind}" id="{name}"]')
            lines += [f"{k} = {value(v)}" for k, v in settings.items()] + [""]
        lines += [f'[node name="{self.root}" type="Node3D"]', f"script = {self.script}", ""]
        for name, kind, parent, groups, instance, meta, settings in self.nodes:
            head = f'[node name="{name}"' + (f' type="{kind}"' if kind else "") + f' parent="{parent}"'
            if groups:
                head += " groups=[" + ", ".join(f'"{g}"' for g in groups) + "]"
            if instance:
                head += f" instance={instance}"
            lines.append(head + "]")
            lines += [f"{k} = {value(v)}" for k, v in settings.items()]
            lines += [f"metadata/{k} = {value(v)}" for k, v in meta.items()] + [""]
        SETS.mkdir(parents=True, exist_ok=True)
        (SETS / f"{self.shot}.tscn").write_text("\n".join(lines).rstrip() + "\n")
        lights = sum(1 for n in self.nodes if n[1] in ("OmniLight3D", "SpotLight3D"))
        print(f"[teaser] wrote teaser/sets/{self.shot}.tscn, {len(self.nodes)} nodes, {lights} lights")

    def group_node(self, name, parent="."):
        path = name if parent == "." else f"{parent}/{name}"
        if path not in self.names:
            self.node(name, "Node3D", parent)
        return path

    # -- what the film needs

    def camera(self, name, position, target, up=UP):
        self.group_node("Cameras")
        self.node(name, "Marker3D", "Cameras", transform=transform(position, look(position, target, up)))

    def place(self, name, position, target=None):
        """target is what the person looks at; the marker stays level."""
        self.group_node("Places")
        basis = None
        if target is not None:
            basis = look(position, (target[0], position[1], target[2]))
        self.node(name, "Marker3D", "Places", transform=transform(position, basis))

    def way(self, name, points, smooth=True):
        """A path on the floor. With smooth it runs in a curve through the points."""
        self.group_node("Ways")
        p = np.asarray(points, dtype=float)
        handle = np.zeros_like(p)
        if smooth and len(p) > 2:
            handle[1:-1] = (p[2:] - p[:-2]) / 6
            handle[0], handle[-1] = (p[1] - p[0]) / 3, (p[-1] - p[-2]) / 3
            for i in range(1, len(p) - 1):
                # No loop where a short piece follows a long one.
                reach = min(np.linalg.norm(p[i] - p[i - 1]), np.linalg.norm(p[i + 1] - p[i])) / 3
                handle[i] *= min(1.0, reach / max(np.linalg.norm(handle[i]), 1e-6))
        flat = np.stack([-handle, handle, p], axis=1).ravel()
        data = '{\n"points": PackedVector3Array(' + ", ".join(number(x) for x in flat) + '),\n"tilts": PackedFloat32Array(' \
            + ", ".join("0" for _ in p) + ")\n}"
        curve = self.sub("Curve3D", _data=data, point_count=len(p))
        self.node(name, "Path3D", "Ways", curve=curve)

    def water(self, centre, size, **settings):
        self.node("Water", "Node3D", transform=transform(centre), meta={"size": vector(size)},
                  script=self.external("Script", "res://teaser/sets/still_water.gd"), **settings)

    # -- what is in the picture

    def model(self, name, filename=None, parent=".", position=(0, 0, 0), basis=None):
        source = self.external("PackedScene", f"res://teaser/models/{filename or name.lower() + '.glb'}")
        return self.node(name, None, parent, instance=source, transform=transform(position, basis))

    def omni(self, name, position, tone, energy, reach, parent="Lights", shadow=False, size=0.0, fog=1.0,
             specular=0.5, attenuation=1.0, **more):
        if parent == "Lights":
            self.group_node("Lights")
        settings = dict(transform=transform(position), light_color=colour(lamplight(tone)), light_energy=float(energy))
        if size:
            settings["light_size"] = float(size)
        settings.update(light_volumetric_fog_energy=float(fog), light_specular=float(specular), shadow_enabled=shadow)
        if shadow:
            settings.update(shadow_bias=0.03, shadow_normal_bias=1.0, shadow_blur=1.3)
        settings.update(omni_range=float(reach), omni_attenuation=float(attenuation), **more)
        return self.node(name, "OmniLight3D", parent, **settings)

    def spot(self, name, position, target, tone, energy, reach, angle, parent="Lights", shadow=True, size=0.0, fog=1.0,
             specular=0.5, attenuation=1.0, edge=1.0, **more):
        if parent == "Lights":
            self.group_node("Lights")
        settings = dict(transform=transform(position, look(position, target)), light_color=colour(lamplight(tone)), light_energy=float(energy))
        if size:
            settings["light_size"] = float(size)
        settings.update(light_volumetric_fog_energy=float(fog), light_specular=float(specular), shadow_enabled=shadow)
        if shadow:
            settings.update(shadow_bias=0.03, shadow_normal_bias=1.0, shadow_blur=1.3)
        settings.update(spot_range=float(reach), spot_attenuation=float(attenuation), spot_angle=float(angle),
                        spot_angle_attenuation=float(edge), **more)
        return self.node(name, "SpotLight3D", parent, **settings)

    def lantern(self, name, hook, energy=1.6, reach=9.0, drop=0.0, tone=(1.0, 0.62, 0.28), shadow=False, model="lantern",
                parent="Lanterns", swings=True, fog=1.0, size=0.04, **more):
        """A lantern that hangs from its hook, so that it can swing around it. drop is the length
        of the rope between them."""
        self.group_node(parent)
        path = self.node(name, "Node3D", parent, groups=("swings",) if swings else (), transform=transform(hook))
        if drop > 0.02:
            rope = self.sub("CylinderMesh", top_radius=0.012, bottom_radius=0.012, height=float(drop), radial_segments=6, rings=1,
                            material=self.external("Material", "res://teaser/materials/rope.tres"))
            self.node("Rope", "MeshInstance3D", path, mesh=rope, transform=transform((0, -drop / 2, 0)))
        self.model("Model", f"{model}.glb", path, (0, -drop, 0))
        self.omni("Light", (0, -drop - 0.3, 0), tone, energy, reach, path, shadow, size, fog, **more)
        return path

    def environment(self, ambient=(0.4, 0.45, 0.4), ambient_energy=0.03, fog_density=0.02, fog_albedo=(0.75, 0.68, 0.6),
                    fog_length=60.0, anisotropy=0.35, exposure=1.2, glow=0.8, fog_emission=(0, 0, 0), **more):
        settings = dict(
            background_mode=1, background_color=colour((0, 0, 0)), ambient_light_source=2, ambient_light_color=colour(ambient),
            ambient_light_energy=float(ambient_energy) * 1.2, reflected_light_source=1, tonemap_mode=4, tonemap_exposure=float(exposure),
            tonemap_agx_contrast=1.25,
            ssao_enabled=True, ssao_radius=1.2, ssao_intensity=2.5, ssao_light_affect=0.15,
            ssil_enabled=True, ssil_radius=4.0, ssil_intensity=1.2,
            glow_enabled=True, glow_intensity=float(glow), glow_bloom=0.02, glow_hdr_threshold=1.1, glow_blend_mode=1,
            volumetric_fog_enabled=True, volumetric_fog_density=float(fog_density), volumetric_fog_albedo=colour(fog_albedo),
            volumetric_fog_emission=colour(fog_emission), volumetric_fog_anisotropy=float(anisotropy),
            volumetric_fog_length=float(fog_length), volumetric_fog_detail_spread=1.6, volumetric_fog_ambient_inject=0.0,
            adjustment_enabled=True, adjustment_brightness=1.0, adjustment_contrast=1.06, adjustment_saturation=0.9,
            adjustment_color_correction=self.external("Texture2D", "res://teaser/materials/grading.tres"))
        settings.update(more)
        self.node("Environment", "WorldEnvironment", environment=self.sub("Environment", **settings))
