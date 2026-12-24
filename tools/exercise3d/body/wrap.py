# non-rigid wrap of the posed skeleton body onto the anatomy envelope (level 0)
import numpy as np, time, mh, rig, scipy.sparse as sp
from scipy.sparse.linalg import splu
from scipy.spatial import cKDTree
from rig import IDX, NAMES

t0 = time.time()
B = mh.base()
Q = B[2][B[4] == "body"]
U = np.unique(Q)
inv = -np.ones(len(B[0]), int)
inv[U] = np.arange(len(U))
q = inv[Q]
T = mh.tris(q)
n = len(U)
P0 = np.load("posed.npz")["V"][U]
e = np.load("env.npz")
EV, EN = e["V"].astype(float), e["N"].astype(float)
keep = EV[:, 1] < 1.72
EV, EN = EV[keep], EN[keep]
LN = 0.04
tree = cKDTree(np.concatenate([EV, EN * LN], 1))
W = rig.weights()[U]
g = lambda *p: W[:, [i for i, k in enumerate(NAMES) if k.startswith(p)]].sum(1)
free = np.clip(
    1 - 1.6 * (g("finger", "metacarpal", "wrist") + g("toe", "foot") + g("head", "neck03")), 0, 1
)  # hands, feet and head keep their own shape
E = np.unique(np.sort(np.concatenate([q[:, [0, 1]], q[:, [1, 2]], q[:, [2, 3]], q[:, [3, 0]]]), 1), axis=0)
A = sp.coo_matrix((np.ones(2 * len(E)), (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), shape=(n, n)).tocsr()
deg = np.asarray(A.sum(1)).ravel()
L = sp.identity(n) - sp.diags(1 / deg) @ A
L3 = sp.kron(L, sp.identity(3)).tocsc()
K = (L3.T @ L3).tocsc()
X = P0.copy()
for it, lam in enumerate([60, 30, 15, 8, 4, 2, 1.2, 0.8, 0.5, 0.5]):
    N = mh.normals(X, T)
    d, i = tree.query(np.concatenate([X, N * LN], 1))
    c, nc = EV[i], EN[i]
    dist = np.linalg.norm(X - c, axis=1)
    w = free * np.clip((N * nc).sum(1), 0, 1) ** 2 * np.exp(-((dist / (0.05 if it < 4 else 0.035)) ** 2))
    # point-to-plane plus a little pull to the point itself; unknown: displacement from the posed body
    J = sp.csr_matrix((nc.ravel(), (np.repeat(np.arange(n), 3), np.arange(3 * n))), shape=(n, 3 * n))
    H = (J.T @ sp.diags(w) @ J + sp.diags(np.repeat(w * 0.08 + 2e-3, 3)) + lam * K).tocsc()
    b = J.T @ (w * ((c - P0) * nc).sum(1)) + np.repeat(w * 0.08, 3) * (c - P0).ravel()
    D = splu(H).solve(b).reshape(-1, 3)
    X = P0 + D
    print(
        it,
        lam,
        "median mm %.2f  95%% %.1f" % (np.median(dist[free > 0.9]) * 1000, np.quantile(dist[free > 0.9], 0.95) * 1000),
        round(time.time() - t0, 1),
        flush=True,
    )
np.savez("wrap0.npz", X=X, P0=P0, U=U, q=q, free=free)
import cv2
from clay import view

N = mh.normals(X, T)
cv2.imwrite("wr.png", np.concatenate([view(X, N, T, y, 400, 900, 0, 1.0, 1.03) for y in (0, 45, 90, 135, 180)], 1))
