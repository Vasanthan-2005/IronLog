# automatic checks: python check.py module[,module] [ids…]  -> one line per problem
import sys, importlib, numpy as np
import pv
from moves import MOVES, solve, samples
from gym import GYM
from human import *
from rig import NAMES

JN = NAMES + ["pony1", "pony2"]
HAND = [i for i, n in enumerate(JN) if n.startswith(("wrist", "finger", "metacarpal"))]


def convex(v, t):
    n = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    l = np.linalg.norm(n, axis=1)
    k = l > 1e-10
    n = n[k] / l[k][:, None]
    d = (n * v[t[k][:, 0]]).sum(1)
    u = np.unique(np.round(np.c_[n, d], 4), axis=0)
    return (u[:, :3], u[:, 3]) if (v @ u[:, :3].T - u[:, 3]).max() < 0.004 else None


CV = {}


def planes(n):
    if n not in CV:
        CV[n] = [(convex(v, t), m, v.min(0), v.max(0)) for v, nn, t, m in GYM[n][0].p]
    return CV[n]


SUB = {}


def skin_(g, b, G, P):
    if g not in SUB:
        me = pv.mesh(g)
        i = np.arange(0, len(me["P"]), 5)
        SUB[g] = (i, me["ji"][i, me["jw"][i].argmax(1)], me["P"][i] + [0, b.sole, 0], me["ji"][i], me["jw"][i])
    i, _, p, ji, jw = SUB[g]
    t = P - np.einsum("jab,jb->ja", G, b.J)
    V = np.zeros_like(p)
    for k in range(4):
        j = ji[:, k]
        V += jw[:, k : k + 1] * (np.einsum("vab,vb->va", G[j], p) + t[j])
    return V


def check(m, g):
    b = pv.body(g)
    out = []
    prev = None
    S = samples(m)
    worst = {}
    note = lambda k, v, s, t: worst.__setitem__(k, (v, s, t)) if k not in worst or v > worst[k][0] else None
    for s in S:
        o, pr = solve(m, b, s)
        G, P = b.fk(o)
        if o["err"] > 0.004:
            note("reach", o["err"] * 1000, s, "target out of reach by %.0f mm")
        for q in "LR":
            if o["kflex" + q] > 152:
                note("knee" + q, o["kflex" + q], s, "knee bent %.0f deg")
            u = o["elbow" + q] - o["shoulder" + q]
            f = o["wrist" + q] - o["elbow" + q]
            e = np.degrees(np.arccos(np.clip(nrm(u) @ nrm(f), -1, 1)))
            if e > 150:
                note("elbow" + q, e, s, "elbow bent %.0f deg")
            Q = G[JN.index("lowerarm02." + q)].T @ G[JN.index("wrist." + q)]
            w = np.degrees(np.linalg.norm(rvec(Q)))
            if w > 85:
                note("wrist" + q, w, s, "wrist turned/bent %.0f deg")
        if prev is not None:
            a = [np.degrees(np.arccos(np.clip((np.trace(G[i].T @ prev[0][i]) - 1) / 2, -1, 1))) for i in range(len(G))]
            i = int(np.argmax(a))
            lim = 34 if m.cyc == 0 else 60
            if a[i] > lim:
                note("jump", a[i], s, "joint " + JN[i] + " turns %.0f deg between two samples (flip?)")
        prev = (G, P)
        V = skin_(g, b, G, P)
        y = V[:, 1]
        k = int(y.argmin())
        if y[k] < -0.012:
            note("floor", -y[k] * 1000, s, "body " + JN[SUB[g][1][k]] + " %.0f mm below the floor")
        dom = SUB[g][1]
        sub = np.where(~np.isin(dom, HAND))[0]
        X = V[sub]
        for nme, (p, R, sc) in pr.items():
            n = nme.split("#")[0]
            if n in ("cable", "strut", "water", "mat") or n.startswith(("soft", "skate")):  # a skate is worn
                continue
            L = ((X - p) @ R) / np.array(sc)
            lo, hi = GYM[n][0].box()
            c = ((L > lo) & (L < hi)).all(1)
            if not c.any():
                continue
            L = L[c]
            ii = sub[c]
            for cv, mt, a0, a1 in planes(n):
                if cv is None:
                    continue
                w = ((L > a0) & (L < a1)).all(1)
                if not w.any():
                    continue
                q = np.where(w)[0]
                d = (L[q] @ cv[0].T - cv[1]).max(1)
                j = int(d.argmin())
                jj = q[j]
                lim = 0.034 if mt in ("pad", "mat") else 0.012
                if d[j] < -lim:
                    note("hit" + n + mt, -d[j] * 1000, s, "body " + JN[dom[ii[jj]]] + f" is %.0f mm inside {n} ({mt})")
    if m.cyc:
        a, _ = solve(m, b, 0.0)
        c, _ = solve(m, b, 0.99999)
        Ga, Pa = b.fk(a)
        Gc, Pc = b.fk(c)
        e = np.abs(Pa - Pc).max()
        if e > 0.004:
            out.append(f"loop does not close: {e*1000:.0f} mm")
    return out + [(t % v if "%" in t else t) + f" at s={s:.2f}" for v, s, t in worst.values()]


if __name__ == "__main__":
    [importlib.import_module(x) for x in sys.argv[1].split(",")]
    ids = [int(x) if x.isdigit() else x for x in sys.argv[2:]] or sorted(MOVES, key=str)
    bad = 0
    for i in ids:
        for g in ("male", "female"):
            try:
                r = check(MOVES[i], g)
            except Exception as e:
                r = [f"ERROR {type(e).__name__}: {e}"]
            for x in r:
                bad += 1
                print(i, MOVES[i].name, g, "|", x, flush=True)
    print(len(ids), "checked,", bad, "notes")
