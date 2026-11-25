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
            return "앱에 서버 주소나 API 토큰이 들어 있지 않아요. Config.swift·Secrets.swift를 채워 다시 빌드하세요."
        case .badURL:
            return "서버 주소 형식이 올바르지 않아요(Config.swift). https:// 로 시작해야 합니다."
        case .unauthorized:
            return "앱에 들어 있는 API 토큰(Secrets.swift)이 서버와 달라요."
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

    /// 서버(n8n)에서 요약을 가져옵니다(서버가 원장에서 그 자리에서 계산). month("2026-07")를 주면 그 달 전체 요약 —
    /// 지난 달 요약은 위젯이 보는 캐시에 넣지 않는다.
    func fetchSummary(month: String? = nil) async throws -> Summary {
        var url = try summaryURL()
        if let month, var comps = URLComponents(url: url, resolvingAgainstBaseURL: false) {
            comps.queryItems = [URLQueryItem(name: "month", value: month)]
            url = comps.url ?? url
        }
        var req = URLRequest(url: url)
        req.cachePolicy = .reloadIgnoringLocalCacheData
        return try await send(req, cache: month == nil)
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

    /// 뱅크샐러드 불러오기 — 서버가 Gmail의 최신 내보내기 메일을 읽어 원장을 바꾸고 새 요약을 돌려준다(보통 1~2초).
    /// 응답의 importResult.changed가 false면 새 내보내기 메일이 아직 안 온 것.
    func importBanksalad() async throws -> Summary {
        let url = try summaryURL().deletingLastPathComponent().appendingPathComponent(Config.importWebhookPath)
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 45   // Gmail·압축 해제까지 돌아서 요약 조회(12초)보다 넉넉히
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = Data("{}".utf8)
        return try await send(req)
    }

    /// 「받은 돈」 체크/해제 — 체크한 입금은 '돌려받은 돈'으로 이번 달 지출에서 빠진다.
    func setReturned(_ deposit: Deposit, on: Bool) async throws -> Summary {
        let item: [String: Any] = ["date": deposit.date, "time": deposit.time, "amount": deposit.amount, "merchant": deposit.merchant]
        return try await postMark(["type": "returned", "deposit": item, "on": on])
    }

    /// 고정비 직접 추가/빼기 — 가게 이름으로 저장돼 다음 달부터도 자동으로 고정비가 된다.
    func setFixed(merchant: String, amount: Int, on: Bool) async throws -> Summary {
        try await postMark(["type": "fixed", "merchant": merchant, "amount": amount, "on": on])
    }

    /// 지출에서 빼기/되돌리기 — 지출이 아닌 결제(내 다른 계좌로 옮긴 돈 등)를 합계에서 뺀다. 서버가 금액·날짜(±1일)로 기억한다.
    func setExcluded(_ tx: Transaction, on: Bool) async throws -> Summary {
        let item: [String: Any] = ["date": tx.date, "time": tx.time, "amount": tx.amount, "merchant": tx.merchant]
        return try await postMark(["type": "excluded", "tx": item, "on": on])
    }

    /// 카테고리 바꾸기/원래대로(category가 nil) — 가게 이름으로 기억해 지난 달·앞으로도 그 카테고리로.
    func setCategory(_ tx: Transaction, category: String?) async throws -> Summary {
        // 그 결제(금액·날짜)도 같이 보내서, 뱅크샐러드 행(다른 가게 이름)으로 바뀌어도 그 결제는 그 카테고리로
        var body: [String: Any] = ["type": "category", "merchant": tx.merchant, "tx": ["date": tx.date, "amount": tx.amount], "on": category != nil]
        if let category { body["category"] = category }
        return try await postMark(body)
    }

    private func postMark(_ body: [String: Any]) async throws -> Summary {
        let url = try summaryURL().deletingLastPathComponent().appendingPathComponent(Config.marksWebhookPath)
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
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
    private func send(_ request: URLRequest, cache: Bool = true) async throws -> Summary {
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
            if cache {
                store.cachedSummary = summary
                store.lastError = nil
            }
            return summary
        } catch {
            throw APIError.decoding(error.localizedDescription)
        }
    }
}
