import json, sys
# sandboxdata.py <frames.csv> <trail.json> <ramp.json> <name> <out.js> <key> <room> <seeds|none> <photos: dir:first:last:release:dt:hidden|none> <info.json>
fcsv, tjson, rjson, name, out, key, room, seeds, photos, infof = sys.argv[1:11]
rows = {int(float(l.split(',')[0])): list(map(float, l.split(','))) for l in open(fcsv)}
tr = json.load(open(tjson))['frames']
ramp = json.load(open(rjson))
t0 = rows[tr[0][0]][1]
frames = []
for f, x, y, v, sprite, sx, sy in tr:
    _, t, _, h, vv = rows[f]
    frames.append([round(t - t0, 4), round(x, 1), round(y, 1), round(h, 3), round(vv, 3), sprite, round(sx, 1), round(sy, 1)])
T = frames[-1][0]
ph = []
if photos != 'none':
    # a photo file's time counts the hidden extra frames in the files before it
    d, a, b, r, dt, hidden = photos.split(':'); a, b = int(a), int(b); r, dt = float(r), float(dt)
    hid = [] if hidden == '-' else [int(h) for h in hidden.split(',')]
    for i in range(a, b + 1):
        n = (i - r) + sum(1 for h in hid if r < h < i) - sum(1 for h in hid if i <= h < r)
        ph.append({'t': round(min(T, max(0.0, n * dt)), 4), 'src': f'photos/{d}/photo_{i:04d}.jpg'})
info = json.load(open(infof))
data = {
    'name': name, 'fps': 30, 'vmax': ramp['vmax'], 'ramp': ramp['stops'],
    'trail': {'src': f'drops/{key}-trail.png', 'x': 0, 'y': 0, 'w': 720, 'h': 1280},
    'seeds': {'src': f'drops/{seeds}-seed.png' if seeds != 'none' else 'drops/none.png', 'cell': 64, 'cols': 10},
    'scene': {'src': f'drops/{room}.jpg', 'x': 0, 'y': 0, 'w': 720, 'h': 1280},
    'floor': float(info['y_floor']),
    'fields': ['t', 'x', 'y', 'height_m', 'speed_m_s', 'seed_sprite', 'seed_x', 'seed_y'],
    'frames': frames, 'photos': ph,
}
with open(out, 'w') as o:
    o.write('// One fall for the sandbox copy of the samara page (see sandbox/README.md).\n')
    o.write('// Positions are pixels of the side-view video (720 x 1280, steadied); height is\n// metres above the grass; speed is m/s; t is real seconds from the release.\n')
    o.write('window.SAMARA_DROP = ' + json.dumps(data, separators=(',', ':')).replace('],[', '],\n[') + ';\n')
print(out, len(frames), 'frames,', len(ph), 'photos, fall', T, 's')
