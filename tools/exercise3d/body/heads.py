# the single muscle heads of the atlas (vastus medialis, the two calf heads ...) as smooth fields on the shared fine mesh
import numpy as np, re, time
from relief import Mesh
from lab0 import meta, mk, KEYS
from rig import IDX, NAMES


def name(k):
    n = re.sub(r"-[0-9a-f]{8}$", "", str(meta[k]["node"])).replace("region-", "")
    return re.sub(r"-(l(e(f(t)?)?)?|r(i(g(h(t)?)?)?)?)?$", "", n)


def compute():
    m = np.load("male_rest2.npz")
    P, Q, W = m["P"], m["Q"], m["W"]
    M = Mesh(m["V"], Q)
    ids = [k for k in np.unique(P[P >= 0]) if 1 <= mk[k] <= 26]
    nm = sorted({(int(mk[k]), name(k)) for k in ids})
    no = {n: i for i, n in enumerate(nm)}
    look = np.full(len(meta) + 1, -1)
    for k in ids:
        look[k] = no[(int(mk[k]), name(k))]
    h = look[P]
    G = np.zeros((len(P), len(nm)), np.float32)
    i = np.where(h >= 0)[0]
    G[i, h[i]] = 1
    un = (P < 0) | np.array([("surface" in str(meta[k]["node"])) if k >= 0 else True for k in P])
    for _ in range(10):
        S = M.S @ G
        G[un] = S[un] * 0.96
    for _ in range(6):
        G = 0.5 * G + 0.5 * (M.S @ G)
    G = 0.5 * (G + G[m["mirror"]])
    keep = G.sum(0) > 60
    G = G[:, keep]
    nm = [n for n, k in zip(nm, keep) if k]
    return M, m, G, [n for _, n in nm], np.array([l for l, _ in nm])


if __name__ == "__main__":
    t0 = time.time()
    M, m, G, nm, lb = compute()
    np.savez("heads.npz", G=G.astype(np.float16), names=np.array(nm), lab=lb)
    print(len(nm), round(time.time() - t0, 1))
    print(list(zip(nm, lb.tolist(), G.sum(0).astype(int).tolist())))
    import cv2, colorsys, mh
    from clay import view

    d = np.load("shape_female.npz")
    V, N, T = d["V"], d["N"], M.T
    s = np.sort(G, 1)
    top = s[:, -1]
    gap = (s[:, -1] - s[:, -2]) / np.maximum(s[:, -1] + s[:, -2], 1e-6)
    C = np.array(
        [[int(255 * c) for c in colorsys.hsv_to_rgb((i * 0.381966) % 1, 0.55, 0.95)] for i in range(len(nm))], float
    )[G.argmax(1)]
    C = np.where((top > 0.25)[:, None], C * np.clip(0.35 + gap * 1.6, 0, 1)[:, None], 225.0)
    H = V[:, 1].max()
    cv2.imwrite(
        "hd.png",
        np.concatenate(
            [
                np.concatenate([view(V, N, T, y, 520, 820, cx, cy * H, 0.24 * H, C=C) for y, cx, cy in r], 1)
                for r in (
                    ((0, 0, 0.76), (90, 0, 0.76), (180, 0, 0.76)),
                    ((0, 0.05, 0.28), (90, 0, 0.28), (180, -0.05, 0.28)),
                )
            ],
            0,
        ),
    )
_c = {}


def load():
    if not _c:
        z = np.load("heads.npz")
        _c.update(G=z["G"].astype(np.float32), names=[str(n) for n in z["names"]], lab=z["lab"])
    return _c["G"], _c["names"], _c["lab"]


def borders(G):  # strongest head, how clearly it wins (0 on a border .. 1 inside), how much muscle there is
    a = G.argmax(1)
    t = G[np.arange(len(G)), a]
    H = G.copy()
    H[np.arange(len(G)), a] = -1
    b = H.argmax(1)
    s = np.maximum(H[np.arange(len(G)), b], 0)
    return a, b, (t - s) / np.maximum(t + s, 1e-6), t + s


ROWS = dict(
    female=(1.078, 1.033, 0.988), male=(1.357, 1.301, 1.2515, 1.165)
)  # heights of the cross bands of the straight abdominal, own rest pose


def packs(g, X, ra):
    """the blocks of the straight abdominal: distance (m) to the next band, middle line or outer edge; ra = its smooth indicator"""
    x = np.abs(X[:, 0])
    y = X[:, 1] + 0.10 * np.maximum(x - 0.01, 0) * (1 if g == "male" else 0.8)
    dy = np.min([np.abs(y - r) for r in ROWS[g]], 0)
    return np.minimum(np.minimum(dy, np.maximum(x - 0.0025, 0)), np.maximum((ra - 0.42) * 0.030, 0)), dy, x


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def relief(g, X, F, groove=0.0013, belly=0.0009, pack=0.0030):
    """extra height of the muscle bellies, grooves between the heads and the abdominal blocks (metres, along the normal)"""
    G, names, lab = load()
    a, b, gap, cov = borders(G)
    w = ss(0.45, 0.8, cov) * (1 - np.clip(F[:, 0] * 1.5, 0, 1))
    h = w * (belly * ss(0.25, 0.95, gap) - groove * np.exp(-((gap / 0.33) ** 2)))
    ra = F[:, KEYS.index("rectus_abdominis") + 1]
    d, dy, x = packs(g, X, ra)
    f = ss(0.35, 0.6, ra)
    h = h * (1 - f) + f * (
        pack * ss(0, 0.011, d) - 0.0016 * np.exp(-((dy / 0.0032) ** 2)) - 0.0012 * np.exp(-((x / 0.004) ** 2))
    )
    return h


FUSI = (
    "biceps-brachii",
    "brachialis",
    "triceps",
    "abductor",
    "brachioradialis",
    "extensor-",
    "flexor-",
    "palmaris",
    "pronator",
    "rectus-femoris",
    "biceps-femoris",
    "semi",
    "tibialis",
    "soleus",
    "tensor",
    "gracilis",
)


def dirs(P, N, h, V, J):
    """fibre direction per single head at the points P of the left half; h = head per point (-1 none). zero where the general rule is better"""
    G, names, lab = load()
    D = np.zeros_like(P)
    H = J[:, 1].max() / 1.79
    j = lambda n: J[IDX[n + ".L"]]
    kn, an, hp = j("lowerleg01"), j("foot"), j("upperleg01")
    nz = lambda a: a / np.maximum(1e-9, np.linalg.norm(a, axis=-1, keepdims=True))
    left = V[:, 0] > 0
    e = lambda *v: np.array(v, float) * H
    for i, n in enumerate(names):
        m = h == i
        if not m.any():
            continue
        q = P[m]
        if n.startswith("vastus-medialis"):
            D[m] = nz(kn + e(-0.010, 0.030, 0.045) - q) + 0.42 * nz(kn - hp)
        elif n.startswith("vastus-lateralis"):
            D[m] = nz(kn + e(0.020, 0.075, 0.045) - q) * 0.7 + 0.65 * nz(kn - hp)
        elif "gastrocnemius" in n:
            D[m] = nz(an + 0.40 * (kn - an) + e(0.0, 0, -0.055) - q) + 0.25 * nz(an - kn)
        elif any(k in n for k in FUSI):
            s = V[(G[:, i] > 0.35) & left]
            c = s.mean(0)
            ax = np.linalg.svd(s - c, full_matrices=False)[2][0]
            t = (s - c) @ ax
            lo, hi = np.quantile(t, [0.02, 0.98])
            l = hi - lo
            A = s[t < lo + 0.12 * l].mean(0) - ax * 0.05 * l
            B = s[t > hi - 0.12 * l].mean(0) + ax * 0.05 * l
            ax = B - A
            l = np.linalg.norm(ax)
            ax /= l
            r = q - A
            t = np.clip(r @ ax / l, 0.07, 0.93)
            rad = r - (r @ ax)[:, None] * ax
            D[m] = ax + rad * (0.55 * (1 - 2 * t) / (t * (1 - t)) / l)[:, None]
    D -= N * (D * N).sum(1, keepdims=True)
    return nz(D) * (np.linalg.norm(D, axis=1, keepdims=True) > 1e-6)
