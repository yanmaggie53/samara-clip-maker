import json, math, sys
# imagesfall.py <video_info.json> <release_photo> <landing_photo> <dt> <out_prefix>
# A fall rebuilt from the seed camera's photos alone, plus two outside numbers:
#   the time between photos (dt) and the release height H.
# Fall time T = (landing - release) * dt. Speeds come from physics: a body released
# from rest under gravity and air drag, with the drag set so it falls H in T. If even
# drag-free fall from rest can't cover H in T, it must have been released moving: then
# drag-free fall from a release speed v0.
# The path goes straight down from the release point (the photos can't see sideways drift);
# heights are placed on the room picture with the same perspective as the video.
info = json.load(open(sys.argv[1]))
r, l, dt = float(sys.argv[2]), float(sys.argv[3]), float(sys.argv[4]); out = sys.argv[5]
G = 9.81
H = info['H_m']; T = (l - r) * dt
ya, kap, m, yf = info['ya'], info['kappa'], info['px_per_m_top'], info['y_floor']
xr = info['x_release']
def y_of_h(h):
    return ya + ((1 + kap * (yf - ya)) * math.exp(-kap * m * h) - 1) / kap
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
rows = []
for k in range(N + 1):
    t = T * k / N
    h = max(0.0, H - pos(t))
    rows.append((k, t, y_of_h(h), h, vel(t)))
with open(out + '_frames.csv', 'w') as o:
    for f, t, y, h, v in rows: o.write(f'{f},{t:.4f},{y:.1f},{h:.3f},{v:.3f}\n')
meta = dict(release_photo=r, landing_photo=l, dt=dt, fall_s=round(T, 3), H_m=H, x_release=xr, max_speed=round(rows[-1][4], 2), **model)
json.dump(meta, open(out + '_info.json', 'w'), indent=1)
print(json.dumps(meta))
