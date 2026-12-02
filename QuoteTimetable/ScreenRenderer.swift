import Foundation
import CoreGraphics
import CoreText

struct ScreenFrame {
    let image: CGImage
    let bytes: Data
}

enum ScreenRenderer {
    static let width = 296, height = 152
    static let reminderCourseWidth = 112, reminderCourseHeight = 32
    static let reminderSuffixWidth = 96, reminderSuffixHeight = 32

    static func reminderCourse(_ course: String) -> Data {
        let names = ["地": "地理课", "英": "英语课", "语": "语文课", "数": "数学课",
                     "体": "体育课", "生": "生物课", "信": "信息课", "物": "物理课",
                     "道": "道法课", "历": "历史课", "音": "音乐课", "美": "美术课",
                     "自": "自习", "复": "复习", "班": "班会", "活": "活动课",
                     "英阅": "英语阅读", "语阅": "语文阅读", "社团": "社团课", "劳动": "劳动课"]
        let trimmed = course.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return Data(repeating: 0xff, count: reminderCourseWidth / 8 * reminderCourseHeight)
        }
        let title = names[trimmed] ?? (trimmed.hasSuffix("课") ? trimmed : trimmed + "课")
        return textStrip(title, width: reminderCourseWidth, height: reminderCourseHeight, size: 25)
    }

    static func reminderSuffix(minutes: Int) -> Data {
        textStrip("\(minutes) 分上课", width: reminderSuffixWidth, height: reminderSuffixHeight, size: 21)
    }

    static func nameplateStatus(_ value: String) -> Data {
        textStrip(value, width: reminderCourseWidth, height: reminderCourseHeight, size: 25)
    }

    static func nameplateCountdownSuffix(_ value: String) -> Data {
        textStrip(value, width: 72, height: 24, size: 17)
    }

    static func nameplateBreakPrefix(_ value: String) -> Data {
        textStrip(value, width: 40, height: 16, size: 14)
    }

    private static func textStrip(_ value: String, width: Int, height: Int, size: CGFloat) -> Data {
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                                bitmapInfo: CGImageAlphaInfo.none.rawValue)!
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.translateBy(x: 0, y: CGFloat(height)); context.scaleBy(x: 1, y: -1)
        var fontSize = size
        func makeLine(_ fontSize: CGFloat) -> CTLine {
            let font = CTFontCreateWithName("PingFangSC-Semibold" as CFString, fontSize, nil)
            return CTLineCreateWithAttributedString(NSAttributedString(string: value, attributes: [
                NSAttributedString.Key(kCTFontAttributeName as String): font,
                NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 0, alpha: 1)
            ]))
        }
        var line = makeLine(fontSize)
        while CTLineGetTypographicBounds(line, nil, nil, nil) > CGFloat(width - 2), fontSize > 8 {
            fontSize -= 0.5; line = makeLine(fontSize)
        }
        var ascent: CGFloat = 0, descent: CGFloat = 0
        let length = CTLineGetTypographicBounds(line, &ascent, &descent, nil)
        context.saveGState()
        context.translateBy(x: (CGFloat(width) - CGFloat(length)) / 2,
                            y: (CGFloat(height) + ascent - descent) / 2)
        context.scaleBy(x: 1, y: -1)
        context.textMatrix = .identity
        context.textPosition = .zero
        CTLineDraw(line, context)
        context.restoreGState()
        let pixels = context.data!.assumingMemoryBound(to: UInt8.self)
        var bits = Data(repeating: 0xff, count: width / 8 * height)
        for y in 0..<height { for x in 0..<width where pixels[y * width + x] < 150 {
            bits[y * (width / 8) + x / 8] &= ~(UInt8(1) << (7 - x % 8))
        }}
        return bits
    }
    static func render(_ schedule: Timetable, day: Int? = nil, todos: [String] = []) -> ScreenFrame {
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                                bitmapInfo: CGImageAlphaInfo.none.rawValue)!
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.translateBy(x: 0, y: CGFloat(height)); context.scaleBy(x: 1, y: -1)
        context.setShouldAntialias(false)
        func box(_ r: CGRect, black: Bool) {
            context.setFillColor(gray: black ? 0 : 1, alpha: 1); context.fill(r)
        }
        func text(_ value: String, _ rect: CGRect, size: CGFloat = 13, white: Bool = false) {
            var fontSize = size
            func line(_ size: CGFloat) -> CTLine {
                let font = CTFontCreateWithName("PingFangSC-Medium" as CFString, size, nil)
                let attributes: [NSAttributedString.Key: Any] = [
                    NSAttributedString.Key(kCTFontAttributeName as String): font,
                    NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: white ? 1 : 0, alpha: 1)
                ]
                return CTLineCreateWithAttributedString(NSAttributedString(string: value, attributes: attributes))
            }
            var content = line(fontSize)
            while CTLineGetTypographicBounds(content, nil, nil, nil) > rect.width - 2 && fontSize > 6 {
                fontSize -= 0.5; content = line(fontSize)
            }
            var ascent: CGFloat = 0, descent: CGFloat = 0
            let length = CTLineGetTypographicBounds(content, &ascent, &descent, nil)
            context.saveGState()
            context.clip(to: rect)
            context.translateBy(x: rect.midX - CGFloat(length) / 2, y: rect.midY + (ascent - descent) / 2)
            context.scaleBy(x: 1, y: -1); context.textMatrix = .identity; context.textPosition = .zero
            CTLineDraw(content, context); context.restoreGState()
        }
        if let day {
            context.setStrokeColor(gray: 0, alpha: 1)
            context.setLineWidth(1)
            context.stroke(CGRect(x: 4, y: 4, width: 288, height: 144))
            box(CGRect(x: 148, y: 4, width: 1, height: 144), black: true)
            box(CGRect(x: 4, y: 64, width: 288, height: 1), black: true)
            text("天气", CGRect(x: 12, y: 9, width: 42, height: 16), size: 12)
            text("电量", CGRect(x: 158, y: 9, width: 42, height: 16), size: 12)
            text("课程", CGRect(x: 12, y: 71, width: 42, height: 16), size: 12)
            text("待办", CGRect(x: 158, y: 71, width: 42, height: 16), size: 12)
            text(Timetable.weekdays[day], CGRect(x: 93, y: 9, width: 45, height: 16), size: 9)
            for (index, item) in todos.prefix(3).enumerated() where !item.isEmpty {
                text("□ " + item, CGRect(x: 157, y: 91 + index * 17, width: 130, height: 16), size: 10)
            }
        } else {
            text(schedule.className, CGRect(x: 8, y: 4, width: 176, height: 22), size: 18)
            text("每周课表", CGRect(x: 200, y: 5, width: 88, height: 20), size: 12)
            let left = 4, top = 29, indexWidth = 22, cellWidth = 53, rowHeight = 12
            box(CGRect(x: left, y: top, width: 287, height: rowHeight), black: true)
            text("节", CGRect(x: left, y: top, width: indexWidth, height: rowHeight), size: 10, white: true)
            for column in 0..<5 {
                text(["一", "二", "三", "四", "五"][column], CGRect(x: left + indexWidth + column * cellWidth, y: top, width: cellWidth, height: rowHeight), size: 12, white: true)
            }
            for row in 0..<9 {
                let y = top + (row + 1) * rowHeight
                text(String(row + 1), CGRect(x: left, y: y, width: indexWidth, height: rowHeight), size: 11)
                for column in 0..<5 {
                    let value = schedule.days[column][row]
                    let x = left + indexWidth + column * cellWidth
                    text(value, CGRect(x: x + 1, y: y, width: cellWidth - 2, height: rowHeight), size: 11)
                }
                box(CGRect(x: left, y: y + rowHeight - 1, width: 287, height: 1), black: true)
            }
            for column in 0...5 {
                box(CGRect(x: left + indexWidth + column * cellWidth, y: top + rowHeight, width: 1, height: rowHeight * 9), black: true)
            }
        }
        // Threshold antialiased glyph edges once; the device receives exact native pixels.
        let pixels = context.data!.assumingMemoryBound(to: UInt8.self)
        var bits = Data(repeating: 0xff, count: width / 8 * height)
        for y in 0..<height {
            for x in 0..<width {
                let white = pixels[y * width + x] >= 150
                pixels[y * width + x] = white ? 255 : 0
                if !white { bits[y * (width / 8) + x / 8] &= ~(UInt8(1) << (7 - x % 8)) }
            }
        }
        return ScreenFrame(image: context.makeImage()!, bytes: bits)
    }
    static func frames(_ schedule: Timetable, todos: [String] = [], breakImageData: Data? = nil) -> [Data] {
        [render(schedule, todos: todos).bytes] + (0..<7).map { render(schedule, day: $0, todos: todos).bytes } +
        [BreakScreen.nameplate(imageData: breakImageData),
         statusFrame("早读", detail: "07:00 - 07:50"),
         statusFrame("睡眠状态", detail: "20:25 - 06:00"),
         statusFrame("升旗仪式", detail: "星期一 07:00 - 07:50")]
    }

    private static func statusFrame(_ title: String, detail: String) -> Data {
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                                bitmapInfo: CGImageAlphaInfo.none.rawValue)!
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.setStrokeColor(gray: 0, alpha: 1)
        context.setLineWidth(2)
        context.stroke(CGRect(x: 5, y: 5, width: 286, height: 142))
        context.translateBy(x: 0, y: CGFloat(height)); context.scaleBy(x: 1, y: -1)
        func draw(_ value: String, y: CGFloat, size: CGFloat) {
            let font = CTFontCreateWithName("PingFangSC-Semibold" as CFString, size, nil)
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: value, attributes: [
                NSAttributedString.Key(kCTFontAttributeName as String): font,
                NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 0, alpha: 1)
            ]))
            var ascent: CGFloat = 0, descent: CGFloat = 0
            let length = CTLineGetTypographicBounds(line, &ascent, &descent, nil)
            context.saveGState()
            context.translateBy(x: (CGFloat(width) - CGFloat(length)) / 2, y: y + (ascent - descent) / 2)
            context.scaleBy(x: 1, y: -1); context.textMatrix = .identity; context.textPosition = .zero
            CTLineDraw(line, context); context.restoreGState()
        }
        draw(title, y: 62, size: 34)
        draw(detail, y: 105, size: 17)
        let pixels = context.data!.assumingMemoryBound(to: UInt8.self)
        var bits = Data(repeating: 0xff, count: width / 8 * height)
        for y in 0..<height { for x in 0..<width where pixels[y * width + x] < 150 {
            bits[y * (width / 8) + x / 8] &= ~(UInt8(1) << (7 - x % 8))
        }}
        return bits
    }
}
