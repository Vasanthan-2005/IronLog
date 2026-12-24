# detail2.npz -> cleaned sculpt in the atlas pose -> rest pose
import numpy as np, mh, rig, time
from relief import Mesh, clean
from fitpose import Fit, U

t0 = time.time()
d = np.load("detail2.npz")
m = Mesh(d["V"], d["Q"])
V, N, H, free = d["V"], d["N"], d["H"].copy(), d["free"]
W = rig.weights()[U]
q = np.load("wrap0.npz")["q"]
Vx, Q = np.load("wrap0.npz")["X"], q
at = [W]
for _ in range(2):
    Vx, Q, at = mh.subdivide(Vx, Q, at)
W2 = at[0]
W2 /= W2.sum(1, keepdims=True)
# hits that jump against their surroundings are holes or the wrong limb
med = np.where(np.isnan(H), 0, H)
ok = (~np.isnan(H)).astype(float)
a = m.smooth(med * ok, 12) / np.maximum(m.smooth(ok, 12), 1e-3)
H[np.abs(H - a) > 0.0065] = np.nan
h = clean(m, H, free, grooves=0.0045)
h = m.smooth(h, 1)
X = V + N * h[:, None]


def ball(c, r):
    c = np.array(c)
    return np.maximum(np.exp(-((X - c) ** 2).sum(1) / r**2), np.exp(-((X - c * [-1, 1, 1]) ** 2).sum(1) / r**2))


def soften(X, w, k):
    w = np.clip(w, 0, 1)[:, None]
    for _ in range(k):
        X = X + w * 0.6 * ((m.S @ X) - X)
    return X


x = np.load("fitpose.npz")["x"]
V0 = mh.body("male", muscle=1, weight=0.5, height=0.6, prop=1) * 0.1
V0[:, 1] -= V0[U, 1].min()
f = Fit(V0)
G, P, A = f.pose(x)
pit = X[np.load("pit.npy")].mean(0) if False else None
from lms import LM

inv = -np.ones(len(mh.base()[0]), int)
inv[U] = np.arange(len(U))
c = X[inv[LM["pit_l"]]]
print("armpit at", c.round(3), "elbow", P[rig.IDX["lowerarm01.L"]].round(3))
X = soften(X, 1.6 * ball(c, 0.050), 60)
X = soften(X, 1.3 * ball(c + [0.015, -0.035, 0], 0.04), 40)
X = soften(X, 1.2 * ball([0.088, 1.405, 0.13], 0.022), 16)  # end of the lower chest slip
X = soften(X, 1.5 * ball([0, 0.90, 0], 0.05), 60)  # crotch, under the shorts
X = soften(X, 0.8 * ball(P[rig.IDX["lowerarm01.L"]], 0.05), 8)
t = P - np.einsum("jab,jb->ja", A, f.J)
M = np.einsum("vj,jab->vab", W2, A)
T = W2 @ t
rest = np.linalg.solve(M, (X - T)[..., None])[..., 0]
print("det", np.linalg.det(M).min().round(2), np.linalg.det(M).max().round(2))
# left/right equal: average with the mirror image
from scipy.spatial import cKDTree

b2 = V0[U]
Qk = q
for _ in range(2):
    b2, Qk, _a = mh.subdivide(b2, Qk)
dd, mi = cKDTree(b2).query(b2 * [-1, 1, 1])
print("mirror error mm", dd.max() * 1000)
rest = 0.5 * (rest + rest[mi] * [-1, 1, 1])
W2 = 0.5 * (
    W2
    + W2[mi][
        :,
        [rig.IDX[n[:-1] + ("R" if n[-1] == "L" else "L")] if n[-2:] in (".L", ".R") else rig.IDX[n] for n in rig.NAMES],
    ]
)
np.savez(
    "male_rest2.npz", V=rest, B=b2, Q=Q, W=W2.astype(np.float32), J=f.J, mirror=mi, P=d["P"], TI=d["TI"], Xp=X, Np=N
)
print(round(time.time() - t0, 1))
