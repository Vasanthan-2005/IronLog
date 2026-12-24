import numpy as np, cv2, sys

sys.path.insert(0, ".")
from clay import view
from geom import load, vnormals

meta, V, N, F, pid, U = load("male")
np.savez("za.npz", V=V, N=N, F=F, pid=pid, U=U)
m = [str(k["mat"]) for k in meta]
C = np.full((len(meta), 3), 215.0)
for i, k in enumerate(m):
    if "tendon" in k:
        C[i] = (235, 245, 250)
    elif "neutral" in k:
        C[i] = (200, 205, 215)
    elif "muscle_mat" in k and "context" not in k:
        C[i] = (150, 150, 205)
    elif "context_muscle" in k:
        C[i] = (150, 190, 150)
    elif "bone" in k or "cart" in k:
        C[i] = (200, 160, 120)
keep = np.array(["shorts" not in k for k in m])[pid]
F2, p2 = F[keep], pid[keep]
print(len(V), len(F2))
C2 = C[p2]
print(V.min(0), V.max(0))
half = V[:, 1].max() / 2
s = V[:, 1].max() / 1.984
for nm, cy, hf, w in (("t", 1.28, 0.36, 520), ("l", 0.52, 0.54, 420)):
    a = [view(V, N, F2, y, w, 620, 0, cy * s, hf * s, C=C2) for y in (0, 45, 90, 135, 180)]
    cv2.imwrite(f"za_{nm}.png", np.concatenate(a, 1))
