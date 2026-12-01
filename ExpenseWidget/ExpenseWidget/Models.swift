import Foundation

// 서버(n8n /webhook/expense-summary)가 내려주는 JSON과 1:1로 대응하는 모델.
// 서버 쪽 worker/src/aggregate.js 의 buildSummary()·merge.js 의 summarizeLedger() 반환값과 필드 이름이 같아야 합니다.
// 데이터가 뱅크샐러드 엑셀·결제 문자·AI 해석 여러 경로로 들어오므로, 새 필드는 전부 옵셔널로 두고
// 거래 한 건이 이상해도 요약 전체가 안 읽히는 일이 없게 거래 단위로 느슨하게 읽는다.

nonisolated struct Summary: Codable, Equatable {
    var updatedAtKst: String
    /// 요약을 계산한 시각(ISO8601, 소수점 초 포함). 서버가 요약 요청마다 원장에서 다시 계산하므로 보통 받은 시각이다.
    var updatedAt: String?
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
    /// 이번 달 전체 내역(최신순). 캘린더 날짜별 상세용 — recent(최근 20건)는 그 앞부분.
    /// 옛 서버 응답엔 없어서 nil이면 recent로 대신한다.
    var transactions: [Transaction]?
    /// 마지막 뱅크샐러드 내보내기 시각(ISO8601, 예: "2026-09-24T19:29:24+09:00"). 없으면 내보낸 적 없음.
    var exportedAt: String?
    var sourceStatus: [SourceStatus]?
    /// 뱅크샐러드 내보내기가 7일 넘게 없음(merge.js). 문자로 못 잡는 결제(페이 머니·포인트 등)가
    /// 빠져 있을 수 있어서 위젯에 ⚠를 띄운다.
    var stale: Bool?
    /// 일부 출처를 못 읽었다는 표시(합계가 실제보다 낮을 수 있음). CODEF 시절 필드로, 지금 서버는 항상 false.
    var hasSourceError: Bool?
    /// "고정비" 화면용. 서버가 이번 달 전체 내역(recent 20건 제한 없이) 기준으로
    /// 이미 확인해서 보내주므로 앱은 그대로 표시만 하면 됩니다.
    var fixedExpenses: [FixedExpenseStatus]?
    /// 고정비 전체 예상 합계(이미 나간 실제 금액 + 아직 안 나간 항목의 예상 금액).
    /// 옛 응답(필드 없음)이면 nil — 화면에서 fixedExpenses 로 직접 합산해 폴백한다.
    var fixedExpensesTotal: Int?
    /// 「받은 돈」 화면용: 이번 달 들어온 돈(최신순). returned가 true면 지출에서 뺀 것.
    /// 옛 서버 응답엔 없어서 nil — 그때는 받은 돈 아이콘을 숨긴다.
    var deposits: [Deposit]?
    /// 서버가 걸러낸 입금(충전·내 계좌끼리·자산 등록 — reason). 받은 돈 화면 맨 아래 「숨긴 입금」에 접어서 보여준다.
    /// 규칙이 틀려 빠진 입금도 여기서 찾아 체크할 수 있게. 월급은 서버가 여기에도 안 보낸다.
    var hiddenDeposits: [Deposit]?
    /// 체크한 입금 합계. total·widgetTotal은 이미 이만큼 뺀 값이다(byCategory의 '돌려받은 돈' 줄).
    var returnedTotal: Int?
    /// 「뱅크샐러드 불러오기」 응답에만 붙는다 — 이번에 읽은 파일과 새 파일이었는지
    var importResult: ImportResult?
    /// 월별 지출(오래된 달 → 이번 달, 이번 달은 partial). 서버가 보관 중인 달만(최대 13개월) — 기간 태그 ▾ → 월별 시트
    var monthlyTotals: [MonthTotal]?
    /// 보는 달의 지난달 날짜별 금액 — 누적 그래프의 회색 비교선. 지난달 데이터가 없으면 빈 배열
    var lastMonthByDay: [DayTotal]?
    /// true면 지난 달 요약(GET ?month=2026-07) — 그 달 전체, 예산·불러오기는 없음
    var pastMonth: Bool?
    var isPastMonth: Bool { pastMonth == true }
    /// 「지출에서 빼기」로 사용자가 뺀 결제(최신순, 이 달 것만). 합계·카테고리·캘린더엔 이미 안 들어 있다.
    /// 최근 내역 맨 아래 「지출에서 뺀 내역」에 접어서 보여주고 거기서 되돌린다. 옛 서버 응답엔 없어서 nil.
    var excluded: [Transaction]?
    var excludedTotal: Int?
    /// 「카테고리 바꾸기」에서 고를 수 있는 카테고리(서버 categories.js CATEGORY_OPTIONS). 옛 서버엔 없어서 nil이면 메뉴를 숨긴다.
    var categoryOptions: [String]?
    /// 서버 데이터 점검(merge.js checkHealth) — 기록에 없는 결제 문자, 가게 이름을 못 읽은 문자 등. 비어 있으면 문제 없음.
    var health: Health?
    struct Health: Codable, Equatable {
        var issues: [String]?
    }
    var healthIssues: [String] { health?.issues ?? [] }
    /// 「이번 달 계획」(서버 plan.js) — 이번 달 요약에만, 옛 서버엔 없음
    var plan: MonthPlan?

    /// 서버가 붙여주지 않는 필드가 생겨도 앱이 죽지 않도록 기본값을 둡니다.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        updatedAtKst = try c.decodeIfPresent(String.self, forKey: .updatedAtKst) ?? "-"
        updatedAt = try? c.decodeIfPresent(String.self, forKey: .updatedAt)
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
        recent = Transaction.numbered(try c.decodeIfPresent([Lossy<Transaction>].self, forKey: .recent) ?? [])
        transactions = (try c.decodeIfPresent([Lossy<Transaction>].self, forKey: .transactions)).map(Transaction.numbered)
        exportedAt = try c.decodeIfPresent(String.self, forKey: .exportedAt)
        sourceStatus = try c.decodeIfPresent([SourceStatus].self, forKey: .sourceStatus)
        stale = try c.decodeIfPresent(Bool.self, forKey: .stale)
        hasSourceError = try c.decodeIfPresent(Bool.self, forKey: .hasSourceError)
        fixedExpenses = try c.decodeIfPresent([FixedExpenseStatus].self, forKey: .fixedExpenses)
        fixedExpensesTotal = try c.decodeIfPresent(Int.self, forKey: .fixedExpensesTotal)
        deposits = (try? c.decodeIfPresent([Lossy<Deposit>].self, forKey: .deposits))?.compactMap(\.value)
        hiddenDeposits = (try? c.decodeIfPresent([Lossy<Deposit>].self, forKey: .hiddenDeposits))?.compactMap(\.value)
        returnedTotal = try? c.decodeIfPresent(Int.self, forKey: .returnedTotal)
        importResult = try? c.decodeIfPresent(ImportResult.self, forKey: .importResult)
        monthlyTotals = try? c.decodeIfPresent([MonthTotal].self, forKey: .monthlyTotals)
        lastMonthByDay = try? c.decodeIfPresent([DayTotal].self, forKey: .lastMonthByDay)
        pastMonth = try? c.decodeIfPresent(Bool.self, forKey: .pastMonth)
        let rawExcluded = try? c.decodeIfPresent([Lossy<Transaction>].self, forKey: .excluded)
        excluded = rawExcluded.flatMap { $0 }.map { Transaction.numbered($0) }
        excludedTotal = try? c.decodeIfPresent(Int.self, forKey: .excludedTotal)
        categoryOptions = try? c.decodeIfPresent([String].self, forKey: .categoryOptions)
        health = try? c.decodeIfPresent(Health.self, forKey: .health)
        plan = try? c.decodeIfPresent(MonthPlan.self, forKey: .plan)
    }

    /// 위젯에 ⚠를 띄워야 하는 데이터 상태 — 뱅크샐러드 내보내기가 오래됐거나(stale) 일부 출처를 못 읽음.
    /// (위젯이 서버를 못 불러온 경우는 데이터 문제가 아니라서 위젯이 따로 다른 표시를 한다.)
    var needsAttention: Bool {
        stale == true || hasSourceError == true
    }

    /// 예산 대비 지금 속도. 예산이 없으면 nil.
    var paceLevel: PaceLevel? {
        guard budget > 0 else { return nil }
        if budgetUsedRatio >= 1 { return .critical }
        return isOverPace ? .warning : .good
    }

    init(total: Int, byCategory: [CategoryTotal] = [], byDay: [DayTotal] = [], recent: [Transaction] = []) {
        updatedAtKst = "-"
        updatedAt = nil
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
        self.recent = Transaction.numbered(recent)
        transactions = nil
        exportedAt = nil
        sourceStatus = nil
        stale = nil
        hasSourceError = nil
        fixedExpenses = nil
        fixedExpensesTotal = nil
        deposits = nil
        hiddenDeposits = nil
        returnedTotal = nil
        importResult = nil
        monthlyTotals = nil
        lastMonthByDay = nil
        pastMonth = nil
        excluded = nil
        excludedTotal = nil
        categoryOptions = nil
        health = nil
        plan = nil
    }

    /// 이번 달 몇 번째 날인지 (예산 페이스 계산용)
    var monthProgress: Double {
        guard daysInMonth > 0 else { return 0 }
        return Double(daysElapsed) / Double(daysInMonth)
    }

    /// 예산 대비 지금 속도가 적정한지. true면 예산을 넘길 페이스 — 서버의 이달 예상(생활비는 지금 속도로 늘리고
    /// 고정비는 한 번만 더한 값, aggregate.js)이 예산보다 크면. 예전엔 "쓴 비율 > 달이 지난 비율"이라 월초 월세에 흔들렸다.
    var isOverPace: Bool {
        guard budget > 0 else { return false }
        return projectedMonth > budget
    }
}

/// 예산 페이스 — 여유 / 이 속도면 넘김 / 이미 넘김
nonisolated enum PaceLevel {
    case good, warning, critical

    var word: String {
        switch self {
        case .good: "여유"
        case .warning: "초과 페이스"
        case .critical: "예산 초과"
        }
    }
}

/// 배열 안 원소 하나가 깨져도 나머지는 읽는다(깨진 원소만 버림).
nonisolated struct Lossy<T: Decodable>: Decodable {
    let value: T?
    init(from decoder: Decoder) throws {
        value = try? T(from: decoder)
    }
}

nonisolated struct CategoryTotal: Codable, Equatable, Identifiable {
    var name: String
    var amount: Int
    var count: Int
    var id: String { name }
}

nonisolated struct DayTotal: Codable, Equatable, Identifiable {
    var date: String
    var amount: Int
    var id: String { date }

    /// "2026-08-26" → 26
    var dayOfMonth: Int {
        Int(date.suffix(2)) ?? 0
    }
}

nonisolated struct Transaction: Codable, Equatable, Identifiable {
    var date: String
    var time: String
    /// 원. 취소·환불은 음수로 온다(뱅크샐러드 취소 행·카드 취소 문자).
    var amount: Int
    var merchant: String
    var source: String
    var kind: String
    var category: String?
    var installment: Int?
    /// "sms"면 뱅크샐러드 내보내기로 아직 확인되지 않아 결제 문자로만 잡힌 건
    var origin: String? = nil
    /// true면 해외결제를 당일 환율로 환산한 추정액(카드사가 원화를 확정하면 바뀜)
    var estimated: Bool? = nil
    /// true면 날짜 없는 문자라 시각을 문자 받은 시각으로 대신한 것
    var timeEstimated: Bool? = nil
    /// 해외결제 원래 통화·금액·적용 환율(추정액일 때만)
    var foreignCurrency: String? = nil
    var foreignAmount: Double? = nil
    var fxRate: Double? = nil
    /// true면 사용자가 「카테고리 바꾸기」로 정한 카테고리(가게 이름으로 기억) — 메뉴에 「원래 카테고리로」가 뜬다
    var categoryByUser: Bool? = nil
    /// 목록 안 순번 — 같은 날짜·시각·금액·가맹점 건이 두 번 와도(날짜 없는 문자 중복 등) 목록이 안 꼬이게.
    /// JSON에는 없고 읽을 때 붙인다.
    var seq: Int = 0

    private enum CodingKeys: String, CodingKey {
        case date, time, amount, merchant, source, kind, category, installment, origin, estimated, timeEstimated
        case foreignCurrency, foreignAmount, fxRate, categoryByUser
    }

    init(date: String, time: String, amount: Int, merchant: String, source: String, kind: String,
         category: String? = nil, installment: Int? = nil) {
        self.date = date; self.time = time; self.amount = amount; self.merchant = merchant
        self.source = source; self.kind = kind; self.category = category; self.installment = installment
    }

    /// 필드가 빠지거나 타입이 조금 달라도(금액이 소수로 오는 등) 한 건 때문에 요약 전체가 안 읽히지 않게.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        date = (try? c.decodeIfPresent(String.self, forKey: .date)) ?? ""
        time = (try? c.decodeIfPresent(String.self, forKey: .time)) ?? ""
        if let whole = try? c.decodeIfPresent(Int.self, forKey: .amount) {
            amount = whole
        } else {
            amount = Int(((try? c.decodeIfPresent(Double.self, forKey: .amount)) ?? 0).rounded())
        }
        merchant = (try? c.decodeIfPresent(String.self, forKey: .merchant)) ?? "가맹점 미상"
        source = (try? c.decodeIfPresent(String.self, forKey: .source)) ?? ""
        kind = (try? c.decodeIfPresent(String.self, forKey: .kind)) ?? ""
        category = try? c.decodeIfPresent(String.self, forKey: .category)
        installment = try? c.decodeIfPresent(Int.self, forKey: .installment)
        origin = try? c.decodeIfPresent(String.self, forKey: .origin)
        estimated = try? c.decodeIfPresent(Bool.self, forKey: .estimated)
        timeEstimated = try? c.decodeIfPresent(Bool.self, forKey: .timeEstimated)
        foreignCurrency = try? c.decodeIfPresent(String.self, forKey: .foreignCurrency)
        foreignAmount = try? c.decodeIfPresent(Double.self, forKey: .foreignAmount)
        fxRate = try? c.decodeIfPresent(Double.self, forKey: .fxRate)
        categoryByUser = try? c.decodeIfPresent(Bool.self, forKey: .categoryByUser)
    }

    /// 읽은 순서대로 순번을 붙인다(깨진 건은 빼고)
    static func numbered(_ items: [Lossy<Transaction>]) -> [Transaction] {
        numbered(items.compactMap(\.value))
    }

    static func numbered(_ items: [Transaction]) -> [Transaction] {
        items.enumerated().map { index, tx in
            var copy = tx
            copy.seq = index
            return copy
        }
    }

    var id: String { "\(seq)|\(date)\(time)\(amount)\(merchant)" }
    var isFromSms: Bool { origin == "sms" }
    /// 「받은 돈」에서 체크해 지출에서 뺀 입금('돌려받은 돈' 카테고리, 음수)
    var isReturned: Bool { origin == "returned" }
    var isEstimated: Bool { estimated == true }
    /// 취소·환불
    var isRefund: Bool { amount < 0 }

    /// 해외결제 추정액의 원래 금액: "USD 22.12 · 환율 1,365원"
    var foreignLine: String? {
        guard isEstimated, let foreignCurrency, let foreignAmount else { return nil }
        let amountText = String(format: foreignAmount == foreignAmount.rounded() ? "%.0f" : "%.2f", foreignAmount)
        guard let fxRate, fxRate > 0 else { return "\(foreignCurrency) \(amountText)" }
        return "\(foreignCurrency) \(amountText) · 환율 \(Won.plain(Int(fxRate.rounded())))원"
    }

    /// "2026-08-26" → "8/26"
    var shortDate: String {
        let parts = date.split(separator: "-")
        guard parts.count == 3 else { return date }
        return "\(Int(parts[1]) ?? 0)/\(Int(parts[2]) ?? 0)"
    }
}

/// 데이터 출처 하나("뱅크샐러드" 또는 "문자"). 서버 merge.js summarizeLedger가 만든다.
nonisolated struct SourceStatus: Codable, Equatable, Identifiable {
    var name: String
    /// "ok" / "missing"(뱅크샐러드를 아직 내보낸 적 없음)
    var status: String
    /// 뱅크샐러드: 원장 건수 · 문자: 합계에 반영된 건수
    var rows: Int?
    var error: String?
    /// 뱅크샐러드: 마지막 내보내기 파일의 기간
    var range: DateRange?
    var exportedAt: String?
    /// 문자: 받은 결제 문자 건수(뱅크샐러드와 겹쳐 빠진 것 포함)
    var received: Int?
    var id: String { name }

    var isOK: Bool { status == "ok" }
}

nonisolated struct DateRange: Codable, Equatable {
    var start: String
    var end: String
}

/// 월별 지출 한 달치. month "2026-07", partial이면 진행 중인 이번 달
nonisolated struct MonthTotal: Codable, Equatable, Identifiable {
    var month: String
    var total: Int
    var partial: Bool?
    var id: String { month }
    var isPartial: Bool { partial == true }
    var monthNumber: Int { Int(month.suffix(2)) ?? 0 }
    var year: Int { Int(month.prefix(4)) ?? 0 }
}

/// 「뱅크샐러드 불러오기」 결과. changed가 false면 Gmail의 최신 내보내기 메일이 지난번과 같은 것(새 메일이 아직 안 옴).
nonisolated struct ImportResult: Codable, Equatable {
    var file: String?
    var exportedAt: String?
    var changed: Bool?
}

/// 「받은 돈」 목록의 입금 하나. 서버(aggregate.js)가 뱅크샐러드 입금·국민은행 입금 문자를 합쳐 보낸다.
nonisolated struct Deposit: Codable, Equatable, Identifiable {
    var id: String
    var date: String
    var time: String
    var amount: Int
    /// 보낸 사람 또는 적요
    var merchant: String
    var source: String?
    /// true면 체크됨 — '돌려받은 돈'으로 이번 달 지출에서 빠져 있다
    var returned: Bool?
    /// 숨긴 입금이면 걸러낸 이유("충전"·"내 계좌끼리"·"자산 등록")
    var reason: String?

    var isReturned: Bool { returned == true }

    /// "2026-09-21" → "9/21"
    var shortDate: String {
        let parts = date.split(separator: "-")
        guard parts.count == 3 else { return date }
        return "\(Int(parts[1]) ?? 0)/\(Int(parts[2]) ?? 0)"
    }
}

/// "고정비" 화면의 항목 하나. 서버(aggregate.js)가 FIXED_EXPENSES 목록을 이번 달
/// 전체 내역과 대조해서 계산해준다 — status가 "paid"면 이미 나갔다는 뜻, "pending"이면
/// 아직 날짜가 안 돼서 그렇다는 뜻(문제가 아님).
nonisolated struct FixedExpenseStatus: Codable, Equatable, Identifiable {
    var name: String
    var status: String
    var amount: Int?
    var date: String?
    /// true면 amount 가 실제 결제 금액이 아니라 예상치.
    /// 옛 응답(필드 없음)이면 false 로 취급 — 그런 응답은 애초에 pending 이어도
    /// amount 가 nil 이라 구분할 필요가 없었다.
    var isEstimated: Bool?
    /// 예상치의 출처: "lastMonth"(지난달 같은 항목의 실제 결제액) / "preset"(미리 정해 둔 값)
    var expectedFrom: String?
    /// 결제된 항목이면 그 결제의 가게 이름, 직접 추가한 항목이면 저장된 가게 이름(빼기 요청에 쓴다)
    var merchant: String?
    /// true면 사용자가 지출 내역에서 골라 추가한 고정비(매달 반복)
    var manual: Bool?
    var id: String { isManual ? "manual|\(name)" : name }

    var isPaid: Bool { status == "paid" }
    var isManual: Bool { manual == true }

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

// MARK: - 이번 달 계획 (서버 worker/src/plan.js)

/// 지난 달들의 소비 패턴으로 이번 달 예산을 날짜별·항목별로 나눈 계획. 매일 실제 쓴 돈에 맞춰 남은 날을 다시 나눠서 온다.
nonisolated struct MonthPlan: Codable, Equatable {
    var month: String
    var budget: Int
    /// true면 예산을 안 정해서 최근 3개월 평균의 90%로 제안한 금액
    var budgetSuggested: Bool?
    var fixedTotal: Int
    /// 큰 지출(한 번에 10만원 이상 등) 예비비와 이번 달 쓴 큰 지출
    var reserve: Int
    var reserveUsed: Int?
    /// 하루하루 나눌 생활비(예산 − 고정비 − 예비비)와 지금까지 쓴 것·남은 것
    var life: Int
    var spentLife: Int?
    var remaining: Int?
    var bigThreshold: Int?
    var days: [PlanDay]
    /// 정해 둔 예산으로 계획이 안 되는 경우(예산 < 고정비, 생활비를 다 씀, 큰 지출이 예비비 초과) — 화면에 그대로 띄운다
    var warnings: [String]?
    /// 하루 생활비 — 계획(생활비 ÷ 이달 날수) · 평소(지난 달들 하루 평균) · 남은 날 하루
    var daily: Daily?

    nonisolated struct Daily: Codable, Equatable {
        var plan: Int
        var usual: Int
        var left: Int
        var months: Int?
    }

    /// 오늘 카드(이번 달 계획을 보는 중일 때만 있음)
    var today: PlanDay? { days.first { $0.state == "today" } }
    /// 오늘 남은 돈(음수면 넘음) = 오늘 계획 − 오늘 쓴 생활비
    var todayLeft: Int? { today.map { $0.planned - ($0.actual ?? 0) } }
    /// 오늘 쓴 것까지 뺀 이번 달 남은 생활비(음수면 넘음) — 서버 plan.js paymentNotice와 같은 계산
    var monthLeft: Int? { today.map { (remaining ?? 0) - ($0.actual ?? 0) } }
    /// 내일부터 하루에 쓸 수 있는 돈(남은 생활비 ÷ 남은 날) — 말일이면 nil
    var nextDaily: Int? {
        let rest = days.filter { $0.state == "future" }.count
        guard rest > 0, let left = monthLeft else { return nil }
        return max(0, left) / rest
    }

    nonisolated struct PlanDay: Codable, Equatable, Identifiable {
        var date: String
        var weekday: Int
        /// 처음 계획(1일 기준) · 지금 계획(오늘부터는 남은 돈을 다시 나눈 것)
        var base: Int
        var planned: Int
        /// 쓴 생활비(고정비·큰 지출 뺀 것) — 앞으로의 날은 nil
        var actual: Int?
        /// under · over · today · future
        var state: String
        var items: [PlanItem]
        var fixed: [PlanFixed]?
        var big: [PlanBig]?
        var id: String { date }
        var day: Int { Int(date.suffix(2)) ?? 0 }
        var weekdayName: String { ["일", "월", "화", "수", "목", "금", "토"][max(0, min(6, weekday))] }
    }

    nonisolated struct PlanItem: Codable, Equatable, Identifiable {
        var category: String
        var amount: Int
        var hint: String?
        var times: Int?
        var id: String { category }
    }

    nonisolated struct PlanFixed: Codable, Equatable, Identifiable {
        var name: String
        var amount: Int
        var paid: Bool?
        /// 예정일(dueDay)이 지났는데 아직 안 나가서 오늘 카드로 옮겨 온 고정비
        var overdue: Bool?
        var dueDay: Int?
        var id: String { name }
    }

    nonisolated struct PlanBig: Codable, Equatable, Identifiable {
        var merchant: String
        var amount: Int
        var id: String { "\(merchant)\(amount)" }
    }
}
