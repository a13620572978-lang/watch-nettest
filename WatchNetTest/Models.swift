import Foundation

// MARK: - Targets

enum TargetKind: String, Codable {
    case basic
    case trace
    case healthz
    case ping
}

struct TestTarget: Identifiable, Hashable {
    let id: String
    let title: String
    let urlString: String
    let kind: TargetKind
    // 内容预期说明，用于判黄/绿
    let expectation: String

    var url: URL? { URL(string: urlString) }

    static let all: [TestTarget] = [
        TestTarget(id: "apple",   title: "Apple",     urlString: "https://www.apple.com/",                    kind: .basic,   expectation: "any"),
        TestTarget(id: "baidu",   title: "百度",      urlString: "https://www.baidu.com/",                    kind: .basic,   expectation: "any"),
        TestTarget(id: "qq",      title: "QQ",        urlString: "https://www.qq.com/",                       kind: .basic,   expectation: "any"),
        TestTarget(id: "cftrace", title: "CF Trace",  urlString: "https://www.cloudflare.com/cdn-cgi/trace",  kind: .trace,   expectation: "trace"),
        TestTarget(id: "wqtrace", title: "wq Trace",  urlString: "https://wq.watchqq-nany.asia/cdn-cgi/trace", kind: .trace,   expectation: "trace"),
        TestTarget(id: "healthz", title: "wq /healthz", urlString: "https://wq.watchqq-nany.asia/healthz",      kind: .healthz, expectation: "json:ok"),
        TestTarget(id: "ping",    title: "wq /ping",  urlString: "https://wq.watchqq-nany.asia/ping",         kind: .ping,    expectation: "ping"),
    ]
}

// MARK: - Result color

enum ResultColor: String, Codable {
    case green, yellow, red, gray
}

// MARK: - Metrics

struct MetricsSnapshot: Codable {
    var dnsMs: Double?
    var tcpMs: Double?
    var tlsMs: Double?
    var ttfbMs: Double?
    var totalMs: Double?
    var protocolName: String?
    var proxy: Bool?
    var reused: Bool?
    var cellular: Bool?
    var remoteAddress: String?
}

// MARK: - Result

struct TestResult: Codable, Identifiable {
    var id: UUID = UUID()
    let targetID: String
    let targetTitle: String
    let urlString: String
    let startedAt: Date
    var finishedAt: Date

    var statusCode: Int?
    var httpVersion: String?
    var metrics: MetricsSnapshot = MetricsSnapshot()

    var server: String?
    var cfRay: String?
    var contentType: String?
    var errorDomain: String?
    var errorCode: Int?
    var underlyingError: String?
    var bodyPrefix: String?

    var traceColo: String?
    var traceHTTP: String?
    var traceTLS: String?
    var traceWarp: String?

    var color: ResultColor = .gray
    var notes: [String] = []

    var durationText: String {
        String(format: "%.2fs", finishedAt.timeIntervalSince(startedAt))
    }
}

// MARK: - Cloudflare trace parsing

struct CloudflareTrace {
    var colo: String?
    var http: String?
    var tls: String?
    var warp: String?
    var ip: String?      // 仅内存使用，不持久化
}

func parseCloudflareTrace(_ text: String) -> CloudflareTrace {
    var t = CloudflareTrace()
    for line in text.split(separator: "\n") {
        let parts = line.split(separator: "=", maxSplits: 1).map(String.init)
        guard parts.count == 2 else { continue }
        let key = parts[0].trimmingCharacters(in: .whitespaces)
        let val = parts[1].trimmingCharacters(in: .whitespaces)
        switch key {
        case "colo": t.colo = val
        case "http": t.http = val
        case "tls": t.tls = val
        case "warp": t.warp = val
        case "ip": t.ip = val
        default: break
        }
    }
    return t
}

// MARK: - History storage

final class HistoryStore {
    static let shared = HistoryStore()
    private let url: URL
    private let queue = DispatchQueue(label: "watchnettest.history")
    private let maxRounds = 100

    private init() {
        let fm = FileManager.default
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fm.temporaryDirectory
        try? fm.createDirectory(at: base, withIntermediateDirectories: true)
        url = base.appendingPathComponent("WatchNetTestHistory.json")
    }

    func load() -> [TestResult] {
        queue.sync {
            guard let data = try? Data(contentsOf: url) else { return [] }
            return (try? JSONDecoder().decode([TestResult].self, from: data)) ?? []
        }
    }

    func save(_ results: [TestResult]) {
        queue.sync {
            let trimmed = Array(results.suffix(maxRounds * TestTarget.all.count))
            if let data = try? JSONEncoder().encode(trimmed) {
                try? data.write(to: url, options: .atomic)
            }
        }
    }

    func clear() {
        queue.sync { try? FileManager.default.removeItem(at: url) }
    }
}
