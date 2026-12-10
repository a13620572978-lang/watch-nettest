import SwiftUI

struct DetailView: View {
    let result: TestResult

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                verdictBanner

                section("请求") {
                    row("原始 URL", result.request.display)
                    row("最终 URL", result.finalRequest?.display ?? "不可用")
                    if !result.redirects.isEmpty {
                        row("重定向", result.redirects.joined(separator: "\n"))
                    }
                    row("时间", result.ts.formatted(date: .omitted, time: .standard))
                    row("X-Request-ID", result.requestId)
                }

                section("结果") {
                    row("状态", result.headline)
                    row("判定", result.verdictText)
                    row("耗时", result.durationMs > 0 ? "\(result.durationMs) ms" : "不可用")
                    row("Content-Type", result.contentType)
                    row("Server", result.server)
                    row("CF-Ray", result.cfRay)
                    row("Via", result.via)
                    if result.colo != "不可用" { row("colo", result.colo) }
                }

                section("网络") {
                    row("isCellular", result.metrics.isCellular)
                    row("isProxyConnection", result.metrics.isProxyConnection)
                    row("协议", result.metrics.networkProtocolName)
                    row("TLS 握手", result.metrics.tlsMs)
                }

                section("错误") {
                    row("domain", result.errorDomain)
                    row("code", result.errorCode)
                    row("underlying", result.underlying)
                    if !result.note.isEmpty { row("说明", result.note) }
                }

                if !result.bodyPreview.isEmpty {
                    section("正文（脱敏 ≤512B）") {
                        Text(result.bodyPreview)
                            .font(.system(size: 7.5, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.horizontal, 4)
        }
        .navigationTitle(result.label)
    }

    private var verdictBanner: some View {
        Text(result.verdictText)
            .font(.system(size: 13, weight: .bold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background(color.opacity(0.18), in: RoundedRectangle(cornerRadius: 10))
            .foregroundStyle(color)
    }

    private var color: Color {
        switch result.verdict {
        case .pass: return .green
        case .abnormal: return .yellow
        case .fail: return .red
        case .notRun: return .gray
        }
    }

    @ViewBuilder
    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 8, weight: .semibold))
                .foregroundStyle(color.opacity(0.9))
            content()
        }
        .padding(7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
    }

    private func row(_ key: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: 4) {
            Text(key)
                .font(.system(size: 7.5))
                .foregroundStyle(.secondary)
                .frame(width: 78, alignment: .leading)
            Text(value)
                .font(.system(size: 7.5))
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
