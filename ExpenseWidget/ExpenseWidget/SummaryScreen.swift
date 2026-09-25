import SwiftUI
import Charts

// MARK: - 메인 화면: 요약 → 캘린더 → 최근 내역
//
// preflight.html 3번 섹션 「메인 화면」과 같은 순서·구성. 카테고리는 오른쪽 위 ◔ 아이콘(CategoryScreen)으로 뺐다.

struct SummaryScreen: View {
    let summary: Summary
    @ObservedObject var model: ExpenseViewModel
    /// 처음 불러오는 동안 같은 틀에 회색 자리표시를 보여줄 때
    var isPlaceholder = false
    /// 이번 달 예산이 없을 때 요약 카드의 「이번 달 예산 설정」 → 설정 화면
    var onSetBudget: (() -> Void)? = nil

    /// 이번 실행에서 서버를 제대로 불러왔을 때만 "정기 확인 지연"을 따진다(캐시만 보고 오해하지 않게)
    private var missedCheck: Date? {
        guard !isPlaceholder, model.loadedAt != nil, model.errorText == nil else { return nil }
        return Freshness.missedCheck(updatedAt: KST.parse(summary.updatedAt))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                HeroCard(summary: summary, missedCheck: missedCheck, onSetBudget: isPlaceholder ? nil : onSetBudget)
                if let errorText = model.errorText, !isPlaceholder {
                    WarningBox(text: "새로 불러오지 못해 마지막으로 받은 내용을 보여주고 있어요. \(errorText)",
                               systemImage: "exclamationmark.icloud")
                }
                CalendarCard(summary: summary)
                RecentCard(transactions: summary.recent)
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 28)
        }
        .background(AppColor.background)
        .redacted(reason: isPlaceholder ? .placeholder : [])
        .shimmering(isPlaceholder)
        .allowsHitTesting(!isPlaceholder)
    }
}

// MARK: - 요약 카드

struct HeroCard: View {
    let summary: Summary
    var missedCheck: Date?
    var onSetBudget: (() -> Void)? = nil

    /// "9월 1–25일"
    private var periodTag: String {
        let month = Int(summary.periodStart.dropFirst(5).prefix(2)) ?? 0
        let first = Int(summary.periodStart.suffix(2)) ?? 1
        let last = Int(summary.periodEnd.suffix(2)) ?? 0
        return month > 0 ? "\(month)월 \(first)–\(last)일" : ""
    }

    var body: some View {
        MonoCard(label: "이번 달 지출", tag: periodTag) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(Won.plain(summary.total))
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(summary.total)))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("원")
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.secondary)
                if let level = summary.paceLevel {
                    Text(level.word)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(level.tint)
                }
            }

            if !summary.byDay.isEmpty {
                CumulativeChart(summary: summary)
                    .stage(padding: 10)
            }

            StatRow(summary: summary)

            if summary.budget > 0 {
                BudgetBullet(summary: summary)
            } else if let onSetBudget {
                // 예산은 매달 1일에 초기화된다 — 새 달이면 여기서 바로 다시 정한다
                Button(action: onSetBudget) {
                    Label("이번 달 예산 설정", systemImage: "plus")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.18)))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }

            FreshnessFooter(summary: summary, missedCheck: missedCheck)
        }
    }
}

/// 이번 달 누적 지출 곡선(단조 스플라인 — 점 사이에서 곡선이 부풀거나 꺼지지 않게) + 예산 목표선(1일 0원 → 말일 예산).
/// 곡선이 점선 아래면 예산 안에서 쓰는 중. amicro Mono Charts의 KPI 카드·Spline 참고.
struct CumulativeChart: View {
    let summary: Summary

    private struct Point: Identifiable {
        let day: Int
        let value: Int
        var id: Int { day }
    }

    /// 날짜별 합(취소가 더 많은 날은 음수)을 그대로 누적 — 끝점이 합계와 같게
    private var points: [Point] {
        var total = 0
        return summary.byDay.map { day in
            total += day.amount
            return Point(day: day.dayOfMonth, value: total)
        }
    }

    private var lastDay: Int { max(2, summary.daysInMonth) }
    private var top: Int { Int(Double(max(1, points.map(\.value).max() ?? 0, summary.budget)) * 1.05) }
    /// 달 초에 취소만 있으면 누적이 음수일 수 있다
    private var bottom: Int { min(0, points.map(\.value).min() ?? 0) }

    var body: some View {
        VStack(spacing: 2) {
            Chart {
                ForEach(points) { point in
                    AreaMark(x: .value("날짜", point.day), y: .value("금액", point.value), stacking: .unstacked)
                        .interpolationMethod(.monotone)
                        .foregroundStyle(LinearGradient(colors: [Color.primary.opacity(0.2), Color.primary.opacity(0)],
                                                        startPoint: .top, endPoint: .bottom))
                    LineMark(x: .value("날짜", point.day), y: .value("금액", point.value), series: .value("선", "누적"))
                        .interpolationMethod(.monotone)
                        .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                        .foregroundStyle(Color.primary)
                }
                if summary.budget > 0 {
                    LineMark(x: .value("날짜", 1), y: .value("금액", 0), series: .value("선", "예산"))
                        .lineStyle(StrokeStyle(lineWidth: 1.2, dash: [3, 4]))
                        .foregroundStyle(Color.secondary)
                    LineMark(x: .value("날짜", lastDay), y: .value("금액", summary.budget), series: .value("선", "예산"))
                        .lineStyle(StrokeStyle(lineWidth: 1.2, dash: [3, 4]))
                        .foregroundStyle(Color.secondary)
                        .annotation(position: .bottom, alignment: .trailing, spacing: 2) {
                            Text("예산 \(Won.compact(summary.budget))")
                                .font(.system(size: 9, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                }
                if let last = points.last {
                    PointMark(x: .value("날짜", last.day), y: .value("금액", last.value))
                        .symbolSize(36)
                        .foregroundStyle(Color.primary)
                }
            }
            .chartXScale(domain: 1...lastDay)
            .chartYScale(domain: bottom...top)
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .frame(height: 88)

            HStack {
                Text("1일")
                Spacer()
                Text("\(lastDay)일")
            }
            .font(.system(size: 9.5, design: .monospaced))
            .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("이번 달 누적 지출 곡선")
    }
}

/// 건수 · 하루 평균 · 이달 예상 — 같은 너비 세 칸, 가운데 정렬, 사이에 가는 세로선(2026-09-25 사용자 요청)
struct StatRow: View {
    let summary: Summary

    var body: some View {
        HStack(spacing: 0) {
            StatCell(label: "건수", value: "\(summary.transactionCount)")
            Divider().frame(height: 30)
            StatCell(label: "하루 평균", value: Won.plain(summary.dailyAverage))
            Divider().frame(height: 30)
            StatCell(label: "이달 예상", value: Won.plain(summary.projectedMonth))
        }
    }
}

struct StatCell: View {
    let label: String
    let value: String

    var body: some View {
        VStack(spacing: 3) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }
}

/// 예산 막대 — 채움 = 예산을 쓴 비율, 세로 표시 = 이번 달이 지난 비율(표시보다 채움이 짧으면 여유).
/// amicro Mono Charts의 Bullet Target 참고.
struct BudgetBullet: View {
    let summary: Summary

    private var level: PaceLevel { summary.paceLevel ?? .good }
    private var usedPercent: Int { Int((summary.budgetUsedRatio * 100).rounded()) }
    private var monthPercent: Int { Int((summary.monthProgress * 100).rounded()) }

    private var caption: String {
        switch level {
        case .critical: "예산 \(Won.plain(abs(summary.budgetRemaining)))원 초과"
        case .warning: "예산 \(usedPercent)% 사용 · 달의 \(monthPercent)%가 지났으니 이 속도면 넘깁니다"
        case .good: "예산 \(usedPercent)% 사용 · 달의 \(monthPercent)%가 지났으니 여유 있습니다"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Text("예산 \(Won.plain(summary.budget))원")
                Spacer()
                Text("\(usedPercent)%").foregroundStyle(.primary)
                Text("/ 달 \(monthPercent)%").foregroundStyle(.tertiary)
            }
            .font(.caption)
            .monospacedDigit()
            .foregroundStyle(.secondary)

            GeometryReader { geo in
                let width = geo.size.width
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(0.08))
                        .frame(height: 8)
                    Capsule()
                        .fill(level == .critical ? Color.red : Color.primary.opacity(0.85))
                        .frame(width: max(6, width * min(summary.budgetUsedRatio, 1)), height: 8)
                    RoundedRectangle(cornerRadius: 2)
                        .fill(level.tint)
                        .frame(width: 4, height: 14)
                        .offset(x: min(max(0, width * summary.monthProgress - 2), width - 4))
                }
                .frame(maxHeight: .infinity)
            }
            .frame(height: 14)

            Text(caption)
                .font(.caption)
                .foregroundStyle(level == .good ? Color.secondary : level.tint)
        }
    }
}

// MARK: - 최근 내역

struct RecentCard: View {
    let transactions: [Transaction]

    var body: some View {
        MonoCard(label: "최근 내역", tag: transactions.isEmpty ? nil : "\(transactions.count)건") {
            if transactions.isEmpty {
                Text("이번 달 내역이 아직 없어요.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                VStack(spacing: 0) {
                    ForEach(transactions) { tx in
                        TransactionRow(tx: tx)
                        if tx.id != transactions.last?.id {
                            Divider().padding(.leading, 18)
                        }
                    }
                }
            }
        }
    }
}
