# smooth, rounded form of the sports top: the front of the ribcage as a height field r(angle, height) on a regular grid (independent of the mesh),
# the chest wall is continued smoothly and one soft dome per side is added; nothing of the body's detail shows through the fabric
import numpy as np, scipy.sparse as sp
from scipy.sparse.linalg import spsolve
from scipy.interpolate import LinearNDInterpolator
from scipy.ndimage import gaussian_filter, map_coordinates

DT, DY = np.radians(1.25), 0.0026


def biharm(Z, hole):
    h, w = Z.shape
    n = h * w
    e = np.ones(n)
    D = lambda m: sp.diags([e, -2 * e, e], [-1, 0, 1], (m, m)) if False else None
    ix = np.arange(n).reshape(h, w)
    r = []
    c = []
    v = []
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        a = ix
        yy, xx = np.mgrid[0:h, 0:w]
        y2 = np.clip(yy + dy, 0, h - 1)
        x2 = np.clip(xx + dx, 0, w - 1)
        r += [a.ravel()]
        c += [ix[y2, x2].ravel()]
        v += [np.ones(n)]
    A = sp.csr_matrix((np.concatenate(v), (np.concatenate(r), np.concatenate(c))), (n, n)) - 4 * sp.identity(n)
    B = (A.T @ A).tocsr()
    i = np.where(hole.ravel())[0]
    o = np.where(~hole.ravel())[0]
    X = Z.ravel().copy()
    X[i] = spsolve(B[i][:, i].tocsc(), -(B[i][:, o] @ X[o]))
    return X.reshape(h, w)


def dome(Y, ok, yc=1.150, tc=33.0, h=0.040, Rx=0.076, up=0.092, dn=0.064, p=1.6, zc=-0.005, soft=2.2):
    """Y vertices, ok = torso vertices that may be used; returns the new surface"""
    t = np.arctan2(Y[:, 0], Y[:, 2] - zc)
    r = np.hypot(Y[:, 0], Y[:, 2] - zc)
    sel = ok & (np.abs(t) < np.radians(112)) & (Y[:, 1] > 1.0) & (Y[:, 1] < 1.36)
    T = np.arange(-np.radians(105), np.radians(105) + 1e-6, DT)
    H = np.arange(1.015, 1.345, DY)
    f = LinearNDInterpolator(np.c_[t[sel] * 0.14, Y[sel, 1]], r[sel])
    TT, HH = np.meshgrid(T, H)
    Z = f(np.c_[TT.ravel() * 0.14, HH.ravel()]).reshape(TT.shape)
    bad = np.isnan(Z)
    a = (np.abs(TT) - np.radians(tc)) * 0.145
    b = HH - yc
    q = (a / Rx) ** 2 + (b / np.where(b > 0, up, dn)) ** 2
    hole = (q < 1.08) | (bad)
    Z[bad] = np.nanmean(Z)
    base = biharm(Z, hole)
    g = np.clip(1 - q, 0, 1) ** p
    Z1 = gaussian_filter(base, 3.0) * 1.0
    w0 = np.clip((1.5 - q) / 0.5, 0, 1)
    base = base * (1 - w0) + Z1 * w0
    F = base + h * g
    F = F * (1 - w0) + gaussian_filter(F, soft) * w0
    mid = np.exp(-((TT / np.radians(15)) ** 2)) * np.clip(1 - ((HH - yc) / 0.075) ** 2, 0, 1)
    S = gaussian_filter(F, (1.5, 9))
    F = F + np.maximum(S - F, 0) * mid  # the fabric spans the middle
    W = gaussian_filter(np.clip((1.32 - q) / 0.32, 0, 1), 2.0)
    W = np.maximum(W, mid * 0.9)
    ci = lambda A, o=3: map_coordinates(A, [(Y[:, 1] - H[0]) / DY, (t - T[0]) / DT], order=o, mode="nearest")
    w = np.where(sel, ci(W, 1), 0)
    r2 = r + (ci(F) - r) * w
    X = Y.copy()
    X[:, 0] = np.sin(t) * r2
    X[:, 2] = np.cos(t) * r2 + zc
    X[w <= 0] = Y[w <= 0]
    return X, w


if __name__ == "__main__":
    import cv2
    from shape import *
    from clay import view

    d = np.load("shape_female.npz")
    V = d["V"]
    M = Mesh(V, d["Q"])
    mir_ = np.load("male_rest2.npz")["mirror"]
    C = np.tile([232.0, 232, 232], (len(V), 1))
    C[d["S"] > 0] = (78, 72, 70)
    out = []
    W = d["W"]
    a = g(W, "upperarm", "lowerarm", "wrist", "finger", "metacarpal", "head", "neck")
    ok = a < 0.45
    for P in (dict(), dict(h=0.045, tc=31)):
        Y, _ = dome(V, ok, **P)
        Y = 0.5 * (Y + Y[mir_] * [-1, 1, 1])
        w = np.clip(1.4 * ball(Y, [0, 0.988, 0.11], 0.032), 0, 1)
        Y = Y + (blur(M, Y, 3.5) - Y) * w[:, None]
        N = mh.normals(Y, M.T)
        out.append(
            np.concatenate(
                [
                    view(Y, N, M.T, y, 430, 520, 0, 1.17, 0.21, pitch=p, C=C)
                    for y, p in ((0, 0), (40, 5), (90, 0), (65, -20))
                ],
                1,
            )
        )
        q = (np.abs(Y[:, 0] - 0.085) < 0.006) & (Y[:, 2] > 0.03) & (np.abs(Y[:, 1] - 1.16) < 0.12)
        o = np.argsort(-Y[q, 1])
        print([(round(float(a), 3), round(float(b), 3)) for a, b in Y[q][o][:: max(1, len(o) // 14), 1:]])
    cv2.imwrite("chest.png", np.concatenate(out, 0))
