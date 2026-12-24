"""Hanging cloth: curtains gathered on a rope, sheets, clothes on a line, blankets.
Every piece is one layer, because the cloth materials draw both sides."""

import math

from .geo import WHITE, add, grid, lerp, mix, mul, norm, shade, smoothstep, spread, sub, cross, tint, tube

TAU = 2 * math.pi

SAILCLOTH = [(0.93, 0.88, 0.76), (0.80, 0.72, 0.58), (0.70, 0.66, 0.58), (0.86, 0.74, 0.56),
             (0.62, 0.55, 0.45), (0.74, 0.76, 0.70), (0.90, 0.84, 0.80), (0.66, 0.46, 0.34)]
RAINCOAT = [(0.42, 0.46, 0.30), (0.30, 0.36, 0.42), (0.50, 0.42, 0.24), (0.34, 0.30, 0.26),
            (0.62, 0.50, 0.20), (0.26, 0.38, 0.34), (0.46, 0.26, 0.20)]
LINEN = [(0.98, 0.96, 0.92), (0.92, 0.93, 0.96), (0.90, 0.84, 0.74), (0.74, 0.80, 0.88), (0.86, 0.68, 0.60),
         (0.70, 0.74, 0.62), (0.80, 0.78, 0.76), (0.62, 0.66, 0.76), (0.82, 0.72, 0.50)]
BLANKET = [(0.52, 0.30, 0.24), (0.36, 0.42, 0.50), (0.56, 0.50, 0.40), (0.42, 0.46, 0.34), (0.66, 0.56, 0.42)]


class Hanging:
    """A curtain between t0 and t1 of a rope. It is fixed at rings, sags between them and falls in
    folds that start at the rings and merge into wider ones toward the hem."""

    def __init__(self, rng, at, t0, t1, normal, drop, rings, depth, colours, grime=0.35, sag=0.035,
                 gap=0.03, tie=0.0, hem=0.03, floor=-math.inf):
        self.at, self.normal, self.drop, self.depth = at, normal, drop, depth
        self.rings, self.gap, self.tie, self.grime, self.hem = rings, gap, tie, grime, hem
        self.colours, self.floor = colours, floor
        widths = [rng.uniform(0.75, 1.3) for _ in range(rings)]
        total, x = sum(widths), 0.0
        self.t = [t0]
        for w in widths:
            x += w
            self.t.append(lerp(t0, t1, x / total))
        first = rng.choice((-1, 1))
        self.fold = [first * (-1) ** i * rng.uniform(0.6, 1.15) for i in range(rings)]
        self.sags = [sag * rng.uniform(0.5, 1.3) for _ in range(rings)]
        self.phase = [rng.uniform(0, TAU) for _ in range(6)]
        self.pace = (rng.uniform(0.26, 0.36), rng.uniform(0.42, 0.55))
        self.lean = rng.uniform(-0.04, 0.04)
        self.along = norm(sub(at(t1), at(t0)))
        self.middle = at((t0 + t1) / 2)
        self.panel_hem = [rng.uniform(-1, 1) for _ in colours]

    def offset(self, u, v):
        i = min(int(u), self.rings - 1)
        f = u - i
        ring = self.fold[i] * math.sin(math.pi * f) * (0.55 + 0.45 * smoothstep(0.0, 0.3, v))
        wide = (0.75 * math.sin(TAU * u * self.pace[0] + self.phase[0] + 0.7 * v)
                + 0.45 * math.sin(TAU * u * self.pace[1] + self.phase[1] - 0.9 * v))
        w = 0.65 * smoothstep(0.1, 1.0, v)
        return ring * (1 - w) + wide * w

    def point(self, u, v, panel=0):
        i = min(int(u), self.rings - 1)
        f = u - i
        t = lerp(self.t[i], self.t[i + 1], f + 0.09 * math.sin(TAU * f) * (1 - v))
        p = self.at(t)
        side = self.offset(u, v) * self.depth
        sag = self.sags[i] * math.sin(math.pi * f) * (1 - 0.6 * v)
        ragged = (0.6 * math.sin(u * 1.3 + self.phase[2]) + 0.4 * math.sin(u * 4.1 + self.phase[3])
                  + 0.8 * self.panel_hem[panel])
        y = p[1] - self.gap - sag - (self.drop + self.hem * ragged) * v
        p = (p[0], max(y, self.floor + 0.012), p[2])  # A long curtain rests on the floor.
        if self.tie:
            pinch = self.tie * math.exp(-((v - 0.56) / 0.17) ** 2)
            c = add(self.middle, (0, 0, 0))
            k = sum((p[j] - c[j]) * self.along[j] for j in (0, 2))
            p = sub(p, mul((self.along[0], 0, self.along[2]), k * pinch))
            side *= 1 - 0.55 * pinch
        else:
            p = add(p, mul(self.along, self.lean * v * v))
        return add(p, mul(self.normal, side))

    def colour(self, u, v, base):
        fold = 0.78 + 0.22 * (0.5 + 0.5 * max(-1.0, min(1.0, self.offset(u, v))))
        damp = self.grime * smoothstep(0.55, 1.0, v + 0.12 * math.sin(u * 0.9 + self.phase[4]))
        stain = 1 - 0.14 * max(0.0, math.sin(u * 0.7 + self.phase[5]) * math.sin(5 * v + self.phase[2]))
        return mix(shade(base, fold * stain), shade(base, 0.45), damp)

    def build(self, parts, per_ring=4, rows=8):
        """parts: one mesh part per panel. Panels are strips of different cloth sewn together."""
        n = len(self.colours)
        cuts = [round(self.rings * i / n) for i in range(n + 1)]
        vs = [0.0] + [((r + 0.6) / (rows - 0.4)) ** 1.15 for r in range(rows - 1)] + [1.0]
        for k in range(n):
            if cuts[k] == cuts[k + 1]:
                continue
            base = self.colours[k]
            us = spread(cuts[k], cuts[k + 1], (cuts[k + 1] - cuts[k]) * per_ring)
            grid(parts[k], lambda u, v, b=base, q=k: (self.point(u, v, q), self.colour(u, v, b)), us, vs)

    def tabs(self, part, colour, size=0.045):
        """Loops of cloth that carry the curtain over its rope."""
        half = mul(self.along, size / 2)
        for t in self.t:
            p = self.at(t)
            low, high = (p[0], p[1] - self.gap - 0.02, p[2]), (p[0], p[1] + 0.014, p[2])
            front, back = mul(self.normal, 0.014), mul(self.normal, -0.014)
            v = [add(low, add(front, half)), add(low, sub(front, half)), add(high, sub(front, half)),
                 add(high, add(front, half)), add(high, add(back, half)), add(high, sub(back, half)),
                 add(low, sub(back, half)), add(low, add(back, half))]
            part.add(v, [(0, 3, 2, 1), (3, 4, 5, 2), (4, 7, 6, 5)], colour)

    def patch(self, part, u, v, width, height, colour, columns=4, rows=2):
        """A mended place: a piece of other cloth that follows the folds."""
        def surface(a, b):
            p = self.point(a, b)
            along = norm(sub(self.point(a + 0.05, b), self.point(a - 0.05, b)))
            n = norm(cross(along, (0.0, -1.0, 0.0)))
            if sum(n[j] * self.normal[j] for j in range(3)) < 0:
                n = mul(n, -1)
            return add(p, mul(n, 0.007)), self.colour(a, b, colour)
        u0 = max(0.1, min(self.rings - 0.1 - width, u))
        grid(part, surface, spread(u0, u0 + width, columns), spread(v, min(0.97, v + height), rows))


def hung_tube(part, frame, rings, sides, colour, ripple=0.0, phase=0.0, waves=3, start_drop=0.0, slack=0.0):
    """A soft tube of cloth. rings lists (x, y, z, half width, half depth) from the top down.
    start_drop lowers the ends of the first ring, as a shoulder line does. slack lets the first
    ring sag between two pegs and makes the hem uneven."""
    vertices, faces, colours = [], [], []
    last = len(rings) - 1
    for i, (x, y, z, w, d) in enumerate(rings):
        v = i / last
        for j in range(sides):
            a = TAU * j / sides
            wave = math.sin(waves * a + phase + 1.3 * v)
            r = ripple * wave * (0.25 + 0.75 * v)
            slope = start_drop * abs(math.cos(a)) ** 1.6 * (1 - v) ** 3 + slack * math.sin(a) ** 2 * (1 - v) ** 2
            slope += 0.4 * slack * math.sin(2 * a + phase) * v ** 3
            vertices.append(frame(x + (w + r) * math.cos(a), y - slope, z + (d + r) * math.sin(a)))
            colours.append(shade(colour, (0.86 + 0.14 * wave) * (1 - 0.10 * v)))
    for i in range(last):
        for j in range(sides):
            k = (j + 1) % sides
            a, b = i * sides + j, i * sides + k
            faces.append((a, b, b + sides, a + sides))
    part.add(vertices, faces, colours, True)


def shirt(part, frame, rng, colour, size=1.0, by_hem=False):
    """A shirt pegged by the shoulders, or upside down by the hem with its sleeves hanging free."""
    w, s = 0.25 * size, size
    phase, swing = rng.uniform(0, TAU), rng.uniform(-0.03, 0.05)
    if by_hem:
        body = [(0, -0.005, 0, w * 1.10, 0.016), (0, -0.16 * s, swing * 0.3, w * 1.02, 0.042),
                (0, -0.40 * s, swing * 0.7, w * 0.96, 0.050), (0, -0.60 * s, swing, w * 1.02, 0.042),
                (0, -0.70 * s, swing, w * 0.80, 0.036), (0, -0.735 * s, swing, w * 0.36, 0.030)]
        hung_tube(part, frame, body, 14, colour, 0.016, phase, 4, slack=0.035)
        for side in (-1, 1):
            k = rng.uniform(0.85, 1.05)
            arm = [(side * w * 0.80, -0.54 * s, swing, 0.040, 0.030),
                   (side * w * 0.97, -0.68 * s, swing * 1.2, 0.072, 0.036),
                   (side * w * 0.98, -(0.72 + 0.24 * k) * s, swing * 1.5, 0.056, 0.028),
                   (side * w * 0.95, -(0.72 + 0.46 * k) * s, swing * 1.6, 0.046, 0.024)]
            hung_tube(part, frame, arm, 6, shade(colour, 0.93), 0.007, phase, 2)
        return
    body = [(0, 0.0, 0, w * 0.96, 0.020), (0, -0.12 * s, swing * 0.2, w * 1.0, 0.046),
            (0, -0.34 * s, swing * 0.5, w * 0.95, 0.052), (0, -0.55 * s, swing * 0.8, w * 1.0, 0.050),
            (0, -0.73 * s, swing, w * 1.08, 0.055)]
    hung_tube(part, frame, body, 14, colour, 0.017, phase, 4, start_drop=0.045, slack=0.03)
    for side in (-1, 1):
        k = rng.uniform(0.85, 1.1)
        arm = [(side * w * 0.90, -0.045 * s, 0, 0.045, 0.030), (side * (w + 0.035), -0.2 * s, swing * 0.4, 0.060, 0.034),
               (side * (w + 0.045), -0.40 * s * k, swing * 0.8, 0.054, 0.030),
               (side * (w + 0.035), -0.62 * s * k, swing, 0.045, 0.026)]
        hung_tube(part, frame, arm, 6, shade(colour, 0.93), 0.007, phase, 2)


def coat(part, frame, rng, colour, size=1.0):
    """A long raincoat on a peg: narrow at the top, stiff, with wide sleeves and a collar."""
    phase, s = rng.uniform(0, TAU), size
    body = [(0, 0.0, 0, 0.09, 0.05), (0, -0.07 * s, 0, 0.20 * s, 0.07), (0, -0.3 * s, 0.01, 0.22 * s, 0.10),
            (0, -0.62 * s, 0.01, 0.235 * s, 0.10), (0, -0.95 * s, 0.0, 0.27 * s, 0.11), (0, -1.18 * s, 0.0, 0.30 * s, 0.115)]
    hung_tube(part, frame, body, 12, colour, 0.018, phase, 3)
    collar = [(0, 0.045, 0.0, 0.075, 0.06), (0, -0.035, 0.012, 0.125, 0.09)]
    hung_tube(part, frame, collar, 7, shade(colour, 0.85))
    for side in (-1, 1):
        arm = [(side * 0.19 * s, -0.08 * s, 0, 0.06, 0.06), (side * 0.27 * s, -0.27 * s, 0.01, 0.075, 0.06),
               (side * 0.29 * s, -0.5 * s, 0.02, 0.07, 0.055), (side * 0.28 * s, -0.72 * s, 0.03, 0.066, 0.05)]
        hung_tube(part, frame, arm, 6, shade(colour, 0.92), 0.006, phase, 2)


def trousers(part, frame, rng, colour, size=1.0):
    phase, s, swing = rng.uniform(0, TAU), size, rng.uniform(-0.04, 0.05)
    for side in (-1, 1):
        k = rng.uniform(0.96, 1.04)
        leg = [(side * 0.088 * s, -0.01, 0, 0.092 * s, 0.03), (side * 0.095 * s, -0.24 * s, swing * 0.2, 0.105 * s, 0.075),
               (side * 0.115 * s, -0.5 * s, swing * 0.5, 0.082 * s, 0.06), (side * 0.12 * s, -0.75 * s, swing * 0.8, 0.074 * s, 0.05),
               (side * 0.125 * s, -1.0 * s * k, swing, 0.08 * s, 0.045)]
        hung_tube(part, frame, leg, 8, colour, 0.008, phase + side, 3)


def sheet(part, rng, at, t0, t1, normal, front, back, colour, columns=14, rows=5):
    """A sheet thrown over a rope, hanging down on both sides of it."""
    ph = [rng.uniform(0, TAU) for _ in range(4)]
    k1, k2 = rng.uniform(1.4, 2.2), rng.uniform(3.0, 4.2)
    skew = rng.uniform(-0.07, 0.07)

    def surface(u, v):
        p = at(lerp(t0, t1, u))
        length = back if v < 0 else front
        s = abs(v)
        fold = (0.6 * math.sin(TAU * k1 * u + ph[0]) + 0.4 * math.sin(TAU * k2 * u + ph[1])) * smoothstep(0.0, 0.9, s)
        hang = (length + skew * (u - 0.5) + 0.02 * math.sin(6 * u + ph[2])) * s
        out = (0.012 if v > 0 else -0.012 if v < 0 else 0.0) * min(1.0, s * 6) + 0.068 * fold + 0.02 * s * (1 if v > 0 else -1)
        y = p[1] + 0.012 - hang
        return add((p[0], y, p[2]), mul(normal, out)), shade(colour, 0.90 + 0.10 * fold - 0.08 * s)

    grid(part, surface, spread(0, 1, columns), [-1.0, -0.5, -0.12] + [0.0] + [((i + 1) / rows) ** 1.3 for i in range(rows)])


def blanket(part, frame, rng, length, depth, over, colour, columns=8, lumpy=1.0):
    """A blanket on a bed. The frame lies at the back left corner of the mattress top; x runs along
    the bed, z toward the front, where the blanket falls over the edge by `over`. A tablecloth is a
    blanket that is hardly lumpy."""
    ph = [rng.uniform(0, TAU) for _ in range(4)]
    total = depth + over

    def surface(u, v):
        s = v * total
        lump = lumpy * (0.030 * math.sin(5.1 * u + ph[0]) * math.sin(4.3 * v + ph[1]) + 0.018 * math.sin(13 * u + ph[2] + 5 * v))
        if s <= depth:
            p = frame(u * length, 0.010 + 0.048 * lumpy + lump, s)
        else:
            d = s - depth
            wave = math.sin(3.2 * TAU * u + ph[3])
            p = frame(u * length, 0.010 + 0.03 * lumpy + lump * 0.4 - d * (1 + 0.12 * math.sin(4 * u + ph[1])), depth + 0.025 + 0.022 * wave * min(1.0, d / 0.1))
        return p, shade(colour, 0.92 + 3 * lump)

    edge = depth / total
    vs = spread(0, edge * 0.97, 3) + [edge * 1.01] + spread(edge + (1 - edge) * 0.35, 1.0, 1)
    grid(part, surface, spread(0, 1, columns), vs)


def cushion(part, frame, sx, sy, sz, colour, sides=8):
    """A soft body such as a pillow, lying on y = 0."""
    rows = [(0.70, 0.0), (1.0, 0.42), (0.84, 0.82), (0.42, 0.98), (0.0, 1.0)]
    vertices, faces = [], []
    for r, y in rows[:-1]:
        for j in range(sides):
            a = TAU * j / sides
            c, s = math.cos(a), math.sin(a)
            k = r / max(abs(c), abs(s)) ** 0.55
            vertices.append(frame(k * c * sx / 2, y * sy, k * s * sz / 2))
    vertices.append(frame(0, sy, 0))
    n = len(rows) - 1
    for i in range(n - 1):
        for j in range(sides):
            k = (j + 1) % sides
            faces.append((i * sides + j, (i + 1) * sides + j, (i + 1) * sides + k, i * sides + k))
    for j in range(sides):
        faces.append(((n - 1) * sides + j, n * sides, (n - 1) * sides + (j + 1) % sides))
    part.add(vertices, faces, colour, True)


def pegs(part, points, colour=WHITE):
    for p in points:
        tube(part, [(p[0], p[1] + 0.03, p[2]), (p[0], p[1] - 0.05, p[2])], 0.008, 4, colour)


def pick(rng, palette, spread_by=0.10):
    return tint(rng, rng.choice(palette), spread_by)
