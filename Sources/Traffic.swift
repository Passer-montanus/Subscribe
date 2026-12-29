import Foundation

struct Usage: Codable, Equatable, Sendable {
  let upload: Int64
  let download: Int64
  let total: Int64
  let expiry: Date?
  let checkedAt: Date

  var used: Int64 {
    let (count, overflow) = upload.addingReportingOverflow(download)
    return overflow ? .max : max(count, 0)
  }

  var left: Int64 { total > used ? total - used : 0 }
}

enum TrafficError: LocalizedError, Equatable, Sendable {
  case invalidURL, invalidOptions, noHeader, badHeader, redirect, tls, timedOut, offline, cancelled
  case http(Int)

  var errorDescription: String? {
    switch self {
    case .invalidURL: return "Check the HTTPS subscription URL."
    case .invalidOptions: return "Check the HTTP method and User-Agent."
    case .noHeader: return "The server did not include a usage header."
    case .badHeader: return "The usage header is incomplete or invalid."
    case .redirect: return "Use the final HTTPS URL. Redirects are disabled."
    case .tls: return "Could not establish a trusted HTTPS connection."
    case .timedOut: return "The request timed out."
    case .offline: return "Could not reach the subscription server."
    case .cancelled: return "Refresh cancelled."
    case .http(429): return "Too many requests. Try a longer refresh interval."
    case .http(let code): return "The subscription server returned HTTP \(code)."
    }
  }
}

private final class DirectRequestOnly: NSObject, URLSessionTaskDelegate, Sendable {
  func urlSession(
    _ session: URLSession, task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
    completionHandler: @escaping @Sendable (URLRequest?) -> Void
  ) {
    completionHandler(nil)
  }
}

enum Traffic {
  static func validate(_ text: String) throws -> URL {
    // Preserve the URL exactly for copying, encoding as a QR code, and requests.
    let forbidden = CharacterSet.whitespacesAndNewlines.union(.controlCharacters)
      .union(CharacterSet(charactersIn: "\\"))
    guard text.utf8.count <= 512, text.lowercased().hasPrefix("https://"),
      let decoded = text.removingPercentEncoding,
      decoded.rangeOfCharacter(from: forbidden) == nil,
      let url = URL(string: text, encodingInvalidCharacters: false),
      let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
      parts.user == nil, parts.password == nil, parts.fragment == nil,
      let host = parts.percentEncodedHost, !host.isEmpty, !host.contains("%")
    else { throw TrafficError.invalidURL }

    if host.hasPrefix("[") {
      var address = in6_addr()
      let literal = String(host.dropFirst().dropLast())
      guard host.hasSuffix("]"), inet_pton(AF_INET6, literal, &address) == 1 else {
        throw TrafficError.invalidURL
      }
    } else {
      let labels = host.split(separator: ".", omittingEmptySubsequences: false)
      guard host.utf8.count <= 253,
        labels.allSatisfy({ label in
          (1...63).contains(label.utf8.count) && label.first != "-" && label.last != "-"
            && label.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }
        })
      else { throw TrafficError.invalidURL }
    }

    // Foundation accepts an empty port and silently drops some oversized ports.
    let authority = text.dropFirst(8).prefix { $0 != "/" && $0 != "?" }
    let suffix = authority.dropFirst(host.count)
    if !suffix.isEmpty {
      guard suffix.first == ":", let port = UInt16(suffix.dropFirst()), port > 0,
        parts.port == Int(port)
      else { throw TrafficError.invalidURL }
    }
    return url
  }

  static func validateOptions(method: String, userAgent: String) throws {
    guard method == "HEAD" || method == "GET",
      (1...128).contains(userAgent.utf8.count),
      userAgent.utf8.allSatisfy({ (32...126).contains($0) }),
      userAgent.contains(where: { $0 != " " })
    else { throw TrafficError.invalidOptions }
  }

  static func parse(_ header: String?, status: Int = 200, now: Date = Date()) throws -> Usage {
    if (300...399).contains(status) { throw TrafficError.redirect }
    guard status == 200 else { throw TrafficError.http(status) }
    guard let header, !header.isEmpty else { throw TrafficError.noHeader }
    guard header.utf8.count <= 4096 else { throw TrafficError.badHeader }

    var counters = [String: Int64]()
    for entry in header.split(whereSeparator: { $0 == ";" || $0 == "," }) {
      let pair = entry.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
      let name = pair[0].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
      guard ["upload", "download", "total", "expire"].contains(name) else { continue }
      guard pair.count == 2, counters[name] == nil else { throw TrafficError.badHeader }
      let raw = pair[1].trimmingCharacters(in: .whitespacesAndNewlines)
      if name == "expire", ["", "-1", "null", "none"].contains(raw.lowercased()) {
        counters[name] = 0
      } else {
        guard raw.utf8.allSatisfy({ (48...57).contains($0) }), let value = Int64(raw) else {
          throw TrafficError.badHeader
        }
        counters[name] = value
      }
    }

    let seconds = counters["expire"] ?? 0
    guard let upload = counters["upload"], let download = counters["download"],
      let total = counters["total"], total > 0, upload <= Int64.max - download,
      seconds <= 253_402_300_799
    else { throw TrafficError.badHeader }
    return Usage(
      upload: upload, download: download, total: total,
      expiry: seconds == 0 ? nil : Date(timeIntervalSince1970: Double(seconds)),
      checkedAt: now)
  }

  static func fetch(_ url: URL, method: String, userAgent: String) async throws -> Usage {
    try await fetch(url, method: method, userAgent: userAgent, using: .ephemeral)
  }

  // The offline tests install a URLProtocol fixture on an isolated session.
  static func fetch(
    _ url: URL, method: String, userAgent: String, using configuration: URLSessionConfiguration
  ) async throws -> Usage {
    let endpoint = try validate(url.absoluteString)
    try validateOptions(method: method, userAgent: userAgent)
    guard !Task.isCancelled else { throw TrafficError.cancelled }

    configuration.urlCache = nil
    configuration.urlCredentialStorage = nil
    configuration.httpCookieStorage = nil
    configuration.httpShouldSetCookies = false
    configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
    configuration.waitsForConnectivity = false
    configuration.timeoutIntervalForRequest = 10
    configuration.timeoutIntervalForResource = 15
    let session = URLSession(
      configuration: configuration, delegate: DirectRequestOnly(), delegateQueue: nil)
    defer { session.invalidateAndCancel() }

    var request = URLRequest(url: endpoint)
    request.httpMethod = method
    request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
    request.setValue("no-cache, no-store", forHTTPHeaderField: "Cache-Control")
    do {
      let (stream, response) = try await session.bytes(for: request)
      stream.task.cancel()  // Only response headers are needed, even for GET.
      guard !Task.isCancelled else { throw TrafficError.cancelled }
      guard let http = response as? HTTPURLResponse else { throw TrafficError.offline }
      return try parse(
        http.value(forHTTPHeaderField: "Subscription-Userinfo"), status: http.statusCode)
    } catch let error as TrafficError {
      throw error
    } catch {
      // Foundation errors may include a private URL. Return a safe category instead.
      if Task.isCancelled { throw TrafficError.cancelled }
      switch (error as? URLError)?.code {
      case .cancelled: throw TrafficError.cancelled
      case .timedOut: throw TrafficError.timedOut
      case .secureConnectionFailed, .appTransportSecurityRequiresSecureConnection,
        .serverCertificateHasBadDate, .serverCertificateUntrusted,
        .serverCertificateHasUnknownRoot, .serverCertificateNotYetValid,
        .clientCertificateRejected, .clientCertificateRequired:
        throw TrafficError.tls
      default: throw TrafficError.offline
      }
    }
  }
}
