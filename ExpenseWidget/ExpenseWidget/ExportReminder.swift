import Foundation
import UserNotifications

/// 뱅크샐러드 내보내기 알림. 내보낸 지 6일째 저녁 8시(KST)에 한 번 알린다 — 7일이 넘으면 위젯에 ⚠가 뜨고,
/// 문자로 못 잡는 결제(페이 머니·포인트 등)가 빠진 채로 남기 때문이다.
/// 앱이 요약을 받을 때마다 다시 예약한다(내보내기를 새로 하면 알림 날짜도 뒤로 밀린다).
enum ExportReminder {
    private static let requestID = "banksalad-export-reminder"
    private static let enabledKey = "exportReminderEnabled"

    /// 켜짐이 기본값. 설정 화면에서 끌 수 있다(실행 인자 `-exportReminderEnabled NO`로도 끌 수 있음 — 시뮬레이터 확인용).
    static var isEnabled: Bool {
        get {
            let defaults = UserDefaults.standard
            return defaults.object(forKey: enabledKey) == nil ? true : defaults.bool(forKey: enabledKey)
        }
        set { UserDefaults.standard.set(newValue, forKey: enabledKey) }
    }

    /// 아이폰 설정에서 이 앱의 알림을 꺼 둔 상태인지(설정 화면 안내용)
    static func isBlocked() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied
    }

    static func reschedule(exportedAt: Date?, now: Date = Date()) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [requestID])
        guard isEnabled, let exportedAt else { return }

        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .notDetermined:
            guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
        case .authorized, .provisional, .ephemeral:
            break
        default:
            return
        }

        let cal = KST.calendar
        let exportDay = cal.startOfDay(for: exportedAt)
        guard var fire = cal.date(byAdding: DateComponents(day: 6, hour: 20), to: exportDay) else { return }
        if fire <= now {
            // 이미 지났으면(내보낸 지 오래됨) 오늘 저녁 8시, 그것도 지났으면 내일 저녁 8시
            let todayEvening = cal.date(byAdding: .hour, value: 20, to: cal.startOfDay(for: now)) ?? now
            fire = todayEvening > now ? todayEvening : (cal.date(byAdding: .day, value: 1, to: todayEvening) ?? todayEvening)
        }

        let content = UNMutableNotificationContent()
        content.title = "뱅크샐러드 내보내기 할 때예요"
        content.body = "마지막 내보내기가 \(KST.daysAgo(exportedAt, now: fire))일 전이에요. 엑셀 내보내기를 하면 문자로 못 잡은 결제까지 채워져요."
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(60, fire.timeIntervalSince(now)), repeats: false)
        try? await center.add(UNNotificationRequest(identifier: requestID, content: content, trigger: trigger))
    }
}
