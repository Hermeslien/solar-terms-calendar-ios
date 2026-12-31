import SwiftUI

/// 待辦、倒數、提醒共用的版面：大標題、數量、新增按鈕與清單。
private struct ExtrasLayout<Rows: View>: View {
    let title: String
    let count: Int
    let isEmpty: Bool
    let addLabel: String
    let color: Color
    let onAdd: () -> Void
    /// 標題與清單之間的內容，例如待辦的快速新增。
    var accessory: AnyView?
    @ViewBuilder let rows: Rows

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Text(title)
                    .font(.system(size: 26, weight: .heavy))
                    .foregroundStyle(color)
                    .accessibilityAddTraits(.isHeader)
                Text(verbatim: "\(count)")
                    .font(.system(size: 17, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Theme.dim)
                    .accessibilityLabel("\(count) 項")
                Spacer()
                Button(action: onAdd) {
                    Image(systemName: "plus")
                        .font(.system(size: 19, weight: .medium))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(addLabel)
            }
            .padding(.leading, 20)
            .padding(.trailing, 8)

            if let accessory { accessory }

            if isEmpty {
                VStack(spacing: 8) {
                    Text("無" + title).font(.system(size: 20, weight: .bold)).foregroundStyle(Theme.dim)
                    Button(addLabel, action: onAdd).font(.system(size: 17, weight: .medium))
                }
                .padding(.top, 80)
                .frame(maxHeight: .infinity, alignment: .top)
            } else {
                List {
                    rows.listRowBackground(Color.white)
                    Button(action: onAdd) {
                        Label(addLabel, systemImage: "plus.circle.fill").font(.system(size: 17, weight: .semibold))
                    }
                    .foregroundStyle(color)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.white)
                }
                .listStyle(.insetGrouped)
                .contentMargins(.top, 8, for: .scrollContent)
                .scrollContentBackground(.hidden)
            }
        }
        .tint(color)
        .frame(maxWidth: .infinity)
        .background(Theme.pageBackground.ignoresSafeArea())
    }
}

/// 可勾選的一列（待辦、提醒）。
private struct CheckRow: View {
    let title: String
    let done: Bool
    let dateText: String?
    let dateColor: Color
    var note: String?
    var symbol: String?
    let color: Color
    let onToggle: () -> Void
    let onOpen: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button(action: onToggle) {
                ZStack {
                    if done {
                        Circle().fill(color)
                        Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
                    } else {
                        Circle().strokeBorder(Theme.faint, lineWidth: 1.8)
                        if let symbol {
                            Image(systemName: symbol).font(.system(size: 11)).foregroundStyle(color)
                        }
                    }
                }
                .frame(width: 24, height: 24)
                .frame(width: 34, height: 44)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(done ? "取消完成：\(title)" : "標記完成：\(title)")
            Button(action: onOpen) {
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(verbatim: title)
                            .font(.system(size: 17))
                            .foregroundStyle(done ? Theme.dim : Theme.text)
                        if let dateText {
                            HStack(spacing: 4) {
                                Image(systemName: "calendar").font(.system(size: 13, weight: .semibold)).accessibilityHidden(true)
                                Text(verbatim: dateText).font(.system(size: 15, weight: .semibold).monospacedDigit())
                            }
                            .foregroundStyle(dateColor)
                        }
                        if let note {
                            Text(verbatim: note).font(.system(size: 13)).foregroundStyle(Theme.dim).lineLimit(1)
                        }
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "info.circle").font(.system(size: 20)).foregroundStyle(Theme.faint)
                        .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
            }
            .accessibilityHint("編輯")
        }
        .buttonStyle(.plain)
        .listRowInsets(EdgeInsets(top: 4, leading: 12, bottom: 4, trailing: 16))
    }
}

private func deleteButton(_ action: @escaping () -> Void) -> some View {
    Button(role: .destructive, action: action) { Label("刪除", systemImage: "trash") }.tint(.red)
}

/// 待辦頁上方的快速新增：輸入內容、選日期、加入。
private struct TodoQuickAdd: View {
    let today: CalendarDay
    @Environment(CalendarStore.self) private var store
    @State private var title = ""
    @State private var day: CalendarDay
    @FocusState private var focused: Bool

    init(today: CalendarDay) {
        self.today = today
        _day = State(initialValue: today)
    }

    private var cleanTitle: String {
        String(title.trimmingCharacters(in: .whitespacesAndNewlines).prefix(120))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("要做什麼？", text: $title)
                .font(.system(size: 17))
                .focused($focused)
                .submitLabel(.done)
                .onSubmit(add)
                .frame(minHeight: 36)
            Divider()
            HStack(spacing: 12) {
                DatePicker("日期", selection: Binding(
                    get: { day.date() }, set: { day = CalendarDay(date: $0) }
                ), displayedComponents: .date)
                    .datePickerStyle(.compact)
                    .labelsHidden()
                    .accessibilityLabel("待辦日期")
                Spacer(minLength: 0)
                Button("加入", action: add)
                    .buttonStyle(.borderedProminent)
                    .disabled(cleanTitle.isEmpty)
            }
            Text(verbatim: "\(day.shortText) · \(day.relativeText(to: today)) · \(Lunar.info(for: day)?.line ?? "")")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.todo)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color.white))
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .onChange(of: today) { old, new in if day == old { day = new } }
    }

    private func add() {
        guard !cleanTitle.isEmpty else { return }
        do {
            try store.save(TodoItem(title: cleanTitle, dueDay: day))
            title = ""
            focused = false
        } catch {
            store.problem = "儲存失敗，請再試一次。"
        }
    }
}

struct TodoScreen: View {
    let today: CalendarDay
    @Environment(CalendarStore.self) private var store
    @State private var editing: TodoItem?

    var body: some View {
        ExtrasLayout(
            title: "待辦事項", count: store.openTodoCount, isEmpty: store.todos.isEmpty,
            addLabel: "新增待辦事項", color: Theme.todo, onAdd: { editing = TodoItem(title: "") },
            accessory: AnyView(TodoQuickAdd(today: today))
        ) {
            ForEach(store.todos) { todo in
                let overdue = !todo.done && (todo.dueDay.map { $0 < today } ?? false)
                CheckRow(
                    title: todo.title, done: todo.done,
                    dateText: todo.dueDay.map {
                        "\($0.shortText) · \($0.relativeText(to: today))\(overdue ? "，已逾期" : "")"
                    } ?? "未設定日期",
                    dateColor: overdue ? Theme.warning : !todo.done && todo.dueDay == today ? Theme.todo : Theme.dim,
                    color: Theme.todoBright,
                    onToggle: { withAnimation { store.toggle(todo) } }, onOpen: { editing = todo }
                )
                .swipeActions { deleteButton { store.delete(todo) } }
            }
        }
        .sheet(item: $editing) { TodoForm(todo: $0, today: today) }
    }
}

struct ReminderScreen: View {
    let today: CalendarDay
    @Environment(CalendarStore.self) private var store
    @State private var editing: ReminderItem?

    var body: some View {
        ExtrasLayout(
            title: "提醒", count: store.openReminderCount, isEmpty: store.reminders.isEmpty,
            addLabel: "新增提醒", color: Theme.reminder, onAdd: { editing = ReminderItem(title: "", day: today) }
        ) {
            ForEach(store.reminders) { reminder in
                let overdue = !reminder.done && reminder.day < today
                let time = reminder.time.map { " " + ClockTime.text($0) } ?? ""
                CheckRow(
                    title: reminder.title, done: reminder.done,
                    dateText: "\(reminder.day.shortText)\(time) · \(reminder.day.relativeText(to: today))"
                        + (overdue ? "，已到期" : ""),
                    dateColor: overdue ? Theme.warning
                        : !reminder.done && reminder.day == today ? Theme.reminder : Theme.dim,
                    note: reminder.note, symbol: "bell", color: Theme.reminderBright,
                    onToggle: { withAnimation { store.toggle(reminder) } }, onOpen: { editing = reminder }
                )
                .swipeActions { deleteButton { store.delete(reminder) } }
            }
        }
        .sheet(item: $editing) { ReminderForm(reminder: $0) }
    }
}

/// 倒數清單除了自訂倒數，也列出今天起的單次行程。
struct CountdownScreen: View {
    let today: CalendarDay
    @Environment(CalendarStore.self) private var store
    @State private var editing: CountdownItem?
    @State private var editingEvent: CalendarEvent?

    private struct Entry: Identifiable {
        let id: String
        let title: String
        let day: CalendarDay
        let note: String?
        var countdown: CountdownItem?
        var event: CalendarEvent?
    }

    private var entries: [Entry] {
        let custom = store.countdowns.map {
            Entry(id: "countdown-\($0.id)", title: $0.title, day: $0.day, note: $0.note, countdown: $0)
        }
        let events = store.events.filter { !$0.isRepeating && $0.day >= today }.map {
            Entry(id: "event-\($0.id)", title: $0.title, day: $0.day, note: $0.location, event: $0)
        }
        return (custom + events).sorted { ($0.day, $0.title, $0.id) < ($1.day, $1.title, $1.id) }
    }

    var body: some View {
        let entries = entries
        ExtrasLayout(
            title: "倒數", count: entries.count { $0.day >= today }, isEmpty: entries.isEmpty,
            addLabel: "新增倒數", color: Theme.countdown, onAdd: { editing = CountdownItem(title: "", day: today) }
        ) {
            ForEach(entries) { entry in
                Button {
                    editing = entry.countdown
                    editingEvent = entry.event
                } label: { row(entry) }
                    .buttonStyle(.plain)
                    .swipeActions {
                        if let countdown = entry.countdown { deleteButton { store.delete(countdown) } }
                    }
            }
        }
        .sheet(item: $editing) { CountdownForm(countdown: $0) }
        .sheet(item: $editingEvent) { EventForm(event: $0) }
    }

    private func row(_ entry: Entry) -> some View {
        let days = entry.day.dayNumber - today.dayNumber
        return HStack(spacing: 12) {
            Image(systemName: "hourglass")
                .font(.system(size: 18))
                .foregroundStyle(Theme.countdown)
                .frame(width: 38, height: 38)
                .background(Circle().fill(Theme.countdownBright.opacity(0.13)))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 8) {
                    Text(verbatim: entry.title).font(.system(size: 17)).foregroundStyle(Theme.text).lineLimit(1)
                    if entry.event != nil {
                        Text("行程").font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.accent).fixedSize()
                    }
                }
                Text(verbatim: ([entry.day.shortText] + [entry.note].compactMap { $0 }).joined(separator: " · "))
                    .font(.system(size: 13).monospacedDigit())
                    .foregroundStyle(Theme.dim)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            if days == 0 {
                Text("今天").font(.system(size: 20, weight: .semibold)).foregroundStyle(Theme.countdown)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(verbatim: "\(abs(days))")
                        .font(.system(size: 28, weight: .light).monospacedDigit())
                        .foregroundStyle(days > 0 ? Theme.countdown : Theme.dim)
                    Text(days > 0 ? "天後" : "天前").font(.system(size: 13)).foregroundStyle(Theme.dim)
                }
                .fixedSize()
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
