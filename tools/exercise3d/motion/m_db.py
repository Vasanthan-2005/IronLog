from moves import *

I3 = np.eye(3)
OV = (-1, 0, 0)
UN = (1, 0, 0)
NE = (0, 0, 1)
piece("dumbbell_mid", dumbbell(0.076, 0.078, 0.126))


def lockout(b, p, top, flex=10, **arm):  # raises the top of a press until the arms are straight (soft elbows)
    q = bare(p)
    return top + V3(0, taut(b, lambda h: dict(q, arms=dict(arm, at=top + V3(0, h, 0))), flex), 0)


# ---------------------------------------------------------------- presses and flys on a bench
def dbpress(b, s, inc=0.0, arch=6.0, feet=(0.30, 0.46), tuck=52.0, elev=0.10, thumb=OV, top_x=0.62, floor=None, **k):
    """dumbbells beside the chest, forearms upright -> pressed together over the shoulders"""
    p = supine(b, inc=inc, arch=arch, feet=feet, **k)
    R = RX(-90 + inc)
    foot, chest = R @ V3(0, -1, 0), R @ V3(0, 0, 1)
    S, _ = shoulders(b, p, dir=(0, 1, 0), reach=3)
    r = reach(b, 0.955)
    x = max(S[0] * top_x, 0.142)
    top = V3(x, S[1] + np.sqrt(r * r - (x - S[0]) ** 2), S[2] + 0.01 * b.k)
    top = lockout(b, p, top, thumb=thumb, pole=(1, -0.3, 0))
    S1, _ = shoulders(b, p, dir=nrm(V3(1, 0, 0) * np.sin(tuck * D2R) + foot * np.cos(tuck * D2R)), reach=-6)
    E = S1 + b.L1 * nrm(V3(1, 0, 0) * np.sin(tuck * D2R) + foot * np.cos(tuck * D2R) - elev * chest)
    if floor is not None:
        d = E - S1
        d[1] = floor - S1[1]
        h = d * [1, 0, 1]
        E = S1 + nrm(h) * np.sqrt(b.L1**2 - d[1] ** 2) + [0, d[1], 0]
    low = E + [-0.012, b.L2 + b.hl * 0.82, 0.0]
    c = mix(low, top, s)
    c[0] += 0.035 * b.k * np.sin(np.pi * s)
    p["arms"] = dict(
        at=c, thumb=thumb, pole=nrm(V3(1, 0, 0) * np.sin(tuck * D2R) + foot * np.cos(tuck * D2R) - chest * 0.9)
    )
    return p, c


PL = ("Dumbbells beside the chest", "Press up and together", "Arms extended", "Lower with control")


@move(4, "Dumbbell Bench Press", cam=58, pitch=16, t=(0.35, 1.1, 0.3, 1.5), labels=PL)
def _(b, s):
    p, _c = dbpress(b, s)
    return p, {**bench(), **DB}


@move(
    5,
    "Incline Dumbbell Press",
    cam=58,
    pitch=10,
    t=(0.35, 1.1, 0.3, 1.5),
    labels=("Dumbbells beside the upper chest", "Press up and together", "Arms extended", "Lower with control"),
)
def _(b, s):
    p, _c = dbpress(b, s, inc=32, arch=4, feet=(0.30, 0.40))
    return p, {**bench(32, seat=-8), **DB}


from m_free import rollers


@move(
    300,
    "Decline Dumbbell Press",
    cam=58,
    pitch=16,
    t=(0.35, 1.1, 0.3, 1.5),
    labels=("Dumbbells beside the lower chest", "Press up and together", "Arms extended", "Lower with control"),
)
def _(b, s):
    p, _c = dbpress(b, s, inc=-15, arch=3, tuck=48)
    q = rollers(b, p, -15)
    return p, {**bench(-15), **q, **DB}


@move(
    160,
    "Floor Press (Dumbbell)",
    cam=58,
    pitch=20,
    t=(0.35, 1.1, 0.3, 1.5),
    labels=("Upper arms on the floor", "Press up", "Arms extended", "Lower until the arms touch"),
)
def _(b, s):
    p, _c = dbpress(b, s, arch=2, top=0.018, floor=0.018 + 0.047 * b.k, feet=(0.20, 0.42))
    p["legs"]["pole"] = (0.15, 1, 0.25)
    return p, {"mat": (V3(0, 0, -0.28), I3), **DB}


def fly(b, s, inc=0.0, **k):
    p = supine(b, inc=inc, **k)
    R = RX(-90 + inc)
    a = mix(97, 8, s) * D2R
    ch, ft = V3(0, 1, 0) if inc < 40 else R @ V3(0, 0, 1), R @ V3(0, -1, 0)
    u = nrm(np.sin(a) * V3(1, 0, 0) + np.cos(a) * ch + 0.12 * ft)
    fo = -np.cos(a) * V3(1, 0, 0) + np.sin(a) * ch
    head = nrm(R @ V3(0, 1, 0) - ch * (R @ V3(0, 1, 0) @ ch))
    p["arms"] = dict(dir=u, flex=mix(30, 16, s), fore=fo, thumb=head, reach=mix(-8, 4, s))
    return p


FL = ("Arms wide, soft elbows", "Hug the weights together", "Squeeze the chest", "Open slowly")


@move(6, "Dumbbell Chest Fly", cam=30, pitch=20, t=(0.4, 1.2, 0.35, 1.7), labels=FL)
def _(b, s):
    return fly(b, s, arch=6), {**bench(), **DB}


@move(301, "Incline Dumbbell Fly", cam=30, pitch=12, t=(0.4, 1.2, 0.35, 1.7), labels=FL)
def _(b, s):
    return fly(b, s, inc=32, arch=4, feet=(0.30, 0.40)), {**bench(32, seat=-8), **DB}


@move(
    306,
    "Dumbbell Pullover",
    cam=74,
    pitch=12,
    t=(0.35, 1.3, 0.35, 1.6),
    labels=("Arms back, chest stretched", "Pull over the chest", "Dumbbell above the chest", "Lower behind the head"),
)
def _(b, s):
    k = b.k
    z0 = -(0.90 - b.trunk - 0.245 * k)
    p = supine(b, z=z0, arch=mix(10, 4, s), feet=(0.30, 0.46))
    p["legs"]["at"] = (max(0.30 * k, 0.29), 0.44 * k + z0)
    S, _o = shoulders(b, p, dir=(0, 1, 0))
    f = mix(102, 2, s) * D2R
    u = V3(0, np.cos(f), -np.sin(f))
    r = b.L1 + b.L2
    w = 0.036
    c = V3(0, S[1], S[2]) + u * (np.sqrt((r * mix(0.955, 0.965, s)) ** 2 - (S[0] - w) ** 2) + 0.020 * k)
    a = dict(
        palm=u,
        fing=nrm(V3(-0.35, 0, 0) - np.cross(V3(1, 0, 0), u)),
        hand="cup",
        pole=nrm(V3(0.8, 0, 0) + np.cross(V3(1, 0, 0), u) * 0.9),
        shrug=mix(8, 0, s),
    )
    p0 = bare(p)
    c = c + u * taut(b, lambda q: dict(p0, arms=dict(a, at=c + u * q + [w, 0, 0])), mix(34, 24, s), n=9)
    p["arms"] = dict(a, at=c + [w, 0, 0])
    p["pony"] = (0, -1, -0.45)
    R = align((0, 1, 0), (1, 0, 0), u, (1, 0, 0))
    return p, {**bench(), "dumbbell_mid": (c - u * 0.063, R @ RZ(90))}


# ---------------------------------------------------------------- shoulders
@move(
    33,
    "Seated Dumbbell Shoulder Press",
    cam=30,
    pitch=6,
    t=(0.35, 1.1, 0.3, 1.5),
    labels=("Dumbbells at ear height", "Press overhead", "Arms extended", "Lower with control"),
)
def seatedpress(b, s, thumb=OV):
    p = sitback(b, 78, low=0.034 if b.g == "male" else 0.0)
    S, _o = shoulders(b, p, dir=(1, 0.05, 0.2))
    u = nrm((0.92, -0.16, 0.34))
    E = S + b.L1 * u
    low = E + [-0.03 * b.k, b.L2 + b.hl * 0.82, 0.01]
    T, _o = shoulders(b, p, dir=(0, 1, 0))
    r = reach(b, 0.96)
    x = max(0.135, T[0] * 0.72)
    top = V3(x, T[1] + np.sqrt(r * r - (x - T[0]) ** 2), T[2] + 0.02 * b.k)
    top = lockout(b, p, top, thumb=OV, pole=(1, -0.5, 0.25))
    c = mix(low, top, s)
    c[0] += 0.045 * b.k * np.sin(np.pi * s)
    p["arms"] = dict(at=c, thumb=thumb, pole=(1, -0.6, 0.3))
    return p, {**bench(78), **DB}


@move(
    34,
    "Arnold Press",
    cam=24,
    pitch=6,
    t=(0.4, 1.4, 0.3, 1.7),
    labels=("Palms towards you", "Open and rotate while pressing", "Palms forward, arms extended", "Rotate back down"),
    n=25,
)
def _(b, s):
    p = sitback(b, 78, low=0.034 if b.g == "male" else 0.0)
    S, _o = shoulders(b, p, dir=(0, -0.4, 1))
    q = smooth(clamp(s / 0.62))
    T, _o = shoulders(b, p, dir=(0, 1, 0))
    r = reach(b, 0.96)
    x = max(0.135, T[0] * 0.72)
    top = V3(x, T[1] + np.sqrt(r * r - (x - T[0]) ** 2), T[2] + 0.02 * b.k)
    top = lockout(b, p, top, thumb=OV, pole=(1, -0.5, 0.25))
    a = S + [-0.015 * b.k, 0.045 * b.k, 0.235 * b.k]
    m = S + [0.20 * b.k, 0.20 * b.k, 0.10 * b.k]
    c = mix(mix(a, m, s), mix(m, top, s), s)
    w = np.pi * q
    p["arms"] = dict(at=c, thumb=(np.cos(w), 0, -np.sin(w)), pole=mix((0.15, -1, 0.55), (1, -0.5, 0.25), q))
    return p, {**bench(78), **DB}


@move(
    38,
    "Dumbbell Front Raise",
    cam=48,
    t=(0.35, 1.1, 0.3, 1.6),
    labels=("Arms down, palms back", "Raise to eye level", "Hold", "Lower slowly"),
)
def _(b, s):
    p = stand(b)
    a = mix(9, 97, s) * D2R
    p["arms"] = dict(
        dir=(mix(0.05, -0.02, s), -np.cos(a), np.sin(a)),
        flex=mix(12, 9, s),
        fore=(0, 0.3, 1),
        thumb=mix((-1, 0, 0.35), (-1, 0, 0), s),
    )
    p["pel"] = (mix(0, -2.5, s),)
    return p, dict(DB)


@move(
    164,
    "Lateral Raise (Dumbbell)",
    cam=16,
    t=(0.35, 1.1, 0.3, 1.6),
    labels=("Arms at the sides", "Raise out to the sides", "Shoulder height", "Lower slowly"),
)
def _(b, s):
    p = stand(b)
    a = mix(9, 91, s) * D2R
    p["arms"] = dict(
        dir=(np.sin(a), -np.cos(a), 0.22 * np.sin(a)), flex=mix(12, 17, s), fore=(0, 0, 1), thumb=(0, -0.10 * s, 1)
    )
    return p, dict(DB)


@move(
    40,
    "Bent-Over Dumbbell Rear Delt Fly",
    cam=150,
    pitch=14,
    t=(0.35, 1.1, 0.35, 1.6),
    labels=("Trunk forward, arms hanging", "Open the arms wide", "Squeeze the rear shoulders", "Lower slowly"),
    alt=-90,
)
def _(b, s):
    p = hinge(b, 70, 26, over=-0.02, gaze=(0, -0.6, 1))
    a = mix(4, 97, s) * D2R
    p["arms"] = dict(
        dir=(np.sin(a), -np.cos(a), mix(0.02, 0.0, s)),
        flex=mix(16, 14, s),
        fore=(0, mix(0, -1, s), mix(1, 0.35, s)),
        thumb=(0, -0.05, 1),
        reach=mix(8, -6, s),
    )
    return p, dict(DB)


@move(
    161,
    "Upright Row (Dumbbell)",
    cam=26,
    t=(0.35, 1.0, 0.3, 1.5),
    labels=("Dumbbells in front of the thighs", "Lead with the elbows", "Elbows at shoulder height", "Lower slowly"),
)
def _(b, s):
    k = b.k
    p = stand(b)
    x = max(0.145, 0.17 * k)
    z = (MID + 0.115) * k
    y0 = hang(b, p, x, z, 12, pole=(1, 0.55, -0.1))
    c = mix((x, y0, z), (max(0.155, 0.19 * k), b.sh - 0.165 * k, b.front_chest + 0.075), s)
    p["arms"] = dict(at=c, thumb=OV, pole=(1, 0.55, -0.1), free=False, dev=0)
    return p, dict(DB)


@move(
    159,
    "Shrug (Dumbbell)",
    cam=26,
    pitch=3,
    t=(0.3, 0.8, 0.6, 1.0),
    labels=("Arms long, shoulders down", "Lift the shoulders", "Squeeze", "Lower slowly"),
)
def _(b, s):
    p = stand(b)
    p["arms"] = dict(dir=(0.135, -1, 0.03), flex=5, fore=(0, 0, 1), thumb=NE, shrug=mix(-3, 18, s))
    return p, dict(DB)


# ---------------------------------------------------------------- rows
@move(
    157,
    "Dumbbell Row",
    cam=62,
    pitch=8,
    t=(0.35, 1.0, 0.35, 1.4),
    labels=("Arm long, back flat", "Pull towards the hip", "Squeeze", "Lower with control"),
)
def _(b, s):
    k = b.k
    bx = -0.145 * k
    kn = BENCH + 0.052 * k
    hy = kn + b.T1 * 0.985
    hip = V3(0, hy, -0.05)

    def body(h):  # h raises the shoulders until the supporting arm is straight
        t = np.arcsin(np.clip((BENCH + 0.020 * k + (b.L1 + b.L2 + 0.02 * k) * 0.985 + h - hy) / b.trunk, -1, 1))
        p = dict(hip=hip, pel=(90 - np.degrees(t), 0, 0), spine=(0, 0, mix(-3, 5, s)), gaze=(0, -0.75, 1))
        o = b.solve(dict(p, arms=dict(dir=(0, -1, 0), flex=2)))
        p["R"] = dict(
            at=(o["shoulderR"][0] - 0.01, BENCH + 0.002, o["shoulderR"][2] + 0.03 * k),
            palm=(0, -1, 0),
            fing=(0.12, 0, 1),
            hand="flat",
            pole=(-0.6, 0.3, -1),
        )
        p["L"] = dict(dir=(0, -1, 0), flex=8)
        return p, o["shoulderL"]

    p, S = body(taut(b, lambda h: body(h)[0], 9, side="R"))
    p["LL"] = dict(at=(0.20 * k, hip[2] - 0.12 * k), yaw=8)
    p["RL"] = dict(ank=(-b.hw, BENCH + 0.055 * k, hip[2] - b.T2 * 0.96 - 0.05 * k), Rf=RX(168), pole=(0, -1, 1))
    a = V3(S[0] + 0.02, 0, S[2] + 0.03 * k)
    a[1] = hang(b, p, a[0], a[2], 8, thumb=NE, reach=6, pole=(0.12, 1, -0.9))
    e = tp(p, 0.12 * k, -0.015 * k, 0.265 * k)
    p["L"] = dict(at=mix(a, e, s), thumb=NE, pole=(0.12, 1, -0.9), reach=mix(6, -6, s))
    q = bench(at=(bx, 0, 0))
    q["bench_frame"] = (V3(bx, 0, 0.47), RY(180))
    q["bench_seat"] = (V3(bx, BENCH, 0.47), RY(180))
    q["bench_back"] = (V3(bx, BENCH, 0.47), RY(180))
    q["strut"] = line((bx, 0.14, 1.02), (bx, BENCH - 0.09, 1.07))
    q["bench_frame"] = (V3(bx, 0, -0.02), RY(180))
    q["bench_seat"] = (V3(bx, BENCH, -0.02), RY(180))
    q["bench_back"] = (V3(bx, BENCH, -0.02), RY(180))
    q["strut"] = line((bx, 0.14, 0.53), (bx, BENCH - 0.09, 0.58))
    return p, {**q, "dumbbell": held("L")}


@move(
    158,
    "Bent Over Row (Dumbbell)",
    cam=58,
    pitch=8,
    t=(0.35, 1.0, 0.35, 1.4),
    labels=("Arms long, back flat", "Pull the elbows back", "Squeeze the shoulder blades", "Lower with control"),
)
def _(b, s):
    from_ = __import__("m_free").row
    k = b.k
    p, c = from_(b, s, 0.25 * k, 62, 30, 0.07, (0.16, -0.03, 0.45), thumb=NE, pole=(0.25, 0.9, -1))
    return p, dict(DB)


@move(
    310,
    "Chest-Supported Dumbbell Row",
    cam=118,
    pitch=8,
    t=(0.35, 1.0, 0.35, 1.4),
    labels=(
        "Chest on the pad, arms long",
        "Drive the elbows back",
        "Squeeze the shoulder blades",
        "Lower with control",
    ),
    alt=-60,
)
def _(b, s):
    p, R = proneset(b, 38)
    o = b.solve(dict(p, arms=dict(dir=(0, -1, 0), flex=2)))
    S = o["shoulderL"]
    r = reach(b, 0.985)
    a = S + V3(-0.015, -r, -0.0)
    e = np.asarray(p["hip"]) + R @ V3(0.255 * b.k, 0.20 * b.k, -0.02 * b.k)
    e[0] = -e[0]
    a = V3(o["shoulderL"][0] - 0.03 * 0, S[1] - r, S[2])
    p["arms"] = None
    p.pop("arms")
    p["L"] = dict(
        at=mix(a + [-0.02 * b.k, 0, 0], V3(-0.255 * b.k, e[1], e[2]), s),
        thumb=(0, 0, -1),
        pole=(-0.2, 1, 0.75),
        reach=mix(6, -8, s),
    )
    p["R"] = {k: (mir(v) if k in ("at", "thumb", "pole") else v) for k, v in p["L"].items()}
    return p, {**bench(38, seat=0), **DB}


def proneset(b, inc, hip_up=None):
    k = b.k
    hip_up = 0.86 - b.trunk * 1.02 if hip_up is None else hip_up
    hip, G = prone(b, inc, hip_up)
    p = dict(hip=hip, pelR=G, spine=(-3,), gaze=nrm(G @ V3(0, 0.55, 0.6)), gazek=0.6)
    x = 0.225 * k
    L = b.leg * 0.985
    h = 50.0
    F = RY(180) @ RX(h)
    v = F @ (V3(0, b.ank, 0) - b.ballj)
    y = b.ballj[1] + v[1]
    z = hip[2] + np.sqrt(L * L - (hip[1] - y) ** 2 - (x - b.hw) ** 2)
    for q, sg in (("LL", -1), ("RL", 1)):
        p[q] = dict(ank=(sg * x, y, z), Rf=F, pole=(sg * 0.15, -0.2, -1), toe=-h)
    return p, G


# ---------------------------------------------------------------- arms
def curlpose(b, p, phi, x=0.0, sup=1.0, side="arms", dirv=(0.10, -1, 0.02), out=0.05, up=(0, 1, 0)):
    """forearm turns from neutral (thumb forward) to palms up; sup = how far (0..1)"""
    u = nrm(dirv)
    a = phi * D2R
    th = nrm(mix((0, np.sin(a) * 0 + 0, 1), (1, 0, 0), sup))
    fw = nrm(np.cross(np.cross(u, (out, 0, 1)), u))
    d = np.cos(a) * u + np.sin(a) * fw
    th = nrm(
        np.cos(sup * np.pi / 2) * nrm(np.cross(np.cross(u, (0, 0, 1)), u) * np.cos(a) - u * np.sin(a))
        + np.sin(sup * np.pi / 2) * V3(1, 0, 0)
    )
    p[side] = dict(dir=u, flex=phi, fore=fw, thumb=th)
    return p


@move(
    163,
    "Bicep Curl (Dumbbell)",
    cam=30,
    t=(0.35, 1.1, 0.4, 1.6),
    labels=("Start: arms extended", "Curl up, turn the palms up", "Contracted", "Lower slowly"),
    n=21,
)
def _(b, s):
    p = stand(b)
    curlpose(b, p, mix(9, 132, s), sup=smooth(clamp(0.10 + s * 1.7)), dirv=(mix(0.13, 0.10, s), -1, -0.02 + 0.13 * s))
    return p, dict(DB)


@move(
    51,
    "Dumbbell Hammer Curl",
    cam=40,
    t=(0.35, 1.1, 0.4, 1.6),
    labels=("Palms face each other", "Curl up", "Contracted", "Lower slowly"),
)
def _(b, s):
    p = stand(b)
    curlpose(b, p, mix(9, 130, s), sup=0, dirv=(0.10, -1, -0.02 + 0.13 * s), out=0.0)
    return p, dict(DB)


@move(
    49,
    "Alternating Dumbbell Curl",
    cam=26,
    cyc=5.2,
    n=41,
    labels=(
        (0.0, "Left: curl and turn the palm up"),
        (0.25, "Left: lower slowly"),
        (0.5, "Right: curl and turn the palm up"),
        (0.75, "Right: lower slowly"),
    ),
    thumb=(0.0, 0.25),
)
def _(b, s):
    p = stand(b)
    f = lambda q: phase(q, (0, 0), (0.40, 1), (0.52, 1), (1, 0)) if 0 < q < 1 else 0.0
    for sd, q in (("L", s * 2), ("R", s * 2 - 1)):
        a = float(f(q))
        curlpose(b, p, mix(9, 133, a), sup=smooth(clamp(0.05 + a * 1.7)), side=sd, dirv=(0.10, -1, -0.02 + 0.13 * a))
    r = p["R"]
    [r.__setitem__(k_, mir(r[k_])) for k_ in ("dir", "fore", "thumb")]
    return p, dict(DB)


@move(
    50,
    "Incline Dumbbell Curl",
    cam=52,
    pitch=8,
    t=(0.4, 1.2, 0.4, 1.7),
    labels=("Arms hang behind the body", "Curl up, elbows still", "Contracted", "Lower slowly"),
)
def _(b, s):
    p = supine(b, inc=50, arch=4, feet=(0.26, 0.50))
    hy = BENCH + 0.105 * b.k
    n = RX(50) @ V3(0, 1, 0)
    z = (b.back_hip - 0.012 - n[1] * (hy - BENCH)) / n[2]
    p["hip"] = (0, hy, z)
    p["legs"] = dict(at=(0.27 * b.k, seat_z(b, hy, z, 0.0)), yaw=12)
    curlpose(b, p, mix(10, 128, s), sup=smooth(clamp(0.35 + s * 1.4)), dirv=(0.16, -1, -0.10 + 0.06 * s))
    return p, {**bench(50, seat=-6), **DB}


from m_free import seated, wristcurl, BS


@move(
    53,
    "Dumbbell Concentration Curl",
    cam=24,
    pitch=8,
    t=(0.35, 1.1, 0.4, 1.6),
    labels=("Elbow against the inner thigh", "Curl up", "Contracted", "Lower slowly"),
)
def _(b, s):
    k = b.k
    p = seated(b, lean=38, spine=(16, 0, 10), z=-0.02, w=2.6, yaw=26, gaze=(0.35, -0.9, 1))
    p["legs"]["pole"] = (0.62, 0, 1)
    a = mix(12, 124, s)
    p["L"] = dict(dir=(0.18, -1, 0.13), flex=a, fore=(-0.80, 0, 0.62), thumb=(1, 0, 0.9))
    o = b.solve(dict(p, R=dict(dir=(-0.3, -0.8, 0.5), flex=60)))
    kn = o["kneeR"]
    p["R"] = dict(
        at=kn + [0.01 * k, 0.072 * k, -0.075 * k],
        palm=(0, -1, 0),
        fing=(0.75, -0.15, 0.7),
        pole=(-1, 0.2, -0.4),
        hand="relaxed",
    )
    return p, {**BS(), "dumbbell": held("L")}


@move(
    332,
    "Spider Curl",
    cam=62,
    pitch=8,
    t=(0.35, 1.1, 0.4, 1.6),
    labels=("Chest on the pad, arms hang", "Curl up", "Contracted", "Lower slowly"),
    alt=200,
)
def _(b, s):
    p, G = proneset(b, 45)
    a = mix(10, 122, s) * D2R
    u = V3(-0.02, -1, -0.04)
    for sd, sg in (("L", -1), ("R", 1)):
        p[sd] = dict(dir=(sg * 0.03, -1, -0.05), flex=np.degrees(a), fore=(0, 0, -1), thumb=(sg, 0, 0))
    return p, {**bench(45), **DB}


@move(
    64,
    "Seated Dumbbell Overhead Extension",
    cam=128,
    pitch=6,
    t=(0.35, 1.2, 0.35, 1.6),
    labels=("Dumbbell behind the head", "Extend the elbows", "Arms extended", "Lower behind the head"),
    alt=-60,
)
def _(b, s):
    k = b.k
    p = seated(b, lean=-3, spine=(-2,), head=(6, 0), z=0.0, w=1.5, yaw=14)
    S, _o = shoulders(b, p, dir=(0, 1, 0.1), shrug=4)
    w = 0.036
    q = 1 - s
    u = nrm(V3(-0.10, 1, mix(0.05, 0.10, q)))
    E = S + b.L1 * u
    a = mix(3, 122, q) * D2R
    d = V3(0, np.cos(a), -np.sin(a))
    L = np.sqrt(max(0.01, (b.L2 + 0.010 * k) ** 2 - (E[0] - w) ** 2))
    ax = nrm(mix((0, 1, 0), (0, 0.95, -0.30), q))
    c = V3(w, E[1], E[2]) + d * L + ax * 0.012 * k
    c[2] = min(c[2], mix(1, -0.0, q))
    p["arms"] = dict(
        at=c, palm=ax, fing=nrm(V3(-0.40, 0, 0) - np.cross(V3(1, 0, 0), ax)), hand="cup", pole=(0.45, 0.9, 1), shrug=4
    )
    R = align((0, 1, 0), (1, 0, 0), ax, (1, 0, 0))
    return p, {**BS(0.0), "dumbbell_mid": (V3(0, c[1], c[2]) - ax * 0.063, R @ RZ(90))}


@move(
    343,
    "Dumbbell Triceps Kickback",
    cam=76,
    pitch=8,
    t=(0.35, 1.0, 0.45, 1.4),
    labels=("Upper arms level, elbows bent", "Extend the elbows back", "Squeeze the triceps", "Bend slowly"),
)
def _(b, s):
    p = hinge(b, 66, 28, over=-0.05, gaze=(0, -0.6, 1))
    f = mix(86, 6, s)
    a = f * D2R
    u = nrm(V3(0.05, 0.02, -1))
    d = np.cos(a) * u + np.sin(a) * V3(0, -1, 0)
    p["arms"] = dict(dir=u, flex=f, fore=(0, -1, 0), thumb=np.cross(V3(1, 0, 0), d) * 1.0, reach=-6)
    return p, dict(DB)


@move(
    73,
    "Dumbbell Wrist Curl",
    cam=48,
    pitch=14,
    t=(0.3, 0.8, 0.35, 1.1),
    labels=("Forearms on the thighs", "Curl the wrists up", "Hold", "Lower slowly"),
)
def _(b, s):
    p, c = wristcurl(b, s, UN, (38, -46), x=0.175)
    return p, {**BS(), **DB}


# ---------------------------------------------------------------- legs
@move(
    97,
    "Dumbbell Romanian Deadlift",
    cam=70,
    pitch=5,
    t=(0.35, 1.6, 0.3, 1.3),
    labels=("Stand tall", "Push the hips back", "Hamstrings stretched", "Hips forward"),
)
def _(b, s):
    k = b.k
    x = max(0.152, 0.185 * k)
    p = hinge(
        b,
        mix(0, 67, s),
        mix(6, 22, s),
        z=MID + mix(0.02, 0.0, s),
        over=mix(-0.09, 0.035, s),
        gaze=(0, mix(0, -0.7, s), 1),
    )
    z = (MID + mix(0.105, 0.05, s)) * k
    y = hang(b, p, x, z, thumb=(-1, 0, 0.35))
    p["arms"] = dict(at=(x, y, z), thumb=(-1, 0, 0.35), pole=(0.8, 0, -0.7))
    return p, dict(DB)


def goblet(b, p, up=0.0, out=0.0):
    th = p["pel"][0]
    R = RX(th * 0.55)
    c = tp(p, b.v_sh[1] - 0.085 * b.k + up, b.front_chest + 0.105 + out)
    return c, R


@move(
    83,
    "Goblet Squat",
    cam=36,
    pitch=6,
    t=(0.35, 1.6, 0.3, 1.3),
    labels=("Dumbbell at the chest", "Sit down between the hips", "Elbows inside the knees", "Stand tall"),
)
def _(b, s):
    k = b.k
    p = squat(b, s, V3(0, b.v_sh[1] * 0.8, 0.12 * k), deep=0.45, lean=(0, 24), yaw=26, w=1.7)
    c, R = goblet(b, p)
    p.update(
        gaze=(0, 0, 1),
        arms=dict(
            at=c + R @ V3(0.046, 0.048, 0.004),
            palm=R @ V3(-0.30, 0.94, -0.14),
            fing=R @ V3(0.22, 0.20, 0.95),
            hand="cup",
            pole=(0.14, -1, 0.12),
        ),
    )
    return p, {"dumbbell_mid": (c + R @ V3(0, -0.013, 0), R @ RZ(90))}


def sides(b, out=0.115, fw=0.03, flex=5):
    return dict(dir=(out, -1, fw), flex=flex, fore=(0, 0, 1), thumb=NE)


def instep(b, x, y, z):
    return dict(ank=(x, y + 0.062 * b.k, z), Rf=RX(158), pole=(0, -0.4, 1))  # top of the foot on a surface behind


@move(
    87,
    "Bulgarian Split Squat",
    cam=62,
    pitch=6,
    t=(0.35, 1.5, 0.3, 1.2),
    labels=("Rear foot on the bench", "Lower straight down", "Front thigh level", "Drive up through the heel"),
)
def _(b, s):
    k = b.k
    leg = np.sqrt(b.T1**2 + b.T2**2 + 2 * b.T1 * b.T2 * np.cos(16 * D2R))  # front leg almost straight at the top
    z0 = 0.075 * k
    hy = mix(b.ank + np.sqrt(leg**2 - (0.17 * k - z0) ** 2), 0.50 * k, s)
    p = dict(
        hip=(0, hy, mix(z0, -0.10 * k, s)),
        pel=(mix(6, 18, s),),
        gaze=(0, -0.05, 1),
        arms=sides(b),
        LL=dict(at=(b.hw * 1.1, 0.17 * k), yaw=4),
        RL=instep(b, -b.hw * 1.1, BENCH, -0.60 * k),
    )
    return p, {**BS(-0.66 * k), **DB}


@move(
    364,
    "Dumbbell Reverse Lunge",
    cam=62,
    pitch=6,
    t=(0.35, 1.5, 0.3, 1.3),
    labels=("Stand tall", "Step back and sink", "Rear knee above the floor", "Push through the front heel"),
)
def _(b, s):
    k = b.k
    z = mix(0, -0.80 * k, smooth(s))
    lift = 0.10 * k * np.sin(np.pi * clamp(s * 1.12)) ** 1.5
    hl = phase(s, (0, 0), (0.25, 30), (0.7, 42), (1, 52))
    hy = mix(b.hip - 0.003 * k, 0.52 * k, s**1.25)
    hz = mix(0.02, -0.33, s) * k
    p = dict(
        hip=(0, hy, hz),
        pel=(mix(1, 9, s),),
        gaze=(0, -0.03, 1),
        arms=sides(b),
        LL=dict(at=(b.hw * 1.1, 0), yaw=4),
        RL=dict(at=(-b.hw * 1.1, z), yaw=2, heel=float(hl), y=lift, pole=(-0.08, -0.25 if s > 0.5 else 0, 1)),
    )
    return p, dict(DB)


@move(
    363,
    "Dumbbell Step-Up",
    cam=62,
    pitch=6,
    t=(0.35, 1.5, 0.35, 1.5),
    labels=("One foot flat on the box", "Drive through the heel", "Stand tall on the box", "Step down with control"),
    n=25,
)
def _(b, s):
    k = b.k
    h = 0.455
    q = smooth(s)
    z1 = 0.42 * k
    hy = phase(
        s, (0, b.hip - 0.055 * k), (0.12, b.hip - 0.075 * k), (0.80, b.hip + h - 0.004 * k), (1, b.hip + h - 0.004 * k)
    )
    hz = phase(s, (0, 0.03 * k), (0.35, 0.25 * k), (0.8, 0.41 * k), (1, 0.41 * k))
    th = phase(s, (0, 10), (0.30, 26), (0.8, 3), (1, 0))
    y = phase(s, (0, 0), (0.14, 0), (0.62, h + 0.075 * k), (0.74, h + 0.07 * k), (0.92, h), (1, h))
    z = phase(s, (0, -0.16 * k), (0.14, -0.16 * k), (0.50, -0.23 * k), (0.86, z1), (1, z1))
    hl = phase(s, (0, 0), (0.16, 24), (0.45, 34), (0.86, 0), (1, 0))
    p = dict(
        hip=(0, float(hy), float(hz)),
        pel=(float(th),),
        gaze=(0, mix(-0.25, 0, s), 1),
        arms=sides(b),
        LL=dict(at=(b.hw * 1.1, z1), yaw=4, y=h),
        RL=dict(at=(-b.hw * 1.1, float(z)), yaw=5, heel=float(hl), y=float(y)),
    )
    return p, {"box": (V3(0, 0, z1 + 0.06), I3), **DB}


piece("floor_mark", box(0.10, 0.004, 0.022, "light", 0.001, (0, 0.002, 0)), 14)


def marks(b, z, period, x=0.40, n=5):  # small marks beside the path that move backwards with the ground
    q = []
    for i in range(n):
        u = ((i * period + z) % (n * period)) - (n * period) / 2
        f = smooth(clamp((n * period / 2 - abs(u)) / (period * 0.8)))
        q += [(V3(x, 0, u), I3, (f + 1e-3, 1, f + 1e-3)), (V3(-x, 0, u), I3, (f + 1e-3, 1, f + 1e-3))]
    return q


@move(
    88,
    "Dumbbell Walking Lunge",
    cam=62,
    pitch=8,
    cyc=5.0,
    n=49,
    labels=(
        (0.0, "Left: long step forward"),
        (0.22, "Left: rear knee towards the floor"),
        (0.30, "Left: drive up through the heel"),
        (0.5, "Right: long step forward"),
        (0.72, "Right: rear knee towards the floor"),
        (0.80, "Right: drive up through the heel"),
    ),
    thumb=(0.0, 0.24),
)
def _(b, s):
    k = b.k
    D = 0.80 * k
    h = 0 if s < 0.5 else 1
    q = (s % 0.5) * 2  # q: 0 feet together … step … .5 bottom … 1 feet together
    adv = lambda q: phase(q, (0, 0), (0.36, 0.46), (0.56, 0.50), (1, 1))
    body = (h + float(adv(q))) * D
    hy = phase(
        q,
        (0, b.hip - 0.004 * k),
        (0.12, b.hip - 0.004 * k),
        (0.48, 0.525 * k),
        (0.58, 0.525 * k),
        (1, b.hip - 0.004 * k),
    )
    th = phase(q, (0, 1), (0.45, 8), (0.6, 9), (1, 1))
    a = clamp((q - 0.02) / 0.36)
    fz = (h + smooth(a)) * D
    fy = 0.09 * k * np.sin(np.pi * a) ** 1.3
    c = clamp((q - 0.62) / 0.38)
    rz = (h - 1 + smooth(c) * 1.0) * D + 0 * D
    rz = (h + 0.0) * D - 0 * D if c == 0 else (h + smooth(c)) * D
    ry = 0.09 * k * np.sin(np.pi * c) ** 1.3
    # the front foot goes from h*D to (h+1)*D, the rear foot stays at h*D and then follows
    hl = phase(q, (0, 0), (0.20, 16), (0.48, 50), (0.62, 50), (0.80, 34), (1, 0))
    front = dict(
        at=(b.hw * 1.1, fz - body),
        yaw=3,
        y=float(fy),
        heel=float(phase(q, (0, 0), (0.12, 14), (0.30, -8), (0.40, 0), (1, 0))),
    )
    rear = dict(at=(b.hw * 1.1, rz - body), yaw=3, y=float(ry), heel=float(hl))
    m = lambda d: dict(d, at=(-d["at"][0], d["at"][1]))
    p = dict(hip=(0, float(hy), 0), pel=(float(th),), gaze=(0, -0.03, 1), arms=sides(b))
    p["LL"], p["RL"] = (front, m(rear)) if h == 0 else (rear, m(front))
    return p, {"floor_mark": marks(b, -body, D / 2 * 1.0), **DB}


@move(
    396,
    "Dumbbell Thruster",
    cam=34,
    pitch=6,
    cyc=3.4,
    n=41,
    labels=(
        (0.0, "Dumbbells at the shoulders"),
        (0.10, "Squat down"),
        (0.42, "Drive up"),
        (0.62, "Press overhead"),
        (0.80, "Lower to the shoulders"),
    ),
    thumb=(0.42, 0.76),
)
def _(b, s):
    k = b.k
    q = phase(s, (0, 0), (0.08, 0), (0.40, 1), (0.45, 1), (0.64, 0), (1, 0))
    u = phase(s, (0, 0), (0.52, 0), (0.72, 1), (0.80, 1), (1, 0))
    p = squat(b, float(q), V3(0, b.v_sh[1], 0.02 * k), deep=0.455, lean=(0, 23), w=1.55, yaw=22)
    th = p["pel"][0]
    S, _o = shoulders(b, p, dir=nrm(RX(th) @ V3(0.25, -0.5, 0.85)))
    a = S + RX(th * 0.5) @ V3(0.045 * k, 0.060 * k, 0.085 * k)
    a[0] = max(a[0], 0.21 * k)
    T, _o = shoulders(b, p, dir=(0, 1, 0))
    r = reach(b, 0.96)
    x = max(0.14, T[0] * 0.85)
    top = V3(x, T[1] + np.sqrt(r * r - (x - T[0]) ** 2), T[2] + 0.02 * k)
    if u > 0:
        top = lockout(b, p, top, thumb=OV, pole=(1, -0.4, 0.3))
    c = mix(a, top, float(u))
    c[2] += 0.05 * k * np.sin(np.pi * float(u))
    t = np.pi / 2 * float(u)
    p.update(
        gaze=(0, 0, 1),
        arms=dict(
            at=c,
            thumb=(-np.sin(t), 0, -np.cos(t)),
            pole=nrm(mix(RX(th) @ V3(0.45, -1, 0.75), (1, -0.4, 0.3), float(u))),
        ),
    )
    return p, dict(DB)


@move(
    372,
    "Standing Dumbbell Calf Raise",
    cam=68,
    pitch=4,
    t=(0.35, 0.9, 0.5, 1.3),
    labels=("Heels below the step", "Rise onto the toes", "Hold at the top", "Lower slowly"),
    zoom=("ankleL", 0.62),
)
def _(b, s):
    k = b.k
    h = 0.14
    hl = mix(-17, 37, s)
    z = -0.13 - 0.0
    p = dict(LL=None)
    at = (b.hw * 1.05, -0.20 + 0.02)
    A, _F = b.foot((b.hw * 1.05, -0.20 - b.ball[2] + 0.03), 5, hl, h)
    L = b.leg * 0.9988
    hx = b.hw
    hy = A[1] + np.sqrt(L * L - (A[0] - hx) ** 2)
    p = dict(
        hip=(0, hy, A[2] + mix(0.012, 0.0, s) * k),
        legs=dict(at=(b.hw * 1.05, -0.20 - b.ball[2] + 0.03), yaw=5, heel=float(hl), y=h),
        arms=sides(b),
    )
    return p, {"step": (V3(0, 0, 0), I3), **DB}


@move(
    106,
    "Kettlebell Swing",
    cam=72,
    pitch=6,
    t=(0.15, 0.55, 0.12, 0.62),
    labels=("Bell between the hips, hinge", "Snap the hips forward", "Tall, bell at chest height", "Let it swing back"),
    n=25,
)
def _(b, s):
    k = b.k
    w = 0.040
    f = mix(-38, 88, s**1.15)
    th = phase(s, (0, 58), (0.55, 12), (1, -3))
    kn = phase(s, (0, 34), (0.55, 10), (1, 2))
    p = hinge(
        b,
        float(th),
        float(kn),
        z=MID - 0.0,
        over=float(phase(s, (0, -0.12), (0.6, -0.09), (1, -0.09))),
        w=2.05,
        yaw=18,
        gaze=(0, mix(-0.45, 0, s), 1),
    )
    S, _o = shoulders(b, p, dir=(0, -np.cos(f * D2R), np.sin(f * D2R)))
    r = reach(b, 0.975)
    a = f * D2R
    d = V3(0, -np.cos(a), np.sin(a))
    c = V3(0, S[1], S[2]) + d * np.sqrt(r * r - (S[0] - w) ** 2)
    p0 = bare(p)
    c = c + d * taut(b, lambda q: dict(p0, arms=dict(at=c + d * q + [w, 0, 0], thumb=OV, pole=(0.6, -0.4, -1), r=0.016)), 11)
    lag = mix(10, -14, s)
    q = f + lag
    R = align((0, -1, 0), (1, 0, 0), V3(0, -np.cos(q * D2R), np.sin(q * D2R)), (1, 0, 0))
    p["arms"] = dict(at=c + [w, 0, 0], thumb=OV, pole=(0.6, -0.4, -1), r=0.016)
    return p, {"kettlebell": (c, R, (0.88, 0.88, 0.88))}
