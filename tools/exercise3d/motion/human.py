# the athlete's skeleton for the movement tool: poses are described by what the body does (hips, spine, where hands and feet are), joint angles are solved
import numpy as np, functools
from rig import DATA, NAMES, PARENT, IDX

NJ = len(NAMES) + 2
PAR = PARENT + [IDX["head"], len(NAMES)]
nrm = lambda v: np.asarray(v, float) / max(1e-12, np.linalg.norm(v))
V3 = lambda *a: np.array(a, float)
D2R = np.pi / 180


def rot(ax, deg):
    a = nrm(ax)
    t = deg * D2R
    K = np.array([[0, -a[2], a[1]], [a[2], 0, -a[0]], [-a[1], a[0], 0]])
    return np.eye(3) + np.sin(t) * K + (1 - np.cos(t)) * K @ K


RX = lambda d: rot((1, 0, 0), d)
RY = lambda d: rot((0, 1, 0), d)
RZ = lambda d: rot((0, 0, 1), d)


def frame(u, b):
    u = nrm(u)
    b = b - np.dot(b, u) * u
    b = nrm(b)
    return np.stack([u, b, np.cross(u, b)], 1)


align = lambda u0, b0, u, b: frame(u, np.asarray(b, float)) @ frame(u0, np.asarray(b0, float)).T


def rvec(R):
    c = np.clip((np.trace(R) - 1) / 2, -1, 1)
    t = np.arccos(c)
    if t < 1e-7:
        return np.zeros(3)
    if t > np.pi - 1e-4:
        B = (R + np.eye(3)) / 2
        i = np.argmax(np.diag(B))
        return B[i] / np.sqrt(B[i, i]) * t
    return np.array([R[2, 1] - R[1, 2], R[0, 2] - R[2, 0], R[1, 0] - R[0, 1]]) / (2 * np.sin(t)) * t


def part(R, k):
    v = rvec(R)
    n = np.linalg.norm(v)
    return np.eye(3) if n < 1e-9 else rot(v, n * k / D2R)


def twist(R, ax):  # angle (deg) of the rotation about ax contained in R; R = swing @ twist
    v = np.array([R[2, 1] - R[1, 2], R[0, 2] - R[2, 0], R[1, 0] - R[0, 1]])
    w = 1 + np.trace(R)
    a = 2 * np.arctan2(np.dot(v, ax), w)
    return ((a + np.pi) % (2 * np.pi) - np.pi) / D2R


MX = np.diag([-1.0, 1, 1])
mir = lambda v: np.asarray(v, float) * [-1, 1, 1]
HANDS = dict(  # flexion of the finger joints (deg): knuckle, middle, tip; thumb: direction of its three parts as (thumb side, along the hand, out of the palm), None = as at rest
    bar=(66, 94, 60, ((-0.05, 0.55, 0.85), (-0.45, 0.75, 0.55), (-0.80, 0.55, -0.05))),
    thick=(50, 72, 46, ((0.10, 0.55, 0.85), (-0.25, 0.70, 0.65), (-0.60, 0.75, 0.20))),
    relaxed=(20, 28, 16, ((0.45, 0.80, 0.40), (0.25, 0.90, 0.35), (0.15, 0.90, 0.40))),
    flat=(-4, -4, -2, ((0.75, 0.65, 0.05), (0.65, 0.75, 0.0), (0.60, 0.80, 0.0))),
    open=(6, 8, 6, None),
    pinch=(66, 14, 6, ((0.05, 0.55, 0.85), (-0.05, 0.80, 0.60), (-0.05, 0.95, 0.30))),
    cup=(24, 16, 10, ((0.55, 0.75, 0.30), (0.45, 0.85, 0.25), (0.40, 0.90, 0.20))),
    fist=(76, 96, 64, ((-0.05, 0.55, 0.85), (-0.55, 0.75, 0.40), (-0.90, 0.40, -0.05))),
    hook=(40, 90, 54, ((0.35, 0.80, 0.45), (0.25, 0.92, 0.30), (0.20, 0.95, 0.20))),
    clasp=(48, 64, 36, ((0.0, 0.70, 0.70), (-0.35, 0.85, 0.35), (-0.6, 0.8, 0.1))),
)


def minrot(a, b):
    a, b = nrm(a), nrm(b)
    c = np.cross(a, b)
    n = np.linalg.norm(c)
    return np.eye(3) if n < 1e-9 else rot(c, np.degrees(np.arctan2(n, a @ b)))


from rig import straight


class Body:
    def __init__(s, g):
        d = np.load(f"{DATA}/athlete_{g}.npz")
        s.g = g
        s.sole = 0.0181 if g == "male" else 0.0113
        J = straight(d["J"])
        J[:, 1] += s.sole
        hd = J[IDX["head"]]
        s.J = np.vstack([J, [0, hd[1] + 0.075, hd[2] - 0.10], [0, hd[1] - 0.02, hd[2] - 0.14]])
        s.H = float(d["V"][:, 1].max() + s.sole)
        s.k = s.H / 1.80
        j = lambda n: s.J[IDX[n]]
        s.S0, s.E0, s.W0 = j("upperarm01.L"), j("lowerarm01.L"), j("wrist.L")
        s.L1 = np.linalg.norm(s.E0 - s.S0)
        s.L2 = np.linalg.norm(s.W0 - s.E0)
        s.u0 = nrm(s.E0 - s.S0)
        s.f0 = nrm(s.W0 - s.E0)
        s.b0 = nrm(s.f0 - (s.f0 @ s.u0) * s.u0)
        s.h0 = np.cross(s.u0, s.b0)
        s.rest_flex = np.degrees(np.arccos(s.f0 @ s.u0))
        k = [j(f"finger{i}-1.L") for i in range(2, 6)]
        m = np.mean(k, 0)
        a = nrm(k[0] - k[3])
        d0 = m - s.W0
        d0 = nrm(d0 - (d0 @ a) * a)
        s.a0, s.d0, s.n0 = a, d0, np.cross(d0, a)
        s.hl = float((m - s.W0) @ d0)
        s.arm = s.L1 + s.L2 + s.hl * 0.86
        s.fore = s.L2 + s.hl * 0.86
        s.hp0, s.kn0, s.an0 = j("upperleg01.L"), j("lowerleg01.L"), j("foot.L")
        s.T1 = np.linalg.norm(s.kn0 - s.hp0)
        s.T2 = np.linalg.norm(s.an0 - s.kn0)
        s.t0 = nrm(s.kn0 - s.hp0)
        s.s0 = nrm(s.an0 - s.kn0)
        s.leg = s.T1 + s.T2
        s.hipmid = V3(0, s.hp0[1], s.hp0[2])
        s.ank = float(s.an0[1])
        toe = j("toe.L")
        s.ball = V3(toe[0] - s.an0[0], 0, toe[2] - s.an0[2])
        s.ballj = V3(toe[0] - s.an0[0], toe[1], toe[2] - s.an0[2])
        s.root0 = j("root")
        s.hw = float(s.hp0[0])
        s.sw = float(s.S0[0])
        s.sh = float(s.S0[1])
        s.hip = float(s.hp0[1])
        V = d["V"] + [0, s.sole, 0]
        c = lambda y, w=0.10: V[(np.abs(V[:, 0]) < w) & (np.abs(V[:, 1] - y) < 0.04 * s.k)]
        s.back_chest = float(s.hp0[2] - c(j("spine01")[1])[:, 2].min())
        s.back_hip = float(s.hp0[2] - c(s.hp0[1] - 0.01, 0.14)[:, 2].min())
        s.front_chest = float(c(j("spine01")[1])[:, 2].max() - s.hp0[2])
        s.front_hip = float(c(s.hp0[1] + 0.03 * s.k, 0.10)[:, 2].max() - s.hp0[2])
        s.foot_len = float(d["V"][:, 2].max()) if False else 0.285 * s.k
        s.v_sh = V3(0, s.S0[1] - s.hp0[1], s.S0[2] - s.hp0[2])
        s.v_ch = V3(0, j("spine01")[1] - s.hp0[1], j("spine01")[2] - s.hp0[2])
        s.trunk = float(np.linalg.norm(s.v_sh))

    # --- hand target: where the middle of the grip is, relative to the wrist
    def g0(s, r):
        return s.d0 * s.hl * 0.82 + s.n0 * (0.013 * s.k + r)

    def solve(s, p):
        """p: dict(hip, pel=(pitch,roll,yaw), spine=(flex,side,twist), head=(pitch,yaw), arms|L|R, legs|LL|RL). returns rotations (76 local), root position and useful points"""
        R = np.tile(np.eye(3), (NJ, 1, 1))
        pi, ro, ya = (list(p.get("pel", (0, 0, 0))) + [0, 0, 0])[:3]
        Gp = p["pelR"] if "pelR" in p else RY(ya) @ RX(pi) @ RZ(ro)
        hip = np.asarray(p["hip"], float)
        root = hip - Gp @ (s.hipmid - s.root0)
        R[0] = Gp
        fl, sd, tw = (list(p.get("spine", (0, 0, 0))) + [0, 0, 0])[:3]
        w = (
            dict(spine05=0.10, spine04=0.24, spine03=0.26, spine02=0.24, spine01=0.16)
            if not p.get("low")
            else dict(spine05=0.22, spine04=0.34, spine03=0.28, spine02=0.12, spine01=0.04)
        )
        G = Gp.copy()
        P = root.copy()
        prev = "root"
        pos = {"root": (G, P)}
        for n in ("spine05", "spine04", "spine03", "spine02", "spine01"):
            i = IDX[n]
            P = P + G @ (s.J[i] - s.J[IDX[prev]])
            R[i] = RY(tw * w[n]) @ RX(fl * w[n]) @ RZ(sd * w[n])
            G = G @ R[i]
            pos[n] = (G, P)
            prev = n
        Gc, Pc = G, P
        hp, hy = (list(p.get("head", (0, 0))) + [0, 0])[:2]
        if p.get("gaze") is not None:  # look in a world direction, within what a neck can do
            q = Gc.T @ nrm(p["gaze"])
            hy = float(np.clip(np.degrees(np.arctan2(q[0], q[2])), -60, 60))
            hp = float(np.clip(-np.degrees(np.arctan2(q[1], np.hypot(q[0], q[2]))), -42, 40)) * p.get("gazek", 0.8)
        for n, k in (("neck01", 0.22), ("neck02", 0.24), ("neck03", 0.24), ("head", 0.30)):
            i = IDX[n]
            P = P + G @ (s.J[i] - s.J[IDX[prev]]) if n != "neck01" else Pc + Gc @ (s.J[i] - s.J[IDX["spine01"]])
            R[i] = RY(hy * k) @ RX(hp * k)
            G = G @ R[i]
            prev = n
            pos[n] = (G, P)
        out = dict(chest=(Gc, Pc), pel=(Gp, hip), err=0.0)
        A = p.get("arms") or dict(dir=(0.16, -1, 0.02), flex=14, thumb=(-0.25, 0, 1), hand="relaxed")
        for sd_ in "LR":
            a = p.get(sd_, A)
            if sd_ == "R" and sd_ not in p and A is not None:
                Gm, Pm = MX @ Gc @ MX, mir(Pc)
                r = s._arm(Gm, Pm, a)  # the same instruction, mirrored
            elif sd_ == "R":
                Gm, Pm = MX @ Gc @ MX, mir(Pc)
                r = s._arm(
                    Gm,
                    Pm,
                    {
                        k: (mir(v) if k in ("at", "thumb", "pole", "dir", "fore", "palm", "fing") else v)
                        for k, v in a.items()
                    },
                )
            else:
                r = s._arm(Gc, Pc, a)
            for n, M in r["R"].items():
                R[IDX[n + "." + sd_]] = M if sd_ == "L" else MX @ M @ MX
            f = (lambda M: M) if sd_ == "L" else (lambda M: MX @ M @ MX)
            q = (lambda v: v) if sd_ == "L" else mir
            out["hand" + sd_] = (f(r["Gh"]), q(r["grip"]))
            out["ax" + sd_] = q(r["a"])
            out["dir" + sd_] = q(r["d"])
            out["nor" + sd_] = q(r["n"])
            out["wrist" + sd_] = q(r["W"])
            out["elbow" + sd_] = q(r["E"])
            out["shoulder" + sd_] = q(r["S"])
            out["span" + sd_] = r["D"] + r["err"]
            out["err"] = max(out["err"], r["err"])
        LG = p.get("legs")
        for sd_ in "LR":
            a = p.get(sd_ + "L", LG)
            if a is None:
                a = dict(at=(s.hw * 1.15, 0))
            m = sd_ == "R"
            Gm, hm = (MX @ Gp @ MX, mir(hip)) if m else (Gp, hip)
            if m and "RL" in p:
                a = {
                    k: (
                        mir(v)
                        if k in ("ank", "pole", "thigh", "shin")
                        else (-np.asarray(v, float)[0], *list(v)[1:]) if k == "at" else MX @ v @ MX if k == "Rf" else v
                    )
                    for k, v in a.items()
                }
            r = s._leg(Gm, hm, a)
            for n, M in r["R"].items():
                R[IDX[n + "." + sd_]] = MX @ M @ MX if m else M
            q = mir if m else (lambda v: v)
            out["knee" + sd_] = q(r["K"])
            out["ankle" + sd_] = q(r["A"])
            out["hipj" + sd_] = q(r["H"])
            out["foot" + sd_] = (MX @ r["Gf"] @ MX if m else r["Gf"], q(r["A"]))
            out["kflex" + sd_] = r["flex"]
            out["err"] = max(out["err"], r["err"])
        Gh, Ph = pos["head"]
        out["head"] = (Gh, Ph)
        s._pony(R, Gh, Ph, Gc, Pc, p.get("pony"))
        out["R"] = R
        out["root"] = root
        return out

    def _pony(
        s, R, Gh, Ph, Gc, Pc, want=None
    ):  # the ponytail hangs down and stays off the neck and back; want: world direction when it lies on something
        if want is not None:
            r0 = nrm(s.J[-1] - s.J[-2])
            g = Gh.T @ nrm(want)
            R[NJ - 2] = align(r0, (1, 0, 0), nrm(g * 0.85 + r0 * 0.15), (1, 0, 0))
            g2 = (Gh @ R[NJ - 2]).T @ nrm(want)
            R[NJ - 1] = align(r0, (1, 0, 0), nrm(g2), (1, 0, 0))
            return
        dn = V3(0, -1, 0)
        q = s.J[-1] - s.J[-2]
        r0 = nrm(q)
        g = Gh.T @ dn
        bk = V3(0, 0, -1)
        d = nrm(g * 0.75 + r0 * 0.45)
        if d[2] > -0.10:
            d[2] = -0.10
        d = nrm(d)
        R[NJ - 2] = align(r0, (1, 0, 0), nrm(r0 * 0.55 + d * 0.45), (1, 0, 0))
        g2 = (Gh @ R[NJ - 2]).T @ dn
        e = nrm(g2 * 0.8 + r0 * 0.35)
        e[2] = min(e[2], 0.18)
        R[NJ - 1] = align(r0, (1, 0, 0), nrm(e), (1, 0, 0))

    def _arm(s, Gc, Pc, a):
        j = lambda n: s.J[IDX[n + ".L"]]
        c0 = j("clavicle")
        jc = s.J[IDX["spine01"]]
        sh0 = j("shoulder01")
        r = a.get("r", 0.014)
        hold = a.get("hand", "bar")
        g0 = s.g0(r)
        el = a.get("shrug", 0.0)
        pr = a.get("reach", 0.0)
        Rcl = np.eye(3)
        Rsh = np.eye(3)
        wr = a.get("wrist", 0.0)
        dv = a.get("dev", 0.0)
        err = 0.0
        f = None
        E = W = None
        for it in range(14):
            Gcl = Gc @ Rcl
            Pcl = Pc + Gc @ (c0 - jc)
            Gsh = Gcl @ Rsh
            Psh = Pcl + Gcl @ (sh0 - c0)
            S = Psh + Gsh @ (s.S0 - sh0)
            if (
                "dir" in a or "dirc" in a
            ):  # given by directions: upper arm, elbow angle, side to which the forearm bends
                u = nrm(a["dir"]) if "dir" in a else nrm(Gc @ nrm(a["dirc"]))
                fx = a.get("flex", 10.0)
                b = (
                    np.asarray(a.get("fore", (0, 0, 1)), float)
                    if "dir" in a
                    else Gc @ np.asarray(a.get("fore", (0, 0, 1)), float)
                )
                b = nrm(b - (b @ u) * u)
                f = nrm(np.cos(fx * D2R) * u + np.sin(fx * D2R) * b)
                E = S + s.L1 * u
                W = E + s.L2 * f
                D = np.linalg.norm(W - S)
                th = np.asarray(a.get("thumb", (-0.2, 0, 1)), float)
                th = Gc @ th if "dirc" in a else th
                ax = nrm(th - (th @ f) * f)
                d = f
                if wr or dv:
                    d = rot(ax, wr) @ d
                    q = np.cross(d, ax)
                    d = rot(q, dv) @ d
                    ax = rot(q, dv) @ ax
                Gh = align(s.d0, s.a0, d, ax)
            else:
                if f is None:
                    f = nrm(np.asarray(a["at"]) - S)
                if "palm" in a:  # flat hand on a surface: palm direction and finger direction are given
                    n = nrm(a["palm"])
                    d = np.asarray(a["fing"], float)
                    d = nrm(d - (d @ n) * n)
                    ax = np.cross(n, d)
                    Gh = align(s.d0, s.a0, d, ax)
                    W = np.asarray(a["at"]) - Gh @ (s.d0 * s.hl * 0.55 + s.n0 * 0.020 * s.k)
                else:
                    ax = nrm(a["thumb"])
                    if a.get("free"):
                        ax = nrm(ax - (ax @ f) * f)
                    d = f - (f @ ax) * ax
                    d = nrm(d) if np.linalg.norm(d) > 0.05 else nrm(np.cross(ax, (0, 0, 1)))
                    if wr or dv:
                        d = rot(ax, wr) @ d
                    if dv:
                        q = np.cross(d, ax)
                        d = rot(q, dv) @ d
                        ax = rot(q, dv) @ ax
                    Gh = align(s.d0, s.a0, d, ax)
                    W = np.asarray(a["at"]) - Gh @ g0
                v = W - S
                D = np.linalg.norm(v)
                n = v / D
                Dm = (s.L1 + s.L2) * a.get("lim", 0.9985)
                err = max(0, D - Dm)
                if D > Dm:
                    D = Dm
                    W = S + n * D
                q = (s.L1**2 - s.L2**2 + D * D) / (2 * D)
                rr = np.sqrt(max(0, s.L1**2 - q * q))
                pl = np.asarray(a.get("pole", (0.4, -1, -0.4)), float)
                pl = nrm(pl - (pl @ n) * n)
                E = S + n * q + pl * rr
                u = nrm(E - S)
                f = nrm(W - E)
                b = f - (f @ u) * u
                b = nrm(b) if np.linalg.norm(b) > 0.03 else nrm(-pl + (pl @ u) * u)
            Gu = align(s.u0, s.b0, u, b)
            uc = Gc.T @ u
            th = np.degrees(np.arccos(np.clip(-uc[1], -1, 1)))
            lift = np.clip((th - 35) * 0.27, 0, 38) + el
            fwd = np.clip(uc[2] * 10 - 4 * np.clip((38 - th) / 16, 0, 1), -12, 11) + pr
            Rcl = RY(-fwd) @ RZ(lift) @ RX(-0.35 * np.clip(th - 60, 0, 120) * a.get("tilt", 0.5))
            Q = (Gc @ Rcl).T @ Gu
            sw = Q @ rot(s.u0, -twist(Q, s.u0))
            Rsh = part(sw, 0.30)
        Gcl = Gc @ Rcl
        Gsh = Gcl @ Rsh
        Q = Gsh.T @ Gu
        t = twist(Q, s.u0)
        R = {
            "clavicle": Rcl,
            "shoulder01": Rsh,
            "upperarm01": Q @ rot(s.u0, -t) @ rot(s.u0, 0.4 * t),
            "upperarm02": rot(s.u0, 0.6 * t),
        }
        h = Gu @ s.h0
        Gf = align(s.f0, s.h0, f, h)
        Q = Gf.T @ Gh
        t = twist(Q, s.f0)
        R["lowerarm01"] = Gu.T @ Gf @ rot(s.f0, 0.22 * t)
        R["lowerarm02"] = rot(s.f0, 0.45 * t)
        R["wrist"] = (Gf @ rot(s.f0, 0.67 * t)).T @ Gh
        m, p_, t_, th = HANDS[hold] if isinstance(hold, str) else hold
        for i in range(2, 6):
            k = 1 + (i - 2) * 0.03
            q = nrm(s.J[IDX[f"finger{i}-3.L"]] - s.J[IDX[f"finger{i}-1.L"]])
            ax_ = -nrm(s.a0 - (s.a0 @ q) * q)
            R[f"finger{i}-1"] = rot(ax_, m * k)
            R[f"finger{i}-2"] = rot(ax_, p_ * k)
            R[f"finger{i}-3"] = rot(ax_, t_)
        if th is not None:
            q = [s.J[IDX[f"finger1-{i}.L"]] for i in (1, 2, 3)]
            seg = [q[1] - q[0], q[2] - q[1], q[2] - q[1]]
            Gp = np.eye(3)
            for i in range(3):
                T_ = s.a0 * th[i][0] + s.d0 * th[i][1] + s.n0 * th[i][2]
                Gn = minrot(Gp @ seg[i], T_) @ Gp
                R[f"finger1-{i+1}"] = Gp.T @ Gn
                Gp = Gn
        return dict(R=R, Gh=Gh, grip=W + Gh @ g0, a=ax, d=d, n=Gh @ s.n0, W=W, E=E, S=S, D=D, err=err)

    def foot(
        s, at, yaw=6.0, heel=0.0, y=0.0
    ):  # ankle for a foot on the floor (heel lifted by an angle about the toe joint, toes stay flat)
        F = RY(yaw - 4) @ RX(heel)
        b = V3(at[0], y, at[1]) + RY(yaw - 4) @ s.ballj
        return b + F @ (V3(0, s.ank, 0) - s.ballj), F

    def _leg(s, Gp, hip, a):
        H = hip + Gp @ (s.hp0 - s.hipmid)
        err = 0.0
        toe = a.get("toe", 0.0)
        if "thigh" in a:
            u = nrm(a["thigh"])
            fr = np.asarray(a.get("pole", (0, 0, 1)), float)
            fr = nrm(fr - (fr @ u) * u) if abs(nrm(fr) @ u) < 0.995 else nrm(np.cross(np.cross(u, (0, 1, 0)), u))
            fx = a.get("flex", 5.0)
            f = nrm(np.cos(fx * D2R) * u - np.sin(fx * D2R) * fr)
            K = H + s.T1 * u
            A = K + s.T2 * f
            Gf = None
        else:
            if "ank" in a:
                A = np.asarray(a["ank"], float)
                Gf = a.get("Rf", np.eye(3))
            else:
                h = a.get("heel", 0.0)
                A, Gf = s.foot(a["at"], a.get("yaw", 8.0), h, a.get("y", 0.0))
                toe = toe - h
            v = A - H
            D = np.linalg.norm(v)
            n = v / D
            Dm = s.leg * 0.9992
            err = max(0, D - Dm)
            if D > Dm:
                D = Dm
                A = H + n * D
            q = (s.T1**2 - s.T2**2 + D * D) / (2 * D)
            rr = np.sqrt(max(0, s.T1**2 - q * q))
            pl = np.asarray(a.get("pole", Gf @ V3(0, 0, 1) + V3(0, 0.0, 0)), float)
            pl = nrm(pl - (pl @ n) * n)
            K = H + n * q + pl * rr
            u = nrm(K - H)
            f = nrm(A - K)
            fr = nrm(pl - (pl @ u) * u)
        Gt = align(s.t0, (0, 0, 1), u, fr)
        h0 = np.cross(s.t0, (0, 0, 1))
        h0 = nrm(h0)
        Gs = align(s.s0, h0, f, Gt @ h0)
        Q = Gp.T @ Gt
        t = twist(Q, s.t0)
        if Gf is None:
            Gf = Gs @ RX(a.get("point", 0.0))
        Q2 = Gs.T @ Gf
        t2 = twist(Q2, s.s0)
        R = {
            "upperleg01": Q @ rot(s.t0, -0.5 * t),
            "upperleg02": rot(s.t0, 0.5 * t),
            "lowerleg01": Gt.T @ Gs,
            "lowerleg02": rot(s.s0, 0.5 * t2),
            "foot": (Gs @ rot(s.s0, 0.5 * t2)).T @ Gf,
            "toe": RX(toe),
        }
        return dict(R=R, K=K, A=A, H=H, Gf=Gf, err=err, flex=np.degrees(np.arccos(np.clip(u @ f, -1, 1))))

    def fk(s, o):
        G = np.zeros((NJ, 3, 3))
        P = np.zeros((NJ, 3))
        for i in range(NJ):
            q = PAR[i]
            if q < 0:
                G[i] = o["R"][i]
                P[i] = o["root"]
            else:
                G[i] = G[q] @ o["R"][i]
                P[i] = P[q] + G[q] @ (s.J[i] - s.J[q])
        return G, P
