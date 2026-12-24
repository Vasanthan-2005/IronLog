# turns the texel attributes into the surface picture. usage: paint.py male|female
import numpy as np, sys, time, cv2, trimesh
from bake import *
import parts, heads, attrs

AMAX = 1.6
lin = lambda c: np.where(c <= 0.04045, c / 12.92, ((np.maximum(c, 0) + 0.055) / 1.055) ** 2.4)
srgb = lambda c: np.where(c <= 0.0031308, c * 12.92, 1.055 * np.maximum(c, 1e-9) ** (1 / 2.4) - 0.055)
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


def main(g):
    z = np.load(f"px_{g}.npz")
    iy, ix, t, w, P, N, S, ao, c1, c2, J, tid = [
        z[k] for k in ("iy", "ix", "t", "w", "P", "Ns", "S", "ao", "c1", "c2", "J", "tid")
    ]
    n = len(t)
    H = J[:, 1].max() / 1.79
    F = attrs.load(g)
    I = lambda a: (a[t] * w).sum(1)
    log("loaded", n)
    # strongest muscle, runner-up, soft weights of tendon / skin
    top = np.full(n, -1.0, np.float32)
    sec = top.copy()
    lab = np.zeros(n, np.int8)
    ten = I(F[:, 27])
    oth = I(F[:, 28])
    skin = I(F[:, 0])
    for k in range(1, 27):
        f = I(F[:, k])
        up = f > top
        sec = np.where(up, top, np.maximum(sec, f))
        lab[up] = k
        top = np.where(up, f, top)
    sec = np.maximum(sec, 0)
    mus = np.maximum(top, 0) + sec
    tot = mus + ten + oth + skin + 1e-6
    lb = np.where(np.maximum(ten, oth) > top, np.where(ten > oth, 27, 28), lab)
    lb = np.where((skin > top) & (skin > ten) & (skin > oth), 27, lb)
    D = fibre_dirs(P, N, lb, J, g).astype(np.float32)
    D2 = fibre_dirs(P, N, np.where(top > 0.02, lab, lb), J, g).astype(np.float32)
    # the single heads: their own fibre directions, borders and bellies
    G, hn, hl = heads.load()
    a = np.full(n, -1.0, np.float32)
    b = a.copy()
    ha = np.zeros(n, np.int16)
    hb = ha.copy()
    for k in range(len(hn)):
        f = I(G[:, k])
        u = f > a
        hb = np.where(u, ha, np.where(f > b, k, hb)).astype(np.int16)
        b = np.where(u, a, np.maximum(b, f))
        ha[u] = k
        a = np.where(u, f, a)
    b = np.maximum(b, 0)
    gapG = (a - b) / np.maximum(a + b, 1e-6)
    cov = ss(0.45, 0.8, a + b)
    same = (hl[ha] == lab) & (hl[hb] == lab)
    shp0 = np.load(f"shape_{g}.npz")["V"]
    hd = heads.dirs(P, N, np.where((hl[ha] == lab) & (a > 0.25), ha, -1), shp0, J).astype(np.float32)
    u = np.linalg.norm(hd, axis=1) > 0.5
    D2[u] = hd[u]
    D[u & (lb < 27)] = hd[u & (lb < 27)]
    log("directions")
    st = lambda D, wl, L, sd: (lambda q: (q - q.mean()) / q.std())(
        streaks(P, D, np.float32(1 / (wl * H)), np.float32(L * H), 9, sd)
    )
    a1 = st(D2, 0.0021, 0.022, 3.0)
    a2 = st(D2, 0.0052, 0.045, 11.0)
    a3 = st(D2, 0.0115, 0.07, 23.0)
    log("fibres")
    # tendons run into the muscle in streaks
    tt = ten / tot + 0.0
    sk = skin / tot
    tw = ss(0.32, 0.68, tt + 0.13 * a2 * np.exp(-(((tt - 0.5) / 0.28) ** 2)))
    sw = ss(0.35, 0.75, sk)
    fib = 0.66 * a1 + 0.50 * a2 + 0.22 * a3
    fib = np.where(fib < 0, fib * 1.1, fib * 0.8)
    a4 = st(D2, 0.0034, 0.05, 31.0)
    a5 = st(D2, 0.0060, 0.06, 47.0)
    hair_ = np.exp(-((a4 / 0.20) ** 2)) * 0.5 + np.exp(-((a5 / 0.13) ** 2)) * 0.7
    v = 0.665 + 0.050 * fib * (1 - 0.35 * ss(0, 0.0008, c1)) - 0.062 * hair_
    v = (
        v * (1 - tw)
        + (
            (0.80 - 0.075 * np.exp(-(((P[:, 1] - J[IDX["upperleg01.L"]][1] - 0.04 * H) / (0.13 * H)) ** 2)))
            + 0.020 * a1
            + 0.016 * a2
        )
        * tw
    )
    v = v * (1 - 0.5 * 0) - 0.02 * (oth / tot)
    v = v * (1 - sw) + 0.745 * sw
    # shape: lighter ridges, darker hollows, thin dark separation lines
    m1 = 1 - 0.6 * sw
    rf = I(F[:, KEYS.index("rectus_abdominis") + 1])
    ra = (lab == KEYS.index("rectus_abdominis") + 1) * ss(0.3, 0.6, top / tot)
    pd, dy, dx = heads.packs(g, P, rf)
    wob = np.clip(0.0034 * a3 + 0.0012 * a2, -0.0045, 0.0045) * ss(0.004, 0.02, P[:, 0])
    alba = np.exp(-((P[:, 0] / (0.0042 * H)) ** 2)) * ra
    ins = np.exp(-(((dy + wob * 0.5) / (0.0031 * H)) ** 2)) * ra * ss(0.42, 0.60, rf) * (0.78 + 0.22 * a2.clip(-1, 1))
    tnd = np.clip(np.maximum(0.85 * alba, 0.50 * ins), 0, 1)
    rim = (
        np.maximum(
            np.exp(-(((dy + wob * 0.5 - 0.0058 * H) / (0.0042 * H)) ** 2)) * ss(0.004, 0.012, P[:, 0]),
            np.exp(-(((dx - 0.0068 * H) / (0.0036 * H)) ** 2)),
        )
        * ra
    )
    v = v * (1 - 0.125 * rim) * (1 + ra * (-0.055 + 0.14 * ss(0.002, 0.018 * H, pd)))
    v = v * (1 - tnd) + (0.79 + 0.02 * a1) * tnd
    m1 = m1 * (1 - 0.85 * tnd) * (1 - 0.5 * ra)
    v = v * (1 - 0.30 * ss(0.05e-3, 0.75e-3, c1) * m1) * (1 + 0.10 * ss(0.05e-3, 0.7e-3, -c1) * m1)
    v = v * (1 - 0.15 * np.tanh(c2 / 1.3e-3) * m1)
    gap = (top - sec) / np.maximum(top + sec, 1e-6)
    line = np.exp(-((gap / 0.16) ** 2)) * ss(0.25, 0.5, (top + sec) / tot)
    gt = np.abs((top - ten) / np.maximum(top + ten, 1e-6))
    hand = np.isin(lab, [KEYS.index("lower_back") + 1])
    lg = np.exp(-((gapG / 0.14) ** 2)) * cov * same * (1 - ra) * (1 - 0.7 * tw)
    belly = ss(0.05, 0.85, np.minimum(gap + (ra > 0.3), np.where(same, gapG, 1)))
    v = v * (1 - 0.30 * lg * (1 + 0.25 * a2)) * (1 + (1 - tw) * (1 - sw) * (-0.055 + 0.115 * belly))
    v = v * (1 - 0.30 * line * (1 + 0.25 * a2) * np.where(hand, 0.15, 1) * np.where(S > -0.02, 0.3, 1))
    v = v * (0.52 + 0.48 * np.clip(ao, 0, 1) ** 0.9 * 1.03)
    # face and hands: fine tone of a CC0 skin picture on the original layout
    B = mh.base()
    bm = B[4] == "body"
    vt = B[1][B[3][bm]]
    zz = np.load("uv.npz")
    shp = np.load(f"shape_{g}.npz")
    ok = (shp["V"][shp["Q"]].mean(1)[:, 0] > 0) & ~np.isnan(uv2(zz["quv"])[:, 0, 0])
    x = uv2(vt)[ok]
    X = np.concatenate([x[:, [0, 1, 2]], x[:, [0, 2, 3]]])
    u0 = np.einsum("pk,pkc->pc", w, X[tid])
    part = np.tile(np.repeat(zz["part"][None], 16, 0).ravel(), 1)
    sk_img = parts.img("skins", "young_caucasian_" + g, "young_lightskinned_" + g + "_diffuse.png")[:, :, :3].astype(
        np.float32
    )
    hh, ww = sk_img.shape[:2]
    lum = sk_img @ np.array([0.15, 0.6, 0.25], np.float32)
    sig = ww * 0.03
    ref = cv2.GaussianBlur(lum, (0, 0), sig)
    smp = lambda im: cv2.remap(
        im,
        (u0[:, 0] * ww).astype(np.float32).reshape(-1, 1),
        ((1 - u0[:, 1]) * hh).astype(np.float32).reshape(-1, 1),
        cv2.INTER_LINEAR,
    )[:, 0]

    # remap has a size limit per side: sample in blocks
    def smp(im):
        o = []
        for a in range(0, n, 30000):
            s = slice(a, a + 30000)
            o.append(
                cv2.remap(
                    im,
                    (u0[s, 0] * ww).astype(np.float32).reshape(-1, 1),
                    ((1 - u0[s, 1]) * hh).astype(np.float32).reshape(-1, 1),
                    cv2.INTER_LINEAR,
                ).reshape(-1)
            )
        return np.concatenate(o)

    rel = np.clip(smp(lum) / np.maximum(smp(ref), 1), 0.35, 1.5)
    v = v * (1 + (rel**1.25 - 1) * sw)
    rgb = np.repeat(np.clip(v, 0.03, 1.25)[:, None], 3, 1)
    # a little natural colour in the face and on the hands, more on the lips
    ch = np.stack([smp(sk_img[:, :, c]) for c in (2, 1, 0)], 1)
    ch = ch / np.maximum(ch @ np.array([0.25, 0.6, 0.15]), 1)[:, None]
    red = (
        np.clip((ch[:, 0] / np.maximum(ch[:, 1], 0.05) - 1.42) / 0.45, 0, 1)
        * (P[:, 1] > J[IDX["head"]][1] - 0.02 * H)
        * (P[:, 2] > 0.05)
    )
    k = (0.20 + 0.42 * red) * sw
    rgb = rgb * (1 + (ch - 1) * k[:, None]) * (1 - 0.10 * red * sw)[:, None]
    log("body")
    # eyebrows, scalp and lashes line
    VB = mh.body(
        **(
            dict(gender="female", muscle=0.70, weight=0.42, height=0.5, prop=0.9, cup=0.55, firm=0.6)
            if g == "female"
            else dict(gender="male", muscle=1, weight=0.5, height=0.6, prop=1)
        )
    )
    y0 = VB[np.unique(B[2][bm]), 1].min()
    HAIR = np.array([0.150, 0.112, 0.090]) if g == "male" else np.array([0.165, 0.118, 0.092])
    ev, et, ef, eft, _, _ = parts.fit("eyebrows", "eyebrow012" if g == "male" else "eyebrow011", VB)
    ev = (ev - [0, y0, 0]) * 0.1
    bi = parts.img("eyebrows", *(("eyebrow012", "eyebrow012.png") if g == "male" else ("eyebrow011", "eyebrow011.png")))
    c = ev[ev[:, 0] > 0]
    near = np.where((P > c.min(0) - 0.006).all(1) & (P < c.max(0) + 0.006).all(1))[0]
    ar = np.linalg.norm(np.cross(ev[ef[:, 1]] - ev[ef[:, 0]], ev[ef[:, 2]] - ev[ef[:, 0]]), axis=1)
    rg = np.random.default_rng(4)
    fi = rg.choice(len(ef), 150000, p=ar / ar.sum())
    bw = rg.dirichlet((1, 1, 1), 150000)
    sp_ = (ev[ef[fi]] * bw[:, :, None]).sum(1)
    su = (et[eft[fi]] * bw[:, :, None]).sum(1)
    from scipy.spatial import cKDTree

    ds, ti = cKDTree(sp_).query(P[near], k=14)
    ds = ds[:, 0]
    uv = su[ti].reshape(-1, 2)
    h1, w1 = bi.shape[:2]
    al = bi[:, :, 3].astype(np.float32) / 255
    sx = (uv[:, 0] * w1).astype(np.float32)
    sy = ((1 - uv[:, 1]) * h1).astype(np.float32)
    A = np.concatenate(
        [
            cv2.remap(al, sx[i : i + 30000].reshape(-1, 1), sy[i : i + 30000].reshape(-1, 1), cv2.INTER_LINEAR).ravel()
            for i in range(0, len(sx), 30000)
        ]
    )
    A = A.reshape(-1, 14).mean(1)
    A = np.where(ds < 0.007, A, 0) * 0.92
    rgb[near] = rgb[near] * (1 - A[:, None]) + HAIR * 1.05 * A[:, None]
    log("brow texels", (A > 0.3).sum())
    eye = (parts.fit("eyes", "low-poly", VB)[0] - [0, y0, 0]) * 0.1
    ye, ze = eye[:, 1].mean(), eye[:, 2].mean()
    hd = np.where((P[:, 1] > J[IDX["neck02"]][1]) & (sw > 0.15))[0]
    q = P[hd]
    yt = P[:, 1].max()
    az = np.degrees(np.arctan2(q[:, 0], q[:, 2] - (ze - 0.088 * H)))
    tt_ = (q[:, 1] - ye) / (yt - ye)
    hl = np.interp(
        az,
        [0, 20, 42, 58, 70, 79, 86, 92, 112, 122, 140, 180],
        (
            [0.60, 0.61, 0.60, 0.47, 0.30, -0.02, 0.02, 0.26, 0.24, -0.10, -0.52, -0.72]
            if g == "male"
            else [0.655, 0.645, 0.565, 0.445, 0.325, 0.16, 0.12, 0.24, 0.24, -0.05, -0.42, -0.58]
        ),
    )
    nz = noise(q, np.float32(420 / H), 5.0)
    wsp = noise(q * [1, 0.22, 0.5], np.float32(620 / H), 3.0)
    cov = (
        ss(-0.05, 0.05, tt_ - hl + 0.03 * (nz - 0.5) + 0.13 * (wsp - 0.5) * (tt_ > 0))
        if g == "male"
        else ss(-0.075, 0.055, tt_ - hl + 0.018 * (nz - 0.5) + 0.035 * (wsp - 0.5) * (tt_ > 0))
    )
    rgb[hd] = (
        rgb[hd] * (1 - cov[:, None])
        + HAIR * (0.80 + 0.30 * noise(q * [1, 0.25, 0.25], np.float32(1100 / H), 9.0)[:, None]) * cov[:, None]
    )
    log("scalp")
    # fabric: fine weave, a stitched hem
    sd = np.where(P[:, 1] > 1.02, 0.0065, 0.0165) if g == "female" else 0.0165
    fz = ss(-0.0004, 0.0003, S)
    wv = noise(P, np.float32(1 / (0.0011 * H)), 7.0)
    fb = 0.235 + 0.014 * (wv - 0.5) * 2
    fb = (
        fb
        * (1 - 0.35 * np.exp(-(((S - sd) / 0.0007) ** 2)))
        * (1 + 0.10 * ss(sd - 0.0005, sd - 0.003, S) * ss(0.001, 0.003, S))
    )
    fb = fb * (0.60 + 0.40 * np.clip(ao, 0, 1)) * (1 - 0.10 * np.tanh(c2 / 1.5e-3))
    rgb = rgb * (1 - fz[:, None]) + fb[:, None] * np.array([0.97, 0.985, 1.05]) * fz[:, None]
    im = np.zeros((R, R, 3), np.float32)
    mk = np.zeros((R, R), np.uint8)
    im[iy, ix] = lin(rgb) / AMAX
    mk[iy, ix] = 1
    # carry the colours over the borders of the pieces
    _, lbm = cv2.distanceTransformWithLabels(1 - mk, cv2.DIST_L2, 5, labelType=cv2.DIST_LABEL_PIXEL)
    lut = np.zeros((lbm.max() + 1, 3), np.float32)
    lut[lbm[mk > 0]] = im[mk > 0]
    im = lut[lbm]
    dk = (np.load("dark.npy") * R).astype(int)
    im[dk[1] - 40 : dk[1] + 40, dk[0] - 40 : dk[0] + 40] = 0.012
    out = (srgb(im) * 255 + 0.5).clip(0, 255).astype(np.uint8)
    cv2.imwrite(f"tex_{g}.png", out[:, :, ::-1])
    cv2.imwrite(f"tex_{g}.jpg", out[:, :, ::-1], [cv2.IMWRITE_JPEG_QUALITY, 88])
    log("done")


if __name__ == "__main__":
    main(sys.argv[1])
