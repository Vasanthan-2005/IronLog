# muscle relief of the atlas, measured from the wrapped body along its normals (two subdivision levels)
import numpy as np, time, json, mh, trimesh
from trimesh.ray.ray_pyembree import RayMeshIntersector
from geom import D
from scipy import sparse as sp

t0 = time.time()
d = np.load("wrap0.npz")
X, q = d["X"], d["q"]
ids = np.eye(1)  # level 0
lev = [(X, q)]
V, Q = X, q
at = [d["free"]]
for k in range(2):
    V, Q, at = mh.subdivide(V, Q, at)
    lev.append((V, Q))
T = mh.tris(Q)
N = mh.normals(V, T)
print("level 2", len(V), len(T), round(time.time() - t0, 1))


def adj(Q, n):
    E = np.unique(np.sort(np.concatenate([Q[:, [0, 1]], Q[:, [1, 2]], Q[:, [2, 3]], Q[:, [3, 0]]]), 1), axis=0)
    return sp.coo_matrix(
        (np.ones(2 * len(E)), (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), shape=(n, n)
    ).tocsr()


A = adj(Q, len(V))
dg = np.asarray(A.sum(1)).ravel()
S = sp.diags(1 / dg) @ A


def smooth(a, k, m=None):
    for _ in range(k):
        a = 0.5 * a + 0.5 * (S @ a)
    return a


Ns = smooth(N, 12)
Ns /= np.linalg.norm(Ns, axis=1, keepdims=True)
meta = json.load(open(D + "dec/male.json"))
z = np.load("za.npz")
keep = ~np.array(["shorts" in str(k["mat"]) for k in meta])[z["pid"]]
F = z["F"][keep]
pid = z["pid"][keep]
M = trimesh.Trimesh(z["V"].astype(float), F, process=False)
fn = np.cross(M.vertices[F[:, 1]] - M.vertices[F[:, 0]], M.vertices[F[:, 2]] - M.vertices[F[:, 0]])
fn /= np.maximum(1e-12, np.linalg.norm(fn, axis=1, keepdims=True))
R = RayMeshIntersector(M)
print("bvh", round(time.time() - t0, 1))
UP = 0.022
DN = 0.03
o = V + Ns * UP
loc, ri, ti = R.intersects_location(o, -Ns, multiple_hits=True)
h = UP - ((o[ri] - loc) * Ns[ri]).sum(1)
face = (fn[ti] * Ns[ri]).sum(1)
ok = (h > -DN) & (face > 0.05)
loc, ri, ti, h, face = loc[ok], ri[ok], ti[ok], h[ok], face[ok]
print("hits", len(ri), round(time.time() - t0, 1))
od = np.lexsort((-h, ri))
ri, ti, h, loc = ri[od], ti[od], h[od], loc[od]
first = np.r_[True, ri[1:] != ri[:-1]]
H = np.full(len(V), np.nan)
P = np.full(len(V), -1)
H[ri[first]] = h[first]
P[ri[first]] = pid[ti[first]]
TI = np.full(len(V), -1)
TI[ri[first]] = ti[first]
print("no hit", np.isnan(H).mean().round(3))
np.savez("detail2.npz", V=V, Q=Q, N=Ns, H=H, P=P, TI=TI, free=at[0])
print(round(time.time() - t0, 1))
