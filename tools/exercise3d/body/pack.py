# pack the flattened pieces into one square; both body halves use the same layout
import numpy as np, cv2, time, mh
from fitpose import U

t0 = time.time()
ch = np.load("charts.npy", allow_pickle=True)
G = 512
PAD = 2


def mask(u, i, s, rot):
    a = rot * np.pi / 2
    c, sn = np.round(np.cos(a)), np.round(np.sin(a))
    p = u @ np.array([[c, sn], [-sn, c]])
    p = p - p.min(0)
    q = p * s * G
    w, h = np.ceil(q.max(0)).astype(int) + 2 * PAD + 1
    m = np.zeros((h, w), np.uint8)
    for f in i:
        cv2.fillPoly(m, [np.round(q[f] + PAD).astype(np.int32)], 1)
    return cv2.dilate(m, np.ones((2 * PAD + 1,) * 2, np.uint8)), p


def place(s):
    occ = np.zeros((G, G), np.uint8)
    out = [None] * len(ch)
    order = sorted(range(len(ch)), key=lambda k: -np.prod(np.ptp(ch[k][2], 0)))
    for k in order:
        best = None
        for r in range(4):
            m, p = mask(ch[k][2], ch[k][1], s, r)
            if m.shape[0] > G or m.shape[1] > G:
                continue
            hit = cv2.filter2D(
                occ.astype(np.float32), -1, m.astype(np.float32), anchor=(0, 0), borderType=cv2.BORDER_CONSTANT
            )[: G - m.shape[0] + 1, : G - m.shape[1] + 1]
            ys, xs = np.where(hit < 0.5)
            if not len(ys):
                continue
            c = np.maximum(ys + m.shape[0], xs + m.shape[1]) * 1000 + ys + xs
            j = c.argmin()
            if best is None or c[j] < best[0]:
                best = (c[j], r, ys[j], xs[j], m, p)
        if best is None:
            return None
        _, r, y, x, m, p = best
        occ[y : y + m.shape[0], x : x + m.shape[1]] |= m
        out[k] = (p * s * G + PAD + [x, y]) / G
    return out, occ


lo, hi, res = 0.4, 1.2, None
for _ in range(9):
    s = (lo + hi) / 2
    r = place(s)
    if r is None:
        hi = s
    else:
        lo, res = s, r
uvs, occ = res
print(
    "scale",
    round(lo, 3),
    "-> mm per texel at 2048",
    round(1000 / (lo * 2048), 2),
    "filled",
    occ.mean().round(2),
    round(time.time() - t0, 1),
)
B = mh.base()
m = B[4] == "body"
Q = B[2][m]
quv = np.full((len(Q), 4, 2), np.nan)
part = np.full(len(Q), -1)
for k, (f, i, u) in enumerate(ch):
    quv[f] = uvs[k][i]
    part[f] = k
# right half: the same place as its mirror image
V = mh.body("male", muscle=1, weight=0.5, height=0.6, prop=1) * 0.1
from scipy.spatial import cKDTree

dd, mi = cKDTree(V[U]).query(V[U] * [-1, 1, 1])
mir = np.arange(len(V))
mir[U] = U[mi]
key = {tuple(sorted(q)): n for n, q in enumerate(Q.tolist()) if part[n] >= 0}
c = V[Q].mean(1)
miss = 0
for n in np.where(c[:, 0] < 0)[0]:
    mq = mir[Q[n]]
    j = key.get(tuple(sorted(mq.tolist())))
    if j is None:
        miss += 1
        continue
    l = Q[j].tolist()
    quv[n] = quv[j][[l.index(v) for v in mq]]
    part[n] = part[j]
print("faces without layout", np.isnan(quv[:, 0, 0]).sum(), "missed mirror", miss, "max mirror mm", dd.max() * 1000)
np.savez("uv.npz", quv=quv, part=part, mir=mir)
cv2.imwrite("pack.png", occ * 255)
