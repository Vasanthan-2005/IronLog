import numpy as np, cv2, importlib.util as il, sys

sys.path.append("../../anat")


def mod(n):
    s = il.spec_from_file_location(n, f"../../anat/{n}.py")
    m = il.module_from_spec(s)
    s.loader.exec_module(m)
    return m


import types

light = mod("light")
sys.modules["light"] = light
tint = mod("tint")
from lab0 import KEYS

A = "D:/My Verse/ironlog/mobile/assets/anatomy/"


def paint(pic, mp, scores, pal="dark"):
    a = cv2.imread(pic, cv2.IMREAD_UNCHANGED)
    m = cv2.imread(mp)[:, :, ::-1]
    rgb = a[:, :, 2::-1].astype(float)
    T = {}
    for k, s in scores.items():
        c, al = tint.heat(abs(s), s < 0, pal)
        t = np.array([tint.over2d(g / 255, c, al) for g in range(256)]).clip(0, 1) * 255
        i = KEYS.index(k) + 1
        T[i] = t
        cov = k in ("gluteus_maximus", "gluteus_medius", "chest_upper", "chest_mid", "chest_lower")
        g = np.arange(256) / 255
        T[i + 32] = t if cov else light.srgb(light.lin(g)[:, None] * 0.6 + light.lin(t / 255) * 0.4) * 255
    out = rgb.copy()
    g = a[:, :, 2]
    c1 = rgb.copy()
    c2 = rgb.copy()
    for i, t in T.items():
        z = m[:, :, 0] == i
        c1[z] = t[g[z]]
        z = (m[:, :, 1] == i) & (m[:, :, 2] > 0)
        c2[z] = t[g[z]]
    s = m[:, :, 2:] / 255.0
    out = c1 * (1 - s) + c2 * s
    bg = np.array([39, 50, 68] if pal == "dark" else [222, 215, 208], float)
    al = a[:, :, 3:] / 255.0
    return out * al + bg * (1 - al)


if __name__ == "__main__":
    O = "../out/anatomy/"
    W = dict(
        anterior_deltoid=0.9,
        lateral_deltoid=0.9,
        posterior_deltoid=0.7,
        biceps=0.8,
        chest_upper=1,
        chest_mid=1,
        chest_lower=0.9,
        rectus_abdominis=1,
        quadriceps=1,
        tibialis_anterior=0.5,
        gastrocnemius=0.9,
        soleus=0.7,
        hamstrings=1,
        lats=0.9,
        traps_mid_lower=0.8,
        rotator_cuff=0.6,
        gluteus_maximus=0.6,
        forearm_flexors=0.3,
        triceps=0.3,
    )
    o = []
    for pal in ("dark", "light"):
        for f, m in (
            (O + "body_front_female.png", O + "body_front_female_map.png"),
            (O + "body_back_female.png", O + "body_back_female_map.png"),
            (A + "body_front.png", O + "body_front_map.png"),
            (A + "body_back.png", O + "body_back_map.png"),
        ):
            p = paint(f, m, W, pal)
            p = cv2.resize(
                p.astype(np.float32),
                (int(p.shape[1] * 900 / p.shape[0]), 900),
                interpolation=cv2.INTER_AREA if p.shape[0] > 900 else cv2.INTER_CUBIC,
            )
            o.append(p) if pal == "dark" or "female" in f else None
    cv2.imwrite("t2.png", np.concatenate(o, 1)[:, :, ::-1].clip(0, 255).astype(np.uint8))
