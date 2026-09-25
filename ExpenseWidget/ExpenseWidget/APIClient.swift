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

    /// 서버(n8n)에 캐시된 요약을 가져옵니다. 데이터 갱신은 서버 스케줄(뱅크샐러드)과 결제 문자가 합니다.
    func fetchSummary() async throws -> Summary {
        var req = URLRequest(url: try summaryURL())
        req.cachePolicy = .reloadIgnoringLocalCacheData
        return try await send(req)
    }

    /// 이번 달 예산을 서버에 저장하고, 새 예산으로 다시 계산한 요약을 받습니다(0 = 예산 없음).
    /// 서버가 보낸 달(KST)에만 적용해서 다음 달 1일에 자동으로 초기화됩니다.
    func setBudget(_ amount: Int) async throws -> Summary {
        // 요약 주소(…/webhook/expense-summary)와 같은 자리의 …/webhook/expense-budget
        let url = try summaryURL().deletingLastPathComponent().appendingPathComponent(Config.budgetWebhookPath)
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: ["budget": amount])
        return try await send(req)
    }

    private func summaryURL() throws -> URL {
        let store = SharedStore.shared
        guard store.isConfigured else { throw APIError.notConfigured }
        var base = store.baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        while base.hasSuffix("/") { base.removeLast() }
        guard let url = URL(string: base), url.scheme?.hasPrefix("http") == true else {
            throw APIError.badURL
        }
        return url
    }

    /// 토큰을 붙여 보내고, 응답을 요약으로 읽어 캐시에 넣는다(위젯도 이 캐시를 본다).
    private func send(_ request: URLRequest) async throws -> Summary {
        let store = SharedStore.shared
        var req = request
        req.setValue("Bearer \(store.apiToken)", forHTTPHeaderField: "Authorization")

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
            // 서버가 {"error": "…"}로 이유를 주면 그 문장을 그대로 보여 준다(예: 예산 형식 오류)
            let message = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["error"] as? String
                ?? String((String(data: data, encoding: .utf8) ?? "").prefix(200))
            throw APIError.server(status, message)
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
