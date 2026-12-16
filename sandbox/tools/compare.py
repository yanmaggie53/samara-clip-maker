import json, math, sys, re
# compare.py <sandbox_dir> : photos-only vs video, per drop -> drops/compare.js
SB = sys.argv[1]
import os
TIMING = os.environ.get('TIMING', 'own')  # how the time between frames was set (rebuild.sh)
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
# Spin seen in the videos (turns per second, start to end), measured from the
# three-bladed outline frame by frame; not part of the page data.
VIDEO_SPIN = {'A': (1.8, 1.8), 'B': (3.0, 3.3)}
def spin_rate(pv, F):  # photos: turns per second over the steady part, from the drawn angles
    ang = {int(l.split(',')[0]): float(l.split(',')[1]) for l in open(f'{SB}/tools/data/{pv}/spin.csv')}
    T = F[-1][0]
    def a(t):  # the frames csv has 60 frames a second, numbered from 0
        k = min(ang, key=lambda f: abs(f / 60 - t))
        return ang[k], k / 60
    a0, t0 = a(0.45 * T); a1, t1 = a(0.6 * T); a2, t2 = a(0.95 * T)
    return abs(a1 - a0) / (t1 - t0) / 360, abs(a2 - a1) / (t2 - t1) / 360
for key, title, pv, vv in [('A', 'Test 4 photos · IMG_4318', 'photos4', 'video4318'), ('B', 'Test 2 photos · IMG_4322', 'photos2', 'video4322')]:
    P, V = load(pv)['frames'], load(vv)['frames']
    I = json.load(open(f'{SB}/tools/data/{pv}/real_info.json'))
    X = I.get('extra_frames', I['hidden_frames'])
    photos = (f"photos {int(I['release_photo'] + 0.5)}–{int(I['landing_photo'] + 0.5)}: {I['frames']:g} "
              + (f"frames ({len(X)} hidden in files {', '.join(map(str, sorted(set(X))))})" if I.get('extra_frames_take_time', True) else
                 f"photo intervals (files {', '.join(map(str, sorted(set(X))))} hold {len(X)} extra frames, taken a fraction of an interval later, so not counted as time)"))
    sp = spin_rate(pv, P)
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
    # (pixels per metre from 10-frame spans, so the near-still first frames don't blow it up)
    drift = 0.0
    for i in range(5, len(V) - 5):
        a, b = V[i - 5], V[i + 5]
        if a[3] - b[3] > 0.2:
            ppm = (b[2] - a[2]) / (a[3] - b[3])
            drift = max(drift, abs(V[i][1] - V[0][1]) / ppm)
    m = dict(fall_photos=round(Tp, 2), fall_video=round(Tv, 2), fall_diff=round(Tp - Tv, 2), fall_diff_pct=round(100 * (Tp - Tv) / Tv, 1),
             height=round(H, 1), avg_photos=round(H / Tp, 1), avg_video=round(H / Tv, 1),
             land_photos=round(P[-1][4], 1), land_video=round(vland_v, 1), max_video=round(max(r[4] for r in V), 1),
             height_err_max=round(max(herr), 1), height_err_at=round(ts[herr.index(max(herr))], 2),
             speed_rms=round(math.sqrt(sum(e * e for e in verr) / len(verr)), 1), drift=round(drift, 1), photos=photos, dt=I['dt'], frames=I['frames'],
             spin_photos=[round(x, 1) for x in sp], spin_video=list(VIDEO_SPIN[key]),
             timing=TIMING, dt_note=(f"{I['dt']:.3f} s, so that its {I['frames']:g} {'frames' if I.get('extra_frames_take_time', True) else 'photo intervals'} span this drop's video fall time" if TIMING == 'own'
                      else f"{I['dt']:.3f} s, one value for both drops, fitted to both videos' fall times"))
    dec = lambda F, n: [[round(r[0], 3), round(r[3], 2), round(r[4], 2)] for r in F[::max(1, len(F) // n)]] + [[round(F[-1][0], 3), round(F[-1][3], 2), round(F[-1][4], 2)]]
    drops.append(dict(key=key, title=title, photos=dec(P, 120), video=dec(V, 240), m=m))
    print(key, json.dumps(m))
open(f'{SB}/drops/compare.js', 'w').write('// Photos-only vs video for each drop: [t s, height m, speed m/s] series and summary numbers.\nwindow.SAMARA_COMPARE = ' + json.dumps(drops, separators=(',', ':')) + ';\n')
