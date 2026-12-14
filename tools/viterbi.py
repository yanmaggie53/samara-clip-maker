import sys
# viterbi.py <kymo.csv> <f0> <r0> <f1> <r1> <maxstep>
# Best downward path through the kymograph from (f0,r0) to (f1,r1): each
# frame the object moves 0..maxstep rows down. Static edges are removed by
# subtracting each row's typical change, so the path follows what moves.
path = sys.argv[1]
f0, r0, f1, r1, ms = map(int, sys.argv[2:7])
K = [list(map(int, l.split(","))) for l in open(path)]
H = len(K[0])
med = []
for r in range(H):
    col = sorted(abs(K[f][r]) for f in range(len(K)))
    med.append(col[len(col) // 2])
S = [[max(abs(K[f][r]) - med[r], 0) for r in range(H)] for f in range(len(K))]
NEG = -10**9
score = {r0: S[f0][r0]}
back = []
for f in range(f0 + 1, f1 + 1):
    new, bk = {}, {}
    for r in range(H):
        best, arg = NEG, None
        for d in range(0, ms + 1):
            p = r - d
            if p in score and score[p] > best:
                best, arg = score[p], p
        if arg is not None:
            new[r] = best + S[f][r]
            bk[r] = arg
    score = new
    back.append(bk)
r = r1
rows = [r]
for bk in reversed(back):
    r = bk[r]
    rows.append(r)
rows.reverse()
for i, r in enumerate(rows):
    f = f0 + i
    # sub-row centre from neighbouring strengths
    w = [(rr, S[f][rr]) for rr in range(max(r - 2, 0), min(r + 3, H)) if S[f][rr] > 0]
    c = sum(a * b for a, b in w) / sum(b for a, b in w) if w else r
    print(f"{f},{f/30:.4f},{c*4+2:.1f},{S[f][r]}")
