import Foundation

// The session accepts only this fixture. No request should leave the test process.
private final class Fixture: URLProtocol {
  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

  override func startLoading() {
    let url = request.url!
    precondition(url.host == "example.com")
    precondition(request.value(forHTTPHeaderField: "User-Agent") == "Example/1")
    precondition(request.value(forHTTPHeaderField: "Cache-Control") == "no-cache, no-store")
    precondition(request.value(forHTTPHeaderField: "Cookie") == nil)
    if url.path == "/timeout" {
      let error = URLError(.timedOut, userInfo: [NSURLErrorFailingURLErrorKey: url])
      client?.urlProtocol(self, didFailWithError: error)
      return
    }
    if url.path == "/redirect" {
      let target = URL(string: "https://example.com/GET")!
      let response = HTTPURLResponse(
        url: url, statusCode: 302, httpVersion: nil,
        headerFields: ["Location": target.absoluteString])!
      client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
      client?.urlProtocolDidFinishLoading(self)
      return
    }
    precondition(request.httpMethod == String(url.path.dropFirst()))
    let response = HTTPURLResponse(
      url: url, statusCode: 200, httpVersion: nil,
      headerFields: ["subscription-userinfo": "upload=1; download=2; total=8"])!
    client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
    client?.urlProtocolDidFinishLoading(self)
  }

  override func stopLoading() {}
}

@main
struct TrafficTests {
  static func main() async throws {
    var count = 0
    func check(_ passed: Bool, line: UInt = #line) {
      precondition(passed, "Traffic test failed at line \(line)")
      count += 1
    }
    func rejects(_ expected: TrafficError, line: UInt = #line, _ run: () throws -> Void) {
      do {
        try run()
        check(false, line: line)
      } catch {
        check(error as? TrafficError == expected, line: line)
      }
    }

    let base = "https://example.com/"
    let limit = base + String(repeating: "a", count: 512 - base.utf8.count)
    for valid in [base, limit, "https://example.com:443/a?x=y&z=%2F", "https://[::1]:443/"] {
      check(try Traffic.validate(valid).absoluteString == valid)
    }
    for invalid in [
      "", "https://", "//example.com", "http://example.com", " https://example.com",
      "https://@example.com", "https://user:pass@example.com", "https://example.com:",
      "https://example.com:0", "https://example.com:65536",
      "https://example.com:999999999999999999999",
      "https://example..com", "https://-example.com", "https://[invalid]", "https://%40example.com",
      base + "#", base + "#fragment", base + "a b", base + "\n", base + "\\", base + "%5C",
      base + "a%0D%0Aheader", base + "%00", base + "%20", base + "%0z", limit + "x",
    ] {
      rejects(.invalidURL) { _ = try Traffic.validate(invalid) }
    }
    try Traffic.validateOptions(method: "HEAD", userAgent: String(repeating: "A", count: 128))
    for agent in ["", " ", "A\nB", "A\t", "A\r\n", String(repeating: "A", count: 129), "Ω"] {
      rejects(.invalidOptions) { try Traffic.validateOptions(method: "GET", userAgent: agent) }
    }
    rejects(.invalidOptions) { try Traffic.validateOptions(method: "POST", userAgent: "Example") }

    let now = Date(timeIntervalSince1970: 500)
    let usage = try Traffic.parse("upload=2; download=6; total=20; expire=1000", now: now)
    check(usage.checkedAt == now && usage.expiry?.timeIntervalSince1970 == 1000)
    check(usage.used == 8 && usage.left == 12)
    check(try JSONDecoder().decode(Usage.self, from: JSONEncoder().encode(usage)) == usage)
    let over = try Traffic.parse("Upload = 30, extra = x, DOWNLOAD=40, Total = 50")
    check(over.left == 0 && over.expiry == nil && over.used == 70)
    for unlimited in ["", "0", "-1", "null", "NONE"] {
      let parsed = try Traffic.parse("upload=10; download=20; total=60; expire=" + unlimited)
      check(parsed.left == 30 && parsed.expiry == nil)
    }
    rejects(.noHeader) { _ = try Traffic.parse(nil) }
    rejects(.redirect) { _ = try Traffic.parse(nil, status: 307) }
    rejects(.http(401)) { _ = try Traffic.parse("", status: 401) }
    for text in [
      "download=2;total=4", "upload=1;download=2;total=0", "upload=-1;download=1;total=2",
      "upload=1;download=1;total=2;TOTAL=4", "upload=9223372036854775807;download=1;total=9",
      "upload=1;download=1;total=9223372036854775808",
      "upload=0;download=0;total=1;expire=253402300800",
      "upload=abc;download=1;total=2", "total=10;download=1;upload=",
      String(repeating: "a", count: 4097),
    ] {
      rejects(.badHeader) { _ = try Traffic.parse(text) }
    }

    func fixture(_ path: String) async throws -> Usage {
      let configuration = URLSessionConfiguration.ephemeral
      configuration.protocolClasses = [Fixture.self]
      return try await Traffic.fetch(
        URL(string: base + path)!, method: path == "HEAD" ? "HEAD" : "GET",
        userAgent: "Example/1", using: configuration)
    }
    for method in ["HEAD", "GET"] {
      let response = try await fixture(method)
      check(response.left == 5)
    }
    for (path, failure) in [("redirect", TrafficError.redirect), ("timeout", .timedOut)] {
      do {
        _ = try await fixture(path)
        check(false)
      } catch {
        check(error as? TrafficError == failure)
        check(!error.localizedDescription.contains("example.com"))
      }
    }
    print("Traffic tests passed: \(count)")
  }
}
