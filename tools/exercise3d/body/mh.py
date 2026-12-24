# MakeHuman base mesh (CC0): load, apply shape targets, joints, weights
import numpy as np, json, os, functools

D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "dl", "mh", "makehuman", "data")


@functools.lru_cache(None)
def base():
    V = []
    VT = []
    F = []
    FT = []
    G = []
    g = ""
    groups = []
    for l in open(os.path.join(D, "3dobjs", "base.obj")):
        if l[:2] == "v ":
            V.append([float(x) for x in l.split()[1:4]])
        elif l[:3] == "vt ":
            VT.append([float(x) for x in l.split()[1:3]])
        elif l[:2] == "g ":
            g = l[2:].strip()
        elif l[:2] == "f ":
            p = [q.split("/") for q in l.split()[1:]]
            a = [int(q[0]) - 1 for q in p]
            b = [int(q[1]) - 1 if len(q) > 1 and q[1] else -1 for q in p]
            if len(a) == 3:
                a.append(a[0])
                b.append(b[0])
            F.append(a)
            FT.append(b)
            G.append(g)
    return np.array(V), np.array(VT), np.array(F), np.array(FT), np.array(G)


@functools.lru_cache(None)
def target(name):
    p = os.path.join(D, "targets", name + ".target")
    I = []
    X = []
    for l in open(p):
        if l[:1] in "#\n" or not l.strip():
            continue
        s = l.split()
        I.append(int(s[0]))
        X.append([float(x) for x in s[1:4]])
    return np.array(I, int), np.array(X).reshape(-1, 3)


def apply(V, name, w):
    if abs(w) < 1e-6:
        return
    i, x = target(name)
    V[i] += w * x


_two = lambda n, w: [("eyes/l-" + n, w), ("eyes/r-" + n, w)]
# a softer, oval face with a relaxed brow for the female athlete
FACE = [
    ("head/head-oval", 0.20),
    ("chin/chin-width-decr", 0.45),
    ("chin/chin-bones-decr", 0.55),
    ("chin/chin-triangle", 0.25),
    ("chin/chin-jaw-drop-decr", 0.25),
    ("eyebrows/eyebrows-angle-up", 1.1),
    ("eyebrows/eyebrows-trans-up", 0.35),
    *_two("eye-scale-incr", 0.45),
    *_two("eye-height2-incr", 0.35),
    *_two("eye-height1-incr", 0.2),
    *_two("eye-height3-incr", 0.2),
    *_two("eye-corner2-up", 0.15),
    ("mouth/mouth-upperlip-volume-incr", 0.45),
    ("mouth/mouth-lowerlip-volume-incr", 0.35),
    ("mouth/mouth-angles-up", 0.40),
    ("mouth/mouth-cupidsbow-incr", 0.25),
    ("nose/nose-scale-horiz-decr", 0.35),
    ("nose/nose-point-width-decr", 0.30),
    ("nose/nose-nostrils-width-decr", 0.30),
    ("nose/nose-volume-decr", 0.25),
    ("nose/nose-base-up", 0.15),
    ("cheek/l-cheek-bones-incr", 0.25),
    ("cheek/r-cheek-bones-incr", 0.25),
]


def body(
    gender, muscle=1.0, weight=0.5, height=0.5, prop=0.5, race=(("caucasian", 1.0),), cup=0.5, firm=0.5, extra=None
):
    """muscle, weight, height, prop, cup, firm in 0..1 (0.5 = average) like the sliders in MakeHuman"""
    V = base()[0].copy()
    mus = [
        ("minmuscle", max(0, 1 - 2 * muscle)),
        ("averagemuscle", 1 - abs(2 * muscle - 1)),
        ("maxmuscle", max(0, 2 * muscle - 1)),
    ]
    wei = [
        ("minweight", max(0, 1 - 2 * weight)),
        ("averageweight", 1 - abs(2 * weight - 1)),
        ("maxweight", max(0, 2 * weight - 1)),
    ]
    for r, w in race:
        apply(V, f"macrodetails/{r}-{gender}-young", w)
    for m, wm in mus:
        for q, wq in wei:
            w = wm * wq
            if w <= 0:
                continue
            apply(V, f"macrodetails/universal-{gender}-young-{m}-{q}", w)
            for n, wh in (("minheight", max(0, 1 - 2 * height)), ("maxheight", max(0, 2 * height - 1))):
                apply(V, f"macrodetails/height/{gender}-young-{m}-{q}-{n}", w * wh)
            for n, wp in (("uncommonproportions", max(0, 1 - 2 * prop)), ("idealproportions", max(0, 2 * prop - 1))):
                apply(V, f"macrodetails/proportions/{gender}-young-{m}-{q}-{n}", w * wp)
            if gender == "female":
                for c, wc in (
                    ("mincup", max(0, 1 - 2 * cup)),
                    ("averagecup", 1 - abs(2 * cup - 1)),
                    ("maxcup", max(0, 2 * cup - 1)),
                ):
                    for f, wf in (
                        ("minfirmness", max(0, 1 - 2 * firm)),
                        ("averagefirmness", 1 - abs(2 * firm - 1)),
                        ("maxfirmness", max(0, 2 * firm - 1)),
                    ):
                        if c == "averagecup" and f == "averagefirmness":
                            continue
                        if wc * wf > 0:
                            apply(V, f"breast/female-young-{m}-{q}-{c}-{f}", w * wc * wf)
    for n, w in (FACE if gender == "female" else ()) if extra is None else extra:
        apply(V, n, w)
    return V


def tris(F):
    return np.concatenate([F[:, [0, 1, 2]], F[F[:, 3] != F[:, 0]][:, [0, 2, 3]]])


def normals(V, F):
    n = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    N = np.zeros_like(V)
    for k in range(3):
        np.add.at(N, F[:, k], n)
    return N / np.maximum(1e-12, np.linalg.norm(N, axis=1, keepdims=True))


def subdivide(V, F, attrs=()):
    """one Catmull-Clark step on quads; attrs are linear per-vertex arrays (same indexing)"""
    n = len(V)
    E = np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 3]], F[:, [3, 0]]])
    Es = np.sort(E, 1)
    u, inv, cnt = np.unique(Es, axis=0, return_inverse=True, return_counts=True)
    inv = inv.ravel()
    ne = len(u)
    nf = len(F)
    fp = V[F].mean(1)
    em = V[u].mean(1)
    ef = np.zeros((ne, 3))
    np.add.at(ef, inv, np.tile(fp, (4, 1)))
    bd = cnt == 1
    ep = np.where(bd[:, None], em, (V[u].sum(1) + ef) / 4)
    val = np.zeros(n)
    np.add.at(val, F.ravel(), 1)
    Q = np.zeros((n, 3))
    np.add.at(Q, F.ravel(), np.repeat(fp, 4, 0))
    ev = np.zeros(n)
    R = np.zeros((n, 3))
    np.add.at(ev, u.ravel(), 1)
    np.add.at(R, u.ravel(), np.repeat(em, 2, 0))
    vp = np.where(
        (val > 0)[:, None],
        (Q / np.maximum(val, 1)[:, None] + 2 * R / np.maximum(ev, 1)[:, None] + (val - 3)[:, None] * V)
        / np.maximum(val, 1)[:, None],
        V,
    )
    onb = np.zeros(n, bool)
    onb[u[bd].ravel()] = True
    Rb = np.zeros((n, 3))
    np.add.at(Rb, u[bd].ravel(), np.repeat(em[bd], 2, 0))
    vp[onb] = V[onb] * 0.5 + Rb[onb] * 0.25
    W = np.concatenate([vp, ep, fp])
    f = np.arange(nf)
    e = [n + inv[k * nf : (k + 1) * nf] for k in range(4)]
    c = n + ne + f
    NF = np.concatenate(
        [
            np.stack([F[:, 0], e[0], c, e[3]], 1),
            np.stack([F[:, 1], e[1], c, e[0]], 1),
            np.stack([F[:, 2], e[2], c, e[1]], 1),
            np.stack([F[:, 3], e[3], c, e[2]], 1),
        ]
    )
    return W, NF, [np.concatenate([a, a[u].mean(1), a[F].mean(1)]) for a in attrs]
