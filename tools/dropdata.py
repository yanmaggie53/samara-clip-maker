import json, os, sys
# dropdata.py <n> [<n> ...]: writes drops/drop<n>.js, the data the page draws one fall from.
# Reads tools/data/drop<n>/:
#   frames.csv  frame,t,y,h,v per video frame from release to landing (t real seconds since the
#               release, y pixels in the steadied 720 x 1280 video frame, h metres above the
#               ground or floor, v downward speed in m/s)
#   trail.json  speedtrail720's per-frame path and seed sprites (frame, x, y, v, sprite, sx, sy)
#   drop.json   name, video, surface ("ground" or "floor"), where (what the picture shows), and
#               optionally photos: the seed camera's photos for this drop, placed evenly per
#               photo file from the release {"dir", "first", "last", "release", "rotate"} and
#               either "landing" (the photo file the landing falls in: the files between span the
#               video's fall time) or, when the photos stop before the landing, "dt" (seconds per
#               photo file, taken from the drops that have both); the frame then empties one
#               photo after the last
# and tools/data/ramp.json (the speed colours, shared by every drop so they compare).
# The pictures, drops/drop<n>-trail.png, -seed.png and -room.jpg, are copied in from the
# measurement (see tools/README.md).
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ramp = json.load(open(os.path.join(root, 'tools/data/ramp.json')))
for n in sys.argv[1:]:
    src = os.path.join(root, 'tools/data/drop' + n)
    rows = {}
    for line in open(os.path.join(src, 'frames.csv')):
        c = line.strip().split(',')
        if c and c[0]:
            rows[int(float(c[0]))] = [float(x) for x in c]
    tr = json.load(open(os.path.join(src, 'trail.json')))['frames']
    meta = json.load(open(os.path.join(src, 'drop.json')))
    t0 = rows[tr[0][0]][1]
    frames = []
    for f, x, y, v, sprite, sx, sy in tr:
        _, t, _, h, vv = rows[f]
        frames.append([round(t - t0, 4), round(x, 1), round(y, 1), round(h, 3), round(vv, 3), sprite, round(sx, 1), round(sy, 1)])
    T = frames[-1][0]
    photos = []
    P = meta.get('photos')
    if P:
        dt = T / (P['landing'] - P['release']) if 'landing' in P else P['dt']  # seconds per photo file
        for i in range(P['first'], P['last'] + 1):
            photos.append({'t': round(min(T, max(0.0, (i - P['release']) * dt)), 4), 'src': f"photos/{P['dir']}/photo_{i:04d}.jpg"})
        if 'landing' not in P and photos[-1]['t'] + dt < T:
            photos.append({'t': round(photos[-1]['t'] + dt, 4), 'end': True})
    last = list(rows.values())[-1]
    data = {
        'name': meta['name'], 'video': meta['video'], 'surface': meta['surface'], 'where': meta['where'],
        'fps': 30, 'vmax': ramp['vmax'], 'ramp': ramp['stops'],
        'trail': {'src': f'drops/drop{n}-trail.png', 'x': 0, 'y': 0, 'w': 720, 'h': 1280},
        'seeds': {'src': f'drops/drop{n}-seed.png', 'cell': 64, 'cols': 10},
        'scene': {'src': f'drops/drop{n}-room.jpg', 'x': 0, 'y': 0, 'w': 720, 'h': 1280},
        'floor': last[2],
        'fields': ['t', 'x', 'y', 'height_m', 'speed_m_s', 'seed_sprite', 'seed_x', 'seed_y'],
        'frames': frames, 'photos': photos,
    }
    if P and P.get('rotate'):
        data['photoRotate'] = P['rotate']
    out = os.path.join(root, f'drops/drop{n}.js')
    with open(out, 'w') as o:
        o.write(f"// Drop {n}: {meta['video']}, one fall for the samara page (see README.md).\n")
        o.write('// Positions are pixels of the side-view video (720 x 1280, steadied); height is metres\n'
                f"// above the {meta['surface']}; speed is m/s; t is real seconds from the release.\n")
        o.write('window.SAMARA_DROP = ' + json.dumps(data, separators=(',', ':')).replace('],[', '],\n[') + ';\n')
    print(out, len(frames), 'frames,', len(photos), 'photos, fall', T, 's, from', frames[0][3], 'm, top', max(r[4] for r in frames), 'm/s')
