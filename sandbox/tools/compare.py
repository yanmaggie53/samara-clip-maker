import json, math, re, sys
# compare.py <sandbox_dir> : the photos-only fall against the video, per drop -> drops/compare.js
# Photos only: tools/data/photos{4,2}/spin_only.json and spin.csv (photosonly.py), path.json and
# drops/photospath{4,2}.js (photospath.py); nothing from the videos.
# Video: tools/data/video{4318,4322}/spin.csv (videospin.py) and the video falls in drops/video*.js.
SB = sys.argv[1]
def load(name):
    s = open(f'{SB}/drops/{name}.js').read()
    return json.loads(re.search(r'window\.SAMARA_DROP = (.*);\s*$', s, re.S).group(1))
def at(S, t, k=1):  # linear interpolation; holds past the ends
    if t <= S[0][0]: return S[0][k]
    if t >= S[-1][0]: return S[-1][k]
    lo, hi = 0, len(S) - 1
    while hi - lo > 1:
        mid = (lo + hi) // 2
        if S[mid][0] <= t: lo = mid
        else: hi = mid
    a, b = S[lo], S[hi]
    return a[k] + (b[k] - a[k]) * (t - a[0]) / (b[0] - a[0])
def rate(S, a, b): return (at(S, b) - at(S, a)) / (b - a)
drops = []
# Phone's horizontal distance to the fall line and its height (m), from constd.py's camera fit (video only):
# used to turn the video's sideways pixels into metres.
CAM = {'video4318': (7.77, 1.21), 'video4322': (8.40, 1.04)}
for key, title, pv, vv, other in [('A', 'Test 4 photos · IMG_4318', 'photos4', 'video4318', 'B'),
                                  ('B', 'Test 2 photos · IMG_4322', 'photos2', 'video4322', 'A')]:
    I = json.load(open(f'{SB}/tools/data/{pv}/spin_only.json'))
    P = [list(map(float, l.split(','))) for l in open(f'{SB}/tools/data/{pv}/spin.csv').readlines()[1:]]
    Pf = load('photospath' + pv[-1])['frames']                # t, x, y, height, speed, ...
    Ip = json.load(open(f'{SB}/tools/data/{pv}/path.json'))
    P = [[r[0], r[2], r[3], at(Pf, r[0], 3), at(Pf, r[0], 4)] for r in P]   # t, turns, turns/s, height, speed
    Vs = [list(map(float, l.split(','))) for l in open(f'{SB}/tools/data/{vv}/spin.csv').readlines()[1:]]
    V = load(vv)['frames']                                    # t, x, y, height, speed, ...
    Tp, Tv = P[-1][0], V[-1][0]
    # Real time per video frame is 1/120 s until the slow-motion ramp near the landing; in the ramp the
    # frame timing is less certain (both videos' spin seems to drop there), so spin rates stop at its start.
    R = [list(map(float, l.split(','))) for l in open(f'{SB}/tools/data/{vv}/real_frames.csv')]
    ramp = next(R[i][1] for i in range(len(R) - 1) if R[i + 1][1] - R[i][1] > 1 / 120 + 1e-4)
    # the video's spin rate over time, from its turn count (0.3 s windows), up to the ramp
    Vr = []
    for i in range(int(Tv / 0.02) + 1):
        t = i * 0.02
        a, b = max(0, t - 0.15), min(ramp, t + 0.15)
        Vr.append([round(t, 3), round(at(Vs, t), 3), round(rate(Vs, a, b), 3) if t <= ramp else None, at(V, t, 3), at(V, t, 4)])
    Vr.append([round(Tv, 3), round(at(Vs, Tv), 3), None, at(V, Tv, 3), at(V, Tv, 4)])
    half = ramp / 2
    spin_video = [rate(Vs, 0.2, half), rate(Vs, half, ramp)]
    fl = I['flicker']
    fr = [(int(re.match(r'\d+', x['photo']).group()) - I['release_photo']) / I['photos_in_fall'] for x in fl]
    w0, w1 = min(fr) * Tv, max(fr) * Tv
    if w1 - w0 < 0.2: w0, w1 = (w0 + w1) / 2 - 0.1, (w0 + w1) / 2 + 0.1
    w1 = min(w1, ramp)
    if w1 - w0 < 0.2: w0 = w1 - 0.2
    w0 = max(0, w0)
    match_video = rate(Vs, w0, w1)
    # what the video shows that the photos can't: sideways drift, from the trail's x with the local
    # pixels-per-metre of the smooth y -> height mapping (+-15 frames), made horizontal
    Dh, hc = CAM[vv]
    drift = 0.0
    for i in range(min(len(V), len(R))):
        a, b = max(0, i - 15), min(len(R) - 1, i + 15)
        if R[a][3] - R[b][3] > 0.05:
            ppm = (R[b][2] - R[a][2]) / (R[a][3] - R[b][3]) / math.cos(math.atan((V[i][3] - hc) / Dh))
            drift = max(drift, abs(V[i][1] - V[0][1]) / ppm)
    m = dict(spin_photos=I['spin_rps'], spin_photos_range=I['spin_rps_range'],
             spin_video=[round(x, 2) for x in spin_video], spin_video_match=round(match_video, 2), match_window=[round(w0, 2), round(w1, 2)], ramp=round(ramp, 2),
             spin_gap=round(round(I['spin_rps'], 2) - round(match_video, 2), 2), spin_gap_pct=round(100 * (I['spin_rps'] - match_video) / match_video),
             turns_photos=I['turns'], turns_photos_range=I['turns_range'], turns_video=round(at(Vs, Tv), 2),
             turns_gap=round(round(I['turns'], 1) - round(at(Vs, Tv), 1), 1),
             fall_photos=round(Tp, 2), fall_photos_range=I['fall_range_s'], fall_video=round(Tv, 2),
             fall_gap=round(round(Tp, 2) - round(Tv, 2), 2), fall_gap_pct=round(100 * (Tp - Tv) / Tv),
             fall_alt=I.get('fall_alt_s'), turns_alt=I.get('turns_alt'), release_alt=I.get('release_alt'),
             release_range=I['release_range'], landing_range=I['landing_range'],
             dt=I['dt'], dt_range=I['dt_range'], turn_per_photo=I['turn_per_photo_deg'],
             direction=I['direction'], other=other,
             video_top_speed=round(max(r[4] for r in V), 1), video_height=round(V[0][3], 1), video_drift=round(drift, 1),
             video_mean_speed=round(V[0][3] / Tv, 1),
             height_photos=Ip['release_m'], height_photos_range=Ip['release_range_m'], height_photos_outer=Ip['release_outer_m'],
             height_gap=round(round(Ip['release_m'], 1) - round(V[0][3], 1), 1),
             top_photos=Ip['top_mps'], top_photos_range=Ip['top_range_mps'], top_photos_outer=Ip['top_outer_mps'],
             top_gap=round(round(Ip['top_mps'], 1) - round(max(r[4] for r in V), 1), 1),
             top_gap_pct=round(100 * (Ip['top_mps'] - max(r[4] for r in V)) / max(r[4] for r in V)),
             mean_photos=Ip['mean_mps'], mean_photos_range=Ip['mean_range_mps'],
             wall_m=Ip['wall_m'], wall_change_m=Ip['wall_change_m'], wall_span=Ip['wall_span'],
             release_photo=I['release_photo'], landing_photo=I['landing_photo'], photos_in_fall=I['photos_in_fall'],
             flicker='; '.join(f"photo {x['photo']} ({x['light']}, {x['px_per_cycle']:g} px)" for x in fl), flicker_photos=sorted({int(re.match(r'\d+', x['photo']).group()) for x in fl}),
             focal_px=I['focal_px'], notes=I['notes'])
    rd = lambda r: [round(r[0], 3), round(r[1], 3), None if r[2] is None else round(r[2], 3), round(max(0.0, r[3]), 3), round(r[4], 3)]
    dec = lambda S, n: [rd(r) for r in S[::max(1, len(S) // n)]] + [rd(S[-1])]
    drops.append(dict(key=key, title=title, photos=dec(P, 160), video=dec(Vr, 160), m=m))
    print(key, json.dumps({k: v for k, v in m.items() if k != 'notes'}))
open(f'{SB}/drops/compare.js', 'w').write(
    '// Photos-only fall vs the video, per drop: [t s, turns since release, turns/s, height m, speed m/s] series and summary numbers.\n'
    'window.SAMARA_COMPARE = ' + json.dumps(drops, separators=(',', ':')) + ';\n')
