# clean height field -> relief on the wrapped body
import numpy as np, time, mh
from scipy import sparse as sp


def graph(Q, n):
    E = np.unique(np.sort(np.concatenate([Q[:, [0, 1]], Q[:, [1, 2]], Q[:, [2, 3]], Q[:, [3, 0]]]), 1), axis=0)
    A = sp.coo_matrix((np.ones(2 * len(E)), (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), shape=(n, n)).tocsr()
    return A, E


class Mesh:
    def __init__(s, V, Q):
        s.V = V
        s.Q = Q
        s.T = mh.tris(Q)
        s.A, s.E = graph(Q, len(V))
        s.S = sp.diags(1 / np.asarray(s.A.sum(1)).ravel()) @ s.A

    def smooth(s, a, k, t=0.5):
        for _ in range(k):
            a = (1 - t) * a + t * (s.S @ a)
        return a

    def nmax(s, a):
        b = a.copy()
        np.maximum.at(b, s.E[:, 0], a[s.E[:, 1]])
        np.maximum.at(b, s.E[:, 1], a[s.E[:, 0]])
        return b

    def nmin(s, a):
        return -s.nmax(-a)


def clean(m, H, free, grooves=0.0035, lo=-0.012, hi=0.014):
    bad = np.isnan(H)
    h = np.where(bad, 0, H)
    w = (~bad).astype(float)
    # fill the places without anatomy from their surroundings
    f = h.copy()
    a = w.copy()
    for _ in range(60):
        f = np.where(bad, m.S @ (f * a) / np.maximum(m.S @ a, 1e-9), f)
        a = np.where(bad, np.minimum(1, (m.S @ a > 0).astype(float)), a)
    h = np.clip(f, lo, hi)
    c = h.copy()  # closing: how high the surface would be without the narrow grooves
    for _ in range(5):
        c = m.nmax(c)
    for _ in range(5):
        c = m.nmin(c)
    c = m.smooth(c, 3)
    h = np.maximum(h, c - grooves)
    return h * free


if __name__ == "__main__":
    import cv2
    from clay import view

    t0 = time.time()
    d = np.load("detail2.npz")
    m = Mesh(d["V"], d["Q"])
    h = clean(m, d["H"], d["free"])
    h = m.smooth(h, 1)
    V = d["V"] + d["N"] * h[:, None]
    N = mh.normals(V, m.T)
    np.savez("sculpt0.npz", V=V, N=N, h=h)
    print(round(time.time() - t0, 1), "relief mm", np.quantile(h * 1000, [0.01, 0.1, 0.5, 0.9, 0.99]).round(1))
    cv2.imwrite(
        "r_t.png", np.concatenate([view(V, N, m.T, y, 520, 620, 0, 1.36, 0.36) for y in (0, 45, 90, 135, 180)], 1)
    )
    cv2.imwrite(
        "r_l.png", np.concatenate([view(V, N, m.T, y, 420, 620, 0, 0.52, 0.54) for y in (0, 45, 90, 135, 180)], 1)
    )
    print(round(time.time() - t0, 1))
