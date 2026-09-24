import Foundation

enum Won {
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

enum CategoryPalette {
    /// 카테고리 이름을 색 인덱스(0~7)로. 같은 이름은 항상 같은 색이 나옵니다.
    static func index(for name: String) -> Int {
        var hash: UInt64 = 5381
        for byte in name.utf8 {
            hash = (hash &* 33) &+ UInt64(byte)
        }
        return Int(hash % 8)
    }
}
