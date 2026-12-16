import csv, math, sys, json
# realfall.py <pick.csv> <rel> <land> <r0> <r1> <y_a> <s_a> <y_door> <s_door> <out_prefix>
# Video frames -> real time (4x slow-mo until r0, linear ramp to normal speed at r1),
# robust smoothing of the seed's height in pixels, then a scale fitted by gravity:
# the perspective shape of the scale comes from the person (top) and the door (bottom);
# its size from fitting a falling-body-with-drag curve to the first part of the fall.
a = sys.argv
pick, rel, land, r0, r1 = a[1], int(a[2]), int(a[3]), int(a[4]), int(a[5])
ya, sa, yd, sd = map(float, a[6:10]); out = a[10]
G = 9.81
import os
FIXED = os.environ.get('FIXED') == '1'
P = {}
for l in open(pick):
    f, x, y, s, ar = l.strip().split(',')
    if x: P[int(f)] = (float(x), float(y))
def dt(f):
    if f < r0: return 1 / 120
    if f >= r1: return 1 / 30
    k = (f - r0 + 0.5) / (r1 - r0)
    return 1 / 120 + (1 / 30 - 1 / 120) * k
T = {rel: 0.0}
for f in range(rel + 1, land + 1): T[f] = T[f - 1] + dt(f - 1)
frames = list(range(rel, land + 1))
# fill gaps by linear interpolation in frame
known = [f for f in frames if f in P]
Y, X = {}, {}
for f in frames:
    if f in P: X[f], Y[f] = P[f]; continue
    b = max([k for k in known if k < f], default=None); n = min([k for k in known if k > f], default=None)
    if b is None: X[f], Y[f] = P[n]
    elif n is None: X[f], Y[f] = P[b]
    else:
        u = (f - b) / (n - b); X[f] = P[b][0] + (P[n][0] - P[b][0]) * u; Y[f] = P[b][1] + (P[n][1] - P[b][1]) * u
Y[land] = max(Y[land], Y[land - 1])
# outliers: more than 8 px from the running median of 9 frames -> refilled from neighbours
med = {}
for f in frames:
    w = sorted(Y[g] for g in frames if abs(g - f) <= 4)
    med[f] = w[len(w) // 2]
bad = [f for f in frames if abs(Y[f] - med[f]) > 8 and rel < f < land - 3]
good = [f for f in frames if f not in bad]
for f in bad:
    b = max(g for g in good if g < f); n = min(g for g in good if g > f); u = (f - b) / (n - b)
    Y[f] = Y[b] + (Y[n] - Y[b]) * u
# before TRUST the detector saw only part of the seed in the hand: extend the first trusted second back
trust = int(os.environ.get('TRUST', rel))
if trust > rel:
    seg = [f for f in frames if trust <= f <= trust + 12]
    n = len(seg); mf = sum(seg) / n; my = sum(Y[f] for f in seg) / n
    sl = sum((f - mf) * (Y[f] - my) for f in seg) / sum((f - mf) ** 2 for f in seg)
    for f in frames:
        if f < trust: Y[f] = my + sl * (f - mf)
print('outliers refilled:', bad, file=sys.stderr)
# robust local quadratic fit in real time
def fitq(ts, ys, ws):
    # weighted least squares y = c0 + c1 t + c2 t^2
    S = [[0.0] * 3 for _ in range(3)]; b = [0.0] * 3
    for t, y, w in zip(ts, ys, ws):
        v = [1, t, t * t]
        for i in range(3):
            b[i] += w * v[i] * y
            for j in range(3): S[i][j] += w * v[i] * v[j]
    # solve 3x3
    import copy
    M = [row[:] + [bb] for row, bb in zip(S, b)]
    for i in range(3):
        p = max(range(i, 3), key=lambda r: abs(M[r][i])); M[i], M[p] = M[p], M[i]
        if abs(M[i][i]) < 1e-12: return None
        for r in range(3):
            if r != i:
                k = M[r][i] / M[i][i]
                for c in range(i, 4): M[r][c] -= k * M[i][c]
    return [M[i][3] / M[i][i] for i in range(3)]
YS, VS = {}, {}
for f in frames:
    t0 = T[f]
    win = [g for g in frames if abs(T[g] - t0) <= 0.07]
    while len(win) < 7:
        lo, hi = min(win), max(win)
        if lo > rel: win.append(lo - 1)
        if hi < land: win.append(hi + 1)
        if lo == rel and hi == land: break
    ts = [T[g] - t0 for g in win]; ys = [Y[g] for g in win]; ws = [1.0] * len(win)
    for it in range(4):
        c = fitq(ts, ys, ws)
        res = [abs(y - (c[0] + c[1] * t + c[2] * t * t)) for t, y in zip(ts, ys)]
        sc = max(3.0, sorted(res)[len(res) // 2] * 2.5)
        ws = [(1 - (r / (2.5 * sc)) ** 2) ** 2 if r < 2.5 * sc else 0.0 for r in res]
    YS[f], VS[f] = c[0], c[1]
YS[rel] = min(YS[rel], YS[rel + 1]); YS[land] = max(YS[land], Y[land])
# scale shape: s(y) = s0 * (1 + kap (y - ya)); kap from person/door
kap = (sd - sa) / (sa * (yd - ya))
yf = Y[land]
def h0(y):  # height in metres if s0 = 1 px/m
    return math.log((1 + kap * (yf - ya)) / (1 + kap * (y - ya))) / kap
def s0rel(y): return 1 + kap * (y - ya)
# gravity fit: drop d(t) = h0(y_rel) - h0(y(t)) = m * (vT^2/g) ln cosh(g (t - tau) / vT)
H0 = h0(YS[rel])
best = None
fitF = [f for f in frames if T[f] <= T[land] * 0.999]
for vT10 in range(20, 400, 2):
    vT = vT10 / 10
    for tau1000 in range(-400, 201, 5):
        tau = tau1000 / 1000
        mod = [(vT * vT / G) * math.log(math.cosh(G * max(0, T[f] - tau) / vT)) for f in fitF]
        dat = [H0 - h0(YS[f]) for f in fitF]
        num = sum(p * q for p, q in zip(mod, dat)); den = sum(p * p for p in mod)
        if den <= 0: continue
        mm = num / den  # dat (unit-scale metres = px-ish) = m * model metres
        if FIXED: mm = sa
        err = sum((q - mm * p) ** 2 for p, q in zip(mod, dat))
        if best is None or err < best[0]: best = (err, vT, tau, mm)
err, vT, tau, m = best  # m: px per metre at y_a (seed plane), gravity-calibrated
rms_px = math.sqrt(err / len(fitF))
H = H0 / m
rows = []
for f in frames:
    h = h0(YS[f]) / m
    v = VS[f] / (m * s0rel(YS[f]))  # px/s -> m/s with local scale
    rows.append((f, T[f], YS[f], h, v, X[f]))
with open(out + '_frames.csv', 'w') as o:
    for f, t, y, h, v, x in rows: o.write(f'{f},{t:.4f},{y:.1f},{h:.3f},{v:.3f}\n')
info = dict(release_frame=rel, landing_frame=land, fall_s=round(T[land], 3), H_m=round(H, 2), px_per_m_top=round(m, 1),
            px_per_m_top_from_person=sa, drag_fit_terminal_mps=vT, drag_fit_release_offset_s=tau, fit_rms_px=round(rms_px, 1),
            max_speed=round(max(r[4] for r in rows), 2), mean_speed=round(H / T[land], 2), y_release=round(YS[rel], 1), y_floor=round(yf, 1),
            x_release=round(X[rel], 1), kappa=kap, ya=ya)
json.dump(info, open(out + '_info.json', 'w'), indent=1)
print(json.dumps(info))
