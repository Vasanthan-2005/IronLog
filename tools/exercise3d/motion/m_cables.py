from moves import *
from gym_cables import *

REF = {}


def cabled(id, name, **kw):
    """like move(), but the function returns (pose, links[, props]); links = [(source, attachment)]. adds stations, cables and the weight stack, which rises by the length that the cable is pulled out"""

    def d(g):
        def ends(b, s):
            p, links, *ex = g(b, s)
            o = b.solve(p)
            o["k"] = b.k
            return p, (ex[0] if ex else {}), [(src, *att(o, src)) for src, att in links], o["chest"][0]

        def f(b, s):
            if (id, b.g) not in REF:
                Q = [ends(b, q) for q in np.linspace(0, 1, 17)]
                REF[id, b.g] = (
                    np.min([[src.length(E) for src, E, _ in q[2]] for q in Q], 0),
                    min(q[3][1, 1] for q in Q) < 0.88,
                )
            p, ex, L, G = ends(b, s)
            out = {}
            l, lean = REF[id, b.g]
            if lean:
                p.setdefault(
                    "pony", G @ V3(0, -1, -0.16)
                )  # the trunk leans forward: the ponytail lies on the back instead of hanging through the neck
            for (src, E, nd), l0 in zip(L, l):
                src.nodes(out, E, 0.03 + src.length(E) - l0)
                for k, v in nd.items():
                    add(out, k, *v)
            out.update(ex)
            return p, out

        move(id, name, **kw)(f)
        return g

    return d


UP = "Lift"
DOWN = "Lower"


# ---------------------------------------------------------------- helpers
def on_chest(
    b, p, up, out
):  # a point on the trunk: up*k above the hips and out metres in front of the hip line when standing straight; follows the bent spine
    q = {k: v for k, v in p.items() if k not in ("arms", "L", "R")}
    G, P = b.solve(q)["chest"]
    return P + G @ (V3(0, b.hip + up * b.k, b.hipmid[2] + out) - b.J[IDX["spine01"]])


def reach_up(
    b, p, x, z, dy=0.0, k=0.985, **arm
):  # height of a bar held with straight arms above the head, hands at x (dy above the bar's middle), depth z
    S, _ = shoulders(b, p, **dict(dict(dir=(0.25, 1, 0.2), flex=3), **arm))
    r = (b.L1 + b.L2 + b.hl * 0.82) * k
    y = S[1] + np.sqrt(max(0, r * r - (x - S[0]) ** 2 - (z - S[2]) ** 2))
    q = bare(p)
    hold = dict(thumb=(-1, 0, 0), pole=(1, -0.5, 0.35))
    return y - dy + taut(b, lambda h: dict(q, arms=dict(hold, at=(x, y + h, z))), 9)


POST = (
    36,
    60,
    34,
    ((0.10, 0.60, 0.80), (-0.10, 0.80, 0.60), (-0.45, 0.85, 0.30)),
)  # fingers around the front post of a column
SIT = dict(male=0.071, female=0.083)  # hip joint above the seat
FRONT = dict(male=0.150, female=0.100)  # upper chest in front of the hip line, .465 k above the hips


# ---------------------------------------------------------------- lat pulldown
def pulldown(b, s, x, dy=0.0, lean=(-11, -15), zt=0.17, up=0.465, gap=0.020, spine=(-2, -8)):
    k = b.k
    zh = LAT_PAD - 0.78 * b.T1
    yk = b.T2 + b.ank - 0.006 * k
    yh = yk - 0.004 * k
    src = LatStation(yh - SIT[b.g], yh + dict(male=0.100, female=0.081)[b.g] + R_PAD)
    p = dict(
        hip=(0, yh, zh),
        pel=(mix(*lean, s),),
        spine=(mix(*spine, s),),
        gaze=(0, mix(0.55, 0.12, s), 1),
        legs=dict(at=(0.165 * k, zh + b.T1 * 0.965), yaw=9, pole=(0.10, 1, 0.5)),
    )
    q = lambda u: dict(p, pel=(mix(*lean, u),), spine=(mix(*spine, u),))
    y0 = reach_up(b, q(0), x, zt, dy)
    top = V3(0, y0, zt)
    low = on_chest(b, q(1), up, FRONT[b.g] + gap)
    c = mix(top, low, s)
    return p, src, c


@cabled(
    25,
    "Wide-Grip Lat Pulldown",
    n=25,
    cam=152,
    pitch=5,
    alt=-130,
    t=(0.45, 1.3, 0.5, 1.9),
    labels=("Start: arms extended", "Pull the elbows down", "Bar at the upper chest", "Return with control"),
)
def _(b, s):
    x = dict(male=0.455, female=0.375)[b.g]
    p, src, c = pulldown(b, s, x, lat_pt(x)[1] - 0.016 * b.k)
    R = src.aim(c, EYE)
    g = lat_pt(x)
    a = np.array([-np.cos(A_LAT * D2R), np.sin(A_LAT * D2R), 0]) if x > B_LAT else V3(-1, 0, 0)
    p["arms"] = dict(
        at=c + R @ g,
        thumb=R @ a,
        pole=mix((1, -0.5, 0.35), (0.55, -1, 0.02), smooth(s)),
        r=R_LAT,
        shrug=mix(0, -6, s),
        reach=mix(0, -7, s),
    )
    return p, [(src, held_bar("cab_latbar", c, R, EYE))]


@cabled(
    26,
    "Close-Grip Neutral Pulldown",
    n=25,
    cam=140,
    pitch=5,
    alt=-118,
    t=(0.45, 1.3, 0.5, 1.9),
    labels=("Start: arms extended", "Elbows down and close", "Handle at the chest", "Return with control"),
)
def _(b, s):
    p, src, c = pulldown(b, s, VX, 0, lean=(-13, -18), zt=0.20, up=0.45, gap=0.098)
    R = src.aim(c, EYE_V)
    p["arms"] = dict(
        at=c + R @ V3(VX, 0, 0),
        thumb=R @ V3(0, 0, -1),
        pole=mix((0.8, -0.7, 0.1), (0.72, -1, 0.02), s),
        r=R_V,
        shrug=mix(0, -6, s),
        reach=mix(3, -7, s),
    )
    return p, [(src, held_bar("cab_vhandle", c, R, EYE_V))]


@cabled(
    312,
    "Reverse-Grip Lat Pulldown",
    n=25,
    cam=146,
    pitch=5,
    alt=-124,
    t=(0.45, 1.3, 0.5, 1.9),
    labels=("Start: palms face you", "Pull the elbows down", "Bar at the upper chest", "Return with control"),
)
def _(b, s):
    x = 0.205 * b.k
    p, src, c = pulldown(b, s, x, 0, lean=(-11, -16), zt=0.18, up=0.44, gap=0.022)
    R = src.aim(c, EYE)
    p["arms"] = dict(
        at=c + R @ V3(x, 0, 0),
        thumb=V3(1, 0, 0),
        pole=mix((0.7, -0.6, 0.3), (0.40, -1, -0.02), s),
        r=0.0138,
        shrug=mix(0, -6, s),
        reach=mix(2, -7, s),
    )
    return p, [(src, held_bar("cab_latbar", c, R, EYE))]


# ---------------------------------------------------------------- rows
def knee_back(
    b, A, yh, kn, x
):  # depth of the hips when the ankle A is given, the hips are at height yh and the knee is bent by kn degrees
    d2 = b.T1**2 + b.T2**2 + 2 * b.T1 * b.T2 * np.cos(kn * D2R)
    return A[2] - np.sqrt(max(0.01, d2 - (A[1] - yh) ** 2 - (A[0] - b.hw) ** 2))


WAIST = dict(
    male=(0.187, 0.022), female=(0.174, -0.006)
)  # half width of the body above the hip bone, depth of its middle


def hiphand(b, p, side=-1):  # free hand on the hip, fingers to the front
    q = list(p["pel"]) + [0, 0]
    G = RY(q[2]) @ RX(q[0])
    w, z = WAIST[b.g]
    v = lambda *a: G @ V3(*a)
    return dict(
        at=np.asarray(p["hip"], float) + v(side * w, 0.085 * b.k, z),
        palm=v(-side, -0.12, 0.05),
        fing=v(0, -0.24, 1),
        hand=(24, 28, 18, ((0.75, 0.50, -0.05), (0.80, 0.45, 0.05), (0.85, 0.35, 0.15))),
        pole=v(side, -0.10, -0.80),
    )


@cabled(
    27,
    "Seated Cable Row",
    cam=120,
    pitch=8,
    alt=-85,
    t=(0.4, 1.1, 0.5, 1.7),
    labels=("Start: arms extended", "Pull to the stomach", "Squeeze the shoulder blades", "Return slowly"),
)
def _(b, s):
    k = b.k
    src = RowStation()
    Rf = RX(ROW_TILT - 90) @ RY(7)
    A = ROW_FOOT + V3(0, 0.0, -0.004) + Rf @ V3(0, b.ank, -0.062 * k)
    yh = ROW_SEAT + SIT[b.g]
    zh = knee_back(b, A, yh, 24, 0.16)
    e = smooth(s)
    q = lambda u: dict(
        hip=(0, yh, zh),
        pel=(mix(7, -3, u),),
        spine=(mix(6, -5, u),),
        head=(0, 0),
        gaze=(0, -0.08, 1),
        legs=dict(ank=A, Rf=Rf, pole=(0.10, 1, 0.25)),
    )
    p = q(s)
    S, _o = shoulders(b, q(0), dir=(0.05, -0.45, 1), flex=4, thumb=(0, 1, 0), reach=10)
    r = (b.L1 + b.L2 + b.hl * 0.82) * 0.985
    y0 = S[1] - 0.27 * k
    c0 = V3(0, y0, S[2] + np.sqrt(r * r - (S[1] - y0) ** 2 - (S[0] - VX) ** 2))

    def far(h):
        c = c0 + [0, 0, h]
        R = src.aim(c, EYE_V)
        return dict(
            at=c + R @ V3(VX, 0, 0), thumb=R @ V3(0, 0, -1), pole=(0.45, -1, -0.1), r=R_V, reach=10, shrug=2
        )

    c0[2] += taut(b, lambda h: dict(q(0), arms=far(h)), 9, n=9)
    c1 = on_chest(b, q(1), 0.135, dict(male=0.142, female=0.108)[b.g] + 0.068)
    c = mix(c0, c1, s)
    R = src.aim(c, EYE_V)
    p["arms"] = dict(
        at=c + R @ V3(VX, 0, 0),
        thumb=R @ V3(0, 0, -1),
        pole=mix((0.45, -1, -0.1), (0.80, -0.35, -1), e),
        r=R_V,
        reach=mix(10, -9, s),
        shrug=mix(2, -4, s),
    )
    return p, [(src, held_bar("cab_vhandle", c, R, EYE_V))]


@cabled(
    313,
    "Single-Arm Cable Row",
    n=25,
    cam=72,
    pitch=6,
    alt=100,
    t=(0.4, 1.0, 0.5, 1.6),
    labels=("Start: arm extended", "Drive the elbow back", "Squeeze the back", "Return slowly"),
)
def _(b, s):
    k = b.k
    src = Column(0.13 * k, 0.42 + 0.86 * k, 180, 0.60 * b.sh)
    tw = mix(-15, 10, s)
    hy = b.hip - 0.055 * k
    q = lambda u: dict(
        hip=(0, hy, -0.02 * k),
        pel=(15, 0, mix(-6, 2, u)),
        spine=(2, 0, mix(-12, 8, u)),
        gaze=(0, -0.04, 1),
        RL=dict(at=(-0.115 * k, 0.20 * k), yaw=6),
        LL=dict(at=(0.125 * k, -0.30 * k), yaw=14, heel=26),
    )
    p = q(s)
    p["L"] = dict(dir=(0.05, -0.5, 1), flex=4, thumb=(0, 1, 0), reach=12)
    p["R"] = hiphand(b, p)
    S = b.solve(dict(q(0), L=p["L"], R=p["R"]))["shoulderL"]
    r = (b.L1 + b.L2 + b.hl * 0.82) * 0.975
    T = src.o
    d = nrm(T - S + V3(0, -0.05, 0))
    g0 = S + d * r
    g1 = on_chest(b, q(1), 0.215, 0.115) + V3(0.225 * k, 0, 0)
    g = mix(g0, g1, s)
    p["L"] = dict(
        at=g,
        thumb=mix((-0.25, 1, 0), (0.0, 1, 0.12), s),
        pole=mix((0.5, -1, -0.1), (0.25, -0.45, -1), smooth(s)),
        r=R_GRIP,
        reach=mix(12, -9, s),
    )
    return p, [(src, handle("L"))]


def swing(
    b, q, x, phi, k=0.975, **arm
):  # middle of a bar held with (nearly) straight arms, phi degrees above the horizontal, hands at x
    S, _ = shoulders(b, q, dir=(0.05, np.sin(phi * D2R), np.cos(phi * D2R)), **arm)
    r = (b.L1 + b.L2 + b.hl * 0.82) * k
    r = np.sqrt(r * r - (x - S[0]) ** 2)
    return V3(0, S[1] + r * np.sin(phi * D2R), S[2] + r * np.cos(phi * D2R))


@cabled(
    28,
    "Straight-Arm Cable Pulldown",
    cam=108,
    pitch=5,
    alt=-70,
    t=(0.4, 1.2, 0.5, 1.7),
    labels=("Start: arms at eye level", "Sweep the bar down", "Bar at the thighs, squeeze", "Return with control"),
)
def _(b, s):
    k = b.k
    src = Column(0, 0.30 + 0.98 * k, 180, min(1.96, 1.90 * k))
    q = lambda u: dict(
        hinge(b, mix(30, 17, u), mix(16, 12, u), z=0.050, over=mix(-0.01, -0.03, u), w=1.2),
        gaze=(0, mix(-0.02, -0.25, u), 1),
    )
    p = q(s)
    x = 0.225 * k
    ph = mix(21, -83, s)
    c = swing(b, p, x, ph, 0.984, shrug=mix(2, -5, s))
    R = src.aim(c, EYE)
    p["arms"] = dict(
        at=c + V3(x, 0, 0), thumb=(-1, 0, 0), pole=mix((1, -0.55, 0.0), (1, 0.1, -0.5), s), r=R_BAR, shrug=mix(2, -5, s)
    )
    return p, [(src, held_bar("cab_bar", c, R, EYE))]


@cabled(
    41,
    "Cable Face Pull",
    cam=138,
    pitch=6,
    alt=-112,
    t=(0.4, 1.1, 0.5, 1.6),
    labels=("Start: arms extended", "Pull to your face", "Elbows high, hands back", "Return slowly"),
)
def _(b, s):
    k = b.k
    src = Column(0, 0.46 + 0.92 * k, 180, b.sh + 0.27 * k)
    q = lambda u: dict(
        hip=(0, b.hip - 0.016 * k, -0.03 * k),
        pel=(mix(1, -4, u),),
        spine=(mix(4, -5, u),),
        gaze=(0, 0.02, 1),
        RL=dict(at=(-0.125 * k, 0.13 * k), yaw=10),
        LL=dict(at=(0.125 * k, -0.16 * k), yaw=12),
    )
    p = q(s)
    S = b.solve(dict(q(0), arms=dict(dir=(-0.08, 0.06, 1), flex=6, thumb=(0, 1, 0), reach=9)))["shoulderL"]
    g0 = V3(0.105 * k, b.sh + 0.135 * k, 0)
    r = (b.L1 + b.L2 + b.hl * 0.82) * 0.985
    g0[2] = S[2] + np.sqrt(r * r - (g0[0] - S[0]) ** 2 - (g0[1] - S[1]) ** 2)
    g1 = V3(0.268 * k, b.sh + 0.205 * k, 0.040 * k + b.v_sh[2])
    e = smooth(s)
    g = mix(g0, g1, s) + V3(0.05 * k, 0.0, 0) * np.sin(np.pi * s)
    p["arms"] = dict(
        at=g,
        thumb=mix((-0.10, 1, -0.10), (0.10, 0.30, -1), e),
        free=True,
        dev=mix(16, 8, s),
        pole=mix((1, -0.35, -0.05), (1, -0.55, -0.75), e),
        r=R_ROPE,
        reach=mix(9, -9, s),
    )
    return p, [(src, rope(1, l=0.30))]


# ---------------------------------------------------------------- triceps
def push(
    b, s, x, f0=104, f1=5, u0=0.22, u1=0.03, lean=11, **k_
):  # pushdown: the elbows stay at the sides. returns pose and the grip point (left)
    k = b.k
    p = dict(
        hip=(0, b.hip - 0.014 * k, -0.065 * k), pel=(lean,), gaze=(0, -0.12, 1), legs=dict(at=(b.hw * 1.15, 0), yaw=8)
    )
    a = dict(
        dir=(0.10, -1, mix(u0, u1, s)), flex=mix(f0, f1, s), fore=(-0.05, 0.1, 1), thumb=(-1, 0, 0), r=R_BAR, shrug=-4
    )
    g = b.solve(dict(p, arms=a))["handL"][1]
    return p, V3(x, g[1], g[2])


@cabled(
    61,
    "Cable Rope Pushdown",
    cam=62,
    pitch=6,
    alt=118,
    t=(0.35, 1.0, 0.5, 1.5),
    labels=("Start: elbows at your sides", "Push down", "Spread the rope, squeeze", "Return slowly"),
)
def _(b, s):
    k = b.k
    src = Column(0, 0.24 + 0.40 * k, 180, min(1.97, 1.93 * k))
    p, g = push(b, s, 0, f0=102, f1=8, u0=0.10, u1=0.07)
    e = smooth(clamp((s - 0.35) / 0.65))
    p["arms"] = dict(
        at=(mix(0.055, 0.245, e) * k, g[1] + 0.016 * k * e, g[2] - 0.010 * k * e),
        thumb=mix((-0.12, 1, -0.15), (-0.50, 0.45, 0.75), smooth(s)),
        free=True,
        dev=mix(2, 16, e),
        pole=TUCK(1 - s, 0.22),
        r=R_ROPE,
        shrug=-4,
    )
    return p, [(src, rope(-1, l=0.27))]


@cabled(
    162,
    "Triceps Pushdown",
    cam=66,
    pitch=6,
    alt=114,
    t=(0.35, 1.0, 0.45, 1.5),
    labels=("Start: elbows at your sides", "Push the bar down", "Arms straight, squeeze", "Return slowly"),
)
def _(b, s):
    k = b.k
    src = Column(0, 0.24 + 0.40 * k, 180, min(1.97, 1.93 * k))
    x = 0.185 * k
    p, g = push(b, s, x, u0=0.13, u1=0.12)
    c = V3(0, g[1], g[2])
    R = src.aim(c, EYE)
    p["arms"] = dict(at=g, thumb=(-1, 0, 0), pole=TUCK(1 - s, 0.22), r=R_BAR, shrug=-4)
    return p, [(src, held_bar("cab_bar", c, R, EYE))]


@cabled(
    340,
    "Single-Arm Cable Pushdown",
    cam=66,
    pitch=6,
    alt=114,
    t=(0.35, 1.0, 0.45, 1.5),
    labels=("Start: elbow at your side", "Push down", "Arm straight, squeeze", "Return slowly"),
)
def _(b, s):
    k = b.k
    src = Column(0.14 * k, 0.24 + 0.40 * k, 180, min(1.97, 1.93 * k))
    x = 0.232 * k
    p, g = push(b, s, x, u0=0.12, u1=0.10, f1=10)
    p["L"] = dict(at=g, thumb=mix((-1, 0.25, 0), (-1, 0.03, 0.05), s), pole=TUCK(1 - s, 0.22), r=R_GRIP, shrug=-4)
    p["R"] = hiphand(b, p)
    return p, [(src, handle("L", 0.20))]


# ---------------------------------------------------------------- biceps, forearms
TUCK = lambda s, z=0.12: mix(
    (1.2, -0.1, -1), (0.30, -1, z), smooth(min(1, s * 5))
)  # keeps the elbows of a curl still at the sides


def curl_path(
    b, s, x, f0=11, f1=134, u0=0.10, u1=0.17, lean=-1, thumb=(1, 0, 0)
):  # elbows at the sides: pose and grip point of a curl
    k = b.k
    p = dict(
        hip=(0, b.hip - 0.010 * k, -0.012 * k), pel=(lean,), gaze=(0, -0.06, 1), legs=dict(at=(b.hw * 1.2, 0), yaw=9)
    )
    a = dict(dir=(0.05, -1, mix(u0, u1, s)), flex=mix(f0, f1, s), fore=(-0.02, 0.1, 1), thumb=thumb, r=R_BAR, shrug=-3)
    g = b.solve(dict(p, arms=a))["handL"][1]
    return p, V3(x, g[1], g[2])


@cabled(
    54,
    "Cable Straight-Bar Curl",
    cam=58,
    pitch=6,
    alt=100,
    t=(0.35, 1.1, 0.4, 1.7),
    labels=("Start: arms extended", "Curl up, elbows still", "Contracted", "Lower slowly"),
)
def _(b, s):
    k = b.k
    src = Column(0, 0.30 + 0.42 * k, 180, 0.17)
    x = 0.212 * k
    p, g = curl_path(b, s, x)
    c = V3(0, g[1], g[2])
    R = src.aim(c, EYE)
    p["arms"] = dict(at=g, thumb=(1, 0, 0), pole=TUCK(s), r=R_BAR, shrug=-3)
    return p, [(src, held_bar("cab_bar", c, R, EYE))]


@cabled(
    331,
    "Cable Rope Hammer Curl",
    n=25,
    cam=58,
    pitch=6,
    alt=100,
    t=(0.35, 1.1, 0.4, 1.7),
    labels=("Start: thumbs up", "Curl up, elbows still", "Contracted", "Lower slowly"),
)
def _(b, s):
    k = b.k
    src = Column(0, 0.30 + 0.42 * k, 180, 0.17)
    p, g = curl_path(b, s, 0.1, f0=14, f1=132, u0=0.12, thumb=(0, 1, 0.3))
    p["arms"] = dict(
        at=(mix(0.115, 0.150, s) * k, g[1], g[2]),
        thumb=mix((-0.10, 0.55, 0.80), (-0.10, 0.75, -0.65), s),
        free=True,
        dev=mix(20, 4, s),
        pole=TUCK(s),
        r=R_ROPE,
        shrug=-3,
    )
    return p, [(src, rope(1, l=0.27))]


@cabled(
    355,
    "Cable Wrist Curl",
    cam=60,
    pitch=12,
    alt=-95,
    t=(0.35, 0.8, 0.45, 1.1),
    labels=("Start: wrists extended", "Curl the wrists up", "Squeeze the forearms", "Lower slowly"),
)
def _(b, s):
    k = b.k
    yh = BENCH + SIT[b.g]
    zh = 0.17
    ky = b.T2 + b.ank - 0.012 * k
    x = 0.172 * k
    kz = zh + np.sqrt(b.T1**2 - (ky - yh) ** 2 - (x - b.hw) ** 2)
    K = V3(x, ky, kz)
    H = V3(b.hw, yh, zh)
    t = nrm(K - H)
    src = Column(0, kz + 0.62, 180, 0.20)
    W = K + t * 0.030 * k + V3(0, dict(male=0.118, female=0.098)[b.g], 0)
    f = nrm(V3(0, t[1] - 0.05, t[2]))
    E = W - f * b.L2 + V3(0.050 * k, 0.012 * k, 0)
    q = lambda a: dict(
        hip=(0, yh, zh),
        pel=(a * 0.55,),
        spine=(a * 0.75,),
        gaze=(0, -0.85, 1),
        legs=dict(at=(x, kz - 0.005), yaw=6, pole=(0.02, 1, 1)),
    )
    lo, hi = 0.0, 60.0
    for _i in range(12):
        a = (lo + hi) / 2
        S = b.solve(dict(q(a), arms=dict(dir=E - V3(0.2 * k, 1.0, 0.4), flex=80, thumb=(1, 0, 0))))["shoulderL"]
        lo, hi = (a, hi) if np.linalg.norm(S - E) > b.L1 else (lo, a)
    p = q(a)
    wr = mix(48, -46, s)
    d = rot((1, 0, 0), wr) @ f
    G = align(b.d0, b.a0, d, V3(1, 0, 0))
    g = W + G @ b.g0(R_BAR)
    c = V3(0, g[1], g[2])
    R = src.aim(c, EYE)
    p["arms"] = dict(at=V3(x, g[1], g[2]), thumb=(1, 0, 0), wrist=wr, pole=E - S, r=R_BAR)
    return p, [(src, held_bar("cab_bar", c, R, EYE))], bench()


# ---------------------------------------------------------------- chest and shoulders
def slerp(a, c, t):
    a, c = nrm(a), nrm(c)
    w = np.arccos(np.clip(a @ c, -1, 1))
    return a if w < 1e-6 else (np.sin((1 - t) * w) * a + np.sin(t * w) * c) / np.sin(w)


def arc(b, q, d0, g1, s, flex=20, side="L", **arm):
    """hand path of a fly: the bend of the elbow stays, the hand sweeps from direction d0 (seen from the shoulder) to the point (x, y) in front of the body"""
    L2 = b.L2 + b.hl * 0.82
    r = np.sqrt(b.L1**2 + L2**2 + 2 * b.L1 * L2 * np.cos(flex * D2R))
    f = lambda d: b.solve(dict(q, arms=dict(dict(dir=d, flex=flex, fore=(0, 0, 1), thumb=(0, 1, 0)), **arm)))[
        "shoulderL"
    ]
    d0 = nrm(d0)
    d1 = nrm((-0.2, (g1[1] - b.sh) / r, 0.8))
    for _ in range(3):
        S = f(d1)
        w = V3(g1[0] - S[0], g1[1] - S[1], 0)
        w[2] = np.sqrt(max(0.02, r * r - w @ w))
        d1 = nrm(w)
    d = slerp(d0, d1, s)
    return f(d) + r * d


STAG = lambda b, z=0.0: dict(
    LL=dict(at=(0.115 * b.k, 0.20 * b.k + z), yaw=6), RL=dict(at=(-0.125 * b.k, -0.27 * b.k + z), yaw=12, heel=22)
)  # split stance, left foot in front


@cabled(
    8,
    "Cable Crossover Fly",
    cam=24,
    pitch=6,
    alt=130,
    t=(0.4, 1.2, 0.5, 1.7),
    labels=("Start: arms wide", "Sweep down and together", "Hands meet, squeeze", "Open slowly"),
)
def fly_high(b, s, Z=-0.20, y1=-0.05, lean=11, out=(1, 0.05, -0.30), th1=(-0.10, 0.70, 0.75), fl=26, wr=14, l=0.190):
    k = b.k
    h = min(1.97, 1.90 * k)
    src = [Column(q * CROSS, Z, 0, h) for q in (1, -1)]
    p = dict(hip=(0, b.hip - 0.050 * k, -0.03 * k), pel=(lean,), spine=(3,), gaze=(0, -0.10, 1), **STAG(b))
    g = arc(b, p, (1, -0.02, -0.13), (0.056 * k, b.hip + y1 * k), s, fl, reach=mix(-6, 10, s))
    p["arms"] = dict(
        at=g,
        thumb=mix((0.15, 1, 0.35), th1, s),
        free=True,
        pole=mix((0.05, 0.10, -1), out, smooth(s)),
        r=R_GRIP,
        reach=mix(-6, 10, s),
        wrist=wr * smooth(s),
    )
    return p, [(src[0], handle("L", l)), (src[1], handle("R", l))], {"cab_cross": (V3(0, 0, Z), np.eye(3))}


@cabled(
    303,
    "Low-to-High Cable Fly",
    cam=24,
    pitch=6,
    alt=130,
    t=(0.4, 1.2, 0.5, 1.7),
    labels=("Start: arms low and wide", "Sweep up and together", "Hands meet at face height", "Lower slowly"),
)
def _(b, s):
    k = b.k
    src = [Column(q * CROSS, -0.46, 0, 0.17) for q in (1, -1)]
    p = dict(hip=(0, b.hip - 0.045 * k, -0.02 * k), pel=(6,), spine=(2,), gaze=(0, 0.05, 1), **STAG(b))
    g = arc(b, p, (0.72, -0.74, -0.14), (0.080, b.sh + 0.10 * k), s, 24, reach=mix(-6, 10, s))
    p["arms"] = dict(
        at=g,
        thumb=mix((0.80, 0.60, 0.25), (0.90, 0.45, 0.10), s),
        free=True,
        pole=mix((0.10, -0.15, -1), (0.75, -1, -0.10), smooth(s)),
        r=R_GRIP,
        reach=mix(-6, 10, s),
    )
    return p, [(src[0], handle("L")), (src[1], handle("R"))], {"cab_cross": (V3(0, 0, -0.46), np.eye(3))}


@cabled(
    323,
    "Cable Rear Delt Fly",
    cam=158,
    pitch=7,
    alt=-140,
    t=(0.4, 1.1, 0.5, 1.7),
    labels=("Start: cables crossed", "Open the arms", "Arms in line, squeeze", "Return slowly"),
)
def _(b, s):
    k = b.k
    Z = 0.92
    src = [Column(q * CROSS, Z, 180, b.sh + 0.05 * k) for q in (-1, 1)]
    p = dict(hip=(0, b.hip - 0.022 * k, -0.02 * k), pel=(4,), gaze=(0, 0.02, 1), legs=dict(at=(b.hw * 1.45, 0), yaw=12))
    g = arc(b, p, (1, -0.03, -0.10), (0.045 * k, b.sh + 0.005 * k), 1 - s, 18, reach=mix(8, -9, s))
    e = 0.042 * k * (1 - smooth(s))
    A = lambda q: dict(
        at=(q * g[0], g[1] + q * e, g[2] - (q < 0) * 0.02 * (1 - s)),
        thumb=(0, 1, 0),
        free=True,
        pole=mix((q * 0.9, -0.7, -0.1), (q * 0.10, -0.25, -1), smooth(s)),
        r=R_GRIP,
        reach=mix(8, -9, s),
    )
    p["L"] = A(1)
    p["R"] = A(-1)
    return p, [(src[0], handle("L")), (src[1], handle("R"))], {"cab_cross": (V3(0, 0, Z), RY(180))}


@cabled(
    36,
    "Cable Lateral Raise",
    cam=18,
    pitch=5,
    alt=142,
    t=(0.35, 1.1, 0.4, 1.7),
    labels=("Start: hand at the thigh", "Raise to the side", "Shoulder height", "Lower slowly"),
)
def _(b, s):
    k = b.k
    r = (b.L1 + b.L2 + b.hl * 0.82) * 0.955
    X = -(b.sw + np.sqrt(r * r - (0.17 * k) ** 2) * 0.96)
    src = Column(X, 0.20 * k, 90, 0.17)
    p = dict(hip=(0, b.hip - 0.010 * k, 0), spine=(0, -1.5 * s), gaze=(0, 0, 1), legs=dict(at=(b.hw * 1.35, 0), yaw=9))
    S = b.solve(dict(p, L=dict(dir=(0.9, -0.1, 0.3), flex=12, thumb=(0, 0.2, 1))))["shoulderL"]
    a = mix(-6, 88, s)
    u = nrm(
        (
            np.sin(a * D2R) * np.cos(20 * D2R) + 0.22 * (1 - s) ** 1.5,
            -np.cos(a * D2R),
            np.sin(max(a, 0) * D2R) * np.sin(20 * D2R) + 0.29 * (1 - s) ** 1.5,
        )
    )
    p["L"] = dict(
        dir=u,
        flex=mix(30, 14, s),
        fore=mix((-0.75, -0.1, 0.8), (0.10, -0.15, 1), smooth(s)),
        thumb=mix((-0.35, 0.1, 1), (-0.25, 0.30, 1), s),
        r=R_GRIP,
        shrug=mix(0, -3, s),
    )
    p["R"] = dict(
        at=(X + 0.010, b.sh - 0.17 * k, 0.20 * k), thumb=(0, 1, 0), hand=POST, r=0.044, pole=(-0.1, -1, -0.35)
    )
    return p, [(src, handle("L"))]


@cabled(
    322,
    "Cable Front Raise",
    cam=48,
    pitch=5,
    alt=95,
    t=(0.35, 1.1, 0.4, 1.7),
    labels=("Start: bar at the thighs", "Raise to the front", "Shoulder height", "Lower slowly"),
)
def _(b, s):
    k = b.k
    src = Column(0, -0.26 - 0.20 * k, 0, 0.17)
    p = dict(
        hip=(0, b.hip - 0.022 * k, -0.005), pel=(mix(1, -4, s),), gaze=(0, 0, 1), legs=dict(at=(b.hw * 1.75, 0), yaw=12)
    )
    x = 0.170 * k
    c = swing(b, p, x, mix(-75, 1, s), k=0.985)
    R = src.aim(c, EYE)
    p["arms"] = dict(
        at=c + V3(x, 0, 0), thumb=(-1, 0, 0), pole=mix((1, 0.0, -0.6), (1, -0.5, 0.0), s), r=R_BAR, shrug=mix(0, -2, s)
    )
    return p, [(src, held_bar("cab_bar", c, R, EYE))]


# ---------------------------------------------------------------- more triceps
@cabled(
    63,
    "Overhead Cable Rope Extension",
    cam=74,
    pitch=5,
    alt=-104,
    t=(0.4, 1.1, 0.45, 1.7),
    labels=("Start: hands behind the head", "Extend the arms", "Lock out, squeeze", "Bend the elbows slowly"),
)
def _(b, s):
    k = b.k
    src = Column(0, -0.70 * k - 0.06, 0, b.sh + 0.07 * k)
    p = dict(hip=(0, b.hip - 0.050 * k, -0.05 * k), pel=(20,), spine=(5,), gaze=(0, -0.05, 1), **STAG(b))
    a = 50.0
    u = V3(-0.02, np.cos(a * D2R), np.sin(a * D2R))
    e = smooth(s)
    p["arms"] = dict(
        dir=u,
        flex=mix(122, 7, s),
        fore=(mix(-0.12, 0.0, s), np.sin(a * D2R), -np.cos(a * D2R)),
        thumb=mix((-0.10, -0.90, -0.42), (-0.25, 0.77, -0.64), s),
        r=R_ROPE,
        dev=mix(10, 4, s),
    )
    return p, [(src, rope(-1, l=0.27))]


def on_thigh(
    b, o, side, t, out, tilt=0.30
):  # a hand propped on the thigh near the knee: point, palm and finger direction
    K, H = o["knee" + side], o["hipj" + side]
    d = nrm(K - H)
    n = V3(0, 1, 0.3)
    n = nrm(n - (n @ d) * d)
    return H + (K - H) * t + n * out, -n - tilt * d, d - tilt * n


@cabled(
    66,
    "Cable Triceps Kickback",
    cam=80,
    pitch=6,
    alt=100,
    t=(0.35, 0.9, 0.5, 1.4),
    labels=("Start: elbow bent, arm at your side", "Straighten the arm back", "Squeeze the triceps", "Bend slowly"),
)
def _(b, s):
    k = b.k
    x = 0.290 * k
    src = Column(x, 0.60 + 0.46 * k, 180, 0.34 * k)
    p = dict(
        hip=(0, b.hip - 0.095 * k, -0.21 * k),
        pel=(52,),
        head=(0, 0),
        gaze=(0, -0.55, 1),
        RL=dict(at=(-0.115 * k, 0.17 * k), yaw=5),
        LL=dict(at=(0.12 * k, -0.33 * k), yaw=12, heel=20),
    )
    p["L"] = dict(
        dir=(dict(male=0.22, female=0.33)[b.g], -0.30, -1),
        flex=mix(88, 5, s),
        fore=(0.10, -1, 0.30),
        thumb=mix((-0.8, 0, 0.8), (-1, 0, 0), s),
        r=R_GRIP,
        wrist=mix(0, 8, s),
    )
    o = b.solve(p)
    at, pm, fg = on_thigh(b, o, "R", 0.84, 0.086 * k)
    p["R"] = dict(at=at, palm=pm, fing=fg + V3(-0.12, 0, 0), hand="open", pole=(-1, 0.1, -0.3))
    return p, [(src, handle("L"))]


# ---------------------------------------------------------------- hips
@cabled(
    112,
    "Cable Glute Kickback",
    cam=74,
    pitch=6,
    alt=76,
    t=(0.35, 1.0, 0.5, 1.5),
    labels=("Start: leg under the hip", "Drive the heel back", "Squeeze the glute", "Return slowly"),
)
def _(b, s):
    k = b.k
    r = b.L1 + b.L2 + b.hl * 0.82
    Z = -0.055 * k + b.trunk * 0.30 + 0.02 + r * 0.83
    src = Column(0, Z, 180, 0.17)
    kn = 15
    h = b.ank + np.sqrt(b.T1**2 + b.T2**2 + 2 * b.T1 * b.T2 * np.cos(kn * D2R)) - 0.004
    a = mix(17, -37, s)
    fx = phase(s, (0, 42), (0.45, 34), (1, 11))
    u = V3(mix(0.03, 0.08, s), -np.cos(a * D2R), np.sin(a * D2R))
    p = dict(
        hip=(-0.030 * k, h, -0.055 * k),
        pel=(mix(17, 25, s),),
        spine=(mix(2, -3, s),),
        gaze=(0, -0.12, 1),
        RL=dict(at=(-0.100 * k, 0), yaw=5),
        LL=dict(thigh=u, flex=fx, point=mix(-20, 14, s)),
    )
    p["L"] = dict(at=(0.004, b.sh - 0.13 * k, Z), thumb=(0, 1, 0), hand=POST, r=0.040, pole=(0.9, -1, -0.2))
    p["R"] = dict(at=(-0.004, b.sh - 0.25 * k, Z), thumb=(0, 1, 0), hand=POST, r=0.040, pole=(-0.9, -1, -0.2))
    return p, [(src, cuff("L"))]


@cabled(
    369,
    "Cable Pull-Through",
    cam=66,
    pitch=6,
    alt=100,
    t=(0.4, 1.1, 0.5, 1.6),
    labels=(
        "Start: hinge at the hips",
        "Drive the hips forward",
        "Stand tall, squeeze the glutes",
        "Push the hips back",
    ),
)
def _(b, s):
    k = b.k
    src = Column(0, -0.60 - 0.42 * k, 0, 0.17)
    p = hinge(
        b,
        mix(60, -2, s),
        mix(30, 7, s),
        z=0.05,
        over=mix(0.05, -0.055, s),
        w=0.29 * k / b.hw,
        yaw=24,
        gaze=(0, mix(-0.55, -0.02, s), 1),
    )
    S, _o = shoulders(b, dict(p), reach=mix(12, 6, s), dir=(-0.25, -1, -0.3), thumb=(0, 0.2, 1))
    r = (b.L1 + b.L2 + b.hl * 0.82) * mix(0.995, 0.985, s)
    x = 0.052 * k
    z = mix(p["hip"][2] + 0.25 * k, p["hip"][2] + dict(male=0.205, female=0.175)[b.g], s)
    c = V3(x, S[1] - np.sqrt(r * r - (S[0] - x) ** 2 - (S[2] - z) ** 2), z)
    p["arms"] = dict(
        at=c,
        thumb=mix((0.10, -0.35, 1), (0.35, 0.35, 1), s),
        free=True,
        dev=mix(-6, 14, s),
        reach=mix(12, 6, s),
        pole=mix((0.6, 0.0, 0.6), (1, 0.0, 0.2), s),
        r=R_ROPE,
    )
    return p, [(src, rope(1, l=0.27))]


# ---------------------------------------------------------------- core
def kneel(
    b, y=0.018, back=9.0, x=0.115, sep=0.13
):  # knees and insteps on a mat, thighs leaning back by 'back' degrees. returns the middle of the hips and the legs
    k = b.k
    K = V3(sep * k, y + 0.057 * k, 0)
    d = np.sqrt(b.T1**2 - (K[0] - b.hw) ** 2)
    h = K + d * V3(0, np.cos(back * D2R), -np.sin(back * D2R))
    A = V3(x * k, y + 0.062 * k, 0)
    A[2] = -np.sqrt(b.T2**2 - (A[0] - K[0]) ** 2 - (A[1] - K[1]) ** 2)
    return V3(0, h[1], h[2]), dict(ank=A, Rf=RX(166), pole=(0, -0.25, 1), toe=0)


@cabled(
    132,
    "Kneeling Cable Crunch",
    cam=76,
    pitch=8,
    alt=-112,
    t=(0.4, 1.2, 0.5, 1.7),
    labels=("Start: lean in, rope at the head", "Curl the ribs to the hips", "Squeeze the abs", "Uncurl slowly"),
)
def _(b, s):
    k = b.k
    src = Column(0, 0.66 * k + 0.10, 180, min(1.97, 1.83 * k))
    H, L = kneel(b, back=mix(12, 20, s))
    p = dict(hip=H, pel=(mix(16, 28, s),), spine=(mix(4, 60, s),), low=True, head=(mix(2, 14, s), 0), legs=L)
    G, P = b.solve(p)["head"]
    f = lambda v: G @ np.asarray(v, float)
    p["arms"] = dict(
        at=P + f((0.132 * k, 0.050 * k, 0.045 * k)),
        thumb=f((-0.10, -1, -0.35)),
        free=True,
        pole=f((0.55, -0.55, 1)),
        r=R_ROPE,
        dev=6,
    )
    return p, [(src, rope(1, l=0.31))], {"mat": (V3(0, 0, -0.42), np.eye(3))}


TWO = (40, 58, 34, ((0.0, 0.70, 0.70), (-0.35, 0.80, 0.45), (-0.6, 0.75, 0.25)))  # second hand laid over the first one


def two_hands(
    c, ax, side, pl, pr, off=0.020, dn=0.020, **k
):  # both hands on one handle; side: the hand that lies on top of the other one (the one far from the cable)
    ax = nrm(ax)
    a = dict(at=c, thumb=ax, r=R_GRIP, **k)
    q = dict(at=np.asarray(c, float) - ax * dn, thumb=ax, r=R_GRIP + off, **k)
    q["hand"] = TWO
    return {"L": dict(a if side == "R" else q, pole=pl), "R": dict(q if side == "R" else a, pole=pr)}


@cabled(
    386,
    "Pallof Press",
    cam=48,
    pitch=12,
    alt=-60,
    t=(0.45, 1.0, 0.7, 1.2),
    labels=("Start: hands at the chest", "Press straight out", "Hold, resist the rotation", "Return with control"),
)
def _(b, s):
    k = b.k
    src = Column(-0.92 * k - 0.06, 0.17 * k, 90, 0.850 * b.sh)
    p = dict(
        hip=(0, b.hip - 0.027 * k, -0.030 * k), pel=(4,), gaze=(0, -0.02, 1), legs=dict(at=(b.hw * 1.75, 0), yaw=11)
    )
    S, _o = shoulders(b, p, dir=(-0.3, -0.35, 1), thumb=(0, 1, 0))
    y = 0.900 * b.sh  # level with the breastbone, all the way
    r = (b.L1 + b.L2 + b.hl * 0.82) * 0.955
    z0 = p["hip"][2] + b.front_chest + 0.075 * k
    z1 = S[2] + np.sqrt(r * r - S[0] ** 2 - (S[1] - y) ** 2)
    hold = lambda z, s: two_hands(
        V3(0, y, z),
        (0, 1, 0),
        "L",
        mix((1, -0.75, -0.3), (0.7, -1, 0), s),
        mix((-1, -0.75, -0.3), (-0.7, -1, 0), s),
        reach=8 * s,
    )
    z1 += taut(b, lambda q: dict(p, **hold(z1 + q, 1.0)), 9, side="R", n=9)
    p.update(hold(mix(z0, z1, s), s))
    return p, [(src, handle("R", 0.205))]


def in_front(
    b, p, d, k
):  # middle between two hands that are held out straight in front of the chest in the direction d
    o = b.solve(dict(p, L=dict(dir=d, flex=4, thumb=(0, 0, 1)), R=dict(dir=d, flex=4, thumb=(0, 0, 1))))
    A, B = o["shoulderL"], o["shoulderR"]
    M = (A + B) / 2
    r = (b.L1 + b.L2 + b.hl * 0.82) * k
    d = nrm(d)
    h = lambda S: (M - S) @ d
    return M + d * min(-h(S) + np.sqrt(max(0.01, r * r - (M - S) @ (M - S) + h(S) ** 2)) for S in (A, B)), M


@cabled(
    385,
    "Cable Woodchop",
    cam=22,
    pitch=7,
    alt=118,
    t=(0.4, 1.0, 0.45, 1.5),
    labels=("Start: arms up to the pulley", "Rotate and chop down", "Finish outside the knee", "Return with control"),
)
def _(b, s):
    k = b.k
    src = Column(-0.86 * k - 0.06, 0.70 * k, 90, min(1.97, 1.84 * k))
    e = smooth(s)
    u = s**1.6
    tw = mix(-40, 42, s)
    p = dict(
        hip=(mix(-0.045, 0.055, s) * k, b.hip - mix(0.045, 0.135, s) * k, -0.045 * k),
        pel=(mix(1, 29, u), 0, tw * 0.42),
        spine=(mix(-3, 12, u), mix(-3, 2, s), tw * 0.58),
        LL=dict(at=(0.235 * k, 0.0), yaw=mix(4, 20, s)),
        RL=dict(at=(-0.235 * k + 0.02 * k * e, 0.02 * k * e), yaw=mix(22, -28, s), heel=26 * e),
    )
    G = b.solve(p)["chest"][0]
    ph = mix(16, -35, s) * D2R
    D = G @ RY(mix(-5, 0, s) + 5 * np.sin(np.pi * s))
    d = D @ V3(0, np.sin(ph), np.cos(ph))
    c, M = in_front(b, p, d, 0.975)
    p["gaze"] = nrm((c - M) * [1, mix(1, 0.28, s), 1] + V3(0, 0.05, 0))
    v = lambda *a: G @ V3(*a)
    ax = rot(d, mix(48, 72, s * s)) @ D @ V3(0, np.cos(ph), -np.sin(ph))
    n = (
        np.cross(ax, d) * 0.040 * k
    )  # palms face each other, one strand of the rope in each hand, thumbs towards the cable
    dv = -14 * (1 - smooth(min(1, 2 * s)))
    p["L"] = dict(at=c + n, thumb=ax, dev=dv, pole=v(mix(0.8, 1.2, e), -1, 0), r=R_ROPE, reach=8 * s**3)
    p["R"] = dict(
        at=c - n, thumb=ax, dev=dv, pole=v(-0.85 - 0.25 * e, -1 + 0.35 * e, 0.25 * e), r=R_ROPE, reach=12 * s**3
    )
    return p, [(src, rope(-1, l=0.27))]
