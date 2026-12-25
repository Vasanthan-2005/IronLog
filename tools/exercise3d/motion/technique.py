# technique audit: every movement is measured on the solved skeleton and compared with the limits that coaching guides give for it
# python technique.py            -> one line per exercise that is outside its limits
# python technique.py --md FILE  -> the whole audit as a table
import os, sys, importlib, numpy as np
from concurrent.futures import ProcessPoolExecutor
import pv
from human import *
from moves import MOVES, solve

ALL = "m_free,m_db,m_bw,m_cables,m_machines,m_cardio,m_walk,m_sport"
ang = lambda a, b: np.degrees(np.arccos(np.clip(nrm(np.asarray(a, float)) @ nrm(np.asarray(b, float)), -1, 1)))
UNIT = dict(
    el="elbow bend", kn="knee bend", hp="hip bend", th="thigh below level", se="upper arm from the trunk", fv="forearm off upright", tr="trunk off upright", bh="upper arm behind the trunk"
)

INTRO = """# Technique check of the exercise demonstrations

Every movement is measured on the finished skeleton of both athletes and compared with the range that common coaching
guides give for the exercise: start and end position, posture, how far the joints move, and where the forearms point.
Both athletes are checked; the numbers in the table are those of the male athlete. The ranges are ours. They are not a
certified standard and no substitute for a coach.

Made with `python technique.py --md ../TECHNIQUE.md` in the folder `motion`.

"""


def measure(m, b, s):
    """joint angles in degrees (0 = straight / upright). keys end with L or R; without a side: the larger one"""
    o, _ = solve(m, b, s)
    Rc = o["chest"][0]
    H = (o["hipjL"] + o["hipjR"]) / 2
    up = nrm((o["shoulderL"] + o["shoulderR"]) / 2 - H)
    r = {}
    for q in "LR":
        ua, fa = o["elbow" + q] - o["shoulder" + q], o["wrist" + q] - o["elbow" + q]
        th, sh = o["knee" + q] - o["hipj" + q], o["ankle" + q] - o["knee" + q]
        r["el" + q] = ang(ua, fa)
        r["kn" + q] = ang(th, sh)
        r["hp" + q] = ang(th, -up)
        r["th" + q] = float(np.degrees(np.arcsin(np.clip(-nrm(th)[1], -1, 1))))
        r["se" + q] = ang(ua, -up)
        v = ang(fa, (0, 1, 0))
        r["fv" + q] = min(v, 180 - v)
        r["bh" + q] = float(np.degrees(np.arcsin(np.clip(-nrm(ua) @ (Rc @ V3(0, 0, 1)), -1, 1))))
    for k in ("el", "kn", "hp", "th", "se", "fv", "bh"):
        r[k] = max(r[k + "L"], r[k + "R"])
    r["tr"] = ang(up, (0, 1, 0))
    return r


# quantity @ phase (0 = start, 1 = end, or the share of a loop) and the allowed range
SPEC = {
    # --- presses on a bench: forearms upright at the bottom, elbows 45-75 degrees from the trunk, arms straight at the top
    1: "el@0<=15 el@1=100..130 se@1=45..75 fv@1<=15",
    2: "el@0<=16 el@1=100..132 se@1=40..75 fv@1<=16",
    3: "el@0<=15 el@1=100..130 se@1=45..75 fv@1<=15",
    59: "el@0<=15 el@1=105..142 se@1=20..50 fv@1<=20",
    60: "el@0<=12 el@1=95..125 se@0=90..120 se@1=90..120",
    170: "el@0<=18 el@1=100..130 se@1=45..75 fv@1<=15",
    304: "el@0<=16 el@1=100..132 se@1=40..75 fv@1<=22",
    4: "el@0=85..125 se@0=40..70 fv@0<=15 el@1<=18",
    5: "el@0=85..128 se@0=40..75 fv@0<=18 el@1<=18",
    300: "el@0=80..125 se@0=35..70 fv@0<=15 el@1<=18",
    160: "el@0=80..110 se@0=40..70 fv@0<=12 el@1<=18",
    6: "el@0=15..35 el@1<=25 se@0=70..95",
    301: "el@0=15..35 el@1<=25 se@0=65..95",
    306: "el@0=15..40 el@1=10..35 se@0=150..185 se@1=80..100",
    10: "el@0=95..135 el@1=8..22 se@0=45..80",
    302: "el@0=95..140 el@1=8..22 se@0=40..75",
    11: "el@0=10..35 el@1=10..46 se@0=70..95 se@1=70..95",
    8: "el@0=10..35 el@1=10..35 se@0=70..100",
    303: "el@0=10..35 el@1=10..35 se@1=85..125",
    # --- push-ups and dips: arms straight at the top, upper arms not deeper than level in a dip
    15: "el@0<=12 el@1=95..140 se@1=20..65 hp@0<=15 hp@1<=12",
    70: "el@0<=12 el@1=95..140 se@1<=45 hp@0<=16 hp@1<=12",
    305: "el@0<=12 el@1=95..140 se@1=20..65 hp@0<=15 hp@1<=12",
    325: "el@0<=12 el@1=90..125 hp@0=85..130 hp@1=85..130",
    13: "el@0<=12 el@1=85..116 se@1=50..80 tr@1=22..40",
    67: "el@0<=12 el@1=85..118 se@1=65..90 tr@1<=15",
    69: "el@0<=22 el@1=80..105 se@1=65..92 tr@1<=10",
    341: "el@0<=12 el@1=85..105 se@1=40..80",
    342: "el@0=85..120 el@1<=15 se@0<=70",
    # --- squats and lunges: thighs at least level, trunk inside the usual lean
    81: "kn@0<=15 th@1<=6 kn@1=105..135 tr@1=25..48",
    82: "kn@0<=15 th@1<=6 kn@1=105..135 tr@1=8..34 se@0>=60 se@1>=60 el@1<=148",
    83: "kn@0<=15 th@1<=6 kn@1=105..135 tr@1=10..34",
    90: "kn@0<=12 th@1<=6 kn@1=95..130 tr@1=10..42",
    365: "kn@0<=18 th@1<=8 kn@1=105..135 tr@1=20..46",
    366: "kn@0=82..98 th@0<=8 tr@0<=6",
    85: "kn@0<=15 kn@1=85..115",
    84: "kn@0=4..20 kn@1=80..108 hp@1<=125",
    87: "knL@0<=25 knL@1=85..122 thL@1<=8 tr@1<=30",
    88: "knL@0.25=80..115 knR@0.25=90..130 thL@0.25<=8 tr@0.25<=18",
    364: "kn@0<=20 knL@1=80..118 knR@1=90..128 thL@1<=8 tr@1<=20",
    363: "knL@0=80..115 thL@0<=12 kn@1<=22 tr@0.5<=35",
    396: "el@0>=120 th@0.42<=8 kn@0.42=105..135 el@0.76<=15",
    # --- hinges and pulls from the floor: long arms, flat back, hips and knees straight at the top
    16: "el@0<=12 el@0.5<=12 el@1<=12 kn@0=80..110 tr@0=45..67 th@0=5..35 kn@1<=12 hp@1<=20",
    360: "el@0<=12 el@0.5<=12 el@1<=12 kn@0=70..105 tr@0=35..62 tr@1<=12",
    361: "el@0<=12 el@0.5<=12 el@1<=12 kn@0=80..115 tr@0=40..62 th@0=-3..30 kn@1<=12",
    315: "el@0<=12 el@0.5<=12 el@1<=12 kn@0=15..50 kn@1<=12 hp@1<=20",
    96: "el@0<=12 el@0.5<=12 el@1<=12 kn@1=12..32 hp@1=85..115 tr@1=60..80 kn@0<=12",
    97: "el@0<=12 el@0.5<=12 el@1<=12 kn@1=12..32 hp@1=85..115 tr@1=60..80 kn@0<=12",
    362: "kn@1=12..35 tr@1=55..85 kn@0<=15",
    369: "el@0<=15 kn@0=15..45 tr@0=50..85 hp@1<=20 kn@1<=15",
    106: "el@0<=16 el@1<=16 tr@0=45..75 kn@0=20..50 hp@1<=20 se@1=75..100",
    395: "el@0<=12 el@0.2<=12 kn@0=80..110 tr@0=45..65 kn@0.31<=30 kn@0.78=35..90 el@1=115..150 se@1>=60 kn@1<=20",
    108: "hp@1<=22 kn@1=78..105 th@1=-12..12",
    109: "hp@1<=20 kn@1=80..115",
    370: "hp@1<=22 kn@1=78..108",
    # --- rows: arms long at the start, elbows behind the trunk at the end
    17: "el@0<=16 el@1=90..125 tr@0=50..80 tr@1=45..80 bh@1>=18",
    158: "el@0<=16 el@1=90..125 tr@0=50..80 bh@1>=30",
    157: "elL@0<=15 elR@0<=15 elR@1<=15 elL@1=80..115 tr@0=65..95 bhL@1>=30",
    19: "el@0<=22 el@1=75..115 tr@0=45..78",
    310: "el@0<=32 el@1=95..130 bh@1>=30",
    311: "el@0<=15 el@1=95..130 bh@1>=20",
    314: "el@0<=12 el@1=100..146 hp@0<=16 hp@1<=10",
    27: "el@0<=15 el@1=80..115 tr@0<=30 tr@1<=15",
    178: "el@0<=15 el@1=95..130 tr@1<=15",
    313: "elL@0<=15 elL@1=90..125 bhL@1>=20",
    41: "el@0<=18 el@1=110..140 se@1=75..105",
    # --- vertical pulls
    22: "el@0<=12 el@1=115..142 se@0>=145",
    165: "el@0<=12 el@1=115..146 se@0>=150",
    24: "el@0<=12 el@1=115..142 se@0>=145",
    78: "el@0<=12 el@0.5<=12 se@0>=145",
    25: "el@0<=20 el@1=110..140 tr@0<=20 tr@1<=30",
    26: "el@0<=15 el@1=115..145 tr@0<=20 tr@1<=30",
    312: "el@0<=15 el@1=115..150 tr@0<=20 tr@1<=30",
    28: "el@0=5..25 el@1=5..25 se@0=110..155 se@1<=40",
    # --- overhead presses
    32: "el@0>=115 el@1<=12 se@1>=155 tr@0<=8 tr@1<=8 fv@1<=12",
    321: "el@0>=115 kn@0.28=25..60 el@1<=12 se@1>=155 tr@1<=8",
    33: "el@0=85..115 fv@0<=15 el@1<=15 se@1>=150",
    34: "el@0=95..130 el@1<=15 se@1>=150",
    42: "el@0=95..145 fv@0<=15 el@1<=18 se@1>=140",
    324: "el@0=100..150 fv@0<=20 el@1<=18 se@1>=140",
    320: "elL@0>=110 elL@1<=28 seL@1=100..150 tr@1<=28",
    # --- raises
    164: "el@0<=20 el@1=5..25 se@1=80..98",
    36: "elL@1=5..25 seL@1=80..98",
    37: "se@1=78..98 se@0<=25",
    38: "el@1<=20 se@1=80..110",
    322: "el@1<=26 se@1=80..105",
    40: "el@0=5..25 el@1=5..25 tr@0=60..90 se@1=80..102 fv@1=70..90",
    323: "el@0<=30 el@1<=25 se@1=78..100",
    39: "el@0<=45 el@1<=30 se@1=70..95",
    161: "el@0<=15 se@1=70..95",
    30: "el@0<=12 el@1<=12",
    159: "el@0<=12 el@1<=12",
    # --- curls: upper arms still, full range
    47: "el@0<=15 el@1=115..142 se@0<=20 se@1<=25",
    48: "el@0<=15 el@1=115..142 se@0<=20 se@1<=25",
    352: "el@0<=15 el@1=110..140 se@0<=20 se@1<=25",
    163: "el@0<=15 el@1=115..142 se@0<=20 se@1<=25",
    51: "el@0<=15 el@1=115..142 se@0<=20 se@1<=25",
    49: "el@0<=15 elL@0.25=115..142 elR@0.75=115..142 se@0.25<=25",
    50: "el@0<=15 el@1=115..142 bh@0>=30",
    52: "el@0=2..20 el@1=100..135 se@0=55..90 se@1=55..90",
    53: "elL@0<=18 elL@1=110..140",
    332: "el@0<=15 el@1=110..140",
    330: "el@0=2..20 el@1=110..140 se@0=50..85 se@1=50..85",
    54: "el@0<=16 el@1=115..142 se@0<=20 se@1<=26",
    331: "el@0<=16 el@1=115..142 se@0<=20 se@1<=26",
    # --- triceps: only the elbow moves
    162: "el@0=85..115 el@1<=15 se@0<=40 se@1<=30",
    61: "el@0=85..115 el@1<=22 se@0<=40 se@1<=30",
    340: "elL@0=85..115 elL@1<=15 seL@0<=35",
    63: "el@0=95..130 el@1<=15 se@0>=140 se@1>=140",
    64: "el@0=115..140 el@1<=18 se@0>=155 se@1>=155",
    66: "elL@0=75..105 elL@1<=12",
    343: "el@0=75..105 el@1<=12 tr@0=50..85",
    # --- forearms and grip
    71: "el@0=80..130 el@1=80..130",
    73: "el@0=80..130 el@1=80..130",
    350: "el@0=80..130 el@1=80..130",
    351: "el@0<=15 el@1<=15",
    353: "el@0<=28 se@0=70..100",
    354: "el@0=40..110 el@1=40..110",
    355: "el@0=70..125 el@1=70..125",
    356: "elL@0=70..110 elL@1=70..110",
    357: "el@0<=12",
    # --- legs on machines
    86: "kn@0=85..115 kn@1<=12",
    99: "kn@0<=12 kn@1=105..135",
    100: "kn@0<=15 kn@1=95..125",
    367: "knR@0<=15 knR@1=95..130 knL@1<=20",
    368: "kn@0=82..98 kn@1<=40 hp@0<=15 hp@1<=18",
    112: "knR@1<=25 thL@1>=30 tr@1<=45",
    371: "knL@0>=70 knL@1<=45 hpL@1<=30",
    113: "kn@0=55..100 kn@1=55..100",
    119: "kn@0=55..100 kn@1=55..100",
    120: "kn@0<=15 kn@1<=15",
    121: "kn@0=75..100 kn@1=75..100",
    122: "kn@0<=12 kn@1<=12",
    372: "kn@0<=12 kn@1<=12",
    373: "kn@0<=12 kn@1<=12",
    # --- trunk
    31: "tr@0=100..140 tr@1=38..60 hp@1<=16",
    130: "el@0<=12 el@1<=15 hp@1=85..120 kn@1<=20",
    131: "el@0<=12 el@1<=15 hp@1=95..135 kn@1=80..120",
    132: "kn@0=85..120 kn@1=85..120",
    133: "el@1=5..30 se@1=130..180 hp@1<=35",
    135: "hp@0<=14 el@0=80..100 se@0=80..100",
    136: "hp@0<=10 elL@0=80..100 seL@0=70..95",
    140: "hp@0=70..115 kn@0=60..95",
    141: "hpL@0>=100 knR@0<=25 hpR@0.5>=100 knL@0.5<=25",
    216: "kn@0=90..135 tr@1=45..75",
    380: "hp@0=80..100 hp@1>=115",
    381: "tr@1<=20 kn@0=80..115",
    382: "hp@1>=115 tr@1=85..115",
    383: "kn@0<=12 kn@1<=15 hp@1=75..100 tr@1=80..95",
    384: "el@0<=15 hpL@0>=110 knR@0<=15 hpR@0.5>=110 knL@0.5<=15 hpR@0<=20",
    385: "el@0<=45 tr@1=25..60",
    386: "el@0>=95 el@1<=15 se@1=70..100 tr@1<=20",
    387: "knR@0.25=75..105 knL@0.25<=15 hpL@0.25<=30",
    388: "tr@0=55..85 hp@0=20..55 kn@0<=10",
    # --- cardio
    145: "tr@0<=16 el@0=75..115 kn@0=10..95",
    147: "tr@0<=16 el@0=75..115 kn@0=10..95",
    232: "tr@0<=14 el@0=75..115",
    146: "tr@0<=20 kn@0<=30",
    231: "tr@0<=8 knL@0<=12",
    "treadmill_walk": "tr@0<=8 knL@0<=12",
    "hiking": "tr@0=5..25",
    76: "el@0<=12 tr@0<=8",
    148: "el@0<=26 kn@0=110..135 tr@0=20..45 kn@0.45<=15 el@0.38=80..132",
    149: "knR@0=25..40 kn@0=95..120 el@0=8..35",
    224: "knR@0=25..40 kn@0=95..120 el@0=8..35",
    151: "kn@0.25=60..100 tr@0<=25",
    152: "tr@0<=15 knR@0<=30",
    153: "tr@0<=12 kn@0<=35",
    166: "el@0.5<=20 se@0.5>=150",
    227: "el@0.25<=22 hp@0.25<=15 se@0.75>=145",
    233: "el@0.5<=28 se@0.5>=140",
    234: "knL@0=80..115 thL@0<=10",
    "swimming": "hp@0<=20 kn@0.25<=30",
    # --- sports: the ready position, the moment of the hit, the finish
    "football": "knR@0.38=60..120 knL@0.445=15..50 tr@0.445<=20 hpR@0.6>=45",
    "basketball": "knL@0=40..90 knR@0=40..90 tr@0=20..50 elR@0.17=40..110",
    "volleyball": "elL@0<=20 elR@0<=20 seL@0=55..100 seR@0=55..100 knL@0.5=50..100",
    "tennis": "kn@0=30..75 elR@0.42=10..75 kn@0.42=30..75 tr@0.42<=30",
    "badminton": "elR@0.40<=40 seR@0.40>=125 tr@0.40<=25 kn@0=20..60",
    "table_tennis": "kn@0=40..85 tr@0=20..50 elR@0.44=60..120 kn@0.44=40..85",
    "cricket": "kn@0=30..70 tr@0=25..55 knL@0.5=40..90 tr@0.5=25..60 seR@0.26<=45",
    "skating": "knL@0.05=45..90 knR@0.55=45..90 tr@0.05=35..60 knL@0.62<=30 knR@0.12<=30",
    "dancing": "kn@0=30..80 tr@0<=20 tr@0.5<=20",
    "other_sport": "kn@0=45..90 tr@0=25..50 kn@0.5=45..90 tr@0.5=25..50",
}


def rules(i):
    for q in SPEC[i].split():
        k, r = q.split("@")
        op = next(o for o in ("<=", ">=", "=") if o in r)
        s, v = r.split(op)
        lo, hi = (-999, float(v)) if op == "<=" else (float(v), 999) if op == ">=" else map(float, v.split(".."))
        yield k, float(s), lo, hi


def audit(i, g):
    b = pv.body(g)
    M = {}
    out = []
    for k, s, lo, hi in rules(i):
        if s not in M:
            M[s] = measure(MOVES[i], b, s)
        out.append((k, s, lo, hi, M[s][k], lo - 0.5 <= M[s][k] <= hi + 0.5))
    return out


def text(k, s, lo, hi, v, ok):
    side = {"L": " (left)", "R": " (right)"}.get(k[2:], "")
    r = f"up to {hi:.0f}" if lo == -999 else f"at least {lo:.0f}" if hi == 999 else f"{lo:.0f} to {hi:.0f}"
    at = "start" if s == 0 else "end" if s == 1 else f"{s*100:.0f} %"
    return f"{UNIT[k[:2]]}{side} at {at}: {v:.0f}° ({r}°)"


def _load(modules):  # every worker process needs the movements
    [importlib.import_module(x) for x in modules.split(",")]


def _audit(job):
    return audit(*job)


if __name__ == "__main__":
    md = sys.argv[sys.argv.index("--md") + 1] if "--md" in sys.argv else None
    mods = [a for a in sys.argv[1:] if a.startswith("m_") and a != md] or [ALL]
    [importlib.import_module(x) for x in mods[0].split(",")]
    ids = [int(a) if a.isdigit() else a for a in sys.argv[1:] if a.isdigit()] or sorted(MOVES, key=lambda i: (str(type(i)), i))
    miss = [i for i in ids if i not in SPEC]
    bad = 0
    rows = []
    jobs = [(i, g) for i in ids if i not in miss for g in ("male", "female")]
    if len(jobs) > 8:
        with ProcessPoolExecutor(min(6, os.cpu_count() or 1), initializer=_load, initargs=(mods[0],)) as pool:
            done = dict(zip(jobs, pool.map(_audit, jobs, chunksize=4)))
    else:
        done = {j: audit(*j) for j in jobs}
    for i in ids:
        if i in miss:
            print(i, MOVES[i].name, "| no limits given")
            continue
        for g in ("male", "female"):
            a = done[i, g]
            for q in a:
                if not q[-1]:
                    bad += 1
                    print(i, MOVES[i].name, g, "|", text(*q), flush=True)
            if g == "male":
                rows.append((i, MOVES[i].name, a))
    print(len(ids), "exercises,", sum(len(list(rules(i))) for i in ids if i in SPEC), "limits,", bad, "outside,", len(miss), "without limits")
    if md:
        with open(md, "w", encoding="utf-8", newline="\n") as f:
            f.write(INTRO + "| No. | Exercise | Measured on the finished animation (allowed range) |\n|---|---|---|\n")
            for i, n, a in rows:
                f.write(f"| {i} | {n} | {'; '.join(text(*q) for q in a)} |\n")
    sys.exit(1 if bad or miss else 0)
