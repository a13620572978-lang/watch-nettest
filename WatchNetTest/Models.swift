import Foundation

enum Verdict: String, Codable {
    case pass, abnormal, fail, notRun
}

struct URLParts: Codable, Hashable {
    var scheme = ""
    var host = ""
    var port = ""
    var path = ""

    static func of(_ url: URL?) -> URLParts {
        guard let url = url else { return URLParts() }
        var p = URLParts()
        p.scheme = url.scheme ?? ""
        p.host = url.host ?? ""
        if let port = url.port { p.port = String(port) }
        p.path = url.path.isEmpty ? "/" : url.path
        return p
    }

    var display: String {
        if scheme.isEmpty && host.isEmpty { return "不可用" }
        var s = "\(scheme)://\(host)"
        if !port.isEmpty { s += ":\(port)" }
        s += path
        return s
    }
}

struct NetMetrics: Codable {
    var isCellular = "不可用"
    var isProxyConnection = "不可用"
    var networkProtocolName = "不可用"
    var tlsMs = "不可用"
}

struct TestResult: Codable, Identifiable {
    var id = UUID()
    var target = ""
    var label = ""
    var request = URLParts()
    var finalRequest: URLParts?
    var redirects: [String] = []
    var ts = Date()
    var durationMs = 0
    var httpStatus: Int?
    var verdict: Verdict = .notRun
    var server = "不可用"
    var cfRay = "不可用"
    var via = "不可用"
    var contentType = "不可用"
    var errorDomain = "不可用"
    var errorCode = "不可用"
    var underlying = "不可用"
    var metrics = NetMetrics()
    var bodyPreview = ""
    var colo = "不可用"
    var note = ""
    var requestId = ""

    var statusText: String {
        if let status = httpStatus { return "HTTP \(status)" }
        if verdict == .fail { return "失败" }
        return "未测试"
    }

    /// e.g. "HTTP 400 · HTML"
    var headline: String {
        var parts: [String] = []
        if let status = httpStatus { parts.append("HTTP \(status)") }
        if (contentType).contains("json") { parts.append("JSON") }
        else if (contentType).contains("html") { parts.append("HTML") }
        else if !bodyPreview.isEmpty { parts.append("文本") }
        return parts.isEmpty ? statusText : parts.joined(separator: " · ")
    }

    var verdictText: String {
        switch verdict {
        case .pass: return "通过"
        case .abnormal: return "收到 HTTP 响应但内容异常"
        case .fail: return "连接失败"
        case .notRun: return "未测试"
        }
    }
}

struct Round: Codable, Identifiable {
    var id = UUID()
    var ts = Date()
    var results: [TestResult] = []
    var runMode = ""
}

enum Store {
    static let roundsKey = "watchnet.rounds.v2"
    static let maxRounds = 20

    @MainActor
    static func load() -> [Round] {
        guard let data = UserDefaults.standard.data(forKey: roundsKey),
              let decoded = try? JSONDecoder().decode([Round].self, from: data) else { return [] }
        return decoded
    }

    @MainActor
    static func save(_ rounds: [Round]) {
        if let data = try? JSONEncoder().encode(rounds) {
            UserDefaults.standard.set(data, forKey: roundsKey)
        }
    }
}
