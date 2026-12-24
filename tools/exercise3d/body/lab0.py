import numpy as np, json, cv2, mh
from geom import D
from relief import Mesh
from clay import view

KEYS = [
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
rng = np.random.default_rng(3)
import colorsys

COL = np.array(
    [(225, 225, 225)]
    + [tuple(int(255 * c) for c in colorsys.hsv_to_rgb((i * 0.381966) % 1, 0.62, 0.95)) for i in range(26)]
    + [(250, 250, 250), (120, 170, 120), (90, 130, 190)],
    float,
)
meta = json.load(open(D + "dec/male.json"))
mk = []
for k in meta:
    n = str(k["mat"])
    c = n.replace("muscle_mat_", "")
    mk.append(
        KEYS.index(c) + 1
        if c in KEYS
        else 27 if "tendon" in n else 28 if "context_muscle" in n else 29 if ("bone" in n or "cart" in n) else 0
    )
mk = np.array(mk)


def labels():
    m = np.load("male_rest2.npz")
    P = m["P"]
    L = np.where(P >= 0, mk[np.maximum(P, 0)], 0)
    return m, L


if __name__ == "__main__":
    m, L = labels()
    X, N, Q = m["Xp"], None, m["Q"]
    T = mh.tris(Q)
    N = mh.normals(X, T)
    C = COL[L]
    cv2.imwrite(
        "lb0.png", np.concatenate([view(X, N, T, y, 440, 900, 0, 1.0, 1.02, C=C) for y in (0, 45, 90, 135, 180)], 1)
    )
    print({(KEYS[i - 1] if 0 < i < 27 else i): int((L == i).sum()) for i in range(30)})
    from collections import Counter

    c = Counter(m["P"][L == 28].tolist())
    print([(meta[k]["extras"], n) for k, n in c.items()][:3])
