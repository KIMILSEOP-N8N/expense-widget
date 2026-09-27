import Foundation

/// 마지막으로 받아온 요약을 보관하는 저장소(서버 주소·토큰은 빌드에 든 Config 값을 그대로 돌려준다).
///
/// 앱과 위젯은 서로 다른 프로세스입니다. 둘이 저장소를 공유하려면 App Group이 필요한데,
/// 아직 설정하지 않았습니다(Config.appGroupIdentifier가 예시값). 그래서 이 구조체는 두 경우 모두 동작합니다.
///
///   · App Group 설정됨 → 앱이 받은 요약 캐시를 위젯도 같이 봅니다.
///   · 설정 전(지금)    → 각자 저장합니다.
struct SharedStore {
    static let shared = SharedStore()

    private let defaults: UserDefaults

    /// App Group 컨테이너가 실제로 잡혔는지
    let usingAppGroup: Bool

    private init() {
        if let suite = UserDefaults(suiteName: Config.appGroupIdentifier),
           Self.isUsable(suite) {
            defaults = suite
            usingAppGroup = true
        } else {
            defaults = .standard
            usingAppGroup = false
        }
    }

    /// suiteName이 잘못돼도 UserDefaults 초기화 자체는 성공할 수 있어서, 실제 쓰기가 되는지 확인합니다.
    private static func isUsable(_ suite: UserDefaults) -> Bool {
        let probe = "__appgroup_probe__"
        suite.set(true, forKey: probe)
        let ok = suite.bool(forKey: probe)
        suite.removeObject(forKey: probe)
        return ok
    }

    private enum Key {
        static let baseURL = "baseURL"
        static let apiToken = "apiToken"
        static let cachedSummary = "cachedSummary"
        static let lastFetchedAt = "lastFetchedAt"
        static let lastError = "lastError"
    }

    // MARK: - 설정
    // 서버 주소·토큰은 항상 빌드에 들어 있는 값(Config.swift·Secrets.swift)을 쓴다. 예전엔 앱 설정 화면에서 바꿔
    // 폰에 저장할 수 있었는데, 앱이 불러올 때마다 그 값을 저장해 두는 바람에 토큰을 바꿔 새로 빌드해도 폰은 옛 토큰을
    // 계속 쓰는 함정이 있었다(위젯은 애초에 그 값을 안 읽음). 2026-09-27에 입력 칸을 없애고 저장된 값도 지운다.

    var baseURL: String {
        #if DEBUG
        // 개발용: 시뮬레이터에서 `SIMCTL_CHILD_SUMMARY_URL=http://localhost:8787/webhook/expense-summary`로 로컬 테스트 서버를 본다
        if let override = ProcessInfo.processInfo.environment["SUMMARY_URL"], !override.isEmpty { return override }
        #endif
        return Config.defaultBaseURL
    }
    var apiToken: String { Config.defaultAPIToken }

    /// 예전 버전이 폰에 저장해 둔 주소·토큰을 지운다(앱 시작 때 한 번)
    func clearLegacySettings() {
        defaults.removeObject(forKey: Key.baseURL)
        defaults.removeObject(forKey: Key.apiToken)
    }

    var isConfigured: Bool {
        !baseURL.isEmpty && !apiToken.isEmpty
    }

    // MARK: - 캐시

    /// 네트워크가 안 될 때 위젯이 빈 화면 대신 마지막 값을 보여주기 위한 캐시
    var cachedSummary: Summary? {
        get {
            guard let data = defaults.data(forKey: Key.cachedSummary) else { return nil }
            return try? JSONDecoder().decode(Summary.self, from: data)
        }
        nonmutating set {
            guard let value = newValue, let data = try? JSONEncoder().encode(value) else {
                defaults.removeObject(forKey: Key.cachedSummary)
                return
            }
            defaults.set(data, forKey: Key.cachedSummary)
            defaults.set(Date(), forKey: Key.lastFetchedAt)
        }
    }

    var lastFetchedAt: Date? {
        defaults.object(forKey: Key.lastFetchedAt) as? Date
    }

    var lastError: String? {
        get { defaults.string(forKey: Key.lastError) }
        nonmutating set {
            if let value = newValue { defaults.set(value, forKey: Key.lastError) }
            else { defaults.removeObject(forKey: Key.lastError) }
        }
    }
}
