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
                VStack(spacing: 16) {
                if yearMonths.count > 0 {
                    yearCard(thisYear)
                }
                // 1~3월엔 올해 카드가 한두 달치뿐이라 작년 1년 합계도 같이(2026-12-01 사용자 — 1월이 되면 2026년 합계가 사라지던 것)
                if showLastYear {
                    yearCard(thisYear - 1)
                }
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
                    VStack(spacing: 0) {
                        let newestFirst = Array(months.reversed())
                        ForEach(Array(newestFirst.enumerated()), id: \.element.id) { index, month in
                            row(month, previous: index + 1 < newestFirst.count ? newestFirst[index + 1] : nil)
                            if index < newestFirst.count - 1 { Divider() }
                        }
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

    // MARK: 올해 합계 (2026-11-26 사용자: "이번 년도 총 지출 얼마임?")

    /// 그 해 1월부터 보관 중인 달 — 이번 달은 진행 중
    private func monthsOf(_ year: Int) -> [MonthTotal] { months.filter { $0.year == year } }
    private var yearMonths: [MonthTotal] { monthsOf(thisYear) }
    /// 올해 3월까지는 작년 카드도 보여 준다(작년 달이 보관돼 있을 때)
    private var showLastYear: Bool {
        (months.last?.monthNumber ?? 12) <= 3 && !monthsOf(thisYear - 1).isEmpty
    }
    /// 1월부터 다 있어야 "1–N월"(보관 기간 때문에 앞 달이 빠졌으면 "N월부터")
    private func yearLabel(_ list: [MonthTotal]) -> String {
        guard let first = list.first else { return "" }
        let last = list.last?.monthNumber ?? first.monthNumber
        if first.monthNumber == last { return "\(last)월" }
        return first.monthNumber == 1 ? "1–\(last)월" : "\(first.monthNumber)–\(last)월"
    }

    private func yearCard(_ year: Int) -> some View {
        let list = monthsOf(year)
        let yearTotal = list.reduce(0) { $0 + $1.total }
        let yearFull = list.filter { !$0.isPartial }
        let most = yearFull.max { $0.total < $1.total }
        let least = yearFull.min { $0.total < $1.total }
        let avg = yearFull.isEmpty ? 0 : yearFull.reduce(0) { $0 + $1.total } / yearFull.count
        return MonoCard(label: "\(year)년 지출", tag: yearLabel(list)) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(Won.plain(yearTotal))
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text("원")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 0) {
                StatCell(label: "월평균", value: avg > 0 ? Won.compact(avg) : "-")
                Divider().frame(height: 30)
                StatCell(label: most.map { "많이 · \($0.monthNumber)월" } ?? "많이", value: most.map { Won.compact($0.total) } ?? "-")
                Divider().frame(height: 30)
                StatCell(label: least.map { "적게 · \($0.monthNumber)월" } ?? "적게", value: least.map { Won.compact($0.total) } ?? "-")
            }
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
