import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
// vsheet <out.png> <cols> <cellW> <files...>  (keeps aspect of first image)
let a = CommandLine.arguments
let out = a[1], cols = Int(a[2])!, cw = Int(a[3])!
let files = Array(a.dropFirst(4))
func load(_ f: String) -> CGImage? { guard let s = CGImageSourceCreateWithURL(URL(fileURLWithPath: f) as CFURL, nil) else { return nil }; return CGImageSourceCreateImageAtIndex(s, 0, nil) }
let first = load(files[0])!
let ch = cw * first.height / first.width
let rows = (files.count + cols - 1) / cols
let W = cols * cw, H = rows * ch
let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.setFillColor(CGColor(red: 0.1, green: 0.1, blue: 0.1, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
for (i, f) in files.enumerated() {
    guard let im = load(f) else { continue }
    let c = i % cols, r = i / cols
    ctx.draw(im, in: CGRect(x: c * cw + 1, y: H - (r + 1) * ch + 1, width: cw - 2, height: ch - 2))
}
let dst = CGImageDestinationCreateWithURL(URL(fileURLWithPath: out) as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dst, ctx.makeImage()!, nil); CGImageDestinationFinalize(dst)
