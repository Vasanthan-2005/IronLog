# joints of the athletes (written by body/rig.py)
import json, os
import numpy as np

DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "data")
_S = json.load(open(os.path.join(DATA, "skeleton.json")))
NAMES, PARENT = _S["names"], _S["parents"]
IDX = {n: i for i, n in enumerate(NAMES)}


def straight(J):  # twist joints exactly on the line between the main joints
    import numpy as np

    J = np.array(J, float)
    for s in "LR":
        for a, m, b in (
            ("upperarm01", "upperarm02", "lowerarm01"),
            ("lowerarm01", "lowerarm02", "wrist"),
            ("upperleg01", "upperleg02", "lowerleg01"),
            ("lowerleg01", "lowerleg02", "foot"),
        ):
            A, M, B = (J[IDX[n + "." + s]] for n in (a, m, b))
            d = B - A
            J[IDX[m + "." + s]] = A + d * ((M - A) @ d) / (d @ d)
    return J
