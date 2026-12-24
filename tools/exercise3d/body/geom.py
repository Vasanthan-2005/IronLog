import json, numpy as np, numba as nb
from numba import njit, prange

D = "../sources/anatomy/"


def load(n="male"):
    meta = json.load(open(D + f"dec/{n}.json"))
    raw = np.fromfile(D + f"dec/{n}.bin", np.uint8)
    V = []
    N = []
    F = []
    U = []
    pid = []
    o = 0
    for k, m in enumerate(meta):
        nv, nt = m["nv"], m["nt"]
        g = lambda off, c, t: raw[off : off + c * 4].view(t)
        P = g(m["P"], nv * 3, np.float32).reshape(-1, 3)
        wm = np.array(m["wm"]).reshape(4, 4).T
        P = (P @ wm[:3, :3].T + wm[:3, 3]).astype(np.float32)
        NN = g(m["N"], nv * 3, np.float32).reshape(-1, 3) @ wm[:3, :3].T
        NN = NN / np.maximum(1e-9, np.linalg.norm(NN, axis=1, keepdims=True))
        I = g(m["I"], nt * 3, np.uint32).reshape(-1, 3).astype(np.int64)
        V.append(P)
        N.append(NN.astype(np.float32))
        F.append(I + o)
        pid.append(np.full(nt, k, np.int32))
        U.append(g(m["U"], nv * 2, np.float32).reshape(-1, 2) if m["U"] >= 0 else np.zeros((nv, 2), np.float32))
        o += nv
    return (
        meta,
        np.concatenate(V),
        np.concatenate(N),
        np.concatenate(F).astype(np.int32),
        np.concatenate(pid),
        np.concatenate(U),
    )


@njit(cache=True)
def raster(xy, z, F, h, w):
    """xy in pixel coords (x right, y down); bigger z wins. returns depth, tri id, bary"""
    zb = np.full((h, w), -1e9, np.float32)
    tid = np.full((h, w), -1, np.int32)
    b0 = np.zeros((h, w), np.float32)
    b1 = np.zeros((h, w), np.float32)
    for t in range(F.shape[0]):
        a, b, c = F[t, 0], F[t, 1], F[t, 2]
        x0, y0, x1, y1, x2, y2 = xy[a, 0], xy[a, 1], xy[b, 0], xy[b, 1], xy[c, 0], xy[c, 1]
        ar = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
        if abs(ar) < 1e-12:
            continue
        xmn = max(0, int(np.ceil(min(x0, x1, x2) - 0.5)))
        xmx = min(w - 1, int(np.floor(max(x0, x1, x2) - 0.5)))
        ymn = max(0, int(np.ceil(min(y0, y1, y2) - 0.5)))
        ymx = min(h - 1, int(np.floor(max(y0, y1, y2) - 0.5)))
        for py in range(ymn, ymx + 1):
            fy = py + 0.5
            for px in range(xmn, xmx + 1):
                fx = px + 0.5
                w1 = ((fx - x0) * (y2 - y0) - (x2 - x0) * (fy - y0)) / ar
                w2 = ((x1 - x0) * (fy - y0) - (fx - x0) * (y1 - y0)) / ar
                w0 = 1 - w1 - w2
                if w0 < -1e-6 or w1 < -1e-6 or w2 < -1e-6:
                    continue
                zz = w0 * z[a] + w1 * z[b] + w2 * z[c]
                if zz > zb[py, px]:
                    zb[py, px] = zz
                    tid[py, px] = t
                    b0[py, px] = w0
                    b1[py, px] = w1
    return zb, tid, b0, b1


def vnormals(V, F):
    n = np.zeros_like(V, dtype=np.float64)
    t = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    for i in range(3):
        np.add.at(n, F[:, i], t)
    return (n / np.maximum(1e-12, np.linalg.norm(n, axis=1, keepdims=True))).astype(np.float32)
