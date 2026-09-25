import SwiftUI

// MARK: - 캘린더 카드 (메인 화면, 요약 바로 아래)
//
// preflight.html의 캘린더(renderCalendar)를 옮긴 것 — 색 램프·만원 단위 압축(Won.compact)·날짜별 상세가 같은 규칙.
// 2026-09-25에 따로 열던 캘린더 시트(📅)를 없애고 메인 화면에 넣었다. amicro의 Activity Heatmap 참고.

struct CalendarCard: View {
    let summary: Summary
    @State private var selectedDate: String?
    @Environment(\.colorScheme) private var colorScheme

    private var byDayMap: [String: Int] {
        Dictionary(summary.byDay.map { ($0.date, $0.amount) }, uniquingKeysWith: { first, _ in first })
    }
    private var maxAmount: Int { max(1, summary.byDay.map(\.amount).max() ?? 1) }
    private var year: Int { Int(summary.periodStart.prefix(4)) ?? 0 }
    private var month: Int { Int(summary.periodStart.dropFirst(5).prefix(2)) ?? 0 }
    private var todayAmount: Int { byDayMap[summary.periodEnd] ?? 0 }
    private var topDay: DayTotal? { summary.byDay.filter { $0.amount > 0 }.max { $0.amount < $1.amount } }
    /// 지나간 날 중 지출이 0원인 날(오늘은 아직 안 끝났으니 빼고 센다)
    private var noSpendDays: Int { summary.byDay.filter { $0.amount == 0 && $0.date != summary.periodEnd }.count }

    /// 그 달 1일의 요일. 0=일요일 … 6=토요일 (JS의 Date.getDay()와 동일한 기준)
    private var firstWeekday: Int {
        var comps = DateComponents()
        comps.year = year; comps.month = month; comps.day = 1
        let cal = Calendar(identifier: .gregorian)
        guard year > 0, month > 0, let date = cal.date(from: comps) else { return 0 }
        return cal.component(.weekday, from: date) - 1
    }

    private let weekdaySymbols = ["일", "월", "화", "수", "목", "금", "토"]
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

    var body: some View {
        MonoCard(label: "캘린더", tag: month > 0 ? "\(month)월" : nil) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(Won.plain(todayAmount))
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(todayAmount)))
                Text("원 · 오늘")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if year > 0 {
                LazyVGrid(columns: columns, spacing: 4) {
                    ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { index, symbol in
                        Text(symbol)
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(index == 0 ? .red : (index == 6 ? .accentColor : .secondary))
                            .frame(maxWidth: .infinity)
                    }
                    ForEach(0..<firstWeekday, id: \.self) { _ in
                        Color.clear
                    }
                    ForEach(1...max(1, summary.daysInMonth), id: \.self) { day in
                        dayCell(day)
                    }
                }
                .stage(padding: 10)

                if let selectedDate {
                    DayDetail(
                        date: selectedDate,
                        amount: byDayMap[selectedDate] ?? 0,
                        transactions: summary.transactions ?? summary.recent,
                        isComplete: summary.transactions != nil
                    )
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            } else {
                Text("표시할 날짜가 없습니다.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } footer: {
            HStack {
                if let topDay {
                    Text("최다 \(topDay.dayOfMonth)일 \(Won.plain(topDay.amount))원")
                } else {
                    Text("아직 지출 없음")
                }
                Spacer()
                Text("무지출 \(noSpendDays)일")
            }
        }
        .sensoryFeedback(.selection, trigger: selectedDate)
    }

    @ViewBuilder
    private func dayCell(_ day: Int) -> some View {
        let ds = String(format: "%04d-%02d-%02d", year, month, day)
        if let amount = byDayMap[ds] {
            let ratio = Double(amount) / Double(maxAmount)
            let isToday = ds == summary.periodEnd
            let isSelected = ds == selectedDate
            Button {
                withAnimation(.snappy) {
                    selectedDate = isSelected ? nil : ds
                }
            } label: {
                // Color.clear를 기준 도형으로 삼아 aspectRatio를 겁니다 — VStack(글자)에
                // 직접 걸면 글자의 실제 높이가 먼저 잡혀서 정사각형이 아니라 납작하게 나옵니다.
                Color.clear
                    .aspectRatio(1, contentMode: .fit)
                    .background(cellColor(ratio: ratio, amount: amount))
                    .overlay {
                        VStack(spacing: 2) {
                            Text("\(day)")
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            Text(amount > 0 ? Won.compact(amount) : "-")
                                .font(.system(size: 8, design: .monospaced))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                .opacity(0.8)
                        }
                        .foregroundStyle(textColor(ratio: ratio, amount: amount))
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(
                                isSelected ? Color.primary : (isToday ? Color.accentColor : .clear),
                                lineWidth: isSelected ? 2 : 1.5
                            )
                    }
                    .scaleEffect(isSelected ? 1.06 : 1)
                    .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isSelected)
            }
            .buttonStyle(.plain)
        } else {
            // 아직 지나지 않은 날 — 데이터가 없음
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    Text("\(day)")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.tertiary)
                }
        }
    }

    /// preflight.html 의 --ramp-lo ↔ --ramp-hi 보간과 같은 계산.
    /// 밝은 화면: 연한 파랑 → 진한 파랑(많이 쓸수록 진하게), 어두운 화면: 어두운 파랑 → 밝은 파랑(많이 쓸수록 밝게).
    private func cellColor(ratio: Double, amount: Int) -> Color {
        guard amount > 0 else { return Color(.tertiarySystemFill) }
        let t = min(1, max(0, 0.25 + 0.75 * ratio))
        let (lo, hi) = colorScheme == .dark
            ? ((r: 0.094, g: 0.310, b: 0.584), (r: 0.620, g: 0.773, b: 0.957))   // #184f95 → #9ec5f4
            : ((r: 0.804, g: 0.886, b: 0.984), (r: 0.110, g: 0.361, b: 0.671))   // #cde2fb → #1c5cab
        return Color(
            red: lo.r + (hi.r - lo.r) * t,
            green: lo.g + (hi.g - lo.g) * t,
            blue: lo.b + (hi.b - lo.b) * t
        )
    }

    private func textColor(ratio: Double, amount: Int) -> Color {
        guard amount > 0, ratio > 0.55 else { return .primary }
        return colorScheme == .dark ? .black : .white
    }
}

/// 날짜를 탭하면 캘린더 아래 나오는 상세.
/// 서버가 이번 달 전체 내역(transactions)을 주면 그날 것을 전부 보여준다.
/// 옛 서버 응답(transactions 없음)이면 최근 20건(recent)으로 대신하고 그 사실을 안내한다.
struct DayDetail: View {
    let date: String
    let amount: Int
    let transactions: [Transaction]
    /// true면 transactions가 이번 달 전체, false면 최근 20건뿐
    let isComplete: Bool

    private var items: [Transaction] {
        transactions.filter { $0.date == date }.sorted { $0.time < $1.time }
    }

    private var label: String {
        let parts = date.split(separator: "-")
        guard parts.count == 3 else { return date }
        return "\(Int(parts[1]) ?? 0)월 \(Int(parts[2]) ?? 0)일"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Divider()
            HStack(alignment: .firstTextBaseline) {
                Text(label).font(.subheadline).fontWeight(.semibold)
                if !items.isEmpty {
                    Text("\(items.count)건").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Text(Won.text(amount))
                    .font(.system(.body, design: .rounded))
                    .fontWeight(.bold)
                    .monospacedDigit()
            }
            .padding(.top, 6)

            if amount == 0 && items.isEmpty {
                Text("이 날은 지출이 없었습니다.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else if items.isEmpty {
                Text(isComplete
                     ? "이 날 내역을 찾지 못했습니다."
                     : "지금 서버는 최근 20건만 보내줘서 이 날짜 내역은 아직 안 보여요(총액은 정확합니다).")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(items) { tx in
                    TransactionRow(tx: tx, showDate: false)
                }
                if !isComplete {
                    Text("지금 서버는 최근 20건만 보내줘서, 이 날 내역이 다 안 보일 수 있어요.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}
