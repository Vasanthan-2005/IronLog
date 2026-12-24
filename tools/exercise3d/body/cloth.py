# sportswear cut, as signed distance (metres, inside > 0) in the rest pose; left/right symmetric
import numpy as np, cv2


def sdist(P, xy):  # signed distance to a polygon (inside > 0)
    p = np.asarray(P, np.float64)
    q = np.roll(p, -1, 0)
    a = xy[:, None] - p[None]
    e = (q - p)[None]
    t = np.clip((a * e).sum(2) / np.maximum(1e-12, (e * e).sum(2)), 0, 1)
    d = np.sqrt(((a - e * t[..., None]) ** 2).sum(2)).min(1)
    x, y = xy[:, 0], xy[:, 1]
    c = np.zeros(len(xy), bool)
    for (x0, y0), (x1, y1) in zip(p, q):
        h = (y0 > y) != (y1 > y)
        c ^= h & (x < (x1 - x0) * (y - y0) / ((y1 - y0) if y1 != y0 else 1e-12) + x0)
    return np.where(c, d, -d)


def smin(a, b, k=0.004):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def curve(P, n=8):  # smooth closed outline through the points (Catmull-Rom); a point given twice stays a corner
    P = np.asarray(P, float)
    return P


def spline(P, n=10):
    P = np.asarray(P, float)
    Q = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]])
    o = []
    for i in range(1, len(Q) - 2):
        for t in np.linspace(0, 1, n, endpoint=False):
            o.append(
                0.5
                * (
                    (2 * Q[i])
                    + (-Q[i - 1] + Q[i + 1]) * t
                    + (2 * Q[i - 1] - 5 * Q[i] + 4 * Q[i + 1] - Q[i + 2]) * t * t
                    + (-Q[i - 1] + 3 * Q[i] - 3 * Q[i + 1] + Q[i + 2]) * t**3
                )
            )
    return np.array(o + [P[-1]])


def female(V, N, mid):
    """mid: z of the side line of the body. returns top, shorts"""
    x = np.abs(V[:, 0])
    y = V[:, 1]
    z = V[:, 2]
    xy = np.c_[x, y]
    front = 1 / (1 + np.exp(-(z - mid) / 0.006))
    lowF, lowB = 1.092, 1.100
    neckF = spline(
        [
            (-0.3, 1.236),
            (-0.02, 1.236),
            (0.02, 1.238),
            (0.042, 1.254),
            (0.052, 1.285),
            (0.054, 1.32),
            (0.055, 1.36),
            (0.056, 1.46),
        ]
    )
    armF = spline(
        [
            (0.092, 1.46),
            (0.092, 1.36),
            (0.092, 1.32),
            (0.096, 1.285),
            (0.108, 1.25),
            (0.128, 1.216),
            (0.16, 1.190),
            (0.21, 1.178),
        ]
    )
    F = np.vstack([[(-0.3, lowF)], neckF, armF, [(0.21, 1.0 + 0.092)]])
    neckB = spline(
        [(0.056, 1.46), (0.055, 1.36), (0.054, 1.325), (0.042, 1.288), (0.024, 1.262), (-0.02, 1.252), (-0.3, 1.250)]
    )
    armB = spline(
        [
            (0.21, 1.178),
            (0.15, 1.176),
            (0.105, 1.180),
            (0.070, 1.198),
            (0.054, 1.232),
            (0.060, 1.272),
            (0.080, 1.305),
            (0.091, 1.33),
            (0.092, 1.36),
            (0.092, 1.46),
        ]
    )
    K = np.vstack([[(-0.3, lowB), (0.21, lowB)], armB, neckB])
    dF = sdist(F, xy)
    dB = sdist(K, xy)
    top = front * dF + (1 - front) * dB
    waF = spline([(-0.3, 0.925), (-0.02, 0.925), (0.05, 0.930), (0.10, 0.944), (0.16, 0.958)])
    waB = spline([(-0.3, 0.962), (-0.02, 0.962), (0.05, 0.964), (0.10, 0.962), (0.16, 0.958)])
    lg = lambda s: [(0.30, 0.776 + s), (0.17, 0.764 + s), (0.10, 0.747 + s), (0.0, 0.734 + s), (-0.3, 0.734 + s)]
    sF = sdist(np.vstack([waF, [(0.30, 0.958)], lg(0)]), xy)
    sB = sdist(np.vstack([waB, [(0.30, 0.958)], lg(-0.006)]), xy)
    return top, front * sF + (1 - front) * sB


def male(V, N, mid):
    x = np.abs(V[:, 0])
    y = V[:, 1]
    z = V[:, 2]
    xy = np.c_[x, y]
    front = 1 / (1 + np.exp(-(z - mid) / 0.006))
    wF = [(-0.3, 1.078), (-0.02, 1.078), (0.06, 1.082), (0.12, 1.092), (0.35, 1.098)]
    wB = [(-0.3, 1.104), (-0.02, 1.104), (0.06, 1.104), (0.12, 1.102), (0.35, 1.098)]
    lg = [(0.35, 0.795), (0.22, 0.780), (0.12, 0.762), (0.0, 0.750), (-0.3, 0.750)]
    return front * sdist(wF + lg, xy) + (1 - front) * sdist(wB + lg, xy)
