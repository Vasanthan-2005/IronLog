# female athlete: her own body shape + muscle definition measured on the sculpted anatomy (same topology, local frames)
import numpy as np, mh, rig, cv2, time
from relief import Mesh
from rig import NAMES, IDX
import scipy.sparse as sp
from scipy.sparse.linalg import cg

t0 = time.time()
log = lambda *a: print(round(time.time() - t0, 1), *a, flush=True)
B = mh.base()
BF = B[2][B[4] == "body"]
U = np.unique(BF)
inv = -np.ones(len(B[0]), int)
inv[U] = np.arange(len(U))
q = inv[BF]


def level2(V):
    V = V[U]
    Qk = q
    for _ in range(2):
        V, Qk, _ = mh.subdivide(V, Qk)
    return V


def blur(M, a, r):  # implicit smoothing with a radius of r edges (edge about 4 mm)
    n = len(a)
    dg = np.asarray(M.A.sum(1)).ravel()
    L = sp.diags(dg) - M.A
    K = (sp.diags(dg) + r * r * L).tocsr()
    P = sp.diags(1 / K.diagonal())
    out = np.zeros_like(a)
    for _ in range(2):
        for c in range(a.shape[1]):
            out[:, c], _i = cg(K, dg * a[:, c], x0=a[:, c], rtol=1e-4, maxiter=300, M=P)
        a = out.copy()
    return out


def frames(M, V):
    N = mh.normals(V, M.T)
    a = np.zeros(len(V), int)
    e = M.E
    a[e[:, 0]] = e[:, 1]
    a[e[:, 1]] = e[:, 0]
    t = V[a] - V
    t -= N * (t * N).sum(1, keepdims=True)
    t /= np.maximum(1e-12, np.linalg.norm(t, axis=1, keepdims=True))
    return np.stack([t, np.cross(N, t), N], 2)


def female(**kw):
    a = dict(gender="female", muscle=0.70, weight=0.42, height=0.5, prop=0.9, cup=0.55, firm=0.6)
    a.update(kw)
    V = mh.body(**a) * 0.1
    V[:, 1] -= V[U, 1].min()
    return V


def g(W, *p):
    return W[:, [i for i, k in enumerate(NAMES) if k.startswith(p)]].sum(1)


if __name__ == "__main__":
    m = np.load("male_rest2.npz")
    Q = m["Q"]
    W = m["W"]
    V0 = mh.body("male", muscle=1, weight=0.5, height=0.6, prop=1) * 0.1
    V0[:, 1] -= V0[U, 1].min()
    R = level2(V0)
    M = Mesh(R, Q)
    fr = frames(M, blur(M, R, 4))
    D = np.einsum("vab,va->vb", fr, m["V"] - R)
    log("difference mm", np.quantile(np.linalg.norm(D, axis=1) * 1000, [0.5, 0.9, 0.99]).round(1))
    for r in (10,):
        d = D - blur(M, D, r)
        log("detail r", r, "mm", np.quantile(np.linalg.norm(d, axis=1) * 1000, [0.5, 0.9, 0.99]).round(1))
    np.savez("male_detail.npz", d=d, D=D)
