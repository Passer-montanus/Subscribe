import AppKit
import Foundation

// Run from Subscribe with: swift Tools/Icon.swift
// All paths are normalised to a 1024-point square, y increasing upwards.
let output = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
  .appendingPathComponent(".build", isDirectory: true)
let work = output.appendingPathComponent("IconWork", isDirectory: true)
let iconset = work.appendingPathComponent("Subscribe.iconset", isDirectory: true)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
let rgb = CGColorSpace(name: CGColorSpace.sRGB)!

func color(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
  CGColor(
    colorSpace: rgb,
    components: [
      CGFloat((hex >> 16) & 255) / 255, CGFloat((hex >> 8) & 255) / 255,
      CGFloat(hex & 255) / 255, alpha,
    ])!
}

func gradient(_ colors: [CGColor], _ stops: [CGFloat]? = nil) -> CGGradient {
  CGGradient(colorsSpace: rgb, colors: colors as CFArray, locations: stops)!
}

let extend: CGGradientDrawingOptions = [.drawsBeforeStartLocation, .drawsAfterEndLocation]

func surface(_ inset: CGFloat = 0) -> CGPath {
  // Continuous corners, with a small straight section along each side.
  let outline = CGMutablePath()
  let half: CGFloat = 412 - inset
  for side in 0..<4 {
    let t = CGAffineTransform(translationX: 512, y: 512)
      .rotated(by: .pi * CGFloat(side) / 2).scaledBy(x: half, y: half)
    func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y).applying(t) }
    if side == 0 { outline.move(to: p(0, -1)) }
    outline.addLine(to: p(0.408, -1))
    outline.addCurve(to: p(0.890, -0.890), control1: p(0.689, -1), control2: p(0.799, -0.981))
    outline.addCurve(to: p(1, -0.408), control1: p(0.981, -0.799), control2: p(1, -0.689))
    outline.addLine(to: p(1, 0))
  }
  outline.closeSubpath()
  return outline
}

func draw(_ c: CGContext, size: Int) {
  let small = size <= 32
  let outline = surface()
  c.saveGState()
  c.setShadow(offset: CGSize(width: 0, height: -11), blur: 22, color: color(0x06072F, 0.31))
  c.addPath(outline)
  c.setFillColor(color(0x2030A9))
  c.fillPath()
  c.restoreGState()
  c.saveGState()
  c.addPath(outline)
  c.clip()
  c.drawLinearGradient(
    gradient(
      [color(0x5170F9), color(0x3045CD), color(0x252396), color(0x10104D)],
      [0, 0.32, 0.67, 1]),
    start: CGPoint(x: 420, y: 939), end: CGPoint(x: 640, y: 96), options: extend)
  func glow(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ hex: Int, _ alpha: CGFloat) {
    let p = CGPoint(x: x, y: y)
    c.drawRadialGradient(
      gradient([color(hex, alpha), color(hex, 0)]),
      startCenter: p, startRadius: 0, endCenter: p, endRadius: radius, options: [])
  }
  glow(122, 310, 540, 0x0068ED, 0.72)
  glow(880, 580, 545, 0x4724BE, 0.46)
  glow(175, 900, 448, 0x52B2FE, 0.47)
  if !small {
    c.addPath(outline)
    c.addPath(surface(4))
    c.clip(using: .evenOdd)
    c.drawLinearGradient(
      gradient([color(0xFFFFFF, 0.56), color(0xEBF4FF, 0.12), color(0x020034, 0.42)]),
      start: CGPoint(x: 433, y: 928), end: CGPoint(x: 566, y: 103), options: extend)
  }
  c.restoreGState()

  c.saveGState()
  c.translateBy(x: 512, y: 512)
  c.rotate(by: .pi * 54 / 180)
  let weight: CGFloat = small ? 94 : 87
  func ring(_ isMint: Bool, _ border: CGFloat = 0, shift: CGFloat = 0) -> CGPath {
    let dx: CGFloat = isMint ? -140 : 140
    let dy: CGFloat = isMint ? 58 : -58
    let path = CGPath(
      roundedRect: CGRect(x: dx - 224, y: dy - 126 + shift, width: 448, height: 252),
      cornerWidth: 126, cornerHeight: 126, transform: nil)
    return path.copy(
      strokingWithWidth: weight + border, lineCap: .round, lineJoin: .round, miterLimit: 2)
  }
  func renderRing(_ mint: Bool, castShadow: Bool = true) {
    let outline = ring(mint)
    c.saveGState()
    if !small && castShadow {
      c.setShadow(offset: CGSize(width: 0, height: -15), blur: 24, color: color(0x060E48, 0.46))
    }
    if castShadow {
      c.addPath(outline)
      c.setFillColor(color(mint ? 0x009CAD : 0xABBDF8))
      c.fillPath()
    }
    c.restoreGState()
    c.saveGState()
    c.addPath(outline)
    c.clip()
    let palette =
      mint
      ? [color(0xB9FCFF), color(0x63F3DF), color(0x16D8D4), color(0x0CA5DE)]
      : [color(0xFFFFFF), color(0xFAFFFF), color(0xDEEEFF), color(0xADC1FB)]
    c.drawLinearGradient(
      gradient(palette, [0, 0.34, 0.76, 1]),
      start: CGPoint(x: mint ? 5 : 290, y: mint ? 197 : 109),
      end: CGPoint(x: mint ? -333 : -51, y: mint ? -85 : -200), options: extend)
    if !small {
      c.addPath(outline)
      c.addPath(ring(mint, -6, shift: -3))
      c.clip(using: .evenOdd)
      c.drawLinearGradient(
        gradient([color(0xFFFFFF, 0.8), color(0xFFFFFF, 0.09)]),
        start: CGPoint(x: 0, y: 200), end: CGPoint(x: 0, y: -135), options: extend)
    }
    c.restoreGState()
  }
  func crossing(_ frontMint: Bool) {
    c.saveGState()
    c.addPath(ring(!frontMint))
    c.clip()
    c.setShadow(
      offset: CGSize(width: 0, height: -5), blur: small ? 8 : 16, color: color(0x04194C, 0.45))
    c.addPath(ring(frontMint, small ? 26 : 15))
    c.setFillColor(color(0x1A2E87, small ? 0.94 : 0.73))
    c.fillPath()
    c.restoreGState()
  }
  renderRing(true)
  crossing(false)
  renderRing(false)
  // Reverse the stacking order at the second intersection only.
  c.saveGState()
  c.setShouldAntialias(false)
  c.move(to: CGPoint(x: -520, y: 520))
  c.addLine(to: CGPoint(x: 520, y: 520))
  c.addLine(to: CGPoint(x: 520, y: -520))
  c.closePath()
  c.clip()
  c.setShouldAntialias(true)
  crossing(true)
  renderRing(true, castShadow: false)
  c.restoreGState()
  c.restoreGState()
}

func makePNG(_ width: Int) -> Data {
  let scale = width < 128 ? 8 : 2
  let side = width * scale
  let source = CGContext(
    data: nil, width: side, height: side, bitsPerComponent: 8,
    bytesPerRow: side * 4, space: rgb, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  source.scaleBy(x: CGFloat(side) / 1024, y: CGFloat(side) / 1024)
  draw(source, size: width)
  let dest = CGContext(
    data: nil, width: width, height: width, bitsPerComponent: 8,
    bytesPerRow: width * 4, space: rgb, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  dest.interpolationQuality = .high
  dest.draw(source.makeImage()!, in: CGRect(x: 0, y: 0, width: width, height: width))
  return NSBitmapImageRep(cgImage: dest.makeImage()!).representation(using: .png, properties: [:])!
}

var pngs: [Int: Data] = [:]
for pointSize in [16, 32, 128, 256, 512] {
  for scale in [1, 2] {
    let pixels = pointSize * scale
    if pngs[pixels] == nil { pngs[pixels] = makePNG(pixels) }
    let leaf = "icon_\(pointSize)x\(pointSize)" + (scale == 2 ? "@2x" : "") + ".png"
    try pngs[pixels]!.write(to: iconset.appendingPathComponent(leaf), options: .atomic)
  }
}
try pngs[1024]!.write(to: output.appendingPathComponent("Icon.png"), options: .atomic)
let converter = Process()
converter.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
converter.arguments = [
  "-c", "icns", iconset.path, "-o", output.appendingPathComponent("Icon.icns").path,
]
try converter.run()
converter.waitUntilExit()
guard converter.terminationStatus == 0 else { exit(converter.terminationStatus) }
