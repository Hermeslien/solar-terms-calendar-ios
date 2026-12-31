import SwiftUI

/// 行程列：時間標籤｜標題與地點。
struct EventRow: View {
    let event: CalendarEvent
    var showsDate = false
    let onOpen: () -> Void

    /// 結束時間，搜尋結果再加上日期。
    private var leadingDetail: String? {
        var lines: [String] = []
        if let time = event.time, let end = event.endTime, end > time { lines.append(ClockTime.text(end)) }
        if showsDate { lines.append("\(event.day.year)/\(event.day.month)/\(event.day.day)") }
        return lines.isEmpty ? nil : lines.joined(separator: "\n")
    }

    var body: some View {
        AgendaRow(
            leading: event.time.map(ClockTime.text) ?? "全天",
            leadingDetail: leadingDetail,
            title: event.title, detail: event.location, color: Theme.accent,
            repeatText: event.isRepeating ? event.repeats.title + "重複" : nil,
            hasAlert: event.hasAlert, action: onOpen
        )
    }
}

private struct AgendaRow: View {
    let leading: String
    var leadingDetail: String?
    let title: String
    let detail: String?
    let color: Color
    var repeatText: String?
    var hasAlert = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                VStack(spacing: 2) {
                    Text(verbatim: leading).font(.system(size: 14, weight: .bold).monospacedDigit())
                        .foregroundStyle(.white)
                        .padding(.vertical, 6)
                        .frame(width: 56)
                        .background(RoundedRectangle(cornerRadius: 9).fill(color))
                    if let leadingDetail {
                        Text(verbatim: leadingDetail).font(.system(size: 11).monospacedDigit())
                            .multilineTextAlignment(.center)
                    }
                }
                .foregroundStyle(Theme.dim)
                .fixedSize()
                .frame(minWidth: 56)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        Text(verbatim: title).font(.system(size: 15, weight: .semibold)).lineLimit(1)
                        if let repeatText {
                            Image(systemName: "repeat").font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Theme.dim)
                                .accessibilityLabel(repeatText)
                        }
                        if hasAlert {
                            Image(systemName: "bell.fill").font(.system(size: 11))
                                .foregroundStyle(Theme.dim)
                                .accessibilityLabel("有提示")
                        }
                    }
                    if let detail {
                        Text(verbatim: detail).font(.system(size: 13)).foregroundStyle(Theme.dim).lineLimit(1)
                    }
                }
                .padding(.top, 2)
                Spacer(minLength: 0)
            }
            .foregroundStyle(Theme.text)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// 月檢視下方：選取日的行程、到期待辦、提醒與倒數。
struct DayAgenda: View {
    let day: CalendarDay
    let onOpen: (CalendarEvent) -> Void
    let onOpenTab: (AppTab) -> Void
    @Environment(CalendarStore.self) private var store

    var body: some View {
        if store.hasItems(on: day) {
            VStack(spacing: 0) {
                ForEach(store.events(on: day)) { event in
                    EventRow(event: event) { onOpen(event) }
                    rowDivider
                }
                ForEach(store.todos.filter { !$0.done && $0.dueDay == day }) { todo in
                    AgendaRow(leading: "全天", title: todo.title, detail: "待辦事項到期", color: Theme.todo) {
                        onOpenTab(.todo)
                    }
                    rowDivider
                }
                ForEach(store.reminders.filter { !$0.done && $0.day == day }) { reminder in
                    AgendaRow(
                        leading: reminder.time.map(ClockTime.text) ?? "全天",
                        title: reminder.title, detail: "提醒", color: Theme.reminder
                    ) { onOpenTab(.reminder) }
                    rowDivider
                }
                ForEach(store.countdowns.filter { $0.day == day }) { countdown in
                    AgendaRow(
                        leading: "全天", title: countdown.title, detail: "倒數目標日", color: Theme.countdown
                    ) { onOpenTab(.countdown) }
                    rowDivider
                }
            }
            .padding(.bottom, 16)
        } else {
            Text("無行程")
                .font(.system(size: 15))
                .foregroundStyle(Theme.dim)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
        }
    }

    private var rowDivider: some View { Divider().padding(.leading, 84).padding(.trailing, 12) }
}

struct SearchResults: View {
    let query: String
    let results: [CalendarEvent]
    let onPick: (CalendarEvent) -> Void

    var body: some View {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            message("輸入關鍵字搜尋行程", detail: nil)
        } else if results.isEmpty {
            message("無結果", detail: "找不到「\(trimmed)」相關行程")
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    Text("\(results.count) 筆結果")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.dim)
                        .padding(.horizontal, 16)
                        .padding(.top, 12)
                    ForEach(results) { event in
                        EventRow(event: event, showsDate: true) { onPick(event) }
                        Divider().padding(.leading, 16)
                    }
                }
            }
            .scrollDismissesKeyboard(.immediately)
        }
    }

    private func message(_ title: String, detail: String?) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.system(size: detail == nil ? 15 : 20, weight: detail == nil ? .regular : .bold))
                .foregroundStyle(detail == nil ? Theme.dim : Theme.text)
            if let detail { Text(detail).font(.system(size: 15)).foregroundStyle(Theme.dim) }
        }
        .padding(.top, 64)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
