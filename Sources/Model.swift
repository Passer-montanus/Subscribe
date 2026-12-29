import AppKit
import SwiftUI

func L(_ english: String, _ chinese: String) -> String {
  Locale.preferredLanguages.first?.hasPrefix("zh") == true ? chinese : english
}

enum Frequency: Int, CaseIterable, Identifiable {
  case minute = 60
  case five = 300
  case fifteen = 900
  case manual = 0
  var id: Int { rawValue }
  var name: String {
    switch self {
    case .minute: return L("Every minute", "每分钟更新")
    case .five: return L("Every 5 minutes", "每 5 分钟更新")
    case .fifteen: return L("Every 15 minutes", "每 15 分钟更新")
    case .manual: return L("Manual", "手动更新")
    }
  }
}

extension Provider {
  var placeholder: String {
    self == .first ? L("Subscription 1", "订阅一") : L("Subscription 2", "订阅二")
  }
  var symbol: String { self == .first ? "network" : "circle.hexagongrid.fill" }
}

extension Client {
  var title: String {
    switch self {
    case .original: return L("Original link", "原始订阅")
    case .clash: return "Clash / Mihomo"
    case .rocket: return "Shadowrocket"
    case .android: return "v2rayNG"
    case .desktop: return "v2rayN"
    case .other: return L("Other client", "其他客户端")
    }
  }
  var symbol: String {
    switch self {
    case .original: return "link"
    case .clash: return "arrow.triangle.branch"
    case .rocket: return "paperplane"
    case .android: return "smartphone"
    case .desktop: return "desktopcomputer"
    case .other: return "ellipsis.circle"
    }
  }
}

extension Usage {
  static func amount(_ n: Int64) -> String {
    (Double(n) / 1_073_741_824).formatted(
      .number.precision(.fractionLength(0...2)).grouping(.never))
  }
  var ratio: Double { total > 0 ? min(1, Double(left) / Double(total)) : 0 }
  var isExpired: Bool { expiry.map { $0 <= Date() } ?? false }
  var expiryText: String {
    guard let date = expiry else { return L("No expiry listed", "未标注到期日") }
    if isExpired { return L("Expired", "已到期") }
    return date.formatted(date: .numeric, time: .omitted)
  }
  var timestamp: String {
    checkedAt.formatted(
      date: Calendar.current.isDateInToday(checkedAt) ? .omitted : .numeric, time: .standard)
  }
}

struct ProviderStatus {
  var usage: Usage?
  var working = false
  var problem: String?
  var locked = false
}

// Inject a memory-only store and a local response in tests.
struct Services: Sendable {
  var read: @Sendable (Provider) throws -> Profile?
  var save: @Sendable (Profile, Provider) throws -> Void
  var remove: @Sendable (Provider) throws -> Void
  var fetch: @Sendable (Profile) async throws -> Usage

  static let live = Services(
    read: { try Vault.read($0) },
    save: { try Vault.save($0, for: $1) },
    remove: { try Vault.remove($0) },
    fetch: { profile in
      let url = try Traffic.validate(profile.url)
      return try await Traffic.fetch(url, method: profile.method, userAgent: profile.userAgent)
    })
}

func safeMessage(_ error: Error) -> String {
  if let profileError = error as? ProfileError {
    let text: String
    switch profileError {
    case .name: text = "请输入 1 至 24 个字符的名称。"
    case .address: text = "请检查所有链接。需要完整的 HTTPS 地址，最长 512 字节。"
    case .agent: text = "User-Agent 需要 1 至 128 个可打印的 ASCII 字符。"
    case .method: text = "请选择 GET 或 HEAD。"
    case .variants: text = "请检查客户端选项。"
    case .storage: text = "无法访问钥匙串中的配置，请重试。"
    case .denied: text = "未获钥匙串授权，请允许访问后重试。"
    }
    return L(profileError.localizedDescription, text)
  }
  if let issue = error as? TrafficError {
    if issue == .noHeader {
      return L("Usage header missing. Link still available.", "服务商未提供用量，仍可使用订阅链接。")
    }
    if issue == .badHeader { return L("Incomplete usage data.", "服务商返回的流量数据不完整。") }
    return L(issue.localizedDescription, "流量查询失败，请检查网络和订阅设置。")
  }
  return L("Could not update. Try again.", "更新失败，请重试。")
}

@MainActor final class Manager: ObservableObject {
  @Published private(set) var status = [Provider: ProviderStatus]()
  @Published private(set) var profiles = [Provider: Profile]()
  @Published var editing: Provider? { didSet { resetSensitiveUI() } }
  @Published var provider: Provider = .first {
    didSet {
      resetSensitiveUI()
      defaults?.set(provider.rawValue, forKey: "selectedService")
    }
  }
  @Published private var choices = [Provider: Client]()
  @Published var frequency: Frequency = .minute {
    didSet {
      defaults?.set(frequency.rawValue, forKey: "pollSeconds")
      schedule()
      checkDue()
    }
  }
  @Published private(set) var expires: Date?
  @Published private(set) var copyMessage: String?
  private let services: Services
  private let defaults: UserDefaults?
  private var requests = [Provider: Task<Void, Never>]()
  private var lastAttempt = [Provider: Date]()
  private var timer: Timer?
  private var concealTask: Task<Void, Never>?
  private var noteTask: Task<Void, Never>?
  var client: Client {
    get { choices[provider] ?? .original }
    set {
      guard profiles[provider]?.formats.contains(newValue) == true else { return }
      resetSensitiveUI()
      choices[provider] = newValue
      defaults?.set(newValue.rawValue, forKey: provider.rawValue + "Client")
    }
  }
  var busy: Bool { status.values.contains { $0.working } }
  var selectedURL: String? { profiles[provider]?.link(client) }
  var canUse: Bool { selectedURL != nil && editing == nil }
  func title(_ p: Provider) -> String { profiles[p]?.name ?? p.placeholder }
  init(services: Services = .live, defaults: UserDefaults? = .standard) {
    self.services = services
    self.defaults = defaults
    if let value = defaults?.string(forKey: "selectedService").flatMap(Provider.init(rawValue:)) {
      provider = value
    }
    if let seconds = defaults?.object(forKey: "pollSeconds") as? Int {
      frequency = Frequency(rawValue: seconds) ?? .minute
    }
    for p in Provider.allCases {
      status[p] = ProviderStatus()
      choices[p] =
        defaults?.string(forKey: p.rawValue + "Client").flatMap(Client.init(rawValue:)) ?? .original
    }
  }
  func start() {
    refresh()
    schedule()
  }
  private func schedule() {
    timer?.invalidate()
    timer = nil
    guard frequency != .manual else { return }
    let t = Timer(timeInterval: Double(frequency.rawValue), repeats: true) { [weak self] _ in
      Task { @MainActor in self?.checkDue(timerFired: true) }
    }
    t.tolerance = 2
    RunLoop.main.add(t, forMode: .common)
    timer = t
  }
  func checkDue(timerFired: Bool = false) {
    guard frequency != .manual else { return }
    for p in Provider.allCases where profiles[p] != nil {
      let diff = Date().timeIntervalSince(lastAttempt[p] ?? .distantPast)
      if diff >= Double(frequency.rawValue) - (timerFired ? 3 : 0) { request(p) }
    }
  }
  func refresh() {
    for p in Provider.allCases { request(p) }
  }
  private func request(_ p: Provider) {
    guard requests[p] == nil else { return }
    lastAttempt[p] = Date()
    status[p]?.working = true
    requests[p] = Task { [services] in
      defer {
        // An edit may already have replaced this request with a new one.
        if !Task.isCancelled {
          self.status[p]?.working = false
          self.requests[p] = nil
        }
      }
      do {
        if profiles[p] == nil {
          let profile = try await Task.detached { try services.read(p)?.validated() }.value
          try Task.checkCancellation()
          status[p] = ProviderStatus(working: true)
          guard let profile else { return }
          profiles[p] = profile
          if !profile.formats.contains(choices[p] ?? .original) { choices[p] = .original }
        }
        guard let profile = profiles[p] else { return }
        let usage = try await services.fetch(profile)
        try Task.checkCancellation()
        status[p] = ProviderStatus(usage: usage)
      } catch {
        guard !Task.isCancelled else { return }
        status[p]?.locked = profiles[p] == nil
        status[p]?.problem = safeMessage(error)
      }
    }
  }
  func replace(_ p: Provider, with candidate: Profile?) async throws {
    let profile = try candidate?.validated()
    let backend = services
    try await Task.detached {
      if let profile { try backend.save(profile, p) } else { try backend.remove(p) }
    }.value
    requests[p]?.cancel()
    requests[p] = nil
    resetSensitiveUI()
    profiles[p] = profile
    choices[p] = .original
    defaults?.removeObject(forKey: p.rawValue + "Client")
    status[p] = ProviderStatus()
    if profile != nil { request(p) }
  }
  func resetSensitiveUI() {
    noteTask?.cancel()
    copyMessage = nil
    hideQR()
  }
  func hideQR() {
    concealTask?.cancel()
    expires = nil
  }
  func toggleQR() {
    if expires != nil {
      hideQR()
      return
    }
    guard canUse else { return }
    expires = Date().addingTimeInterval(120)
    concealTask = Task { [weak self] in
      try? await Task.sleep(for: .seconds(120))
      if !Task.isCancelled { self?.hideQR() }
    }
  }
  func qrImage() -> CGImage? {
    guard expires != nil, let s = selectedURL else { return nil }
    return QR.make(s)
  }
  func copy(to board: NSPasteboard = .general) {
    guard canUse, let str = selectedURL else { return }
    noteTask?.cancel()
    copyMessage = PrivateCopy.write(str, to: board) ? L("Copied", "已复制") : L("Copy failed", "复制失败")
    noteTask = Task { [weak self] in
      try? await Task.sleep(for: .seconds(2.5))
      if !Task.isCancelled { self?.copyMessage = nil }
    }
  }
}
