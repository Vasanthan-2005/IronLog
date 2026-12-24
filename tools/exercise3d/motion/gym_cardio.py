# cardio machines and outdoor props. every piece is one rigid node; origins are given in the comments (metres, y up, athlete faces +z)
from gym import *
from human import align, D2R
import prim as _p

TAU = 2 * np.pi


# --- lighter versions of the shared building blocks: a machine should stay near 4000 triangles
def lathe(prof, m="iron", axis="x", n=28, sharp=35, c=(0, 0, 0)):
    return _p.lathe(prof, m, axis, max(7, int(round(n * (0.74 if n > 18 else 0.70)))), sharp, c)


def cyl(a, b, r, m="steel", n=16, cap=True):  # plain cylinder without bevels
    a, b = np.asarray(a, float), np.asarray(b, float)
    L = np.linalg.norm(b - a)
    x = nrm(b - a)
    u = nrm(np.cross(x, (0, 1, 0) if abs(x[1]) < 0.95 else (1, 0, 0)))
    n = max(4, min(n, 8 if r < 0.010 else 10 if r < 0.022 else 14 if r < 0.05 else 20))
    return _p.lathe([(0, 0), (0, r), (L, r), (L, 0)] if cap else [(0, r), (L, r)], m, "x", n).at(
        a, np.stack([x, u, np.cross(x, u)], 1)
    )


def bend(P, r=0.05, step=30.0):  # rounded corners, as many points as the turn needs
    P = [np.asarray(p, float) for p in P]
    o = [P[0]]
    for a, b, c in zip(P, P[1:], P[2:]):
        u, v = nrm(a - b), nrm(c - b)
        th = 180 - np.degrees(np.arccos(np.clip(u @ v, -1, 1)))
        ra = min(r, np.linalg.norm(a - b) * 0.49, np.linalg.norm(c - b) * 0.49)
        if th < 7:
            o.append(b)
            continue
        o += [
            (1 - t) ** 2 * (b + u * ra) + 2 * t * (1 - t) * b + t * t * (b + v * ra)
            for t in np.linspace(0, 1, 1 + max(1, int(np.ceil(th / (step if ra < 0.09 else step * 0.45)))))
        ]
    return np.array(o + [P[-1]])


def tube(P, r, m="steel", n=12, round_=0.05, closed=False, cap=True):
    q = float(np.max(r))
    return _p.tube(
        P if (np.ndim(r) > 0 or closed or round_ <= 0) else bend(P, round_),
        r,
        m,
        min(n, 6 if q < 0.0075 else 8 if q < 0.0195 else 10),
        0,
        closed,
        cap,
    )


def box(w, h, d, m="frame", r=0.004, c=(0, 0, 0)):  # small parts without bevels
    q = sorted((w, h, d))
    if q[2] > 0.135 and q[1] > 0.036 and q[0] > 0.008 or m == "rubber" and r >= 0.006:
        return _p.box(w, h, d, m, r, c)
    H = np.array([w, h, d]) / 2
    V = np.array([[x, y, z] for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]) * H + np.asarray(c, float)
    return Piece(
        (
            *_p.flat(
                V,
                [
                    (0, 1, 3),
                    (0, 3, 2),
                    (4, 6, 7),
                    (4, 7, 5),
                    (0, 4, 5),
                    (0, 5, 1),
                    (2, 3, 7),
                    (2, 7, 6),
                    (0, 2, 6),
                    (0, 6, 4),
                    (1, 5, 7),
                    (1, 7, 3),
                ],
            ),
            m,
        )
    )


# --- additional building blocks
def _fix(V, N, F):  # triangles wound outwards (they follow the normals)
    g = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    bad = (g * N[F].sum(1)).sum(1) < 0
    F = F.copy()
    F[bad] = F[bad][:, ::-1]
    return V, N, F


def ears(P):  # triangles of a simple polygon (counter-clockwise)
    I = list(range(len(P)))
    T = []
    c = lambda a, b, q: (b[0] - a[0]) * (q[1] - a[1]) - (b[1] - a[1]) * (q[0] - a[0])
    while len(I) > 3:
        best = None
        for k in range(len(I)):
            i, j, l = I[k - 1], I[k], I[(k + 1) % len(I)]
            a, b, d = P[i], P[j], P[l]
            ar = c(a, b, d)
            if ar <= 1e-12:
                continue
            if any(
                c(a, b, P[m]) >= -1e-12 and c(b, d, P[m]) >= -1e-12 and c(d, a, P[m]) >= -1e-12
                for m in I
                if m not in (i, j, l)
            ):
                continue
            q = ar / (np.linalg.norm(a - d) ** 2 + 1e-9)
            if best is None or q > best[0]:
                best = (q, k, (i, j, l))
        if best is None:
            break
        T.append(best[2])
        I.pop(best[1])
    if len(I) == 3:
        T.append(tuple(I))
    return np.array(T)


def rnd(P, r=0.02, step=0.0):
    """round the corners of a closed outline (arcs, as many points as the turn needs); a point may carry its own radius as third number"""
    o = []
    n = len(P)
    for i in range(n):
        a, b, c = (np.asarray(P[j][:2], float) for j in ((i - 1) % n, i, (i + 1) % n))
        q = P[i][2] if len(P[i]) > 2 else r
        ra = min(q, np.linalg.norm(a - b) * 0.48, np.linalg.norm(c - b) * 0.48)
        u, v = nrm(a - b), nrm(c - b)
        th = np.pi - np.arccos(np.clip(u @ v, -1, 1))
        if ra < 1e-5 or th < 0.35 and ra < 0.03:
            o.append(b)
            continue
        m = max(2, 1 + int(np.ceil(np.degrees(th) / (step or (46 if ra < 0.022 else 31)))))
        f = (np.pi - th) / 2
        q = b + nrm(u + v) * ra / np.cos(f)
        d0, d1 = b + u * ra - q, b + v * ra - q
        o += [
            (
                q + (np.sin((1 - t) * th) * d0 + np.sin(t * th) * d1) / np.sin(th)
                if 0.02 < th < 3.1
                else b + (u * (1 - t) + v * t) * ra
            )
            for t in np.linspace(0, 1, m)
        ]
    return np.array(o)


def prism(P, w, m="frame", e=0.006, x=0.0, sharp=52):
    """extruded side view: P = outline [(z,y),…], thickness w along x around x, soft edges e"""
    P = np.asarray(P, float)
    ar = np.sum(P[:, 0] * np.roll(P[:, 1], -1) - P[:, 1] * np.roll(P[:, 0], -1))
    P = P if ar > 0 else P[::-1]
    n = len(P)
    d = np.roll(P, -1, 0) - P
    d /= np.maximum(1e-12, np.linalg.norm(d, axis=1, keepdims=True))
    en = np.stack([d[:, 1], -d[:, 0]], 1)
    pn = np.roll(en, 1, 0)
    dot = (en * pn).sum(1)
    off = (en + pn) / np.maximum(0.35, 1 + dot)[:, None]
    In = P - off * e
    T = ears(In)
    V, N, F = [], [], []
    h = w / 2
    o = 0
    cs = np.cos(np.radians(sharp))
    for s in (-1, 1):
        V.append(np.c_[np.full(n, s * h), In[:, 1], In[:, 0]])
        N.append(np.tile([s, 0, 0], (n, 1)))
        F.append(T + o)
        o += n
    # wall: two corners per edge, soft where the outline is smooth
    na = np.where((dot > cs)[:, None], en + pn, en)
    nb = np.where((np.roll(dot, -1) > cs)[:, None], en + np.roll(en, -1, 0), en)
    na /= np.linalg.norm(na, axis=1, keepdims=True)
    nb /= np.linalg.norm(nb, axis=1, keepdims=True)
    Q = np.roll(P, -1, 0)
    k = np.arange(n)
    j = (k + 1) % n
    w0 = o
    for s in (-1, 1):
        for p, q in ((P, na), (Q, nb)):
            V.append(np.c_[np.full(n, s * (h - e)), p[:, 1], p[:, 0]])
            N.append(np.c_[np.zeros(n), q[:, 1], q[:, 0]])
            o += n
    a, b, c, d_ = w0 + k, w0 + n + k, w0 + 2 * n + k, w0 + 3 * n + k
    F += [np.stack([a, b, d_], 1), np.stack([a, d_, c], 1)]
    for s, (u, v) in enumerate(((a, b), (c, d_)) if e > 0 else ()):
        q = s * n
        F += [np.stack([q + k, q + j, v], 1), np.stack([q + k, v, u], 1)]
    V, N, F = _fix(np.concatenate(V), np.concatenate(N), np.concatenate(F))
    return Piece((V + [x, 0, 0], N, F, m))


def slab(
    P, h, m="frame", e=0.006, y=0.0
):  # the same lying down: outline [(x,z),…] seen from above, thickness h, top at y
    p = prism([(a, b) for a, b in P], h, m, e)
    return p.at((0, y - h / 2, 0), np.array([[0, 0, 1.0], [1.0, 0, 0], [0, 1.0, 0]]))


def ell(P, rx, ry, m="frame", n=14, up=(0, 1, 0), cap=True, round_=0.06, full=False):
    """tube with an oval section: rx across, ry along 'up'; both may be lists (one value per point, then no rounding)"""
    P = np.asarray(P, float)
    n = n if full else 10 if n >= 12 else 8
    var = np.ndim(rx) > 0 or np.ndim(ry) > 0
    P = P if var or round_ <= 0 else bend(P, round_)
    M = len(P)
    rx = np.broadcast_to(np.asarray(rx, float), (M,))
    ry = np.broadcast_to(np.asarray(ry, float), (M,))
    T = np.gradient(P, axis=0)
    T /= np.linalg.norm(T, axis=1, keepdims=True)
    a = np.linspace(0, 2 * np.pi, n, endpoint=False)
    V, N = [], []
    u0 = np.asarray(up, float)
    for p, t, x, y in zip(P, T, rx, ry):
        u = u0 - (u0 @ t) * t
        u = nrm(u) if np.linalg.norm(u) > 0.05 else nrm(np.cross(np.cross(t, (1, 0, 0)), t))
        v = np.cross(u, t)
        V.append(p + np.cos(a)[:, None] * x * v + np.sin(a)[:, None] * y * u)
        q = np.cos(a)[:, None] / max(x, 1e-6) * v + np.sin(a)[:, None] / max(y, 1e-6) * u
        N.append(q / np.linalg.norm(q, axis=1, keepdims=True))
    k = np.arange(n)
    j = (k + 1) % n
    F = np.concatenate(
        [
            np.concatenate(
                [
                    np.stack([i * n + k, (i + 1) * n + k, i * n + j], 1),
                    np.stack([i * n + j, (i + 1) * n + k, (i + 1) * n + j], 1),
                ]
            )
            for i in range(M - 1)
        ]
    )
    V, N = np.concatenate(V), np.concatenate(N)
    out = [(*_fix(V, N, F), m)]
    if cap:
        for e, s in ((0, -1), (M - 1, 1)):
            c = V[e * n : (e + 1) * n]
            out.append(
                (
                    *_fix(
                        np.vstack([c, P[e][None]]), np.tile(T[e] * s, (n + 1, 1)), np.stack([k, j, np.full(n, n)], 1)
                    ),
                    m,
                )
            )
    return Piece(*out)


def torus(R, r, m="rubber", n=40, k=8, axis="x", c=(0, 0, 0)):
    a = np.linspace(0, 2 * np.pi, k + 1)
    return lathe([(r * np.sin(t), R - r * np.cos(t)) for t in a], m, axis, n, 60, c)


def screen(w, h, m="screen", b=0.018, d=0.03):  # display: face towards -z (the athlete), centre at the origin
    return box(w, h, d, "iron", 0.008) + box(w - 2 * b, h - 2 * b, 0.004, m, 0.0015, (0, 0, -d / 2))


# --- treadmill. deck: origin = middle of the rear edge of the running surface (top of the belt); base: origin on the floor below the runner
TM = dict(y=0.20, back=-0.82, len=1.64, w=0.52)  # height of the belt, rear end, visible length, belt width
_L = TM["len"]
_w = TM["w"]
piece(
    "tm_deck",
    box(_w, 0.012, _L + 0.18, "belt", 0.002, (0, -0.006, _L / 2 + 0.09))
    + cyl((-_w / 2, -0.040, 0), (_w / 2, -0.040, 0), 0.040, "belt", 24)
    + box(_w - 0.02, 0.010, _L + 0.1, "belt", 0.002, (0, -0.075, _L / 2 + 0.05))
    + box(_w - 0.03, 0.045, _L - 0.06, "iron", 0.004, (0, -0.040, _L / 2 + 0.05))
    + (
        prism(
            rnd([(-0.055, -0.088), (_L + 0.10, -0.088), (_L + 0.10, 0.012), (-0.055, 0.012, 0.03)], 0.012),
            0.105,
            "frame",
            0.008,
            x=0.3225,
        )
        + box(0.070, 0.005, _L - 0.12, "rubber", 0.0015, (0.325, 0.0135, _L / 2 + 0.0))
        + box(0.006, 0.012, _L - 0.02, "accent", 0.002, (0.3745, -0.030, _L / 2 + 0.02))
        + prism(
            rnd([(-0.075, -0.094), (0.030, -0.094), (0.030, 0.018), (-0.060, 0.018, 0.03)], 0.012),
            0.112,
            "iron",
            0.006,
            x=0.3225,
        )
    ).both()
    + prism(
        rnd(
            [
                (_L - 0.03, -0.085),
                (_L + 0.42, -0.085, 0.03),
                (_L + 0.45, 0.015, 0.05),
                (_L + 0.30, 0.115, 0.08),
                (_L + 0.12, 0.135, 0.06),
                (_L + 0.015, 0.085, 0.03),
                (_L - 0.03, 0.014, 0.01),
            ],
            0.02,
        ),
        0.76,
        "frame",
        0.012,
    )
    + prism(
        rnd(
            [
                (_L + 0.10, 0.120),
                (_L + 0.37, 0.080),
                (_L + 0.38, 0.090),
                (_L + 0.30, 0.121, 0.05),
                (_L + 0.12, 0.141, 0.03),
            ],
            0.008,
        ),
        0.50,
        "iron",
        0.004,
    )
    + (box(0.004, 0.010, 0.30, "accent", 0.0015, (0.381, 0.045, _L + 0.22))).both(),
)


def sheet_(w, d, m):
    return Piece(
        (
            np.array([[-w / 2, 0, -d / 2], [w / 2, 0, -d / 2], [w / 2, 0, d / 2], [-w / 2, 0, d / 2]]),
            np.tile([0.0, 1, 0], (4, 1)),
            np.array([[0, 2, 1], [0, 3, 2]]),
            m,
        )
    )  # flat mark, seen from above


piece("tm_mark", sheet_(_w - 0.012, 0.028, "light"), 12)  # line across the belt, origin on the belt surface


def _base():
    p = (
        beam((0.30, 0.045, TM["back"] + 0.10), (0.30, 0.045, 0.90), 0.06, 0.05, "iron")
        + box(0.07, 0.022, 0.09, "rubber", 0.006, (0.30, 0.011, TM["back"] + 0.12))
        + box(0.07, 0.022, 0.09, "rubber", 0.006, (0.30, 0.011, 0.84))
        + beam((0.445, 0.045, 0.62), (0.445, 0.045, 1.30), 0.065, 0.055)
        + box(0.075, 0.022, 0.09, "rubber", 0.006, (0.445, 0.011, 0.66))
        + box(0.075, 0.022, 0.09, "rubber", 0.006, (0.445, 0.011, 1.25))
        + ell(
            [(0.445, 0.05, 1.12), (0.445, 0.60, 1.07), (0.440, 1.12, 0.98), (0.405, 1.36, 0.93)],
            0.026,
            0.052,
            "frame",
            14,
            (0, 0, 1),
            round_=0.25,
        )
        + box(0.050, 0.10, 0.060, "iron", 0.008, (0.300, TM["y"] - 0.13, TM["back"] + 0.04))
        + tube(
            bend(
                [
                    (0.437, 1.09, 1.00),
                    (0.425, 1.10, 0.88),
                    (0.400, 1.105, 0.56),
                    (0.400, 1.06, 0.50),
                    (0.418, 1.00, 0.60),
                    (0.438, 0.985, 1.00),
                ],
                0.05,
                17,
            ),
            0.017,
            "iron",
            10,
            0,
        )
        + cyl((0.401, 1.105, 0.60), (0.412, 1.104, 0.74), 0.0205, "rubber", 12)
    ).both()
    p = (
        p
        + beam((-0.445, 0.05, 1.12), (0.445, 0.05, 1.12), 0.07, 0.055)
        + beam((-0.30, 0.045, TM["back"] + 0.16), (0.30, 0.045, TM["back"] + 0.16), 0.05, 0.04, "iron")
        + cyl((-0.40, 1.105, 0.80), (0.40, 1.105, 0.80), 0.0165, "iron", 12)
        + (cyl((0.08, 1.105, 0.80), (0.24, 1.105, 0.80), 0.0195, "steel", 14)).both()
    )
    q = (
        prism(
            rnd([(0.70, 1.155), (0.98, 1.235), (1.00, 1.30), (0.96, 1.315), (0.70, 1.195)], 0.012), 0.86, "iron", 0.008
        )
        + box(0.13, 0.008, 0.10, "rubber", 0.003).at((-0.20, 1.232, 0.80), RX(-17))
        + box(0.13, 0.008, 0.10, "rubber", 0.003).at((0.20, 1.232, 0.80), RX(-17))
        + cyl((0, 1.222, 0.78), (0, 1.246, 0.772), 0.022, "red", 18)
    )
    return (
        p
        + q
        + screen(0.62, 0.38).at((0, 1.50, 1.00), RX(16))
        + beam((0, 1.28, 0.99), (0, 1.44, 1.03), 0.18, 0.03, "iron", up=(0, 0, 1))
    )


piece("tm_base", _base())

# --- outdoors: a strip of park path; marks, stones and grass travel over it (they grow at the front end and shrink at the rear end)
PATH = dict(len=2.50, y=0.020, w=0.66)


def _oval(w, l, r=0.10):
    return rnd([(-w / 2, -l / 2), (w / 2, -l / 2), (w / 2, l / 2), (-w / 2, l / 2)], r)


piece(
    "path",
    slab(_oval(1.02, PATH["len"]), 0.014, "green", 0.004, 0.014)
    + slab(_oval(PATH["w"], PATH["len"] - 0.03, 0.05), 0.012, "wall", 0.003, PATH["y"])
    + (box(0.030, 0.016, PATH["len"] - 0.20, "light", 0.003, (PATH["w"] / 2 + 0.012, 0.015, 0))).both(),
)
piece("path_dash", sheet_(0.055, 0.34, "white"), 8)  # painted dash, origin on the surface


def _blade(P, r):  # three-sided blade of grass ending in a point
    a = np.arange(3) * TAU / 3
    c = np.stack([np.cos(a), 0 * a, np.sin(a)], 1)
    V = np.vstack([P[0] + c * r, P[1] + c * r * 0.78, np.tile(P[2], (3, 1))])
    N = np.vstack([c, c, c])
    k = np.arange(3)
    j = (k + 1) % 3
    return Piece(
        (
            *_fix(
                V,
                N,
                np.concatenate(
                    [np.stack([k, j, k + 3], 1), np.stack([j, j + 3, k + 3], 1), np.stack([k + 3, j + 3, k + 6], 1)]
                ),
            ),
            "green",
        )
    )


def _tuft(n, h, sp, seed):
    r = np.random.default_rng(seed)
    q = []
    for i in range(n):
        a = i * 2.4 + r.uniform(-0.3, 0.3)
        d = np.array([np.cos(a), 0, np.sin(a)])
        o = d * r.uniform(0.2, 1.0) * sp
        g = h * r.uniform(0.65, 1.0)
        lean = r.uniform(0.15, 0.55)
        q.append(_blade([o, o + [0, g * 0.55, 0] + d * g * lean * 0.35, o + [0, g, 0] + d * g * lean], 0.0062))
    return Piece(*q)


def _stone(rx, ry, rz, seed, m="light"):
    r = np.random.default_rng(seed)
    p = lathe([(0, 0.80), (0.28, 1.0), (0.68, 0.74), (1.0, 0)], m, "y", 11, 75)
    v, n, t, _m = p.p[0]
    v = v.copy()
    a = np.arctan2(v[:, 2], v[:, 0])
    v[:, [0, 2]] *= (1 + 0.13 * np.cos(2 * a + r.uniform(0, 6)) + 0.08 * np.cos(3 * a + r.uniform(0, 6)))[:, None]
    v = v * [rx, ry, rz]
    n = n / [rx, ry, rz]
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    return Piece((v, n, t, m))


piece(
    "grass_a",
    _tuft(9, 0.115, 0.045, 1)
    + _stone(0.050, 0.045, 0.062, 2).at((0.075, -0.004, 0.10))
    + _stone(0.026, 0.024, 0.030, 3).at((0.03, -0.003, 0.18)),
    6,
)  # clump of grass with stones, origin on the ground
piece(
    "grass_b",
    _tuft(7, 0.085, 0.035, 4)
    + _tuft(6, 0.105, 0.030, 5).at((-0.06, 0, -0.13))
    + _stone(0.034, 0.030, 0.040, 6, "wall").at((0.05, -0.003, -0.05)),
    6,
)
# --- rowing ergometer. floor at y=0; the seat rolls on the rail, the feet stand on plates inclined by 45 degrees
RW = dict(
    seat=0.360, ball=(0.660, 0.300), pitch=45.0, port=(1.150, 0.560), axle=(1.430, 0.400), x=0.125
)  # top of the seat, sole under the ball of the foot (z,y), inclination of the footplate, chain outlet, flywheel axle, foot spacing


def _grille(R, x, m="iron"):  # side of the fan cage: two rings and spokes
    q = lathe([(x - 0.004, R * 0.93), (x - 0.004, R), (x + 0.004, R), (x + 0.004, R * 0.93)], m, n=32) + lathe(
        [(x - 0.003, R * 0.64), (x - 0.003, R * 0.68), (x + 0.003, R * 0.68), (x + 0.003, R * 0.64)], m, n=24
    )
    return q + Piece(
        *[
            cyl(
                (x, 0.09 * np.cos(t), 0.09 * np.sin(t)),
                (x, R * 0.95 * np.cos(t), R * 0.95 * np.sin(t)),
                0.0036,
                m,
                4,
                False,
            )
            for t in np.linspace(0, TAU, 16, endpoint=False)
        ]
    )


TAU = 2 * np.pi
_c = V3(0, RW["axle"][1], RW["axle"][0])
_ph = np.radians(RW["pitch"])
_pl = V3(0, np.sin(_ph), np.cos(_ph))
_pn = V3(0, np.cos(_ph), -np.sin(_ph))
_bl = V3(0, RW["ball"][1], RW["ball"][0])
_Rp = np.stack([V3(1, 0, 0), _pn, _pl], 1)  # along and out of the footplate
piece(
    "erg_frame",
    box(0.066, 0.050, 1.56, "light", 0.006, (0, 0.262, -0.05))
    + box(0.094, 0.012, 1.56, "steel", 0.003, (0, 0.290, -0.05))
    + box(0.074, 0.060, 0.05, "iron", 0.008, (0, 0.268, -0.835))
    + (
        beam((0.018, 0.250, -0.70), (0.225, 0.022, -0.74), 0.045, 0.035, "frame")
        + box(0.075, 0.022, 0.06, "rubber", 0.006, (0.235, 0.011, -0.742))
    ).both()
    + prism(
        rnd(
            [(0.70, 0.215), (1.22, 0.215), (1.62, 0.10), (1.62, 0.045), (1.55, 0.045), (1.17, 0.150), (0.66, 0.165)],
            0.02,
        ),
        0.075,
        "frame",
        0.010,
    )
    + beam((-0.27, 0.035, 1.55), (0.27, 0.035, 1.55), 0.06, 0.05, "frame")
    + (lathe([(0.265, 0), (0.265, 0.030), (0.295, 0.030), (0.295, 0)], "rubber", n=18)).at((0, 0.034, 1.60)).both()
    + prism(
        rnd([(1.02, 0.20), (1.20, 0.20), (1.25, 0.43), (1.22, 0.60), (1.145, 0.60), (1.13, 0.50), (1.05, 0.40)], 0.025),
        0.085,
        "iron",
        0.010,
    )
    + box(0.045, 0.030, 0.022, "steel", 0.004, (0, RW["port"][1], RW["port"][0] - 0.006))
    + (_grille(0.265, 0.078)).both().at(_c)
    + lathe([(-0.080, 0.262), (-0.080, 0.272), (0.080, 0.272), (0.080, 0.262)], "iron", n=36).at(_c)
    + lathe(
        [(-0.088, 0), (-0.088, 0.085), (-0.080, 0.095), (0.080, 0.095), (0.088, 0.085), (0.088, 0)], "frame", n=24
    ).at(_c)
    + (lathe([(0.0895, 0.055), (0.0895, 0.070)], "accent", n=24)).both().at(_c)
    + ell([(0, 0.58, 1.20), (0, 0.84, 1.24), (0, 1.06, 1.17)], 0.016, 0.022, "iron", 10, (0, 0, 1), round_=0.2)
    + screen(0.17, 0.15, b=0.014).at((0, 1.12, 1.145), RX(14))
    + (
        prism(
            rnd([(-0.145, -0.016), (0.115, -0.016), (0.115, -0.004), (-0.145, -0.004)], 0.004), 0.118, "iron", 0.003
        ).at(_bl + [RW["x"], 0, 0], _Rp)
        + Piece(
            *[
                box(0.090, 0.004, 0.012, "rubber", 0.0012).at(_bl + [RW["x"], 0, 0] + _Rp @ V3(0, -0.0025, z), _Rp)
                for z in (-0.10, -0.07, 0.03, 0.06, 0.09)
            ]
        )
        + beam((0.03, 0.235, 0.60), (RW["x"], 0.225, 0.60), 0.035, 0.03, "frame")
    ).both(),
)
piece(
    "erg_heel",
    (
        prism(
            rnd(
                [(-0.045, 0.0), (0.045, 0.0), (0.045, 0.010), (-0.020, 0.012), (-0.030, 0.050), (-0.045, 0.052)], 0.006
            ),
            0.098,
            "rubber",
            0,
            x=RW["x"],
        )
    ).both(),
)  # heel rests, origin on the footplate under the heels, z up along the plate


def _strap():
    a = np.linspace(0, np.pi, 13)
    P = np.stack([RW["x"] * 0 + 0.062 * np.cos(a), np.clip(np.sin(a) * 1.25, 0, 1) ** 0.8, 0.0 * a], 1)
    return ell(P, np.full(13, 0.021), np.full(13, 0.0028), "accent", 6, cap=False) if False else P


def _band(P, w, t, m):  # flat band along a curve in the xy plane, width w along z
    P = np.asarray(P, float)
    T = np.gradient(P, axis=0)
    T /= np.linalg.norm(T, axis=1, keepdims=True)
    Q = np.stack([T[:, 1], -T[:, 0], 0 * T[:, 0]], 1)
    n = len(P)
    V, N, F = [], [], []
    o = 0
    k = np.arange(n - 1)
    z = V3(0, 0, w / 2)
    for A, B, nn in (
        (P + Q * t + z, P + Q * t - z, Q),
        (P + z, P - z, -Q),
        (P + Q * t + z, P + z, np.tile([0, 0, 1.0], (n, 1))),
        (P + Q * t - z, P - z, np.tile([0, 0, -1.0], (n, 1))),
    ):
        V += [A, B]
        N += [nn, nn]
        F.append(
            np.concatenate(
                [np.stack([o + k, o + k + 1, o + n + k], 1), np.stack([o + k + 1, o + n + k + 1, o + n + k], 1)]
            )
        )
        o += 2 * n
    return Piece((*_fix(np.concatenate(V), np.concatenate(N), np.concatenate(F)), m))


_a = np.linspace(0, np.pi, 15)
piece(
    "erg_strap",
    _band(
        np.stack([0.066 * np.sign(np.cos(_a)) * np.abs(np.cos(_a)) ** 0.62, np.sin(_a) ** 0.62, 0 * _a], 1),
        0.040,
        0.003,
        "accent",
    ),
    2,
)  # strap over the forefoot, unit height (scaled), origin on the footplate
piece(
    "erg_seat",
    prism(
        rnd(
            [
                (-0.115, -0.030),
                (0.135, -0.030),
                (0.150, -0.018),
                (0.130, -0.004),
                (0.0, -0.012),
                (-0.085, -0.004),
                (-0.120, 0.012),
                (-0.135, 0.0),
            ],
            0.012,
        ),
        0.30,
        "pad",
        0.014,
    )
    + box(0.20, 0.016, 0.20, "accent", 0.004, (0, -0.034, 0.01))
    + box(0.13, 0.030, 0.21, "iron", 0.006, (0, -0.050, 0.01))
    + Piece(
        *[
            lathe(
                [
                    (s * 0.052 - 0.008, 0),
                    (s * 0.052 - 0.008, 0.017),
                    (s * 0.052 + 0.008, 0.017),
                    (s * 0.052 + 0.008, 0),
                ],
                "rubber",
                n=12,
            ).at((0, -0.052, z))
            for s in (-1, 1)
            for z in (-0.075, 0.095)
        ]
    ),
)  # origin: top of the seat below the hip joints
piece(
    "erg_handle",
    tube([(-0.245, 0, -0.026), (-0.075, 0, 0), (0.075, 0, 0), (0.245, 0, -0.026)], 0.0125, "steel", 10, 0.06)
    + (tube([(0.095, 0, -0.003), (0.243, 0, -0.0258)], 0.0165, "rubber", 12, 0)).both()
    + box(0.085, 0.030, 0.030, "iron", 0.008)
    + cyl((0, 0, 0.012), (0, 0, 0.050), 0.008, "steel", 10),
)  # origin: middle, chain towards +z
piece(
    "erg_fly",
    lathe([(-0.005, 0.0), (-0.005, 0.225), (0.005, 0.225), (0.005, 0)], "steel", n=32)
    + Piece(
        *[box(0.120, 0.105, 0.004, "light", 0.0015).at(RX(a) @ V3(0, 0.180, 0), RX(a)) for a in np.arange(0, 360, 45)]
    )
    + (lathe([(0.0066, 0.150), (0.0066, 0.170)], "accent", n=32)).both(),
)  # fan, turns about x
# --- spin bike and road bike share crank, pedals and saddle shape. crank: origin = axle, turns about x, the left arm points up at angle 0
CRANK = 0.170
PED = 0.128  # crank length; middle of the pedal sideways


def _arm(s, L=CRANK, m="light", x=0.078):
    return prism(
        rnd([(-0.017, -0.018), (0.017, -0.018), (0.0135, L + 0.013), (-0.0135, L + 0.013)], 0.0125, 35),
        0.016,
        m,
        0.004,
        x=s * x,
    ).at((0, 0, 0), I_ if s > 0 else RX(180))


I_ = np.eye(3)


def _crank(ring, teeth, xr, m="iron"):
    q = (
        _arm(1)
        + _arm(-1)
        + cyl((-0.086, 0, 0), (0.086, 0, 0), 0.012, "steel", 12)
        + (lathe([(0.084, 0), (0.084, 0.012), (0.089, 0.012), (0.089, 0)], "accent", n=12)).both()
    )
    q = (
        q
        + cyl((0.080, CRANK, 0), (PED - 0.045, CRANK, 0), 0.007, "steel", 8)
        + cyl((-0.080, -CRANK, 0), (-PED + 0.045, -CRANK, 0), 0.007, "steel", 8)
    )
    if ring:
        q = (
            q
            + lathe(
                [(xr - 0.003, ring * 0.76), (xr - 0.003, ring), (xr + 0.003, ring), (xr + 0.003, ring * 0.76)], m, n=36
            )
            + Piece(
                *[
                    box(0.007, ring * 0.62, 0.020, m, 0.002).at(RX(a) @ V3(0, ring * 0.45, 0) + [xr, 0, 0], RX(a))
                    for a in np.arange(0, 360, 72)
                ]
            )
        )
    return q


def saddle(L=0.265, W=0.150):  # origin: top of the saddle where the sit bones rest, nose forwards
    z = np.array([-0.075, -0.060, -0.030, 0.010, 0.050, 0.090, 0.130, 0.165, 0.185])
    w = np.array([0.030, 0.066, W / 2, 0.070, 0.045, 0.030, 0.024, 0.021, 0.010])
    t = np.array([0.004, 0.004, 0.002, -0.001, -0.003, -0.004, -0.006, -0.010, -0.018])
    n = 11
    a = np.linspace(-1, 1, n)
    V, F = [], []
    for zz, ww, tt in zip(z, w, t):
        c = ww * np.sin(a * np.pi / 2)
        V.append(
            np.c_[
                c, tt - 0.030 * (np.abs(a) ** 3) - 0.006 * (1 - np.abs(a)) * (np.abs(zz - 0.03) < 0.09), np.full(n, zz)
            ]
        )
    V = np.concatenate(V)
    k = np.arange(n - 1)
    for i in range(len(z) - 1):
        F += [
            np.stack([i * n + k, (i + 1) * n + k, i * n + k + 1], 1),
            np.stack([i * n + k + 1, (i + 1) * n + k, (i + 1) * n + k + 1], 1),
        ]
    F = np.concatenate(F)
    N = np.zeros_like(V)
    g = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    [np.add.at(N, F[:, j], g) for j in range(3)]
    N /= np.maximum(1e-9, np.linalg.norm(N, axis=1, keepdims=True))
    N *= np.where(N[:, 1:2] < 0, -1, 1)
    top = (*_fix(V, N, F), "pad")
    low = V - [0, 0.010, 0]
    low[:, 0] *= 0.96
    bot = (*_fix(low, -N, F), "iron")
    return (
        Piece(top, bot)
        + (
            tube(
                [(0.022, -0.045, -0.055), (0.022, -0.055, -0.01), (0.022, -0.055, 0.06), (0.010, -0.030, 0.135)],
                0.0035,
                "steel",
                6,
                0,
            )
        ).both()
        + box(0.056, 0.022, 0.040, "iron", 0.005, (0, -0.058, 0.010))
    )


piece(
    "pedal",
    box(0.088, 0.014, 0.062, "iron", 0.004)
    + (box(0.010, 0.018, 0.092, "steel", 0.003, (0.040, 0, 0))).both()
    + Piece(*[box(0.070, 0.004, 0.008, "rubber", 0.001, (0, 0.008, z)) for z in (-0.020, 0, 0.020)]),
    2,
)  # origin: pedal axle, the sole rests on y=.010
_b = np.linspace(0, np.pi, 13)
piece(
    "pedal_strap",
    _band(
        np.stack([0.056 * np.sign(np.cos(_b)) * np.abs(np.cos(_b)) ** 0.60, np.sin(_b) ** 0.60, 0 * _b], 1),
        0.024,
        0.0025,
        "accent",
    ),
    2,
)  # unit height (scaled), origin on the sole's height
# --- spin bike: heavy flywheel in front; saddle and handlebar slide on posts and are set for the rider
SP = dict(
    bb=(0.0, 0.310), seat=73.0, fly=(0.755, 0.345), bar=(0.500, 0.800)
)  # crank axle (z,y), angle of the seat post, flywheel axle, top of the front tube


def _spin():
    bz, by = SP["bb"]
    fz, fy = SP["fly"]
    d = V3(0, np.sin(np.radians(SP["seat"])), -np.cos(np.radians(SP["seat"])))
    o = V3(0, by, bz)
    f = (
        beam((-0.27, 0.035, 0.97), (0.27, 0.035, 0.97), 0.065, 0.05)
        + beam((-0.25, 0.035, -0.52), (0.25, 0.035, -0.52), 0.065, 0.05)
        + (
            box(0.05, 0.03, 0.085, "rubber", 0.008, (0.262, 0.015, 0.97))
            + box(0.05, 0.03, 0.085, "rubber", 0.008, (0.242, 0.015, -0.52))
            + lathe([(-0.012, 0), (-0.012, 0.032), (0.012, 0.032), (0.012, 0)], "rubber", n=16).at((0.20, 0.034, 1.015))
        ).both()
    )
    f = (
        f
        + prism(
            rnd(
                [
                    (-0.55, 0.045),
                    (-0.48, 0.045),
                    (bz + 0.02, by - 0.085),
                    (0.38, 0.235),
                    (0.36, 0.300),
                    (bz + 0.06, by + 0.03),
                    (bz - 0.06, by + 0.03),
                    (-0.12, by - 0.03),
                ],
                0.03,
            ),
            0.060,
            "frame",
            0.012,
        )
        + ell([o + d * 0.0, o + d * 0.20, o + d * 0.395], 0.030, 0.044, "frame", 14, (0, 0, 1), round_=0)
        + cyl(o + d * 0.375, o + d * 0.405, 0.040, "iron", 16)
        + cyl(o + d * 0.385 + [0.03, 0, 0], o + d * 0.385 + [0.075, 0, 0], 0.012, "accent", 12)
    )
    f = (
        f
        + (prism(rnd([(0.36, 0.235), (0.44, 0.245), (0.50, 0.74), (0.44, 0.76)], 0.02), 0.050, "frame", 0.010))
        + (
            ell(
                [(0.026, 0.68, 0.475), (0.052, 0.60, 0.540), (0.052, fy + 0.02, fz)],
                0.012,
                0.026,
                "frame",
                10,
                (0, 0, 1),
                round_=0.09,
            )
            + ell(
                [(0.052, fy, fz), (0.052, 0.12, 0.915), (0.052, 0.05, 0.965)],
                0.012,
                0.022,
                "frame",
                10,
                (0, 0, 1),
                round_=0.06,
            )
            + cyl((0.038, fy, fz), (0.070, fy, fz), 0.020, "iron", 14)
        ).both()
        + cyl((0, 0.70, 0.468), (0, SP["bar"][1] + 0.0, 0.494), 0.036, "iron", 16)
        + cyl((0.03, 0.765, 0.489), (0.070, 0.765, 0.489), 0.012, "accent", 12)
    )
    return (
        f
        + prism(
            rnd(
                [
                    (bz - 0.10, by - 0.02, 0.09),
                    (bz - 0.06, by - 0.105, 0.07),
                    (bz + 0.10, by - 0.10, 0.07),
                    (fz - 0.02, fy - 0.055, 0.05),
                    (fz + 0.05, fy - 0.01, 0.05),
                    (fz + 0.01, fy + 0.055, 0.05),
                    (bz + 0.08, by + 0.095, 0.07),
                    (bz - 0.08, by + 0.085, 0.08),
                ],
                0.05,
            ),
            0.034,
            "iron",
            0.010,
            x=-0.052,
        )
        + cyl((-0.070, by, bz), (-0.066, by, bz), 0.045, "frame", 24)
        + lathe([(-0.032, 0.026), (-0.032, 0.036), (0.034, 0.036), (0.034, 0.026)], "frame", n=20).at(o)
    )


piece("spin_frame", _spin())
piece(
    "spin_seat", saddle() + box(0.030, 0.024, 0.230, "steel", 0.004, (0, -0.080, 0.0))
)  # origin as 'saddle'; slides fore and aft on its rail
piece(
    "spin_post", ell([(0, 0, 0), (0, 1, 0)], 0.017, 0.026, "steel", 12, (0, 0, 1), round_=0), 2
)  # unit length along y
piece(
    "spin_bar",
    cyl((0, -0.022, -0.085), (0, -0.022, 0.150), 0.017, "steel", 10)
    + tube(
        [
            (-0.245, 0.045, 0.165),
            (-0.245, 0.040, 0.010),
            (-0.225, 0.0, -0.055),
            (-0.09, 0, -0.060),
            (0.09, 0, -0.060),
            (0.225, 0, -0.055),
            (0.245, 0.040, 0.010),
            (0.245, 0.045, 0.165),
        ],
        0.0155,
        "rubber",
        10,
        0.07,
    )
    + tube(
        [
            (-0.070, 0.0, -0.060),
            (-0.075, 0.012, 0.05),
            (-0.060, 0.075, 0.165),
            (0.060, 0.075, 0.165),
            (0.075, 0.012, 0.05),
            (0.070, 0, -0.060),
        ],
        0.0145,
        "rubber",
        10,
        0.05,
    )
    + screen(0.12, 0.08, b=0.010, d=0.02).at((0, 0.075, 0.075), RX(38))
    + box(0.03, 0.05, 0.03, "iron", 0.005, (0, 0.03, 0.06)),
)  # origin: clamp on top of the front post
piece(
    "spin_fly",
    lathe(
        [
            (-0.006, 0.050),
            (-0.006, 0.170),
            (-0.016, 0.184),
            (-0.016, 0.243),
            (-0.012, 0.247),
            (0.012, 0.247),
            (0.016, 0.243),
            (0.016, 0.184),
            (0.006, 0.170),
            (0.006, 0.050),
        ],
        "steel",
        n=46,
    )
    + lathe([(-0.014, 0), (-0.014, 0.075), (0.014, 0.075), (0.014, 0)], "steel", n=22)
    + Piece(
        *[
            (lathe([(0.0176, 0.0), (0.0176, 0.017)][::-1], "accent" if i % 3 == 0 else "iron", n=10))
            .both()
            .at(RX(a) @ V3(0, 0.212, 0))
            for i, a in enumerate(np.arange(0, 360, 40))
        ]
    ),
)
piece("spin_crank", _crank(0, 0, 0))
# --- road bike (endurance frame, 700C wheels). frame: origin on the ground below the crank axle; saddle, seat post, spacers and stem are set for the rider
RB = dict(
    bb=(0.0, 0.270),
    R=0.340,
    rear=(-0.405, 0.340),
    front=(0.580, 0.340),
    seat=73.5,
    st=0.500,
    head=((0.374, 0.850), (0.422, 0.693)),
    ring=0.104,
)


def _road():
    P = lambda z, y, x=0.0: V3(x, y, z)
    B = P(*RB["bb"])
    d = V3(0, np.sin(RB["seat"] * D2R), -np.cos(RB["seat"] * D2R))
    h1, h0 = P(*RB["head"][0]), P(*RB["head"][1])
    ax = nrm(h1 - h0)
    ra, fa = P(*RB["rear"]), P(*RB["front"])
    up = (0, 0, 1)
    xr = -0.044
    f = (
        ell([B, B + d * 0.46], 0.016, 0.021, "frame", 12, up, round_=0)
        + cyl(B + d * 0.44, B + d * RB["st"], 0.0185, "frame", 14)
        + cyl(B + d * (RB["st"] - 0.004), B + d * (RB["st"] + 0.014), 0.0215, "iron", 14)
        + ell([h0 - ax * 0.004, h1 + ax * 0.002], 0.021, 0.026, "frame", 14, up, round_=0)
        + cyl(h1, h1 + ax * 0.010, 0.0215, "iron", 14)
        + ell(
            [h0 + ax * 0.030 - [0, 0, 0.004], B + [0, 0.012, 0.012]], 0.021, 0.030, "frame", 14, (0, 0.7, 0.7), round_=0
        )
        + ell([h1 - ax * 0.030 - [0, 0, 0.006], B + d * 0.462], 0.016, 0.019, "frame", 12, (0, 1, 0), round_=0)
        + cyl(B - [0.036, 0, 0], B + [0.036, 0, 0], 0.023, "frame", 16)
    )
    f = (
        f
        + (
            ell(
                [B + d * 0.425 + [0.010, 0, -0.012], B + d * 0.38 + [0.030, -0.05, -0.075], ra + [0.058, 0.008, 0.004]],
                0.0065,
                0.0095,
                "frame",
                8,
                up,
                round_=0.05,
            )
            + ell(
                [B + [0.028, -0.004, -0.014], B + [0.034, 0.0, -0.10], ra + [0.058, 0, 0.004]],
                0.0075,
                0.0125,
                "frame",
                8,
                (0, 1, 0),
                round_=0.08,
            )
            + box(0.008, 0.044, 0.040, "frame", 0.004, ra + [0.058, 0.002, 0])
            + ell(
                [
                    h0 - ax * 0.010 + [0.014, 0, 0.004],
                    h0 - ax * 0.030 + [0.046, 0, 0.012],
                    h0 - ax * 0.18 + [0.053, 0, 0.030],
                    fa + [0.053, 0.006, -0.004],
                ],
                0.0085,
                0.0165,
                "frame",
                10,
                up,
                round_=0.05,
            )
            + box(0.008, 0.038, 0.026, "frame", 0.004, fa + [0.053, 0.0, 0])
        ).both()
        + _p.box(0.080, 0.030, 0.036, "frame", 0.012, h0 - ax * 0.016 + [0, 0, 0.004])
        + cyl(ra - [0.066, 0, 0], ra + [0.066, 0, 0], 0.006, "steel", 10)
        + cyl(fa - [0.061, 0, 0], fa + [0.061, 0, 0], 0.006, "steel", 10)
    )
    f = f + lathe([(-0.046, 0.0), (-0.046, 0.036), (-0.026, 0.050), (-0.022, 0.052), (-0.022, 0)], "steel", n=24).at(
        ra
    )  # sprockets
    t1, b1 = B + [xr, RB["ring"], 0], B + [xr, -RB["ring"], 0]
    f = (
        f
        + cyl(t1, ra + [xr + 0.004, 0.051, 0.004], 0.0035, "iron", 5, False)
        + cyl(b1, ra + [xr, -0.150, 0.030], 0.0035, "iron", 5, False)
        + cyl(ra + [xr, -0.150, 0.022], ra + [xr, -0.085, 0.050], 0.0035, "iron", 5, False)
        + (lathe([(-0.005, 0), (-0.005, 0.022), (0.005, 0.022), (0.005, 0)], "iron", n=12)).at(ra + [xr, -0.128, 0.022])
        + (lathe([(-0.005, 0), (-0.005, 0.022), (0.005, 0.022), (0.005, 0)], "iron", n=12)).at(ra + [xr, -0.070, 0.034])
        + prism(
            rnd([(-0.013, -0.135), (0.013, -0.135), (0.026, -0.065), (0.0, -0.030), (-0.010, -0.06)], 0.01),
            0.008,
            "iron",
            0.002,
            x=xr - 0.008,
        ).at(ra + [0, 0, 0.020])
    )
    w = h0 + ax * 0.030 - [0, 0, 0.004]
    e = B + [0, 0.012, 0.012]
    u = nrm(e - w)
    n = nrm(np.cross((1, 0, 0), u))
    n = n if n[1] > 0 else -n
    c = w + (e - w) * 0.56 + n * 0.064
    return (
        f
        + cyl(c - u * 0.085, c + u * 0.075, 0.036, "white", 16)
        + cyl(c - u * 0.110, c - u * 0.085, 0.024, "accent", 14)
        + tube(
            [c + u * 0.078 - n * 0.030, c + u * 0.082 + n * 0.034, c - u * 0.02 + n * 0.040], 0.0035, "iron", 6, 0.02
        )
        + box(0.05, 0.006, 0.16, "iron", 0.002).at(c - n * 0.037, look_at(n, u))
    )


piece("bike_frame", _road())


def _wheel():
    R = RB["R"]
    q = (
        lathe(
            [(0.0135 * np.sin(t), R - 0.0135 - 0.0135 * np.cos(t)) for t in np.radians(np.linspace(50, 310, 6))],
            "rubber",
            n=43,
            sharp=70,
        )
        + lathe(
            [
                (-0.0095, R - 0.018),
                (-0.0130, R - 0.040),
                (-0.0040, R - 0.084),
                (0.0040, R - 0.084),
                (0.0130, R - 0.040),
                (0.0095, R - 0.018),
            ],
            "iron",
            n=43,
            sharp=60,
        )
        + lathe(
            [
                (-0.034, 0),
                (-0.034, 0.022),
                (-0.020, 0.024),
                (-0.012, 0.013),
                (0.012, 0.013),
                (0.020, 0.024),
                (0.034, 0.022),
                (0.034, 0),
            ],
            "light",
            n=16,
        )
        + lathe([(0.0360, 0.066), (0.0390, 0.066), (0.0390, 0.040)], "steel", n=24)
    )
    for i in range(12):
        a = i * TAU / 12
        s = 1 if i % 2 else -1
        b = a + 0.30 * (1 if i % 4 < 2 else -1)
        q = q + cyl(
            (s * 0.026, 0.022 * np.cos(b), 0.022 * np.sin(b)),
            (s * 0.004, (R - 0.080) * np.cos(a), (R - 0.080) * np.sin(a)),
            0.0019,
            "light",
            4,
            False,
        )
    for i in range(3):
        for s in (-1, 1):
            t = np.linspace(-0.17, 0.17, 4) + i * TAU / 3
            r0, r1 = R - 0.060, R - 0.044
            V = np.array([[s * (0.0122 + 0.0014), r * np.cos(x), r * np.sin(x)] for r in (r0, r1) for x in t])
            k = np.arange(3)
            q = q + Piece(
                _fix(
                    V,
                    np.tile([s, 0, 0.0], (8, 1)),
                    np.concatenate([np.stack([k, k + 1, k + 4], 1), np.stack([k + 1, k + 5, k + 4], 1)]),
                )
                + ("white",)
            )
    return q


piece("bike_wheel", _wheel(), 2)
piece(
    "bike_crank",
    _crank(RB["ring"], 0, -0.047, "iron") + lathe([(-0.041, 0.074), (-0.037, 0.074), (-0.037, 0.060)], "iron", n=27),
)
piece("bike_saddle", saddle() + cyl((-0.022, -0.060, 0.010), (0.022, -0.060, 0.010), 0.009, "iron", 10))
piece(
    "bike_tube", lathe([(0, 0), (0, 1), (1, 1), (1, 0)], "iron", "y", 14), 3
)  # unit cylinder along y (scaled): seat post, spacers, stem


def _drops():
    L = tube(
        bend(
            [
                (0, 0, 0),
                (0.182, 0, 0),
                (0.202, 0.002, 0.070),
                (0.206, -0.018, 0.098),
                (0.210, -0.085, 0.092),
                (0.213, -0.122, 0.045),
                (0.216, -0.128, -0.050),
            ],
            0.040,
            42,
        ),
        0.0125,
        "rubber",
        10,
        0,
    )
    h = ell(
        [
            (0.203, 0.004, 0.060),
            (0.204, 0.014, 0.085),
            (0.204, 0.022, 0.118),
            (0.204, 0.050, 0.136),
            (0.204, 0.063, 0.138),
        ],
        [0.0125, 0.0160, 0.0165, 0.0125, 0.007],
        [0.014, 0.020, 0.023, 0.015, 0.009],
        "rubber",
        12,
        (0, 1, 0),
    )
    v = ell(
        [(0.206, 0.012, 0.135), (0.207, -0.035, 0.142), (0.209, -0.085, 0.120), (0.211, -0.108, 0.112)],
        [0.0065, 0.0075, 0.0065, 0.004],
        [0.006, 0.0045, 0.0040, 0.003],
        "iron",
        8,
        (0, 0, 1),
    )
    return (L + h + v).both() + cyl((-0.030, 0, 0), (0.030, 0, 0), 0.020, "iron", 14)


piece("bike_bar", _drops())  # origin: middle of the handlebar; hands on the hoods at HOOD
HOOD = (0.204, 0.012, 0.112)
# --- elliptical trainer: the pedal bar runs from the crank pin behind the athlete to the lower end of the swinging arm; the upper end of the arm is the handle
EL = dict(
    crank=(-0.880, 0.365),
    r=0.235,
    pivot=(0.680, 0.980),
    low=0.660,
    link=1.5605,
    ped=0.900,
    x=0.130,
    arm=0.250,
    top=0.040,
)  # crank centre and arm pivot (z,y), crank radius, pivot to pedal bar, length of the pedal bar, pin to middle of the pedal, height of the pedal surface over the bar's axis


def _ell():
    cz, cy = EL["crank"]
    oz, oy = EL["pivot"]
    a = np.linspace(np.radians(100), np.radians(290), 13)
    shell = [
        (cz - 0.285 * np.sin(t - np.pi / 2 + np.pi / 2) if False else cz + 0.285 * np.cos(t), cy + 0.285 * np.sin(t))
        for t in a
    ]
    f = (
        box(0.090, 0.050, 2.02, "frame", 0.010, (0, 0.062, -0.10))
        + beam((-0.29, 0.035, 0.92), (0.29, 0.035, 0.92), 0.065, 0.050)
        + beam((-0.29, 0.035, -1.10), (0.29, 0.035, -1.10), 0.065, 0.050)
        + (
            box(0.05, 0.028, 0.085, "rubber", 0.008, (0.275, 0.014, 0.92))
            + box(0.05, 0.028, 0.085, "rubber", 0.008, (0.275, 0.014, -1.10))
        ).both()
    )
    f = (
        f
        + prism(
            rnd(
                [(cz + 0.10, cy + 0.275, 0.10)]
                + shell
                + [(cz + 0.42, 0.085, 0.03), (cz + 0.46, 0.115, 0.03), (cz + 0.26, cy + 0.07, 0.10)],
                0.004,
            ),
            0.120,
            "frame",
            0.014,
        )
        + (
            lathe([(0.060, 0), (0.060, 0.052), (0.068, 0.056), (0.072, 0.050), (0.072, 0)], "iron", n=24)
            + lathe([(0.0616, 0.205), (0.0616, 0.222)], "accent", n=36)
        )
        .both()
        .at((0, cy, cz))
    )
    f = (
        f
        + ell(
            [(0, 0.06, 0.80), (0, 0.50, 0.765), (0, oy, oz + 0.035), (0, 1.34, oz + 0.050)],
            0.030,
            0.050,
            "frame",
            14,
            (0, 0, 1),
            round_=0.18,
        )
        + lathe([(-0.225, 0.0), (-0.225, 0.0165), (0.225, 0.0165), (0.225, 0.0)], "steel", n=14).at((0, oy, oz))
        + cyl((-0.045, oy, oz), (0.045, oy, oz), 0.036, "iron", 18)
    )
    return (
        f
        + prism(
            rnd(
                [
                    (oz - 0.115, 1.300),
                    (oz + 0.075, 1.345),
                    (oz + 0.085, 1.40),
                    (oz + 0.045, 1.415),
                    (oz - 0.115, 1.335),
                ],
                0.012,
            ),
            0.40,
            "iron",
            0.008,
        )
        + screen(0.36, 0.23).at((0, 1.525, oz + 0.060), RX(15))
        + (
            tube(
                [
                    (0.050, 1.17, oz + 0.03),
                    (0.120, 1.17, oz - 0.04),
                    (0.140, 1.185, oz - 0.13),
                    (0.140, 1.235, oz - 0.145),
                ],
                0.0145,
                "rubber",
                10,
                0.04,
            )
        ).both()
        + box(0.05, 0.03, 0.02, "red", 0.005, (0, 1.352, oz - 0.100)).at((0, -0.012, 0))
    )


piece("el_base", _ell())
piece(
    "el_crank",
    (
        prism(
            rnd([(-0.024, -0.026), (0.024, -0.026), (0.019, EL["r"] + 0.020), (-0.019, EL["r"] + 0.020)], 0.018, 35),
            0.018,
            "light",
            0.004,
            x=0.088,
        )
        + cyl((0.08, EL["r"], 0), (EL["x"] + 0.030, EL["r"], 0), 0.0135, "steel", 12)
        + lathe([(0.097, 0), (0.097, 0.018), (0.101, 0.016), (0.101, 0)], "accent", n=14)
        + (
            prism(
                rnd(
                    [(-0.024, -0.026), (0.024, -0.026), (0.019, EL["r"] + 0.020), (-0.019, EL["r"] + 0.020)], 0.018, 35
                ),
                0.018,
                "light",
                0.004,
                x=-0.088,
            )
            + cyl((-0.08, EL["r"], 0), (-EL["x"] - 0.030, EL["r"], 0), 0.0135, "steel", 12)
            + lathe([(-0.101, 0), (-0.101, 0.016), (-0.097, 0.018), (-0.097, 0)], "accent", n=14)
        ).at((0, 0, 0), RX(180))
    ),
)  # axle at the origin, left arm up
piece(
    "el_link",
    ell(
        [(0, 0, 0), (0, -0.004, 0.30), (0, -0.010, EL["ped"]), (0, -0.004, 1.30), (0, 0, EL["link"])],
        [0.017, 0.018, 0.019, 0.017, 0.016],
        [0.026, 0.027, 0.027, 0.025, 0.023],
        "light",
        12,
    )
    + lathe([(-0.024, 0), (-0.024, 0.032), (0.024, 0.032), (0.024, 0)], "iron", n=18)
    + lathe([(-0.022, 0), (-0.022, 0.028), (0.022, 0.028), (0.022, 0)], "iron", n=18).at((0, 0, EL["link"]))
    + box(0.155, 0.020, 0.385, "iron", 0.006, (0, EL["top"] - 0.014, EL["ped"]))
    + box(0.125, 0.004, 0.350, "rubber", 0.0015, (0, EL["top"] - 0.002, EL["ped"]))
    + (box(0.012, 0.030, 0.300, "iron", 0.005, (0.0775, EL["top"] + 0.004, EL["ped"] + 0.03))).both()
    + box(0.150, 0.034, 0.012, "iron", 0.005, (0, EL["top"] + 0.006, EL["ped"] + 0.194))
    + (box(0.0015, 0.008, 0.20, "accent", 0.0005, (0.0842, EL["top"] - 0.004, EL["ped"] + 0.03))).both(),
    2,
)  # origin: crank pin, z along the bar
_arm_l = (
    ell(
        [
            (EL["arm"], -EL["low"], 0),
            (EL["arm"], -0.20, 0.004),
            (EL["arm"], 0, 0),
            (EL["arm"], 0.10, -0.055),
            (EL["arm"], 0.20, -0.225),
            (EL["arm"], 0.28, -0.290),
        ],
        0.0150,
        0.0230,
        "light",
        12,
        (0, 0, 1),
        round_=0.10,
    )
    + tube(
        [(EL["arm"], 0.225, -0.246), (EL["arm"], 0.285, -0.290), (EL["arm"], 0.43, -0.262), (EL["arm"], 0.62, -0.222)],
        0.0170,
        "rubber",
        12,
        0.05,
    )
    + cyl((EL["arm"] - 0.026, 0, 0), (EL["arm"] + 0.026, 0, 0), 0.034, "iron", 18)
    + lathe([(EL["arm"] + 0.0274, 0.0), (EL["arm"] + 0.0274, 0.018)][::-1], "accent", n=16)
    + cyl((EL["x"] - 0.022, -EL["low"], 0), (EL["arm"] + 0.018, -EL["low"], 0), 0.0125, "steel", 12)
)
piece("el_arm_l", _arm_l)
piece("el_arm_r", _arm_l.mirror())  # origin: pivot; the grip runs from (.285,-.290) to (.62,-.222)
# --- stair climber: a revolving staircase. the steps run down and back under the entry platform; 2 steps per loop
SC = dict(
    rise=0.195, depth=0.240, land=(0.170, 0.580), face=0.660, plat=0.235, w=0.52
)  # step height and depth, front edge of the tread (z,y) when the left foot lands, housing the steps come out of, height of the entry platform
piece(
    "sc_step",
    box(SC["w"], 0.030, SC["depth"] + 0.012, "iron", 0.005, (0, -0.015, SC["depth"] / 2 + 0.004))
    + box(SC["w"], SC["rise"] - 0.030, 0.014, "iron", 0.003, (0, -0.030 - (SC["rise"] - 0.030) / 2, 0.012))
    + box(SC["w"] - 0.02, 0.003, 0.022, "accent", 0.0008, (0, 0.0005, 0.016))
    + Piece(
        *[
            sheet_(SC["w"] - 0.05, 0.012, "rubber").at((0, 0.0014, z))
            for z in (0.050, 0.080, 0.110, 0.140, 0.170, 0.200)
        ]
    ),
    6,
)  # origin: front edge of the tread


def _stairs():
    r, d = SC["rise"], SC["depth"]
    zl, yl = SC["land"]
    zc = zl + (SC["plat"] - yl) * d / r - 0.008
    ln = lambda z: yl + (z - zl - d) * r / d - 0.018
    zf = SC["face"]
    za = zl + d + (SC["plat"] + 0.018 - yl) * d / r
    f = (
        prism(
            rnd(
                [
                    (-0.70, 0.030, 0.02),
                    (1.06, 0.030, 0.03),
                    (1.02, 1.18, 0.10),
                    (zf + 0.045, 1.18, 0.05),
                    (zf - 0.010, ln(zf - 0.010) + 0.10, 0.06),
                    (zf - 0.08, ln(zf - 0.08), 0.05),
                    (za, SC["plat"], 0.05),
                    (-0.70, SC["plat"], 0.04),
                ],
                0.02,
            ),
            0.045,
            "frame",
            0.010,
            x=0.300,
        )
        + box(0.004, 0.016, 0.52, "accent", 0.0015).at((0.3235, 0.46, 0.42), RX(-39.1))
        + box(0.06, 0.030, 0.10, "rubber", 0.006, (0.30, 0.015, -0.60))
        + box(0.06, 0.030, 0.10, "rubber", 0.006, (0.30, 0.015, 0.96))
    ).both()
    f = (
        f
        + box(0.556, 0.018, zc + 0.70, "rubber", 0.004, (0, SC["plat"] - 0.009, (zc - 0.70) / 2))
        + box(0.556, SC["plat"] - 0.05, 0.020, "iron", 0.004, (0, (SC["plat"] + 0.03) / 2, -0.675))
        + box(0.556, 0.80, 0.020, "iron", 0.004, (0, 0.775, zf + 0.030))
        + box(0.556, 0.020, 0.38, "iron", 0.004, (0, 1.168, 0.85))
        + box(0.556, 1.10, 0.020, "frame", 0.004, (0, 0.62, 1.015))
    )
    f = (
        f
        + (
            ell(
                [(0.300, 1.10, 0.86), (0.310, 1.38, 0.84), (0.300, 1.62, 0.80)],
                0.020,
                0.045,
                "frame",
                12,
                (0, 0, 1),
                round_=0.15,
            )
            + tube(
                [
                    (0.310, 1.50, 0.80),
                    (0.345, 1.500, 0.62),
                    (0.350, 1.400, 0.24),
                    (0.350, 1.180, -0.30),
                    (0.350, 1.080, -0.42),
                    (0.340, 0.62, -0.52),
                    (0.300, 0.20, -0.585),
                ],
                0.0185,
                "rubber",
                12,
                0.12,
            )
            + cyl((0.347, 1.436, 0.375), (0.305, 0.80, 0.625), 0.0135, "frame", 10)
        ).both()
    )
    return (
        f
        + prism(
            rnd([(0.64, 1.560), (0.86, 1.620), (0.88, 1.68), (0.84, 1.695), (0.64, 1.600)], 0.012), 0.62, "iron", 0.008
        )
        + screen(0.48, 0.30).at((0, 1.850, 0.850), RX(15))
        + cyl((0, 1.612, 0.715), (0, 1.632, 0.709), 0.020, "red", 16)
        + cyl((-0.30, 1.500, 0.79), (0.30, 1.500, 0.79), 0.0165, "rubber", 12)
    )


piece("sc_base", _stairs())


# --- jump rope: unit curve in the xy plane between the ends of the handles (x = -.5 and .5, y = 0), its middle at y = 1; scaled to the athlete, turns about x. the middle trails a little behind the hands
def _rope(lag=13.0):
    a = np.linspace(0, np.pi, 45)
    x = 0.5 * np.sign(np.cos(a)) * np.abs(np.cos(a)) ** 0.80
    y = np.sin(a) ** 0.86
    d = np.radians(lag) * (1 - y**1.6)
    return tube(np.stack([x, y * np.cos(d), y * np.sin(d)], 1), 0.0040, "accent", 4, 0, cap=False)


piece("skip_rope", _rope())
piece(
    "skip_handle",
    lathe(
        [
            (-0.062, 0),
            (-0.062, 0.0125),
            (-0.056, 0.0145),
            (0.020, 0.0120),
            (0.066, 0.0135),
            (0.072, 0.0115),
            (0.072, 0.0),
        ],
        "rubber",
        n=12,
    )
    + cyl((0.070, 0, 0), (0.106, 0, 0), 0.0048, "steel", 8)
    + lathe([(0.054, 0.0146), (0.063, 0.0146)], "accent", n=12),
    2,
)  # origin: middle of the grip, rope end at x=+.105
# --- hiking: a piece of hillside with a trail (origin on the floor below the athlete, surface at height 'y' there), log steps, backpack, poles
TRAIL = dict(slope=11.0, len=2.50, y=0.262, w=0.80)


def loft(S, m, n=24, q=3.2):
    """soft body: horizontal super-ellipse sections S = [(y, half width, z front, z rear), ...] from bottom to top, closed at both ends"""
    t = np.linspace(0, TAU, n, endpoint=False)
    c, s = np.cos(t), np.sin(t)
    c, s = np.sign(c) * np.abs(c) ** (2 / q), np.sign(s) * np.abs(s) ** (2 / q)
    V = np.concatenate([np.stack([w * c, np.full(n, y), (a + b) / 2 + (a - b) / 2 * s], 1) for y, w, a, b in S])
    k = np.arange(n)
    j = (k + 1) % n
    M = len(S)
    F = [np.stack([i * n + k, i * n + j, (i + 1) * n + k], 1) for i in range(M - 1)] + [
        np.stack([i * n + j, (i + 1) * n + j, (i + 1) * n + k], 1) for i in range(M - 1)
    ]
    V = np.vstack([V, [0, S[0][0], (S[0][2] + S[0][3]) / 2], [0, S[-1][0], (S[-1][2] + S[-1][3]) / 2]])
    F += [
        np.stack([k, j, np.full(n, M * n)], 1),
        np.stack([(M - 1) * n + k, (M - 1) * n + j, np.full(n, M * n + 1)], 1),
    ]
    F = np.concatenate(F)
    C = np.array([[0, (S[0][0] + S[-1][0]) / 2, (min(q[3] for q in S) + max(q[2] for q in S)) / 2]])
    g = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    bad = (g * (V[F].mean(1) - C)).sum(1) < 0
    F[bad] = F[bad][:, ::-1]
    g[bad] *= -1
    N = np.zeros_like(V)
    [np.add.at(N, F[:, i], g) for i in range(3)]
    N /= np.maximum(1e-12, np.linalg.norm(N, axis=1, keepdims=True))
    return Piece((V, N, F, m))


def ribbon(P, w, t, m, centre):
    """padded strap along the curve P, outer side away from 'centre' (one point or one per point), width w, thickness t (numbers or lists)"""
    P = np.asarray(P, float)
    n = len(P)
    T = np.gradient(P, axis=0)
    T /= np.linalg.norm(T, axis=1, keepdims=True)
    U = P - np.asarray(centre, float)
    U -= (U * T).sum(1)[:, None] * T
    U /= np.linalg.norm(U, axis=1, keepdims=True)
    W = np.cross(T, U)
    w = np.broadcast_to(w, (n,))[:, None] / 2
    t = np.broadcast_to(t, (n,))[:, None]
    k = np.arange(n - 1)
    V, N, F = [], [], []
    o = 0
    for A, B, nn in (
        (P + U * t - W * w * 0.82, P + U * t + W * w * 0.82, U),
        (P - W * w, P + W * w, -U),
        (P + U * t + W * w * 0.82, P + W * w, W + U * 0.5),
        (P + U * t - W * w * 0.82, P - W * w, U * 0.5 - W),
    ):
        V += [A, B]
        N += [nn / np.linalg.norm(nn, axis=1, keepdims=True)] * 2
        F.append(
            np.concatenate(
                [np.stack([o + k, o + k + 1, o + n + k], 1), np.stack([o + k + 1, o + n + k + 1, o + n + k], 1)]
            )
        )
        o += 2 * n
    return Piece((*_fix(np.concatenate(V), np.concatenate(N), np.concatenate(F)), m))


def curve(P, n=26):  # smooth curve through points, evenly divided
    P = np.asarray(P, float)
    d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
    M = []
    t = np.linspace(0, d[-1], n)
    G = np.gradient(P, d, axis=0)
    i = np.clip(np.searchsorted(d, t, "right") - 1, 0, len(P) - 2)
    h = (d[i + 1] - d[i])[:, None]
    u = ((t - d[i])[:, None]) / h
    return (
        P[i] * (1 + 2 * u) * (1 - u) ** 2
        + G[i] * h * u * (1 - u) ** 2
        + P[i + 1] * u * u * (3 - 2 * u)
        + G[i + 1] * h * u * u * (u - 1)
    )


def _trail():
    L = TRAIL["len"] / 2
    k = np.tan(np.radians(TRAIL["slope"]))
    y = lambda z: TRAIL["y"] + z * k
    o = lambda d, e=0.0: rnd(
        [(-L + e, 0.0, 0.004), (L - e, 0.0, 0.03), (L - e, y(L) - d, 0.05), (-L + e, max(0.006, y(-L) - d), 0.003)],
        0.02,
    )
    turf = rnd(
        [
            (-L, 0.0, 0.002),
            (-L, y(-L) - 0.006, 0.004),
            (L - 0.0, y(L) - 0.006, 0.05),
            (L, y(L) - 0.075, 0.02),
            (-L + 0.36, 0.0, 0.01),
        ],
        0.02,
    )
    top = rnd(
        [
            (-L + 0.02, y(-L) - 0.010, 0.002),
            (-L + 0.02, y(-L) + 0.0002, 0.003),
            (L - 0.035, y(L - 0.035), 0.02),
            (L - 0.035, y(L - 0.035) - 0.02, 0.005),
        ],
        0.004,
    )
    return (
        prism(o(0.040, 0.012), 1.09, "wood", 0.010)
        + prism(turf, 1.13, "green", 0.012)
        + prism(top, TRAIL["w"], "rope", 0.004)
    )


piece("trail", _trail())
piece(
    "trail_log",
    lathe([(-0.43, 0), (-0.43, 0.030), (-0.425, 0.034), (0.425, 0.034), (0.43, 0.030), (0.43, 0)], "wood", n=12),
    8,
)  # log step across the trail, half buried: origin on its axis


def _pack():  # origin: middle of the back panel's face at the height of the joint between chest and neck; unit = body height 1.80 m
    b = loft(
        [
            (-0.312, 0.095, -0.030, -0.100),
            (-0.304, 0.122, -0.012, -0.135),
            (-0.280, 0.138, -0.004, -0.158),
            (-0.20, 0.146, -0.002, -0.172),
            (-0.06, 0.148, -0.002, -0.176),
            (0.05, 0.144, -0.002, -0.164),
            (0.105, 0.134, -0.004, -0.146),
            (0.120, 0.125, -0.010, -0.130),
        ],
        "frame",
        18,
    )
    lid = loft(
        [
            (0.092, 0.128, -0.008, -0.150),
            (0.098, 0.142, -0.002, -0.166),
            (0.130, 0.144, 0.0, -0.168),
            (0.155, 0.130, -0.006, -0.150),
            (0.168, 0.095, -0.030, -0.120),
            (0.172, 0.045, -0.055, -0.095),
        ],
        "accent",
        18,
    )
    pk = loft(
        [
            (-0.285, 0.080, -0.150, -0.176),
            (-0.276, 0.100, -0.150, -0.196),
            (-0.22, 0.108, -0.150, -0.214),
            (-0.10, 0.106, -0.150, -0.214),
            (-0.045, 0.098, -0.150, -0.200),
            (-0.032, 0.080, -0.150, -0.180),
        ],
        "frame",
        14,
    )
    q = (
        b
        + lid
        + pk
        + loft(
            [
                (-0.295, 0.105, 0.008, -0.012),
                (-0.285, 0.115, 0.010, -0.012),
                (0.075, 0.115, 0.010, -0.012),
                (0.085, 0.105, 0.008, -0.012),
            ],
            "iron",
            12,
        )
        + box(0.150, 0.007, 0.004, "accent", 0.0015, (0, -0.062, -0.2115))
        + tube(
            [(-0.030, 0.150, -0.012), (-0.026, 0.190, -0.008), (0.026, 0.190, -0.008), (0.030, 0.150, -0.012)],
            0.0055,
            "iron",
            6,
            0.02,
        )
    )
    q = (
        q
        + (
            box(0.018, 0.30, 0.004, "iron", 0.0015, (0.100, -0.10, -0.1735)).at((0, 0, 0))
            + loft(
                [
                    (-0.292, 0.020, -0.056, -0.106),
                    (-0.286, 0.034, -0.044, -0.120),
                    (-0.17, 0.0385, -0.041, -0.123),
                    (-0.160, 0.0375, -0.042, -0.122),
                ],
                "iron",
                12,
            ).at((0.150, 0, 0))
        ).both()
    )
    return (
        q
        + lathe(
            [(-0.275, 0), (-0.275, 0.026), (-0.085, 0.0275), (-0.058, 0.019), (-0.048, 0.0175), (-0.048, 0.0)],
            "steel",
            "y",
            14,
            c=(0.152, 0, -0.082),
        )
        + lathe(
            [(-0.050, 0.0185), (-0.050, 0.0205), (-0.022, 0.0205), (-0.022, 0.0)],
            "accent",
            "y",
            14,
            c=(0.152, 0, -0.082),
        )
    )


piece("backpack", _pack())
_sm = [
    (0.078, 0.110, -0.060),
    (0.080, 0.152, -0.040),
    (0.083, 0.188, -0.010),
    (0.087, 0.216, 0.026),
    (0.091, 0.212, 0.070),
    (0.095, 0.182, 0.122),
    (0.100, 0.150, 0.156),
    (0.105, 0.115, 0.184),
    (0.111, 0.080, 0.202),
    (0.119, 0.045, 0.213),
    (0.129, 0.010, 0.202),
    (0.141, -0.030, 0.172),
    (0.153, -0.070, 0.140),
    (0.163, -0.112, 0.098),
    (0.168, -0.150, 0.050),
    (0.163, -0.190, 0.004),
    (0.150, -0.225, -0.036),
    (0.138, -0.250, -0.066),
]
_sf = [
    (0.070, 0.080, -0.092),
    (0.072, 0.112, -0.078),
    (0.074, 0.140, -0.054),
    (0.077, 0.156, -0.016),
    (0.080, 0.140, 0.030),
    (0.083, 0.104, 0.058),
    (0.087, 0.070, 0.079),
    (0.092, 0.045, 0.098),
    (0.097, 0.015, 0.119),
    (0.103, -0.015, 0.142),
    (0.112, -0.045, 0.153),
    (0.125, -0.075, 0.138),
    (0.136, -0.105, 0.100),
    (0.141, -0.135, 0.055),
    (0.138, -0.165, 0.006),
    (0.128, -0.195, -0.046),
    (0.117, -0.215, -0.092),
]


def _straps(P, c):
    Q = curve(P, 30)
    u = np.linspace(0, 1, 30)
    w = np.interp(u, (0, 0.08, 0.20, 0.62, 0.72, 1), (0.040, 0.046, 0.052, 0.048, 0.024, 0.022))
    t = np.interp(u, (0, 0.08, 0.62, 0.72, 1), (0.007, 0.011, 0.011, 0.004, 0.003))
    i = int(0.80 * 30)
    return (ribbon(Q[:23], w[:23], t[:23], "iron", c) + ribbon(Q[21:], w[21:], t[21:], "accent", c)).both()


piece("straps_male", _straps(_sm, (0.11, 0.03, 0.045)))
piece(
    "straps_female", _straps(_sf, (0.10, 0.01, 0.015))
)  # shoulder straps, shaped to the athlete, origin = chest joint
piece(
    "pole_grip",
    lathe(
        [
            (-0.068, 0),
            (-0.068, 0.0135),
            (-0.060, 0.0160),
            (-0.030, 0.0150),
            (-0.005, 0.0165),
            (0.020, 0.0150),
            (0.045, 0.0165),
            (0.056, 0.0205),
            (0.068, 0.0215),
            (0.078, 0.0170),
            (0.082, 0.0),
        ],
        "rubber",
        "y",
        14,
        50,
    )
    + cyl((0, -0.60, 0), (0, -0.066, 0), 0.0088, "light", 10)
    + lathe([(-0.602, 0.0088), (-0.602, 0.0125), (-0.560, 0.0125), (-0.560, 0.0088)], "accent", "y", 12)
    + box(0.010, 0.034, 0.016, "iron", 0.003, (0.0135, -0.581, 0)),
    2,
)  # origin: middle of the grip, up along the pole
piece(
    "pole_low",
    cyl((0, 0.030, 0), (0, 0.74, 0), 0.0066, "steel", 8)
    + lathe([(0, 0.0), (0.0, 0.0022), (0.030, 0.0050), (0.052, 0.0070), (0.052, 0.0)], "steel", "y", 8)
    + lathe([(0.050, 0.007), (0.050, 0.024), (0.054, 0.027), (0.060, 0.010), (0.075, 0.0080)], "rubber", "y", 14),
    2,
)  # origin: tip; slides inside the upper tube
# --- swimming: surface with the wave the swimmer makes (origin at the surface below the hips, unit = body height 1.80 m), lane line, floor of the pool
POOL = dict(y=0.90, len=3.10, w=1.50, lane=-0.70)


def _water(nx=16, nz=38):
    x = np.linspace(-POOL["w"] / 2, POOL["w"] / 2, nx)
    z = np.linspace(-POOL["len"] / 2, POOL["len"] / 2, nz)
    X, Z = np.meshgrid(x, z)
    g = lambda q, c, w: np.exp(-(((q - c) / w) ** 2))
    r = np.abs(X)
    e = np.minimum(1, np.minimum((POOL["w"] / 2 - r) / 0.12, (POOL["len"] / 2 - np.abs(Z)) / 0.15))
    H = (
        0.020 * g(Z, 1.02, 0.17) * g(X, 0, 0.34)
        - 0.026 * g(Z, 0.62, 0.20) * g(X, 0, 0.40)
        + 0.012 * g(Z, 0.10, 0.22) * g(X, 0, 0.45)
        + 0.010 * np.sin(TAU * (r * 1.05 + Z * 1.35)) * np.clip((1.0 - Z) / 1.2, 0, 1) * np.clip(r / 0.30, 0, 1)
        + 0.006 * np.sin(TAU * (Z * 2.3 - X * 0.7)) * g(Z, -1.05, 0.5)
    )
    H = H * np.clip(e, 0, 1)
    V = np.stack([X, H, Z], 2)
    N = np.stack([-np.gradient(H, x, axis=1), np.ones_like(H), -np.gradient(H, z, axis=0)], 2)
    N /= np.linalg.norm(N, axis=2, keepdims=True)
    i = np.arange(nz - 1)[:, None] * nx + np.arange(nx - 1)[None]
    i = i.ravel()
    F = np.concatenate([np.stack([i, i + nx, i + 1], 1), np.stack([i + 1, i + nx, i + nx + 1], 1)])
    return Piece((*_fix(V.reshape(-1, 3), N.reshape(-1, 3), F), "water"))


piece("water", _water())
piece("lane_rope", cyl((0, 0, -POOL["len"] / 2), (0, 0, POOL["len"] / 2), 0.0045, "cable", 6, False))


def _float():
    f = lambda m, z: lathe(
        [(z - 0.021, 0.012), (z - 0.0175, 0.048), (z, 0.054), (z + 0.0175, 0.048), (z + 0.021, 0.012)], m, "z", 17, 40
    )
    return f("white", -0.069) + f("accent", -0.023) + f("accent", 0.023) + f("white", 0.069)


piece("lane_float", _float(), 14)  # four discs on the rope, origin in the middle
piece(
    "floor_pool",
    slab(_oval(1.30, POOL["len"] - 0.10, 0.08), 0.020, "light", 0.005, 0.020)
    + sheet_(0.24, POOL["len"] - 0.16, "screen").at((0, 0.0214, 0)),
)
piece("floor_tile", sheet_(1.22, 0.010, "wall"), 14)  # joint between the tiles
__all__ = [
    n for n in dir() if n[0] != "_" and n not in ("lathe", "cyl", "bend", "tube", "box")
]  # the lighter building blocks stay in this file
