import csv, sys, math
# pick.py <cand.csv> <x0> <x1> <f_start> <f_end> : best falling path through candidates (Viterbi with a miss state)
path, x0, x1, fs, fe = sys.argv[1], float(sys.argv[2]), float(sys.argv[3]), int(sys.argv[4]), int(sys.argv[5])
C = {}
for r in csv.DictReader(open(path)):
    f = int(r['frame']); x = float(r['x']); y = float(r['y'])
    if not (x0 <= x <= x1) or not (fs <= f <= fe): continue
    C.setdefault(f, []).append((x, y, float(r['score']), int(r['area'])))
frames = list(range(fs, fe + 1))
# states per frame: candidates + None. Track last real position for transitions.
MISS = -60.0
best = {}  # (f, k) -> (score, prev_key, last_pos, last_f)
prev_states = [(None, 0.0, None, None)]  # key, score, pos, f
hist = []
for f in frames:
    cands = C.get(f, [])
    states = []
    for k, (x, y, s, a) in enumerate(cands):
        bs, bk = -1e18, None
        for (pk, ps, ppos, pf) in prev_states:
            if ppos is None:
                tr = 0.0
            else:
                gap = f - pf
                dx, dy = x - ppos[0], y - ppos[1]
                if dy < -8 * gap or dy > 45 * gap or abs(dx) > 18 * gap + 6: continue
                tr = -0.04 * dx * dx / gap - 0.01 * (dy - 8 * gap) ** 2 / gap
            v = ps + tr + min(s, 3000) ** 0.5 * 3
            if v > bs: bs, bk = v, pk
        if bk is not None or prev_states[0][2] is None or any(p[2] is None for p in prev_states):
            states.append(((f, k), bs, (x, y), f))
            best[(f, k)] = bk
    # miss state: carry the best previous with penalty
    pk, ps, ppos, pf = max(prev_states, key=lambda p: p[1])
    if ppos is None:
        states.append(((f, 'm'), ps, None, None)); best[(f, 'm')] = pk
    else:
        states.append(((f, 'm'), ps + MISS, ppos, pf)); best[(f, 'm')] = pk
    # prune
    states.sort(key=lambda p: -p[1])
    prev_states = states[:40]
key = max(prev_states, key=lambda p: p[1])[0]
chain = []
while key is not None:
    chain.append(key)
    key = best.get(key)
chain.reverse()
out = {}
for (f, k) in chain:
    if k != 'm': out[f] = C[f][k]
for f in frames:
    if f in out:
        x, y, s, a = out[f]
        print(f"{f},{x:.1f},{y:.1f},{s:.0f},{a}")
    else:
        print(f"{f},,,0,0")
