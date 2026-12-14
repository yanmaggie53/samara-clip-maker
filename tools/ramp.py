import json, math, sys
# ramp.py <outdir> [vmax]: writes lut.txt (256 rows of r,g,b) and ramp.json
# (13 stops), the speed colour scale from 0 to vmax m/s. It is built in OKLCH
# so lightness climbs steadily: slow is cool ultramarine, fast is white-hot.
out = sys.argv[1]
VMAX = float(sys.argv[2]) if len(sys.argv) > 2 else 6.0
def oklab_to_srgb(L, a, b):
    l_ = L + 0.3963377774 * a + 0.2158037573 * b
    m_ = L - 0.1055613458 * a - 0.0638541728 * b
    s_ = L - 0.0894841775 * a - 1.2914855480 * b
    l, m, s = l_ ** 3, m_ ** 3, s_ ** 3
    r = 4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s
    g = -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s
    bb = -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s
    return r, g, bb
def enc(x):
    return 12.92 * x if x <= 0.0031308 else 1.055 * x ** (1 / 2.4) - 0.055
def oklch(L, C, H):
    # reduce chroma until the colour fits in sRGB
    lo, hi = 0.0, C
    for _ in range(30):
        c = (lo + hi) / 2 if _ else C
        r, g, b = oklab_to_srgb(L, c * math.cos(math.radians(H)), c * math.sin(math.radians(H)))
        if min(r, g, b) >= -1e-4 and max(r, g, b) <= 1 + 1e-4:
            if _ == 0: break
            lo = c
        else:
            hi = c
    else:
        c = lo
        r, g, b = oklab_to_srgb(L, c * math.cos(math.radians(H)), c * math.sin(math.radians(H)))
    return tuple(max(0, min(255, round(enc(max(0, min(1, x))) * 255))) for x in (r, g, b))
# stops: (position, L, C, hue)
STOPS = [(0.00, 0.46, 0.20, 266), (0.20, 0.53, 0.25, 292), (0.40, 0.60, 0.27, 328),
         (0.58, 0.67, 0.22, 20), (0.76, 0.78, 0.17, 55), (1.00, 0.97, 0.07, 95)]
def at(p):
    for (p0, L0, C0, H0), (p1, L1, C1, H1) in zip(STOPS, STOPS[1:]):
        if p <= p1:
            k = (p - p0) / (p1 - p0)
            dh = ((H1 - H0 + 180) % 360) - 180
            return L0 + (L1 - L0) * k, C0 + (C1 - C0) * k, H0 + dh * k
    return STOPS[-1][1:]
with open(out + '/lut.txt', 'w') as o:
    for i in range(256):
        o.write('%d,%d,%d\n' % oklch(*at(i / 255)))
stops = []
for i in range(13):
    p = i / 12
    stops.append('#%02x%02x%02x' % oklch(*at(p)))
json.dump({'vmax': VMAX, 'stops': stops}, open(out + '/ramp.json', 'w'))
print('ramp', stops)
