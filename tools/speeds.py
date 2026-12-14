import math, sys
# speeds.py <path.csv> <release_frame> <y_a> <px_per_m_a> <y_floor> <px_per_m_floor> [fps]
# Turns the tracked path (frame,t,y,score rows from viterbi.py) into height
# above the floor and speed for every frame, and prints f,t,y,h,v rows:
# t in seconds from the release frame, h in metres above the floor, v in m/s.
# The floor is nearer the lens than the release point, so pixels per metre
# grow toward the floor: give the scale at one height in the frame (y_a) and
# at the floor (y_floor), measured from something of known size in the shot.
# Speed is the slope of a straight line fitted over 11 frames.
path, f0, ya, sa, yf, sf = sys.argv[1], int(sys.argv[2]), *map(float, sys.argv[3:7])
fps = float(sys.argv[7]) if len(sys.argv) > 7 else 30.0
k = (sf - sa) / (yf - ya)
def scale(y): return sa + k * (y - ya)
def height(y): return math.log(scale(yf) / scale(y)) / k
pts = []
for line in open(path):
    f, t, y, s = line.strip().split(',')
    pts.append((int(f), float(y)))
for f, y in pts:
    win = [p for p in pts if abs(p[0] - f) <= 5]
    n = len(win)
    mf = sum(p[0] for p in win) / n
    my = sum(p[1] for p in win) / n
    slope = sum((p[0] - mf) * (p[1] - my) for p in win) / sum((p[0] - mf) ** 2 for p in win)
    print(f'{f},{(f - f0) / fps:.4f},{y:.1f},{height(y):.3f},{slope * fps / scale(y):.3f}')
