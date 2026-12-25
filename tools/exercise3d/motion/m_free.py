from moves import *

I3 = np.eye(3)
OV = (-1, 0, 0)
UN = (1, 0, 0)
at_mid = lambda name, R=I3, off=(0, 0, 0): {name: lambda o: (mid(o) + np.asarray(off, float), R)}


# ---------------------------------------------------------------- pressing on a bench
def pressing(
    b,
    s,
    inc=0.0,
    w=0.40,
    arch=7.0,
    touch=0.345,
    feet=(0.30, 0.46),
    pole=(0.62, -1, 0.42),
    thumb=OV,
    back=0.02,
    arc=0.0,
    out=0.022,
):
    """bar path of a bench press: over the shoulders with straight arms -> chest. inc > 0 incline, < 0 decline"""
    k = b.k
    p = supine(b, inc=inc, arch=arch, feet=feet)
    S, _ = shoulders(b, p, dir=(0, 1, 0), thumb=thumb, reach=3)
    r = reach(b, 0.955)
    x = w * k
    top = V3(0, S[1] + np.sqrt(r * r - (x - S[0]) ** 2), S[2] + back * k)
    R = RX(-90 + inc)
    low = np.asarray(p["hip"]) + R @ V3(0, touch * k, b.front_chest + out)
    hold = dict(thumb=thumb, pole=pole)
    top[1] += taut(b, lambda h: dict(p, arms=dict(hold, at=top + [x, h, 0])), 9)
    c = mix(top, low, s)
    p["arms"] = dict(hold, at=c + [x, 0, 0])
    return p, c


LP = ("Start: arms extended", "Lower to the chest", "Pause", "Press up")


@move(1, "Barbell Bench Press", cam=62, pitch=16, t=(0.35, 1.5, 0.25, 1.1), labels=LP)
def _(b, s):
    p, c = pressing(b, s)
    return p, {**bench(up=True), "barbell": (c, I3)}


@move(
    2,
    "Incline Barbell Bench Press",
    cam=62,
    pitch=12,
    t=(0.35, 1.5, 0.25, 1.1),
    labels=("Start: arms extended", "Lower to the upper chest", "Pause", "Press up"),
)
def _(b, s):
    p, c = pressing(b, s, inc=32, touch=0.46, arch=5, feet=(0.30, 0.40))
    return p, {**bench(32, seat=-8), "barbell": (c, I3)}


def rollers(b, p, inc):  # decline bench: shins hooked behind the rollers
    k = b.k
    R = RX(inc)
    e = V3(0, BENCH, 0) + R @ V3(0, 0, 0.36)
    a = e + V3(0, -0.40 * k, 0.10 * k)
    p["legs"] = dict(ank=(0.13 * k, a[1] + 0.02, a[2] - 0.02), Rf=RX(10), pole=(0.15, 1, 0.3))
    return {
        "bench_seat": (V3(0, BENCH, 0), R),
        "dec_roll": (V3(0, a[1] + 0.02, a[2] + 0.085 * k), I3),
        "strut#2": line(e + [0, -0.04, -0.05], V3(0, a[1] + 0.02, a[2] + 0.085 * k)),
    }


piece(
    "dec_roll",
    cyl((-0.26, 0, 0), (0.26, 0, 0), 0.012, "steel")
    + cyl((0.05, 0, 0), (0.25, 0, 0), 0.045, "pad", 20).both()
    + cyl((-0.05, 0, 0), (0.05, 0, 0), 0.022, "light"),
)


@move(
    3,
    "Decline Barbell Bench Press",
    cam=62,
    pitch=16,
    t=(0.35, 1.5, 0.25, 1.1),
    labels=("Start: arms extended", "Lower to the lower chest", "Pause", "Press up"),
)
def _(b, s):
    p, c = pressing(b, s, inc=-15, touch=0.305, arch=4)
    q = rollers(b, p, -15)
    return p, {**bench(-15), **q, "barbell": (c, I3)}


@move(
    59,
    "Close-Grip Barbell Bench Press",
    cam=62,
    pitch=16,
    t=(0.35, 1.5, 0.25, 1.1),
    labels=("Start: hands shoulder-width", "Elbows close to the body", "Pause", "Press up"),
)
def _(b, s):
    p, c = pressing(b, s, w=0.215, touch=0.290, out=0.034, pole=(0.30, -1, 0.60))
    return p, {**bench(up=True), "barbell": (c, I3)}


@move(
    60,
    "EZ Bar Skullcrusher",
    cam=72,
    pitch=12,
    t=(0.35, 1.4, 0.25, 1.1),
    labels=("Start: arms extended", "Bend only the elbows", "Bar near the forehead", "Extend the arms"),
)
def _(b, s):
    k = b.k
    p = supine(b)
    x = 0.165
    S, _o = shoulders(b, p, dir=(0, 1, -0.12))
    u = nrm(V3(0.0, 1, -0.16 - 0.10 * s))
    E = S + b.L1 * u
    a = mix(4, 112, s) * D2R
    L = b.L2 + b.hl * 0.82
    q = np.array([0, np.cos(a) * u[1] + np.sin(a) * u[2] * 1, np.cos(a) * u[2] - np.sin(a) * u[1]])
    q = nrm(q) * np.sqrt(L * L - (E[0] - x) ** 2)
    c = V3(0, E[1] + q[1], E[2] + q[2])
    p["arms"] = dict(at=c + [x, 0, 0], thumb=(-1, 0.28, 0), pole=(0.12, 0.9, 1))
    return p, {**bench(), "ez_bar": (c + [0, 0, 0.030], RX(-90 if False else 0))}


# ---------------------------------------------------------------- squats and good mornings
def traps(b, k_=0.0):
    return V3(0, b.v_sh[1] + 0.050 * b.k, b.v_sh[2] - 0.098 * b.k + k_)


SQ = ("Stand tall", "Sit down and back", "Bottom: thighs parallel", "Drive up")


@move(81, "Barbell Back Squat", cam=52, pitch=6, t=(0.35, 1.6, 0.25, 1.3), labels=SQ)
def backsquat(b, s):
    v = traps(b)
    p = squat(b, s, v, deep=0.50, lean=(4, 37))
    c = tp(p, v[1], v[2])
    p.update(gaze=(0, -0.05, 1), arms=dict(at=c + [0.40 * b.k, 0, 0], thumb=OV, pole=(0.25, -1, -0.55), shrug=4))
    return p, {"barbell": (c, I3)}


def front_rack(b, p, c, x=0.335, up=1.0, **k):
    """the bar lies on the front of the shoulders, the fingers hold it from below; the upper arms point forward (up = 1) or down (up = 0)"""
    G = RX(p["pel"][0])
    return dict(
        dict(
            at=np.asarray(c, float) + G @ V3(x * b.k, 0.010 * b.k, 0.004 * b.k),
            thumb=(-1, 0.1, 0),
            pole=G @ mix((0.10, -1, 0.10), (-0.10, -0.24, 0.70), up),
            hand="hook",
            shrug=8,
            reach=10,
        ),
        **k,
    )


@move(
    82,
    "Barbell Front Squat",
    cam=48,
    pitch=6,
    t=(0.35, 1.6, 0.25, 1.3),
    labels=("Elbows high", "Sit straight down", "Bottom: chest up", "Drive up"),
)
def _(b, s):
    k = b.k
    v = V3(0, b.v_sh[1] + 0.060 * k, b.v_sh[2] + 0.108 * k)
    p = squat(b, s, v, deep=0.47, lean=(0, 20), yaw=24)
    c = tp(p, v[1], v[2])
    p.update(gaze=(0, 0.02, 1), spine=(-3,), arms=front_rack(b, p, c))
    return p, {"barbell": (c, I3)}


@move(
    362,
    "Good Morning",
    cam=70,
    pitch=5,
    t=(0.35, 1.6, 0.3, 1.3),
    labels=("Stand tall", "Push the hips back", "Back flat, hamstrings stretched", "Hips forward"),
)
def _(b, s):
    k = b.k
    v = traps(b)
    th = mix(4, 72, s)
    kn = mix(8, 26, s)
    d = np.sqrt(b.T1**2 + b.T2**2 + 2 * b.T1 * b.T2 * np.cos(kn * D2R))
    hz = (MID + 0.02 * s) * k - (RX(th) @ v)[2]
    hy = b.ank + np.sqrt(d * d - hz * hz)
    p = dict(hip=(0, hy, hz), pel=(th,), legs=dict(at=(b.hw * 1.15, 0), yaw=8), gaze=(0, mix(0, -0.6, s), 1))
    c = tp(p, v[1], v[2])
    p["arms"] = dict(at=c + [0.40 * k, 0, 0], thumb=OV, pole=RX(th) @ V3(0.25, -1, -0.55), shrug=4)
    return p, {"barbell_light": (c, I3)}


# ---------------------------------------------------------------- pulls from the floor
def shin(b, s, a=0.030, c=0.078):
    return (MID + mix(a, c, s)) * b.k


@move(
    16,
    "Conventional Deadlift",
    cam=62,
    pitch=6,
    t=(0.35, 1.5, 0.35, 1.5),
    labels=("Start: bar over mid-foot", "Push the floor away", "Lock out: hips through", "Lower with control"),
)
def _(b, s):
    k = b.k
    x = 0.262 * k
    z = shin(b, s, 0.036 if b.g == "male" else 0.048)
    p0 = stand(b)
    yt = hang(b, p0, x, z)
    p = pull(
        b,
        mix(0.225, yt, s),
        phase(s, (0, 97), (0.5, 44), (1, 6)),
        x,
        z,
        over=mix(0.03, -0.10, s**2),
        gaze=(0, mix(-0.2, 0, s), 1),
    )
    p["arms"] = dict(at=(x, mix(0.225, yt, s), z), thumb=OV, pole=(0.8, 0, -0.7))
    return p, {"barbell": ((0, mix(0.225, yt, s), z), I3)}


@move(
    360,
    "Sumo Deadlift",
    cam=30,
    pitch=5,
    t=(0.35, 1.5, 0.35, 1.5),
    labels=("Wide stance, hands inside", "Knees out, push the floor away", "Lock out", "Lower with control"),
)
def _(b, s):
    k = b.k
    x = 0.165 * k
    z = (MID + 0.022) * k
    hy = mix(0.565 * k, b.hip - 0.075 * k, s)

    def pf(th):
        return dict(
            hip=(0, hy, z + 0.01 * k - (RX(th) @ b.v_sh)[2] * mix(1, 0.4, s)),
            pel=(th,),
            legs=dict(at=(0.43 * k, 0), yaw=30, pole=(0.95, 0.0, 0.80)),
            gaze=(0, mix(-0.1, 0, s), 1),
        )

    pf.b = b
    e = dict(hip=(0, b.hip - 0.075 * k, z + 0.01 * k - (RX(1) @ b.v_sh)[2] * 0.4), pel=(1,))
    y = mix(0.225, hang(b, e, x, z), s)
    p = fit(pf, y, x, z)
    p["arms"] = dict(at=(x, y, z), thumb=OV, pole=(0.8, 0, -0.7))
    return p, {"barbell": ((0, y, z), I3)}


@move(
    361,
    "Trap Bar Deadlift",
    cam=52,
    pitch=8,
    t=(0.35, 1.5, 0.35, 1.5),
    labels=("Hands at the sides", "Push the floor away", "Stand tall", "Lower with control"),
)
def _(b, s):
    k = b.k
    x = 0.30
    z = mix(0.055, 0.03, s) * k
    p0 = stand(b)
    side = dict(thumb=(0, 0, 1), r=0.0155)
    yt = hang(b, p0, x, z, **side)
    y = mix(0.225, yt, s)
    p = pull(
        b,
        y,
        phase(s, (0, 102), (0.5, 52), (1, 6)),
        x,
        z,
        thumb=side["thumb"],
        over=mix(0.02, -0.06, s),
        gaze=(0, mix(-0.3, 0, s), 1),
    )
    p["arms"] = dict(at=(x, y, z), thumb=(0, 0, 1), pole=(0.8, 0, -0.7), r=0.0155)
    return p, {"trap_bar": ((0, y, z), I3)}


@move(
    315,
    "Rack Pull",
    cam=62,
    pitch=6,
    t=(0.35, 1.2, 0.4, 1.3),
    labels=("Bar just below the knees", "Drive the hips forward", "Lock out", "Lower to the pins"),
)
def _(b, s):
    k = b.k
    x = 0.262 * k
    z = shin(b, s, 0.055, 0.078)
    yt = hang(b, stand(b), x, z)
    y = mix(PINS + 0.014, yt, s)
    p = pull(b, y, mix(34, 6, s), x, z, over=mix(0.03, -0.10, s**2), gaze=(0, mix(-0.3, 0, s), 1))
    p["arms"] = dict(at=(x, y, z), thumb=OV, pole=(0.8, 0, -0.7))
    return p, {"barbell": ((0, y, z), I3), "rack_pins": (V3(0, 0, z - 0.12), I3)}


@move(
    96,
    "Barbell Romanian Deadlift",
    cam=70,
    pitch=5,
    t=(0.35, 1.6, 0.3, 1.3),
    labels=("Stand tall", "Push the hips back", "Hamstrings stretched", "Hips forward"),
)
def rdl(b, s, x=0.262, bar=True):
    x = x * b.k
    p = hinge(
        b,
        mix(0, 67, s),
        mix(6, 22, s),
        z=MID + mix(0.02, 0.0, s),
        over=mix(-0.09, 0.035, s),
        gaze=(0, mix(0, -0.7, s), 1),
    )
    z = (MID + mix(0.080, 0.035, s)) * b.k
    y = hang(b, p, x, z)
    p["arms"] = dict(at=(x, y, z), thumb=OV, pole=(0.8, 0, -0.7))
    return p, {"barbell": ((0, y, z), I3)}


@move(
    30,
    "Barbell Shrug",
    cam=28,
    pitch=3,
    t=(0.3, 0.8, 0.5, 1.0),
    labels=("Arms long, shoulders down", "Lift the shoulders", "Squeeze", "Lower slowly"),
)
def _(b, s):
    k = b.k
    x = 0.285 * k
    z = (MID + 0.085) * k
    p = stand(b)
    sh = mix(-3, 17, s)
    y = hang(b, p, x, z, shrug=sh)
    p["arms"] = dict(at=(x, y, z), thumb=OV, pole=(0.8, 0, -0.7), shrug=sh)
    return p, {"barbell": ((0, y, z), I3)}


# ---------------------------------------------------------------- rows
def row(b, s, x, th, knee, low, high, thumb=OV, pole=(0.5, 0.6, -1), z=MID, over=0.02, **k):
    """bent-over row: arms long -> handle at the trunk. low/high = depth of the bar in front of the ankle, or trunk point (up, out)"""
    p = hinge(b, th, knee, z=z, over=over, gaze=(0, -0.55, 1), **k)
    y = hang(b, p, x, low * b.k, 9, thumb=thumb, reach=6)
    a = V3(x, y, low * b.k)
    e = tp(p, high[0] * b.k, b.front_chest * high[2] + high[1], x)
    c = mix(a, e, s)
    p["arms"] = dict(at=c, thumb=thumb, pole=pole, reach=mix(6, -8, s))
    return p, c


RW = ("Arms long, back flat", "Pull the elbows back", "Squeeze the shoulder blades", "Lower with control")


@move(17, "Barbell Bent-Over Row", cam=58, pitch=8, t=(0.35, 1.1, 0.35, 1.4), labels=RW)
def _(b, s):
    p, c = row(b, s, 0.30 * b.k, 60, 30, 0.075, (0.22, 0.030, 0.95))
    return p, {"barbell": (c * [0, 1, 1], I3)}


@move(19, "T-Bar Row", cam=62, pitch=10, t=(0.35, 1.1, 0.35, 1.4), labels=RW)
def _(b, s):
    k = b.k
    pv = V3(0, 0.050, -1.33)
    p = hinge(b, 60, 32, z=0.06, over=0.01, w=1.7, yaw=16, gaze=(0, -0.45, 1))
    L = 1.40
    S, _o = shoulders(b, p)
    y0 = S[1] - np.sqrt(reach(b, 0.985) ** 2 - (S[0] - 0.075) ** 2)
    top = lambda y: np.degrees(np.arcsin((y + 0.045 - pv[1]) / L))
    grip = lambda y: dict(at=pv + RX(-top(y)) @ V3(0, -0.045, L) + [0.075, 0, 0], thumb=RX(-top(y)) @ V3(0, 0, 1))
    y0 -= taut(b, lambda h: dict(p, arms=dict(grip(y0 - h), pole=(0.35, 0.7, -1), reach=6)), 9, n=9)
    a0 = top(y0)
    e = tp(p, 0.20 * k, b.front_chest + 0.055)
    a1 = np.degrees(np.arctan2(e[1] + 0.03 - pv[1], e[2] - pv[2]))
    a = mix(a0, a1, s)
    R = RX(-a)
    h = pv + R @ V3(0, -0.045, L)
    p["arms"] = dict(at=h + [0.075, 0, 0], thumb=R @ V3(0, 0, 1), pole=(0.35, 0.7, -1), reach=mix(6, -8, s))
    return p, {"landmine": (pv * [1, 0, 1], I3), "landmine_bar": (pv, R), "v_handle": (h, R)}


# ---------------------------------------------------------------- shoulder press
def rack(b, out=0.165, up=0.012):
    return V3(0, b.sh + up * b.k, b.v_sh[2] + out * b.k)


def overhead(b, p, x, z=0.0):
    S, _ = shoulders(b, p, dir=(0, 1, 0))
    return V3(0, S[1] + np.sqrt(reach(b, 0.985) ** 2 - (x - S[0]) ** 2), b.v_sh[2] + z)


@move(
    32,
    "Barbell Overhead Press",
    cam=28,
    pitch=4,
    t=(0.35, 1.2, 0.35, 1.5),
    labels=("Start: bar at the collarbone", "Press overhead", "Lock out", "Lower with control"),
)
def _(b, s):
    k = b.k
    x = 0.265 * k
    p = stand(b)
    c = mix(rack(b), overhead(b, p, x), s) + V3(0, 0, 0.05 * k * np.sin(np.pi * s))
    p.update(
        pel=(-3 * (1 - s),),
        head=(-10 * np.sin(np.pi * clamp(s * 1.4)), 0),
        arms=dict(at=c + [x, 0, 0], thumb=OV, pole=mix((0.45, -1, 0.80), (1, -0.2, 0.15), s)),
    )
    return p, {"barbell_light": (c, I3)}


@move(
    321,
    "Push Press",
    cam=34,
    pitch=4,
    t=(0.35, 1.5, 0.35, 1.6),
    labels=(
        "Start: bar on the shoulders",
        "Dip, then drive with the legs",
        "Lock out overhead",
        "Back to the shoulders",
    ),
    n=25,
)
def _(b, s):
    k = b.k
    x = 0.265 * k
    dip = phase(s, (0, 0), (0.28, 0.100), (0.50, -0.0), (1, 0))
    hl = phase(s, (0, 0), (0.36, 0), (0.50, 16), (0.72, 0), (1, 0))
    h = phase(s, (0, 0), (0.40, 0), (1, 1))
    p = stand(b)
    q = np.array(p["hip"], float)
    q[1] -= dip * k
    q[1] += 0.040 * k * hl / 16
    q[2] -= 0.025 * k * dip / 0.100
    p["hip"] = q
    p["legs"].update(heel=hl)
    r = rack(b)
    r[1] += q[1] - (b.hip - 0.002 * k)
    t = overhead(b, p, x)
    c = mix(r, t, h) + V3(0, 0, 0.05 * k * np.sin(np.pi * h))
    p.update(
        head=(-10 * np.sin(np.pi * h), 0),
        arms=dict(at=c + [x, 0, 0], thumb=OV, pole=mix((0.45, -1, 0.80), (1, -0.2, 0.15), h)),
    )
    return p, {"barbell_light": (c, I3)}


@move(
    320,
    "Landmine Press",
    cam=50,
    pitch=4,
    t=(0.35, 1.1, 0.35, 1.4),
    labels=("Start at the shoulder", "Press up and forward", "Arm long, reach", "Back to the shoulder"),
)
def _(b, s):
    k = b.k
    p = stand(b, w=1.0)
    p.update(LL=dict(at=(b.hw * 1.1, -0.16 * k), yaw=10, heel=14), RL=dict(at=(-b.hw * 1.1, 0.20 * k), yaw=6))
    q = np.array(p["hip"])
    q[1] -= 0.045 * k
    q[2] = 0.02
    p["hip"] = q
    p["pel"] = (mix(3, 13, s), 0, mix(8, -12, s))
    L = 2.12
    a = V3(b.sw * 0.95, q[1] + b.v_sh[1] - 0.03 * k, 0.19 * k)
    pv = V3(0.05, 0.05, 0)
    pv[2] = a[2] + np.sqrt(L * L - (a[1] - pv[1]) ** 2 - (a[0] - pv[0]) ** 2)
    grip = dict(thumb=(-0.75, 0.75, 0.3), pole=(0.35, -1, -0.1), hand="clasp", r=0.025)

    def end(h):
        e = V3(b.sw * 0.55, q[1] + b.v_sh[1] + 0.42 * k + h, 0)
        e[2] = pv[2] - np.sqrt(L * L - (e[1] - pv[1]) ** 2 - (e[0] - pv[0]) ** 2)
        return e

    p1 = dict(bare(p), pel=(13, 0, -12))
    e = end(taut(b, lambda h: dict(p1, L=dict(grip, at=end(h))), 10, n=20))
    c = mix(a, e, s)
    d = nrm(c - pv)
    c = pv + d * L
    z = d
    x = nrm(np.cross((0, 1, 0), z))
    R = np.stack([x, np.cross(z, x), z], 1)
    p["L"] = dict(at=c, thumb=-d * 0.35 + V3(-0.75, 0.75, 0), pole=(0.35, -1, -0.1), hand="clasp", r=0.025)
    p["R"] = dict(dir=(-0.55, -0.85, -0.35), flex=96, fore=(0.75, -0.1, 0.9), thumb=(0, 0.2, 1), hand="relaxed")
    return p, {"landmine": (pv * [1, 0, 1], RY(180)), "landmine_bar": (pv, R)}


# ---------------------------------------------------------------- curls
CU = ("Start: arms extended", "Curl up", "Contracted", "Lower slowly")


def k_(c, p, b):
    return clamp((c[1] - p["hip"][1]) / (0.2 * b.k)) * 0


def barcurl(b, s, x, thumb, phi=(10, 134), drift=0.14, **k):
    p = stand(b, **k)
    u = V3(0.04, -1, -0.05 + drift * s)
    c, E = elbow_arc(b, p, u, mix(*phi, s), x)
    c[2] = max(c[2], b.front_hip + 0.010)
    p["arms"] = dict(at=c, thumb=thumb, pole=(0.12, -1, -0.55))
    for _ in range(4):  # in front of the hips the bar hangs a little higher than the arm is long
        e = b.solve(p)["err"]
        if e < 0.001:
            break
        c[1] += e * 1.05
    return p, c * [0, 1, 1]


@move(47, "Barbell Biceps Curl", cam=34, t=(0.35, 1.1, 0.35, 1.6), labels=CU)
def _(b, s):
    p, c = barcurl(b, s, 0.225 * b.k, UN)
    return p, {"bar_short": (c, I3)}


@move(48, "EZ Bar Curl", cam=34, t=(0.35, 1.1, 0.35, 1.6), labels=CU)
def _(b, s):
    a = mix(0, 95, s)
    p, c = barcurl(b, s, 0.215, RX(-a) @ V3(0.93, 0, 0.30))
    return p, {"ez_bar": (c + RX(-a) @ V3(0, 0, 0.022), RX(-a))}


@move(
    352,
    "Reverse Barbell Curl",
    cam=34,
    t=(0.35, 1.1, 0.35, 1.6),
    labels=("Overhand grip", "Curl up, wrists straight", "Contracted", "Lower slowly"),
)
def _(b, s):
    p, c = barcurl(b, s, 0.225 * b.k, OV, phi=(10, 126))
    return p, {"bar_short": (c, I3)}


@move(
    52,
    "EZ Bar Preacher Curl",
    cam=52,
    pitch=8,
    t=(0.35, 1.2, 0.35, 1.7),
    labels=("Upper arms on the pad", "Curl up", "Contracted", "Lower until almost straight"),
)
def _(b, s):
    k = b.k
    th = 16 if b.g == "male" else 11
    hip = V3(0, 0.50 * k + 0.02, 0)
    p = dict(hip=hip, pel=(th,), spine=(8,), head=(6, 0), legs=dict(at=(0.24 * k, 0.36 * k), yaw=14))
    u = nrm(V3(0.02, -0.72, 0.72))
    c, E = elbow_arc(b, p, u, mix(16, 118, s), 0.20)
    a = mix(-52, 45, s)
    p["arms"] = dict(at=c, thumb=RX(-a - 0) @ V3(0.93, 0, 0.30), pole=(0.1, -1, -0.3))
    S, _o = shoulders(b, p, dir=u)
    piv = E + V3(0, 0, 0) - u * 0.10 + RX(45) @ V3(0, -0.052 * k, 0)
    piv[0] = 0
    st = V3(0, 0, piv[2] + 0.10)
    return p, {
        "preacher": (piv, RX(45)),
        "preacher_stand": (st * [0, 0, 1] + [0, 0, -0.06], I3),
        "strut": line((0, 0.60, st[2] - 0.11), piv + RX(45) @ V3(0, -0.10, 0)),
        "stool": (V3(0, hip[1] - 0.110 * k + (0.057 if b.g == "male" else 0.035), hip[2] - 0.02), I3),
        "strut#2": line((0, 0.10, hip[2] - 0.02), (0, hip[1] - 0.30 * k, hip[2] - 0.02)),
        "ez_bar": (c * [0, 1, 1] + RX(-a) @ V3(0, 0, 0.022), RX(-a)),
    }


# ---------------------------------------------------------------- forearms, seated at the end of a bench (the athlete looks along +x ... facing +z)
piece(
    "box_seat",
    pad(0.90, 0.07, 0.30, (0, -0.035, 0))
    + (
        beam((0.36, -0.07, 0), (0.36, -0.42, 0), 0.055) + beam((0.36, -0.40, -0.20), (0.36, -0.40, 0.20), 0.055, 0.04)
    ).both()
    + beam((-0.36, -0.20, 0), (0.36, -0.20, 0), 0.05),
)  # low bench across, top at the origin


SIT = dict(male=0.042, female=0.010)  # how much lower than 9.5 % of the body the hips sit, so that the body rests on the seat


def seated(b, top=BENCH, lean=10.0, foot=0.0, w=1.2, z=0.0, yaw=8.0, **k):
    hy = top + 0.095 * b.k - SIT[b.g]
    return dict(
        hip=(0, hy, z),
        pel=(lean,),
        legs=dict(
            at=(b.hw * w, z + b.T1 * np.sqrt(max(0.05, 1 - ((hy - b.ank - b.T2 * 0.99) / b.T1) ** 2)) + foot * b.k),
            yaw=yaw,
        ),
        **k
    )


def wristcurl(b, s, thumb, rng, lean=31, x=0.15):
    k = b.k
    p = seated(b, lean=lean, spine=(12,), head=(14, 0), z=-0.02)
    o = b.solve(p)
    kn = o["kneeL"]
    hj = o["hipjL"]
    W = kn + V3(-0.0, 0.080 * k, 0.055 * k)
    W[0] = x * k
    d = nrm(kn - hj) * [0, 1, 1]
    d = nrm(d + V3(0, 0.02, 0))
    E = W - d * b.L2
    S, _o = shoulders(b, p, dir=nrm(E - V3(b.sw, o["shoulderL"][1], o["shoulderL"][2])))
    w = mix(*rng, s)
    hd = rot(thumb, w) @ d
    G = W + hd * b.hl * 0.82
    p["arms"] = dict(at=G + np.cross(hd, nrm(thumb)) * (0.013 * k + 0.014), thumb=thumb, pole=(0.35, -1, -0.8), wrist=w)
    return p, G


BS = lambda z=-0.02: {"box_seat": (V3(0, BENCH, z), I3)}
WC = ("Forearms on the thighs", "Curl the wrists up", "Hold", "Lower slowly")


@move(71, "Barbell Wrist Curl", cam=48, pitch=14, t=(0.3, 0.8, 0.35, 1.1), labels=WC)
def _(b, s):
    p, c = wristcurl(b, s, UN, (38, -46))
    return p, {**BS(), **at_mid("bar_short")}


@move(
    350,
    "Reverse Wrist Curl",
    cam=48,
    pitch=14,
    t=(0.3, 0.8, 0.35, 1.1),
    labels=("Palms down, forearms supported", "Lift the knuckles", "Hold", "Lower slowly"),
)
def _(b, s):
    p, c = wristcurl(b, s, OV, (-42, 38))
    return p, {**BS(), **at_mid("bar_short")}


@move(
    351,
    "Behind-the-Back Wrist Curl",
    cam=150,
    pitch=4,
    t=(0.3, 0.8, 0.35, 1.1),
    labels=("Bar behind the body", "Curl the wrists up", "Hold", "Let the bar roll down"),
)
def _(b, s):
    k = b.k
    p = stand(b)
    p["arms"] = dict(dir=(0.07, -1, -0.235), flex=5, fore=(0, 0, 1), thumb=(1, 0, 0.0), wrist=mix(6, -58, s))
    p["arms"]["thumb"] = (1, 0, 0)
    return p, at_mid("bar_short")


# ---------------------------------------------------------------- hips
def bridge(b, s, sup, L, a, bar=True, foot=0.93, elbow=(1, -0.4, -0.6)):
    k = b.k
    hip = sup + RX(a) @ V3(0, -L, 0)
    c = hip + RX(a) @ V3(0, 0.03 * k, b.front_hip + 0.046)
    return hip, c


@move(
    108,
    "Barbell Hip Thrust",
    cam=68,
    pitch=8,
    t=(0.35, 1.1, 0.5, 1.3),
    labels=("Hips low", "Drive the hips up", "Squeeze at the top", "Lower"),
)
def _(b, s):
    k = b.k
    piv = V3(0, BENCH, 0)
    a = mix(-50, -95, s)
    L = b.trunk * 0.80
    hip = piv + RX(a) @ V3(0, -L, b.back_chest * 0.80)
    c = hip + RX(a) @ V3(0, 0.03 * k, b.front_hip + 0.052)
    return dict(
        pony=(0, -0.6, -0.8),
        hip=hip,
        pel=(a,),
        spine=(mix(8, 0, s),),
        head=(mix(26, 30, s), 0),
        arms=dict(at=c + [0.36 * k, 0, 0], thumb=OV, pole=(1, -0.4, -0.6)),
        legs=dict(at=(0.19 * k, L + b.T1 * 0.95), yaw=14, pole=(0.22, 1, 0.35)),
    ), {"box_seat": (piv + V3(0, 0, -0.13), I3), "barbell": (c, I3)}


@move(
    109,
    "Barbell Glute Bridge",
    cam=68,
    pitch=12,
    t=(0.35, 1.0, 0.5, 1.2),
    labels=("Lie on the floor", "Drive the hips up", "Squeeze at the top", "Lower"),
)
def _(b, s):
    k = b.k
    a = mix(-90, -123, s)
    L = b.trunk * 0.96
    piv = V3(0, 0.018, -L)
    hip = piv + RX(a) @ V3(0, -L, 0) * [0, -1 if False else 1, 1]
    R = RX(a)
    hip = V3(0, 0.018, 0) + V3(0, b.back_chest * 0.95, -L) + R @ V3(0, -L, 0)
    c = hip + R @ V3(0, 0.02 * k, b.front_hip + 0.056)
    return dict(
        pony=(0, 0.25, -1),
        hip=hip,
        pel=(a,),
        spine=(mix(0, 12, s),),
        head=(mix(2, 22, s), 0),
        arms=dict(at=c + [0.33 * k, 0, 0], thumb=OV, pole=(1, -0.7, -0.2)),
        legs=dict(at=(0.18 * k, 0.44 * k), yaw=12, pole=(0.2, 1, 0.3)),
    ), {"mat": (V3(0, 0, -0.10), I3), "barbell": (c, I3)}


# ---------------------------------------------------------------- power clean
@move(
    395,
    "Power Clean",
    cam=58,
    pitch=5,
    t=(0.4, 1.9, 0.5, 1.9),
    labels=(
        "Start: bar over mid-foot",
        "Pull, extend explosively, get under",
        "Catch and stand up",
        "Lower with control",
    ),
    n=33,
)
def _(b, s):
    k = b.k
    x = 0.262 * k
    yt = hang(b, stand(b), x, (MID + 0.075) * k)
    fr = V3(0, b.v_sh[1] + 0.060 * k, b.v_sh[2] + 0.108 * k)
    if s <= 0.42:
        q = s / 0.42
        z = shin(b, q, 0.030, 0.085)
        y = mix(0.225, yt + 0.02 * k, q)
        hl = 0
        p = pull(
            b,
            min(y, yt),
            phase(q, (0, 101), (0.55, 35), (1, 20)),
            x,
            z,
            over=mix(0.02, -0.02, q),
            gaze=(0, mix(-0.3, 0, q), 1),
        )
        p["arms"] = dict(at=(x, min(y, yt), z), thumb=OV, pole=(0.8, 0, -0.7))
        return p, {"barbell": ((0, min(y, yt), z), I3)}
    p1 = pull(b, yt, 20, x, shin(b, 1, 0.030, 0.085), over=-0.02)
    h1 = np.array(p1["hip"])
    t1 = p1["pel"][0]
    dip = 0.16 * k
    h2 = V3(0, b.hip + 0.045 * k, 0.03 * k)
    hs = V3(0, b.hip - 0.004 * k, 0)
    hc = V3(0, b.hip - dip, -0.05 * k)
    q = (s - 0.42) / 0.58
    hip = phase(q, (0, h1), (0.22, h2), (0.62, hc), (1, hs))
    th = phase(q, (0, t1), (0.22, -5), (0.62, 7), (1, 0))
    hl = phase(q, (0, 0), (0.22, 26), (0.45, 0), (1, 0))
    p = dict(
        hip=hip,
        pel=(float(th),),
        legs=dict(at=(b.hw * mix(1.05, 1.35, clamp((q - 0.25) / 0.3)), 0), yaw=mix(7, 16, q), heel=float(hl)),
        gaze=(0, 0, 1),
    )
    c0 = V3(0, yt, (MID + 0.085) * k)
    c2 = tp(p, fr[1], fr[2])
    y = phase(q, (0, c0[1]), (0.22, yt + 0.16 * k), (0.50, b.hip + 0.46 * k), (0.62, c2[1])) if q < 0.62 else c2[1]
    z = phase(q, (0, c0[2]), (0.22, (MID + 0.09) * k), (0.45, 0.24 * k), (0.62, c2[2])) if q < 0.62 else c2[2]
    r = clamp((q - 0.34) / 0.32)
    c = V3(0, float(y), float(z))
    rk = front_rack(b, p, c)
    pole = phase(r, (0, (0.9, 0.5, -0.35)), (0.45, (1, -0.45, 0.25)), (0.75, (0.45, -1, 0.55)), (1, rk["pole"]))
    p["arms"] = dict(
        at=mix(c + [x, 0, 0], rk["at"], smooth(r)),
        thumb=mix(OV, rk["thumb"], r),
        pole=pole,
        hand=lerp_hand("bar", "hook", smooth(r)),
        shrug=phase(q, (0, 0), (0.25, 12), (0.6, 8), (1, 8)),
        reach=10 * r,
    )
    return p, {"barbell": (c, I3)}
