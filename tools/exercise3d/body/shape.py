# final body surface of both athletes on the fine mesh, with fabric. saved per gender: V, N, W, S (signed distance inside the clothes), J, B (bare body)
import numpy as np, sys, time, mh, rig, cloth, cv2
from relief import Mesh
from female0 import level2, frames, blur, g, female, U
from rig import IDX
import heads

HEM = 0.0026
THICK = 0.0024


def sm01(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def ball(X, c, r):
    c = np.array(c)
    return np.maximum(np.exp(-((X - c) ** 2).sum(1) / r**2), np.exp(-((X - c * [-1, 1, 1]) ** 2).sum(1) / r**2))


def fabric(M, X, S, r, lift, k=25, ramp=0.012):
    """smooth sheet over X inside S>0: never below the body, lifted by its thickness"""
    w = sm01((S + 0.004) / (ramp + 0.004))[:, None]
    Y = X * (1 - w) + blur(M, X, r) * w
    N = mh.normals(Y, M.T)
    d = ((X - Y) * N).sum(1)
    d = np.maximum(d, 0)
    for _ in range(3):
        d = np.maximum(M.nmax(d) * 0.9, d)
    d = M.smooth(d, k)
    Y = Y + N * (d * w[:, 0])[:, None]
    return Y


def fair(M, X, w, it=2):
    """minimal-bending patch where w>.5, continuing the surrounding surface smoothly"""
    import scipy.sparse as sp
    from scipy.sparse.linalg import splu

    n = len(X)
    L = (sp.identity(n) - M.S).tocsr()
    B = (L.T @ L).tocsr()
    i = np.where(w > 0.5)[0]
    o = np.where(w <= 0.5)[0]
    lu = splu(B[i][:, i].tocsc())
    Y = X.copy()
    Y[i] = lu.solve(-(B[i][:, o] @ X[o]))
    return Y


def define(g, M, X, k=1.0):
    """clear muscle bellies: grooves between the single heads and the abdominal blocks"""
    F = np.load("attr.npz")["F"].astype(np.float32)
    ra = heads.ss(0.35, 0.65, F[:, heads.KEYS.index("rectus_abdominis") + 1])
    Z = blur(M, X, 3.2 if g == "male" else 7)
    X = X + (Z - X) * (ra * (0.75 if g == "male" else 1.0))[:, None]
    N = mh.normals(M.smooth(X, 6), M.T)
    h = heads.relief(g, X, F)
    h = M.smooth(np.where(ra > 0.02, h, h * k), 2)
    return X + N * h[:, None]


def male():
    m = np.load("male_rest2.npz")
    V, Q, W, J = m["V"], m["Q"], m["W"], m["J"]
    M = Mesh(V, Q)
    N = mh.normals(V, M.T)
    a = g(W, "upperarm", "lowerarm", "wrist", "finger", "metacarpal")
    S = np.where(a < 0.5, cloth.male(V, N, 0.02), -1)
    w = np.clip(
        1.2 * ball(V, [0, 0.985, 0.05], 0.07) + 0.9 * ball(V, [0.098, 1.402, 0.10], 0.026) * (V[:, 2] > 0.02), 0, 1
    )
    V = V + (blur(M, V, 7) - V) * w[:, None]
    V = define("male", M, V)
    return M, V, W, J, S, fabric(M, V, S, 5, THICK)


def calm(M, W, w):  # the front of the top moves with the ribcage, less with the arms
    from rig import IDX

    W = W.copy()
    q = np.clip(M.smooth(w, 12) * 0.8, 0, 0.8)
    for sd in "LR":
        for n in ("upperarm01", "upperarm02", "shoulder01", "clavicle"):
            i = IDX[n + "." + sd]
            m = W[:, i] * q
            W[:, i] -= m
            W[:, IDX["spine01"]] += m * 0.5
            W[:, IDX["spine02"]] += m * 0.5
    return W


def fem(gain=0.92):
    V = female()
    J, _ = rig.heads(V)
    m = np.load("male_rest2.npz")
    Q, W = m["Q"], m["W"]
    F2 = level2(V)
    M = Mesh(F2, Q)
    d = np.load("male_detail.npz")["d"] * [0, 0, 1]
    l = np.linalg.norm(d, axis=1)
    d = M.smooth(d * np.minimum(1, 0.016 / np.maximum(l, 1e-9))[:, None], 1)
    nk = np.clip(g(W, "neck") * 1.5, 0, 1)[:, None]
    d = d + (M.smooth(d, 25) - d) * nk
    from lms import LM

    c = V[LM["nip_l"]]
    c = c * [1, 1, 1]
    r = np.minimum(np.linalg.norm(F2 - c, axis=1), np.linalg.norm(F2 - c * [-1, 1, 1], axis=1))
    F2 = fair(M, F2, (r < 0.054).astype(float))
    N0 = mh.normals(F2, M.T)
    a = g(W, "upperarm", "lowerarm", "wrist", "finger", "metacarpal")
    top, sh = cloth.female(F2, N0, 0.02)
    top = np.where((a < 0.5) & (g(W, "head", "neck02", "neck03") < 0.35), top, -1)
    S = np.maximum(top, sh)
    k = gain * (1 - np.clip(1.5 * g(W, "head", "neck03", "finger", "metacarpal", "toe"), 0, 1))
    k *= 1 - 0.55 * np.clip(g(W, "neck"), 0, 1)
    pit = F2[4 * 0 + np.argmin(((F2 - [0.135, 1.20, -0.02]) ** 2).sum(1))]
    sj = J[IDX["upperarm01.L"]]
    pit = sj + [-0.018, -0.085, 0]
    pk = sj + [-0.008, -0.055, -0.03]
    k *= 1 - np.clip(1.6 * ball(F2, pit, 0.05) + 1.8 * ball(F2, pk, 0.06), 0, 1)
    wst = np.exp(-(((np.abs(F2[:, 0]) - 0.125) / 0.055) ** 2 + ((F2[:, 1] - 0.985) / 0.045) ** 2))
    k *= 1 - 0.9 * np.clip(1.6 * wst, 0, 1)
    k *= 1 + 0.45 * np.clip(1.3 * np.exp(-((F2[:, 0] / 0.075) ** 2 + ((F2[:, 1] - 1.02) / 0.09) ** 2)), 0, 1) * (
        N0[:, 2] > 0.2
    )
    k *= 1 - sm01((top + 0.012) / 0.022)
    k = M.smooth(k, 20)
    X = F2 + np.einsum("vab,vb->va", frames(M, blur(M, F2, 4)), d) * k[:, None]
    w = np.clip(1.3 * ball(X, pit, 0.042) + 1.2 * ball(X, pk, 0.045), 0, 1)
    X = X + (blur(M, X, 6) - X) * w[:, None]
    el = J[IDX["lowerarm01.L"]]
    w = np.clip(0.8 * ball(X, el, 0.045), 0, 1)
    X = X + (blur(M, X, 2.5) - X) * w[:, None]
    w = np.clip(1.5 * wst, 0, 1) * (a < 0.5)
    X = X + (blur(M, X, 6) - X) * w[:, None]
    X = define("female", M, X, np.clip(k / gain, 0, 1))
    e = sm01((top + 0.006) / 0.012)[:, None]
    X1 = X + (M.smooth(X, 14) - X) * e
    Y = fabric(M, X1, top, 13, THICK, 60, 0.042)
    Y = fair(M, Y, (r < 0.050).astype(float))
    q = np.clip(1.15 * ball(Y, c, 0.075), 0, 1) * sm01((top - 0.004) / 0.02)
    Y = Y + (blur(M, Y, 13) - Y) * (0.85 * q)[:, None]
    Y = Y + mh.normals(Y, M.T) * (0.004 * q)[:, None]
    q = np.clip(1.4 * ball(Y, [0.012, 1.353, 0.045], 0.024), 0, 1)
    Y = Y + (blur(M, Y, 3) - Y) * q[:, None]
    from chest import dome

    Y, cw = dome(Y, (a < 0.45) & (g(W, "head", "neck") < 0.3), h=0.042, tc=32.0)
    w = np.clip(1.4 * ball(Y, [0, 0.988, 0.11], 0.032), 0, 1)
    Y = Y + (blur(M, Y, 3.5) - Y) * w[:, None]
    W = calm(M, W, cw)
    Y = fabric(M, Y, sh, 6, THICK)
    kb = J[IDX["lowerleg01.L"]] + [0, 0, -0.045]
    w = np.clip(1.2 * ball(Y, kb, 0.035), 0, 1)
    Y = Y + (blur(M, Y, 3) - Y) * w[:, None]
    return M, X, W, J, S, Y


if __name__ == "__main__":
    t0 = time.time()
    from clay import view

    out = []
    for n, f in [x for x in (("male", male), ("female", fem)) if len(sys.argv) < 2 or x[0] in sys.argv[1:]]:
        M, B, W, J, S, Y = f()
        V = 0.5 * (Y + Y[np.load("male_rest2.npz")["mirror"]] * [-1, 1, 1])
        N = mh.normals(V, M.T)
        np.savez(f"shape_{n}.npz", V=V, N=N, W=W, J=J, S=S, B=B, Q=M.Q)
        C = np.tile([232.0, 232, 232], (len(V), 1))
        C[S > 0] = (78, 72, 70)
        print(n, round(time.time() - t0, 1))
        h = V[:, 1].max()
        out.append(
            np.concatenate(
                [view(V, N, M.T, y, 470, 940, 0, h / 2, h / 2 * 1.03, C=C) for y in (0, 40, 90, 140, 180)], 1
            )
        )
        cy = J[IDX["upperarm01.L"]][1] - 0.1
        cv2.imwrite(
            f"sc_{n}.png",
            np.concatenate(
                [
                    view(V, N, M.T, y, 700, 700, cx, cy, 0.2, pitch=p, C=C)
                    for y, p, cx in ((20, 0, 0.07), (75, 10, 0), (180, 0, -0.1), (215, 0, -0.1))
                ],
                1,
            ),
        )
    cv2.imwrite("sh2_" + "_".join(sys.argv[1:]) + ".png", np.concatenate(out, 1))
