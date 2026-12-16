import json, math, os, sys
# photosonly.py <sandbox_dir> : the photos-only side, rotation and timing only.
# Reads tools/photos_only.json (numbers measured from the seed camera's photos alone)
# and nothing from the videos. Writes drops/photos4.js, drops/photos2.js and
# tools/data/photos{4,2}/spin_only.json + spin.csv.
#   spin (turns/s)      = flicker dash spacing (px per 1/120 s) x 120 / focal length (px) / 2 pi
#   time between photos = turn per photo / (spin x 360)
#   fall time           = photos from release to landing x time between photos
# The seed's turn per photo builds up from 0 at release to its steady value at
# spin_photo, then holds; its angle is that turn summed photo by photo.
SB = sys.argv[1]
J = json.load(open(f'{SB}/tools/photos_only.json'))
f, hz = J['focal_px'], J['flicker_hz']
for key, pv in [('A', 'photos4'), ('B', 'photos2')]:
    d = J['drops'][key]
    px = [x['px_per_cycle'] for x in d['flicker']]
    rps = sum(px) / len(px) * hz / f / (2 * math.pi)
    sc = d.get('px_scale_range', [1, 1])
    rps_lo = min(px) * sc[0] * hz / J['focal_px_range'][1] / (2 * math.pi)
    rps_hi = max(px) * sc[1] * hz / J['focal_px_range'][0] / (2 * math.pi)
    turn, rel, land, sp = d['turn_per_photo_deg'], d['release_photo'], d['landing_photo'], d['spin_photo']
    dt = turn / (rps * 360)
    # the range carries the whole-fall turn range and the local turn around the flicker photos
    tl = d.get('turn_local_deg', d['turn_range_deg'])
    dt_lo = min(d['turn_range_deg'][0], tl[0]) / (rps_hi * 360)
    dt_hi = max(d['turn_range_deg'][1], tl[1]) / (rps_lo * 360)
    n = land - rel
    fall = n * dt
    rr, lr = d.get('release_range', [rel, rel]), d.get('landing_range', [land, land])
    fall_lo, fall_hi = (lr[0] - rr[1]) * dt_lo, (lr[1] - rr[0]) * dt_hi
    alt = d.get('release_alt')
    sgn = 1 if d['direction'].startswith('clockwise') else -1   # drawn as seen from above
    def deg(p):  # turn since release at photo position p (degrees, unsigned)
        if p <= rel: return 0.0
        if p <= sp: return turn * (p - rel) ** 2 / (2 * (sp - rel))
        return turn * (sp - rel) / 2 + turn * (p - sp)
    def rate(p):  # turns per second at photo position p
        r = 0 if p <= rel else (turn * (p - rel) / (sp - rel) if p < sp else turn)
        return r / dt / 360
    frames = []
    for i in range(int(fall * 60) + 1):
        t = i / 60
        p = rel + t / dt
        frames.append([round(t, 4), round(sgn * deg(p), 1), round(deg(p) / 360, 3), round(rate(p), 3)])
    p = land
    frames.append([round(fall, 4), round(sgn * deg(p), 1), round(deg(p) / 360, 3), round(rate(p), 3)])
    photos = []
    for k in range(math.floor(rel), math.ceil(land) + 1):
        src = f"photos/{d['folder']}/photo_{k:04d}.jpg"
        tk = (k - rel) * dt
        if os.path.exists(f'{SB}/{src}') and tk <= fall + 1e-6:   # photos after the landing time are left out
            ph = dict(n=k, t=round(max(0.0, tk), 4), src=src)
            if k < rel: ph['before'] = True                       # taken just before release
            photos.append(ph)
    turns = deg(land) / 360
    def turns_for(tn, r, l):  # same spin-up model with other inputs
        return (tn * (sp - r) / 2 + tn * (l - sp)) / 360
    tr = d['turn_range_deg']
    info = dict(release_photo=rel, landing_photo=land, spin_photo=sp, photos_in_fall=round(n, 2), turn_per_photo_deg=turn,
                spin_rps=round(rps, 3), spin_rps_range=[round(rps_lo, 2), round(rps_hi, 2)],
                dt=round(dt, 4), dt_range=[round(dt_lo, 3), round(dt_hi, 3)],
                fall_s=round(fall, 3), fall_range_s=[round(fall_lo, 2), round(fall_hi, 2)],
                turns=round(turns, 2), turns_range=[round(turns_for(tr[0], rr[1], lr[0]), 2), round(turns_for(tr[1], rr[0], lr[1]), 2)],
                release_range=rr, landing_range=lr, direction=d['direction'], flicker=d['flicker'], focal_px=f,
                extra_frames=d['extra_frames'], notes={k: v for k, v in d.items() if k.endswith('_note')})
    if alt:
        info['release_alt'] = alt
        info['fall_alt_s'] = [round((land - alt[1]) * dt, 2), round((land - alt[0]) * dt, 2)]
        info['turns_alt'] = [round(turns_for(turn, alt[1], land) if alt[1] < sp else turn * (land - alt[1]) / 360, 2),
                             round(turns_for(turn, alt[0], land) if alt[0] < sp else turn * (land - alt[0]) / 360, 2)]
    os.makedirs(f'{SB}/tools/data/{pv}', exist_ok=True)
    json.dump(info, open(f'{SB}/tools/data/{pv}/spin_only.json', 'w'), indent=1)
    with open(f'{SB}/tools/data/{pv}/spin.csv', 'w') as o:
        o.write('t_s,angle_deg,turns,turns_per_s\n')
        for r in frames: o.write(','.join(map(str, r)) + '\n')
    drop = dict(name=f"Test {d['folder'][-1]} photos", mode='spin', fields=['t', 'angle_deg', 'turns', 'turns_per_s'],
                frames=frames, photos=photos, info=info)
    open(f'{SB}/drops/{pv}.js', 'w').write(
        "// One fall rebuilt from the seed camera's photos alone: rotation and timing only (see sandbox/README.md).\n"
        "// t is seconds from release on the photos' own clock (street-light flicker); angle is as seen from above.\n"
        'window.SAMARA_DROP = ' + json.dumps(drop, separators=(',', ':')) + ';\n')
    print(key, json.dumps({k: info[k] for k in ['spin_rps', 'spin_rps_range', 'dt', 'dt_range', 'fall_s', 'fall_range_s', 'turns', 'turns_range'] + (['fall_alt_s', 'turns_alt'] if alt else [])}))
