import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// photostrail <frames.csv> <lut.txt> <outPrefix>
// The trail picture and seed shapes for a fall rebuilt from the seed camera's
// photos alone. Reads no video: it is speedtrail720.swift's drawing (path line,
// a seed stamped every frame and coloured by its speed, two glows, on black,
// as the page uses it with BG=0 EDGE=0) with the seed drawn, three-bladed,
// turned to the photos' angle instead of cut out of a video frame.
// frames.csv: t,x_px,y_px,speed_m_s,angle_deg (one row per frame, header line).
// Writes <prefix>-trail.png (UW x UH) and <prefix>-seed.png (64 px cells, 10 a row).
// Settings, from the environment: UW, UH (720 x 1280), VMAX (10), G1 (0.9), G2 (0.7),
// LW (2.2, path line width), SEEDR (22, blade reach px), SQUASH (0.4, tips the seed towards the viewer).
let a = CommandLine.arguments
let env = ProcessInfo.processInfo.environment
let UW = Int(env["UW"] ?? "720")!, UH = Int(env["UH"] ?? "1280")!, N = UW * UH
let VMAX = Double(env["VMAX"] ?? "10")!
let R = Double(env["SEEDR"] ?? "22")!, SQ = Double(env["SQUASH"] ?? "0.4")!
let LW = Double(env["LW"] ?? "2.2")!
var lut: [(Float, Float, Float)] = []
for line in try! String(contentsOfFile: a[2]).split(separator: "\n") {
    let c = line.split(separator: ",").map { Float($0.trimmingCharacters(in: .whitespaces))! / 255 }
    lut.append((c[0], c[1], c[2]))
}
func colour(_ v: Double) -> (Float, Float, Float) { lut[max(0, min(lut.count - 1, Int(v / VMAX * Double(lut.count - 1) + 0.5)))] }
var F: [(t: Double, x: Double, y: Double, v: Double, th: Double)] = []
for line in try! String(contentsOfFile: a[1]).split(separator: "\n").dropFirst() {
    let c = line.split(separator: ",").map { Double($0)! }
    F.append((c[0], c[1], c[2], c[3], c[4] * Double.pi / 180))
}
// The drawn seed: three blades round a hub, seen from a little above.
func inside(_ u: Double, _ v: Double, _ th: Double) -> Bool {
    let p = u * cos(th) + v * sin(th), q = -u * sin(th) + v * cos(th)
    if p * p + q * q < (0.2 * R) * (0.2 * R) { return true }
    for k in 0..<3 {
        let ph = Double(k) * 2 * Double.pi / 3
        let s = p * cos(ph) + q * sin(ph), d = -p * sin(ph) + q * cos(ph)
        let es = (s - 0.56 * R) / (0.42 * R), ed = d / (0.16 * R)
        if es * es + ed * ed <= 1 { return true }
        if s > 0 && s < 0.3 * R && abs(d) < 0.07 * R { return true }
    }
    return false
}
func stamp(_ cx: Double, _ cy: Double, _ th: Double) -> [(Int, Int, Float)] {  // (X, Y, coverage)
    var px: [(Int, Int, Float)] = []
    let B = Int(R) + 3
    for dy in -B...B { for dx in -B...B {
        let X = Int(cx.rounded()) + dx, Y = Int(cy.rounded()) + dy
        var hit = 0
        for sy in 0..<3 { for sx in 0..<3 {
            let u = Double(X) + (Double(sx) - 1) / 3 - cx, v = (Double(Y) + (Double(sy) - 1) / 3 - cy) / SQ
            if inside(u, v, th) { hit += 1 }
        }}
        if hit > 0 { px.append((X, Y, Float(hit) / 9)) }
    }}
    return px
}
var trailA = [Float](repeating: 0, count: N), trailC = [Float](repeating: 0, count: N * 3)
for f in F {
    let col = colour(f.v)
    for (X, Y, cov) in stamp(f.x, f.y, f.th) where X >= 0 && Y >= 0 && X < UW && Y < UH {
        let q = Y * UW + X, al = cov * 0.9
        if al > trailA[q] { trailA[q] = al; trailC[q * 3] = col.0; trailC[q * 3 + 1] = col.1; trailC[q * 3 + 2] = col.2 }
    }
}
var lineA = [Float](repeating: 0, count: N), lineC = [Float](repeating: 0, count: N * 3)
for i in 0..<(F.count - 1) {
    let (ax, ay, av) = (F[i].x, F[i].y, F[i].v), (bx, by, bv) = (F[i + 1].x, F[i + 1].y, F[i + 1].v)
    let minX = Int(min(ax, bx) - LW - 2), maxX = Int(max(ax, bx) + LW + 2)
    let minY = Int(min(ay, by) - LW - 2), maxY = Int(max(ay, by) + LW + 2)
    let dx = bx - ax, dy = by - ay, L2 = max(dx * dx + dy * dy, 1e-6)
    for Y in max(0, minY)...min(UH - 1, maxY) { for X in max(0, minX)...min(UW - 1, maxX) {
        let t = max(0, min(1, ((Double(X) - ax) * dx + (Double(Y) - ay) * dy) / L2))
        let ex = ax + t * dx - Double(X), ey = ay + t * dy - Double(Y)
        let al = Float(max(0, min(1, LW - (ex * ex + ey * ey).squareRoot() + 0.5)))
        let q = Y * UW + X
        if al > lineA[q] {
            lineA[q] = al
            let c = colour(av + (bv - av) * t)
            lineC[q * 3] = c.0; lineC[q * 3 + 1] = c.1; lineC[q * 3 + 2] = c.2
        }
    }}
}
var E = [Float](repeating: 0, count: N * 3)
for q in 0..<N { for c in 0..<3 { E[q * 3 + c] = trailC[q * 3 + c] * trailA[q] * 0.95 + lineC[q * 3 + c] * lineA[q] * 0.8 } }
func boxBlur(_ src: [Float], _ r: Int) -> [Float] {
    var a = src, b = src
    for _ in 0..<3 {
        for y in 0..<UH { for c in 0..<3 {
            var acc: Float = 0
            for x in -r...r { acc += a[(y * UW + max(0, min(UW - 1, x))) * 3 + c] }
            for x in 0..<UW {
                b[(y * UW + x) * 3 + c] = acc / Float(2 * r + 1)
                acc += a[(y * UW + min(UW - 1, x + r + 1)) * 3 + c] - a[(y * UW + max(0, x - r)) * 3 + c]
            }
        }}
        for x in 0..<UW { for c in 0..<3 {
            var acc: Float = 0
            for y in -r...r { acc += b[(max(0, min(UH - 1, y)) * UW + x) * 3 + c] }
            for y in 0..<UH {
                a[(y * UW + x) * 3 + c] = acc / Float(2 * r + 1)
                acc += b[(min(UH - 1, y + r + 1) * UW + x) * 3 + c] - b[(max(0, y - r) * UW + x) * 3 + c]
            }
        }}
    }
    return a
}
let G1 = boxBlur(E, 4), G2 = boxBlur(E, 18)
let g1K = Float(env["G1"] ?? "0.9")!, g2K = Float(env["G2"] ?? "0.7")!
var out = [UInt8](repeating: 255, count: N * 4)
for q in 0..<N {
    var em: [Float] = [0, 0, 0]
    for c in 0..<3 { em[c] = E[q * 3 + c] + g1K * G1[q * 3 + c] + g2K * G2[q * 3 + c] }
    let m = max(em[0], max(em[1], em[2]))
    if m > 0.75 { let k = (0.75 + 0.25 * (1 - expf(-(m - 0.75) / 0.25))) / m; for c in 0..<3 { em[c] *= k } }
    for c in 0..<3 { out[q * 4 + c] = UInt8(max(0, min(255, em[c] * 255 + 0.5))) }
}
func savePNG(_ px: inout [UInt8], _ w: Int, _ h: Int, _ info: UInt32, _ path: String) {
    let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: info)!
    let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(d, ctx.makeImage()!, nil)
    CGImageDestinationFinalize(d)
}
savePNG(&out, UW, UH, CGImageAlphaInfo.premultipliedLast.rawValue, a[3] + "-trail.png")
// One white seed per frame for the moving seed, as speedtrail720's SPRITES atlas.
let C = 64, COLS = 10
let rowsN = max(1, (F.count + COLS - 1) / COLS)
let AW = C * COLS, AH = C * rowsN
var atlas = [UInt8](repeating: 0, count: AW * AH * 4)
for (i, f) in F.enumerated() {
    var core = [Float](repeating: 0, count: C * C)
    for (X, Y, cov) in stamp(f.x, f.y, f.th) {
        let lx = X - Int(f.x.rounded()) + C / 2, ly = Y - Int(f.y.rounded()) + C / 2
        guard lx >= 0, ly >= 0, lx < C, ly < C else { continue }
        core[ly * C + lx] = max(core[ly * C + lx], cov * 0.9 * min(1, 0.95 * 1.15))
    }
    var glow = core
    for _ in 0..<2 {
        var tmp = glow
        for y in 0..<C { for x in 0..<C {
            var acc: Float = 0, n: Float = 0
            for d in -3...3 where x + d >= 0 && x + d < C { acc += glow[y * C + x + d]; n += 1 }
            tmp[y * C + x] = acc / n
        }}
        for y in 0..<C { for x in 0..<C {
            var acc: Float = 0, n: Float = 0
            for d in -3...3 where y + d >= 0 && y + d < C { acc += tmp[(y + d) * C + x]; n += 1 }
            glow[y * C + x] = acc / n
        }}
    }
    let ox = (i % COLS) * C, oy = (i / COLS) * C
    for y in 0..<C { for x in 0..<C {
        let v = max(core[y * C + x], 0.5 * glow[y * C + x])
        let o = ((oy + y) * AW + ox + x) * 4, u = UInt8(max(0, min(255, v * 255 + 0.5)))
        atlas[o] = u; atlas[o + 1] = u; atlas[o + 2] = u; atlas[o + 3] = u
    }}
}
savePNG(&atlas, AW, AH, CGImageAlphaInfo.premultipliedLast.rawValue, a[3] + "-seed.png")
print("photostrail: \(F.count) frames -> \(a[3])-trail.png, \(a[3])-seed.png (\(AW)x\(AH))")
