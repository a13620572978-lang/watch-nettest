import SwiftUI

struct ContentView: View {
    @StateObject private var runner = TestRunner()
    @State private var showHistory = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) {
                    header
                    ForEach(runner.latest) { result in
                        NavigationLink {
                            DetailView(result: result)
                        } label: {
                            ResultCard(result: result)
                        }
                        .buttonStyle(.plain)
                    }
                    Button {
                        Task { await runner.runAll() }
                    } label: {
                        HStack(spacing: 6) {
                            if runner.running { ProgressView().controlSize(.mini) }
                            Text(runner.running ? (runner.runningTarget.isEmpty ? "测试中…" : "测试 \(runner.runningTarget)…") : "运行测试")
                                .font(.system(size: 14, weight: .semibold))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.blue)
                    .disabled(runner.running)

                    Button("历史记录（\(runner.rounds.count) 轮）") { showHistory = true }
                        .font(.system(size: 11))
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 4)
            }
            .navigationTitle("WatchNetTest")
            .sheet(isPresented: $showHistory) { HistoryView(rounds: runner.rounds) }
        }
    }

    private var header: some View {
        VStack(spacing: 2) {
            Text("蜂窝网络诊断")
                .font(.system(size: 15, weight: .bold))
            Text("wq.watchqq-nany.asia · 顺序单发")
                .font(.system(size: 9))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
    }
}

struct ResultCard: View {
    let result: TestResult

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
                .padding(.top, 4)
            VStack(alignment: .leading, spacing: 2) {
                Text(result.label)
                    .font(.system(size: 13, weight: .semibold))
                Text(result.verdictText)
                    .font(.system(size: 8.5))
                    .foregroundStyle(color)
                HStack(spacing: 3) {
                    Text(result.headline)
                        .font(.system(size: 8))
                        .foregroundStyle(.secondary)
                    if result.durationMs > 0 {
                        Text("\(result.durationMs)ms")
                            .font(.system(size: 8))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(9)
        .background(Color(red: 0.11, green: 0.11, blue: 0.13), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(color.opacity(0.35), lineWidth: 1))
    }

    private var color: Color {
        switch result.verdict {
        case .pass: return .green
        case .abnormal: return .yellow
        case .fail: return .red
        case .notRun: return .gray
        }
    }
}
