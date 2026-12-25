# balls, rackets and grounds of the sports. own shapes, real sizes in metres
from gym import *

TAU = 2 * np.pi
MAT.update(
    ball_orange=((0.86, 0.42, 0.14), 0.8, 0.15),
    ball_yellow=((0.98, 0.79, 0.16), 0.6, 0.3),
    ball_blue=((0.13, 0.31, 0.66), 0.6, 0.3),
    ball_lime=((0.80, 0.93, 0.22), 0.9, 0.1),
    ball_red=((0.64, 0.10, 0.12), 0.5, 0.4),
    willow=((0.86, 0.72, 0.50), 0.62, 0.25),
    strings=((0.93, 0.94, 0.96), 0.2, 0.6, 0.30),
    turf=((0.25, 0.47, 0.29), 0.9, 0.05),
    court=((0.20, 0.38, 0.62), 0.9, 0.05),
    parquet=((0.70, 0.53, 0.36), 0.8, 0.1),
    clay=((0.62, 0.36, 0.26), 0.9, 0.05),
    table=((0.10, 0.28, 0.52), 0.6, 0.2),
)


def slab_(rx, rz, m, y=0.0, h=0.012, n=48, p=4.0):
    """flat piece of ground with rounded corners, its surface at height y"""
    a = np.linspace(0, TAU, n, endpoint=False)
    c, s = np.cos(a), np.sin(a)
    r = (np.abs(c) ** p + np.abs(s) ** p) ** (-1 / p)
    ring = np.stack([rx * r * c, 0 * a, rz * r * s], 1)
    k = np.arange(n)
    j = (k + 1) % n
    top = np.vstack([ring + [0, y, 0], [[0, y, 0]]])
    side = np.vstack([ring + [0, y, 0], ring * [1.004, 1, 1.004] + [0, y - h, 0]])
    out = np.stack([c, 0 * a, s], 1)
    return Piece(
        (top, np.tile([0.0, 1, 0], (n + 1, 1)), np.stack([k, np.full(n, n), j], 1), m),
        (side, np.vstack([out, out]), np.concatenate([np.stack([k, j, k + n], 1), np.stack([j, j + n, k + n], 1)]), m),
        (top - [0, h, 0], np.tile([0.0, -1, 0], (n + 1, 1)), np.stack([k, j, np.full(n, n)], 1), m),
    )


def stripe(x0, z0, x1, z1, m="white", y=0.0015):  # line on the ground
    V = V3(x0, y, z0), V3(x0, y, z1), V3(x1, y, z1), V3(x1, y, z0)
    return Piece((np.array(V), np.tile([0.0, 1, 0], (4, 1)), np.array([[0, 1, 2], [0, 2, 3]]), m))


# ---------------------------------------------------------------- balls
def geodesic(f):
    """sphere of 20 f*f triangles; for each triangle the distance (in steps) to the nearest of the 12 corners"""
    g = (1 + 5**0.5) / 2
    P = np.array(
        [(-1, g, 0), (1, g, 0), (-1, -g, 0), (1, -g, 0), (0, -1, g), (0, 1, g)]
        + [(0, -1, -g), (0, 1, -g), (g, 0, -1), (g, 0, 1), (-g, 0, -1), (-g, 0, 1)],
        float,
    )
    e = [(a, b, c) for a in range(12) for b in range(a + 1, 12) for c in range(b + 1, 12)]
    near = lambda a, b: np.linalg.norm(P[a] - P[b]) < 2.1
    T, D = [], []
    for a, b, c in e:
        if not (near(a, b) and near(b, c) and near(a, c)):
            continue
        q = lambda i, j: P[a] + (P[b] - P[a]) * i / f + (P[c] - P[a]) * j / f
        for i in range(f):
            for j in range(f - i):
                for w in [((i, j), (i + 1, j), (i, j + 1))] + (
                    [((i + 1, j), (i + 1, j + 1), (i, j + 1))] if i + j < f - 1 else []
                ):
                    t = np.array([nrm(q(*x)) for x in w])
                    if np.cross(t[1] - t[0], t[2] - t[0]) @ t.sum(0) < 0:
                        t = t[::-1]
                    T.append(t)
                    m = np.mean(w, 0)
                    D.append(min(m[0] + m[1], f - m[0], f - m[1]))
    return np.array(T), np.array(D)


def patches(T, r, mats):  # triangles of a sphere, each with its own material; rounded shading
    out = []
    for m in dict.fromkeys(mats):
        t = T[[x == m for x in mats]]
        v = t.reshape(-1, 3)
        u, i = np.unique(np.round(v, 5), axis=0, return_inverse=True)
        out.append((u * r, u, i.reshape(-1, 3), m))
    return Piece(*out)


def seam(r, w, m, d=0.0, ax=(0, 1, 0), n=36, k=5):  # thin line around a ball, d away from its middle
    a = np.linspace(0, TAU, n, endpoint=False)
    c = np.sqrt(r * r - d * d)
    P = np.stack([c * np.cos(a), np.full(n, d), c * np.sin(a)], 1) @ look_at(ax).T
    return tube(P, w, m, k, closed=True)


_T, _D = geodesic(6)
FOOTBALL = 0.110
piece("football", patches(*(lambda t, d: (t, FOOTBALL, ["rubber" if x < 2 else "white" for x in d]))(_T, _D)))
BASKET = 0.121
piece(
    "basketball",
    patches(_T, BASKET, ["ball_orange"] * len(_T))
    + seam(BASKET, 0.0022, "rubber")
    + seam(BASKET, 0.0022, "rubber", ax=(1, 0, 0))
    + seam(BASKET, 0.0022, "rubber", 0.066, (0, 0, 1))
    + seam(BASKET, 0.0022, "rubber", -0.066, (0, 0, 1)),
)
VOLLEY = 0.105


def _volley():  # six sides with three strips each, blue in the middle
    T, M = [], []
    n = 9
    for a in range(3):
        for sg in (-1, 1):
            for i in range(n):
                for j in range(n):
                    q = []
                    for u, v in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)):
                        x = [0, 0, 0]
                        x[a] = sg
                        x[(a + 1) % 3], x[(a + 2) % 3] = np.tan(np.pi / 4 * (2 * u / n - 1)), np.tan(np.pi / 4 * (2 * v / n - 1))
                        q.append(nrm(x))
                    for t in ((q[0], q[1], q[2]), (q[0], q[2], q[3])):
                        T.append(np.array(t if sg > 0 else t[::-1]))
                        M.append("ball_blue" if i // 3 == 1 else "ball_yellow" if i // 3 == 0 else "white")
    return patches(np.array(T), VOLLEY, M)


piece("volleyball", _volley())
_t4 = geodesic(4)[0]
CRICKET, TENNIS, PINGPONG = 0.036, 0.034, 0.020
piece("cricket_ball", patches(_t4, CRICKET, ["ball_red"] * len(_t4)) + seam(CRICKET, 0.0022, "white"))
piece(
    "tennis_ball",
    patches(_t4, TENNIS, ["ball_lime"] * len(_t4)) + seam(TENNIS, 0.0014, "white", 0.012, (0.4, 1, 0.2)),
)
piece("pingpong_ball", patches(_t4, PINGPONG, ["white"] * len(_t4)))
piece(  # origin in the cork, which flies ahead (y); the feathers behind it
    "shuttlecock",
    lathe([(-0.010, 0.013), (0.005, 0.012), (0.011, 0.007), (0.013, 0)], "white", "y", 14, 60)
    + lathe([(-0.014, 0.0135), (-0.010, 0.0135)], "green", "y", 14)
    + lathe([(-0.074, 0.033), (-0.014, 0.012)], "white", "y", 16)
    + lathe([(-0.014, 0.011), (-0.074, 0.032)], "white", "y", 16),
)


# ---------------------------------------------------------------- rackets: y along the handle towards the head, z = the way the palm faces, origin = middle of the grip
def _oval(w, h, c, n=30, p=2.15):
    a = np.linspace(0, TAU, n, endpoint=False)
    r = (np.abs(np.cos(a)) ** p + np.abs(np.sin(a)) ** p) ** (-1 / p)
    return np.stack([w * r * np.cos(a), c + h * r * np.sin(a), 0 * a], 1)


def _strings(w, h, c, nx, ny, r=0.0010):
    y = _oval(w, h, c)
    pane = np.vstack([y, [[0, c, 0]]])
    n = len(y)
    k = np.arange(n)
    j = (k + 1) % n
    P = Piece(
        (pane, np.tile([0.0, 0, 1], (n + 1, 1)), np.stack([k, j, np.full(n, n)], 1), "strings"),
        (pane, np.tile([0.0, 0, -1], (n + 1, 1)), np.stack([j, k, np.full(n, n)], 1), "strings"),
    )
    for i in range(1, nx):
        x = w * (2 * i / nx - 1)
        e = h * (1 - abs(x / w) ** 2.15) ** (1 / 2.15)
        P += box(2 * r, 2 * e, 2 * r, "white", 0.0002, (x, c, 0))
    for i in range(1, ny):
        q = h * (2 * i / ny - 1)
        e = w * (1 - abs(q / h) ** 2.15) ** (1 / 2.15)
        P += box(2 * e, 2 * r, 2 * r, "white", 0.0002, (0, c + q, 0))
    return P


TENNIS_HEAD = 0.445  # from the middle of the grip to the middle of the strings
piece(
    "tennis_racket",
    tube(_oval(0.130, 0.172, TENNIS_HEAD), 0.0105, "accent", 8, closed=True)
    + _strings(0.128, 0.170, TENNIS_HEAD, 10, 12)
    + (tube([(0.010, 0.125, 0), (0.030, 0.215, 0), (0.082, 0.312, 0)], 0.0095, "accent", 8, 0.06)).both()
    + tube([(-0.074, 0.302, 0), (0, 0.268, 0), (0.074, 0.302, 0)], 0.0085, "accent", 8, 0.09)
    + tube([(0, 0.085, 0), (0, 0.140, 0)], 0.0165, "white", 10)
    + tube([(0, -0.105, 0), (0, 0.095, 0)], 0.0165, "rubber", 10)
    + tube([(0, -0.112, 0), (0, -0.098, 0)], 0.0190, "rubber", 10),
)
BADMINTON_HEAD = 0.470
piece(
    "badminton_racket",
    tube(_oval(0.098, 0.122, BADMINTON_HEAD), 0.0052, "accent", 6, closed=True)
    + _strings(0.097, 0.121, BADMINTON_HEAD, 9, 11, 0.0007)
    + tube([(0, 0.090, 0), (0, 0.350, 0)], 0.0042, "light", 8)
    + tube([(-0.020, 0.351, 0), (0.020, 0.351, 0)], 0.0050, "accent", 6)
    + tube([(0, 0.075, 0), (0, 0.108, 0)], [0.0125, 0.0070], "white", 10)
    + tube([(0, -0.085, 0), (0, 0.080, 0)], 0.0135, "rubber", 10),
)
PADDLE_HEAD = 0.128
_h = _oval(0.075, 0.079, PADDLE_HEAD, 28, 2.1)


def _sheet(P, z, t, m):  # flat shape of thickness t, its middle at z
    n = len(P)
    k = np.arange(n)
    j = (k + 1) % n
    c = P.mean(0)
    A, B = P + [0, 0, z + t / 2], P + [0, 0, z - t / 2]
    o = P - c
    o /= np.linalg.norm(o, axis=1, keepdims=True)
    return Piece(
        (np.vstack([A, [c + [0, 0, z + t / 2]]]), np.tile([0.0, 0, 1], (n + 1, 1)), np.stack([k, j, np.full(n, n)], 1), m),
        (np.vstack([B, [c + [0, 0, z - t / 2]]]), np.tile([0.0, 0, -1], (n + 1, 1)), np.stack([j, k, np.full(n, n)], 1), m),
        (np.vstack([A, B]), np.vstack([o, o]), np.concatenate([np.stack([k, k + n, j], 1), np.stack([j, k + n, j + n], 1)]), m),
    )


piece(
    "paddle",
    _sheet(_h, 0.0, 0.006, "wood")
    + _sheet(_h * [0.985, 1, 1] + [0, 0.001, 0], 0.0050, 0.004, "red")
    + _sheet(_h * [0.985, 1, 1] + [0, 0.001, 0], -0.0050, 0.004, "rubber")
    + box(0.029, 0.105, 0.022, "wood", 0.009, (0, 0.002, 0))
    + box(0.022, 0.030, 0.014, "wood", 0.004, (0, 0.058, 0)),
)

# ---------------------------------------------------------------- cricket. bat: y from the handle down to the toe, z = face; origin = middle of the upper hand
BAT = 0.80  # origin to toe


def _bat():
    y = np.r_[0.225, 0.250, 0.290, np.linspace(0.36, BAT - 0.03, 6), BAT]
    w = np.r_[0.018, 0.036, 0.052, np.full(6, 0.054), 0.045]
    d = np.r_[0.018, 0.020, 0.024, 0.027, 0.031, 0.037, 0.042, 0.040, 0.030, 0.018]
    prof = lambda w, d: np.array([(-w, 0.006), (w, 0.006), (w, -0.006), (0.40 * w, 0.006 - d * 0.62), (0, 0.006 - d), (-0.40 * w, 0.006 - d * 0.62), (-w, -0.006)])
    R = np.array([[(x, yy, z) for x, z in prof(ww, dd)] for yy, ww, dd in zip(y, w, d)])
    n = R.shape[1]
    F = []
    for i in range(len(R) - 1):
        for k in range(n):
            a, b, c, e = i * n + k, i * n + (k + 1) % n, (i + 1) * n + k, (i + 1) * n + (k + 1) % n
            F += [(a, c, b), (b, c, e)]
    for q, s in ((0, 1), (len(R) - 1, -1)):
        F += [(q * n, q * n + k, q * n + k + 1)[::s] for k in range(1, n - 1)]
    v = R.reshape(-1, 3)
    F = np.array(F)
    m = v.mean(0)
    if (np.cross(v[F[:, 1]] - v[F[:, 0]], v[F[:, 2]] - v[F[:, 0]]) * (v[F].mean(1) - m)).sum() < 0:
        F = F[:, ::-1]
    return Piece((*flat(v, F), "willow"))


piece(
    "cricket_bat",
    _bat()
    + tube([(0, -0.055, 0), (0, 0.235, 0)], 0.0165, "accent", 10)
    + tube([(0, -0.062, 0), (0, -0.048, 0)], 0.0190, "accent", 10)
    + box(0.050, 0.085, 0.0015, "accent", 0.0005, (0, 0.40, 0.0062))
    + box(0.050, 0.020, 0.0015, "ball_red", 0.0005, (0, 0.47, 0.0062)),
)
piece(
    "wicket",
    Piece(*[cyl((0, 0, z), (0, 0.711, z), 0.0175, "willow", 12) for z in (-0.095, 0, 0.095)])
    + cyl((0, 0.717, -0.107), (0, 0.717, -0.003), 0.008, "willow", 8)
    + cyl((0, 0.717, 0.003), (0, 0.717, 0.107), 0.008, "willow", 8),
)

# ---------------------------------------------------------------- table tennis: half of a table with its net, the near end at z = 0
TABLE = dict(y=0.76, w=1.525, l=1.37)


def _table():
    y, w, l = TABLE["y"], TABLE["w"], TABLE["l"]
    t = 0.022
    P = box(w, t, l, "table", 0.003, (0, y - t / 2, l / 2))
    up = y + 0.0012
    for x in (-w / 2 + 0.010, w / 2 - 0.010):
        P += stripe(x - 0.010, 0.0, x + 0.010, l, y=up)
    P += stripe(-w / 2, 0.0, w / 2, 0.020, y=up) + stripe(-0.0015, 0.02, 0.0015, l, y=up)
    P += box(w - 0.10, 0.045, 0.020, "frame", 0.004, (0, y - t - 0.022, 0.10))
    P += box(w - 0.10, 0.045, 0.020, "frame", 0.004, (0, y - t - 0.022, l - 0.10))
    for x in (-w / 2 + 0.16, w / 2 - 0.16):
        P += beam((x, 0.02, 0.20), (x, y - t, 0.20), 0.035, m="frame")
        P += beam((x, 0.02, l - 0.14), (x, y - t, l - 0.14), 0.035, m="frame")
        P += box(0.045, 0.02, 0.045, "rubber", 0.004, (x, 0.010, 0.20)) + box(0.045, 0.02, 0.045, "rubber", 0.004, (x, 0.010, l - 0.14))
    n = 0.1525  # net
    P += box(w + 0.24, 0.012, 0.004, "white", 0.001, (0, y + n - 0.006, l))
    V = np.array([(-w / 2 - 0.12, y, l), (w / 2 + 0.12, y, l), (w / 2 + 0.12, y + n - 0.012, l), (-w / 2 - 0.12, y + n - 0.012, l)])
    P += Piece((V, np.tile([0.0, 0, -1], (4, 1)), np.array([[0, 2, 1], [0, 3, 2]]), "strings"))
    P += Piece((V, np.tile([0.0, 0, 1], (4, 1)), np.array([[0, 1, 2], [0, 2, 3]]), "strings"))
    for i in range(1, 30):
        x = (w + 0.24) * (i / 30 - 0.5)
        P += box(0.0016, n - 0.012, 0.0016, "white", 0.0002, (x, y + n / 2 - 0.006, l))
    for x in (-w / 2 - 0.12, w / 2 + 0.12):
        P += beam((x, y - 0.03, l), (x, y + n, l), 0.014, m="iron")
        P += beam((x, y - 0.02, l), (x * 0.86, y - 0.02, l), 0.014, m="iron")
    return P


piece("pingpong_table", _table())

# ---------------------------------------------------------------- inline skate under the shoe. origin: ankle joint, y up, z forwards; the shoe's sole lies 'sole' below it
SKATE = dict(up=0.092, wheel=0.040)  # height the skate adds


def _skate(sole, slope):  # slope: how far (degrees) the sole points down in front
    u, r = SKATE["up"], SKATE["wheel"]
    P = box(0.070, 0.012, 0.255, "iron", 0.005, (0, -sole - 0.006, 0.045))
    P += (box(0.006, u - r - 0.004, 0.275, "accent", 0.002, (0.016, -sole - 0.012 - (u - r - 0.004) / 2, 0.045))).both()
    for i in range(4):
        z = 0.045 + (i - 1.5) * 0.082
        P += lathe([(-0.012, 0.0), (-0.012, r - 0.012), (-0.007, r - 0.002), (0, r), (0.007, r - 0.002), (0.012, r - 0.012), (0.012, 0)], "white", "x", 20, 50, (0, -sole - u + r, z))
        P += lathe([(-0.022, 0), (-0.022, 0.009), (0.022, 0.009), (0.022, 0)], "steel", "x", 10, 35, (0, -sole - u + r, z))
    for y, z, w, l in ((0.055, -0.018, 0.094, 0.115), (-0.005, 0.020, 0.090, 0.135)):  # cuff and strap
        a = np.linspace(0, TAU, 28, endpoint=False)
        R = np.stack([w / 2 * np.cos(a), 0 * a, l / 2 * np.sin(a)], 1)
        h = 0.034 if y > 0 else 0.022
        P += _band(R + [0, y, z], h, 0.007, "iron" if y > 0 else "accent")
    return P.at(R=RX(slope))


def _band(R, h, t, m):  # closed band around the leg
    n = len(R)
    c = R.mean(0)
    o = R - c
    o /= np.linalg.norm(o, axis=1, keepdims=True)
    k = np.arange(n)
    j = (k + 1) % n
    e = V3(0, h / 2, 0)
    q = lambda A, B, N: (np.vstack([A, B]), np.vstack([N, N]), np.concatenate([np.stack([k, j, k + n], 1), np.stack([j, j + n, k + n], 1)]), m)
    up = np.tile([0.0, 1, 0], (n, 1))
    I, O = R, R + o * t
    return Piece(q(O + e, O - e, o), q(I - e, I + e, -o), q(I + e, O + e, up), q(O - e, I - e, -up))


SOLES = dict(male=(0.0920, 2.3), female=(0.0575, 9.4))
for g_, s_ in SOLES.items():
    piece("skate_" + g_, _skate(*s_), 2)

# ---------------------------------------------------------------- grounds and small things
piece("ground_turf", slab_(0.95, 1.05, "turf") + stripe(-0.62, 0.40, 0.62, 0.45))
piece("ground_parquet", slab_(0.95, 0.95, "parquet") + stripe(-0.90, 0.55, 0.90, 0.60))
piece("ground_volley", slab_(0.95, 1.00, "clay") + stripe(-0.90, 0.72, 0.90, 0.77))
piece("ground_court", slab_(0.98, 1.05, "court") + stripe(-0.92, 0.62, 0.92, 0.67) + stripe(-0.025, -0.95, 0.025, 0.62))
piece("ground_badminton", slab_(0.95, 1.00, "turf") + stripe(-0.90, 0.60, 0.90, 0.64) + stripe(0.55, -0.92, 0.59, 0.92))
piece("ground_pitch", slab_(1.30, 0.62, "willow") + stripe(-0.62, -0.55, -0.585, 0.55) + stripe(0.75, -0.55, 0.785, 0.55))
piece("ground_rink", slab_(0.98, 1.20, "wall") + stripe(-0.90, -1.02, -0.87, 1.02) + stripe(0.87, -1.02, 0.90, 1.02))
piece("ground_gym", slab_(1.15, 0.72, "court") + stripe(-1.08, 0.42, 1.08, 0.46))
piece(
    "cone",
    lathe([(0, 0), (0, 0.105), (0.010, 0.105), (0.012, 0.072)], "ball_orange", "y", 24)
    + lathe([(0.012, 0.072), (0.075, 0.049)], "ball_orange", "y", 24)
    + lathe([(0.075, 0.049), (0.120, 0.033)], "white", "y", 24)
    + lathe([(0.120, 0.033), (0.185, 0.012), (0.188, 0)], "ball_orange", "y", 24),
    2,
)
