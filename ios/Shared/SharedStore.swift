import Foundation

/// 서버 주소·토큰과 마지막으로 받아온 요약을 보관하는 저장소.
///
/// 앱과 위젯은 서로 다른 프로세스입니다. 둘이 저장소를 공유하려면 App Group이 필요한데,
/// App Group은 유료 Apple 개발자 계정에서만 켤 수 있습니다.
/// 그래서 이 구조체는 두 경우 모두 동작하도록 만들어져 있습니다.
///
///   · App Group 사용 가능(유료) → 앱에서 설정을 바꾸면 위젯에도 바로 반영됩니다.
///   · 사용 불가(무료)          → 각자 저장하고, 기본값은 Config.swift 에서 읽습니다.
struct SharedStore {
    static let shared = SharedStore()

    private let defaults: UserDefaults

    /// App Group 컨테이너가 실제로 잡혔는지. 앱 설정 화면에서 안내 문구를 띄우는 데 씁니다.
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
    // 저장된 값이 없으면 Config.swift 의 기본값으로 떨어집니다.

    var baseURL: String {
        get {
            let stored = defaults.string(forKey: Key.baseURL) ?? ""
            return stored.isEmpty ? Config.defaultBaseURL : stored
        }
        nonmutating set {
            defaults.set(newValue.trimmingCharacters(in: .whitespacesAndNewlines), forKey: Key.baseURL)
        }
    }

    var apiToken: String {
        get {
            let stored = defaults.string(forKey: Key.apiToken) ?? ""
            return stored.isEmpty ? Config.defaultAPIToken : stored
        }
        nonmutating set {
            defaults.set(newValue.trimmingCharacters(in: .whitespacesAndNewlines), forKey: Key.apiToken)
        }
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
