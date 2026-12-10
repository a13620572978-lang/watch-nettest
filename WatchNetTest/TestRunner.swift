import Foundation

/// One test target: a fixed URL plus how to judge success.
struct Target {
    let id: String
    let label: String
    let url: URL
    let expect: (Int, String) -> Verdict
}

@MainActor
final class TestRunner: ObservableObject {
    @Published private(set) var latest: [TestResult] = []
    @Published private(set) var rounds: [Round] = Store.load()
    @Published private(set) var running = false
    @Published private(set) var runningTarget = ""

    let targets: [Target] = [
        Target(
            id: "trace",
            label: "CF trace",
            url: URL(string: "https://wq.watchqq-nany.asia/cdn-cgi/trace")!
        ) { code, body in
            guard code == 200 else { return .abnormal }
            return body.contains("colo=") ? .pass : .abnormal
        },
        Target(
            id: "healthz",
            label: "Bridge healthz",
            url: URL(string: "https://wq.watchqq-nany.asia/healthz")!
        ) { code, body in
            guard code == 200 else { return .abnormal }
            return body.contains("\"service\":\"watchqq\"") ? .pass : .abnormal
        },
    ]

    init() {
        latest = Store.load().last?.results ?? targets.map { notRun($0) }
    }

    func notRun(_ target: Target) -> TestResult {
        var r = TestResult()
        r.target = target.id
        r.label = target.label
        r.request = URLParts.of(target.url)
        r.verdict = .notRun
        return r
    }

    func runAll() async {
        guard !running else { return }
        running = true
        defer { running = false }
        var results: [TestResult] = []
        for target in targets {
            runningTarget = target.label
            let result = await runOne(target)
            results.append(result)
            latest = results + targets.dropFirst(results.count).map { notRun($0) }
        }
        let round = Round(ts: Date(), results: results, runMode: "顺序")
        rounds.append(round)
        if rounds.count > Store.maxRounds {
            rounds = Array(rounds.suffix(Store.maxRounds))
        }
        Store.save(rounds)
        latest = results
        runningTarget = ""
    }

    private func runOne(_ target: Target) async -> TestResult {
        var result = notRun(target)
        result.requestId = UUID().uuidString
        result.ts = Date()

        let config = URLSessionConfiguration.ephemeral
        config.allowsCellularAccess = true
        config.allowsExpensiveNetworkAccess = true
        config.allowsConstrainedNetworkAccess = true
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 25
        config.urlCache = nil
        config.requestCachePolicy = .reloadIgnoringLocalCacheData

        var request = URLRequest(url: target.url)
        request.httpMethod = "GET"
        request.setValue(result.requestId, forHTTPHeaderField: "X-Request-ID")
        request.timeoutInterval = 15

        let capture = Capture()
        let session = URLSession(configuration: config, delegate: capture, delegateQueue: nil)
        defer { session.invalidateAndCancel() }

        let start = Date()
        do {
            let (data, response) = try await session.data(for: request)
            let elapsed = Date().timeIntervalSince(start)
            result.durationMs = Int(elapsed * 1000)
            result.httpStatus = (response as? HTTPURLResponse)?.statusCode
            result.finalRequest = URLParts.of(response.url)
            result.redirects = capture.redirects
            result.bodyPreview = sanitize(data: data, target: target)

            let header = response as? HTTPURLResponse
            result.server = header?.value(forHTTPHeaderField: "Server") ?? "不可用"
            result.cfRay = header?.value(forHTTPHeaderField: "CF-Ray") ?? "不可用"
            result.via = header?.value(forHTTPHeaderField: "Via") ?? "不可用"
            result.contentType = header?.value(forHTTPHeaderField: "Content-Type") ?? "不可用"
            result.colo = Self.colo(in: result.bodyPreview)
            result.metrics = capture.metrics
            result.verdict = target.expect(result.httpStatus ?? 0, result.bodyPreview)
            if result.verdict == .pass { result.note = "内容符合预期" }
            else if result.verdict == .abnormal { result.note = "已收到 HTTP 响应但内容异常" }
        } catch {
            let elapsed = Date().timeIntervalSince(start)
            result.durationMs = Int(elapsed * 1000)
            result.verdict = .fail
            let ns = error as NSError
            result.errorDomain = ns.domain
            result.errorCode = String(ns.code)
            result.underlying = (ns.userInfo[NSUnderlyingErrorKey] as? NSError).map { "\($0.domain) \($0.code)" } ?? "不可用"
            result.redirects = capture.redirects
            result.metrics = capture.metrics
            result.note = ns.localizedDescription
        }
        return result
    }

    private func sanitize(data: Data, target: Target) -> String {
        var text = String(data: data.prefix(1024), encoding: .utf8) ?? ""
        if target.id == "trace" {
            // Do not keep the public IP.
            text = text
                .split(separator: "\n", omittingEmptySubsequences: false)
                .filter { !$0.hasPrefix("ip=") }
                .joined(separator: "\n")
        }
        return String(text.prefix(512))
    }

    private static func colo(in body: String) -> String {
        for line in body.split(separator: "\n") where line.hasPrefix("colo=") {
            return String(line.dropFirst(5))
        }
        return "不可用"
    }
}

/// Captures redirects and task metrics for one request.
final class Capture: NSObject, URLSessionTaskDelegate {
    var redirects: [String] = []
    var metrics = NetMetrics()

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        let from = URLParts.of(response.url)
        let to = URLParts.of(request.url)
        let record = "\(response.statusCode) \(from.display) → \(to.display)"
        if !redirects.contains(record) { redirects.append(record) }
        if redirects.count > 8 { redirects = Array(redirects.suffix(8)) }
        completionHandler(request)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didFinishCollecting metrics: URLSessionTaskMetrics) {
        var m = NetMetrics()
        if let t = metrics.transactionMetrics.last {
            m.isCellular = t.isCellular ? "true" : "false"
            m.isProxyConnection = t.isProxyConnection ? "true" : "false"
            m.networkProtocolName = t.networkProtocolName ?? "不可用"
            if t.connectionStartDate != nil, t.secureConnectionStartDate != nil, t.secureConnectionEndDate != nil {
                let ms = t.secureConnectionEndDate!.timeIntervalSince(t.secureConnectionStartDate!) * 1000
                m.tlsMs = ms >= 0 ? String(format: "%.0f ms", ms) : "不可用"
            }
        }
        self.metrics = m
    }
}
