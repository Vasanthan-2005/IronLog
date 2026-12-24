# cardio demonstrations. all of them are loops; the gaits are computed once per athlete: feet roll on the ground without sliding, knees and hips follow the textbook curves
from moves import *
from gym_cardio import *

TAU = 2 * np.pi
I3 = np.eye(3)


def spline(t, y, d0=None, d1=None):
    """smooth curve (C2) through the points; d0, d1: slopes at the ends, None = free"""
    t, y = np.asarray(t, float), np.asarray(y, float)
    n = len(t)
    h = np.diff(t)
    s = np.diff(y) / h
    A = np.zeros((n, n))
    r = np.zeros(n)
    A[0, 0] = 1
    A[-1, -1] = 1
    if d0 is None:
        A[0, :2] = 2, 1
        r[0] = 3 * s[0]
    else:
        r[0] = d0
    if d1 is None:
        A[-1, -2:] = 1, 2
        r[-1] = 3 * s[-1]
    else:
        r[-1] = d1
    for i in range(1, n - 1):
        A[i, i - 1 : i + 2] = 1 / h[i - 1], 2 * (1 / h[i - 1] + 1 / h[i]), 1 / h[i]
        r[i] = 3 * (s[i - 1] / h[i - 1] + s[i] / h[i])
    m = np.linalg.solve(A, r)

    def f(x):
        x = np.asarray(x, float)
        i = np.clip(np.searchsorted(t, x, "right") - 1, 0, n - 2)
        u = (x - t[i]) / h[i]
        return (
            y[i] * (1 + 2 * u) * (1 - u) ** 2
            + m[i] * h[i] * u * (1 - u) ** 2
            + y[i + 1] * u * u * (3 - 2 * u)
            + m[i + 1] * h[i] * u * u * (u - 1)
        )

    return f


def ring(t, y):  # the same for a closed cycle of length 1
    t = list(t)
    y = [np.asarray(q, float) for q in y]
    T = np.array([q - 1 for q in t[-3:]] + t + [q + 1 for q in t[:3]])
    Y = np.array(y[-3:] + y + y[:3])
    if Y.ndim == 1:
        f = spline(T, Y)
        return lambda s: f(s % 1)
    f = [spline(T, Y[:, i]) for i in range(Y.shape[1])]
    return lambda s: np.array([q(s % 1) for q in f])


def track(*K):
    """course of a value over the loop: keys (t, value[, slope]) from t=0 to t=1. smooth everywhere; where a slope is given it is kept exactly (two such keys side by side = free flight, a parabola)"""
    K = [(q[0], np.asarray(q[1], float), q[2] if len(q) > 2 else None) for q in K]
    i = [j for j, q in enumerate(K) if q[2] is not None]
    assert i and i[0] == 0 and i[-1] == len(K) - 1, "first and last key need a slope"
    S = []
    for a, c in zip(i, i[1:]):
        t = [q[0] for q in K[a : c + 1]]
        y = np.array([np.atleast_1d(q[1]) for q in K[a : c + 1]])
        m0, m1 = (np.broadcast_to(np.atleast_1d(K[j][2]), y.shape[1:]) for j in (a, c))
        S.append((t[-1], [spline(t, y[:, j], float(m0[j]), float(m1[j])) for j in range(y.shape[1])]))
    one = K[0][1].ndim == 0

    def f(s):
        s = s % 1
        for e, q in S:
            if s <= e:
                break
        r = np.array([float(p(s)) for p in q])
        return float(r[0]) if one else r

    return f


MM = np.diag([-1.0, 1, 1])


def other(d):  # the same instruction for the other side of the body (left -> right, world coordinates)
    o = {}
    for k, v in d.items():
        if k in ("at", "thumb", "pole", "dir", "fore", "palm", "fing", "ank", "thigh"):
            v = np.asarray(v, float) * ([-1, 1, 1] if len(v) == 3 else [-1, 1])
        elif k == "Rf":
            v = MM @ v @ MM
        o[k] = v
    return o


# --- feet. the sole of the shoe in side view, measured on the model: (forward, up) from the ankle; rear part and toe part, toe joint, pitch at which the sole lies flat
SOLE = dict(
    male=dict(
        rear=(
            (-0.0717, -0.0744),
            (-0.0621, -0.0843),
            (-0.0595, -0.0853),
            (-0.0551, -0.0863),
            (-0.0338, -0.0907),
            (-0.0076, -0.0918),
            (0.1123, -0.0966),
            (0.1299, -0.0963),
            (0.1485, -0.0950),
        ),
        toe=(
            (0.1485, -0.0950),
            (0.1680, -0.0927),
            (0.1860, -0.0895),
            (0.2047, -0.0855),
            (0.2176, -0.0804),
            (0.2222, -0.0730),
        ),
        joint=(0.1512, -0.0488),
        flat=-2.25,
    ),
    female=dict(
        rear=(
            (-0.0537, -0.0387),
            (-0.0469, -0.0478),
            (-0.0426, -0.0504),
            (-0.0387, -0.0519),
            (-0.0224, -0.0571),
            (0.0915, -0.0752),
            (0.1054, -0.0766),
            (0.1148, -0.0773),
        ),
        toe=(
            (0.1148, -0.0773),
            (0.1339, -0.0770),
            (0.1473, -0.0760),
            (0.1593, -0.0746),
            (0.1698, -0.0712),
            (0.1740, -0.0652),
        ),
        joint=(0.1148, -0.0420),
        flat=-9.0,
    ),
)


def turned(P, a):
    return P[0] * np.cos(a) + P[1] * np.sin(a), P[1] * np.cos(a) - P[0] * np.sin(
        a
    )  # (forward, up) after pitching by a (toes down)


def rolled(b, th, ps):
    """a foot rolling on flat ground. th = pitch of the foot, ps = pitch of the toes against the ground (degrees, 0 = flat, + = heel up; arrays). returns height of the ankle and its forward shift by rolling"""
    S = SOLE[b.g]
    t = np.radians(np.atleast_1d(np.asarray(th, float)) + S["flat"])
    p = np.radians(np.atleast_1d(np.asarray(ps, float)))
    J = S["joint"]
    _, ry = turned(np.array(S["rear"]).T[:, :, None], t)
    jz, jy = turned(J, t)
    _, ty = turned((np.array(S["toe"]) - J).T[:, :, None], p)
    lr, lt = ry.min(0), jy + ty.min(0)
    h = -np.minimum(lr, lt)
    q = h + jy
    return (
        h,
        np.r_[
            0.0,
            np.cumsum(
                np.where(
                    lr[1:] <= lt[1:], (h[1:] + h[:-1]) / 2 * np.diff(t), (q[1:] + q[:-1]) / 2 * np.diff(p) - np.diff(jz)
                )
            ),
        ],
    )


# --- walking and running
N = 240  # fine steps per cycle


def leg_angles(
    b, H, A
):  # thigh and knee angle (deg) from the hip joint H and the ankle A (arrays of points); thigh against the vertical, forwards positive
    v = A - H
    d = np.minimum(np.linalg.norm(v, axis=-1), b.leg * 0.9992)
    k = np.arccos(np.clip((d * d - b.T1**2 - b.T2**2) / (2 * b.T1 * b.T2), -1, 1))
    return np.degrees(
        np.arctan2(v[..., 2], -v[..., 1]) + np.arctan2(b.T2 * np.sin(k), b.T1 + b.T2 * np.cos(k))
    ), np.degrees(k)


def leg_point(b, H, al, k, x):  # the reverse: ankle for thigh and knee angle; x = sideways position of the ankle
    a, k = np.radians(al), np.radians(k)
    d2 = b.T1**2 + b.T2**2 + 2 * b.T1 * b.T2 * np.cos(k)
    psi = a - np.arctan2(b.T2 * np.sin(k), b.T1 + b.T2 * np.cos(k))
    r = np.sqrt(d2 - (x - H[..., 0]) ** 2)
    return np.stack([x, H[..., 1] - r * np.cos(psi), H[..., 2] + r * np.sin(psi)], -1)


CACHE = {}


def gait(b, g):
    """tables of one cycle of the LEFT leg, starting with its ground contact; the right leg is half a cycle later. lengths of g in leg lengths, times in cycles, angles in degrees:
    stride, duty (share of ground contact), land (ankle in front of the hip at contact), width, foot/toes = pitch of the foot / bend of the toes on the ground, knee = bend wanted in stance (sets the height of the pelvis), swing_* = key points of the free leg
    """
    key = (b.g, g["name"])
    if key in CACHE:
        return CACHE[key]
    f = np.arange(N) / N
    D = g["duty"]
    l = b.leg
    a = g["advance"] if "advance" in g else g["stride"] * l
    gm = g.get("slope", 0.0)
    ri = g.get("rise", 0.0)
    P = lambda t, A, q: A * np.cos(TAU * (t - q))
    iv = lambda q: spline(*zip(*q))
    rd = np.radians
    sway = P(f, g["sway"] * l, g.get("sway_at", 0.30))
    roll = P(f, *g["roll"])
    yaw = P(f, *g["yaw"])
    pit = g["lean"] + P(2 * f, g.get("nod", 0.0), 0.1)
    surge = P(2 * f, g.get("surge", 0.0) * l, g.get("surge_at", 0.0))
    hj = np.array([RY(y) @ RX(p) @ RZ(r) for y, p, r in zip(yaw, pit, roll)]) @ V3(
        b.hw, 0, 0
    )  # the pelvis sways over the standing leg, drops on the free side, turns with the leading leg
    M = 121
    s = np.linspace(0, D, M)
    th = iv(g["foot"])(s)
    ps = th - iv(g["toes"])(s)
    h, rz = rolled(b, th, ps)
    yw = rd(g.get("out", 6.0) - 4)
    As = np.stack(
        [g["width"] * l + (rz - rz[M // 2]) * np.sin(yw), h, g["land"] * l - a * s + rz * np.cos(yw)], 1
    ) @ RX(-gm).T - s[:, None] * V3(0, ri, 0)
    at = lambda q, t: np.stack(
        [np.interp(t % 1, np.r_[f, 1], np.r_[c, c[:1]]) for c in np.moveaxis(q.reshape(N, -1), 1, 0)], -1
    )
    # height of the pelvis: what the bend of the standing knee asks for, falling freely in the air, never higher than the leg reaches; two or three waves
    kn = iv(g["knee"])(s)
    dd = np.sqrt(b.T1**2 + b.T2**2 + 2 * b.T1 * b.T2 * np.cos(rd(kn)))
    hs = at(hj, s) + np.stack([at(sway, s)[:, 0], 0 * s, at(surge, s)[:, 0]], 1)
    up = (
        lambda r: As[:, 1]
        + np.sqrt(np.maximum(0.01, r**2 - (As[:, 0] - hs[:, 0]) ** 2 - (As[:, 2] - hs[:, 2]) ** 2))
        - hs[:, 1]
    )
    w = np.interp(s / D, (0, 0.12, 0.7, 0.92, 1), g.get("weigh", (0.35, 1, 1, 0.12, 0.0)))
    K = g.get("waves", 2)
    B = lambda t: np.stack(
        [np.ones_like(t)] + [q(2 * TAU * k * t) for k in range(1, K + 1) for q in (np.cos, np.sin)], 1
    )
    eq = [B(s) * w[:, None]]
    rh = [up(dd) * w]
    if D < 0.5:
        t = np.linspace(D + 0.01, 0.5, 20)
        c = g.get("fly", 0.6) / (2 * TAU) ** 2
        eq.append(
            np.stack(
                [0 * t]
                + [-((2 * TAU * k) ** 2) * q(2 * TAU * k * t) for k in range(1, K + 1) for q in (np.cos, np.sin)],
                1,
            )
            * c
        )
        rh.append(np.full(len(t), -9.81 * g["T"] ** 2) * c)
    eq.append(np.diag([0.0] + [g.get("calm", 0.6) * k * k for k in range(1, K + 1) for _ in (0, 1)]))
    rh.append(np.zeros(1 + 2 * K))
    top = up(b.leg * 0.9988)
    for _ in range(12):
        co = np.linalg.lstsq(np.concatenate(eq), np.concatenate(rh), rcond=None)[0]
        bad = B(s) @ co > top
        if not bad.any():
            break
        eq.append(B(s)[bad] * 3.0)
        rh.append((top[bad] - 0.0005) * 3.0)
    H = lambda t: at(hj, t) + np.stack([at(sway, t)[:, 0], B(np.asarray(t, float)) @ co, at(surge, t)[:, 0]], 1)
    al, k = leg_angles(b, H(s), As)
    pf = th - gm - (k - al)
    slope = lambda q, i: (q[i + 1] - q[i]) / (s[1] - s[0])
    sw = {}
    # swing: thigh, knee and ankle angles through their key points, joined to the stance at both ends
    for n_, q in (("thigh", al), ("knee", k), ("ankle", pf)):
        kk = g["swing_" + n_]
        m0, m1 = g.get("match_" + n_, (1.0, 1.0))
        sw[n_] = spline(
            [D] + [p[0] for p in kk] + [1.0],
            [q[-1]] + [p[1] for p in kk] + [q[0]],
            slope(q, M - 2) * m0,
            slope(q, 0) * m1,
        )
    u = f[f >= D]
    v = (u - D) / (1 - D)
    al2, k2, pf2 = sw["thigh"](u), np.maximum(sw["knee"](u), 4.0), sw["ankle"](u)
    xs = As[-1, 0] + (As[0, 0] - As[-1, 0]) * smooth(v) + g.get("clear", 0.03) * l * np.sin(np.pi * v) ** 2
    Aw = leg_point(b, H(u), al2, k2, xs)
    th2 = k2 - al2 + pf2 + gm
    tb = iv([(D, th[-1] - ps[-1])] + list(g["swing_toes"]) + [(1.0, th[0] - ps[0])])(u)
    hw = -rolled(b, th2, th2 - tb)[0]
    c = (Aw @ RX(gm).T)[:, 1] + hw
    need = g.get("lift", 0.014) * b.k * np.clip(np.minimum(v / 0.16, (1 - v) / 0.10), 0, 1)
    e = np.maximum(0, need - c) * (ri == 0)
    q = np.hanning(9)
    e = np.maximum(e, np.convolve(np.pad(e, 4), q / q.sum(), "valid") * 1.15) * np.clip(
        np.minimum(v / 0.05, (1 - v) / 0.05), 0, 1
    )
    Aw = Aw + e[:, None] * (RX(-gm) @ V3(0, 1, 0))
    al2, k2 = leg_angles(b, H(u), Aw)  # the free foot clears the ground
    st = f < D
    ip = lambda q: np.interp(f[st], s, q)
    G = dict(
        f=f,
        T=g["T"],
        A=np.concatenate([np.stack([ip(As[:, j]) for j in range(3)], 1), Aw]),
        foot=np.r_[ip(th), th2],
        bend=np.r_[ip(th - ps), tb],
        hip=np.stack([sway, B(f) @ co, surge], 1),
        pel=np.stack([pit, roll, yaw], 1),
        thigh=np.r_[ip(al), al2],
        knee=np.r_[ip(k), k2],
        ankle=np.r_[ip(pf), th2 - gm - (k2 - al2)],
        a=a,
        slope=gm,
    )
    CACHE[key] = G = refine(b, g, G) if g.get("fine", True) else G
    return G


def humps(x, a, b, n, ends):  # n cubic B-splines on [a,b]; ends=False: all of them zero at a and b, with free slope
    h = (b - a) / (n - 1 if ends else n + 1)
    B = lambda c: (lambda u: np.where(u < 1, 2 / 3 - u * u + u**3 / 2, np.where(u < 2, (2 - u) ** 3 / 6, 0)))(
        np.abs((x - c) / h)
    )
    P = np.stack([B(a + h * (i + (0 if ends else 1))) for i in range(n)], 1)
    if not ends:
        P[:, 0] -= B(a - h)
        P[:, -1] -= B(b + h)
    return P


def refine(b, g, G, wj=0.5):
    """joins stance and swing without corners: small changes of the pelvis path, the rolling of the foot and the free leg, so that thigh, knee and ankle follow smooth curves (least jerk) through the key values. the contact with the ground stays exact. Levenberg-Marquardt"""
    f = G["f"]
    D = g["duty"]
    st = f < D
    s = f[st]
    v = f[~st]
    nd = len(s)
    u = (v - D) / (1 - D)
    gm = G["slope"]
    T = g["T"]
    ri = g.get("rise", 0.0)
    W = N**-0.5 * 4
    Rm, Rg = RX(-gm).T, RX(gm).T
    d3 = lambda q: (np.roll(q, -2) - 3 * np.roll(q, -1) + 3 * q - np.roll(q, 1)) * N**3
    hj = np.array([RY(y) @ RX(p) @ RZ(r) for p, r, y in G["pel"]]) @ V3(b.hw, 0, 0)
    A0 = G["A"]
    x0 = A0[:, 0]
    th0 = G["foot"][st]
    bd0 = G["bend"][st]
    mid = nd // 2
    h0, z0 = rolled(b, th0, th0 - bd0)
    z0 = z0 - z0[mid]
    through = lambda *K: ring(*zip(*[q for k in K for q in k]))
    full = lambda q: np.array([float(q(x)) for x in f])
    seen = lambda c: [(q, float(np.interp(q, f, c))) for q in np.linspace(0.04, D - 0.05, 5)]
    C_ = [
        through(seen(G["thigh"]), g["swing_thigh"]),
        through(g["knee"], g["swing_knee"]),
        through(seen(G["ankle"]), g["swing_ankle"]),
    ]
    ref = [full(q) for q in C_]
    refD = [float(q(D)) for q in C_]
    bend = full(through(g["toes"], g["swing_toes"]))
    flat = (np.abs(th0) < 0.6) & (s > 0.02) & (s < D - 0.1)
    bend[:nd] = np.where(flat, 0, bend[:nd])
    nh, nf, ns, nz = 7, 9, 9, 4
    rb = lambda n: (lambda u: np.where(u < 1, 2 / 3 - u * u + u**3 / 2, np.where(u < 2, (2 - u) ** 3 / 6, 0)))(
        np.abs((f[:, None] - np.arange(n) * 0.5 / n + 0.25) % 0.5 - 0.25) / (0.5 / n)
    )
    PH, PZ = rb(nh), rb(nz)
    PF = humps(s, 0, D, nf, True)
    PS = humps(v, D, 1.0, ns, False)
    win = np.clip(np.abs(th0) / 4.0, 0, 1)
    win = win * win * (3 - 2 * win)
    j1, j2, j3 = nh + nf, nh + nf + 3 * ns, nh + nf + 3 * ns + nz
    sg = np.stack([np.where(st, 7.0, 2.5), np.where(st, 2.0, 2.5), np.where(st, 8.0, 4.0)])
    need = g.get("lift", 0.014) * b.k * np.clip(np.minimum(u / 0.16, (1 - u) / 0.10), 0, 1)
    fly = ((f % 0.5) >= D) * 1.0
    reg = np.r_[np.full(j2, 0.03), np.full(nz, g.get("hold", 1.0)), 0.2]

    def curves(p):
        hip = G["hip"].copy()
        hip[:, 1] += PH @ p[:nh] * 0.01
        hip[:, 2] += PZ @ p[j2:j3] * 0.01
        H = hj + hip
        dt = PF @ p[nh:j1] * win
        th = th0 + dt
        bd = bend[:nd] + np.where(th0 > 0, dt * 0.55, 0.0)
        h, z = rolled(b, th, th - bd)
        A = A0[st] + np.stack([0 * h, h - h0, z - z[mid] - z0 + p[-1] * 0.01], 1) @ Rm
        al, k = leg_angles(b, H[st], A)
        q = p[j1:j2].reshape(3, ns)
        o = [
            np.r_[
                c, r[nd:] + (c[-1] + (c[-1] - c[-2]) * (D - s[-1]) * N - e) * (1 - u) + (c[0] - r[0]) * u + PS @ y * 3.0
            ]
            for c, r, e, y in zip((al, k, th - gm - (k - al)), ref, refD, q)
        ]
        o[1] = np.maximum(o[1], 3.0)
        th2 = o[1][nd:] - o[0][nd:] + o[2][nd:] + gm
        return (
            o,
            np.r_[th, th2],
            np.r_[bd, bend[nd:] + (bd[-1] - bend[nd - 1]) * (1 - np.clip(u / 0.5, 0, 1)) ** 3],
            np.concatenate([A, leg_point(b, H[~st], o[0][nd:], o[1][nd:], x0[~st])]),
            hip,
        )

    def res(p):
        q, th, bd, A, hip = curves(p)
        y = hip[:, 1]
        r = [x for c, k, J, e in zip(q, ref, (6e4, 1.5e5, 1.2e5), sg) for x in ((c - k) / e, d3(c) / J * wj)] + [
            d3(th) / 1.5e5 * wj * 0.7,
            d3(y) / 70.0 * wj * g.get("soft", 1.0),
            d3(hip[:, 2]) / 70.0 * wj,
            ((np.roll(y, -1) - 2 * y + np.roll(y, 1)) * N * N / (9.81 * T * T) + 1) * fly * 0.6,
        ]
        r += [
            np.maximum(0, need - (A[~st] @ Rg)[:, 1] + rolled(b, th[nd:], th[nd:] - bd[nd:])[0]) * (ri == 0) / 0.002,
            np.maximum(0, np.linalg.norm(A[st] - (hj + hip)[st], axis=1) / b.leg - 0.9975) / 0.0005,
        ]
        return np.r_[np.concatenate(r) * W, p * reg]

    p = np.zeros(j3 + 1)
    r = res(p)
    mu = 1e-2
    slow = 0
    for _ in range(60):
        J = np.stack([(res(p + e) - res(p - e)) / 0.04 for e in np.eye(len(p)) * 0.02], 1)
        JJ = J.T @ J
        for _ in range(14):
            dp = -np.linalg.solve(JJ + mu * np.diag(np.diag(JJ) + 1e-6), J.T @ r)
            r2 = res(p + dp)
            if r2 @ r2 < r @ r:
                break
            mu *= 4
        else:
            break
        slow = slow + 1 if r @ r - r2 @ r2 < 5e-3 * (r @ r) else 0
        p, r, mu = p + dp, r2, max(mu * 0.15, 1e-6)
        if slow > 1:
            break
    q, th, bd, A, hip = curves(p)
    return dict(G, A=A, foot=th, bend=bd, hip=hip, thigh=q[0], knee=q[1], ankle=q[2], ref=ref, change=p, cost=r @ r)


def look(G, n, s):
    q = G[n]
    t = (s % 1) * N
    i = int(t) % N
    u = t - int(t)
    return q[i] * (1 - u) + q[(i + 1) % N] * u  # value of a table at phase s


LOOSE = (
    44,
    62,
    34,
    ((0.05, 0.62, 0.75), (-0.25, 0.80, 0.50), (-0.45, 0.85, 0.20)),
)  # hand of a runner: half closed, thumb on the fingers


def swing_arm(q, mid, amp, bend, more=0.0, dip=0.0, out=0.18, inn=0.2, inn2=0.0, hand="relaxed", **k):
    """arm swinging in the direction of travel; q = phase of its own cycle (0 far back, .5 in front); mid, amp: upper arm, bend, more, dip: elbow"""
    c = np.cos(TAU * q)
    al = mid - amp * c
    fx = bend - more * c + dip * np.cos(2 * TAU * q)
    a, e = np.radians(al), np.radians(al + fx)
    i = inn - inn2 * c
    return dict(
        dir=(out, -np.cos(a), np.sin(a)),
        flex=fx,
        fore=(-i, np.sin(a), np.cos(a)),
        thumb=(-0.22 - i * 0.4, np.sin(e), np.cos(e)),
        hand=hand,
        **k
    )


def stride(b, g, s, y=0.0, arms=True, z=0.0):
    """whole body at phase s of the gait g on ground of height y (slope about the point below the hips)"""
    G = gait(b, g)
    F = SOLE[b.g]["flat"]
    q = {}
    for side, t in (("L", s), ("R", s + 0.5)):
        d = dict(
            ank=look(G, "A", t) + [0, y, z],
            Rf=RY(g.get("out", 6.0) - 4) @ RX(look(G, "foot", t) + F - G["slope"]),
            toe=-look(G, "bend", t) - F,
            pole=(g.get("knees", 0.06), 0.0, 1.0),
        )
        q[side + "L"] = d if side == "L" else other(d)
        if arms:
            d = swing_arm(t, **g["arms"])
            q[side] = d if side == "L" else other(d)
    p = look(G, "pel", s)
    q.update(
        hip=look(G, "hip", s) + [0, y, z],
        pel=tuple(p),
        spine=(
            g.get("up", 0.0),
            -p[1] * 0.85 + g.get("side", 0.0) * np.cos(TAU * (s - 0.3)),
            g["turn"] * np.cos(TAU * s) - p[2],
        ),
        gaze=g.get("gaze", (0, -0.06, 1)),
        gazek=0.9,
    )
    return q


WALK = dict(
    name="walk",
    T=1.10,
    stride=1.60,
    duty=0.612,
    land=0.312,
    width=0.050,
    sway=0.020,
    roll=(3.5, 0.16),
    yaw=(-4.5, 0.0),
    lean=2.0,
    out=7.0,
    clear=0.012,
    calm=0.2,
    weigh=(2.0, 1.0, 1.0, 0.5, 0.4),
    foot=((0, -20), (0.035, -12), (0.075, -2), (0.11, 0), (0.30, 0), (0.39, 5), (0.50, 27), (0.56, 45), (0.612, 62)),
    toes=((0, -4), (0.08, 0), (0.30, 0), (0.42, 5), (0.52, 26), (0.612, 34)),
    knee=((0, 6), (0.05, 12), (0.13, 17), (0.22, 11), (0.32, 5), (0.42, 5), (0.50, 12), (0.56, 24), (0.612, 38)),
    swing_thigh=((0.70, 8), (0.80, 23), (0.88, 26), (0.95, 24)),
    swing_knee=((0.72, 63), (0.80, 53), (0.90, 15), (0.95, 5)),
    swing_ankle=((0.72, 4), (0.82, -5), (0.92, -1)),
    swing_toes=((0.70, 10), (0.85, -4)),
    match_knee=(1.0, 0.5),
    turn=5.0,
    arms=dict(mid=-5.0, amp=18.0, bend=20.0, more=7.0, out=0.17, inn=0.22, inn2=0.10),
)
RUN = dict(
    name="run",
    T=0.74,
    stride=2.50,
    duty=0.35,
    land=0.24,
    width=0.030,
    sway=0.006,
    roll=(4.0, 0.14),
    yaw=(-5.0, 0.95),
    lean=7.0,
    out=6.0,
    clear=0.035,
    waves=3,
    fly=0.5,
    calm=0.15,
    weigh=(3.0, 1.0, 0.8, 0.4, 0.2),
    foot=((0, -10), (0.028, -4), (0.055, 0), (0.152, 0), (0.207, 7), (0.263, 27), (0.313, 47), (0.35, 61)),
    toes=((0, -3), (0.055, 0), (0.152, 0), (0.226, 9), (0.286, 28), (0.35, 34)),
    knee=((0, 17), (0.046, 29), (0.104, 40), (0.158, 43), (0.235, 34), (0.295, 23), (0.345, 18)),
    swing_thigh=((0.392, -24), (0.455, -10), (0.581, 22), (0.706, 41), (0.811, 44), (0.916, 33)),
    swing_knee=((0.392, 28), (0.476, 66), (0.602, 101), (0.748, 76), (0.895, 24), (0.958, 12)),
    swing_ankle=((0.392, 24), (0.455, 12), (0.581, 3), (0.79, -4), (0.916, -4)),
    swing_toes=((0.476, 8), (0.79, -4)),
    match_thigh=(1.0, -1.0),
    match_knee=(0.2, 0.0),
    turn=8.0,
    arms=dict(mid=-14.0, amp=30.0, bend=94.0, more=3.0, dip=6.0, out=0.20, inn=0.18, inn2=0.14, hand=LOOSE),
)
JOG = dict(
    name="jog",
    T=0.78,
    stride=1.96,
    duty=0.42,
    land=0.205,
    width=0.036,
    sway=0.010,
    roll=(3.5, 0.15),
    yaw=(-3.5, 0.96),
    lean=5.0,
    out=6.0,
    clear=0.032,
    waves=3,
    fly=0.5,
    calm=0.15,
    weigh=(3.0, 1.0, 0.8, 0.4, 0.2),
    foot=((0, -9), (0.035, -4), (0.07, 0), (0.185, 0), (0.25, 6), (0.315, 24), (0.375, 43), (0.42, 56)),
    toes=((0, -3), (0.07, 0), (0.185, 0), (0.27, 8), (0.345, 26), (0.42, 32)),
    knee=((0, 16), (0.05, 25), (0.12, 35), (0.19, 38), (0.28, 31), (0.355, 22), (0.42, 20)),
    swing_thigh=((0.46, -19), (0.53, -6), (0.64, 17), (0.75, 31), (0.84, 33), (0.93, 26)),
    swing_knee=((0.46, 29), (0.54, 59), (0.645, 82), (0.77, 62), (0.90, 22), (0.96, 12)),
    swing_ankle=((0.46, 20), (0.53, 9), (0.63, 1), (0.80, -5), (0.92, -4)),
    swing_toes=((0.53, 8), (0.80, -4)),
    match_thigh=(1.0, -1.0),
    match_knee=(0.3, 0.0),
    turn=6.0,
    arms=dict(mid=-11.0, amp=21.0, bend=90.0, more=3.0, dip=5.0, out=0.19, inn=0.20, inn2=0.12, hand=LOOSE),
)
SLOPE = 8.0
INCLINE = dict(
    name="incline",
    T=1.15,
    stride=1.38,
    duty=0.63,
    land=0.345,
    slope=SLOPE,
    width=0.050,
    sway=0.022,
    roll=(3.5, 0.16),
    yaw=(-4.0, 0.0),
    lean=8.0,
    out=7.0,
    clear=0.012,
    calm=0.2,
    weigh=(2.0, 1.0, 1.0, 0.5, 0.4),
    foot=((0, -12), (0.035, -7), (0.075, -1), (0.11, 0), (0.32, 0), (0.41, 6), (0.51, 27), (0.575, 45), (0.63, 60)),
    toes=((0, -3), (0.08, 0), (0.32, 0), (0.44, 6), (0.53, 26), (0.63, 34)),
    knee=((0, 21), (0.05, 24), (0.13, 25), (0.22, 17), (0.34, 8), (0.43, 7), (0.51, 13), (0.57, 24), (0.63, 38)),
    swing_thigh=((0.715, 15), (0.81, 33), (0.88, 37), (0.955, 34.5)),
    swing_knee=((0.73, 67), (0.81, 64), (0.90, 34), (0.955, 22)),
    swing_ankle=((0.73, 3), (0.83, -6), (0.93, -3)),
    swing_toes=((0.71, 10), (0.85, -4)),
    match_knee=(1.0, 0.5),
    turn=5.0,
    up=2.0,
    arms=dict(mid=-4.0, amp=22.0, bend=32.0, more=8.0, out=0.17, inn=0.22, inn2=0.10),
)
HILL = 11.0
HIKE = dict(
    name="hike",
    T=1.35,
    stride=1.24,
    duty=0.64,
    land=0.36,
    slope=HILL,
    width=0.060,
    sway=0.024,
    roll=(3.5, 0.16),
    yaw=(-4.0, 0.0),
    lean=12.0,
    out=9.0,
    clear=0.016,
    calm=0.3,
    weigh=(2.0, 1.0, 1.0, 0.5, 0.4),
    lift=0.024,
    foot=((0, -7), (0.035, -4), (0.075, 0), (0.11, 0), (0.34, 0), (0.43, 6), (0.52, 25), (0.585, 42), (0.64, 57)),
    toes=((0, -3), (0.08, 0), (0.34, 0), (0.45, 6), (0.545, 25), (0.64, 33)),
    knee=((0, 32), (0.05, 35), (0.13, 34), (0.22, 25), (0.34, 13), (0.44, 9), (0.52, 14), (0.58, 24), (0.64, 38)),
    swing_thigh=((0.725, 20), (0.82, 41), (0.89, 45), (0.96, 40.5)),
    swing_knee=((0.735, 72), (0.82, 77), (0.91, 48), (0.96, 35)),
    swing_ankle=((0.735, 2), (0.83, -7), (0.93, -3)),
    swing_toes=((0.72, 10), (0.86, -4)),
    match_knee=(1.0, 0.5),
    turn=5.0,
    up=3.0,
    gaze=(0, -0.10, 1),
)


# --- things that travel: n marks with the distance a/m between them move by a per loop, so that the loop closes; visible on the first 'vis' metres
def travel(a, s, m, vis):
    p = a / m
    n = int(np.ceil((vis + 0.16) / p))
    return [(i * p + s * a) % (n * p) for i in range(n)]


def treadmill(a, s, m, inc=0.0):
    """belt that has run a*s metres; the deck is raised by inc degrees about its rear end"""
    o = V3(0, TM["y"], TM["back"])
    R = RX(-inc)
    r = 0.0416
    h = 0.0016
    L = TM["len"] + 0.10
    q = []  # the marks run h above the belt
    for u in travel(a, s, m, L + np.pi * r + 0.06):
        if u <= L:
            p, t = V3(0, h, L - u), 0.0
        elif u <= L + np.pi * r:
            t = (u - L) / r
            p = V3(0, h - r + r * np.cos(t), -r * np.sin(t))
            t = np.degrees(t)
        else:
            p, t = V3(0, h - 2 * r, u - L - np.pi * r), 180.0
        k = 1.0 if u < L + np.pi * r + 0.06 else 0.001
        q.append((o + R @ p, R @ RX(-t), k))
    return {"tm_base": (V3(0, 0, 0), I3), "tm_deck": (o, R), "tm_mark": q}


def deck(z=0.0, inc=0.0):
    return TM["y"] + (z - TM["back"]) * np.tan(np.radians(inc))  # height of the belt at z


def scroll(a, s, m, L=PATH["len"], end=0.09, fade=0.26, off=0.0):
    """marks travelling backwards over a strip of length L: [(z, scale)]; a mark that leaves at the rear comes back in front with size zero"""
    p = a / m
    n = int(np.ceil((L + 2.2 * a / 24) / p))
    W = n * p
    o = []
    h = L / 2 - end
    for i in range(n):
        z = W / 2 - (((i + off) * p + s * a) % W)
        o.append((clamp(z, -h, h), max(0.001, smooth(clamp((h - abs(z)) / fade)))))
    return o


def park(a, s):
    """path with marks after a*s metres; a = metres per loop"""
    y = PATH["y"]
    dash = [
        (V3(0, y + 0.0012, z), I3, (1, 1, q)) for z, q in scroll(a, s, max(2, round(a / 0.80)), end=0.04, fade=0.30)
    ]
    V = lambda n, x, r, k, off: [(V3(x, 0.013, z), RY(r), q * k) for z, q in scroll(a, s, n, off=off)]
    m = 1 if a < 2.6 else 2
    return {
        "path": (V3(0, 0, 0), I3),
        "path_dash": dash,
        "grass_a": V(m, 0.415, 0, 1.0, 0.15) + V(m, -0.41, 170, 0.9, 0.62),
        "grass_b": V(m, -0.42, 20, 1.0, 0.12) + V(m, 0.43, 200, 1.05, 0.68),
    }


@move(
    145,
    "Treadmill Run",
    thumb=(0.42, 0.92),
    cam=75,
    pitch=6,
    cyc=RUN["T"],
    n=32,
    labels=(
        (0.0, "Land under the hips"),
        (0.18, "Push off"),
        (0.37, "Drive the knee"),
        (0.5, "Land under the hips"),
        (0.68, "Push off"),
        (0.87, "Drive the knee"),
    ),
)
def _(b, s):
    p = stride(b, RUN, s, deck())
    return p, treadmill(gait(b, RUN)["a"], s, 6)


@move(
    "treadmill_walk",
    "Treadmill Walking",
    cam=75,
    pitch=6,
    cyc=WALK["T"],
    n=32,
    labels=((0.0, "Heel strike"), (0.25, "Roll over the foot"), (0.5, "Heel strike"), (0.75, "Roll over the foot")),
)
def _(b, s):
    p = stride(b, WALK, s, deck())
    return p, treadmill(gait(b, WALK)["a"], s, 4)


@move(
    147,
    "Outdoor Run",
    thumb=(0.42, 0.92),
    cam=65,
    pitch=8,
    cyc=RUN["T"],
    n=32,
    labels=(
        (0.0, "Land under the hips"),
        (0.18, "Push off"),
        (0.37, "Drive the knee"),
        (0.5, "Land under the hips"),
        (0.68, "Push off"),
        (0.87, "Drive the knee"),
    ),
)
def _(b, s):
    return stride(b, RUN, s, PATH["y"]), park(gait(b, RUN)["a"], s)


@move(
    231,
    "Walking",
    cam=65,
    pitch=8,
    cyc=WALK["T"],
    n=32,
    labels=((0.0, "Heel strike"), (0.25, "Roll over the foot"), (0.5, "Heel strike"), (0.75, "Roll over the foot")),
)
def _(b, s):
    return stride(b, WALK, s, PATH["y"]), park(gait(b, WALK)["a"], s)


@move(
    232,
    "Jogging",
    thumb=(0.42, 0.92),
    cam=65,
    pitch=8,
    cyc=JOG["T"],
    n=32,
    labels=((0.0, "Land softly"), (0.2, "Easy push off"), (0.5, "Land softly"), (0.7, "Easy push off")),
)
def _(b, s):
    return stride(b, JOG, s, PATH["y"]), park(gait(b, JOG)["a"], s)


@move(
    146,
    "Incline Treadmill Walk",
    cam=75,
    pitch=6,
    cyc=INCLINE["T"],
    n=32,
    labels=(
        (0.0, "Heel strike, lean in slightly"),
        (0.25, "Push through the heel"),
        (0.5, "Heel strike, lean in slightly"),
        (0.75, "Push through the heel"),
    ),
)
def _(b, s):
    p = stride(b, INCLINE, s, deck(0.0, SLOPE))
    return p, treadmill(gait(b, INCLINE)["a"], s, 4, SLOPE)


# --- hiking: diagonal pole technique, the left pole works with the right foot; the tip stays where it was planted
def slope_y(z):
    return TRAIL["y"] + z * np.tan(np.radians(TRAIL["slope"]))


POLE = 1.09  # middle of the grip to the tip (times b.k): elbow at a right angle when the pole is planted uphill


def poling(b, a):
    """tables over the cycle of one pole (0 = planted): hand (z, y) and lean of the pole in degrees (grip in front of the tip)"""
    key = (b.g, "pole")
    if key not in CACHE:
        k = b.k
        L = POLE * k
        D = 0.52
        hz = ring(
            (0, 0.12, 0.26, 0.40, 0.52, 0.64, 0.78, 0.91),
            [q * k for q in (0.390, 0.355, 0.250, 0.135, 0.070, 0.095, 0.225, 0.360)],
        )
        t = np.linspace(0, D, 60)
        z = np.array([hz(q) for q in t])
        tz = 0.210 * k - a * t
        be = np.arcsin(np.clip((z - tz) / L, -1, 1))
        y = slope_y(tz) + L * np.cos(be)
        sl = lambda q, i: (q[i + 1] - q[i]) / (t[1] - t[0])
        u = np.linspace(D, 1, 60)
        r = np.degrees(be)
        bs = spline(
            (D, 0.65, 0.79, 0.91, 1),
            (r[-1], r[-1] + 4.0, r[-1] + 1.0, r[-1] * 0.55 + r[0] * 0.45, r[0]),
            sl(r, -2),
            sl(r, 0),
        )
        ys = spline(
            (D, 0.66, 0.83, 1), (y[-1], y[-1] + 0.030 * k, y[-1] * 0.40 + y[0] * 0.60, y[0]), sl(y, -2), sl(y, 0)
        )
        CACHE[key] = (
            hz,
            lambda q: float(np.interp(q % 1, np.r_[t, u[1:]], np.r_[y, ys(u[1:])])),
            lambda q: float(np.interp(q % 1, np.r_[t, u[1:]], np.r_[r, bs(u[1:])])),
            L,
        )
    return CACHE[key]


def loosen(b, p, free=28.0, k=0.5, most=13.0):
    """the grip gives way a little when the forearm comes in line with the pole: the hand turns against the pole instead of bending the wrist further"""
    o = b.solve(p)
    for q in "LR":
        d = nrm(p[q]["thumb"])
        f = nrm(o["wrist" + q] - o["elbow" + q])
        e = np.degrees(np.arcsin(-(f @ d)))
        w = min(most, max(0.0, e - free) * k)
        if w > 0:
            p[q]["thumb"] = rot(np.cross(d, nrm(d - (d @ f) * f)), w) @ d
    return p


@move(
    "hiking",
    "Hiking",
    cam=62,
    pitch=8,
    cyc=HIKE["T"],
    n=36,
    labels=(
        (0.0, "Whole foot on the ground"),
        (0.2, "Push up through the heel"),
        (0.5, "Whole foot on the ground"),
        (0.7, "Push up through the heel"),
    ),
)
def _(b, s):
    G = gait(b, HIKE)
    a = G["a"]
    k = b.k
    p = stride(b, HIKE, s, TRAIL["y"], False)
    hz, hy, be, L = poling(b, a)
    pr = {"trail": (V3(0, 0, 0), I3)}
    gr, lo = [], []
    t11 = np.radians(HILL)
    for q, t in ((1, s - 0.52), (-1, s - 0.02)):
        h = V3(0.300 * k, hy(t), hz(t))
        w = np.radians(be(t))
        d = nrm(V3(-0.040, np.cos(w), np.sin(w)))
        tip = h - d * L
        R = frame(d, (0, 0, 1))[:, [1, 0, 2]] * [1, 1, -1]
        R = np.stack([nrm(np.cross(d, (0, 0, 1))), d, nrm(np.cross(nrm(np.cross(d, (0, 0, 1))), d))], 1)
        ar = dict(at=h, thumb=d, r=0.0165, pole=(0.42, -1, -0.55))
        p["L" if q > 0 else "R"] = ar if q > 0 else other(ar)
        f = (lambda v: v) if q > 0 else mir
        M = R if q > 0 else MM @ R @ MM
        gr.append((f(h), M))
        lo.append((f(tip), M))
    loosen(b, p)
    pr.update(pole_grip=gr, pole_low=lo)
    on = lambda z, x=0.0, y=0.0: V3(x, slope_y(z) + y, z)
    c = np.cos(t11)
    A = a * c
    P = PATH["len"] / 2
    hz0 = 0.34 * b.leg * c - 0.175 * k  # the logs lie between the footprints

    def marks(n, z0, end, fade):
        p_ = A / n
        m = int(np.ceil((2 * P + 0.2) / p_))
        W = m * p_
        return [
            (clamp(z, -P + end, P - end), max(0.001, smooth(clamp((P - end - abs(z)) / fade))))
            for z in (((z0 + i * p_ - s * A + W / 2) % W) - W / 2 for i in range(m))
        ]

    Rs = RX(-HILL)
    pr["trail_log"] = [
        (on(z, 0, -0.020 * q - 0.036 * (1 - q)), Rs, 1.0 if q > 0.02 else 0.001) for z, q in marks(2, hz0, 0.10, 0.16)
    ]
    pr["grass_a"] = [(on(z, 0.485), Rs @ RY(r), q) for r, (z, q) in enumerate(marks(1, 0.30, 0.09, 0.24))] + [
        (on(z, -0.480), Rs @ RY(170 + r), 0.9 * q) for r, (z, q) in enumerate(marks(1, -0.35, 0.09, 0.24))
    ]
    pr["grass_b"] = [(on(z, -0.475), Rs @ RY(20 + r), q) for r, (z, q) in enumerate(marks(1, 0.05, 0.09, 0.24))] + [
        (on(z, 0.475), Rs @ RY(200 + r), 1.05 * q) for r, (z, q) in enumerate(marks(1, -0.20, 0.09, 0.24))
    ]
    zp = -0.056 if b.g == "male" else -0.090
    pr["backpack"] = lambda o: (o["chest"][1] + o["chest"][0] @ V3(0, 0.0, zp), o["chest"][0], k)
    pr["straps_" + b.g] = lambda o: (o["chest"][1], o["chest"][0])
    return p, pr


# --- feet on plates, pedals, steps
def planted(b, P, lift=0.0, tilt=0.0, yaw=6.0, x=None):
    """left foot standing with the ball on the point P of a surface that rises forwards by 'tilt' degrees; heel lifted by 'lift' (the toes stay on the surface). returns the leg instruction"""
    S = SOLE[b.g]
    F = np.radians(S["flat"])
    h = rolled(b, 0.0, 0.0)[0][0]
    j = h + turned(S["joint"], F)[1]
    Rs = RX(-tilt)
    Rf = Rs @ RY(yaw - 4) @ RX(S["flat"] + lift)
    A = np.asarray(P, float) + Rs @ V3(0, j, 0) - Rf @ V3(b.ball[0], S["joint"][1], S["joint"][0])
    return dict(ank=A, Rf=Rf, toe=-lift - S["flat"], pole=(0.06, 0, 1))


def reach_leg(b, k):
    return np.sqrt(
        b.T1**2 + b.T2**2 + 2 * b.T1 * b.T2 * np.cos(np.radians(k))
    )  # hip to ankle with the knee bent by k degrees


SIT = dict(
    male=(0.043, 0.074), female=(0.052, 0.087)
)  # hip joint above the seat with the hips fully bent / open (soft tissue gives way a little)


def window(s, *k):
    return float(phase(s, *k))


@move(
    148,
    "Rowing Ergometer",
    thumb=(0.0, 0.39),
    cam=78,
    pitch=8,
    cyc=2.8,
    n=40,
    labels=(
        (0.0, "Catch: shins upright"),
        (0.06, "Push with the legs"),
        (0.22, "Lean back, pull the arms"),
        (0.40, "Arms, trunk, then knees"),
        (0.62, "Slide forward slowly"),
    ),
)
def _(b, s):
    k = b.k
    L = window(s, (0, 0), (0.28, 1), (0.60, 1), (1, 0))
    B = window(s, (0, 0), (0.09, 0), (0.34, 1), (0.47, 1), (0.67, 0), (1, 0))
    A = window(s, (0, 0), (0.20, 0), (0.37, 1), (0.40, 1), (0.54, 0), (1, 0))
    hy = RW["seat"] + mix(*SIT[b.g], L**4 * (0.6 + 0.4 * B))
    leg = planted(b, (RW["x"], RW["ball"][1], RW["ball"][0]), lift=22 * (1 - L) ** 2, tilt=RW["pitch"])
    a = leg["ank"]
    z = lambda q: a[2] - np.sqrt(reach_leg(b, q) ** 2 - (a[1] - hy) ** 2 - (a[0] - b.hw) ** 2)
    hz = mix(z(128 if b.g == "male" else 126), z(7), L)
    leg["pole"] = (0.10 + (0.35 if b.g == "male" else 0.10) * (1 - L) ** 0.6, 1, 0.25)
    p = dict(
        hip=(0, hy, hz), pel=(mix(7, -20, B),), spine=(mix(23, 3, B) + 4 * A,), legs=leg, gaze=(0, -0.03, 1), gazek=0.85
    )
    x = 0.170 * k
    S, _o = shoulders(b, p, dir=(0, 0, 1), fore=(0, 1, 0))
    y = (
        mix(0.625 * k**0.3, hy + 0.262 * k, A)
        + 0.018 * np.sin(np.pi * window(s, (0, 0), (0.40, 0), (0.52, 1), (0.70, 1), (1, 0))) * -1
    )
    r = (b.L1 + b.L2 + b.hl * 0.82) * 0.985
    g0 = S[2] + np.sqrt(r * r - (x - S[0]) ** 2 - (y - S[1]) ** 2)
    if A < 1:
        hold = dict(thumb=(-1, 0, 0.154), r=0.0165, pole=(0.45, -1, -0.1))
        g0 += taut(b, lambda q: dict(p, arms=dict(hold, at=(x, y, g0 + q))), 10)
    R = RX(p["pel"][0] + p["spine"][0] * 0.6)
    body = hz + (R @ V3(0, 0.262 * k, b.front_chest))[2] + 0.030
    gz = mix(g0, body, A)
    c = V3(0, y, gz + 0.0145 * x / 0.17)
    p["arms"] = dict(at=(x, y, gz), thumb=(-1, 0, 0.154), r=0.0165, pole=mix((0.45, -1, -0.1), (0.55, -0.35, -1), A))
    fl = 360 * (3 * s + 0.10 * np.sin(TAU * (s - 0.22)))
    foot = V3(0, RW["ball"][1], RW["ball"][0])
    Rp = RX(-RW["pitch"])
    heel = foot + Rp @ V3(0, 0, -SOLE[b.g]["joint"][0] + (0.015 if b.g == "male" else 0.012))
    st = [(foot + V3(q * RW["x"], 0, 0) + Rp @ V3(0, -0.004, -0.012 * k), Rp, (1, 0.080 * k, 1)) for q in (1, -1)]
    return p, {
        "erg_frame": (V3(0, 0, 0), I3),
        "erg_seat": (V3(0, RW["seat"], hz), I3),
        "erg_handle": (c, I3),
        "erg_fly": (V3(0, RW["axle"][1], RW["axle"][0]), RX(fl)),
        "erg_heel": (heel, Rp),
        "erg_strap": st,
        "cable": line((0, RW["port"][1], RW["port"][0] - 0.01), c + V3(0, 0, 0.05)),
    }


# --- cycling
def on_pedal(b, axle, pitch):
    return planted(
        b, np.asarray(axle, float) + RX(pitch) @ V3(0, 0.0115, 0), 0.0, -pitch, yaw=5.0
    )  # foot with the ball over the axle, the pedal turns with the shoe


def pedalling(b, bb, s, hip=None, knee=30.0, lean=77.0, ankle=(17.0, 11.0)):
    """crank angle 360*s (0 = left pedal on top, moving forwards). the hip joint sits on a line of 'lean' degrees through the axle at the distance that leaves 'knee' degrees of bend at the lowest point"""
    B = V3(0, bb[1], bb[0])
    pt = lambda t, x: B + V3(x, CRANK * np.cos(TAU * t), CRANK * np.sin(TAU * t))
    pi = lambda t: ankle[0] - ankle[1] * np.sin(TAU * t)
    foot = lambda t: on_pedal(b, pt(t, PED), pi(t))
    if hip is None:
        d = V3(0, np.sin(lean * D2R), -np.cos(lean * D2R))
        f = [foot(t)["ank"] for t in np.arange(0.40, 0.62, 0.02)]
        a, c = 0.4 * b.leg, 1.3 * b.leg
        for _ in range(40):
            m = (a + c) / 2
            a, c = (
                (m, c)
                if max(np.linalg.norm(q - (B + d * m + [b.hw, 0, 0])) for q in f) < reach_leg(b, knee)
                else (a, m)
            )
        hip = B + d * a
    L, R = foot(s), foot(s + 0.5)
    L["pole"] = R["pole"] = (0.02, 0.35, 1)
    return (
        hip,
        dict(LL=L, RL=other(R)),
        {"pedal": [(pt(s, PED), RX(pi(s))), (pt(s + 0.5, -PED), RX(pi(s + 0.5)))]},
        [
            (pt(t, q * PED) + RX(pi(t)) @ V3(0, 0.010, 0.012 * b.k), RX(pi(t)), (1, 0.066 * b.k + 0.004, 1))
            for t, q in ((s, 1), (s + 0.5, -1))
        ],
    )


def spin(b):  # settings of the bike for the rider, computed once
    key = (b.g, "spin")
    if key not in CACHE:
        hip, *_ = pedalling(b, SP["bb"], 0.0)
        p = dict(hip=hip, pel=(24,), spine=(16,))
        S, _o = shoulders(b, p, dir=(0, -0.7, 0.7), fore=(0, 1, 1))
        r = (b.L1 + b.L2 + b.hl * 0.82) * 0.945
        x = 0.245
        d = V3(0, -0.80, 0.60)
        q = np.sqrt(r * r - (x - S[0]) ** 2)
        CACHE[key] = (hip, S * [0, 1, 1] + nrm(d) * q)
    return CACHE[key]


@move(
    149,
    "Stationary Spin Bike",
    cam=72,
    pitch=8,
    cyc=1.0,
    n=32,
    labels=((0.0, "Left: push down"), (0.25, "Even pressure"), (0.5, "Right: push down"), (0.75, "Even pressure")),
)
def _(b, s):
    hip, hand = spin(b)
    w = np.sin(TAU * s)
    _h, legs, pr, st = pedalling(b, SP["bb"], s, hip)
    p = dict(
        hip=hip + [-0.006 * w, 0, 0],
        pel=(24, 1.2 * w, 1.0 * np.cos(TAU * s)),
        spine=(16, -1.2 * w, -1.0 * np.cos(TAU * s)),
        gaze=(0, -0.12, 1),
        gazek=0.85,
        **legs,
        arms=dict(at=hand + [0.245, 0, 0], thumb=(0, 0.03, 1), r=0.0155, pole=(0.55, -1, -0.25))
    )
    sad = hip + V3(0, -0.066, -0.045)
    B = V3(0, SP["bb"][1], SP["bb"][0])
    d = V3(0, np.sin(SP["seat"] * D2R), -np.cos(SP["seat"] * D2R))
    top = B + d * ((sad[1] - 0.075 - B[1]) / d[1])
    o = hand - V3(0, 0.042, 0.06)
    fr = V3(0, SP["bar"][1] - 0.10, SP["bar"][0] - 0.012)
    e = nrm(V3(0, 0.50, 0.06))
    up = fr + e * ((o[1] - 0.030 - fr[1]) / e[1])
    return p, {
        "spin_frame": (V3(0, 0, 0), I3),
        "spin_seat": (sad, I3),
        "spin_post": [line(B + d * 0.30, top), line(fr, up)],
        "spin_bar": (o, I3),
        "spin_fly": (V3(0, SP["fly"][1], SP["fly"][0]), RX(360 * 3 * s)),
        "spin_crank": (B, RX(360 * s)),
        **pr,
        "pedal_strap": st,
    }


GEAR = 2  # turns of the wheels per turn of the crank


def road(b):  # settings of the road bike for the rider: hip joint, trunk, hands on the hoods, spacers and stem
    key = (b.g, "road")
    if key not in CACHE:
        y0 = PATH["y"]
        bb = (RB["bb"][0], RB["bb"][1] + y0)
        big = b.g == "male"
        hip, *_ = pedalling(b, bb, 0.0, lean=77.5 if big else 79.5)
        pel, sp, d = ((35,), (17,), V3(0, -0.84, 0.54)) if big else ((35,), (17,), V3(0, -0.68, 0.73))
        p = dict(hip=hip, pel=pel, spine=sp)
        S, _o = shoulders(b, p, dir=(0, -0.7, 0.7), fore=(0, 1, 1))
        r = (b.L1 + b.L2 + b.hl * 0.82) * 0.95
        hand = S * [0, 1, 1] + nrm(d) * np.sqrt(r * r - (HOOD[0] - S[0]) ** 2)
        CACHE[key] = (bb, hip, pel[0], sp[0], hand)
    return CACHE[key]


@move(
    224,
    "Outdoor Cycling",
    cam=78,
    pitch=6,
    cyc=1.0,
    n=36,
    labels=(
        (0.0, "Left: push down"),
        (0.25, "Smooth round stroke"),
        (0.5, "Right: push down"),
        (0.75, "Smooth round stroke"),
    ),
)
def _(b, s):
    bb, hip, pe, sp, hand = road(b)
    y0 = V3(0, PATH["y"], 0)
    w = np.sin(TAU * s)
    _h, legs, pr, _st = pedalling(b, bb, s, hip)
    p = dict(
        hip=hip + [-0.005 * w, 0, 0],
        pel=(pe, 1.0 * w, 0.8 * np.cos(TAU * s)),
        spine=(sp, -1.0 * w, -0.8 * np.cos(TAU * s)),
        gaze=(0, -0.10, 1),
        gazek=0.9,
        **legs,
        arms=dict(at=hand + [HOOD[0], 0, 0], thumb=(-0.06, 0.86, 0.50), r=0.018, pole=(0.55, -1, -0.25))
    )
    sad = hip + V3(0, -0.066, -0.050)
    B = V3(0, bb[1], bb[0])
    d = V3(0, np.sin(RB["seat"] * D2R), -np.cos(RB["seat"] * D2R))
    top = B + d * ((sad[1] - 0.050 - B[1]) / d[1])
    o = hand - V3(0, HOOD[1], HOOD[2])
    h1, h0 = (V3(0, y, z) + y0 for z, y in RB["head"])
    ax = nrm(h1 - h0)
    q = h1 + ax * max(0.026, ((o - h1) @ ax) - 0.030)
    a = TAU * s * GEAR
    tb = lambda u, v, r: (lambda l: (l[0], l[1], (r, l[2][1], r)))(line(u, v))
    return p, {
        **park(TAU * RB["R"] * GEAR, s),
        "bike_frame": (y0, I3),
        "bike_wheel": [(V3(0, y, z) + y0, RX(np.degrees(a))) for z, y in (RB["rear"], RB["front"])],
        "bike_crank": (B, RX(360 * s)),
        **pr,
        "bike_saddle": (sad, I3),
        "bike_bar": (o, I3),
        "bike_tube": [tb(B + d * (RB["st"] - 0.05), top, 0.0140), tb(h1, q + ax * 0.018, 0.0185), tb(q, o, 0.0155)],
    }


# --- elliptical trainer
def elliptic(
    t,
):  # crank angle 360*t (0 = pin on top, moving forwards) -> pin, lower end of the arm, tilt of the bar, swing of the arm (degrees, + = lower end forwards)
    c, o = np.array(EL["crank"]), np.array(EL["pivot"])
    p = c + EL["r"] * np.array([np.sin(TAU * t), np.cos(TAU * t)])
    v = o - p
    d = np.linalg.norm(v)
    a = (EL["link"] ** 2 - EL["low"] ** 2 + d * d) / (2 * d)
    h = np.sqrt(EL["link"] ** 2 - a * a)
    u = v / d
    q = p + u * a + np.array([u[1], -u[0]]) * h
    w = q - p
    return p, q, np.degrees(np.arctan2(w[1], w[0])), np.degrees(np.arctan2(q[0] - o[0], o[1] - q[1]))


def grip(y):
    return V3(EL["arm"], y, np.interp(y, (0.285, 0.43, 0.62), (-0.290, -0.262, -0.222)))


@move(
    152,
    "Elliptical Trainer",
    thumb=(0.25, 0.75),
    cam=72,
    pitch=7,
    cyc=1.35,
    n=32,
    labels=(
        (0.0, "Stride forward"),
        (0.25, "Press down and back"),
        (0.5, "Stride forward"),
        (0.75, "Press down and back"),
    ),
)
def _(b, s):
    def foot(t):
        p, q, ti, sw = elliptic(t)
        R = RX(-ti)
        lift = 11 * max(0, np.sin(TAU * (t - 0.60))) ** 2
        P = V3(EL["x"], p[1], p[0]) + R @ V3(0, EL["top"], EL["ped"] + 0.075 * b.k)
        return planted(b, P, lift, ti, yaw=5.0)

    key = (b.g, "elliptic")
    if key not in CACHE:
        f = [foot(t)["ank"] for t in np.arange(0, 1, 0.02)]
        a, c = 0.5 * b.leg, 2.0 * b.leg
        for _ in range(40):
            m = (a + c) / 2
            a, c = (m, c) if max(np.linalg.norm(q - V3(b.hw, m, 0.0)) for q in f) < reach_leg(b, 13.0) else (a, m)
        CACHE[key] = a
    hy = CACHE[key]
    ph = TAU * s
    p = dict(
        hip=(0.010 * b.k * np.cos(ph - 1.2), hy - 0.008 * b.k + 0.008 * b.k * np.cos(2 * ph + 0.6), 0.0),
        pel=(5, 2.0 * np.cos(ph - 1.2), 3.5 * np.sin(ph) * -1),
        spine=(1, -1.6 * np.cos(ph - 1.2), 8.0 * np.sin(ph)),
        gaze=(0, -0.05, 1),
        gazek=0.9,
    )
    L, R = foot(s), foot(s + 0.5)
    p.update(LL=L, RL=other(R))
    pr = {"el_base": (V3(0, 0, 0), I3), "el_crank": (V3(0, EL["crank"][1], EL["crank"][0]), RX(360 * s)), "el_link": []}
    g = grip(0.47 if b.g == "male" else 0.335)
    o = V3(0, EL["pivot"][1], EL["pivot"][0])
    ax = nrm(grip(0.50) - grip(0.36))
    for t, q, side, n in ((s, 1, "L", "el_arm_l"), (s + 0.5, -1, "R", "el_arm_r")):
        P, Q, ti, sw = elliptic(t)
        pr["el_link"].append((V3(q * EL["x"], P[1], P[0]), RX(-ti)))
        A = RX(-sw)
        pr[n] = (o, A)
        d = dict(at=o + A @ g, thumb=A @ ax, r=0.017, pole=(0.55, -1, -0.35))
        p[side] = d if q > 0 else other(d)
    return p, pr


# --- stair climber: every foot takes every second step; two steps run down per loop
def stairs(b):
    big = b.g == "male"
    return dict(
        name="stairs",
        T=1.5,
        advance=2 * SC["depth"],
        rise=2 * SC["rise"],
        duty=0.62,
        land=0.225,
        width=0.085,
        sway=0.024,
        roll=(2.5, 0.14),
        yaw=(-3.5, 0.02),
        lean=9.0,
        out=6.0,
        clear=0.010,
        calm=0.5,
        weigh=(1.0, 1.0, 1.0, 1.0, 0.6),
        foot=((0, 5), (0.05, 1), (0.10, 0), (0.24, 0), (0.38, 1), (0.50, 10), (0.62, 40)),
        toes=((0, 0), (0.10, 0), (0.24, 0), (0.38, 1), (0.50, 10), (0.62, 34)),
        knee=((0, 73), (0.08, 69), (0.20, 52), (0.35, 30), (0.50, 14), (0.62, 14)),
        swing_thigh=((0.72, 32), (0.83, 56), (0.92, 58)) if big else ((0.72, 38), (0.83, 65), (0.92, 66)),
        swing_knee=((0.72, 76), (0.82, 97), (0.92, 84)) if big else ((0.72, 82), (0.82, 106), (0.92, 93)),
        swing_ankle=((0.70, 8), (0.82, -4), (0.93, -3)),
        swing_toes=((0.72, 8), (0.86, -2)),
        turn=3.0,
        up=2.0,
        gaze=(0, -0.12, 1),
    )


@move(
    151,
    "Stair Climber",
    thumb=(0.38, 0.88),
    cam=68,
    pitch=7,
    cyc=1.5,
    n=36,
    labels=(
        (0.0, "Place the whole foot"),
        (0.2, "Drive through the heel"),
        (0.5, "Place the whole foot"),
        (0.7, "Drive through the heel"),
    ),
)
def _(b, s):
    zl, yl = SC["land"]
    g = stairs(b)
    dz = zl + (0.005 if b.g == "male" else 0.034) - g["land"] * b.leg
    p = stride(b, g, s, yl, False, dz)
    u0, u1 = -2.85, 2.60
    n = 6
    st = []
    for k in range(n):
        u = (k - 2 * s - u0) % n + u0
        h = yl + u * SC["rise"]
        on = u < u1
        u = min(u, u1)
        st.append(
            (
                V3(0, h if on else yl + u1 * SC["rise"], zl + u * SC["depth"]),
                I3,
                (1, max(0.05, min(1.0, (h - 0.012) / SC["rise"])), 1) if on else 0.001,
            )
        )
    z = 0.32 if b.g == "male" else 0.29
    for q, sd in ((1, "L"), (-1, "R")):
        d = dict(
            at=(0.350, rail(z), z),
            thumb=nrm((0, rail(z + 0.05) - rail(z - 0.05), 0.1)),
            r=0.0185,
            pole=(0.70, -1, -0.35),
        )
        p[sd] = d if q > 0 else other(d)
    return p, {"sc_base": (V3(0, 0, 0), I3), "sc_step": st}


_rail = bend([(0.80, 1.50), (0.62, 1.500), (0.24, 1.400), (-0.30, 1.180), (-0.42, 1.080), (-0.52, 0.62)], 0.12)[:, :]


def rail(z):
    q = _rail[::-1]
    return float(np.interp(z, q[:, 0], q[:, 1]))  # height of the handrail at z


# --- jump rope: one turn of the rope per hop; the rope passes under the feet in the middle of the flight
@move(
    153,
    "Jump Rope",
    thumb=(0.25, 0.75),
    cam=28,
    pitch=6,
    cyc=0.54,
    n=28,
    labels=(
        (0.0, "Land softly on the balls of the feet"),
        (0.30, "Push off from the ankles"),
        (0.60, "The rope passes under the feet"),
    ),
)
def _(b, s):
    k = b.k
    D, T = 0.56, 0.54
    tf = (1 - D) * T
    F = SOLE[b.g]["flat"]
    hz = -0.004 * k
    r0 = reach_leg(b, 17.0)
    if s < D:
        u = s / D
        up = -9.81 * tf / 2 * D * T / 6 * (1 - abs(2 * u - 1) ** 3)
        q = np.sin(np.pi * u) ** 1.2
        air = 0.0
    else:
        u = (s - D) / (1 - D)
        up = 9.81 * tf * tf / 2 * u * (1 - u)
        q = 0.0
        air = np.sin(np.pi * u) ** 2
    lift = mix(31, 14, q) + 7 * air
    bend = lift - 12 * air
    A0 = planted(b, (0.082 * k, 0, 0.045 * k), 31.0, yaw=9.0)["ank"]
    hy = A0[1] + np.sqrt(r0 * r0 - (A0[0] - b.hw) ** 2 - (A0[2] - hz) ** 2) + up
    if s < D:
        leg = planted(b, (0.082 * k, 0, 0.045 * k), lift, yaw=9.0)
    else:
        leg = dict(ank=A0 + [0, up + 0.012 * k * air, -0.012 * k * air], Rf=RY(5) @ RX(F + lift), toe=-bend - F)
    leg["pole"] = (0.14, 0, 1)
    p = dict(hip=(0, hy, hz), pel=(4,), spine=(1,), gaze=(0, -0.04, 1), legs=leg)
    y0 = b.hip + 0.075 * k
    al = 180 + 360 * (s - (1 + D) / 2)
    c = 0.026 * k
    ph = np.radians(al + 45)
    hand = V3(0.365 * k, y0 + up * 0.62 + c * np.cos(ph), 0.185 * k + c * np.sin(ph))
    th = nrm((1, -0.16, 0.10))
    p["arms"] = dict(at=hand, thumb=th, r=0.0125, pole=(0.02, -0.45, -1))
    e = hand + th * 0.105
    r = y0 - 0.034
    H = lambda v: align((1, 0, 0), (0, 1, 0), v, (0, 1, 0))
    return p, {
        "skip_rope": (V3(0, e[1], e[2]), RX(al), (e[0] / 0.5, r, r)),
        "skip_handle": [(hand, H(th)), (mir(hand), H(mir(th)))],
    }


# --- swimming, front crawl: prone at the surface, swimming towards +z. phase t of an arm: 0 = the hand enters, .30 catch, .50 under the shoulder, .70 leaves the water at the thigh, then recovery with a high elbow
_T = (0, 0.07, 0.16, 0.25, 0.34, 0.42, 0.50, 0.57, 0.64, 0.69, 0.74, 0.81, 0.88, 0.94)
CRAWL = dict(
    hand=ring(
        _T,
        [
            (-0.02, -0.02, 0.95),
            (-0.02, -0.10, 1.10),
            (0.00, -0.17, 1.175),
            (0.03, -0.27, 1.155),
            (0.08, -0.55, 0.98),
            (0.06, -0.84, 0.58),
            (-0.04, -0.95, 0.06),
            (-0.08, -0.86, -0.42),
            (0.03, -0.55, -0.84),
            (0.12, -0.18, -0.975),
            (0.24, 0.13, -0.84),
            (0.42, 0.24, -0.30),
            (0.42, 0.26, 0.22),
            (0.20, 0.19, 0.66),
        ],
    ),  # palm: outwards from the shoulder, height above the surface, forwards from the shoulder (arm lengths)
    elbow=ring(
        (0, 0.16, 0.30, 0.43, 0.55, 0.66, 0.74, 0.85, 0.94),
        [
            (0.55, 1, -0.1),
            (0.7, 0.7, -0.2),
            (1, 0.75, 0.1),
            (1, 0.55, 0.1),
            (1, 0.6, -0.1),
            (0.7, 0.8, -0.3),
            (0.5, 1, -0.1),
            (0.5, 1, 0),
            (0.5, 1, 0),
        ],
    ),
    palm=ring(
        (0, 0.16, 0.28, 0.40, 0.52, 0.62, 0.69, 0.75, 0.83, 0.91),
        [
            (0.15, -1, -0.25),
            (0.05, -1, 0),
            (0.05, -0.85, -0.5),
            (0, -0.15, -1),
            (0, 0.1, -1),
            (-0.1, 0.35, -1),
            (-0.55, 0.5, -0.6),
            (-0.9, 0.1, -0.35),
            (-0.5, -0.1, -0.9),
            (-0.1, -0.6, -0.8),
        ],
    ),
)


def crawl(b, s):
    k = b.k
    A = b.L1 + b.L2 + 0.55 * b.hl
    ws = POOL["y"]
    c = lambda q, n=1: np.cos(TAU * n * (s - q))
    rh, tw = 25 * c(0.85), 13 * c(0.87)
    Gp = RZ(rh) @ RX(87)
    hip = V3(0.006 * k * c(0.6), ws - 0.090 * k + 0.006 * k * c(0.1, 2), -0.05 * k)
    S0 = hip + RX(87) @ V3(0, b.v_sh[1], b.v_sh[2])
    br = float(phase(s, (0, 0), (0.50, 0), (0.68, 1), (0.80, 1), (0.96, 0), (1, 0)))
    fi = np.radians(96 * br)
    p = dict(hip=hip, pelR=Gp, spine=(-5, 0, tw), gaze=(np.sin(fi), -np.cos(fi), 0.16 * (1 - br)), pony=(0, 0.25, -1))
    for q, t in ((1, s), (-1, s + 0.5)):
        h = CRAWL["hand"](t)
        at = V3(b.sw + h[0] * A, 0, S0[2] + h[2] * A)
        at[1] = ws + h[1] * A
        ar = dict(at=at, palm=CRAWL["palm"](t), fing=(0, -0.3, 1), pole=CRAWL["elbow"](t), hand="flat")
        p["L" if q > 0 else "R"] = ar if q > 0 else other(ar)
        w = TAU * 3 * t
        th = np.radians(6.5 + 7.5 * np.cos(w))
        kn = 11 + 9 * np.cos(w + np.radians(100))
        d = Gp @ V3(0.02, -np.cos(th), np.sin(th))
        lg = dict(thigh=d, flex=kn, pole=Gp @ V3(0, np.sin(th), np.cos(th)), point=52 - 8 * np.cos(w + 0.8), toe=6)
        if q < 0:
            d = Gp @ V3(-0.02, -np.cos(th), np.sin(th))
            lg["thigh"] = d
        p["LL" if q > 0 else "RL"] = lg
    for _ in range(3):  # hands in line with the forearms, palms as wished
        o = b.solve(p)
        for q in "LR":
            f = nrm(o["wrist" + q] - o["elbow" + q])
            n = np.asarray(CRAWL["palm"](s if q == "L" else s + 0.5), float) * (1 if q == "L" else [-1, 1, 1])
            n = n - (n @ f) * f
            p[q]["palm"] = nrm(n)
            p[q]["fing"] = f
    return p


@move(
    "swimming",
    "Swimming",
    thumb=(0.38, 0.88),
    cam=72,
    pitch=14,
    cyc=2.1,
    n=40,
    labels=(
        (0.0, "Reach forward"),
        (0.28, "Catch with a high elbow"),
        (0.45, "Pull under the body"),
        (0.66, "Turn the head to breathe"),
        (0.82, "Relaxed recovery"),
    ),
)
def _(b, s):
    a = 1.84 * b.k
    ws = POOL["y"]
    L = POOL["len"]
    p = crawl(b, s)
    fl = [(V3(POOL["lane"], ws + 0.012, z), I3, q) for z, q in scroll(a, s, 4, L, 0.10, 0.20)]
    mk = [(V3(0, 0.0228, z), I3, (1, 1, q)) for z, q in scroll(a, s, 6, L - 0.16, 0.03, 0.12)]
    return p, {
        "water": (V3(0, ws, 0), I3, (1, 1, 1)),
        "lane_rope": (V3(POOL["lane"], ws + 0.012, 0), I3),
        "lane_float": fl,
        "floor_pool": (V3(0, 0, 0), I3),
        "floor_tile": mk,
    }


# --- exercises on the spot
def tiptoe(b, x, z, lift, yaw=8.0):
    return planted(b, (x, 0, z), lift, yaw=yaw)  # left foot on the ball at (x,z), heel raised by 'lift' degrees


def hop(
    b, T, t0, t1, y0, y1
):  # free flight between the phases t0 and t1 of a loop of T seconds from height y0 to y1: keys for track()
    d = (t1 - t0) * T
    v = (y1 - y0) / d + 9.81 * d / 2
    return (t0, y0, v * T), (t1, y1, (v - 9.81 * d) * T)


@move(
    233,
    "Jumping Jacks",
    cam=14,
    pitch=6,
    cyc=1.15,
    n=32,
    labels=(
        (0.0, "Soft knees, arms down"),
        (0.18, "Jump the feet apart"),
        (0.5, "Land softly, arms overhead"),
        (0.68, "Jump the feet together"),
    ),
)
def _(b, s):
    key = (b.g, "jack")
    if key not in CACHE:
        k = b.k
        T = 1.15
        xa, xb = 0.085 * k, 0.400 * k
        z = 0.035 * k
        hz = -0.012 * k
        Y = lambda x, lift, kn, q: tiptoe(b, x, z, lift, q)["ank"][1] + np.sqrt(
            reach_leg(b, kn) ** 2
            - (tiptoe(b, x, z, lift, q)["ank"][0] - b.hw) ** 2
            - (tiptoe(b, x, z, lift, q)["ank"][2] - hz) ** 2
        )
        ta, tb = 0.14, 0.36
        o1, l1 = Y(xa, 34, 9, 7.0), Y(xb, 27, 15, 18.0)
        o2, l2 = Y(xb, 34, 9, 18.0), Y(xa, 27, 15, 7.0)
        a, c = hop(b, T, ta, tb, o1, l1)
        d, e = hop(b, T, 0.5 + ta, 0.5 + tb, o2, l2)
        lo1, lo2 = (min(p, q) - 0.088 * k for p, q in ((o1, l2), (o2, l1)))
        CACHE[key] = (track((0, lo1, 0.0), a, c, (0.5, lo2, 0.0), d, e, (1, lo1, 0.0)), xa, xb, z, hz, ta, tb)
    hy, xa, xb, z, hz, ta, tb = CACHE[key]
    k = b.k
    h = (s % 0.5) * 2
    first = s < 0.5
    x0, x1 = (xa, xb) if first else (xb, xa)
    y0, y1 = (7.0, 18.0) if first else (18.0, 7.0)
    y = hy(s)
    u = (h - 2 * ta) / (2 * (tb - ta))
    if h < 2 * ta or h > 2 * tb:  # on the ground
        q = clamp(1 - h / (2 * ta)) if h < 0.5 else clamp((h - 2 * tb) / (1 - 2 * tb))
        lift = mix(34 if h < 0.5 else 27, 7, smooth(q))
        leg = tiptoe(b, x0 if h < 0.5 else x1, z, lift, y0 if h < 0.5 else y1)
    else:
        lift = 34 * (1 - u) + 27 * u + 16 * np.sin(np.pi * u) ** 2
        ya = mix(y0, y1, smooth(u))
        x = mix(x0, x1, smooth(u))
        g = tiptoe(b, x, z, lift, ya)
        kn = mix(9, 15, u) + 9 * np.sin(np.pi * u) ** 2
        r = reach_leg(b, kn)
        A = g["ank"]
        A = V3(A[0], y - np.sqrt(r * r - (A[0] - b.hw) ** 2 - (A[2] - hz) ** 2), A[2])
        leg = dict(g, ank=A, toe=g["toe"] + lift * (1 - abs(1 - 2 * u)) * 0.8)
    leg["pole"] = (0.10 if first == (h < 0.5) else 0.30, 0, 1)
    w = 0.5 - 0.5 * np.cos(TAU * s)
    leg["pole"] = (mix(0.10, 0.36, w), 0, 1)
    low = np.cos(TAU * 2 * s) * 0.5 + 0.5
    th = np.radians(mix(11, 167, w))
    c = np.sin(th) ** 2
    t = [(0, 0, 1), (-0.15, 1, 0.35), (-0.9, 0.0, -0.45)]
    e = clamp(w * 2), clamp(w * 2 - 1)
    tm = mix(mix(t[0], t[1], smooth(e[0])), t[2], smooth(e[1]))
    p = dict(
        hip=(0, y, hz),
        pel=(3 + 4 * low,),
        spine=(1 + 2 * low,),
        gaze=(0, -0.03, 1),
        legs=leg,
        arms=dict(
            dir=(np.sin(th), -np.cos(th), 0.10 + 0.10 * c),
            flex=mix(16, 20, w) - 6 * c,
            fore=mix((0.05, 0, 1), (-1, 0, 0.25), smooth(w)),
            thumb=tm,
            hand="open",
        ),
    )
    return p, {}


MARCH = dict(
    name="march",
    T=1.3,
    advance=0.0,
    duty=0.56,
    land=0.0,
    width=0.085,
    sway=0.026,
    roll=(2.0, 0.14),
    yaw=(-3.0, 0.80),
    lean=2.0,
    out=8.0,
    clear=0.0,
    calm=0.4,
    weigh=(1.0, 1.0, 1.0, 1.0, 0.8),
    foot=(
        (0, 20),
        (0.035, 11),
        (0.075, 3),
        (0.11, 0),
        (0.16, 0),
        (0.24, 0),
        (0.34, 0),
        (0.39, 1),
        (0.44, 8),
        (0.50, 25),
        (0.56, 45),
    ),
    toes=((0, 0), (0.11, 0), (0.24, 0), (0.38, 0), (0.45, 8), (0.51, 22), (0.56, 30)),
    knee=((0, 22), (0.05, 20), (0.12, 14), (0.21, 8), (0.31, 6), (0.40, 8), (0.47, 17), (0.53, 33)),
    swing_thigh=((0.62, 34), (0.70, 60), (0.78, 72), (0.86, 60), (0.94, 32)),
    swing_knee=((0.62, 64), (0.70, 86), (0.78, 92), (0.86, 76), (0.94, 43)),
    swing_ankle=((0.62, 22), (0.70, 16), (0.78, 12), (0.86, 13), (0.94, 15)),
    swing_toes=((0.68, 6), (0.85, 0)),
    hold=6.0,
    turn=0.0,
    gaze=(0, -0.03, 1),
)


@move(
    166,
    "Warm Up",
    thumb=(0.17, 0.67),
    cam=38,
    pitch=7,
    cyc=2 * MARCH["T"],
    n=40,
    labels=(
        (0.0, "March on the spot"),
        (0.25, "Reach forward and up"),
        (0.5, "Large, slow arm circles"),
        (0.75, "Open the chest"),
    ),
)
def _(b, s):
    p = stride(b, MARCH, (2 * s) % 1, 0.0, False)
    a = TAU * s
    bk = max(0.0, -np.sin(a))  # arms: 0 = down, .25 forwards, .5 up, .75 out and back
    K = ring(
        (0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875),
        [
            (0.16, -1, 0.06),
            (0.12, -0.72, 0.70),
            (0.10, 0.0, 1),
            (0.10, 0.76, 0.66),
            (0.16, 1, 0.04),
            (0.74, 0.66, -0.36),
            (0.94, -0.02, -0.44),
            (0.62, -0.76, -0.30),
        ],
    )(s)
    th = ring(
        (0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875),
        [
            (-0.1, 0, 1),
            (-0.1, 0.7, 0.7),
            (-0.1, 1, 0),
            (-0.2, 0.7, -0.7),
            (-0.35, 0.1, -1),
            (-0.45, 0.75, -0.6),
            (0.05, 1, 0.0),
            (0.30, 0.75, 0.70),
        ],
    )(s)
    p["arms"] = dict(
        dir=K,
        flex=12 + 5 * np.cos(a),
        fore=ring((0, 0.25, 0.5, 0.75), [(0, 0, 1), (0, 1, 0), (-1, 0, 0.3), (0.1, 0.3, 1)])(s),
        thumb=th,
        hand="open",
    )
    p["spine"] = (1 - 7 * bk - 2 * np.sin(a / 2) ** 2, p["spine"][1], p["spine"][2])
    return p, {}


def clasped(b, p, g, f):  # hands with the fingers interlaced around the point g, arms pointing along f
    M = np.stack([nrm(np.cross((0, 1, 0), f)), V3(0, 1, 0), f], 1)
    p["L"] = dict(
        at=g + M @ V3(0.018 * b.k, 0, 0),
        palm=M @ V3(-1, -0.15, -0.25),
        fing=M @ V3(-0.15, 0.55, 0.85),
        pole=M @ V3(0.8, -1, 0),
        hand="clasp",
    )
    p["R"] = dict(
        at=g + M @ V3(-0.018 * b.k, -0.010, 0),
        palm=M @ V3(1, -0.15, -0.25),
        fing=M @ V3(0.15, 0.25, 0.95),
        pole=M @ V3(-0.8, -1, 0),
        hand="clasp",
    )


# --- walking lunge with a turn of the trunk over the front leg. h = 0 lowest point with the left leg in front, h = 1 the same with the right leg, h = 2 closes the loop
def lunge_sizes(b):
    key = (b.g, "lunge")
    if key not in CACHE:
        k = b.k
        lift = 57.0
        bk = planted(b, (0, 0, b.ball[2]), lift)["ank"]
        ky = 0.092 * k
        kz = bk[2] + np.sqrt(b.T2**2 - (bk[1] - ky) ** 2)
        e = np.radians(6.0)
        hy = ky + b.T1 * np.cos(e)
        hz = kz + b.T1 * np.sin(e)
        fl = planted(b, (0, 0, b.ball[2]))["ank"][1]
        fy = fl + b.T2 * np.cos(np.radians(3))
        d = np.sqrt(b.T1**2 - (fy - hy) ** 2) - b.T2 * np.sin(np.radians(3))
        D = hz + d
        top = fl + reach_leg(b, 9.0) * 0.9995
        go = track(
            (0, 0, 0.0),
            (0.32, 0, 0.0),
            (0.44, 0.055),
            (0.55, 0.215),
            (0.665, 0.45),
            (0.77, 0.69),
            (0.87, 0.895),
            (1, 1, 0.0),
        )
        up = track(
            (0, hy, 0.0),
            (0.30, hy + 0.004 * k, 0.0),
            (0.42, hy + 0.10 * (top - hy)),
            (0.54, hy + 0.62 * (top - hy)),
            (0.665, top, 0.0),
            (0.77, hy + 0.80 * (top - hy)),
            (0.87, hy + 0.40 * (top - hy)),
            (1, hy, 0.0),
        )
        y1 = planted(b, (0, 0, b.ball[2]), 68.0)["ank"]
        z1 = y1[2]
        sw = (lambda S: lambda h: np.array([float(q(h)) for q in S]))(
            [
                spline(
                    (0.50, 0.555, 0.62, 0.69, 0.76, 0.825, 0.88),
                    [
                        v[i]
                        for v in (
                            (-D + z1, y1[1]),
                            (-0.70 * D, 0.33 * k),
                            (-0.16 * D, 0.45 * k),
                            (0.36 * D, 0.50 * k),
                            (0.76 * D, 0.41 * k),
                            (0.975 * D, 0.21 * k),
                            (D, rolled(b, -13.0, -10.0)[0][0]),
                        )
                    ],
                    (1.2 * D, 1.5 * k)[i],
                    (-0.05 * D, -1.0 * k)[i],
                )
                for i in (0, 1)
            ]
        )
        CACHE[key] = (D, d, go, up, sw)
    return CACHE[key]


@move(
    234,
    "Dynamic Stretching",
    thumb=(0.08, 0.34),
    cam=52,
    pitch=8,
    cyc=6.0,
    n=48,
    labels=(
        (0.0, "Lunge: front knee over the foot"),
        (0.07, "Turn over the front leg"),
        (0.27, "Rise and step through"),
        (0.5, "Lunge on the other side"),
        (0.57, "Turn over the front leg"),
        (0.77, "Rise and step through"),
    ),
)
def _(b, s):
    k = b.k
    D, d, go, up, sw = lunge_sizes(b)
    H = 2 * s
    i = int(H >= 1)
    h = H - i
    y0 = PATH["y"]
    F = SOLE[b.g]["flat"]
    Z = lambda q: D * (np.floor(q) + go(q % 1)) - d  # Z: hips along the ground, the left foot stands at 0

    def foot(q):  # left foot, q from its lunge at 0
        q = (q + 0.12) % 2 - 0.12
        x = 0.085 * k
        A0 = planted(b, (x + b.ball[0], 0, b.ball[2]), 0.0, yaw=9.0)["ank"]
        if q < 0:
            u = smooth(clamp((q + 0.12) / 0.055))
            th = -13 * (1 - u)
            ps = np.linspace(0, th, 9)
            hh, zz = rolled(b, ps, ps * 0.77)
            return dict(
                ank=V3(A0[0], hh[-1], A0[2]) + RY(5) @ V3(0, 0, zz[-1]), Rf=RY(5) @ RX(th + F), toe=-F + 3 * (1 - u)
            )
        if q < 1.50:
            return planted(
                b,
                (x + b.ball[0], 0, b.ball[2]),
                float(phase(q, (0, 0), (0.66, 0), (1.0, 57), (1.30, 57), (1.50, 68), (2, 68))),
                yaw=9.0,
            )
        g = q - 1.0
        w = sw(g)
        th = (
            float(ring((0, 0.50, 0.56, 0.62, 0.69, 0.76, 0.82, 0.88), (68, 68, 82, 56, 14, -3, -13, -13))(g))
            if 0.5 < g < 0.88
            else 68.0
        )
        v = (g - 0.5) / 0.38
        xl = planted(b, (x + b.ball[0], 0, b.ball[2]), 68.0, yaw=9.0)["ank"][0]
        return dict(
            ank=V3(mix(xl, A0[0], smooth(v)) - 0.012 * k * np.sin(np.pi * v) ** 2, w[1], w[0] + D),
            Rf=RY(5) @ RX(th + F),
            toe=-F - 68 * (1 - smooth(clamp((g - 0.5) / 0.10))) - 3 * smooth(clamp((g - 0.6) / 0.2)),
        )

    z = Z(H)
    L, R = foot(H), foot(H + 1)
    L["ank"] = L["ank"] + [0, y0, -z + (2 * D if H > 1.88 else 0)]
    R["ank"] = R["ank"] + [0, y0, D - z if H >= 0.88 else -D - z]
    for q in (L, R):
        q["pole"] = (0.10, 0, 1)
    tw = float(phase(h, (0, 0), (0.17, 1), (0.25, 1), (0.42, 0), (1, 0))) * (1 if i == 0 else -1)
    st = np.sin(np.pi * clamp((h - 0.40) / 0.55)) ** 2
    sd = 1 if i == 0 else -1
    sway = 0.020 * k * st * sd
    p = dict(
        hip=(sway, up(h) + y0, 0),
        pel=(4 + 3 * st, -2.0 * st * sd, 8 * tw - 7 * sd * float(phase(h, (0, 1), (0.42, 1), (0.88, -1), (1, -1)))),
        spine=(2 - 2 * st, 1.5 * st * sd, 36 * tw),
        LL=L,
        RL=other(R),
        gazek=0.9,
    )
    o = b.solve(p)
    f = RY(16 * tw) @ o["chest"][0] @ V3(0, 0, 1)
    f = nrm(f * [1, 0, 1] + [0, 0.02, 0])
    g = (o["shoulderL"] + o["shoulderR"]) / 2 + f * (b.L1 + b.L2 + 0.55 * b.hl) * 0.94 - [0, 0.045 * k, 0]
    clasped(b, p, g, f)
    p["gaze"] = nrm(f + [0, -0.05, 0])
    return p, park(2 * D, (np.floor(H) + go(h)) / 2)


# --- burpee. the hands stay on the floor from HD to HU: there the shoulders lead (over the hands, straight arms, strict push-up); before and after that the hips lead
BT, HD, HU = 4.8, 0.135, 0.560


def plankbody(
    b, zb, x, y, lift, c
):  # straight body on the balls of the feet (at depth zb), shoulders at height y, c = hips to shoulders -> shoulder (y, z), angle of the trunk
    A = planted(b, (x, 0, zb), lift)["ank"]
    C = np.sqrt((b.leg * 0.9975) ** 2 - (A[0] - b.hw) ** 2) + c
    dz = np.sqrt(C * C - (y - A[1]) ** 2)
    return y, A[2] + dz, float(np.degrees(np.arctan2(dz, y - A[1])))


def burpee(b):
    key = (b.g, "burpee")
    if key in CACHE:
        return CACHE[key]
    k = b.k
    x = 0.108 * k
    xh = 0.245 * k
    zh = 0.645 * k + (0.0 if b.g == "male" else 0.02)
    # hands well in front of the feet: the hips stay above the knees
    arm = b.L1 + b.L2
    W = (0.0205 * k, zh - 0.55 * b.hl)
    yt = W[0] + arm * (0.992 if b.g == "male" else 0.984)
    yb = b.front_chest * 0.93 + 0.012
    zt = W[1] - 0.012 * k
    fl = track(
        (0, 0, 0.0),
        (0.06, 9),
        (HD, 34),
        (0.17, 31),
        (0.215, 12),
        (0.245, 2, 0.0),
        (0.34, -3, 0.0),
        (0.45, 2, 0.0),
        (0.475, 14),
        (0.52, 33),
        (HU, 34),
        (0.62, 16),
        (0.70, -4),
        (0.77, 1),
        (0.83, 10),
        (0.90, 3),
        (1, 0, 0.0),
    )
    f_ = np.linspace(-6, 40, 9)
    V = np.array(
        [
            (lambda o: [o["shoulderL"][1], o["shoulderL"][2]])(
                b.solve(
                    dict(
                        hip=(0, 0, 0),
                        pel=(0,),
                        spine=(q,),
                        arms=dict(dir=(0.05, -0.05, 1), flex=4, thumb=(0, 1, 0), hand="flat"),
                    )
                )
            )
            for q in f_
        ]
    )
    v = lambda s: np.array([np.interp(fl(s), f_, V[:, i]) for i in (0, 1)])
    zb = zt - plankbody(b, 0.0, x, yt, 68.0, np.hypot(*v(0.245)))[1]
    u = lambda s: float(phase(s, (0.245, 0), (0.335, 1), (0.35, 1), (0.45, 0)))
    body = lambda s: plankbody(b, zb, x, mix(yt, yb, u(s)), mix(68.0, 77.0, u(s)), np.hypot(*v(s)))
    t0 = body(0.245)[2]
    ys, zs = W[0] + arm * 0.965, W[1]
    th_ = track(
        (0, 1, 0.0),
        (0.045, 20),
        (0.09, 50),
        (HD, 82),
        (0.16, 92),
        (0.195, 91),
        (0.222, 82),
        (0.245, t0, 0.0),
        (0.45, t0, 0.0),
        (0.472, 83),
        (0.50, 92),
        (0.535, 87),
        (HU, 79),
        (0.60, 46),
        (0.645, 17),
        (0.69, 1),
        (0.73, -3),
        (0.773, 3),
        (0.83, 26),
        (0.885, 13),
        (0.94, 2),
        (1, 1, 0.0),
    )
    S_ = track(
        (0, (0.0, 0.0), 0.0),
        (HD, (ys, zs - 0.045 * k)),
        (0.165, (ys + 0.004, zs - 0.022 * k)),
        (0.205, (yt, zt - 0.012 * k)),
        (0.245, (yt, zt), 0.0),
        (0.45, (yt, zt), 0.0),
        (0.485, (yt - 0.002, zt - 0.006 * k)),
        (0.525, (ys + 0.004, zs - 0.015 * k)),
        (HU, (ys, zs - 0.050 * k)),
        (0.60, (ys + 0.10, zs - 0.12 * k)),
        (1, (0.0, 0.0), 0.0),
    )
    th = lambda s: body(s)[2] if 0.245 < s < 0.45 else th_(s)
    S = lambda s: np.array(body(s)[:2]) if 0.245 < s < 0.45 else S_(s)

    def hands(s):
        a = np.radians(th(s))
        w = v(s)
        c = np.hypot(*w)
        return S(s) - c * np.array([np.cos(a), np.sin(a)])  # hips (y, z) while the hands are on the floor

    e = 1e-3
    h0, h1 = hands(HD), hands(HU)
    m0, m1 = (hands(HD + e) - h0) / e, (h1 - hands(HU - e)) / e
    toe = lambda l, kn: planted(b, (x, 0, b.ball[2]), l)["ank"][1] + reach_leg(b, kn)
    top = toe(0, 7)
    (a0, ya, va), (a1, yc, vc) = hop(b, BT, 0.690, 0.773, toe(46, 5), toe(33, 14))
    Y = (
        (a0, spline((HU, a0), (h1[0], ya), m1[0], va)),
        (a1, spline((a0, a1), (ya, yc), va, vc)),
        (0.960, spline((a1, 0.832, 0.895, 0.960), (yc, 0.775 * top, 0.920 * top, top), vc, 0.0)),
        (1.004, lambda q: top),
        (2, spline((1.004, 1.048, 1.096, 1 + HD), (top, 0.850 * top, 0.600 * top, h0[0]), 0.0, m0[0])),
    )
    Z = spline(
        (HU, 0.60, 0.645, a0, 0.73, a1, 0.832, 0.89, 0.945, 1, 1.045, 1.095, 1 + HD),
        [h1[1]]
        + [q * k for q in (-0.055, -0.060, 0.0, 0.012, 0.0, -0.135, -0.055, -0.012, -0.008, -0.095, -0.095)]
        + [h0[1]],
        m1[1],
        m0[1],
    )

    def hips(s):
        if HD <= s <= HU:
            return hands(s)
        q = s + 1 if s < HD else s
        return np.array([float(next(f for e_, f in Y if q <= e_)(q)), float(Z(q))])

    # arms: angle from hanging straight down (forwards positive) and stretch, joined to the hands on the floor
    def sh(s):
        a = np.radians(th(s))
        w = v(s)
        return hips(s) + np.hypot(*w) * np.array([np.cos(a), np.sin(a)])

    def pol(s):
        d = np.array(W) - sh(s)
        return np.array([np.degrees(np.arctan2(d[1], -d[0])), np.hypot(*d) / arm])

    q0, q1 = pol(HD), pol(HU)
    n0, n1 = (pol(HD + e) - q0) / e, (q1 - pol(HU - e)) / e
    AR = [
        spline(
            (HU, 0.60, 0.645, 0.69, 0.73, 0.773, 0.82, 0.875, 0.94, 1, 1.05, 1.10, 1 + HD),
            [q1[i]] + list(z) + [q0[i]],
            n1[i],
            n0[i],
        )
        for i, z in enumerate(
            (
                (14.0, 62.0, 140.0, 170.0, 160.0, 96.0, 38.0, 9.0, 4.0, 26.0, 34.0),
                (0.93, 0.86, 0.90, 0.965, 0.95, 0.88, 0.93, 0.965, 0.97, 0.94, 0.95),
            )
        )
    ]
    CACHE[key] = dict(
        x=x,
        xh=xh,
        zh=zh,
        zb=zb,
        W=W,
        arm=arm,
        fl=fl,
        th=th,
        v=v,
        hips=hips,
        sh=sh,
        AR=AR,
        body=body,
        u=u,
        a0=a0,
        a1=a1,
        lift=track((0, 0, 0.0), (0.085, 0, 0.0), (HD, 26), (0.150, 46), (1, 0, 0.0)),
    )
    return CACHE[key]


@move(
    227,
    "Burpee",
    thumb=(0.25, 0.735),
    cam=62,
    pitch=9,
    cyc=BT,
    n=56,
    labels=(
        (0.0, "Stand tall, then squat"),
        (0.14, "Hands down, jump the feet back"),
        (0.25, "Chest to the floor, push up"),
        (0.46, "Jump the feet in"),
        (0.60, "Jump up, arms overhead"),
        (0.80, "Land softly"),
    ),
)
def _(b, s):
    B = burpee(b)
    k = b.k
    F = SOLE[b.g]["flat"]
    x = B["x"]
    a0, a1 = B["a0"], B["a1"]
    hy, hz = B["hips"](s)
    fl = B["fl"](s)
    w = B["v"](s)
    pi = B["th"](s) - float(np.degrees(np.arctan2(w[1], w[0])))
    H = V3(0, hy, hz)
    st = lambda z, l, yaw=9.0: planted(b, (x + 0.012 * k, 0, z), l, yaw=yaw)
    fly = lambda P, Q, u, rise, th: dict(
        ank=mix(P["ank"], Q["ank"], smooth(u) * 0.65 + u * 0.35) + [0, rise * np.sin(np.pi * u), 0],
        Rf=RY(5) @ RX(th + F),
        toe=mix(P["toe"], Q["toe"], u),
    )
    t1, t2, t3, t4 = 0.150, 0.232, 0.463, 0.538
    z0 = b.ball[2]
    if t1 < s < t2:
        u = (s - t1) / (t2 - t1)
        leg = fly(st(z0, 46), st(B["zb"], 70), u, 0.085 * k, mix(46, 70, u) + 12 * np.sin(np.pi * u))
    elif t2 <= s <= t3:
        leg = st(B["zb"], float(phase(s, (t2, 70), (0.245, 68), (0.335, 77), (0.35, 77), (0.45, 68), (t3, 74))))
    elif t3 < s < t4:
        u = (s - t3) / (t4 - t3)
        leg = fly(st(B["zb"], 74), st(z0, 36), u, 0.075 * k, mix(74, 36, u) + 8 * np.sin(np.pi * u))
    elif a0 < s < a1:
        u = (s - a0) / (a1 - a0)
        r = reach_leg(b, mix(5, 14, u) + 7 * np.sin(np.pi * u) ** 2)
        l = mix(46, 33, u) + 12 * np.sin(np.pi * u) ** 2
        A = mix(st(z0, 46)["ank"], st(z0, 33)["ank"], u)
        leg = dict(
            ank=V3(A[0], hy - np.sqrt(r * r - (A[0] - b.hw) ** 2 - (A[2] - hz) ** 2), A[2]),
            Rf=RY(5) @ RX(l + F),
            toe=-l * (1 - 0.7 * np.sin(np.pi * u)) - F,
        )
    else:
        leg = st(
            z0,
            (
                B["lift"](s)
                if s <= t1
                else (
                    float(phase(s, (t4, 36), (0.575, 9), (0.62, 2), (0.655, 8), (a0, 46)))
                    if s <= a0
                    else float(phase(s, (a1, 33), (0.825, 2), (0.86, 0), (1, 0)))
                )
            ),
        )
    if t1 < s < t2 or t3 < s < t4:
        J_ = H + [b.hw, 0, 0]
        r = leg["ank"] - J_
        leg["ank"] = J_ + r * min(1.0, 0.998 * b.leg / np.linalg.norm(r))
    d = leg["ank"] - H
    leg["pole"] = nrm(
        V3(
            float(
                phase(
                    s,
                    (0.05, 0.16),
                    (HD, 0.36),
                    (0.17, 0.36),
                    (0.225, 0.16),
                    (0.47, 0.16),
                    (0.52, 0.36),
                    (HU, 0.36),
                    (0.64, 0.16),
                )
            )
            * abs(np.linalg.norm(d)),
            d[2],
            -d[1],
        )
    )
    q = s + 1 if s < HD else s
    if HD <= s <= HU:
        at = V3(B["xh"], 0.002, B["zh"])
        arm = dict(at=at, palm=(0, -1, 0), fing=(0.10, 0, 1), pole=(0.62, 0.25, -1), hand="flat")
    else:
        psi, rho = (float(f(q)) for f in B["AR"])
        Sy, Sz = B["sh"](s)
        r = min(rho, 0.985) * B["arm"]
        c = np.radians(psi)
        on = max(1 - smooth(clamp((q - HU) / 0.060)), 1 - smooth(clamp((1 + HD - q) / 0.066)))
        xw = mix(
            float(
                phase(
                    q,
                    (HU, 0.250 * k),
                    (0.645, 0.235 * k),
                    (0.72, 0.185 * k),
                    (0.78, 0.215 * k),
                    (0.90, 0.262 * k),
                    (1.06, 0.262 * k),
                    (1 + HD, 0.245 * k),
                )
            ),
            B["xh"],
            on,
        )
        Wp = V3(xw, Sy - r * np.cos(c), Sz + r * np.sin(c))
        n = np.array(
            [
                float(
                    phase(
                        q,
                        *[
                            (t, z[i])
                            for t, z in (
                                (HU, (0, -1, 0)),
                                (0.615, (-0.35, -0.60, -0.75)),
                                (0.655, (-0.75, -0.65, -0.10)),
                                (0.70, (-0.75, 0.10, 0.65)),
                                (0.76, (-0.75, 0.10, 0.65)),
                                (0.82, (-0.80, -0.60, -0.05)),
                                (0.90, (-1, 0, -0.15)),
                                (1.0, (-1, 0, -0.10)),
                                (1.05, (-0.80, -0.35, -0.50)),
                                (1.10, (-0.25, -0.75, -0.60)),
                                (1 + HD, (0, -1, 0)),
                            )
                        ]
                    )
                )
                for i in range(3)
            ]
        )
        arm = dict(
            at=Wp,
            palm=n,
            fing=(0, -1, 0.2),
            pole=mix((0.55, -0.25, -1), (0.62, 0.25, -1), on),
            hand=lerp_hand("relaxed", "flat", on),
            on=on,
            Wp=Wp,
        )
    ga = np.radians(
        float(
            track(
                (0, -4, 0.0),
                (0.09, -38),
                (HD, -58),
                (0.245, -62),
                (0.34, -50),
                (0.45, -62),
                (HU, -48),
                (0.64, -8),
                (0.70, 14),
                (0.76, 6),
                (0.84, -16),
                (0.94, -5),
                (1, -4, 0.0),
            )(s)
        )
    )
    p = dict(hip=H, pel=(pi,), spine=(fl,), gaze=(0, np.sin(ga), np.cos(ga)), gazek=0.85, legs=leg, arms=arm)
    if "Wp" in arm:  # free hands: in line with the forearms, turning onto the floor at the ends
        on, Wp = arm.pop("on"), arm.pop("Wp")
        W3 = Wp
        for _ in range(3):
            o = b.solve(p)
            f = nrm(o["wristL"] - o["elbowL"])
            fg = nrm(mix(f, (0.10, 0, 1), on))
            y_ = max(fg[1], -max(0.0, W3[1] - 0.018 * k) / (0.205 * k))
            h_ = np.hypot(fg[0], fg[2])
            q_ = (fg[0], fg[2]) if h_ > 0.05 else (0.05, 1.0)
            fg = (
                fg
                if y_ <= fg[1] + 1e-9
                else np.array(
                    [q_[0] / np.hypot(*q_) * np.sqrt(1 - y_ * y_), y_, q_[1] / np.hypot(*q_) * np.sqrt(1 - y_ * y_)]
                )
            )
            n = np.asarray(arm["palm"], float)
            n = nrm(n - (n @ fg) * fg)
            G = align(b.d0, b.a0, fg, np.cross(n, fg))
            S = o["shoulderL"]
            r_ = np.sqrt(max(0.01, min(r, 0.985 * B["arm"]) ** 2 - (xw - S[0]) ** 2))
            W2 = V3(xw, S[1] - r_ * np.cos(c), S[2] + r_ * np.sin(c))
            W3 = mix(W2, Wp, on)
            W3[1] = max(W3[1], 0.0205 * k)
            arm.update(palm=n, fing=fg, at=W3 + G @ (b.d0 * b.hl * 0.55 + b.n0 * 0.020 * k))
    return p, {}
