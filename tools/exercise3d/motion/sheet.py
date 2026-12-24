# contact sheet: python sheet.py out.png module[,module] id id …   (start, half way, end for the male; start, end for the female)
import sys, importlib, numpy as np, cv2, time
import pv
from moves import MOVES, solve, samples
from gym import GYM, color


def props(pr):
    out = []
    for k, (p, R, sc) in pr.items():
        n = k.split("#")[0]
        for v, nn, t, m in GYM[n][0].p:
            out.append(((v * np.array(sc)) @ R.T + p, nn @ R.T, t, color(m)))
    return out


def tile(m, g, s, yaw, w=250, h=300, pitch=None, box=None):
    b = pv.body(g)
    o, pr = solve(m, b, s)
    sc = pv.scene(g, o, props(pr))
    if box is None and m.zoom:
        k, h_ = m.zoom
        c = o[k]
        c = np.asarray(c[1] if isinstance(c, tuple) else c)
        box = np.array(
            [
                c + [dx * h_ * b.k * 0.3, dy * h_ * b.k, dz * h_ * b.k * 0.3]
                for dx in (-1, 1)
                for dy in (-1, 1)
                for dz in (-1, 1)
            ]
        )
    im = pv.shot(sc, yaw, m.pitch if pitch is None else pitch, w, h, box)
    return im, o, sc


def row(m, w=250, h=300, alt=True):
    r = []
    L = [
        ("male", 0.0, m.cam),
        ("male", 0.5, m.cam),
        ("male", 1.0, m.cam),
        ("female", 0.0, m.cam),
        ("female", 1.0, m.cam),
    ] + ([("male", 1.0, m.cam + m.alt)] if alt else [])
    if m.cyc:
        L = [
            (g, s * 0.999 if s == 1 else s, y)
            for g, s, y in (
                ("male", 0, m.cam),
                ("male", 0.25, m.cam),
                ("male", 0.5, m.cam),
                ("female", 0, m.cam),
                ("female", 0.75, m.cam),
                ("male", 0.25, m.cam + m.alt),
            )
        ]
    for g, s, y in L:
        im, o, _ = tile(m, g, s, y, w, h)
        e = o["err"] * 1000
        if e > 4:
            cv2.putText(im, f"{e:.0f}mm", (w - 60, h - 6), 0, 0.45, (60, 60, 255), 1)
        r.append(im)
    cv2.putText(r[0], f"{m.id} {m.name}"[:34], (4, 13), 0, 0.42, (255, 255, 255), 1)
    return np.concatenate(r, 1)


if __name__ == "__main__":
    t = time.time()
    out = sys.argv[1]
    [importlib.import_module(x) for x in sys.argv[2].split(",")]
    ids = [int(x) if x.isdigit() else x for x in sys.argv[3:]] or sorted(MOVES, key=str)
    R = [row(MOVES[i]) for i in ids]
    if len(R) % 2 and len(R) > 1:
        R.append(np.zeros_like(R[0]))
    cv2.imwrite(
        out, np.concatenate([np.concatenate(R[i : i + 2], 1) for i in range(0, len(R), 2)], 0) if len(R) > 1 else R[0]
    )
    print(len(ids), "exercises", round(time.time() - t, 1), "s")
