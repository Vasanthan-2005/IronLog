# texture layout for one body half (the other half uses the mirrored layout): low-distortion charts, packed into a square
import sys, numpy as np, cv2, time, mh, rig, scipy.sparse as sp
from scipy.sparse.linalg import splu
from fitpose import U
from rig import IDX

cr = lambda a, b: a[..., 0] * b[..., 1] - a[..., 1] * b[..., 0]
TA = float(sys.argv[1]) if len(sys.argv) > 1 else 0.3
t0 = time.time()
B = mh.base()
m = B[4] == "body"
Q, QT = B[2][m], B[3][m]
VT = B[1]
V = mh.body("male", muscle=1, weight=0.5, height=0.6, prop=1) * 0.1
V[:, 1] -= V[U, 1].min()
J, T = rig.heads(V)
W = rig.weights()
g = lambda *p: W[:, [i for i, k in enumerate(rig.NAMES) if k.startswith(p)]].sum(1)
c = V[Q].mean(1)
half = c[:, 0] > 0
uvc = VT[QT].mean(1)
isl = np.zeros(len(Q), int)
from scipy.sparse.csgraph import connected_components

e = np.concatenate([QT[:, [0, 1]], QT[:, [1, 2]], QT[:, [2, 3]]])
n, l = connected_components(sp.coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(len(VT),) * 2), directed=False)
lf = l[QT[:, 0]]


def island(u, v):
    return lf[np.hypot(uvc[:, 0] - u, uvc[:, 1] - v).argmin()]


HEAD, TORSO = island(0.85, 0.48), island(0.38, 0.6)
EYE = (island(0.045, 0.59), island(0.12, 0.59))
MOUTH = island(0.84, 0.08)
print("islands", HEAD, TORSO, EYE, MOUTH)
sh, el = J[IDX["upperarm01.L"]], J[IDX["lowerarm01.L"]]
hp, kn = J[IDX["upperleg01.L"]], J[IDX["lowerleg01.L"]]
ta = ((c - sh) @ (el - sh)) / ((el - sh) @ (el - sh))
tl = ((c - hp) @ (kn - hp)) / ((kn - hp) @ (kn - hp))
armw = g("upperarm", "lowerarm", "wrist", "finger", "metacarpal", "shoulder01")[Q].mean(1)
legw = g("upperleg", "lowerleg", "foot", "toe")[Q].mean(1)
part = np.full(len(Q), -1)
part[lf == TORSO] = 0
part[(lf == TORSO) & (armw > 0.5) & (ta > TA)] = 1
part[(lf == TORSO) & (legw > 0.35) & (tl > 0.24)] = 2
part[lf == HEAD] = 3
hand = (g("wrist", "finger", "metacarpal")[Q].mean(1) > 0.5) & (lf != TORSO)
foot = (g("foot", "toe")[Q].mean(1) > 0.4) & (lf != TORSO) & (lf != HEAD)
part[(part < 0) & hand] = 4
part[(part < 0) & foot] = 5
drop = np.isin(lf, EYE + (MOUTH,))
part[drop] = -1
rest = (part < 0) & ~drop
print("faces per part", [int((part == k).sum()) for k in range(-1, 6)], "unassigned", rest.sum())
for k in np.unique(lf[rest]):
    s = rest & (lf == k)
    part[s] = 4 if c[s][:, 1].mean() > 0.6 else 5
part[~half] = -1


def arap(P, F, uv, it=30):
    """as-rigid-as-possible flattening of triangles F with 3D corners P, start uv"""
    e1 = P[F[:, 1]] - P[F[:, 0]]
    e2 = P[F[:, 2]] - P[F[:, 0]]
    l1 = np.linalg.norm(e1, axis=1)
    x = e1 / l1[:, None]
    nn = np.cross(e1, e2)
    ar = np.linalg.norm(nn, axis=1)
    nn /= np.maximum(ar, 1e-15)[:, None]
    y = np.cross(nn, x)
    X = np.zeros((len(F), 3, 2))
    X[:, 1, 0] = l1
    X[:, 2, 0] = (e2 * x).sum(1)
    X[:, 2, 1] = (e2 * y).sum(1)
    nV = uv.shape[0]
    cot = np.zeros((len(F), 3))
    for k in range(3):
        a = X[:, (k + 1) % 3] - X[:, k]
        b = X[:, (k + 2) % 3] - X[:, k]
        cot[:, k] = (a * b).sum(1) / np.maximum(1e-12, np.abs(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]))
    cot = np.clip(cot, 0.02, 20)
    I = []
    K = []
    D = []
    for k in range(3):
        i, j = F[:, (k + 1) % 3], F[:, (k + 2) % 3]
        w = cot[:, k]
        I += [i, j, i, j]
        K += [i, j, j, i]
        D += [w, w, -w, -w]
    L = (
        sp.coo_matrix((np.concatenate(D), (np.concatenate(I), np.concatenate(K))), shape=(nV, nV)).tocsc()
        + sp.identity(nV) * 1e-7
    )
    lu = splu(L.tocsc())
    s = np.sqrt(
        ar.sum() / 2 / np.maximum(1e-12, np.abs(cr(uv[F[:, 1]] - uv[F[:, 0]], uv[F[:, 2]] - uv[F[:, 0]])).sum() / 2)
    )
    uv = uv * s
    if cr(uv[F[:, 1]] - uv[F[:, 0]], uv[F[:, 2]] - uv[F[:, 0]]).sum() < 0:
        uv = uv * [-1, 1]
    for _ in range(it):
        S = np.zeros((len(F), 2, 2))
        for k in range(3):
            i, j = (k + 1) % 3, (k + 2) % 3
            S += cot[:, k, None, None] * np.einsum("ta,tb->tab", uv[F[:, i]] - uv[F[:, j]], X[:, i] - X[:, j])
        a = np.arctan2(S[:, 1, 0] - S[:, 0, 1], S[:, 0, 0] + S[:, 1, 1])
        R = np.stack([np.stack([np.cos(a), -np.sin(a)], 1), np.stack([np.sin(a), np.cos(a)], 1)], 1)
        b = np.zeros((nV, 2))
        for k in range(3):
            i, j = (k + 1) % 3, (k + 2) % 3
            d = cot[:, k, None] * np.einsum("tab,tb->ta", R, X[:, i] - X[:, j])
            np.add.at(b, F[:, i], d)
            np.add.at(b, F[:, j], -d)
        uv = lu.solve(b)
    return uv


charts = []  # per part: faces, corner ids, uv (metres)
for k, (nm, dens) in enumerate(
    [("torso", 1.0), ("arm", 1.0), ("leg", 0.92), ("head", 2.35), ("hand", 1.1), ("foot", 0.85)]
):
    f = np.where(part == k)[0]
    key = QT[f]
    u, inv = np.unique(key, return_inverse=True)
    inv = inv.reshape(-1, 4)
    pos = np.zeros((len(u), 3))
    pos[inv.ravel()] = V[Q[f]].reshape(-1, 3)
    Fq = np.concatenate([inv[:, [0, 1, 2]], inv[:, [0, 2, 3]], inv[:, [0, 1, 3]], inv[:, [1, 2, 3]]])
    uv = VT[u].copy()
    # one piece only
    nc, _l = connected_components(
        sp.coo_matrix(
            (np.ones(len(Fq) * 2), (np.r_[Fq[:, 0], Fq[:, 1]], np.r_[Fq[:, 1], Fq[:, 2]])), shape=(len(u),) * 2
        ),
        directed=False,
    )
    uv = (
        arap(pos, Fq, uv)
        if nm != "head"
        else uv
        * np.sqrt(
            np.linalg.norm(np.cross(pos[Fq[:, 1]] - pos[Fq[:, 0]], pos[Fq[:, 2]] - pos[Fq[:, 0]]), axis=1).sum()
            / np.abs(cr(uv[Fq[:, 1]] - uv[Fq[:, 0]], uv[Fq[:, 2]] - uv[Fq[:, 0]])).sum()
        )
    )
    sg = cr(uv[Fq[:, 1]] - uv[Fq[:, 0]], uv[Fq[:, 2]] - uv[Fq[:, 0]])
    a3 = np.linalg.norm(np.cross(pos[Fq[:, 1]] - pos[Fq[:, 0]], pos[Fq[:, 2]] - pos[Fq[:, 0]]), axis=1)
    r = np.abs(sg) / np.maximum(a3, 1e-12)
    sgn = np.sign(np.median(sg))
    print(
        nm,
        "pieces",
        nc,
        "flipped",
        (sg * sgn < 0).sum(),
        "area ratio 5/50/95%",
        np.quantile(r, [0.05, 0.5, 0.95]).round(2),
        "size",
        (uv.max(0) - uv.min(0)).round(2),
    )
    g = np.zeros((900, 900), np.uint8)
    q_ = uv - uv.min(0)
    q_ = q_ / q_.max() * 890 + 3
    for a in inv:
        t_ = np.zeros_like(g)
        (
            cv2.fillConvexPoly(
                t_, np.round(cv2.convexHull(q_[a].astype(np.float32))[:, 0] * 16).astype(np.int32), 1, cv2.LINE_8, 4
            )
            if False
            else None
        )
    from geom import raster

    T3 = np.concatenate([inv[:, [0, 1, 2]], inv[:, [0, 2, 3]]])
    ov = np.zeros((900, 900), int)
    for a in range(2):
        z1, t1, _a, _b = raster(
            q_.astype(np.float64),
            np.random.default_rng(a).random(len(q_)).astype(np.float32) * 0 + 0,
            T3 if a == 0 else T3[::-1],
            900,
            900,
        )
        ov = t1 if a == 0 else (np.where(t1 >= 0, len(T3) - 1 - t1, -1) != ov) & (t1 >= 0)
    # the same place claimed by two faces that are not neighbours
    f0 = np.where(
        raster(q_.astype(np.float64), np.zeros(len(q_), np.float32), T3, 900, 900)[1] >= 0,
        raster(q_.astype(np.float64), np.zeros(len(q_), np.float32), T3, 900, 900)[1],
        0,
    )
    f1 = (
        len(T3) - 1 - np.maximum(raster(q_.astype(np.float64), np.zeros(len(q_), np.float32), T3[::-1], 900, 900)[1], 0)
    )
    far = np.linalg.norm(pos[T3[f0]].mean(2) - pos[T3[f1]].mean(2), axis=2) > 0.05
    print("   self overlap px", int((ov & far).sum()))
    charts.append((f, inv, uv * dens * ([1, 1] if sgn > 0 else [-1, 1])))
np.save("charts.npy", np.array([(f, i, u) for f, i, u in charts], dtype=object), allow_pickle=True)
np.savez("part.npz", part=part)
print(round(time.time() - t0, 1))
im = np.zeros((900, 2600, 3), np.uint8)
x0 = 20
for f, i, u in charts:
    p = (u - u.min(0)) * 700
    p[:, 1] = 880 - p[:, 1]
    for q_ in i:
        cv2.polylines(im, [np.round(p[q_] + [x0, 0]).astype(np.int32)], True, (200, 200, 200), 1)
    x0 += int(p[:, 0].max()) + 20
cv2.imwrite("charts.png", im)
