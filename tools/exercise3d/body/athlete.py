# render mesh of an athlete: adaptive detail, triangles cut along muscle and clothing borders, skeleton weights
import numpy as np, json, sys, time, mh, rig, attrs
from fitpose import U
from lab0 import KEYS
from shape import HEM, THICK

B0 = mh.base()
BM = B0[4] == "body"
INV = -np.ones(len(B0[0]), int)
INV[U] = np.arange(len(U))
q0 = INV[B0[2][BM]]
MATS = ["muscle_mat_" + k for k in KEYS] + ["body_mat_base"] + ["cloth_mat_" + k for k in KEYS] + ["cloth_mat_base"]


def tri_list(quv, lev, V):
    """triangles over the fine vertex numbering. lev 1 = quads split in four, 0 = as they are (fans where the neighbour is finer)"""
    nq = len(q0)
    n0 = len(U)
    E = np.stack([q0, np.roll(q0, -1, 1)], 2).reshape(-1, 2)
    u, inv = np.unique(np.sort(E, 1), axis=0, return_inverse=True)
    eid = inv.reshape(nq, 4)
    ev = n0 + eid
    cv = n0 + len(u) + np.arange(nq)
    muv = (quv + np.roll(quv, -1, 1)) / 2
    cuv = quv.mean(1)
    fine = np.zeros(len(u), bool)
    fine[eid[lev == 1].ravel()] = True
    T, X, Pa = [], [], []

    def quad(i, uv, own):
        d = np.linalg.norm(V[i[:, 0]] - V[i[:, 2]], axis=1) <= np.linalg.norm(V[i[:, 1]] - V[i[:, 3]], axis=1)
        for s, (a, b) in ((d, ((0, 1, 2), (0, 2, 3))), (~d, ((0, 1, 3), (1, 2, 3)))):
            for t in (a, b):
                T.append(i[s][:, t])
                X.append(uv[s][:, t])
                Pa.append(own[s])

    a = np.where(lev == 1)[0]
    for k in range(4):
        j = (k - 1) % 4
        quad(
            np.stack([q0[a, k], ev[a, k], cv[a], ev[a, j]], 1),
            np.stack([quv[a, k], muv[a, k], cuv[a], muv[a, j]], 1),
            a,
        )
    nf = fine[eid].sum(1)
    b = np.where((lev == 0) & (nf == 0))[0]
    quad(q0[b], quv[b], b)
    for n in np.where((lev == 0) & (nf > 0))[0]:
        ring = []
        ruv = []
        for k in range(4):
            ring.append(q0[n, k])
            ruv.append(quv[n, k])
            if fine[eid[n, k]]:
                ring.append(ev[n, k])
                ruv.append(muv[n, k])
        m = len(ring)
        T.append(np.array([[cv[n], ring[i], ring[(i + 1) % m]] for i in range(m)]))
        X.append(np.array([[cuv[n], ruv[i], ruv[(i + 1) % m]] for i in range(m)]))
        Pa.append(np.full(m, n))
    return np.concatenate(T), np.concatenate(X), np.concatenate(Pa)


class Cut:
    def __init__(s, T, G, A):
        s.T = T
        s.G = G
        s.A = A  # triangles over wedges, geometric id per wedge, attributes per wedge

    def split(s, f, tie=None, eps=0.12):
        """cut all triangles along f=0 (f per wedge). near misses move the border to the vertex"""
        f = f.copy()
        f[np.abs(f) < 1e-7] = 0
        for _ in range(2):
            E = np.concatenate([s.T[:, [0, 1]], s.T[:, [1, 2]], s.T[:, [2, 0]]])
            a, b = E.T
            c = f[a] * f[b] < 0
            a, b = a[c], b[c]
            t = f[a] / (f[a] - f[b])
            hit = np.zeros(s.G.max() + 1, bool)
            hit[s.G[a[t < eps]]] = True
            hit[s.G[b[t > 1 - eps]]] = True
            z = hit[s.G]
            if tie is not None:
                tie(z)
            f[z] = 0
        T = s.T
        ft = f[T]
        sg = np.sign(ft)
        cross = [(sg[:, k] * sg[:, (k + 1) % 3] < 0) for k in range(3)]
        nc = sum(c.astype(int) for c in cross)
        keep = nc == 0
        E = np.concatenate([T[cross[k]][:, [k, (k + 1) % 3]] for k in range(3)])
        if not len(E):
            return f
        Es = np.sort(E, 1)
        u, inv = np.unique(Es, axis=0, return_inverse=True)
        t = f[u[:, 0]] / (f[u[:, 0]] - f[u[:, 1]])
        n = len(s.G)
        s.A = {
            k: np.concatenate([a, (a[u[:, 0]].T * (1 - t) + a[u[:, 1]].T * t).T.astype(a.dtype)])
            for k, a in s.A.items()
        }
        gk = np.sort(s.G[u], 1)
        gu, gi = np.unique(gk, axis=0, return_inverse=True)
        s.G = np.concatenate([s.G, s.G.max() + 1 + gi.ravel()])
        f = np.concatenate([f, np.zeros(len(u))])
        look = {(int(a), int(b)): n + i for i, (a, b) in enumerate(u)}
        mid = lambda a, b: np.array([look[(min(x, y), max(x, y))] for x, y in zip(a.tolist(), b.tolist())], int)
        out = [T[keep]]
        one = nc == 1
        for k in range(3):
            m = one & cross[k]
            if m.any():
                a, b, c = T[m][:, k], T[m][:, (k + 1) % 3], T[m][:, (k + 2) % 3]
                p = mid(a, b)
                out += [np.stack([a, p, c], 1), np.stack([p, b, c], 1)]
        two = nc == 2
        for k in range(3):  # vertex k alone on its side
            m = two & cross[k] & cross[(k + 2) % 3]
            if m.any():
                a, b, c = T[m][:, k], T[m][:, (k + 1) % 3], T[m][:, (k + 2) % 3]
                p, q = mid(a, b), mid(a, c)
                out += [np.stack([a, p, q], 1), np.stack([p, b, c], 1), np.stack([p, c, q], 1)]
        s.T = np.concatenate(out)
        return f


def build(g, fine=False, log=print):
    """fine: the dense mesh of the still anatomy view instead of the lighter one that moves"""
    d = np.load(f"shape_{g}.npz")
    V, N, W, J, S = d["V"], d["N"], d["W"], d["J"], d["S"]
    F = attrs.load(g)
    z = np.load("uv.npz")
    quv, part = z["quv"].copy(), z["part"]
    none = np.isnan(quv[:, 0, 0])
    quv[none] = np.load("dark.npy") if not np.isnan(quv).all() else 0
    lev = np.ones(len(part), int) if fine else np.isin(part, (0, 1, 2)).astype(int)
    T, X, Pa = tri_list(quv, lev, V)
    key = np.c_[T.ravel(), np.round(X.reshape(-1, 2) * 65536).astype(int)]
    u, i, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    v = u[:, 0]
    uv = X.reshape(-1, 2)[i]
    lab = np.concatenate([F[:, 1:27], (F[:, 0] + F[:, 27] + F[:, 28] + F[:, 29])[:, None]], 1)
    A = dict(V=V[v], N=N[v], W=W[v], S=S[v][:, None], L=lab[v], uv=uv)
    c = Cut(inv.reshape(-1, 3), v.copy(), A)
    n0 = len(c.T)
    f = c.split(c.A["S"][:, 0])
    c.A["S"][:, 0] = np.where(f == 0, 0, c.A["S"][:, 0])
    f = c.split(c.A["S"][:, 0] - HEM, eps=0.05)
    c.A["S"][:, 0] = np.where(f == 0, HEM, c.A["S"][:, 0])
    n1 = len(c.T)
    for k in range(27):
        L = c.A["L"]
        o = L.copy()
        o[:, k] = -1
        m = o.max(1)
        f = L[:, k] - m
        if (f > 0).sum() == 0:
            continue

        def tie(z, L=L, m=m, k=k):
            L[z, k] = m[z]

        c.split(f, tie)
    A = c.A
    S = A["S"][:, 0]
    T = c.T
    a = A["V"][T]
    ar = np.linalg.norm(np.cross(a[:, 1] - a[:, 0], a[:, 2] - a[:, 0]), axis=1)
    T = T[ar > 1e-10]
    cl = S[T].mean(1) > 1e-6
    lb = A["L"][T].mean(1).argmax(1)
    if g == "female":
        lb = np.where(
            cl
            & (A["V"][T][:, :, 1].mean(1) < 1.02)
            & ~np.isin(lb, [KEYS.index(k) for k in ("gluteus_maximus", "gluteus_medius")]),
            26,
            lb,
        )  # only the glutes colour her shorts
    mat = lb + 27 * cl
    P = A["V"] + A["N"] * (THICK * np.clip(S / HEM, 0, 1))[:, None]
    # crisp hem: fabric and skin get their own normals next to the border
    key = c.G[T] * 2 + cl[:, None]
    uu, ii = np.unique(key, return_inverse=True)
    ii = ii.reshape(-1, 3)
    fn = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
    Ng = np.zeros((len(uu), 3))
    [np.add.at(Ng, ii[:, k], fn) for k in range(3)]
    Ng /= np.maximum(1e-12, np.linalg.norm(Ng, axis=1, keepdims=True))
    wk = T * 2 + cl[:, None]
    wu, wi = np.unique(wk, return_inverse=True)
    T2 = wi.reshape(-1, 3)
    w = wu // 2
    gi = np.zeros(len(wu), int)
    gi[T2.ravel()] = ii.ravel()
    near = np.abs(S[w]) < 0.0065
    NN = np.where(near[:, None], Ng[gi], A["N"][w])
    NN /= np.linalg.norm(NN, axis=1, keepdims=True)
    log(g, "triangles", n0, "->", n1, "->", len(T2), "vertices", len(w))
    return dict(P=P[w], N=NN, uv=A["uv"][w], W=A["W"][w], S=S[w], G=c.G[w], T=T2, mat=mat, J=J)


if __name__ == "__main__":
    import cv2
    from clay import view
    from lab0 import COL

    t0 = time.time()
    occ = cv2.imread("pack.png", 0) // 255
    dt = cv2.distanceTransform(1 - occ, cv2.DIST_L2, 5)
    y, x = np.unravel_index(dt.argmax(), dt.shape)
    np.save("dark.npy", np.array([x + 0.5, y + 0.5]) / occ.shape[0])
    print("dark spot", x, y, dt.max())
    out = []
    for g in sys.argv[1:] or ("male", "female"):
        m = build(g)
        np.savez(f"ath_{g}.npz", **m)
        C = COL[np.r_[1:27, 0]][m["mat"] % 27]
        C = np.where((m["mat"] >= 27)[:, None], C * 0.45, C)
        h = m["P"][:, 1].max()
        out.append(
            np.concatenate(
                [
                    view(m["P"], m["N"], m["T"], y, 620, 620, cx, cy * h, 0.24 * h / 1.8, C=C)
                    for y, cx, cy in ((20, 0.05, 0.78), (170, -0.03, 0.74), (15, 0.05, 0.48))
                ],
                1,
            )
        )
        print(round(time.time() - t0, 1))
    cv2.imwrite("ath.png", np.concatenate(out, 0))
