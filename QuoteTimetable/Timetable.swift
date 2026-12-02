import Foundation

struct Timetable: Codable, Equatable {
    var className: String
    var days: [[String]]
    var dailyMode: Bool
    static let weekdays = ["星期一", "星期二", "星期三", "星期四", "星期五", "星期六", "星期日"]
    static let original = Timetable(className: "初一13班", days: [
        ["地", "英", "生", "数", "体", "自", "语", "英阅", "班"],
        ["语", "信", "数", "数", "英", "复", "物", "活", "自"],
        ["语", "语", "数", "道", "物", "英", "历", "社团", "劳动"],
        ["英", "英", "体", "数", "语", "音", "地", "生", "自"],
        ["物", "历", "道", "数", "英", "体", "美", "语阅", "自"],
        Array(repeating: "", count: 9),
        Array(repeating: "", count: 9)
    ], dailyMode: false)
    var isValid: Bool {
        !className.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && className.count <= 12 &&
        days.count == 7 && days.allSatisfy { $0.count == 9 && $0.allSatisfy { $0.count <= 6 && !$0.contains("\n") } }
    }
    static func load() -> Timetable {
        if let data = UserDefaults.standard.data(forKey: "timetable.v14"),
           let value = try? JSONDecoder().decode(Self.self, from: data), value.isValid { return value }
        if let data = UserDefaults.standard.data(forKey: "timetable.v13"),
           var value = try? JSONDecoder().decode(Self.self, from: data), value.isValid {
            value.days[0].swapAt(2, 6)
            value.days[2][4] = "物"
            value.days[2][7] = "社团"
            value.days[2][8] = "劳动"
            return value
        }
        if let data = UserDefaults.standard.data(forKey: "timetable.v12"),
           var value = try? JSONDecoder().decode(Self.self, from: data), value.isValid {
            value.days[0][8] = "班"
            return value
        }
        if let data = UserDefaults.standard.data(forKey: "timetable.v11"),
           var value = try? JSONDecoder().decode(Self.self, from: data), value.isValid {
            value.days[0][8] = "班"
            return value
        }
        if let data = UserDefaults.standard.data(forKey: "timetable.v10"),
           var value = try? JSONDecoder().decode(Self.self, from: data), value.isValid {
            value.days[0][8] = "语文课"
            return value
        }
        if let data = UserDefaults.standard.data(forKey: "timetable.v9"),
           var value = try? JSONDecoder().decode(Self.self, from: data), value.isValid {
            value.days[0][8] = "班"
            return value
        }
        if let data = UserDefaults.standard.data(forKey: "timetable.v8"),
           var value = try? JSONDecoder().decode(Self.self, from: data), value.isValid {
            value.days[0][8] = "语文课"
            return value
        }
        if let data = UserDefaults.standard.data(forKey: "timetable.v7"),
           var value = try? JSONDecoder().decode(Self.self, from: data), value.isValid {
            value.days[0][8] = "生物课"
            return value
        }
        if let data = UserDefaults.standard.data(forKey: "timetable.v6"),
           var value = try? JSONDecoder().decode(Self.self, from: data), value.isValid {
            value.days[0][8] = "班"
            return value
        }
        if let data = UserDefaults.standard.data(forKey: "timetable.v5"),
           var value = try? JSONDecoder().decode(Self.self, from: data), value.isValid {
            value.days[0][8] = "班"
            return value
        }
        if let data = UserDefaults.standard.data(forKey: "timetable.v4"),
           var value = try? JSONDecoder().decode(Self.self, from: data), value.isValid {
            value.days[0][8] = "班"
            return value
        }
        if let data = UserDefaults.standard.data(forKey: "timetable.v3"),
           var value = try? JSONDecoder().decode(Self.self, from: data),
           value.days.count == 7, value.days.allSatisfy({ $0.count == 10 }) {
            value.days = value.days.map { Array($0.prefix(9)) }
            return value
        }
        if let data = UserDefaults.standard.data(forKey: "timetable.v1"),
           let value = try? JSONDecoder().decode(Self.self, from: data),
           value.days.count == 7, value.days.allSatisfy({ $0.count == 9 }) {
            return value
        }
        return .original
    }
    func save() {
        if isValid, let data = try? JSONEncoder().encode(self) { UserDefaults.standard.set(data, forKey: "timetable.v14") }
    }
}

extension Data {
    mutating func appendLE(_ value: UInt32) {
        append(contentsOf: (0..<4).map { UInt8(truncatingIfNeeded: value >> ($0 * 8)) })
    }
    func uint32LE(at offset: Int) -> UInt32 {
        (0..<4).reduce(0) { $0 | UInt32(self[offset + $1]) << ($1 * 8) }
    }
    var crc32: UInt32 {
        var crc: UInt32 = 0xffff_ffff
        for byte in self {
            crc ^= UInt32(byte)
            for _ in 0..<8 { crc = (crc >> 1) ^ ((crc & 1) == 1 ? 0xedb8_8320 : 0) }
        }
        return crc ^ 0xffff_ffff
    }
}

enum TransferPacket {
    static let service = "31CE0110-D0A0-72A9-9A47-6F22A4B18F55"
    static let control = "31CE0111-D0A0-72A9-9A47-6F22A4B18F55"
    static let stream = "31CE0112-D0A0-72A9-9A47-6F22A4B18F55"
    static func package(_ timetable: Timetable, periods: [ClassPeriod], frames: [Data],
                        sleepModeEnabled: Bool = true, wifiSSID: String = "", wifiPassword: String = "",
                        latitude: Double = 31.2304, longitude: Double = 121.4737,
                        now: Date = Date(), zone: Int = 28800) throws -> Data {
        guard timetable.isValid, frames.count == 12, frames.allSatisfy({ $0.count == 5624 }),
              periods.count == 9,
              (-43200...50400).contains(zone),
              (1577836800...4102444800).contains(now.timeIntervalSince1970) else { throw PacketError.invalid }
        let encoder = JSONEncoder(); encoder.outputFormatting = .sortedKeys
        let json = try encoder.encode(timetable)
        guard json.count <= 4096 else { throw PacketError.invalid }
        var data = Data("Q0TT".utf8)
        data.append(contentsOf: [5, 0, timetable.dailyMode ? 1 : 0, sleepModeEnabled ? 0 : 1])
        data.appendLE(UInt32(now.timeIntervalSince1970))
        data.appendLE(UInt32(bitPattern: Int32(zone)))
        data.appendLE(UInt32(json.count)); data.append(json)
        appendFixed(wifiSSID, bytes: 33, to: &data)
        appendFixed(wifiPassword, bytes: 65, to: &data)
        data.appendLE(UInt32(bitPattern: Int32((latitude * 1_000_000).rounded())))
        data.appendLE(UInt32(bitPattern: Int32((longitude * 1_000_000).rounded())))
        for period in periods {
            data.append(UInt8(truncatingIfNeeded: period.startMinutes))
            data.append(UInt8(truncatingIfNeeded: period.startMinutes >> 8))
        }
        for frame in frames { data.append(frame) }
        for day in 0..<7 {
            for period in 0..<9 {
                data.append(ScreenRenderer.reminderCourse(timetable.days[day][period]))
            }
        }
        for day in 0..<7 {
            for period in 0..<9 {
                data.append(courseIcon(timetable.days[day][period]))
            }
        }
        for minute in stride(from: 3, through: 1, by: -1) {
            data.append(ScreenRenderer.reminderSuffix(minutes: minute))
        }
        return data
    }
    private static func appendFixed(_ value: String, bytes: Int, to data: inout Data) {
        let encoded = Data(value.utf8.prefix(bytes - 1))
        data.append(encoded)
        data.append(Data(repeating: 0, count: bytes - encoded.count))
    }
    private static func courseIcon(_ raw: String) -> UInt8 {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.contains("地") { return 1 }
        if name.contains("生") { return 2 }
        if name.contains("数") { return 3 }
        if name.contains("语") || name.contains("阅") { return 4 }
        if name.contains("英") { return 5 }
        if name.contains("体") || name.contains("跑") { return 6 }
        if name.contains("物") { return 7 }
        if name.contains("历") { return 8 }
        if name.contains("道") || name.contains("政") { return 9 }
        if name.contains("美") { return 10 }
        if name.contains("音") { return 11 }
        if name.contains("信") || name.contains("计") { return 12 }
        if name.contains("自") || name.contains("复") { return 13 }
        return 0
    }
    static func begin(_ data: Data) -> Data {
        var command = Data([1]); command.appendLE(UInt32(data.count)); command.appendLE(data.crc32); return command
    }
    enum PacketError: LocalizedError {
        case invalid
        var errorDescription: String? { "请检查班级名称和课程：班名最多 12 字，每节课程最多 6 字。" }
    }
}
