# the still anatomy model of the app (anatomy view, 2D map): the athlete barefoot in the anatomical position, one node per muscle and body side
import numpy as np, sys, cv2, json, subprocess, os, athlete, export
from human import Body, NJ
from rig import IDX, NAMES
from lab0 import KEYS
from export import Bin, OUT, JS

SIZE = 1.9895  # height of the models in the anatomy view, shared by both bodies so that camera and focus points fit
ZS = -0.055
POSE = lambda b: dict(
    hip=(0, b.hip - 0.0015 * b.k, b.hipmid[2]),
    arms=dict(dir=(0.40, -1, -0.02), flex=9, fore=(0.15, 0, 1), thumb=(1, 0.05, 0.32), hand="open", wrist=-4),
    legs=dict(at=(b.hw * 1.55, 0.0), yaw=15),
    head=(0, 0),
)


def posed(g, remesh=True):
    f = f"ath_{g}_fine.npz"
    if remesh or not os.path.exists(f):
        np.savez(f, **athlete.build(g, fine=True))
    r = export.raw(g, shoes=False, mesh=f)
    b = Body(g)
    o = b.solve(POSE(b))
    G, T = b.fk(o)
    t = T - np.einsum("jab,jb->ja", G, b.J)
    print("out of reach", round(o["err"] * 1000, 1), "mm")
    out = []
    for nm, (P, N, W, pr, U) in r["parts"]:
        W = W / W.sum(1, keepdims=True)
        p = P + [0, b.sole, 0]
        V = np.zeros_like(p)
        M = np.zeros_like(p)
        for j in np.where(W.max(0) > 1e-6)[0]:
            w = W[:, j : j + 1]
            V += w * (p @ G[j].T + t[j])
            M += w * (N @ G[j].T)
        M /= np.maximum(1e-9, np.linalg.norm(M, axis=1, keepdims=True))
        out.append([nm, V, M, U, W, pr])
    lo = min(q[1][:, 1].min() for q in out)
    hi = max(q[1][:, 1].max() for q in out)
    k = SIZE / (hi - lo)
    for q in out:
        q[1] = (q[1] - [0, lo, 0]) * k + [0, 0, ZS]  # the trunk stands where that of the other body stands
    print(
        "scale",
        round(k, 4),
        "box",
        np.min([q[1].min(0) for q in out], 0).round(3),
        np.max([q[1].max(0) for q in out], 0).round(3),
    )
    return r, out


def write(g, r, out, name):
    B = Bin()
    nodes = []

    def node(nm, V, N, U, pr, extras=None):
        prims = []
        T = np.concatenate([t for _, t in pr])
        u = np.unique(T)
        m = np.zeros(len(V), int)
        m[u] = np.arange(len(u))
        d = dict(
            name=nm,
            nv=len(u),
            P=B.add(V[u].astype(np.float32)),
            N=B.add(N[u].astype(np.float32)),
            U=B.add(U[u].astype(np.float32)),
            prims=[dict(mat=k, I=B.add(m[t].astype(np.uint32)), nt=len(t)) for k, t in pr],
        )
        if extras:
            d["extras"] = extras
        nodes.append(d)

    for nm, V, N, U, W, pr in out:
        if nm != "body":
            node("context-" + nm, V, N, U, pr)
            continue
        D = dict(pr)
        node("context-body", V, N, U, [("body_mat_base", D["body_mat_base"])])
        node("context-clothing", V, N, U, [("cloth_mat_base", D["cloth_mat_base"])])
        for k in KEYS:
            for s, sn in ((-1, "right"), (1, "left")):
                p = [
                    (m, D[m][(V[D[m]][:, :, 0].mean(1) * s) > 0])
                    for m in ("muscle_mat_" + k, "cloth_mat_" + k)
                    if m in D
                ]
                p = [q for q in p if len(q[1])]
                if p:
                    node(f"region-{k}-{sn}".replace("_", "-"), V, N, U, p, dict(subKey=k, side=sn))
    mats = [dict(m, rough=m.get("rough", 0.9 if m["name"].startswith("cloth") else 0.78)) for m in r["mats"]]
    mats = [dict(m, spec=0) for m in mats]
    f = os.path.join(OUT, name)
    open(f + ".bin", "wb").write(b"".join(B.b))
    json.dump(
        dict(
            name="anatomy",
            copyright="CC BY-SA 4.0. Muscle relief from Z-Anatomy / BodyParts3D; body and hair from MakeHuman (CC0). See NOTICE.txt.",
            textures=r["tex"],
            materials=mats,
            nodes=nodes,
            still=True,
            qnrm=8,
        ),
        open(f + ".json", "w"),
    )
    q = subprocess.run(["node", JS + "/skin.mjs", f + ".json", f + ".glb"], capture_output=True, text=True)
    print(q.stdout.strip()[-300:], q.stderr[-800:])
    print("nodes", len(nodes))


def flat(out):  # one mesh for the touch model and the pictures: muscle 0..26 per triangle, fabric, head/hands/feet
    V, N, U, T, lab, cl, free, part = [], [], [], [], [], [], [], []
    n = 0
    ex = [
        i
        for i, k in enumerate(NAMES)
        if k.startswith(("head", "wrist", "finger", "metacarpal", "foot", "toe", "neck03", "jaw"))
    ] + [74, 75]
    for i, (nm, v, nn, u, W, pr) in enumerate(out):
        fr = W[:, ex].sum(1) > 0.6
        V.append(v)
        N.append(nn)
        U.append(u)
        for m, t in pr:
            k = m.split("_mat_")[-1]
            T.append(t + n)
            lab.append(np.full(len(t), KEYS.index(k) + 1 if k in KEYS else 0))
            cl.append(np.full(len(t), m.startswith("cloth")))
            free.append(fr[t].all(1) | (nm != "body"))
            part.append(np.full(len(t), i))
        n += len(v)
    c = np.concatenate
    V = c(V)
    T = c(T)
    return dict(
        V=V,
        N=c(N),
        UV=c(U),
        F=T,
        lab=c(lab),
        cloth=c(cl),
        free=c(free),
        part=c(part),
        side=np.sign(V[T][:, :, 0].mean(1)).astype(int),
    )


if __name__ == "__main__":
    g = sys.argv[1]
    r, out = posed(g, "-k" not in sys.argv)
    write(g, r, out, f"still_{g}")
    np.savez(f"still_{g}.npz", **flat(out))
