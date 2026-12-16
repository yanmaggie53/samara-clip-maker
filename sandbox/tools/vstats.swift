import AVFoundation
import Foundation
// vstats <movie>: per frame t, mean luma, brightest-box luma, frame-to-frame mean abs diff (1/8 res)
let a = CommandLine.arguments
let asset = AVURLAsset(url: URL(fileURLWithPath: a[1]))
let tr = asset.tracks(withMediaType: .video)[0]
let r = try! AVAssetReader(asset: asset)
let o = AVAssetReaderTrackOutput(track: tr, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange])
r.add(o); r.startReading()
let S = 8
var prev: [Int] = []
var frames: [[Int]] = []
var ts: [Double] = []
var W = 0, H = 0
while let sb = o.copyNextSampleBuffer() {
    guard let pb = CMSampleBufferGetImageBuffer(sb) else { continue }
    ts.append(CMSampleBufferGetPresentationTimeStamp(sb).seconds)
    CVPixelBufferLockBaseAddress(pb, .readOnly)
    let rw = CVPixelBufferGetWidthOfPlane(pb, 0), rh = CVPixelBufferGetHeightOfPlane(pb, 0), bpr = CVPixelBufferGetBytesPerRowOfPlane(pb, 0)
    let base = CVPixelBufferGetBaseAddressOfPlane(pb, 0)!.assumingMemoryBound(to: UInt8.self)
    W = rw / S; H = rh / S
    var img = [Int](repeating: 0, count: W * H)
    for y in 0..<H { for x in 0..<W {
        var s = 0
        for dy in 0..<S { let row = base + (y * S + dy) * bpr + x * S; for dx in 0..<S { s += Int(row[dx]) } }
        img[y * W + x] = s / (S * S)
    }}
    CVPixelBufferUnlockBaseAddress(pb, .readOnly)
    frames.append(img)
}
// lamp: pixels that are bright in the median... use per-pixel temporal mean, choose top 0.5% brightest
let N = frames.count
var mean = [Double](repeating: 0, count: W * H)
for f in frames { for i in 0..<(W*H) { mean[i] += Double(f[i]) / Double(N) } }
let thr = mean.sorted()[Int(Double(W*H) * 0.995)]
let lamp = (0..<(W*H)).filter { mean[$0] >= thr }
print("t,mean,lamp,diff")
for i in 0..<N {
    let f = frames[i]
    let m = Double(f.reduce(0, +)) / Double(W*H)
    let l = Double(lamp.map { f[$0] }.reduce(0, +)) / Double(lamp.count)
    var d = 0.0
    if i > 0 { d = Double(zip(f, frames[i-1]).map { abs($0 - $1) }.reduce(0, +)) / Double(W*H) }
    print(String(format: "%.4f,%.2f,%.2f,%.3f", ts[i], m, l, d))
}
