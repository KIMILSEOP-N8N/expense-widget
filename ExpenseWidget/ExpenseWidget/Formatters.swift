import Foundation

nonisolated enum Won {
    private static let full: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.locale = Locale(identifier: "ko_KR")
        return f
    }()

    /// 1284500 → "1,284,500원"
    static func text(_ value: Int) -> String {
        (full.string(from: NSNumber(value: value)) ?? "\(value)") + "원"
    }

    /// 1284500 → "1,284,500"  (단위 없이)
    static func plain(_ value: Int) -> String {
        full.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    /// 좁은 위젯용 축약. 1284500 → "128.5만", 9500 → "9,500"
    static func compact(_ value: Int) -> String {
        let abs = Swift.abs(value)
        let sign = value < 0 ? "-" : ""
        switch abs {
        case 100_000_000...:
            return sign + trim(Double(abs) / 100_000_000) + "억"
        case 10_000...:
            return sign + trim(Double(abs) / 10_000) + "만"
        default:
            return sign + plain(abs)
        }
    }

    /// 소수점 첫째 자리까지, .0 이면 떼기
    private static func trim(_ value: Double) -> String {
        let rounded = (value * 10).rounded() / 10
        return rounded == rounded.rounded()
            ? String(Int(rounded))
            : String(format: "%.1f", rounded)
    }
}

/// 결제수단 이름을 화면용으로 짧게. 뱅크샐러드와 결제 문자가 같은 카드를 다르게 부르는 것도 맞춘다
/// (문자 "현대카드" ↔ 뱅크샐러드 "네이버 현대카드", 문자 "국민은행" ↔ 뱅크샐러드 "KB종합통장-저축예금").
/// preflight.html 의 sourceLabel() 과 같은 규칙.
nonisolated enum SourceName {
    static func display(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespaces)
        for prefix in ["(신) ", "(구) "] where s.hasPrefix(prefix) { s.removeFirst(prefix.count) }
        // "네이버페이 간편결제(포인트)" → "네이버페이 포인트"
        if let open = s.range(of: " 간편결제("), s.hasSuffix(")") {
            s = String(s[..<open.lowerBound]) + " " + String(s[open.upperBound..<s.index(before: s.endIndex)])
        }
        s = s.replacingOccurrences(of: " 간편결제", with: "")
        if s.hasSuffix("현대카드") { return "현대카드" }
        if (s.contains("통장") || s.contains("예금")) && (s.hasPrefix("KB") || s.contains("국민")) { return "국민은행" }
        return s.isEmpty ? raw : s
    }
}

/// 한국 시각(KST) 기준 날짜 계산 — 서버 요약의 날짜·시각은 전부 KST다.
nonisolated enum KST {
    static let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Seoul") ?? .current
        return cal
    }()

    /// "2026-09-24T19:29:24+09:00" / "2026-09-25T00:00:01.836Z" 둘 다 읽는다
    static func parse(_ iso: String?) -> Date? {
        guard let iso, !iso.isEmpty else { return nil }
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return withFraction.date(from: iso) ?? ISO8601DateFormatter().date(from: iso)
    }

    /// 24시간 단위가 아니라 KST 날짜 기준(어젯밤 → 1)
    static func daysAgo(_ date: Date, now: Date = Date()) -> Int {
        let a = calendar.startOfDay(for: date), b = calendar.startOfDay(for: now)
        return calendar.dateComponents([.day], from: a, to: b).day ?? 0
    }

    /// "9/24 19:29"
    static func short(_ date: Date) -> String {
        let c = calendar.dateComponents([.month, .day, .hour, .minute], from: date)
        return String(format: "%d/%d %02d:%02d", c.month ?? 0, c.day ?? 0, c.hour ?? 0, c.minute ?? 0)
    }

    /// n8n 「스케줄」 노드가 뱅크샐러드 메일을 확인하는 시각(KST). 스케줄을 바꾸면 같이 바꾼다(preflight.html CHECK_HOURS_KST도).
    /// 앱의 "다음 확인"·정기 확인 지연 경고와 위젯 새로고침 시각이 이걸 쓴다.
    static let serverCheckHours = [9, 12, 15, 18, 21, 23]

    /// now 이후 첫 정기 확인 시각
    static func nextServerCheck(after now: Date = Date()) -> Date {
        let today = calendar.startOfDay(for: now)
        for dayOffset in 0...1 {
            guard let day = calendar.date(byAdding: .day, value: dayOffset, to: today) else { continue }
            for hour in serverCheckHours {
                if let time = calendar.date(byAdding: .hour, value: hour, to: day), time > now { return time }
            }
        }
        return now.addingTimeInterval(3600)
    }

    /// "2026-09" — 요약이 어느 달 것인지 비교할 때
    static func monthKey(_ date: Date = Date()) -> String {
        let c = calendar.dateComponents([.year, .month], from: date)
        return String(format: "%04d-%02d", c.year ?? 0, c.month ?? 0)
    }
}

nonisolated enum CategoryPalette {
    /// 자주 나오는 카테고리는 색을 고정해 서로 안 겹치게 한다 — 색이 8개뿐이라 해시만 쓰면 큰 카테고리끼리
    /// 같은 색이 나온다(2026-09-25 도넛에서 주거/공과금·쇼핑이 둘 다 빨강). 인덱스 = 팔레트 순서
    /// (0 파랑·1 주황·2 청록·3 호박·4 분홍·5 초록·6 보라·7 빨강). preflight.html 의 FIXED_CAT_COLORS 와 같게.
    static let fixed: [String: Int] = [
        "마트/장보기": 0, "식비": 1, "교육/학습": 2, "카페": 3,
        "통신": 4, "구독/디지털": 5, "주거/공과금": 6, "쇼핑": 7,
    ]

    /// 카테고리 이름을 색 인덱스(0~7)로. 같은 이름은 항상 같은 색이 나옵니다.
    static func index(for name: String) -> Int {
        if let pinned = fixed[name] { return pinned }
        var hash: UInt64 = 5381
        for byte in name.utf8 {
            hash = (hash &* 33) &+ UInt64(byte)
        }
        return Int(hash % 8)
    }
}
