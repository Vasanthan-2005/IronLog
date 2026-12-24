# writes the focus points of still_meta.py into the app's list of muscles.  python focus_dart.py <anatomy_catalog.dart>
import json, re, sys

pts = json.load(open("../out/focus.json"))
A = sys.argv[1]
s = open(A, encoding="utf-8", newline="").read()
n = 0
g = lambda v: ", ".join(("%g" % x if "." in "%g" % x else "%g.0" % x) for x in v)
for k, (t, d) in pts.items():
    s, m = re.subn(
        r"(subKey: '%s',.*?focusTarget: \[)[^\]]+(\],\s*focusDir: \[)[^\]]+(\])" % k,
        lambda q: q[1] + g(t) + q[2] + g(d) + q[3],
        s,
        count=1,
        flags=re.S,
    )
    n += m
open(A, "w", encoding="utf-8", newline="").write(s)
print(n, "focus points")
