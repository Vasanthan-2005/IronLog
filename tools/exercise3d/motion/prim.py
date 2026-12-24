# building blocks for gym equipment. a Piece is a list of (vertices, normals, triangles, material); metres, y up
import numpy as np
from human import nrm, rot, RX, RY, RZ, V3

MAT = dict(  # name: (linear-looking sRGB colour, roughness, specular)
    steel=((0.74, 0.76, 0.80), 0.35, 0.8),
    iron=((0.27, 0.28, 0.31), 0.6, 0.4),
    frame=((0.36, 0.39, 0.46), 0.55, 0.35),
    light=((0.64, 0.67, 0.72), 0.5, 0.4),
    pad=((0.185, 0.19, 0.22), 0.75, 0.25),
    accent=((0.47, 0.36, 0.92), 0.55, 0.3),
    rubber=((0.165, 0.168, 0.185), 0.85, 0.15),
    cable=((0.80, 0.82, 0.86), 0.4, 0.5),
    wood=((0.64, 0.47, 0.32), 0.7, 0.2),
    white=((0.86, 0.87, 0.89), 0.6, 0.3),
    mat=((0.30, 0.33, 0.52), 0.9, 0.1),
    belt=((0.13, 0.135, 0.15), 0.9, 0.1),
    screen=((0.10, 0.22, 0.34), 0.3, 0.6),
    red=((0.80, 0.23, 0.20), 0.6, 0.3),
    green=((0.35, 0.55, 0.36), 0.8, 0.1),
    water=((0.28, 0.58, 0.82), 0.2, 0.6, 0.48),
    wall=((0.50, 0.53, 0.60), 0.9, 0.05),
    rope=((0.75, 0.68, 0.55), 0.9, 0.1),
)


class Piece:
    def __init__(s, *parts):
        s.p = [q for x in parts for q in (x.p if isinstance(x, Piece) else [x])]

    def __add__(s, o):
        return Piece(s, o)

    def at(s, pos=(0, 0, 0), R=None, k=1.0):
        R = np.eye(3) if R is None else R
        return Piece(*[(v * k @ R.T + np.asarray(pos, float), n @ R.T, t, m) for v, n, t, m in s.p])

    def mirror(s, ax=0):  # copy on the other side
        f = np.ones(3)
        f[ax] = -1
        return Piece(*[(v * f, n * f, t[:, ::-1], m) for v, n, t, m in s.p])

    def both(s, ax=0):
        return s + s.mirror(ax)

    def box(s):
        v = np.concatenate([q[0] for q in s.p])
        return v.min(0), v.max(0)

    def tris(s):
        return sum(len(q[2]) for q in s.p)


def flat(V, F):
    V = np.asarray(V, float)[np.asarray(F)]
    n = np.cross(V[:, 1] - V[:, 0], V[:, 2] - V[:, 0])
    n /= np.maximum(1e-12, np.linalg.norm(n, axis=1, keepdims=True))
    return V.reshape(-1, 3), np.repeat(n, 3, 0), np.arange(len(V) * 3).reshape(-1, 3)


def box(w, h, d, m="frame", r=0.004, c=(0, 0, 0)):
    """box with soft edges, centre c"""
    r = min(r, w * 0.49, h * 0.49, d * 0.49)
    H = np.array([w, h, d]) / 2
    V, N = [], []
    idx = {}
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                S = np.array([sx, sy, sz])
                for a in range(3):
                    p = S * (H - r)
                    p[a] = S[a] * H[a]
                    idx[(sx, sy, sz, a)] = len(V)
                    V.append(p)
                    n = np.zeros(3)
                    n[a] = S[a]
                    N.append(n)
    F = []
    V = np.array(V)
    N = np.array(N)

    def add(*q):
        for t in ((0, 1, 2), (0, 2, 3)) if len(q) == 4 else ((0, 1, 2),):
            t = [q[i] for i in t]
            nn = np.cross(V[t[1]] - V[t[0]], V[t[2]] - V[t[0]])
            F.append(t if nn @ N[t].sum(0) > 0 else t[::-1])

    for a in range(3):
        b, c_ = [i for i in range(3) if i != a]
        for s in (-1, 1):
            q = []
            for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                k = [0, 0, 0]
                k[a] = s
                k[b] = u
                k[c_] = v
                q.append(idx[(*k, a)])
            add(*q)
        for u in (-1, 1):  # edges along axis a
            for v in (-1, 1):
                k0 = [0, 0, 0]
                k1 = [0, 0, 0]
                k0[a] = -1
                k1[a] = 1
                k0[b] = k1[b] = u
                k0[c_] = k1[c_] = v
                add(idx[(*k0, b)], idx[(*k1, b)], idx[(*k1, c_)], idx[(*k0, c_)])
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                add(*[idx[(sx, sy, sz, a)] for a in range(3)])
    return Piece((V + np.asarray(c, float), N, np.array(F), m))


def beam(a, b, w=0.06, h=None, m="frame", r=0.006, up=(0, 1, 0)):
    """rectangular tube from a to b; w across, h along 'up'"""
    a, b = np.asarray(a, float), np.asarray(b, float)
    h = h or w
    z = nrm(b - a)
    u = np.asarray(up, float)
    u = u if abs(nrm(u) @ z) < 0.98 else V3(0, 0, 1)
    y = nrm(u - (u @ z) * z)
    x = np.cross(y, z)
    return box(w, h, np.linalg.norm(b - a), m, r).at((a + b) / 2, np.stack([x, y, z], 1))


def lathe(prof, m="iron", axis="x", n=28, sharp=35, c=(0, 0, 0)):
    """turned part: prof = [(position along the axis, radius), …]; edges sharper than 'sharp' degrees stay crisp"""
    p = np.asarray(prof, float)
    t = np.linspace(0, 2 * np.pi, n, endpoint=False)
    ct, st = np.cos(t), np.sin(t)
    V, N, F = [], [], []
    o = 0
    d = np.diff(p, axis=0)
    L = np.maximum(1e-12, np.linalg.norm(d, axis=1))
    sn = np.stack([-d[:, 1] / L, d[:, 0] / L], 1)
    for i in range(len(d)):
        a = sn[i - 1] if i > 0 and sn[i - 1] @ sn[i] > np.cos(np.radians(sharp)) else None
        b = sn[i + 1] if i + 1 < len(d) and sn[i + 1] @ sn[i] > np.cos(np.radians(sharp)) else None
        for q, nn in (
            (p[i], sn[i] if a is None else nrm(sn[i] + a)),
            (p[i + 1], sn[i] if b is None else nrm(sn[i] + b)),
        ):
            V.append(np.stack([np.full(n, q[0]), q[1] * ct, q[1] * st], 1))
            N.append(np.stack([np.full(n, nn[0]), nn[1] * ct, nn[1] * st], 1))
        k = np.arange(n)
        j = (k + 1) % n
        if p[i][1] > 1e-7:
            F.append(np.stack([o + k, o + j, o + n + k], 1))
        if p[i + 1][1] > 1e-7:
            F.append(np.stack([o + j, o + n + j, o + n + k], 1))
        o += 2 * n
    V, N, F = np.concatenate(V), np.concatenate(N), np.concatenate(F)
    g = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    bad = (g * N[F].sum(1)).sum(1) < 0
    F[bad] = F[bad][:, ::-1]
    Rm = {"x": np.eye(3), "y": RZ(90), "z": RY(-90)}[axis]
    return Piece((V @ Rm.T + np.asarray(c, float), N @ Rm.T, F, m))


def cyl(a, b, r, m="steel", n=16, cap=True):
    a, b = np.asarray(a, float), np.asarray(b, float)
    L = np.linalg.norm(b - a)
    e = min(r * 0.15, 0.003)
    p = [(0, 0), (0, r - e), (e, r), (L - e, r), (L, r - e), (L, 0)] if cap else [(0, r), (L, r)]
    x = nrm(b - a)
    u = nrm(np.cross(x, (0, 1, 0) if abs(x[1]) < 0.95 else (1, 0, 0)))
    return lathe(p, m, "x", n).at(a, np.stack([x, u, np.cross(x, u)], 1))


def bend(P, r=0.05, k=5):
    """round the corners of a polyline"""
    P = [np.asarray(p, float) for p in P]
    o = [P[0]]
    for i in range(1, len(P) - 1):
        a, b, c = P[i - 1], P[i], P[i + 1]
        ra = min(r, np.linalg.norm(a - b) * 0.49, np.linalg.norm(c - b) * 0.49)
        p0 = b + nrm(a - b) * ra
        p1 = b + nrm(c - b) * ra
        o += [(1 - t) ** 2 * p0 + 2 * t * (1 - t) * b + t * t * p1 for t in np.linspace(0, 1, k)]
    return np.array(o + [P[-1]])


def tube(P, r, m="steel", n=12, round_=0.05, closed=False, cap=True):
    """round tube along a polyline, corners rounded; r may be a list (one radius per point, then no rounding)"""
    var = np.ndim(r) > 0
    P = np.asarray(P, float) if (var or closed or round_ <= 0) else bend(P, round_)
    R_ = np.broadcast_to(np.asarray(r, float), (len(P),))
    T = np.gradient(P, axis=0) if not closed else np.roll(P, -1, 0) - np.roll(P, 1, 0)
    T /= np.linalg.norm(T, axis=1, keepdims=True)
    u = nrm(np.cross(T[0], (0, 1, 0) if abs(T[0][1]) < 0.9 else (1, 0, 0)))
    V, N = [], []
    a = np.linspace(0, 2 * np.pi, n, endpoint=False)
    for p, t, q in zip(P, T, R_):
        u = nrm(u - (u @ t) * t)
        v = np.cross(t, u)
        c = np.cos(a)[:, None] * u + np.sin(a)[:, None] * v
        V.append(p + c * q)
        N.append(c)
    F = []
    k = np.arange(n)
    j = (k + 1) % n
    M = len(P)
    for i in range(M if closed else M - 1):
        o, q = i * n, ((i + 1) % M) * n
        F += [np.stack([o + k, q + k, o + j], 1), np.stack([o + j, q + k, q + j], 1)]
    V, N, F = np.concatenate(V), np.concatenate(N), np.concatenate(F)
    g = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    if (g * N[F].sum(1)).sum() < 0:
        F = F[:, ::-1]
    out = [(V, N, F, m)]
    if cap and not closed:
        for e, s in ((0, -1), (M - 1, 1)):
            c = V[e * n : (e + 1) * n]
            vv = np.vstack([c, P[e][None]])
            nn = np.tile(T[e] * s, (n + 1, 1))
            f = np.stack([k, j, np.full(n, n)], 1)
            out.append((vv, nn, f if s > 0 else f[:, ::-1], m))
    return Piece(*out)


def pad(w, h, d, c=(0, 0, 0), m="pad", r=0.018, trim="accent"):
    """upholstered pad: soft edges, thin coloured seam and a carrier plate underneath (at -y)"""
    p = box(w, h * 0.82, d, m, min(r, h * 0.36), (0, h * 0.09, 0))
    q = box(w - 0.008, h * 0.10, d - 0.008, trim, 0.002, (0, -h * 0.36, 0)) if trim else Piece()
    return (p + q + box(w - 0.03, h * 0.12, d - 0.03, "iron", 0.003, (0, -h * 0.46, 0))).at(c)


def look_at(d, up=(0, 1, 0)):  # rotation whose y axis points along d
    y = nrm(d)
    u = np.asarray(up, float)
    u = u if abs(nrm(u) @ y) < 0.98 else V3(0, 0, 1)
    x = nrm(np.cross(y, u))
    return np.stack([x, y, np.cross(x, y)], 1)
