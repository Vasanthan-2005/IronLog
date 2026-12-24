# loaded walking, on the gait of the cardio demonstrations
from m_cardio import *

# shorter, quicker steps than a normal walk, tall trunk, arms long at the sides
CARRY = dict(
    WALK,
    name="carry",
    T=1.00,
    stride=1.22,
    duty=0.63,
    land=0.250,
    width=0.062,
    sway=0.018,
    roll=(2.5, 0.16),
    yaw=(-3.0, 0.0),
    lean=1.0,
    clear=0.012,
    foot=((0, -14), (0.035, -8), (0.075, -1), (0.11, 0), (0.32, 0), (0.42, 5), (0.52, 24), (0.58, 40), (0.63, 54)),
    toes=((0, -3), (0.08, 0), (0.32, 0), (0.44, 5), (0.54, 24), (0.63, 31)),
    knee=((0, 8), (0.05, 14), (0.13, 18), (0.22, 12), (0.34, 7), (0.44, 8), (0.52, 15), (0.58, 26), (0.63, 38)),
    swing_thigh=((0.72, 7), (0.81, 19), (0.89, 21), (0.955, 19)),
    swing_knee=((0.735, 58), (0.81, 48), (0.90, 16), (0.955, 8)),
    swing_ankle=((0.735, 3), (0.83, -4), (0.93, -1)),
    swing_toes=((0.72, 9), (0.86, -4)),
    turn=2.0,
)


@move(
    76,
    "Dumbbell Farmer Walk",
    thumb=(0.02, 0.27),
    cam=50,
    pitch=6,
    cyc=CARRY["T"],
    n=32,
    labels=(
        (0.0, "Tall chest, shoulders back"),
        (0.25, "Short, even steps"),
        (0.5, "Grip hard, arms long"),
        (0.75, "Short, even steps"),
    ),
)
def _(b, s):
    G = gait(b, CARRY)
    p = stride(b, CARRY, s, PATH["y"], arms=False)
    q = 2.2 * np.cos(TAU * (s - 0.5))
    a = lambda d: dict(dir=(0.150, -1, 0.03 + np.tan(np.radians(d))), flex=5, fore=(0, 0, 1), thumb=(0, 0, 1), shrug=-2)
    p["L"] = a(q)
    p["R"] = other(a(-q))
    p["gaze"] = (0, -0.02, 1)
    g = park(G["a"], s)
    return p, {"path": g["path"], "path_dash": g["path_dash"], **DB}
