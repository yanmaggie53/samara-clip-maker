import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
// sheet <out.png> <cols> <cellW> <files...>
let a = CommandLine.arguments
let out = a[1], cols = Int(a[2])!, cw = Int(a[3])!
let files = Array(a.dropFirst(4))
let ch = cw * 3 / 4, lab = 14
let rows = (files.count + cols - 1) / cols
let W = cols * cw, H = rows * (ch + lab)
let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.setFillColor(CGColor(red: 0.1, green: 0.1, blue: 0.1, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
for (i, f) in files.enumerated() {
    guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: f) as CFURL, nil), let im = CGImageSourceCreateImageAtIndex(src, 0, nil) else { continue }
    let c = i % cols, r = i / cols
    let x = c * cw, y = H - (r + 1) * (ch + lab)
    ctx.draw(im, in: CGRect(x: x + 1, y: y + 1, width: cw - 2, height: ch - 2))
    // index tick marks: draw label bar
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    let n = Int(URL(fileURLWithPath: f).deletingPathExtension().lastPathComponent.split(separator: "_").last!)!
    // draw number as small bars (tens and ones)
    for k in 0..<(n / 10) { ctx.fill(CGRect(x: x + 3 + k * 5, y: y + ch + 3, width: 3, height: 8)) }
    ctx.setFillColor(CGColor(red: 1, green: 0.5, blue: 0.2, alpha: 1))
    for k in 0..<(n % 10) { ctx.fill(CGRect(x: x + cw - 6 - k * 5, y: y + ch + 3, width: 3, height: 8)) }
}
let dst = CGImageDestinationCreateWithURL(URL(fileURLWithPath: out) as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dst, ctx.makeImage()!, nil); CGImageDestinationFinalize(dst)
