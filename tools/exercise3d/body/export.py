# athlete -> GLB (skeleton, body with one part per muscle, hair, eyes, shoes)
import numpy as np, json, subprocess, sys, cv2, mh, rig, parts, os
from athlete import MATS
from rig import NAMES, PARENT, IDX
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "out")
JS = os.path.join(OUT, "..", "js")
BODY = dict(
    female=dict(gender="female", muscle=0.70, weight=0.42, height=0.5, prop=0.9, cup=0.55, firm=0.6),
    male=dict(gender="male", muscle=1, weight=0.5, height=0.6, prop=1),
)


class Bin:
    def __init__(s):
        s.b = []
        s.n = 0

    def add(s, a):
        a = np.ascontiguousarray(a)
        d = a.tobytes()
        o = s.n
        pad = (-len(d)) % 8
        s.b.append(d + b"\0" * pad)
        s.n += len(d) + pad
        return o


def top4(W):
    i = np.argsort(-W, 1)[:, :4]
    w = np.take_along_axis(W, i, 1)
    w = w / w.sum(1, keepdims=True)
    q = np.floor(w * 255 + 0.5).astype(int)
    q[:, 0] += 255 - q.sum(1)
    return i.astype(np.uint8), q.astype(np.uint8)


def norm(V, F):
    return mh.normals(V, F).astype(np.float32)


def smooth_uv_mesh(V, T, F, FT, W):  # one vertex per (point, texture corner)
    N = norm(V, F)
    k = np.c_[F.ravel(), FT.ravel()]
    u, i = np.unique(k, axis=0, return_inverse=True)
    return V[u[:, 0]], N[u[:, 0]], np.c_[T[u[:, 1], 0], 1 - T[u[:, 1], 1]], W[u[:, 0]], i.reshape(-1, 3)


def clip_below(V, N, U, W, F, y):  # keep what is below a height
    from athlete import Cut

    c = Cut(F, np.unique(np.round(V, 7), axis=0, return_inverse=True)[1].ravel(), dict(V=V, N=N, U=U, W=W))
    f = c.split(y - V[:, 1], eps=0.02)
    A = c.A
    k = (y - A["V"][c.T][:, :, 1]).mean(1) > 0
    return A["V"], A["N"], A["U"], A["W"], c.T[k]


GLINT = ((0.675, 0.262), (0.320, 0.673))  # a small light in each eye


def dark(c, s=0.42, k=0.62):
    m = c.mean(2, keepdims=True)
    return (m + (c - m) * k) * s  # dark brown, less red (hair and iris)


def palette_png(a, p, size):  # small PNG with transparency
    a = a.astype(np.float32)
    a[:, :, :3] = dark(a[:, :, :3])
    al = a[:, :, 3:] / 255
    pre = np.concatenate([a[:, :, :3] * al, a[:, :, 3:]], 2)
    s = cv2.resize(pre, (size, size), interpolation=cv2.INTER_AREA)
    wide = cv2.GaussianBlur(pre, (0, 0), 6 * a.shape[0] / 1024)
    wide = cv2.resize(wide, (size, size), interpolation=cv2.INTER_AREA)
    f = lambda q: q[:, :, :3] / np.maximum(q[:, :, 3:] / 255, 0.02)
    c = np.where(s[:, :, 3:] > 25, f(s), f(wide))
    o = np.dstack([c[:, :, ::-1], np.clip(s[:, :, 3] * 1.15, 0, 255)]).clip(0, 255).astype(np.uint8)
    Image.fromarray(o, "RGBA").quantize(256, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE).save(
        p, optimize=True
    )


from rig import straight


def raw(g, shoes=True, mesh=None):
    """all parts of an athlete in the rest pose, before they are written to a file"""
    m = np.load(mesh or f"ath_{g}.npz")
    VB = mh.body(**BODY[g])
    bm = mh.base()[4] == "body"
    y0 = VB[np.unique(mh.base()[2][bm]), 1].min()
    fx = lambda V: (V - [0, y0, 0]) * 0.1
    J = straight(m["J"])
    H = J[:, 1].max()
    mats = []
    tex = {}
    # two more joints for the ponytail
    names = NAMES + ["pony1", "pony2"]
    par = PARENT + [IDX["head"], len(NAMES)]
    hv, ht, hf, hft, hw, _ = parts.fit("hair", "short02" if g == "male" else "ponytail01", VB)
    hv = fx(hv)
    hk = J[IDX["head"]]
    pj = np.array([[0, hk[1] + 0.075, hk[2] - 0.10], [0, hk[1] - 0.02, hk[2] - 0.14]])
    if g == "female":
        tail = hv[:, 2] < hk[2] - 0.075
        b = hv[(hv[:, 1] < hk[1] - 0.06)]
        print(
            "hair box",
            hv.min(0).round(3),
            hv.max(0).round(3),
            "head joint",
            hk.round(3),
            "low part",
            b.min(0).round(3),
            b.max(0).round(3),
        )
    JJ = np.vstack([J, pj])
    T, mt = m["T"], m["mat"]
    P, N, U, W, S = m["P"], m["N"], m["uv"], m["W"], m["S"]
    W = np.c_[W, np.zeros((len(W), 2))]
    PV = []

    def node(nm, P, N, U, W, prims):
        PV.append((nm, (P, N, W, prims, U)))

    if shoes:
        sv, st, sf, sft, sw, _ = parts.fit("clothes", "shoes05", VB)
        sv = fx(sv)
        sm = smooth_uv_mesh(sv, st, sf, sft, sw)
        top = 0.118 * H / 1.75
        sP, sN, sU, sW, sF = clip_below(*sm, top)
        sole = sP[np.unique(sF), 1].min()
        T_ = P[T][:, :, 1].max(1) < top - 0.040
        feet = T[T_]
        T, mt = T[~T_], mt[~T_]
        print("shoe sole", round(float(sole), 4), "top", round(top, 3))
        u = np.unique(sF)
        r = np.zeros(len(sP), int)
        r[u] = np.arange(len(u))
        sP, sN, sU, sF = sP[u], sN[u], sU[u], r[sF]
        sW = np.zeros((len(sP), 74))
        for q, sg in (("L", 1), ("R", -1)):
            a_, t_ = J[IDX["foot." + q]], J[IDX["toe." + q]]
            d_ = (t_ - a_) * [1, 0, 1]
            d_ /= np.linalg.norm(d_)
            w = np.clip(((sP - t_) @ d_ + 0.014) / 0.036, 0, 1)
            w = w * w * (3 - 2 * w)
            k_ = sP[:, 0] * sg > 0
            sW[k_, IDX["toe." + q]] = w[k_]
            sW[k_, IDX["foot." + q]] = 1 - w[k_]
        node("shoes", sP, sN, sU, np.c_[sW, np.zeros((len(sW), 2))], [("prop_shoes", sF)])
        mats.append(dict(name="prop_shoes", tex="shoes", rough=0.6, spec=0.3, double=True))
        a = parts.img("clothes", "shoes05", "shoes05_diffuse.png")[:, :, :3]
        cv2.imwrite(OUT + "/shoes.jpg", cv2.resize(a, (512, 512), interpolation=cv2.INTER_AREA), [1, 86])
        tex["shoes"] = OUT + "/shoes.jpg"
    if shoes:
        u = np.unique(feet)
        r = np.zeros(len(P), int)
        r[u] = np.arange(len(u))
        node("feet", P[u], N[u], U[u], W[u], [("body_mat_base", r[feet])])
    u = np.unique(T)
    r = np.zeros(len(P), int)
    r[u] = np.arange(len(u))
    node("body", P[u], N[u], U[u], W[u], [(MATS[k], r[T[mt == k]]) for k in np.unique(mt)])
    mats += [dict(name=MATS[k], tex="surface") for k in np.unique(mt)]
    tex["surface"] = os.path.abspath(f"tex_{g}.jpg")
    ev, et, ef, eft, ew, _ = parts.fit("eyes", "low-poly", VB)
    eP, eN, eU, eW, eF = smooth_uv_mesh(fx(ev), et, ef, eft, ew)
    node("eyes", eP, eN, eU, np.c_[eW, np.zeros((len(eW), 2))], [("prop_eyes", eF)])
    a = parts.img("eyes", "materials", "brown_eye.png")[:, :, :3].astype(np.float32)
    m = a.mean(2, keepdims=True)
    iris = np.clip((a.max(2, keepdims=True) - a.min(2, keepdims=True) - 25) / 40, 0, 1)
    a = a * (1 - iris) + m * np.array([0.62, 1.0, 1.42]) * 1.25 * iris
    yy, xx = np.mgrid[0 : a.shape[0], 0 : a.shape[1]] / a.shape[0]
    a = (
        a
        + (245 - a)
        * sum(np.exp(-((((xx - cx) ** 2 + (yy - cy) ** 2) / 0.013**2) ** 2)) for cx, cy in GLINT)[:, :, None]
        * 0.9
    )
    cv2.imwrite(
        OUT + "/eyes.jpg",
        cv2.resize(a.clip(0, 255).astype(np.uint8), (256, 256), interpolation=cv2.INTER_AREA),
        [1, 88],
    )
    tex["eyes"] = OUT + "/eyes.jpg"
    mats.append(dict(name="prop_eyes", tex="eyes", rough=0.25, spec=0.6))
    W2 = np.zeros((len(hv), 76))
    W2[:, IDX["head"]] = 1
    if g == "female":
        a = np.clip((hk[2] - 0.085 - hv[:, 2]) / 0.03, 0, 1) * np.clip((hk[1] + 0.10 - hv[:, 1]) / 0.03, 0, 1)
        b = np.clip((hk[1] + 0.0 - hv[:, 1]) / 0.10, 0, 1) * a
        W2[:, IDX["head"]] = 1 - a
        W2[:, 74] = a - b
        W2[:, 75] = b
    else:
        W2[:, :74] = hw
    hP, hN, hU, hW, hF = smooth_uv_mesh(hv, ht, hf, hft, W2)
    hn = "short02" if g == "male" else "ponytail01"
    node("hair", hP, hN, hU, hW, [("prop_hair", hF)])
    palette_png(parts.img("hair", hn, hn + "_diffuse.png"), OUT + f"/hair_{g}.png", 1024)
    tex["hair"] = OUT + f"/hair_{g}.png"
    mats.append(dict(name="prop_hair", tex="hair", alpha="MASK", cutoff=0.42, double=True, rough=0.7, spec=0.15))
    js = [
        dict(name=n, parent=p, h=JJ[i].tolist(), t=(JJ[i] - (JJ[p] if p >= 0 else 0)).tolist())
        for i, (n, p) in enumerate(zip(names, par))
    ]
    return dict(parts=PV, mats=mats, tex=tex, joints=js)


def build(g, shoes=True):
    r = raw(g, shoes)
    PV, mats, tex, js = r["parts"], r["mats"], r["tex"], r["joints"]
    B = Bin()
    nodes = []
    for nm, (P, N, W, prims, U) in PV:
        i, w = top4(W)
        nodes.append(
            dict(
                name=nm,
                nv=len(P),
                P=B.add(P.astype(np.float32)),
                N=B.add(N.astype(np.float32)),
                U=B.add(U.astype(np.float32)),
                J=B.add(i),
                W=B.add(w),
                prims=[dict(mat=k, I=B.add(t.astype(np.uint32)), nt=len(t)) for k, t in prims],
            )
        )
    PV = [q for q in PV if q[0] != "feet"]
    PP, NN_, JI, JW, TT, CC = [], [], [], [], [], []  # the quick preview always wears shoes
    for nm, a_ in PV:
        P_, N_, W_, pr, _ = a_
        i_, w_ = top4(W_)
        PP.append(P_)
        NN_.append(N_)
        JI.append(i_)
        JW.append(w_ / 255.0)
    for (nm, a_), of in zip(PV, np.cumsum([0] + [len(a[1][0]) for a in PV])[:-1]):
        for k, t in a_[3]:
            TT.append(t + of)
            CC.append(
                np.tile(
                    (
                        (62, 58, 57)
                        if k.startswith("cloth")
                        else (
                            (30, 42, 62)
                            if k == "prop_hair"
                            else (
                                (190, 190, 186)
                                if k == "prop_shoes"
                                else (60, 60, 60) if k == "prop_eyes" else (212, 212, 214)
                            )
                        )
                    ),
                    (len(t), 1),
                )
            )
    np.savez(
        f"pv_{g}.npz",
        P=np.concatenate(PP),
        N=np.concatenate(NN_),
        ji=np.concatenate(JI),
        jw=np.concatenate(JW),
        T=np.concatenate(TT),
        C=np.concatenate(CC).astype(float),
    )
    f = OUT + f"/athlete_{g}"
    open(f + ".bin", "wb").write(b"".join(B.b))
    json.dump(
        dict(
            name="athlete_" + g,
            copyright="CC BY-SA 4.0. Muscle relief from Z-Anatomy / BodyParts3D; body, hair and shoes from MakeHuman (CC0).",
            textures=tex,
            materials=mats,
            joints=js,
            nodes=nodes,
        ),
        open(f + ".json", "w"),
    )
    r = subprocess.run(["node", JS + "/skin.mjs", f + ".json", f + ".glb"], capture_output=True, text=True)
    print(r.stdout.strip(), r.stderr[-1500:])


if __name__ == "__main__":
    for g in sys.argv[1:] or ("male", "female"):
        build(g)
