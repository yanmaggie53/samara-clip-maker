import json, math, sys
# imagesfall.py <video_frames.csv> <x_release> <release_photo> <landing_photo> <hidden> <dt> <out_prefix>
# A fall rebuilt from the seed camera's photos alone, plus two outside numbers:
#   the camera's time between frames (dt) and the release height H.
# Some photo files hold 2-3 frames back to back (viewers show only the first);
# <hidden> lists the extra frames by file, e.g. 18,27,31 or 82,86,88,88 (- for none).
# Frames from release to landing = photo gaps + hidden frames inside the fall,
# and the fall time T = frames * dt.
# Speeds come from physics: a body released from rest under gravity and air drag,
# with the drag set so it falls H in T. If even drag-free fall from rest can't
# cover H in T, it must have been released moving: then drag-free fall from v0.
# H is the release height measured in the video, and heights are placed on the
# room picture with the video's own height-to-pixel relation. The path goes
# straight down from the video's release point (the photos can't see sideways drift).
vcsv, xr, r, l, hidden, dt, out = sys.argv[1:8]
xr, r, l, dt = float(xr), float(r), float(l), float(dt)
hid = [] if hidden == '-' else [int(h) for h in hidden.split(',')]
G = 9.81
vid = [list(map(float, s.split(',')[:5])) for s in open(vcsv) if s[0].isdigit()]
H = vid[0][3]
hy = sorted((row[3], row[2]) for row in vid)
def y_of_h(h):
    if h <= hy[0][0]: return hy[0][1]
    if h >= hy[-1][0]: return hy[-1][1]
    for (h0, y0), (h1, y1) in zip(hy, hy[1:]):
        if h0 <= h <= h1: return y0 + (y1 - y0) * (h - h0) / (h1 - h0) if h1 > h0 else y0
def frames_to(p):
    # sensor frames from the release to the start of photo file p
    return (p - r) + sum(1 for h in hid if r < h < p)
nfr = frames_to(l)
T = nfr * dt
if H <= 0.5 * G * T * T:
    lo, hi = 0.05, 200.0
    dist = lambda vT, t: (vT * vT / G) * math.log(math.cosh(G * t / vT))
    for _ in range(200):
        mid = (lo + hi) / 2
        if dist(mid, T) > H: hi = mid
        else: lo = mid
    vT = (lo + hi) / 2
    model = dict(kind='gravity and air drag, from rest', terminal_mps=round(vT, 2))
    pos = lambda t: dist(vT, t)
    vel = lambda t: vT * math.tanh(G * t / vT)
else:
    v0 = (H - 0.5 * G * T * T) / T
    model = dict(kind='gravity, released moving', release_speed_mps=round(v0, 2))
    pos = lambda t: v0 * t + 0.5 * G * t * t
    vel = lambda t: v0 + G * t
N = int(round(T * 60))
with open(out + '_frames.csv', 'w') as o:
    for k in range(N + 1):
        t = T * k / N
        h = max(0.0, H - pos(t))
        o.write(f'{k},{t:.4f},{y_of_h(h):.1f},{h:.3f},{vel(t):.3f}\n')
meta = dict(release_photo=r, landing_photo=l, hidden_frames=hid, frames=nfr, dt=dt, fall_s=round(T, 3),
            H_m=round(H, 2), x_release=xr, y_floor=round(y_of_h(0), 1), max_speed=round(vel(T), 2), **model)
json.dump(meta, open(out + '_info.json', 'w'), indent=1)
print(json.dumps(meta))
