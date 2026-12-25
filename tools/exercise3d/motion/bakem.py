# exercise moves -> runtime files.  python bakem.py moves <module>â€¦   samples the moves of the modules (one process per module can run in parallel)
#                                   python bakem.py pack                motions.bin + motions.json from the sampled moves
#                                   python bakem.py gym                 one GLB per piece of equipment
import sys, os, json, struct, importlib, subprocess, numpy as np
import pv, check
from moves import MOVES, solve, samples
from gym import GYM
from prim import MAT
from rig import NAMES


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


OUT = "../out"
TMP = "../bake"
JOINTS = list(NAMES) + ["pony1", "pony2"]
LOOSE = ("cable", "strut", "floor_mark", "water", "mat")
FLAT = lambda n: n.startswith(
    ("ground", "path", "lane", "water", "floor_", "soft", "trail", "grass", "stone", "slope", "wall", "road")
)


def quat(R):  # rotation matrices (n,3,3) -> x y z w
    m = R
    t = m[:, 0, 0] + m[:, 1, 1] + m[:, 2, 2]
    q = np.zeros((len(m), 4))
    c = np.stack(
        [
            m[:, 0, 0] - m[:, 1, 1] - m[:, 2, 2],
            m[:, 1, 1] - m[:, 0, 0] - m[:, 2, 2],
            m[:, 2, 2] - m[:, 0, 0] - m[:, 1, 1],
            t,
        ],
        1,
    ).argmax(1)
    for k in range(4):
        i = np.where(c == k)[0]
        a = m[i]
        if k == 3:
            s = np.sqrt(np.maximum(0, 1 + t[i])) * 2
            q[i] = np.stack(
                [(a[:, 2, 1] - a[:, 1, 2]) / s, (a[:, 0, 2] - a[:, 2, 0]) / s, (a[:, 1, 0] - a[:, 0, 1]) / s, s / 4], 1
            )
        else:
            u, v, w = k, (k + 1) % 3, (k + 2) % 3
            s = np.sqrt(np.maximum(0, 1 + a[:, u, u] - a[:, v, v] - a[:, w, w])) * 2
            r = np.zeros((len(i), 4))
            r[:, u] = s / 4
            r[:, v] = (a[:, u, v] + a[:, v, u]) / s
            r[:, w] = (a[:, u, w] + a[:, w, u]) / s
            r[:, 3] = (a[:, w, v] - a[:, v, w]) / s
            q[i] = r
    return q / np.linalg.norm(q, axis=1, keepdims=True)


def mat(q):
    x, y, z, w = np.moveaxis(q, -1, 0)
    return np.stack(
        [
            np.stack([1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], -1),
            np.stack([2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], -1),
            np.stack([2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)], -1),
        ],
        -2,
    )


def together(q):  # neighbours on the same side, so that they can be mixed directly
    for i in range(1, len(q)):
        if q[i] @ q[i - 1] < 0:
            q[i] *= -1
    return q


HANDS_ = [JOINTS.index(n + "." + s) for n in ("wrist", "foot", "toe") for s in "LR"] + [JOINTS.index("head")]


def bake(m, g):
    b = pv.body(g)
    cyc = bool(m.cyc)
    n = m.n
    cache = {}

    def at(s):
        k = round(s * 1e6)
        if k not in cache:
            cache[k] = solve(m, b, min(s, 0.999999) if cyc else s)
        return cache[k]

    # as few samples as possible: the mixed frames may be at most 4 mm away from the solved ones (hands, feet, head)
    for n in [x for x in (m.n, 2 * m.n - 1, 4 * m.n - 3)] if not cyc else (m.n, 2 * m.n):
        S = np.arange(n) / n if cyc else np.linspace(0, 1, n)
        st = 1 / n if cyc else 1 / (n - 1)
        worst = 0
        W = range(0, n if cyc else n - 1, max(1, n // 12))
        for i in W:
            a, c, h = at(S[i])[0], at((S[i] + st) % 1.0 if cyc else S[i] + st)[0], at(S[i] + st / 2)[0]
            qa, qc = quat(a["R"]), quat(c["R"])
            qc[(qa * qc).sum(1) < 0] *= -1
            q = qa + qc
            q /= np.linalg.norm(q, axis=1, keepdims=True)
            o = dict(h, R=mat(q), root=(np.asarray(a["root"]) + c["root"]) / 2)
            worst = max(worst, np.abs(b.fk(o)[1][HANDS_] - b.fk(h)[1][HANDS_]).max())
        if worst < 0.004:
            break
    F = [at(s) for s in S]
    nf = len(F)
    Q = np.stack([quat(o["R"]) for o, _ in F], 1)
    root = np.array([o["root"] for o, _ in F], float) - [0, 0, 0]
    root[:, 1] -= 0.0
    root -= b.J[0] - 0 * b.J[0]  # the root joint sits at J[0] in the file; its translation there includes that
    root += b.J[0]
    out = [struct.pack("<HH", nf, 0)]
    fl = []
    data = []
    for j in range(76):
        q = together(Q[j])
        if cyc and q[0] @ q[-1] < 0:
            pass
        if (np.abs(np.abs(q[:, 3]) - 1) < 2e-6).all():
            fl.append(0)
            continue
        c = np.abs(q - q[:1]).max() < 2e-4
        fl.append(1 if c else 2)
        data.append(np.round((q[:1] if c else q) * 32767).astype("<i2").tobytes())
    names = []
    for _, p in F:
        [names.append(k) for k in p if k not in names]
    names.sort()
    P = []
    for k in names:
        pc, cp = (k.split("#") + ["1"])[:2]
        have = [p.get(k) for _, p in F]
        last = next(x for x in have if x is not None)
        L = []
        for x in have:
            if x is None:
                x = (last[0], last[1], (1e-3,) * 3)
            last = x
            L.append(x)
        pos = np.array([x[0] for x in L], float)
        r = np.array([x[1] for x in L], float)
        sc = np.array([x[2] for x in L], float)
        q = together(quat(r))
        f = (
            (1 if np.ptp(pos, 0).max() > 2e-4 else 0)
            | (2 if np.abs(q - q[:1]).max() > 2e-4 else 0)
            | (4 if np.abs(sc - 1).max() > 1e-4 else 0)
        )
        f |= 8 if f & 4 and np.ptp(sc, 0).max() > 2e-4 else 0
        d = (
            struct.pack("<HH", 0, f)
            + (pos if f & 1 else pos[:1]).astype("<f4").tobytes()
            + np.round((q if f & 2 else q[:1]) * 32767).astype("<i2").tobytes()
            + ((sc if f & 8 else sc[:1]).astype("<f4").tobytes() if f & 4 else b"")
        )
        P.append((pc, int(cp), d))
    c = np.ptp(root, 0).max() < 2e-4
    blob = dict(
        n=nf,
        flags=fl,
        quats=b"".join(data),
        root=(0 if c else 1, (root[:1] if c else root).astype("<f4").tobytes()),
        props=P,
    )
    # what the camera has to show
    lo, hi = np.full(3, 9.0), np.full(3, -9.0)
    lb, hb = lo.copy(), hi.copy()
    for i in range(0, nf, max(1, nf // 16)):
        o, p = F[i]
        G, PP = b.fk(o)
        V = check.skin_(g, b, G, PP)
        lb = np.minimum(lb, V.min(0))
        hb = np.maximum(hb, V.max(0))
        for k, (x, R, sc) in p.items():
            nme = k.split("#")[0]
            if FLAT(nme):
                continue
            a, c_ = GYM[nme][0].box()
            C = (
                np.array([[u, v, w] for u in (a[0], c_[0]) for v in (a[1], c_[1]) for w in (a[2], c_[2])])
                * np.array(sc)
                @ R.T
                + x
            )
            lo = np.minimum(lo, C.min(0))
            hi = np.maximum(hi, C.max(0))
    lo, hi = np.minimum(lo, lb), np.maximum(hi, hb)
    view = None
    if m.zoom:
        k, h = m.zoom
        c = F[len(F) // 2][0][k]
        c = np.asarray(c[1] if isinstance(c, tuple) else c, float)
        view = [*np.round(c, 3), round(h * b.k, 3)]
    return dict(
        blob=blob,
        err=round(worst * 1000, 1),
        box=[*np.round((lo + hi) / 2, 3), *np.round((hi - lo) / 2, 3)],
        body=[*np.round((lb + hb) / 2, 3), *np.round((hb - lb) / 2, 3)],
        zoom=view,
    )


CAT = json.load(open("data/catalogue.json", encoding="utf8"))
EQ = dict(
    ezBar="ez_bar",
    trapBar="trap_bar",
    smithMachine="smith_machine",
    cardioMachine="cardio_machine",
    resistanceBand="resistance_band",
)
# working muscles of endurance movements, the main one first ("cardio" itself is not a muscle)
LEGS = ["quadriceps", "hamstrings", "calves", "glutes"]
CARDIO = {
    145: LEGS,
    147: LEGS,
    232: LEGS,
    231: ["quadriceps", "glutes", "hamstrings", "calves"],
    "treadmill_walk": ["quadriceps", "glutes", "hamstrings", "calves"],
    146: ["glutes", "quadriceps", "hamstrings", "calves"],
    "hiking": ["glutes", "quadriceps", "hamstrings", "calves"],
    151: ["glutes", "quadriceps", "hamstrings", "calves"],
    149: ["quadriceps", "glutes", "hamstrings", "calves"],
    224: ["quadriceps", "glutes", "hamstrings", "calves"],
    152: ["quadriceps", "glutes", "hamstrings", "calves"],
    148: ["back", "quadriceps", "hamstrings", "biceps", "core"],
    153: ["calves", "quadriceps", "forearms", "shoulders"],
    "swimming": ["back", "shoulders", "core", "triceps", "glutes"],
    227: ["quadriceps", "chest", "shoulders", "triceps", "core"],
    233: ["calves", "shoulders", "glutes"],
    234: ["hamstrings", "glutes", "core", "shoulders"],
    166: ["shoulders", "core", "calves"],
    "football": ["quadriceps", "glutes", "hamstrings", "calves", "core"],
    "basketball": ["quadriceps", "glutes", "calves", "shoulders", "triceps"],
    "volleyball": ["shoulders", "quadriceps", "glutes", "calves", "core"],
    "cricket": ["shoulders", "forearms", "core", "quadriceps", "glutes"],
    "tennis": ["shoulders", "core", "forearms", "quadriceps", "calves"],
    "badminton": ["shoulders", "forearms", "core", "quadriceps", "calves"],
    "table_tennis": ["shoulders", "forearms", "core", "quadriceps"],
    "skating": ["quadriceps", "glutes", "hamstrings", "calves", "core"],
    "dancing": ["calves", "quadriceps", "glutes", "core"],
    "other_sport": ["quadriceps", "glutes", "hamstrings", "calves", "core"],
}


def facts(k):
    c = CAT.get(str(k))
    m = CARDIO.get(k) or [x[2:].lower() for x in [c["mg"]] + c["sec"]]
    return dict(eq=EQ.get(c["eq"], c["eq"]) if c else dict(treadmill_walk="cardio_machine").get(k, "other"), mus=m)


def cue(t):  # the app writes "Start" in front of the first cue itself
    import re

    t = re.sub(r"^Start( at)?:? ", "", t) if not t.startswith("Start at") else "At" + t[8:]
    return t[0].upper() + t[1:]


if __name__ == "__main__":
    import pickle, time

    os.makedirs(TMP, exist_ok=True)
    cmd = sys.argv[1]
    if (
        cmd == "moves"
    ):  # python bakem.py moves <part>/<parts> <module>… ; only moves whose code changed are sampled again
        import hashlib, inspect

        pt, ps = (int(x) for x in sys.argv[2].split("/"))
        t0 = time.time()
        [importlib.import_module(x) for x in sys.argv[3:]]
        common = "".join(open(f).read() for f in ("human.py",))
        todo = []
        for k in sorted(MOVES, key=str):
            m = MOVES[k]
            if m.f.__module__ in sys.argv[3:]:
                todo.append(k)
        done = 0
        big = []
        for k in todo[pt::ps]:
            m = MOVES[k]
            src = open(m.f.__module__ + ".py").read()
            h = hashlib.md5((common + src).encode()).hexdigest()
            f = f"{TMP}/x_{k}.pkl"
            if os.path.exists(f) and "--all" not in sys.argv:
                if pickle.load(open(f, "rb"))["hash"] == h:
                    continue
            v = dict(
                hash=h,
                meta=dict(
                    id=m.id,
                    name=m.name,
                    cam=m.cam,
                    pitch=m.pitch,
                    t=list(m.t),
                    labels=m.labels,
                    cyc=m.cyc,
                    thumb=list(m.thumb),
                ),
                male=bake(m, "male"),
                female=bake(m, "female"),
            )
            pickle.dump(v, open(f, "wb"))
            done += 1
            for g in ("male", "female"):
                if v[g]["err"] > 5:
                    big.append((k, g, v[g]["err"], v[g]["blob"]["n"]))
        print(
            sys.argv[3:],
            "part",
            pt,
            "sampled",
            done,
            "moves in",
            round(time.time() - t0),
            "s; coarse:",
            big,
            flush=True,
        )
    if cmd == "pack":
        import glob

        A = {
            (lambda i: i)(v["meta"]["id"]): v for v in (pickle.load(open(f, "rb")) for f in glob.glob(TMP + "/x_*.pkl"))
        }
        pcs = sorted({p[0] for v in A.values() for g in ("male", "female") for p in v[g]["blob"]["props"]})
        B = []
        off = 0
        M = {}
        for k in sorted(A, key=lambda k: (isinstance(k, str), k)):
            v = A[k]
            me = v["meta"]
            d = dict(name=me["name"], **facts(k), cam=me["cam"], pitch=me["pitch"], thumb=me["thumb"])
            if k == "swimming":
                d["barefoot"] = True
            if me["cyc"]:
                d.update(loop=me["cyc"], labels=[[round(float(a), 3), t] for a, t in me["labels"]])
            else:
                d.update(t=me["t"], labels=[cue(t) for t in me["labels"]])
            for g in ("male", "female"):
                x = v[g]
                bl = x["blob"]
                s = (
                    struct.pack("<HH", bl["n"], len(bl["props"]))
                    + bytes(bl["flags"])
                    + bl["quats"]
                    + struct.pack("<H", bl["root"][0])
                    + bl["root"][1]
                    + b"".join(struct.pack("<HH", pcs.index(pc), cp) + dd[2:] for pc, cp, dd in bl["props"])
                )
                d[g] = dict(o=off, n=len(s), box=[float(q) for q in x["box"]])
                if x["zoom"]:
                    d[g]["zoom"] = [float(q) for q in x["zoom"]]
                top = [GYM[p][0].box()[1][1] for p, _, _ in bl["props"] if p.startswith("mat")]
                if top:
                    d[g]["ground"] = round(float(max(top)) + 0.001, 3)  # contact shadows lie on the mat
                B.append(s)
                off += len(s)
            M[str(k)] = d
        os.makedirs(OUT + "/ex", exist_ok=True)
        open(OUT + "/ex/motions.bin", "wb").write(b"".join(B))
        [importlib.import_module(x) for x in sys.argv[2:]]
        box = {
            n: [round(float(q), 3) for q in np.concatenate(GYM[n][0].box())]
            for n in pcs
            if n in GYM and not FLAT(n) and not n.startswith(LOOSE)
        }
        json.dump(
            dict(version=1, joints=JOINTS, pieces=pcs, boxes=box, moves=M),
            open(OUT + "/ex/motions.json", "w"),
            separators=(",", ":"),
        )
        print(
            len(M),
            "moves",
            len(pcs),
            "pieces; bin kB",
            off // 1000,
            "json kB",
            os.path.getsize(OUT + "/ex/motions.json") // 1000,
        )
    if cmd == "gym":
        J = json.load(open(OUT + "/ex/motions.json"))
        [importlib.import_module(x) for x in sys.argv[2:]]
        s2l = lambda c: np.where(
            np.asarray(c) <= 0.04045, np.asarray(c) / 12.92, ((np.asarray(c) + 0.055) / 1.055) ** 2.4
        )
        B = Bin()
        L = []
        tot = 0
        for n in J["pieces"]:
            pr = GYM[n][0].p
            cl = {}
            for v, nn, t, m in pr:
                c, r, sp = MAT[m][:3]
                al = MAT[m][3] if len(MAT[m]) > 3 else 1.0
                key = "glass" if al < 1 else "metal" if r < 0.42 else "satin" if r < 0.68 else "matte"
                cl.setdefault(key, []).append((v, nn, t, np.round(np.r_[s2l(c), 1.0] * 255).astype(np.uint8), al))
            V = []
            N = []
            C = []
            pm = []
            o = 0
            for key, q in cl.items():
                T = []
                for v, nn, t, c, _ in q:
                    V.append(v)
                    N.append(nn)
                    C.append(np.tile(c, (len(v), 1)))
                    T.append(np.asarray(t) + o)
                    o += len(v)
                T = np.concatenate(T)
                pm.append(dict(mat=key, alpha=q[0][4], I=B.add(T.astype(np.uint32)), nt=len(T)))
                tot += len(T)
            V = np.concatenate(V)
            N = np.concatenate(N)
            C = np.concatenate(C)
            L.append(
                dict(
                    name=n,
                    nv=len(V),
                    P=B.add(V.astype(np.float32)),
                    N=B.add(N.astype(np.float32)),
                    C=B.add(C),
                    prims=pm,
                )
            )
        os.makedirs(OUT + "/ex/gym", exist_ok=True)
        open(TMP + "/gym.bin", "wb").write(b"".join(B.b))
        json.dump(
            dict(
                nodes=L,
                materials=dict(
                    metal=dict(rough=0.34, spec=0.9),
                    satin=dict(rough=0.55, spec=0.45),
                    matte=dict(rough=0.85, spec=0.2),
                    glass=dict(rough=0.2, spec=0.6, blend=True),
                ),
            ),
            open(TMP + "/gym.json", "w"),
        )
        r = subprocess.run(
            ["node", "../js/gym.mjs", TMP + "/gym.json", OUT + "/ex/gym"], capture_output=True, text=True
        )
        print(tot, "triangles;", r.stdout.strip(), r.stderr[-1500:])
