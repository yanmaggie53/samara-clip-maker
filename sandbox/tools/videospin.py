import csv, json, sys
# videospin.py <work_folder> <sandbox_dir> : the videos' own spin, for the comparison only.
# Turns since release, counted from the three-bladed outline in the slow-motion videos:
#  A (IMG_4318, released at frame 636): the outline's three-fold phase frame by frame
#    (wf/video-spin/release_spin_A.csv up to frame 698, spin_A_IMG_4318.csv after); real turn = phase / 3.
#    Made non-decreasing (a running maximum) to drop a few single-frame phase outliers.
#  B (IMG_4322, released at frame 642): the three-fold phase frame by frame up to frame 666
#    (wf/video-spin/release_spin_B.csv), then one third of a turn each time the outline shows the
#    same shape, counted by eye (wf3/video-hold/events_B_A.csv), including the one near the ground.
#    (A second per-frame log loses a third of a turn behind a bright lamp at frames 711-733.)
# The last moments before landing are not counted: they are filled in at the late spin rate
# (A about 0.17 s, B about 0.02 s), so A's total is about +-0.1 turns.
# Real time: 1/120 s per frame up to the slow-motion ramp, then the ramp table (as constd.py).
# Writes tools/data/video{4318,4322}/spin.csv (t_s, turns) up to the end of the video fall.
S, SB = sys.argv[1], sys.argv[2]
RATE = {'A': (828, {829: 3, 830: 3, 831: 3, 832: 3.5, 833: 4, 834: 4, 835: 5, 836: 5, 837: 7}),
        'B': (845, {846: 3, 847: 3, 848: 3, 849: 3.5, 850: 4, 851: 4, 852: 5, 853: 5, 854: 7.5})}
def tmap(key, rel):
    slow, ramp = RATE[key]
    def t(f):  # real seconds from release at (possibly fractional) output frame f
        T, k = 0.0, rel
        while k + 1 <= f: T += (2 if k <= slow else ramp.get(k, 8)) / 240; k += 1
        return T + (f - k) * (2 if k <= slow else ramp.get(k, 8)) / 240
    return t
def fall_s(v):
    R = [l.split(',') for l in open(f'{SB}/tools/data/video{v}/real_frames.csv')]
    return float(R[-1][1])
out = {}
# A: three-fold outline phase, two logs joined where they overlap
t = tmap('A', 636)
P = {}
for r in csv.DictReader(open(f'{S}/wf/video-spin/release_spin_A.csv')):
    if r['phase3_unwrapped_deg']: P[int(r['frame'])] = float(r['phase3_unwrapped_deg'])
Q = {int(r['frame']): float(r['phase3_deg']) for r in csv.DictReader(open(f'{S}/wf/video-spin/spin_A_IMG_4318.csv')) if r['phase3_deg']}
ov = [f for f in Q if f in P]
off = sum(P[f] - Q[f] for f in ov) / len(ov)
ph = dict(P)
for f, v in Q.items():
    if f > max(ov): ph[f] = v + off
fs = sorted(f for f in ph if f >= 634)
def at(f):
    lo = max(g for g in fs if g <= f); hi = min(g for g in fs if g >= f)
    return ph[lo] if hi == lo else ph[lo] + (ph[hi] - ph[lo]) * (f - lo) / (hi - lo)
p0 = at(636)
TA = fall_s(4318)
pts, top = [], 0.0
for f in fs:
    if f >= 636:
        top = max(top, abs(at(f) - p0) / 3 / 360)
        pts.append((t(f), top))
late = (pts[-1][1] - pts[-25][1]) / (pts[-1][0] - pts[-25][0])
pts.append((TA, pts[-1][1] + late * (TA - pts[-1][0])))
out['4318'] = pts
# B: release, the first third, the per-frame log to 707.5, then a third of a turn per repeat
t = tmap('B', 642)
E = [r for r in csv.DictReader(open(f'{S}/wf3/video-hold/events_B_A.csv')) if r['video'] == 'B']
L = {int(r['frame']): float(r['phase3_unwrapped_deg']) for r in csv.DictReader(open(f'{S}/wf/video-spin/release_spin_B.csv')) if r['phase3_unwrapped_deg']}
pts, top = [], 0.0
for f in sorted(L):
    if 642 <= f <= 666:
        top = max(top, abs(L[f] - L[642]) / 1080)
        pts.append((t(f), top))
for r in E:  # blade-down highlights logged with the per-frame phase (degrees); 642 sits at about -122
    if r['event'].startswith('blade-down'):
        pts.append((t(float(r['frame'])), (float(r['note'].split()[-1]) + 122) / 360))
n0 = 1.59  # turns at the first clean repeat, frame 707.5 (per-frame log; 1.59-1.71 by eye)
Ts = [float(r['frame'].lstrip('~')) for r in E if r['event'].startswith('T (one') or r['event'].startswith('T (near') or r['event'] == 'T']
for i, f in enumerate(Ts):
    pts.append((t(f), n0 + i / 3))
TB = fall_s(4322)
pts.append((TB, pts[-1][1] + 3.25 * (TB - pts[-1][0])))  # last ~0.17 s at the late rate
out['4322'] = sorted(pts)
for v, pts in out.items():
    with open(f'{SB}/tools/data/video{v}/spin.csv', 'w') as o:
        o.write('t_s,turns\n')
        for a, b in pts: o.write(f'{a:.4f},{b:.3f}\n')
    print(v, 'points', len(pts), 'turns at landing', round(pts[-1][1], 2), 'over', round(pts[-1][0], 3), 's')
