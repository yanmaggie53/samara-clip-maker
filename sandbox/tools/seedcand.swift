import AVFoundation
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
// seedcand <movie> <f0> <f1> <ref> <outPrefix>
// Finds white things that have just arrived in each frame of [f0,f1]
// (three-frame test against frames i-K and i+K after steadying), at half size.
// Writes <prefix>_shifts.csv (frame,t,sx,sy full-res: frame pixel = ref pixel + shift)
// and <prefix>_cand.csv (frame,t,x,y,score,area) in full-res steadied (ref) coords,
// and <prefix>_max.png: the strongest arrival at each steadied pixel over the window.
let a = CommandLine.arguments
let url = URL(fileURLWithPath: a[1])
let f0 = Int(a[2])!, f1 = Int(a[3])!, refI = Int(a[4])!
let prefix = a[5]
let K = Int(ProcessInfo.processInfo.environment["K"] ?? "8")!
let asset = AVURLAsset(url: url)
let track = asset.tracks(withMediaType: .video)[0]
let r = try! AVAssetReader(asset: asset)
let o = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
r.add(o); r.startReading()
let lo = min(f0 - K - 2, refI), hi = max(f1 + K + 2, refI)
var Wd = 0, Hd = 0
var luma: [Int: [Float]] = [:], white: [Int: [Float]] = [:]
var times: [Int: Double] = [:]
var idx = -1, lastT = -1.0
while let sb = o.copyNextSampleBuffer() {
    guard let pb = CMSampleBufferGetImageBuffer(sb) else { continue }
    let t = CMSampleBufferGetPresentationTimeStamp(sb).seconds
    if abs(t - lastT) < 1e-6 { continue }
    lastT = t; idx += 1
    if idx < lo { continue }
    if idx > hi { break }
    CVPixelBufferLockBaseAddress(pb, .readOnly)
    let rw = CVPixelBufferGetWidth(pb), rh = CVPixelBufferGetHeight(pb), bpr = CVPixelBufferGetBytesPerRow(pb)
    let base = CVPixelBufferGetBaseAddress(pb)!.assumingMemoryBound(to: UInt8.self)
    Wd = rh / 2; Hd = rw / 2 // display half size
    var L = [Float](repeating: 0, count: Wd * Hd), Wh = [Float](repeating: 0, count: Wd * Hd)
    for Y in 0..<Hd { for X in 0..<Wd {
        var rs: Float = 0, gs: Float = 0, bs: Float = 0
        for dy in 0..<2 { for dx in 0..<2 {
            let fx = X * 2 + dx, fy = Y * 2 + dy
            let s = (rh - 1 - fx) * bpr + fy * 4
            bs += Float(base[s]); gs += Float(base[s + 1]); rs += Float(base[s + 2])
        }}
        rs /= 4; gs /= 4; bs /= 4
        L[Y * Wd + X] = 0.299 * rs + 0.587 * gs + 0.114 * bs
        Wh[Y * Wd + X] = min(rs, min(gs, bs))
    }}
    CVPixelBufferUnlockBaseAddress(pb, .readOnly)
    luma[idx] = L; white[idx] = Wh; times[idx] = t
}
// Steady: shift of each frame vs ref, coarse at 1/4 of half size then fine.
func down(_ f: [Float], _ k: Int) -> ([Float], Int, Int) {
    let w = Wd / k, h = Hd / k
    var d = [Float](repeating: 0, count: w * h)
    for y in 0..<h { for x in 0..<w {
        var s: Float = 0
        for dy in 0..<k { for dx in 0..<k { s += f[(y * k + dy) * Wd + x * k + dx] } }
        d[y * w + x] = s / Float(k * k)
    }}
    return (d, w, h)
}
func sad(_ a: [Float], _ b: [Float], _ w: Int, _ h: Int, _ sx: Int, _ sy: Int, _ m: Int) -> Float {
    var s: Float = 0, n: Float = 0
    var y = m
    while y < h - m { var x = m
        while x < w - m { s += abs(a[(y + sy) * w + x + sx] - b[y * w + x]); n += 1; x += 1 }
        y += 1 }
    return s / n
}
let (refD, cw, ch) = down(luma[refI]!, 4)
var shift: [Int: (Int, Int)] = [:]
for i in luma.keys.sorted() {
    let (d, _, _) = down(luma[i]!, 4)
    var best = Float.greatestFiniteMagnitude, bx = 0, by = 0
    for sy in -14...14 { for sx in -14...14 {
        let v = sad(d, refD, cw, ch, sx, sy, 15); if v < best { best = v; bx = sx; by = sy }
    }}
    var best2 = Float.greatestFiniteMagnitude, fx = bx * 4, fy = by * 4
    let L = luma[i]!, R = luma[refI]!
    for sy in (by * 4 - 4)...(by * 4 + 4) { for sx in (bx * 4 - 4)...(bx * 4 + 4) {
        var s: Float = 0, n: Float = 0
        var y = 64
        while y < Hd - 64 { var x = 64
            while x < Wd - 64 { s += abs(L[(y + sy) * Wd + x + sx] - R[y * Wd + x]); n += 1; x += 2 }
            y += 2 }
        if s / n < best2 { best2 = s / n; fx = sx; fy = sy }
    }}
    shift[i] = (fx, fy)
}
var sh = "frame,t,sx,sy\n"
for i in shift.keys.sorted() { sh += String(format: "%d,%.4f,%d,%d\n", i, times[i]!, shift[i]!.0 * 2, shift[i]!.1 * 2) }
try! sh.write(toFile: prefix + "_shifts.csv", atomically: true, encoding: .utf8)
func at(_ f: [Float], _ i: Int, _ X: Int, _ Y: Int) -> Float {
    let x = X + shift[i]!.0, y = Y + shift[i]!.1
    if x < 0 || y < 0 || x >= Wd || y >= Hd { return -1 }
    return f[y * Wd + x]
}
var cand = "frame,t,x,y,score,area,peak\n"
var mx = [Float](repeating: 0, count: Wd * Hd), mt = [Int](repeating: -1, count: Wd * Hd)
for i in f0...f1 {
    guard let Wi = white[i], let Wa = white[i - K], let Wb = white[i + K] else { continue }
    var s = [Float](repeating: 0, count: Wd * Hd)
    for Y in 2..<(Hd - 2) { for X in 2..<(Wd - 2) {
        let c = at(Wi, i, X, Y)
        if c < 120 { continue }
        // min over a 3x3 of the before/after frames, so a one-pixel steadying error can't make an edge
        var pa: Float = 999, pb: Float = 999
        for dy in -1...1 { for dx in -1...1 {
            pa = min(pa, c - max(0, at(Wa, i - K, X + dx, Y + dy)))
            pb = min(pb, c - max(0, at(Wb, i + K, X + dx, Y + dy)))
        }}
        let v = min(pa, pb)
        if v > 0 { s[Y * Wd + X] = v }
        if v > mx[Y * Wd + X] { mx[Y * Wd + X] = v; mt[Y * Wd + X] = i }
    }}
    var seen = [Bool](repeating: false, count: Wd * Hd)
    for p in 0..<(Wd * Hd) where s[p] > 28 && !seen[p] {
        var st = [p]; seen[p] = true
        var sum: Float = 0, cx: Float = 0, cy: Float = 0, n = 0, peak: Float = 0
        while let q = st.popLast() {
            let x = q % Wd, y = q / Wd
            sum += s[q]; cx += Float(x) * s[q]; cy += Float(y) * s[q]; n += 1; peak = max(peak, s[q])
            for (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)] where nx >= 0 && ny >= 0 && nx < Wd && ny < Hd {
                let qq = ny * Wd + nx
                if s[qq] > 14 && !seen[qq] { seen[qq] = true; st.append(qq) }
            }
        }
        if n > 400 { continue }
        cand += String(format: "%d,%.4f,%.1f,%.1f,%.0f,%d,%.0f\n", i, times[i]!, (cx / sum + 0.5) * 2, (cy / sum + 0.5) * 2, sum, n, peak)
    }
}
try! cand.write(toFile: prefix + "_cand.csv", atomically: true, encoding: .utf8)
// max image: ref frame dimmed, arrivals coloured by time
var px = [UInt8](repeating: 255, count: Wd * Hd * 4)
let R = luma[refI]!
for p in 0..<(Wd * Hd) {
    let g = UInt8(R[p] * 0.45)
    var c = (g, g, g)
    if mx[p] > 28 {
        let h = Float(mt[p] - f0) / Float(max(1, f1 - f0)), k = min(1, mx[p] / 80)
        let col = (UInt8(255 * h), UInt8(255 * (1 - abs(h - 0.5) * 2)), UInt8(255 * (1 - h)))
        c = (UInt8(Float(g) * (1 - k) + Float(col.0) * k), UInt8(Float(g) * (1 - k) + Float(col.1) * k), UInt8(Float(g) * (1 - k) + Float(col.2) * k))
    }
    px[p * 4] = c.0; px[p * 4 + 1] = c.1; px[p * 4 + 2] = c.2
}
let ctx = CGContext(data: &px, width: Wd, height: Hd, bitsPerComponent: 8, bytesPerRow: Wd * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: prefix + "_max.png") as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(d, ctx.makeImage()!, nil); CGImageDestinationFinalize(d)
print("frames", luma.count, "shift range x", shift.values.map { $0.0 * 2 }.min()!, shift.values.map { $0.0 * 2 }.max()!, "y", shift.values.map { $0.1 * 2 }.min()!, shift.values.map { $0.1 * 2 }.max()!)
