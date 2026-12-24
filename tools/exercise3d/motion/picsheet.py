# contact sheet of the exercise pictures on the app's tile colours.  python picsheet.py <folder> <out.png> [columns] [ids…]
import sys, glob, os, cv2, numpy as np

d, o = sys.argv[1:3]
c = int(sys.argv[3]) if len(sys.argv) > 3 else 6
ids = sys.argv[4:]
F = sorted(
    glob.glob(d + "/*.webp"),
    key=lambda f: (lambda k: (0, int(k[0]), k[1]) if k[0].isdigit() else (1, k[0], k[1]))(
        os.path.basename(f)[:-5].rsplit("_", 1)
    ),
)
F = [f for f in F if not ids or os.path.basename(f)[:-5].rsplit("_", 1)[0] in ids]
T = []
for f in F:
    a = cv2.imread(f, cv2.IMREAD_UNCHANGED).astype(np.float32)
    al = a[:, :, 3:] / 255
    bg = (
        np.array([0x1C, 0x12, 0x0D], float)
        if f.endswith("_m.webp") or "-d" in sys.argv
        else np.array([0xD2, 0xD8, 0xDF], float)
    )
    t = a[:, :, :3] * al + bg * (1 - al)
    t = np.pad(t, ((0, 18), (0, 6), (0, 0)), constant_values=60).astype(np.uint8).copy()
    cv2.putText(t, os.path.basename(f)[:-5], (6, 270), 0, 0.45, (255, 255, 255), 1, cv2.LINE_AA)
    T.append(t)
while len(T) % c:
    T.append(np.full_like(T[0], 60))
cv2.imwrite(o, np.concatenate([np.concatenate(T[i : i + c], 1) for i in range(0, len(T), c)], 0))
print(len(F), "pictures", np.shape(T[0]))
