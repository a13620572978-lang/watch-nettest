import SwiftUI

struct HistoryView: View {
    let rounds: [Round]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                if rounds.isEmpty {
                    Text("暂无记录")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .padding(.top, 24)
                } else {
                    VStack(spacing: 6) {
                        ForEach(rounds.reversed()) { round in
                            NavigationLink {
                                RoundDetailView(round: round)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(round.ts.formatted(date: .omitted, time: .standard))
                                            .font(.system(size: 11, weight: .medium))
                                        Text("\(round.results.count) 项 · \(round.runMode)")
                                            .font(.system(size: 7.5))
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    HStack(spacing: 3) {
                                        ForEach(round.results) { r in
                                            Circle().fill(color(r.verdict)).frame(width: 7, height: 7)
                                        }
                                    }
                                }
                                .padding(8)
                                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 9))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 4)
                }
            }
            .navigationTitle("历史")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }

    private func color(_ v: Verdict) -> Color {
        switch v {
        case .pass: return .green
        case .abnormal: return .yellow
        case .fail: return .red
        case .notRun: return .gray
        }
    }
}

struct RoundDetailView: View {
    let round: Round

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                ForEach(round.results) { result in
                    NavigationLink {
                        DetailView(result: result)
                    } label: {
                        ResultCard(result: result)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 4)
        }
        .navigationTitle(round.ts.formatted(date: .omitted, time: .shortened))
    }
}
