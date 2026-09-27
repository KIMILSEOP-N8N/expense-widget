import AppIntents
import WidgetKit

/// 단축어 동작 「지출 위젯 새로고침」 — 서버에서 요약을 다시 받고 위젯을 바로 다시 그리게 한다.
/// 결제 문자 자동화 단축어(문자 → POST /webhook/expense-sms)의 마지막 동작으로 넣어 두면,
/// 서버가 문자를 반영한 직후 위젯 숫자가 바뀐다(안 넣으면 위젯은 1시간 간격·자정 직후에만 다시 불러온다).
/// 앱을 열지 않고 뒤에서 돈다.
struct RefreshWidgetsIntent: AppIntent {
    static let title: LocalizedStringResource = "지출 위젯 새로고침"
    static let description = IntentDescription("서버에서 이번 달 지출 요약을 다시 받아 홈 화면·잠금화면 위젯을 바로 갱신합니다.")
    static let openAppWhenRun = false

    func perform() async throws -> some IntentResult {
        _ = try? await APIClient.shared.fetchSummary()   // 앱 쪽 캐시도 최신으로
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

struct ExpenseShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: RefreshWidgetsIntent(),
            phrases: ["\(.applicationName) 새로고침", "\(.applicationName) 위젯 새로고침"],
            shortTitle: "위젯 새로고침",
            systemImageName: "arrow.clockwise"
        )
    }
}
