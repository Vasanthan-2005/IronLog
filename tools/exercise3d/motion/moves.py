# registry of exercise demonstrations and helpers to describe them
import numpy as np
from human import *
from gym import *

MOVES = {}


class Move:
    pass


def move(
    id,
    name,
    cam=35,
    pitch=8,
    t=(0.35, 1.2, 0.35, 1.6),
    labels=("Start", "Lift", "Hold", "Lower"),
    cyc=0.0,
    n=17,
    alt=90,
    only=None,
    zoom=None,
    thumb=None,
):
    """id: number in the exercise catalogue (or a text key). f(b,s) -> (pose, props), s = 0 start … 1 end position.
    t: seconds of (start hold, way there, end hold, way back). cyc > 0: a loop of that many seconds, s runs 0..1 and must close. thumb: phases shown as start and end picture.
    props: {node name: (pos, R[, scale]) or function(o) -> the same}, evaluated after the pose is solved."""

    def d(f):
        m = Move()
        m.id, m.name, m.f, m.cam, m.pitch, m.t, m.labels, m.cyc, m.n, m.alt, m.zoom, m.thumb = (
            id,
            name,
            f,
            cam,
            pitch,
            t,
            labels,
            cyc,
            n,
            alt,
            zoom,
            thumb or ((0.0, 0.5) if cyc else (0.0, 1.0)),
        )
        assert id not in MOVES, f"{id} twice"
        MOVES[id] = m
        return f

    return d


mix = lambda a, b, s: np.asarray(a, float) * (1 - s) + np.asarray(b, float) * s
clamp = lambda x, a=0.0, b=1.0: min(b, max(a, x))
smooth = lambda s: s * s * (3 - 2 * s)


def phase(s, *k):  # piecewise values: phase(s,(0,a),(.4,b),(1,c)) with soft transitions
    for (s0, a), (s1, b) in zip(k, k[1:]):
        if s <= s1:
            return mix(a, b, smooth(clamp((s - s0) / (s1 - s0))))
    return np.asarray(k[-1][1], float)


def stand(b, soft=0.0, w=1.12, yaw=8.0, z=0.0, **k):
    return dict(
        hip=(0, b.hip - 0.002 * b.k - soft * b.k, z),
        legs=dict(at=(b.hw * w, z) if False else (b.hw * w, 0), yaw=yaw),
        **k,
    )


MID = 0.050  # the load is balanced over the middle of the foot, this far in front of the ankle (times b.k)


def squat(b, s, load, deep=0.50, lean=(3, 34), w=1.5, yaw=20.0, top=0.0, mid=MID, ease=1.0, **k):
    """hips go down and back, the load (point relative to the hips, in the trunk's directions) stays over the middle of the foot"""
    th = mix(lean[0], lean[1], s**ease)
    hy = mix(b.hip - (0.004 + top) * b.k, deep * b.k, s)
    z = mid * b.k - (RX(th) @ np.asarray(load, float))[2]
    return dict(hip=(0, hy, z), pel=(th,), legs=dict(at=(b.hw * w, 0), yaw=yaw), **k)


def hinge(b, th, knee, z=MID, over=0.0, w=1.05, yaw=7.0, dx=0.0, **k):
    """bend at the hips: shoulders stay above the load at z (over = how far in front of it), knees bent by 'knee' degrees"""
    d = np.sqrt(b.T1**2 + b.T2**2 + 2 * b.T1 * b.T2 * np.cos(knee * D2R))
    hz = (z + over) * b.k - (RX(th) @ b.v_sh)[2]
    hy = b.ank + np.sqrt(max(0.01, d * d - hz * hz - (b.hw * (w - 1)) ** 2))
    return dict(hip=(dx, hy, hz), pel=(th,), legs=dict(at=(b.hw * w, 0), yaw=yaw), **k)


def shoulders(b, p, **arm):  # where the shoulders are when the arms hang (or point as given)
    q = dict(p)
    q["arms"] = dict(dict(dir=(0.05, -1, 0), flex=3, thumb=(-1, 0, 0), hand="bar"), **arm)
    q.pop("L", None)
    q.pop("R", None)
    o = b.solve(q)
    return o["shoulderL"], o


LONG = 7.0  # bend of the elbow (degrees) of an arm that counts as straight


def taut(b, mk, flex=LONG, side="L", n=6, slope=1.0):
    """mk(q) -> pose in which the hand is about q metres further from the shoulder than for q = 0. returns the q for which the elbow is bent by flex degrees.
    The solver moves the shoulder blade with the arm, therefore a straight arm is found on the solved pose and not on the resting shoulder."""
    want = np.sqrt(b.L1**2 + b.L2**2 + 2 * b.L1 * b.L2 * np.cos(flex * D2R))
    q = 0.0
    for _ in range(n):
        e = want - b.solve(mk(q))["span" + side]
        if abs(e) < 0.0004:
            break
        q += float(np.clip(e * slope, -0.12, 0.12))
    return q


def bare(p):  # the pose without its arms
    return {k: v for k, v in p.items() if k not in ("arms", "L", "R")}


def hang(b, p, x, z, flex=LONG, **arm):  # height of a bar held with straight arms, hands at x, at depth z
    S, _ = shoulders(b, p)
    r = b.L1 + b.L2 + b.hl * 0.82
    y = S[1] - np.sqrt(max(0, r * r - (x - S[0]) ** 2 - (z - S[2]) ** 2))
    a = dict(dict(thumb=(-1, 0, 0), pole=(0.8, 0, -0.7)), **arm)
    p = bare(p)
    return y - taut(b, lambda q: dict(p, arms=dict(a, at=(x, y - q, z))), flex)


def supine(b, top=BENCH, inc=0.0, z=0.0, arch=7.0, feet=(0.30, 0.46), yaw=18.0, sink=0.012, **k):
    """lying on the back, head towards -z, on a surface at height top (at z) inclined by inc degrees"""
    R = RX(-90 + inc)
    off = RX(inc) @ V3(0, b.back_hip - sink, -0.0)
    p = V3(0, top, z) + off
    flat = 0.0 if b.g == "male" else 2.0 if inc < 5 else 1.5 + 0.1 * inc  # her chest is flatter: the trunk leans back until the shoulder blades touch the pad
    q = dict(
        hip=p,
        pel=(-90 + inc + arch - (flat if arch else 0),),
        spine=(-arch * 1.1,),
        head=(6, 0),
        legs=dict(at=(max(feet[0] * b.k, min(feet[0], 0.285)), feet[1] * b.k + z), yaw=yaw, pole=(0.35, 1, 0.25)),
        pony=RX(-90 + inc) @ V3(0, 1, 0.16),
    )
    q.update(k)
    return q


def trunk_pt(b, p, up, out, inc):
    return np.asarray(p["hip"], float) + RX(-90 + inc) @ V3(0, up * b.k, out * b.k)


def bench(inc=0.0, seat=0.0, up=False, at=(0, 0, 0)):
    a = np.asarray(at, float)
    d = {
        "bench_frame": (a, np.eye(3)),
        "bench_seat": (a + [0, BENCH, 0], RX(-seat)),
        "bench_back": (a + [0, BENCH, 0], RX(inc)),
        "strut": line(
            a + [0, 0.14, -0.55 if inc < 30 else -0.45],
            a + [0, BENCH, 0] + RX(inc) @ V3(0, -0.09, -0.60 if inc < 50 else -0.45),
        ),
    }
    if up:
        d["bench_uprights"] = (a, np.eye(3))
    return d


def held(side, flip=False, off=(0, 0, 0)):  # a handle that follows the hand: x axis towards the thumb
    def f(o):
        G, g = o["hand" + side]
        a, d, n = o["ax" + side], o["dir" + side], o["nor" + side]
        R = np.stack([a, -n, np.cross(a, -n)], 1) if side == "L" else np.stack([-a, -n, np.cross(-a, -n)], 1)
        return g + R @ np.asarray(off, float), R

    return f


DB = {"dumbbell": held("L"), "dumbbell#2": held("R")}


def solve(m, b, s):
    p, pr = m.f(b, s)
    o = b.solve(p)
    out = {}
    for k, v in pr.items():
        v = v(o) if callable(v) else v
        if v is None:
            continue
        if isinstance(v, list):
            [out.__setitem__(k if i == 0 and k not in out else f"{k}#{i+1}", q) for i, q in enumerate(v)]
        else:
            out[k] = v
    return o, {
        k: (np.asarray(v[0], float), np.asarray(v[1], float), tuple(np.broadcast_to(v[2] if len(v) > 2 else 1.0, 3)))
        for k, v in out.items()
    }


def samples(m):
    return np.arange(m.n) / m.n if m.cyc else np.linspace(0, 1, m.n)


# --- more helpers
def reach(b, k=0.985):
    return (b.L1 + b.L2 + b.hl * 0.82) * k


def tp(p, up, out, x=0.0):
    pel = (list(p["pel"]) + [0, 0, 0])[:3] if "pel" in p else (0, 0, 0)
    return np.asarray(p["hip"], float) + RY(pel[2]) @ RX(pel[0]) @ V3(
        x, up, out
    )  # point given in the trunk's directions (up the trunk, out of the chest) from the hips


def legpose(b, p, w=1.05):
    return p


def pull(b, y, knee, x, z, lo=-6.0, hi=100.0, thumb=(-1, 0, 0), flex=LONG, **kw):
    """standing pull with straight arms: knee bend is given, the hip bend follows so that a bar at height y, depth z is just held"""
    over = kw.pop("over", 0.02)
    a = dict(at=(x, y, z), thumb=thumb, pole=(0.8, 0, -0.7))
    at = lambda q: dict(_pull(b, y, knee, x, z, reach(b) + q, lo, hi, over, kw), arms=a)
    return at(taut(b, at, flex))


def _pull(b, y, knee, x, z, r, lo, hi, over, kw):

    def f(th):
        p = hinge(b, th, knee, z=z / b.k, over=over, **kw)
        S = np.asarray(p["hip"]) + RX(th) @ b.v_sh + [b.sw, -0.012 * b.k, 0]
        return S[1] - np.sqrt(max(0, r * r - (x - S[0]) ** 2 - (z - S[2]) ** 2)) - y, p

    for _ in range(26):
        m = (lo + hi) / 2
        e, p = f(m)
        if e > 0:
            lo = m
        else:
            hi = m
    return p


def elbow_arc(
    b, p, u, phi, x, side=0.0
):  # hand on a circle around a resting elbow: upper arm direction u, elbow bent by phi in the plane x=const
    S, _ = shoulders(b, p, dir=u)
    u = nrm(u)
    E = S + b.L1 * u
    fw = nrm(np.cross(V3(1, 0, 0), u))
    d = np.cos(phi * D2R) * u + np.sin(phi * D2R) * (-fw if fw[2] < 0 or (abs(fw[2]) < 1e-6 and fw[1] < 0) else fw)
    L = b.L2 + b.hl * 0.82
    q = V3(0, d[1], d[2])
    q = nrm(q) * np.sqrt(max(0.01, L * L - (x - E[0]) ** 2))
    return V3(x, E[1] + q[1], E[2] + q[2]), E


def mid(o):
    a, c = o["handL"][1], o["handR"][1]
    return (a + c) / 2


def fit(pf, y, x, z, lo=-6.0, hi=100.0, thumb=(-1, 0, 0), flex=LONG):
    """trunk pitch th for which straight arms just reach a bar at height y, depth z (hands at x); pf(th) -> pose"""
    a = dict(at=(x, y, z), thumb=thumb, pole=(0.8, 0, -0.7))
    at = lambda q: dict(_fit(pf, y, x, z, reach(pf.b) + q, lo, hi), arms=a)
    return at(taut(pf.b, at, flex))


def _fit(pf, y, x, z, r, lo, hi):
    b_ = pf.b
    for _ in range(26):
        th = (lo + hi) / 2
        p = pf(th)
        S = np.asarray(p["hip"]) + RX(p["pel"][0]) @ b_.v_sh + [b_.sw, -0.012 * b_.k, 0]
        e = S[1] - np.sqrt(max(0, r * r - (x - S[0]) ** 2 - (z - S[2]) ** 2)) - y
        if e > 0:
            lo = th
        else:
            hi = th
    return p


def seat_z(b, hy, z=0.0, foot=0.0):
    return (
        z + b.T1 * np.sqrt(max(0.05, 1 - ((hy - b.ank - b.T2 * 0.99) / b.T1) ** 2)) + foot * b.k
    )  # where the feet go when the hips are at height hy


def sitback(b, inc=78.0, top=BENCH, w=1.25, yaw=12.0, foot=0.02, sink=0.015, low=0.0, **k):
    """seated against a back pad inclined by inc degrees (90 = upright), hinge of the pad at (0,top,0); hips on the seat"""
    hy = top + 0.097 * b.k - low
    n = RX(inc) @ V3(0, 1, 0)
    z = (b.back_hip - sink - n[1] * (hy - top)) / n[2]
    q = dict(
        hip=(0, hy, z), pel=(-90 + inc + 3,), spine=(-4,), legs=dict(at=(b.hw * w, seat_z(b, hy, z, foot)), yaw=yaw)
    )
    q.update(k)
    return q


def prone(b, inc, hip_up=0.30, top=BENCH, gap=0.004):
    """chest down on a back pad inclined by inc degrees, head towards -z; hips hip_up metres up the pad"""
    R = RX(inc)
    hip = V3(0, top, 0) + R @ V3(0, b.front_chest * 0.96 + gap, -hip_up)
    return hip, RY(180) @ RX(90 - inc)


def lerp_hand(a, c, t):  # between two hand presets
    A, B = HANDS[a], HANDS[c]
    th = None if A[3] is None or B[3] is None else [mix(x, y, t) for x, y in zip(A[3], B[3])]
    return tuple(float(mix(A[i], B[i], t)) for i in range(3)) + (th,)


def cupped(
    b, c, ax, fing, w=0.033
):  # both hands under the head of a dumbbell: c = middle of the head's underside, ax = axis towards the held head, fing = where the fingers point (left hand)
    return dict(at=np.asarray(c, float) + V3(w, 0, 0), palm=ax, fing=fing, hand="cup")
