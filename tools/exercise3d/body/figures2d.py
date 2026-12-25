"""The flat front and back views of the body in the app: `mobile/assets/anatomy/figures.json`.

They are traced from the muscle maps in `maps/` and the pictures in `website/public/anatomy/`, which `web/figures.mjs`
drew from the 3D bodies, so they show the same muscles. One half is traced and mirrored. Large muscles are split into their heads, and what the clothes
of the female athlete hide is taken from the male one, fitted to her outline.

    python figures2d.py [preview.png]
"""

import json
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image
from scipy import ndimage as nd

HERE = Path(__file__).resolve().parent
MAPS = HERE / "maps"
PICTURES = HERE.parents[2] / "website/public/anatomy"
M = [
    "chest_upper",
    "chest_mid",
    "chest_lower",
    "anterior_deltoid",
    "lateral_deltoid",
    "posterior_deltoid",
    "rotator_cuff",
    "biceps",
    "brachialis",
    "triceps",
    "forearm_extensors",
    "forearm_flexors",
    "rectus_abdominis",
    "obliques",
    "traps_upper",
    "traps_mid_lower",
    "lats",
    "lower_back",
    "gluteus_maximus",
    "gluteus_medius",
    "quadriceps",
    "adductors",
    "hamstrings",
    "tibialis_anterior",
    "gastrocnemius",
    "soleus",
]
N = {m: i + 1 for i, m in enumerate(M)}
K = 3  # working scale


def load(n):
    rgba = np.array(Image.open(PICTURES / f"{n}.png").convert("RGBA"))
    m = np.array(Image.open(MAPS / f"{n}_map.png").convert("RGBA"))[..., 0] % 32
    return rgba, m


def up(mask, s=2.2):
    b = cv2.resize(mask.astype(np.float32), None, fx=K, fy=K, interpolation=cv2.INTER_LINEAR)
    return cv2.GaussianBlur(b, (0, 0), s * K) > 0.5


def smooth(c, step=3.0, win=13):
    p = c[:, 0, :].astype(float)
    d = np.r_[0, np.cumsum(np.hypot(*np.diff(np.r_[p, p[:1]], axis=0).T))]
    n = max(8, int(d[-1] / step))
    t = np.linspace(0, d[-1], n, endpoint=False)
    q = np.r_[p, p[:1]]
    x = np.interp(t, d, q[:, 0])
    y = np.interp(t, d, q[:, 1])
    k = np.hanning(win + 2)[1:-1]
    k /= k.sum()
    f = lambda v: np.convolve(np.r_[v[-win:], v, v[:win]], k, "same")[win:-win]
    return np.c_[f(x), f(y)]


def paths(mask, area=60):
    cs, _ = cv2.findContours(mask.astype(np.uint8), cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
    out = []
    for c in cs:
        if cv2.contourArea(c) / K / K < area:
            continue
        out.append(smooth(c))
    return out


C = 270  # middle of the picture


def half(a):
    """the right half of the picture; column 0 is the middle of the body"""
    return a[:, C:]


def sym(rgba, m):
    al = rgba[..., 3]
    r = half(al).astype(np.float32)
    l = al[:, :C][:, ::-1].astype(np.float32)
    w = min(r.shape[1], l.shape[1])
    sil = ((r[:, :w] + l[:, :w]) / 2) > 128
    return sil, half(m)[:, :w].copy(), half(rgba)[:, :w]


def run(sil, y):
    """the part of the row that belongs to the trunk or the leg: from the middle outwards, without the arm"""
    row = sil[y]
    xs = np.flatnonzero(row)
    if len(xs) == 0:
        return None
    a = xs[0]
    e = np.flatnonzero(~row[a:])
    return a, (a + e[0] if len(e) else len(row))


def crotch(sil):
    col = sil[:, 1]
    ys = np.flatnonzero(col)
    return ys[-1]


def transfer(dst, dsil, src, ssil, rows, ymap, labels, clear):
    out = dst.copy()
    for y in rows:
        d = run(dsil, y)
        sy = int(round(ymap(y)))
        s = run(ssil, sy)
        if d is None or s is None:
            continue
        r = out[y]
        r[(np.isin(r, clear))] = 0
        for x in range(d[0], d[1]):
            u = (x - d[0]) / (d[1] - d[0])
            v = src[sy, min(s[1] - 1, int(s[0] + u * (s[1] - s[0])))]
            if v in labels:
                r[x] = v
    return out


def trunk(dst, dsil, src, ssil, labels):
    """the front of the trunk of one athlete on the other, fitted at the top of the chest, the armpit and the waist"""

    def marks(l, sil):
        ch = np.flatnonzero((l == N["chest_upper"]).sum(1) > 9)
        w = np.flatnonzero((l == N["rectus_abdominis"]).any(1))[-1]
        ws = {y: (run(sil, y) or (0, 0))[1] for y in range(ch[0], w + 1)}
        a = next(y for y in range(ch[0] + 20, w) if ws[y] < ws[y - 3] - 25)  # the arm leaves the body
        return ch[0], a, w, (lambda y: ws[max(a + 1, min(w, y))])

    t0, a0, w0, f0 = marks(dst, dsil)
    t1, a1, w1, f1 = marks(src, ssil)
    out = dst.copy()
    out[np.isin(out, labels)] = 0
    for y in range(t0, w0 + 1):
        sy = int(round(np.interp(y, [t0, a0, w0], [t1, a1, w1])))
        k = f1(sy) / f0(y)
        for x in range(0, int(f0(y)) + 12):
            v = src[sy, min(src.shape[1] - 1, int(x * k))]
            if v in labels and out[y, x] == 0 and dsil[y, x]:
                out[y, x] = v
    return out


def uv(mask):
    """across the muscle row by row (0 inside, 1 outside) and down (0 to 1)"""
    H, W = mask.shape
    ys = np.flatnonzero(mask.any(1))
    y0, y1 = ys[0], ys[-1]
    a = np.array([np.flatnonzero(mask[y])[0] if mask[y].any() else np.nan for y in range(H)])
    b = np.array([np.flatnonzero(mask[y])[-1] if mask[y].any() else np.nan for y in range(H)])
    ok = ~np.isnan(a)
    idx = np.arange(H)
    a = nd.gaussian_filter1d(np.interp(idx, idx[ok], a[ok]), 4)
    b = nd.gaussian_filter1d(np.interp(idx, idx[ok], b[ok]), 4)
    Y, X = np.mgrid[:H, :W]
    return (X - a[:, None]) / np.maximum(1, (b - a)[:, None]), (Y - y0) / max(1, y1 - y0)


def split(m, mask, front):
    u, v = uv(mask)
    if m == "rectus_abdominis":
        w = v + 0.05 * (u - 0.3)
        e = [-1, 0.20, 0.40, 0.60, 2]
        return [mask & (w >= e[i]) & (w < e[i + 1]) for i in range(4)]
    if m == "quadriceps" and front:
        lat = u > 0.66 - 0.10 * np.clip(v - 0.45, 0, 1) * 2 - 0.10 * np.clip(0.35 - v, 0, 1)
        med = (v > 0.52) & (u < 0.42 * np.sqrt(np.clip((v - 0.52) / 0.25, 0, 1)))
        return [mask & lat, mask & med & ~lat, mask & ~lat & ~med]
    if m == "hamstrings":
        c = u > 0.50 + 0.06 * np.sin(v * 3.1)
        return [mask & c, mask & ~c]
    if m == "gastrocnemius" and not front:
        c = u > 0.47
        return [mask & c, mask & ~c]
    if m == "obliques" and front:
        w = v + 0.22 * (1 - u)
        e = [-1, 0.42, 0.76, 3]
        return [mask & (w >= e[i]) & (w < e[i + 1]) for i in range(3)]
    if m == "triceps" and not front:
        c = u > 0.52
        return [mask & c, mask & ~c]
    return [mask]


def big(mask, s):
    """enlarged and smooth"""
    k = K
    b = cv2.resize(mask.astype(np.float32), None, fx=k, fy=k, interpolation=cv2.INTER_LINEAR)
    return cv2.GaussianBlur(b, (0, 0), s * k)


GAP = 1.15  # half of the gap between two muscles, in pixels of the picture


def build():
    mr, mm = load("body_front")
    fr, fm = load("body_front_female")
    br, bm = load("body_back")
    gr, gm = load("body_back_female")
    P = {}
    for key, (rgba, m) in dict(male_front=(mr, mm), male_back=(br, bm), female_front=(fr, fm), female_back=(gr, gm)).items():
        P[key] = list(sym(rgba, m))
    # Under the shorts of the female athlete: the muscles of the male one, fitted to her outline.
    ms, ml, _ = P["male_front"]
    fs, fl, _ = P["female_front"]
    cm, cf = crotch(ms), crotch(fs)
    km = np.flatnonzero((ml == N["quadriceps"]).any(1))[-1]
    kf = np.flatnonzero((fl == N["quadriceps"]).any(1))[-1]
    f = (km - cm) / (kf - cf)
    top = np.flatnonzero((ml == N["quadriceps"]).any(1))[0]
    P["female_front"][1] = transfer(
        fl,
        fs,
        ml,
        ms,
        range(int(cf - (cm - top) / f), kf + 2),
        lambda y: cm + (y - cf) * f,
        (N["quadriceps"], N["adductors"]),
        (N["quadriceps"], N["adductors"], N["gluteus_medius"], N["gluteus_maximus"]),
    )
    P["female_front"][1] = trunk(
        P["female_front"][1],
        fs,
        ml,
        ms,
        [N[k] for k in ("chest_upper", "chest_mid", "chest_lower", "rectus_abdominis", "obliques", "lats")],
    )
    ms, ml, _ = P["male_back"]
    fs, fl, _ = P["female_back"]
    cm, cf = crotch(ms), crotch(fs)
    t = np.flatnonzero((ml == N["gluteus_medius"]).any(1))[0]
    hips = [N[k] for k in ("gluteus_medius", "gluteus_maximus", "quadriceps", "hamstrings", "adductors")]
    km = np.flatnonzero((ml == N["hamstrings"]).any(1))[-1]
    kf = np.flatnonzero((fl == N["hamstrings"]).any(1))[-1] + 14
    f = (km - cm) / (kf - cf)
    fl = fl.copy()
    fl[cf - (cm - t) + 4 :][np.isin(fl[cf - (cm - t) + 4 :], [N["lats"], N["lower_back"], N["obliques"]])] = 0
    P["female_back"][1] = transfer(fl, fs, ml, ms, range(cf - (cm - t), kf + 1), lambda y: cm + (y - cf) * (f if y > cf else 1), hips, hips)
    out = {}
    for key, (sil, m, rgba) in P.items():
        front = "front" in key
        H, W = m.shape
        full = np.concatenate([sil[:, ::-1], sil], 1)
        body = [p / K for p in paths(big(full, 1.6) > 0.5, 400)]
        shapes = []
        m = m.copy()
        neck = 118 if key != "female_back" else 150
        m[:neck][m[:neck] == N["traps_upper"]] = 0
        hair = []
        if key.startswith("female"):
            dark = (rgba[..., :3].max(-1) < 78) & (rgba[..., 3] > 128)
            dark[(112 if front else 215) :] = 0
            dark = np.concatenate([dark[:, ::-1], dark], 1)
            dark = nd.binary_opening(nd.binary_closing(dark, iterations=4), iterations=2)
            hair = [p / K for p in paths(big(dark, 1.6) > 0.5, 250)]
        for i, name in enumerate(M):
            mask = (
                nd.binary_closing(np.pad(m == i + 1, 8), iterations=5 if name == "triceps" else 2)[8:-8, 8:-8]
                & sil
                & ((m == 0) | (m == i + 1))
            )
            mask = nd.binary_opening(mask, iterations=1)
            if mask.sum() < 70:
                continue
            for part in split(name, mask, front):
                pad = np.concatenate([np.zeros((H, 30), bool), part], 1)  # the middle line is an edge as well
                b = big(pad, 1.9) > 0.5
                d = cv2.distanceTransform(b.astype(np.uint8), cv2.DIST_L2, 5) > GAP * K
                d = cv2.GaussianBlur(d.astype(np.float32), (0, 0), 0.9 * K) > 0.5
                for p in paths(d, 200 if name == "lats" and not front else 85):
                    shapes.append((name, p / K - [30, 0]))
        out[key] = dict(body=body, hair=hair, shapes=shapes, w=W, h=H)
    return out


HEAT = [(0xFC, 0xD3, 0x4D), (0xFB, 0x92, 0x3C), (0xEF, 0x44, 0x44), (0xB4, 0x12, 0x2F)]
ACT = {
    "chest_upper": HEAT[1],
    "chest_mid": HEAT[2],
    "chest_lower": HEAT[2],
    "anterior_deltoid": HEAT[1],
    "triceps": HEAT[1],
    "lats": HEAT[2],
    "quadriceps": HEAT[3],
    "gluteus_maximus": HEAT[2],
    "rectus_abdominis": HEAT[0],
    "biceps": HEAT[0],
    "hamstrings": HEAT[1],
}


def draw(f, act, bg=(24, 31, 43), base=(52, 61, 78), idle=(98, 110, 130), hair=(38, 46, 61), Z=2):
    S = 4
    img = np.full((f["h"] * S, 540 * S, 3), bg, np.uint8)
    q = lambda p, ox=0, sx=1: np.round((p * [sx, 1] + [ox, 0]) * S * 8).astype(np.int32)
    for p in f["body"]:
        cv2.fillPoly(img, [q(p, C - f["w"])], base, cv2.LINE_AA, 3)
    for p in f["hair"]:
        cv2.fillPoly(img, [q(p, C - f["w"])], hair, cv2.LINE_AA, 3)
    for name, p in f["shapes"]:
        c = act.get(name, idle)
        for sx in (1, -1):
            cv2.fillPoly(img, [q(p, C, sx)], c, cv2.LINE_AA, 3)
    return cv2.resize(img, None, fx=Z / S, fy=Z / S, interpolation=cv2.INTER_AREA)


STEP = 4.5  # distance of the stored points, in pixels of the picture; the app draws smooth curves between them


def points(p, dx=0.0):
    d = np.r_[0, np.cumsum(np.hypot(*np.diff(np.r_[p, p[:1]], axis=0).T))]
    t = np.linspace(0, d[-1], max(7, round(d[-1] / STEP)), endpoint=False)
    q = np.r_[p, p[:1]]
    x, y = np.interp(t, d, q[:, 0]) + dx, np.interp(t, d, q[:, 1])
    return np.c_[x * 2, y * 2].round().astype(int).ravel().tolist()


def store(figures):
    out = {"size": [1080, 2040], "figures": {}}
    for key, f in figures.items():
        muscles = {}
        for name, p in f["shapes"]:
            muscles.setdefault(name, []).append(points(p))
        # The outline is measured from the left, the muscles of the right half from the middle.
        dx = C - f["w"]
        out["figures"][key] = dict(body=[points(p, dx) for p in f["body"]], hair=[points(p, dx) for p in f["hair"]], muscles=muscles)
    return out


if __name__ == "__main__":
    F = build()
    path = HERE.parents[2] / "mobile/assets/anatomy/figures.json"
    path.write_text(json.dumps(store(F), separators=(",", ":")), encoding="utf-8")
    print(path.stat().st_size // 1024, "kB", {k: len(v["shapes"]) for k, v in F.items()})
    if len(sys.argv) > 1:
        Image.fromarray(np.concatenate([draw(F[k], ACT) for k in F], 1)).save(sys.argv[1])
