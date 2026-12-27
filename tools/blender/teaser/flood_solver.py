"""The flood of the teaser: a liquid simulated by Blender, one simulation for every shot with water.

A place is described in the coordinates of the engine (metres, y up, -z ahead), as flood_places.py does.
bake() lets Blender simulate it, and export() turns the result into frames that teaser/film/flood.gd
reads: a mesh with normals, foam and velocities, the drops in the air, and what the water carries."""

import math
import os
import struct
import time
import zlib

import bpy
import numpy as np
from mathutils import Matrix, Vector

FPS = 30
# Speeds are stored in signed bytes, foam and wetness in bytes.
SPEED_RANGE = 24.0
# So many drops and bubbles in a cell of 0.2 m make a closed white.
FULL_FOAM = 14.0


def to_blender(points):
    p = np.asarray(points, np.float64)
    return np.stack([p[..., 0], -p[..., 2], p[..., 1]], -1)


def to_engine(points):
    return np.stack([points[..., 0], points[..., 2], -points[..., 1]], -1)


# --- Shapes ---

def arch(half_width, wall, rise, steps=10, sag=0.12):
    """The outline of a tunnel from the floor in the middle round to the left, seen along the way: x aside, y up."""
    line = [(0.0, -sag), (half_width * 0.6, -sag * 0.55), (half_width, 0.0)]
    line += [(half_width, wall * k / 2) for k in (1, 2)]
    line += [(half_width * math.cos(a), wall + rise * math.sin(a)) for a in (math.pi * k / (2 * steps) for k in range(1, steps + 1))]
    return line + [(-x, y) for x, y in reversed(line[1:-1])]


def along(way):
    """Tangents of a way."""
    way = np.asarray(way, float)
    ahead = np.gradient(way, axis=0)
    return ahead / np.linalg.norm(ahead, axis=1)[:, None]


def shell(name, way, outline, thickness=0.8):
    """A tunnel as a solid: the outline swept along the way, with a wall around it and open ends."""
    way = np.asarray(way, float)
    t = along(way)
    aside = np.stack([-t[:, 2], np.zeros(len(t)), t[:, 0]], -1)
    line = np.asarray(outline, float)
    middle = np.array([0.0, (line[:, 1].max() + line[:, 1].min()) / 2])
    out = line - middle
    outer = middle + out * (1.0 + thickness / np.linalg.norm(out, axis=1)[:, None])
    n, m = len(way), len(line)
    verts = []
    for ring in (line, outer):
        for k in range(n):
            verts.append(way[k] + aside[k] * ring[:, :1] + np.array([0.0, 1.0, 0.0]) * ring[:, 1:])
    verts = np.concatenate(verts)
    faces = []
    for k in range(n - 1):
        for j in range(m):
            a, b = k * m + j, k * m + (j + 1) % m
            faces.append((a, b, b + m, a + m))
            o = n * m
            faces.append((o + a, o + a + m, o + b + m, o + b))
    for k in (0, n - 1):
        for j in range(m):
            a, b = k * m + j, k * m + (j + 1) % m
            o = n * m
            faces.append((a, o + a, o + b, b) if k == 0 else (a, b, o + b, o + a))
    return add_mesh(name, verts, faces)


def plug(name, way, outline, shrink=0.9):
    """A closed piece of the inside of a tunnel, where the water comes from."""
    way = np.asarray(way, float)
    t = along(way)
    aside = np.stack([-t[:, 2], np.zeros(len(t)), t[:, 0]], -1)
    line = np.asarray(outline, float)
    middle = np.array([0.0, (line[:, 1].max() + line[:, 1].min()) / 2])
    line = middle + (line - middle) * shrink
    m, n = len(line), len(way)
    verts = np.concatenate([way[k] + aside[k] * line[:, :1] + np.array([0.0, 1.0, 0.0]) * line[:, 1:] for k in range(n)])
    faces = [(k * m + j, k * m + (j + 1) % m, (k + 1) * m + (j + 1) % m, (k + 1) * m + j) for k in range(n - 1) for j in range(m)]
    faces += [tuple(range(m))[::-1], tuple((n - 1) * m + j for j in range(m))]
    return add_mesh(name, verts, faces)


def box(name, low, high):
    x, y, z = zip(low, high)
    verts = [(x[i], y[j], z[k]) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    return add_mesh(name, np.array(verts, float), faces)


def add_mesh(name, verts, faces):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(v) for v in to_blender(verts)], [], faces)
    mesh.validate()
    thing = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(thing)
    bpy.context.view_layer.objects.active = thing
    for other in bpy.context.selected_objects:
        other.select_set(False)
    thing.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    return thing


def cut_out(thing, tool):
    """Takes the shape of the tool away from a thing."""
    m = thing.modifiers.new("Cut", "BOOLEAN")
    m.operation, m.object, m.solver = "DIFFERENCE", tool, "EXACT"
    bpy.context.view_layer.objects.active = thing
    bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.data.objects.remove(tool)


# --- The simulation ---

def begin(frames):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = FPS
    scene.frame_start, scene.frame_end = 1, frames
    return scene


def add_obstacle(thing):
    m = thing.modifiers.new("Fluid", "FLUID")
    m.fluid_type = "EFFECTOR"
    m.effector_settings.effector_type = "COLLISION"
    m.effector_settings.surface_distance = 0.0
    return thing


def add_water(thing, velocity=(0, 0, 0), inflow=True, until=None):
    m = thing.modifiers.new("Fluid", "FLUID")
    m.fluid_type = "FLOW"
    flow = m.flow_settings
    flow.flow_type = "LIQUID"
    flow.flow_behavior = "INFLOW" if inflow else "GEOMETRY"
    flow.use_initial_velocity = True
    flow.velocity_coord = to_blender(velocity)
    if until is not None:
        flow.use_inflow = True
        flow.keyframe_insert("use_inflow", frame=1)
        flow.use_inflow = False
        flow.keyframe_insert("use_inflow", frame=until)
    return thing


def add_domain(low, high, voxel, cache, frames, open_sides=(), drops=True, steps=(2, 6), mesh_scale=2, radius=1.6):
    thing = box("Domain", low, high)
    m = thing.modifiers.new("Fluid", "FLUID")
    m.fluid_type = "DOMAIN"
    s = m.domain_settings
    s.domain_type = "LIQUID"
    s.resolution_max = round(max(h - l for l, h in zip(low, high)) / voxel)
    s.cache_directory = cache
    s.cache_type = "ALL"
    s.cache_frame_start, s.cache_frame_end = 1, frames
    s.cache_resumable = False
    s.openvdb_data_depth = "16"
    s.use_adaptive_timesteps = True
    s.cfl_condition = 4.0
    s.timesteps_min, s.timesteps_max = steps
    s.flip_ratio = 0.97
    s.use_fractions = True
    s.particle_randomness = 0.2
    s.particle_number = 2
    s.particle_min, s.particle_max = 6, 14
    s.particle_band_width = 3.0
    s.use_mesh = True
    s.mesh_scale = mesh_scale
    s.mesh_particle_radius = radius
    s.mesh_generator = "IMPROVED"
    s.mesh_smoothen_pos, s.mesh_smoothen_neg = 1, 1
    s.use_speed_vectors = False
    if drops:
        s.use_spray_particles = True
        s.use_foam_particles = True
        s.use_bubble_particles = False
        s.sndparticle_potential_radius = 2
        s.sndparticle_update_radius = 2
        s.sndparticle_potential_min_wavecrest, s.sndparticle_potential_max_wavecrest = 2.0, 8.0
        s.sndparticle_potential_min_trappedair, s.sndparticle_potential_max_trappedair = 3.0, 16.0
        s.sndparticle_potential_min_energy, s.sndparticle_potential_max_energy = 1.0, 6.0
        s.sndparticle_sampling_wavecrest, s.sndparticle_sampling_trappedair = 60, 5
        s.sndparticle_life_min, s.sndparticle_life_max = 8.0, 24.0
    # The engine's -z is Blender's front, +y.
    for side in ("left", "right", "front", "back", "top", "bottom"):
        setattr(s, "use_collision_border_" + side, side not in open_sides)
    return thing


def replay(domain, cache):
    """Takes the finished simulation from its folder. Any other setting after this would empty the folder."""
    s = domain.modifiers["Fluid"].domain_settings
    s.cache_type = "REPLAY"
    s.cache_directory = cache


def bake(domain):
    bpy.context.view_layer.objects.active = domain
    for other in bpy.context.selected_objects:
        other.select_set(False)
    domain.select_set(True)
    began = time.time()
    print("bake:", bpy.ops.fluid.bake_all(), round(time.time() - began), "s", flush=True)


# --- What is kept of it ---

class Velocities:
    """The velocity of the liquid in metres per second at any place, from the grid of a frame."""

    def __init__(self, cache, frame, low, cell):
        import openvdb
        path = os.path.join(cache, "data", "fluid_data_%04d.vdb" % frame)
        self.grid = None
        self.low, self.cell = np.asarray(low), cell
        if not os.path.exists(path):
            return
        grid = openvdb.read(path, "velocity")
        first, last = grid.evalActiveVoxelBoundingBox()
        if last[0] < first[0]:
            return
        self.first = np.array(first)
        self.grid = np.zeros([b - a + 1 for a, b in zip(first, last)] + [3], np.float32)
        grid.copyToArray(self.grid, ijk=first)
        # One frame of the solver is 0.1 * 25 / FPS of its time, and a cell is its metre.
        self.grid *= cell * 0.1 * 25.0

    def at(self, points):
        """Between the cells, points in Blender's coordinates."""
        if self.grid is None:
            return np.zeros_like(points)
        p = (points - self.low) / self.cell - self.first - 0.5
        size = np.array(self.grid.shape[:3])
        p = np.clip(p, 0.0, size - 1.001)
        i = np.minimum(p.astype(int), size - 2)
        f = (p - i)[..., None]
        out = np.zeros((len(points), 3), np.float32)
        for dx in (0, 1):
            for dy in (0, 1):
                for dz in (0, 1):
                    w = (f[:, 0] if dx else 1 - f[:, 0]) * (f[:, 1] if dy else 1 - f[:, 1]) * (f[:, 2] if dz else 1 - f[:, 2])
                    out += w * self.grid[i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz]
        return out


def grid_of(points, values, low, high, cell):
    """The mean of values in every cell of a grid, and how many points lie there."""
    size = ((high - low) / cell).astype(int) + 2
    i = np.clip(((points - low) / cell).astype(int), 0, size - 1)
    key = i[:, 0] * size[1] * size[2] + i[:, 1] * size[2] + i[:, 2]
    count = np.bincount(key, minlength=size.prod()).astype(np.float32)
    total = np.bincount(key, weights=values, minlength=size.prod()).astype(np.float32) if values is not None else count
    return total.reshape(size), count.reshape(size)


def blurred(a, times=1):
    for _ in range(times):
        for axis in range(3):
            a = 0.25 * np.roll(a, 1, axis) + 0.5 * a + 0.25 * np.roll(a, -1, axis)
    return a


def sample(grid, points, low, cell):
    p = (points - low) / cell - 0.5
    size = np.array(grid.shape)
    p = np.clip(p, 0.0, size - 1.001)
    i = np.minimum(p.astype(int), size - 2)
    f = p - i
    out = np.zeros(len(points), np.float32)
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (f[:, 0] if dx else 1 - f[:, 0]) * (f[:, 1] if dy else 1 - f[:, 1]) * (f[:, 2] if dz else 1 - f[:, 2])
                out += w * grid[i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz]
    return out


class Boards:
    """What the water carries: it lies still until the water takes it, then swims at the surface and turns."""

    def __init__(self, places, seed):
        self.rng = np.random.default_rng(seed)
        n = len(places)
        self.at = to_blender(np.array([p[:3] for p in places], float)) if n else np.zeros((0, 3))
        self.size = np.array([p[3:6] for p in places], float) if n else np.zeros((0, 3))
        self.move = np.zeros((n, 3))
        self.turn = [Matrix.Rotation(self.rng.uniform(0, 6.28), 3, "Z") for _ in range(n)]
        self.spin = np.zeros((n, 3))
        self.wild = self.rng.uniform(-1, 1, (n, 3))

    def step(self, flow, tops, low, cell, dt):
        if not len(self.at):
            return
        speed = flow.at(self.at + np.array([0, 0, 0.05]))
        i = np.clip(((self.at[:, :2] - low[:2]) / cell).astype(int), 0, np.array(tops.shape) - 1)
        top = tops[i[:, 0], i[:, 1]]
        wet = (top > self.at[:, 2] - 0.15) & (np.linalg.norm(speed, axis=1) > 0.4)
        for k in np.nonzero(wet)[0]:
            self.move[k] += (speed[k] - self.move[k]) * 0.35
            self.move[k][2] += np.clip(top[k] - self.at[k][2], -0.6, 0.6) * 1.6
            fast = np.linalg.norm(self.move[k])
            self.spin[k] = self.spin[k] * 0.9 + self.wild[k] * min(fast, 9.0) * np.array([0.09, 0.09, 0.05])
        for k in range(len(self.at)):
            if not wet[k] and np.any(self.move[k]):
                self.move[k][2] -= 9.8 * dt
            self.at[k] += self.move[k] * dt
            if np.any(self.spin[k]):
                turn = Vector(self.spin[k] * dt)
                self.turn[k] = Matrix.Rotation(turn.length, 3, turn.normalized()) @ self.turn[k]

    def rows(self):
        out = np.zeros((len(self.at), 12), np.float32)
        swap = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))
        for k in range(len(self.at)):
            basis = np.array(swap @ self.turn[k] @ swap.transposed()) * self.size[k]
            out[k].reshape(3, 4)[:, :3] = basis
            out[k].reshape(3, 4)[:, 3] = to_engine(self.at[k])
        return out


def export(domain, cache, folder, frames, low, high, boards=(), seed=7, keep=False):
    """Writes one file for every frame, see teaser/film/flood.gd. flood_air.py adds drops and mist. What the
    solver left of a frame is large and goes as soon as the frame is written, unless it is to be kept."""
    os.makedirs(folder, exist_ok=True)
    scene = bpy.context.scene
    s = domain.modifiers["Fluid"].domain_settings
    low_b = to_blender(np.array([low, high])).min(0)
    high_b = to_blender(np.array([low, high])).max(0)
    cell = (high_b - low_b).max() / s.resolution_max
    foam_cell = max(0.2, cell)
    foam_field = None
    carried = Boards(boards, seed + 1)
    top_cell = 0.25
    began = time.time()
    for frame in range(1, frames + 1):
        scene.frame_set(frame)
        seen = domain.evaluated_get(bpy.context.evaluated_depsgraph_get())
        mesh = seen.data
        n = len(mesh.vertices)
        if n == 8:
            n = 0
        v = np.zeros(len(mesh.vertices) * 3, np.float32)
        mesh.vertices.foreach_get("co", v)
        v = v.reshape(-1, 3)[:n]
        world = np.array(seen.matrix_world)
        v = v @ world[:3, :3].T + world[:3, 3]
        normals = np.zeros(len(mesh.vertices) * 3, np.float32)
        mesh.vertices.foreach_get("normal", normals)
        normals = normals.reshape(-1, 3)[:n]
        if n:
            mesh.calc_loop_triangles()
            tris = np.zeros(len(mesh.loop_triangles) * 3, np.int32)
            mesh.loop_triangles.foreach_get("vertices", tris)
            tris = tris.reshape(-1, 3)
        else:
            tris = np.zeros((0, 3), np.int32)
        flow = Velocities(cache, frame, low_b, cell)
        speed = flow.at(v - normals * cell * 0.7) if n else np.zeros((0, 3), np.float32)
        # The particles tell where the water is white.
        found = {}
        for system in seen.particle_systems:
            kind = system.settings.name.split("Particle")[0]
            count = len(system.particles)
            if not count or kind == "Liquid":
                continue
            where = np.zeros(count * 3, np.float32)
            system.particles.foreach_get("location", where)
            found[kind] = where.reshape(-1, 3)
        # Foam: it is made where drops and bubbles are many and where the water is torn, the current carries
        # it on, and it fades.
        size = ((high_b - low_b) / foam_cell).astype(int) + 2
        source = np.zeros(size, np.float32)
        for kind, share in (("Spray", 1.0), ("Foam", 0.6), ("Bubble", 0.5)):
            if kind in found:
                source += grid_of(found[kind], None, low_b, high_b, foam_cell)[1] * share
        source = np.clip(blurred(source) / FULL_FOAM, 0.0, 1.0)
        if n:
            if foam_field is None:
                foam_field = np.zeros(size, np.float32)
            else:
                # Only near the foam that there is: the rest stays nothing.
                near = np.nonzero(blurred((foam_field > 0.01).astype(np.float32), 4) > 0.0)
                centre = low_b + (np.stack(near, -1) + 0.5) * foam_cell
                before = foam_field
                foam_field = np.zeros(size, np.float32)
                foam_field[near] = sample(before, centre - flow.at(centre) / FPS, low_b, foam_cell)
            foam_field = np.maximum(foam_field * math.exp(-1.0 / (FPS * 1.1)), source)
            foam = sample(blurred(foam_field), v, low_b, foam_cell)
            # A torn surface: the normals of a cell disagree.
            parts = [grid_of(v, normals[:, k], low_b, high_b, foam_cell) for k in range(3)]
            agree = np.sqrt(sum(blurred(p[0]) ** 2 for p in parts)) / np.maximum(blurred(parts[0][1]), 1e-3)
            torn = np.clip(1.0 - sample(agree, v, low_b, foam_cell), 0.0, 1.0)
            foam = np.clip(foam + np.clip(torn - 0.25, 0.0, 1.0) * 0.9, 0.0, 1.0)
        else:
            foam = np.zeros(0, np.float32)
        tops = np.full((((high_b - low_b)[:2] / top_cell).astype(int) + 2), -100.0)
        if n:
            i = ((v[:, :2] - low_b[:2]) / top_cell).astype(int)
            np.maximum.at(tops, (i[:, 0], i[:, 1]), v[:, 2])
        carried.step(flow, tops, low_b, top_cell, 1.0 / FPS)
        write(os.path.join(folder, "%04d.flood" % (frame - 1)), v, normals, tris, speed, foam, carried.rows(), low_b, high_b)
        if not keep:
            forget(cache, frame - 2)
        if frame % 10 == 0 or frame == frames:
            front = v[:, 1].min() if n else 0.0
            print("frame %d: %d corners, %s, %.0f s, fastest %.1f m/s, from %s, foam %s" % (frame, n, {k: len(d) for k, d in found.items()}, time.time() - began, np.linalg.norm(speed, axis=1).max() if n else 0, v.min(0).round(1).tolist() if n else "", round(float(foam.mean()), 2) if n else 0), flush=True)


def forget(cache, frame):
    for name in ("data/fluid_data_%04d.vdb", "mesh/fluid_mesh_%04d.bobj.gz", "particles/fluid_particles_%04d.vdb"):
        path = os.path.join(cache, name % frame)
        if os.path.exists(path):
            os.remove(path)


def write(path, v, normals, tris, speed, foam, carried, low, high):
    """The parts lie in the file as the GPU wants them, so the engine need not touch every corner."""
    # Whole thousandths of a metre pack better.
    corners = (np.round(to_engine(v) * 1000.0) / 1000.0).astype(np.float32)
    turned = np.zeros((len(v), 4), np.int8)
    turned[:, :3] = np.round(to_engine(normals) * 127)
    turned[:, 3] = np.round(foam * 127)
    moved = np.zeros((len(v), 4), np.int8)
    moved[:, :3] = np.round(np.clip(to_engine(speed) / SPEED_RANGE, -1, 1) * 127)
    # The engine takes triangles whose corners go clockwise.
    body = b"".join(part.tobytes() for part in (corners, turned, moved, tris[:, ::-1].astype(np.int32), carried.astype(np.float32)))
    a = to_engine(np.array([low, high]))
    head = struct.pack("<6I6f", len(v), len(tris), 0, 0, len(carried), len(body), *a.min(0), *(a.max(0) - a.min(0)))
    with open(path, "wb") as file:
        file.write(head + zlib.compress(body, 3))
