// Run from the repository root with swift tools/render_ribbon_icon.swift.
// These are the vector paths of the approved bookmark and cross, in a 100-unit square.
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let folder = URL(fileURLWithPath: "BibleApp/BibleApp/Assets.xcassets/RibbonIcon.appiconset")
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
let ribbon = [(28,0),(72,0),(72,85),(50,72),(28,85)]
let cross = [(46,21),(46,33),(36,33),(36,41),(46,41),(46,60),(54,60),(54,41),(64,41),(64,33),(54,33),(54,21)]
let edge = [(28,0),(31,0),(31,83),(28,85)]

for style in ["Default", "Dark", "Tinted"] {
    let gray = style == "Tinted"
    let space = CGColorSpace(name: gray ? CGColorSpace.genericGrayGamma2_2 : CGColorSpace.sRGB)!
    let alpha: CGImageAlphaInfo = gray ? .none : (style == "Dark" ? .premultipliedLast : .noneSkipLast)
    let ctx = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8,
                        bytesPerRow: 0, space: space, bitmapInfo: alpha.rawValue)!
    ctx.translateBy(x: 0, y: 1024)
    ctx.scaleBy(x: 10.24, y: -10.24)
    func color(_ value: Int) -> CGColor {
        let rgb = [16, 8, 0].map { CGFloat((value >> $0) & 255) / 255 }
        return CGColor(colorSpace: space, components: (gray ? [rgb[0]] : rgb) + [1])!
    }
    func polygon(_ points: [(Int,Int)]) {
        ctx.addLines(between: points.map { CGPoint(x: $0.0, y: $0.1) })
        ctx.closePath()
    }
    if style != "Dark" {
        let colors = gray ? [0x343434, 0x101010] : [0xad4b3d, 0x6e1c1e]
        let gradient = CGGradient(colorsSpace: space, colors: colors.map(color) as CFArray, locations: nil)!
        ctx.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 30, y: 100),
                               options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }
    polygon(ribbon)
    polygon(cross)
    ctx.setFillColor(color(gray ? 0xffffff : (style == "Dark" ? 0xef8273 : 0xfff5dd)))
    ctx.fillPath(using: .evenOdd)
    polygon(edge)
    ctx.setFillColor(color(gray ? 0xbababa : (style == "Dark" ? 0xffc98d : 0xefcd88)))
    ctx.fillPath()
    let url = folder.appendingPathComponent(style + ".png")
    let png = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(png, ctx.makeImage()!, nil)
    precondition(CGImageDestinationFinalize(png))
}
