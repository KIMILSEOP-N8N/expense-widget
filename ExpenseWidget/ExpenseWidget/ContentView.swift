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
            await ExportReminder.reschedule(exportedAt: KST.parse(fresh.exportedAt))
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

    enum Sheet: String, Identifiable {
        case categories, fixed, settings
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
        }
    }

    @ViewBuilder
    private var content: some View {
        if let summary = model.summary {
            SummaryScreen(summary: summary, model: model)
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
