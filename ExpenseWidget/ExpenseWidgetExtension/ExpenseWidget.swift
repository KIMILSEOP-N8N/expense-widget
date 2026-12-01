import WidgetKit
import SwiftUI

// MARK: - 타임라인

struct ExpenseEntry: TimelineEntry {
    let date: Date
    let summary: Summary?
    let errorText: String?

    static func placeholder() -> ExpenseEntry {
        ExpenseEntry(date: Date(), summary: .placeholder, errorText: nil)
    }
}

struct ExpenseProvider: TimelineProvider {
    func placeholder(in context: Context) -> ExpenseEntry {
        .placeholder()
    }

    func getSnapshot(in context: Context, completion: @escaping (ExpenseEntry) -> Void) {
        // 위젯 갤러리에서 고를 때는 항상 예쁜 더미를 보여줍니다.
        if context.isPreview {
            completion(.placeholder())
            return
        }
        completion(ExpenseEntry(date: Date(),
                                summary: SharedStore.shared.cachedSummary ?? .placeholder,
                                errorText: nil))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ExpenseEntry>) -> Void) {
        Task {
            let store = SharedStore.shared
            var entry: ExpenseEntry

            do {
                let summary = try await APIClient.shared.fetchSummary()
                entry = ExpenseEntry(date: Date(), summary: summary, errorText: nil)
            } catch {
                // 실패해도 마지막으로 받아둔 값을 계속 보여줍니다.
                let message = (error as? APIError)?.errorDescription ?? error.localizedDescription
                store.lastError = message
                entry = ExpenseEntry(date: Date(), summary: store.cachedSummary, errorText: message)
            }

            // 서버 요약은 결제 문자가 올 때와 앱에서 「뱅크샐러드 불러오기」를 누를 때 바뀐다(그때는 앱·단축어가
            // 위젯을 바로 다시 그린다). 그 밖엔 1시간 간격 + 자정 직후(오늘·월초 요약) — iOS 위젯 새로고침 예산
            // (하루 40~70회 안팎)을 아껴서, 결제 문자 단축어의 「지출 위젯 새로고침」이 예산 부족으로 밀리지 않게 한다.
            let now = Date()
            let afterMidnight = KST.nextMidnight(after: now).addingTimeInterval(60)
            let next = min(afterMidnight, now.addingTimeInterval(60 * 60))
            completion(Timeline(entries: [entry], policy: .after(next)))
        }
    }
}

// MARK: - 위젯 정의

struct ExpenseWidget: Widget {
    let kind = "ExpenseWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ExpenseProvider()) { entry in
            ExpenseWidgetView(entry: entry)
                // 투명 배경. iOS 17+ 는 containerBackground 선언 자체가 필수라 생략할 수 없다.
                // ⚠ 실기기 실측(2026-08-27): 완전히 투명한 Color.clear(알파 0)를 주면
                //   iOS가 "배경을 안 준 것"으로 취급해 검정 계열 기본 머티리얼로 대체해버렸다
                //   (Reduce Transparency·위젯 테마 둘 다 기본값인데도 재현됨).
                //   알파를 0이 아닌 극히 작은 값으로 주면 "배경을 줬다"고 인식해 진짜로 투명해진다.
                .containerBackground(Color.black.opacity(0.001), for: .widget)
        }
        .configurationDisplayName("이번 달 지출")
        .description("매월 1일부터 지금까지 쓴 금액(카드·계좌·간편결제)을 보여줍니다.")
        .supportedFamilies([
            .systemSmall, .systemMedium, .systemLarge,
            .accessoryCircular, .accessoryRectangular, .accessoryInline,   // 잠금화면
        ])
    }
}

/// 「오늘 쓸 돈」 위젯(2026-12-01 사용자: 계획을 앱 안 열고 보기) — 이번 달 계획(plan.js)의 오늘 몫.
/// 기존 「이번 달 지출」 위젯 모양(사용자가 정한 숫자만·흰색)은 그대로 두고 따로 고르게 했다. 같은 타임라인(요약)을 쓴다.
struct TodayPlanWidget: Widget {
    let kind = "TodayPlanWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ExpenseProvider()) { entry in
            TodayPlanWidgetView(entry: entry)
                .containerBackground(Color.black.opacity(0.001), for: .widget)   // 투명(위 ExpenseWidget 주석 참고)
        }
        .configurationDisplayName("오늘 쓸 돈")
        .description("이번 달 계획에서 오늘 남은 돈과 이번 달 남은 생활비를 보여줍니다.")
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

@main
struct ExpenseWidgetBundle: WidgetBundle {
    var body: some Widget {
        ExpenseWidget()
        TodayPlanWidget()
    }
}

// MARK: - 루트 뷰

struct ExpenseWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ExpenseEntry

    var body: some View {
        if let summary = entry.summary {
            switch family {
            case .systemSmall:  SmallView(summary: summary, fetchFailed: entry.errorText != nil)
            case .systemMedium: MediumView(summary: summary, fetchFailed: entry.errorText != nil)
            case .accessoryCircular:    AccessoryCircularView(summary: summary)
            case .accessoryRectangular: AccessoryRectangularView(summary: summary)
            case .accessoryInline:      AccessoryInlineView(summary: summary)
            default:             LargeView(summary: summary, fetchFailed: entry.errorText != nil)
            }
        } else {
            EmptyStateView(message: entry.errorText ?? "앱을 열어 서버 주소와 토큰을 입력하세요.")
        }
    }
}

// MARK: - 잠금화면 (accessory 계열)
//
// 잠금화면 위젯은 색을 지정해도 iOS가 무시하고 자체 "vibrant"(단색·반투명) 렌더링으로
// 강제 변환한다 — 홈 화면과 달리 흰색·볼드 지정이 안 먹는 게 정상이다. 그래서 색은
// 아예 안 주고 시스템 기본(.primary)에 맡긴다. 공간이 극히 좁아 축약 표기(Won.compact)를 쓴다.
// containerBackground는 상위(ExpenseWidget.body)에서 한 번만 적용하면 되므로 여기선 안 붙인다.

struct AccessoryCircularView: View {
    let summary: Summary

    // 텍스트 라벨("지출") 대신 아이콘. 다른 잠금화면 위젯들(하트+숫자 등)과 스타일을 맞췄다.
    // 아이콘만 바꾸고 싶으면 systemName 문자열만 교체하면 됨 — 예: "creditcard.fill", "banknote.fill"
    var body: some View {
        VStack(spacing: 1) {
            Image(systemName: "wonsign.circle.fill")
                .font(.system(size: 11))
            Text(Won.compact(summary.displayTotal))
                .font(.system(size: 14, weight: .regular, design: .rounded))   // 옆 위젯(하트+숫자)과 굵기 맞춤
                .minimumScaleFactor(0.6)
                .lineLimit(1)
        }
    }
}

struct AccessoryRectangularView: View {
    let summary: Summary

    // 라벨·축약 없이 "₩전체숫자" 한 줄만 (사용자 요청, 2026-08-27).
    var body: some View {
        Text("₩\(Won.plain(summary.displayTotal))")
            .font(.system(size: 20, weight: .bold, design: .rounded))
            .monospacedDigit()
            .minimumScaleFactor(0.5)
            .lineLimit(1)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct AccessoryInlineView: View {
    let summary: Summary

    var body: some View {
        Text("지출 \(Won.compact(summary.displayTotal))원")
    }
}

// MARK: - Small

struct SmallView: View {
    let summary: Summary
    /// 위젯이 서버를 못 불러와 마지막 값을 보여주는 중
    let fetchFailed: Bool

    // 숫자만. 라벨·단위·예산바를 모두 뺀 형태 (사용자 요청).
    // ⚠ = 뱅크샐러드 내보내기가 7일 넘음(문자로 못 잡는 결제가 빠져 합계가 낮을 수 있음).
    // 구름 표시 = 위젯이 서버를 못 불러와 예전 숫자를 보여주는 중 — 두 뜻을 섞지 않는다.
    //
    // ── 글꼴을 바꾸려면 아래 3개만 고치면 됩니다 ──
    //   design: .rounded(둥근) / .default(기본) / .monospaced(고정폭) / .serif(명조)
    //   커스텀 폰트를 쓰려면 .system(...) 대신 .custom("폰트이름", size: bareSize)
    //   ⚠ 커스텀 폰트는 폰트 파일을 위젯 타깃에도 포함하고 Info.plist 의
    //     UIAppFonts 에 등록해야 위젯에서 보입니다(앱 타깃만 넣으면 안 나옴).
    private let bareSize: CGFloat = 22
    private let bareWeight: Font.Weight = .bold   // 사용자 요청: 볼드체
    private let bareDesign: Font.Design = .rounded

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)

            // displayTotal = 서버가 계산한 widgetTotal(주거/공과금 뺀 값), 없으면 total로 폴백.
            Text(Won.plain(summary.displayTotal))   // 콤마만, "원" 없음
                .font(.system(size: bareSize, weight: bareWeight, design: bareDesign))
                .monospacedDigit()           // 금액이 바뀔 때 자릿수가 흔들리지 않게
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .foregroundStyle(.white)     // 사용자 요청: 흰색. 투명 배경이라 밝은 벽지에선 묻힐 수 있음
                .shadow(color: .black.opacity(0.45), radius: 3, x: 0, y: 1)

            if summary.needsAttention || fetchFailed {
                HStack(spacing: 4) {
                    if summary.needsAttention {
                        Text("⚠")
                            .font(.system(size: 12))
                    }
                    if fetchFailed {
                        Image(systemName: "icloud.slash")
                            .font(.system(size: 10, weight: .semibold))
                    }
                }
                .foregroundStyle(.white.opacity(0.85))
                .padding(.top, 4)
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Medium

struct MediumView: View {
    let summary: Summary
    let fetchFailed: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 0) {
                HeaderLabel(summary: summary, fetchFailed: fetchFailed)

                Spacer(minLength: 6)

                Text(Won.plain(summary.total))
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)

                Text("\(summary.transactionCount)건 · 하루 평균 \(Won.compact(summary.dailyAverage))원")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .padding(.top, 2)

                    .padding(.top, 2)

                Spacer(minLength: 6)

                if summary.budget > 0 {
                    BudgetBar(summary: summary)
                } else {
                    Label("이달 예상 \(Won.compact(summary.projectedMonth))원",
                          systemImage: "chart.line.uptrend.xyaxis")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .leading, spacing: 6) {
                Text("카테고리")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)

                if summary.byCategory.isEmpty {
                    Text("내역 없음")
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                } else {
                    ForEach(summary.byCategory.prefix(4)) { cat in
                        CategoryRow(category: cat, maxAmount: summary.byCategory.first?.amount ?? 1)
                    }
                }
            }
            .frame(width: 140, alignment: .leading)
        }
    }
}

// MARK: - Large

struct LargeView: View {
    let summary: Summary
    let fetchFailed: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                HeaderLabel(summary: summary, fetchFailed: fetchFailed)
                Spacer()
                if summary.todayTotal > 0 {
                    Text("오늘 \(Won.compact(summary.todayTotal))원")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }

            HStack(alignment: .lastTextBaseline, spacing: 6) {
                Text(Won.plain(summary.total))
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                Text("원")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.secondary)
            }


            if summary.budget > 0 {
                BudgetBar(summary: summary)
            }

            DailyChart(days: summary.byDay)
                .frame(height: 52)

            Divider().opacity(0.4)

            VStack(alignment: .leading, spacing: 5) {
                ForEach(summary.recent.prefix(5)) { tx in
                    HStack(spacing: 8) {
                        Circle()
                            .fill(color(for: tx.category ?? "기타"))
                            .frame(width: 6, height: 6)
                        Text(tx.merchant)
                            .font(.system(size: 12))
                            .lineLimit(1)
                        Spacer(minLength: 6)
                        Text(Won.plain(tx.amount))
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(tx.isRefund ? Color.green : Color.primary)   // 취소·환불
                        Text(tx.shortDate)
                            .font(.system(size: 10))
                            .foregroundStyle(.tertiary)
                            .frame(width: 34, alignment: .trailing)
                    }
                }
                if summary.recent.isEmpty {
                    Text("이번 달 내역이 아직 없습니다.")
                        .font(.system(size: 12))
                        .foregroundStyle(.tertiary)
                }
            }

            Spacer(minLength: 0)
        }
    }
}

// MARK: - 공통 조각

struct HeaderLabel: View {
    let summary: Summary
    let fetchFailed: Bool

    private var monthText: String {
        let month = Int(summary.periodStart.split(separator: "-").dropFirst().first ?? "") ?? 0
        return month > 0 ? "\(month)월 지출" : "이번 달 지출"
    }

    var body: some View {
        HStack(spacing: 4) {
            Text(monthText)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
            if summary.needsAttention {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 9))
                    .foregroundStyle(.orange)
            }
            if fetchFailed {
                // 서버를 못 불러와 마지막 값을 보여주는 중(데이터 자체의 ⚠와 구분)
                Image(systemName: "icloud.slash")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
        }
    }
}


// BudgetBar 와 color(for:) 는 앱에서도 쓰므로 Shared/SharedViews.swift 에 있습니다.

struct CategoryRow: View {
    let category: CategoryTotal
    let maxAmount: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Text(category.name)
                    .font(.system(size: 10, weight: .medium))
                    .lineLimit(1)
                Spacer(minLength: 2)
                Text(Won.compact(category.amount))
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            GeometryReader { geo in
                Capsule()
                    .fill(color(for: category.name))
                    .frame(width: max(2, geo.size.width * ratio))
            }
            .frame(height: 3)
        }
    }

    private var ratio: Double {
        maxAmount > 0 ? Double(category.amount) / Double(maxAmount) : 0
    }
}

struct DailyChart: View {
    let days: [DayTotal]

    private var maxAmount: Int {
        max(days.map(\.amount).max() ?? 1, 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            GeometryReader { geo in
                let count = max(days.count, 1)
                let spacing: CGFloat = count > 20 ? 1.5 : 3
                let barWidth = max(1.5, (geo.size.width - spacing * CGFloat(count - 1)) / CGFloat(count))

                HStack(alignment: .bottom, spacing: spacing) {
                    ForEach(days) { day in
                        let ratio = Double(day.amount) / Double(maxAmount)
                        RoundedRectangle(cornerRadius: 1.5)
                            .fill(day.amount == 0
                                  ? Color.primary.opacity(0.08)
                                  : Color.accentColor.opacity(0.35 + 0.65 * ratio))
                            .frame(width: barWidth,
                                   height: max(2, geo.size.height * ratio))
                    }
                }
                .frame(maxHeight: .infinity, alignment: .bottom)
            }

            HStack {
                Text("1일")
                Spacer()
                Text("\(days.last?.dayOfMonth ?? 0)일")
            }
            .font(.system(size: 8))
            .foregroundStyle(.tertiary)
        }
    }
}

struct EmptyStateView: View {
    let message: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: "wonsign.circle")
                .font(.system(size: 20))
                .foregroundStyle(.secondary)
            Text("설정 필요")
                .font(.system(size: 13, weight: .semibold))
            Text(message)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .lineLimit(4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

// MARK: - 오늘 쓸 돈

struct TodayPlanWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ExpenseEntry

    var body: some View {
        if let plan = entry.summary?.plan, let left = plan.todayLeft, let today = plan.today {
            switch family {
            case .accessoryCircular:
                TodayCircularView(left: left, planned: today.planned)
            case .accessoryRectangular:
                TodayRectangularView(left: left, plan: plan)
            case .accessoryInline:
                Text(left >= 0 ? "오늘 \(Won.compact(left)) 남음" : "오늘 \(Won.compact(-left)) 넘음")
            default:
                TodaySmallView(left: left, plan: plan, fetchFailed: entry.errorText != nil)
            }
        } else {
            // 계획이 없을 때(지난 달 기록이 없거나 옛 서버) — 잠금화면은 한 줄로, 홈은 안내
            switch family {
            case .accessoryInline, .accessoryCircular, .accessoryRectangular:
                Text("계획 없음")
            default:
                EmptyStateView(message: entry.errorText ?? "앱에서 이번 달 계획을 확인하세요.")
            }
        }
    }
}

/// 원형: 오늘 계획 중 쓴 만큼 차는 게이지 + 가운데 남은 돈(넘으면 −)
struct TodayCircularView: View {
    let left: Int
    let planned: Int

    var body: some View {
        Gauge(value: Double(min(max(planned - left, 0), max(planned, 1))), in: 0...Double(max(planned, 1))) {
            Image(systemName: "calendar")
        } currentValueLabel: {
            Text(left >= 0 ? Won.compact(left) : "-\(Won.compact(-left))")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .minimumScaleFactor(0.5)
        }
        .gaugeStyle(.accessoryCircularCapacity)
    }
}

/// 직사각형: 위 오늘 남은 돈(크게), 아래 이번 달 남은 생활비 또는 넘었으면 내일부터 하루
struct TodayRectangularView: View {
    let left: Int
    let plan: MonthPlan

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(left >= 0 ? "오늘 \(Won.compact(left)) 남음" : "오늘 \(Won.compact(-left)) 넘음")
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            Text(secondLine)
                .font(.system(size: 12))
                .minimumScaleFactor(0.7)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var secondLine: String {
        let month = plan.monthLeft ?? 0
        if month < 0 { return "이번 달 생활비 \(Won.compact(-month)) 넘음" }
        if left < 0, let next = plan.nextDaily { return "내일부터 하루 \(Won.compact(next))" }
        return "이번 달 \(Won.compact(month)) 남음"
    }
}

/// 홈 화면 작은 칸: 기존 위젯처럼 흰 숫자 + 그림자, 글은 최소(위 "오늘 남음", 아래 이번 달)
struct TodaySmallView: View {
    let left: Int
    let plan: MonthPlan
    let fetchFailed: Bool

    var body: some View {
        VStack(spacing: 2) {
            Spacer(minLength: 0)
            Text(left >= 0 ? "오늘 남음" : "오늘 넘음")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white.opacity(0.85))
            Text(Won.plain(abs(left)))
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .foregroundStyle(left >= 0 ? Color.white : Color.orange)
            Text(monthLine)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.8))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if fetchFailed {
                Image(systemName: "icloud.slash")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.8))
            }
            Spacer(minLength: 0)
        }
        .shadow(color: .black.opacity(0.45), radius: 3, x: 0, y: 1)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var monthLine: String {
        let month = plan.monthLeft ?? 0
        if month < 0 { return "이번 달 \(Won.compact(-month)) 넘음" }
        if left < 0, let next = plan.nextDaily { return "내일부터 하루 \(Won.compact(next))" }
        return "이번 달 \(Won.compact(month)) 남음"
    }
}

// MARK: - Xcode 프리뷰

#Preview("Small", as: .systemSmall) {
    ExpenseWidget()
} timeline: {
    ExpenseEntry.placeholder()
}

#Preview("Medium", as: .systemMedium) {
    ExpenseWidget()
} timeline: {
    ExpenseEntry.placeholder()
}

#Preview("Large", as: .systemLarge) {
    ExpenseWidget()
} timeline: {
    ExpenseEntry.placeholder()
}

// 잠금화면 미리보기 — 실제 아이폰에 설치 안 해도 Xcode 캔버스(Editor ▸ Canvas, ⌥⌘Return)에서
// 바로 확인 가능. 아이콘·폰트·크기 실험할 때 이걸로 먼저 보고 마음에 들면 실기기에 설치할 것.
#Preview("Circular", as: .accessoryCircular) {
    ExpenseWidget()
} timeline: {
    ExpenseEntry.placeholder()
}

#Preview("Rectangular", as: .accessoryRectangular) {
    ExpenseWidget()
} timeline: {
    ExpenseEntry.placeholder()
}

#Preview("Inline", as: .accessoryInline) {
    ExpenseWidget()
} timeline: {
    ExpenseEntry.placeholder()
}
 

#Preview("오늘 쓸 돈 · Rectangular", as: .accessoryRectangular) {
    TodayPlanWidget()
} timeline: {
    ExpenseEntry.placeholder()
}
