import SwiftUI
import Charts

// MARK: - 월별 지출 (요약 카드의 기간 태그 ▾ → 시트)
//
// 서버가 보관 중인 달(최대 13개월, merge.js coveredMonths)의 합계를 막대로 — 평균 점선, 이번 달은 예상까지 옅게.
// 막대나 목록에서 달을 누르면 메인 화면 전체가 그 달 요약(GET ?month=)으로 바뀐다. preflight.html renderMonths()와 같은 구성.

struct MonthsScreen: View {
    @ObservedObject var model: ExpenseViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var tapped: String?

    private var months: [MonthTotal] { model.summary?.monthlyTotals ?? [] }
    private var fullMonths: [MonthTotal] { months.filter { !$0.isPartial } }
    private var average: Int {
        guard !fullMonths.isEmpty else { return 0 }
        return fullMonths.reduce(0) { $0 + $1.total } / fullMonths.count
    }
    /// 이번 달 예상(서버 projectedMonth) — 이번 달 막대 위에 옅게
    private var projected: Int { model.summary?.projectedMonth ?? 0 }
    private var selected: String? { model.viewMonth ?? months.first(where: \.isPartial)?.month }
    private var thisYear: Int { months.last?.year ?? 0 }

    var body: some View {
        NavigationStack {
            ScrollView {
                MonoCard(label: "월별 지출", tag: months.isEmpty ? nil : "최근 \(months.count)개월") {
                    if average > 0 {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(Won.compact(average))
                                .font(.system(size: 22, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                            Text("원 월평균")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    if !months.isEmpty {
                        bars.stage(padding: 12)
                    }
                    if fullMonths.isEmpty {
                        Text("뱅크샐러드에서 1년치를 내보내고 불러오면 지난 달이 채워져요.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    VStack(spacing: 0) {
                        let newestFirst = Array(months.reversed())
                        ForEach(Array(newestFirst.enumerated()), id: \.element.id) { index, month in
                            row(month, previous: index + 1 < newestFirst.count ? newestFirst[index + 1] : nil)
                            if index < newestFirst.count - 1 { Divider() }
                        }
                    }
                }
                .padding(16)
            }
            .background(AppColor.background)
            .navigationTitle("월별 지출")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("닫기") { dismiss() }
                }
            }
            .sensoryFeedback(.selection, trigger: tapped)
        }
    }

    private var bars: some View {
        Chart {
            ForEach(months) { month in
                if month.isPartial, projected > month.total {
                    BarMark(x: .value("달", month.month), yStart: .value("금액", month.total), yEnd: .value("금액", projected), width: .ratio(0.62))
                        .foregroundStyle(Color.accentColor.opacity(0.22))
                        .clipShape(RoundedRectangle(cornerRadius: 3))
                }
                BarMark(x: .value("달", month.month), y: .value("금액", month.total), width: .ratio(0.62))
                    .foregroundStyle(month.month == selected ? Color.accentColor : Color.primary.opacity(0.7))
                    .clipShape(RoundedRectangle(cornerRadius: 3))
            }
            if average > 0 {
                RuleMark(y: .value("평균", average))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 4]))
                    .foregroundStyle(Color.secondary)
                    .annotation(position: .top, alignment: .trailing, spacing: 1) {
                        Text("평균 \(Won.compact(average))")
                            .font(.system(size: 9, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
            }
        }
        .chartXAxis {
            AxisMarks { value in
                AxisValueLabel {
                    if let key = value.as(String.self) {
                        Text("\(Int(key.suffix(2)) ?? 0)")
                            .font(.system(size: 9, design: .monospaced))
                    }
                }
            }
        }
        .chartYAxis(.hidden)
        .chartXSelection(value: $tapped)
        .onChange(of: tapped) { _, month in
            guard let month else { return }
            pick(month)
        }
        .frame(height: 120)
        .accessibilityLabel("월별 지출 막대그래프")
    }

    private func row(_ month: MonthTotal, previous: MonthTotal?) -> some View {
        let isSelected = month.month == selected
        let change: Int? = {
            guard !month.isPartial, let previous, previous.total > 0 else { return nil }
            return Int(((Double(month.total) / Double(previous.total) - 1) * 100).rounded())
        }()
        return Button {
            pick(month.month)
        } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text((month.year == thisYear ? "" : "\(month.year)년 ") + "\(month.monthNumber)월" + (month.isPartial ? " · 진행 중" : ""))
                        .fontWeight(isSelected ? .semibold : .regular)
                        .foregroundStyle(isSelected ? Color.accentColor : Color.primary)
                    if month.isPartial, projected > 0 {
                        Text("예상 \(Won.plain(projected))원")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Text(Won.plain(month.total))
                    .monospacedDigit()
                    .fontWeight(.medium)
                if let change {
                    Text("\(change > 0 ? "▲" : "▼")\(abs(change))%")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(change > 0 ? Color.orange : Color.green)
                        .frame(width: 44, alignment: .trailing)
                } else {
                    Color.clear.frame(width: 44, height: 1)
                }
            }
            .padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func pick(_ month: String) {
        Task { await model.showMonth(month) }
        dismiss()
    }
}
