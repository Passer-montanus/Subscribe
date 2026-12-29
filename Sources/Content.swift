import AppKit
import SwiftUI

extension Provider {
  func accent(_ dark: Bool) -> Color {
    switch self {
    case .first:
      return dark
        ? Color(red: 0.51, green: 0.66, blue: 1) : Color(red: 0.18, green: 0.35, blue: 0.86)
    case .second:
      return dark
        ? Color(red: 0.29, green: 0.83, blue: 0.73) : Color(red: 0, green: 0.49, blue: 0.42)
    }
  }
}

private struct Tap: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.contentShape(Rectangle()).opacity(configuration.isPressed ? 0.72 : 1)
  }
}

private struct QuotaCard: View {
  @Environment(\.colorScheme) var scheme
  var provider: Provider
  var name: String
  var configured: Bool
  var state: ProviderStatus
  var selected: Bool
  @State private var hovered = false
  private var dark: Bool { scheme == .dark }
  private var accent: Color { provider.accent(dark) }
  private var value: Usage? { state.usage }
  private var expired: Bool { value?.isExpired ?? false }
  private var ratio: Double { value?.ratio ?? 0 }
  private var mark: Color { (expired || (ratio < 0.1 && value != nil)) ? Color.orange : accent }
  private var freshness: String {
    if let problem = state.problem { return problem }
    if state.working { return L("Refreshing", "正在更新") }
    if let v = value { return v.timestamp }
    return L("Add subscription", "添加订阅")
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 8) {
        Image(systemName: provider.symbol)
          .font(.system(size: 17, weight: .medium)).foregroundStyle(accent)
        Text(name).font(.system(size: 17, weight: .semibold)).lineLimit(1)
        Spacer()
        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
          .foregroundStyle(selected ? accent : Color.secondary.opacity(0.4)).font(.system(size: 17))
      }
      Spacer(minLength: 5)
      HStack(spacing: 10) {
        VStack(alignment: .leading, spacing: 4) {
          Text(L("Remaining", "剩余流量")).font(.system(size: 12, weight: .medium)).foregroundStyle(
            .secondary)
          HStack(alignment: .lastTextBaseline, spacing: 6) {
            Text(value.map { Usage.amount($0.left) } ?? "—")
              .font(.system(size: 36, weight: .semibold, design: .rounded)).monospacedDigit()
            Text("GiB").font(.system(size: 15, weight: .medium)).foregroundStyle(.secondary)
          }
          .lineLimit(1).minimumScaleFactor(0.72)
          Text(
            value.map {
              L("Used ", "已用 ") + Usage.amount($0.used) + " / " + Usage.amount($0.total) + " GiB"
            }
              ?? (configured
                ? L("Usage unavailable", "暂无流量数据") : L("No subscription yet", "尚未配置订阅"))
          )
          .font(.system(size: 12)).monospacedDigit().foregroundStyle(.secondary)
        }
        Spacer()
        ZStack {
          Circle().stroke(accent.opacity(0.115), lineWidth: 8)
          Circle().trim(from: 0, to: ratio).stroke(
            mark, style: StrokeStyle(lineWidth: 8, lineCap: .round)
          )
          .rotationEffect(.degrees(-90))
          if value != nil {
            Text((ratio * 100).formatted(.number.precision(.fractionLength(0...1))) + "%")
              .font(.system(size: 15, weight: .semibold, design: .rounded)).monospacedDigit()
              .foregroundStyle(mark)
          } else {
            Image(
              systemName: state.problem == nil
                ? (state.working ? "arrow.triangle.2.circlepath" : "plus")
                : "exclamationmark.triangle"
            ).font(.title3).foregroundStyle(.secondary)
          }
        }.frame(width: 78, height: 78).padding(.trailing, 7)
      }
      Spacer(minLength: 6)
      Rectangle().fill(Color.primary.opacity(0.085)).frame(height: 1)
      HStack(spacing: 6) {
        if let usage = value {
          Image(systemName: "arrow.up").foregroundStyle(accent)
          Text(Usage.amount(usage.upload))
          Image(systemName: "arrow.down").foregroundStyle(accent).padding(.leading, 5)
          Text(Usage.amount(usage.download) + " GiB")
          Spacer()
          Text(usage.expiryText).foregroundStyle(expired ? Color.orange : Color.secondary)
        } else {
          Text(
            state.problem
              ?? (state.working ? L("Refreshing…", "正在同步用量…") : L("Select to configure", "选中后添加订阅"))
          ).lineLimit(1)
          Spacer()
        }
      }.font(.system(size: 12, weight: .medium)).monospacedDigit().foregroundStyle(.secondary)
        .padding(.top, 12)
    }
    .padding(.horizontal, 21).padding(.vertical, 18)
    .frame(maxWidth: .infinity).frame(height: 198)
    .background {
      RoundedRectangle(cornerRadius: 18).fill(dark ? Color.white.opacity(0.052) : Color.white)
      if selected || hovered {
        RoundedRectangle(cornerRadius: 18).fill(
          LinearGradient(
            colors: [accent.opacity(dark ? 0.12 : 0.054), accent.opacity(0.013)],
            startPoint: .topLeading, endPoint: .bottomTrailing))
      }
    }
    .overlay(
      RoundedRectangle(cornerRadius: 18).strokeBorder(
        selected
          ? accent.opacity(0.85) : (hovered ? accent.opacity(0.55) : Color.primary.opacity(0.09)),
        lineWidth: selected ? 1.6 : 1)
    )
    .shadow(color: .black.opacity(dark ? 0.03 : 0.025), radius: 5, y: 2)
    .overlay(alignment: .topTrailing) {
      if state.problem != nil && value != nil {
        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange).padding(
          .top, 21
        ).padding(.trailing, 51)
      }
    }
    .onHover { hovered = $0 }
    .help(freshness)
    .accessibilityElement(children: .combine)
  }
}

private struct ClientRow: View {
  var client: Client
  var selected: Bool
  var accent: Color
  @State private var hovered = false
  var body: some View {
    HStack(spacing: 10) {
      Image(systemName: client.symbol).font(.system(size: 14, weight: .medium)).frame(width: 18)
      Text(client.title).font(.system(size: 13, weight: selected ? .semibold : .regular))
      Spacer()
      if selected { Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold)) }
    }
    .padding(.horizontal, 11).frame(height: 32)
    .foregroundStyle(selected ? accent : Color.primary.opacity(0.84))
    .background(
      RoundedRectangle(cornerRadius: 9).fill(
        selected ? accent.opacity(0.115) : (hovered ? Color.primary.opacity(0.055) : .clear))
    )
    .onHover { hovered = $0 }
  }
}

private struct SquareCode: View {
  @ObservedObject var manager: Manager
  var accent: Color
  var body: some View {
    Button {
      manager.toggleQR()
    } label: {
      ZStack {
        if let expiry = manager.expires, let cg = manager.qrImage() {
          Image(decorative: cg, scale: 1).interpolation(.none).resizable().scaledToFit().padding(4)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 13))
          TimelineView(.periodic(from: .now, by: 1)) { tick in
            Text(
              L("Hide  ·  ", "轻点隐藏  ·  ")
                + String(max(0, Int(ceil(expiry.timeIntervalSince(tick.date))))) + L(" s", " 秒")
            )
            .font(.system(size: 11)).monospacedDigit().foregroundStyle(.secondary)
          }.offset(y: 119)
        } else {
          RoundedRectangle(cornerRadius: 15).fill(accent.opacity(0.048))
          RoundedRectangle(cornerRadius: 15).strokeBorder(
            accent.opacity(0.28), style: StrokeStyle(lineWidth: 1.2, dash: [5, 4]))
          VStack(spacing: 10) {
            Image(systemName: "qrcode.viewfinder").font(.system(size: 51, weight: .light))
              .foregroundStyle(accent)
            Text(manager.canUse ? L("Show QR", "点击显示二维码") : L("No link yet", "尚未添加链接")).font(
              .system(size: 13, weight: .medium))
            Text(L("Hides after 2 minutes", "显示 2 分钟后自动隐藏")).font(.system(size: 11))
              .foregroundStyle(.secondary)
          }
        }
      }.frame(width: 210, height: 210)
    }.buttonStyle(Tap()).disabled(!manager.canUse).accessibilityLabel(
      manager.expires == nil ? L("Show QR", "显示二维码") : L("Hide QR", "隐藏二维码"))
  }
}

struct Dashboard: View {
  @ObservedObject var manager: Manager
  @Environment(\.colorScheme) private var scheme
  var logo: NSImage
  private var dark: Bool { scheme == .dark }
  private var accent: Color { manager.provider.accent(dark) }
  private var selected: ProviderStatus { manager.status[manager.provider] ?? ProviderStatus() }
  private var profile: Profile? { manager.profiles[manager.provider] }
  private var titleBar: some View {
    HStack(spacing: 9) {
      Image(nsImage: logo).resizable().interpolation(.high).frame(width: 45, height: 45).padding(
        .leading, -4)
      Text("Subscribe").font(.system(size: 23, weight: .bold, design: .rounded))
      Spacer()
      if manager.busy { ProgressView().controlSize(.small) }
      Menu {
        Picker(L("Refresh interval", "自动更新"), selection: $manager.frequency) {
          ForEach(Frequency.allCases) { f in Text(f.name).tag(f) }
        }.pickerStyle(.inline)
      } label: {
        HStack(spacing: 6) {
          Image(systemName: "clock.arrow.circlepath")
          Text(manager.frequency.name)
          Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold))
        }.font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
          .padding(.horizontal, 10).frame(height: 30)
      }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
      Button {
        manager.refresh()
      } label: {
        Label(L("Refresh", "刷新"), systemImage: "arrow.clockwise")
      }.controlSize(.large).disabled(manager.busy)
    }
  }
  private var list: some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(L("Client links", "客户端链接")).font(.system(size: 12, weight: .medium)).foregroundStyle(
        .secondary
      )
      .padding(.leading, 11).padding(.bottom, 9)
      ForEach(profile?.formats ?? [.original]) { c in
        Button {
          manager.client = c
        } label: {
          ClientRow(client: c, selected: manager.client == c, accent: accent)
        }
        .buttonStyle(Tap()).disabled(profile == nil)
      }
      Spacer(minLength: 0)
    }.frame(width: 174)
  }
  private var instructions: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 5) {
        Circle().fill(accent).frame(width: 7, height: 7)
        Text(manager.title(manager.provider)).font(.system(size: 13, weight: .semibold))
          .foregroundStyle(accent).lineLimit(1)
        Spacer()
        if profile != nil {
          Button {
            manager.editing = manager.provider
          } label: {
            Label(L("Edit", "编辑"), systemImage: "pencil")
          }
          .buttonStyle(.borderless)
        }
      }
      Text(profile != nil ? manager.client.title : L("Set up a subscription", "设置订阅"))
        .font(.system(size: 22, weight: .semibold)).padding(.top, 9)
      Group {
        if profile != nil {
          Text(
            L(
              "Scan in your client or copy the link into its subscription settings. Edit to add links for other clients.",
              "用客户端扫码，或把链接粘贴到订阅设置。点「编辑」可添加其他客户端的链接。"))
        } else if selected.locked {
          Text(
            L("Allow Keychain access and retry to load this subscription.", "请允许读取钥匙串，再点重试以载入此订阅。"))
        } else {
          Text(
            L(
              "Add the HTTPS link from your provider. The link is saved in your Mac’s Keychain.",
              "输入服务商提供的 HTTPS 链接。链接将保存在这台 Mac 的钥匙串中。"))
        }
      }.font(.system(size: 13.5)).lineSpacing(4).foregroundStyle(.secondary).fixedSize(
        horizontal: false, vertical: true
      ).padding(.top, 9)
      Spacer(minLength: 8)
      HStack(spacing: 8) {
        if profile != nil {
          Button {
            manager.copy()
          } label: {
            Label(
              manager.copyMessage ?? L("Copy link", "复制链接"),
              systemImage: manager.copyMessage == nil ? "doc.on.doc" : "checkmark")
          }.buttonStyle(.borderedProminent).tint(manager.provider.accent(false))
          Button {
            manager.toggleQR()
          } label: {
            Label(
              manager.expires == nil ? L("Show QR", "显示二维码") : L("Hide QR", "隐藏二维码"),
              systemImage: manager.expires == nil ? "qrcode" : "eye.slash")
          }.keyboardShortcut("k", modifiers: .command)
        } else if selected.locked {
          Button(L("Retry", "重试")) { manager.refresh() }.disabled(selected.working)
        } else {
          Button {
            manager.editing = manager.provider
          } label: {
            Label(L("Add subscription", "添加订阅"), systemImage: "plus")
          }.buttonStyle(.borderedProminent).tint(manager.provider.accent(false)).disabled(
            selected.working)
        }
      }.controlSize(.large)
    }.frame(maxWidth: .infinity, alignment: .leading).frame(height: 201)
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 18) {
      titleBar
      HStack(spacing: 16) {
        ForEach(Provider.allCases) { p in
          Button {
            manager.provider = p
          } label: {
            QuotaCard(
              provider: p, name: manager.title(p), configured: manager.profiles[p] != nil,
              state: manager.status[p] ?? ProviderStatus(), selected: manager.provider == p)
          }.buttonStyle(Tap())
        }
      }
      HStack(spacing: 0) {
        list.padding(.trailing, 17)
        Rectangle().fill(Color.primary.opacity(0.08)).frame(width: 1)
        instructions.padding(.horizontal, 24)
        SquareCode(manager: manager, accent: accent).padding(.trailing, 9).padding(.bottom, 11)
      }.padding(.horizontal, 17).padding(.vertical, 22).frame(height: 290)
        .background(
          dark ? Color.white.opacity(0.052) : Color.white, in: RoundedRectangle(cornerRadius: 18)
        )
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Color.primary.opacity(0.085)))
      HStack(spacing: 6) {
        if let problem = selected.problem {
          Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
          Text(problem).lineLimit(1)
        } else {
          Image(systemName: "lock.shield")
          Text(L("Keep your subscription links and QR codes private.", "请妥善保管订阅链接和二维码。"))
        }
        Spacer()
        if let u = selected.usage {
          Circle().fill(selected.problem == nil ? Color.green : Color.orange).frame(
            width: 6, height: 6)
          Text(L("Last success ", "上次成功 ") + u.timestamp).monospacedDigit()
        }
      }.font(.system(size: 12)).foregroundStyle(.secondary).padding(.horizontal, 3)
    }.padding(.horizontal, 26).padding(.top, 11).padding(.bottom, 18)
      .frame(width: 900, height: 650)
      .background(
        dark
          ? Color(red: 0.098, green: 0.108, blue: 0.128)
          : Color(red: 0.956, green: 0.963, blue: 0.979)
      )
      .tint(accent)
      .sheet(item: $manager.editing) { slot in Editor(manager: manager, provider: slot) }
  }
}
