import Foundation

extension CalendarDay {
    /// 介面與日期選擇器一律使用西曆，不隨裝置曆法設定改變。
    static let gregorian: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "zh_Hant_TW")
        calendar.timeZone = .autoupdatingCurrent
        return calendar
    }()

    /// 農曆表涵蓋範圍內的月份與日期。
    static let supportedMonths = (1901 * 12)..<(2101 * 12)
    static let supportedDays =
        CalendarDay(year: 1901, month: 1, day: 1).dayNumber..<CalendarDay(year: 2101, month: 1, day: 1).dayNumber

    init(date: Date) {
        let c = Self.gregorian.dateComponents([.year, .month, .day], from: date)
        self.init(year: c.year!, month: c.month!, day: c.day!)
    }

    /// 裝置時區當天的時刻；預設取正午，避開夏令時間切換造成的缺口。
    func date(minutes: Int = 12 * 60) -> Date {
        Self.gregorian.date(from: DateComponents(
            year: year, month: month, day: day, hour: minutes / 60, minute: minutes % 60
        ))!
    }

    var isSupported: Bool { Self.supportedDays.contains(dayNumber) }

    /// 所屬週的星期日。
    var weekStart: CalendarDay { adding(days: -weekday) }
    /// 週序號；同一週（週日起始）的日期相同。1970-01-01 為星期四。
    var weekID: Int { (weekStart.dayNumber - 3) / 7 }
    static func firstDay(ofWeekID id: Int) -> CalendarDay { CalendarDay(dayNumber: id * 7 + 3) }

    /// 加減月份；目標月沒有該日時取月底。
    func adding(months: Int) -> CalendarDay {
        let first = Self.firstDay(ofMonthID: monthID + months)
        let length = Self.firstDay(ofMonthID: monthID + months + 1).dayNumber - first.dayNumber
        return CalendarDay(year: first.year, month: first.month, day: min(day, length))
    }

    /// 例：12月29日（週二）
    var shortText: String { "\(month)月\(day)日（週\(weekdayName)）" }

    func relativeText(to today: CalendarDay) -> String {
        switch dayNumber - today.dayNumber {
        case 0: return "今天"
        case 1: return "明天"
        case -1: return "昨天"
        case let n where n > 1: return "還有 \(n) 天"
        case let n: return "已過 \(-n) 天"
        }
    }
}

/// 儲存為 "YYYY-MM-DD"。
extension CalendarDay: Codable {
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let parts = try container.decode(String.self).split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (1...12).contains(parts[1]), (1...31).contains(parts[2]) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "日期格式需為 YYYY-MM-DD")
        }
        self.init(year: parts[0], month: parts[1], day: parts[2])
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(String(format: "%04d-%02d-%02d", year, month, day))
    }
}

enum ClockTime {
    /// 自午夜起的分鐘數 → "HH:MM"
    static func text(_ minutes: Int) -> String {
        String(format: "%02d:%02d", minutes / 60, minutes % 60)
    }

    static func minutes(of date: Date) -> Int {
        let c = CalendarDay.gregorian.dateComponents([.hour, .minute], from: date)
        return c.hour! * 60 + c.minute!
    }
}
