# pose + bone scales of the skeleton body so that it stands inside the anatomy atlas (left/right symmetric)
import numpy as np, time, sys
from scipy.spatial import cKDTree
from scipy.spatial.transform import Rotation as Ro
import mh, rig
from rig import IDX, NAMES, PARENT

B = mh.base()
BF = B[2][B[4] == "body"]
U = np.unique(BF)
W = rig.weights()


def ms(R):
    return np.array([[1, -1, -1], [-1, 1, 1], [-1, 1, 1]]) * R  # mirror a rotation at x=0


class Fit:
    def __init__(s, V0):
        s.V0 = V0
        s.J, s.T = rig.heads(V0)
        s.keys = []
        for k, n in [
            ("trans", 2),
            ("scale", 1),
            ("pelvis", 1),
            ("pw", 3),
            ("sp5", 1),
            ("sp3", 1),
            ("sp2", 1),
            ("sp1", 1),
            ("tw", 3),
            ("nk", 1),
            ("nks", 1),
            ("hd", 1),
            ("hds", 1),
            ("clav", 2),
            ("clavs", 1),
            ("ua", 3),
            ("uas", 2),
            ("fa", 3),
            ("fat", 1),
            ("fas", 2),
            ("wr", 3),
            ("hands", 1),
            ("ul", 3),
            ("uls", 2),
            ("ll", 2),
            ("lls", 2),
            ("ft", 3),
            ("fts", 1),
        ]:
            s.keys += [(k, i) for i in range(n)]
        s.x0 = np.zeros(len(s.keys))

    def pose(s, x):
        p = {}
        for (k, i), v in zip(s.keys, x):
            p.setdefault(k, []).append(v)
        n = len(NAMES)
        R = np.tile(np.eye(3), (n, 1, 1))
        S = np.tile(np.eye(3), (n, 1, 1))
        e = np.exp
        rx = lambda a: Ro.from_rotvec([a, 0, 0]).as_matrix()
        R[IDX["root"]] = rx(p["pelvis"][0])
        S[IDX["root"]] = np.diag(e(p["pw"]))
        for k, b in (("sp5", "spine05"), ("sp3", "spine03"), ("sp2", "spine02"), ("sp1", "spine01")):
            R[IDX[b]] = rx(p[k][0])
        for b in ("spine05", "spine04", "spine03", "spine02", "spine01"):
            S[IDX[b]] = np.diag(e(p["tw"]))
        for b in ("neck01", "neck02", "neck03"):
            R[IDX[b]] = rx(p["nk"][0])
            S[IDX[b]] = np.eye(3) * e(p["nks"][0])
        R[IDX["head"]] = rx(p["hd"][0])
        S[IDX["head"]] = np.eye(3) * e(p["hds"][0])

        def bone(b, r, sc):
            for sd in "LR":
                i = IDX[f"{b}.{sd}"]
                q = r if sd == "L" else [r[0], -r[1], -r[2]]
                R[i] = Ro.from_rotvec(q).as_matrix()
                d = s.T[i] - s.J[i]
                d /= np.linalg.norm(d)
                S[i] = np.eye(3) * e(sc[1]) + np.outer(d, d) * (e(sc[0]) - e(sc[1]))

        z = [0, 0, 0]
        dr = lambda n: (s.T[IDX[n + ".L"]] - s.J[IDX[n + ".L"]]) / np.linalg.norm(
            s.T[IDX[n + ".L"]] - s.J[IDX[n + ".L"]]
        )

        def split(v, d):  # rotation vector -> swing (about an axis across the bone) and twist about the bone
            q = Ro.from_rotvec(v).as_quat()
            tw = 2 * np.arctan2(q[:3] @ d, q[3])
            tw = (tw + np.pi) % (2 * np.pi) - np.pi
            return Ro.from_rotvec(v) * Ro.from_rotvec(-d * tw), tw

        mul = lambda *r: (
            np.prod([Ro.from_matrix(np.eye(3))] + list(r)).as_rotvec()
            if False
            else __import__("functools").reduce(lambda a, b: a * b, r).as_rotvec()
        )
        bone("clavicle", [0, p["clav"][0], p["clav"][1]], [p["clavs"][0], p["clavs"][0]])
        du = dr("upperarm02")
        sw, tw = split(p["ua"], du)
        part = Ro.from_rotvec(sw.as_rotvec() * 0.3)
        rest = part.inv() * sw
        bone("shoulder01", part.as_rotvec(), [p["clavs"][0], p["uas"][1]])
        bone("upperarm01", mul(rest, Ro.from_rotvec(du * tw * 0.4)), p["uas"])
        bone("upperarm02", du * tw * 0.6, p["uas"])
        df = dr("lowerarm01")
        sw, tw = split(p["fa"], df)
        tw = tw + p["fat"][0]
        bone("lowerarm01", mul(sw, Ro.from_rotvec(df * tw * 0.25)), p["fas"])
        bone("lowerarm02", dr("lowerarm02") * tw * 0.45, p["fas"])
        bone("wrist", mul(Ro.from_rotvec(dr("lowerarm02") * tw * 0.30), Ro.from_rotvec(p["wr"])), [p["hands"][0]] * 2)
        for b in rig.SIDE[7:22]:
            bone(b, z, [p["hands"][0]] * 2)
        bone("upperleg01", p["ul"], p["uls"])
        bone("upperleg02", z, p["uls"])
        bone("lowerleg01", [p["ll"][0], 0, p["ll"][1]], p["lls"])
        bone("lowerleg02", z, p["lls"])
        bone("foot", p["ft"], [p["fts"][0]] * 2)
        bone("toe", z, [p["fts"][0]] * 2)
        G = np.zeros((n, 3, 3))
        P = np.zeros((n, 3))
        A = np.zeros((n, 3, 3))
        g = np.exp(p["scale"][0])
        for i in range(n):
            q = PARENT[i]
            if q < 0:
                G[i] = R[i]
                P[i] = s.J[i] * g + np.array([0, p["trans"][0], p["trans"][1]])
            else:
                G[i] = G[q] @ R[i]
                P[i] = P[q] + A[q] @ (s.J[i] - s.J[q])
            A[i] = G[i] @ S[i] * g
        return G, P, A

    def verts(s, x, sel):
        G, P, A = s.pose(x)
        w = W[sel]
        M = np.einsum("vj,jab->vab", w, A)
        t = w @ (P - np.einsum("jab,jb->ja", A, s.J))
        return np.einsum("vab,vb->va", M, s.V0[sel]) + t, P, G, A


LM = {
    "upperarm01.L": (0.212, 1.612, -0.02),
    "lowerarm01.L": (0.300, 1.325, -0.045),
    "wrist.L": (0.402, 1.045, 0.02),
    "upperleg01.L": (0.095, 0.985, -0.005),
    "lowerleg01.L": (0.090, 0.505, -0.015),
    "foot.L": (0.105, 0.085, -0.055),
    "spine01": (0, 1.42, -0.09),
    "neck01": (0, 1.635, -0.06),
}
TIP = {"finger3-3.L": (0.462, 0.858, 0.115), "finger1-3.L": (0.505, 0.945, 0.09), "finger5-3.L": (0.392, 0.878, 0.10)}


def solve(f, x, res, it=12, lam=1e-3, verb=""):
    r = res(x)
    c = (r**2).sum()
    for k in range(it):
        Jm = np.zeros((len(r), len(x)))
        for i in range(len(x)):
            y = x.copy()
            y[i] += 1e-4
            Jm[:, i] = (res(y) - r) / 1e-4
        while True:
            H = Jm.T @ Jm
            dx = -np.linalg.solve(H + lam * np.diag(np.diag(H) + 1e-6), Jm.T @ r)
            y = x + dx
            r2 = res(y)
            c2 = (r2**2).sum()
            if c2 < c:
                break
            lam *= 5
            if lam > 1e6:
                return x
        x = y
        done = (c - c2) < 1e-5 * c
        r = r2
        c = c2
        lam = max(lam / 4, 1e-7)
        if done:
            break
    print(verb, "cost", round(c, 5), "iterations", k + 1)
    return x


def main():
    t0 = time.time()
    V0 = mh.body("male", muscle=1, weight=0.5, height=0.6, prop=1) * 0.1
    V0[:, 1] -= V0[U, 1].min()
    f = Fit(V0)
    J0 = f.J
    li = [IDX[k] for k in LM]
    lt = np.array(list(LM.values()))
    ti = [IDX[k] for k in TIP]
    tt = np.array(list(TIP.values()))
    hv = np.array([302, 733, 881])
    ht = np.array([(0, 1.822, 0.133), (0, 1.752, 0.103), (0, 1.988, 0.0)])
    reg = np.array(
        [
            {
                "trans": 0.3,
                "scale": 1,
                "pelvis": 4,
                "pw": 1.0,
                "sp5": 2,
                "sp3": 1.5,
                "sp2": 1.5,
                "sp1": 1.5,
                "tw": 1.0,
                "nk": 0.5,
                "nks": 1,
                "hd": 0.5,
                "hds": 1,
                "clav": 0.3,
                "clavs": 1,
                "ua": 0.08,
                "uas": 1,
                "fa": 0.08,
                "fat": 0.08,
                "fas": 1,
                "wr": 0.15,
                "hands": 1,
                "ul": 0.1,
                "uls": 1,
                "ll": 0.15,
                "lls": 1,
                "ft": 0.15,
                "fts": 1,
            }[k]
            for k, _ in f.keys
        ]
    )

    def rj(x, w=20.0):
        G, P, A = f.pose(x)
        tips = P[ti] + np.einsum("nab,nb->na", A[ti], f.T[ti] - f.J[ti])
        hd = f.verts(x, hv)[0]
        return np.concatenate(
            [((P[li] - lt) * w).ravel(), ((tips - tt) * w).ravel(), ((hd - ht) * w * 1.5).ravel(), x * reg * 0.6]
        )

    x = solve(f, f.x0.copy(), rj, 40, verb="joints")
    G, P, A = f.pose(x)
    print(
        "joint errors mm",
        {k: int(np.linalg.norm(P[IDX[k]] - np.array(v)) * 1000) for k, v in LM.items()},
        round(time.time() - t0, 1),
    )
    e = np.load("env.npz")
    EV, EN = e["V"].astype(float), e["N"].astype(float)
    ok = EV[:, 1] < 1.70
    EV, EN = EV[ok][::3], EN[ok][::3]
    LN = 0.05
    tree = cKDTree(np.concatenate([EV, EN * LN], 1))
    T3 = mh.tris(BF)
    ex = W[:, [IDX[n] for n in NAMES if n.startswith(("finger", "head", "neck03", "toe"))]].sum(1)
    cand = U[(ex[U] < 0.3) & (V0[U, 0] >= -1e-6)]
    rng = np.random.default_rng(0)
    sel = np.sort(rng.choice(cand, min(2600, len(cand)), False))
    for rd in range(6):
        full, _, _, _ = f.verts(x, np.arange(len(V0)))
        N = mh.normals(full, T3)[sel]
        p = full[sel]
        d, i = tree.query(np.concatenate([p, N * LN], 1))
        q, nq = EV[i], EN[i]
        dist = np.linalg.norm(p - q, axis=1)
        thr = max(0.012, np.quantile(dist, 0.85))
        w = (1 / (1 + (dist / thr) ** 2)) * (N * nq).sum(1).clip(0, 1)
        k = max(0.12, 0.5 - 0.07 * rd)

        def rs(x):
            v, _, _, _ = f.verts(x, sel)
            e = v - q
            return np.concatenate([(e * nq).sum(1) * w * 1.0, (e * w[:, None] * 0.35).ravel(), rj(x) * k * 0.25])

        x = solve(f, x, rs, 3, verb=f"round {rd} median mm {np.median(dist)*1000:.1f}")
    np.savez("fitpose.npz", x=x)
    G, P, A = f.pose(x)
    full, _, _, _ = f.verts(x, np.arange(len(V0)))
    np.savez("posed.npz", V=full, J=P)
    print({k: round(float(v), 3) for (k, i), v in zip(f.keys, x) if i == 0})
    print(round(time.time() - t0, 1))
    return f, x, full


if __name__ == "__main__":
    f, x, full = main()
    import cv2
    from clay import view

    e = np.load("env.npz")
    T3 = mh.tris(BF)
    N = mh.normals(full, T3)
    rows = []
    VV = np.concatenate([full, e["V"]])
    NN = np.concatenate([N, e["N"]])
    FF = np.concatenate([T3, e["F"] + len(full)])
    C = np.concatenate([np.tile([120.0, 190, 255], (len(T3), 1)), np.tile([210.0, 200, 170], (len(e["F"]), 1))])
    cv2.imwrite(
        "fp.png", np.concatenate([view(VV, NN, FF, y, 400, 900, 0, 1.0, 1.03, C=C) for y in (0, 45, 90, 135, 180)], 1)
    )
