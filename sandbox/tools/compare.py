import json, math, sys, re
# compare.py <sandbox_dir> : photos-only vs video, per drop -> drops/compare.js
SB = sys.argv[1]
def load(name):
    s = open(f'{SB}/drops/{name}.js').read()
    return json.loads(re.search(r'window\.SAMARA_DROP = (.*);\s*$', s, re.S).group(1))
def at(F, t, k):  # linear interpolation of field k at time t; holds past the ends
    if t <= F[0][0]: return F[0][k]
    if t >= F[-1][0]: return F[-1][k]
    lo, hi = 0, len(F) - 1
    while hi - lo > 1:
        mid = (lo + hi) // 2
        if F[mid][0] <= t: lo = mid
        else: hi = mid
    a, b = F[lo], F[hi]; u = (t - a[0]) / (b[0] - a[0])
    return a[k] + (b[k] - a[k]) * u
drops = []
for key, title, pv, vv, info, photos, dtsrc in [
    ('A', 'Test 4 photos · IMG_4318', 'photos4', 'video4318', 'v4318', 'photos 10–36 (falling from 10.5 to 35.5)', 'IMG_4322 ÷ test 2: 1.925 s ÷ 35 gaps'),
    ('B', 'Test 2 photos · IMG_4322', 'photos2', 'video4322', 'v4322', 'photos 60–96 (falling from 60.5 to 95.5)', 'IMG_4318 ÷ test 4: 1.504 s ÷ 25 gaps')]:
    P, V = load(pv)['frames'], load(vv)['frames']
    I = json.load(open(f'{SB}/../../../../private/tmp/claude-367993356/s/477160497387/scratchpad/{info}/real_info.json')) if False else None
    Tp, Tv = P[-1][0], V[-1][0]
    H = V[0][3]
    tmax = max(Tp, Tv)
    ts = [tmax * i / 400 for i in range(401)]
    herr = [abs(at(P, t, 3) - at(V, t, 3)) for t in ts]
    tmin = min(Tp, Tv)
    tc = [tmin * i / 300 for i in range(301)]
    verr = [at(P, t, 4) - at(V, t, 4) for t in tc]
    vland_v = sum(r[4] for r in V if r[0] >= Tv - 0.1) / len([r for r in V if r[0] >= Tv - 0.1])
    # sideways drift in the video: x away from the release x, in metres (local scale from the height mapping)
    drift = 0.0
    for i in range(1, len(V)):
        a, b = V[i - 1], V[i]
        if b[2] - a[2] > 0.5 and a[3] - b[3] > 1e-3:
            ppm = (b[2] - a[2]) / (a[3] - b[3])
            drift = max(drift, abs(b[1] - V[0][1]) / ppm)
    m = dict(fall_photos=round(Tp, 2), fall_video=round(Tv, 2), fall_diff=round(Tp - Tv, 2), fall_diff_pct=round(100 * (Tp - Tv) / Tv, 1),
             height=round(H, 1), avg_photos=round(H / Tp, 1), avg_video=round(H / Tv, 1),
             land_photos=round(P[-1][4], 1), land_video=round(vland_v, 1), max_video=round(max(r[4] for r in V), 1),
             height_err_max=round(max(herr), 1), height_err_at=round(ts[herr.index(max(herr))], 2),
             speed_rms=round(math.sqrt(sum(e * e for e in verr) / len(verr)), 1), drift=round(drift, 1), photos=photos, dt_from=dtsrc)
    dec = lambda F, n: [[round(r[0], 3), round(r[3], 2), round(r[4], 2)] for r in F[::max(1, len(F) // n)]] + [[round(F[-1][0], 3), round(F[-1][3], 2), round(F[-1][4], 2)]]
    drops.append(dict(key=key, title=title, photos=dec(P, 120), video=dec(V, 240), m=m))
    print(key, json.dumps(m))
open(f'{SB}/drops/compare.js', 'w').write('// Photos-only vs video for each drop: [t s, height m, speed m/s] series and summary numbers.\nwindow.SAMARA_COMPARE = ' + json.dumps(drops, separators=(',', ':')) + ';\n')
