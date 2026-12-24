# add-ons from the CC0 pack fitted to a body: hair, eyes, shoes
import numpy as np, os, mh, rig, cv2

SYS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "dl", "sys")


def obj(p):
    V, T, F, FT = [], [], [], []
    for l in open(p, errors="ignore"):
        s = l.split()
        if not s:
            continue
        if s[0] == "v":
            V.append([float(x) for x in s[1:4]])
        elif s[0] == "vt":
            T.append([float(x) for x in s[1:3]])
        elif s[0] == "f":
            q = [x.split("/") for x in s[1:]]
            a = [int(x[0]) - 1 for x in q]
            b = [int(x[1]) - 1 for x in q]
            for k in range(1, len(a) - 1):
                F.append([a[0], a[k], a[k + 1]])
                FT.append([b[0], b[k], b[k + 1]])
    return np.array(V), np.array(T), np.array(F), np.array(FT)


def fit(kind, name, VB):
    """VB: base mesh vertices in decimetres (all, with helpers). returns verts, uv, faces, face-uv, weights per joint, hidden base vertices"""
    d = os.path.join(SYS, kind, name)
    sc = {}
    rows = []
    dele = []
    mode = ""
    ob = None
    for l in open(os.path.join(d, name + ".mhclo"), errors="ignore"):
        s = l.split()
        if not s or s[0].startswith("#"):
            continue
        if s[0] == "obj_file":
            ob = s[1]
        elif s[0] in ("x_scale", "y_scale", "z_scale"):
            sc[s[0][0]] = (int(s[1]), int(s[2]), float(s[3]))
        elif s[0] == "verts":
            mode = "v"
        elif s[0] == "delete_verts":
            mode = "d"
        elif mode == "v" and (s[0].isdigit()):
            rows.append([float(x) for x in s] + ([0.0] * (9 - len(s)) if len(s) > 1 else []))
        elif mode == "d":
            i = 0
            while i < len(s):
                if i + 2 < len(s) and s[i + 1] == "-":
                    dele += range(int(s[i]), int(s[i + 2]) + 1)
                    i += 3
                else:
                    dele.append(int(s[i]))
                    i += 1

    _, T, F, FT = obj(os.path.join(d, ob))
    W0 = rig.weights()
    k = np.array([abs(VB[sc[a][0], i] - VB[sc[a][1], i]) / sc[a][2] if a in sc else 1.0 for i, a in enumerate("xyz")])
    V = np.zeros((len(rows), 3))
    W = np.zeros((len(rows), W0.shape[1]))
    for n, r in enumerate(rows):
        if len(r) == 1:
            V[n] = VB[int(r[0])]
            W[n] = W0[int(r[0])]
            continue
        i = [int(x) for x in r[:3]]
        w = np.array(r[3:6])
        V[n] = w @ VB[i] + np.array(r[6:9]) * k
        W[n] = np.clip(w, 0, None) @ W0[i]
    W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
    return V, T, F, FT, W, np.array(dele, int)


def img(*p):
    return cv2.imdecode(np.fromfile(os.path.join(SYS, *p), np.uint8), cv2.IMREAD_UNCHANGED)


if __name__ == "__main__":
    for g, h in (("female", "ponytail01"), ("male", "short02")):
        VB = mh.body(
            **(
                dict(gender="female", muscle=0.70, weight=0.42, height=0.5, prop=0.9, cup=0.55, firm=0.6)
                if g == "female"
                else dict(gender="male", muscle=1, weight=0.5, height=0.6, prop=1)
            )
        )
        for kind, n in (
            ("hair", h),
            ("eyes", "low-poly"),
            ("clothes", "shoes05"),
            ("eyebrows", "eyebrow012"),
            ("eyelashes", "eyelashes01"),
        ):
            V, T, F, FT, W, D = fit(kind, n, VB)
            print(
                g,
                n,
                len(V),
                "tris",
                len(F),
                "box",
                (V.min(0) * 0.1).round(3),
                (V.max(0) * 0.1).round(3),
                "main joints",
                [rig.NAMES[i] for i in np.argsort(-W.sum(0))[:3]],
                "hides",
                len(D),
            )
