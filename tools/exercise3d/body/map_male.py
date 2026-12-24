# muscle maps for the two reference pictures of the male body (made from the borders that were drawn on those pictures for the 3D model)
import numpy as np, cv2
from geom import raster
from pic2d import muscle_map

A = "../../anat/"
z = np.load(A + "labels.npz")
ss = 4
SC = 670 / 1.989521


def under(
    side,
):  # which muscle lies below the shorts, seen on the 3D model that was fitted to these pictures (body frame, 4x)
    d = np.load(A + "uv_final.npz")
    V, F, lab, cl = d["V"].astype(float), d["F"], d["lab"], d["cloth"]
    sg = 1 if side == "front" else -1
    xy = np.stack([(180 + sg * V[:, 0] * SC) * ss, (675 - V[:, 1] * SC) * ss], 1)
    _, t, _, _ = raster(xy, (sg * V[:, 2]).astype(np.float32), F, 680 * ss, 360 * ss)
    q = np.maximum(t, 0)
    return np.where((t >= 0) & (cl[q] > 0), lab[q], 0).astype(np.uint8)


def finish(L, S, pic, name):  # L label at 4x, S fabric at 4x
    a = cv2.imread(f"D:/My Verse/ironlog/mobile/assets/anatomy/{pic}", cv2.IMREAD_UNCHANGED)
    h, w = a.shape[:2]
    assert L.shape == (h * ss, w * ss), (L.shape, a.shape)
    L = np.where(L > 26, 0, L)
    code = np.where(L > 0, L + 32 * (S > 0), 0).astype(np.uint8)
    m = muscle_map(code, np.ones(code.shape, bool), ss)
    m[a[:, :, 3] == 0] = 0
    cv2.imwrite(f"../out/anatomy/{name}", m[:, :, ::-1], [cv2.IMWRITE_PNG_COMPRESSION, 9])
    print(name, m.shape, sorted(np.unique(m[:, :, 0]).tolist()))
    return a, m


def both(side, L, S):
    u = under(side)
    return np.where((S > 0) & ((L == 0) | (L > 26)), u, L)


def front():
    return finish(both("front", z["front"], z["sf"]), z["sf"], "body_front.png", "body_front_map.png")


def back():
    g = np.load(A + "backgrid.npy")
    H, W = g.shape[:2]
    yy, xx = np.mgrid[0:H, 0:W]
    i = np.arange(H * W).reshape(H, W)
    F = np.concatenate(
        [
            np.stack([i[:-1, :-1], i[:-1, 1:], i[1:, 1:]], 2).reshape(-1, 3),
            np.stack([i[:-1, :-1], i[1:, 1:], i[1:, :-1]], 2).reshape(-1, 3),
        ]
    )
    xy = g.reshape(-1, 2) * ss
    _, t, b0, b1 = raster(xy.astype(np.float64), np.zeros(H * W, np.float32), F, 680 * ss, 276 * ss)
    f = F[np.maximum(t, 0)]
    q = np.stack([xx.ravel() * 2, yy.ravel() * 2], 1).astype(np.float32) * ss
    w = np.dstack([b0, b1, 1 - b0 - b1])
    p = (q[f] * w[..., None]).sum(2)
    px = np.clip(p[..., 0], 0, 1439).astype(int)
    py = np.clip(p[..., 1], 0, 2719).astype(int)
    ok = t >= 0
    B = both("back", z["back"], z["sb"])
    return finish(np.where(ok, B[py, px], 0), np.where(ok, z["sb"][py, px], 0), "body_back.png", "body_back_map.png")


if __name__ == "__main__":
    import colorsys

    C = np.array(
        [(0, 0, 0)]
        + [tuple(int(255 * c) for c in colorsys.hsv_to_rgb((i * 0.381966) % 1, 0.75, 0.95)) for i in range(32)],
        float,
    )
    o = []
    for a, m in (front(), back()):
        c = a[:, :, 2::-1].astype(float)
        al = a[:, :, 3:] / 255.0
        k = m[:, :, 0] % 32
        k2 = m[:, :, 1] % 32
        s = m[:, :, 2:] / 255.0
        t = C[k] * (1 - s) + C[k2] * s
        on = ((k > 0) | (k2 > 0))[:, :, None]
        v = np.where(on, c * 0.55 + t * 0.45, c)
        o.append((v * al + 30 * (1 - al)))
    h = np.concatenate(o, 1)
    cv2.imwrite(
        "mm.png", cv2.resize(h[:, :, ::-1].astype(np.uint8), None, fx=1.7, fy=1.7, interpolation=cv2.INTER_CUBIC)
    )
