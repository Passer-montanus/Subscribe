import AppKit
import CoreImage
import SwiftUI

// All views use fake profiles. No login Keychain, provider, or general clipboard access.
@main struct InterfaceChecks {
  @MainActor static func waitFor(_ predicate: () -> Bool) {
    let stop = Date().addingTimeInterval(5)
    while !predicate() && Date() < stop {
      RunLoop.current.run(until: Date().addingTimeInterval(0.01))
    }
    precondition(predicate())
  }

  @MainActor static func render<Content: View>(_ content: Content, name: String, dark: Bool = false)
    throws
  {
    let app = NSApplication.shared
    app.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
    let view = NSHostingView(
      rootView: content.background(Color(nsColor: .windowBackgroundColor)).environment(
        \.colorScheme, dark ? .dark : .light))
    let win = NSWindow(
      contentRect: NSRect(origin: .zero, size: view.fittingSize), styleMask: [.titled, .closable],
      backing: .buffered, defer: false)
    win.appearance = app.appearance
    win.isReleasedWhenClosed = false
    view.wantsLayer = true
    win.contentView = view
    view.layoutSubtreeIfNeeded()
    win.displayIfNeeded()
    RunLoop.current.run(until: Date().addingTimeInterval(0.15))
    let bounds = view.bounds
    precondition(bounds.width > 0 && bounds.width <= 900 && bounds.height <= 660)
    guard let bitmap = view.bitmapImageRepForCachingDisplay(in: bounds) else { exit(5) }
    NSGraphicsContext.saveGraphicsState()
    let gc = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.current = gc
    gc.cgContext.translateBy(x: 0, y: bounds.height)
    gc.cgContext.scaleBy(x: 1, y: -1)
    view.layer?.render(in: gc.cgContext)
    NSGraphicsContext.restoreGraphicsState()
    let data = bitmap.representation(using: .png, properties: [:])!
    try data.write(to: URL(fileURLWithPath: ".build/\(name).png"))
    win.close()
  }

  @MainActor static func main() throws {
    let app = NSApplication.shared
    app.setActivationPolicy(.prohibited)
    let board = NSPasteboard(name: .init("subscribe.tests.\(UUID().uuidString)"))
    defer { board.releaseGlobally() }
    let logo = NSImage(contentsOfFile: ".build/Icon.png")!
    let language = L("en", "zh")
    let unit: Int64 = 1_073_741_824
    let mock = Services(
      read: { _ in nil }, save: { _, _ in }, remove: { _ in },
      fetch: { p in
        if p.url.hasSuffix("missing") { throw TrafficError.noHeader }
        let small = p.url.hasSuffix("travel")
        return Usage(
          upload: (small ? 2 : 6) * unit, download: (small ? 4 : 10) * unit,
          total: (small ? 24 : 40) * unit, expiry: nil, checkedAt: Date())
      })
    let manager = Manager(services: mock, defaults: nil)
    manager.frequency = .manual
    manager.start()
    waitFor { !manager.busy }
    precondition(manager.profiles.isEmpty && !manager.canUse)
    try render(Dashboard(manager: manager, logo: logo), name: "empty-" + language)
    try render(Editor(manager: manager, provider: .first), name: "settings-" + language)

    let base = "https://example.com/"
    let links = Dictionary(
      uniqueKeysWithValues: Client.allCases.dropFirst().map { ($0.rawValue, base + $0.rawValue) })
    let one = Profile(name: L("Travel", "旅行"), url: base + "travel", variants: links)
    let two = Profile(name: L("Home", "家庭"), url: base + "home")
    func apply(_ p: Provider, _ profile: Profile?) {
      var done = false
      Task {
        do {
          try await manager.replace(p, with: profile)
          done = true
        } catch { preconditionFailure("Fixture could not be stored") }
      }
      waitFor { done && !manager.busy }
    }
    apply(.first, one)
    apply(.second, two)
    precondition(manager.status[.first]?.usage?.left == 18 * unit)
    precondition(manager.status[.second]?.usage?.left == 24 * unit)
    try render(Dashboard(manager: manager, logo: logo), name: "dashboard-" + language)
    try render(Editor(manager: manager, provider: .first), name: "edit-" + language)
    var count = 0
    for client in Client.allCases {
      manager.client = client
      precondition(manager.expires == nil)
      manager.copy(to: board)
      let expected = one.link(client)!
      precondition(
        board.string(forType: .string) == expected
          && board.types!.contains(.init("org.nspasteboard.ConcealedType")))
      manager.toggleQR()
      let img = manager.qrImage()!
      for n in [202, 404] {
        let ctx = CGContext(
          data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: 0,
          space: CGColorSpaceCreateDeviceRGB(),
          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.interpolationQuality = .none
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: n, height: n))
        let det = CIDetector(
          ofType: CIDetectorTypeQRCode, context: QR.context,
          options: [CIDetectorAccuracy: CIDetectorAccuracyHigh])!
        let match = det.features(in: CIImage(cgImage: ctx.makeImage()!)).compactMap {
          ($0 as? CIQRCodeFeature)?.messageString
        }
        precondition(match == [expected])
        count += 1
      }
    }
    manager.provider = .second
    precondition(manager.expires == nil && manager.selectedURL == two.url)
    manager.client = .android
    precondition(manager.client == .original)
    try render(Dashboard(manager: manager, logo: logo), name: "dark-" + language, dark: true)
    apply(.second, Profile(name: "Sample", url: base + "missing"))
    precondition(
      manager.canUse && manager.status[.second]?.problem != nil
        && manager.status[.second]?.usage == nil)
    apply(.second, nil)
    precondition(
      manager.selectedURL == nil && manager.status[.second]?.problem == nil
        && manager.profiles[.first] == one)
    _ = PrivateCopy.write("synthetic", to: board, seconds: 0.05)
    waitFor { board.string(forType: .string) == nil }
    _ = PrivateCopy.write("synthetic", to: board, seconds: 0.05)
    board.clearContents()
    board.setString("newer", forType: .string)
    RunLoop.current.run(until: Date().addingTimeInterval(0.18))
    precondition(board.string(forType: .string) == "newer")
    print("Passed", language, "UI, two independent profiles, clipboard and", count, "QR readbacks")
  }
}
