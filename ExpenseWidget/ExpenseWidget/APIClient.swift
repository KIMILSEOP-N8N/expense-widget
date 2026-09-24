import Foundation

enum APIError: LocalizedError {
    case notConfigured
    case badURL
    case unauthorized
    case server(Int, String)
    case decoding(String)
    case network(String)
    case noRefreshEndpoint

    var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "앱 설정에서 서버 주소와 API 토큰을 먼저 입력하세요."
        case .badURL:
            return "서버 주소 형식이 올바르지 않습니다. https:// 로 시작해야 합니다."
        case .unauthorized:
            return "API 토큰이 서버와 다릅니다. 앱 설정의 토큰을 확인하세요."
        case let .server(code, message):
            return "서버 오류 (\(code)) \(message)"
        case let .decoding(detail):
            return "응답을 해석하지 못했습니다. \(detail)"
        case let .network(detail):
            return "네트워크 오류. \(detail)"
        case .noRefreshEndpoint:
            return "이 서버(n8n 웹훅)에는 즉시 재조회 경로가 없습니다. 매시간 정각에 자동 갱신됩니다."
        }
    }
}

struct APIClient {
    static let shared = APIClient()

    private let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        // 위젯은 실행 시간이 짧습니다. 서버는 KV에서 바로 읽어주므로 이 정도면 충분합니다.
        config.timeoutIntervalForRequest = 12
        config.waitsForConnectivity = false
        return URLSession(configuration: config)
    }()

    /// 서버에 저장된 요약을 가져옵니다. (빠름 — CODEF를 부르지 않습니다)
    func fetchSummary() async throws -> Summary {
        try await request(kind: .summary)
    }

    /// CODEF를 지금 다시 긁어오게 합니다. (느림 — 10~30초, 조회 비용 발생)
    /// n8n 백엔드는 이 경로가 없습니다(매시간 스케줄만 있음) — 그 경우 .noRefreshEndpoint 를 던집니다.
    func forceRefresh() async throws -> Summary {
        try await request(kind: .refresh, timeout: 60)
    }

    private enum RequestKind { case summary, refresh }

    /// 백엔드가 두 종류입니다.
    ///  · Worker  — baseURL 이 오리진만(`https://x.workers.dev`) → `/summary`, `/refresh` 를 붙인다
    ///  · n8n     — baseURL 이 이미 완전한 웹훅 URL(`https://…/webhook/expense-summary`) → 그대로 쓴다.
    ///              n8n 은 즉시 재조회 경로가 없다.
    /// preflight.html 의 endpoints() 와 동일한 판별 방식(경로 유무)을 씁니다.
    private func resolvedURL(kind: RequestKind, base: String) -> URL? {
        var b = base
        if b.hasSuffix("/") { b.removeLast() }
        guard let parsed = URL(string: b) else { return nil }
        let hasPath = !parsed.path.isEmpty && parsed.path != "/"
        if hasPath {
            // n8n: baseURL 자체가 요약 엔드포인트. refresh 경로는 없다(호출부에서 걸러짐).
            return kind == .summary ? parsed : nil
        }
        return URL(string: b + (kind == .summary ? "/summary" : "/refresh"))
    }

    private func request(kind: RequestKind, timeout: TimeInterval? = nil) async throws -> Summary {
        let store = SharedStore.shared
        guard store.isConfigured else { throw APIError.notConfigured }

        guard let url = resolvedURL(kind: kind, base: store.baseURL) else {
            // n8n 백엔드에서 refresh 를 시도한 경우가 바로 이 분기입니다.
            if kind == .refresh { throw APIError.noRefreshEndpoint }
            throw APIError.badURL
        }
        guard url.scheme?.hasPrefix("http") == true else {
            throw APIError.badURL
        }

        var req = URLRequest(url: url)
        req.setValue("Bearer \(store.apiToken)", forHTTPHeaderField: "Authorization")
        req.cachePolicy = .reloadIgnoringLocalCacheData
        if let timeout { req.timeoutInterval = timeout }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: req)
        } catch {
            throw APIError.network(error.localizedDescription)
        }

        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 401 { throw APIError.unauthorized }
        guard (200..<300).contains(status) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw APIError.server(status, String(body.prefix(200)))
        }

        do {
            let summary = try JSONDecoder().decode(Summary.self, from: data)
            store.cachedSummary = summary
            store.lastError = nil
            return summary
        } catch {
            throw APIError.decoding(error.localizedDescription)
        }
    }
}
