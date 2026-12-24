# strength machines. every GYM entry is one rigid node; moving and adjustable parts are nodes of their own. metres, y up
from gym import *

I3 = np.eye(3)


# ------------------------------------------------------------------ kit: parts that all machines share
def lr(name, p):
    piece(name + "L", p)
    piece(name + "R", p.mirror())  # a part for the left side and its mirror image


def _rr(w, d, rc, n):  # outline of a rounded rectangle in the xz plane with its normals
    P, N = [], []
    for cx, cz, t0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        for t in np.radians(np.linspace(t0, t0 + 90, n + 1)):
            c, s = np.cos(t), np.sin(t)
            P.append((cx * (w / 2 - rc) + rc * c, cz * (d / 2 - rc) + rc * s))
            N.append((c, s))
    return np.array(P), np.array(N)


def solid(w, d, rc, rings, m, n=3, caps=(True, True), taper=0.0):
    """rounded-rectangle solid along y. rings = [(y, inset, upward part of the normal), â€¦] from bottom to top; taper = relative change of the width along +z"""
    P, N = _rr(w, d, rc, n)
    M = len(P)
    V, Q, F = [], [], []
    k = np.arange(M)
    j = (k + 1) % M
    for y, i, u in rings:
        q = P - N * i
        q = np.c_[q[:, 0] * (1 + taper * q[:, 1] / d), q[:, 1]]
        V.append(np.c_[q[:, 0], np.full(M, y), q[:, 1]])
        s = np.sqrt(max(0, 1 - u * u))
        Q.append(np.c_[N[:, 0] * s, np.full(M, u), N[:, 1] * s])
    for i in range(len(rings) - 1):
        o, q = i * M, (i + 1) * M
        F += [np.stack([o + k, q + k, o + j], 1), np.stack([o + j, q + k, q + j], 1)]
    b = len(rings) * M
    if not any(caps):
        y0 = (rings[0][0] + rings[-1][0]) / 2
        V.append(np.array([(0, y0 - 0.002, 0), (0, y0 + 0.002, 0), (0, y0, 0.004)]))
        Q.append(np.tile((1.0, 0, 0), (3, 1)))
        F.append(np.array([[b, b + 1, b + 2]]))
        b += 3
    for r, s, on in ((0, -1.0, caps[0]), (len(rings) - 1, 1.0, caps[1])):
        if on:
            V.append(V[r])
            Q.append(np.tile((0, s, 0), (M, 1)).astype(float))
            f = np.stack([np.zeros(M - 2, int), np.arange(1, M - 1), np.arange(2, M)], 1) + b
            F.append(f[:, ::-1] if s > 0 else f)
            b += M
    V, Q, F = np.concatenate(V), np.concatenate(Q), np.concatenate(F)
    g = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    bad = (g * Q[F].sum(1)).sum(1) < 0
    F[bad] = F[bad][:, ::-1]
    return Piece((V, Q, F, m))


def cushion(w, d, h=0.062, rc=0.045, e=0.016, n=3, taper=0.0, plate_=True):
    """upholstered pad: top surface at y=0, w along x, d along z; coloured seam, carrier plate underneath"""
    p = solid(
        w,
        d,
        rc,
        [(-h, 0.007, -0.5), (-h + 0.009, 0, 0), (-e, 0, 0.05), (-e * 0.32, e * 0.34, 0.68), (0, e * 1.25, 1.0)],
        "pad",
        n,
        taper=taper,
    ) + solid(w, d, rc, [(-h * 0.74, -0.0014, 0), (-h * 0.74 + 0.0055, -0.0014, 0)], "accent", n, (False, False), taper)
    return (
        p + solid(w - 0.03, d - 0.03, rc - 0.012, [(-h - 0.012, 0, 0), (-h, 0, 0)], "iron", 2, taper=taper)
        if plate_
        else p
    )


def block(w, h, d, m="frame", c=(0, 0, 0)):  # plain box (12 triangles) for small or hidden parts
    x, y, z = w / 2, h / 2, d / 2
    V = [(i * x, j * y, k * z) for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)]
    F = [
        (0, 1, 3),
        (0, 3, 2),
        (4, 6, 7),
        (4, 7, 5),
        (0, 4, 5),
        (0, 5, 1),
        (2, 3, 7),
        (2, 7, 6),
        (0, 2, 6),
        (0, 6, 4),
        (1, 5, 7),
        (1, 7, 3),
    ]
    return Piece((*flat(V, F), m)).at(c)


def rod(a, b, r, m="steel", n=8, ends=False):  # slim round bar, open ends unless they are visible
    a, b = np.asarray(a, float), np.asarray(b, float)
    L = np.linalg.norm(b - a)
    x = nrm(b - a)
    u = nrm(np.cross(x, (0, 1, 0) if abs(x[1]) < 0.95 else (1, 0, 0)))
    return lathe([(0, 0), (0, r), (L, r), (L, 0)] if ends else [(0, r), (L, r)], m, "x", n).at(
        a, np.stack([x, u, np.cross(x, u)], 1)
    )


def foam(x0, x1, r=0.055, y=0.0, z=0.0, n=18):  # foam roller along x with end discs
    a, b = min(x0, x1), max(x0, x1)
    p = lathe([(a, 0), (a, r * 0.74), (a + 0.011, r), (b - 0.011, r), (b, r * 0.74), (b, 0)], "pad", n=n, sharp=70)
    q = Piece(*[lathe([(x + s * 0.002, r * 0.46), (x + s * 0.002, 0)], "accent", n=9) for x, s in ((a, -1), (b, 1))])
    return (p + q).at((0, y, z))


def hub(c, ax="x", r=0.046, w=0.085, cap="accent", n=16, both=True):  # bearing housing with cover discs
    p = lathe(
        [(-w / 2, 0), (-w / 2, r - 0.005), (-w / 2 + 0.005, r), (w / 2 - 0.005, r), (w / 2, r - 0.005), (w / 2, 0)],
        "iron",
        ax,
        n,
    )
    for s in (-1, 1) if both else (1,):
        p = p + lathe([(s * (w / 2 + 0.0015), r * 0.60), (s * (w / 2 + 0.0015), 0)], cap, ax, n)
    return p.at(c)


def grip(a, b, r=0.0165, n=12):  # rubber handgrip on a tube that ends at b, with an end collar
    a, b = np.asarray(a, float), np.asarray(b, float)
    L = np.linalg.norm(b - a)
    x = nrm(b - a)
    u = nrm(np.cross(x, (0, 1, 0) if abs(x[1]) < 0.95 else (1, 0, 0)))
    return (
        lathe([(0, 0), (0, r), (L, r)], "rubber", "x", n)
        + lathe([(L - 0.004, r), (L - 0.004, r + 0.0045), (L + 0.004, r + 0.0045), (L + 0.004, 0)], "light", "x", n)
    ).at(a, np.stack([x, u, np.cross(x, u)], 1))


def cam(r, x=0.0, w=0.022, n=26):  # cable disc on a pivot along x, with the cable in its groove
    return (
        lathe([(-w / 2, 0), (-w / 2, r + 0.007), (-0.004, r), (0.004, r), (w / 2, r + 0.007), (w / 2, 0)], "iron", n=n)
        + lathe([(-0.0032, r + 0.003), (0.0032, r + 0.003)], "cable", n=n)
    ).at((x, 0, 0))


def foot(x, z, w=0.075, d=0.10):
    return block(w, 0.024, d, "rubber", (x, 0.012, z))


def rail(a, b, w=0.07, h=0.05, m="frame"):
    return beam(a, b, w, h, m)  # floor tube


SPT = 22.0
SPW, SPD = 0.125, 0.205  # shoulder pads slope outwards like the shoulders; their width and depth


def shoulderpad(c):
    return (
        cushion(SPW, SPD, 0.060, 0.045).at((0, 0, 0), RX(180)) + block(0.09, 0.014, 0.17, "iron", (0, 0.080, -0.005))
    ).at(
        c, RZ(-SPT)
    )  # left pad, c = middle of its underside


RAIL = 0.047  # centre height of the floor tubes (they stand on rubber feet)


def discs(
    r=0.225, w=0.042, n=2, seg=26
):  # n weight plates side by side as one part: from x=0 outwards along +x, axis = x
    f = [(0, 0.026), (0, r - 0.006)]
    for i in range(n):
        x = i * w
        f += [(x + 0.006, r), (x + w - 0.006, r)] + ([(x + w, r - 0.008)] if i < n - 1 else [])
    x = n * w
    f += [(x, r - 0.006), (x, r * 0.86), (x - 0.009, r * 0.80), (x - 0.009, r * 0.40), (x, r * 0.34), (x, 0.026)]
    return lathe(f, "rubber", n=seg) + lathe([(x - 0.0085, r * 0.60), (x - 0.0085, r * 0.68)], "accent", n=seg)


piece(
    "mc_plates", discs(), 6
)  # a pair of plates for the horns of plate-loaded machines, origin on the axis at the inner face, extends along +x


def horn(x0, x1, r=0.0245, c=(0, 0, 0), n=16):  # sleeve for plates along x with a stop collar at x0
    s = np.sign(x1 - x0)
    return lathe(
        [
            (x0 - s * 0.012, 0),
            (x0 - s * 0.012, 0.040),
            (x0, 0.040),
            (x0, r),
            (x1 - s * 0.004, r),
            (x1, r - 0.004),
            (x1, 0),
        ],
        "steel",
        n=n,
        c=c,
    )


# compact weight stack: open side faces +z (towards the machine), centre of its foot at the origin. top pulley over the stack, second run behind the plates
TWH = 1.46
TWP = TWH - 0.105
NST = 5
STK = (
    0.090 + 0.036 * NST
)  # height; centre height of the top pulley; plates that stay down; rest height of the moving part


def _quad(w, h, c, m):
    x, y, z = c
    return Piece(
        (
            *flat(
                [
                    (x - w / 2, y - h / 2, z),
                    (x + w / 2, y - h / 2, z),
                    (x + w / 2, y + h / 2, z),
                    (x - w / 2, y + h / 2, z),
                ],
                [(0, 1, 2), (0, 2, 3)],
            ),
            m,
        )
    )


def _wplate(y, top=False):
    return block(0.27, 0.0305, 0.12, "iron", (0, y + 0.0155, 0)) + _quad(0.040, 0.013, (0, y + 0.0155, 0.0604), "white")


def _mtower(h=TWH, w=0.40):
    q = (
        (
            solid(0.036, 0.20, 0.012, [(0.022, 0, 0), (h, 0, 0)], "frame", 2).at((w / 2, 0, -0.012))
            + block(0.036, 0.022, 0.20, "rubber", (w / 2, 0.011, -0.012))
        ).both()
        + solid(w + 0.075, 0.225, 0.028, [(h - 0.012, 0, 0), (h + 0.030, 0, 0), (h + 0.040, 0.010, 1.0)], "iron", 2).at(
            (0, 0, -0.012)
        )
        + solid(w + 0.077, 0.227, 0.029, [(h - 0.001, 0, 0), (h + 0.004, 0, 0)], "accent", 2, (False, False)).at(
            (0, 0, -0.012)
        )
    )
    q = (
        q
        + block(w - 0.03, h - 0.09, 0.008, "iron", (0, h / 2 + 0.035, -0.098))
        + box(w - 0.02, 0.055, 0.185, "frame", 0.005, (0, 0.053, -0.012))
        + rod((0.085, 0.075, 0), (0.085, h - 0.01, 0), 0.009, "steel", 9).both()
        + Piece(*[_wplate(0.088 + 0.036 * i) for i in range(NST)])
    )
    y = h - 0.105
    a = np.linspace(0, np.pi, 7)
    wrap = tube([(0, y + 0.036 * np.sin(t), -0.036 + 0.036 * np.cos(t)) for t in a], 0.0032, "cable", 6, 0, cap=False)
    return (
        q
        + lathe(
            [(-0.011, 0), (-0.011, 0.043), (-0.004, 0.0345), (0.004, 0.0345), (0.011, 0.043), (0.011, 0)], "light", n=14
        ).at((0, y, -0.036))
        + block(0.030, 0.095, 0.026, "iron", (0, y + 0.036, -0.036))
        + wrap
        + rod((0, 0.08, -0.072), (0, y, -0.072), 0.0032, "cable", 6)
    )


piece("mc_tower", _mtower(), 1)
piece(
    "mc_stack",
    Piece(*[_wplate(0.036 * i, i == 8) for i in range(9)])
    + rod((0, 0.31, 0), (0, 0.375, 0), 0.012, "steel", 10, True)
    + block(0.06, 0.030, 0.10, "accent", (0, 0.337, 0))
    + block(0.012, 0.012, 0.05, "red", (0, 0.016, 0.082)),
    1,
)  # rests at y=STK in the tower and rises with the cable


def stack(pos, R=I3, rise=0.0):  # tower with its weight raised: three nodes
    p = np.asarray(pos, float)
    f = lambda y: p + [0, y, 0]
    return {"mc_tower": (p, R), "mc_stack": (f(STK + rise), R), "cable": line(f(STK + rise + 0.37), f(TWP))}


# seat: origin = middle of the rear edge on the top surface, post slides in a sleeve of the frame. back pad: origin = hinge line on its surface, pad goes up along +y, faces +z
piece(
    "mc_seat",
    cushion(0.40, 0.35, 0.066, 0.055, 0.020).at((0, 0, 0.175))
    + block(0.20, 0.016, 0.22, "iron", (0, -0.085, 0.19))
    + beam((0, -0.085, 0.20), (0, -0.40, 0.20), 0.052, 0.052, "light"),
)
piece(
    "mc_step", block(0.50, 0.95, 0.30, "iron", (0, 0.475, 0)) + block(0.48, 0.05, 0.28, "rubber", (0, 0.975, 0)), 2
)  # foot platform for shorter athletes: unit height, scaled to size

# pulley box: the cable of a cable disc disappears into it; stands on a floor tube, origin on the floor under the cable
PBOX = 0.150
piece(
    "mc_pbox",
    box(0.062, 0.080, 0.120, "iron", 0.008, (0, 0.105, 0)) + block(0.016, 0.004, 0.050, "cable", (0, 0.1455, 0)),
    2,
)
# ------------------------------------------------------------------ knee machines: leg extension and seated leg curl
# pivot (= knee joint) at KNEE; the seat is fixed, the back pad slides on its rail to suit the thigh length, the roller slides on the lever
KNEE = (0.660, 0.500)
LSEAT = 0.600
CAMX = -0.342
CAMR = 0.125
LEVX = -0.290  # height and depth of the pivot; height of the seat surface; cable disc; lever arm


def _legbase():
    q = (
        rail((0, RAIL, -0.46), (0, RAIL, 0.36))
        + rail((-0.30, RAIL, -0.46), (0.30, RAIL, -0.46))
        + rail((-0.385, RAIL, 0.36), (0.28, RAIL, 0.36))
        + foot(-0.27, -0.46)
        + foot(0.27, -0.46)
        + foot(0.25, 0.36)
    )
    q = (
        q
        + beam((0, 0.06, -0.27), (0, 0.48, -0.27), 0.06, 0.07)
        + beam((0, 0.06, 0.0), (0, 0.48, 0.06), 0.06, 0.07)
        + beam((0, 0.495, -0.48), (0, 0.495, 0.25), 0.065, 0.055, "frame")
        + cushion(0.40, 0.43, 0.070).at((0, LSEAT, 0.155))
        + block(0.22, 0.014, 0.30, "iron", (0, 0.526, 0.14))
    )
    return (
        q
        + (
            tube(
                [(0.02, 0.485, 0.02), (0.262, 0.485, 0.02), (0.262, 0.582, 0.02), (0.262, 0.582, 0.15)],
                0.0135,
                "light",
                8,
                0.045,
                cap=False,
            )
            + grip((0.262, 0.582, 0.045), (0.262, 0.582, 0.160))
        ).both()
    )


TOWX = -0.660


def _pivotpost(
    zk=KNEE[1], zt=0.12, zb=0.36, zc=KNEE[1] + CAMR, far=None
):  # bearing post on the athlete's right side (foot at zb), floor tubes to the weight stack at zt and to the pulley box at zc
    y = KNEE[0]
    x = -0.392
    e = max(zk, zb, zc, zt) + 0.045
    f = min(zk, zb, zc, zt) - 0.045
    q = (
        beam((x, 0.06, zb), (x, y - 0.02, zk), 0.05, 0.075)
        + hub((x, y, zk), "x", 0.052, 0.066)
        + rail((x, RAIL, f), (x, RAIL, e), 0.06)
        + rail((-0.56, RAIL, zt), (0, RAIL, zt), 0.06)
        + rail((x, RAIL, zc), (CAMX + 0.02, RAIL, zc), 0.06, 0.04)
    )
    return q + foot(x, e - 0.05) + foot(x, f + 0.05)


piece("legx_frame", _legbase() + _pivotpost())


def _slideback(
    inc, h=0.55, w=0.32, rail_y=-0.105
):  # back pad on a slider: origin = where the pad's surface meets the seat surface; inclination is fixed
    R = RX(-inc)
    p = cushion(w, h, 0.066, 0.06).at(R @ V3(0, h / 2 + 0.035, 0), R @ RX(90))
    z = -(0.066 + 0.030) / np.cos(inc * np.pi / 180)
    return (
        p
        + beam(R @ V3(0, 0.13, -0.086), R @ V3(0, h - 0.05, -0.086), 0.10, 0.020, "iron")
        + beam((0, rail_y + 0.02, z - 0.06), R @ V3(0, 0.36, -0.105), 0.05, 0.05, "light")
        + box(0.090, 0.080, 0.13, "light", 0.006, (0, rail_y, z - 0.06))
        + lathe(
            [(0.045, 0.0), (0.045, 0.010), (0.070, 0.010), (0.070, 0.019), (0.090, 0.019), (0.090, 0)], "accent", n=9
        ).at((0, rail_y, z - 0.06))
    )


LEGINC = 12.0
piece("legx_back", _slideback(LEGINC))


# lever: origin on the pivot axis in the middle plane, hangs along -y on the athlete's right side. rollers: origin on the lever arm's axis, foam in front of (+z) or behind the shins
def _leglever(L=0.47):
    x = LEVX
    return (
        cam(CAMR, CAMX)
        + rod((-0.372, 0, 0), (-0.262, 0, 0), 0.020, "steel", 12, True)
        + lathe([(x - 0.024, 0.020), (x - 0.024, 0.056), (x + 0.024, 0.056), (x + 0.024, 0.020)], "light", n=20)
        + beam((x, -0.02, 0), (x, -L, 0), 0.038, 0.055, "light")
        + block(0.032, 0.02, 0.049, "rubber", (x, -L - 0.008, 0))
    )


RROLL = 0.050
ROLF = 0.076
ROLB = 0.108  # radius of the foam; distance foam axis - line through knee and ankle, in front of the shin / behind the ankle


def _legroller(z, x1=0.215):
    x = LEVX
    return (
        foam(-0.215, x1, RROLL, 0, z)
        + rod((x - 0.012, 0, z), (-0.21, 0, z), 0.012, "steel", 10, True)
        + box(0.058, 0.075, 0.075, "iron", 0.005, (x, 0, 0))
        + beam((x, 0, 0), (x, 0, z + np.sign(z) * 0.012), 0.026, 0.048, "iron")
        + lathe(
            [
                (x - 0.029, 0),
                (x - 0.029, 0.009),
                (x - 0.048, 0.009),
                (x - 0.048, 0.018),
                (x - 0.064, 0.018),
                (x - 0.064, 0),
            ][::-1],
            "accent",
            n=9,
        )
    )


piece("legx_lever", _leglever())
piece("legx_roller", _legroller(ROLF))
piece("legc_roller", _legroller(-ROLB))
piece("legc_roller1", _legroller(-ROLB, -0.035))  # roller1: short foam for one leg
# thigh hold-down of the seated leg curl: origin = middle of the foam, its post slides in a sleeve at the bearing post (sleeve = own node, fixed)
CLZ = KNEE[1] - 0.085
piece(
    "legc_clamp",
    foam(-0.20, 0.20, 0.058) + tube([(-0.19, 0, 0), (-0.392, 0, 0), (-0.392, -0.30, 0)], 0.015, "light", 8, 0.05),
)
piece(
    "legc_sleeve",
    box(0.060, 0.090, 0.062, "iron", 0.006, (-0.392, 0.500, CLZ))
    + box(0.040, 0.050, 0.080, "frame", 0.004, (-0.392, 0.500, CLZ + 0.050))
    + lathe(
        [(-0.422, 0), (-0.422, 0.009), (-0.440, 0.009), (-0.440, 0.018), (-0.456, 0.018), (-0.456, 0)][::-1],
        "accent",
        n=9,
    ).at((0, 0.500, CLZ)),
)
# ------------------------------------------------------------------ lying leg curl. head towards +z; pivot at KNEEL; thigh pad fixed, chest pad with handles slides to suit the thigh length
KNEEL = (0.660, -0.500)
LTOP = 0.600
CTOP = 0.628
CTILT = 14.0  # height of the thigh pad, of the chest pad at its hip end, slope towards the head


def _lyframe():
    z = KNEEL[1]
    q = (
        _pivotpost(z, -0.10, -0.36, z - CAMR)
        + rail((0, RAIL, -0.40), (0, RAIL, 0.56))
        + rail((-0.392, RAIL, -0.36), (0.28, RAIL, -0.36))
        + rail((-0.28, RAIL, 0.56), (0.28, RAIL, 0.56))
        + foot(0.25, -0.36)
        + foot(-0.25, 0.56)
        + foot(0.25, 0.56)
    )
    q = (
        q
        + beam((0, 0.06, -0.27), (0, 0.47, -0.27), 0.06, 0.07)
        + beam((0, 0.06, 0.42), (0, 0.47, 0.30), 0.06, 0.07)
        + beam((0, 0.480, -0.40), (0, 0.480, 0.50), 0.065, 0.055)
    )
    return q + cushion(0.42, 0.27, 0.070).at((0, LTOP, -0.275)) + block(0.20, 0.016, 0.22, "iron", (0, 0.515, -0.275))


piece("lyc_frame", _lyframe())


def _lychest(L=0.41):  # origin: hip end of the pad's surface; carriage on the middle tube, handles in front
    R = RX(CTILT)
    p = cushion(0.36, L, 0.070, 0.07).at(R @ V3(0, 0, L / 2 + 0.005), R) + block(
        0.16, 0.018, 0.28, "iron", (0, 0, 0)
    ).at(R @ V3(0, -0.088, 0.21), R)
    y = 0.480 - CTOP
    p = (
        p
        + box(0.090, 0.080, 0.16, "light", 0.006, (0, y, 0.20))
        + beam((0, y + 0.03, 0.20), R @ V3(0, -0.085, 0.22), 0.06, 0.09, "light")
        + lathe(
            [(0.045, 0.0), (0.045, 0.010), (0.070, 0.010), (0.070, 0.019), (0.090, 0.019), (0.090, 0)], "accent", n=9
        ).at((0, y, 0.20))
    )
    return (
        p
        + tube([(0, y - 0.02, 0.24), (0, y - 0.02, 0.40), (0, -0.318, 0.545)], 0.019, "light", 8, 0.05, cap=False)
        + tube([(-0.255, -0.318, 0.545), (0.255, -0.318, 0.545)], 0.0135, "light", 8, 0, cap=False)
        + (grip((0.115, -0.318, 0.545), (0.262, -0.318, 0.545))).both()
    )


piece("lyc_chest", _lychest())
# ------------------------------------------------------------------ standing leg curl (right leg works). pivot at KNEES; the athlete stands on a height-adjustable plate, thighs against the pad
KNEES = (0.660, 0.0)
STPAD = (0.905, 0.108)  # thigh pad: height of its middle, depth of its surface
STGRIP = ((0.210, 1.140, 0.375), (0.210, 1.275, 0.425))  # upright handles, bottom and top


def _stframe():
    z = KNEES[1]
    q = (
        _pivotpost(z, 0.42, 0.14, z - CAMR)
        + rail((0, RAIL, 0.46), (0, RAIL, -0.22))
        + rail((-0.392, RAIL, 0.42), (0.30, RAIL, 0.42))
        + foot(0.27, 0.42)
        + foot(0, -0.19)
    )
    a, b = V3(0, 0.06, 0.42), V3(0, 1.120, 0.333)
    q = q + beam(a, b, 0.06, 0.075)
    y, zp = STPAD
    q = (
        q
        + cushion(0.44, 0.20, 0.070, 0.05).at((0, y, zp), RX(-90))
        + block(0.24, 0.12, 0.016, "iron", (0, y, zp + 0.088))
        + beam((0, y, zp + 0.09), (0, y, 0.36), 0.05, 0.07)
    )
    g0, g1 = V3(*STGRIP[0]), V3(*STGRIP[1])
    return (
        q
        + (
            tube([(0, 1.105, 0.345), (g0[0], 1.105, 0.362), g1], 0.0145, "light", 8, 0.045, cap=False)
            + grip(g0 + (g1 - g0) * 0.04, g1, 0.0175)
        ).both()
        + box(0.09, 0.06, 0.09, "frame", 0.006, (0, 1.105, 0.340))
    )


piece("stc_frame", _stframe())
piece(
    "stc_step",
    box(0.30, 0.028, 0.40, "iron", 0.005, (0.150, -0.018, 0.02))
    + block(0.28, 0.004, 0.38, "rubber", (0.150, -0.002, 0.02))
    + beam((0.06, -0.047, 0.02), (0.06, -0.047, 0.39), 0.05, 0.03)
    + box(0.13, 0.075, 0.115, "light", 0.006, (0.02, -0.040, 0.418))
    + lathe(
        [(0.085, 0.0), (0.085, 0.010), (0.105, 0.010), (0.105, 0.019), (0.125, 0.019), (0.125, 0)], "accent", n=9
    ).at((0, -0.040, 0.42)),
)  # origin: top surface of the foot plate, slides on the front post
# ------------------------------------------------------------------ hip abduction / adduction. leg levers turn about upright axes through the hip joints; the back pad slides so that the hips are over the axes
HIPX = 0.105
HSEAT = 0.580
HIPINC = 22.0
HARM = 0.165
HIPCAM = (
    0.064  # axes at x=±HIPX, z=0; height of the seat; inclination of the back pad; the lever arm runs outside the calf
)
HFT = (
    (0.150, 0.430),
    (0.820, 0.040),
)  # the lever's sloping arm carries the foot rest: (distance from the axis, height) of its ends


def _hipframe():
    q = (
        rail((0, RAIL, -0.78), (0, RAIL, 0.27))
        + rail((-0.30, RAIL, 0.23), (0.30, RAIL, 0.23))
        + rail((-0.27, RAIL, -0.46), (0.27, RAIL, -0.46))
        + foot(0.27, 0.23)
        + foot(-0.27, 0.23)
        + foot(0.24, -0.46)
        + foot(-0.24, -0.46)
    )
    q = (
        q
        + beam((0, 0.06, 0), (0, 0.52, 0), 0.058, 0.10)
        + beam((0, 0.06, -0.40), (0, 0.47, -0.40), 0.06, 0.07)
        + beam((0, 0.475, -0.58), (0, 0.475, 0.05), 0.065, 0.055)
    )  # column, rear post, rail of the back pad
    q = (
        q
        + (
            box(0.115, 0.014, 0.13, "frame", 0.004, (0.085, 0.487, 0))
            + box(0.115, 0.014, 0.13, "frame", 0.004, (0.085, 0.330, 0))
        ).both()
        + cushion(0.42, 0.38, 0.066).at((0, HSEAT, 0.075))
        + block(0.20, 0.030, 0.26, "iron", (0, 0.499, 0.06))
    )
    return (
        q
        + (
            tube(
                [(0.02, 0.475, -0.10), (0.285, 0.475, -0.10), (0.285, 0.605, -0.10), (0.285, 0.605, 0.05)],
                0.0135,
                "light",
                8,
                0.05,
                cap=False,
            )
            + grip((0.285, 0.605, -0.075), (0.285, 0.605, 0.045))
        ).both()
        + box(0.17, 0.10, 0.10, "iron", 0.01, (0, 0.375, -0.33))
    )


piece("hip_frame", _hipframe())
piece("hip_back", _slideback(HIPINC, 0.50))


# lever: origin on the axis at floor level, +z along the thigh. cable disc under the arm
def _harm(z):
    return HFT[0][1] + (z - HFT[0][0]) / (HFT[1][0] - HFT[0][0]) * (HFT[1][1] - HFT[0][1])


def _hiplever():
    a, b = V3(HARM, HFT[0][1], HFT[0][0]), V3(HARM, HFT[1][1], HFT[1][0])
    return (
        lathe([(0.340, 0), (0.340, 0.046), (0.478, 0.046), (0.478, 0)], "iron", "y", 18)
        + cam(HIPCAM).at((0, 0.362, 0), RZ(90))
        + beam((0, 0.43, 0), (HARM, 0.43, 0.16), 0.045, 0.052, "light")
        + beam(a - (b - a) * 0.03, b, 0.040, 0.052, "light")
        + block(0.032, 0.044, 0.012, "rubber").at(b, look_at(V3(0, 0, 1)))
    )


lr("hip_lever", _hiplever())
# knee pads: origin = middle of the pad's surface; its bracket ends at the lever arm. out: presses on the outer side of the knee (abduction), in: on the inner side (adduction)
HPAD = (0.665, 0.345)  # height and distance from the axis of the pad's middle


def _hippad(out):
    y = _harm(HPAD[1]) - HPAD[0]
    if out:
        x = HARM - 0.066
        return (
            cushion(0.17, 0.21, 0.055, 0.05).at((0, 0, 0), RZ(90) @ RY(90))
            + block(0.012, 0.13, 0.09, "iron", (0.073, 0, 0))
            + beam((x - 0.002, y, 0), (x - 0.002, 0.06, 0), 0.030, 0.055, "light", up=(0, 0, 1))
        )
    x = HARM + 0.078
    p = cushion(0.17, 0.20, 0.050, 0.05).at((0, 0, 0), RZ(-90) @ RY(90))
    return (
        p
        + block(0.012, 0.13, 0.09, "iron", (-0.067, 0, 0))
        + tube([(x, y, 0), (x, -0.190, 0), (-0.078, -0.190, 0), (-0.078, 0.05, 0)], 0.016, "light", 8, 0.05, cap=False)
    )


lr("hip_padout", _hippad(True))
lr("hip_padin", _hippad(False))
# foot rest: origin = middle of its surface, slides on the slanted tube
lr(
    "hip_rest",
    box(0.125, 0.018, 0.27, "iron", 0.005, (0, -0.013, 0))
    + block(0.115, 0.005, 0.26, "rubber", (0, -0.0025, 0))
    + block(0.115, 0.022, 0.012, "rubber", (0, 0.011, -0.130))
    + box(0.120, 0.030, 0.06, "iron", 0.005, (0.095, -0.037, 0))
    + box(0.058, 0.078, 0.075, "iron", 0.006, (HARM, -0.048, 0)),
)
# ------------------------------------------------------------------ station: base, seat sleeve and a fixed back pad, shared by the seated upper-body machines
SINC = 10.0
SREF = 0.500  # the back pad's plane leans back by SINC and passes z=0 at height SREF; 'mc_seat' slides in the sleeve


def _station():
    R = RX(-SINC)
    f = lambda y, o: V3(0, SREF, 0) + R @ V3(0, y, -o)
    q = (
        rail((0, RAIL, -0.78), (0, RAIL, 0.28))
        + rail((-0.30, RAIL, -0.44), (0.30, RAIL, -0.44))
        + rail((-0.23, RAIL, 0.24), (0.23, RAIL, 0.24))
        + foot(-0.27, -0.44)
        + foot(0.27, -0.44)
        + foot(0.20, 0.24)
        + foot(-0.20, 0.24)
    )
    q = (
        q
        + beam((0, 0.06, 0.20), (0, 0.335, 0.20), 0.072, 0.072)
        + box(0.084, 0.040, 0.084, "iron", 0.006, (0, 0.325, 0.20))
        + lathe(
            [(0.042, 0.0), (0.042, 0.010), (0.066, 0.010), (0.066, 0.019), (0.086, 0.019), (0.086, 0)], "accent", n=9
        ).at((0, 0.325, 0.20))
    )
    q = (
        q
        + cushion(0.32, 0.55, 0.066, 0.06).at(f(0.325, 0), R @ RX(90))
        + beam((0, 0.06, -0.33), f(0.56, 0.150), 0.065, 0.075)
        + beam(f(0.12, 0.082), f(0.53, 0.082), 0.12, 0.020, "iron")
        + beam(f(0.20, 0.075), f(0.20, 0.14), 0.06, 0.06)
        + beam(f(0.46, 0.075), f(0.46, 0.14), 0.06, 0.06)
        + beam((0, 0.36, 0.20), (0, 0.36, -0.27), 0.05, 0.05)
    )
    return q


piece("mc_station", _station())
STOW = -0.86  # depth of its weight stack
# ------------------------------------------------------------------ chest press: two levers from low pivots beside the knees, axes turned a little so that the handles converge
CPP = V3(0.430, 0.250, 0.460)
CPB = 10.0
CPR = 0.695
CPG = (-0.035, -0.190)
CPC = 0.120  # pivot of the left lever, turn of its axis, height of the handle on the lever, ends of the grip; radius of the cable disc


def _cpside():
    x, y, z = CPP
    return (
        (
            rail((x + 0.035, RAIL, 0.02), (x + 0.035, RAIL, z + 0.13), 0.06)
            + foot(x + 0.035, 0.07)
            + foot(x + 0.035, z + 0.08)
            + beam((x + 0.035, 0.06, z), (x + 0.035, y + 0.01, z), 0.05, 0.09)
            + hub((x + 0.030, y, z), "x", 0.050, 0.07)
        )
        + rail((0, RAIL, 0.06), (x + 0.035, RAIL, 0.06), 0.06)
        + rail((x - 0.03, RAIL, z - CPC - 0.003), (x + 0.035, RAIL, z - CPC - 0.003), 0.10, 0.04)
    )


_q = _cpside()
piece("cp_side", _q.both())


def _cplever():
    return (
        hub((0, 0, 0), "x", 0.046, 0.030, "light")
        + cam(CPC, -0.040)
        + rod((-0.052, 0, 0), (0.05, 0, 0), 0.018, "steel", 10, True)
        + beam((0, -0.02, 0), (0, 0.555, 0), 0.038, 0.062, "light")
        + tube([(0, 0.53, 0), (0, CPR, 0), (-0.195, CPR, 0)], 0.0165, "light", 10, 0.07, cap=False)
        + grip((CPG[0] - 0.012, CPR, 0), (CPG[1], CPR, 0), 0.0185)
    )


lr("cp_lever", _cplever())


# ------------------------------------------------------------------ presses with both arms on one axle behind the athlete: shoulder press and incline press
def _yoke(y, z, x=0.088):
    return (
        box(0.026, 0.205, 0.105, "frame", 0.006, (x, y - 0.0545, z))
        + lathe([(x + 0.013, 0.0), (x + 0.013, 0.030), (x + 0.019, 0.027), (x + 0.019, 0)], "accent", n=16).at(
            (0, y, z)
        )
    ).both() + block(2 * x, 0.030, 0.100, "frame", (0, y - 0.142, z))


AXC = 0.105  # radius of their cable disc


def _axle(half, R, drop=0.0, gx=(0.0, 0.150), r=AXC, bend_=0.09):
    """both levers: axle along x at the origin, arms along +z, grips point inwards from the arms' ends"""
    x = half
    p = (
        cam(r, 0.0)
        + rod((-x, 0, 0), (x, 0, 0), 0.019, "steel", 12)
        + (
            hub((x, 0, 0), "x", 0.042, 0.056, "accent") + beam((x, 0, 0.0), (x, 0, R - 0.17), 0.040, 0.056, "light")
        ).both()
    )
    return (
        p
        + (
            tube(
                [(x, 0, R - 0.19), (x, 0, R - 0.13), (x, -drop, R), (x - gx[1] - 0.012, -drop, R)],
                0.0165,
                "light",
                10,
                bend_,
                cap=False,
            )
            + grip((x - gx[0] - 0.022, -drop, R), (x - gx[1] - 0.016, -drop, R), 0.0185)
        ).both()
    )


SPP = V3(0, 1.360, -0.585)
SPR = 0.640
SPX = 0.480  # axle of the shoulder press, length of its arms, their distance from the middle
piece(
    "sp_post",
    beam((0, 0.06, SPP[2] - 0.015), (0, SPP[1] - 0.145, SPP[2] - 0.015), 0.075, 0.090) + _yoke(SPP[1], SPP[2]),
)
piece("sp_lever", _axle(SPX, SPR, 0.0))
# incline press: own base with a back pad that leans back by IINC
IINC = 32.0
IPP = V3(0, 1.530, -0.600)
IPR = 0.800
IPX = 0.445


def _incline():
    R = RX(-IINC)
    f = lambda y, o: V3(0, SREF, 0) + R @ V3(0, y, -o)
    q = (
        rail((0, RAIL, -0.88), (0, RAIL, 0.28))
        + rail((-0.30, RAIL, -0.50), (0.30, RAIL, -0.50))
        + rail((-0.23, RAIL, 0.24), (0.23, RAIL, 0.24))
        + foot(-0.27, -0.50)
        + foot(0.27, -0.50)
        + foot(0.20, 0.24)
        + foot(-0.20, 0.24)
    )
    q = (
        q
        + beam((0, 0.06, 0.20), (0, 0.335, 0.20), 0.072, 0.072)
        + box(0.084, 0.040, 0.084, "iron", 0.006, (0, 0.325, 0.20))
        + lathe(
            [(0.042, 0.0), (0.042, 0.010), (0.066, 0.010), (0.066, 0.019), (0.086, 0.019), (0.086, 0)], "accent", n=9
        ).at((0, 0.325, 0.20))
    )
    y, z = IPP[1], IPP[2]
    q = (
        q
        + cushion(0.32, 0.58, 0.066, 0.06).at(f(0.335, 0), R @ RX(90))
        + beam(f(0.12, 0.082), f(0.56, 0.082), 0.12, 0.020, "iron")
        + beam((0, 0.06, z - 0.015), (0, y - 0.145, z - 0.015), 0.075, 0.090)
        + _yoke(y, z)
    )
    q = (
        q
        + beam((0, 0.06, -0.375), f(0.50, 0.135), 0.065, 0.072)
        + beam(f(0.44, 0.075), f(0.44, 0.14), 0.06, 0.06)
        + beam(f(0.16, 0.075), f(0.16, 0.325), 0.06, 0.06)
        + beam((0, 0.36, 0.20), (0, 0.36, -0.36), 0.05, 0.05)
    )
    return q


piece("ip_frame", _incline())
piece("ip_lever", _axle(IPX, IPR, 0.0))
# ------------------------------------------------------------------ lateral raise: levers turn about axes through the shoulder joints (along z), pads outside the upper arms, handles slide on the lever
LRP = V3(0.195, 1.045, -0.020)
LRZ = -0.150
LRC = 0.080  # axis of the left lever; depth of the lever arm behind the arm; radius of the cable disc


def _lrpost():
    x, y, _ = LRP
    z = -0.262
    q = beam((-0.235, y, z), (0.235, y, z), 0.07, 0.075, up=(0, 1, 0)) + box(
        0.12, 0.15, 0.115, "iron", 0.01, (0, y - 0.055, z - 0.085)
    )
    return (
        q
        + (
            hub((x, y, -0.225), "z", 0.050, 0.075)
            + cam(LRC).at((x, y, z - 0.075), RY(90))
            + rod((x, y, z - 0.09), (x, y, -0.19), 0.018, "steel", 10, True)
            + rod((0.055, y - LRC - 0.003, z - 0.075), (x, y - LRC - 0.003, z - 0.075), 0.0032, "cable", 6)
        ).both()
    )


piece("lr_post", _lrpost())


def _lrlever():  # origin on the axis at depth 0, the arm hangs along -y; pad on the outer side (+x) of the upper arm
    xp = 0.040
    z = LRZ
    yp = -0.205
    return (
        lathe([(z - 0.022, 0), (z - 0.022, 0.044), (z + 0.020, 0.044), (z + 0.020, 0)], "light", "z", 18)
        + beam((0, 0, z), (0, -0.285, z), 0.040, 0.034, "light", up=(0, 0, 1))
        + tube([(0, -0.265, z), (0.118, -0.265, z), (0.118, -0.265, 0.415)], 0.0150, "light", 10, 0.05)
        + cushion(0.140, 0.150, 0.050, 0.045).at((xp, yp, 0.0), RZ(90))
        + block(0.012, 0.10, 0.10, "iron", (xp + 0.066, yp, 0))
        + beam((xp + 0.076, yp, 0), (xp + 0.076, -0.262, 0), 0.018, 0.050, "light", up=(0, 0, 1))
    )


lr("lr_lever", _lrlever())
lr(
    "lr_grip",
    box(0.050, 0.046, 0.050, "iron", 0.005, (0.118, 0, 0))
    + rod((0.10, 0, 0), (0.0, 0, 0), 0.0125, "light", 8)
    + rod((0, -0.075, 0), (0, 0.095, 0), 0.0150, "light", 10)
    + (lathe([(-0.078, 0), (-0.078, 0.0185), (0.098, 0.0185), (0.098, 0)], "rubber", "y", 12)),
)  # origin = where the grip meets its slide on the lever's tube; upright grip
# ------------------------------------------------------------------ pec deck / rear delt machine: overhead levers turn about upright axes above the shoulder joints
PDP = V3(0.180, 1.575, 0.018)
PDG = 0.565
PDC = 0.078  # axis of the left lever at the height of its arm; the grips' middle is this far below the arm


def _pdframe():
    R = RX(-SINC)
    f = lambda y, o: V3(0, SREF, 0) + R @ V3(0, y, -o)
    x, y, z = PDP
    q = (
        rail((0, RAIL, -0.78), (0, RAIL, 0.28))
        + rail((-0.26, RAIL, -0.62), (0.26, RAIL, -0.62))
        + rail((-0.23, RAIL, 0.24), (0.23, RAIL, 0.24))
        + foot(-0.23, -0.62)
        + foot(0.23, -0.62)
        + foot(0.20, 0.24)
        + foot(-0.20, 0.24)
    )
    q = (
        q
        + beam((0, 0.06, 0.20), (0, 0.335, 0.20), 0.072, 0.072)
        + box(0.084, 0.040, 0.084, "iron", 0.006, (0, 0.325, 0.20))
        + lathe(
            [(0.042, 0.0), (0.042, 0.010), (0.066, 0.010), (0.066, 0.019), (0.086, 0.019), (0.086, 0)], "accent", n=9
        ).at((0, 0.325, 0.20))
    )
    yt = y + 0.125
    q = (
        q
        + beam((0, 0.06, -0.40), (0, yt + 0.03, -0.40), 0.070, 0.085)
        + beam((0, yt, -0.40), (0, yt, z + 0.03), 0.065, 0.060)
        + beam((-x - 0.045, yt, z), (x + 0.045, yt, z), 0.075, 0.060)
        + beam((0, 0.36, 0.20), (0, 0.36, -0.36), 0.05, 0.05)
    )
    q = (
        q
        + cushion(0.27, 0.44, 0.066, 0.06).at(f(0.42, 0), R @ RX(90))
        + beam(f(0.26, 0.082), f(0.58, 0.082), 0.12, 0.020, "iron")
        + beam(f(0.50, 0.08), (0, f(0.50, 0.08)[1], -0.37), 0.06, 0.06)
        + beam(f(0.32, 0.08), (0, f(0.32, 0.08)[1], -0.37), 0.06, 0.06)
    )
    return (
        q
        + (
            lathe([(y + 0.028, 0.024), (yt - 0.03, 0.024)], "steel", "y", 12)
            + lathe([(yt + 0.03, 0.036), (yt + 0.042, 0.033), (yt + 0.042, 0)], "accent", "y", 16)
        )
        .at((x, 0, z))
        .both()
        + box(0.24, 0.075, 0.075, "iron", 0.01, (0, yt - 0.055, -0.330))
    )


piece("pd_frame", _pdframe())
piece(
    "pd_arm",
    lathe([(-0.032, 0), (-0.032, 0.038), (0.030, 0.038), (0.030, 0)], "light", "y", 18)
    + beam((0, 0, 0), (0.70, 0, 0), 0.040, 0.050, "light")
    + block(0.012, 0.042, 0.032, "rubber", (0.704, 0, 0))
    + cam(PDC).at((0, 0.055, 0), RZ(90)),
    2,
)  # origin on the axis, arm along +x
piece(
    "pd_handle",
    box(0.070, 0.068, 0.058, "iron", 0.006)
    + lathe(
        [(0.029, 0.0), (0.029, 0.009), (0.048, 0.009), (0.048, 0.018), (0.064, 0.018), (0.064, 0)], "accent", "z", 12
    )
    + rod((0, -0.03, 0), (0, -PDG + 0.09, 0), 0.0155, "light", 10)
    + lathe(
        [
            (-PDG - 0.085, 0),
            (-PDG - 0.085, 0.0225),
            (-PDG - 0.077, 0.0225),
            (-PDG - 0.077, 0.0185),
            (-PDG + 0.085, 0.0185),
            (-PDG + 0.085, 0.0225),
            (-PDG + 0.092, 0.0225),
            (-PDG + 0.092, 0.0155),
        ],
        "rubber",
        "y",
        12,
    ),
    2,
)  # origin where it slides on the arm
# ------------------------------------------------------------------ 45 degree leg press. slope coordinates: u = up along the rails, v = away from them (up and back); y=(u+v)/sqrt2, z=(u-v)/sqrt2
C45 = np.sqrt(0.5)


def slope(u, v, x=0.0):
    return V3(x, (u + v) * C45, (u - v) * C45)


def unslope(p):
    return (p[1] + p[2]) * C45, (p[1] - p[2]) * C45


LPINC = 60.0
LPSEAT = 25.0
LP0 = V3(0, 0.330, -0.010)
LPR = -0.150
LPX = 0.285  # back pad's lean, seat's upward tilt, line where both meet; v and x of the rails
LPS = RX(
    -135
)  # orientation of the sled: its y axis is the plate's normal (towards the athlete), its z axis points up along the plate
LPV = 0.250  # v of the plate's middle


def _lpframe():
    R = RX(-LPINC)
    Q = RX(-LPSEAT)
    f = lambda y, o: LP0 + R @ V3(0, y, -o)
    q = Piece()
    x = LPX
    ub, ut = 0.330, 1.730
    a, b = slope(ub, LPR, x), slope(ut, LPR, x)
    d = nrm(b - a)
    n = V3(0, C45, -C45)
    top = b - n * 0.061
    q = (
        q
        + (
            rod(a, b, 0.021, "steel", 12, True)
            + beam(slope(0.285, LPR - 0.065, x), top + d * 0.03, 0.055, 0.050)
            + box(0.050, 0.030, 0.070, "iron", 0.004).at(a + d * 0.02 - n * 0.012, RX(-45))
            + box(0.050, 0.030, 0.070, "iron", 0.004).at(b - d * 0.03 - n * 0.012, RX(-45))
            + beam((x, 0.07, top[2]), (x, top[1] - 0.01, top[2]), 0.055, 0.060)
            + rail((x, RAIL, -0.60), (x, RAIL, top[2] + 0.04), 0.06)
            + foot(x, -0.54)
            + foot(x, top[2] - 0.01)
        ).both()
    )
    q = (
        q
        + rail((-x, RAIL, -0.56), (x, RAIL, -0.56), 0.06)
        + rail((-x, RAIL, top[2]), (x, RAIL, top[2]), 0.06)
        + beam((-x, top[1] - 0.05, top[2]), (x, top[1] - 0.05, top[2]), 0.05, 0.05)
        + rail((-x, RAIL, 0.02), (x, RAIL, 0.02), 0.06)
    )
    q = (
        q
        + cushion(0.34, 0.56, 0.070, 0.07).at(f(0.325, 0), R @ RX(90))
        + cushion(0.36, 0.24, 0.070, 0.05).at(LP0 + Q @ V3(0, 0.0, 0.135), Q)
        + beam(f(0.10, 0.090), f(0.55, 0.090), 0.16, 0.024, "iron")
        + block(0.24, 0.020, 0.18, "iron", (0, 0, 0)).at(LP0 + Q @ V3(0, -0.088, 0.13), Q)
    )
    p1 = f(0.44, 0.10)
    q = (
        q
        + beam((0, 0.06, -0.56), p1, 0.06, 0.07)
        + beam((0, 0.06, 0.02), LP0 + Q @ V3(0, -0.09, 0.10), 0.07, 0.08)
        + beam(f(0.14, 0.115), f(0.50, 0.115), 0.05, 0.045)
    )
    return (
        q
        + (
            tube(
                [(x, 0.06, -0.10), (x + 0.045, 0.20, -0.085), LPG[0] - (LPG[1] - LPG[0]) * 0.25, LPG[1]],
                0.0150,
                "light",
                10,
                0.06,
                cap=False,
            )
            + grip(LPG[0] + (LPG[1] - LPG[0]) * 0.04, LPG[1], 0.0185)
        ).both()
    )


LPG = (V3(0.340, 0.330, -0.020), V3(0.340, 0.450, 0.070))  # side handles: lower and upper end
piece("lp_frame", _lpframe())
LPH = V3(LPX + 0.056, -0.250, 0.100)  # horn on the left side of the sled: inner face of the plates


def _lpsled():  # origin: middle of the foot plate's surface; the rails run along y at z = LPR-LPV. the plate's lower edge is free (calf raises)
    zr = LPR - LPV
    x = LPX
    w = x - 0.045
    q = (
        box(0.56, 0.022, 0.56, "iron", 0.005, (0, -0.014, 0.0))
        + block(0.52, 0.006, 0.52, "rubber", (0, -0.001, 0))
        + box(0.56, 0.050, 0.022, "light", 0.005, (0, -0.028, 0.280))
        + box(0.44, 0.045, 0.045, "light", 0.005, (0, -0.045, -0.19))
    )
    q = (
        q
        + (
            box(0.075, 0.36, 0.075, "light", 0.007, (x, -0.14, zr))
            + box(0.081, 0.030, 0.081, "iron", 0.004, (x, 0.035, zr))
            + box(0.081, 0.030, 0.081, "iron", 0.004, (x, -0.315, zr))
            + beam((w, -0.045, zr + 0.02), (w, -0.045, 0.27), 0.045, 0.045, "light")
            + beam((w, -0.30, zr + 0.02), (w, -0.262, 0.125), 0.045, 0.050, "light")
            + beam((w, -0.258, 0.105), (w, -0.052, 0.255), 0.045, 0.045, "light")
            + horn(x - 0.005, x + 0.190, 0.0245, (0, LPH[1], LPH[2]))
        ).both()
    )
    return (
        q
        + beam((-x, -0.30, zr), (x, -0.30, zr), 0.05, 0.05, "light")
        + beam((-w, LPH[1], LPH[2]), (w, LPH[1], LPH[2]), 0.045, 0.045, "light")
    )


piece("lp_sled", _lpsled())
# ------------------------------------------------------------------ 45 degree hack squat. the sled's back pad is parallel to the rails, which rise to the back (-z)
HSU = V3(0, C45, -C45)
HSW = V3(0, C45, C45)
HSRW = -0.150
HSX = 0.270
HSTILT = 34.0  # up along the rails; away from the pad to the front; rails behind the pad; tilt of the foot plate
HS0 = V3(0, 0.330, 0.020)  # ankle position in the middle plane
HSP = HS0 + RX(-HSTILT) @ V3(0, -0.0966, 0.055)  # middle of the foot plate
HSR = np.stack([V3(1, 0, 0), HSU, HSW], 1)  # sled: x sideways, y up the rails, z out of the pad


def _hsframe():
    x = HSX
    o = HS0 - HSW * 0.260
    r = lambda u, w=HSRW: o + HSU * u + HSW * w
    at = lambda p: V3(x, p[1], p[2])
    a, b = at(r(0.125)), at(r(1.86))
    T = RX(-HSTILT)
    pc = HSP
    e = at(r(1.80, HSRW - 0.065))
    q = Piece()
    q = (
        q
        + (
            rod(a, b, 0.021, "steel", 12, True)
            + beam(at(r(0.105, HSRW - 0.065)), at(r(1.86, HSRW - 0.065)), 0.055, 0.050)
            + box(0.050, 0.070, 0.030, "iron", 0.004).at(a + HSU * 0.02 - HSW * 0.012, HSR)
            + box(0.050, 0.070, 0.030, "iron", 0.004).at(b - HSU * 0.02 - HSW * 0.012, HSR)
            + beam((x, 0.07, e[2]), (x, e[1] - 0.01, e[2]), 0.055, 0.060)
            + rail((x, RAIL, e[2] - 0.05), (x, RAIL, 0.40), 0.06)
            + foot(x, e[2])
            + foot(x, 0.35)
        ).both()
    )
    q = (
        q
        + rail((-x, RAIL, e[2]), (x, RAIL, e[2]), 0.06)
        + beam((-x, e[1] - 0.06, e[2]), (x, e[1] - 0.06, e[2]), 0.05, 0.05)
        + rail((-x, RAIL, 0.33), (x, RAIL, 0.33), 0.06)
    )
    q = (
        q
        + box(0.60, 0.022, 0.44, "iron", 0.005, (0, -0.012, 0)).at(pc, T)
        + block(0.56, 0.006, 0.40, "rubber", (0, 0.0015, 0)).at(pc, T)
        + (
            beam(pc + T @ V3(0.22, -0.035, 0.15), (0.22, 0.06, 0.33), 0.05, 0.05)
            + beam(pc + T @ V3(0.27, -0.03, -0.20), (0.27, 0.075, 0.075), 0.05, 0.05)
        ).both()
        + beam(pc + T @ V3(-0.28, -0.035, 0.15), pc + T @ V3(0.28, -0.035, 0.15), 0.05, 0.04)
        + beam(pc + T @ V3(-0.28, -0.035, -0.17), pc + T @ V3(0.28, -0.035, -0.17), 0.05, 0.04)
    )
    return q


piece("hs_frame", _hsframe())
HSS = 0.560
HSP_X = 0.130
HSG = (V3(0.300, HSS + 0.076, 0.120), V3(0.300, HSS + 0.076, 0.255))
HSH = V3(
    HSX + 0.060, HSS + 0.12, -0.215
)  # sled: height of the shoulder pads' underside over the pad's origin; grips; horn


def _hssled():  # origin on the pad's surface at the height of its lower edge
    x = HSX
    w = HSRW
    q = cushion(0.35, 0.74, 0.066, 0.06).at((0, 0.39, 0), RX(90)) + block(0.20, 0.62, 0.014, "iron", (0, 0.39, -0.086))
    q = (
        q
        + (
            shoulderpad((HSP_X, HSS, 0.110))
            + beam((0.130, HSS + 0.095, -0.10), (0.130, HSS + 0.095, 0.185), 0.05, 0.035, "light")
            + tube(
                [(0.13, HSS + 0.095, 0.045), (0.300, HSS + 0.076, 0.050), HSG[1]], 0.0150, "light", 10, 0.040, cap=False
            )
            + grip(HSG[0], HSG[1], 0.0185)
        ).both()
    )
    q = (
        q
        + (
            box(0.075, 0.62, 0.075, "light", 0.007, (x, 0.40, w))
            + box(0.081, 0.030, 0.081, "iron", 0.004, (x, 0.095, w))
            + box(0.081, 0.030, 0.081, "iron", 0.004, (x, 0.705, w))
            + horn(x + 0.004, x + 0.205, 0.0245, (0, HSH[1], HSH[2]))
            + box(0.07, 0.09, 0.10, "light", 0.006, (x, HSH[1], HSH[2] + 0.03))
        ).both()
    )
    return (
        q
        + beam((-x, 0.17, w + 0.02), (x, 0.17, w + 0.02), 0.05, 0.05, "light")
        + beam((-x, 0.62, w + 0.02), (x, 0.62, w + 0.02), 0.05, 0.05, "light")
        + beam((-0.16, HSS + 0.095, -0.10), (0.16, HSS + 0.095, -0.10), 0.05, 0.045, "light")
        + (beam((0.05, 0.17, -0.10), (0.05, HSS + 0.095, -0.10), 0.04, 0.03, "light")).both()
    )


piece("hs_sled", _hssled())
# ------------------------------------------------------------------ assisted pull-up / dip: kneeling platform on two vertical guide rods in front of the athlete, stack in front of them
APZ = 0.600
APX = 0.345
APY = 2.300  # depth of the column, distance of its posts from the middle, height of the top arms
APG = (V3(0.270, 2.295, 0.050), V3(0.590, 2.215, 0.050))
APD = V3(0.270, 1.350, 0.070)  # pull-up grip (inner and outer end); middle of the left dip grip


def _apframe():
    x, z, y = APX, APZ, APY
    q = (
        rail((x, RAIL, -0.34), (x, RAIL, 0.99), 0.06)
        + foot(x, -0.30)
        + foot(x, 0.95)
        + beam((x, 0.06, z), (x, y + 0.032, z), 0.055, 0.080)
        + beam((0.235, y, z), (0.235, y, 0.030), 0.050, 0.060)
        + box(0.054, 0.064, 0.012, "iron", 0.003, (0.235, y, 0.026))
        + tube(
            [(0.235, y - 0.004, 0.050), (0.262, y - 0.004, 0.050), APG[0] + (APG[1] - APG[0]) * 0.08, APG[1]],
            0.0165,
            "light",
            10,
            0.02,
            cap=False,
        )
        + grip(APG[0] + (APG[1] - APG[0]) * 0.02, APG[1], 0.0185)
        + rod((0.110, 0.24, z), (0.110, 1.88, z), 0.0165, "steel", 12)
        + block(0.15, 0.022, 0.24, "iron", (x - 0.01, 0.315, 0.445))
        + block(0.14, 0.005, 0.22, "rubber", (x - 0.01, 0.3285, 0.445))
        + beam((x, 0.24, z - 0.04), (x, 0.300, 0.40), 0.04, 0.04)
        + hub((x, APD[1], z - 0.052), "x", 0.040, 0.062)
    ).both()
    return (
        q
        + beam((-x, y, z), (x, y, z), 0.06, 0.065)
        + beam((-x, 1.90, z), (x, 1.90, z), 0.050, 0.055)
        + beam((-x, 0.235, z), (x, 0.235, z), 0.050, 0.055)
        + rail((-x, RAIL, z), (x, RAIL, z), 0.06)
        + rail((-x, RAIL, 0.93), (x, RAIL, 0.93), 0.06)
        + block(0.034, 0.05, 0.030, "iron", (0, y - 0.055, z))
    )


piece("ap_frame", _apframe())


def _apknee():  # origin: under the knee joints on the pad's surface
    z = APZ
    q = (
        cushion(0.46, 0.35, 0.066, 0.06).at((0, 0, -0.090))
        + block(0.30, 0.016, 0.26, "iron", (0, -0.086, -0.09))
        + (
            beam((0.105, -0.115, -0.20), (0.105, -0.115, z - 0.03), 0.045, 0.055, "light")
            + beam((0.105, -0.120, 0.20), (0.105, -0.170, z - 0.03), 0.035, 0.040, "light")
            + box(0.056, 0.200, 0.066, "iron", 0.005, (0.110, -0.100, z))
        ).both()
    )
    return (
        q
        + box(0.20, 0.150, 0.045, "light", 0.005, (0, -0.110, z))
        + block(0.05, 0.03, 0.05, "iron", (0, -0.022, z - 0.030))
    )


piece("ap_knee", _apknee())


def _apdip():  # left dip handle, folds down about an axis along x: origin on the axis
    d = APD - V3(APX, APD[1], APZ - 0.052)
    return (
        tube(
            [(-0.036, 0, -0.0), (-0.036, 0, -0.10), (d[0], 0, -0.22), (d[0], 0, d[2] - 0.095)],
            0.0175,
            "light",
            10,
            0.06,
            cap=False,
        )
        + box(0.040, 0.056, 0.060, "iron", 0.005, (-0.036, 0, -0.005))
        + grip((d[0], 0, d[2] + 0.090), (d[0], 0, d[2] - 0.100), 0.0200)
    )


lr("ap_dip", _apdip())
# ------------------------------------------------------------------ seated dip: both levers on an axle behind the back pad, grips beside the hips; a roller keeps the thighs down. uses the station
SDP = V3(0, 0.560, -0.590)
SDR = 0.700
SDX = 0.270
SDT = 27.0
SDRZ = 0.340
SDPZ = 0.392
SDC = 0.130  # axle; distance of the grips from it; their x; their upward tilt; depth of the thigh roller and of its post; radius of the cable discs


def _sdpost():
    y, z = SDP[1], SDP[2]
    q = (
        beam((0, 0.06, z), (0, y - 0.055, z), 0.075, 0.090)
        + box(0.10, 0.10, 0.10, "iron", 0.008, (0, y, z))
        + beam((-0.235, y, z), (0.235, y, z), 0.060, 0.060)
        + rail((0, RAIL, 0.24), (0, RAIL, 0.437), 0.06)
        + foot(0, 0.407)
    )
    return (
        q
        + beam((0, 0.06, SDPZ), (0, 0.440, SDPZ), 0.060, 0.060)
        + box(0.072, 0.036, 0.072, "iron", 0.005, (0, 0.430, SDPZ))
        + lathe(
            [(0.036, 0.0), (0.036, 0.010), (0.060, 0.010), (0.060, 0.019), (0.080, 0.019), (0.080, 0)], "accent", n=9
        ).at((0, 0.430, SDPZ))
    )


piece("sd_post", _sdpost())
piece(
    "sd_roll",
    (foam(0.045, 0.255, 0.052, 0, -0.015) + rod((0.0, 0, -0.015), (0.05, 0, -0.015), 0.0125, "steel", 8)).both()
    + beam((0, 0.02, SDPZ - 0.355), (0, -0.36, SDPZ - 0.355), 0.046, 0.046, "light")
    + block(0.05, 0.05, 0.075, "iron", (0, 0, 0.0)),
)  # thigh roller, origin at the height of its axis at z=.355


def _sdlever():
    x = 0.345
    R = SDR
    t = RX(-SDT)
    g = V3(SDX, 0, R)
    d = t @ V3(0, 0, 1)
    return (
        rod((-0.40, 0, 0), (0.40, 0, 0), 0.019, "steel", 12)
        + (
            hub((x + 0.005, 0, 0), "x", 0.044, 0.060, "accent")
            + beam((x, 0, 0), (x, 0, R - 0.21), 0.040, 0.058, "light")
            + tube(
                [(x, 0, R - 0.24), (x, -0.004, R - 0.16), g - d * 0.115, g + d * 0.085],
                0.0170,
                "light",
                10,
                0.05,
                cap=False,
            )
            + grip(g - d * 0.080, g + d * 0.090, 0.0200)
            + cam(SDC, 0.260)
        ).both()
    )


piece("sd_lever", _sdlever())
# ------------------------------------------------------------------ seated row: chest pad and foot plates in front of the seat, two levers from low pivots outside the feet
RWP = V3(0.355, 0.300, 0.400)
RWR = 0.660
RWX = 0.235
RWT = 15.0
RWPAD = 0.975
RWZ = -0.330
RWF = (V3(0, 0.112, 0.450), 20.0)
RWC = 0.120  # pivot of the left lever; height of its grip; x of the grip; tilt; height of the chest pad; rear edge of the seat; middle and tilt of the foot plates; radius of the cable discs


def _rwframe():
    x, y, z = RWP
    sz = RWZ + 0.20
    q = (
        rail((0, RAIL, -0.58), (0, RAIL, 0.98))
        + rail((-0.30, RAIL, -0.52), (0.30, RAIL, -0.52))
        + rail((-0.26, RAIL, 0.93), (0.26, RAIL, 0.93))
        + foot(-0.27, -0.52)
        + foot(0.27, -0.52)
        + foot(0.23, 0.93)
        + foot(-0.23, 0.93)
    )
    q = (
        q
        + beam((0, 0.06, sz), (0, 0.335, sz), 0.072, 0.072)
        + box(0.084, 0.040, 0.084, "iron", 0.006, (0, 0.325, sz))
        + lathe(
            [(0.042, 0.0), (0.042, 0.010), (0.066, 0.010), (0.066, 0.019), (0.086, 0.019), (0.086, 0)], "accent", n=9
        ).at((0, 0.325, sz))
    )
    q = (
        q
        + beam((0, 0.06, 0.300), (0, RWPAD + 0.02, 0.380), 0.060, 0.075)
        + box(0.078, 0.082, 0.110, "iron", 0.006, (0, RWPAD, 0.380))
        + lathe(
            [(0.039, 0.0), (0.039, 0.010), (0.062, 0.010), (0.062, 0.019), (0.082, 0.019), (0.082, 0)], "accent", n=9
        ).at((0, RWPAD, 0.380))
    )
    F, t = RWF
    T = RX(-t)
    zc = z + RWC + 0.003
    xc = x - 0.040
    q = (
        q
        + (
            box(0.175, 0.018, 0.38, "iron", 0.005, (0, -0.010, 0)).at(F + [0.172, 0, 0], T)
            + block(0.160, 0.005, 0.36, "rubber", (0, 0.001, 0)).at(F + [0.172, 0, 0], T)
            + beam(
                F + T @ V3(0, -0.036, 0.10) * [0, 1, 1],
                F + T @ V3(0, -0.036, 0.10) * [0, 1, 1] + [0.20, 0, 0],
                0.045,
                0.035,
            )
            + rail((0, RAIL, z - 0.13), (x + 0.035, RAIL, z - 0.13), 0.06)
            + rail((x + 0.035, RAIL, z - 0.16), (x + 0.035, RAIL, z + 0.20), 0.06)
            + rail((xc - 0.03, RAIL, zc), (x + 0.035, RAIL, zc), 0.10, 0.04)
            + foot(x + 0.035, z - 0.11)
            + foot(x + 0.035, z + 0.15)
            + beam((x + 0.035, 0.06, z), (x + 0.035, y + 0.01, z), 0.05, 0.09)
            + hub((x + 0.030, y, z), "x", 0.050, 0.07)
        ).both()
    )
    return q


piece("rw_frame", _rwframe())
piece(
    "rw_pad",
    cushion(0.25, 0.36, 0.062, 0.055).at((0, 0, 0), RX(-90))
    + block(0.10, 0.16, 0.016, "iron", (0, 0, 0.082))
    + beam((0, 0, 0.085), (0, 0, 0.560), 0.050, 0.050, "light")
    + block(0.054, 0.054, 0.010, "rubber", (0, 0, 0.563)),
)  # origin: middle of the pad's surface, facing the athlete (-z)


def _rwlever():  # origin on the axis, upwards along y; closed handle on the inner side with an upright grip
    t = RX(RWT)
    a = t @ V3(0, 1, 0)
    c = V3(RWX - RWP[0], RWR, 0)
    o = V3(-c[0], 0, 0)
    return (
        hub((0, 0, 0), "x", 0.046, 0.030, "light")
        + cam(RWC, -0.040)
        + rod((-0.052, 0, 0), (0.05, 0, 0), 0.018, "steel", 10, True)
        + beam((0, -0.02, 0), (0, RWR + 0.125, 0), 0.038, 0.062, "light")
        + block(0.034, 0.012, 0.056, "rubber", (0, RWR + 0.130, 0))
        + tube(
            [c + o - a * 0.100, c - a * 0.100, c + a * 0.100, c + o + a * 0.100], 0.0160, "light", 10, 0.035, cap=False
        )
        + rod(c - a * 0.070, c + a * 0.070, 0.0190, "rubber", 12)
    )


lr("rw_lever", _rwlever())
# ------------------------------------------------------------------ chest-supported T-bar row: lever pivots low between the feet, runs under the chest pad, plates at its front end
TBI = 48.0
TBC = V3(0, 1.250, 0.120)  # trunk pitch of the pad, middle of the pad's surface
TBP = V3(0, 0.250, -0.660)
TBR = 1.155
TBA = 17.0
TBX = 0.240
TBL = 1.430  # pivot; distance of the grips from it, their angle above the beam, their x; plates' distance
TBT = 15.0
TBF = V3(0, 0.155, -0.620)
TBS = nrm(V3(0, 0.916, 0.40))  # foot plates: toe-down tilt, lowest position, direction in which they slide
TBG = V3(TBX, TBR * np.sin(TBA * np.pi / 180), TBR * np.cos(TBA * np.pi / 180))
TBH = RX(-18) @ V3(0, 0, 1)  # left grip in the lever's frame (beam along +z) and its direction


def _tbframe():
    R = RX(TBI)
    f = lambda x, y, o: TBC + R @ V3(x, y, o)
    xp = 0.315
    a, c = TBF + TBS * -0.06 - [0, 0.030, 0.130], TBF + TBS * 0.46 - [0, 0.030, 0.130]
    a = a * [0, 1, 1] + [xp, 0, 0]
    c = c * [0, 1, 1] + [xp, 0, 0]
    q = (
        cushion(0.27, 0.44, 0.066, 0.06).at(TBC - R @ V3(0, 0.02, 0), R @ RX(-90))
        + beam(f(0, -0.20, 0.084), f(0, 0.15, 0.084), 0.13, 0.022, "iron")
        + beam(f(-0.13, 0.02, 0.105), f(0.13, 0.02, 0.105), 0.050, 0.040)
    )
    q = (
        q
        + (
            beam(f(0.112, 0.02, 0.105), (0.112, 0.06, 0.035), 0.045, 0.055)
            + beam(a, c, 0.045, 0.050, "frame")
            + beam((xp, 0.06, c[2] + 0.012), c - [0, 0.01, 0], 0.045, 0.050)
            + rail((xp, RAIL, a[2] - 0.02), (xp, RAIL, c[2] + 0.05), 0.055)
            + foot(xp, a[2] + 0.02)
            + foot(xp, 0.06)
        ).both()
    )
    q = (
        q
        + rail((0, RAIL, -0.80), (0, RAIL, 0.44))
        + rail((-xp, RAIL, 0.03), (xp, RAIL, 0.03), 0.06)
        + rail((-xp, RAIL, c[2] + 0.012), (xp, RAIL, c[2] + 0.012), 0.06)
        + foot(0, -0.77)
        + foot(0, 0.41)
        + beam((xp, RAIL, 0.03), (xp, RAIL, c[2] + 0.03), 0.055, 0.045)
        + beam((-xp, RAIL, 0.03), (-xp, RAIL, c[2] + 0.03), 0.055, 0.045)
    )
    y, z = TBP[1], TBP[2]
    q = (
        q
        + (
            box(0.014, 0.17, 0.085, "frame", 0.004, (0.046, y - 0.055, z))
            + lathe([(0.053, 0.0), (0.053, 0.028), (0.060, 0.025), (0.060, 0)], "accent", n=16).at((0, y, z))
        ).both()
    )
    return (
        q
        + beam((0, 0.06, 0.375), (0, 0.365, 0.375), 0.055, 0.055)
        + box(0.060, 0.020, 0.060, "rubber", 0.004, (0, 0.380, 0.375))
    )


piece("tb_frame", _tbframe())
piece(
    "tb_step",
    (
        box(0.205, 0.018, 0.31, "iron", 0.005, (0.1775, -0.010, 0.0))
        + block(0.190, 0.005, 0.29, "rubber", (0.1775, 0.001, 0))
        + box(0.060, 0.090, 0.075, "light", 0.006, (0.315, -0.030, -0.105))
        + beam((0.290, -0.030, -0.09), (0.10, -0.030, -0.09), 0.045, 0.030, "light")
    ).both(),
)  # origin: middle of the plates' surface; sliders on the sloped posts


def _tblever():
    L = TBL
    G = TBG
    d = TBH
    a = G + d * 0.085
    e = G - d * 0.080
    q = (
        lathe([(-0.038, 0.0), (-0.038, 0.034), (0.038, 0.034), (0.038, 0.0)], "light", n=18)
        + beam((0, 0, 0.02), (0, 0, L + 0.02), 0.050, 0.060, "light")
        + block(0.040, 0.050, 0.010, "rubber", (0, 0, L + 0.025))
    )
    q = (
        q
        + (
            tube([(0, 0.0, 1.135), (G[0], 0.0, 1.140), a + d * 0.050, e], 0.0170, "light", 10, 0.055, cap=False)
            + grip(a, e, 0.0195)
            + horn(0.030, 0.170, 0.0245, (0, 0, L - 0.03))
        ).both()
    )
    return q


piece("tb_lever", _tblever())
# ------------------------------------------------------------------ preacher curl: the lever's axle is in line with the elbows, the handle bar slides on the lever to suit the forearm
PCE = V3(0, 0.840, 0)
PCA = 40.0
PCH = 0.043
PCZ = -0.530  # elbow axis; slope of the arm pad; pad surface below the axis; rear edge of the seat


def _pcframe():
    u = V3(0, -np.sin(PCA * np.pi / 180), np.cos(PCA * np.pi / 180))
    n = V3(0, u[2], -u[1])
    f = lambda x, s, h: PCE + V3(x, 0, 0) - u * s + n * h
    R = np.stack([V3(1, 0, 0), n, np.cross(V3(1, 0, 0), n)], 1)
    sz = PCZ + 0.20
    q = (
        rail((0, RAIL, -0.58), (0, RAIL, 0.43))
        + rail((-0.30, RAIL, -0.52), (0.30, RAIL, -0.52))
        + rail((-0.392, RAIL, 0.40), (0.26, RAIL, 0.40))
        + rail((-0.392, RAIL, -0.08), (-0.392, RAIL, 0.43), 0.06)
        + rail((-0.56, RAIL, 0.05), (-0.392, RAIL, 0.05), 0.06)
        + foot(-0.27, -0.52)
        + foot(0.27, -0.52)
        + foot(0.23, 0.40)
        + foot(-0.392, 0.40)
        + foot(-0.392, -0.05)
    )
    q = (
        q
        + beam((0, 0.06, sz), (0, 0.335, sz), 0.072, 0.072)
        + box(0.084, 0.040, 0.084, "iron", 0.006, (0, 0.325, sz))
        + lathe(
            [(0.042, 0.0), (0.042, 0.010), (0.066, 0.010), (0.066, 0.019), (0.086, 0.019), (0.086, 0)], "accent", n=9
        ).at((0, 0.325, sz))
    )
    q = (
        q
        + cushion(0.52, 0.200, 0.060, 0.050, 0.018).at(f(0, 0.036, -PCH), R)
        + block(0.44, 0.014, 0.10, "iron").at(f(0, 0.012, -PCH - 0.076), R)
        + beam((0, 0.06, 0.250), f(0, 0.030, -PCH - 0.10), 0.060, 0.075)
        + beam(f(-0.352, 0.030, -0.150), f(0.352, 0.030, -0.150), 0.050, 0.050)
    )
    return (
        q
        + (
            beam(f(0.352, 0.040, -0.150), f(0.352, 0, -0.02), 0.040, 0.055)
            + hub(PCE + [0.352, 0, 0], "x", 0.044, 0.052, "accent", 16, False)
        ).both()
    )


piece("pc_frame", _pcframe())
piece(
    "pc_lever",
    (
        lathe([(0.292, 0.0), (0.292, 0.040), (0.324, 0.040), (0.324, 0.0)], "light", n=18)
        + beam((0.308, -0.0, 0), (0.308, 0.445, 0), 0.030, 0.052, "light")
        + block(0.026, 0.010, 0.046, "rubber", (0.308, 0.449, 0))
    ).both()
    + rod((-0.420, 0, 0), (-0.30, 0, 0), 0.018, "steel", 12, True)
    + rod((0.30, 0, 0), (0.372, 0, 0), 0.018, "steel", 12)
    + cam(0.090, -0.398),
)  # origin on the axis, arms along +y
piece(
    "pc_bar",
    (
        box(0.046, 0.060, 0.070, "iron", 0.005, (0.308, 0, 0))
        + lathe(
            [(0.331, 0.0), (0.331, 0.009), (0.349, 0.009), (0.349, 0.017), (0.364, 0.017), (0.364, 0)], "accent", n=9
        )
        + rod((0.050, 0, 0), (0.245, 0, 0), 0.0170, "rubber", 12)
        + rod((0.24, 0, 0), (0.290, 0, 0), 0.0145, "steel", 10)
    ).both()
    + rod((-0.055, 0, 0), (0.055, 0, 0), 0.0145, "steel", 10),
)
# ------------------------------------------------------------------ wrist curl: forearms on the pad, lever axle in line with the wrists, handle bar slides on the lever to suit the hand
WCP = V3(0, 0.860, 0)
WCZ = -0.670  # wrist axis; rear edge of the seat


def _seatpost(sz):
    return (
        beam((0, 0.06, sz), (0, 0.335, sz), 0.072, 0.072)
        + box(0.084, 0.040, 0.084, "iron", 0.006, (0, 0.325, sz))
        + lathe(
            [(0.042, 0.0), (0.042, 0.010), (0.066, 0.010), (0.066, 0.019), (0.086, 0.019), (0.086, 0)], "accent", n=9
        ).at((0, 0.325, sz))
    )  # sleeve for 'mc_seat'


def _wcframe():
    y = WCP[1]
    q = (
        rail((0, RAIL, -0.74), (0, RAIL, 0.16))
        + rail((-0.30, RAIL, -0.68), (0.30, RAIL, -0.68))
        + rail((-0.56, RAIL, -0.20), (0.28, RAIL, -0.20))
        + rail((-0.398, RAIL, -0.23), (-0.398, RAIL, 0.15), 0.06)
        + foot(-0.27, -0.68)
        + foot(0.27, -0.68)
        + foot(0.25, -0.20)
        + foot(-0.398, 0.12)
        + foot(0, 0.13)
        + _seatpost(WCZ + 0.20)
    )
    q = (
        q
        + cushion(0.56, 0.255, 0.050, 0.050, 0.015).at((0, y - 0.0185, -0.150), RX(4.5))
        + beam((0, 0.06, 0.030), (0, y - 0.105, -0.045), 0.060, 0.075)
        + block(0.40, 0.014, 0.17, "iron", (0, y - 0.090, -0.140))
        + beam((-0.352, y - 0.108, -0.045), (0.352, y - 0.108, -0.045), 0.050, 0.044)
    )
    return (
        q
        + (
            beam((0.352, y - 0.108, -0.045), (0.352, y - 0.010, -0.004), 0.036, 0.052)
            + hub(WCP + [0.352, 0, 0], "x", 0.040, 0.050, "accent", 16, False)
        ).both()
    )


piece("wc_frame", _wcframe())
piece(
    "wc_lever",
    (
        lathe([(0.290, 0.0), (0.290, 0.034), (0.322, 0.034), (0.322, 0.0)], "light", n=18)
        + beam((0.306, 0, 0), (0.306, 0.150, 0), 0.028, 0.050, "light")
        + block(0.024, 0.008, 0.044, "rubber", (0.306, 0.153, 0))
        + rod((0.300, 0, 0), (0.372, 0, 0), 0.016, "steel", 12)
    ).both()
    + rod((-0.420, 0, 0), (-0.36, 0, 0), 0.016, "steel", 12, True)
    + cam(0.075, -0.398),
)  # origin on the axis, arms along +y
piece(
    "wc_bar",
    (
        box(0.040, 0.040, 0.060, "iron", 0.004, (0.306, 0, 0))
        + lathe(
            [(0.326, 0.0), (0.326, 0.008), (0.340, 0.008), (0.340, 0.015), (0.352, 0.015), (0.352, 0)], "accent", n=9
        )
        + rod((0.075, 0, 0), (0.262, 0, 0), 0.0185, "rubber", 12)
        + rod((0.26, 0, 0), (0.290, 0, 0), 0.0150, "steel", 10)
    ).both()
    + rod((-0.080, 0, 0), (0.080, 0, 0), 0.0150, "steel", 10),
)
# ------------------------------------------------------------------ standing calf raise: shoulder pads on a carriage that slides on an upright column, edge plate for the forefeet
CRZ = 0.460
CRX = 0.138
CRY = 0.170
CRE = 0.020  # column's depth; shoulder pads' x; height and rear edge of the foot plate
CRG = (
    V3(0.200, -0.190, 0.300),
    V3(0.200, -0.325, 0.300),
)  # upright grips on the carriage, upper and lower end (relative to the pads)


def _crframe():
    q = (
        rail((0, RAIL, -0.40), (0, RAIL, 0.94))
        + rail((-0.30, RAIL, -0.36), (0.30, RAIL, -0.36))
        + rail((-0.26, RAIL, 0.90), (0.26, RAIL, 0.90))
        + foot(-0.27, -0.36)
        + foot(0.27, -0.36)
        + foot(0.23, 0.90)
        + foot(-0.23, 0.90)
        + beam((0, 0.06, CRZ), (0, 2.14, CRZ), 0.075, 0.090)
        + box(0.081, 0.016, 0.096, "rubber", 0.004, (0, 2.145, CRZ))
    )
    d = 0.30
    c = CRE + d / 2
    return (
        q
        + box(0.52, 0.022, d, "iron", 0.006, (0, CRY - 0.013, c))
        + block(0.50, 0.005, d - 0.02, "rubber", (0, CRY - 0.0005, c))
        + box(0.52, 0.045, 0.022, "rubber", 0.008, (0, CRY - 0.0225, CRE + 0.008))
        + (
            beam((0.20, 0.06, c + 0.10), (0.20, CRY - 0.02, c + 0.10), 0.05, 0.05)
            + beam((0.20, 0.06, c - 0.09), (0.20, CRY - 0.02, c - 0.09), 0.05, 0.05)
            + rail((0.20, RAIL, CRE), (0.20, RAIL, CRE + d), 0.055)
            + foot(0.20, CRE + 0.05)
            + foot(0.20, CRE + d - 0.05)
        ).both()
        + rail((-0.20, RAIL, c + 0.10), (0.20, RAIL, c + 0.10), 0.05)
    )


piece("cr_frame", _crframe())


def _crpads():  # origin: underside of the shoulder pads, over the shoulders
    x, z = CRX, CRZ
    g0, g1 = CRG
    q = (
        shoulderpad((x, 0, 0))
        + beam((x, 0.098, -0.085), (x, 0.098, z - 0.02), 0.045, 0.045, "light")
        + tube([(x, 0.098, g0[2]), (g0[0], 0.098, g0[2]), g1], 0.0150, "light", 10, 0.045, cap=False)
        + grip(g0 + [0, 0.02, 0], g1, 0.0185)
        + block(0.047, 0.047, 0.010, "rubber", (x, 0.098, -0.090))
    ).both()
    return (
        q
        + box(0.127, 0.270, 0.142, "iron", 0.008, (0, 0.045, z))
        + (
            block(0.004, 0.016, 0.100, "accent", (0.0645, 0.150, z))
            + block(0.004, 0.016, 0.100, "accent", (0.0645, -0.060, z))
        ).both()
        + beam((-x - 0.02, 0.098, z - 0.095), (x + 0.02, 0.098, z - 0.095), 0.050, 0.050, "light")
        + box(0.05, 0.05, 0.05, "light", 0.004, (0, -0.055, z + 0.092))
    )


piece("cr_pads", _crpads())
# ------------------------------------------------------------------ seated calf raise: lever with rollers over the knees, pivot at the front post, plates between post and knees
SCP = V3(0, 0.800, 0.540)
SCL = 0.755
SCY = 0.100
SCE = -0.010
SCZ = -0.705
SCH = 0.265  # pivot; distance of the rollers from it; height and rear edge of the foot bar; rear edge of the seat; horn's distance from the pivot


def _scframe():
    y, z = SCP[1], SCP[2]
    q = (
        rail((0, RAIL, -0.72), (0, RAIL, z + 0.13))
        + rail((-0.30, RAIL, -0.66), (0.30, RAIL, -0.66))
        + rail((-0.28, RAIL, z + 0.09), (0.28, RAIL, z + 0.09))
        + foot(-0.27, -0.66)
        + foot(0.27, -0.66)
        + foot(0.25, z + 0.09)
        + foot(-0.25, z + 0.09)
        + _seatpost(SCZ + 0.20)
    )
    q = (
        q
        + beam((0, 0.06, z + 0.09), (0, y - 0.05, z + 0.004), 0.065, 0.080)
        + (
            box(0.014, 0.13, 0.085, "frame", 0.004, (0.044, y - 0.030, z))
            + lathe([(0.051, 0.0), (0.051, 0.028), (0.058, 0.025), (0.058, 0)], "accent", n=16).at((0, y, z))
        ).both()
    )
    d = 0.13
    c = SCE + d / 2
    return (
        q
        + box(0.50, 0.020, d, "iron", 0.006, (0, SCY - 0.012, c))
        + block(0.48, 0.005, d - 0.02, "rubber", (0, SCY - 0.0005, c))
        + box(0.50, 0.036, 0.020, "rubber", 0.008, (0, SCY - 0.018, SCE + 0.008))
        + (beam((0.17, RAIL, c + 0.02), (0.17, SCY - 0.02, c + 0.02), 0.045, 0.045) + foot(0.17, c + 0.02)).both()
        + rail((-0.17, RAIL, c + 0.02), (0.17, RAIL, c + 0.02), 0.05)
    )


piece("sc_frame", _scframe())


def _sclever():  # origin on the axis, beam towards the athlete (-z)
    L = SCL
    return (
        lathe([(-0.036, 0.0), (-0.036, 0.034), (0.036, 0.034), (0.036, 0.0)], "light", n=18)
        + beam((0, 0, -0.02), (0, 0, -L - 0.030), 0.048, 0.060, "light")
        + horn(0.030, 0.170, 0.0245, (0, 0, -SCH)).both()
        + box(0.066, 0.110, 0.074, "iron", 0.006, (0, 0.0, -L))
        + lathe(
            [(0.033, 0.0), (0.033, 0.010), (0.056, 0.010), (0.056, 0.019), (0.076, 0.019), (0.076, 0)], "accent", n=9
        ).at((0, 0.02, -L))
    )


piece("sc_lever", _sclever())
piece(
    "sc_roll",
    (
        foam(0.045, 0.245, 0.055)
        + rod((0, 0, 0), (0.05, 0, 0), 0.013, "steel", 8)
        + rod((0, 0.150, 0.105), (0.080, 0.150, 0.105), 0.0145, "steel", 10)
        + grip((0.070, 0.150, 0.105), (0.235, 0.150, 0.105), 0.0175)
    ).both()
    + beam((0, -0.02, 0), (0, 0.172, 0), 0.040, 0.040, "steel")
    + beam((0, 0.150, -0.018), (0, 0.150, 0.118), 0.036, 0.036, "steel"),
)  # rollers with a T-shaped handle; origin on the rollers' axis
# ------------------------------------------------------------------ hip thrust: back pad and lever turn about one axle under the shoulder blades, foam roller over the hips
HTQ = V3(0, 0.440, -0.420)
HTB = 0.070
HTY = 0.100
HTL = 0.455
HTX = 0.475
HTRO = 0.060
HTC = 0.150  # axle; pad surface over the axle; foot plate's height; distance of the roller from the axle; lever arms' x; roller's radius; radius of the cable disc


def _htframe():
    y, z = HTQ[1], HTQ[2]
    x = 0.232
    q = (
        rail((0, RAIL, -0.66), (0, RAIL, 0.68))
        + rail((-0.30, RAIL, -0.62), (0.30, RAIL, -0.62))
        + rail((-0.72, RAIL, z), (x + 0.03, RAIL, z))
        + rail((-0.535, RAIL, z - 0.03), (-0.535, RAIL, z + 0.24), 0.06)
        + foot(-0.27, -0.62)
        + foot(0.27, -0.62)
        + foot(-0.535, z + 0.20)
    )
    q = (
        q
        + (
            beam((x, 0.06, z), (x, y - 0.02, z), 0.046, 0.080) + hub((x, y, z), "x", 0.044, 0.050, "accent", 16, False)
        ).both()
        + box(0.62, 0.022, 0.44, "iron", 0.005, (0, HTY - 0.013, 0.415))
        + block(0.59, 0.005, 0.41, "rubber", (0, HTY - 0.0005, 0.415))
        + box(0.62, 0.050, 0.022, "light", 0.004, (0, HTY - 0.026, 0.640))
    )
    return (
        q
        + (rail((0.26, RAIL, 0.23), (0.26, RAIL, 0.62), 0.055) + foot(0.26, 0.27) + foot(0.26, 0.58)).both()
        + rail((-0.26, RAIL, 0.56), (0.26, RAIL, 0.56), 0.05)
        + rail((-0.26, RAIL, 0.27), (0.26, RAIL, 0.27), 0.05)
    )


piece("ht_frame", _htframe())
piece(
    "ht_back",
    cushion(0.40, 0.27, 0.060, 0.060, 0.018).at((0, HTB, 0))
    + block(0.30, 0.016, 0.18, "iron", (0, HTB - 0.080, 0))
    + (box(0.030, 0.066, 0.090, "light", 0.005, (0.13, -0.016, 0))).both(),
)  # origin on the axle, pad's surface up (+y), +z towards the hips
piece(
    "ht_lever",
    rod((-HTX - 0.075, 0, 0), (HTX + 0.03, 0, 0), 0.019, "steel", 14, True)
    + (
        lathe([(HTX - 0.026, 0.0), (HTX - 0.026, 0.042), (HTX + 0.026, 0.042), (HTX + 0.026, 0.0)], "light", n=18)
        + beam((HTX, 0, 0), (HTX, 0, 0.560), 0.040, 0.060, "light")
        + block(0.034, 0.054, 0.010, "rubber", (HTX, 0, 0.565))
    ).both()
    + cam(HTC, -0.535),
)  # arms along +z
piece(
    "ht_roll",
    foam(-0.205, 0.205, HTRO, n=22)
    + (
        rod((0.20, 0, 0), (HTX, 0, 0), 0.0145, "steel", 10)
        + rod((0.222, 0, 0), (0.362, 0, 0), 0.0185, "rubber", 12)
        + box(0.056, 0.076, 0.072, "iron", 0.006, (HTX, 0, 0))
        + lathe(
            [
                (HTX + 0.028, 0.0),
                (HTX + 0.028, 0.009),
                (HTX + 0.046, 0.009),
                (HTX + 0.046, 0.018),
                (HTX + 0.060, 0.018),
                (HTX + 0.060, 0),
            ],
            "accent",
            n=9,
        )
    ).both(),
)
# ------------------------------------------------------------------ glute kickback (left leg works): lever swings about an axis behind the hip, the pedal turns freely at its end
GKQ = V3(0.310, 1.087, -0.390)
GKY = 0.080
GKC = 0.080  # lever's axis; height of the standing plate


def _gkframe():
    x, y, z = GKQ
    xp = x + 0.062
    q = (
        rail((0, RAIL, -0.50), (0, RAIL, 0.70))
        + rail((-0.56, RAIL, z), (xp, RAIL, z))
        + rail((-0.26, RAIL, 0.66), (0.26, RAIL, 0.66))
        + foot(0.23, 0.66)
        + foot(-0.23, 0.66)
        + foot(xp - 0.02, z + 0.0)
        + rail((xp, RAIL, z - 0.22), (xp, RAIL, z + 0.12), 0.06)
        + foot(xp, z - 0.18)
        + foot(-0.27, z)
    )
    q = (
        q
        + beam((xp, 0.06, z), (xp, y, z), 0.046, 0.070)
        + hub((xp, y, z), "x", 0.046, 0.058)
        + box(0.24, 0.022, 0.44, "iron", 0.005, (-0.135, GKY - 0.013, 0.00))
        + block(0.225, 0.005, 0.42, "rubber", (-0.135, GKY - 0.0005, 0.00))
        + block(0.05, 0.03, 0.32, "frame", (-0.20, 0.045, 0.00))
        + foot(-0.20, -0.12)
        + foot(-0.20, 0.12)
    )
    return (
        q
        + beam((0, 0.06, 0.520), (0, 0.700, 0.520), 0.070, 0.070)
        + box(0.084, 0.040, 0.084, "iron", 0.006, (0, 0.700, 0.520))
        + lathe(
            [(0.042, 0.0), (0.042, 0.010), (0.066, 0.010), (0.066, 0.019), (0.086, 0.019), (0.086, 0)], "accent", n=9
        ).at((0, 0.700, 0.520))
    )


piece("gk_frame", _gkframe())
piece(
    "gk_post",
    beam((0, -0.03, 0), (0, -0.52, 0), 0.052, 0.052, "light")
    + box(0.080, 0.078, 0.110, "iron", 0.006)
    + lathe([(0.040, 0.0), (0.040, 0.010), (0.064, 0.010), (0.064, 0.019), (0.084, 0.019), (0.084, 0)], "accent", n=9),
)  # origin: middle of the sleeve that holds the arm pad's tube
piece(
    "gk_pad",
    cushion(0.52, 0.270, 0.056, 0.050, 0.017).at((0, 0, -0.275))
    + block(0.30, 0.016, 0.18, "iron", (0, -0.076, -0.27))
    + beam((0, -0.110, -0.42), (0, -0.110, -0.02), 0.050, 0.050, "light")
    + tube(
        [(-0.180, 0.060, 0), (-0.180, -0.110, 0), (0.180, -0.110, 0), (0.180, 0.060, 0)],
        0.0155,
        "light",
        10,
        0.05,
        cap=False,
    )
    + (grip((0.180, -0.045, 0), (0.180, 0.100, 0), 0.0185)).both(),
)  # forearm pad with upright grips; origin: middle between the grips' axes at the pad's surface height
piece(
    "gk_lever",
    lathe([(-0.026, 0.0), (-0.026, 0.044), (0.030, 0.044), (0.030, 0.0)], "light", n=18)
    + beam((0, -0.02, 0), (0, -0.930, 0), 0.036, 0.058, "light")
    + block(0.030, 0.010, 0.050, "rubber", (0, -0.935, 0))
    + rod((0, 0, 0), (0.125, 0, 0), 0.018, "steel", 12, True)
    + cam(GKC, 0.108),
)  # origin on the axis, hangs along -y
piece(
    "gk_pedal",
    box(0.170, 0.018, 0.300, "iron", 0.005, (0, -0.010, 0))
    + block(0.158, 0.006, 0.285, "rubber", (0, 0.001, 0))
    + (box(0.012, 0.040, 0.060, "light", 0.003, (0.060, -0.036, 0))).both()
    + rod((-0.075, -0.044, 0), (GKQ[0] - 0.10, -0.044, 0), 0.0145, "steel", 12, True)
    + box(0.052, 0.080, 0.076, "iron", 0.006, (GKQ[0] - 0.108, -0.044, 0)),
)  # origin: middle of the pedal's surface; +y = towards the foot; its axle ends in a clamp on the lever
# ------------------------------------------------------------------ ab crunch: lever on the athlete's right side, axis at the height of the lower ribs / waist, pad behind the shoulder blades, bars beside the head
ABP = V3(0, 0.720, -0.030)
ABZ = -0.170
ABD = -0.098
ABC = 0.090  # axis; rear edge of the seat; depth of the lower back pad's surface
ABG = V3(0.165, 0.425, 0.215)  # left grip in the lever's frame (bar along z)


def _abframe():
    x = -0.352
    y, z = ABP[1], ABP[2]
    q = (
        rail((0, RAIL, -0.44), (0, RAIL, 0.52))
        + rail((-0.30, RAIL, -0.38), (0.30, RAIL, -0.38))
        + rail((-0.56, RAIL, z), (0.28, RAIL, z))
        + rail((-0.402, RAIL, z - 0.17), (-0.402, RAIL, z + 0.05), 0.06)
        + foot(-0.27, -0.38)
        + foot(0.27, -0.38)
        + foot(0.25, z)
        + foot(-0.402, z - 0.14)
        + foot(0, 0.49)
        + _seatpost(ABZ + 0.20)
    )
    q = (
        q
        + beam((x, 0.06, z), (x, y - 0.02, z), 0.046, 0.085)
        + hub((x, y, z), "x", 0.050, 0.058)
        + beam((0, 0.06, -0.30), (0, 0.640, -0.215), 0.060, 0.070)
        + cushion(0.28, 0.17, 0.055, 0.050).at((0, 0.625, ABD), RX(90))
        + beam((0, 0.625, ABD - 0.068), (0, 0.625, -0.225), 0.050, 0.050)
    )
    return q


piece("ab_frame", _abframe())
ABK = -0.090  # pad surface in the lever's frame


def _ablever():  # origin on the axis; the back pad's surface faces the athlete (+z) at z=0 of the lever's frame + ABK
    yb = 0.235
    zb = ABK - 0.110
    g = ABG
    q = (
        lathe([(-0.320, 0.0), (-0.320, 0.044), (-0.278, 0.044), (-0.278, 0.0)], "light", n=18)
        + rod((-0.425, 0, 0), (-0.30, 0, 0), 0.018, "steel", 12, True)
        + cam(ABC, -0.402)
        + beam((-0.299, 0, 0), (-0.299, 0.150, zb + 0.02), 0.040, 0.060, "light")
        + beam((-0.299, 0.140, zb + 0.024), (-0.299, 0.425, zb), 0.040, 0.050, "light")
    )
    q = (
        q
        + beam((-0.317, yb, zb), (0.12, yb, zb), 0.050, 0.050, "light", up=(0, 1, 0))
        + cushion(0.34, 0.21, 0.060, 0.055).at((0, yb, ABK), RX(90))
        + block(0.22, 0.13, 0.016, "iron", (0, yb, ABK - 0.080))
        + beam((-0.317, 0.425, zb), (g[0] + 0.020, 0.425, zb), 0.042, 0.042, "light")
    )
    return (
        q
        + (
            rod((g[0], g[1], zb), (g[0], g[1], g[2] + 0.075), 0.0150, "light", 10)
            + grip((g[0], g[1], g[2] - 0.070), (g[0], g[1], g[2] + 0.080), 0.0185)
        ).both()
    )


piece("ab_lever", _ablever())
piece(
    "ab_roll",
    foam(0.050, 0.235, 0.045)
    + foam(-0.235, -0.050, 0.045)
    + rod((-0.06, 0, 0), (0.06, 0, 0), 0.0125, "steel", 8)
    + beam((0, 0.015, 0), (0, -0.150, 0), 0.042, 0.042, "light")
    + box(0.082, 0.062, 0.090, "light", 0.005, (0, -0.158, 0)),
)  # foot rollers in front of the shins, slide on the middle tube; origin on the rollers' axis
# ------------------------------------------------------------------ smith machine: bar on two vertical guide rods, only moves up and down
SMX = 0.605
SMZ = -0.135


def _smframe():
    x, z = SMX, SMZ
    h = 2.180
    q = (
        rod((x, 0.115, 0), (x, 2.120, 0), 0.0165, "steel", 12)
        + beam((x, 0.06, z), (x, h, z), 0.060, 0.075)
        + rail((x, RAIL, -0.705), (x, RAIL, 0.52), 0.06)
        + foot(x, -0.665)
        + foot(x, 0.48)
        + box(0.066, 0.060, 0.085, "iron", 0.006, (x, 0.092, 0.0))
        + beam((x, 2.120, z + 0.02), (x, 2.120, 0.035), 0.050, 0.055)
        + block(0.012, 1.56, 0.040, "iron", (x - 0.036, 1.120, z + 0.020))
    ).both()
    q = q + Piece(
        *[
            block(0.030, 0.014, 0.052, "light", (s * (x - 0.052), 0.40 + 0.144 * i, z + 0.022))
            for i in range(11)
            for s in (-1, 1)
        ]
    )
    return (
        q + beam((-x, h - 0.03, z), (x, h - 0.03, z), 0.060, 0.060) + rail((-x, RAIL, -0.665), (x, RAIL, -0.665), 0.06)
    )


piece("sm_frame", _smframe())
piece(
    "sm_bar",
    cyl((-0.60, 0, 0), (0.60, 0, 0), 0.0145, "steel", 14, False)
    + (
        box(0.066, 0.110, 0.066, "light", 0.006, (SMX, 0, 0))
        + block(0.070, 0.012, 0.070, "accent", (SMX, 0.036, 0))
        + lathe(
            [
                (SMX + 0.030, 0.0),
                (SMX + 0.030, 0.040),
                (SMX + 0.082, 0.040),
                (SMX + 0.082, 0.0252),
                (SMX + 0.262, 0.0252),
                (SMX + 0.266, 0.021),
                (SMX + 0.266, 0.0),
            ],
            "steel",
            n=16,
        )
        + lathe([(0.535, 0.0), (0.535, 0.024), (0.563, 0.024), (0.563, 0.0)], "iron", n=14)
        + beam((0.549, 0.0, 0.010), (0.549, 0.052, 0.070), 0.014, 0.030, "iron")
        + beam((0.549, 0.044, 0.066), (0.549, 0.076, 0.044), 0.014, 0.024, "iron")
    ).both(),
)  # origin on the bar's axis; hooks turned away to the front
piece(
    "sm_stop",
    box(0.070, 0.050, 0.075, "iron", 0.006)
    + lathe(
        [(-0.034, 0.0), (-0.034, 0.009), (-0.052, 0.009), (-0.052, 0.017), (-0.066, 0.017), (-0.066, 0)][::-1],
        "accent",
        n=9,
    )
    + block(0.052, 0.012, 0.056, "rubber", (0, 0.031, 0)),
    2,
)  # safety stop on a guide rod
SMPL = SMX + 0.084  # inner face of the plates
