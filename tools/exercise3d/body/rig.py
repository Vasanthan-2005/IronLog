# reduced skeleton (74 joints) on the MakeHuman base mesh, linear blend skinning
import json, numpy as np, os, functools, mh

SK = json.load(open(os.path.join(mh.D, "rigs", "default.mhskel")))
WT = json.load(open(os.path.join(mh.D, "rigs", "default_weights.mhw")))["weights"]
CORE = ["root", "spine05", "spine04", "spine03", "spine02", "spine01", "neck01", "neck02", "neck03", "head"]
SIDE = (
    ["clavicle", "shoulder01", "upperarm01", "upperarm02", "lowerarm01", "lowerarm02", "wrist"]
    + [f"metacarpal{i}" for i in range(1, 5)]
    + [f"finger{i}-{j}" for i in range(1, 6) for j in range(1, 4)]
    + ["upperleg01", "upperleg02", "lowerleg01", "lowerleg02", "foot", "toe"]
)
NAMES = CORE + [f"{b}.{s}" for s in "LR" for b in SIDE]
IDX = {n: i for i, n in enumerate(NAMES)}


def straight(J):  # twist joints exactly on the line between the main joints
    import numpy as np

    J = np.array(J, float)
    for s in "LR":
        for a, m, b in (
            ("upperarm01", "upperarm02", "lowerarm01"),
            ("lowerarm01", "lowerarm02", "wrist"),
            ("upperleg01", "upperleg02", "lowerleg01"),
            ("lowerleg01", "lowerleg02", "foot"),
        ):
            A, M, B = (J[IDX[n + "." + s]] for n in (a, m, b))
            d = B - A
            J[IDX[m + "." + s]] = A + d * ((M - A) @ d) / (d @ d)
    return J


def _parent(n):
    if n.startswith("toe."):
        return "foot." + n[-1]
    p = SK["bones"][n]["parent"]
    while p is not None and p not in IDX:
        p = SK["bones"][p]["parent"]
    return p


PARENT = [-1 if _parent(n) is None else IDX[_parent(n)] for n in NAMES]


def owner(b):  # which kept joint takes the weights of a dropped bone
    if b.startswith("toe"):
        return "toe." + b[-1]
    while b not in IDX:
        b = SK["bones"][b]["parent"]
    return b


def joint(V, name):
    return V[np.array(SK["joints"][name])].mean(0)


def heads(V):
    J = np.zeros((len(NAMES), 3))
    T = np.zeros((len(NAMES), 3))
    for i, n in enumerate(NAMES):
        if n.startswith("toe."):
            s = n[-1]
            J[i] = np.mean([joint(V, f"toe{k}-1.{s}____head") for k in range(1, 6)], 0)
            T[i] = np.mean([joint(V, f"toe{k}-{2 if k==1 else 3}.{s}____tail") for k in range(1, 6)], 0)
        else:
            J[i] = joint(V, n + "____head")
            T[i] = joint(V, n + "____tail")
    return J, T


@functools.lru_cache(None)
def weights():
    W = np.zeros((len(mh.base()[0]), len(NAMES)))
    for b, l in WT.items():
        o = IDX[owner(b)]
        a = np.array(l)
        W[a[:, 0].astype(int), o] += a[:, 1]
    s = W.sum(1)
    W[s > 0] /= s[s > 0][:, None]
    return W


def fk(J, R, root=(0, 0, 0), S=None):
    """R: local 3x3 per joint in world-aligned rest axes. returns global 3x4 (maps rest point -> posed point)"""
    n = len(NAMES)
    G = np.zeros((n, 3, 3))
    P = np.zeros((n, 3))
    for i in range(n):
        p = PARENT[i]
        if p < 0:
            G[i] = R[i]
            P[i] = J[i] + np.array(root)
        else:
            G[i] = G[p] @ R[i]
            P[i] = P[p] + G[p] @ (J[i] - J[p])
    return G, P


def skin(V, J, G, P, W):
    A = np.einsum("vj,jab->vab", W, G)
    t = np.einsum("vj,ja->va", W, P - np.einsum("jab,jb->ja", G, J))
    return np.einsum("vab,vb->va", A, V) + t


if __name__ == "__main__":
    V = mh.body("male", muscle=1, weight=0.5, height=0.6, prop=1) * 0.1
    u = np.unique(mh.base()[2][mh.base()[4] == "body"])
    V[:, 1] -= V[u, 1].min()
    J, T = heads(V)
    for i, n in enumerate(NAMES):
        if not n.endswith(".R"):
            print(n, "<-", NAMES[PARENT[i]] if PARENT[i] >= 0 else None, J[i].round(3), "->", T[i].round(3))
    print(len(NAMES), "body verts", len(u), "unweighted", (weights()[u].sum(1) == 0).sum())
