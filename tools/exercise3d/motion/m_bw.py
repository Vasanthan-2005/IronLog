from moves import *

I3 = np.eye(3)
OV = (-1, 0, 0)
UN = (1, 0, 0)
NE = (0, 0, 1)
from m_free import seated, BS, rollers

SS = lambda q: smooth(clamp(q))


# ---------------------------------------------------------------- straight body supported on hands / forearms and toes
def plankline(b, sh_y, z_sh, x=0.0, foot=0.10, sag=0.0, heel=None, pike=0.0, floor=0.0, w=1.0, **k):
    """body as a straight line from the toes to the shoulders, shoulders at height sh_y and depth z_sh (head towards +z). returns the pose"""
    L = b.leg * 0.998
    T = np.hypot(b.v_sh[1], b.v_sh[2])
    d0 = np.degrees(np.arctan2(b.v_sh[2], b.v_sh[1]))
    A = V3(0, 0.15 * b.k, 0)
    zt = 0.0
    for _ in range(30):  # foot position so that everything fits
        al = np.arcsin(np.clip((sh_y - A[1]) / (L + T), -1, 1))
        h = min(72, 90 - np.degrees(al) - 10) if heel is None else heel
        A, F = b.foot((b.hw * w, zt), 4, h, floor)
        H = A * [0, 1, 1] + (L) * V3(0, np.sin(al), np.cos(al))
        S = H + T * V3(0, np.sin(al), np.cos(al))
        zt += z_sh - S[2]
    H = H + V3(0, -sag * b.k, 0)
    th = 90 - np.degrees(al) - d0 * 0
    p = dict(
        hip=H,
        pel=(th - d0,),
        legs=dict(at=(b.hw * w, zt), yaw=4, heel=h, y=floor, pole=(0, -1, 0.0)),
        gaze=(0, -1, 0.75),
        gazek=0.35,
    )
    p.update(k)
    return p


def pushup(
    b,
    s,
    x,
    hy=0.0,
    elbow=(0.62, 0.25, -1),
    deep=0.095,
    fing=(0.10, 0, 1),
    z=0.0,
    **k
):
    """hands on a surface at height hy; s = 0 arms straight, 1 = chest close to the surface"""
    S0, _ = shoulders(b, dict(hip=(0, 1, 0), pel=(80,)), dir=(0, -1, 0))
    dx = S0[0] - x * b.k
    hi = hy + np.sqrt(((b.L1 + b.L2) * 0.985) ** 2 - dx * dx) + 0.022 * b.k
    lo = hy + b.front_chest * 0.86 + deep * b.k * 0.35
    arm = dict(at=(x * b.k, hy + 0.002, z), palm=(0, -1, 0), fing=fing, hand="flat", pole=elbow)
    hi += taut(b, lambda q: dict(plankline(b, hi + q, z, **k), arms=dict(arm, reach=8)), 6)
    p = plankline(b, mix(hi, lo, s), mix(0.0, 0.045 * b.k, s) + z, **k)
    p["arms"] = dict(arm, reach=mix(8, -4, s))
    return p


PU = ("Arms straight, body in line", "Lower the chest", "Chest above the floor", "Push up")


@move(15, "Push-Up", cam=70, pitch=12, t=(0.35, 1.2, 0.25, 1.0), labels=PU)
def _(b, s):
    return pushup(b, s, 0.27), {}


@move(
    70,
    "Diamond Push-Up",
    cam=58,
    pitch=16,
    t=(0.35, 1.2, 0.25, 1.0),
    labels=("Hands close under the chest", "Elbows stay close", "Chest above the hands", "Push up"),
)
def _(b, s):
    return pushup(b, s, 0.052, elbow=(0.55, 0.35, -1), fing=(-0.62, 0, 1), z=-0.05 * b.k * 0 + 0.0, deep=0.13), {}


@move(
    305,
    "Incline Push-Up",
    cam=70,
    pitch=8,
    t=(0.35, 1.2, 0.25, 1.0),
    labels=("Hands on the bench", "Lower the chest", "Chest at the bench", "Push up"),
)
def _(b, s):
    return pushup(b, s, 0.27, hy=BENCH), {"box_seat": (V3(0, BENCH, 0.02), I3)}


@move(
    325,
    "Pike Push-Up",
    cam=74,
    pitch=8,
    t=(0.35, 1.3, 0.25, 1.1),
    labels=("Hips high", "Lower the head between the hands", "Head above the floor", "Push up"),
)
def _(b, s):
    k = b.k
    x = 0.27 * k
    zf = -0.80 * k
    hl = float(mix(34, 50, s))
    A, F = b.foot((b.hw, zf), 4, hl)
    zh = 0.13 * k
    L = b.leg * 0.995
    T = float(np.hypot(b.v_sh[1], b.v_sh[2]))
    d0 = np.degrees(np.arctan2(b.v_sh[2], b.v_sh[1]))

    def body(y, s):  # shoulders at height y; the hips are where legs and trunk meet
        S = V3(0, y, mix(-0.01, 0.135, s) * k)
        v = S[1:] - A[1:]
        D = np.hypot(*v)
        q = (L * L - T * T + D * D) / (2 * D)
        e = v / D
        n = np.array([abs(e[1]), -e[0] * np.sign(e[1])])
        H = A[1:] + e * q + n * np.sqrt(max(0, L * L - q * q))
        H = V3(0, H[0], H[1])
        u = nrm(S - H)
        th = float(np.degrees(np.arctan2(u[2], u[1]))) - d0
        return dict(
            hip=H,
            pel=(th % 360,),
            gaze=(0, -1, -0.35),
            gazek=0.5,
            legs=dict(at=(b.hw, zf), yaw=4, heel=hl, pole=(0, -0.2, 1)),
            arms=dict(
                at=(x, 0.002, zh),
                palm=(0, -1, 0),
                fing=(0.1, 0, 1),
                hand="flat",
                pole=(0.75, 0.2, -1),
                shrug=mix(10, 2, s),
            ),
        )

    y0 = (b.L1 + b.L2) * 0.985
    y0 += taut(b, lambda q: body(y0 + q, 0.0), 7, n=9)
    return body(mix(y0, 0.385 * k, s), s), {}


@move(
    384,
    "Mountain Climber",
    cam=70,
    pitch=10,
    cyc=1.5,
    n=33,
    labels=((0.0, "Left knee to the chest"), (0.5, "Right knee to the chest")),
    thumb=(0.0, 0.5),
)
def _(b, s):
    k = b.k
    p = pushup(b, 0.0, 0.25, z=0.0)
    H0 = np.array(p["hip"], float)
    t0 = p["pel"][0]
    S = H0 + RX(t0) @ V3(0, b.v_sh[1], b.v_sh[2])
    T = float(np.hypot(b.v_sh[1], b.v_sh[2]))
    at = p["legs"]["at"]
    h0 = p["legs"]["heel"]
    p.pop("legs")
    c0 = abs(np.cos(2 * np.pi * s))
    hy = H0[1] + 0.012 * k + 0.115 * k * (1 - c0**0.8)
    H = V3(0, hy, S[2] - np.sqrt(T * T - (S[1] - hy) ** 2))
    u = S - H
    p["hip"] = H
    p["pel"] = (t0 + float(np.degrees(np.arctan2(u[2], u[1]) - np.arctan2(*(S - H0)[[2, 1]]))),)
    A0, F0 = b.foot((b.hw, at[1]), 4, h0)
    A1 = (
        H0 + V3(0, 0, 0) + [0, -0.340 * k, -0.055 * k]
    )  # q = 0 knee forward … .5 leg back; quick change, short stay at both ends
    for sd, q in (("LL", s), ("RL", (s + 0.5) % 1.0)):
        sg = 1 if sd == "LL" else -1
        c = np.cos(2 * np.pi * q)
        f = 0.5 + 0.5 * np.sign(c) * abs(c) ** 0.62
        A = mix(A0, A1, f) + V3(0, 0.17 * k * np.sin(np.pi * clamp(f)), 0)
        A[0] = sg * (b.hw + 0.02 * k * np.sin(np.pi * clamp(f)))
        a = mix(h0, 152, smooth(clamp(f * 1.25)))
        p[sd] = dict(ank=A, Rf=RX(float(a)), toe=float(mix(-h0, -10, clamp(f * 2.2))), pole=(sg * 0.22, -0.6, 0.9))
    return p, {}


@move(
    135,
    "Forearm Plank",
    cam=76,
    pitch=8,
    cyc=4.0,
    n=17,
    labels=((0.0, "Hold: head, hips and heels in line"), (0.5, "Breathe, squeeze glutes and abs")),
    thumb=(0.0, 0.5),
)
def _(b, s):
    k = b.k
    y = b.L1 + 0.05 * k
    e = 0.044 * k
    arm = dict(dir=(0.05, -1, 0.0), flex=90, fore=(-0.20, 0, 1), thumb=(0, 1, 0), hand="fist")
    for _ in range(4):
        p = plankline(b, y, 0.0)
        p["arms"] = arm
        o = b.solve(p)
        y += e - o["elbowL"][1]
    p = plankline(b, y + 0.003 * k * np.sin(2 * np.pi * s), 0.0)
    p["arms"] = arm
    return p, {}


@move(
    136,
    "Side Plank",
    cam=-4,
    pitch=8,
    cyc=4.0,
    n=17,
    labels=((0.0, "Elbow under the shoulder, hips high"), (0.5, "Hold a straight line and breathe")),
    thumb=(0.0, 0.5),
    alt=60,
)
def _(b, s):
    k = b.k
    e = 0.044 * k
    y = 0.6 * k
    al = 18.0
    arm = dict(dir=(0.0, -1, 0.0), flex=90, fore=(-0.06, 0, 1), thumb=(0, 1, 0), hand="fist")

    def mk(al, y):
        Gp = RZ(-(90 - al))
        up = Gp @ V3(0, 1, 0)
        H = V3(0, y, 0)
        A = H + Gp @ V3(b.hw, 0, 0) - up * b.leg * 0.999
        p = dict(hip=H, pelR=Gp, head=(2, 0), spine=(0, -3, 0))
        F = Gp @ RX(4)
        p["LL"] = dict(ank=A + V3(0, 0, 0.03 * k), Rf=F, pole=(0, 0, 1))
        p["RL"] = dict(
            ank=H + Gp @ V3(-b.hw, 0, 0) * 0.62 - up * b.leg * 0.996 + V3(0, 0.0, -0.03 * k), Rf=F, pole=(0, 0, 1)
        )
        p["L"] = arm
        c = H + Gp @ V3(-b.hw - 0.075 * k, 0.055 * k, 0.02 * k)
        p["R"] = dict(
            at=c, palm=Gp @ V3(1, 0, 0), fing=Gp @ V3(0.0, -0.75, 0.65), hand="relaxed", pole=Gp @ V3(-0.3, 0.2, -1)
        )
        return p, A

    for _ in range(7):
        p, A = mk(al, y)
        o = b.solve(p)
        y += e - o["elbowL"][1]
        al += float(np.degrees((A[1] - 0.082 * k + (e - o["elbowL"][1])) / b.leg))
    return mk(al + 0.3 * np.sin(2 * np.pi * s), y + 0.002 * k * np.sin(2 * np.pi * s))[0], {}


# ---------------------------------------------------------------- dips
@move(
    13,
    "Chest Dip",
    cam=52,
    pitch=4,
    t=(0.35, 1.3, 0.25, 1.1),
    labels=("Arms straight, lean forward", "Lower with the elbows out", "Elbows at 90 degrees", "Press up"),
)
def _(b, s):
    return dip(b, s, th=(16, 32), pole=(0.55, 0.2, -1), kn=(75, 82), low=0.245, fw=0.165), {"dip_bars": (V3(0, 0, 0), I3)}


def dip(b, s, th=(3, 9), pole=(0.12, 0.2, -1), kn=(62, 88), low=0.258, fw=0.150):
    """parallel bars: arms straight (s = 0) -> upper arms level (s = 1), forearms close to upright; low, fw = shoulders above and in front of the hands"""
    k = b.k
    bar = 1.25

    def body(s, q=0.0):
        t = float(mix(*th, s))
        S0, _ = shoulders(b, dict(hip=(0, 1, 0), pel=(t,)), dir=(0.1, -1, -0.2))
        r = reach(b, 0.975)
        top = bar + np.sqrt(r * r - (S0[0] - 0.30) ** 2) + q
        S = V3(0, mix(top, bar + low * k, s), mix(0.02, fw, s) * k)
        return dict(
            hip=S - (S0 - V3(0, 1, 0)) * [0, 1, 1],
            pel=(t,),
            gaze=(0, -0.25, 1),
            legs=dict(
                thigh=nrm(V3(0.10, -1, -0.02 if th[1] > 15 else 0.06)),
                flex=float(mix(*kn, s)),
                pole=(0.05, 0, 1),
                point=32,
            ),
            arms=dict(at=(0.30, bar, 0), thumb=NE, pole=pole, r=0.018, reach=mix(-2, 6, s), shrug=mix(-4, 3, s)),
        )

    return body(s, taut(b, lambda q: body(0.0, q)))


@move(
    67,
    "Triceps Parallel Bar Dip",
    cam=60,
    pitch=4,
    t=(0.35, 1.3, 0.25, 1.1),
    labels=("Arms straight, trunk upright", "Elbows point back", "Elbows at 90 degrees", "Press up"),
)
def _(b, s):
    return dip(b, s), {"dip_bars": (V3(0, 0, 0), I3)}


@move(
    69,
    "Bench Dip",
    cam=66,
    pitch=8,
    t=(0.35, 1.2, 0.25, 1.0),
    labels=("Hands on the bench edge", "Lower the hips, elbows back", "Upper arms level", "Press up"),
)
def _(b, s):
    k = b.k
    zb = -0.15
    x = 0.215 * k
    r = (b.L1 + b.L2) * 0.977
    Ay = b.ank + 0.012 * k

    def hipat(s):
        t = float(mix(-2, 4, s))
        S0, _ = shoulders(b, dict(hip=(0, 1, 0), pel=(t,)), dir=(0.02, -1, -0.2))
        dS = S0 - V3(0, 1, 0)
        top = BENCH + 0.030 * k + np.sqrt((r * 0.995) ** 2 - (S0[0] - x) ** 2 - (0.09 * k) ** 2)
        low = BENCH + 0.262 * k  # upper arms level, not deeper
        H = V3(0, mix(top, low, s), zb + 0.02 + mix(0.10, 0.16, s) * k) - dS * [0, 1, 1]
        H[2] = max(H[2], b.back_hip * 0.98 + 0.0)
        return H, t

    H, t = hipat(s)
    H0, _ = hipat(0.0)
    Z = H0[2] + np.sqrt((b.leg * 0.975) ** 2 - (H0[1] - Ay) ** 2)
    p = dict(
        hip=H,
        pel=(t,),
        gaze=(0, -0.05, 1),
        arms=dict(
            at=(x, BENCH + 0.004, zb + 0.068),
            palm=(0, -0.86, -0.50),
            fing=(0.05, -0.50, 0.86),
            hand="flat",
            pole=(0.10, 0.1, -1),
        ),
        legs=dict(ank=(b.hw * 1.05, Ay, Z), Rf=RX(-32), pole=(0, 1, 0.2)),
    )
    return p, {"box_seat": (V3(0, BENCH, zb - 0.075), I3)}


# ---------------------------------------------------------------- hanging from a bar
BAR = V3(0, 2.50, 0)


def hanging(b, s, x, thumb, up=0.0, lean=0.0, pole=(0.6, -1, -0.1), flex=8.0, lz=0.0, drop=None, **k):
    """up: 0 dead hang ... 1 chin above the bar"""
    if up < 1 and drop is None:
        drop = taut(
            b, lambda q: hanging(b, s, x, thumb, 0.0, 0.0 if up else lean, pole, lz=lz, drop=q, **k), flex, n=8
        )
    k_ = b.k
    S0, _ = shoulders(b, dict(hip=(0, 1, 0), pel=(0,)), dir=(0.1, 1, 0), shrug=8)
    r = reach(b, 0.968)
    dx = x * k_ - S0[0]
    low = BAR[1] - np.sqrt(r * r - dx * dx - (lz * k_) ** 2) - (drop or 0.0)
    top = BAR[1] - 0.165 * k_
    y = mix(low, top, up)
    t = lean
    G = RX(t)
    dS = G @ V3(0, b.v_sh[1] + (S0[1] - 1 - b.v_sh[1]) * (1 - up * 0.75), b.v_sh[2])
    H = V3(0, y, mix(0.0, -0.135 * k_, smooth(clamp(up * 1.05))) + lz * k_ * (1 - up)) - dS
    p = dict(
        hip=H,
        pel=(float(t),),
        arms=dict(at=(x * k_, BAR[1], 0), thumb=thumb, pole=pole, shrug=mix(8, -6, up), reach=mix(0, -8, up), r=0.016),
    )
    p.update(k)
    return p


def chinup(b, s, x, thumb, lean, pole, over=0.035, **k):
    p = hanging(b, s, x, thumb, up=s, lean=lean * s, pole=pole, **k)
    q = hanging(b, 1.0, x, thumb, up=1.0, lean=lean, pole=pole, **k)
    o = b.solve(q)
    G, P = o["head"]
    chin = P + G @ V3(0, -0.035 * b.k, 0.095 * b.k)
    p["hip"] = np.asarray(p["hip"]) + V3(
        0,
        (BAR[1] + over * b.k - chin[1]) * smooth(clamp(s)),
        -max(0, chin[2] + 0.0 + 0.045) * smooth(clamp((s - 0.35) / 0.65)) * 0,
    )
    return p


RIG = {"pullup_rig": (V3(0, 0, 0), I3)}
HL = dict(thigh=(0.03, -1, -0.07), flex=26, pole=(0.03, 0, 1), point=30)


@move(
    22,
    "Pull-Up",
    cam=152,
    pitch=2,
    t=(0.35, 1.3, 0.35, 1.7),
    labels=("Dead hang", "Pull the chest towards the bar", "Chin above the bar", "Lower under control"),
    alt=-130,
)
def _(b, s):
    return chinup(b, s, 0.36, OV, -17, (0.9, -1, -0.12), gaze=(0, mix(0.15, 0.35, s), 1), legs=HL), RIG


@move(
    165,
    "Chin Up",
    cam=36,
    pitch=2,
    t=(0.35, 1.3, 0.35, 1.7),
    labels=("Dead hang, palms towards you", "Pull the elbows down", "Chin above the bar", "Lower under control"),
    alt=130,
)
def _(b, s):
    return chinup(b, s, 0.20, UN, -14, (0.22, -1, 0.55), gaze=(0, mix(0.15, 0.30, s), 1), legs=HL), RIG


@move(
    78,
    "Dead Hang",
    cam=150,
    pitch=2,
    cyc=4.0,
    n=17,
    labels=((0.0, "Hang with long arms"), (0.5, "Grip firmly and breathe")),
    thumb=(0.0, 0.5),
    alt=-120,
)
def _(b, s):
    a = 2 * np.pi * s
    return (
        hanging(
            b,
            s,
            0.31,
            OV,
            lz=0.012 * np.sin(a),
            lean=0.8 * np.sin(a),
            legs=dict(thigh=(0.03, -1, -0.02 + 0.012 * np.sin(a)), flex=6, pole=(0.03, 0, 1), point=34),
            gaze=(0, 0, 1),
        ),
        RIG,
    )


@move(
    130,
    "Hanging Leg Raise",
    cam=62,
    pitch=2,
    t=(0.35, 1.3, 0.35, 1.7),
    labels=("Hang still", "Raise the legs, curl the pelvis", "Legs above level", "Lower under control"),
)
def _(b, s):
    a = mix(4, 104, s) * D2R
    return (
        hanging(
            b,
            s,
            0.31,
            OV,
            lz=-0.10 * s,
            lean=mix(2, -24, s),
            spine=(mix(0, 20, s),),
            legs=dict(thigh=(0.03, -np.cos(a), np.sin(a)), flex=mix(5, 7, s), pole=(0, np.sin(a), np.cos(a)), point=30),
            gaze=(0, -0.1 * s, 1),
        ),
        RIG,
    )


@move(
    131,
    "Hanging Knee Raise",
    cam=62,
    pitch=2,
    t=(0.35, 1.1, 0.35, 1.5),
    labels=("Hang still", "Pull the knees up", "Pelvis curled, knees high", "Lower under control"),
)
def _(b, s):
    a = mix(4, 124, s) * D2R
    return (
        hanging(
            b,
            s,
            0.31,
            OV,
            lz=-0.09 * s,
            lean=mix(2, -22, s),
            spine=(mix(0, 26, s),),
            legs=dict(
                thigh=(0.03, -np.cos(a), np.sin(a)), flex=mix(8, 108, s), pole=(0, np.sin(a), np.cos(a)), point=26
            ),
            gaze=(0, -0.15 * s, 1),
        ),
        RIG,
    )


@move(
    314,
    "Inverted Row",
    cam=66,
    pitch=8,
    t=(0.35, 1.1, 0.35, 1.4),
    labels=(
        "Arms straight, body in line",
        "Pull the chest to the bar",
        "Squeeze the shoulder blades",
        "Lower with control",
    ),
)
def _(b, s):
    k = b.k
    bx = 0.29 * k
    bar = V3(0, 1.0, 0.055)
    L = b.leg * 0.998
    T = np.hypot(b.v_sh[1], b.v_sh[2])
    d0 = np.degrees(np.arctan2(b.v_sh[2], b.v_sh[1]))
    A = V3(0, 0.092 * k, 0)
    rise = lambda y: np.arcsin(np.clip((y - A[1]) / (L + T), -1, 1))
    y1 = bar[1] - b.front_chest * 0.84 - 0.040 * k
    zA = bar[2] - 0.115 * k + np.cos(rise(y1)) * (L + T)  # the heels stay; at the top the bar is over the lower chest

    def body(y, s):  # head towards -z, face up: the trunk direction runs from the heels (at +z) to the shoulders
        al = rise(y)
        return dict(
            hip=V3(0, A[1] + L * np.sin(al), zA - L * np.cos(al)),
            pel=(-(90 - np.degrees(al)) - d0,),
            pony=(0, -1, -0.15),
            head=(6, 0),
            legs=dict(ank=(b.hw * 1.0, A[1], zA), Rf=RX(-62), pole=(0, 1, 0.1)),
            arms=dict(at=(bx, bar[1], bar[2]), thumb=OV, pole=(0.8, -1, 0.35), r=0.0155, reach=mix(8, -8, s)),
        )

    y0 = bar[1] - (b.L1 + b.L2)
    y0 -= taut(b, lambda q: body(y0 - q, 0.0), 6, n=10)
    return body(mix(y0, y1, s), s), {"low_bar": (V3(0, 0, 0), I3)}


# ---------------------------------------------------------------- legs
@move(
    365,
    "Bodyweight Squat",
    cam=44,
    pitch=6,
    t=(0.35, 1.5, 0.25, 1.2),
    labels=("Stand tall", "Sit down between the hips", "Heels down, chest up", "Stand up"),
)
def _(b, s):
    p = squat(b, s, V3(0, b.v_sh[1] * 0.62, 0.07 * b.k), deep=0.49, lean=(1, 30), yaw=20)
    a = mix(16, 86, s) * D2R
    p.update(
        gaze=(0, 0, 1),
        arms=dict(
            dir=(mix(0.12, 0.02, s), -np.cos(a), np.sin(a)),
            flex=mix(12, 8, s),
            fore=(0, 0.2, 1),
            thumb=(-0.5, 0.8 * s, 1),
            hand="relaxed",
            reach=6 * s,
        ),
    )
    return p, {}


@move(
    366,
    "Wall Sit",
    cam=62,
    pitch=6,
    cyc=4.0,
    n=17,
    labels=((0.0, "Back flat, thighs level"), (0.5, "Hold and breathe")),
    thumb=(0.0, 0.5),
)
def _(b, s):
    k = b.k
    w = -(b.back_chest + 0.004)
    hy = b.ank + b.T2 * 0.998
    zz = 0
    H = V3(0, hy + 0.02 * k, 0)
    zf = b.T1 * 0.985
    q = np.sin(2 * np.pi * s)
    p = dict(hip=H, pel=(-1.5,), spine=(0.5 * q,), gaze=(0, 0, 1), legs=dict(at=(b.hw * 1.25, zf), yaw=8))
    p["arms"] = dict(dir=(0.10, -1, 0.03), flex=10, fore=(-0.2, 0, 1), thumb=(-0.3, 0, 1), hand="relaxed")
    return p, {"wall": (V3(0, 0, min(w, -(b.back_hip - 0.02))), I3)}


@move(
    368,
    "Nordic Hamstring Curl",
    cam=70,
    pitch=6,
    t=(0.4, 2.2, 0.25, 1.5),
    labels=(
        "Kneel tall, ankles held",
        "Lower as slowly as you can",
        "Hips straight, hands ready",
        "Push up and pull back",
    ),
)
def _(b, s):
    k = b.k
    yk = 0.050 + 0.052 * k
    K = V3(b.hw * 1.0, yk, 0)
    a = mix(2, 66, s) * D2R
    u = V3(0, np.cos(a), np.sin(a))
    H = V3(0, yk, 0) + u * b.T1 * 0.998
    t = np.degrees(a) + mix(0, -1, s)
    ank = V3(b.hw * 1.0, 0.050 + 0.066 * k, -b.T2 * 0.99)
    q = dict(hip=H, pel=(float(t),), gaze=(0, mix(0, -0.6, s), 1), legs=dict(ank=ank, Rf=RX(158), pole=(0, -0.35, 1)))
    ph = mix((0.16, -1, 0.25), (0.20, -0.55, 0.85), SS(s * 1.1))
    q["arms"] = dict(
        dir=ph,
        flex=float(mix(80, 72, s)),
        fore=mix((-0.3, 0.3, 1), (0, 0.25, 1), s),
        thumb=(-1, 0.35, 0.0) if False else (-1, 0.2, -0.2),
        hand="open",
    )
    yr = ank[1] + 0.046 * k + 0.045
    return q, {
        "kneepad": (V3(0, 0, 0.02), I3),
        "nordic": (V3(0, 0, ank[2] + 0.10 * k), I3),
        "nordic_roll": (V3(0, yr, ank[2] + 0.10 * k), I3),
    }


piece(
    "nordic",
    (
        beam((0.36, 0, -0.02), (0.36, 0.34, -0.02), 0.055) + beam((0.36, 0.03, -0.24), (0.36, 0.03, 0.20), 0.055, 0.05)
    ).both()
    + beam((-0.36, 0.03, -0.22), (0.36, 0.03, -0.22), 0.05),
)
piece(
    "nordic_roll",
    cyl((-0.35, 0, 0), (0.35, 0, 0), 0.013, "steel")
    + (
        cyl((0.03, 0, 0), (0.27, 0, 0), 0.045, "pad", 20) + box(0.03, 0.09, 0.07, "light", 0.004, (0.335, 0.0, -0.03))
    ).both(),
)


@move(
    373,
    "Tibialis Raise",
    cam=62,
    pitch=5,
    t=(0.3, 0.8, 0.45, 1.1),
    labels=("Back on the wall, heels forward", "Lift the toes", "Toes high, hold", "Lower slowly"),
    zoom=("ankleL", 0.62),
)
def _(b, s):
    k = b.k
    t = -9.0
    f = mix(-1, 30, s)
    L = b.leg * 0.998
    back = V3(0, 0, 0)
    hb = 0.045 * k
    heel = V3(b.hw * 1.05, 0, 0)
    F = RX(-f)
    A = heel + F @ V3(0, b.ank, hb)
    a = 11.0 * D2R
    H = V3(0, A[1] + L * np.cos(a), A[2] - L * np.sin(a))
    p = dict(
        hip=H,
        pel=(-3.0,),
        gaze=(0, -0.1, 1),
        legs=dict(ank=A, Rf=F, pole=(0, 0, 1)),
        arms=dict(dir=(0.14, -1, 0.02), flex=12, fore=(0, 0, 1), thumb=(-0.3, 0, 1), hand="relaxed"),
    )
    zw = H[2] - b.back_chest * 1.0 - 0.018 * k
    return p, {"wall": (V3(0, 0, zw), I3)}


# ---------------------------------------------------------------- abdominal work on a mat
MAT = lambda z=0.0: {"mat": (V3(0, 0, z), I3)}
FL = 0.018


def lying(b, **k):
    p = supine(b, top=FL, arch=0.0, **k)
    p["spine"] = (0,)
    p["pony"] = (0, 0.18, -1)
    return p


def curlup(b, p, c, neck=0.0):
    p["pel"] = (p["pel"][0] + float(c) * 0.12,)
    p["spine"] = (float(c), 0, 0)
    p["head"] = (6 + float(neck), 0)
    p.pop("low", None)
    return p


def ears(b, p, w=0.0, lift=0.0):  # fingertips beside the ears, elbows wide
    k = b.k
    o = b.solve(dict(p, arms=dict(dir=(1, 0, 0), flex=90)))
    G, P = o["head"]
    q = lambda x, y, z: P + G @ V3(x, y, z)
    return dict(
        at=q(0.150 * k, 0.050 * k, -0.030 * k),
        palm=G @ V3(-0.30, 0.10, 0.95),
        fing=G @ V3(-0.92, 0.30, -0.28),
        hand="relaxed",
        pole=o["chest"][0] @ V3(1, 0.35, -0.05 + w),
    )


@move(
    216,
    "Abdominal Crunch (Bodyweight)",
    cam=70,
    pitch=14,
    t=(0.35, 1.0, 0.4, 1.4),
    labels=("Lower back on the floor", "Curl the shoulder blades up", "Squeeze the abs", "Lower slowly"),
)
def _(b, s):
    p = lying(b, feet=(0.17, 0.40))
    p["legs"]["pole"] = (0.1, 1, 0.3)
    curlup(b, p, mix(0, 33, s), mix(0, 8, s))
    p["arms"] = ears(b, p, 0.35 * s)
    p["pony"] = mix((0, 0.18, -1), (0, -0.75, -0.9), s)
    return p, MAT(-0.25)


@move(
    381,
    "Decline Sit-Up",
    cam=72,
    pitch=10,
    t=(0.35, 1.5, 0.3, 1.8),
    labels=("Lie back, feet hooked", "Roll up one vertebra at a time", "Trunk upright", "Lower slowly"),
)
def _(b, s):
    p = supine(b, inc=-15, arch=0)
    q = rollers(b, p, -15)
    t0 = p["pel"][0]
    e = smooth(s)
    p["pel"] = (float(mix(t0, -26, SS((s - 0.18) / 0.82))),)
    p["spine"] = (float(phase(s, (0, 0), (0.45, 44), (1, 38))),)
    p["head"] = (10, 0)
    p["pony"] = mix((0, -0.10, -1), (0, -1, -0.35), SS(s * 1.6))
    k = b.k
    o = b.solve(dict(p, arms=dict(dir=(0, 0, 1), flex=90)))
    G, P = o["chest"]
    c = P + G @ V3(-0.085 * k, 0.055 * k, 0.125 * k)
    p["arms"] = dict(
        at=c, palm=G @ V3(-0.25, 0.1, -1), fing=G @ V3(-0.85, 0.5, 0.0), hand="relaxed", pole=G @ V3(0.55, -1, 0.45)
    )
    return p, {**bench(-15), **q}


@move(
    382,
    "Reverse Crunch",
    cam=72,
    pitch=12,
    t=(0.35, 1.1, 0.35, 1.5),
    labels=("Knees above the hips", "Curl the hips off the floor", "Knees towards the chest", "Lower slowly"),
)
def _(b, s):
    k = b.k
    p = lying(b)
    a = mix(0, 42, s)
    p["pel"] = (-90 - float(a),)
    H = np.array(p["hip"], float)
    H = H + V3(0, 0.115 * k * s, -0.055 * k * s)
    p["hip"] = H
    p["spine"] = (float(a) * 0.94,)
    p["low"] = True
    t = mix(92, 140, s) * D2R
    d, n = legdir(t, 0.05)
    p["legs"] = dict(thigh=d, flex=float(mix(88, 112, s)), pole=n, point=18)
    p["arms"] = floorarms(b)
    return p, MAT(-0.25)


def floorarms(b, ab=26, h=0.0):
    return dict(
        dir=(np.sin(ab * D2R), -0.10, np.cos(ab * D2R)), flex=8, fore=(0, 0.6, 0.3), thumb=(-1, 0, 0.4), hand="open"
    )


def legdir(t, x=0.03):
    return V3(x, np.sin(t), np.cos(t)), V3(
        0, np.cos(t), -np.sin(t)
    )  # leg direction at angle t above the floor (0 = straight out) and the side to which the knee points


@move(
    383,
    "Lying Leg Raise",
    cam=74,
    pitch=12,
    t=(0.35, 1.3, 0.25, 1.8),
    labels=("Lower back pressed down", "Raise the straight legs", "Legs vertical", "Lower slowly"),
)
def _(b, s):
    p = lying(b)
    t = mix(7, 89, s) * D2R
    d, n = legdir(t)
    p["legs"] = dict(thigh=d, flex=mix(4, 6, s), pole=n, point=28)
    p["arms"] = floorarms(b)
    return p, MAT(-0.10)


@move(
    388,
    "Hollow Body Hold",
    cam=76,
    pitch=10,
    cyc=4.0,
    n=17,
    labels=((0.0, "Lower back flat, legs and shoulders up"), (0.5, "Hold and breathe")),
    thumb=(0.0, 0.5),
)
def _(b, s):
    q = np.sin(2 * np.pi * s)
    p = lying(b)
    curlup(b, p, 27 + 1.0 * q, 4)
    d, n = legdir((15 + 0.6 * q) * D2R, 0.02)
    p["legs"] = dict(thigh=d, flex=4, pole=n, point=34)
    o = b.solve(p)
    G, _c = o["chest"]
    p["arms"] = dict(dir=G @ V3(0.10, 1, -0.22), flex=5, fore=G @ V3(0, 0, 1), thumb=V3(-0.2, 1, 0), hand="open")
    p["pony"] = (0, -0.6, -1)
    return p, MAT(-0.10)


@move(
    387,
    "Dead Bug",
    cam=66,
    pitch=16,
    cyc=5.0,
    n=41,
    labels=(
        (0.0, "Arms up, knees above the hips"),
        (0.10, "Extend the right arm and left leg"),
        (0.40, "Return"),
        (0.60, "Extend the left arm and right leg"),
        (0.90, "Return"),
    ),
    thumb=(0.0, 0.25),
)
def _(b, s):
    p = lying(b)
    e = lambda q: phase(q, (0, 0), (0.08, 0), (0.42, 1), (0.56, 1), (0.92, 0), (1, 0)) if 0 <= q <= 1 else 0.0
    for leg, arm, q in (("LL", "R", s * 2), ("RL", "L", s * 2 - 1)):
        a = float(e(q)) if 0 <= q <= 1 else 0.0
        sg = 1 if leg == "LL" else -1
        t = mix(90, 11, a) * D2R
        d, n = legdir(t, sg * 0.04)
        p[leg] = dict(thigh=d, flex=float(mix(90, 6, a)), pole=n, point=float(mix(10, 26, a)))
        f = mix(90, 172, a) * D2R
        p[arm] = dict(
            dir=(-sg * 0.03, np.sin(f), np.cos(f)),
            flex=5,
            fore=(0, 0, -1),
            thumb=(0, np.cos(f), -np.sin(f)),
            hand="open",
        )
    return p, MAT(-0.20)


@move(
    141,
    "Bicycle Crunch",
    cam=60,
    pitch=16,
    cyc=3.2,
    n=41,
    labels=((0.0, "Right shoulder towards the left knee"), (0.5, "Left shoulder towards the right knee")),
    thumb=(0.0, 0.5),
)
def _(b, s):
    a = np.cos(2 * np.pi * s)
    p = lying(b)
    p["pel"] = (p["pel"][0] + 4, 2 * a, 0)
    p["spine"] = (34, 0, 27 * a)
    p["head"] = (12, 0)
    p["pony"] = (0, -0.7, -1)
    for leg, q in (("LL", a), ("RL", -a)):
        sg = 1 if leg == "LL" else -1
        f = 0.5 + 0.5 * q
        t = mix(20, 114, f) * D2R
        d, n = legdir(t, sg * 0.03)
        p[leg] = dict(thigh=d, flex=float(mix(10, 104, f)), pole=n, point=22)
    k = b.k
    o = b.solve(dict(p, arms=dict(dir=(1, 0, 0), flex=90)))
    G, P = o["head"]
    C = o["chest"][0]
    for sd, sg in (("L", 1), ("R", -1)):
        p[sd] = dict(
            at=P + G @ V3(sg * 0.150 * k, 0.050 * k, -0.030 * k),
            palm=G @ V3(-sg * 0.30, 0.10, 0.95),
            fing=G @ V3(-sg * 0.92, 0.30, -0.28),
            hand="relaxed",
            pole=C @ V3(sg, 0.35, 0.22),
        )
    return p, MAT(-0.20)


@move(
    140,
    "Russian Twist",
    cam=24,
    pitch=12,
    cyc=3.2,
    n=41,
    labels=((0.0, "Rotate to the left"), (0.5, "Rotate to the right")),
    thumb=(0.0, 0.5),
)
def _(b, s):
    k = b.k
    a = np.cos(2 * np.pi * s)
    H = V3(0, FL + 0.098 * k - (0.030 if b.g == "male" else 0.004), 0)
    p = dict(
        hip=H,
        pel=(-43, 0, 3 * a),
        spine=(18, 0, 42 * a),
        gazek=0.7,
        legs=dict(ank=(b.hw * 0.9, 0.155 * k, 0.72 * k), Rf=RX(-16), pole=(0.1, 1, 0.3)),
    )
    o = b.solve(dict(p, arms=dict(dir=(0, -0.3, 1), flex=60)))
    G, P = o["chest"]
    c = P + G @ V3(0.02 * k * a, (-0.030 - (0.058 if b.g == "male" else 0.085) * a * a) * k, 0.380 * k)
    p["gaze"] = nrm(V3(0.55 * a, -0.05, 1))
    q = b.hw * 0 + 0.105
    R = G @ I3
    ax = G @ V3(1, 0, 0)
    for sd, sg in (("L", 1), ("R", -1)):
        p[sd] = dict(
            at=c + G @ V3(sg * 0.112, 0, 0),
            palm=G @ V3(-sg, 0, 0),
            fing=G @ V3(0, 0.15, 1),
            hand="open",
            pole=G @ V3(sg * 0.9, -1, -0.3),
        )
    return p, {**MAT(0.20), "medball": (c, G)}


_s = [(0.108 * np.sin(t), 0.108 * np.cos(t)) for t in np.linspace(-np.pi / 2, np.pi / 2, 15)]
piece(
    "medball",
    lathe([(-0.108, 0)] + [(a, max(r, 0)) for a, r in _s[1:-1]] + [(0.108, 0)], "iron", "x", 28, 60)
    + lathe([(-0.012, 0.1085), (0.012, 0.1085)], "accent", "x", 28),
)


@move(
    133,
    "Ab Wheel Rollout",
    cam=72,
    pitch=8,
    t=(0.4, 1.6, 0.3, 1.5),
    labels=(
        "Kneel, wheel under the shoulders",
        "Roll forward, hips tucked",
        "Body long, back flat",
        "Pull back with the abs",
    ),
)
def _(b, s):
    k = b.k
    yk = 0.050 + 0.052 * k
    r = 0.094
    e = mix(12, 56, s) * D2R
    u = V3(0, np.cos(e), np.sin(e))
    H = V3(0, yk, 0) + u * b.T1 * 0.998
    ph = mix(9, 61, s) * D2R
    x = 0.095
    sp = float(mix(26, 7, s))
    R = reach(b, 0.98)

    def mk(t):
        return dict(
            hip=H,
            pel=(float(t),),
            spine=(sp,),
            gaze=(0, -1, 0.45),
            gazek=0.4,
            legs=dict(ank=(b.hw, 0.050 + 0.058 * k, -b.T2 * 0.99), Rf=RX(166), pole=(0, -0.35, 1)),
        )

    lo, hi = 30.0, 110.0
    for _ in range(14):
        t = (lo + hi) / 2
        S, _o = shoulders(b, mk(t), dir=(0, -np.cos(ph), np.sin(ph)), shrug=mix(2, 8, s))
        if S[1] - r > R * np.cos(ph):
            lo = t
        else:
            hi = t
    p = mk(t)
    z = S[2] + np.sqrt(max(0.0, R * R - (S[1] - r) ** 2 - (S[0] - x) ** 2))
    p["arms"] = dict(at=(x, r, z), thumb=OV, pole=(0.7, 0.5, -0.4), r=0.015, shrug=mix(2, 8, s))
    return p, {"kneepad": (V3(0, 0, 0.02), I3), "ab_wheel": (V3(0, r, z), RX(np.degrees(z / r)))}


# ---------------------------------------------------------------- back extension (45 degrees)
@move(
    31,
    "Back Extension",
    cam=74,
    pitch=6,
    t=(0.35, 1.4, 0.4, 1.4),
    labels=("Bend at the hips, back flat", "Raise the trunk", "Body in one line", "Lower with control"),
)
def _(b, s):
    k = b.k
    al = 45.0
    d = V3(0, np.sin(al * D2R), np.cos(al * D2R))
    A = V3(b.hw * 1.0, 0.30, -0.52)
    L = b.leg * 0.997
    H = A * [0, 1, 1] + d * L
    t = mix(118, 47, s)
    p = dict(
        hip=H,
        pel=(float(t),),
        spine=(float(mix(8, -4, s)),),
        pony=mix((0, -1, 0.35), (0, -1, -0.25), s),
        gazek=0.4,
        legs=dict(ank=A, Rf=RX(38), pole=(0, -0.7, 0.7)),
    )
    n = nrm(V3(0, np.cos(al * D2R), -np.sin(al * D2R)))
    front = -n
    pc = H - d * 0.135 * k + front * (b.front_hip * 0.92)
    Rp = align((0, 1, 0), (1, 0, 0), n, (1, 0, 0))
    o = b.solve(dict(p, arms=dict(dir=(0, 0, 1), flex=90)))
    G, P = o["chest"]
    c = P + G @ V3(-0.085 * k, 0.055 * k, 0.125 * k)
    p["gaze"] = nrm(RX(t) @ V3(0, 0.25, 0.7))
    p["arms"] = dict(
        at=c, palm=G @ V3(-0.25, 0.1, -1), fing=G @ V3(-0.85, 0.5, 0.0), hand="relaxed", pole=G @ V3(0.55, -1, 0.45)
    )
    F = RX(38)
    sole = A + F @ V3(0, -b.ank, 0.06 * k)
    heel = A + F @ V3(0, 0.015 * k, -0.072 * k - 0.03)
    return p, {
        "hyper": (V3(0, 0, 0.05), I3),
        "hyper_pad": (pc, Rp),
        "hyper_plate": (sole * [0, 1, 1], F),
        "hyper_foot": (heel * [0, 1, 1] + V3(0, 0.03, -0.03), I3),
        "hyper_post": [
            line(V3(0, 0.06, pc[2] + 0.12), pc + V3(0, -0.10, 0.02)),
            line(V3(0, 0.06, -0.30), V3(0, 0.30, -0.42)),
            line(V3(0, 0.30, -0.42), pc + V3(0, -0.13, 0.0)),
        ],
    }


# ---------------------------------------------------------------- grip
@move(
    353,
    "Forearm Roller",
    cam=34,
    pitch=4,
    t=(0.3, 4.0, 0.3, 3.0),
    n=65,
    labels=("Arms level, weight down", "Roll the weight up", "Weight at the top", "Roll it down slowly"),
)
def _(b, s):
    k = b.k
    p = stand(b)
    c = V3(0, b.sh - 0.055 * k, b.v_sh[2] + reach(b, 0.945))
    c[2] += taut(b, lambda q: dict(p, arms=dict(at=c + [0.20 * k, 0, q], thumb=OV, pole=(0.45, -1, 0), r=0.017)), 25, n=9)
    w = s * 4 * 2 * np.pi
    a = lambda f: 26 * np.sin(w + f)
    p["L"] = dict(
        at=c + [0.20 * k, 0, 0],
        thumb=OV,
        pole=(0.45, -1, 0),
        wrist=float(a(0)) * SS(s * 12) * SS((1 - s) * 12),
        r=0.017,
    )
    p["R"] = dict(
        at=c + [-0.20 * k, 0, 0],
        thumb=(1, 0, 0),
        pole=(-0.45, -1, 0),
        wrist=float(a(np.pi)) * SS(s * 12) * SS((1 - s) * 12),
        r=0.017,
    )
    y = mix(0.30, c[1] - 0.30, s)
    return p, {
        "wrist_roller": (c, RX(-np.degrees(w) * 1.5)),
        "cable": line(c, (0, y + 0.02, c[2])),
        "plate": (V3(0, y - 0.09, c[2]), I3),
    }


piece(
    "wrist_roller",
    cyl((-0.30, 0, 0), (0.30, 0, 0), 0.016, "steel")
    + (cyl((0.11, 0, 0), (0.30, 0, 0), 0.0185, "rubber", 16)).both()
    + lathe([(-0.03, 0.0), (-0.03, 0.024), (0.03, 0.024), (0.03, 0)], "cable", n=16),
)


@move(
    356,
    "Hand Gripper",
    cam=-42,
    pitch=16,
    t=(0.3, 0.6, 0.5, 0.9),
    labels=("Handles open", "Squeeze together", "Hold briefly", "Open slowly"),
    zoom=("wristL", 0.20),
)
def _(b, s):
    k = b.k
    p = stand(b)
    q = mix(0, 1, s)
    p["L"] = dict(
        dir=(0.14, -1, 0.30),
        flex=88,
        fore=(0.10, 0, 1),
        thumb=(0.35, 1, 0),
        hand=lerp_hand("grip_open", "grip_shut", float(q)),
        wrist=-6,
    )
    p["R"] = dict(dir=(-0.14, -1, 0.02), flex=12, thumb=(0.3, 0, 1), hand="relaxed")

    def hold(o, which):
        G, g = o["handL"]
        a, d, n = o["axL"], o["dirL"], o["norL"]
        op = mix(23, 7, q)
        base = g + n * 0.012 * k - a * 0.095 + d * (-0.012)
        z = np.cross(d, a)
        R0 = np.stack([d, a, np.cross(d, a)], 1)
        return (base, R0 @ RZ(-op * 0.5) if which == "a" else R0 @ RZ(op * 0.5))

    return p, {"gripper_a": lambda o: hold(o, "a"), "gripper_b": lambda o: hold(o, "b")}


HANDS["grip_open"] = (HANDS["bar"][0] * 0.52, HANDS["bar"][1] * 0.62, HANDS["bar"][2] * 0.6, HANDS["bar"][3])
HANDS["grip_shut"] = (HANDS["bar"][0] * 1.04, HANDS["bar"][1] * 1.08, HANDS["bar"][2] * 1.05, HANDS["bar"][3])


@move(
    357,
    "Plate Pinch Hold",
    cam=30,
    pitch=4,
    cyc=4.0,
    n=17,
    labels=((0.0, "Pinch the plates with straight fingers"), (0.5, "Stand tall and hold")),
    thumb=(0.0, 0.5),
)
def _(b, s):
    q = np.sin(2 * np.pi * s)
    p = stand(b)
    p["arms"] = dict(
        dir=(0.15 + 0.003 * q, -1, 0.02), flex=6, fore=(0, 0, 1), thumb=NE, hand="pinch", shrug=1 + 0.5 * q
    )
    f = lambda sd: (
        lambda o: (
            o["hand" + sd][1] + o["dir" + sd] * (0.150 + 0.045 * b.k) - o["nor" + sd] * 0,
            np.stack([o["nor" + sd], -o["dir" + sd], np.cross(o["nor" + sd], -o["dir" + sd])], 1),
        )
    )
    return p, {"plate": f("L"), "plate#2": f("R")}
