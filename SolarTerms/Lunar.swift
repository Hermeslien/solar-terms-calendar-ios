import Foundation

// 農曆、節氣與台灣節日。
// 農曆由內建表（1900–2100）換算，
// 節氣由太陽視黃經每 15° 的交點（台灣時間）推算。

struct DayInfo {
    /// 例：冬月、正月、閏六月
    let lunarMonth: String
    /// 1–30
    let lunarDay: Int
    /// 例：初一、十五、廿一
    let lunarDayName: String
    /// 當日節氣，例：冬至
    let term: String?
    /// 當日節日全名
    let festivals: [String]
    /// 國定假日（紅字）
    let isHoliday: Bool

    var lunarFull: String { lunarMonth + lunarDayName }
    var isLunarMonthStart: Bool { lunarDay == 1 }
    /// 日期下方小字：初一顯示月名，其餘顯示農曆日。
    var cellLabel: String { isLunarMonthStart ? lunarMonth : lunarDayName }
    /// 膠囊標籤文字（節日＋節氣）。
    var specials: [String] {
        festivals.map { $0.components(separatedBy: "・")[0] } + (term.map { [$0] } ?? [])
    }
    /// 月曆格內的節日或節氣短名（最多三字左右），沒有則為 nil。
    var shortSpecial: String? {
        guard let name = specials.first else { return nil }
        return name.hasSuffix("紀念日") ? String(name.dropLast(3)) : name
    }
    /// 例：農曆八月十五・中秋節
    var line: String {
        (["農曆" + lunarFull] + festivals + (term.map { [$0] } ?? [])).joined(separator: "・")
    }
}

/// 一段節氣：從 `start` 當天到下一個節氣 `end` 的前一天。
struct TermSpan {
    let name: String
    let start: CalendarDay
    let nextName: String
    let end: CalendarDay
}

enum Lunar {
    // MARK: 農曆

    private static let digits = ["", "一", "二", "三", "四", "五", "六", "七", "八", "九", "十"]
    private static let monthNames = [
        "正月", "二月", "三月", "四月", "五月", "六月",
        "七月", "八月", "九月", "十月", "冬月", "臘月",
    ]

    static func dayName(_ day: Int) -> String {
        switch day {
        case ...10: return "初" + digits[day]
        case ..<20: return "十" + digits[day - 10]
        case 20: return "二十"
        case ..<30: return "廿" + digits[day - 20]
        default: return "三十"
        }
    }

    // 每個農曆年一筆，1900–2100，自 1900-01-31（正月初一）起算。
    // bit 0–12 依序為各月長度（1 = 30 天、0 = 29 天）；bit 13 以上為閏月月份，0 表示無閏月。
    private static let years: [Int] = [
        0x116d2, 0x752, 0xea5, 0xb64a, 0x64b, 0xa9b, 0x9556, 0x56a, 0xb59, 0x5752,
        0x752, 0xdb25, 0xb25, 0xa4b, 0xb4ab, 0x2ad, 0x56b, 0x4b69, 0xda9, 0xfd92,
        0xe92, 0xd25, 0xba4d, 0xa56, 0x2b6, 0x95b5, 0x6d4, 0xea9, 0x5e92, 0xe92,
        0xcd26, 0x52b, 0xa57, 0xb2b6, 0xb5a, 0x6d4, 0x6ec9, 0x749, 0xf693, 0xa93,
        0x52b, 0xca5b, 0xaad, 0x56a, 0x9b55, 0xba4, 0xb49, 0x5a93, 0xa95, 0xf52d,
        0x536, 0xaad, 0xb5aa, 0x5b2, 0xda5, 0x7d4a, 0xd4a, 0x10a95, 0xa97, 0x556,
        0xcab5, 0xad5, 0x6d2, 0x8ea5, 0xea5, 0x64a, 0x6c97, 0xa9b, 0xf55a, 0x56a,
        0xb69, 0xb752, 0xb52, 0xb25, 0x964b, 0xa4b, 0x114ab, 0x2ad, 0x56d, 0xcb69,
        0xda9, 0xd92, 0x9d25, 0xd25, 0x15a4d, 0xa56, 0x2b6, 0xc5b5, 0x6d5, 0xea9,
        0xbe92, 0xe92, 0xd26, 0x6a56, 0xa57, 0x114d6, 0x35a, 0x6d5, 0xb6c9, 0x749,
        0x693, 0x952b, 0x52b, 0xa5b, 0x555a, 0x56a, 0xfb55, 0xba4, 0xb49, 0xba93,
        0xa95, 0x52d, 0x8aad, 0xab5, 0x135aa, 0x5d2, 0xda5, 0xdd4a, 0xd4a, 0xc95,
        0x952e, 0x556, 0xab5, 0x55b2, 0x6d2, 0xcea5, 0x725, 0x64b, 0xac97, 0xcab,
        0x55a, 0x6ad6, 0xb69, 0x17752, 0xb52, 0xb25, 0xda4b, 0xa4b, 0x4ab, 0xa55b,
        0x5ad, 0xb6a, 0x5b52, 0xd92, 0xfd25, 0xd25, 0xa55, 0xb4ad, 0x4b6, 0x5b5,
        0x6daa, 0xec9, 0x11e92, 0xe92, 0xd26, 0xca56, 0xa57, 0x4d6, 0x86d5, 0x755,
        0x749, 0x6e93, 0x693, 0xf52b, 0x52b, 0xa5b, 0xb55a, 0x56a, 0xb65, 0x974a,
        0xb4a, 0x11a95, 0xa95, 0x52d, 0xcaad, 0xab5, 0x5aa, 0x8ba5, 0xda5, 0xd4a,
        0x7c95, 0xc96, 0xf94e, 0x556, 0xab5, 0xb5b2, 0x6d2, 0xea5, 0x8e4a, 0x68b,
        0x10c97, 0x4ab, 0x55b, 0xcad6, 0xb6a, 0x752, 0x9725, 0xb45, 0xa8b, 0x549b,
        0x4ab,
    ]

    private static let epoch = CalendarDay(year: 1900, month: 1, day: 31).dayNumber

    static func parts(_ date: CalendarDay) -> (month: String, day: Int)? {
        var offset = date.dayNumber - epoch
        guard offset >= 0 else { return nil }
        for entry in years {
            let leapMonth = entry >> 13
            for sequence in 0..<(leapMonth > 0 ? 13 : 12) {
                let length = (entry >> sequence) & 1 == 1 ? 30 : 29
                if offset >= length {
                    offset -= length
                    continue
                }
                // 閏月緊接在同號月份之後。
                let isLeap = leapMonth > 0 && sequence == leapMonth
                let index = leapMonth > 0 && sequence >= leapMonth ? sequence - 1 : sequence
                return ((isLeap ? "閏" : "") + monthNames[index], offset + 1)
            }
        }
        return nil
    }

    // MARK: 節氣

    /// 自黃經 0° 起每 15° 一個節氣。
    private static let terms = [
        "春分", "清明", "穀雨", "立夏", "小滿", "芒種", "夏至", "小暑",
        "大暑", "立秋", "處暑", "白露", "秋分", "寒露", "霜降", "立冬",
        "小雪", "大雪", "冬至", "小寒", "大寒", "立春", "雨水", "驚蟄",
    ]

    /// 太陽視黃經（Meeus 低精度級數，誤差約 0.01°）。`unixDays` 為自 1970-01-01 UTC 起的天數。
    private static func sunLongitude(unixDays: Double) -> Double {
        let t = (unixDays + 2_440_587.5 - 2_451_545) / 36_525
        let meanLon = 280.46646 + t * (36_000.76983 + 0.0003032 * t)
        let m = (357.52911 + t * (35_999.05029 - 0.0001537 * t)) * .pi / 180
        let center = sin(m) * (1.914602 - t * (0.004817 + 0.000014 * t))
            + sin(2 * m) * (0.019993 - 0.000101 * t)
            + sin(3 * m) * 0.000289
        let omega = (125.04 - 1934.136 * t) * .pi / 180
        let apparent = meanLon + center - 0.00569 - 0.00478 * sin(omega)
        let r = apparent.truncatingRemainder(dividingBy: 360)
        return r < 0 ? r + 360 : r
    }

    /// 交節時刻貼近午夜、低精度公式會差一天的日期（1950–2100，已與天文曆核對）；空字串表示當天沒有節氣。
    private static let termFixes: [Int: String] = [
        1950_04_20: "穀雨", 1950_04_21: "", 2014_03_05: "", 2014_03_06: "驚蟄",
        2016_07_06: "", 2016_07_07: "小暑", 2045_07_06: "", 2045_07_07: "小暑",
        2047_03_05: "", 2047_03_06: "驚蟄", 2051_03_20: "春分", 2051_03_21: "",
        2082_01_19: "", 2082_01_20: "大寒", 2097_05_04: "", 2097_05_05: "立夏",
    ]

    static func solarTerm(on date: CalendarDay) -> String? {
        if let fixed = termFixes[date.year * 10_000 + date.month * 100 + date.day] {
            return fixed.isEmpty ? nil : fixed
        }
        let taipeiMidnight = Double(date.dayNumber) - 8.0 / 24
        let from = sunLongitude(unixDays: taipeiMidnight)
        var to = sunLongitude(unixDays: taipeiMidnight + 1)
        if to < from { to += 360 }
        let next = Int((from / 15).rounded(.up))
        return Double(next) * 15 < to ? terms[next % 24] : nil
    }

    /// 某日所在的節氣區間；相鄰節氣相隔 14–16 天。
    static func termSpan(containing date: CalendarDay) -> TermSpan? {
        func find(_ offsets: some Sequence<Int>) -> (name: String, day: CalendarDay)? {
            for offset in offsets {
                let day = date.adding(days: offset)
                if let name = solarTerm(on: day) { return (name, day) }
            }
            return nil
        }
        guard let current = find((0...17).map { -$0 }), let next = find(1...17) else { return nil }
        return TermSpan(name: current.name, start: current.day, nextName: next.name, end: next.day)
    }

    /// 農曆年的干支，例：丙午。農曆年從正月初一起算。
    static func ganzhiYear(of date: CalendarDay) -> String? {
        var offset = date.dayNumber - epoch
        guard offset >= 0 else { return nil }
        for (index, entry) in years.enumerated() {
            let months = entry >> 13 > 0 ? 13 : 12
            let length = (0..<months).reduce(0) { $0 + ((entry >> $1) & 1 == 1 ? 30 : 29) }
            if offset < length {
                let n = 1900 + index - 4
                return Array("甲乙丙丁戊己庚辛壬癸").map(String.init)[n % 10]
                    + Array("子丑寅卯辰巳午未申酉戌亥").map(String.init)[n % 12]
            }
            offset -= length
        }
        return nil
    }

    // MARK: 節日

    private static let gregorianFestivals: [Int: String] = [
        101: "元旦", 214: "情人節", 228: "和平紀念日", 308: "婦女節",
        404: "兒童節", 501: "勞動節", 808: "父親節", 928: "教師節",
        1010: "國慶日", 1025: "光復節", 1031: "萬聖節", 1225: "行憲紀念日・聖誕節",
    ]

    private static let lunarFestivals: [String: String] = [
        "正月-1": "春節", "正月-15": "元宵節", "二月-2": "龍抬頭", "五月-5": "端午節",
        "七月-7": "七夕", "七月-15": "中元節", "八月-15": "中秋節", "九月-9": "重陽節",
        "臘月-8": "臘八節",
    ]

    private static let holidayNames: Set<String> = [
        "元旦", "和平紀念日", "兒童節", "勞動節", "國慶日", "光復節",
        "行憲紀念日・聖誕節", "春節", "除夕", "端午節", "中秋節",
    ]

    private static func isNewYear(_ date: CalendarDay) -> Bool {
        guard let p = parts(date) else { return false }
        return p.month == "正月" && p.day == 1
    }

    private static func festivals(on date: CalendarDay, lunar: (month: String, day: Int)) -> [String] {
        var result: [String] = []
        if let name = gregorianFestivals[date.month * 100 + date.day] { result.append(name) }
        // 母親節：五月第二個星期日
        if date.month == 5, date.weekday == 0, (8...14).contains(date.day) { result.append("母親節") }
        if let name = lunarFestivals["\(lunar.month)-\(lunar.day)"] { result.append(name) }
        if isNewYear(date.adding(days: 1)) { result.append("除夕") }
        return result
    }

    private static func isHoliday(
        _ date: CalendarDay, lunar: (month: String, day: Int), festivals: [String], term: String?
    ) -> Bool {
        if term == "清明" || festivals.contains(where: holidayNames.contains) { return true }
        // 春節假期：初二、初三
        if lunar.month == "正月", lunar.day == 2 || lunar.day == 3 { return true }
        // 《紀念日及節日實施條例》（2025 年施行）新增：教師節、小年夜（除夕前一日）
        if date.year >= 2025, date.month == 9, date.day == 28 { return true }
        if date.year >= 2026, isNewYear(date.adding(days: 2)) { return true }
        return false
    }

    // MARK: 查詢（逐日快取）

    @MainActor private static var cache: [CalendarDay: DayInfo] = [:]

    @MainActor static func info(for date: CalendarDay) -> DayInfo? {
        if let hit = cache[date] { return hit }
        let info = compute(date)
        cache[date] = info
        return info
    }

    static func compute(_ date: CalendarDay) -> DayInfo? {
        guard let lunar = parts(date) else { return nil }
        let term = solarTerm(on: date)
        let names = festivals(on: date, lunar: lunar)
        return DayInfo(
            lunarMonth: lunar.month, lunarDay: lunar.day, lunarDayName: dayName(lunar.day),
            term: term, festivals: names,
            isHoliday: isHoliday(date, lunar: lunar, festivals: names, term: term)
        )
    }
}
