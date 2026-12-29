import Foundation

// Pure profile tests. No Keychain access or network requests.
@main
struct ProfileTests {
  static func main() throws {
    var count = 0
    func check(_ value: Bool, line: UInt = #line) {
      precondition(value, "Profile test failed at line \(line)")
      count += 1
    }

    let base = "https://example.com/sub?plan=one%2Ftwo&format=original"
    let original = Profile(name: "One", url: base)

    func rejects(_ error: ProfileError, line: UInt = #line, _ update: (inout Profile) -> Void) {
      var profile = original
      update(&profile)
      do {
        _ = try profile.validated()
        check(false, line: line)
      } catch let failure as ProfileError {
        check(failure == error && !failure.localizedDescription.contains("example.com"), line: line)
      } catch {
        check(false, line: line)
      }
    }

    check(Profile().formats.isEmpty)
    check(original.formats == [.original])
    check(original.link(.original) == base)
    check(original.link(.clash) == nil)
    check(original.method == "GET" && original.userAgent == "Subscribe/1.0")
    check(try original.validated() == original)
    let custom = Profile(
      name: "  订阅 A  ", url: base + "\n", method: " HEAD ", userAgent: " Example/1.0 ",
      variants: [
        "desktop": "https://example.com/desktop",
        "clash": " https://example.com/clash ",
        "rocket": " \n ",
      ])
    let cleaned = try custom.validated()
    check(cleaned.name == "订阅 A" && cleaned.url == base)
    check(cleaned.method == "HEAD" && cleaned.userAgent == "Example/1.0")
    check(cleaned.link(.clash) == "https://example.com/clash")
    check(cleaned.link(.rocket) == nil && cleaned.variants["rocket"] == nil)
    check(cleaned.formats == [.original, .clash, .desktop])
    check(try cleaned.validated() == cleaned)
    check(try JSONDecoder().decode(Profile.self, from: JSONEncoder().encode(cleaned)) == cleaned)

    var boundary = original
    boundary.name = String(repeating: "例", count: 24)
    boundary.userAgent = String(repeating: "~", count: 128)
    check(try boundary.validated() == boundary)
    rejects(.name) { $0.name = "   " }
    rejects(.name) { $0.name = String(repeating: "a", count: 25) }
    rejects(.name) { $0.name = "foo\nbar" }
    rejects(.name) { $0.name = "foo\u{0000}bar" }
    rejects(.address) { $0.url = "" }
    rejects(.address) { $0.url = "http://example.com" }
    rejects(.address) { $0.variants["other"] = "https://example.com/#fragment" }
    rejects(.variants) { $0.variants["original"] = base }
    rejects(.variants) { $0.variants["unknown"] = "" }
    rejects(.method) { $0.method = "POST" }
    rejects(.agent) { $0.userAgent = "\t" }
    rejects(.agent) { $0.userAgent = "Example\r\nNext" }
    rejects(.agent) { $0.userAgent = "Example/一" }
    rejects(.agent) { $0.userAgent = String(repeating: "x", count: 129) }
    print("Profile tests passed: \(count)")
  }
}
