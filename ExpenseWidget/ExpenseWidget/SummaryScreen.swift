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
    /// 기간 태그 ▾ → 월별 지출 시트
    var onOpenMonths: (() -> Void)? = nil
    /// 「오늘 쓸 돈」 줄 → 이번 달 계획 시트
    var onOpenPlan: (() -> Void)? = nil

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(spacing: 16) {
                if let month = model.viewMonth, !isPlaceholder {
                    MonthBanner(month: month, loading: model.monthSummary == nil && model.monthError == nil,
                                error: model.monthError) {
                        Task { await model.showMonth(nil) }
                    }
                }
                HeroCard(summary: summary,
                         onOpenMonths: isPlaceholder ? nil : onOpenMonths,
                         importing: model.importing,
                         importNotice: model.importNotice,
                         onImport: isPlaceholder ? nil : { Task { await model.importBanksalad() } },
                         onSetBudget: isPlaceholder ? nil : onSetBudget)
                // 이번 달 계획의 오늘 몫 — 계획 화면을 열지 않아도 오늘 얼마 남았는지
                if !isPlaceholder, model.viewMonth == nil, let plan = summary.plan, let today = plan.today {
                    TodayPlanCard(day: today, onOpen: onOpenPlan)
                }
                // 서버 데이터 점검에서 걸린 것(기록에 없는 결제 문자 등) — 이번 달 화면에서만
                if !isPlaceholder, model.viewMonth == nil, !summary.healthIssues.isEmpty {
                    WarningBox(text: "점검: " + summary.healthIssues.joined(separator: " · "),
                               systemImage: "stethoscope")
                }
                if let errorText = model.errorText, !isPlaceholder {
                    WarningBox(text: "새로 불러오지 못해 마지막으로 받은 내용을 보여주고 있어요. \(errorText)",
                               systemImage: "exclamationmark.icloud")
                }
                CalendarCard(summary: summary)
                RecentCard(transactions: summary.recent, excluded: summary.excluded ?? [])
                    .id("recent")
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 28)
        }
        #if DEBUG
        // 개발용: `SIMCTL_CHILD_SCROLL_TO=recent`로 최근 내역(맨 아래 「지출에서 뺀 내역」)까지 내려서 시작
        .task(id: isPlaceholder) {
            guard !isPlaceholder, ProcessInfo.processInfo.environment["SCROLL_TO"] == "recent" else { return }
            try? await Task.sleep(for: .milliseconds(600))
            proxy.scrollTo("recent", anchor: .bottom)
        }
        #endif
        }
        .background(AppColor.background)
        .redacted(reason: isPlaceholder ? .placeholder : [])
        .shimmering(isPlaceholder)
        .allowsHitTesting(!isPlaceholder)
    }
}

// MARK: - 요약 카드

/// 지난 달을 보는 중일 때 맨 위 띠 — "7월 보는 중 · 이번 달로"
struct MonthBanner: View {
    let month: String
    var loading = false
    var error: String?
    let back: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            if loading { ProgressView().controlSize(.small) }
            Text(error.map { "불러오지 못했어요. \($0)" } ?? "\(Int(month.suffix(2)) ?? 0)월 보는 중")
                .lineLimit(2)
            Spacer()
            Button("이번 달로", action: back)
                .fontWeight(.semibold)
        }
        .font(.subheadline)
        .foregroundStyle(error == nil ? Color.accentColor : Color.red)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background((error == nil ? Color.accentColor : Color.red).opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct HeroCard: View {
    let summary: Summary
    /// 기간 태그를 누르면 월별 지출 — 서버가 월별 합계를 보낼 때만
    var onOpenMonths: (() -> Void)? = nil
    var importing = false
    var importNotice: ExpenseViewModel.ImportNotice?
    /// 「뱅크샐러드 불러오기」 — 자리표시(불러오는 중 화면)에선 nil
    var onImport: (() -> Void)? = nil
    var onSetBudget: (() -> Void)? = nil

    /// "9월 1–25일"
    private var periodTag: String {
        let month = Int(summary.periodStart.dropFirst(5).prefix(2)) ?? 0
        let first = Int(summary.periodStart.suffix(2)) ?? 1
        let last = Int(summary.periodEnd.suffix(2)) ?? 0
        return month > 0 ? "\(month)월 \(first)–\(last)일" : ""
    }

    var body: some View {
        // 제목은 화면 제목("이번 달 지출")과 겹쳐서 빼고, 기간 태그만(누르면 월별 지출)
        MonoCard(label: "", tag: onOpenMonths == nil || summary.monthlyTotals == nil ? periodTag : nil) {
            if let onOpenMonths, summary.monthlyTotals != nil {
                Button(action: onOpenMonths) {
                    MonoTag(text: "\(periodTag) ▾")
                }
                .buttonStyle(.plain)
                .accessibilityLabel("월별 지출")
            }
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
            }

            if !summary.byDay.isEmpty {
                CumulativeChart(summary: summary)
                    .stage(padding: 10)
            }

            StatRow(summary: summary)

            if summary.isPastMonth {
                EmptyView()   // 지난 달엔 예산·불러오기가 의미 없어서
            } else if summary.budget > 0 {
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

            if !summary.isPastMonth {
                FreshnessFooter(summary: summary, importing: importing, importNotice: importNotice, onImport: onImport)
            }
        }
    }
}

/// 이번 달 누적 지출 곡선(단조 스플라인 — 점 사이에서 곡선이 부풀거나 꺼지지 않게) + 예산 목표선(1일 0원 → 말일 예산)
/// + 지난달 누적(회색, 같은 날짜끼리). 곡선이 점선 아래면 예산 안에서 쓰는 중. amicro Mono Charts의 KPI 카드·Spline 참고.
/// 누르고 끌면(훑기) 그 날짜의 누적·그날 지출·지난달 같은 날 누적이 뜬다(preflight.html scrubAt과 같은 구성).
struct CumulativeChart: View {
    let summary: Summary
    @State private var selectedDay: Int?

    private struct Point: Identifiable {
        let day: Int
        let value: Int
        var id: Int { day }
    }

    /// 날짜별 합(취소가 더 많은 날은 음수)을 그대로 누적 — 끝점이 합계와 같게
    private var points: [Point] { cumulative(summary.byDay) }
    /// 지난달 누적 — 이번 달 말일까지만(지난달이 더 길면 자른다)
    private var lastPoints: [Point] { Array(cumulative(summary.lastMonthByDay ?? []).prefix(lastDay)) }

    private func cumulative(_ days: [DayTotal]) -> [Point] {
        var total = 0
        return days.enumerated().map { index, day in
            total += day.amount
            return Point(day: index + 1, value: total)
        }
    }

    private var lastDay: Int { max(2, summary.daysInMonth) }
    private var top: Int {
        Int(Double(max(1, points.map(\.value).max() ?? 0, lastPoints.map(\.value).max() ?? 0, summary.budget)) * 1.05)
    }
    /// 달 초에 취소만 있으면 누적이 음수일 수 있다
    private var bottom: Int { min(0, points.map(\.value).min() ?? 0) }
    private var month: Int { Int(summary.periodStart.dropFirst(5).prefix(2)) ?? 0 }

    /// "지난달 이맘때보다 N원 적게" — 마지막 날까지 누적을 지난달 같은 날까지와 비교
    private var comparison: (diff: Int, word: String)? {
        guard let now = points.last, !lastPoints.isEmpty else { return nil }
        let then = lastPoints[min(now.day, lastPoints.count) - 1].value
        return (now.value - then, summary.isPastMonth ? "지난달 같은 날" : "지난달 이맘때")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Chart {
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
                ForEach(lastPoints) { point in
                    LineMark(x: .value("날짜", point.day), y: .value("금액", point.value), series: .value("선", "지난달"))
                        .interpolationMethod(.monotone)
                        .lineStyle(StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                        .foregroundStyle(Color.secondary.opacity(0.55))
                }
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
                if let day = selectedDay, let point = points.first(where: { $0.day == day }) {
                    RuleMark(x: .value("날짜", day))
                        .lineStyle(StrokeStyle(lineWidth: 1))
                        .foregroundStyle(Color.secondary)
                        .annotation(position: .top, spacing: 0,
                                    overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                            scrubTip(day: day, value: point.value)
                        }
                    if let then = lastPoints.first(where: { $0.day == day }) {
                        PointMark(x: .value("날짜", day), y: .value("금액", then.value))
                            .symbolSize(22)
                            .foregroundStyle(Color.secondary)
                    }
                    PointMark(x: .value("날짜", day), y: .value("금액", point.value))
                        .symbolSize(40)
                        .foregroundStyle(Color.primary)
                } else if let last = points.last {
                    PointMark(x: .value("날짜", last.day), y: .value("금액", last.value))
                        .symbolSize(36)
                        .foregroundStyle(Color.primary)
                }
            }
            .chartXScale(domain: 1...lastDay)
            .chartYScale(domain: bottom...top)
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .chartXSelection(value: $selectedDay)
            .frame(height: 88)
            .sensoryFeedback(.selection, trigger: selectedDay)

            if let comparison {
                (Text("── \(comparison.word)보다 ")
                 + Text("\(Won.plain(abs(comparison.diff)))원 \(comparison.diff <= 0 ? "적게" : "많이")")
                    .fontWeight(.semibold)
                    .foregroundColor(comparison.diff <= 0 ? .green : .orange))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.top, 4)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("이번 달 누적 지출 곡선")
    }

    /// 훑기 말풍선 — "9/17 · 누적 132만 / 그날 14,700원 · 지난달 118만"
    private func scrubTip(day: Int, value: Int) -> some View {
        let spent = summary.byDay.first { $0.dayOfMonth == day }?.amount ?? 0
        let then = lastPoints.first { $0.day == day }?.value
        return VStack(alignment: .leading, spacing: 1) {
            Text("\(month)/\(day) · 누적 \(Won.compact(value))")
            Text("그날 \(Won.plain(spent))원" + (then.map { " · 지난달 \(Won.compact($0))" } ?? ""))
                .foregroundStyle(.secondary)
        }
        .font(.system(size: 10.5, design: .monospaced))
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(AppColor.card, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(AppColor.hairlineStrong))
        .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
    }
}

/// 건수 · 하루 평균 · 이달 예상 — 같은 너비 세 칸, 가운데 정렬, 사이에 가는 세로선(2026-09-25 사용자 요청)
struct StatRow: View {
    let summary: Summary

    /// 지난 달 보기: 그 전달 합계 대비 "+10%"
    private var vsPrevious: String {
        let prev = (summary.lastMonthByDay ?? []).reduce(0) { $0 + $1.amount }
        guard prev > 0 else { return "-" }
        let pct = Int(((Double(summary.total) / Double(prev) - 1) * 100).rounded())
        return pct > 0 ? "+\(pct)%" : "\(pct)%"
    }

    var body: some View {
        HStack(spacing: 0) {
            StatCell(label: "건수", value: "\(summary.transactionCount)")
            Divider().frame(height: 30)
            StatCell(label: "하루 평균", value: Won.plain(summary.dailyAverage))
            Divider().frame(height: 30)
            if summary.isPastMonth {
                StatCell(label: "전월 대비", value: vsPrevious)   // 지난 달엔 "이달 예상" 대신
            } else {
                StatCell(label: "이달 예상", value: Won.plain(summary.projectedMonth))
            }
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

/// 예산 막대 — 채움 = 예산을 쓴 비율(넘으면 빨강). 2026-09-27에 "달이 지난 비율" 표시는 뺐다(초과 판단은 이달 예상 기준).
/// amicro Mono Charts의 Bullet Target 참고.
struct BudgetBullet: View {
    let summary: Summary

    private var level: PaceLevel { summary.paceLevel ?? .good }
    private var usedPercent: Int { Int((summary.budgetUsedRatio * 100).rounded()) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Text("예산 \(Won.plain(summary.budget))원")
                Spacer()
                Text("\(usedPercent)%").foregroundStyle(.primary)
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
                }
                .frame(maxHeight: .infinity)
            }
            .frame(height: 14)
        }
    }
}

// MARK: - 최근 내역

struct RecentCard: View {
    let transactions: [Transaction]
    /// 「지출에서 빼기」로 뺀 결제 — 맨 아래 접힌 칸에서 되돌린다
    var excluded: [Transaction] = []

    var body: some View {
        MonoCard(label: "최근 내역", tag: transactions.isEmpty ? nil : "\(transactions.count)건") {
            VStack(spacing: 0) {
                if transactions.isEmpty {
                    Text("이번 달 내역이 아직 없어요.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    ForEach(transactions) { tx in
                        TransactionRow(tx: tx)
                        if tx.id != transactions.last?.id {
                            Divider().padding(.leading, 18)
                        }
                    }
                }
                if !excluded.isEmpty {
                    ExcludedSection(items: excluded)
                }
            }
        }
    }
}

/// 메인 화면의 「오늘 쓸 돈」 한 줄 — 이번 달 계획(plan.js)의 오늘 몫과 오늘 쓴 생활비(고정비·큰 지출 뺀 것). 누르면 계획 화면.
struct TodayPlanCard: View {
    let day: MonthPlan.PlanDay
    var onOpen: (() -> Void)? = nil

    private var spent: Int { day.actual ?? 0 }
    private var left: Int { day.planned - spent }
    private var overdueFixed: Int { (day.fixed ?? []).filter { $0.overdue == true }.count }

    var body: some View {
        Button { onOpen?() } label: {
            HStack(spacing: 12) {
                Image(systemName: "calendar.badge.clock")
                    .font(.title3)
                    .foregroundStyle(Color.accentColor)
                VStack(alignment: .leading, spacing: 2) {
                    Text("오늘 쓸 돈")
                        .font(.subheadline.weight(.semibold))
                    Text(overdueFixed > 0 ? "계획 \(Won.compact(day.planned)) · 씀 \(Won.compact(spent)) · 안 나간 고정비 \(overdueFixed)건"
                                          : "계획 \(Won.compact(day.planned)) · 씀 \(Won.compact(spent))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: 8)
                Text(left >= 0 ? "\(Won.compact(left)) 남음" : "\(Won.compact(-left)) 넘음")
                    .font(.headline)
                    .monospacedDigit()
                    .foregroundStyle(left >= 0 ? Color.primary : Color.orange)
                if onOpen != nil {
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(14)
            .background(AppColor.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(onOpen == nil)
        .accessibilityLabel("오늘 쓸 돈 \(left >= 0 ? "\(left)원 남음" : "\(-left)원 넘음"), 이번 달 계획 열기")
    }
}
