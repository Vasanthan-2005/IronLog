# cable stations and their attachments. every piece is one rigid node; its origin is named next to it
from gym import *
from human import D2R, frame, align, minrot

RG = 0.0452  # radius on which a cable lies in the groove of a pulley
SNAP = 0.080  # the cable starts this far above the ring of an attachment (carabiner and stop ball in between)


def disc(c, n, r, m="iron", k=8):  # flat round mark (holes of an adjustment rail)
    n = nrm(n)
    u = nrm(np.cross(n, (0, 1, 0) if abs(n[1]) < 0.9 else (1, 0, 0)))
    v = np.cross(n, u)
    a = np.linspace(0, 2 * np.pi, k, endpoint=False)
    P = np.asarray(c, float) + r * (np.cos(a)[:, None] * u + np.sin(a)[:, None] * v)
    return Piece((P, np.tile(n, (k, 1)), np.array([(0, i, i + 1) for i in range(1, k - 1)]), m))


def ring(r, q, m="steel", n=14, k=6, c=(0, 0, 0), ax="z", sy=1.0):  # closed ring around an axis
    a = np.linspace(0, 2 * np.pi, n, endpoint=False)
    C, S = np.cos(a) * r, np.sin(a) * r * sy
    O = 0 * a
    P = {"z": (C, S, O), "x": (O, S, C), "y": (C, O, S)}[ax]
    return tube(np.stack(P, 1), q, m, k, closed=True).at(c)


def wheel(c, ax="x", n=24):  # pulley wheel with the cable lying in its groove, centre c
    return lathe(
        [(-0.012, 0.0), (-0.012, 0.050), (-0.004, 0.042), (0.004, 0.042), (0.012, 0.050), (0.012, 0.0)],
        "light",
        ax,
        n,
        c=c,
    ) + lathe([(-0.0032, 0.0425), (0, RG + 0.002), (0.0032, 0.0425)], "cable", ax, n, sharp=80, c=c)


def ball(r, m, c=(0, 0, 0), n=12, k=6):
    t = np.linspace(-np.pi / 2, np.pi / 2, k + 1)
    return lathe([(r * np.sin(a), r * np.cos(a) * (abs(a) < 1.57)) for a in t], m, "y", n, 60, c)


def knob(a, b, r=0.018, m="accent"):  # spring pin with a round grip, from a to b
    a, b = np.asarray(a, float), np.asarray(b, float)
    L = np.linalg.norm(b - a)
    x = nrm(b - a)
    u = nrm(np.cross(x, (0, 1, 0) if abs(x[1]) < 0.9 else (1, 0, 0)))
    return cyl(a, a + x * L * 0.5, 0.009, "steel", 10) + lathe(
        [(L * 0.42, 0), (L * 0.42, r * 0.72), (L * 0.52, r), (L * 0.88, r * 0.92), (L, r * 0.6), (L, 0)], m, "x", 14
    ).at(a, np.stack([x, u, np.cross(x, u)], 1))


feet = lambda *P: Piece(*[box(0.075, 0.016, 0.075, "rubber", 0.004, (x, 0.008, z)) for x, z in P])
# ---------------------------------------------------------------- the tower with the weight stack, seen from its narrow side: front post at the origin, stack behind it at z=-.23, rear post at z=-.46
STK = -0.23
ZR = -0.042  # z of the weight stack; z of the cable that runs down behind the front post


def tower_side(h):
    y = h - 0.12
    zb = ZR - RG
    za = STK + RG
    hang = lambda z: (
        box(0.005, 0.12, 0.030, "iron", 0.001, (0.0165, y + 0.035, z)).both()
        + cyl((-0.021, y, z), (0.021, y, z), 0.008, "steel", 10)
    )
    return (
        tower(h=h, w=0.46, d=0.40).at((0, 0, STK), RY(90))
        + wheel((0, y, za))
        + wheel((0, y, zb))
        + hang(za)
        + hang(zb)
        + cyl((0, y + RG, za), (0, y + RG, zb), 0.0032, "cable", 6, False)
        + feet((0.18, 0), (-0.18, 0), (0.18, 2 * STK), (-0.18, 2 * STK))
    )


def tower_top(h):
    return h - 0.12  # height of the axes of its two upper wheels


# ---------------------------------------------------------------- adjustable cable column. local +z looks at the athlete
COL = 2.20
piece(
    "cab_column",
    tower_side(COL)
    + box(0.060, COL - 0.30, 0.070, "light", 0.004, (0, 0.13 + (COL - 0.30) / 2, 0))
    + Piece(
        *[disc((s * 0.0306, y, 0.0), (s, 0, 0), 0.0058) for s in (-1, 1) for y in np.arange(0.20, COL - 0.20, 0.05)]
    ),
    2,
)
piece(
    "cab_carriage",
    box(0.084, 0.150, 0.096, "iron", 0.010)
    + box(0.036, 0.056, 0.034, "iron", 0.006, (0, -0.010, -0.060))
    + lathe(
        [(0.046, 0.0), (0.046, 0.024), (0.056, 0.024), (0.060, 0.019), (0.070, 0.019), (0.070, 0.0)], "steel", "z", 18
    )
    + knob((0.040, 0.030, 0), (0.094, 0.030, 0))
    + box(0.0845, 0.012, 0.0965, "accent", 0.002, (0, -0.058, 0)),
    2,
)  # origin: centre of the front post at the height of the swivel axis
AX = 0.070  # the swivel head sits this far in front of the post's centre
_c = (beam((0.0180, 0.010, 0.012), (0.0180, -RG - 0.016, 0.076), 0.0050, 0.044, "iron", 0.0015)).both()
piece(
    "cab_head",
    lathe([(0, 0), (0, 0.016), (0.012, 0.016), (0.012, 0)], "steel", "z", 16)
    + box(0.044, 0.040, 0.012, "iron", 0.004, (0, -0.004, 0.016))
    + _c
    + wheel((0, -RG, 0.064))
    + cyl((-0.024, -RG, 0.064), (0.024, -RG, 0.064), 0.0085, "steel", 12),
    2,
)  # turns about its z axis; origin on that axis; wheel on the -y side
HEAD = V3(0, -RG, 0.064)
CROSS = 1.08  # crossover: the front posts of the two columns stand at x = +-CROSS and are joined by this beam (origin: floor, between the posts)
piece(
    "cab_cross",
    beam((-CROSS + 0.03, COL - 0.045, 0), (CROSS - 0.03, COL - 0.045, 0), 0.055, 0.080)
    + (
        beam((CROSS - 0.03, COL - 0.30, 0), (CROSS - 0.26, COL - 0.080, 0), 0.040, 0.040)
        + tube(
            [(0.62, COL - 0.10, 0.0), (0.62, COL - 0.10, 0.115), (0.36, COL - 0.10, 0.115), (0.36, COL - 0.10, 0.0)],
            0.0150,
            "steel",
            10,
            0.05,
        )
        + box(0.05, 0.03, 0.05, "frame", 0.003, (0.62, COL - 0.088, 0))
        + box(0.05, 0.03, 0.05, "frame", 0.003, (0.36, COL - 0.088, 0))
    ).both()
    + box(0.20, 0.050, 0.004, "accent", 0.0015, (0, COL - 0.045, 0.0285)),
)


# ---------------------------------------------------------------- cable end: carabiner and stop ball. origin: ring of the attachment, y along the cable
def _loop(w, y0, y1, k=4):
    a = np.linspace(0, np.pi, k + 1)
    return [(w * np.cos(t), y1 + w * np.sin(t), 0) for t in a] + [(-w * np.cos(t), y0 - w * np.sin(t), 0) for t in a]


piece(
    "cab_snap",
    tube(_loop(0.0115, 0.010, 0.044), 0.0034, "steel", 6, closed=True)
    + cyl((0, 0.052, 0), (0, 0.074, 0), 0.0065, "steel", 8)
    + ball(0.0185, "rubber", (0, 0.090, 0)),
    2,
)
# ---------------------------------------------------------------- attachments
A_LAT = 25.0
B_LAT = 0.31  # angle of the bent ends of the lat bar; where the bend starts


def lat_pt(x):  # point of the lat bar's axis at distance x from the middle
    return V3(x, -max(0, abs(x) - B_LAT) * np.tan(A_LAT * D2R), 0)


def _eye(h=0.045, m="steel"):
    return (
        ring(0.0125, 0.0042, m, 14, 6, (0, h, 0), "x")
        + beam((0, 0.010, 0), (0, h - 0.012, 0), 0.010, 0.022, m, 0.002)
        + lathe([(-0.030, 0.0), (-0.030, 0.0185), (0.030, 0.0185), (0.030, 0.0)], "iron", n=16)
    )


EYE = 0.047
piece(
    "cab_latbar",
    tube(
        [(-0.61, lat_pt(0.61)[1], 0), (-B_LAT, 0, 0), (B_LAT, 0, 0), (0.61, lat_pt(0.61)[1], 0)],
        0.0138,
        "steel",
        12,
        0.06,
    )
    + (
        tube([lat_pt(0.365), lat_pt(0.605)], 0.0162, "rubber", 12)
        + lathe([(-0.004, 0), (-0.004, 0.0190), (0.004, 0.0190), (0.004, 0)], "accent", n=14).at(
            lat_pt(0.362), RZ(-A_LAT)
        )
        + lathe([(-0.004, 0), (-0.004, 0.0190), (0.004, 0.0190), (0.004, 0)], "iron", n=14).at(
            lat_pt(0.612), RZ(-A_LAT)
        )
    ).both()
    + _eye(),
)  # origin: middle of the straight part
R_LAT = 0.0162
piece(
    "cab_bar",
    cyl((-0.285, 0, 0), (0.285, 0, 0), 0.0138, "steel", 12)
    + (
        tube([(0.065, 0, 0), (0.268, 0, 0)], 0.0158, "rubber", 12)
        + lathe([(0.264, 0), (0.264, 0.0195), (0.286, 0.0195), (0.289, 0.017), (0.289, 0)], "iron", n=14)
    ).both()
    + _eye(),
)
R_BAR = 0.0158  # origin: middle of the bar
VX = 0.056


def _vh():
    p = Piece()
    for z in (1, -1):
        p = p + tube(
            [(0.010, 0.112, z * 0.014), (VX, 0.045, z * 0.072), (VX, 0, z * 0.072), (VX, 0, z * 0.050)],
            0.0062,
            "steel",
            8,
            0.022,
        )
    return p + lathe(
        [
            (-0.060, 0.0),
            (-0.060, 0.0170),
            (-0.054, 0.0185),
            (-0.030, 0.0170),
            (0.030, 0.0170),
            (0.054, 0.0185),
            (0.060, 0.0170),
            (0.060, 0.0),
        ],
        "rubber",
        "z",
        14,
        60,
        (VX, 0, 0),
    )


piece(
    "cab_vhandle",
    _vh().both()
    + box(0.034, 0.018, 0.044, "steel", 0.004, (0, 0.112, 0))
    + ring(0.0125, 0.0042, "steel", 14, 6, (0, 0.132, 0), "x"),
)
EYE_V = 0.134
R_V = 0.0170  # origin: between the two grips; grips along z at x=+-VX, cable along +y
# single handle: grip along x, held by a strap that slides through it (two pieces per handle, stretched like cables), strap ends in a steel ring
piece(
    "cab_grip",
    lathe(
        [
            (-0.072, 0.0),
            (-0.072, 0.0150),
            (-0.068, 0.0205),
            (-0.064, 0.0205),
            (-0.061, 0.0168),
            (0, 0.0176),
            (0.061, 0.0168),
            (0.064, 0.0205),
            (0.068, 0.0205),
            (0.072, 0.0150),
            (0.072, 0),
        ],
        "rubber",
        n=16,
        sharp=50,
    ),
    2,
)
R_GRIP = 0.0170
piece("cab_strap", box(0.022, 1.0, 0.0032, "accent", 0.0009, (0, 0.5, 0)), 4)
piece("cab_ring", ring(0.0135, 0.0040, "steel", 14, 6, (0, 0.0, 0), "z"), 2)
# rope: the steel eye, the pieces of the strands (stretched), the two ends with their knobs
R_ROPE = 0.0135
piece(
    "cab_rope_eye",
    ring(0.0135, 0.0045, "steel", 14, 6, (0, 0, 0), "z")
    + lathe(
        [(-0.042, 0), (-0.042, 0.0150), (-0.038, 0.0190), (-0.016, 0.0190), (-0.012, 0.0150), (-0.012, 0.0)],
        "steel",
        "y",
        16,
    ),
)
ROPE_S = 0.036  # origin: ring, y along the cable; the strands start ROPE_S below
piece("cab_rope", cyl((0, 0, 0), (0, 1, 0), R_ROPE, "rope", 9, False), 10)
piece(
    "cab_rope_end",
    cyl((0, 0.045, 0), (0, -0.052, 0), R_ROPE, "rope", 9, False)
    + lathe(
        [
            (-0.048, 0.0),
            (-0.048, 0.0165),
            (-0.052, 0.0200),
            (-0.058, 0.0235),
            (-0.078, 0.0255),
            (-0.086, 0.0240),
            (-0.090, 0.0190),
            (-0.090, 0),
        ],
        "rubber",
        "y",
        16,
        50,
    ),
    2,
)  # origin: middle of the hand, knob at -y
# ---------------------------------------------------------------- lat pulldown station. the athlete sits at the origin facing +z; the weight stack stands beside them, so that the view from the front and from behind is free
LTX = -0.82
LTZ = 0.20
LTH = 2.33
LY = 2.24  # tower (x, z), its height, height of the wheel axes in the boom; the cable to the bar comes down at x=0, z=LTZ
LAT_SEAT = (0, 0.02)
LAT_PAD = 0.37  # x, z of the seat post; z of the post with the knee rollers


def _boom():
    p = (
        (
            beam((LTX - 0.10, LY, LTZ + 0.027), (0.055, LY, LTZ + 0.027), 0.010, 0.115)
            + beam((LTX, 1.98, LTZ + 0.215), (LTX + 0.40, LY - 0.03, LTZ + 0.040), 0.040, 0.040)
        ).both(2)
        if False
        else Piece()
    )
    for s in (-1, 1):
        p = (
            p
            + box(1.0, 0.115, 0.010, "frame", 0.003, ((LTX - 0.10 + 0.08) / 2, LY, LTZ + s * 0.026))
            + beam((LTX, 1.84, LTZ + s * 0.225), (LTX + 0.44, LY - 0.035, LTZ + s * 0.040), 0.040, 0.045)
        )
    for x in (LTX + RG, -RG):
        p = p + wheel((x, LY, LTZ), "z") + cyl((x, LY, LTZ - 0.036), (x, LY, LTZ + 0.036), 0.011, "steel", 12)
    return (
        p
        + box(0.012, 0.10, 0.060, "accent", 0.003, (0.084, LY, LTZ))
        + box(0.05, 0.09, 0.044, "frame", 0.003, (-0.43, LY - 0.010, LTZ))
        + cyl((LTX + RG, LY + RG, LTZ), (-RG, LY + RG, LTZ), 0.0032, "cable", 6, False)
    )


piece(
    "cab_lat_frame",
    tower(h=LTH, w=0.46, d=0.40).at((LTX, 0, LTZ), RY(90))
    + feet((LTX - 0.18, LTZ - 0.23), (LTX + 0.18, LTZ - 0.23), (LTX - 0.18, LTZ + 0.23), (LTX + 0.18, LTZ + 0.23))
    + _boom()
    + beam((0, 0.040, -0.36), (0, 0.040, 0.47), 0.070, 0.050)
    + beam((LTX, 0.040, LTZ), (-0.03, 0.040, LTZ), 0.070, 0.050)
    + beam((-0.25, 0.040, -0.36), (0.25, 0.040, -0.36), 0.060, 0.050)
    + feet((-0.22, -0.36), (0.22, -0.36), (0, 0.44))
    + beam((0, 0.06, LAT_SEAT[1]), (0, 0.33, LAT_SEAT[1]), 0.070, 0.070)
    + beam((0, 0.06, LAT_PAD), (0, 0.44, LAT_PAD), 0.060, 0.060)
    + knob((0.030, 0.40, LAT_PAD), (0.085, 0.40, LAT_PAD))
    + knob((0.034, 0.29, LAT_SEAT[1]), (0.090, 0.29, LAT_SEAT[1]))
    + box(0.078, 0.022, 0.078, "iron", 0.004, (0, 0.327, LAT_SEAT[1]))
    + box(0.068, 0.022, 0.068, "iron", 0.004, (0, 0.437, LAT_PAD)),
)
piece(
    "cab_lat_seat",
    pad(0.36, 0.070, 0.38, (0, -0.035, 0))
    + box(0.20, 0.012, 0.22, "iron", 0.003, (0, -0.077, 0))
    + beam((0, -0.08, 0), (0, -0.36, 0), 0.052, 0.052, "steel"),
)  # origin: middle of the seat's top surface
R_PAD = 0.056
piece(
    "cab_lat_pads",
    cyl((-0.275, 0, 0), (0.275, 0, 0), 0.0125, "steel", 12)
    + (
        cyl((0.050, 0, 0), (0.262, 0, 0), R_PAD, "pad", 22)
        + lathe([(0.262, 0), (0.262, 0.040), (0.268, 0.040), (0.268, 0)], "accent", n=20)
    ).both()
    + beam((0, 0.030, 0), (0, -0.44, 0), 0.042, 0.042, "steel")
    + box(0.060, 0.075, 0.060, "iron", 0.006),
)  # origin: axis of the two knee rollers
# ---------------------------------------------------------------- seated row station. the athlete sits on the long bench facing +z, the cable comes from the low pulley between the foot plates
RTX = -0.66
RPZ = 1.06
ROW_Y = 0.44
ROW_H = 2.0
ROW_SEAT = 0.43  # tower x; z and height of the low pulley (exit point); height of the tower; height of the bench
ROW_TILT = 22.0
ROW_FOOT = V3(0.165, 0.27, 0.86)  # foot plates: tilt away from the vertical; centre of the surface
_fp = box(0.150, 0.290, 0.014, "iron", 0.004) + Piece(
    *[box(0.130, 0.012, 0.006, "rubber", 0.0015, (0, y, -0.009)) for y in np.linspace(-0.115, 0.115, 7)]
)
piece(
    "cab_row_frame",
    tower_side(ROW_H).at((RTX, 0, RPZ - 0.23), RY(180))
    + box(0.075, 0.10, 0.10, "iron", 0.006, (RTX, 0.11, RPZ - 0.23 - ZR))
    + beam((0, 0.040, -0.52), (0, 0.040, RPZ + 0.10), 0.080, 0.055)
    + beam((RTX, 0.040, RPZ), (0, 0.040, RPZ), 0.070, 0.055)
    + beam((-0.24, 0.040, -0.52), (0.24, 0.040, -0.52), 0.060, 0.050)
    + beam((-0.03, 0.040, RPZ + 0.07), (0.26, 0.040, RPZ + 0.07), 0.060, 0.050)
    + feet((-0.21, -0.52), (0.21, -0.52), (0.23, RPZ + 0.07), (0, RPZ + 0.07))
    + beam((0, 0.06, -0.38), (0, ROW_SEAT - 0.07, -0.38), 0.060)
    + beam((0, 0.06, 0.10), (0, ROW_SEAT - 0.07, 0.10), 0.060)
    + beam((0, ROW_SEAT - 0.085, -0.46), (0, ROW_SEAT - 0.085, 0.17), 0.060, 0.040)
    + pad(0.27, 0.075, 0.76, (0, ROW_SEAT - 0.0375, -0.17))
    + (
        box(0.010, 0.44, 0.090, "frame", 0.003, (0.026, 0.28, RPZ + RG * 0 + 0.01))
        + cyl((0.020, ROW_Y - RG, RPZ + 0.0), (0.036, ROW_Y - RG, RPZ + 0.0), 0.011, "steel", 12)
        + beam((0.03, 0.13, ROW_FOOT[2] + 0.10), (ROW_FOOT[0], 0.20, ROW_FOOT[2] + 0.045), 0.045, 0.040)
        + _fp.at(ROW_FOOT + V3(0, 0, 0.007), RX(ROW_TILT))
    ).both()
    + beam((0, 0.06, ROW_FOOT[2] + 0.10), (0, 0.16, ROW_FOOT[2] + 0.10), 0.060)
    + wheel((0, ROW_Y - RG, RPZ))
    + box(0.060, 0.012, 0.090, "accent", 0.003, (0, 0.505, RPZ + 0.01)),
)


# ================================================================ mechanics: where the cable runs, how far the stack rises
def leave(C, a, n, E):
    """a cable reaches a wheel (centre C) along direction a on its -n side and bends towards n. returns the point where it leaves the wheel for E and the angle it has turned"""
    v = np.asarray(E, float) - C
    Ds, Dt = v @ a, v @ n
    D = max(np.hypot(Ds, Dt), RG * 1.02)
    th = np.arctan2(Dt, Ds) + np.arcsin(RG / D)
    return C + RG * (np.sin(th) * a - np.cos(th) * n), th


def add(out, name, *pl):
    out.setdefault(name, []).extend(pl)


def run(
    a, b, F=None
):  # unit piece stretched from a to b, like line(), but its frame changes steadily with the direction (F: a frame with its y axis less than 180 degrees away from b-a; otherwise the vertical), so that a player can blend between two samples
    a, b = np.asarray(a, float), np.asarray(b, float)
    L = np.linalg.norm(b - a)
    return a, (minrot((0, 1, 0), b - a) if F is None else minrot(F[:, 1], b - a) @ F), (1, max(L, 1e-4), 1)


class Source:  # where a cable comes from: a column with its carriage, or a station
    def length(s, E):
        T, th = s.exit(E)
        return float(np.linalg.norm(np.asarray(E) - T) + RG * th)

    def aim(
        s, c, h, x=(1, 0, 0)
    ):  # rotation of a bar with its middle at c whose ring (h above it) points at the pulley; x = its long axis
        c = np.asarray(c, float)
        x = nrm(x)
        T = s.exit(c)[0]
        for _ in range(4):
            y = T - c
            y = nrm(y - (y @ x) * x)
            T = s.exit(c + y * h)[0]
        return np.stack([x, y, np.cross(x, y)], 1)

    def cable(s, out, E, side=None):  # side: axis of the pulley wheel
        T, _ = s.exit(E)
        E = np.asarray(E, float)
        u = nrm(T - E)
        x = s.side if side is None else side
        x = nrm(x - (x @ u) * u)
        add(out, "cab_snap", (E, np.stack([x, u, np.cross(x, u)], 1)))
        add(out, "cable", run(E + u * SNAP, T) if s.high else run(T, E + u * SNAP))


class Column(Source):
    """adjustable cable column: its front post stands at (x, z), it looks in the direction yaw (0 = +z, 180 = towards an athlete who faces it), pulley at height h. down: side on which the wheel lies while the cable is nearly straight"""

    def __init__(s, x, z, yaw, h, hint=(0, -1, 0)):
        s.R = RY(yaw)
        s.p = V3(x, 0, z)
        s.h = float(h)
        s.a = s.R @ V3(0, 0, 1)
        s.o = s.p + s.R @ V3(0, h, AX)
        s.high = h > 1.0
        s.hint = np.asarray(hint, float)

    def _n(s, E):
        v = np.asarray(E, float) - s.o
        q = v - (v @ s.a) * s.a
        r = np.linalg.norm(q)
        h = s.hint - (s.hint @ s.a) * s.a
        return nrm(q + h * max(0, 0.06 - r))

    def exit(s, E):
        n = s._n(E)
        return leave(s.o + s.a * HEAD[2] + n * RG, s.a, n, E)

    def nodes(s, out, E, rise):
        n = s._n(E)
        add(out, "cab_column", (s.p, s.R))
        add(out, "cab_carriage", (s.p + V3(0, s.h, 0), s.R))
        add(out, "cab_head", (s.o, np.stack([np.cross(-n, s.a), -n, s.a], 1)))
        top = tower_top(COL)
        g = lambda y, z: s.p + s.R @ V3(0, y, z)
        y = STACK_Y + rise
        add(out, "stack", (g(y, STK), s.R @ RY(90)))
        add(out, "cable", run(g(y + 0.33, STK), g(top, STK)), run(g(s.h, ZR), g(top, ZR)))
        s.cable(out, E, np.cross(-n, s.a))


class LatStation(Source):  # pulldown station: seat and knee rollers at the heights ys and yp
    def __init__(s, ys, yp):
        s.C = V3(-RG, LY, LTZ)
        s.side = V3(1, 0, 0)
        s.high = True
        s.ys = ys
        s.yp = yp

    def exit(s, E):
        return leave(s.C, V3(1, 0, 0), V3(0, -1, 0), E)

    def nodes(s, out, E, rise):
        I = np.eye(3)
        y = STACK_Y + rise
        add(out, "cab_lat_frame", (V3(0, 0, 0), I))
        add(out, "cab_lat_seat", (V3(LAT_SEAT[0], s.ys, LAT_SEAT[1]), I))
        add(out, "cab_lat_pads", (V3(0, s.yp, LAT_PAD), I))
        add(out, "stack", (V3(LTX, y, LTZ), RY(90)))
        add(out, "cable", run((LTX, y + 0.33, LTZ), (LTX, LY, LTZ)))
        s.cable(out, E)


class RowStation(Source):
    def __init__(s):
        s.C = V3(0, ROW_Y - RG, RPZ)
        s.side = V3(1, 0, 0)
        s.high = False

    def exit(s, E):
        return leave(s.C, V3(0, 1, 0), V3(0, 0, -1), E)

    def nodes(s, out, E, rise):
        z = RPZ - 0.23
        y = STACK_Y + rise
        top = tower_top(ROW_H)
        add(out, "cab_row_frame", (V3(0, 0, 0), np.eye(3)))
        add(out, "stack", (V3(RTX, y, z - STK), RY(90)))
        add(
            out,
            "cable",
            run((RTX, y + 0.33, z - STK), (RTX, top, z - STK)),
            run((RTX, 0.12, z - ZR), (RTX, top, z - ZR)),
        )
        s.cable(out, E)


# ---------------------------------------------------------------- attachments: function(o, source) -> (ring point, {node: placements})
def held_bar(name, c, R, h):
    return lambda o, src: (np.asarray(c) + R @ V3(0, h, 0), {name: [(np.asarray(c, float), R)]})


def handle(side="L", l=0.180, at=None):
    """single handle in one hand: the strap slides through the grip, so its loop keeps its length and its tip points at the pulley"""

    def f(o, src):
        H = np.asarray(o["hand" + side][1] if at is None else at(o)[0], float)
        ax = nrm(o["ax" + side] if at is None else at(o)[1])
        c = 0.069
        T = src.exit(H)[0]
        for _ in range(4):
            u = nrm(T - H)
            cs = u @ ax
            r = l * np.sqrt(l * l - c * c) / np.sqrt((l * l - c * c) * cs**2 + l * l * (1 - cs**2))
            A = H + u * r
            E = A + u * 0.024
            T = src.exit(E)[0]
        w = nrm(np.cross(ax, u))
        yy = nrm(u - (u @ ax) * ax)
        out = {
            "cab_grip": [(H, np.stack([ax, yy, np.cross(ax, yy)], 1))],
            "cab_ring": [(A + u * 0.0125, np.stack([w, u, np.cross(w, u)], 1))],
            "cab_strap": [],
        }
        for s in (1, -1):
            e = H + ax * c * s
            d = A - e
            q = nrm(d)
            out["cab_strap"].append((e, np.stack([w, q, np.cross(w, q)], 1), (1, np.linalg.norm(d) + 0.002, 1)))
        return E, out

    return f


def rope(knob=-1, l=0.255, b=0.062, k=4):
    """triceps rope in both hands. knob: side of the hand on which the ends stick out (-1 little finger, +1 thumb); l: length of a strand from the steel eye to the bend at the hand"""

    def f(o, src):
        H = [np.asarray(o["hand" + q][1], float) for q in "LR"]
        e = [nrm(-knob * o["ax" + q]) for q in "LR"]
        B = [h + x * b for h, x in zip(H, e)]
        M = (B[0] + B[1]) / 2
        hh = B[1] - B[0]
        w = np.linalg.norm(hh)
        hx = hh / max(w, 1e-9)
        t = np.sqrt(max(0.0004, l * l - w * w / 4))
        T = src.exit(M)[0]
        for _ in range(5):
            u = T - M
            u = nrm(u - (u @ hx) * hx)
            S = M + u * t
            v = nrm(T - S)
            E = S + v * ROPE_S
            T = src.exit(E)[0]
        x = hx - (hx @ v) * v
        x = nrm(x)
        out = {"cab_rope_eye": [(E, np.stack([x, v, np.cross(x, v)], 1))], "cab_rope": [], "cab_rope_end": []}
        for h, x_, q, fd in zip(H, e, B, (o["dirL"], o["dirR"])):
            z = nrm(np.cross(x_, fd))
            F = np.stack([z, x_, np.cross(z, x_)], 1)
            d = nrm(S - q)
            p0 = h + x_ * 0.034
            p2 = q + d * 0.055
            P = [(1 - a) ** 2 * p0 + 2 * a * (1 - a) * q + a * a * p2 for a in np.linspace(0, 1, k + 1)] + [
                S + v * 0.012
            ]
            for i in range(k + 1):
                g = nrm(P[i + 1] - P[i])
                out["cab_rope"].append(run(P[i] - g * 0.0025, P[i + 1] + g * 0.0025, F))
            out["cab_rope_end"].append((h, F))
        return E, out

    return f


# ankle cuff: padded band around the shin, y up the shin, z = front, ring in front. scale it with the athlete (inner radius .040 x .037)
def _cuff():
    p = lathe(
        [(-0.036, 0.0405), (-0.036, 0.047), (-0.031, 0.0505), (0.031, 0.0505), (0.036, 0.047), (0.036, 0.0405)],
        "pad",
        "y",
        26,
        50,
    ) + lathe(
        [
            (-0.013, 0.0495),
            (-0.013, 0.0512),
            (-0.011, 0.0528),
            (0.011, 0.0528),
            (0.013, 0.0512),
            (0.013, 0.0495),
            (-0.013, 0.0495),
        ],
        "accent",
        "y",
        26,
    )
    p = Piece(*[(v * [1, 1, 0.95], n, t, m) for v, n, t, m in p.p])
    return (
        p
        + box(0.026, 0.034, 0.007, "steel", 0.002, (0, 0, 0.0515))
        + tube(
            [(-0.014, 0.0, 0.053), (-0.014, 0, 0.068), (0.014, 0, 0.068), (0.014, 0, 0.053)], 0.0030, "steel", 6, 0.010
        )
    )


piece("cab_cuff", _cuff())
CUFF_H = 0.078
CUFF_EYE = 0.068


def cuff(side="L"):
    """ankle cuff on the shin; the cable hooks into its front ring"""

    def f(o, src):
        A, K = np.asarray(o["ankle" + side], float), np.asarray(o["knee" + side], float)
        y = nrm(K - A)
        G = o["foot" + side][0]
        z = G @ V3(0, 0, 1)
        z = nrm(z - (z @ y) * y)
        R = np.stack([np.cross(y, z), y, z], 1)
        k = o["k"]
        c = A + y * CUFF_H * k - z * 0.0075 * k + R[:, 0] * (0.003 * k if side == "L" else -0.003 * k)
        return c + z * CUFF_EYE * k, {"cab_cuff": [(c, R, (k, k, k))]}

    return f
