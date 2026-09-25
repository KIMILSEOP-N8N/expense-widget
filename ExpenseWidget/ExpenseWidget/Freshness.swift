import SwiftUI

// MARK: - 데이터 신선도 (요약 카드 아래쪽) — 없앤 「카드사에서 지금 다시 가져오기」 버튼 대신
//
// preflight.html의 freshnessHtml()과 같은 규칙. 목업을 고치면 여기도 같이 고친다.

enum Freshness {
    /// n8n 「스케줄」 노드가 뱅크샐러드 메일을 확인하는 시각(KST) — 위젯과 같이 쓰려고 공용 KST.serverCheckHours에 둔다
    static var checkHoursKST: [Int] { KST.serverCheckHours }

    static func nextCheckLabel(now: Date = Date()) -> String {
        let c = KST.calendar.dateComponents([.hour, .minute], from: now)
        let minutes = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        if let next = checkHoursKST.first(where: { $0 * 60 > minutes }) { return "\(next):00" }
        return "내일 \(checkHoursKST[0]):00"
    }

    /// 지금 기준으로 가장 최근에 돌았어야 할 정기 확인 시각(오늘 9시 전이면 어제 마지막 회차)
    static func lastScheduledCheck(before now: Date = Date()) -> Date? {
        let today = KST.calendar.startOfDay(for: now)
        if let hit = checkHoursKST
            .compactMap({ KST.calendar.date(byAdding: .hour, value: $0, to: today) })
            .last(where: { $0 <= now }) {
            return hit
        }
        guard let yesterday = KST.calendar.date(byAdding: .day, value: -1, to: today),
              let lastHour = checkHoursKST.last else { return nil }
        return KST.calendar.date(byAdding: .hour, value: lastHour, to: yesterday)
    }

    /// 정기 확인 시각이 15분 넘게 지났는데 요약이 그보다 오래됐으면 그 회차 시각을 돌려준다.
    /// 서버는 회차마다 요약을 새로 계산하므로(updatedAt 갱신), 이게 걸리면 n8n이 멈췄거나
    /// Gmail·zip 단계에서 실패한 것 — 7일 뒤 ⚠까지 기다리지 않고 바로 알 수 있다.
    static func missedCheck(updatedAt: Date?, now: Date = Date()) -> Date? {
        guard let updatedAt, let last = lastScheduledCheck(before: now) else { return nil }
        guard now.timeIntervalSince(last) > 15 * 60 else { return nil }
        return updatedAt < last.addingTimeInterval(-60) ? last : nil
    }

    /// "2026-09-25 09:00" → "9/25 09:00"
    static func shortKst(_ text: String) -> String {
        let parts = text.split(separator: " ")
        guard parts.count == 2 else { return text }
        let ymd = parts[0].split(separator: "-")
        guard ymd.count == 3, let m = Int(ymd[1]), let d = Int(ymd[2]) else { return text }
        return "\(m)/\(d) \(parts[1])"
    }
}

struct FreshnessFooter: View {
    let summary: Summary
    /// 정기 확인이 반영되지 않은 회차(없으면 nil) — 이번 실행에서 서버를 제대로 불러왔을 때만 넘긴다
    var missedCheck: Date?

    private var exportDate: Date? { KST.parse(summary.exportedAt) }
    private var smsRows: Int { summary.sourceStatus?.first { $0.name == "문자" }?.rows ?? 0 }
    private var updated: String { Freshness.shortKst(summary.updatedAtKst) }

    private var exportLine: String {
        var line: String
        if let exportDate {
            let days = KST.daysAgo(exportDate)
            let when = days <= 0 ? "오늘" : (days == 1 ? "어제" : "\(days)일 전")
            line = "뱅크샐러드 내보내기 \(when)(\(KST.short(exportDate)))"
        } else {
            line = "뱅크샐러드 내보내기 기록 없음"
        }
        if smsRows > 0 { line += " · 문자로 추가된 결제 \(smsRows)건" }
        return line
    }

    private var warnings: [String] {
        var list: [String] = []
        if summary.stale == true {
            let lead = exportDate.map { "뱅크샐러드 내보내기가 \(KST.daysAgo($0))일 지났어요." } ?? "뱅크샐러드 내보내기 기록이 없어요."
            list.append("\(lead) 뱅크샐러드 앱에서 엑셀 내보내기를 하면 문자로 못 잡은 결제(페이 머니·포인트 등)까지 채워집니다. 위젯의 ⚠도 이 뜻입니다.")
        }
        if summary.hasSourceError == true {
            list.append("일부 데이터를 못 가져와 합계가 실제보다 적을 수 있어요.")
        }
        if let missedCheck {
            let hour = KST.calendar.component(.hour, from: missedCheck)
            list.append("예정된 \(hour)시 확인이 아직 반영되지 않았어요(마지막 갱신 \(updated)). 잠시 뒤에도 그대로면 n8n 서버를 확인해야 해요.")
        }
        // 매달 1일 0시~첫 계산 전: 서버는 정기 확인(9시)이나 결제 문자 때만 요약을 새로 만들어서, 그 전엔 지난달 요약이 보인다
        let shownMonth = String(summary.periodStart.prefix(7))
        let nowMonth = KST.monthKey()
        if shownMonth.count == 7, shownMonth < nowMonth, let month = Int(shownMonth.suffix(2)), let current = Int(nowMonth.suffix(2)) {
            list.append("지금 보이는 건 \(month)월 요약이에요. \(current)월 요약은 첫 결제 문자가 오거나 오늘 9시 정기 확인 때 새로 만들어져요.")
        }
        return list
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(warnings, id: \.self) { WarningBox(text: $0) }
            Divider().padding(.vertical, 2)
            HStack(spacing: 6) {
                LiveDot(ok: warnings.isEmpty)
                Text("\(updated) 갱신")
                Spacer()
                Text("다음 확인 \(Freshness.nextCheckLabel())")
            }
            .font(.system(size: 11, design: .monospaced))
            .foregroundStyle(.secondary)
            Text(exportLine)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("뱅크샐러드에서 내보내면 다음 확인 때 반영돼요 · 아래로 당기면 새로 불러옵니다")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
    }
}
