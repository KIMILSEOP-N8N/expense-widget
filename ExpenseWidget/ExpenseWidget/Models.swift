import Foundation

// 서버(/summary)가 내려주는 JSON과 1:1로 대응하는 모델.
// 서버 쪽 worker/src/aggregate.js 의 buildSummary() 반환값과 필드 이름이 같아야 합니다.

struct Summary: Codable, Equatable {
    var updatedAtKst: String
    var periodStart: String
    var periodEnd: String
    var daysElapsed: Int
    var daysInMonth: Int

    var total: Int
    /// 위젯(홈화면 숫자)용 총액. 서버(aggregate.js)가 total 에서 월세·관리비
    /// (주거/공과금) 를 뺀 값으로 계산해 보낸다 — 사용자 요청(2026-08-27),
    /// "정기 고정지출은 위젯에서 안 보고 싶다".
    /// ⚠ 이름을 JSON 필드와 똑같이 둔다 — 이 struct 는 CodingKeys 를 따로 선언하지 않아서
    ///   프로퍼티 이름이 곧 JSON 키다. 이름이 어긋나면 조용히 nil 로 디코딩된다.
    var widgetTotal: Int?
    /// 실제로 화면에 쓸 값. 옛 응답(필드 없음)이면 total 로 폴백.
    var displayTotal: Int { widgetTotal ?? total }
    var cardTotal: Int
    var bankTotal: Int
    var todayTotal: Int
    var transactionCount: Int
    var dailyAverage: Int
    var projectedMonth: Int

    var budget: Int
    var budgetRemaining: Int
    var budgetUsedRatio: Double

    var byCategory: [CategoryTotal]
    var byDay: [DayTotal]
    var bySource: [CategoryTotal]
    var recent: [Transaction]
    var sourceStatus: [SourceStatus]?
    var stale: Bool?
    /// 일부 카드사/은행 조회가 실패했다는 표시. 총액이 실제보다 낮다는 뜻이므로
    /// 위젯에 경고 아이콘을 띄웁니다.
    var hasSourceError: Bool?
    /// "고정비" 화면용. 서버가 이번 달 전체 내역(recent 20건 제한 없이) 기준으로
    /// 이미 확인해서 보내주므로 앱은 그대로 표시만 하면 됩니다.
    var fixedExpenses: [FixedExpenseStatus]?
    /// 고정비 전체 예상 합계(이미 나간 실제 금액 + 아직 안 나간 항목의 예상 금액).
    /// 옛 응답(필드 없음)이면 nil — 화면에서 fixedExpenses 로 직접 합산해 폴백한다.
    var fixedExpensesTotal: Int?

    /// 서버가 붙여주지 않는 필드가 생겨도 앱이 죽지 않도록 기본값을 둡니다.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        updatedAtKst = try c.decodeIfPresent(String.self, forKey: .updatedAtKst) ?? "-"
        periodStart = try c.decodeIfPresent(String.self, forKey: .periodStart) ?? ""
        periodEnd = try c.decodeIfPresent(String.self, forKey: .periodEnd) ?? ""
        daysElapsed = try c.decodeIfPresent(Int.self, forKey: .daysElapsed) ?? 0
        daysInMonth = try c.decodeIfPresent(Int.self, forKey: .daysInMonth) ?? 30
        total = try c.decodeIfPresent(Int.self, forKey: .total) ?? 0
        widgetTotal = try c.decodeIfPresent(Int.self, forKey: .widgetTotal)
        cardTotal = try c.decodeIfPresent(Int.self, forKey: .cardTotal) ?? 0
        bankTotal = try c.decodeIfPresent(Int.self, forKey: .bankTotal) ?? 0
        todayTotal = try c.decodeIfPresent(Int.self, forKey: .todayTotal) ?? 0
        transactionCount = try c.decodeIfPresent(Int.self, forKey: .transactionCount) ?? 0
        dailyAverage = try c.decodeIfPresent(Int.self, forKey: .dailyAverage) ?? 0
        projectedMonth = try c.decodeIfPresent(Int.self, forKey: .projectedMonth) ?? 0
        budget = try c.decodeIfPresent(Int.self, forKey: .budget) ?? 0
        budgetRemaining = try c.decodeIfPresent(Int.self, forKey: .budgetRemaining) ?? 0
        budgetUsedRatio = try c.decodeIfPresent(Double.self, forKey: .budgetUsedRatio) ?? 0
        byCategory = try c.decodeIfPresent([CategoryTotal].self, forKey: .byCategory) ?? []
        byDay = try c.decodeIfPresent([DayTotal].self, forKey: .byDay) ?? []
        bySource = try c.decodeIfPresent([CategoryTotal].self, forKey: .bySource) ?? []
        recent = try c.decodeIfPresent([Transaction].self, forKey: .recent) ?? []
        sourceStatus = try c.decodeIfPresent([SourceStatus].self, forKey: .sourceStatus)
        stale = try c.decodeIfPresent(Bool.self, forKey: .stale)
        hasSourceError = try c.decodeIfPresent(Bool.self, forKey: .hasSourceError)
        fixedExpenses = try c.decodeIfPresent([FixedExpenseStatus].self, forKey: .fixedExpenses)
        fixedExpensesTotal = try c.decodeIfPresent(Int.self, forKey: .fixedExpensesTotal)
    }

    /// 위젯에 경고 아이콘을 띄워야 하는 상태.
    /// 값이 오래됐거나(stale), 일부 기관 조회가 실패해 총액이 실제보다 낮은 경우.
    var needsAttention: Bool {
        stale == true || hasSourceError == true
    }

    init(total: Int, byCategory: [CategoryTotal] = [], byDay: [DayTotal] = [], recent: [Transaction] = []) {
        updatedAtKst = "-"
        periodStart = ""
        periodEnd = ""
        daysElapsed = 1
        daysInMonth = 30
        self.total = total
        widgetTotal = nil
        cardTotal = total
        bankTotal = 0
        todayTotal = 0
        transactionCount = recent.count
        dailyAverage = total
        projectedMonth = total
        budget = 0
        budgetRemaining = 0
        budgetUsedRatio = 0
        self.byCategory = byCategory
        self.byDay = byDay
        bySource = []
        self.recent = recent
        sourceStatus = nil
        stale = nil
        hasSourceError = nil
        fixedExpenses = nil
        fixedExpensesTotal = nil
    }

    /// 이번 달 몇 번째 날인지 (예산 페이스 계산용)
    var monthProgress: Double {
        guard daysInMonth > 0 else { return 0 }
        return Double(daysElapsed) / Double(daysInMonth)
    }

    /// 예산 대비 지금 속도가 적정한지. true면 예산을 넘길 페이스.
    var isOverPace: Bool {
        guard budget > 0 else { return false }
        return budgetUsedRatio > monthProgress
    }
}

struct CategoryTotal: Codable, Equatable, Identifiable {
    var name: String
    var amount: Int
    var count: Int
    var id: String { name }
}

struct DayTotal: Codable, Equatable, Identifiable {
    var date: String
    var amount: Int
    var id: String { date }

    /// "2026-08-26" → 26
    var dayOfMonth: Int {
        Int(date.suffix(2)) ?? 0
    }
}

struct Transaction: Codable, Equatable, Identifiable {
    var date: String
    var time: String
    var amount: Int
    var merchant: String
    var source: String
    var kind: String
    var category: String?
    var installment: Int?

    var id: String { "\(date)\(time)\(amount)\(merchant)" }

    /// "2026-08-26" → "8/26"
    var shortDate: String {
        let parts = date.split(separator: "-")
        guard parts.count == 3 else { return date }
        return "\(Int(parts[1]) ?? 0)/\(Int(parts[2]) ?? 0)"
    }
}

struct SourceStatus: Codable, Equatable, Identifiable {
    var name: String
    var status: String
    var rows: Int?
    var error: String?
    var id: String { name }

    var isOK: Bool { status == "ok" }
}

/// "고정비" 화면의 항목 하나. 서버(aggregate.js)가 FIXED_EXPENSES 목록을 이번 달
/// 전체 내역과 대조해서 계산해준다 — status가 "paid"면 이미 나갔다는 뜻, "pending"이면
/// 아직 날짜가 안 돼서 그렇다는 뜻(문제가 아님).
struct FixedExpenseStatus: Codable, Equatable, Identifiable {
    var name: String
    var status: String
    var amount: Int?
    var date: String?
    /// true면 amount 가 실제 결제 금액이 아니라 지난달 등 과거 실측 기준 예상치.
    /// 옛 응답(필드 없음)이면 false 로 취급 — 그런 응답은 애초에 pending 이어도
    /// amount 가 nil 이라 구분할 필요가 없었다.
    var isEstimated: Bool?
    var id: String { name }

    var isPaid: Bool { status == "paid" }

    /// "2026-09-10" → "9/10"
    var shortDate: String? {
        guard let date else { return nil }
        let parts = date.split(separator: "-")
        guard parts.count == 3 else { return date }
        return "\(Int(parts[1]) ?? 0)/\(Int(parts[2]) ?? 0)"
    }
}

// MARK: - 미리보기/플레이스홀더용 더미 데이터

extension Summary {
    static let placeholder: Summary = {
        var s = Summary(
            total: 1_284_500,
            byCategory: [
                CategoryTotal(name: "식비", amount: 420_000, count: 31),
                CategoryTotal(name: "쇼핑", amount: 310_000, count: 12),
                CategoryTotal(name: "교통", amount: 184_500, count: 44),
                CategoryTotal(name: "카페", amount: 128_000, count: 23),
                CategoryTotal(name: "구독/디지털", amount: 92_000, count: 6),
            ],
            byDay: (1...26).map { day in
                DayTotal(date: String(format: "2026-08-%02d", day),
                         amount: [12_000, 48_000, 0, 93_000, 25_000, 61_000, 8_000][day % 7])
            },
            recent: [
                Transaction(date: "2026-08-26", time: "12:31", amount: 5_600, merchant: "스타벅스 강남점", source: "신한카드", kind: "card", category: "카페", installment: 0),
                Transaction(date: "2026-08-26", time: "09:12", amount: 1_550, merchant: "서울교통공사", source: "신한카드", kind: "card", category: "교통", installment: 0),
                Transaction(date: "2026-08-25", time: "20:04", amount: 32_000, merchant: "배달의민족", source: "신한카드", kind: "card", category: "배달", installment: 0),
                Transaction(date: "2026-08-25", time: "13:20", amount: 8_900, merchant: "GS25 역삼점", source: "신한카드", kind: "card", category: "편의점", installment: 0),
                Transaction(date: "2026-08-24", time: "19:45", amount: 64_000, merchant: "이마트 성수점", source: "국민카드", kind: "card", category: "마트/장보기", installment: 0),
            ]
        )
        s.updatedAtKst = "2026-08-26 14:00"
        s.periodStart = "2026-08-01"
        s.periodEnd = "2026-08-26"
        s.daysElapsed = 26
        s.daysInMonth = 31
        s.transactionCount = 128
        s.dailyAverage = 49_403
        s.projectedMonth = 1_531_493
        s.todayTotal = 7_150
        s.budget = 1_800_000
        s.budgetRemaining = 515_500
        s.budgetUsedRatio = 0.7136
        return s
    }()
}
