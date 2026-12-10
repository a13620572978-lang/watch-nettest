import SwiftUI

struct DetailView: View {
    let target: TestTarget
    let result: TestResult?
    @ObservedObject var runner: TestRunner

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Circle()
                        .fill(colorFor(result?.color))
                        .frame(width: 10, height: 10)
                    Text(target.title)
                        .font(.system(size: 14, weight: .bold))
                }

                Button {
                    runner.runSingle(target)
                } label: {
                    Label("单独测试", systemImage: "arrow.clockwise")
                        .font(.system(size: 11))
                }
                .disabled(runner.isRunning)

                if let r = result {
                    section("请求") {
                        row("开始时间", timeText(r.startedAt))
                        row("最终域名", hostOf(r.urlString))
                        row("状态码", r.statusCode.map { String($0) } ?? "N/A")
                        row("HTTP 版本", r.httpVersion ?? "N/A")
                        row("总耗时", msText(r.metrics.totalMs))
                    }

                    section("耗时（毫秒）") {
                        row("DNS", msText(r.metrics.dnsMs))
                        row("TCP 连接", msText(r.metrics.tcpMs))
                        row("TLS 握手", msText(r.metrics.tlsMs))
                        row("首字节 TTFB", msText(r.metrics.ttfbMs))
                    }

                    section("连接") {
                        row("协议", r.metrics.protocolName ?? "N/A")
                        row("经过代理", boolText(r.metrics.proxy))
                        row("复用连接", boolText(r.metrics.reused))
                        row("蜂窝网络", boolText(r.metrics.cellular))
                        row("remoteAddress", r.metrics.remoteAddress ?? "N/A")
                    }

                    section("响应头") {
                        row("Server", r.server ?? "N/A")
                        row("CF-Ray", r.cfRay ?? "N/A")
                        row("Content-Type", r.contentType ?? "N/A")
                    }

                    if target.kind == .trace {
                        section("Cloudflare Trace") {
                            row("colo", r.traceColo ?? "N/A")
                            row("http", r.traceHTTP ?? "N/A")
                            row("tls", r.traceTLS ?? "N/A")
                            row("warp", r.traceWarp ?? "N/A")
                        }
                    }

                    if r.errorDomain != nil || r.underlyingError != nil {
                        section("错误") {
                            row("NSError", "\(r.errorDomain ?? "N/A") / \(r.errorCode.map { String($0) } ?? "N/A")")
                            if let u = r.underlyingError {
                                row("Underlying", u)
                            }
                        }
                    }

                    if let body = r.bodyPrefix, !body.isEmpty {
                        section("响应前 512 字节") {
                            Text(body)
                                .font(.system(size: 9, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                    }

                    if !r.notes.isEmpty {
                        section("备注") {
                            ForEach(r.notes, id: \.self) { n in
                                Text(n)
                                    .font(.system(size: 9))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                } else {
                    Text("尚未测试")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 12)
        }
        .background(Color.black.ignoresSafeArea())
        .navigationTitle(target.title)
    }

    // MARK: - Helpers

    private func colorFor(_ c: ResultColor?) -> Color {
        switch c {
        case .green: return .green
        case .yellow: return .yellow
        case .red: return .red
        default: return .gray
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)
            content()
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color(white: 0.1)))
    }

    private func row(_ k: String, _ v: String) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Text(k)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .frame(width: 82, alignment: .leading)
            Text(v)
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(.white)
                .lineLimit(3)
            Spacer(minLength: 0)
        }
    }

    private func msText(_ v: Double?) -> String {
        guard let v else { return "N/A" }
        return String(format: "%.1f", v)
    }

    private func boolText(_ v: Bool?) -> String {
        guard let v else { return "N/A" }
        return v ? "是" : "否"
    }

    private func timeText(_ d: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "MM-dd HH:mm:ss"
        return f.string(from: d)
    }

    private func hostOf(_ url: String) -> String {
        URL(string: url)?.host ?? url
    }
}
