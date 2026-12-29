import AppKit
import SwiftUI

@MainActor
final class AppController: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
  private let manager = Manager()
  private var window: NSWindow!
  private var item: NSStatusItem!
  private var wasShown = false

  func applicationDidFinishLaunching(_ note: Notification) {
    let w = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 900, height: 650),
      styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
    w.title = "Subscribe"
    w.titleVisibility = .hidden
    w.titlebarAppearsTransparent = true
    w.backgroundColor = NSColor(name: nil) { a in
      if a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
        return NSColor(srgbRed: 0.098, green: 0.108, blue: 0.128, alpha: 1)
      }
      return NSColor(srgbRed: 0.956, green: 0.963, blue: 0.979, alpha: 1)
    }
    w.delegate = self
    w.isReleasedWhenClosed = false
    w.isRestorable = false
    w.contentView = NSHostingView(
      rootView: Dashboard(manager: manager, logo: NSApp.applicationIconImage))
    w.center()
    w.setFrameAutosaveName("SubscribeMain")
    window = w
    setupMenu()
    item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    item.button?.image = NSImage(
      systemSymbolName: "link.circle", accessibilityDescription: "Subscribe")
    let menu = NSMenu()
    menu.delegate = self
    item.menu = menu
    item.button?.toolTip = "Subscribe"
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(wake), name: NSWorkspace.didWakeNotification, object: nil)
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(conceal), name: NSWorkspace.willSleepNotification, object: nil)
    openWindow()
    manager.start()
  }

  @objc private func wake() {
    manager.hideQR()
    manager.checkDue()
  }
  @objc private func conceal() { manager.hideQR() }
  func applicationDidBecomeActive(_ notification: Notification) {
    if wasShown { manager.checkDue() }
  }
  func applicationDidResignActive(_ notification: Notification) { manager.hideQR() }
  func applicationDidHide(_ note: Notification) { manager.hideQR() }
  func windowWillClose(_ notification: Notification) { manager.resetSensitiveUI() }
  func windowWillMiniaturize(_ notification: Notification) { manager.hideQR() }
  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    openWindow()
    return true
  }
  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
  @objc func openWindow() {
    if window.isMiniaturized { window.deminiaturize(nil) }
    window.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
    wasShown = true
    manager.checkDue()
  }
  @objc func openSource(_ sender: NSMenuItem) {
    guard let p = Provider(rawValue: sender.representedObject as? String ?? "") else { return }
    guard manager.editing == nil else {
      openWindow()
      return
    }
    manager.provider = p
    openWindow()
  }
  @objc func updateNow() { manager.refresh() }
  @objc func copyLink() { manager.copy() }
  @objc func quit() { NSApp.terminate(nil) }
  @objc func closeWindow() { window.performClose(nil) }
  @objc func minimizeWindow() { window.performMiniaturize(nil) }
  private func summaries() -> [String] {
    Provider.allCases.map { p in
      let state = manager.status[p]
      if let u = state?.usage {
        let suffix = state?.problem != nil ? L("  ·  Previous", "  ·  上次数据") : ""
        return manager.title(p) + "   " + Usage.amount(u.left) + L(" GiB left", " GiB 剩余") + suffix
      }
      let message =
        state?.problem ?? (state?.working == true ? L("Checking…", "正在读取…") : L("Set up", "添加订阅"))
      return manager.title(p) + "   " + message
    }
  }
  @discardableResult private func add(
    _ text: String, _ key: String, _ action: Selector, to m: NSMenu
  ) -> NSMenuItem {
    let row = m.addItem(withTitle: text, action: action, keyEquivalent: key)
    row.target = self
    return row
  }
  func menuNeedsUpdate(_ menu: NSMenu) {
    menu.removeAllItems()
    add(L("Open Subscribe", "打开 Subscribe"), "", #selector(openWindow), to: menu)
    menu.addItem(.separator())
    for (p, text) in zip(Provider.allCases, summaries()) {
      let row = add(text, "", #selector(openSource(_:)), to: menu)
      row.representedObject = p.rawValue
      row.image = NSImage(systemSymbolName: p.symbol, accessibilityDescription: nil)
    }
    menu.addItem(.separator())
    add(
      manager.busy ? L("Refreshing…", "正在刷新…") : L("Refresh All", "刷新全部"), "", #selector(updateNow),
      to: menu)
    add(L("Quit Subscribe", "退出 Subscribe"), "", #selector(quit), to: menu)
  }
  private func setupMenu() {
    let bar = NSMenu()
    func group(_ title: String) -> NSMenu {
      let entry = bar.addItem(withTitle: title, action: nil, keyEquivalent: "")
      let m = NSMenu(title: title)
      entry.submenu = m
      return m
    }
    let app = group("Subscribe")
    add(L("Open Subscribe", "打开 Subscribe"), "", #selector(openWindow), to: app)
    app.addItem(.separator())
    app.addItem(
      withTitle: L("Hide Subscribe", "隐藏 Subscribe"), action: #selector(NSApplication.hide(_:)),
      keyEquivalent: "h")
    add(L("Quit Subscribe", "退出 Subscribe"), "q", #selector(quit), to: app)
    let edit = group(L("Edit", "编辑"))
    for (label, action, key) in [
      (L("Undo", "撤销"), "undo:", "z"),
      (L("Cut", "剪切"), "cut:", "x"),
      (L("Copy", "复制"), "copy:", "c"),
      (L("Paste", "粘贴"), "paste:", "v"),
      (L("Select All", "全选"), "selectAll:", "a"),
    ] {
      edit.addItem(withTitle: label, action: NSSelectorFromString(action), keyEquivalent: key)
    }
    let items = group(L("Subscription", "订阅"))
    add(L("Copy link", "复制链接"), "c", #selector(copyLink), to: items).keyEquivalentModifierMask = [
      .command, .shift,
    ]
    add(L("Refresh All", "刷新全部"), "r", #selector(updateNow), to: items)
    let win = group(L("Window", "窗口"))
    add(L("Show Window", "显示主窗口"), "1", #selector(openWindow), to: win)
    add(L("Minimize", "最小化"), "m", #selector(minimizeWindow), to: win)
    add(L("Close Window", "关闭窗口"), "w", #selector(closeWindow), to: win)
    NSApp.mainMenu = bar
  }
}

@main struct Subscribe {
  @MainActor static func main() {
    umask(0o077)
    let app = NSApplication.shared
    let delegate = AppController()
    app.setActivationPolicy(.regular)
    app.delegate = delegate
    withExtendedLifetime(delegate) { app.run() }
  }
}
