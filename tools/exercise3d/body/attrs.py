# smooth muscle regions on the fine mesh (same for both athletes, the topology is shared)
import numpy as np, time, cv2, mh
from relief import Mesh
from lab0 import labels, KEYS, COL
from cloth import sdist, smin
from rig import IDX, NAMES

K = {k: i + 1 for i, k in enumerate(KEYS)}
TEND, CTX, BONE = 27, 28, 29


def compute():
    m, L = labels()
    V, Q, W = m["V"], m["Q"], m["W"]
    M = Mesh(V, Q)
    N = mh.normals(V, M.T)
    x = np.abs(V[:, 0])
    y = V[:, 1]
    xy = np.c_[x, y]
    g = lambda *p: W[:, [i for i, k in enumerate(NAMES) if k.startswith(p)]].sum(1)
    arm = g("upperarm", "lowerarm", "wrist", "finger", "metacarpal", "shoulder01")
    leg = g("upperleg", "lowerleg", "foot", "toe")
    trunk = arm < 0.5
    front = N[:, 2] > -0.1
    L = L.copy()
    L[L == BONE] = 0
    chest = np.isin(L, (K["chest_mid"], K["chest_lower"]))
    L[chest] = np.where(y[chest] < 1.452 + 0.0 * x[chest], K["chest_lower"], K["chest_mid"])
    F = np.zeros((len(V), 30), np.float32)
    F[np.arange(len(V)), L] = 1
    # nothing hit: take over the surroundings, but only near a muscle
    un = L == 0
    for _ in range(14):
        S = M.S @ F
        F[un] = S[un] * 0.96
    tot = F[:, 1:27].sum(1)
    for _ in range(7):
        F = 0.5 * F + 0.5 * (M.S @ F)
    F[:, 0] += np.where(un, 0.10, 0)
    F[:, TEND] *= 0.8
    # hidden by the sheath in the atlas: straight abdominal and lower back
    ab = sdist(
        [
            (-0.05, 1.055),
            (0.018, 1.058),
            (0.040, 1.075),
            (0.060, 1.12),
            (0.071, 1.18),
            (0.076, 1.25),
            (0.082, 1.31),
            (0.090, 1.36),
            (0.088, 1.40),
            (0.05, 1.42),
            (-0.05, 1.44),
        ],
        xy,
    )
    w = 1 / (1 + np.exp(-ab / 0.0035)) * (front & trunk & (V[:, 2] > 0))
    o = F[:, K["obliques"]] + F[:, TEND] * (x < 0.05) + F[:, 0] * (x < 0.05)
    o = np.where(w > 0, o, 0)
    F[:, K["rectus_abdominis"]] += w * o
    F[:, K["obliques"]] *= 1 - w
    s = (x < 0.05) & (w > 0)
    F[s, TEND] *= 1 - w[s]
    F[s, 0] *= 1 - w[s]
    lb = sdist(
        [
            (-0.05, 1.125),
            (0.026, 1.13),
            (0.050, 1.17),
            (0.060, 1.21),
            (0.062, 1.26),
            (0.054, 1.31),
            (0.034, 1.35),
            (-0.05, 1.37),
        ],
        xy,
    )
    w = 1 / (1 + np.exp(-lb / 0.0035)) * ((N[:, 2] < 0.1) & trunk & (V[:, 2] < 0.02))
    o = F[:, [K["lats"], K["traps_mid_lower"], TEND, 0, K["lower_back"], K["obliques"]]].sum(1)
    for k in (K["lats"], K["traps_mid_lower"], TEND, 0, K["obliques"]):
        F[:, k] *= 1 - w
    F[:, K["lower_back"]] = F[:, K["lower_back"]] * (1 - w) * (y > 1.10) + w * o
    # closed midline on the back: same muscles as next to it; kneecap free of muscle
    from scipy.spatial import cKDTree

    mid = (x < 0.026) & (N[:, 2] < 0.15) & (V[:, 2] < 0.03) & trunk & (y > 1.37) & (y < 1.80)
    src = np.where((x >= 0.026) & (x < 0.040) & (N[:, 2] < 0.3) & (V[:, 2] < 0.03) & trunk & (y > 1.35) & (y < 1.82))[0]
    s = np.sign(V[mid, 0] + 1e-9)
    q = V[mid].copy()
    q[:, 0] = s * 0.032
    F[mid] = F[src[cKDTree(V[src]).query(q)[1]]]
    kn = m["J"][IDX["lowerleg01.L"]]
    pr = np.hypot((x - kn[0] + 0.004) / 0.034, (y - kn[1] - 0.012) / 0.040)
    w = (1 - 1 / (1 + np.exp(-(pr - 1) / 0.12))) * (N[:, 2] > 0.15) * leg
    F *= (1 - w)[:, None]
    F[:, TEND] += w
    for h in ("wrist", "finger", "metacarpal", "foot", "toe", "head"):
        z = g(h) > 0.6
        F[z] = 0
        F[z, 0] = 1
    for _ in range(3):
        F = 0.5 * F + 0.5 * (M.S @ F)
    mir = m["mirror"]
    F = 0.5 * (F + F[mir])
    F /= np.maximum(F.sum(1, keepdims=True), 1e-6)
    return V, Q, N, M, F


def hips(F, V):
    """under the shorts of the female: one thigh area below the groin line in front, gluteus medius on the side, no gaps at the inner thigh and the spine"""
    x, y, z = np.abs(V[:, 0]), V[:, 1], V[:, 2]
    st = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))
    no = [0, TEND, CTX, BONE]
    q, ad, gm = K["quadriceps"], K["adductors"], K["gluteus_medius"]

    def give(k, w, src):
        o = F[:, src].sum(1) * w
        F[:, src] *= (1 - w)[:, None]
        F[:, k] += o

    A, B = (0.150, 0.935), (0.018, 0.770)
    n = np.hypot(A[0] - B[0], A[1] - B[1])
    d = ((A[1] - B[1]) * (x - A[0]) - (A[0] - B[0]) * (y - A[1])) / n
    f = st(0.045, 0.065, z)
    leg = (x < 0.24) & (y > 0.60) & (y < 1.05)
    al = list(range(30))
    side = (1 - st(0.060, 0.080, z)) * st(0.09, 0.11, x) * leg
    fan = st(1.12, 0.92, ((z - 0.030) / 0.052) ** 2 + ((y - 0.968) / np.where(y > 0.968, 0.030, 0.112)) ** 2)
    give(gm, side * fan, no + [q])
    give(q, side * (1 - fan) * st(0.915, 0.895, y) * st(0.700, 0.720, y), no)
    front = f * leg * (1 - side * fan)
    up = front * st(0.004, -0.004, d)
    give(0, up * st(1.0, 0.985, y), [q, ad, gm])
    dn = front * st(-0.004, 0.004, d) * st(0.751, 0.757, y)
    inner = st(0.056, 0.046, x)
    give(ad, dn * inner, [i for i in al if i != ad])
    give(q, dn * (1 - inner), [i for i in al if i != q])
    give(ad, st(0.056, 0.046, x) * st(0.655, 0.675, y) * st(0.790, 0.780, y) * (z > -0.03) * leg, no)
    give(K["lats"], st(0.045, 0.035, x) * st(1.13, 1.15, y) * st(1.31, 1.29, y) * (z < 0.02), no)


def load(g):
    """the fields for one athlete. on the female the chest reaches down to the fold below the bust, as far as the front of her top"""
    F = np.load("attr.npz")["F"].astype(np.float32)
    if g == "female":
        V = np.load("shape_female.npz")["V"]
        hips(F, V)
        t = np.abs(np.arctan2(V[:, 0], V[:, 2] + 0.005))
        b = V[:, 1] - 1.150
        a = np.maximum(t - np.radians(32), 0) * 0.145
        q = (a / 0.076) ** 2 + (b / np.where(b > 0, 0.092, 0.064)) ** 2
        w = np.clip((1.10 - q) / 0.18, 0, 1)
        w = w * w * (3 - 2 * w) * (V[:, 2] > 0)
        c = [K["rectus_abdominis"], K["obliques"], 0, TEND, CTX, BONE]
        F[:, K["chest_lower"]] += w * F[:, c].sum(1)
        F[:, c] *= (1 - w)[:, None]
    return F


if __name__ == "__main__":
    t0 = time.time()
    V, Q, N, M, F = compute()
    np.savez("attr.npz", F=F.astype(np.float16))
    L = F.argmax(1)
    print({(KEYS[i - 1] if 0 < i < 27 else i): int((L == i).sum()) for i in range(30)}, round(time.time() - t0, 1))
    from clay import view

    C = COL[L]
    T = M.T
    cv2.imwrite(
        "at.png", np.concatenate([view(V, N, T, y, 440, 900, 0, 0.98, 1.0, C=C) for y in (0, 45, 90, 135, 180)], 1)
    )
