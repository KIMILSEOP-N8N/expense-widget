import SwiftUI
import WidgetKit
import Combine

// 화면별 파일: SummaryScreen(메인) · CalendarCard · CategoryScreen · FixedExpensesScreen · SettingsScreen,
// 공통 부품은 Components, 데이터 신선도는 Freshness. 목업(preflight.html 3번 섹션)과 같은 구성이다.

@MainActor
final class ExpenseViewModel: ObservableObject {
    @Published var summary: Summary?
    @Published var isLoading = false
    @Published var errorText: String?
    /// 이번 실행에서 서버 요약을 마지막으로 제대로 받은 시각 — 캐시만 보고 "정기 확인 지연"을 판단하지 않으려고
    @Published var loadedAt: Date?
    @Published var baseURL: String = SharedStore.shared.baseURL
    @Published var apiToken: String = SharedStore.shared.apiToken

    init() {
        summary = SharedStore.shared.cachedSummary
    }

    func saveSettings() {
        SharedStore.shared.baseURL = baseURL
        SharedStore.shared.apiToken = apiToken
    }

    /// 서버에 캐시된 요약 가져오기(빠름). 서버 쪽 재계산은 스케줄·결제 문자가 한다.
    func load() async {
        saveSettings()
        isLoading = true
        errorText = nil
        defer { isLoading = false }
        do {
            let fresh = try await APIClient.shared.fetchSummary()
            withAnimation(.snappy) { summary = fresh }   // 합계 숫자가 굴러가며 바뀌게
            loadedAt = Date()
            // 위젯도 새 값으로 다시 그리게 합니다
            WidgetCenter.shared.reloadAllTimelines()
            // 알림 허용 창에 답할 때까지 '불러오는 중'이 안 풀리지 않게 따로 돌린다
            Task { await ExportReminder.reschedule(exportedAt: KST.parse(fresh.exportedAt)) }
        } catch {
            errorText = (error as? APIError)?.errorDescription ?? error.localizedDescription
        }
    }

    /// 이번 달 예산 저장(0 = 없음). 서버가 새 예산으로 다시 계산한 요약을 돌려주므로 화면·위젯을 바로 바꾼다.
    /// 실패하면 이유를 담은 에러를 던진다 — 설정 화면이 그 자리에 보여 준다.
    func saveBudget(_ amount: Int) async throws {
        saveSettings()
        let fresh = try await APIClient.shared.setBudget(amount)
        withAnimation(.snappy) { summary = fresh }
        loadedAt = Date()
        errorText = nil
        WidgetCenter.shared.reloadAllTimelines()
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
        case categories, fixed, settings, budget
        var id: String { rawValue }
    }

    private var hasFixedExpenses: Bool { !(model.summary?.fixedExpenses ?? []).isEmpty }
    private var hasCategories: Bool { !(model.summary?.byCategory ?? []).isEmpty }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("이번 달 지출")
                .toolbar {
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        if hasCategories {
                            Button { open(.categories) } label: {
                                Image(systemName: "chart.pie")
                                    .symbolEffect(.bounce, value: taps[.categories, default: 0])
                            }
                            .accessibilityLabel("카테고리")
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
                    switch which {
                    case .categories:
                        if let summary = model.summary { CategoryScreen(summary: summary) }
                    case .fixed:
                        if let items = model.summary?.fixedExpenses {
                            FixedExpensesScreen(items: items, expectedTotal: model.summary?.fixedExpensesTotal)
                        }
                    case .settings:
                        SettingsScreen(model: model)
                    case .budget:
                        SettingsScreen(model: model, focusBudget: true)
                    }
                }
                .task {
                    if SharedStore.shared.isConfigured { await model.load() }
                    #if DEBUG
                    // 개발용: 시뮬레이터에서 `SIMCTL_CHILD_OPEN_SHEET=categories xcrun simctl launch …`로 시트를 바로 열어 확인
                    if let raw = ProcessInfo.processInfo.environment["OPEN_SHEET"], let which = Sheet(rawValue: raw) {
                        open(which)
                    }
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
        if let summary = model.summary {
            SummaryScreen(summary: summary, model: model, onSetBudget: { open(.budget) })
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
