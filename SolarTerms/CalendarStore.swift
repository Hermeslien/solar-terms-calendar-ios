import Foundation
import Observation

enum RepeatRule: String, Codable, CaseIterable, Identifiable {
    case never, daily, weekly, monthly, yearly

    var id: Self { self }
    var title: String {
        switch self {
        case .never: "永不"
        case .daily: "每天"
        case .weekly: "每週"
        case .monthly: "每月"
        case .yearly: "每年"
        }
    }
}

struct CalendarEvent: Codable, Identifiable, Hashable {
    var id = 0
    var title: String
    /// 行程日期；重複行程為起始日。
    var day: CalendarDay
    /// 自午夜起的分鐘數；nil 為全天。
    var time: Int?
    /// 同一天的結束時間（分鐘數）；舊資料沒有這個欄位時為 nil。
    var endTime: Int?
    var location: String?
    var repeats = RepeatRule.never
    /// 開始前幾分鐘發出通知；nil 為不通知。全天行程不通知。
    var alert: Int?

    var isRepeating: Bool { repeats != .never }
    var hasAlert: Bool { time != nil && alert != nil }

    /// 例：09:00–10:00；全天為 nil。
    var timeText: String? {
        guard let time else { return nil }
        guard let endTime, endTime > time else { return ClockTime.text(time) }
        return ClockTime.text(time) + "–" + ClockTime.text(endTime)
    }

    /// 每月、每年重複遇到沒有該日的月份（如 31 日、2 月 29 日）會略過。
    func occurs(on date: CalendarDay) -> Bool {
        guard day <= date else { return false }
        switch repeats {
        case .never: return day == date
        case .daily: return true
        case .weekly: return day.weekday == date.weekday
        case .monthly: return day.day == date.day
        case .yearly: return day.month == date.month && day.day == date.day
        }
    }
}

extension CalendarEvent {
    private enum LegacyKeys: String, CodingKey { case repeatsDaily }

    /// 相容舊版資料：以前只有 repeatsDaily（每日重複）。
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        day = try c.decode(CalendarDay.self, forKey: .day)
        time = try c.decodeIfPresent(Int.self, forKey: .time)
        endTime = try c.decodeIfPresent(Int.self, forKey: .endTime)
        location = try c.decodeIfPresent(String.self, forKey: .location)
        alert = try c.decodeIfPresent(Int.self, forKey: .alert)
        if let rule = try c.decodeIfPresent(RepeatRule.self, forKey: .repeats) {
            repeats = rule
        } else {
            let old = try decoder.container(keyedBy: LegacyKeys.self)
            repeats = try old.decodeIfPresent(Bool.self, forKey: .repeatsDaily) == true ? .daily : .never
        }
    }
}

struct TodoItem: Codable, Identifiable, Hashable {
    var id = 0
    var title: String
    var dueDay: CalendarDay?
    var done = false
}

struct CountdownItem: Codable, Identifiable, Hashable {
    var id = 0
    var title: String
    var day: CalendarDay
    var note: String?
}

struct ReminderItem: Codable, Identifiable, Hashable {
    var id = 0
    var title: String
    var day: CalendarDay
    var time: Int?
    var note: String?
    var done = false
}

/// 所有使用者資料，以 JSON 檔存在 App 的 Application Support 目錄。
@MainActor @Observable
final class CalendarStore {
    private struct Database: Codable {
        var nextID = 1
        var events: [CalendarEvent] = []
        var todos: [TodoItem] = []
        var countdowns: [CountdownItem] = []
        var reminders: [ReminderItem] = []
    }

    private var db = Database()
    @ObservationIgnored private let fileURL: URL
    /// 需要告知使用者的讀寫問題。
    var problem: String?

    init(directory: URL = .applicationSupportDirectory) {
        fileURL = directory.appending(path: "calendar.json")
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        do {
            db = try JSONDecoder().decode(Database.self, from: Data(contentsOf: fileURL))
        } catch {
            // 讀不出來的檔案先移到旁邊保留，避免下一次儲存把它覆蓋掉。
            let backup = directory.appending(path: "calendar-unreadable-\(Int(Date().timeIntervalSince1970)).json")
            try? FileManager.default.moveItem(at: fileURL, to: backup)
            problem = "無法讀取先前的資料，原檔案已另存備份。"
        }
    }

    /// 先寫入磁碟成功才更新畫面上的資料。
    private func commit(_ change: (inout Database) -> Void) throws {
        var next = db
        change(&next)
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(next).write(to: fileURL, options: .atomic)
        let needsSync = next.reminders != db.reminders || next.events != db.events
        db = next
        if needsSync { syncNotifications() }
    }

    /// 依目前資料重排通知；App 回到前景時也會呼叫，讓重複行程的通知持續往後排。
    func syncNotifications() {
        ReminderNotifications.sync(events: db.events, reminders: db.reminders)
    }

    /// 列表上的直接操作（勾選、滑動刪除）沒有表單可顯示錯誤，改用全域提示。
    private func attempt(_ change: (inout Database) -> Void) {
        do { try commit(change) } catch { problem = "儲存失敗，請再試一次。" }
    }

    /// id 為 0 表示新增，否則取代同 id 的項目。
    private static func upsert<T: Identifiable>(
        _ item: T, id: WritableKeyPath<T, Int>, in list: WritableKeyPath<Database, [T]>, db: inout Database
    ) {
        var item = item
        if item[keyPath: id] == 0 {
            item[keyPath: id] = db.nextID
            db.nextID += 1
            db[keyPath: list].append(item)
        } else if let index = db[keyPath: list].firstIndex(where: { $0[keyPath: id] == item[keyPath: id] }) {
            db[keyPath: list][index] = item
        }
    }

    // MARK: 行程

    var events: [CalendarEvent] { db.events }

    func save(_ event: CalendarEvent) throws {
        try commit { Self.upsert(event, id: \.id, in: \.events, db: &$0) }
    }

    func delete(_ event: CalendarEvent) throws {
        try commit { $0.events.removeAll { $0.id == event.id } }
    }

    /// 當日行程：全天在前，其餘依時間。
    func events(on day: CalendarDay) -> [CalendarEvent] {
        db.events.filter { $0.occurs(on: day) }
            .sorted { ($0.time ?? -1, $0.id) < ($1.time ?? -1, $1.id) }
    }

    func searchEvents(_ query: String) -> [CalendarEvent] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return [] }
        return db.events
            .filter {
                $0.title.localizedCaseInsensitiveContains(q)
                    || ($0.location ?? "").localizedCaseInsensitiveContains(q)
            }
            .sorted { ($0.day, $0.time ?? -1, $0.id) < ($1.day, $1.time ?? -1, $1.id) }
    }

    func hasItems(on day: CalendarDay) -> Bool {
        db.events.contains { $0.occurs(on: day) }
            || db.todos.contains { !$0.done && $0.dueDay == day }
            || db.countdowns.contains { $0.day == day }
            || db.reminders.contains { !$0.done && $0.day == day }
    }

    // MARK: 待辦

    /// 未完成在前，依到期日；沒有到期日的排在後面。
    var todos: [TodoItem] {
        func key(_ t: TodoItem) -> (Int, Int, Int) { (t.done ? 1 : 0, t.dueDay?.dayNumber ?? .max, t.id) }
        return db.todos.sorted { key($0) < key($1) }
    }

    var openTodoCount: Int { db.todos.count { !$0.done } }

    /// 某日未完成的待辦數。
    func openTodoCount(on day: CalendarDay) -> Int { db.todos.count { !$0.done && $0.dueDay == day } }

    func save(_ todo: TodoItem) throws {
        try commit { Self.upsert(todo, id: \.id, in: \.todos, db: &$0) }
    }

    func toggle(_ todo: TodoItem) {
        var todo = todo
        todo.done.toggle()
        attempt { Self.upsert(todo, id: \.id, in: \.todos, db: &$0) }
    }

    func delete(_ todo: TodoItem) { attempt { $0.todos.removeAll { $0.id == todo.id } } }

    // MARK: 倒數

    var countdowns: [CountdownItem] { db.countdowns }

    func save(_ countdown: CountdownItem) throws {
        try commit { Self.upsert(countdown, id: \.id, in: \.countdowns, db: &$0) }
    }

    func delete(_ countdown: CountdownItem) { attempt { $0.countdowns.removeAll { $0.id == countdown.id } } }

    // MARK: 提醒

    /// 未完成在前，依日期與時間。
    var reminders: [ReminderItem] {
        func key(_ r: ReminderItem) -> (Int, Int, Int, Int) {
            (r.done ? 1 : 0, r.day.dayNumber, r.time ?? -1, r.id)
        }
        return db.reminders.sorted { key($0) < key($1) }
    }

    var openReminderCount: Int { db.reminders.count { !$0.done } }

    func save(_ reminder: ReminderItem) throws {
        try commit { Self.upsert(reminder, id: \.id, in: \.reminders, db: &$0) }
    }

    func toggle(_ reminder: ReminderItem) {
        var reminder = reminder
        reminder.done.toggle()
        attempt { Self.upsert(reminder, id: \.id, in: \.reminders, db: &$0) }
    }

    func delete(_ reminder: ReminderItem) { attempt { $0.reminders.removeAll { $0.id == reminder.id } } }
}
