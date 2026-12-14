import json, sys
# pagedata.py <frames.csv> <trail.json> <ramp.json> <name> <out.js> <crop x,y,w,h> <floor_y> [photo_step_s]
# Writes the data file the page reads for one drop.
#   frames.csv  f,t,y,h,v per video frame (from the tracker and speed fit)
#   trail.json  speedtrail's per-frame path, seed sprite index and seed centre
fcsv, tjson, rjson, name, out, crop, floor = sys.argv[1:8]
step = float(sys.argv[8]) if len(sys.argv) > 8 else 0
rows = {int(float(l.split(',')[0])): list(map(float, l.split(','))) for l in open(fcsv)}
tr = json.load(open(tjson))['frames']
ramp = json.load(open(rjson))
cx, cy, cw, ch = map(int, crop.split(','))
t0 = rows[tr[0][0]][1]
frames = []
for f, x, y, v, sprite, sx, sy in tr:
    _, t, _, h, vv = rows[f]
    frames.append([round(t - t0, 4), round(x, 1), round(y, 1), round(h, 3), round(vv, 3), sprite, round(sx, 1), round(sy, 1)])
T = frames[-1][0]
photos = []
if step > 0:
    k = 0
    while k * step <= T + 1e-6:
        photos.append({'t': round(k * step, 3)})
        k += 1
base = name.lower().replace(' ', '')
data = {
    'name': name,
    'fps': 30,
    'vmax': ramp['vmax'],
    'ramp': ramp['stops'],
    'trail': {'src': f'drops/{base}-trail.png', 'x': cx, 'y': cy, 'w': cw, 'h': ch},
    'seeds': {'src': f'drops/{base}-seed.png', 'cell': 64, 'cols': 10},
    'floor': float(floor),
    'fields': ['t', 'x', 'y', 'height_m', 'speed_m_s', 'seed_sprite', 'seed_x', 'seed_y'],
    'frames': frames,
    'photos': photos,
}
with open(out, 'w') as o:
    o.write('// One drop for the samara fall page. Positions are in pixels of the side-view\n'
            '// video (1080 x 1920, steadied); height is metres above the floor; speed is m/s.\n'
            '// photos: {t: seconds into the fall, src: "photos/....jpg"}. No src draws an\n'
            '// empty frame where that photo will go; an empty list hides photos.\n')
    o.write('window.SAMARA_DROP = ')
    o.write(json.dumps(data, separators=(',', ':')).replace('],[', '],\n['))
    o.write(';\n')
print('wrote', out, len(frames), 'frames,', len(photos), 'photo slots, fall', T, 's')
