# the sports: one typical action of each as a loop. a movement is a list of key positions; between them every value moves smoothly and stops where two keys are equal,
# so a foot that stands does not slide
from moves import *
from gym_sport import *
from m_cardio import MM, SOLE, TAU, I3, clasped, leg_angles, other, scroll, swing_arm, tiptoe

CACHE_S = {}


def flow(K):
    """K: [(time, {name: value or vector})] over the loop (0..1, the first key also closes it). returns f(s) -> {name: value}. monotone cubic: no value overshoots its keys"""
    T = np.array([q[0] for q in K])
    t = np.r_[T[-2:] - 1, T, T[:2] + 1]
    h = np.diff(t)
    names = K[0][1].keys()
    F = {}
    for n in names:
        Y = np.array([np.atleast_1d(np.asarray(q[1][n], float)) for q in K])
        y = np.vstack([Y[-2:], Y, Y[:2]])
        d = np.diff(y, axis=0) / h[:, None]
        m = np.zeros_like(y)
        for i in range(1, len(y) - 1):
            a, b = d[i - 1], d[i]
            w1, w2 = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
            ok = a * b > 0
            m[i][ok] = (w1 + w2) / (w1 / a[ok] + w2 / b[ok])
        F[n] = (y, m, np.ndim(K[0][1][n]) == 0)

    def f(s):
        s = s % 1
        i = int(np.clip(np.searchsorted(t, s, "right") - 1, 1, len(t) - 3))
        u = (s - t[i]) / h[i]
        o = {}
        for n, (y, m, one) in F.items():
            v = (
                y[i] * (1 + 2 * u) * (1 - u) ** 2
                + m[i] * h[i] * u * (1 - u) ** 2
                + y[i + 1] * u * u * (3 - 2 * u)
                + m[i + 1] * h[i] * u * u * (u - 1)
            )
            o[n] = float(v[0]) if one else v
        return o

    return f


def keys(*K):
    """every key names only what changes against the key before it"""
    o, last = [], {}
    for t, d in K:
        last = {**last, **d}
        o.append((t, last))
    return o


def tick(b, name, make, s):  # the values of a movement at s, prepared once per athlete
    key = (b.g, name)
    if key not in CACHE_S:
        CACHE_S[key] = flow(make(b))
    return CACHE_S[key](s)


def seen(t, a, b, fade=0.05):  # size of a thing that is there from a to b
    return max(0.001, smooth(clamp((t - a) / fade)) * smooth(clamp((b - t) / fade)))


def leg(b, v, q):
    """foot of side q: on the floor at (x to its own side, z), 'u' above it, heel raised by 'h' degrees, toes turned out by 'y'"""
    x, z = np.asarray(v[q + "f"], float) * b.k
    d = tiptoe(b, x, z, max(0.0, v[q + "h"]), yaw=v.get(q + "y", 10.0))
    d["ank"] = d["ank"] + [0, v.get(q + "u", 0.0) * b.k, 0]
    d["toe"] = d["toe"] * (1 - 0.7 * clamp(v.get(q + "u", 0.0) / 0.10))
    d["pole"] = (v.get(q + "k", 0.12), 0, 1)
    return d if q == "L" else other(d)


def body(b, v, drop="drop"):
    """hips (x, z) and how far they are below standing height, trunk, legs"""
    k = b.k
    return dict(
        hip=(v["hip"][0] * k, b.hip - (0.004 + v[drop]) * k, v["hip"][1] * k),
        pel=tuple(v["pel"]),
        spine=tuple(v["spine"]),
        LL=leg(b, v, "L"),
        RL=leg(b, v, "R"),
        gaze=v["gaze"],
        gazek=1.0,
    )


LAY = np.radians(np.arange(-180.0, 180.0, 10.0))  # palm turned about the shaft it holds
SWING = np.arange(-72.0, 73.0, 24.0)  # elbow turned about the line from the shoulder to the hand


def fingers(f, T, N, sg, tilt, lay):
    """hand around a shaft T, the palm turned by the angles 'lay' away from N. the shaft lies across the palm by up to 'tilt' degrees, whatever bends the wrist least.
    f = direction of the forearm. returns palms, fingers, bend of the wrist"""
    n = np.cos(lay)[:, None] * N + np.sin(lay)[:, None] * np.cross(T, N)
    e = np.cross(T, n) * sg  # fingers square to the shaft
    q = np.degrees(np.arctan2(f @ T, e @ f))
    q = np.radians(np.clip(q, tilt[0], tilt[1]))
    d = np.cos(q)[:, None] * e + np.sin(q)[:, None] * T
    return n, d, np.degrees(np.arccos(np.clip(d @ f, -1, 1)))


def turned_in(b, o, q, n, d):
    """how far (degrees) the forearm has to turn for each of these hands; 0 = as it hangs at rest"""
    m = (lambda v: v) if q == "L" else mir
    u = nrm(m(o["elbow" + q] - o["shoulder" + q]))
    f = nrm(m(o["wrist" + q] - o["elbow" + q]))
    e = f - (f @ u) * u
    e = nrm(e) if np.linalg.norm(e) > 0.03 else nrm(V3(0, 0, 1) - u[2] * u)
    G = align(b.f0, b.h0, f, np.cross(u, e))
    d = d if q == "L" else d * [-1, 1, 1]
    n = n if q == "L" else n * [-1, 1, 1]
    a = np.cross(n, d)
    H = np.stack([d, a, np.cross(d, a)], 2)  # directions of the fingers, of the thumb side and across both, for every hand
    R = np.einsum("ab,nbc->nac", G.T, H @ frame(b.d0, b.a0).T)
    v = np.stack([R[:, 2, 1] - R[:, 1, 2], R[:, 0, 2] - R[:, 2, 0], R[:, 1, 0] - R[:, 0, 1]], 1)
    a = np.degrees(2 * np.arctan2(v @ b.f0, 1 + np.trace(R, axis1=1, axis2=2)))
    return (a + 180) % 360 - 180


def one_arm(b, chest, q, a):
    """solves only this arm on a body that is there already"""
    G, P = chest
    if q == "R":
        G, P = MM @ G @ MM, mir(P)
        a = {k: (mir(v) if k in ("at", "thumb", "pole", "dir", "fore", "palm", "fing") else v) for k, v in a.items()}
    r = b._arm(G, P, a)
    m = (lambda v: v) if q == "L" else mir
    return {"shoulder" + q: m(r["S"]), "elbow" + q: m(r["E"]), "wrist" + q: m(r["W"])}


def grasp(b, name, setup, s):
    """setup(b, s) -> (pose, [(side, arm, shaft, wanted palm, tilt)]). where the wrist or the forearm could not follow, the palm turns away from the wanted side and the elbow swings
    out, smoothly over the whole loop. returns the pose with these arms and the palms"""
    key = (b.g, name, "lay")
    along = lambda o, q: nrm(o["wrist" + q] - o["elbow" + q])
    square = lambda T, N: nrm(N - (N @ T) * T)

    reach = lambda c, q, a: nrm(np.asarray(a["at"]) - one_arm(b, c, q, a)["shoulder" + q])

    def swung(x, a, w):  # the elbow turned by w degrees about the line x from the shoulder to the hand
        return dict(a, pole=rot(x, w) @ np.asarray(a["pole"], float))

    M, W = 48, len(SWING)
    if key not in CACHE_S:
        cost = {}
        for i in range(M):
            p, A = setup(b, i / M)
            chest = b.solve(p)["chest"]
            for q, a, T, N, tilt in A:
                T, c, x = nrm(T), [], reach(chest, q, a)
                for w in SWING:
                    o = one_arm(b, chest, q, swung(x, a, w))
                    n, d, bend = fingers(along(o, q), T, square(T, N), 1 if q == "L" else -1, tilt, LAY)
                    roll = turned_in(b, o, q, n, d)
                    c.append(((np.degrees(LAY) / 55) ** 2 + (bend / 24) ** 2 + (roll / 80) ** 4 * 2 + (w / 50) ** 2, roll))
                cost.setdefault(q, []).append([np.concatenate(x) for x in zip(*c)])
        g = lambda v: v[:, None] - v[None]
        g_ = lambda now, before: now[:, None] - before[None]
        lay, sw = np.tile(np.degrees(LAY), W), np.repeat(SWING, len(LAY))
        step = np.abs(g(lay)) % 360
        step = (np.minimum(step, 360 - step) / 10) ** 2 + (g(sw) / 12) ** 2
        out = {}
        for q, c in cost.items():  # cheapest way through the loop, gone round twice so that it closes
            best, back = c[0][0], []
            for i in range(1, 2 * M + 1):
                w = best[None] + step + (g_(c[i % M][1], c[(i - 1) % M][1]) / 30) ** 2  # the forearm never turns the long way round
                back.append(w.argmin(1))
                best = w.min(1) + c[i % M][0]
            j = int(best.argmin())
            way = [j]
            for w in back[::-1]:
                j = int(w[j])
                way.append(j)
            way = np.array(way[::-1][M // 2 : M // 2 + M + 1])
            u = np.degrees(np.unwrap(np.radians(lay[way])))
            u = u - 360 * round(float(np.mean(u)) / 360)
            soft = lambda x: np.convolve(np.r_[x[-4:-1], x, x[1:4]], np.array([1, 3, 5, 6, 5, 3, 1]) / 24.0, "valid")
            out[q] = (soft(u), soft(sw[way].astype(float)))
        CACHE_S[key] = out
    p, A = setup(b, s)
    p = dict(p)
    chest = b.solve(p)["chest"]
    palms = {}
    for q, a, T, N, tilt in A:
        T = nrm(T)
        l, w = (float(np.interp(((s - 0.5) % 1) * M, np.arange(M + 1), x)) for x in CACHE_S[key][q])
        a = swung(reach(chest, q, a), a, w)
        for _ in range(3):
            n, d, _b = fingers(along(one_arm(b, chest, q, a), q), T, square(T, N), 1 if q == "L" else -1, tilt, np.radians([l]))
            a = {**{k: x for k, x in a.items() if k != "thumb"}, "palm": n[0], "fing": d[0], "hand": "bar"}
        p[q] = a
        palms[q] = n[0]
    return p, palms


def shoe(b, o, q):  # lowest point of the front of the shoe
    G, A = o["foot" + q]
    return min((A + G @ V3(0, y, z))[1] for z, y in SOLE[b.g]["toe"])


def off_floor(b, p, q="R", y=0.012):
    """bends the knee of a swinging leg until the toes clear the ground"""
    for _ in range(8):
        d = y - shoe(b, b.solve(p), q)
        if d <= 0.0005:
            break
        n = p[q + "L"]
        p[q + "L"] = dict(n, flex=n["flex"] + np.degrees(d / b.leg) * 1.6 + 0.3)
    return p


def aim(b, v, ank, q="R"):
    """angles of thigh and knee that bring the ankle to a point (times b.k)"""
    sg = 1 if q == "L" else -1
    R = RY(v["pel"][2]) @ RX(v["pel"][0]) @ RZ(v["pel"][1])
    H = V3(v["hip"][0] * b.k, b.hip - (0.004 + v["drop"]) * b.k, v["hip"][1] * b.k) + R @ V3(sg * b.hw, 0, 0)
    A = np.asarray(ank, float) * b.k
    a, k = leg_angles(b, H * [0, 1, 1], A * [0, 1, 1])
    return dict(th=(float(a), float(np.degrees(np.arctan2(sg * (A - H)[0], (H - A)[1])))), kn=float(k))


def stretched(b, v, d, flex, side="R"):
    """where the hand is (in parts of b.k) when the arm points along d with the elbow bent by 'flex' degrees"""
    p = body(b, v)
    p[side] = dict(dir=d, flex=flex, fore=(0, 0.3, 1), thumb=(0, 0, 1))
    return b.solve(p)["hand" + side][1] / b.k


def follow(o, p):  # direction from the head to a point
    return nrm(np.asarray(p, float) - o["head"][1] - [0, 0.05, 0])


def arc(a, c, u, y):  # flight from a to c as u goes 0..1, y = how far the middle lies above the straight line
    return mix(a, c, u) + V3(0, 4 * y * u * (1 - u), 0)


# ---------------------------------------------------------------- football: kick with the laces beside the standing foot
def _kick(b):
    hit = dict(hip=(0.06, 0.02), drop=0.050, pel=(-2, -7, 4), spine=(10, 4, -6))
    return keys(
        (0.00, dict(hip=(0.03, -0.24), drop=0.045, pel=(6, 0, -8), spine=(4, 0, 6), gaze=(-0.05, -0.75, 1), Lf=(0.11, 0), Lh=0, Ly=8, th=(-16, 6), kn=34, pt=30, La=(0.55, -0.80, 0.28), Lb=26, Ra=(0.45, -0.85, -0.10), Rb=24)),
        (0.10, dict(hip=(0.03, -0.20), drop=0.050)),
        (0.30, dict(hip=(0.06, -0.02), drop=0.070, pel=(4, -3, -26), spine=(-6, 2, 24), th=(-34, 12), kn=96, pt=34, La=(0.92, -0.28, 0.42), Lb=30, Ra=(0.50, -0.78, -0.50), Rb=30)),
        (0.39, dict(hip=(0.06, 0.01), drop=0.062, pel=(0, -5, -8), spine=(4, 3, 8), th=(2, 12), kn=88, pt=42, La=(0.92, -0.36, 0.20), Ra=(0.55, -0.80, -0.35))),
        (0.455, dict(hit, **aim(b, hit, (-0.10, 0.150, 0.235)), gaze=(-0.05, -0.65, 1), pt=46, La=(0.90, -0.50, 0.00), Ra=(0.60, -0.70, -0.60))),
        (0.56, dict(hip=(0.05, 0.05), drop=0.022, pel=(-12, -4, 16), spine=(22, 2, -22), gaze=(0, -0.12, 1), th=(74, 2), kn=12, pt=36, La=(0.66, -0.62, 0.42), Lb=42, Ra=(0.60, -0.62, -0.75), Rb=18)),
        (0.70, dict(hip=(0.04, 0.00), drop=0.034, pel=(-4, -2, 6), spine=(10, 0, -8), th=(42, 3), kn=56, pt=20, La=(0.60, -0.76, 0.30), Lb=34, Ra=(0.50, -0.80, -0.30))),
        (0.86, dict(hip=(0.03, -0.16), drop=0.042, pel=(5, 0, -4), spine=(4, 0, 4), gaze=(-0.03, -0.45, 1), th=(-6, 5), kn=50, pt=26, La=(0.55, -0.80, 0.28), Lb=26, Ra=(0.45, -0.85, -0.10), Rb=24)),
    )


@move(
    "football",
    "Football",
    cam=-58,
    pitch=8,
    cyc=2.4,
    n=36,
    thumb=(0.30, 0.445),
    labels=((0.0, "Plant the foot beside the ball"), (0.16, "Swing from the hip"), (0.40, "Strike with the laces"), (0.60, "Follow through")),
)
def _(b, s):
    v = tick(b, "kick", _kick, s)
    k = b.k
    p = body(b, dict(v, Rf=(0.1, 0), Rh=0))
    a, w = np.radians(v["th"][0]), np.radians(v["th"][1])
    p["RL"] = dict(thigh=(-np.sin(w), -np.cos(a) * np.cos(w), np.sin(a) * np.cos(w)), flex=v["kn"], point=v["pt"], pole=(-0.12, 0.3, 1))
    p["L"] = dict(dir=v["La"], flex=v["Lb"], fore=(-0.1, 0.2, 1), thumb=(-0.3, 0.3, 1), hand="relaxed")
    p["R"] = dict(dir=mir(v["Ra"]), flex=v["Rb"], fore=(0.1, 0.1, 1), thumb=(0.3, 0.2, 1), hand="relaxed")
    off_floor(b, p)
    rest = V3(-0.10 * k, FOOTBALL, 0.40 * k)
    t = (s - 0.455) * 2.4  # seconds after the kick
    z = 6.5 * t
    if t > 0 and z < 0.75:
        ball = (rest + V3(-0.4 * t, 2.6 * t, z), RX(-600 * t) @ RY(20), seen(z, -1, 0.75, 0.35))
    else:
        ball = (rest, RY(20), 1.0 if t <= 0 else seen(s, 0.72, 2, 0.12))
    return p, {"ground_turf": (V3(0, 0, 0), I3), "football": ball}


# ---------------------------------------------------------------- basketball: low dribble beside the body
def _dribble(b):
    return keys(
        (0.00, dict(hip=(0.02, -0.10), drop=0.165, pel=(26, 0, -6), spine=(12, -2, 4), gaze=(0.10, -0.04, 1), Lf=(0.17, 0.17), Lh=0, Ly=12, Rf=(0.20, -0.17), Rh=8, Ry=16, y=0.90, tip=-0.10)),
        (0.17, dict(drop=0.178, y=0.76, tip=-0.65)),
        (0.30, dict(drop=0.182, y=0.715, tip=-0.95)),
        (0.60, dict(drop=0.172, y=0.715, tip=-0.75)),
        (0.70, dict(drop=0.169, y=0.76, tip=-0.45)),
    )


@move(
    "basketball",
    "Basketball",
    cam=-32,
    pitch=8,
    cyc=0.70,
    n=24,
    thumb=(0.02, 0.17),
    labels=((0.0, "Stay low, eyes up"), (0.30, "Push the ball with the fingertips")),
)
def _(b, s):
    v = tick(b, "dribble", _dribble, s)
    k = b.k
    p = body(b, v)
    x, z = -0.37 * k, 0.26 * k
    top = v["y"] * k  # underside of the hand
    d0, d1 = 0.17, 0.70  # the ball is out of the hand
    ya = tick(b, "dribble", _dribble, d0)["y"] * k - BASKET
    if d0 < s < d1:
        t, T, fl = (s - d0) * 0.70, (d1 - d0) * 0.70, BASKET
        t1 = T * 0.40  # down faster than up: it was pushed
        h = ya - fl
        u, w = (t, t1) if t < t1 else (t - t1, T - t1)
        y = ya - h * u / w + 4.905 * u * (w - u) if t < t1 else fl + h * u / w + 4.905 * u * (w - u)
    else:
        y = top - BASKET
    p["R"] = dict(at=V3(x, top, z), palm=(0.10, -1, 0.06), fing=(0.12, v["tip"], 1), pole=(-0.7, -0.2, -1), hand="cup")
    p["L"] = dict(dir=(0.62, -0.62, 0.42), flex=82, fore=(-0.35, 0.10, 1), thumb=(-0.2, 1, 0.2), hand="open")
    return p, {"ground_parquet": (V3(0, 0, 0), I3), "basketball": (V3(x, y, z), RX(360 * s * 0 + 25) @ RY(30))}


# ---------------------------------------------------------------- volleyball: forearm pass, straight up again and again
def _dig(b):
    return keys(
        (0.00, dict(hip=(0, -0.16), drop=0.165, pel=(26, 0, 0), spine=(6, 0, 0), Lf=(0.27, 0.12), Lh=0, Ly=14, Rf=(0.27, -0.10), Rh=6, Ry=14, arm=48)),
        (0.16, dict(hip=(0, -0.14), drop=0.130, pel=(22, 0, 0), arm=57)),
        (0.60, dict(hip=(0, -0.20), drop=0.215, pel=(32, 0, 0), spine=(8, 0, 0), Rh=12, arm=41)),
        (0.80, dict(hip=(0, -0.20), drop=0.225, pel=(33, 0, 0), arm=39)),
    )


def _digging(b, s):
    v = tick(b, "dig", _dig, s)
    p = body(b, dict(v, gaze=(0, 0, 1)))
    a = np.radians(v["arm"])
    f = V3(0, -np.cos(a), np.sin(a))
    S, _ = shoulders(b, p, dir=f)
    g = V3(0, S[1], S[2]) + f * (b.L1 + b.L2 + b.hl * 0.55 - 0.028 * b.k)
    clasped(b, p, g, f)
    for q, sg in (("L", 1), ("R", -1)):
        p[q]["pole"] = (0.5 * sg, -1, 0.0)
    return p, f


@move(
    "volleyball",
    "Volleyball",
    cam=-52,
    pitch=8,
    cyc=0.84,
    n=24,
    thumb=(0.0, 0.30),
    labels=((0.0, "Arms straight, play it with the forearms"), (0.5, "Bend the knees under the ball")),
)
def _(b, s):
    p, _f = _digging(b, s)
    key = (b.g, "digball")
    if key not in CACHE_S:
        q, f = _digging(b, 0.0)
        o = b.solve(q)
        c = (o["wristL"] + o["elbowL"] * 0.55) / 1.55
        CACHE_S[key] = V3(0, c[1], c[2]) + V3(0, f[2], -f[1]) * (VOLLEY + 0.036 * b.k)
    c = CACHE_S[key]
    t = s * 0.84
    ball = c + V3(0, 4.905 * t * (0.84 - t), 0)
    p["gaze"] = follow(b.solve(p), ball)
    return p, {"ground_volley": (V3(0, 0, 0), I3), "volleyball": (ball, RX(-90 * np.sin(np.pi * s)) @ RY(35) @ RX(20))}


# ---------------------------------------------------------------- rackets: hand, direction of the shaft and of the palm in key positions
def held_racket(b, name, make, s, fill, tilt=(-10.0, 42.0)):
    """right hand with a racket: its place, the direction of the shaft and the wanted side of the palm come from the key positions; fill(p, v) adds the other arm"""

    def setup(b, s):
        v = tick(b, name, make, s)
        p = body(b, v)
        fill(p, v)
        return p, [("R", dict(at=v["at"] * b.k, thumb=nrm(v["to"]), pole=v["pole"]), v["to"], v["face"], tilt)]

    p, palms = grasp(b, name, setup, s)
    v = tick(b, name, make, s)
    T, n = nrm(v["to"]), palms["R"]
    return v, p, lambda o: (o["handR"][1], np.stack([np.cross(T, n), T, n], 1))


def struck(b, name, make, at, head, d=0.0):  # where the middle of the strings is at the moment of the hit
    v = tick(b, name, make, at)
    T = nrm(v["to"])
    N = nrm(v["face"] - (v["face"] @ T) * T)
    return v["at"] * b.k + T * head + N * d


def _forehand(b):
    return keys(
        (0.00, dict(hip=(0, -0.04), drop=0.085, pel=(10, 0, 0), spine=(6, 0, 0), gaze=(0, -0.05, 1), Lf=(0.21, 0.02), Lh=6, Ly=12, Rf=(0.21, -0.02), Rh=6, Ry=12, at=(-0.06, 0.96, 0.40), to=(0.30, 0.82, 0.42), face=(0.85, -0.25, 0.10), pole=(-0.6, -1, -0.5), Ld=(0.22, -0.90, 0.36), Lb=84, Lo=(-0.55, 0.15, 1))),
        (0.18, dict(hip=(-0.06, -0.06), drop=0.095, pel=(8, 0, -40), spine=(4, 0, -34), Lf=(0.21, 0.02), Lh=18, Rh=0, Ry=34, at=(-0.48, 1.16, -0.02), to=(-0.20, 0.90, -0.40), face=(-0.45, -0.30, 0.95), pole=(-1, -0.4, -0.5), Ld=(-0.30, -0.42, 0.85), Lb=36, Lo=(-0.9, 0.25, 0.1))),
        (0.32, dict(hip=(-0.08, -0.06), drop=0.115, pel=(8, 0, -44), spine=(4, -4, -36), at=(-0.58, 0.94, -0.22), to=(-0.62, 0.05, -0.78), face=(-0.60, -0.55, 0.60), pole=(-0.7, -0.2, -1), Ld=(-0.18, -0.36, 0.92), Lb=26)),
        (0.42, dict(hip=(0.02, 0.00), drop=0.085, pel=(8, 0, -8), spine=(5, -3, -8), gaze=(-0.55, -0.35, 1), Lh=0, Rh=16, Ry=26, at=(-0.47, 0.97, 0.30), to=(-0.95, 0.16, 0.10), face=(0.10, 0.06, 1), pole=(-0.6, -1, -0.5), Ld=(0.52, -0.62, 0.55), Lb=58, Lo=(-0.7, 0.3, 0.8))),
        (0.49, dict(hip=(0.05, 0.03), drop=0.065, pel=(6, 0, 12), spine=(4, 0, 10), gaze=(-0.25, -0.12, 1), Rh=30, at=(-0.24, 1.16, 0.56), to=(-0.62, 0.52, 0.55), face=(0.60, -0.10, 0.78), pole=(-0.8, -0.7, 0.0), Ld=(0.68, -0.60, 0.12), Lb=78)),
        (0.60, dict(hip=(0.06, 0.03), drop=0.060, pel=(5, 0, 20), spine=(2, 0, 18), gaze=(0, -0.05, 1), Rh=40, at=(0.27, 1.47, 0.36), to=(0.30, 0.50, -0.80), face=(0.95, -0.10, 0.30), pole=(-0.60, -0.10, 1), Ld=(0.60, -0.72, 0.02), Lb=96)),
        (0.70, dict(hip=(0.05, 0.01), drop=0.066, pel=(6, 0, 16), spine=(3, 0, 14), Rh=30)),
        (0.88, dict(hip=(0.00, -0.04), drop=0.085, pel=(10, 0, 0), spine=(6, 0, 0), Lh=6, Rh=6, Ry=12, at=(-0.06, 0.96, 0.40), to=(0.30, 0.82, 0.42), face=(0.85, -0.25, 0.10), pole=(-0.6, -1, -0.5), Ld=(0.22, -0.90, 0.36), Lb=84, Lo=(-0.55, 0.15, 1))),
    )


def rally(v, b, name, make, s, hit, head, come, go, T, bow=(0.0, 0.0), show=(0.0, 1.0), d=0.0):
    """flight of a ball that comes from 'come', is hit at the time 'hit' and leaves to 'go'; show = seconds before and after the hit"""
    c = struck(b, name, make, hit, head, d)
    t = (s - hit) * T
    if t < 0:
        u = clamp(1 + t / show[0])
        return arc(c + V3(*come), c, u, bow[0]), seen(t, -show[0], 9, show[0] * 0.35), u
    u = clamp(t / show[1])
    return arc(c, c + V3(*go), u, bow[1]), seen(t, -9, show[1], show[1] * 0.45), 1 + u


@move(
    "tennis",
    "Tennis",
    cam=-24,
    pitch=8,
    cyc=2.2,
    n=44,
    thumb=(0.26, 0.42),
    labels=((0.0, "Ready, racket in front"), (0.12, "Turn the shoulders, racket back"), (0.36, "Meet the ball in front of the body"), (0.50, "Finish over the other shoulder")),
)
def _(b, s):
    free = lambda p, v: p.update(L=dict(dir=v["Ld"], flex=v["Lb"], fore=v["Lo"], thumb=(-0.3, 1, 0.2), hand="open"))
    v, p, racket = held_racket(b, "forehand", _forehand, s, free)
    ball, q, _u = rally(v, b, "forehand", _forehand, s, 0.42, TENNIS_HEAD, (0.10, 0.02, 0.85), (0.35, 0.30, 0.95), 2.2, (0.05, 0.04), (0.22, 0.14), TENNIS)
    return p, {"ground_court": (V3(0, 0, 0), I3), "tennis_racket": racket, "tennis_ball": (ball, RX(900 * s), q)}


def _clear(b):
    hit = dict(hip=(0.02, 0.01), drop=0.022, pel=(2, 6, 8), spine=(2, 8, 10), gaze=(-0.05, 0.62, 1), Lf=(0.17, 0.10), Lh=0, Rf=(0.18, -0.10), Rh=34, Ry=30)
    up = dict(hit, hip=(0.01, -0.03), spine=(-4, 8, -4), pel=(0, 6, -12), drop=0.040)
    return keys(
        (0.00, dict(hip=(0, -0.03), drop=0.070, pel=(9, 0, 0), spine=(6, 0, 0), gaze=(0, 0.15, 1), Lf=(0.17, 0.10), Lh=4, Ly=10, Rf=(0.18, -0.10), Rh=8, Ry=16, at=(-0.18, 1.10, 0.40), to=(0.28, 0.88, 0.32), face=(0.80, -0.20, 0.50), pole=(-0.7, -1, -0.4), Ld=(0.34, -0.62, 0.62), Lb=76, Lo=(-0.4, 0.8, 0.6))),
        (0.20, dict(hip=(-0.03, -0.10), drop=0.080, pel=(0, 3, -48), spine=(-6, 4, -26), gaze=(0.05, 0.75, 1), Lh=16, Rh=0, Ry=50, at=(-0.42, 1.60, 0.00), to=(0.15, 0.95, -0.25), face=(-0.10, 0.25, 1), pole=(-1, -0.55, -0.35), Ld=(0.40, 0.62, 0.72), Lb=18, Lo=(-0.4, 1, 0.2))),
        (0.30, dict(hip=(-0.01, -0.07), drop=0.070, pel=(-2, 4, -34), spine=(-10, 6, -18), at=(-0.34, 1.68, -0.04), to=(0.42, -0.10, -0.90), face=(0.75, 0.55, 0.30), pole=(-0.8, 0.35, 0.5), Ld=(0.55, 0.30, 0.75), Lb=34)),
        (0.355, dict(up, at=stretched(b, up, (-0.40, 0.90, 0.25), 62), to=(0.45, 0.62, -0.62), face=(0.55, 0.30, 0.78), Ld=(0.62, -0.10, 0.60), Lb=56)),
        (0.40, dict(hit, at=stretched(b, hit, (-0.10, 1, 0.20), 38), to=(0.40, 0.90, 0.20), face=(0.0, -0.16, 1), pole=(-1, 0.1, 0.4), Ld=(0.62, -0.42, 0.42), Lb=80, Lo=(-0.6, 0.5, 0.6))),
        (0.49, dict(hip=(0.03, 0.05), drop=0.040, pel=(10, 2, 24), spine=(12, 2, 20), gaze=(0, 0.25, 1), Rh=46, at=(-0.04, 1.40, 0.62), to=(0.42, -0.35, 0.84), face=(0.10, -0.95, -0.35), pole=(-1, 0.2, 0.0), Ld=(0.62, -0.72, 0.05), Lb=92)),
        (0.60, dict(hip=(0.03, 0.05), drop=0.055, pel=(12, 0, 24), spine=(12, 0, 18), gaze=(0, 0.10, 1), Rh=40, at=(0.20, 1.00, 0.40), to=(0.78, -0.58, 0.20), face=(0.05, -0.05, -1), pole=(-0.9, 0.1, 0.4), Ld=(0.56, -0.78, 0.02), Lb=80)),
        (0.86, dict(hip=(0.00, -0.03), drop=0.070, pel=(9, 0, 0), spine=(6, 0, 0), gaze=(0, 0.15, 1), Lh=4, Rh=8, Ry=16, at=(-0.18, 1.10, 0.40), to=(0.28, 0.88, 0.32), face=(0.80, -0.20, 0.50), pole=(-0.7, -1, -0.4), Ld=(0.34, -0.62, 0.62), Lb=76, Lo=(-0.4, 0.8, 0.6))),
    )


@move(
    "badminton",
    "Badminton",
    cam=-34,
    pitch=6,
    cyc=2.0,
    n=40,
    thumb=(0.20, 0.40),
    labels=((0.0, "Ready, racket up"), (0.10, "Turn sideways, point at the shuttle"), (0.33, "Hit it at full reach"), (0.46, "Swing down across the body")),
)
def _(b, s):
    free = lambda p, v: p.update(L=dict(dir=v["Ld"], flex=v["Lb"], fore=v["Lo"], thumb=(-0.6, 0.6, 0.4), hand="open"))
    v, p, racket = held_racket(b, "clear", _clear, s, free)
    c, q, u = rally(v, b, "clear", _clear, s, 0.40, BADMINTON_HEAD, (0.02, 0.34, 0.24), (0.10, 0.34, 0.80), 2.0, (0.0, 0.03), (0.34, 0.12), 0.02)
    d = V3(0, -1, -0.45) if u < 1 else V3(0.1, 0.40, 1)
    return p, {"ground_badminton": (V3(0, 0, 0), I3), "badminton_racket": racket, "shuttlecock": (c, look_at(d), q * 1.15)}


# ---------------------------------------------------------------- table tennis: forehand from the end of the table
TT = dict(z=0.80, hit=0.44, T=1.45)


def _drive(b):
    return keys(
        (0.00, dict(hip=(0, -0.16), drop=0.125, pel=(24, 0, -6), spine=(12, 0, 0), gaze=(0, -0.12, 1), Lf=(0.27, 0.06), Lh=4, Ly=14, Rf=(0.29, -0.14), Rh=8, Ry=18, at=(-0.24, 1.00, 0.32), to=(-0.30, 0.55, 0.78), face=(0.90, 0.05, 0.40), pole=(-0.9, -0.9, -0.5), Ld=(0.36, -0.66, 0.60), Lb=80, Lo=(-0.5, 0.35, 0.8))),
        (0.26, dict(hip=(-0.07, -0.17), drop=0.145, pel=(24, 0, -34), spine=(12, 0, -20), gaze=(-0.12, -0.12, 1), Lh=14, Rh=0, at=(-0.60, 0.88, 0.02), to=(-0.85, 0.12, 0.50), face=(0.45, -0.05, 0.88), pole=(-0.8, -0.3, -1), Ld=(0.10, -0.60, 0.80), Lb=70)),
        (0.44, dict(hip=(0.02, -0.13), drop=0.125, pel=(22, 0, -4), spine=(11, 0, 0), gaze=(-0.20, -0.20, 1), Lh=4, Rh=12, at=(-0.42, 0.99, 0.36), to=(-0.74, 0.46, 0.48), face=(0.50, -0.20, 0.84), pole=(-1, -0.5, -0.5), Ld=(0.48, -0.72, 0.36), Lb=84)),
        (0.58, dict(hip=(0.05, -0.11), drop=0.115, pel=(20, 0, 14), spine=(9, 0, 14), gaze=(0, -0.10, 1), Rh=22, at=(-0.10, 1.30, 0.48), to=(-0.30, 0.92, 0.22), face=(0.85, 0.15, 0.40), pole=(-1, -0.35, 0.1), Ld=(0.60, -0.76, 0.10), Lb=88)),
        (0.84, dict(hip=(0, -0.16), drop=0.125, pel=(24, 0, -6), spine=(12, 0, 0), gaze=(0, -0.12, 1), Rh=8, at=(-0.24, 1.00, 0.32), to=(-0.30, 0.55, 0.78), face=(0.90, 0.05, 0.40), pole=(-0.9, -0.9, -0.5), Ld=(0.36, -0.66, 0.60), Lb=80)),
    )


@move(
    "table_tennis",
    "Table Tennis",
    cam=-62,
    pitch=12,
    cyc=TT["T"],
    n=36,
    thumb=(0.26, 0.44),
    labels=((0.0, "Low and ready"), (0.12, "Turn the hips, bat back"), (0.36, "Brush up through the ball"), (0.56, "Back to the middle")),
)
def _(b, s):
    free = lambda p, v: p.update(L=dict(dir=v["Ld"], flex=v["Lb"], fore=v["Lo"], thumb=(-0.4, 1, 0.2), hand="relaxed"))
    v, p, bat = held_racket(b, "drive", _drive, s, free, (10.0, 60.0))
    c = struck(b, "drive", _drive, TT["hit"], PADDLE_HEAD, 0.008 + PINGPONG)
    top = TABLE["y"] + PINGPONG
    z = TT["z"] + 0.02
    t = (s - TT["hit"]) * TT["T"]
    net = V3(0.05, top + 0.26, z + TABLE["l"])
    hop_ = V3(mix(c[0], net[0], 0.38), top, mix(c[2], net[2], 0.38))
    if t < -0.16:
        ball, q = arc(net, hop_, clamp(1 + (t + 0.16) / 0.24), 0.05), seen(t, -0.40, 9, 0.08)
    elif t < 0:
        ball, q = arc(hop_, c, 1 + t / 0.16, 0.035), 1.0
    else:
        ball, q = arc(c, net + [0.10, 0.02, 0.10], clamp(t / 0.22), 0.04), seen(t, -9, 0.22, 0.07)
    return p, {
        "pingpong_table": (V3(0, 0, z), I3),
        "paddle": bat,
        "pingpong_ball": (ball, I3, q * 1.25),
    }


# ---------------------------------------------------------------- cricket: straight drive off the front foot. the bowler is at the athlete's left (+x)
def _bat_drive(b):
    stance = dict(at=(0.04, 0.82, 0.37), to=(-0.48, -0.87, -0.06), face=(0.86, -0.48, 0.10), Lp=(1, 0.2, 0.2), Rp=(-1, -0.5, -0.3))
    return keys(
        (0.00, dict(stance, hip=(-0.04, -0.11), drop=0.095, pel=(24, 0, 10), spine=(18, 0, 6), gaze=(1, -0.10, 0.25), Lf=(0.17, 0.02), Lh=0, Ly=22, Lu=0, Rf=(0.18, 0.00), Rh=0, Ry=2)),
        (0.08, dict()),
        (0.17, dict(hip=(-0.045, -0.10), drop=0.088, pel=(21, 0, 8), spine=(15, 0, -1), Lh=6, at=(-0.11, 0.94, 0.37), to=(-0.90, -0.11, -0.35), face=(0.70, 0.20, 0.10), Lp=(1, 0.2, 0.3), Rp=(-0.4, -0.9, -0.5))),
        (0.26, dict(hip=(-0.05, -0.08), drop=0.080, pel=(18, 0, 6), spine=(12, 0, -8), gaze=(1, -0.06, 0.25), Lh=14, at=(-0.26, 1.06, 0.32), to=(-0.72, 0.68, -0.14), face=(0.55, 0.62, 0.30), Lp=(0.9, 0.0, 0.6), Rp=(-0.3, -1, -0.2))),
        (0.36, dict(hip=(0.08, -0.08), drop=0.110, pel=(18, -6, 12), spine=(16, -6, 2), gaze=(1, -0.35, 0.35), Lf=(0.42, 0.06), Lu=0.05, Lh=6, Ly=46, at=(-0.12, 1.07, 0.35), to=(-0.80, 0.55, -0.16))),
        (0.45, dict(hip=(0.22, -0.08), drop=0.170, pel=(20, -12, 18), spine=(20, -10, 10), gaze=(0.75, -0.80, 0.45), Lf=(0.62, 0.08), Lu=0, Lh=0, Ly=52, Rh=14, at=(0.22, 0.89, 0.40), to=(-0.52, -0.85, 0.06), face=(0.88, -0.46, 0.04), Lp=(0.95, 0.4, 0.3), Rp=(-0.8, -0.8, 0.1))),
        (0.50, dict(hip=(0.26, -0.08), drop=0.178, pel=(20, -13, 22), at=(0.40, 0.90, 0.42), to=(-0.06, -1.0, 0.05), face=(0.99, -0.06, 0.04), Rh=24, Lp=(0.95, 0.6, 0.2), Rp=(-0.7, -0.9, 0.2))),
        (0.62, dict(hip=(0.27, -0.07), drop=0.170, pel=(14, -10, 34), spine=(10, -6, 22), gaze=(1, -0.12, 0.25), Rh=36, at=(0.62, 1.36, 0.34), to=(0.70, 0.66, 0.20), face=(-0.62, 0.74, 0.15), Lp=(0.5, 0.2, 1), Rp=(-0.2, -1, 0.5))),
        (0.70, dict()),
        (0.80, dict(at=(0.44, 1.10, 0.44), to=(0.62, -0.60, -0.10), face=(0.70, 0.70, 0.10), Lp=(0.8, 0.3, 0.6), Rp=(-0.6, -0.9, 0.2))),
        (0.90, dict(stance, hip=(0.04, -0.10), drop=0.115, pel=(22, -2, 16), spine=(15, -1, 9), Lf=(0.32, 0.05), Lu=0.045, Ly=32, Rh=8, at=(0.20, 0.93, 0.42), to=(-0.20, -0.97, -0.08), face=(0.97, -0.20, 0.10))),
    )


@move(
    "cricket",
    "Cricket",
    cam=22,
    pitch=8,
    cyc=2.6,
    n=52,
    thumb=(0.28, 0.50),
    labels=((0.0, "Side on, bat behind the back foot"), (0.16, "Lift the bat"), (0.32, "Step to the ball, head over it"), (0.46, "Full face of the bat, high finish")),
)
def _(b, s):
    v = tick(b, "bat", _bat_drive, s)
    k = b.k
    p = body(b, v)
    D = nrm(v["to"])
    F = nrm(v["face"] - (v["face"] @ D) * D)
    top = v["at"] * k
    p["L"] = dict(at=top, thumb=D, r=0.0165, pole=v["Lp"])
    p["R"] = dict(at=top + D * 0.105, thumb=D, r=0.0165, pole=v["Rp"])
    ease_grip(b, p)
    R = np.stack([np.cross(D, F), D, F], 1)
    vh = tick(b, "bat", _bat_drive, 0.50)
    Dh = nrm(vh["to"])
    c = vh["at"] * k + Dh * 0.60 + V3(0.006 + CRICKET, 0, 0)
    t = (s - 0.50) * 2.6
    if t < 0:
        ball, q = arc(c + V3(0.80, 0.10, 0), c, clamp(1 + t / 0.14), 0.0), seen(t, -0.14, 9, 0.05)
    else:
        ball, q = arc(c, c + V3(0.95, -0.12, 0.06), clamp(t / 0.12), 0.0), seen(t, -9, 0.12, 0.05)
    return p, {
        "ground_pitch": (V3(0.10, 0, 0.06), I3),
        "wicket": (V3(-0.98, 0, 0.12), I3),
        "cricket_bat": (top, R),
        "cricket_ball": (ball, RY(20) @ RX(30), q),
    }


def ease_grip(b, p, free=30.0, most=20.0):
    """the fists turn a little against the handle where the forearms come in line with it, instead of bending the wrists further"""
    o = b.solve(p)
    for q in "LR":
        d = nrm(p[q]["thumb"])
        f = nrm(o["wrist" + q] - o["elbow" + q])
        e = np.degrees(np.arcsin(np.clip(f @ d, -1, 1)))
        w = np.sign(e) * min(most, max(0.0, abs(e) - free) * 0.6)
        if abs(w) > 0:
            p[q]["thumb"] = rot(np.cross(d, nrm(d - (d @ f) * f)), w) @ d
    return p


# ---------------------------------------------------------------- skating: glide on one leg, push the other one out to the side
def _glide(b):  # the left leg; the right one half a cycle later
    return keys(
        (0.00, dict(f=(0.075, 0.03), u=0.0, y=4, tilt=0, out=0)),
        (0.24, dict(f=(0.110, 0.05), y=6, tilt=0)),
        (0.40, dict(f=(0.200, 0.02), y=20, tilt=10)),
        (0.60, dict(f=(0.548, -0.24), y=36, tilt=30, u=0.0)),
        (0.70, dict(f=(0.500, -0.44), y=30, tilt=20, u=0.085, out=26)),
        (0.86, dict(f=(0.180, -0.36), y=10, tilt=2, u=0.105, out=30)),
        (0.95, dict(f=(0.085, -0.06), y=4, tilt=0, u=0.035, out=8)),
    )


@move(
    "skating",
    "Skating",
    cam=-40,
    pitch=8,
    cyc=1.7,
    n=36,
    thumb=(0.55, 0.05),
    labels=((0.0, "Glide on a bent knee"), (0.25, "Push out to the side"), (0.5, "Glide on the other leg"), (0.75, "Push out to the side")),
)
def _(b, s):
    k = b.k
    up = SKATE["up"]
    sole, flat = SOLES[b.g]
    c = np.cos(TAU * (s - 0.20))
    p = dict(
        hip=(0.095 * c * k, b.hip - 0.175 * k + up - 0.012 * k * np.cos(2 * TAU * (s - 0.20)), -0.17 * k),
        pel=(34, -3.0 * c, -7.0 * np.sin(TAU * (s - 0.12))),
        spine=(12, 3.0 * c, 12.0 * np.sin(TAU * (s - 0.12))),
        gaze=(0, -0.12, 1),
        gazek=1.0,
    )
    pr = {"ground_rink": (V3(0, 0, 0), I3)}
    for q, t in (("L", s), ("R", s + 0.5)):
        w = tick(b, "glide", _glide, t)
        F = RY(w["y"]) @ RZ(w["tilt"]) @ RX(w["out"] - flat)  # the boot leans inwards over its edge while it pushes
        x, z = w["f"] * k
        a = np.radians(w["tilt"])
        y = w["u"] * k + (sole + up) * np.cos(a)
        d = dict(ank=V3(x - np.sin(a) * (sole + up) * 0.5, y, z), Rf=F, pole=(0.22, 0, 1))
        p[q + "L"] = d if q == "L" else other(d)
        arm = swing_arm(t + 0.62, mid=8.0, amp=44.0, bend=44.0, more=18.0, out=0.26, inn=0.55, inn2=0.15)
        p[q] = arm if q == "L" else other(arm)
    skate = lambda q: lambda o: (o["foot" + q][1], o["foot" + q][0])
    pr["skate_" + b.g] = skate("L")
    pr["skate_" + b.g + "#2"] = skate("R")
    a = 5.4
    pr["path_dash"] = [(V3(0, 0.0018, z), I3, (1, 1, q)) for z, q in scroll(a, s, 6, L=2.3, end=0.04, fade=0.30)]
    return p, pr


# ---------------------------------------------------------------- any other sport: quick side steps between two cones
def _shuffle(b):
    return keys(
        (0.00, dict(hip=(0.24, -0.14), drop=0.170, pel=(26, -4, 0), spine=(10, 0, 0), gaze=(0, -0.06, 1), Lf=(0.50, 0.04), Lh=4, Lu=0, Ly=12, Rf=(0.06, 0.02), Rh=6, Ru=0, Ry=12, Ld=(0.42, -0.72, 0.50), Rd=(0.42, -0.72, 0.50))),
        (0.08, dict(hip=(0.20, -0.14), drop=0.160, pel=(26, 2, 0), Rh=20, Lh=14)),
        (0.18, dict(hip=(0.06, -0.14), drop=0.130, Rf=(0.30, 0.03), Ru=0.055, Rh=10, Lh=30, Ld=(0.62, -0.66, 0.36))),
        (0.27, dict(hip=(-0.10, -0.14), drop=0.140, Rf=(0.50, 0.04), Ru=0, Rh=2, Lf=(0.42, 0.04), Lu=0.030, Lh=34)),
        (0.38, dict(hip=(-0.21, -0.14), drop=0.155, pel=(26, 4, 0), Lf=(0.16, 0.02), Lu=0.055, Lh=14)),
        (0.46, dict(hip=(-0.24, -0.14), drop=0.168, Lf=(0.06, 0.02), Lu=0, Lh=6, Rh=4)),
    )


@move(
    "other_sport",
    "Agility Drill",
    cam=16,
    pitch=8,
    cyc=1.5,
    n=36,
    thumb=(0.02, 0.18),
    labels=((0.0, "Stay low, chest up"), (0.12, "Push off the outer foot"), (0.5, "Stay low, chest up"), (0.62, "Push off the outer foot")),
)
def _(b, s):
    half = s % 1 >= 0.5
    K = _shuffle(b)
    if (b.g, "shuffle") not in CACHE_S:  # the way back is the mirror image
        swap = {"L": "R", "R": "L"}
        back = [(t + 0.5, {(swap[n[0]] + n[1:] if n[0] in swap else n): (np.asarray(x, float) * [-1, 1] if n == "hip" else (x[0], -x[1], -x[2]) if n in ("pel", "spine") else x) for n, x in d.items()}) for t, d in K]
        CACHE_S[(b.g, "shuffle")] = flow(K + back)
    v = CACHE_S[(b.g, "shuffle")](s)
    p = body(b, v)
    for q in "LR":
        d = dict(dir=v[q + "d"], flex=84, fore=(-0.25, 0.5, 1), thumb=(-0.3, 1, 0.1), hand="open")
        p[q] = d if q == "L" else other(d)
    k = b.k
    return p, {
        "ground_gym": (V3(0, 0, 0), I3),
        "cone": [(V3(0.86 * k, 0, 0.12), I3), (V3(-0.86 * k, 0, 0.12), I3)],
    }


# ---------------------------------------------------------------- dancing: side step with a sway of the hips
def _groove(b):
    return keys(
        (0.00, dict(hip=(0.10, -0.03), drop=0.045, pel=(3, 7, 8), spine=(2, -12, -14), Lf=(0.17, 0.02), Lh=0, Ly=16, Lu=0, Rf=(0.16, 0.08), Rh=34, Ry=10, Ru=0, Ld=(0.80, 0.10, 0.30), Lb=92, Lo=(-0.1, 1, 0.3), Rd=(0.35, -0.78, 0.30), Rb=96, Ro=(-0.6, 0.35, 0.8))),
        (0.12, dict(hip=(0.08, -0.03), drop=0.060, pel=(3, 3, 5), Rh=40)),
        (0.25, dict(hip=(0.00, -0.03), drop=0.075, pel=(4, 0, 0), spine=(3, 0, 0), Lh=8, Rh=16, Ld=(0.62, -0.42, 0.42), Rd=(0.62, -0.42, 0.42), Lb=100, Rb=100, Lo=(-0.35, 0.7, 0.6), Ro=(-0.35, 0.7, 0.6))),
        (0.38, dict(hip=(-0.08, -0.03), drop=0.058, pel=(3, -3, -5), Lh=28, Rh=2)),
    )


@move(
    "dancing",
    "Dancing",
    cam=18,
    pitch=7,
    cyc=1.6,
    n=32,
    thumb=(0.5, 0.0),
    labels=((0.0, "Weight on one leg, sway the hips"), (0.5, "Change sides on the beat")),
)
def _(b, s):
    if (b.g, "groove") not in CACHE_S:
        swap = {"L": "R", "R": "L"}
        K = _groove(b)
        back = [(t + 0.5, {(swap[n[0]] + n[1:] if n[0] in swap else n): (np.asarray(x, float) * [-1, 1] if n == "hip" else (x[0], -x[1], -x[2]) if n in ("pel", "spine") else x) for n, x in d.items()}) for t, d in K]
        CACHE_S[(b.g, "groove")] = flow(K + back)
    v = CACHE_S[(b.g, "groove")](s)
    p = body(b, dict(v, gaze=(0.12 * np.cos(TAU * s), 0.0, 1)))
    for q in "LR":
        d = dict(dir=v[q + "d"], flex=v[q + "b"], fore=v[q + "o"], thumb=(-0.4, 0.8, -0.2), hand="relaxed")
        p[q] = d if q == "L" else other(d)
    return p, {"ground_parquet": (V3(0, 0, 0), I3)}
