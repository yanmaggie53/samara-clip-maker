import AVFoundation
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// speedtrail <movie> <blobs.csv> <frames.csv> <lut.txt> <outPrefix> [x0 x1 halfH beadStep]
// Draws the fall onto a copy of the tracker's reference frame. Each frame's
// seed is coloured by how fast it was falling right then (lut runs 0..6 m/s)
// and a thin line follows the tracked path. Writes <prefix>.png and
// <prefix>.json (per frame: path x,y, speed, seed sprite index, seed centre).
// x0..x1 and halfH bound the search box around the tracked height.
// Settings, from the environment:
//   BG, EDGE    brightness of the darkened scene and its drawn edges (0 0 = black)
//   BEADS=0     no white seed every beadStep frames
//   EDGEDIFF    tenths of the background's local contrast taken off each change
//               (12 strips steadying leftovers along sharp edges)
//   G1, G2      strength of the tight and wide glow
//   LW          width of the path line in pixels
//   SPRITES     also write each frame's seed, white, into this atlas png
//   SCENE       also write the scene alone (no trail) as a JPEG; SCENEBOX=x,y,w,h
//               crops it and SCENEQ sets its quality (default 0.8)
// The page uses: BEADS=0 BG=0 EDGE=0 EDGEDIFF=12 G1=0.9 G2=0.7 SPRITES=...
let a = CommandLine.arguments
let X0 = a.count > 6 ? Int(a[6])! : 440
let X1 = a.count > 7 ? Int(a[7])! : 640
let HH = a.count > 8 ? Int(a[8])! : 36
let beadStep = a.count > 9 ? Int(a[9])! : 6
let VMAX = Double(ProcessInfo.processInfo.environment["VMAX"] ?? "6")!
let beadsOn = (ProcessInfo.processInfo.environment["BEADS"] ?? "1") != "0"
let edgeK2 = Int(ProcessInfo.processInfo.environment["EDGEDIFF"] ?? "0")! // tenths of the local contrast to take off
let UW = Int(ProcessInfo.processInfo.environment["UW"] ?? "1080")!, UH = Int(ProcessInfo.processInfo.environment["UH"] ?? "1920")!
let SHIFTMUL = Int(ProcessInfo.processInfo.environment["SHIFTMUL"] ?? "4")!

var shifts: [Int: (Int, Int)] = [:]
for line in try! String(contentsOfFile: a[2]).split(separator: "\n").dropFirst() {
    let c = line.split(separator: ",")
    let f = Int(c[0])!
    if shifts[f] == nil { shifts[f] = (Int(c[2])! * SHIFTMUL, Int(c[3])! * SHIFTMUL) }
}
func shiftOf(_ f: Int) -> (Int, Int) {
    if let s = shifts[f] { return s }
    for d in 1..<30 { if let s = shifts[f - d] { return s }; if let s = shifts[f + d] { return s } }
    return (0, 0)
}
var fallFrames: [Int] = []
var pathY: [Int: Double] = [:], speed: [Int: Double] = [:]
for line in try! String(contentsOfFile: a[3]).split(separator: "\n") {
    let c = line.split(separator: ",").map { Double($0)! }
    let f = Int(c[0]); fallFrames.append(f); pathY[f] = c[2]; speed[f] = c[4]
}
var lut: [(Float, Float, Float)] = []
for line in try! String(contentsOfFile: a[4]).split(separator: "\n") {
    let c = line.split(separator: ",").map { Float($0)! / 255 }
    lut.append((c[0], c[1], c[2]))
}
func colour(_ v: Double) -> (Float, Float, Float) { lut[max(0, min(255, Int(v / VMAX * 255 + 0.5)))] }

let asset = AVURLAsset(url: URL(fileURLWithPath: a[1]))
let track = asset.tracks(withMediaType: .video)[0]
var count = 0
do {
    let r = try! AVAssetReader(asset: asset)
    let o = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
    r.add(o); r.startReading()
    var ts: [Double] = []
    while let sb = o.copyNextSampleBuffer() {
        if CMSampleBufferGetNumSamples(sb) == 0 { continue }
        ts.append(CMSampleBufferGetPresentationTimeStamp(sb).seconds)
    }
    ts.sort()
    var last = -1.0
    for t in ts where abs(t - last) > 1e-6 { count += 1; last = t }
}
let refIndex = Int(ProcessInfo.processInfo.environment["REF"] ?? "-1")! >= 0 ? Int(ProcessInfo.processInfo.environment["REF"]!)! : count / 2
struct Crop { var y0: Int; var h: Int; var px: [UInt8] }
var ref = [UInt8](repeating: 0, count: UW * UH * 4)
var crops: [Int: Crop] = [:]
let want = Set(fallFrames)
// The reference frame comes from after the landing, so the seed lies on the
// floor in it. Keep the first fall frame's view of that floor to patch it out
// of the scene.
let cleanFrom = fallFrames.first!
let cleanX0 = X0 - 40, cleanW = X1 - X0 + 80
let cleanY0 = Int(pathY[fallFrames.last!]!) - 90, cleanH = 150
var cleanLuma = [Float](repeating: -1, count: cleanW * cleanH)
do {
    let r = try! AVAssetReader(asset: asset)
    let o = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
    r.add(o); r.startReading()
    var idx = -1, lastT = -1.0
    while let sb = o.copyNextSampleBuffer() {
        guard let pb = CMSampleBufferGetImageBuffer(sb) else { continue }
        let t = CMSampleBufferGetPresentationTimeStamp(sb).seconds
        if abs(t - lastT) < 1e-6 { continue }
        lastT = t; idx += 1
        if idx != refIndex && !want.contains(idx) { continue }
        CVPixelBufferLockBaseAddress(pb, .readOnly)
        let rh = CVPixelBufferGetHeight(pb)
        let bpr = CVPixelBufferGetBytesPerRow(pb)
        let base = CVPixelBufferGetBaseAddress(pb)!.assumingMemoryBound(to: UInt8.self)
        if idx == refIndex {
            for Y in 0..<UH { for X in 0..<UW {
                let s = (rh - 1 - X) * bpr + Y * 4, d = (Y * UW + X) * 4
                ref[d] = base[s + 2]; ref[d + 1] = base[s + 1]; ref[d + 2] = base[s]; ref[d + 3] = 255
            }}
        }
        if idx == cleanFrom {
            let (sx, sy) = shiftOf(idx)
            for yy in 0..<cleanH { for xx in 0..<cleanW {
                let fx = cleanX0 + xx + sx, fy = cleanY0 + yy + sy
                guard fx >= 0, fy >= 0, fx < UW, fy < UH else { continue }
                let s = (rh - 1 - fx) * bpr + fy * 4
                cleanLuma[yy * cleanW + xx] = (Float(base[s + 2]) * 299 + Float(base[s + 1]) * 587 + Float(base[s]) * 114) / 1000 / 255
            }}
        }
        if want.contains(idx) {
            let (sx, sy) = shiftOf(idx)
            let y0 = Int(pathY[idx]!) - HH - 8, h = 2 * HH + 16, w = X1 - X0
            var px = [UInt8](repeating: 0, count: w * h * 4)
            for yy in 0..<h { for xx in 0..<w {
                let fx = X0 + xx + sx, fy = y0 + yy + sy
                guard fx >= 0, fy >= 0, fx < UW, fy < UH else { continue }
                let s = (rh - 1 - fx) * bpr + fy * 4, d = (yy * w + xx) * 4
                px[d] = base[s + 2]; px[d + 1] = base[s + 1]; px[d + 2] = base[s]; px[d + 3] = 255
            }}
            crops[idx] = Crop(y0: y0, h: h, px: px)
        }
        CVPixelBufferUnlockBaseAddress(pb, .readOnly)
    }
}
func refLuma(_ X: Int, _ Y: Int) -> Int {
    guard X >= 0, Y >= 0, X < UW, Y < UH else { return 0 }
    let o = (Y * UW + X) * 4
    return (Int(ref[o]) * 299 + Int(ref[o + 1]) * 587 + Int(ref[o + 2]) * 114) / 1000
}
// Emissive layers, full res.
let N = UW * UH
var trailA = [Float](repeating: 0, count: N)
var trailC = [Float](repeating: 0, count: N * 3)
var bead = [Float](repeating: 0, count: N * 3)
var cent: [Int: (Double, Double)] = [:]
struct Stamp { var f: Int; var pix: [(Int, Float, Float, Float, Float)] }
var stamps: [Int: Stamp] = [:]
var rejected = Set<Int>()
let w = X1 - X0
var xExp = Double(X0 + X1) / 2
let LINEONLY = ProcessInfo.processInfo.environment["LINEONLY"] != nil
for f in fallFrames {
    if LINEONLY { continue }
    guard let cr = crops[f], let py = pathY[f] else { continue }
    let h = cr.h
    var diff = [Int](repeating: 0, count: w * h)
    for yy in 0..<h { for xx in 0..<w {
        let o = (yy * w + xx) * 4
        let l = (Int(cr.px[o]) * 299 + Int(cr.px[o + 1]) * 587 + Int(cr.px[o + 2]) * 114) / 1000
        // Steadying is only good to a pixel or two, so a sharp edge in the
        // background can show up as a change. Take off the local contrast of
        // the background at this pixel; the bright seed is far above it.
        let X = X0 + xx, Y = cr.y0 + yy, r0 = refLuma(X, Y)
        var g = 0
        for (dx, dy) in [(-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, 1), (-1, 1), (1, -1), (-2, 0), (2, 0), (0, -2), (0, 2)] {
            g = max(g, abs(refLuma(X + dx, Y + dy) - r0))
        }
        diff[yy * w + xx] = l - r0 - g * edgeK2 / 10
    }}
    var seen = [Bool](repeating: false, count: w * h)
    var best: [Int] = [], bestScore = -1.0, bestC = (0.0, 0.0)
    for s in 0..<(w * h) where diff[s] > 26 && !seen[s] {
        var stack = [s], comp: [Int] = []; seen[s] = true
        var sum = 0.0, cx = 0.0, cy = 0.0
        var bx0 = w, bx1 = 0, by0 = h, by1 = 0
        while let p = stack.popLast() {
            comp.append(p)
            let x = p % w, y = p / w
            bx0 = min(bx0, x); bx1 = max(bx1, x); by0 = min(by0, y); by1 = max(by1, y)
            let v = Double(diff[p]); sum += v; cx += Double(x) * v; cy += Double(y) * v
            for (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)] where nx >= 0 && ny >= 0 && nx < w && ny < h {
                let q = ny * w + nx
                if diff[q] > 26 && !seen[q] { seen[q] = true; stack.append(q) }
            }
        }
        cx = cx / sum + Double(X0); cy = cy / sum + Double(cr.y0)
        let dy = abs(cy - py), dx = abs(cx - xExp)
        // the seed is a compact V about 25-45 px across; long thin parts are
        // edges left over from steadying the hand-held shot
        if comp.count < 8 || dy > 34 || dx > 70 || bx1 - bx0 > 64 || by1 - by0 > 64 { continue }
        if by1 - by0 < 6 && bx1 - bx0 > 30 { continue } // a thin level line: a ledge edge, not the seed
        if Double(comp.count) < 0.06 * Double((bx1 - bx0 + 1) * (by1 - by0 + 1)) { continue }
        let score = sum / (1 + (dy + dx * 0.3) / 10)
        if score > bestScore { bestScore = score; best = comp; bestC = (cx, cy) }
    }
    if best.isEmpty { continue }
    // Open the chosen part (erode, then grow back) and keep its biggest
    // piece: this strips thin edge lines (a ledge, a light fitting's rod)
    // that touch the seed in some frames.
    var m0 = [Bool](repeating: false, count: w * h)
    for p in best { m0[p] = true }
    var er = [Bool](repeating: false, count: w * h)
    for p in best {
        let x = p % w, y = p / w
        var ok = true
        for dy in -1...1 { for dx in -1...1 {
            let nx = x + dx, ny = y + dy
            if nx < 0 || ny < 0 || nx >= w || ny >= h || !m0[ny * w + nx] { ok = false }
        }}
        er[p] = ok
    }
    var op = [Bool](repeating: false, count: w * h)
    for p in 0..<(w * h) where er[p] {
        let x = p % w, y = p / w
        for dy in -1...1 { for dx in -1...1 {
            let nx = x + dx, ny = y + dy
            if nx >= 0, ny >= 0, nx < w, ny < h, m0[ny * w + nx] { op[ny * w + nx] = true }
        }}
    }
    var seen2 = [Bool](repeating: false, count: w * h)
    var biggest: [Int] = []
    for s0 in 0..<(w * h) where op[s0] && !seen2[s0] {
        var stack = [s0], part: [Int] = []; seen2[s0] = true
        while let p = stack.popLast() {
            part.append(p)
            let x = p % w, y = p / w
            for (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)] where nx >= 0 && ny >= 0 && nx < w && ny < h {
                let q = ny * w + nx
                if op[q] && !seen2[q] { seen2[q] = true; stack.append(q) }
            }
        }
        if part.count > biggest.count { biggest = part }
    }
    if biggest.count >= 6 {
        best = biggest
        var sum = 0.0, cx = 0.0, cy = 0.0
        for p in best { let v = Double(diff[p]); sum += v; cx += Double(p % w) * v; cy += Double(p / w) * v }
        bestC = (cx / sum + Double(X0), cy / sum + Double(cr.y0))
    }
    cent[f] = bestC
    xExp = bestC.0
    var inMask = [Bool](repeating: false, count: w * h)
    for p in best {
        let x = p % w, y = p / w
        for dy in -2...2 { for dx in -2...2 where dx * dx + dy * dy <= 5 {
            let nx = x + dx, ny = y + dy
            if nx >= 0, ny >= 0, nx < w, ny < h { inMask[ny * w + nx] = true }
        }}
    }
    var st = Stamp(f: f, pix: [])
    for p in 0..<(w * h) where inMask[p] {
        let alpha = Float(max(0, min(1, Double(diff[p] - 6) / 34)))
        if alpha <= 0 { continue }
        let X = p % w + X0, Y = p / w + cr.y0
        guard Y >= 0, Y < UH else { continue }
        let o = p * 4
        st.pix.append((Y * UW + X, alpha, Float(cr.px[o]) / 255, Float(cr.px[o + 1]) / 255, Float(cr.px[o + 2]) / 255))
    }
    stamps[f] = st
}
// SYNTH=<angles.csv> (with LINEONLY): no seed is found in the video. Each frame
// gets a drawn three-bladed seed instead, turned to that frame's angle
// (csv: frame,angle_deg). SEEDR is the blade reach in pixels and SQUASH the
// vertical squash that tips the drawn seed towards the viewer.
if LINEONLY, let synthPath = ProcessInfo.processInfo.environment["SYNTH"] {
    let env = ProcessInfo.processInfo.environment
    let R = Double(env["SEEDR"] ?? "24")!, SQ = Double(env["SQUASH"] ?? "0.55")!
    var ang: [Int: Double] = [:]
    for line in try! String(contentsOfFile: synthPath).split(separator: "\n") {
        let c = line.split(separator: ",")
        if let f = Int(c[0]), let d = Double(c[1]) { ang[f] = d * Double.pi / 180 }
    }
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
    for f in fallFrames {
        guard let th = ang[f], let py = pathY[f] else { continue }
        let cx = xExp, cy = py
        var st = Stamp(f: f, pix: [])
        let B = Int(R) + 3
        for dy in -B...B { for dx in -B...B {
            let X = Int(cx.rounded()) + dx, Y = Int(cy.rounded()) + dy
            guard X >= 0, Y >= 0, X < UW, Y < UH else { continue }
            var hit = 0
            for sy in 0..<3 { for sx in 0..<3 {
                let u = Double(X) + (Double(sx) - 1) / 3 - cx, v = (Double(Y) + (Double(sy) - 1) / 3 - cy) / SQ
                if inside(u, v, th) { hit += 1 }
            }}
            if hit == 0 { continue }
            st.pix.append((Y * UW + X, Float(hit) / 9 * 0.9, 0.93, 0.95, 0.97))
        }}
        stamps[f] = st
        cent[f] = (cx, cy)
    }
    print("synth: drew \(stamps.count) seeds")
}
// The seed falls almost straight down: drop any find that jumps sideways
// from the local trend (against the ceiling lights it is darker than the
// background, and the finder latches onto light-fitting edges instead).
func trend(_ f: Int) -> Double? {
    let xs = fallFrames.filter { abs($0 - f) <= 6 && !rejected.contains($0) }.compactMap { cent[$0]?.0 }.sorted()
    return xs.isEmpty ? nil : xs[xs.count / 2]
}
for f in fallFrames where cent[f] != nil {
    guard let tx = trend(f) else { continue }
    var bright = 0
    for dy in -20...20 { for dx in -20...20 { bright += refLuma(Int(tx) + dx, Int(pathY[f]!) + dy) } }
    bright /= 41 * 41
    let dev = abs(cent[f]!.0 - tx)
    if dev > 30 || (dev > 9 && bright > 140) {
        rejected.insert(f)
        print(String(format: "drop %d: x %.1f y %.1f, trend %.1f, background %d", f, cent[f]!.0, cent[f]!.1, tx, bright))
    }
}
for f in rejected { cent[f] = nil; stamps[f] = nil }
for f in fallFrames {
    guard let st = stamps[f] else { continue }
    let col = colour(speed[f]!)
    let isBead = beadsOn && (f - fallFrames[0]) % beadStep == 0
    for (q, alpha, r, g, b) in st.pix {
        if alpha > trailA[q] {
            trailA[q] = alpha
            trailC[q * 3] = col.0; trailC[q * 3 + 1] = col.1; trailC[q * 3 + 2] = col.2
        }
        if isBead {
            let px = [r, g, b], cc = [col.0, col.1, col.2]
            for c in 0..<3 { bead[q * 3 + c] = max(bead[q * 3 + c], px[c] * alpha * (0.72 + 0.28 * cc[c])) }
        }
    }
}
// Path line through the seed positions (gaps filled from the tracked height).
var pts: [(Double, Double, Double)] = [] // x, y, v
let detected = fallFrames.filter { cent[$0] != nil }
for f in fallFrames {
    var x: Double
    if let c = cent[f] { x = c.0 } else {
        let before = detected.last { $0 < f }, after = detected.first { $0 > f }
        if let b = before, let n = after { let k = Double(f - b) / Double(n - b); x = cent[b]!.0 * (1 - k) + cent[n]!.0 * k }
        else if let b = before { x = cent[b]!.0 } else if let n = after { x = cent[n]!.0 } else { x = xExp }
    }
    let y = cent[f]?.1 ?? pathY[f]!
    pts.append((x, y, speed[f]!))
}
var sm = pts
for i in 0..<pts.count {
    let f = fallFrames[i]
    if let tx = trend(f), cent[f] != nil || true { sm[i].0 = tx }
}
let tr = sm
for i in 0..<pts.count {
    var sx = 0.0, n = 0.0
    for j in max(0, i - 3)...min(pts.count - 1, i + 3) { sx += tr[j].0; n += 1 }
    sm[i].0 = sx / n
    if i > 0 && i < pts.count - 1 { sm[i].1 = (pts[i - 1].1 + pts[i].1 + pts[i + 1].1) / 3 }
}
var lineA = [Float](repeating: 0, count: N)
var lineC = [Float](repeating: 0, count: N * 3)
let LW = Double(ProcessInfo.processInfo.environment["LW"] ?? "2.2")!
for i in 0..<(sm.count - 1) {
    let (ax, ay, av) = sm[i], (bx, by, bv) = sm[i + 1]
    let minX = Int(min(ax, bx) - LW - 2), maxX = Int(max(ax, bx) + LW + 2)
    let minY = Int(min(ay, by) - LW - 2), maxY = Int(max(ay, by) + LW + 2)
    let dx = bx - ax, dy = by - ay, L2 = max(dx * dx + dy * dy, 1e-6)
    for Y in max(0, minY)...min(UH - 1, maxY) { for X in max(0, minX)...min(UW - 1, maxX) {
        let t = max(0, min(1, ((Double(X) - ax) * dx + (Double(Y) - ay) * dy) / L2))
        let ex = ax + t * dx - Double(X), ey = ay + t * dy - Double(Y)
        let d = (ex * ex + ey * ey).squareRoot()
        let al = Float(max(0, min(1, LW - d + 0.5)))
        let q = Y * UW + X
        if al > lineA[q] {
            lineA[q] = al
            let c = colour(av + (bv - av) * t)
            lineC[q * 3] = c.0; lineC[q * 3 + 1] = c.1; lineC[q * 3 + 2] = c.2
        }
    }}
}
var E = [Float](repeating: 0, count: N * 3)
for q in 0..<N { for c in 0..<3 {
    E[q * 3 + c] = trailC[q * 3 + c] * trailA[q] * 0.95 + lineC[q * 3 + c] * lineA[q] * 0.8 + bead[q * 3 + c]
}}
func boxBlur(_ src: [Float], _ r: Int) -> [Float] {
    var a = src, b = src
    for _ in 0..<3 {
        // horizontal
        for y in 0..<UH { for c in 0..<3 {
            var acc: Float = 0
            for x in -r...r { acc += a[(y * UW + max(0, min(UW - 1, x))) * 3 + c] }
            for x in 0..<UW {
                b[(y * UW + x) * 3 + c] = acc / Float(2 * r + 1)
                acc += a[(y * UW + min(UW - 1, x + r + 1)) * 3 + c] - a[(y * UW + max(0, x - r)) * 3 + c]
            }
        }}
        // vertical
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
// Background: the reference frame, dark and cool, with faint drawn edges.
var Lm = [Float](repeating: 0, count: N)
for q in 0..<N { Lm[q] = Float(refLuma(q % UW, q / UW)) / 255 }
var out = [UInt8](repeating: 255, count: N * 4)
let env = ProcessInfo.processInfo.environment
let bgK = Float(env["BG"] ?? "0.26")!, edgeK = Float(env["EDGE"] ?? "0.22")!
let g1K = Float(env["G1"] ?? "1.1")!, g2K = Float(env["G2"] ?? "0.9")!
// The scene at one pixel: the reference frame darkened and cooled, plus its edges.
func sceneAt(_ X: Int, _ Y: Int) -> [Float] {
    let q = Y * UW + X
    let l = Lm[q]
    var e: Float = 0
    if X > 0 && Y > 0 && X < UW - 1 && Y < UH - 1 {
        let gx = Lm[q - UW + 1] + 2 * Lm[q + 1] + Lm[q + UW + 1] - Lm[q - UW - 1] - 2 * Lm[q - 1] - Lm[q + UW - 1]
        let gy = Lm[q + UW - 1] + 2 * Lm[q + UW] + Lm[q + UW + 1] - Lm[q - UW - 1] - 2 * Lm[q - UW] - Lm[q - UW + 1]
        e = max(0, min(1, ((gx * gx + gy * gy).squareRoot() - 0.10) / 0.6))
    }
    let base = bgK * powf(l, 1.15)
    return [base * 0.90 + edgeK * e * 0.78, base * 0.96 + edgeK * e * 0.86, base * 1.10 + edgeK * e * 1.0]
}
for Y in 0..<UH { for X in 0..<UW {
    let q = Y * UW + X
    let bgc = sceneAt(X, Y)
    // glow is added, then the light is compressed by its brightest channel so
    // a colour keeps its hue instead of washing to pink or white
    var em: [Float] = [0, 0, 0]
    for c in 0..<3 { em[c] = E[q * 3 + c] + g1K * G1[q * 3 + c] + g2K * G2[q * 3 + c] }
    let m = max(em[0], max(em[1], em[2]))
    if m > 0.75 { let k = (0.75 + 0.25 * (1 - expf(-(m - 0.75) / 0.25))) / m; for c in 0..<3 { em[c] *= k } }
    for c in 0..<3 {
        let x = bgc[c] * (1 - min(1, m) * 0.6) + em[c]
        out[q * 4 + c] = UInt8(max(0, min(255, x * 255 + 0.5)))
    }
}}
let ctx = CGContext(data: &out, width: UW, height: UH, bitsPerComponent: 8, bytesPerRow: UW * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: a[5] + ".png") as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
CGImageDestinationFinalize(dest)
// SCENE=<file.jpg>: the scene alone, with no trail, for a page that draws the
// trail over it. SCENEBOX=x,y,w,h crops it; SCENEQ sets the JPEG quality.
if let scenePath = env["SCENE"] {
    // Patch the landed seed out: find where the reference differs from the
    // first frame near the landing spot, and blend that floor in, feathered.
    let lastF = fallFrames.last!
    let (lcx, lcy) = cent[lastF] ?? (Double(X0 + X1) / 2, Double(pathY[lastF]!))
    var pts: [(Double, Double)] = []
    for yy in 0..<cleanH { for xx in 0..<cleanW {
        let v = cleanLuma[yy * cleanW + xx], X = cleanX0 + xx, Y = cleanY0 + yy
        guard v >= 0, X >= 0, Y >= 0, X < UW, Y < UH else { continue }
        let dx = Double(X) - lcx, dy = Double(Y) - lcy
        if abs(Lm[Y * UW + X] - v) > 0.05 && dx * dx + dy * dy < 90 * 90 { pts.append((Double(X), Double(Y))) }
    }}
    if !pts.isEmpty && ProcessInfo.processInfo.environment["NOPATCH"] == nil {
        let mx = pts.map { $0.0 }.reduce(0, +) / Double(pts.count), my = pts.map { $0.1 }.reduce(0, +) / Double(pts.count)
        let rmax = pts.map { (($0.0 - mx) * ($0.0 - mx) + ($0.1 - my) * ($0.1 - my)).squareRoot() }.max()!
        for yy in 0..<cleanH { for xx in 0..<cleanW {
            let v = cleanLuma[yy * cleanW + xx], X = cleanX0 + xx, Y = cleanY0 + yy
            guard v >= 0, X >= 0, Y >= 0, X < UW, Y < UH else { continue }
            let d = ((Double(X) - mx) * (Double(X) - mx) + (Double(Y) - my) * (Double(Y) - my)).squareRoot()
            let w = Float(max(0, min(1, (rmax + 20 - d) / 14)))
            Lm[Y * UW + X] = Lm[Y * UW + X] * (1 - w) + v * w
        }}
        print(String(format: "scene: patched the landed seed at %.0f,%.0f (r %.0f)", mx, my, rmax))
    }
    var sc = [UInt8](repeating: 255, count: N * 4)
    for Y in 0..<UH { for X in 0..<UW {
        let q = Y * UW + X, c3 = sceneAt(X, Y)
        for c in 0..<3 { sc[q * 4 + c] = UInt8(max(0, min(255, c3[c] * 255 + 0.5))) }
    }}
    let sctx = CGContext(data: &sc, width: UW, height: UH, bitsPerComponent: 8, bytesPerRow: UW * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    var img = sctx.makeImage()!
    if let box = env["SCENEBOX"] {
        let b = box.split(separator: ",").map { Int($0)! }
        img = img.cropping(to: CGRect(x: b[0], y: b[1], width: b[2], height: b[3]))!
    }
    let sd = CGImageDestinationCreateWithURL(URL(fileURLWithPath: scenePath) as CFURL, UTType.jpeg.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(sd, img, [kCGImageDestinationLossyCompressionQuality: Double(env["SCENEQ"] ?? "0.8")!] as CFDictionary)
    CGImageDestinationFinalize(sd)
    print("scene: \(img.width)x\(img.height) -> \(scenePath)")
}
var spriteOf: [Int: Int] = [:]
if let spritePath = ProcessInfo.processInfo.environment["SPRITES"] {
    let C = 64, COLS = 10
    let have = fallFrames.filter { stamps[$0] != nil && cent[$0] != nil }
    let rowsN = max(1, (have.count + COLS - 1) / COLS)
    let AW = C * COLS, AH = C * rowsN
    var atlas = [UInt8](repeating: 0, count: AW * AH * 4)
    for (i, f) in have.enumerated() {
        spriteOf[f] = i
        let (cx, cy) = cent[f]!
        var core = [Float](repeating: 0, count: C * C)
        for (q, alpha, r, g, b) in stamps[f]!.pix {
            let lx = q % UW - Int(cx.rounded()) + C / 2, ly = q / UW - Int(cy.rounded()) + C / 2
            guard lx >= 0, ly >= 0, lx < C, ly < C else { continue }
            let lum = 0.299 * r + 0.587 * g + 0.114 * b
            core[ly * C + lx] = max(core[ly * C + lx], alpha * min(1, lum * 1.15))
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
            let o = ((oy + y) * AW + ox + x) * 4
            let u = UInt8(max(0, min(255, v * 255 + 0.5)))
            atlas[o] = u; atlas[o + 1] = u; atlas[o + 2] = u; atlas[o + 3] = u // white, premultiplied
        }}
    }
    let actx = CGContext(data: &atlas, width: AW, height: AH, bitsPerComponent: 8, bytesPerRow: AW * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let ad = CGImageDestinationCreateWithURL(URL(fileURLWithPath: spritePath) as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(ad, actx.makeImage()!, nil)
    CGImageDestinationFinalize(ad)
    print("sprites: \(have.count) seeds in a \(AW)x\(AH) atlas")
}
var js: [String] = []
for (i, f) in fallFrames.enumerated() {
    let cx = cent[f]?.0 ?? sm[i].0, cy = cent[f]?.1 ?? sm[i].1
    js.append(String(format: "[%d,%.1f,%.1f,%.3f,%d,%.1f,%.1f]", f, sm[i].0, sm[i].1, sm[i].2, spriteOf[f] ?? -1, cx, cy))
}
try! ("{\"ref\":\(refIndex),\"fields\":[\"frame\",\"x\",\"y\",\"v\",\"sprite\",\"seedx\",\"seedy\"],\"frames\":[" + js.joined(separator: ",") + "]}").write(toFile: a[5] + ".json", atomically: true, encoding: .utf8)
print("ref \(refIndex); seed found in \(cent.count) of \(fallFrames.count) frames; dropped \(rejected.sorted())")
