import SwiftUI
import WidgetKit
import Combine
import UserNotifications

// 화면별 파일: SummaryScreen(메인) · CalendarCard · CategoryScreen · DepositsScreen · FixedExpensesScreen · SettingsScreen,
// 공통 부품은 Components, 데이터 신선도는 Freshness. 목업(preflight.html 3번 섹션)과 같은 구성이다.

@MainActor
final class ExpenseViewModel: ObservableObject {
    @Published var summary: Summary?
    @Published var isLoading = false
    @Published var errorText: String?
    /// 이번 실행에서 서버 요약을 마지막으로 제대로 받은 시각 — 앱을 다시 열 때 새로 부를지 정하는 데 쓴다
    @Published var loadedAt: Date?
    /// 「뱅크샐러드 불러오기」 진행 중·결과 한 줄(몇 초 뒤 사라짐)
    @Published var importing = false
    @Published var importNotice: ImportNotice?
    /// 월별 지출에서 고른 지난 달("2026-07") — nil이면 이번 달. 메인 화면 전체가 그 달 요약으로 바뀐다
    @Published var viewMonth: String?
    @Published var monthSummary: Summary?
    @Published var monthError: String?

    /// 메인 화면에 보여줄 요약 — 지난 달을 보는 중이면 그 달, 아니면 이번 달
    var displayed: Summary? { viewMonth == nil ? summary : (monthSummary ?? summary) }

    struct ImportNotice: Equatable {
        enum Kind { case done, noNewMail, failed }
        let kind: Kind
        let text: String
    }

    init() {
        SharedStore.shared.clearLegacySettings()
        // 뱅크샐러드 내보내기 알림은 2026-09-27에 없앴다(사용자: "필요없어") — 예전 버전이 예약해 둔 알림도 취소
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["banksalad-export-reminder"])
        UserDefaults.standard.removeObject(forKey: "exportReminderEnabled")
        summary = SharedStore.shared.cachedSummary
    }

    /// 서버에 캐시된 요약 가져오기(빠름). 서버 쪽 재계산은 스케줄·결제 문자가 한다.
    func load() async {
        isLoading = true
        errorText = nil
        defer { isLoading = false }
        do {
            let fresh = try await APIClient.shared.fetchSummary()
            withAnimation(.snappy) { summary = fresh }   // 합계 숫자가 굴러가며 바뀌게
            loadedAt = Date()
            // 위젯도 새 값으로 다시 그리게 합니다
            WidgetCenter.shared.reloadAllTimelines()
            // 지난 달을 보는 중이면 그 달도 새로(체크·고정비가 바뀌었을 수 있어서)
            if let month = viewMonth, let past = try? await APIClient.shared.fetchSummary(month: month), viewMonth == month {
                monthSummary = past
            }
        } catch {
            errorText = (error as? APIError)?.errorDescription ?? error.localizedDescription
        }
    }

    /// 월별 지출에서 달 고르기. 진행 중인 이번 달이나 nil이면 이번 달로 돌아간다.
    func showMonth(_ month: String?) async {
        let current = summary?.monthlyTotals?.first(where: \.isPartial)?.month
        guard let month, month != current else {
            withAnimation(.snappy) { viewMonth = nil; monthSummary = nil; monthError = nil }
            return
        }
        withAnimation(.snappy) { viewMonth = month; monthError = nil }
        do {
            let fresh = try await APIClient.shared.fetchSummary(month: month)
            guard viewMonth == month else { return }
            withAnimation(.snappy) { monthSummary = fresh }
        } catch {
            monthError = (error as? APIError)?.errorDescription ?? error.localizedDescription
        }
    }

    /// 이번 달 예산 저장(0 = 없음). 서버가 새 예산으로 다시 계산한 요약을 돌려주므로 화면·위젯을 바로 바꾼다.
    /// 실패하면 이유를 담은 에러를 던진다 — 설정 화면이 그 자리에 보여 준다.
    func saveBudget(_ amount: Int) async throws {
        let fresh = try await APIClient.shared.setBudget(amount)
        withAnimation(.snappy) { summary = fresh }
        loadedAt = Date()
        errorText = nil
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// 뱅크샐러드 불러오기(정기 확인 대신 사용자가 내보낸 뒤 누른다). 결과를 importNotice로 몇 초 보여 준다.
    func importBanksalad() async {
        guard !importing else { return }
        importing = true
        importNotice = nil
        let notice: ImportNotice
        do {
            let fresh = try await APIClient.shared.importBanksalad()
            withAnimation(.snappy) { summary = fresh }
            loadedAt = Date()
            errorText = nil
            WidgetCenter.shared.reloadAllTimelines()
            if fresh.importResult?.changed == false {
                notice = ImportNotice(kind: .noNewMail, text: "새 내보내기 메일이 아직 없어요. 잠시 뒤 다시 눌러 보세요.")
            } else {
                let when = KST.parse(fresh.exportedAt).map { "\(KST.short($0)) " } ?? ""
                var text = "✓ \(when)내보낸 파일 반영"
                if let shown = fresh.deposits?.count {
                    text += " · 입금 \(shown)건 · 숨김 \(fresh.hiddenDeposits?.count ?? 0)건"
                }
                notice = ImportNotice(kind: .done, text: text)
            }
        } catch {
            let reason = (error as? APIError)?.errorDescription ?? error.localizedDescription
            notice = ImportNotice(kind: .failed, text: "불러오지 못했어요. \(reason)")
        }
        importing = false
        withAnimation { importNotice = notice }
        try? await Task.sleep(for: .seconds(notice.kind == .failed ? 8 : 4))
        if importNotice == notice { withAnimation { importNotice = nil } }
    }

    /// 받은 돈 체크/해제·고정비 추가/빼기. 서버가 다시 계산한 요약을 돌려주므로 화면·위젯을 바로 바꾼다.
    func saveMark(_ request: () async throws -> Summary) async throws {
        let fresh = try await request()
        withAnimation(.snappy) { summary = fresh }
        loadedAt = Date()
        errorText = nil
        WidgetCenter.shared.reloadAllTimelines()
        // 지난 달을 보는 중이면 그 달 요약도 다시(서버 응답은 이번 달 요약이라 — 지난 달 결제를 뺐을 때 바로 보이게)
        if let month = viewMonth, let past = try? await APIClient.shared.fetchSummary(month: month), viewMonth == month {
            withAnimation(.snappy) { monthSummary = past }
        }
    }

    /// 카테고리 바꾸기(nil = 원래 카테고리로) — 실패하면 화면 위 오류 줄로
    func setCategory(_ tx: Transaction, to category: String?) async {
        do {
            try await saveMark { try await APIClient.shared.setCategory(tx, category: category) }
        } catch {
            errorText = (error as? APIError)?.errorDescription ?? error.localizedDescription
        }
    }

    /// 지출에서 빼기/되돌리기 — 실패하면 화면 위 오류 줄로 알린다(메뉴에서 바로 부르므로 던지지 않는다)
    func setExcluded(_ tx: Transaction, on: Bool) async {
        do {
            try await saveMark { try await APIClient.shared.setExcluded(tx, on: on) }
        } catch {
            errorText = (error as? APIError)?.errorDescription ?? error.localizedDescription
        }
    }
}

struct ContentView: View {
    @StateObject private var model = ExpenseViewModel()
    @State private var sheet: Sheet?
    /// 아이콘을 누를 때마다 늘려서 아이콘 움직임(톱니 회전·튕김)을 한 번씩 재생
    @State private var taps: [Sheet: Int] = [:]
    @Environment(\.scenePhase) private var scenePhase

    enum Sheet: String, Identifiable {
        /// budget = 설정 화면을 예산 칸에 커서를 둔 채로 연다(요약 카드의 「이번 달 예산 설정」)
        /// months = 월별 지출(요약 카드의 기간 태그 ▾)
        /// plan = 이번 달 계획(오른쪽 위 📅)
        case categories, deposits, fixed, settings, budget, months, plan
        var id: String { rawValue }
    }

    /// 지난 달을 보는 중이면 "7월 지출"
    private var navTitle: String {
        guard let month = model.viewMonth, let m = Int(month.suffix(2)) else { return "이번 달 지출" }
        return "\(m)월 지출"
    }

    /// 서버가 이번 달 계획을 보낼 때만(옛 서버·지난 달 보기면 숨김)
    private var hasPlan: Bool { model.summary?.plan != nil }
    private var hasFixedExpenses: Bool { !(model.summary?.fixedExpenses ?? []).isEmpty }
    private var hasCategories: Bool { !(model.summary?.byCategory ?? []).isEmpty }
    /// 서버가 받은 돈 목록을 보내줄 때만(옛 서버면 숨김)
    private var hasDeposits: Bool { model.summary?.deposits != nil }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(navTitle)
                .toolbar {
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        if hasPlan, model.viewMonth == nil {
                            Button { open(.plan) } label: {
                                Image(systemName: "calendar.badge.clock")
                                    .symbolEffect(.bounce, value: taps[.plan, default: 0])
                            }
                            .accessibilityLabel("이번 달 계획")
                        }
                        if hasCategories {
                            Button { open(.categories) } label: {
                                Image(systemName: "chart.pie")
                                    .symbolEffect(.bounce, value: taps[.categories, default: 0])
                            }
                            .accessibilityLabel("카테고리")
                        }
                        if hasDeposits {
                            Button { open(.deposits) } label: {
                                Image(systemName: "arrow.down.left")
                                    .symbolEffect(.bounce, value: taps[.deposits, default: 0])
                            }
                            .accessibilityLabel("받은 돈")
                        }
                        if hasFixedExpenses {
                            Button { open(.fixed) } label: {
                                Image(systemName: "checklist")
                                    .symbolEffect(.bounce, value: taps[.fixed, default: 0])
                            }
                            .accessibilityLabel("고정비")
                        }
                        Button { open(.settings) } label: {
                            Image(systemName: "gearshape")
                                .symbolEffect(.rotate, value: taps[.settings, default: 0])
                        }
                        .accessibilityLabel("설정")
                    }
                }
                .sheet(item: $sheet) { which in
                    Group {
                        switch which {
                        case .categories:
                            if let summary = model.displayed { CategoryScreen(summary: summary) }
                        case .months:
                            MonthsScreen(model: model)
                        case .plan:
                            if let plan = model.summary?.plan {
                                PlanScreen(plan: plan, onAdoptBudget: { try await model.saveBudget($0) })
                            }
                        case .deposits:
                            DepositsScreen(model: model)
                        case .fixed:
                            FixedExpensesScreen(model: model)
                        case .settings:
                            SettingsScreen(model: model)
                        case .budget:
                            SettingsScreen(model: model, focusBudget: true)
                        }
                    }
                    .environment(\.excludeAction, excludeAction)
                    .environment(\.categoryAction, categoryAction)
                }
                .environment(\.excludeAction, excludeAction)
                .environment(\.categoryAction, categoryAction)
                .task {
                    if SharedStore.shared.isConfigured { await model.load() }
                    #if DEBUG
                    // 개발용: 시뮬레이터에서 `SIMCTL_CHILD_OPEN_SHEET=categories xcrun simctl launch …`로 시트를 바로 열어 확인
                    if let raw = ProcessInfo.processInfo.environment["OPEN_SHEET"], let which = Sheet(rawValue: raw) {
                        open(which)
                    }
                    // `SIMCTL_CHILD_OPEN_MONTH=2026-07`로 지난 달 보기로 바로 시작
                    if let month = ProcessInfo.processInfo.environment["OPEN_MONTH"] { await model.showMonth(month) }
                    #endif
                }
                .refreshable { await model.load() }
                // 뒤에 있던 앱을 다시 열면(위젯을 눌러 들어올 때 포함) 새로 불러온다 — .task는 처음 한 번만 돈다
                .onChange(of: scenePhase) { _, phase in
                    guard phase == .active, !model.isLoading else { return }
                    // 마지막으로 받은 지 1분 넘었거나, 아직 한 번도 못 받았는데 실패해 있던 경우
                    let due = model.loadedAt.map { Date().timeIntervalSince($0) > 60 } ?? (model.errorText != nil)
                    guard due else { return }
                    Task { await model.load() }
                }
        }
    }

    @ViewBuilder
    private var content: some View {
        if let summary = model.displayed {
            SummaryScreen(summary: summary, model: model,
                          onSetBudget: { open(.budget) },
                          onOpenMonths: { open(.months) },
                          onOpenPlan: hasPlan ? { open(.plan) } : nil)
        } else if !SharedStore.shared.isConfigured {
            LoadFailedScreen(message: APIError.notConfigured.errorDescription ?? "",
                             retry: { Task { await model.load() } },
                             openSettings: { open(.settings) })
        } else if let errorText = model.errorText, !model.isLoading {
            LoadFailedScreen(message: errorText,
                             retry: { Task { await model.load() } },
                             openSettings: { open(.settings) })
        } else {
            // 처음 불러오는 동안 — 같은 화면 틀에 회색 자리표시가 반짝인다
            SummaryScreen(summary: .placeholder, model: model, isPlaceholder: true)
        }
    }

    /// 거래 한 줄을 길게 눌러 「지출에서 빼기」·뺀 내역의 「되돌리기」
    private var excludeAction: (Transaction, Bool) -> Void {
        { tx, on in Task { await model.setExcluded(tx, on: on) } }
    }

    /// 거래 한 줄 길게 누르기 → 「카테고리 바꾸기」. 서버가 고를 수 있는 목록을 안 주면(옛 서버) 메뉴를 숨긴다
    private var categoryAction: CategoryAction? {
        guard let options = model.summary?.categoryOptions, !options.isEmpty else { return nil }
        return CategoryAction(options: options) { tx, category in Task { await model.setCategory(tx, to: category) } }
    }

    private func open(_ which: Sheet) {
        taps[which, default: 0] += 1
        sheet = which
    }
}

// MARK: - 불러오기 실패(저장된 요약도 없을 때)

struct LoadFailedScreen: View {
    let message: String
    let retry: () -> Void
    let openSettings: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("요약을 불러오지 못했어요", systemImage: "exclamationmark.icloud")
        } description: {
            Text(message)
        } actions: {
            Button("다시 시도", action: retry)
                .buttonStyle(.borderedProminent)
            Button("설정 열기", action: openSettings)
        }
    }
}

#Preview {
    ContentView()
}
