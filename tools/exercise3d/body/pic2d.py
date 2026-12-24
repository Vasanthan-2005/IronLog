# pictures of the still model with the light and colours of the 3D view, and the muscle map that belongs to them
import numpy as np, cv2, sys, json, importlib.util as il
from numba import njit
from geom import raster
from lab0 import KEYS

sp = il.spec_from_file_location("light", "../../anat/light.py")
light = il.module_from_spec(sp)
sp.loader.exec_module(light)
WHITE = np.array([1.0, 0.985, 0.962])
AMAX = light.AMAX


@njit(cache=True)
def cutout(xy, z, F, U, A, cut, h, w):  # like raster, but holes of the texture let the next layer through
    zb = np.full((h, w), -1e9, np.float32)
    tid = np.full((h, w), -1, np.int32)
    b0 = np.zeros((h, w), np.float32)
    b1 = np.zeros((h, w), np.float32)
    H, W = A.shape
    for t in range(F.shape[0]):
        a, b, c = F[t, 0], F[t, 1], F[t, 2]
        x0, y0, x1, y1, x2, y2 = xy[a, 0], xy[a, 1], xy[b, 0], xy[b, 1], xy[c, 0], xy[c, 1]
        ar = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
        if abs(ar) < 1e-12:
            continue
        for py in range(
            max(0, int(np.ceil(min(y0, y1, y2) - 0.5))), min(h - 1, int(np.floor(max(y0, y1, y2) - 0.5))) + 1
        ):
            for px in range(
                max(0, int(np.ceil(min(x0, x1, x2) - 0.5))), min(w - 1, int(np.floor(max(x0, x1, x2) - 0.5))) + 1
            ):
                fx, fy = px + 0.5, py + 0.5
                w1 = ((fx - x0) * (y2 - y0) - (x2 - x0) * (fy - y0)) / ar
                w2 = ((x1 - x0) * (fy - y0) - (fx - x0) * (y1 - y0)) / ar
                w0 = 1 - w1 - w2
                if w0 < -1e-6 or w1 < -1e-6 or w2 < -1e-6:
                    continue
                zz = w0 * z[a] + w1 * z[b] + w2 * z[c]
                if zz <= zb[py, px]:
                    continue
                u = w0 * U[a, 0] + w1 * U[b, 0] + w2 * U[c, 0]
                v = w0 * U[a, 1] + w1 * U[b, 1] + w2 * U[c, 1]
                if A[min(H - 1, max(0, int(v * H))), min(W - 1, max(0, int(u * W)))] < cut:
                    continue
                zb[py, px] = zz
                tid[py, px] = t
                b0[py, px] = w0
                b1[py, px] = w1
    return zb, tid, b0, b1


def sample(im, u):  # smooth texture reading, linear colours (rgb)
    h, w = im.shape[:2]
    n = len(u)
    o = []
    for a in range(0, n, 30000):
        s = slice(a, a + 30000)
        o.append(
            cv2.remap(
                im,
                (u[s, 0] * w - 0.5).astype(np.float32).reshape(-1, 1),
                (u[s, 1] * h - 0.5).astype(np.float32).reshape(-1, 1),
                cv2.INTER_LINEAR,
                borderMode=cv2.BORDER_REPLICATE,
            ).reshape(len(u[s]), -1)
        )
    return np.concatenate(o) if o else np.zeros((0, im.shape[2]), np.float32)


def textures(g):
    rd = lambda f: light.lin(cv2.imread(f)[:, :, ::-1].astype(np.float32) / 255)
    h = cv2.imread(f"../out/hair_{g}.png", cv2.IMREAD_UNCHANGED)
    return dict(
        body=rd(f"tex_{g}.png"),
        eyes=rd("../out/eyes.jpg"),
        hair=light.lin(h[:, :, 2::-1].astype(np.float32) / 255),
        alpha=h[:, :, 3].astype(np.float32) / 255,
    )


def draw(d, tex, yaw, w, h, cx, cy, half, ss=4, pitch=0, mats=None):
    """returns the picture (rgb 0..1, coverage) and per fine pixel the muscle (0..26, +32 on fabric). mats: colours per muscle -> (factor,glow), linear"""
    W, H = w * ss, h * ss
    a, b = np.radians(yaw), np.radians(pitch)
    R = np.array([[1, 0, 0], [0, np.cos(b), -np.sin(b)], [0, np.sin(b), np.cos(b)]]) @ np.array(
        [[np.cos(a), 0, -np.sin(a)], [0, 1, 0], [np.sin(a), 0, np.cos(a)]]
    )
    p = d["V"] @ R.T - [cx, cy, 0]
    n = d["N"] @ R.T
    k = H / (2 * half)
    xy = np.stack([W / 2 + p[:, 0] * k, H / 2 - p[:, 1] * k], 1).astype(np.float64)
    z = p[:, 2].astype(np.float32)
    out = np.zeros((H, W, 3), np.float32)
    cov = np.zeros((H, W), bool)
    lab = np.zeros((H, W), np.uint8)
    zz = np.full((H, W), -1e9, np.float32)
    T = d["F"].astype(np.int64)
    L = d["lab"] + 32 * d["cloth"]
    for i, nm in enumerate(("body", "eyes", "hair")):
        f = T[d["part"] == i]
        if not len(f):
            continue
        e = p[f]
        fr = np.cross(e[:, 1] - e[:, 0], e[:, 2] - e[:, 0])[:, 2] > 0
        if nm != "hair":
            f = f[fr]
            zb, t, b0, b1 = raster(xy, z, f, H, W)
            lb = L[d["part"] == i][fr]
        else:
            zb, t, b0, b1 = cutout(xy, z, f, d["UV"], tex["alpha"], 0.42, H, W)
            lb = np.zeros(len(f), int)
        m = (t >= 0) & (zb > zz)
        q = t[m]
        wt = np.stack([b0[m], b1[m], 1 - b0[m] - b1[m]], 1).astype(np.float32)
        uv = np.einsum("pk,pkc->pc", wt, d["UV"][f[q]])
        nn = np.einsum("pk,pkc->pc", wt, n[f[q]])
        nn /= np.maximum(1e-6, np.linalg.norm(nn, axis=1, keepdims=True))
        if nm == "hair":
            nn = np.where(nn[:, 2:] < 0, -nn, nn)
        l = light.L(nn)[:, None]
        c = sample(tex[nm], uv)
        if nm == "body":
            if mats is None:
                c = c * AMAX * WHITE * l
            else:
                F, E = mats
                j = lb[q]
                c = (c * F[j] + E[j]) * l
        else:
            c = c * l
        out[m] = c
        cov |= m
        lab[m] = lb[q]
        zz[m] = zb[m]
    g_ = light.srgb(np.clip(out, 0, 1))
    return g_, cov, lab


def shrink(g_, cov, ss):  # average in the picture's own colour space, colours not mixed with the empty background
    h, w = cov.shape[0] // ss, cov.shape[1] // ss
    a = cov.reshape(h, ss, w, ss).mean((1, 3))
    c = (g_ * cov[:, :, None]).reshape(h, ss, w, ss, 3).sum((1, 3)) / np.maximum(
        1, cov.reshape(h, ss, w, ss).sum((1, 3))
    )[:, :, None]
    return c, a


def muscle_map(lab, cov, ss):  # per pixel: most frequent region, runner-up and its share
    h, w = cov.shape[0] // ss, cov.shape[1] // ss
    L = np.where(cov, lab, 255).reshape(h, ss, w, ss).transpose(0, 2, 1, 3).reshape(h, w, -1)
    ids = np.unique(L[L < 255])
    n = np.stack([(L == i).sum(2) for i in ids], 2)
    a = n.argmax(2)
    na = np.take_along_axis(n, a[:, :, None], 2)[:, :, 0]
    n2 = n.copy()
    np.put_along_axis(n2, a[:, :, None], -1, 2)
    b = n2.argmax(2)
    nb = np.maximum(np.take_along_axis(n2, b[:, :, None], 2)[:, :, 0], 0)
    any_ = na > 0
    A = np.where(any_, ids[a], 0)
    Bq = np.where(nb > 0, ids[b], A)
    s = np.where(any_, nb / np.maximum(1, na + nb), 0)
    return np.dstack([A, Bq, np.round(s * 255)]).astype(np.uint8)
