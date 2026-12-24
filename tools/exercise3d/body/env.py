# outer envelope of the anatomy atlas: closed surface for the fit
import numpy as np, time
from numba import njit
from scipy import ndimage as ni
from skimage.measure import marching_cubes
from geom import vnormals
import json
from geom import D

meta = json.load(open(D + "dec/male.json"))
t0 = time.time()
d = np.load("za.npz")
V, F, pid = d["V"].astype(np.float64), d["F"], d["pid"]
keep = ~np.array(["shorts" in str(k["mat"]) for k in meta])[pid]
F = F[keep]
h = 0.0036
o = V.min(0) - 0.05
n = np.ceil((V.max(0) + 0.05 - o) / h).astype(int)
print("grid", n)


@njit(cache=True)
def splat(V, F, o, h, n):
    g = np.zeros((n[0], n[1], n[2]), np.uint8)
    for t in range(F.shape[0]):
        a, b, c = V[F[t, 0]], V[F[t, 1]], V[F[t, 2]]
        e = max(np.abs(b - a).max(), np.abs(c - a).max(), np.abs(c - b).max())
        k = int(e / (h * 0.5)) + 1
        for i in range(k + 1):
            for j in range(k + 1 - i):
                u = i / k
                v = j / k
                p = (a + (b - a) * u + (c - a) * v - o) / h
                g[int(p[0] + 0.5), int(p[1] + 0.5), int(p[2] + 0.5)] = 1
    return g


g = splat(V, F, o, h, n)
print("splat", round(time.time() - t0, 1))
import json
from geom import D

meta = json.load(open(D + "dec/male.json"))


def ball(r):
    x = np.arange(-r, r + 1)
    return (x[:, None, None] ** 2 + x[None, :, None] ** 2 + x[None, None, :] ** 2) <= r * r + 0.5


def solid(g, r):  # close gaps up to 2r voxels, fill the inside
    dt = ni.distance_transform_edt(g == 0).astype(np.float32)
    big = dt <= r
    out = ni.label(~big)[0]
    out = out == out[0, 0, 0]
    dt2 = ni.distance_transform_edt(~out).astype(np.float32)
    return dt2 > r  # erode back


s = solid(g, 5)
print("solid", s.sum() * h**3, "m3", round(time.time() - t0, 1))
f = ni.gaussian_filter(s.astype(np.float32), 1.0)
P, T, _, _ = marching_cubes(f, 0.5)
P = P * h + o
T = T[:, ::-1]
N = vnormals(P, T)
lb = ni.label(s)[1]
print("pieces", lb, len(P), len(T))
c = P.mean(0)
print("outward", ((P - c) * N).sum(1).mean())
np.savez("env.npz", V=P.astype(np.float32), F=T.astype(np.int32), N=N, h=h, o=o)
print(round(time.time() - t0, 1))
