import AVFoundation
import Foundation
for p in CommandLine.arguments.dropFirst() {
    let a = AVURLAsset(url: URL(fileURLWithPath: p))
    let tr = a.tracks(withMediaType: .video)[0]
    print(p)
    print(" duration", a.duration.seconds, "nominalFPS", tr.nominalFrameRate, "minFrameDur", tr.minFrameDuration.seconds)
    print(" size", tr.naturalSize, "transform", tr.preferredTransform)
    for m in a.metadata { print(" meta", m.commonKey?.rawValue ?? m.identifier?.rawValue ?? "?", m.stringValue ?? m.value as Any) }
    // count samples and timing
    let r = try! AVAssetReader(asset: a)
    let o = AVAssetReaderTrackOutput(track: tr, outputSettings: nil)
    r.add(o); r.startReading()
    var ts: [Double] = []
    while let sb = o.copyNextSampleBuffer() { if CMSampleBufferGetNumSamples(sb) > 0 { ts.append(CMSampleBufferGetPresentationTimeStamp(sb).seconds) } }
    ts.sort()
    var ds: [Double] = []
    for i in 1..<ts.count { ds.append(ts[i]-ts[i-1]) }
    let hist = Dictionary(grouping: ds.map { (($0*10000).rounded()/10) }, by: { $0 }).mapValues { $0.count }.sorted { $0.value > $1.value }.prefix(6)
    print(" frames", ts.count, "first", ts.first!, "last", ts.last!, "frame gaps ms", hist)
    // time-mapping (slo-mo) segments
    for t in a.tracks { print(" track", t.mediaType.rawValue, "segments", t.segments.count) }
    for (i, s) in tr.segments.prefix(8).enumerated() { print("  seg", i, s.timeMapping.source.start.seconds, s.timeMapping.source.duration.seconds, "->", s.timeMapping.target.start.seconds, s.timeMapping.target.duration.seconds) }
}
