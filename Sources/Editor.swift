import SwiftUI

struct Editor: View {
  @ObservedObject var manager: Manager
  let provider: Provider
  let existing: Bool
  @State private var draft: Profile
  @State private var working = false
  @State private var warning: String?
  @State private var removing = false
  @Environment(\.dismiss) private var dismiss

  init(manager: Manager, provider: Provider) {
    self.manager = manager
    self.provider = provider
    existing = manager.profiles[provider] != nil
    _draft = State(initialValue: manager.profiles[provider] ?? Profile())
  }
  private func binding(_ c: Client) -> Binding<String> {
    Binding(get: { draft.variants[c.rawValue] ?? "" }, set: { draft.variants[c.rawValue] = $0 })
  }
  private func apply(_ value: Profile?) {
    working = true
    warning = nil
    Task {
      do {
        try await manager.replace(provider, with: value)
        dismiss()
      } catch {
        warning = safeMessage(error)
        working = false
      }
    }
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 13) {
      Text(existing ? L("Edit subscription", "编辑订阅") : L("Add subscription", "添加订阅"))
        .font(.system(size: 21, weight: .semibold))
      Label(L("Links are stored locally in Keychain.", "链接保存在本机钥匙串中。"), systemImage: "lock.shield")
        .foregroundStyle(.secondary)
      Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 9) {
        GridRow {
          Text(L("Name", "名称"))
          TextField(L("Work or personal", "例如，日常"), text: $draft.name).accessibilityLabel(
            L("Name", "名称"))
        }
        GridRow {
          Text(L("Original URL", "原始链接"))
          SecureField("https://…", text: $draft.url).accessibilityLabel(L("Original URL", "原始链接"))
        }
        GridRow {
          Text(L("Usage request", "用量请求"))
          HStack {
            Picker("Method", selection: $draft.method) {
              Text("GET").tag("GET")
              Text("HEAD").tag("HEAD")
            }.labelsHidden().frame(width: 83)
            Text("User-Agent")
            TextField("Subscribe/1.0", text: $draft.userAgent)
          }
        }
      }
      Divider().padding(.vertical, 3)
      Text(L("Client links (optional)", "客户端链接（选填）")).font(.headline)
      Text(
        L(
          "Paste only the formats your provider supplies. Leave the rest blank.",
          "将服务商提供的专用订阅链接填入对应栏，其余留空。")
      ).foregroundStyle(.secondary)
      Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 9) {
        ForEach(Client.allCases.filter { $0 != .original }) { c in
          GridRow {
            Label(c.title, systemImage: c.symbol)
            SecureField("https://…", text: binding(c)).accessibilityLabel(c.title)
          }
        }
      }
      if let warning {
        Label(warning, systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
          .fixedSize(horizontal: false, vertical: true)
      }
      HStack {
        if existing {
          Button(L("Remove", "移除"), role: .destructive) { removing = true }
            .confirmationDialog(
              L("Remove this subscription from Keychain?", "从钥匙串移除此订阅？"), isPresented: $removing,
              titleVisibility: .visible
            ) {
              Button(L("Remove", "移除"), role: .destructive) { apply(nil) }
              Button(L("Cancel", "取消"), role: .cancel) {}
            } message: {
              Text(
                L(
                  "Keep a copy of your provider link if you plan to add it again.",
                  "如果以后还需要，请先自行保留服务商提供的链接。"))
            }
        }
        Spacer()
        if working { ProgressView().controlSize(.small) }
        Button(L("Cancel", "取消")) { dismiss() }.keyboardShortcut(.cancelAction)
        Button(L("Save", "保存")) { apply(draft) }.keyboardShortcut(.defaultAction)
      }.padding(.top, 5)
    }.padding(24).frame(width: 565).textFieldStyle(.roundedBorder)
      .disabled(working).interactiveDismissDisabled(working)
  }
}
