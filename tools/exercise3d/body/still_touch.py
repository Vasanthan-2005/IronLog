# small touch model of the still body: which muscle is under the finger (same file format as the male's).  python still_touch.py female
import numpy as np, subprocess, sys, struct, os
from scipy.spatial import cKDTree
from lab0 import KEYS
from export import OUT

ANAT = "../../anat/js"


def build(g, tris=9000, near=0.030):
    d = np.load(f"still_{g}.npz")
    s = d["part"] == 0
    V = d["V"].astype(np.float64)
    F, lab, fr = d["F"][s], d["lab"][s], d["free"][s]
    q = np.round(V * 2e5).astype(np.int64)
    u, i, w = np.unique(q, axis=0, return_index=True, return_inverse=True)
    W = V[i]
    f = w.ravel()[F]
    ok = (f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])
    f, lab, fr = f[ok], lab[ok], fr[ok]
    k = np.unique(f)
    r = np.zeros(len(W), int)
    r[k] = np.arange(len(k))
    W = W[k]
    f = r[f]
    t = os.path.abspath(OUT + "/t")
    open(t + ".bin", "wb").write(
        struct.pack("<II", len(W), len(f)) + W.astype(np.float32).tobytes() + f.astype(np.uint32).tobytes()
    )
    p = subprocess.run(
        ["node", "simp.mjs", t + ".bin", t + "2.bin", str(tris)], cwd=ANAT, capture_output=True, text=True
    )
    print(p.stdout.strip(), p.stderr[-300:])
    a = np.fromfile(t + "2.bin", np.uint32).reshape(-1, 3)
    os.remove(t + ".bin")
    os.remove(t + "2.bin")
    used, a = np.unique(a.ravel(), return_inverse=True)
    a = a.reshape(-1, 3)
    P = W[used]
    nrm = lambda A, B: (lambda n: n / np.maximum(1e-12, np.linalg.norm(n, axis=1, keepdims=True)))(
        np.cross(A[B[:, 1]] - A[B[:, 0]], A[B[:, 2]] - A[B[:, 0]])
    )
    c0 = W[f].mean(1)
    n0 = nrm(W, f)
    K0 = cKDTree(c0)
    on = lab > 0
    K1 = cKDTree(c0[on])
    n1 = n0[on]
    l1 = lab[on]

    def label(
        p, n
    ):  # muscle at a surface point; tendons, joints and fabric belong to the closest muscle nearby, head, hands and feet to none
        _, j = K0.query(p, k=12)
        good = (n0[j] * n[:, None]).sum(2) > 0.2
        k = np.where(good.any(1), good.argmax(1), 0)
        j = j[np.arange(len(p)), k]
        L = lab[j].copy()
        free = fr[j]
        z = np.where((L == 0) & ~free)[0]
        e, m = K1.query(p[z], k=24, distance_upper_bound=near)
        fin = np.isfinite(e)
        m = np.where(fin, m, 0)
        same = fin & ((n1[m] * n[z][:, None]).sum(2) > 0.35)
        h = same.any(1)
        L[z[h]] = l1[m[np.arange(len(z)), same.argmax(1)]][h]
        return L

    S = np.array([[1, 1, 1], [4, 1, 1], [1, 4, 1], [1, 1, 4], [3, 3, 0.6], [0.6, 3, 3], [3, 0.6, 3]], float)
    S /= S.sum(1, keepdims=True)
    done = []
    dl = []
    act = a
    for it in range(12):  # split only the triangles that lie on more than one muscle, until they are finger-precise
        T = P[act]
        n = nrm(P, act)
        q = np.einsum("sk,tkd->tsd", S, T)
        L = label(q.reshape(-1, 3), np.repeat(n, 7, 0)).reshape(-1, 7)
        e = np.stack([np.linalg.norm(T[:, (k + 1) % 3] - T[:, k], axis=1) for k in range(3)], 1)
        big = (L != L[:, :1]).any(1) & (e.max(1) > 0.009)
        done.append(act[~big])
        dl.append(L[~big, 0])
        act = act[big]
        e = e[big]
        if not len(act):
            break
        k = e.argmax(1)
        r = np.arange(len(act))
        a_, b_, c_ = act[r, k], act[r, (k + 1) % 3], act[r, (k + 2) % 3]
        ed = np.sort(np.stack([a_, b_], 1), 1)
        ue, inv = np.unique(ed, axis=0, return_inverse=True)
        m_ = len(P) + inv.ravel()
        P = np.concatenate([P, (P[ue[:, 0]] + P[ue[:, 1]]) / 2])
        act = np.concatenate([np.stack([a_, m_, c_], 1), np.stack([m_, b_, c_], 1)])
    t = np.concatenate(done)
    L = np.concatenate(dl)
    print("points", len(P), "triangles", len(t), "no muscle", int((L == 0).sum()))
    o = P.min(0) - 1e-4
    s = (P.max(0) - o).max() / 65535 * 1.00001
    Q = np.round((P - o) / s).astype(np.uint16)
    assert len(P) < 65536
    b = (
        b"IATM"
        + struct.pack("<HHII4f", 1, 26, len(P), len(t), *o, s)
        + b"".join(bytes([len(k)]) + k.encode() for k in KEYS[:26])
        + Q.tobytes()
        + t.astype(np.uint16).tobytes()
        + L.astype(np.uint8).tobytes()
    )
    open(f"../out/anatomy/{g}_touch.bin", "wb").write(b)
    print("bytes", len(b))


if __name__ == "__main__":
    build(sys.argv[1])
