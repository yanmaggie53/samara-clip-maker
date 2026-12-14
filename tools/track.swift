import AVFoundation
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// track <movie> <outPrefix> [thresh] [step] [kymoX0 kymoX1]
// Decodes every frame (upright, 1/4 size luma), steadies it against a
// reference frame (the middle one), subtracts a per-pixel median background,
// and writes
//   <prefix>_blobs.csv : moving blobs per frame (full-res upright coords),
//                        with each frame's steadying shift
//   <prefix>_trail.png : background with moving pixels coloured by time
//   <prefix>_kymo.png/.csv (with kymoX0 kymoX1): one column per frame, each
//                        row the strongest change in that x band, so a falling
//                        object draws its height against time; viterbi.py
//                        traces it. Written for 1080x1920 portrait iPhone video.
let args = CommandLine.arguments
let url = URL(fileURLWithPath: args[1])
let prefix = args[2]
let thresh = args.count > 3 ? Int(args[3])! : 28
let step = args.count > 4 ? Int(args[4])! : 1
let asset = AVURLAsset(url: url)
let track = asset.tracks(withMediaType: .video)[0]
let reader = try! AVAssetReader(asset: asset)
let out = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange])
out.alwaysCopiesSampleData = false
reader.add(out)
reader.startReading()
let S = 4
var W = 0, H = 0
var frames: [[UInt8]] = []
var times: [Double] = []
while let sb = out.copyNextSampleBuffer() {
    guard let pb = CMSampleBufferGetImageBuffer(sb) else { continue }
    let t = CMSampleBufferGetPresentationTimeStamp(sb).seconds
    if let last = times.last, abs(last - t) < 1e-6 { continue }
    CVPixelBufferLockBaseAddress(pb, .readOnly)
    let rw = CVPixelBufferGetWidthOfPlane(pb, 0)
    let rh = CVPixelBufferGetHeightOfPlane(pb, 0)
    let bpr = CVPixelBufferGetBytesPerRowOfPlane(pb, 0)
    let base = CVPixelBufferGetBaseAddressOfPlane(pb, 0)!.assumingMemoryBound(to: UInt8.self)
    W = rh / S; H = rw / S
    var img = [UInt8](repeating: 0, count: W * H)
    img.withUnsafeMutableBufferPointer { p in
        for Y in 0..<H {
            let rx0 = Y * S
            for X in 0..<W {
                let ry0 = rh - (X + 1) * S
                var sum = 0
                for dy in 0..<S {
                    let row = base + (ry0 + dy) * bpr + rx0
                    for dx in 0..<S { sum += Int(row[dx]) }
                }
                p[Y * W + X] = UInt8(sum / (S * S))
            }
        }
    }
    CVPixelBufferUnlockBaseAddress(pb, .readOnly)
    frames.append(img)
    times.append(t)
}
let N = frames.count
// Steady each frame: coarse search (+-12 at 1/4 of work size), then refine.
let ref = frames[N / 2]
let CW = W / 4, CH = H / 4
func coarse(_ f: [UInt8]) -> [Int] {
    var c = [Int](repeating: 0, count: CW * CH)
    for y in 0..<CH { for x in 0..<CW {
        var s = 0
        for dy in 0..<4 { for dx in 0..<4 { s += Int(f[(y * 4 + dy) * W + x * 4 + dx]) } }
        c[y * CW + x] = s / 16
    }}
    return c
}
let cref = coarse(ref)
var shifts = [(Int, Int)](repeating: (0, 0), count: N)
var fits = [Double](repeating: 0, count: N)
for i in 0..<N {
    let cf = coarse(frames[i])
    var best = Int.max, bx = 0, by = 0
    let CR = 12
    for sy in -CR...CR { for sx in -CR...CR {
        var sad = 0
        for y in (CR + 1)..<(CH - CR - 1) { for x in (CR + 1)..<(CW - CR - 1) {
            sad += abs(cf[(y + sy) * CW + x + sx] - cref[y * CW + x])
        }}
        if sad < best { best = sad; bx = sx; by = sy }
    }}
    var best2 = Int.max, fx = bx * 4, fy = by * 4
    let M = 4 * CR + 6
    frames[i].withUnsafeBufferPointer { f in ref.withUnsafeBufferPointer { r in
        for sy in (by * 4 - 4)...(by * 4 + 4) { for sx in (bx * 4 - 4)...(bx * 4 + 4) {
            var sad = 0, n = 0
            var Y = M
            while Y < H - M { var X = M
                while X < W - M { sad += abs(Int(f[(Y + sy) * W + X + sx]) - Int(r[Y * W + X])); n += 1; X += 2 }
                Y += 2 }
            if sad < best2 { best2 = sad; fx = sx; fy = sy; fits[i] = Double(sad) / Double(n) }
        }}
    }}
    shifts[i] = (fx, fy)
}
func px(_ i: Int, _ X: Int, _ Y: Int) -> Int {
    let x = min(max(X + shifts[i].0, 0), W - 1), y = min(max(Y + shifts[i].1, 0), H - 1)
    return Int(frames[i][y * W + x])
}
// Median background.
var bg = [UInt8](repeating: 0, count: W * H)
var col = [Int](repeating: 0, count: N)
for Y in 0..<H { for X in 0..<W {
    for i in 0..<N { col[i] = px(i, X, Y) }
    col.sort()
    bg[Y * W + X] = UInt8(col[N / 2])
}}
// Blobs per frame.
var csv = "frame,t,shift_x,shift_y,cx,cy,area,mean_diff,sign,bx0,by0,bx1,by1\n"
var stamp = [Int](repeating: -1, count: W * H) // last frame index that marked each pixel
var mask = [Bool](repeating: false, count: W * H)
var seen = [Bool](repeating: false, count: W * H)
var signed = [Int](repeating: 0, count: W * H)
for i in 0..<N {
    for Y in 0..<H { for X in 0..<W {
        let d = px(i, X, Y) - Int(bg[Y * W + X])
        signed[Y * W + X] = d
        mask[Y * W + X] = abs(d) > thresh
        seen[Y * W + X] = false
    }}
    for start in 0..<(W * H) where mask[start] && !seen[start] {
        var stack = [start]; seen[start] = true
        var area = 0, sx = 0, sy = 0, sd = 0, pos = 0
        var x0 = W, y0 = H, x1 = 0, y1 = 0
        while let p = stack.popLast() {
            let x = p % W, y = p / W
            area += 1; sx += x; sy += y; sd += abs(signed[p]); if signed[p] > 0 { pos += 1 }
            x0 = min(x0, x); y0 = min(y0, y); x1 = max(x1, x); y1 = max(y1, y)
            if i % step == 0 { stamp[p] = i }
            for (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)] where nx >= 0 && ny >= 0 && nx < W && ny < H {
                let q = ny * W + nx
                if mask[q] && !seen[q] { seen[q] = true; stack.append(q) }
            }
        }
        if area >= 2 && area <= 1500 {
            let cx = (Double(sx) / Double(area) + 0.5) * Double(S)
            let cy = (Double(sy) / Double(area) + 0.5) * Double(S)
            csv += String(format: "%d,%.4f,%d,%d,%.1f,%.1f,%d,%.1f,%@,%d,%d,%d,%d\n", i, times[i], shifts[i].0, shifts[i].1, cx, cy, area, Double(sd) / Double(area), pos * 2 >= area ? "+" : "-", x0 * S, y0 * S, (x1 + 1) * S, (y1 + 1) * S)
        }
    }
}
try! csv.write(toFile: prefix + "_blobs.csv", atomically: true, encoding: .utf8)
// Kymograph: one column per frame; each row shows the strongest change
// from the background inside the band x0..x1 (full-res), so a falling
// object draws its own height-against-time curve.
if args.count > 6 {
    let kx0 = Int(args[5])! / S, kx1 = Int(args[6])! / S
    let ZX = 3, ZY = 2
    let KW = N * ZX, KH = H * ZY
    var k = [UInt8](repeating: 0, count: KW * KH * 4)
    var kraw = ""
    for i in 0..<N { for Y in 0..<H {
        var bestD = 0
        for X in kx0...kx1 {
            let d = px(i, X, Y) - Int(bg[Y * W + X])
            if abs(d) > abs(bestD) { bestD = d }
        }
        kraw += "\(bestD)" + (Y == H - 1 ? "\n" : ",")
        let v = UInt8(max(0, min(255, 128 + bestD * 2)))
        for zy in 0..<ZY { for zx in 0..<ZX {
            let o = ((Y * ZY + zy) * KW + i * ZX + zx) * 4
            k[o] = v; k[o + 1] = v; k[o + 2] = v; k[o + 3] = 255
        }}
    }}
    // second ticks along the top and bottom
    for i in 0..<N where i % 30 == 0 { for y in 0..<14 { for zx in 0..<ZX {
        for yy in [y, KH - 1 - y] { let o = (yy * KW + i * ZX + zx) * 4; k[o] = 255; k[o + 1] = 60; k[o + 2] = 60 }
    }}}
    try! kraw.write(toFile: prefix + "_kymo.csv", atomically: true, encoding: .utf8)
    let kctx = CGContext(data: &k, width: KW, height: KH, bitsPerComponent: 8, bytesPerRow: KW * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let kd = CGImageDestinationCreateWithURL(URL(fileURLWithPath: prefix + "_kymo.png") as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(kd, kctx.makeImage()!, nil)
    CGImageDestinationFinalize(kd)
}
// Trail image, 2x size: grey background, moving pixels coloured by time.
let Z = 2
let OW = W * Z, OH = H * Z
var rgba = [UInt8](repeating: 255, count: OW * OH * 4)
for Y in 0..<OH { for X in 0..<OW {
    let p = (Y / Z) * W + X / Z
    let o = (Y * OW + X) * 4
    let g = UInt8(Double(bg[p]) * 0.55)
    var r = g, gg = g, b = g
    if stamp[p] >= 0 {
        let h = Double(stamp[p]) / Double(max(N - 1, 1)) // 0..1 hue sweep red->yellow->green->cyan->blue
        let hh = h * 4
        let k = hh - floor(hh)
        switch Int(hh) {
        case 0: r = 255; gg = UInt8(255 * k); b = 0
        case 1: r = UInt8(255 * (1 - k)); gg = 255; b = 0
        case 2: r = 0; gg = 255; b = UInt8(255 * k)
        default: r = 0; gg = UInt8(255 * (1 - k)); b = 255
        }
    }
    rgba[o] = r; rgba[o + 1] = gg; rgba[o + 2] = b; rgba[o + 3] = 255
}}
let cs = CGColorSpaceCreateDeviceRGB()
let ctx = CGContext(data: &rgba, width: OW, height: OH, bitsPerComponent: 8, bytesPerRow: OW * 4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
let img = ctx.makeImage()!
let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: prefix + "_trail.png") as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, img, nil)
CGImageDestinationFinalize(dest)
let maxShift = shifts.map { max(abs($0.0), abs($0.1)) }.max() ?? 0
print("\(url.lastPathComponent): \(N) frames, max steadying shift \(maxShift * S)px full-res, worst residual \(String(format: "%.1f", fits.max() ?? 0)), median residual \(String(format: "%.1f", fits.sorted()[N/2]))")
