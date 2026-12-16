import json, math, os, re, sys
# photospath.py <sandbox_dir> : the photos-only fall drawn the way the site draws the video's.
# Reads tools/photos_only.json and the photos-only spin (tools/data/photos{4,2}/spin.csv,
# spin_only.json and drops/photos{4,2}.js from photosonly.py) and nothing from the videos.
# Writes, per drop:
#   tools/data/photos{4,2}/path.csv   t,x_px,y_px,speed_m_s,angle_deg for photostrail.swift
#   tools/data/photos{4,2}/path.json  the height, speed and path numbers with their ranges
#   drops/photospath{4,2}.js          the site's fall data (trail and seed pictures come from photostrail)
# What each part rests on:
#   turn     the photos' own angle (photosonly.py), as on the spin page
#   time     the photos' own clock (street-light flicker), release to landing
#   height   the release height from the crosswalk in the balcony photos; landing at 0
#   speed    not seen in any photo: gravity plus air drag growing with speed squared, from rest at
#            release, with the one drag setting that falls the release height in the fall time
#   path     straight down: the photos can't measure movement along the wall, and measure the distance
#            to it only over part of the fall (no change detected there)
# The photos are stored upside down; the page turns them upright (photoRotate).
G = 9.81
UW, UH = 720, 1280            # the picture the site draws in; this display scale is our own
X0, Y0, YF = 360.0, 80.0, 1200.0   # path column, release and ground rows
HZ = 120                       # frames a second in the drawn fall
VMAX = float(os.environ.get('VMAX', '10'))   # top of the colour scale, as photostrail.swift uses it
SB = sys.argv[1]
J = json.load(open(f'{SB}/tools/photos_only.json'))
Hm = J['height']['release_m']


def fallen(vt, t):  # metres fallen after t s, from rest, quadratic drag with steady speed vt
    return vt * vt / G * math.log(math.cosh(G * t / vt))


def steady_speed(H, T):  # the steady speed that falls H in T
    if H >= 0.5 * G * T * T:
        raise ValueError(f'{H} m in {T} s is faster than free fall: the height and fall time disagree')
    lo, hi = 1e-3, 1e4
    for _ in range(200):
        m = (lo + hi) / 2
        lo, hi = (m, hi) if fallen(m, T) < H else (lo, m)
    vt = (lo + hi) / 2
    assert abs(fallen(vt, T) - H) < 1e-3, (H, T, vt)
    return vt


def speed_at(vt, T):  # speed reached at landing
    return vt * math.tanh(G * T / vt)


def load_js(path):
    s = open(path).read()
    return json.loads(re.search(r'window\.SAMARA_DROP = (.*);\s*$', s, re.S).group(1))


for key, pv in [('A', 'photos4'), ('B', 'photos2')]:
    d = J['drops'][key]
    I = json.load(open(f'{SB}/tools/data/{pv}/spin_only.json'))
    S = [list(map(float, l.split(','))) for l in open(f'{SB}/tools/data/{pv}/spin.csv').readlines()[1:]]
    spin = load_js(f'{SB}/drops/{pv}.js')
    T = I['fall_s']
    vt = steady_speed(Hm, T)
    # ranges: release height (8-12 m, outer 6.5-15) against the fall time's range; the top speed
    # rises with the height and falls with the time, so the corners bound it
    Tr = I['fall_range_s']
    top = lambda H, t: speed_at(steady_speed(H, t), t)
    rng = lambda Hs: [min(top(h, t) for h in Hs for t in Tr), max(top(h, t) for h in Hs for t in Tr)]
    top_r, top_outer = rng(J['height']['release_range_m']), rng(J['height']['release_outer_m'])

    def angle(t):  # the photos' angle (deg, as seen from above) at time t
        if t <= S[0][0]: return S[0][1]
        if t >= S[-1][0]: return S[-1][1]
        i = 1
        while S[i][0] < t: i += 1
        a, b = S[i - 1], S[i]
        return a[1] + (b[1] - a[1]) * (t - a[0]) / (b[0] - a[0])

    k = (YF - Y0) / Hm  # px per metre
    n = int(T * HZ)
    ts = [i / HZ for i in range(n + 1)] + ([T] if n / HZ < T - 1e-9 else [])
    rows, csv = [], ['t,x_px,y_px,speed_m_s,angle_deg']
    for i, t in enumerate(ts):
        h = max(0.0, Hm - fallen(vt, t))
        v = vt * math.tanh(G * t / vt)
        y = round(Y0 + (Hm - h) * k, 2)   # the same y in both files, so the seed sits on its own stamp
        rows.append([round(t, 4), X0, y, round(h, 3), round(v, 3), i, X0, y])
        csv.append(f'{t:.4f},{X0:.1f},{y:.2f},{v:.4f},{angle(t):.2f}')
    os.makedirs(f'{SB}/tools/data/{pv}', exist_ok=True)
    open(f'{SB}/tools/data/{pv}/path.csv', 'w').write('\n'.join(csv) + '\n')

    photos = []
    for p in spin['photos']:
        ph = dict(t=p['t'], src=p['src'])
        if p.get('before'):
            ph['alt'] = "The seed camera's photo just before release"
        photos.append(ph)

    folder = d['folder'].replace('test', 'Test ')
    said = (f"{folder} photos, the fall rebuilt from the seed camera's own photos. It turned "
            f"{I['turns']:.1f} times and fell for about {T:.1f} s by the photos' own clock, from about {Hm:.0f} m. "
            f"Its speed and its height during the fall are not in the photos: worked out from that height and time, "
            f"it reached about {speed_at(vt, T):.1f} m/s. The photos can't measure movement along the wall, and measure the distance to it only over part of the fall, so the path is drawn straight down.")
    graph = (f"Speed over time, worked out from the photos' release height and fall time: it reaches about "
             f"{speed_at(vt, T):.1f} m/s within about a second and stays near it until it lands at {T:.1f} s.")
    drop = dict(name=f'{folder} photos', mode='path', fps=HZ, vmax=VMAX, photoRotate=180,
                ramp=json.load(open(f'{SB}/tools/data/ramp.json'))['stops'],
                trail=dict(src=f'drops/photospath{pv[-1]}-trail.png', x=0, y=0, w=UW, h=UH),
                seeds=dict(src=f'drops/photospath{pv[-1]}-seed.png', cell=64, cols=10),
                floor=YF, said=said, graphSaid=graph,
                fields=['t', 'x', 'y', 'height_m', 'speed_m_s', 'seed_sprite', 'seed_x', 'seed_y'],
                frames=rows, photos=photos)
    with open(f'{SB}/drops/photospath{pv[-1]}.js', 'w') as o:
        o.write("// One fall rebuilt from the seed camera's photos alone, drawn the way the site draws a video's (see sandbox/README.md).\n"
                "// t is seconds from release on the photos' own clock; height is metres above the ground from the release height\n"
                "// in the photos, and it and the speed during the fall are worked out from that height and the fall time (they\n"
                "// are not in the photos); the path is straight down (the photos can't measure movement along the wall, and\n"
                "// measure the distance to it only over part of the fall).\n"
                "// Positions are pixels of our own 720 x 1280 drawing. The photos are stored upside down (photoRotate).\n")
        o.write('window.SAMARA_DROP = ' + json.dumps(drop, separators=(',', ':')).replace('],[', '],\n[') + ';\n')
    info = dict(release_m=Hm, release_range_m=J['height']['release_range_m'], release_outer_m=J['height']['release_outer_m'],
                fall_s=T, fall_range_s=Tr, steady_mps=round(vt, 2), top_mps=float(f'{speed_at(vt, T):.1f}'),  # as the page shows it
                top_range_mps=[round(x, 1) for x in top_r], top_outer_mps=[round(x, 1) for x in top_outer],
                mean_mps=round(Hm / T, 2),
                mean_range_mps=[round(min(h / t for h in J['height']['release_range_m'] for t in Tr), 1),
                                round(max(h / t for h in J['height']['release_range_m'] for t in Tr), 1)],
                wall_m=J['path']['wall_m'][key], wall_change_m=J['path']['change_m'][key], wall_span=J['path']['span'][key],
                drawn=J['path']['drawn'])
    json.dump(info, open(f'{SB}/tools/data/{pv}/path.json', 'w'), indent=1)
    print(key, json.dumps(info))
