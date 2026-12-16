import sys
# photospin.py <frames.csv> <release_photo> <hidden> <dt> <p0> <p1> <h0> <step0> <step1> <out.csv>
# The seed's turn at each frame of a photos-only fall, from the photos alone.
# The big dark building comes back into view at a steady count of photos: from
# that, the turn per photo file is step0 degrees at file p0, changing in a straight
# line to step1 at file p1 (seen from above; + is clockwise). h0 is the heading at p0.
# Files that hold extra hidden frames (<hidden>, as in imagesfall.py) take longer,
# so the turn is spread evenly over sensor frames, not files. From the release to
# p0 the spin builds up from nothing; after p1 it keeps its last rate.
# Written as seen from below (the side camera looks up at the seed): the sign flips.
fcsv, r, hidden, dt, p0, p1, h0, s0, s1, out = sys.argv[1:11]
r, dt, h0, s0, s1 = float(r), float(dt), float(h0), float(s0), float(s1)
p0, p1 = int(p0), int(p1)
hid = [] if hidden == '-' else [int(h) for h in hidden.split(',')]
def frames_to(p): return (p - r) + sum(1 for h in hid if r < h < p)
k = (p1 - p0) / (frames_to(p1) - frames_to(p0))  # files per sensor frame in the spin
t0, t1 = frames_to(p0) * dt, frames_to(p1) * dt
def rate(t):  # degrees per second
    if t <= t0: return max(0.0, t) / t0 * s0 * k / dt
    if t >= t1: return s1 * k / dt
    return (s0 + (s1 - s0) * (t - t0) / (t1 - t0)) * k / dt
def heading(t):  # integrate the rate from t0, in small steps
    n = max(1, int(abs(t - t0) / 0.001))
    h, step = h0, (t - t0) / n
    for i in range(n): h += rate(t0 + (i + 0.5) * step) * step
    return h
with open(out, 'w') as o:
    for l in open(fcsv):
        c = l.split(',')
        o.write(f'{int(float(c[0]))},{-heading(float(c[1])):.2f}\n')
print(out, f'{s0 * k:+.1f} to {s1 * k:+.1f} deg per frame, {s0 * k / dt / 360:+.2f} to {s1 * k / dt / 360:+.2f} turns/s at dt {dt}')
