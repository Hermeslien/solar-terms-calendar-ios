import SwiftUI

/// 表單共用外框：取消／加入（或儲存）、錯誤訊息、刪除確認。
private struct FormSheet<Fields: View>: View {
    let name: String
    let isNew: Bool
    let title: String
    let color: Color
    var deleteWarning = "刪除後將無法復原。"
    let onSave: () throws -> Void
    let onDelete: () throws -> Void
    @ViewBuilder let fields: Fields

    @Environment(\.dismiss) private var dismiss
    @State private var error: String?
    @State private var confirmsDelete = false

    var body: some View {
        NavigationStack {
            Form {
                fields
                if let error {
                    Text(error).font(.footnote).foregroundStyle(Theme.warning)
                }
                if !isNew {
                    Section {
                        Button("刪除\(name)", role: .destructive) { confirmsDelete = true }
                            .frame(maxWidth: .infinity)
                            .confirmationDialog(deleteWarning, isPresented: $confirmsDelete, titleVisibility: .visible) {
                                Button("刪除\(name)", role: .destructive) { run(onDelete, failure: "刪除失敗，請再試一次") }
                                Button("取消", role: .cancel) {}
                            }
                    }
                }
            }
            .navigationTitle((isNew ? "新增" : "編輯") + name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isNew ? "加入" : "儲存") { run(onSave, failure: "儲存失敗，請再試一次") }
                        .disabled(title.cleaned == nil)
                }
            }
        }
        .tint(color)
    }

    private func run(_ action: () throws -> Void, failure: String) {
        do {
            try action()
            dismiss()
        } catch {
            self.error = failure
        }
    }
}

private extension String {
    /// 去頭尾空白並限制 120 字；空白字串為 nil。
    var cleaned: String? {
        let text = trimmingCharacters(in: .whitespacesAndNewlines).prefix(120)
        return text.isEmpty ? nil : String(text)
    }
}

/// 新項目開啟後直接輸入標題。
private struct TitleField: View {
    let prompt: String
    @Binding var text: String
    let autofocus: Bool
    @FocusState private var focused: Bool

    var body: some View {
        TextField(prompt, text: $text)
            .focused($focused)
            .submitLabel(.done)
            .onAppear { if autofocus { focused = true } }
    }
}

private struct DayPicker: View {
    let label: String
    @Binding var day: CalendarDay

    private static let range =
        CalendarDay(dayNumber: CalendarDay.supportedDays.lowerBound).date()
        ... CalendarDay(dayNumber: CalendarDay.supportedDays.upperBound - 1).date()

    var body: some View {
        DatePicker(
            label, selection: Binding(get: { day.date() }, set: { day = CalendarDay(date: $0) }),
            in: Self.range, displayedComponents: .date)
    }
}

private struct TimePicker: View {
    let label: String
    let day: CalendarDay
    @Binding var minutes: Int
    /// 可選的最早時間。
    var earliest = 0

    var body: some View {
        DatePicker(
            label,
            selection: Binding(get: { day.date(minutes: minutes) }, set: { minutes = ClockTime.minutes(of: $0) }),
            in: day.date(minutes: earliest)...day.date(minutes: 24 * 60 - 1),
            displayedComponents: .hourAndMinute)
    }
}

struct EventForm: View {
    @State private var event: CalendarEvent
    @State private var isAllDay: Bool
    @State private var minutes: Int
    @State private var endMinutes: Int
    @State private var location: String
    @State private var notificationsDenied = false
    private static let lastMinute = 24 * 60 - 1
    private static let alertOptions: [(minutes: Int, title: String)] = [
        (0, "開始時"), (5, "5 分鐘前"), (10, "10 分鐘前"), (15, "15 分鐘前"),
        (30, "30 分鐘前"), (60, "1 小時前"), (1_440, "1 天前"),
    ]
    private let original: CalendarEvent
    private let onSaved: (CalendarEvent) -> Void
    @Environment(CalendarStore.self) private var store

    init(event: CalendarEvent, onSaved: @escaping (CalendarEvent) -> Void = { _ in }) {
        original = event
        self.onSaved = onSaved
        _event = State(initialValue: event)
        _isAllDay = State(initialValue: event.time == nil)
        let start = event.time ?? 9 * 60
        _minutes = State(initialValue: start)
        _endMinutes = State(initialValue: max(start, event.endTime ?? min(start + 60, Self.lastMinute)))
        _location = State(initialValue: event.location ?? "")
    }

    /// 改開始時間時，結束時間跟著移動，保持原本長度。
    private var startMinutes: Binding<Int> {
        Binding(
            get: { minutes },
            set: { new in
                let length = max(0, endMinutes - minutes)
                minutes = new
                endMinutes = min(new + length, Self.lastMinute)
            }
        )
    }

    private var skipsSomeDates: Bool {
        event.repeats == .monthly && event.day.day > 28
            || event.repeats == .yearly && event.day.month == 2 && event.day.day == 29
    }

    var body: some View {
        FormSheet(
            name: "行程", isNew: event.id == 0, title: event.title, color: Theme.accent,
            deleteWarning: original.isRepeating ? "這是\(original.repeats.title)重複的行程，刪除後所有日期都不再出現。" : "刪除後將無法復原。",
            onSave: {
                var saved = event
                saved.title = event.title.cleaned ?? ""
                saved.time = isAllDay ? nil : minutes
                saved.endTime = isAllDay ? nil : max(minutes, endMinutes)
                saved.alert = isAllDay ? nil : event.alert
                saved.location = location.cleaned
                try store.save(saved)
                if saved.alert != nil {
                    // 第一次會詢問通知權限；取得後重排，確保這則提示已排入。
                    Task {
                        await ReminderNotifications.requestPermission()
                        store.syncNotifications()
                    }
                }
                onSaved(saved)
            },
            onDelete: { try store.delete(original) }
        ) {
            Section {
                TitleField(prompt: "標題", text: $event.title, autofocus: event.id == 0)
                TextField("地點或備註", text: $location)
            }
            Section {
                Toggle("全天", isOn: $isAllDay.animation()).tint(.green)
                DayPicker(label: event.isRepeating ? "開始日期" : "日期", day: $event.day)
                if !isAllDay {
                    TimePicker(label: "開始", day: event.day, minutes: startMinutes)
                    TimePicker(label: "結束", day: event.day, minutes: $endMinutes, earliest: minutes)
                }
                Picker("重複", selection: $event.repeats) {
                    ForEach(RepeatRule.allCases) { Text($0.title).tag($0) }
                }
            } footer: {
                if skipsSomeDates { Text("沒有 \(event.day.day) 日的月份會略過。") }
            }
            if !isAllDay {
                Section {
                    Picker("提示", selection: $event.alert) {
                        Text("無").tag(Int?.none)
                        ForEach(Self.alertOptions, id: \.minutes) { Text($0.title).tag(Int?.some($0.minutes)) }
                    }
                } footer: {
                    if notificationsDenied {
                        Text("通知已關閉，請到「設定」允許「節氣行事曆」傳送通知。")
                    }
                }
            }
        }
        .task { notificationsDenied = await ReminderNotifications.isDenied() }
    }
}

struct TodoForm: View {
    @State private var todo: TodoItem
    @State private var hasDate: Bool
    @State private var day: CalendarDay
    @Environment(CalendarStore.self) private var store

    init(todo: TodoItem, today: CalendarDay) {
        _todo = State(initialValue: todo)
        // 新待辦預設帶入今天，不需要日期時可關閉。
        _hasDate = State(initialValue: todo.id == 0 || todo.dueDay != nil)
        _day = State(initialValue: todo.dueDay ?? today)
    }

    var body: some View {
        FormSheet(
            name: "待辦事項", isNew: todo.id == 0, title: todo.title, color: Theme.todo,
            onSave: {
                var saved = todo
                saved.title = todo.title.cleaned ?? ""
                saved.dueDay = hasDate ? day : nil
                try store.save(saved)
            },
            onDelete: { store.delete(todo) }
        ) {
            Section { TitleField(prompt: "待辦事項", text: $todo.title, autofocus: todo.id == 0) }
            Section {
                Toggle("日期", isOn: $hasDate.animation()).tint(.green)
                if hasDate { DayPicker(label: "到期日", day: $day) }
            }
        }
    }
}

struct CountdownForm: View {
    @State private var countdown: CountdownItem
    @State private var note: String
    @Environment(CalendarStore.self) private var store

    init(countdown: CountdownItem) {
        _countdown = State(initialValue: countdown)
        _note = State(initialValue: countdown.note ?? "")
    }

    var body: some View {
        FormSheet(
            name: "倒數", isNew: countdown.id == 0, title: countdown.title, color: Theme.countdown,
            onSave: {
                var saved = countdown
                saved.title = countdown.title.cleaned ?? ""
                saved.note = note.cleaned
                try store.save(saved)
            },
            onDelete: { store.delete(countdown) }
        ) {
            Section {
                TitleField(prompt: "倒數名稱", text: $countdown.title, autofocus: countdown.id == 0)
                TextField("備註", text: $note)
            }
            Section { DayPicker(label: "目標日期", day: $countdown.day) }
        }
    }
}

struct ReminderForm: View {
    @State private var reminder: ReminderItem
    @State private var hasTime: Bool
    @State private var minutes: Int
    @State private var note: String
    @State private var notificationsDenied = false
    @Environment(CalendarStore.self) private var store

    init(reminder: ReminderItem) {
        _reminder = State(initialValue: reminder)
        _hasTime = State(initialValue: reminder.time != nil)
        _minutes = State(initialValue: reminder.time ?? 9 * 60)
        _note = State(initialValue: reminder.note ?? "")
    }

    var body: some View {
        FormSheet(
            name: "提醒", isNew: reminder.id == 0, title: reminder.title, color: Theme.reminder,
            onSave: {
                var saved = reminder
                saved.title = reminder.title.cleaned ?? ""
                saved.time = hasTime ? minutes : nil
                saved.note = note.cleaned
                try store.save(saved)
                if hasTime {
                    // 第一次會詢問通知權限；取得後重排，確保這則提醒已排入。
                    Task {
                        await ReminderNotifications.requestPermission()
                        store.syncNotifications()
                    }
                }
            },
            onDelete: { store.delete(reminder) }
        ) {
            Section {
                TitleField(prompt: "提醒內容", text: $reminder.title, autofocus: reminder.id == 0)
                TextField("備註", text: $note)
            }
            Section {
                DayPicker(label: "日期", day: $reminder.day)
                Toggle("設定時間", isOn: $hasTime.animation()).tint(.green)
                if hasTime { TimePicker(label: "提醒時間", day: reminder.day, minutes: $minutes) }
            } footer: {
                Text(notificationsDenied
                    ? "通知已關閉，請到「設定」允許「節氣行事曆」傳送通知。"
                    : "設定時間後，到時會發出通知。")
            }
        }
        .task { notificationsDenied = await ReminderNotifications.isDenied() }
    }
}
