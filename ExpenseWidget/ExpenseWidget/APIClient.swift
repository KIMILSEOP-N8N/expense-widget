import Foundation

enum APIError: LocalizedError {
    case notConfigured
    case badURL
    case unauthorized
    case server(Int, String)
    case decoding(String)
    case network(String)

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
        }
    }
}

struct APIClient {
    static let shared = APIClient()

    private let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        // 위젯은 실행 시간이 짧습니다. 서버는 미리 계산해 둔 요약을 바로 돌려주므로 이 정도면 충분합니다.
        config.timeoutIntervalForRequest = 12
        config.waitsForConnectivity = false
        return URLSession(configuration: config)
    }()

    /// 서버(n8n)에 캐시된 요약을 가져옵니다. 데이터 갱신은 서버 스케줄(뱅크샐러드)과 결제 문자가 하고,
    /// 앱에서 서버 재계산을 시킬 방법은 없습니다.
    func fetchSummary() async throws -> Summary {
        let store = SharedStore.shared
        guard store.isConfigured else { throw APIError.notConfigured }

        var base = store.baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        while base.hasSuffix("/") { base.removeLast() }
        guard let url = URL(string: base), url.scheme?.hasPrefix("http") == true else {
            throw APIError.badURL
        }

        var req = URLRequest(url: url)
        req.setValue("Bearer \(store.apiToken)", forHTTPHeaderField: "Authorization")
        req.cachePolicy = .reloadIgnoringLocalCacheData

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
