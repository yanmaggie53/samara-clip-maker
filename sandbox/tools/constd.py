# Video fall, height from the viewing angle with the seed at a constant horizontal
# distance from the phone (the seed's own size shows that distance barely changes).
# The distance and the phone height are fixed by the release height and the landing.
# Writes frame,t,y,h,v.  usage: constd.py A|B H0 out.csv  (A 12.4, B 12.0)
# Uses the camera fits, time maps and seed measurements from the work folder of the
# video checks (paths below; not in the repo).
import sys, math
sys.path.insert(0, '/private/tmp/claude-367993356/s/477160497387/scratchpad/wf2/video-speed/src')
sys.path.insert(0, '/private/tmp/claude-367993356/s/477160497387/scratchpad/wf/video-timing/src')
from common import *
from fitcam2 import SETS, fit
from cam import Cam
d, H0, out = sys.argv[1], float(sys.argv[2]), sys.argv[3]
C = DROP[d]
S = SETS[C['cam']]; f = C['f']; P = fit(S, fs=[f])[0][2]; c = Cam(f, S['yh'], S['xvp'], P)
def elev(x, y):
    r = c.ray(x, y); return math.atan2(r[1], math.hypot(r[0], r[2]))
V = load_v2(C['v2']); M = load_meas(C['meas'])
T = tmap(C['rate'], C['rel'], 900)
nl = int(C['land']); frames = [n for n in range(C['rel'], nl + 1) if n in V]
xs = [M[n]['x'] if n in M else 365.0 for n in frames]; ys = [V[n]['y'] for n in frames]
tan0 = math.tan(elev(xs[0], ys[0])); tanl = math.tan(elev(xs[-1], interp(frames, ys, C['land'])))
Dh = (H0 - 0.15) / (tan0 - tanl); hcam = H0 - Dh * tan0
hs = [hcam + Dh * math.tan(elev(x, y)) for x, y in zip(xs, ys)]
ts = [T[n] for n in frames]
with open(out, 'w') as o:
    for n, t, y, h in zip(frames, ts, ys, hs):
        v = -locfit(ts, hs, t, 0.12, 2)[1]
        o.write(f'{n},{t:.4f},{y:.1f},{max(h, 0.0):.3f},{max(v, 0.0):.3f}\n')
print(d, f'H0 {H0} distance {Dh:.2f} m, phone {hcam:.2f} m up, {len(frames)} frames, fall {ts[-1]:.3f} s')
