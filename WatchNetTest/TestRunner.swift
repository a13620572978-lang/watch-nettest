import Foundation
import Combine

// 单次请求的 delegate：收集 metrics 与错误
private final class RequestMeter: NSObject, URLSessionTaskDelegate {
    var metrics: URLSessionTaskMetrics?
    var data: Data?
    var response: URLResponse?
    var error: Error?

    func urlSession(_ session: URLSession,
                    task: URLSessionTask,
                    didFinishCollecting metrics: URLSessionTaskMetrics) {
        self.metrics = metrics
    }
}

@MainActor
final class TestRunner: ObservableObject {

    @Published var latest: [String: TestResult] = [:]
    @Published var runningTargetID: String?
    @Published var isRunning = false
    @Published var continuous = false
    @Published var rounds: [[TestResult]] = []
    @Published var roundIndex = 0
    @Published var lastError: String?

    private var runningTask: Task<Void, Never>?
    private let historyCap = 100

    // MARK: - Public API

    func runAll() {
        guard !isRunning else { return }
        isRunning = true
        lastError = nil
        runningTask = Task { [weak self] in
            guard let self else { return }
            var round: [TestResult] = []
            for target in TestTarget.all {
                let r = await self.runOne(target)
                round.append(r)
                self.latest[target.id] = r
            }
            self.finishRound(round)
            self.isRunning = false
            self.runningTargetID = nil
        }
    }

    func runSingle(_ target: TestTarget) {
        guard !isRunning else { return }
        isRunning = true
        runningTargetID = target.id
        runningTask = Task { [weak self] in
            guard let self else { return }
            let r = await self.runOne(target)
            self.latest[target.id] = r
            // 单测也记一轮（只含该条）
            self.finishRound([r])
            self.isRunning = false
            self.runningTargetID = nil
        }
    }

    func startContinuous(interval: TimeInterval = 60) {
        guard !isRunning else { return }
        continuous = true
        isRunning = true
        runningTask = Task { [weak self] in
            guard let self else { return }
            while self.continuous {
                var round: [TestResult] = []
                for target in TestTarget.all {
                    if !self.continuous { break }
                    let r = await self.runOne(target)
                    round.append(r)
                    self.latest[target.id] = r
                }
                if !round.isEmpty { self.finishRound(round) }
                if !self.continuous { break }
                let end = Date().addingTimeInterval(interval)
                while self.continuous && Date() < end {
                    try? await Task.sleep(nanoseconds: 500_000_000)
                }
            }
            self.isRunning = false
            self.runningTargetID = nil
        }
    }

    func stop() {
        continuous = false
        runningTask?.cancel()
        runningTask = nil
        isRunning = false
        runningTargetID = nil
    }

    func clearHistory() {
        rounds.removeAll()
        latest.removeAll()
        roundIndex = 0
        HistoryStore.shared.clear()
    }

    func loadHistory() {
        let flat = HistoryStore.shared.load()
        // 按 target 聚合回轮次：我们保存的是每轮拼接，简单按 7 条一组还原
        let size = max(1, TestTarget.all.count)
        var restored: [[TestResult]] = []
        var chunk: [TestResult] = []
        for r in flat {
            chunk.append(r)
            if chunk.count == size { restored.append(chunk); chunk = [] }
        }
        if !chunk.isEmpty { restored.append(chunk) }
        rounds = restored
        roundIndex = restored.count
        if let last = restored.last {
            for r in last { latest[r.targetID] = r }
        }
    }

    // MARK: - Private

    private func finishRound(_ results: [TestResult]) {
        guard !results.isEmpty else { return }
        rounds.append(results)
        if rounds.count > historyCap { rounds.removeFirst(rounds.count - historyCap) }
        roundIndex += 1
        let flat = rounds.flatMap { $0 }
        HistoryStore.shared.save(flat)
    }

    private func runOne(_ target: TestTarget) async -> TestResult {
        let started = Date()
        var result = TestResult(
            targetID: target.id,
            targetTitle: target.title,
            urlString: target.urlString,
            startedAt: started,
            finishedAt: started
        )

        guard var url = target.url else {
            result.color = .red
            result.notes.append("URL 无效")
            result.finishedAt = Date()
            return result
        }

        // /ping 测试凭证：本地配置，不硬编码
        if target.kind == .ping {
            let token = UserDefaults.standard.string(forKey: "pingToken") ?? ""
            if token.isEmpty {
                result.color = .yellow
                result.notes.append("未配置 /ping 测试凭证（设置里填 token）")
                result.finishedAt = Date()
                return result
            }
            var comps = URLComponents(url: url, resolvingAgainstBaseURL: false)
            var qs = comps?.queryItems ?? []
            qs.append(URLQueryItem(name: "k", value: token))
            comps?.queryItems = qs
            if let u = comps?.url { url = u }
        }

        // 每个目标独立 ephemeral 会话
        let cfg = URLSessionConfiguration.ephemeral
        cfg.allowsCellularAccess = true
        cfg.allowsExpensiveNetworkAccess = true
        cfg.allowsConstrainedNetworkAccess = true
        cfg.timeoutIntervalForRequest = 15
        cfg.timeoutIntervalForResource = 25
        cfg.urlCache = nil
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData

        let meter = RequestMeter()
        let session = URLSession(configuration: cfg, delegate: meter, delegateQueue: nil)

        var req = URLRequest(url: url)
        req.cachePolicy = .reloadIgnoringLocalCacheData
        req.timeoutInterval = 15
        req.setValue("WatchNetTest/1.0", forHTTPHeaderField: "User-Agent")

        let (data, response, error) = await withCheckedContinuation { (cont: CheckedContinuation<(Data?, URLResponse?, Error?), Never>) in
            let task = session.dataTask(with: req) { d, r, e in
                // 给 didFinishCollecting 一点时间
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    cont.resume(returning: (d, r, e))
                }
            }
            task.resume()
        }
        session.finishTasksAndInvalidate()

        result.finishedAt = Date()

        if let metrics = meter.metrics {
            result.metrics = Self.snapshot(from: metrics)
        }

        if let error {
            result.color = .red
            result.errorDomain = (error as NSError).domain
            result.errorCode = (error as NSError).code
            if let underlying = (error as NSError).userInfo[NSUnderlyingErrorKey] as? NSError {
                result.underlyingError = "\(underlying.domain)(\(underlying.code)): \(underlying.localizedDescription)"
            }
            result.notes.append(error.localizedDescription)
        }

        if let http = response as? HTTPURLResponse {
            result.statusCode = http.statusCode
            result.httpVersion = "HTTP \(http.statusCode)"
            result.server = http.value(forHTTPHeaderField: "Server")
            result.cfRay = http.value(forHTTPHeaderField: "CF-Ray")
            result.contentType = http.value(forHTTPHeaderField: "Content-Type")
        }

        if let data, !data.isEmpty {
            let text = String(data: data.prefix(1024), encoding: .utf8) ?? ""
            // 脱敏：不记录完整公网 IP、不记录测试凭证
            let token = UserDefaults.standard.string(forKey: "pingToken") ?? ""
            var masked = text
            if !token.isEmpty { masked = masked.replacingOccurrences(of: token, with: "***") }
            if target.kind == .trace {
                let t = parseCloudflareTrace(text)
                result.traceColo = t.colo
                result.traceHTTP = t.http
                result.traceTLS = t.tls
                result.traceWarp = t.warp
                // trace 只保留 colo/http/tls/warp，不存 ip
                masked = "colo=\(t.colo ?? "N/A") http=\(t.http ?? "N/A") tls=\(t.tls ?? "N/A") warp=\(t.warp ?? "N/A")"
            }
            let bytes = Data(masked.utf8).prefix(512)
            result.bodyPrefix = String(data: bytes, encoding: .utf8)
        }

        // 判定颜色（仅在未因错误变红时）
        if result.color != .red {
            result.color = Self.judge(target: target, result: result, data: data)
        }

        return result
    }

    // MARK: - Metrics mapping

    private static func snapshot(from m: URLSessionTaskMetrics) -> MetricsSnapshot {
        var s = MetricsSnapshot()
        s.totalMs = m.taskInterval.duration * 1000.0
        guard let t = m.transactionMetrics.last else { return s }
        s.protocolName = t.networkProtocolName
        s.proxy = t.isProxyConnection
        s.reused = t.isReusedConnection
        // 以下 API 在 watchOS 上不保证存在：缺失时保持 nil（显示 N/A）
        if let a = t.domainLookupStartDate, let b = t.domainLookupEndDate {
            s.dnsMs = b.timeIntervalSince(a) * 1000.0
        }
        if let a = t.connectStartDate, let b = t.connectEndDate {
            s.tcpMs = b.timeIntervalSince(a) * 1000.0
        }
        if let a = t.secureConnectionStartDate, let b = t.secureConnectionEndDate {
            s.tlsMs = b.timeIntervalSince(a) * 1000.0
        }
        if let a = t.requestStartDate, let b = t.responseStartDate {
            s.ttfbMs = b.timeIntervalSince(a) * 1000.0
        }
        return s
    }

    // MARK: - Content judgement

    private static func judge(target: TestTarget, result: TestResult, data: Data?) -> ResultColor {
        guard let code = result.statusCode else { return .red }
        guard (200..<300).contains(code) else { return .yellow }

        switch target.kind {
        case .basic:
            return .green
        case .trace:
            return (result.traceColo?.isEmpty == false) ? .green : .yellow
        case .healthz:
            guard let data,
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  (obj["ok"] as? Bool) == true,
                  (obj["service"] as? String) == "watchqq"
            else { return .yellow }
            return .green
        case .ping:
            guard let data,
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            else { return .yellow }
            if (obj["ok"] as? Bool) == true { return .green }
            if let status = obj["status"] as? String, status.lowercased() == "ok" { return .green }
            return .yellow
        }
    }
}
