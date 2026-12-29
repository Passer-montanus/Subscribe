import AppKit
import CoreImage
import CoreImage.CIFilterBuiltins

enum QR {
  static let context = CIContext(options: [.useSoftwareRenderer: true])
  static func make(_ str: String) -> CGImage? {
    let generator = CIFilter.qrCodeGenerator()
    generator.message = Data(str.utf8)
    generator.correctionLevel = "M"
    guard let code = generator.outputImage else { return nil }
    let rect = code.extent.insetBy(dx: -5, dy: -5)
    let padded = code.composited(over: CIImage(color: .white).cropped(to: rect))
    let scaled = padded.transformed(by: CGAffineTransform(scaleX: 12, y: 12))
    return context.createCGImage(scaled, from: scaled.extent)
  }
}

@MainActor enum PrivateCopy {
  static func write(
    _ string: String, to board: NSPasteboard = .general, seconds: TimeInterval = 120
  ) -> Bool {
    let item = NSPasteboardItem()
    item.setString(string, forType: .string)
    for type in ["org.nspasteboard.ConcealedType", "org.nspasteboard.TransientType"] {
      item.setData(Data(), forType: NSPasteboard.PasteboardType(type))
    }
    board.clearContents()
    guard board.writeObjects([item]) else { return false }
    let id = board.changeCount
    DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
      if board.changeCount == id { board.clearContents() }
    }
    return true
  }
}
