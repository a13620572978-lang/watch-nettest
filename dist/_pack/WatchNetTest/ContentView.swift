import SwiftUI

struct ContentView: View {
    @ObservedObject var runner: TestRunner

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) {
                    HStack(spacing: 8) {
                        Button {
                            runner.runAll()
                        } label: {
                            Label("全部", systemImage: "play.fill")
                        }
                        .disabled(runner.isRunning)

                        Button {
                            if runner.continuous {
                                runner.stop()
                            } else {
                                runner.startContinuous()
                            }
                        } label: {
                            Label(runner.continuous ? "停止" : "连续", systemImage: runner.continuous ? "stop.fill" : "repeat")
                        }
                        .disabled(runner.isRunning && !runner.continuous)
                    }
                    .buttonStyle(.bordered)
                    .font(.system(size: 12))

                    ForEach(TestTarget.all) { target in
                        NavigationLink(value: target) {
                            TargetCard(
                                target: target,
                                result: runner.latest[target.id],
                                isRunning: runner.runningTargetID == target.id
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    HStack(spacing: 8) {
                        NavigationLink(value: "history") {
                            Text("历史 \(runner.roundIndex)")
                                .font(.system(size: 11))
                        }
                        NavigationLink(value: "settings") {
                            Text("设置")
                                .font(.system(size: 11))
                        }
                        Button("清除") { runner.clearHistory() }
                            .font(.system(size: 11))
                    }
                    .padding(.vertical, 4)

                    if runner.continuous {
                        Text("连续测试中 · 每轮 60s")
                            .font(.system(size: 9))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 6)
                .padding(.bottom, 10)
            }
            .background(Color.black.ignoresSafeArea())
            .navigationTitle("WatchNetTest")
            .navigationDestination(for: TestTarget.self) { target in
                DetailView(target: target, result: runner.latest[target.id], runner: runner)
            }
            .navigationDestination(for: String.self) { value in
                if value == "history" {
                    HistoryView(runner: runner)
                } else {
                    SettingsView()
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

struct TargetCard: View {
    let target: TestTarget
    let result: TestResult?
    let isRunning: Bool

    private var color: Color {
        if isRunning { return .cyan }
        switch result?.color {
        case .green: return .green
        case .yellow: return .yellow
        case .red: return .red
        default: return .gray
        }
    }

    var body: some View {
        HStack(spacing: 9) {
            Circle()
                .fill(color)
                .frame(width: 9, height: 9)

            VStack(alignment: .leading, spacing: 2) {
                Text(target.title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                if isRunning {
                    Text("测试中…")
                        .font(.system(size: 10))
                        .foregroundStyle(.cyan)
                } else if let r = result {
                    Text("\(r.statusCode.map { String($0) } ?? "—") · \(r.durationText)")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                } else {
                    Text("未测试")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 4)

            Image(systemName: "chevron.right")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(white: 0.12))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(color.opacity(0.55), lineWidth: 1)
        )
    }
}
