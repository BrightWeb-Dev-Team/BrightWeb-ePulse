import Foundation
import UserNotifications

enum NotificationScheduler {
    private static let prefix = "quote-timetable."

    static func requestPermission() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) == true
        case .denied:
            return false
        @unknown default:
            return false
        }
    }

    static func clearAll() {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { requests in
            let ids = requests.map(\.identifier).filter { $0.hasPrefix(prefix) }
            center.removePendingNotificationRequests(withIdentifiers: ids)
            center.removeDeliveredNotifications(withIdentifiers: ids)
        }
    }

    static func schedule(timetable: Timetable, periods: [ClassPeriod]) async {
        clearAll()
        let center = UNUserNotificationCenter.current()
        for day in 0..<min(7, timetable.days.count) {
            let appleWeekday = day == 6 ? 1 : day + 2
            for period in 0..<min(periods.count, timetable.days[day].count) {
                let course = timetable.days[day][period].trimmingCharacters(in: .whitespacesAndNewlines)
                guard !course.isEmpty else { continue }

                let start = periods[period].startMinutes
                await add(center: center,
                          id: "\(prefix)before.\(day).\(period)",
                          title: "3 分钟后上课",
                          body: "第 \(period + 1) 节：\(course)",
                          weekday: appleWeekday,
                          minutes: start - 3)

                await add(center: center,
                          id: "\(prefix)end.\(day).\(period)",
                          title: "下课了",
                          body: endMessage(course: course, period: period, periods: periods),
                          weekday: appleWeekday,
                          minutes: start + 40)
            }
        }
    }

    private static func endMessage(course: String, period: Int, periods: [ClassPeriod]) -> String {
        guard periods.indices.contains(period + 1) else { return "\(course) 已结束。" }
        let breakMinutes = periods[period + 1].startMinutes - periods[period].endMinutes
        guard (1...30).contains(breakMinutes) else { return "\(course) 已结束。" }
        return "\(course) 已结束，课间休息 \(breakMinutes) 分钟。"
    }

    private static func add(center: UNUserNotificationCenter, id: String,
                            title: String, body: String, weekday: Int, minutes: Int) async {
        let normalized = (minutes % 1440 + 1440) % 1440
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        var components = DateComponents()
        components.weekday = weekday
        components.hour = normalized / 60
        components.minute = normalized % 60
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}
