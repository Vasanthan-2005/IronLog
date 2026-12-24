# surface texture: light grey muscle drawing (fibres, tendons, separation lines, soft shading), skin, face and fabric. half body layout, mirrored
import numpy as np, sys, time, cv2, mh, rig, numba as nb
from numba import njit, prange
from geom import raster
from relief import Mesh
from rig import IDX
from lab0 import KEYS
import trimesh
from trimesh.ray.ray_pyembree import RayMeshIntersector

R = 2048
t0 = time.time()
log = lambda *a: print(round(time.time() - t0, 1), *a, flush=True)


def uv2(quv):  # texture positions of the fine quads (two subdivision steps)
    for _ in range(2):
        m = (quv + np.roll(quv, -1, 1)) / 2
        c = quv.mean(1)
        quv = np.concatenate([np.stack([quv[:, k], m[:, k], c, m[:, (k - 1) % 4]], 1) for k in range(4)])
    return quv


@njit(parallel=True, cache=True, fastmath=True)
def noise(P, f, seed):
    out = np.empty(len(P), np.float32)
    for i in prange(len(P)):
        x, y, z = P[i, 0] * f + seed, P[i, 1] * f + seed * 1.7, P[i, 2] * f + seed * 0.3
        ix, iy, iz = int(np.floor(x)), int(np.floor(y)), int(np.floor(z))
        fx, fy, fz = x - ix, y - iy, z - iz
        fx = fx * fx * (3 - 2 * fx)
        fy = fy * fy * (3 - 2 * fy)
        fz = fz * fz * (3 - 2 * fz)
        s = 0.0
        for a in (0, 1):
            for b in (0, 1):
                for c in (0, 1):
                    h = (np.int64(ix + a) * 73856093) ^ (np.int64(iy + b) * 19349663) ^ (np.int64(iz + c) * 83492791)
                    h = (h ^ (h >> 13)) * 1274126177
                    h = (h ^ (h >> 16)) & 0xFFFF
                    s += (h / 65535.0) * (fx if a else 1 - fx) * (fy if b else 1 - fy) * (fz if c else 1 - fz)
        out[i] = s
    return out


@njit(parallel=True, cache=True, fastmath=True)
def streaks(P, D, f, L, n, seed):  # noise averaged along the fibre direction
    out = np.zeros(len(P), np.float32)
    for i in prange(len(P)):
        s = 0.0
        w = 0.0
        for k in range(-n, n + 1):
            t = L * k / n
            g = 1 - abs(k) / (n + 1.0)
            x, y, z = (
                (P[i, 0] + D[i, 0] * t) * f + seed,
                (P[i, 1] + D[i, 1] * t) * f + seed * 1.7,
                (P[i, 2] + D[i, 2] * t) * f + seed * 0.3,
            )
            ix, iy, iz = int(np.floor(x)), int(np.floor(y)), int(np.floor(z))
            fx, fy, fz = x - ix, y - iy, z - iz
            fx = fx * fx * (3 - 2 * fx)
            fy = fy * fy * (3 - 2 * fy)
            fz = fz * fz * (3 - 2 * fz)
            q = 0.0
            for a in (0, 1):
                for b in (0, 1):
                    for c in (0, 1):
                        h = (
                            (np.int64(ix + a) * 73856093)
                            ^ (np.int64(iy + b) * 19349663)
                            ^ (np.int64(iz + c) * 83492791)
                        )
                        h = (h ^ (h >> 13)) * 1274126177
                        h = (h ^ (h >> 16)) & 0xFFFF
                        q += (h / 65535.0) * (fx if a else 1 - fx) * (fy if b else 1 - fy) * (fz if c else 1 - fz)
            s += q * g
            w += g
        out[i] = s / w
    return out


nrm = lambda a: a / np.maximum(1e-9, np.linalg.norm(a, axis=-1, keepdims=True))


def fibre_dirs(P, N, L, J, g):
    """direction of the muscle fibres at the points P of the left half; L = muscle index 1..26, 27 tendon, 28 other muscle"""
    j = lambda n: J[IDX[n + ".L"]]
    sh, el, wr = j("upperarm01"), j("lowerarm01"), j("wrist")
    hp, kn, an = j("upperleg01"), j("lowerleg01"), j("foot")
    H = J[:, 1].max() / 1.79
    e = lambda *v: np.array(v, float) * H
    D = np.zeros_like(P)
    K = {k: i + 1 for i, k in enumerate(KEYS)}

    def to(k, T):
        m = L == K[k]
        D[m] = T - P[m]

    def frm(k, T):
        m = L == K[k]
        D[m] = P[m] - T

    def spindle(k, A, B, p=0.55):
        m = L == K[k]
        ax = B - A
        l = np.linalg.norm(ax)
        ax = ax / l
        q = P[m] - A
        t = np.clip(q @ ax / l, 0.06, 0.94)
        rad = q - (q @ ax)[:, None] * ax
        D[m] = ax + rad * (p * (1 - 2 * t) / (t * (1 - t)) / l)[:, None]

    arm = nrm(el - sh)
    hum = sh + 0.27 * (el - sh) + e(0, 0, 0.012)
    tub = sh + 0.47 * (el - sh) + e(0.03, 0.0, 0.0)
    acro = sh + e(0.0, 0.035, -0.01)
    for k in ("chest_upper", "chest_mid", "chest_lower"):
        to(k, hum)
    for k in ("anterior_deltoid", "lateral_deltoid", "posterior_deltoid"):
        to(k, tub)
    to("rotator_cuff", sh + e(0.02, 0.01, -0.01))
    spindle("biceps", sh + 0.12 * (el - sh), el + 0.07 * (wr - el))
    spindle("brachialis", sh + 0.35 * (el - sh), el + 0.1 * (wr - el), 0.4)
    spindle("triceps", sh + 0.05 * (el - sh), el + e(0, 0, -0.02))
    spindle("forearm_extensors", el + e(0.02, 0.03, 0), wr)
    spindle("forearm_flexors", el + e(-0.02, 0.0, 0), wr)
    m = L == K["rectus_abdominis"]
    D[m] = [0, 1, 0]
    m = L == K["obliques"]
    D[m] = [-0.62, -0.72, 0.30]
    to("traps_upper", acro)
    to("traps_mid_lower", acro + e(-0.03, -0.02, -0.05))
    to("lats", sh + 0.10 * (el - sh) + e(-0.02, -0.02, -0.02))
    m = L == K["lower_back"]
    D[m] = [0.10, 1, 0]
    to("gluteus_maximus", hp + e(0.10, -0.12, -0.03))
    to("gluteus_medius", hp + e(0.07, -0.01, 0.0))
    m = L == K["quadriceps"]
    ax = nrm(kn - hp)
    pat = kn + e(0, -0.03, 0.05)
    q = P[m] - hp
    c = (P[m] - (hp + (kn - hp) * 0.5))[:, 0] - 0
    to("quadriceps", pat)
    D[m] = nrm(D[m]) + 0.18 * np.sign(c)[:, None] * nrm(np.cross(ax, N[m]))
    frm("adductors", np.array([0.012 * H, hp[1] - 0.0 * H, hp[2] + 0.03 * H]))
    spindle("hamstrings", hp + e(-0.02, -0.03, -0.05), kn + e(0, -0.02, -0.03), 0.35)
    spindle("tibialis_anterior", kn + e(0.01, -0.04, 0.02), an + e(-0.01, 0.03, 0.03), 0.4)
    spindle("gastrocnemius", kn + e(0, 0.02, -0.03), an + e(0, 0.10, -0.05), 0.5)
    spindle("soleus", kn + e(0, -0.08, -0.02), an + e(0, 0.05, -0.045), 0.4)
    o = L >= 27
    q = P[o]
    la = nrm(
        np.where(
            (q[:, 1] < hp[1])[:, None],
            np.where((q[:, 1] < kn[1])[:, None], an - kn, kn - hp),
            np.where(
                (q[:, 0] > sh[0])[:, None],
                np.where((q[:, 0] > el[0])[:, None], wr - el, el - sh),
                np.array([[0.25, 1.0, 0]]),
            ),
        )
    )
    D[o] = la
    D -= N * (D * N).sum(1, keepdims=True)
    return nrm(D)


def attributes(g):
    d = np.load(f"shape_{g}.npz")
    V, N, Q, S = d["V"], d["N"], d["Q"], d["S"]
    M = Mesh(V, Q)
    T = M.T
    tm = trimesh.Trimesh(V, T, process=False)
    ray = RayMeshIntersector(tm)
    left = np.where(V[:, 0] > -0.012)[0]
    rng = np.random.default_rng(1)
    nr = 48
    u = rng.random((nr, 2))
    r = np.sqrt(u[:, 0])
    a = 2 * np.pi * u[:, 1]
    loc = np.stack([r * np.cos(a), r * np.sin(a), np.sqrt(1 - u[:, 0])], 1)
    n = N[left]
    t = nrm(np.cross(n, np.where(np.abs(n[:, :1]) > 0.8, [[0, 1.0, 0]], [[1.0, 0, 0]])))
    b = np.cross(n, t)
    occ = np.zeros(len(left))
    reach = 0.10
    for q in loc:
        dr = t * q[0] + b * q[1] + n * q[2]
        h = ray.intersects_first(V[left] + n * 0.0015, dr)
        hit = h >= 0
        o = V[left][hit]
        tc = V[T[h[hit]]].mean(1)
        dist = np.linalg.norm(tc - o, axis=1)
        occ[np.where(hit)[0]] += np.clip(1 - dist / reach, 0, 1)
    ao = np.ones(len(V))
    ao[left] = 1 - occ / nr
    mi = np.load("male_rest2.npz")["mirror"]
    ao = np.minimum(ao, ao[mi])
    ao = M.smooth(ao, 2)

    def cav(k):
        return ((M.smooth(V, k) - V) * N).sum(1)  # >0 in grooves

    c1, c2 = cav(3), cav(16)
    if g == "female":  # the same drawn definition as on the male, also where her surface is softer
        q = np.load("shape_male.npz")
        Mm = Mesh(q["V"], Q)
        cm = lambda k: ((Mm.smooth(q["V"], k) - q["V"]) * q["N"]).sum(1)
        a, b_ = cm(3), cm(16)
        bare = (S < -0.004) & (q["S"] < -0.004)
        c1 = np.where(bare, np.where(np.abs(a) * 0.85 > np.abs(c1), a * 0.85, c1), c1)
        c2 = np.where(bare, 0.5 * c2 + 0.5 * b_, c2)
        c1 = M.smooth(c1, 1)
        nk = 1 - np.clip(
            1.5 * np.exp(-(((np.abs(V[:, 0]) - 0.012) / 0.02) ** 2 + ((V[:, 1] - 1.353) / 0.02) ** 2)), 0, 1
        ) * (V[:, 2] > 0)
        c1 = c1 * nk
        c2 = c2 * nk
    log(
        g,
        "ambient",
        np.quantile(ao, [0.02, 0.2, 0.5]).round(2),
        "groove mm",
        np.quantile(c1 * 1000, [0.02, 0.5, 0.98]).round(2),
        np.quantile(c2 * 1000, [0.02, 0.5, 0.98]).round(2),
    )
    return V, N, Q, S, ao, c1, c2, d["J"], nrm(M.smooth(N, 30))


def raster_uv(T, X):  # triangles with their own texture corners -> pixel index, barycentric
    n = len(T)
    xy = (X.reshape(-1, 2) * R).astype(np.float64)
    F = np.arange(3 * n, dtype=np.int32).reshape(-1, 3)
    return raster(xy, np.zeros(3 * n, np.float32), F, R, R)[1:]


if __name__ == "__main__":
    for g in sys.argv[1:] or ("male", "female"):
        V, N, Q, S, ao, c1, c2, J, Ns = attributes(g)
        z = np.load("uv.npz")
        quv = uv2(z["quv"])
        ok = (V[Q].mean(1)[:, 0] > 0) & ~np.isnan(quv[:, 0, 0])
        q, x = Q[ok], quv[ok]
        T = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
        X = np.concatenate([x[:, [0, 1, 2]], x[:, [0, 2, 3]]])
        tid, b0, b1 = raster_uv(T, X)
        px = np.where(tid >= 0)
        t = T[tid[px]]
        w = np.stack([b0[px], b1[px], 1 - b0[px] - b1[px]], 1)
        I = lambda a: np.einsum("pk,pk...->p...", w, a[t])
        log("texels", len(t))
        np.savez(
            f"px_{g}.npz",
            iy=px[0],
            ix=px[1],
            tid=tid[px].astype(np.int32),
            t=t.astype(np.int32),
            w=w.astype(np.float32),
            P=I(V).astype(np.float32),
            N=nrm(I(N)).astype(np.float32),
            Ns=nrm(I(Ns)).astype(np.float32),
            S=I(S).astype(np.float32),
            ao=I(ao).astype(np.float32),
            c1=I(c1).astype(np.float32),
            c2=I(c2).astype(np.float32),
            J=J,
        )
        log("saved")
