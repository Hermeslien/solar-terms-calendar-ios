import UserNotifications

/// 有設定時間的提醒與有設定提示的行程，到時發出本機通知。
enum ReminderNotifications {
    /// App 在前景時也顯示橫幅。
    private final class Presenter: NSObject, UNUserNotificationCenterDelegate {
        func userNotificationCenter(
            _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
        ) {
            completionHandler([.banner, .list, .sound])
        }
    }

    private static let presenter = Presenter()

    static func activate() {
        UNUserNotificationCenter.current().delegate = presenter
    }

    static func requestPermission() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
    }

    static func isDenied() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied
    }

    /// iOS 每個 App 最多保留 64 則待發通知。
    private static let limit = 64

    /// 重排所有待發通知。
    static func sync(events: [CalendarEvent], reminders: [ReminderItem], now: Date = Date()) {
        // 先算好再清除，縮短沒有任何待發通知的空檔。
        let replacements = requests(events: events, reminders: reminders, now: now)
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        replacements.forEach { center.add($0) }
    }

    /// 依優先順序挑出最多 64 則：
    /// 1. 每天、每週的持續重複通知（各佔一則）
    /// 2. 其他持續重複通知、單次通知，以及無法持續重複的行程最近幾次，由近到遠
    /// 3. 剩餘名額由近到遠補上這些行程更後面的次數
    static func requests(
        events: [CalendarEvent], reminders: [ReminderItem], now: Date
    ) -> [UNNotificationRequest] {
        typealias Dated = (date: Date, request: UNNotificationRequest)
        var frequent: [UNNotificationRequest] = []
        var upcoming: [Dated] = []
        var later: [Dated] = []

        for item in reminders where !item.done {
            guard let time = item.time else { continue }
            let date = item.day.date(minutes: time)
            guard date > now else { continue }
            upcoming.append((date, request(
                id: "reminder-\(item.id)", title: item.title, body: item.note ?? "",
                when: components(day: item.day, minutes: time), repeats: false)))
        }

        for event in events where event.hasAlert {
            let body = alertBody(of: event)
            if let when = repeatingComponents(of: event, now: now) {
                let repeating = request(
                    id: "event-\(event.id)", title: event.title, body: body, when: when, repeats: true)
                if event.repeats == .daily || event.repeats == .weekly {
                    frequent.append(repeating)
                } else if let next = upcomingAlerts(of: event, after: now, count: 1).first {
                    upcoming.append((next.date, repeating))
                }
                continue
            }

            // 無法持續重複的逐次排入；先保證最近幾次，其餘只用剩下的名額。
            let guaranteed = event.repeats == .yearly ? 2 : 7
            for (index, item) in upcomingAlerts(of: event, after: now, count: limit).enumerated() {
                let dated = (item.date, request(
                    id: "event-\(event.id)-\(item.day.dayNumber)", title: event.title, body: body,
                    when: components(day: item.alertDay, minutes: item.minutes), repeats: false))
                if index < guaranteed { upcoming.append(dated) } else { later.append(dated) }
            }
        }

        let ordered = frequent
            + upcoming.sorted { $0.date < $1.date }.map(\.request)
            + later.sorted { $0.date < $1.date }.map(\.request)
        return Array(ordered.prefix(limit))
    }

    /// 能用一則持續重複的通知表示時的觸發條件，否則為 nil。
    /// 重複通知無法指定開始日，所以第一次提示的前一個週期必須已經過去，才不會提早響。
    private static func repeatingComponents(of event: CalendarEvent, now: Date) -> DateComponents? {
        guard let first = alertMoment(of: event, on: event.day) else { return nil }
        var when = DateComponents(hour: first.minutes / 60, minute: first.minutes % 60)
        let previous: CalendarDay
        switch event.repeats {
        case .never:
            return nil
        case .daily:
            previous = first.day.adding(days: -1)
        case .weekly:
            previous = first.day.adding(days: -7)
            when.weekday = first.day.weekday + 1
        case .monthly:
            // 29–31 日不是每月都有；提示落在上個月底時，日期也不固定。
            guard event.day.day <= 28, first.day.monthID == event.day.monthID else { return nil }
            previous = first.day.adding(months: -1)
            when.day = first.day.day
        case .yearly:
            // 2 月 29 日不是每年都有；3 月初的行程提示落在 2 月底時，日期也不固定。
            guard !(event.day.month == 2 && event.day.day == 29),
                  !(event.day.month == 3 && first.day.month == 2) else { return nil }
            previous = first.day.adding(months: -12)
            when.month = first.day.month
            when.day = first.day.day
        }
        return previous.date(minutes: first.minutes) <= now ? when : nil
    }

    /// 某次行程的提示時刻；可能落在前一天。
    private static func alertMoment(
        of event: CalendarEvent, on day: CalendarDay
    ) -> (day: CalendarDay, minutes: Int)? {
        guard let time = event.time, let alert = event.alert else { return nil }
        let total = day.dayNumber * 1_440 + time - alert
        let minutes = ((total % 1_440) + 1_440) % 1_440
        return (CalendarDay(dayNumber: (total - minutes) / 1_440), minutes)
    }

    private static func alertBody(of event: CalendarEvent) -> String {
        let isDayBefore = (event.alert ?? 0) > (event.time ?? 0)
        let time = (isDayBefore ? "明天 " : "") + (event.timeText ?? "")
        return [time, event.location].compactMap { $0 }.joined(separator: " · ")
    }

    /// 接下來 count 次尚未過去的提示；day 為行程當天，alertDay 為提示當天。
    /// 2 月 29 日最久可能隔 8 年。
    private static func upcomingAlerts(
        of event: CalendarEvent, after now: Date, count: Int
    ) -> [(day: CalendarDay, alertDay: CalendarDay, minutes: Int, date: Date)] {
        var alerts: [(day: CalendarDay, alertDay: CalendarDay, minutes: Int, date: Date)] = []
        var day = max(event.day, CalendarDay(date: now))
        for _ in 0..<(event.isRepeating ? 3_000 : 1) where alerts.count < count {
            if event.occurs(on: day), let moment = alertMoment(of: event, on: day) {
                let date = moment.day.date(minutes: moment.minutes)
                if date > now { alerts.append((day, moment.day, moment.minutes, date)) }
            }
            day = day.adding(days: 1)
        }
        return alerts
    }

    private static func components(day: CalendarDay, minutes: Int) -> DateComponents {
        DateComponents(
            year: day.year, month: day.month, day: day.day, hour: minutes / 60, minute: minutes % 60)
    }

    private static func request(
        id: String, title: String, body: String, when: DateComponents, repeats: Bool
    ) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        var when = when
        when.calendar = Calendar(identifier: .gregorian)
        return UNNotificationRequest(
            identifier: id, content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: repeats))
    }
}
