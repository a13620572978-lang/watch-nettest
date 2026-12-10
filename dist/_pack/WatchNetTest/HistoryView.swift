import SwiftUI

struct HistoryView: View {
    @ObservedObject var runner: TestRunner

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                if runner.rounds.isEmpty {
                    Text("暂无历史记录")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(Array(runner.rounds.enumerated().reversed()), id: \.offset) { idx, round in
                        VStack(alignment: .leading, spacing: 4) {
                            Text("第 \(idx + 1) 轮 · \(round.first.map { timeText($0.startedAt) } ?? "")")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(.secondary)
                            ForEach(round.indices, id: \.self) { i in
                                let r = round[i]
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(colorFor(r.color))
                                        .frame(width: 6, height: 6)
                                    Text(r.targetTitle)
                                        .font(.system(size: 10))
                                    Spacer()
                                    Text(r.statusCode.map { String($0) } ?? "ERR")
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color(white: 0.1)))
                    }
                }
                Text("仅保留最近 100 轮")
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 12)
        }
        .background(Color.black.ignoresSafeArea())
        .navigationTitle("历史")
    }

    private func colorFor(_ c: ResultColor) -> Color {
        switch c {
        case .green: return .green
        case .yellow: return .yellow
        case .red: return .red
        case .gray: return .gray
        }
    }

    private func timeText(_ d: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "MM-dd HH:mm"
        return f.string(from: d)
    }
}
