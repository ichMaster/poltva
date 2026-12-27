"""The places that the flood of the teaser runs through, and how it is let in. Coordinates of the engine.
The tunnels have the shapes of their sets, see set_09_wave.py and set_11_run.py."""

import numpy as np

import flood_solver as fs


def outline(tunnel, ground=-0.1, count=15):
    """The inside of a tunnel of the sets as a closed line."""
    v = np.linspace(0.0, tunnel.crown, count)
    x, y = tunnel.section(v)
    right = list(zip(x, y))
    return [(0.0, ground), (tunnel.half * 0.6, ground)] + [(tunnel.half, ground)] + right[1:] + [(-a, b) for a, b in reversed(right[1:-1])] + [(-tunnel.half, ground), (-tunnel.half * 0.6, ground)]


def way_of(spine, s0, s1, step=0.5):
    return spine.at(np.arange(s0, s1, step))


def room(way, half, crown, more=0.4):
    """A box around a way."""
    low = way.min(0) - np.array([half + more, 0.4, half + more])
    high = way.max(0) + np.array([half + more, crown + more, half + more])
    return low, high


def wave():
    """Shot 09: round the bend and down the tunnel. The camera stands at s = 9 and looks to greater s."""
    from tunnels import Spine, Tunnel
    spine = Spine([(0, 0, 10), (0, 0, -8), (0, 0, -26), (-3.5, 0, -44), (-14, 0, -58), (-30, 0, -65), (-50, 0, -66)])
    tunnel = Tunnel(spine, 3.9, 2.0, squash=0.92)
    line = outline(tunnel)
    way = way_of(spine, 2.0, 72.0)[::-1]
    fs.add_obstacle(fs.shell("Tunnel", way, line, 1.0))
    ahead = fs.along(way)
    fs.add_water(fs.plug("Source", way[3:9], line, 0.86), ahead[6] * 17.0)
    low, high = room(way_of(spine, 5.0, 71.5), 3.9, tunnel.crown)
    high[2] = 5.5
    boards = [tuple(spine.point(np.array([s]), np.array([x]), np.array([0.25]))[0]) + size for s, x, size in (
        (49, 1.5, (2.2, 0.05, 0.24)), (47, -1.0, (1.8, 0.05, 0.2)), (44, 0.4, (2.6, 0.06, 0.26)), (42, -2.2, (1.4, 0.04, 0.2)), (39, 2.0, (2.0, 0.05, 0.22)),
        (36, -0.6, (2.4, 0.06, 0.24)), (33, 1.0, (1.6, 0.05, 0.18)), (31, -1.8, (2.1, 0.05, 0.25)), (28, 0.2, (2.8, 0.07, 0.28)), (25, 2.2, (1.5, 0.05, 0.2)))]
    return low, high, {"open_sides": ("back",)}, boards, {"drops": 6000, "mist": 110, "smooth": 14}


def front():
    """Shot 09, its second half: the same water nearer to the camera, over the channel between the kerbs."""
    from tunnels import Spine, Tunnel
    spine = Spine([(0, 0, 10), (0, 0, -8), (0, 0, -26), (-3.5, 0, -44), (-14, 0, -58), (-30, 0, -65), (-50, 0, -66)])
    tunnel = Tunnel(spine, 3.9, 2.0, squash=0.92)
    line = outline(tunnel, -0.9)
    way = way_of(spine, 3.0, 40.0)[::-1]
    fs.add_obstacle(fs.shell("Tunnel", way, line, 1.0))
    for side in (-1, 1):
        fs.add_obstacle(fs.box("Kerb", np.array([min(side * 2.76, side * 4.4), -1.4, -30.0]), np.array([max(side * 2.76, side * 4.4), 0.73, 8.0])))
    # Crates and barrels on the kerbs tear it.
    for x, z, size in ((3.35, -9.3, 0.5), (3.3, -10.6, 0.45), (-3.45, -19.0, 0.5), (-3.4, -18.0, 0.45), (3.4, -3.5, 0.4)):
        fs.add_obstacle(fs.box("Thing", np.array([x - size / 2, 0.6, z - size / 2]), np.array([x + size / 2, 1.45, z + size / 2])))
    ahead = fs.along(way)
    first = int(np.argmin(np.abs(way[:, 2] + 24.2)))
    fs.add_water(fs.plug("Source", way[first:first + 5], line, 0.86), ahead[first] * 14.0)
    low, high = np.array([-4.3, -1.0, -24.6]), np.array([4.3, 5.9, 4.4])
    pool("Pool", np.array([-2.7, -0.88, -21.5]), np.array([2.7, 0.0, 4.35]))
    boards = [(x, 0.1, z) + size for x, z, size in (
        (1.2, -16.0, (2.2, 0.05, 0.24)), (-1.0, -14.5, (1.8, 0.05, 0.2)), (0.4, -12.0, (2.6, 0.06, 0.26)), (-1.8, -9.5, (1.4, 0.04, 0.2)), (1.6, -7.0, (2.0, 0.05, 0.22)),
        (-0.6, -4.5, (1.6, 0.05, 0.2)), (3.3, -19.5, (1.8, 0.05, 0.22)), (-3.3, -20.5, (2.0, 0.05, 0.24)))]
    return low, high, {}, boards, {"drops": 5000, "mist": 110, "smooth": 14}


def run():
    """Shot 11: past the camera at s = 46 to 57, along with those who run ahead of it."""
    from tunnels import Spine, Tunnel
    spine = Spine([(-3, 0, 48), (0, 0, 28), (0, 0, 4), (0, 0, -18), (-1.5, 0, -40), (-7, 0, -60), (-16, 0, -78)])
    tunnel = Tunnel(spine, 2.35, 1.5)
    line = outline(tunnel, -0.06)
    way = way_of(spine, 39.0, 70.0)
    fs.add_obstacle(fs.shell("Tunnel", way, line, 0.8))
    for s in np.arange(2.0, spine.length - 1, 3.2):
        if 41.5 < s < 67.5:
            for side in (-1, 1):
                a = spine.point(np.array([s]), np.array([side * 1.84]), np.array([0.0]))[0]
                fs.add_obstacle(fs.box("Post", a - np.array([0.13, 0.3, 0.13]), a + np.array([0.13, 2.7, 0.13])))
    ahead = fs.along(way)
    low_line = [(x * 0.92, min(y, 0.95) + 0.02) for x, y in line if y < 1.2]
    fs.add_water(fs.plug("Source", way[2:6], low_line, 0.97), ahead[4] * 7.0)
    low, high = room(way_of(spine, 39.5, 67.0), 2.35, 2.6)
    boards = [tuple(spine.point(np.array([s]), np.array([x]), np.array([0.2]))[0]) + size for s, x, size in (
        (43.0, 0.6, (1.6, 0.05, 0.2)), (44.0, -0.9, (2.0, 0.05, 0.22)), (46.5, 0.2, (1.2, 0.04, 0.18)), (48.0, 1.1, (1.8, 0.05, 0.24)), (50.0, -0.5, (1.5, 0.05, 0.2)))]
    return low, high, {"open_sides": ("front",)}, boards, {"drops": 2500, "mist": 90, "smooth": 14}


def pool(name, low, high):
    """Water that stands there from the beginning. The wave runs over it with a steep front."""
    fs.add_water(fs.box(name, low, high), inflow=False)


def ring(name, inner, outer, low, high, count=72):
    """A round step, like the quay of the town."""
    a = np.linspace(0.0, 2.0 * np.pi, count, endpoint=False)
    around = np.stack([np.cos(a), 0.0 * a, np.sin(a)], -1)
    verts = np.concatenate([around * r + np.array([0.0, y, 0.0]) for r, y in ((inner, low), (outer, low), (outer, high), (inner, high))])
    faces = [(k * count + j, k * count + (j + 1) % count, ((k + 1) % 4) * count + (j + 1) % count, ((k + 1) % 4) * count + j) for k in range(4) for j in range(count)]
    return fs.add_mesh(name, verts, faces)


def town():
    """Shot 10: out of the large tunnel into the round reservoir, over the rafts and against the quay."""
    from tunnels import Spine, Tunnel
    spine = Spine([(0, 0, -26.0), (0, 0, -42.0), (0, 0, -58.0)])
    tunnel = Tunnel(spine, 4.0, 3.4)
    line = outline(tunnel, -0.75)
    way = way_of(spine, 4.8, 14.0)[::-1]
    fs.add_obstacle(fs.shell("Tunnel", way, line, 1.0))
    ahead = fs.along(way)
    fs.add_water(fs.plug("Source", way[2:7], line, 0.88), ahead[4] * 15.0)
    # The quay is open before the tunnel.
    quay = ring("Quay", 21.5, 27.0, -0.8, 0.7)
    cut = fs.box("Cut", np.array([-4.6, -2.0, -40.0]), np.array([4.6, 3.0, -15.0]))
    fs.cut_out(quay, cut)
    fs.add_obstacle(quay)
    low, high = np.array([-12.0, -0.8, -38.5]), np.array([22.0, 9.5, 3.0])
    pool("Pool", np.array([-11.95, -0.75, -36.0]), np.array([21.95, 0.0, 2.95]))
    boards = [(x, 0.05, z) + size for x, z, size in (
        (-3.4, -3.0, (3.0, 0.06, 0.26)), (-2.6, -2.2, (2.4, 0.06, 0.22)), (-4.4, -3.8, (2.8, 0.05, 0.24)), (3.0, -5.6, (3.0, 0.06, 0.26)), (2.2, -4.8, (2.2, 0.05, 0.22)),
        (3.8, -6.2, (2.6, 0.06, 0.24)), (1.4, 1.0, (3.0, 0.06, 0.26)), (0.4, 0.2, (2.2, 0.05, 0.22)), (-8.0, -2.4, (2.8, 0.05, 0.25)))]
    return low, high, {}, boards, {"drops": 5000, "mist": 170, "smooth": 14}


def bridge():
    """Shot 12: out of the mouth below the camera, over its edge and down into the chamber."""
    from tunnels import Spine, Tunnel
    spine = Spine([(0, 8.0, 0.0), (0, 8.0, 6.0), (0, 8.0, 12.0)])
    tunnel = Tunnel(spine, 2.3, 1.7)
    line = outline(tunnel, 0.0)
    way = way_of(spine, 2.6, 10.6)[::-1]
    fs.add_obstacle(fs.shell("Tunnel", way, line, 0.8))
    fs.add_obstacle(fs.box("Ledge", np.array([-3.2, 7.3, 0.0]), np.array([3.2, 8.0, 3.0])))
    ahead = fs.along(way)
    # So fast that it flies along below the bridge for two thirds of its length.
    low_line = [(x * 0.95, min(y, 1.8) + 0.03) for x, y in line if y < 2.1]
    fs.add_water(fs.plug("Source", way[2:7], low_line, 0.97), ahead[4] * 9.5)
    low, high = np.array([-9.0, -0.7, -17.5]), np.array([9.0, 11.4, 10.0])
    pool("Pool", np.array([-8.95, -0.65, -17.4]), np.array([8.95, 0.0, 2.4]))
    boards = [(x, 8.1, z) + size for x, z, size in ((0.4, 1.6, (1.6, 0.05, 0.22)), (-0.9, 2.2, (2.0, 0.05, 0.24)), (1.2, 4.0, (1.8, 0.05, 0.2)), (-0.3, 5.0, (1.4, 0.05, 0.2)))]
    return low, high, {}, boards, {"drops": 3500, "mist": 90, "smooth": 14}


# The function, the size of a cell in metres and the number of frames.
PLACES = {"09_wave": (wave, 0.26, 105), "09_front": (front, 0.14, 66), "10_flight": (town, 0.29, 105), "11_run": (run, 0.1, 95),
          "12_bridge": (bridge, 0.2, 100)}
