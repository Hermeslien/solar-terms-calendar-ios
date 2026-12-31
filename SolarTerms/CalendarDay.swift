import Foundation

/// 西曆日期（年／月／日），以整數日序運算。
/// 刻意不依賴裝置的 `Calendar.current`：台灣使用者可能把系統曆法設成民國曆或佛曆，
/// 時區與夏令時間也不應影響日期加減。
struct CalendarDay: Hashable, Comparable, Identifiable {
    let year: Int
    let month: Int
    let day: Int

    init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// 自 1970-01-01 起的天數。
    init(dayNumber: Int) {
        let z = dayNumber + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let doe = z - era * 146_097
        let yoe = (doe - doe / 1_460 + doe / 36_524 - doe / 146_096) / 365
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        day = doy - (153 * mp + 2) / 5 + 1
        month = mp < 10 ? mp + 3 : mp - 9
        year = yoe + era * 400 + (month <= 2 ? 1 : 0)
    }

    /// 裝置所在時區的今天。
    static var today: CalendarDay {
        let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: Date())
        return CalendarDay(year: c.year!, month: c.month!, day: c.day!)
    }

    var id: Int { dayNumber }

    var dayNumber: Int {
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let doy = (153 * (month > 2 ? month - 3 : month + 9) + 2) / 5 + day - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146_097 + doe - 719_468
    }

    /// 0 = 星期日 … 6 = 星期六
    var weekday: Int { ((dayNumber + 4) % 7 + 7) % 7 }
    var isWeekend: Bool { weekday == 0 || weekday == 6 }
    var weekdayName: String { Self.weekdayNames[weekday] }

    var monthID: Int { year * 12 + month - 1 }

    func adding(days: Int) -> CalendarDay { CalendarDay(dayNumber: dayNumber + days) }

    static func < (a: CalendarDay, b: CalendarDay) -> Bool { a.dayNumber < b.dayNumber }

    static let weekdayNames = ["日", "一", "二", "三", "四", "五", "六"]

    static func firstDay(ofMonthID id: Int) -> CalendarDay {
        CalendarDay(year: id / 12, month: id % 12 + 1, day: 1)
    }

    /// 該月月檢視的各週（週日起始，含前後月補滿的日期）。
    static func weeks(ofMonthID id: Int) -> [[CalendarDay]] {
        let first = firstDay(ofMonthID: id)
        let length = firstDay(ofMonthID: id + 1).dayNumber - first.dayNumber
        let rows = (first.weekday + length + 6) / 7
        let start = first.adding(days: -first.weekday)
        return (0..<rows).map { w in (0..<7).map { start.adding(days: w * 7 + $0) } }
    }
}
