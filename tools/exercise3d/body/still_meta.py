# names, sides and focus points of the muscles of both still bodies, and tap test cases from an independent renderer
import numpy as np, json, re, sys
from lab0 import KEYS
from geom import raster
from scipy import ndimage as ni

APP = "D:/My Verse/ironlog/mobile/"
OUT = "../out/anatomy/"
FOV = 18.0
num = lambda t: [float(v) for v in re.sub(r"\s", "", t).split(",") if v]


def catalog(src):
    return [
        dict(k=a, name=b, slug=c, t=num(t), d=num(e))
        for a, b, c, t, e in re.findall(
            r"subKey: '(\w+)',\s*displayName: '([^']+)',\s*shortLabel: '[^']+',\s*parentSlug: '(\w+)',\s*parentName: '[^']+',\s*focusTarget: \[([^\]]+)\],\s*focusDir: \[([^\]]+)\]",
            src,
        )
    ]


# view directions that show a muscle best; the others look along its average surface normal
DIR = dict(
    anterior_deltoid=[0.5, 0.03, 0.87],
    lateral_deltoid=[1.0, 0.03, 0.15],
    posterior_deltoid=[0.5, 0.03, -0.87],
    biceps=[0.15, 0.03, 1.0],
    triceps=[0.25, 0.03, -1.0],
    forearm_flexors=[0.1, 0.03, 1.0],
    forearm_extensors=[0.75, 0.03, -0.66],
    obliques=[0.72, 0.03, 0.7],
    gluteus_medius=[0.79, 0.03, -0.62],
    brachialis=[0.93, 0.03, 0.37],
)


def load():
    a = np.load("../../anat/uv_final.npz")
    f = np.load("still_female.npz")
    s = f["part"] == 0
    return dict(
        male=dict(V=a["V"].astype(float), F=a["F"], lab=a["lab"], side=a["side"]),
        female=dict(V=f["V"].astype(float), F=f["F"][s], lab=f["lab"][s], side=f["side"][s]),
    )


def region(d, k, s):
    V, F = d["V"], d["F"]
    m = (d["lab"] == KEYS.index(k) + 1) & (d["side"] == s)
    T = V[F[m]]
    c = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])
    a = np.linalg.norm(c, axis=1) / 2
    return (T.mean(1) * a[:, None]).sum(0) / a.sum(), c.sum(0) / 2 / a.sum(), a.sum()


R = lambda v, n=3: [round(float(x) + 0.0, n) for x in v]


def focus(M, spec):
    regs = []
    pts = {}
    for s in spec:
        k = s["k"]
        b = [region(d, k, 1) for d in M.values()]
        c = np.mean([q[0] for q in b], 0)
        n = np.mean([q[1] for q in b], 0)
        mid = s["t"][0] == 0
        if mid:
            t = [0, c[1], c[2]]
            q = [0.0 if abs(s["d"][0]) < 0.1 else 0.22, 0.03, float(np.sign(s["d"][2]))]
        else:
            h = n * [1, 0, 1]
            h /= np.linalg.norm(h)
            t = c
            q = [h[0], 0.03, h[2]]
        q = DIR.get(k, q)
        pts[k] = (R(t, 2), R(q, 2))
        for sd, sn in ((1, "left"), (-1, "right")):
            cs = np.mean([region(d, k, sd)[0] for d in M.values()], 0)
            dd = k.replace("_", "-")
            regs.append(
                dict(
                    id=f"{dd}-{sn}",
                    nodeName=f"region-{dd}-{sn}",
                    subKey=k,
                    materialName=f"muscle_mat_{k}",
                    muscleSlug=s["slug"],
                    label=s["name"],
                    side=sn,
                    focusTarget=R(cs),
                    focusDir=R([0 if mid else q[0] * sd, 0.03, q[2]], 2),
                )
            )
    return regs, pts


def taps(M, pts):
    rs = np.random.RandomState(7)
    out = {}
    t = np.tan(np.radians(FOV / 2))
    for name, d in M.items():
        V, F, lab = d["V"], d["F"], d["lab"]
        lo, hi = V.min(0), V.max(0)
        c = (lo + hi) / 2
        base = (hi[1] - lo[1]) / 2 / t * 1.14
        cases = []
        poses = [(y, p, 1.0, c) for y in (0, 45, 90, 135, 180, 225, 270, 315) for p in (0, 20, -25)] + [
            (float(np.degrees(np.arctan2(q[0], q[2]))), 2.0, 1.85, np.array(f)) for f, q in pts.values()
        ]
        for yaw, pitch, zoom, f in poses:
            W, H = (520, 760) if rs.rand() < 0.5 else (900, 820)
            a, b = np.radians(yaw), np.radians(pitch)
            D = base / zoom
            vw = np.array([np.sin(a) * np.cos(b), np.sin(b), np.cos(a) * np.cos(b)])
            eye = np.array(f) + D * vw
            r = np.array([np.cos(a), 0, -np.sin(a)])
            up = np.cross(vw, r)
            Q = V - eye
            zc = -(Q @ vw)
            xy = np.stack([((Q @ r) / (zc * t * W / H) + 1) / 2 * W, (1 - (Q @ up) / (zc * t)) / 2 * H], 1)
            zb, tid, _, _ = raster(xy.astype(np.float64), (1 / zc).astype(np.float32), F, H, W)
            L = np.where(tid >= 0, lab[np.maximum(tid, 0)], -1)
            inner = np.zeros_like(L, bool)
            it = int(np.ceil(9 / (1000 * D * 2 * t / H)))
            for k in range(1, 27):
                inner |= ni.binary_erosion(L == k, iterations=max(4, it))
            case = lambda x, y, m: dict(
                yaw=round(yaw, 3),
                pitch=pitch,
                zoom=zoom,
                focus=R(f, 4),
                width=W,
                height=H,
                x=float(x) + 0.5,
                y=float(y) + 0.5,
                muscle=m,
            )
            ys, xs = np.where(inner)
            if not len(ys):
                continue
            cases += [case(xs[i], ys[i], KEYS[L[ys[i], xs[i]] - 1]) for i in rs.choice(len(ys), 4, replace=False)]
            ys, xs = np.where(ni.binary_dilation(tid >= 0, iterations=26) == 0)
            if len(ys):
                i = rs.randint(len(ys))
                cases.append(case(xs[i], ys[i], None))
        out[name] = dict(distance=round(float(base), 5), center=R(c, 5), cases=cases)
        print(name, len(cases), "cases, muscles seen", len({q["muscle"] for q in cases if q["muscle"]}))
    return dict(fovY=FOV, models=out)


if __name__ == "__main__":
    spec = catalog(open(APP + "lib/core/anatomy/anatomy_catalog.dart", encoding="utf-8").read())
    assert len(spec) == 26 and {s["k"] for s in spec} == set(KEYS[:26])
    M = load()
    regs, pts = focus(M, spec)
    for s in spec:
        t, q = pts[s["k"]]
        d = np.linalg.norm(np.subtract(t, s["t"]))
        print(s["k"].ljust(20), "cm moved %4.1f" % (d * 100), t, q, "was", s["t"], s["d"])
    json.dump(
        dict(version=2, regions=regs),
        open(OUT + "anatomy_manifest.json", "w", encoding="utf-8", newline="\n"),
        indent=1,
    )
    json.dump(pts, open(OUT + "../focus.json", "w"))
    json.dump(taps(M, pts), open(OUT + "../anatomy_tap_cases.json", "w", newline="\n"), separators=(",", ":"))
    print(len(regs), "regions")
