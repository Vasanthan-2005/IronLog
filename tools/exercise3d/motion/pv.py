# fast pictures of posed athletes (with hair and shoes) and equipment
import numpy as np, cv2, functools
from clay import view
from human import Body, NJ
from rig import DATA


@functools.lru_cache(None)
def mesh(g):
    d = np.load(f"{DATA}/athlete_{g}.npz")
    m = {k: d[k] for k in ("P", "N", "ji")}
    w = d["jw"].astype(float)
    m.update(jw=w / w.sum(1, keepdims=True), T=d["T"].astype(int), C=d["C"][d["ci"].ravel()].astype(float))
    return m


@functools.lru_cache(None)
def body(g):
    return Body(g)


def skin(g, o):
    b = body(g)
    m = mesh(g)
    G, P = b.fk(o)
    t = P - np.einsum("jab,jb->ja", G, b.J)
    V = np.zeros_like(m["P"])
    N = np.zeros_like(m["P"])
    p = m["P"] + [0, b.sole, 0]
    for k in range(4):
        j = m["ji"][:, k]
        w = m["jw"][:, k : k + 1]
        V += w * (np.einsum("vab,vb->va", G[j], p) + t[j])
        N += w * np.einsum("vab,vb->va", G[j], m["N"])
    return V, N / np.maximum(1e-9, np.linalg.norm(N, axis=1, keepdims=True))


def scene(g, o, props=()):  # props: list of (verts, normals, tris, tri colours)
    m = mesh(g)
    V, N = skin(g, o)
    Vs, Ns, Ts, Cs = [V], [N], [m["T"]], [m["C"]]
    n = len(V)
    for v, nn, t, c in props:
        Vs.append(v)
        Ns.append(nn)
        Ts.append(t + n)
        Cs.append(np.broadcast_to(c, (len(t), 3)))
        n += len(v)
    return np.concatenate(Vs), np.concatenate(Ns), np.concatenate(Ts), np.concatenate(Cs)


def shot(sc, yaw, pitch=8, w=300, h=360, box=None):
    V, N, T, C = sc
    a = np.radians(yaw)
    b = np.radians(pitch)
    R = np.array([[1, 0, 0], [0, np.cos(b), -np.sin(b)], [0, np.sin(b), np.cos(b)]]) @ np.array(
        [[np.cos(a), 0, -np.sin(a)], [0, 1, 0], [np.sin(a), 0, np.cos(a)]]
    )
    q = (V if box is None else box) @ R.T
    lo, hi = q.min(0), q.max(0)
    half = max((hi[1] - lo[1]) / 2, (hi[0] - lo[0]) / 2 * h / w) * 1.06
    cx, cy = (lo + hi)[:2] / 2
    return view(V @ R.T, N @ R.T, T, 0, w, h, cx, cy, half, C=C)
