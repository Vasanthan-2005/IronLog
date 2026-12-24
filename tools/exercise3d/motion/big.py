# large pictures: python big.py out.png modules  id:gender:s:yaw[:pitch[:zoomcx,cy,cz,half]] …
import sys, importlib, numpy as np, cv2
import sheet, pv
from moves import MOVES

[importlib.import_module(x) for x in sys.argv[2].split(",")]
ims = []
for a in sys.argv[3:]:
    q = a.split(":")
    i = int(q[0]) if q[0].isdigit() else q[0]
    m = MOVES[i]
    g = {"m": "male", "f": "female"}[q[1]]
    s = float(q[2])
    y = float(q[3])
    p = float(q[4]) if len(q) > 4 and q[4] else None
    box = None
    if len(q) > 5:
        c = [float(x) for x in q[5].split(",")]
        box = np.array([[c[0] + dx * c[3], c[1] + dy * c[3], c[2]] for dx in (-1, 1) for dy in (-1, 1)])
    im, o, _ = sheet.tile(m, g, s, y, 620, 620, p, box)
    ims.append(im)
n = int(np.ceil(len(ims) / 2)) if len(ims) > 3 else len(ims)
while len(ims) % n:
    ims.append(np.zeros_like(ims[0]))
cv2.imwrite(sys.argv[1], np.concatenate([np.concatenate(ims[i : i + n], 1) for i in range(0, len(ims), n)], 0))
