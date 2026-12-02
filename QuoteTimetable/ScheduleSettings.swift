import Foundation
import Combine

struct ClassPeriod: Codable, Equatable, Identifiable {
    var number: Int
    var startMinutes: Int
    var id: Int { number }

    var endMinutes: Int { startMinutes + 40 }

    var startDate: Date {
        Calendar.current.date(from: DateComponents(hour: startMinutes / 60,
                                                   minute: startMinutes % 60)) ?? Date()
    }

    var timeText: String {
        "\(Self.format(startMinutes)) - \(Self.format(endMinutes))"
    }

    static func format(_ minutes: Int) -> String {
        String(format: "%02d:%02d", (minutes / 60) % 24, minutes % 60)
    }
}

@MainActor
final class ScheduleSettingsStore: ObservableObject {
    @Published var timetable: Timetable { didSet { save() } }
    @Published var periods: [ClassPeriod] { didSet { save() } }
    @Published var notificationsEnabled: Bool { didSet { save() } }
    @Published var sleepModeEnabled: Bool { didSet { save() } }
    @Published var breakImageData: Data? { didSet { save() } }
    @Published var todos: [String] { didSet { save() } }
    @Published var wifiSSID: String { didSet { save() } }
    @Published var wifiPassword: String { didSet { save() } }
    @Published var weatherLatitude: Double { didSet { save() } }
    @Published var weatherLongitude: Double { didSet { save() } }
    @Published private(set) var notificationPermissionDenied = false
    @Published var status = ""

    private let defaults = UserDefaults.standard

    init() {
        var loadedTimetable = Timetable.load()
        loadedTimetable.days[5] = Array(repeating: "", count: 9)
        loadedTimetable.days[6] = Array(repeating: "", count: 9)
        loadedTimetable.save()
        timetable = loadedTimetable
        if let data = defaults.data(forKey: "class-periods.v25"),
           let saved = try? JSONDecoder().decode([ClassPeriod].self, from: data),
           saved.count == 9 {
            periods = saved
        } else if let data = defaults.data(forKey: "class-periods.v24"),
                  var saved = try? JSONDecoder().decode([ClassPeriod].self, from: data),
                  saved.count == 9 {
            saved[7].startMinutes += 5
            saved[8].startMinutes += 5
            periods = saved
        } else if let data = defaults.data(forKey: "class-periods.v23"),
                  var saved = try? JSONDecoder().decode([ClassPeriod].self, from: data),
                  saved.count == 9 {
            saved[3].startMinutes = 650
            periods = saved
        } else if let data = defaults.data(forKey: "class-periods.v22"),
                  var saved = try? JSONDecoder().decode([ClassPeriod].self, from: data),
                  saved.count == 9 {
            saved[2].startMinutes = 580
            periods = saved
        } else if let data = defaults.data(forKey: "class-periods.v21"),
                  var saved = try? JSONDecoder().decode([ClassPeriod].self, from: data),
                  saved.count == 9 {
            saved[2].startMinutes = 580
            saved[3].startMinutes = 630
            periods = saved
        } else if let data = defaults.data(forKey: "class-periods.v20"),
                  var saved = try? JSONDecoder().decode([ClassPeriod].self, from: data),
                  saved.count == 9 {
            saved[2].startMinutes = 580
            periods = saved
        } else if let data = defaults.data(forKey: "class-periods.v19"),
                  var saved = try? JSONDecoder().decode([ClassPeriod].self, from: data),
                  saved.count == 9 {
            saved[2].startMinutes = 580
            saved[3].startMinutes = 630
            periods = saved
        } else if defaults.data(forKey: "class-periods.v17") != nil {
            // Migrate existing installs to the corrected formal timetable once.
            periods = Self.defaultPeriods
        } else if let data = defaults.data(forKey: "class-periods.v16"),
                  var saved = try? JSONDecoder().decode([ClassPeriod].self, from: data),
                  saved.count == 9 {
            saved[8].startMinutes = 995
            periods = saved
        } else if let data = defaults.data(forKey: "class-periods.v15"),
                  var saved = try? JSONDecoder().decode([ClassPeriod].self, from: data),
                  saved.count == 9 {
            saved[8].startMinutes = 1115
            periods = saved
        } else if let data = defaults.data(forKey: "class-periods.v14"),
                  var saved = try? JSONDecoder().decode([ClassPeriod].self, from: data),
                  saved.count == 9 {
            let starts = [480, 530, 580, 650, 700, 840, 890, 940, 995]
            for index in saved.indices { saved[index].startMinutes = starts[index] }
            periods = saved
        } else if let data = defaults.data(forKey: "class-periods.v13"),
                  var saved = try? JSONDecoder().decode([ClassPeriod].self, from: data),
                  saved.count == 9 {
            saved[8].startMinutes = 990
            periods = saved
        } else if let data = defaults.data(forKey: "class-periods.v12"),
                  var saved = try? JSONDecoder().decode([ClassPeriod].self, from: data),
                  saved.count == 9 {
            saved[8].startMinutes = 1094
            periods = saved
        } else if let data = defaults.data(forKey: "class-periods.v11"),
                  var saved = try? JSONDecoder().decode([ClassPeriod].self, from: data),
                  saved.count == 9 {
            saved[8].startMinutes = 1094
            periods = saved
        } else if let data = defaults.data(forKey: "class-periods.v10"),
                  var saved = try? JSONDecoder().decode([ClassPeriod].self, from: data),
                  saved.count == 9 {
            saved[8].startMinutes = 1094
            periods = saved
        } else if let data = defaults.data(forKey: "class-periods.v9"),
                  var saved = try? JSONDecoder().decode([ClassPeriod].self, from: data),
                  saved.count == 9 {
            saved[8].startMinutes = 1091
            periods = saved
        } else if let data = defaults.data(forKey: "class-periods.v8"),
                  var saved = try? JSONDecoder().decode([ClassPeriod].self, from: data),
                  saved.count == 9 {
            saved[8].startMinutes = 990
            periods = saved
        } else if let data = defaults.data(forKey: "class-periods.v6"),
                  var saved = try? JSONDecoder().decode([ClassPeriod].self, from: data),
                  saved.count == 9 {
            saved[8].startMinutes = 370
            periods = saved
        } else if let data = defaults.data(forKey: "class-periods.v4"),
                  let saved = try? JSONDecoder().decode([ClassPeriod].self, from: data),
                  saved.count == 10 {
            periods = Array(saved.prefix(9))
        } else {
            periods = Self.defaultPeriods
        }
        notificationsEnabled = defaults.bool(forKey: "class-notifications.enabled")
        sleepModeEnabled = defaults.object(forKey: "sleep-mode.enabled") as? Bool ?? true
        breakImageData = defaults.data(forKey: "break-image.v1")
        todos = defaults.stringArray(forKey: "todos.v1") ?? ["", "", ""]
        wifiSSID = defaults.string(forKey: "weather.wifi-ssid") ?? ""
        wifiPassword = defaults.string(forKey: "weather.wifi-password") ?? ""
        weatherLatitude = defaults.object(forKey: "weather.latitude") as? Double ?? 31.2304
        weatherLongitude = defaults.object(forKey: "weather.longitude") as? Double ?? 121.4737
    }

    static let defaultPeriods: [ClassPeriod] = {
        // 第三、四节之间预留 30 分钟跑操；下午第二、三节之间课间 15 分钟。
        let starts = [480, 530, 580, 650, 700, 840, 890, 945, 1000]
        return starts.enumerated().map { ClassPeriod(number: $0.offset + 1, startMinutes: $0.element) }
    }()

    func setStart(_ date: Date, period index: Int) {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        guard periods.indices.contains(index), let hour = parts.hour, let minute = parts.minute else { return }
        periods[index].startMinutes = hour * 60 + minute
    }

    func applyFortyTenSequence(from index: Int = 0) {
        guard periods.indices.contains(index) else { return }
        for next in (index + 1)..<periods.count {
            periods[next].startMinutes = periods[next - 1].startMinutes + 50
        }
    }

    func updateNotifications() async {
        if notificationsEnabled {
            let granted = await NotificationScheduler.requestPermission()
            guard granted else {
                notificationsEnabled = false
                notificationPermissionDenied = true
                status = "通知权限未开启，请到系统设置中允许通知。"
                return
            }
            notificationPermissionDenied = false
            await NotificationScheduler.schedule(timetable: timetable, periods: periods)
            status = "已更新课前和下课提醒。"
        } else {
            NotificationScheduler.clearAll()
            notificationPermissionDenied = false
            status = "课程提醒已关闭。"
        }
    }

    func setNotificationsEnabled(_ enabled: Bool) {
        notificationsEnabled = enabled
        Task { await updateNotifications() }
    }

    func setBreakImage(_ data: Data?) {
        breakImageData = data.flatMap(BreakScreen.normalizedImageData)
    }

    private func save() {
        timetable.save()
        if let data = try? JSONEncoder().encode(periods) {
            defaults.set(data, forKey: "class-periods.v25")
        }
        defaults.set(notificationsEnabled, forKey: "class-notifications.enabled")
        defaults.set(sleepModeEnabled, forKey: "sleep-mode.enabled")
        if let breakImageData { defaults.set(breakImageData, forKey: "break-image.v1") }
        else { defaults.removeObject(forKey: "break-image.v1") }
        defaults.set(todos, forKey: "todos.v1")
        defaults.set(wifiSSID, forKey: "weather.wifi-ssid")
        defaults.set(wifiPassword, forKey: "weather.wifi-password")
        defaults.set(weatherLatitude, forKey: "weather.latitude")
        defaults.set(weatherLongitude, forKey: "weather.longitude")
    }
}
