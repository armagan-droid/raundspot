// Draws the placeholder app icon (specs/02 "Dağıtım"): 1024×1024, opaque, no text or brand.
// Usage: swift scripts/release/make-placeholder-icon.swift App/Assets.xcassets/AppIcon.appiconset/icon-1024.png
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let out = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon-1024.png")
let n = 1024
let space = CGColorSpace(name: CGColorSpace.sRGB)!
// noneSkipLast: no alpha channel, as App Store Connect requires
let ctx = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> CGColor { CGColor(colorSpace: space, components: [r, g, b, 1])! }

// background: near black with a slight vertical gradient
let gradient = CGGradient(colorsSpace: space, colors: [color(0.10, 0.11, 0.14), color(0.03, 0.03, 0.05)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: CGFloat(n)), end: .zero, options: [])

let c = CGPoint(x: 512, y: 512)
// the ring: a round
ctx.setStrokeColor(color(0.86, 0.16, 0.18))
ctx.setLineWidth(56)
ctx.addEllipse(in: CGRect(x: c.x - 330, y: c.y - 330, width: 660, height: 660))
ctx.strokePath()
// a head slipping off the centre line, with its path
ctx.setStrokeColor(color(0.95, 0.95, 0.95).copy(alpha: 1)!)
ctx.setLineWidth(34)
ctx.setLineCap(.round)
ctx.move(to: CGPoint(x: c.x, y: c.y - 170))
ctx.addQuadCurve(to: CGPoint(x: c.x - 150, y: c.y + 120), control: CGPoint(x: c.x - 10, y: c.y + 40))
ctx.strokePath()
ctx.setFillColor(color(0.95, 0.95, 0.95))
ctx.fillEllipse(in: CGRect(x: c.x - 150 - 70, y: c.y + 120 - 10, width: 140, height: 140))
ctx.setStrokeColor(color(0.86, 0.16, 0.18))
ctx.setLineWidth(10)
ctx.setLineDash(phase: 0, lengths: [24, 18])
ctx.move(to: CGPoint(x: c.x, y: c.y - 230))
ctx.addLine(to: CGPoint(x: c.x, y: c.y + 260))
ctx.strokePath()

let image = ctx.makeImage()!
let dest = CGImageDestinationCreateWithURL(out as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, image, nil)
guard CGImageDestinationFinalize(dest) else { fatalError("could not write \(out.path)") }
print("wrote \(out.path)")
