import Foundation
import Security

enum Provider: String, CaseIterable, Identifiable, Sendable {
  case first, second
  var id: String { rawValue }
}

enum Client: String, CaseIterable, Identifiable, Sendable {
  case original, clash, rocket, android, desktop, other
  var id: String { rawValue }
}

enum ProfileError: LocalizedError, Equatable {
  case name, address, agent, method, variants, storage, denied

  var errorDescription: String? {
    switch self {
    case .name: return "Enter a name of 1 to 24 characters without control characters."
    case .address: return "Check that each subscription URL is a valid HTTPS address."
    case .agent: return "Enter a User-Agent of 1 to 128 printable ASCII characters."
    case .method: return "Choose GET or HEAD for quota requests."
    case .variants: return "Use a supported client type for each optional URL."
    case .storage: return "The profile could not be read or saved in Keychain."
    case .denied: return "Unlock Keychain and allow access to this profile, then retry."
    }
  }
}

struct Profile: Codable, Equatable, Sendable {
  var name = ""
  var url = ""
  var method = "GET"
  var userAgent = "Subscribe/1.0"
  var variants: [String: String] = [:]

  func link(_ client: Client) -> String? {
    let value = client == .original ? url : variants[client.rawValue]
    guard let value, !value.isEmpty else { return nil }
    return value
  }

  var formats: [Client] {
    Client.allCases.filter { link($0) != nil }
  }

  func validated() throws -> Profile {
    func trim(_ text: String) -> String {
      text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func address(_ text: String) throws -> String {
      let value = trim(text)
      guard (try? Traffic.validate(value)) != nil else { throw ProfileError.address }
      // Preserve the provider's original encoding, including signed query parameters.
      return value
    }

    var result = self
    result.name = trim(name)
    guard (1...24).contains(result.name.count),
      result.name.rangeOfCharacter(from: .controlCharacters) == nil,
      result.name.rangeOfCharacter(from: .newlines) == nil
    else { throw ProfileError.name }

    result.url = try address(url)
    result.method = trim(method)
    guard result.method == "GET" || result.method == "HEAD" else { throw ProfileError.method }
    result.userAgent = trim(userAgent)
    guard (1...128).contains(result.userAgent.utf8.count),
      result.userAgent.utf8.allSatisfy({ (32...126).contains($0) })
    else { throw ProfileError.agent }

    result.variants = [:]
    for (key, text) in variants {
      guard let client = Client(rawValue: key), client != .original else {
        throw ProfileError.variants
      }
      if !trim(text).isEmpty { result.variants[key] = try address(text) }
    }
    return result
  }
}

// Each slot owns one local generic password containing the complete profile.
// Keychain account names and labels never contain a provider name or URL.
enum Vault {
  // Omitting kSecAttrSynchronizable limits all operations to local items.
  // This also keeps the query compatible with ThisDeviceOnly on insert.
  private static func query(_ provider: Provider) -> [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: "io.github.passer-montanus.subscribe.profiles",
      kSecAttrAccount as String: provider.rawValue,
    ]
  }

  private static func check(_ status: OSStatus) throws {
    switch status {
    case errSecSuccess: return
    case errSecUserCanceled, errSecAuthFailed, errSecInteractionNotAllowed,
      errSecInteractionRequired:
      throw ProfileError.denied
    default: throw ProfileError.storage
    }
  }

  static func read(_ p: Provider) throws -> Profile? {
    var search = query(p)
    search[kSecMatchLimit as String] = kSecMatchLimitOne
    search[kSecReturnData as String] = true
    var result: CFTypeRef?
    let status = SecItemCopyMatching(search as CFDictionary, &result)
    if status == errSecItemNotFound { return nil }
    try check(status)
    guard let data = result as? Data,
      let profile = try? JSONDecoder().decode(Profile.self, from: data)
    else { throw ProfileError.storage }
    return try profile.validated()
  }

  static func save(_ profile: Profile, for p: Provider) throws {
    let value = try profile.validated()
    guard let data = try? JSONEncoder().encode(value) else { throw ProfileError.storage }
    let search = query(p)
    let update = [kSecValueData as String: data]
    let status = SecItemUpdate(search as CFDictionary, update as CFDictionary)
    if status == errSecItemNotFound {
      var item = search
      item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
      item[kSecValueData as String] = data
      try check(SecItemAdd(item as CFDictionary, nil))
    } else {
      try check(status)
    }
  }

  static func remove(_ p: Provider) throws {
    let status = SecItemDelete(query(p) as CFDictionary)
    if status != errSecItemNotFound { try check(status) }
  }
}
