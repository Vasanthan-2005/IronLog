# shaded pictures of triangle meshes
import numpy as np, cv2
from geom import raster, vnormals


def view(V, N, F, yaw, w, h, cx, cy, half, pitch=0, C=None, amb=0.18):
    a = np.radians(yaw)
    b = np.radians(pitch)
    R = np.array([[np.cos(a), 0, -np.sin(a)], [0, 1, 0], [np.sin(a), 0, np.cos(a)]])
    X = np.array([[1, 0, 0], [0, np.cos(b), -np.sin(b)], [0, np.sin(b), np.cos(b)]])
    M = X @ R
    P = (V - np.array([0, cy, 0])) @ M.T
    n = N @ M.T
    k = h / (2 * half)
    xy = np.stack([w / 2 + (P[:, 0] - cx) * k, h / 2 - P[:, 1] * k], 1).astype(np.float64)
    z, t, b0, b1 = raster(xy, P[:, 2].astype(np.float32), F.astype(np.int32), h, w)
    T = np.maximum(t, 0)
    q = n[F[T, 0]] * b0[..., None] + n[F[T, 1]] * b1[..., None] + n[F[T, 2]] * (1 - b0 - b1)[..., None]
    q /= np.maximum(1e-6, np.linalg.norm(q, axis=2, keepdims=True))
    u = lambda v: np.array(v) / np.linalg.norm(v)
    s = amb + 0.72 * np.clip(q @ u([-0.45, 0.6, 0.66]), 0, 1) + 0.22 * np.clip(q @ u([0.8, 0.1, 0.45]), 0, 1)
    col = (
        np.full(3, 232.0)
        if C is None
        else (
            C[T]
            if len(C) == len(F)
            else (C[F[T, 0]] * b0[..., None] + C[F[T, 1]] * b1[..., None] + C[F[T, 2]] * (1 - b0 - b1)[..., None])
        )
    )
    o = s[..., None] * col
    o[t < 0] = (60, 45, 40)
    return o.clip(0, 255).astype(np.uint8)
