# the two pictures of the female body for the 2D map, with their muscle maps; the same model, light and colours as the 3D view
import sys
from pic2d import *

W, H, SS = 540, 1020, 4


def make(side):
    d = dict(np.load("still_female.npz"))
    tex = textures("female")
    y0, y1 = d["V"][:, 1].min(), d["V"][:, 1].max()
    half = (y1 - y0) / 2 * 1.012
    g_, cov, lab = draw(d, tex, 0 if side == "front" else 180, W, H, 0, (y0 + y1) / 2, half, SS)
    c, a = shrink(g_, cov, SS)
    m = muscle_map(lab, cov, SS)
    m[a <= 0.004] = 0
    # the engine blends straight colours: carry the colour of the rim outwards so that no dark fringe appears
    o = np.dstack([c[:, :, ::-1], a])
    o = (o * 255 + 0.5).clip(0, 255).astype(np.uint8)
    n = f"body_{side}_female"
    cv2.imwrite(f"../out/anatomy/{n}.png", o, [cv2.IMWRITE_PNG_COMPRESSION, 9])
    cv2.imwrite(f"../out/anatomy/{n}_map.png", m[:, :, ::-1], [cv2.IMWRITE_PNG_COMPRESSION, 9])
    print(
        n,
        o.shape,
        "edge left/right",
        int((a.sum(0) > 0).argmax()),
        W - 1 - int((a.sum(0) > 0)[::-1].argmax()),
        "muscles",
        sorted({int(v) % 32 for v in np.unique(m[:, :, 0])} - {0}),
    )


if __name__ == "__main__":
    for s in sys.argv[1:] or ("front", "back"):
        make(s)
