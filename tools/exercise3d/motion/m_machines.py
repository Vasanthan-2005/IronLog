# exercises on strength machines
from moves import *
from gym_machines import *
import pv, functools

# ------------------------------------------------------------------ helpers: sitting on a seat with a back pad
HU = dict(male=0.074, female=0.097)
HB = dict(male=0.076, female=0.108)
BT = dict(
    male=0.0, female=3.0
)  # hip joint above the seat, in front of the back pad (times k); pelvis tilt that brings hips and shoulder blades onto the pad
hipup = (
    lambda b, sink=0.012, inc=0.0: (HU[b.g] + (0.010 if b.g == "female" else 0.006) * max(0.0, inc - 10) / 25) * b.k
    - sink
)
hipout = lambda b, sink=0.012: HB[b.g] * b.k - sink


def sit(b, seat, inc=10.0, hinge=None, z=None, up=0.0, **k):
    """sitting upright, back on a pad that leans back by inc degrees. hinge = depth where the pad's surface meets the seat (or z = depth of the hip joint). returns the pose; pose['hinge'] tells the depth"""
    c, s = np.cos(inc * D2R), np.sin(inc * D2R)
    hs = hipup(b, inc=inc) + up
    off = (hipout(b) - hs * s) / c
    z = hinge + off if z is None else z
    q = dict(hip=V3(0, seat + hs, z), pel=(-inc - BT[b.g],), spine=(2.0,), gaze=(0, -0.05, 1), hinge=z - off)
    q.update(k)
    return q


def thighs(
    b, p, knee, x=None, pole=(0, 1, 0)
):  # thigh direction (left side) from the hip joint to a knee at (height, depth); x = sideways
    H = np.asarray(p["hip"], float) + (RY((list(p["pel"]) + [0, 0, 0])[2]) @ RX(p["pel"][0])) @ V3(b.hw, 0, 0)
    x = b.hw if x is None else x
    d = V3(x - H[0], knee[0] - H[1], 0)
    d[2] = np.sqrt(max(1e-6, b.T1**2 - d[0] ** 2 - d[1] ** 2))
    return d


def lr(name, pos, R):
    return {name + "L": (np.asarray(pos, float), R), name + "R": (mir(pos), MX @ R @ MX)}  # mirrored pair of nodes


# skin in front of / behind the line knee - ankle at 80 % of its length (times k): where the rollers press
THF = dict(male=0.079, female=0.094)  # top of the thigh 9 cm above the knee joint


class Fit(dict):  # a value per athlete, measured on the current mesh when it is first needed
    def __init__(s, f):
        s.f = f

    def __missing__(s, g):
        s[g] = s.f(g)
        return s[g]


@functools.lru_cache(None)
def shins(g, r=0.050, t=0.80):
    """distance of a roller's contact from the line knee - ankle, in front and behind (times k): roller of radius r at the part t of the shin, socks included"""
    b = pv.body(g)
    o = b.solve(dict(hip=(0, 1.2, 0), legs=dict(thigh=(0, -1, 0), flex=1, pole=(0, 0, 1))))
    V, _ = pv.skin(g, o)
    A, K = o["ankleL"], o["kneeL"]
    u = nrm(A - K)
    n = nrm(V3(0, 0, 1) - u * u[2])
    q = V - (K + u * t * b.T2)
    a = q @ u
    m = (np.abs(a) < 0.8 * r) & (np.abs(q[:, 0]) < 0.07)
    a, z = a[m], (q @ n)[m]
    c = r - np.sqrt(r * r - a * a)
    return float((z - c).max() / b.k), float((-z - c).max() / b.k)


SHF = Fit(lambda g: shins(g)[0])
SHB = Fit(lambda g: shins(g)[1])


def on_lever(ang, L, need, rol):
    """lever angle and position along the lever so that a roller sitting 'rol' beside the lever line is 'need' beside the limb line, L away from the joint"""
    Lp = np.sqrt(L * L + need * need - rol * rol)
    return Lp, ang + np.degrees(np.arctan2(need, L) - np.arctan2(rol, Lp))


# ------------------------------------------------------------------ 86 leg extension, 100 seated leg curl
LEGT = (-0.660, 0, 0.120)  # place of the weight stack, open side towards the seat


def kneeseat(b, inc=LEGINC, **k):  # hip placed so that the knee joint is on the machine's pivot
    hy = LSEAT + hipup(b)
    z = KNEE[1] - np.sqrt(b.T1**2 - (KNEE[0] - hy) ** 2)
    return sit(b, LSEAT, inc, z=z, **k)


def shin_angle(o):
    v = o["ankleL"] - o["kneeL"]
    return np.degrees(np.arctan2(v[2], -v[1]))  # 0 = hanging straight down, 90 = leg straight


SEATGRIP = lambda b: dict(
    at=(0.262, 0.582, 0.100 if b.g == "male" else 0.082), thumb=(0, 0, 1), pole=(0.35, -0.2, -1), r=0.0165
)


def kneemachine(b, fx, fx0, back, point=0.0):
    """pose and equipment for a knee angle fx; fx0 = angle at which the weight rests; back = roller behind the ankles"""
    p = kneeseat(b, arms=SEATGRIP(b))
    u = thighs(b, p, KNEE)
    p["legs"] = dict(thigh=u, flex=fx, pole=(0, 1, 0), point=point)
    piv = V3(0, *KNEE)
    q = {}

    def geo(o):
        return on_lever(
            shin_angle(o),
            0.80 * b.T2,
            (-(SHB[b.g] * b.k + RROLL - 0.010) if back else SHF[b.g] * b.k + RROLL - 0.008),
            -ROLB if back else ROLF,
        )

    def lever(o):
        return piv, RX(-geo(o)[1])

    def roller(o):
        L, a = geo(o)
        return piv + RX(-a) @ V3(0, -L, 0), RX(-a)

    zc = KNEE[1] + (-1 if back else 1) * (CAMR + 0.003)
    return p, {
        "legx_frame": ((0, 0, 0), I3),
        "legx_back": ((0, LSEAT, p["hinge"]), I3),
        "legx_lever": lever,
        ("legc_roller" if back else "legx_roller"): roller,
        "mc_pbox": ((CAMX, 0, zc), I3),
        **stack(LEGT, RY(90), CAMR * abs(fx - fx0) * D2R),
        "cable#2": line((CAMX, PBOX - 0.005, zc), (CAMX, KNEE[0], zc)),
    }


@move(
    86,
    "Seated Leg Extension",
    cam=58,
    pitch=8,
    t=(0.35, 1.1, 0.5, 1.7),
    labels=("Start: shins behind the roller", "Extend the knees", "Squeeze the quads", "Lower with control"),
    alt=50,
)
def _(b, s):
    return kneemachine(b, mix(102, 4, s), 108, False, mix(8, 0, s))


@move(
    100,
    "Seated Leg Curl",
    cam=58,
    pitch=8,
    t=(0.35, 1.2, 0.45, 1.7),
    labels=("Start: legs almost straight", "Pull the heels under the seat", "Squeeze the hamstrings", "Return slowly"),
    alt=50,
)
def _(b, s):
    p, q = kneemachine(b, mix(6, 112, s), 2, True, mix(0, -4, s))
    yt = KNEE[0] + THF[b.g] * b.k + 0.058 - 0.012
    q.update({"legc_sleeve": ((0, 0, 0), I3), "legc_clamp": ((0, yt, CLZ), I3)})
    return p, q


# ------------------------------------------------------------------ 99 lying leg curl
FH = dict(male=0.112, female=0.106)
LYH = dict(male=0.751, female=0.724)  # front of the pelvis; height of the hip joint


def lying(b, fx, fx0=0.0):
    k = b.k
    hy = LYH[b.g]
    yk, zk = KNEEL
    hz = zk + np.sqrt(b.T1**2 - (hy - yk) ** 2)
    th = 98.0
    hinge = hz + 0.030 * k
    piv = V3(0, yk, zk)
    p = dict(
        hip=(0, hy, hz),
        pel=(th,),
        spine=(-2.0,),
        gaze=(0, -1.0, 0.75),
        arms=dict(at=(0.188, CTOP - 0.318, hinge + 0.545), thumb=(-1, 0, 0), pole=(1, 0.0, -0.7), r=0.0165),
        legs=dict(thigh=(0, yk - hy, zk - hz), flex=fx, pole=(0, -1, 0), point=mix(6, 0, clamp(fx / 60))),
    )

    def geo(o):
        return on_lever(shin_angle(o), 0.80 * b.T2, -(SHB[b.g] * k + RROLL - 0.010), -ROLB)

    def lever(o):
        return piv, RX(-geo(o)[1])

    def roller(o):
        L, a = geo(o)
        return piv + RX(-a) @ V3(0, -L, 0), RX(-a)

    zc = zk - CAMR - 0.003
    return p, {
        "lyc_frame": ((0, 0, 0), I3),
        "lyc_chest": ((0, CTOP, hinge), I3),
        "legx_lever": lever,
        "legc_roller": roller,
        "mc_pbox": ((CAMX, 0, zc), I3),
        **stack((TOWX, 0, -0.10), RY(90), CAMR * (fx - fx0) * D2R),
        "cable#2": line((CAMX, PBOX - 0.005, zc), (CAMX, yk, zc)),
    }


@move(
    99,
    "Lying Leg Curl",
    cam=118,
    pitch=14,
    t=(0.35, 1.1, 0.4, 1.7),
    labels=("Start: legs almost straight", "Curl the heels up", "Squeeze the hamstrings", "Lower with control"),
    alt=-75,
)
def _(b, s):
    return lying(b, mix(4, 124, s))


# ------------------------------------------------------------------ 367 standing leg curl: the right leg works
@move(
    367,
    "Standing Leg Curl",
    cam=148,
    pitch=8,
    t=(0.35, 1.0, 0.4, 1.6),
    labels=("Start: thighs on the pad", "Curl the heel up", "Squeeze the hamstrings", "Lower with control"),
    alt=-90,
)
def _(b, s):
    k = b.k
    yk, zk = KNEES
    fx = mix(7, 116, s)
    z = STPAD[1] - k * dict(male=0.133, female=0.118)[b.g] + 0.013
    dz = z - zk
    hy = yk + np.sqrt(b.T1**2 - dz * dz)
    step = hy - (b.ank + 0.9975 * b.leg)
    piv = V3(0, yk, zk)
    m = V3(*STGRIP[0]) * 0.5 + V3(*STGRIP[1]) * 0.5
    ax = nrm(V3(*STGRIP[1]) - V3(*STGRIP[0]))
    p = dict(
        hip=(0, hy, z),
        pel=(9.0,),
        spine=(3.0,),
        gaze=(0, -0.12, 1),
        arms=dict(at=m, thumb=ax, pole=(0.55, -1, -0.25), r=0.0175),
        LL=dict(at=(b.hw * 1.0, -0.004), yaw=5, y=step),
        RL=dict(thigh=(0, yk - hy, zk - z), flex=fx, pole=(0, 0, 1), point=mix(-4, 0, s)),
    )

    def geo(o):
        v = o["ankleR"] - o["kneeR"]
        return on_lever(np.degrees(np.arctan2(v[2], -v[1])), 0.80 * b.T2, -(SHB[b.g] * k + RROLL - 0.010), -ROLB)

    def lever(o):
        return piv, RX(-geo(o)[1])

    def roller(o):
        L, a = geo(o)
        return piv + RX(-a) @ V3(0, -L, 0), RX(-a)

    zc = zk - CAMR - 0.003
    return p, {
        "stc_frame": ((0, 0, 0), I3),
        "stc_step": ((0, step, 0), I3),
        "legx_lever": lever,
        "legc_roller1": roller,
        "mc_pbox": ((CAMX, 0, zc), I3),
        **stack((TOWX, 0, 0.42), RY(90), CAMR * fx * D2R),
        "cable#2": line((CAMX, PBOX - 0.005, zc), (CAMX, yk, zc)),
    }


# ------------------------------------------------------------------ 113 hip abduction, 119 hip adduction
KSO = dict(male=0.073, female=0.072)
KSI = dict(male=0.090, female=0.076)  # outer / inner surface of the thigh 72 % on the way to the knee


def hipmachine(b, al, al0, out):
    """al = opening angle of each thigh; al0 = angle at which the weight rests; out = pads outside (abduction)"""
    k = b.k
    hy = HSEAT + hipup(b)
    H = V3(b.hw, hy, 0)
    fx = 63.0
    u = V3(np.sin(al * D2R), -0.012 / b.T1, np.cos(al * D2R))
    p = sit(
        b,
        HSEAT,
        HIPINC,
        z=0.0,
        arms=dict(at=(0.285, 0.605, -0.015), thumb=(0, 0, 1), pole=(0.55, -0.1, -1), r=0.0165),
        legs=dict(thigh=u, flex=fx, pole=(0, 1, 0), point=10),
    )
    p["gaze"] = (0, -0.08, 1)
    off = (KSO if out else KSI)[b.g] * k - 0.011
    n = V3(np.cos(al * D2R), 0, -np.sin(al * D2R))
    Q = H + u * b.T1 * 0.72 + n * off * (1 if out else -1) - V3(HIPX, 0, 0)
    xp = 0.066 if out else -0.078  # where the pad's surface lies in the lever's frame
    r = np.hypot(Q[0], Q[2])
    lam = np.degrees(np.arctan2(Q[0], Q[2]) - np.arcsin(xp / r))
    R = RY(lam)
    A = V3(HIPX, 0, 0)
    F = nrm(u - V3(0, u[1], 0))
    an = H + u * b.T1
    f = nrm(np.cos(fx * D2R) * u - np.sin(fx * D2R) * nrm(V3(0, 1, 0) - u * u[1]))
    an = an + b.T2 * f
    L = R.T @ (an - A)
    tl = 90 - fx - 10  # ankle in the lever's frame; tilt of the foot rest
    c = V3(0, L[1], L[2]) + RX(-tl) @ V3(0, -b.ank + (0.005 if b.g == "male" else 0.008), 0.045 * k)
    hr = np.interp(c[2], [0, 1], [0, 1])
    rise = abs(lam - al0) * D2R * HIPCAM * 2 + 0.01
    q = {
        "hip_frame": ((0, 0, 0), I3),
        "hip_back": ((0, HSEAT, p["hinge"]), I3),
        **lr("hip_lever", A, R),
        **lr("hip_padout" if out else "hip_padin", A + R @ V3(xp, HPAD[0], HPAD[1]), R),
        **lr("hip_rest", A + R @ c, R @ RX(-tl)),
        **stack((0, 0, -0.86), I3, rise),
    }
    x = HIPX + (-1 if out else 1) * (HIPCAM + 0.003)
    y = 0.362
    q["cable#2"] = line((x, y, 0), (x if out else 0.075, y, -0.29))
    q["cable#3"] = line((-x, y, 0), (-x if out else -0.075, y, -0.29))
    p["_rest"] = c
    return p, q


@move(
    113,
    "Seated Hip Abduction Machine",
    cam=28,
    pitch=14,
    t=(0.35, 1.1, 0.4, 1.6),
    labels=("Start: knees together", "Press the knees apart", "Squeeze the glutes", "Return slowly"),
    alt=60,
)
def _(b, s):
    return hipmachine(b, mix(5, 43, s), 0, True)


@move(
    119,
    "Seated Hip Adduction Machine",
    cam=28,
    pitch=14,
    t=(0.35, 1.1, 0.4, 1.6),
    labels=("Start: legs open", "Squeeze the knees together", "Hold", "Open slowly"),
    alt=60,
)
def _(b, s):
    return hipmachine(b, mix(42, 11, s), 46, False)


# ------------------------------------------------------------------ seated upper-body machines
def steps(z, h, split):  # foot platform for shorter athletes: in one piece, or one on each side of a post in the middle
    return (
        {}
        if not h
        else (
            {"mc_step": ((0.155, 0, z), I3, (0.42, h, 1)), "mc_step#2": ((-0.155, 0, z), I3, (0.42, h, 1))}
            if split
            else {"mc_step": ((0, 0, z), I3, (1, h, 1))}
        )
    )


def feet(b, p, x=0.165, yaw=12.0, fwd=0.93, split=False, **k):
    """feet flat below / in front of the knees; a platform is put under them when the thighs would slope down too much. returns legs, equipment"""
    H = p["hip"]
    h = H[1] - b.T1 * 0.07 - (b.ank + b.T2)
    h = 0.0 if h < 0.03 else float(np.round(h, 3))
    z = H[2] + b.T1 * fwd
    return dict(at=(x * b.k, z), yaw=yaw, y=h, pole=(0.18, 0.3, 1), **k), steps(z + 0.05 * b.k, h, split)


def lift(r, a, n=2):
    return (
        0.012 + n * r * abs(float(a)) * D2R
    )  # rise of a weight stack when a cable disc of radius r turns by a degrees; n=2: the cable ends at a moving pulley block inside the pulley box


def rising(pos, R, f):
    return {
        n: (lambda o, n=n: stack(pos, R, f(o))[n]) for n in ("mc_tower", "mc_stack", "cable")
    }  # weight stack whose rise follows from the solved pose


def once(key, b, f):  # value that is worked out once per athlete
    if (key, b.g) not in _RNG:
        _RNG[key, b.g] = f()
    return _RNG[key, b.g]


def station(b, seat, **k):
    """pose on the station with the seat at the given height, feet flat on the floor or the foot platform; equipment of the station without its weight stack"""
    hinge = -(seat - SREF) * np.tan(SINC * D2R)
    p = sit(b, seat, SINC, hinge=hinge)
    p["legs"], q = feet(b, p)
    p.update(k)
    return p, {"mc_station": ((0, 0, 0), I3), "mc_seat": ((0, seat, 0.0), I3), **q}


def swing(piv, ax, loc, sel, val, lo=-90.0, hi=90.0):
    """angle about the axis ax through piv at which the lever's point loc has the coordinate val along sel (monotonic between lo and hi)"""
    f = lambda a: float(sel @ (piv + rot(ax, a) @ loc)) - val
    a, c = lo, hi
    fa = f(a)
    for _ in range(40):
        m = (a + c) / 2
        if (f(m) > 0) == (fa > 0):
            a = m
        else:
            c = m
    return (a + c) / 2


elbow = lambda o, q="L": float(
    np.degrees(
        np.arccos(np.clip(nrm(o["elbow" + q] - o["shoulder" + q]) @ nrm(o["wrist" + q] - o["elbow" + q]), -1, 1))
    )
)  # elbow flexion, 0 = straight
_RNG = {}


def reach_to(key, b, f, lo, hi, val, meas=elbow, n=20):
    """parameter at which the measured angle of the solved pose f(parameter) has the value val (the solution closest to lo); remembered per athlete"""
    if (key, b.g) not in _RNG:
        g = lambda a: meas(b.solve(f(a))) - val
        a, fa = lo, g(lo)
        best = (abs(fa), lo)
        c = None
        for x in np.linspace(lo, hi, n + 1)[1:]:
            fx = g(x)
            best = min(best, (abs(fx), x))
            if (fx > 0) != (fa > 0):
                c = x
                break
            a, fa = x, fx
        if c is not None:
            for _ in range(18):
                m = (a + c) / 2
                if (g(m) > 0) == (fa > 0):
                    a = m
                else:
                    c = m
        _RNG[key, b.g] = best[1] if c is None else (a + c) / 2
    return _RNG[key, b.g]


# 10 chest press
CPAX = V3(np.cos(CPB * D2R), 0, np.sin(CPB * D2R))
CPSEAT = dict(male=0.480, female=0.530)


@move(
    10,
    "Machine Chest Press",
    cam=52,
    pitch=10,
    t=(0.35, 1.1, 0.35, 1.6),
    labels=("Start: handles at mid-chest", "Press forward", "Arms almost straight", "Return with control"),
    alt=-100,
)
def _(b, s):
    m = b.g == "male"
    g = V3(-0.095 if m else -0.130, CPR, 0)

    def pose(a):
        R = rot(CPAX, a)
        return dict(at=CPP + R @ g, thumb=R @ V3(-1, 0, 0), pole=(1, -0.62, -0.25), r=0.0185)

    p, q = station(b, CPSEAT[b.g])
    a0 = swing(CPP, CPAX, g, V3(0, 0, 1), 0.245 if m else 0.200, -40, 40)
    a1 = reach_to(10, b, lambda a: dict(p, arms=pose(a)), 0.0, 30.0, 15.0)
    a = mix(a0, a1, s)
    p["arms"] = pose(a)
    x = CPP[0] - 0.040
    zc = CPP[2] - CPC - 0.003
    q.update(
        {
            **stack((0, 0, STOW), I3, lift(CPC, a - a0)),
            "cp_side": ((0, 0, 0), I3),
            **lr("cp_lever", CPP, rot(CPAX, a)),
            "mc_pbox": ((x, 0, zc), I3),
            "mc_pbox#2": ((-x, 0, zc), I3),
            "cable#2": line((x, PBOX - 0.005, zc), (x, CPP[1], zc)),
            "cable#3": line((-x, PBOX - 0.005, zc), (-x, CPP[1], zc)),
        }
    )
    return p, q


# 42 shoulder press, 302 incline press: both arms on one axle; lever angle 0 = horizontal, positive = down
def axle(b, s, P, R, x, a0, key, p, pole, lo, tz, flex=14.0, r=0.0185):
    def pose(a):
        Q = RX(a)
        return dict(at=P + Q @ V3(x, 0, R), thumb=Q @ V3(-1, 0, 0), pole=pole, r=r)

    a1 = reach_to(key, b, lambda a: dict(p, arms=pose(a)), a0 - 8, lo, flex)
    a = mix(a0, a1, s)
    p["arms"] = pose(a)
    zc = P[2] + AXC + 0.003
    return a, {
        **stack((0, 0, tz), I3, lift(AXC, a - a0)),
        "mc_pbox": ((0, 0, zc), I3),
        "cable#2": line((0, PBOX - 0.005, zc), (0, P[1], zc)),
    }


SPSEAT = dict(male=0.470, female=0.525)


@move(
    42,
    "Machine Shoulder Press",
    cam=38,
    pitch=6,
    t=(0.35, 1.1, 0.35, 1.6),
    labels=("Start: handles at ear height", "Press up", "Arms almost straight", "Lower with control"),
    alt=100,
)
def _(b, s):
    m = b.g == "male"
    p, q = station(b, SPSEAT[b.g])
    a, c = axle(b, s, SPP, SPR, SPX - (0.075 if m else 0.125), 14.0 if m else 16.5, 42, p, (1, -1, 0.15), -50, STOW)
    q.update({"sp_post": ((0, 0, 0), I3), "sp_lever": (SPP, RX(a)), **c})
    return p, q


IPSEAT = dict(male=0.450, female=0.500)


@move(
    302,
    "Incline Machine Chest Press",
    cam=48,
    pitch=8,
    t=(0.35, 1.1, 0.35, 1.6),
    labels=("Start: handles at the upper chest", "Press up and forward", "Arms almost straight", "Lower with control"),
    alt=-100,
)
def _(b, s):
    m = b.g == "male"
    seat = IPSEAT[b.g]
    hinge = -(seat - SREF) * np.tan(IINC * D2R)
    p = sit(b, seat, IINC, hinge=hinge)
    if not m:
        p["pel"] = (p["pel"][0] - 4.5,)  # her shoulder blades on the pad
    p["legs"], q = feet(b, p)
    p["gaze"] = (0, 0.05, 1)
    a, c = axle(b, s, IPP, IPR, IPX - (0.075 if m else 0.125), 38.0 if m else 39.5, 302, p, (1, -0.8, -0.1), -20, -0.96)
    q.update({"ip_frame": ((0, 0, 0), I3), "mc_seat": ((0, seat, 0), I3), "ip_lever": (IPP, RX(a)), **c})
    return p, q


# 37 lateral raise: the arms are described, the levers follow the pads on the upper arms
LRSEAT = dict(male=0.490, female=0.543)


def follow(f, lo, hi, n=26):  # zero of a monotonic function
    fa = f(lo)
    for _ in range(n):
        m = (lo + hi) / 2
        if (f(m) > 0) == (fa > 0):
            lo = m
        else:
            hi = m
    return (lo + hi) / 2


@move(
    37,
    "Machine Lateral Raise",
    cam=22,
    pitch=6,
    t=(0.35, 1.0, 0.35, 1.6),
    labels=("Start: elbows at the sides", "Raise the elbows", "Upper arms level", "Lower slowly"),
    alt=-68,
)
def _(b, s):
    k = b.k
    p, q = station(b, LRSEAT[b.g])
    off = 0.036 * k - 0.007
    P = LRP

    def arms(s):
        a = mix(17, 86, s)
        u = V3(np.sin(a * D2R), -np.cos(a * D2R), 0.10)
        return float(a), dict(
            dir=u, flex=mix(88, 84, s), fore=mix((-0.20, 0.10, 1), (0.0, -0.05, 1), s), thumb=-u, hand="bar", r=0.0185
        )

    def lev(o, a):  # lever angle at which the pad lies on the outer side of the upper arm
        S, E = o["shoulderL"], o["elbowL"]
        d = nrm((E - S) * [1, 1, 0])
        n = V3(-d[1], d[0], 0)
        return follow(lambda q: (P + RZ(q) @ V3(0.040, -0.205, 0) - S) @ n - off, a - 35, a + 35)

    a, p["arms"] = arms(s)
    a0 = once("37", b, lambda: lev(b.solve(dict(p, arms=arms(0.0)[1])), 17.0))

    def lever(o):
        return P, RZ(lev(o, a))

    def grip_(o):
        R = RZ(lev(o, a))
        h = R.T @ (o["handL"][1] - P)
        return P + R @ V3(h[0], -0.265, h[2]), R

    f = lambda fn: (lambda o: (mir(fn(o)[0]), MX @ fn(o)[1] @ MX))
    q.update(
        {
            **rising((0, 0, STOW), I3, lambda o: lift(LRC, lev(o, a) - a0)),
            "lr_post": ((0, 0, 0), I3),
            "lr_leverL": lever,
            "lr_leverR": f(lever),
            "lr_gripL": grip_,
            "lr_gripR": f(grip_),
        }
    )
    return p, q


# 11 pec deck fly, 39 reverse fly
def turned_(q, R, off=(0, 0, 0)):  # the whole machine placed elsewhere
    off = np.asarray(off, float)
    T = lambda v: (R @ np.asarray(v[0], float) + off, R @ np.asarray(v[1], float), *v[2:])
    return {n: ((lambda o, v=v: T(v(o))) if callable(v) else T(v)) for n, v in q.items()}


def pecdeck(b, psi, rho, seat, rise, outer, feet_=True):
    """equipment in the machine's own frame (pad behind the seat); psi = angle of the levers, 0 = sideways, 90 = to the front (+z)"""
    x, y, z = PDP
    R = RY(-psi)
    q = {
        "pd_frame": ((0, 0, 0), I3),
        "mc_seat": ((0, seat, 0), I3),
        "pd_arm": (PDP, R),
        "pd_arm#2": (mir(PDP), RY(180 + psi)),
        "pd_handle": (PDP + R @ V3(rho, 0, 0), R),
        "pd_handle#2": (mir(PDP + R @ V3(rho, 0, 0)), RY(180 + psi)),
        **stack((0, 0, STOW), I3, rise),
    }
    s = 1 if outer else -1
    c = x + s * (PDC + 0.003)
    q["cable#2"] = line((c, y + 0.055, z), (0.09, y + 0.055, -0.30))
    q["cable#3"] = line((-c, y + 0.055, z), (-0.09, y + 0.055, -0.30))
    return q


def flyarms(
    psi, rho, turn=1.0, down=0.35
):  # hands on the upright grips; the elbows point away from the middle of the circle. turn=-1: the athlete faces the machine
    R = RY(-psi)
    return dict(
        at=PDP * [1, 1, turn] + R @ V3(rho, 0, 0) - [0, PDG, 0], thumb=(0, 1, 0), pole=R @ V3(0, -down, -1), r=0.0185
    )


PDSEAT = dict(male=0.465, female=0.500)


@move(
    11,
    "Pec Deck Machine Fly",
    cam=26,
    pitch=10,
    t=(0.35, 1.1, 0.4, 1.7),
    labels=("Start: arms open, elbows soft", "Bring the hands together", "Squeeze the chest", "Open slowly"),
    alt=-70,
)
def _(b, s):
    seat = PDSEAT[b.g]
    p, _q = station(b, seat)
    leg = _q.get("mc_step")
    rho = min(reach_to(f"11{a}", b, lambda r: dict(p, arms=flyarms(a, r)), 0.30, 0.70, 15.0) for a in (-2, 30, 60, 95))
    e = min(np.degrees(np.arccos((0.052 - PDP[0]) / rho)), np.degrees(np.arccos((0.030 - PDP[0]) / 0.704)))
    psi = mix(-2, e, s)
    p["arms"] = flyarms(psi, rho)
    q = pecdeck(b, psi, rho, seat, lift(PDC, psi + 2), True)
    if leg:
        q["mc_step"] = leg
    return p, q


def sit_front(
    b, seat, inc, sink=0.010, **k
):  # sitting with the chest on the pad: athlete faces +z, the pad's plane leans away from the athlete by inc
    c, s = np.cos(inc * D2R), np.sin(inc * D2R)
    hy = seat + hipup(b)
    z = ((hy - SREF) * s - (b.front_chest - sink)) / c
    q = dict(hip=V3(0, hy, z), pel=(inc,), spine=(0.0,), gaze=(0, 0, 1))
    q.update(k)
    return q


@move(
    39,
    "Reverse Pec Deck Fly",
    cam=152,
    pitch=10,
    t=(0.35, 1.1, 0.4, 1.6),
    labels=("Start: arms in front, chest on the pad", "Open the arms wide", "Squeeze the rear delts", "Return slowly"),
    alt=70,
)
def _(b, s):
    seat = dict(male=0.462, female=0.492)[b.g]
    k = b.k
    p = sit_front(b, seat, SINC)
    H = p["hip"]
    an = 30 * D2R
    p["legs"] = dict(at=(b.hw + b.T1 * np.sin(an) * 0.98, H[2] + b.T1 * np.cos(an) * 0.93), yaw=24, pole=(0.55, 0.4, 1))
    rho = min(
        reach_to(f"39{a}", b, lambda r: dict(p, arms=flyarms(a, r, -1)), 0.30, 0.70, 16.0) for a in (-4, 30, 60, 86)
    )
    psi = mix(86, -4, s)
    p["arms"] = flyarms(psi, rho, -1)
    return p, turned_(pecdeck(b, -psi, rho, seat, lift(PDC, psi - 86), False), RY(180))


# ------------------------------------------------------------------ 84 leg press at 45 degrees, 122 calf raise on it
def lp_seat(b):  # reclined between back pad and seat: hip joint from the distances to both pads
    hb = hipout(b)
    hs = hipup(b, inc=30)
    A = np.array([[np.sin(LPINC * D2R), np.cos(LPINC * D2R)], [np.cos(LPSEAT * D2R), -np.sin(LPSEAT * D2R)]])
    y, z = np.linalg.solve(A, [hb, hs])
    return dict(
        hip=LP0 + V3(0, y, z),
        pel=(-LPINC - BT[b.g],),
        spine=(4.0,),
        gaze=(0, 0.22, 1),
        arms=dict(
            at=(LPG[0] + LPG[1]) * 0.5 + (LPG[1] - LPG[0]) * 0.02,
            thumb=nrm(LPG[1] - LPG[0]),
            pole=(0.8, 0.1, -1),
            r=0.0185,
        ),
    )


def horns(P, R, h):  # plates on the left and right horn of a sled
    return {"mc_plates": (P + R @ h, R), "mc_plates#2": (P + R @ mir(h), R @ RY(180))}


def legpress(u):
    P = slope(u, LPV)
    return {"lp_frame": ((0, 0, 0), I3), "lp_sled": (P, LPS), **horns(P, LPS, LPH)}


def sledfeet(b, p, x, v, yaw, knee=None, heel=0.0, pole=(0.45, 1, 0.3)):
    """feet on the plate, balls of the feet at x and v (slope coordinates); knee = wanted knee angle. returns the leg description and u of the plate's surface"""
    F = LPS @ RY(yaw - 4) @ RX(heel)
    bl = LPS @ RY(yaw - 4) @ b.ball
    up = F @ (V3(0, b.ank, 0) - b.ball)
    D = np.sqrt(b.T1**2 + b.T2**2 + 2 * b.T1 * b.T2 * np.cos(knee * D2R))
    H = np.asarray(p["hip"], float) + RX(p["pel"][0]) @ V3(b.hw, 0, 0)
    ank = lambda u: slope(u, v, x) + up  # the ball lies on the plate
    u = follow(lambda u: np.linalg.norm(ank(u) - H) - D, 0.35, 2.2)
    return dict(ank=ank(u), Rf=F, pole=pole, toe=-heel), u


@move(
    84,
    "45-Degree Leg Press",
    cam=76,
    pitch=10,
    t=(0.35, 1.5, 0.25, 1.2),
    labels=(
        "Start: legs extended, knees soft",
        "Lower the sled",
        "Bottom: knees at 90 degrees",
        "Press through the heels",
    ),
    alt=-120,
)
def _(b, s):
    k = b.k
    p = lp_seat(b)
    vh = unslope(p["hip"])[1]
    v = vh - 0.045 * k
    d0, d1 = [sledfeet(b, p, 0.155 * k, v + 0.10 * k, 14, kn)[1] for kn in (9.0, 98.0)]
    u = mix(d0, d1, s)
    kn = follow(lambda q: sledfeet(b, p, 0.155 * k, v + 0.10 * k, 14, q)[1] - u, 2.0, 125.0)
    p["legs"], _u = sledfeet(b, p, 0.155 * k, v + 0.10 * k, 14, kn)
    return p, legpress(u)


@move(
    122,
    "Leg Press Calf Raise",
    cam=112,
    pitch=12,
    t=(0.35, 0.9, 0.45, 1.2),
    labels=("Start: heels lowered", "Press with the balls of the feet", "Squeeze the calves", "Lower the heels"),
    alt=60,
)
def _(b, s):
    k = b.k
    p = lp_seat(b)
    vb = LPV - 0.280 + 0.030 * k
    h = mix(-24, 34, s)
    p["legs"], u = sledfeet(b, p, 0.120 * k, vb, 8, 5.0, h, pole=(0.15, 1, 0.3))
    return p, legpress(u)


# ------------------------------------------------------------------ 85 hack squat
def shoulder_top(key, b, p, S, up, out, x, d, press=0.009):
    """height (along up) over the point S between the shoulder joints at which the middle of a sloping shoulder pad sits: x = its distance from the middle plane, d = its depth from S along out. measured once per athlete on the skin in the pose p"""
    if (key, b.g) not in _RNG:
        o = b.solve(p)
        V, _ = pv.skin(b.g, o)
        me = pv.mesh(b.g)
        j = me["ji"][np.arange(len(V)), me["jw"].argmax(1)]
        q = (V - np.asarray(S, float))[
            np.isin(
                j,
                [
                    IDX[n]
                    for n in (
                        "neck01",
                        "neck02",
                        "spine01",
                        "spine02",
                        "clavicle.L",
                        "shoulder01.L",
                        "upperarm01.L",
                        "upperarm02.L",
                    )
                ],
            )
        ]
        c, t = np.cos(SPT * D2R), np.tan(SPT * D2R)
        m = (np.abs(q[:, 0] - x) < SPW / 2 * c - 0.008) & (np.abs(q @ out - d) < SPD / 2 - 0.008)
        _RNG[key, b.g] = float((q[m] @ up + (q[m][:, 0] - x) * t).max() - press / c)
    return _RNG[key, b.g]


@move(
    85,
    "Hack Squat Machine",
    cam=64,
    pitch=8,
    t=(0.35, 1.6, 0.25, 1.3),
    labels=(
        "Start: back flat on the pad",
        "Lower under control",
        "Bottom: thighs parallel to the plate",
        "Drive through mid-foot",
    ),
    alt=-110,
)
def _(b, s):
    k = b.k
    kn0, kn1 = 8.0, 104.0
    A = HSP + RX(-HSTILT) @ V3(0.165 * k, b.ank + 0.002, -0.055 + (0.0 if b.g == "male" else 0.012))
    T = RX(-HSTILT) @ RY(12 - 4)
    w0 = float((HS0 - HSW * 0.260) @ HSW) + hipout(b)
    D = lambda q: np.sqrt(b.T1**2 + b.T2**2 + 2 * b.T1 * b.T2 * np.cos(q * D2R))
    H = lambda u: V3(b.hw, 0, 0) + HSU * u + HSW * w0
    uo = lambda q: follow(lambda u: np.linalg.norm(H(u) - A) - D(q), float(HS0 @ HSU) + 0.15, float(HS0 @ HSU) + 1.1)
    u = mix(uo(kn0), uo(kn1), s)
    hip = HSU * u + HSW * w0
    p = dict(
        hip=hip,
        pel=(-45.0 - BT[b.g],),
        spine=(2.0,),
        gaze=(0, 0.30, 1),
        legs=dict(ank=A, Rf=T, pole=T @ V3(0.12, 0.2, 1)),
    )
    S = hip + RX(-45.0 - BT[b.g]) @ b.v_sh
    g = (HSG[0] + HSG[1]) * 0.5
    wp = w0 - hipout(b)
    P = lambda top: HSU * (float(S @ HSU) + top - HSS) + HSW * wp
    hold = lambda P: dict(at=P + HSR @ g, thumb=-HSW, pole=HSR @ V3(0.35, -1, 0.35), r=0.0185)
    P = P(shoulder_top("85", b, dict(p, arms=hold(P(0.08 * k))), S, HSU, HSW, HSP_X, wp + 0.110 - float(S @ HSW)))
    p["arms"] = hold(P)
    return p, {"hs_frame": ((0, 0, 0), I3), "hs_sled": (P, HSR), **horns(P, HSR, HSH)}


# ------------------------------------------------------------------ 24 assisted pull-up, 341 assisted dip: kneeling on the platform, the stack goes down when the athlete goes up
KNP = dict(male=0.040, female=0.031)  # knee joint above the pad


def kneel(b, y, tilt, lean, **k):  # platform at height y, thighs tilted forward by tilt, trunk pitched by lean
    c, s = np.cos(tilt * D2R), np.sin(tilt * D2R)
    hip = V3(0, y + KNP[b.g] + b.T1 * c, b.T1 * s)
    q = dict(hip=hip, pel=(lean,), spine=(0.0,), legs=dict(thigh=(0, -c, -s), flex=91 - tilt, pole=(0, 0, 1), point=52))
    q.update(k)
    return q


def assist(y, dip):  # frame, platform, dip handles (folded down for pull-ups), cable over the top pulley, stack
    P = V3(APX, APD[1], APZ - 0.052)
    yt = APY - 0.090
    return {
        "ap_frame": ((0, 0, 0), I3),
        "ap_knee": ((0, y, 0), I3),
        **lr("ap_dip", P, I3 if dip else RX(-90)),
        "pulley": ((0, yt, APZ), I3),
        "cable#2": line((0, y - 0.01, APZ - 0.042), (0, yt, APZ - 0.042)),
        "cable#3": line((0, PBOX - 0.005, APZ + 0.042), (0, yt, APZ + 0.042)),
        "mc_pbox": ((0, 0, APZ + 0.042), I3),
        **stack((0, 0, 0.88), RY(180), 0.5 * (1.44 - y)),
    }


@move(
    24,
    "Assisted Pull-Up",
    cam=150,
    pitch=4,
    t=(0.35, 1.2, 0.35, 1.8),
    labels=("Start: arms long, chest up", "Pull the elbows down", "Chin over the hands", "Lower with control"),
    alt=60,
)
def _(b, s):
    x = 0.415 if b.g == "male" else 0.335
    d = nrm(APG[1] - APG[0])
    at = APG[0] + d * (x - APG[0][0]) / d[0]
    pose = lambda y, s: kneel(
        b,
        y,
        mix(2, 9, s),
        mix(-3, -15, s),
        gaze=(0, mix(0.25, 0.05, s), 1),
        arms=dict(at=at, thumb=-d, pole=mix((1, -0.5, 0.1), (0.12, -1, 0.05), s), r=0.0185),
    )
    y0 = reach_to("24a", b, lambda y: pose(y, 0), 0.45, 1.25, 7.0)
    y1 = reach_to("24b", b, lambda y: pose(y, 1), y0 + 0.1, 1.75, 134.0)
    y = mix(y0, y1, s)
    return pose(y, s), assist(y, False)


@move(
    341,
    "Assisted Dip",
    cam=112,
    pitch=5,
    t=(0.35, 1.4, 0.3, 1.1),
    labels=("Start: arms almost straight", "Lower, elbows back", "Bottom: elbows at 90 degrees", "Press up"),
    alt=28,
)
def _(b, s):
    pose = lambda y, s: kneel(
        b,
        y,
        mix(3, 0, s),
        mix(6, 19, s),
        gaze=(0, -0.10, 1),
        arms=dict(at=APD, thumb=(0, 0, 1), pole=(0.30, 0.1, -1), r=0.0200),
    )
    y0 = reach_to("341a", b, lambda y: pose(y, 0), 0.80, 1.40, 7.0)
    y1 = reach_to("341b", b, lambda y: pose(y, 1), 0.40, y0 - 0.03, 97.0)
    y = mix(y0, y1, s)
    return pose(y, s), assist(y, True)


# ------------------------------------------------------------------ 342 seated dip
THT = [0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0]
THI = dict(
    male=[0.107, 0.113, 0.120, 0.122, 0.116, 0.110, 0.095, 0.081, 0.066, 0.047],
    female=[0.105, 0.111, 0.115, 0.115, 0.111, 0.103, 0.095, 0.089, 0.086, 0.064],
)  # skin in front of the thigh bone along its length (times k)
SDSEAT = dict(male=0.485, female=0.440)


@move(
    342,
    "Seated Dip Machine",
    cam=62,
    pitch=8,
    t=(0.35, 1.0, 0.35, 1.6),
    labels=("Start: elbows bent, chest up", "Press the handles down", "Arms almost straight", "Return with control"),
    alt=-125,
)
def _(b, s):
    seat = SDSEAT[b.g]
    p, q = station(b, seat)
    g = V3(SDX, 0, SDR)
    ax = RX(-SDT) @ V3(0, 0, 1)
    H = p["hip"]

    def pose(a):
        Q = RX(a)
        return dict(at=SDP + Q @ g, thumb=Q @ ax, pole=(0.32, 0.10, -1), r=0.0200)

    a1 = reach_to("342b", b, lambda a: dict(p, arms=pose(a)), -10.0, 40.0, 10.0)
    a0 = reach_to("342a", b, lambda a: dict(p, arms=pose(a)), -45.0, a1 - 6, 108.0)
    a = mix(a0, a1, s)
    p["arms"] = pose(a)
    p["gaze"] = (0, -0.03, 1)

    def roll(o):
        h, n = o["hipjL"], o["kneeL"]
        t = (SDRZ - h[2]) / (n[2] - h[2])
        return (0, h[1] + (n[1] - h[1]) * t + np.interp(t, THT, THI[b.g]) * b.k + 0.052 - 0.012, 0.355), I3

    zc = SDP[2] - SDC - 0.003
    q.update(
        {
            **stack((0, 0, STOW), I3, lift(SDC, a - a0)),
            "sd_post": ((0, 0, 0), I3),
            "sd_roll": roll,
            "sd_lever": (SDP, RX(a)),
            "mc_pbox": ((0.260, 0, zc), I3),
            "mc_pbox#2": ((-0.260, 0, zc), I3),
            "cable#2": line((0.260, PBOX - 0.005, zc), (0.260, SDP[1], zc)),
            "cable#3": line((-0.260, PBOX - 0.005, zc), (-0.260, SDP[1], zc)),
        }
    )
    return p, q


# ------------------------------------------------------------------ 178 seated row with chest pad
RWSEAT = dict(male=0.500, female=0.555)


@move(
    178,
    "Machine Seated Row",
    cam=128,
    pitch=9,
    t=(0.35, 1.1, 0.4, 1.6),
    labels=(
        "Start: arms long, chest on the pad",
        "Pull the elbows back",
        "Squeeze the shoulder blades",
        "Return slowly",
    ),
    alt=55,
)
def _(b, s):
    m = b.g == "male"
    k = b.k
    seat = RWSEAT[b.g]
    pz = 0.0 if m else 0.060
    hy = seat + hipup(b)
    H = V3(0, hy, pz - (b.front_chest - 0.010))
    F, t = RWF
    T = RX(-t)
    az = 0.045 if m else -0.045
    g = V3(RWX - RWP[0], RWR, 0)
    ax = RX(RWT) @ V3(0, 1, 0)
    p = dict(
        hip=H,
        pel=(0,),
        spine=(0.0,),
        gaze=(0, -0.02, 1),
        legs=dict(ank=F + T @ V3(0.172, b.ank + 0.002, az), Rf=T @ RY(4), pole=(0.12, 1, 0.4)),
    )

    def pose(a):
        Q = RX(a)
        return dict(at=RWP + Q @ g, thumb=Q @ ax, pole=(0.22, -0.55, -1), r=0.0190, reach=mix(10, 0, s))

    a0 = reach_to("178a", b, lambda a: dict(p, arms=dict(pose(a), reach=10)), -20.0, 30.0, 8.0)
    a1 = reach_to("178b", b, lambda a: dict(p, arms=dict(pose(a), reach=0)), a0 - 5, -60.0, 124.0)
    a = mix(a0, a1, s)
    p["arms"] = pose(a)
    xc, zc = RWP[0] - 0.040, RWP[2] + RWC + 0.003
    return p, {
        "rw_frame": ((0, 0, 0), I3),
        "mc_seat": ((0, seat, RWZ), I3),
        "rw_pad": ((0, RWPAD, pz), I3),
        **lr("rw_lever", RWP, RX(a)),
        "mc_pbox": ((xc, 0, zc), I3),
        "mc_pbox#2": ((-xc, 0, zc), I3),
        "cable#2": line((xc, PBOX - 0.005, zc), (xc, RWP[1], zc)),
        "cable#3": line((-xc, PBOX - 0.005, zc), (-xc, RWP[1], zc)),
        **stack((0, 0, 0.88), RY(180), lift(RWC, a - a0)),
    }


# ------------------------------------------------------------------ 311 chest-supported T-bar row
@move(
    311,
    "Chest-Supported T-Bar Row",
    cam=118,
    pitch=10,
    t=(0.35, 1.1, 0.4, 1.6),
    labels=(
        "Start: arms long, chest on the pad",
        "Pull the elbows back",
        "Squeeze the shoulder blades",
        "Lower with control",
    ),
    alt=40,
)
def _(b, s):
    k = b.k
    R = RX(TBI)
    H = TBC - R @ V3(0, b.v_ch[1] * 0.95, b.front_chest - (0.018 if b.g == "male" else 0.012))
    T = RX(TBT)
    Hj = H + [b.hw, 0, 0]
    D = np.sqrt(b.T1**2 + b.T2**2 + 2 * b.T1 * b.T2 * np.cos(14 * D2R))
    pl = lambda u: TBF + TBS * u
    ank = lambda u: pl(u) + T @ V3(0.172, b.ank + 0.002, -0.055)
    u = follow(lambda u: np.linalg.norm(ank(u) - Hj) - D, -0.05, 0.45)
    p = dict(
        hip=H, pel=(TBI,), spine=(-3.0,), gaze=(0, -0.35, 1), legs=dict(ank=ank(u), Rf=T @ RY(4), pole=(0.10, 0.1, 1))
    )

    def pose(a, s):
        Q = RX(-a)
        return dict(at=TBP + Q @ TBG, thumb=Q @ TBH, pole=(0.42, 0.35, -1), r=0.0195, reach=mix(8, 0, s))

    a0 = reach_to("311a", b, lambda a: dict(p, arms=pose(a, 0)), 32.0, 0.0, 7.0)
    a1 = reach_to("311b", b, lambda a: dict(p, arms=pose(a, 1)), a0 + 4, 60.0, 118.0)
    a = mix(a0, a1, s)
    p["arms"] = pose(a, s)
    Q = RX(-a)
    h = V3(0.030, 0, TBL - 0.03)
    return p, {"tb_frame": ((0, 0, 0), I3), "tb_step": (pl(u), T), "tb_lever": (TBP, Q), **horns(TBP, Q, h)}


# ------------------------------------------------------------------ 330 preacher curl
PCP = dict(male=(3.0, 14.0), female=(13.0, 14.0))  # trunk pitch, shoulders forward


@move(
    330,
    "Machine Preacher Curl",
    cam=58,
    pitch=9,
    t=(0.35, 1.1, 0.4, 1.8),
    labels=("Start: elbows soft, arms on the pad", "Curl up", "Squeeze the biceps", "Lower slowly"),
    alt=72,
)
def _(b, s):
    th, pr = PCP[b.g]
    u = V3(-0.05, -np.sin(PCA * D2R), np.cos(PCA * D2R))
    arms = dict(dir=u, flex=mix(10, 126, s), fore=(0, 1, 0), thumb=(1, 0, 0), hand="bar", r=0.0170, reach=pr)
    p = dict(hip=V3(0, 1, 0), pel=(th,), spine=(4.0,), gaze=(0, -0.22, 1), arms=arms)
    o = b.solve(p)
    H = V3(0, 1, 0) + (PCE - o["elbowL"]) * [0, 1, 1]
    p["hip"] = H
    seat = H[1] - hipup(b)
    p["legs"], q = feet(b, p, fwd=0.95, split=True)
    a0 = PCA - 10
    ang = lambda o: np.degrees(np.arctan2(*((o["handL"][1] - PCE)[1:])))
    f = lambda o: RX(90 - ang(o))  # direction of the lever = towards the grip
    zc = PCE[2] + 0.093
    q.update(
        {
            "pc_frame": ((0, 0, 0), I3),
            "mc_seat": ((0, seat, PCZ), I3),
            "pc_lever": lambda o: (PCE, f(o)),
            "pc_bar": lambda o: (o["handL"][1] * [0, 1, 1], f(o)),
            "mc_pbox": ((-0.398, 0, zc), I3),
            "cable#2": line((-0.398, PBOX - 0.005, zc), (-0.398, PCE[1], zc)),
            **stack((-0.660, 0, 0.05), RY(90), 0.01 + 0.090 * mix(0, 116, s) * D2R),
        }
    )
    return p, q


# ------------------------------------------------------------------ 354 wrist curl
def feet_low(
    b, p, slope=13.0, shin=14.0, x=0.150, yaw=10.0
):  # sitting high: thighs slope down, feet a little in front of the knees
    H = p["hip"]
    c = np.cos(slope * D2R)
    kz = H[2] + b.T1 * c
    ky = H[1] - b.T1 * np.sin(slope * D2R)
    h = ky - b.T2 * np.cos(shin * D2R) - b.ank
    h = 0.0 if h < 0.045 else float(np.round(h, 3))
    z = kz + b.T2 * np.sin(shin * D2R)
    return dict(at=(x * b.k, z), yaw=yaw, y=h, pole=(0.12, 0.5, 1)), steps(z + 0.05 * b.k, h, True)


@move(
    354,
    "Wrist Curl Machine",
    cam=50,
    pitch=14,
    t=(0.35, 0.9, 0.4, 1.4),
    labels=("Start: wrists bent back", "Curl the hands up", "Squeeze the forearms", "Lower slowly"),
    alt=108,
)
def _(b, s):
    sl = 4.5
    fw = 28.0
    u = V3(-0.02, -np.cos(fw * D2R), np.sin(fw * D2R))
    arms = dict(
        dir=u, flex=90 - fw - sl, fore=(0, 0.3, 1), thumb=(1, 0, 0), hand="bar", r=0.0185, wrist=mix(46, -56, s)
    )
    p = dict(hip=V3(0, 1, 0), pel=(7.0,), spine=(5.0,), gaze=(0, -0.40, 1), arms=arms)
    o = b.solve(p)
    H = V3(0, 1, 0) + (WCP - o["wristL"]) * [0, 1, 1]
    p["hip"] = H
    p["legs"], q = feet_low(b, p, 7.0 if b.g == "male" else 11.0)
    seat = H[1] - hipup(b, 0.006)
    ang = lambda o: np.degrees(np.arctan2(*((o["handL"][1] - WCP)[1:])))
    R = lambda o: RX(90 - ang(o))
    xc, zc = -0.398, 0.078
    q.update(
        {
            "wc_frame": ((0, 0, 0), I3),
            "mc_seat": ((0, seat, WCZ), I3),
            "wc_lever": lambda o: (WCP, R(o)),
            "wc_bar": lambda o: (o["handL"][1] * [0, 1, 1], R(o)),
            "mc_pbox": ((xc, 0, zc), I3),
            "cable#2": line((xc, PBOX - 0.005, zc), (xc, WCP[1], zc)),
            **stack((-0.660, 0, -0.02), RY(90), 0.01 + 0.075 * mix(0, 102, s) * D2R),
        }
    )
    return p, q


# ------------------------------------------------------------------ 120 standing calf raise
def upright(
    b, S, a, kn=4.0
):  # straight body between the ankles' depth and a shoulder that stays on a vertical line: hip and pitch
    D = np.sqrt(b.T1**2 + b.T2**2 + 2 * b.T1 * b.T2 * np.cos(kn * D2R))

    def f(t):
        h = np.asarray(a, float) * [0, 1, 1] + D * V3(0, np.cos(t * D2R), np.sin(t * D2R))
        return h, t

    t = follow(lambda t: (f(t)[0] + RX(t) @ b.v_sh)[2] - S, -15.0, 15.0)
    return f(t)


@move(
    120,
    "Standing Machine Calf Raise",
    cam=138,
    pitch=5,
    t=(0.35, 0.9, 0.5, 1.3),
    labels=("Start: heels low", "Rise onto the toes", "Squeeze the calves", "Lower the heels slowly"),
    alt=75,
)
def _(b, s):
    k = b.k
    at = (b.hw - b.ballj[0], CRE + 0.030 * k - b.ballj[2])
    h = mix(-24, 37, s)
    up = V3(0, 1, 0)

    def body(h):
        H, t = upright(b, -0.045, b.foot(at, 4, h, CRY)[0])
        return H, t, H + RX(t) @ b.v_sh  # hip joint, pitch and middle between the shoulders for a heel angle

    (hip, t, S), S0 = body(h), body(-24.0)[2]
    hold = lambda y: dict(at=V3(0, y, 0) + (CRG[0] + CRG[1]) * 0.5, thumb=(0, 1, 0), pole=(0.35, -1, -0.1), r=0.0185)
    p = dict(
        hip=hip,
        pel=(t,),
        spine=(0.0,),
        gaze=(0, 0.02, 1),
        legs=dict(at=at, yaw=4, heel=h, y=CRY + 0.004, pole=(0.05, 0, 1)),
    )
    y = S[1] + shoulder_top("120", b, dict(p, arms=hold(S[1] + 0.08 * k)), S, up, V3(0, 0, 1), CRX, -S[2])
    p["arms"] = hold(y)
    zc = CRZ + 0.092
    return p, {
        "cr_frame": ((0, 0, 0), I3),
        "cr_pads": (V3(0, y, 0), I3),
        "mc_pbox": ((0, 0, zc), I3),
        "cable#2": line((0, PBOX - 0.005, zc), (0, y - 0.07, zc)),
        **stack((0, 0, 0.80), RY(180), 0.012 + S[1] - S0[1]),
    }


# ------------------------------------------------------------------ 121 seated calf raise
@move(
    121,
    "Seated Calf Raise",
    cam=104,
    pitch=7,
    t=(0.35, 0.9, 0.5, 1.3),
    labels=("Start: heels low", "Press up on the toes", "Squeeze the calves", "Lower the heels slowly"),
    alt=48,
)
def _(b, s):
    k = b.k
    x = 0.120 * k
    at = (x - b.ballj[0], SCE + 0.028 * k - b.ballj[2])
    h = mix(-22, 36, s)
    mid_ = b.foot(at, 5, 5.0, SCY)[0]
    hy = mid_[1] + b.T2 - 0.012 * k
    hz = mid_[2] - np.sqrt(b.T1**2 - (x - b.hw) ** 2)
    seat = hy - hipup(b)
    p = dict(
        hip=V3(0, hy, hz),
        pel=(8.0,),
        spine=(3.0,),
        gaze=(0, -0.12, 1),
        legs=dict(at=at, yaw=5, heel=h, y=SCY + 0.002, pole=(0.06, 1, 0.4)),
    )

    def geo(h):  # thigh line for a heel angle
        o = b.solve(dict(p, legs=dict(p["legs"], heel=h)))
        return o["hipjL"], o["kneeL"]

    need = 0.055 - 0.012
    tl = -SCL

    def lev(h, yr):  # lever angle at which the rollers touch the thighs
        H, K = geo(h)
        d = nrm((K - H) * [0, 1, 1])
        n = V3(0, d[2], -d[1])
        Lt = np.linalg.norm((K - H)[1:])

        def f(a):
            c = SCP + RX(a) @ V3(0, yr, tl)
            t = ((c - H) * [0, 1, 1]) @ d / Lt
            return ((c - H) * [0, 1, 1]) @ n - np.interp(t, THT, THI[b.g]) * k - need

        return follow(f, -25.0, 25.0)

    if ("121", b.g) not in _RNG:
        _RNG["121", b.g] = follow(
            lambda yr: lev(7.0, yr), -0.20, 0.15
        )  # roller height on the lever: beam level in the middle of the movement
    yr = _RNG["121", b.g]
    a = lev(h, yr)
    R = RX(a)
    p["arms"] = dict(at=SCP + R @ V3(0.155, yr + 0.150, tl + 0.105), thumb=(-1, 0, 0), pole=(0.55, -1, -0.35), r=0.0175)
    return p, {
        "sc_frame": ((0, 0, 0), I3),
        "mc_seat": ((0, seat, SCZ), I3),
        "sc_lever": (SCP, R),
        "sc_roll": (SCP + R @ V3(0, yr, tl), R),
        **horns(SCP, R, V3(0.030, 0, -SCH)),
    }


# ------------------------------------------------------------------ 370 hip thrust
@move(
    370,
    "Hip Thrust Machine",
    cam=62,
    pitch=9,
    t=(0.35, 1.0, 0.45, 1.5),
    labels=("Start: hips low, back on the pad", "Drive the hips up", "Squeeze the glutes", "Lower with control"),
    alt=62,
)
def _(b, s):
    k = b.k
    m = b.g == "male"
    Q = HTQ
    bk = b.back_chest + HTB - 0.001
    uc = b.v_ch[1]

    def trunk(th):
        t, c = RX(th) @ V3(0, 1, 0), RX(th) @ V3(0, 0, 1)
        return Q - t * uc + c * bk, t, c

    H1 = trunk(-91.0)[0]
    ky = HTY + b.ank + b.T2
    za = H1[2] + np.sqrt(b.T1**2 - (ky - H1[1]) ** 2) * 1.05
    A = lambda a: Q + HTL * V3(0, np.sin(a * D2R), np.cos(a * D2R))

    def state(
        s,
    ):  # pose without arms, trunk angle, and the lever angle at which the roller lies in the crease of the hips
        th = mix(-60, -91, s)
        H, t, c = trunk(th)
        p = dict(
            hip=H,
            pel=(th,),
            spine=(mix(3, -3, s),),
            gaze=(0, 0.62, 1),
            legs=dict(at=(0.150 * k, za), yaw=12, y=HTY + 0.002, pole=(0.22, 1, 0.3)),
        )
        o = b.solve(p)
        hj, kn = o["hipjL"], o["kneeL"]
        d = nrm((kn - hj) * [0, 1, 1])
        n = V3(0, d[2], -d[1])
        Lt = np.linalg.norm((kn - hj)[1:])
        fr = (0.117 if m else 0.107) * k + HTRO - 0.016
        f1 = lambda a: (A(a) - H) @ c - fr
        f2 = lambda a: (A(a) - hj) * [0, 1, 1] @ n - np.interp((A(a) - hj) @ d / Lt, THT, THI[b.g]) * k - HTRO + 0.016
        return p, th, max(follow(f1, -10.0, 85.0), follow(f2, -10.0, 85.0))

    p, th, a = state(s)
    a0 = once("370", b, lambda: state(0.0)[2])
    R = RX(-a)
    g = A(a)
    p["arms"] = dict(at=g + [0.292, 0, 0], thumb=(-1, 0, 0), pole=(0.90, -0.62, -0.1), r=0.0185)
    xc, zc = -0.535, Q[2] + HTC + 0.003
    return p, {
        "ht_frame": ((0, 0, 0), I3),
        "ht_back": (Q, RX(th + 90)),
        "ht_lever": (Q, R),
        "ht_roll": (g, R),
        "mc_pbox": ((xc, 0, zc), I3),
        "cable#2": line((xc, PBOX - 0.005, zc), (xc, Q[1], zc)),
        **stack((-0.820, 0, -0.40), RY(90), lift(HTC, a - a0)),
    }


# ------------------------------------------------------------------ 371 glute kickback: the left leg works, the pedal keeps its distance from the lever's axis
@move(
    371,
    "Glute Kickback Machine",
    cam=112,
    pitch=7,
    t=(0.35, 1.1, 0.45, 1.5),
    labels=("Start: knee under the body", "Push the pedal back", "Leg long, squeeze the glute", "Return with control"),
    alt=60,
)
def _(b, s):
    k = b.k
    m = b.g == "male"
    th = mix(44, 42, s)
    D = np.sqrt(b.T1**2 + b.T2**2 + 2 * b.T1 * b.T2 * np.cos(14 * D2R))
    hy = GKY + b.ank + D * 0.999
    H = V3(0, hy, 0.0 if m else -0.056)
    R0 = 0.800 if m else 0.847
    Q = GKQ * [0, 1, 1]
    ps0, ps1 = (-25.5, 26.5) if m else (-18.0, 20.0)
    ps = mix(ps0, ps1, s)
    G = Q + R0 * V3(0, -np.cos(ps * D2R), -np.sin(ps * D2R))
    fo = mix(40, 56, s)
    F = RX(fo)
    foot_ = G + V3(b.hw + 0.006, 0, 0) + F @ V3(0, 0.044 + b.ank + 0.001, -0.048 * k)
    p = dict(
        hip=H,
        pel=(th,),
        spine=(0.0,),
        gaze=(0, -0.10, 1),
        RL=dict(at=(-b.hw * 1.05, H[2] - 0.030 * k), yaw=5, y=GKY + 0.002, pole=(0, 0.1, 1)),
        LL=dict(ank=foot_, Rf=F, pole=mix((0.05, -0.1, 1), (0.05, -1, 0.5), s)),
    )
    S = H + RX(th) @ b.v_sh
    ey = S[1] - b.L1 * 0.985
    gz = S[2] + 0.03 + b.L2 * 0.985 + b.hl * 0.82
    py = ey - 0.044 * k
    p["arms"] = dict(at=(0.180, ey + 0.004, gz), thumb=(0, 1, 0), pole=(0.10, -1, -0.25), r=0.0185)
    Pp = V3(0, py, gz)
    xc = GKQ[0] + 0.108
    zc = GKQ[2] - GKC - 0.003
    return p, {
        "gk_frame": ((0, 0, 0), I3),
        "gk_post": ((0, py - 0.110, 0.520), I3),
        "gk_pad": (Pp, I3),
        "gk_lever": (GKQ, RX(ps)),
        "gk_pedal": (G + V3(b.hw + 0.006, 0, 0) + F @ V3(0, 0.044, 0), F),
        "mc_pbox": ((xc, 0, zc), I3),
        "cable#2": line((xc, PBOX - 0.005, zc), (xc, GKQ[1], zc)),
        **stack((-0.640, 0, -0.30), RY(90), lift(GKC, ps - ps0)),
    }


# ------------------------------------------------------------------ 380 ab crunch: the trunk curls, the lever's pad follows the shoulder blades
@move(
    380,
    "Ab Crunch Machine",
    cam=70,
    pitch=7,
    t=(0.35, 1.1, 0.45, 1.6),
    labels=("Start: back on the pad", "Curl the ribs to the hips", "Squeeze the abs", "Uncurl slowly"),
    alt=128,
)
def _(b, s):
    k = b.k
    hy = ABP[1] - (0.178 if b.g == "male" else 0.150)

    def state(s):  # pose without arms, and the lever angle at which the pad lies on the shoulder blades
        p = dict(hip=V3(0, hy, ABD + hipout(b)), pel=(mix(-6, 5, s),), spine=(mix(-5, 46, s),), head=(mix(0, 12, s), 0))
        p["legs"], q = feet(b, p, x=0.150, yaw=6.0, fwd=0.90, split=True)
        Gc, Pc = b.solve(p)["chest"]
        B = Pc + Gc @ V3(0, -0.03 * k, -(b.back_chest + b.v_ch[2]))
        return p, q, follow(lambda a: (RX(-a) @ (B - ABP))[2] - (ABK - 0.010), -45.0, 85.0)

    p, q, a = state(s)
    a0 = once("380", b, lambda: state(0.0)[2])
    R = RX(a)
    p["arms"] = dict(at=ABP + R @ ABG, thumb=R @ V3(0, 0, -1), pole=R @ V3(0.30, -0.6, 1), r=0.0185)

    def roll(o):
        A, K = o["ankleL"], o["kneeL"]
        d = nrm((K - A) * [0, 1, 1])
        n = V3(0, -d[2], d[1])
        return (A + (K - A) * 0.22 + n * (SHF[b.g] * k + 0.045 - 0.008)) * [0, 1, 1], I3

    xc, zc = -0.402, ABP[2] - ABC - 0.003
    q.update(
        {
            "ab_frame": ((0, 0, 0), I3),
            "mc_seat": ((0, hy - hipup(b), ABZ), I3),
            "ab_lever": (ABP, R),
            "ab_roll": roll,
            "mc_pbox": ((xc, 0, zc), I3),
            "cable#2": line((xc, PBOX - 0.005, zc), (xc, ABP[1], zc)),
            **stack((-0.660, 0, -0.06), RY(90), lift(ABC, a - a0)),
        }
    )
    return p, q


# ------------------------------------------------------------------ smith machine: the bar only moves up and down at x, z = 0
OVER = (-1, 0, 0)


def smith(y, low):  # frame, bar at height y, safety stops a little below its lowest position
    return {
        "sm_frame": ((0, 0, 0), I3),
        "sm_bar": ((0, y, 0), I3),
        "mc_plates": ((SMPL, y, 0), I3),
        "mc_plates#2": ((-SMPL, y, 0), RY(180)),
        "sm_stop": ((SMX, low - 0.110, 0), I3),
        "sm_stop#2": ((-SMX, low - 0.110, 0), RY(180)),
    }


@move(
    90,
    "Smith Machine Squat",
    cam=38,
    pitch=6,
    t=(0.35, 1.6, 0.25, 1.3),
    labels=(
        "Start: feet slightly in front",
        "Sit down between the hips",
        "Bottom: thighs level",
        "Drive up through mid-foot",
    ),
    alt=150,
)
def _(b, s):
    k = b.k
    v = V3(0, b.v_sh[1] + 0.050 * k, b.v_sh[2] - 0.098 * k)
    zf = 0.080 * k
    x = b.hw * 1.5
    D = np.sqrt(b.T1**2 + b.T2**2 + 2 * b.T1 * b.T2 * np.cos(7 * D2R))

    def at(s):
        th = mix(5, 27, s)
        z = -(RX(th) @ v)[2]
        hy = mix(b.ank + np.sqrt(D * D - (x - b.hw) ** 2 - (z - zf) ** 2), 0.505 * k, s)
        return th, V3(0, hy, z)

    th, H = at(s)
    c = H + RX(th) @ v
    low = at(1.0)[1] + RX(at(1.0)[0]) @ v
    p = dict(
        hip=H,
        pel=(th,),
        gaze=(0, -0.03, 1),
        legs=dict(at=(x, zf), yaw=18),
        arms=dict(at=c * [0, 1, 1] + [0.40 * k, 0, 0], thumb=OVER, pole=(0.25, -1, -0.55), shrug=4),
    )
    return p, smith(c[1], low[1])


def smithbench(b, s, inc, w, arch, touch, feet_, pole, seat=0.0, out=0.022, yaw=18.0):
    """bench press between the rails: straight arms (s=0) -> bar on the chest (s=1); the bench stands so that the bar's vertical path meets the chest at 'touch'"""
    k = b.k
    R = RX(-90 + inc)
    p = supine(b, inc=inc, arch=arch, feet=feet_, yaw=yaw)
    S, _o = shoulders(b, p, dir=(0, 1, 0), thumb=OVER, reach=3)
    low = np.asarray(p["hip"]) + R @ V3(0, touch * k, b.front_chest + out)
    x = w * k
    r = (b.L1 + b.L2 + b.hl * 0.82) * 0.962
    y1 = S[1] + np.sqrt(r * r - (x - S[0]) ** 2 - (low[2] - S[2]) ** 2)
    y = mix(y1, low[1], s)
    z = -low[2]
    p = supine(b, inc=inc, arch=arch, feet=feet_, yaw=yaw, z=z)
    p["arms"] = dict(at=(x, float(y), 0), thumb=OVER, pole=pole)
    p["pony"] = p["pony"] if inc < 20 else R @ V3(0.45, -0.85, 0.08)
    return p, {**smith(float(y), low[1]), **bench(inc, seat=seat, at=(0, 0, z))}


@move(
    170,
    "Smith Machine Flat Bench Press",
    cam=36,
    pitch=16,
    t=(0.35, 1.5, 0.25, 1.1),
    labels=("Start: arms extended", "Lower to the chest", "Pause", "Press up"),
    alt=-14,
)
def _(b, s):
    return smithbench(
        b, s, 0.0, 0.40, 7.0, 0.350, (0.30, 0.46), (0.62, -1, 0.42), out=0.032 if b.g == "male" else 0.020
    )


@move(
    304,
    "Smith Machine Incline Bench Press",
    cam=36,
    pitch=12,
    t=(0.35, 1.5, 0.25, 1.1),
    labels=("Start: arms extended", "Lower to the upper chest", "Pause", "Press up"),
    alt=-14,
)
def _(b, s):
    return smithbench(
        b, s, 32.0, 0.42, 5.0, 0.455, (0.30, 0.40), (0.72, -1, 0.26), seat=-8, out=0.016 if b.g == "male" else -0.007
    )


@move(
    324,
    "Smith Machine Shoulder Press",
    cam=30,
    pitch=6,
    t=(0.35, 1.2, 0.35, 1.5),
    labels=("Start: bar at chin height", "Press overhead", "Arms almost straight", "Lower with control"),
    alt=150,
)
def _(b, s):
    m = b.g == "male"
    k = b.k
    q = sitback(b, 78)
    q["hip"] = np.asarray(q["hip"], float) - (V3(0, 0.031, 0.006) if m else V3(0, 0.004, 0))
    S, _o = shoulders(b, q, dir=(0.25, 1, 0.1))
    S0, _o = shoulders(b, q, dir=(0.6, -0.3, 0.6))
    zb = S0[2] + (0.153 if m else 0.128)
    x = 0.305 * k
    r = (b.L1 + b.L2 + b.hl * 0.82) * 0.972
    y1 = S[1] + np.sqrt(r * r - (x - S[0]) ** 2 - (zb - S[2]) ** 2)
    hold = dict(thumb=OVER, pole=(1, -0.4, 0.2))
    y1 += taut(b, lambda h: dict(q, arms=dict(hold, at=(x, y1 + h, zb))), 11)
    y0 = S0[1] + 0.060 * k
    y = float(mix(y0, y1, s))
    q["hip"] = q["hip"] - V3(0, 0, zb)
    a = q["legs"]["at"]
    q["legs"]["at"] = (a[0], a[1] - zb)
    q["gaze"] = (0, 0.06, 1)
    q["arms"] = dict(at=(x, y, 0), thumb=OVER, pole=mix((0.55, -1, 0.25), (1, -0.4, 0.2), s))
    return q, {**smith(y, y0), **bench(78, at=(0, 0, -zb))}
