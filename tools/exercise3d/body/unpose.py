# sculpt in the atlas pose -> rest pose of the skeleton (exact inverse of the skinning)
import numpy as np, mh, rig, cv2
from fitpose import Fit, U
from relief import Mesh
from clay import view

x = np.load("fitpose.npz")["x"]
V0 = mh.body("male", muscle=1, weight=0.5, height=0.6, prop=1) * 0.1
V0[:, 1] -= V0[U, 1].min()
f = Fit(V0)
G, P, A = f.pose(x)
t = P - np.einsum("jab,jb->ja", A, f.J)
d = np.load("wrap0.npz")
q = d["q"]
s = np.load("sculpt0.npz")["V"]
W = rig.weights()[U]
Vx, Q = d["X"], q
at = [W]
for _ in range(2):
    Vx, Q, at = mh.subdivide(Vx, Q, at)
W2 = at[0]
W2 /= W2.sum(1, keepdims=True)
M = np.einsum("vj,jab->vab", W2, A)
T = W2 @ t
rest = np.linalg.solve(M, (s - T)[..., None])[..., 0]
smooth = np.linalg.solve(M, (Vx - T)[..., None])[..., 0]
print("det range", np.linalg.det(M).min(), np.linalg.det(M).max())
np.savez("male_rest2.npz", V=rest, B=smooth, Q=Q, W=W2.astype(np.float32), J=f.J)
if __name__ == "__main__":
    m = Mesh(rest, Q)
    N = mh.normals(rest, m.T)
    cv2.imwrite(
        "ur.png", np.concatenate([view(rest, N, m.T, y, 480, 900, 0, 0.96, 0.98) for y in (0, 45, 90, 135, 180)], 1)
    )
